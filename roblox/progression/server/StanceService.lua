--!strict
-- Purpose: crouching, sitting on the ground and crawling while down, with the cards about them (Braced, Quiet Casting, Short Rest, Warm Company, Crawl, Same Wind, Lie Low, Quiet Plate).
-- Dependencies: BodyConfig, MeadowMap (bare earth and paths, if it is in the place), CardEffects (who has which card, who fights), AbilityService (handed in by bind).
-- Public API: bind(A), over(hooks) -> hooks, request(player, { want }), set(fighter, stance?), of(fighter), admin(player, how). Character attributes: Stance ("crouch" | "sit" | "lie" | "crawl"; "carry" | "carried" by RescueService), Loud (crouched in heavy armour), Notice and NoticeWild (share of the distance from which creatures and animals notice you).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BODY = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any
local N, LAMP = BODY.Stance, BODY.Lamp
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

local meadow = ReplicatedStorage:FindFirstChild("MeadowMap")
local MEADOW: any = meadow and require(meadow) or nil
local FOREVER = 1e7

type Fighter = any
type Dict = { [string]: any }

local M = {}
local A: any
local has = CARDS.has
local kept: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any
local function stateOf(f: Fighter): Dict
	local s = kept[f]
	if not s then
		s = { changedAt = -math.huge, bracedAt = -math.huge }
		kept[f] = s
	end
	return s
end
local function flatSpeed(f: Fighter): number return A.flat(f.root.AssemblyLinearVelocity).Magnitude end

function M.of(f: Fighter): string? return kept[f] and kept[f].stance end

-- how far creatures notice somebody: how low they keep, and whether their lamp burns (LampService calls this too)
function M.noticed(f: Fighter)
	local stance, lamp = M.of(f), f.char:GetAttribute("Lamp") and LAMP.notice or 1
	local low = stance == "crouch"
	local notice = stance == "lie" and N.Lie.notice or low and (f.char:GetAttribute("Loud") and N.Plate.notice or N.Crouch.notice) or 1
	local wild = low and has(f, "SameWind") and N.SameWind or notice
	f.char:SetAttribute("Notice", notice * lamp ~= 1 and notice * lamp or nil)
	f.char:SetAttribute("NoticeWild", wild * lamp ~= 1 and wild * lamp or nil)
end
function M.set(f: Fighter, stance: string?)
	local s = stateOf(f)
	if s.stance == stance then return end
	s.stance, s.changedAt, s.restAt = stance, A.now(), A.now() + 1
	local low, lies = stance == "crouch", stance == "lie"
	local loud = low and (f.char:GetAttribute("WornPlate") or 0) >= N.Plate.from and not has(f, "QuietPlate")
	f.char:SetAttribute("Stance", stance)
	f.char:SetAttribute("Loud", loud or nil)
	M.noticed(f)
	if lies then A.mod(f, "LieLow", FOREVER, { good = true, veil = N.Lie.studs, attr = "Veil", value = N.Lie.studs }) else A.unmod(f, "LieLow") end
	A.FX.speed(f)
end

-- grass under somebody: a green ground, and no path or bare earth on it
local function grass(f: Fighter): boolean
	local hit = A.wall(f.root.Position, f.root.Position - Vector3.new(0, N.Grass.reach, 0))
	if not hit then return false end
	local kind = MEADOW and MEADOW.at(hit.Position.X, hit.Position.Z)
	if kind == "path" or kind == "earth" then return false end
	if hit.Instance:IsA("Terrain") then return hit.Material == Enum.Material.Grass or hit.Material == Enum.Material.LeafyGrass end
	if hit.Instance:GetAttribute("Ground") == "Grass" then return true end
	local h, s, v = hit.Instance.Color:ToHSV()
	return s > N.Grass.dull and v >= N.Grass.dark and h * 360 >= N.Grass.hue[1] and h * 360 <= N.Grass.hue[2]
end

-- where somebody can go down: on their own feet on dry ground, with nothing else going on
local function may(f: Fighter, want: string): boolean
	local char = f.char
	if f.state ~= "idle" and not (want == "crouch" and f.state == "casting") then return false end
	if f.hum.Sit or f.dash or f.sprinting or char:GetAttribute("Swim") or char:GetAttribute("Parkour") or char:GetAttribute("Traverse") or char:GetAttribute("Skinning") then return false end
	if A.FX.airborne(f) then return false end
	return want == "crouch" or not f.blocking and not CARDS.fighting(f.player)
end

function M.request(player: Player, a: any): (boolean, string?, Dict?)
	local want = type(a) == "table" and a.want
	local f = A and player.Character and A.of(player.Character)
	if not f or f.state == "dead" or f.state == "downed" then return false, nil, nil end
	if want == "lampOn" or want == "lampOff" then
		(require(ServerScriptService:WaitForChild("LampService")) :: any).light(f, want == "lampOn")
		return true, nil, nil
	end
	local s = stateOf(f)
	if s.stance == "carry" then -- any use of the key puts down whom you carry
		(require(ServerScriptService:WaitForChild("RescueService")) :: any).putDown(f)
		return true, nil, nil
	end
	if want == "stand" then
		M.set(f, nil)
		return true, nil, nil
	end
	if want == "camp" then
		local ok, words = (require(ServerScriptService:WaitForChild("CampService")) :: any).make(player)
		return ok, words, nil
	end
	if want ~= "crouch" and want ~= "sit" then return false, nil, nil end
	if A.now() - s.changedAt < N.Every then return false, nil, nil end
	if not may(f, want) then return false, want == "sit" and CARDS.fighting(player) and "Not in a fight." or nil, nil end
	M.set(f, if want == "sit" and has(f, "LieLow") and grass(f) then "lie" else want)
	return true, nil, nil
end
local function rests(stance: string?): boolean return stance == "sit" or stance == "lie" end

-- what ends it: every other thing a body does
local function over(f: Fighter, s: Dict): boolean
	local char, sitting = f.char, rests(s.stance)
	if f.state ~= "idle" and (sitting or f.state ~= "casting" and f.state ~= "parry") then return true end
	if f.atk or f.dash or f.sprinting or f.hum.Sit then return true end
	if char:GetAttribute("Parkour") or char:GetAttribute("Traverse") or char:GetAttribute("Swim") then return true end
	return sitting and (f.blocking or CARDS.fighting(f.player) or char:GetAttribute("Skinning") == true)
end

local function rest(f: Fighter, s: Dict)
	local t = A.now()
	if t < s.restAt or flatSpeed(f) > N.Sit.still then return end
	s.restAt = t + 1
	if f.hum.Health >= f.hum.MaxHealth then return end
	local more = has(f, "ShortRest") and N.ShortRest or 1
	for _, g in ipairs(A.friends(f, N.Warm.studs)) do
		if g ~= f and A.mates(f, g) and has(g, "WarmCompany") then
			more *= 1 + N.Warm.more
			break
		end
	end
	if A.comfort then more *= A.comfort(f) end -- a fire, a banner (CampService)
	f.hum.Health = math.min(f.hum.MaxHealth, f.hum.Health + N.Sit.health * more)
end

-- Braced: whoever runs into a low guard goes down. A rider loses the saddle
local function braced(f: Fighter, s: Dict)
	local B, t = N.Braced, A.now()
	if t - s.bracedAt < B.wait or not has(f, "Braced") then return end
	for _, g in ipairs(A.near(f, f.root.Position, B.studs)) do
		local off, v = A.flat(f.root.Position - g.root.Position), A.flat(g.root.AssemblyLinearVelocity)
		local seat = g.hum.SeatPart
		local horse = seat and seat.Parent and seat.Parent:GetAttribute("GallopSpeed") ~= nil
		if (horse or g.creature == B.boar or g.sprinting) and v.Magnitude >= B.speed and off.Magnitude > 0.05 and v.Unit:Dot(off.Unit) >= B.toward then
			s.bracedAt = t
			if horse then
				g.hum.Sit = false
				local weld = seat:FindFirstChild("SeatWeld")
				if weld then weld:Destroy() end
			end
			A.knock(g, -off.Unit, B.push)
			A.show(f.root.Position, "Spark", { target = g.char, id = "Braced" })
			return
		end
	end
end

-- F2, tab Fighter, row Body
function M.admin(player: Player, how: any): (boolean, string)
	local f = A and player.Character and A.of(player.Character)
	if not f or f.state == "dead" or f.state == "downed" then return false, "Stand up first." end
	local fear = require(ServerScriptService:WaitForChild("FearService")) :: any
	if how == "down" then A.FX.hurt(f, 1e5, nil, { Ill = "Fall" }) return true, "Down." end
	if how == "fear" then
		local near: Fighter? = nil
		A.FX.each(function(g: Fighter) if g ~= f and g.creature and (not near or (g.root.Position - f.root.Position).Magnitude < (near.root.Position - f.root.Position).Magnitude) then near = g end end)
		if near then fear.warn(f, near, 1.5, math.huge) return true, "Guard up within a second." end
		return fear.frighten(f, nil, 1.5), "No creature near: fear without a cause."
	end
	if how == "bright" or how == "dark" then fear.blind(f, how == "bright" and "Bright" or "Dark") return true, "Look." end
	if how == "fall" then A.FX.hurt(f, (require(ServerScriptService:WaitForChild("StaminaService")) :: any).fell(f, 60, false), nil, { Ill = "Fall" }) return true, "As after 60 studs." end
	return false, "Unknown."
end

function M.bind(api: any)
	A = api
	-- others don't see or hear a spell being charged by somebody who crouches; the sign that says how to answer it stays
	function A.quiet(f: Fighter): boolean return M.of(f) == "crouch" and has(f, "QuietCasting") end
end

function M.over(hooks: any): any
	local out = setmetatable({}, { __index = hooks })
	function out.tick(f: Fighter)
		hooks.tick(f)
		if not f.player then return end
		if M.of(f) == "carry" or M.of(f) == "carried" then return end
		if f.state == "downed" then
			if M.of(f) ~= "crawl" then M.set(f, has(f, "Crawl") and "crawl" or nil) end
			return
		end
		local s = kept[f]
		if not (s and s.stance) then return end
		if s.stance == "crawl" or over(f, s) then return M.set(f, nil) end
		if rests(s.stance) then rest(f, s) elseif f.blocking then braced(f, s) end
	end
	function out.speed(f: Fighter, speed: number): number
		speed = hooks.speed(f, speed)
		local stance = M.of(f)
		if rests(stance) then return 0 end
		return stance == "crouch" and not f.blocking and speed * N.Crouch.speed or speed
	end
	function out.regen(f: Fighter): number
		return hooks.regen(f) * (rests(M.of(f)) and has(f, "ShortRest") and N.ShortRest or 1)
	end
	function out.canSprint(f: Fighter): boolean
		if not hooks.canSprint(f) then return false end
		if M.of(f) and M.of(f) ~= "carry" then M.set(f, nil) end
		return true
	end
	function out.spawned(f: Fighter)
		hooks.spawned(f)
		kept[f] = nil
	end
	-- lying down with Crawl: the speed, and how long it lasts
	function out.crawl(f: Fighter): number return f.player and has(f, "Crawl") and N.Crawl.speed or 0 end
	function out.downTime(f: Fighter, seconds: number): number return f.player and has(f, "Crawl") and math.max(1, seconds - N.Crawl.sooner) or seconds end
	return out
end

return M

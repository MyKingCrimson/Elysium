--!strict
-- Purpose: the fallen: raising a group member by hand, carrying them away over the shoulder, and the cards about it (Broad Back, Where They Fell).
-- Dependencies: BodyConfig (Rescue), LowStances (Carried.at, when it is there), CampModels (flowers), StanceService (stances "carry" and "carried"), CardEffects (who has which card), AbilityService (handed in by bind).
-- Public API: bind(A), over(hooks) -> hooks, putDown(fighter), carriedBy(fighter) -> fighter?, admin(player). Prompts carry the tag Fallen; BodyClient shows them to the group only.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BODY = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any
local N, ON = BODY.Rescue, BODY.On
local MODELS = require(ServerScriptService:WaitForChild("CampModels")) :: any
local STANCE = require(ServerScriptService:WaitForChild("StanceService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any
type Dict = { [string]: any }
type Load = { by: Fighter, who: Fighter, weld: Weld, light: { [BasePart]: boolean } }

local M = {}
local A: any
local has = CARDS.has
local loads: { [Fighter]: Load } = {} -- by who carries
local carried: { [Fighter]: Load } = {} -- by who is carried
local fallen: { [Fighter]: { ProximityPrompt } } = {}
local raising: { [Fighter]: { who: Fighter, at: number } } = {}
local meadows: { { at: Vector3, till: number, by: Fighter, model: Model? } } = {} -- Where They Fell

local function up(f: Fighter?): boolean return f ~= nil and f.char.Parent ~= nil and f.state ~= "dead" and f.state ~= "downed" end
local function apart(f: Fighter, g: Fighter): number return (f.root.Position - g.root.Position).Magnitude end
function M.carriedBy(f: Fighter): Fighter? return carried[f] and carried[f].by or nil end

---------------------------------------------------------------------------
-- Where They Fell
---------------------------------------------------------------------------
local function among(f: Fighter): boolean
	for _, m in ipairs(meadows) do
		if m.till > A.now() and (m.at - f.root.Position).Magnitude <= N.Meadow.studs and (m.by == f or A.mates(m.by, f)) then return true end
	end
	return false
end
-- how long the key is held, for everybody who lies there now
local function pace()
	for g, prompts in pairs(fallen) do prompts[1].HoldDuration = N.Raise.time * (among(g) and N.Meadow.faster or 1) end
end
local function bloom(who: Fighter)
	local by: Fighter? = nil
	A.FX.each(function(g: Fighter) if not by and g.player and has(g, "WhereTheyFell") and (g == who or A.mates(g, who)) then by = g end end)
	if not by then return end
	local at = A.floor(who.root.Position)
	local m = { at = at, till = A.now() + N.Meadow.time, by = by, model = MODELS.meadow(at, N.Meadow.studs, N.Meadow.flowers) }
	table.insert(meadows, m)
	pace()
	A.later(N.Meadow.time, function()
		if m.model then m.model:Destroy() end
		local i = table.find(meadows, m)
		if i then table.remove(meadows, i) end
		pace()
	end)
end

---------------------------------------------------------------------------
-- Carrying
---------------------------------------------------------------------------
-- where on the back: the drawn clips know it better than the stand-in poses do, so their number wins once they are in the game
local place: { number }? = nil
local function onTheBack(): { number }
	if place then return place end
	local drawn = ReplicatedStorage:FindFirstChild("LowStances")
	local ok, clips = false, nil :: any
	if drawn then ok, clips = pcall(require, drawn :: any) end
	local at = ok and type(clips) == "table" and type(clips.Carried) == "table" and clips.Carried.at
	local found: { number } = if type(at) == "table" and #at == 3 then at else N.Carry.at
	place = found
	return found
end
-- whoever is carried weighs nothing and has no say: one body, moved by the one who walks
local function pickUp(f: Fighter, g: Fighter)
	local at = onTheBack()
	local OVER = CFrame.new(at[1], at[2], at[3]) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(-90), 0, 0)
	local weld = Instance.new("Weld")
	local light: { [BasePart]: boolean } = {}
	for _, p in ipairs(g.char:GetDescendants()) do
		if p:IsA("BasePart") then
			light[p] = p.Massless
			p.Massless = true
		end
	end
	local load: Load = { by = f, who = g, weld = weld, light = light }
	loads[f], carried[g] = load, load
	STANCE.set(g, "carried")
	STANCE.set(f, "carry")
	g.hum.PlatformStand = true
	f.root.RootPriority = 1
	weld.Name, weld.Part0, weld.Part1, weld.C0, weld.Parent = "Carry", f.root, g.root, OVER, f.root
	for _, prompt in ipairs(fallen[g] or {}) do prompt.Enabled = false end
	A.FX.speed(f)
end
function M.putDown(f: Fighter)
	local load = loads[f]
	if not load then return end
	local g = load.who
	loads[f], carried[g] = nil, nil
	load.weld:Destroy()
	for p, was in pairs(load.light) do if p.Parent then p.Massless = was end end
	if f.root.Parent then f.root.RootPriority = 0 end
	if STANCE.of(f) == "carry" then STANCE.set(f, nil) end
	if STANCE.of(g) == "carried" then STANCE.set(g, nil) end
	if not (g.char.Parent and g.root.Parent) then return end
	g.hum.PlatformStand = false
	if f.root.Parent then
		local ahead = f.root.Position + A.flat(f.root.CFrame.LookVector).Unit * N.Carry.ahead
		local at = A.wall(f.root.Position, ahead) and f.root.Position or ahead
		g.root.CFrame = f.root.CFrame.Rotation + at
		g.root.AssemblyLinearVelocity = Vector3.zero
	end
	if g.player then pcall(function() g.root:SetNetworkOwner(g.player) end) end
	for _, prompt in ipairs(fallen[g] or {}) do prompt.Enabled = true end
end

---------------------------------------------------------------------------
-- The two prompts on a body
---------------------------------------------------------------------------
local function helper(player: Player, g: Fighter): Fighter?
	local f = player.Character and A.of(player.Character)
	if not f or f == g or not up(f) or g.state ~= "downed" or carried[g] or loads[f] then return nil end
	if f.hum.Sit or f.char:GetAttribute("Swim") or apart(f, g) > N.Reach + 3 or not A.mates(f, g) then return nil end
	return f
end
local function stop(f: Fighter)
	if not raising[f] then return end
	raising[f] = nil
	if STANCE.of(f) == "crouch" then STANCE.set(f, nil) end
	if f.player then CARDS.send(f.player, "LetGo", {}) end
end
local function prompt(g: Fighter, name: string, key: Enum.KeyCode, pad: Enum.KeyCode, hold: number, row: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name, p.ActionText, p.ObjectText = name, name, g.player and (g.player:GetAttribute("CharacterName") or g.player.DisplayName) or "Training dummy"
	p.KeyboardKeyCode, p.GamepadKeyCode, p.HoldDuration = key, pad, hold
	p.MaxActivationDistance, p.RequiresLineOfSight, p.UIOffset = N.Reach, false, Vector2.new(0, row * 76)
	p.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	CollectionService:AddTag(p, "Fallen")
	p.Parent = g.root
	return p
end
local function lies(g: Fighter)
	local raise = prompt(g, "Raise", Enum.KeyCode.E, Enum.KeyCode.ButtonX, N.Raise.time * (among(g) and N.Meadow.faster or 1), 0)
	local carry = prompt(g, "Carry", Enum.KeyCode.G, Enum.KeyCode.ButtonY, N.Carry.hold, 1)
	fallen[g] = { raise, carry }
	raise.PromptButtonHoldBegan:Connect(function(player: Player)
		local f = helper(player, g)
		if not f then return end
		raising[f] = { who = g, at = A.now() }
		STANCE.set(f, "crouch")
	end)
	raise.PromptButtonHoldEnded:Connect(function(player: Player)
		local f = player.Character and A.of(player.Character)
		-- the end of the hold and its success arrive together: let the success be heard first
		task.defer(function() if f and raising[f] and raising[f].who == g then stop(f) end end)
	end)
	raise.Triggered:Connect(function(player: Player)
		local f = helper(player, g)
		local work = f and raising[f]
		if not f or not work or work.who ~= g or A.now() - work.at < raise.HoldDuration * N.Raise.trust then return end
		stop(f)
		A.FX.raise(g, g.hum.MaxHealth * N.Raise.health)
		A.show(g.root.Position, "Spark", { target = g.char, id = "GetUp" })
	end)
	carry.Triggered:Connect(function(player: Player)
		local f = helper(player, g)
		if f and f.state == "idle" and not f.blocking and not f.atk then
			stop(f)
			pickUp(f, g)
		end
	end)
end
local function rises(g: Fighter)
	local load = carried[g]
	if load then M.putDown(load.by) end
	for _, p in ipairs(fallen[g] or {}) do p:Destroy() end
	fallen[g] = nil
end

---------------------------------------------------------------------------
function M.bind(api: any) A = api end

function M.over(hooks: any): any
	local out = setmetatable({}, { __index = hooks })
	function out.tick(f: Fighter)
		hooks.tick(f)
		local down = f.state == "downed" and ON.fallen == 1
		if down and not fallen[f] then
			bloom(f)
			lies(f)
		elseif not down and fallen[f] then
			rises(f)
		end
		if loads[f] and (f.state ~= "idle" or f.atk or f.dash or f.blocking or f.hum.Sit or f.char:GetAttribute("Swim") or f.char:GetAttribute("Traverse") or not loads[f].who.char.Parent or not A.mates(f, loads[f].who)) then M.putDown(f) end
		local work = raising[f]
		if work and (not up(f) or work.who.state ~= "downed" or carried[work.who] or f.atk or f.dash or f.blocking or apart(f, work.who) > N.Reach + 3) then stop(f) end
		if #meadows > 0 and not down and among(f) then A.mod(f, "WhereTheyFell", 0.3, { good = true, steady = true }) end
	end
	-- a blow breaks off the raising, and makes the one who carries let go
	function out.damaged(f: Fighter, by: Fighter?, before: number, after: number)
		hooks.damaged(f, by, before, after)
		if raising[f] and after < before and by and by ~= f then stop(f) end
	end
	function out.speed(f: Fighter, speed: number): number
		speed = hooks.speed(f, speed)
		return loads[f] and not has(f, "BroadBack") and speed * N.Carry.speed or speed
	end
	function out.canSprint(f: Fighter): boolean
		if loads[f] and not has(f, "BroadBack") then return false end
		return hooks.canSprint(f)
	end
	function out.spawned(f: Fighter)
		hooks.spawned(f)
		-- bodies that left the world take their prompts, loads and work with them
		for g in pairs(fallen) do if not g.char.Parent then rises(g) end end
		for g in pairs(loads) do if not g.char.Parent then M.putDown(g) end end
		for g in pairs(raising) do if not g.char.Parent then raising[g] = nil end end
	end
	return out
end

-- F2, tab Fighter, row Fallen: the nearest of your group goes down
function M.admin(player: Player): (boolean, string)
	local f = A and player.Character and A.of(player.Character)
	local best: Fighter? = nil
	if f then
		A.FX.each(function(g: Fighter) if g ~= f and not g.creature and up(g) and A.mates(f, g) and (not best or apart(f, g) < apart(f, best)) then best = g end end)
	end
	if not best then return false, "Group, Joins first, beside a training dummy." end
	A.FX.hurt(best, 1e5, nil, { Ill = "Fall" })
	return true, "Down. Hold E to raise, G to carry, C to put down."
end

return M

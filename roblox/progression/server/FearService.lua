--!strict
-- Purpose: fear (the great creatures frighten whoever they see first) and blinding (fully charged bright or dark spells), with the cards about them: No Name for It, Hard Stare Back, Steady Company, Eyes Front, Night Eyes.
-- Dependencies: BodyConfig, CardEffects, AbilityService (handed in by bind), the character's Lantern light and the player attribute InCave. BodyClient shows it.
-- Public API: bind(A), over(hooks) -> hooks, around(model, studs, seconds) -> how many were warned (a roar), warn(fighter, by, seconds, studs) (a warning, then the fear), frighten(fighter, by, seconds) -> boolean, blind(fighter, "Bright" | "Dark"). Any creature of another thread may call warn.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local B = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any
local N, BLIND = B.Fear, B.Blind
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any
type Dict = { [string]: any }

local M = {}
local A: any
local has = CARDS.has
local kept: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any
local function stateOf(f: Fighter): Dict
	local s = kept[f]
	if not s then
		s = { lookAt = 0, met = setmetatable({}, { __mode = "k" }) }
		kept[f] = s
	end
	return s
end
local function up(f: Fighter): boolean return f.state ~= "dead" and f.state ~= "downed" and f.hum.Health > 0 end

-- in a cave or outside at night, with nobody's light in the own hand
local function dark(f: Fighter): boolean
	local hour = Lighting.ClockTime
	local night = hour > BLIND.Night[1] or hour < BLIND.Night[2]
	if not (night or f.player and f.player:GetAttribute("InCave")) then return false end
	if A.lit and A.lit(f.root.Position) then return false end -- a campfire
	local light = f.char:FindFirstChildWhichIsA("PointLight", true)
	return not (light and light.Enabled)
end

-- how long a fear of so many seconds holds f. 0: not at all
local function lasts(f: Fighter, seconds: number): number
	if A.any(f, "sturdy") then return 0 end
	seconds = CARDS.fearFor(f, seconds) * (f.char:GetAttribute("SkillStunMul") or 1)
	if dark(f) then seconds *= N.Dark end
	for _, g in ipairs(A.friends(f, N.Company.studs)) do
		if g ~= f and A.mates(f, g) and has(g, "SteadyCompany") then return seconds * (1 - N.Company.less) end
	end
	return seconds
end

function M.frighten(f: Fighter, by: Fighter?, seconds: number): boolean
	if not up(f) then return false end
	seconds = lasts(f, seconds)
	if seconds <= 0 then return false end
	local calm = has(f, "NoNameForIt")
	A.mod(f, "Fear", seconds, {
		bad = true, by = by, speed = calm and 1 - N.Slow or N.Run, noGuard = not calm or nil, attr = "Afraid", value = calm and "slow" or "run",
		ends = function()
			if by and by.char.Parent and up(by) and up(f) and has(f, "HardStareBack") then A.mod(by, "StareBack", N.StareBack.time, { bad = true, by = f, speed = 1 - N.StareBack.slow }) end
		end,
	})
	if not A.has(f, "Fear") then return false end
	if not calm and by and f.player then CARDS.send(f.player, "Flee", { from = by.root.Position, time = seconds }) end
	return true
end

-- the warning, then the fear, unless the guard is up at that moment
function M.warn(f: Fighter, by: Fighter, seconds: number, studs: number)
	if f.player then CARDS.send(f.player, "Dread", { time = N.Warn }) end
	A.later(N.Warn, function()
		if not (f.char.Parent and by.char.Parent and up(f) and up(by)) or (f.root.Position - by.root.Position).Magnitude > studs * 1.3 then return end
		if f.blocking or f.state == "parry" then
			if f.player then CARDS.send(f.player, "Firm", {}) end
			return
		end
		M.frighten(f, by, seconds)
	end)
end

-- a creature's roar: everybody within studs whom it can see is warned, each at most once in N.Again seconds by the same creature
function M.around(model: Model, studs: number, seconds: number): number
	local by = A and A.of(model)
	if not by or not up(by) then return 0 end
	local n = 0
	A.FX.each(function(f: Fighter)
		if f == by or not f.player or not up(f) or (f.root.Position - by.root.Position).Magnitude > studs then return end
		local met = stateOf(f).met
		if A.now() < (met[by] or 0) or not A.sees(by, f) then return end
		met[by] = A.now() + N.Again
		n += 1
		M.warn(f, by, seconds, studs)
	end)
	return n
end

local function look(f: Fighter, s: Dict)
	A.FX.each(function(g: Fighter)
		local who = g.creature and N.Who[g.creature]
		if not who or g == f or not up(g) then return end
		if (g.root.Position - f.root.Position).Magnitude > who.studs or A.now() < (s.met[g] or 0) then return end
		if not A.sees(g, f) then return end
		s.met[g] = A.now() + N.Again
		M.warn(f, g, who.time, who.studs)
	end)
end

---------------------------------------------------------------------------
-- Blinding. The picture is the client's; the server says when and how long
---------------------------------------------------------------------------
function M.blind(f: Fighter, kind: string)
	if not f.player or not up(f) or has(f, "EyesFront") then return end
	local time = BLIND.Time * (kind == "Bright" and has(f, "NightEyes") and BLIND.NightEyes or 1)
	A.mod(f, "Blind", time, { bad = true, attr = "Blind", value = kind })
	if A.has(f, "Blind") then CARDS.send(f.player, "Blind", { kind = kind, time = time }) end
end

function M.bind(api: any)
	A = api
	local blow = A.blow
	function A.blow(c: Dict, g: Fighter, o: Dict): any
		local kind = c.full and c.def.magic and (BLIND.Bright[c.def.group] and "Bright" or BLIND.Dark[c.def.group] and "Dark") or nil
		if not kind or o.back then return blow(c, g, o) end
		o = table.clone(o)
		local done = o.done
		o.done = function(target: Fighter, what: string)
			if done then done(target, what) end
			if what == "hit" and not A.gentle(c.f, target) then M.blind(target, kind) end
		end
		return blow(c, g, o)
	end
end

function M.over(hooks: any): any
	local out = setmetatable({}, { __index = hooks })
	function out.tick(f: Fighter)
		hooks.tick(f)
		if not f.player or not up(f) then return end
		local s, t = stateOf(f), A.now()
		if t < s.lookAt then return end
		s.lookAt = t + N.Look
		look(f, s)
	end
	return out
end

return M

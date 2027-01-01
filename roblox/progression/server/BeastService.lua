--!strict
-- Purpose: weaknesses of creatures: what they do to the damage, and the cards that read them or use them (Read the Beast, Lecture, Miner's Arm).
-- Dependencies: BeastLore, CreatureData and SkillConfig (names), AbilityDeck (the school of a spell), CardEffects, AbilityService (handed in by bind).
-- Public API: bind(A), over(hooks) -> hooks, admin(player). Tells CardClient "Beast".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Progression = ReplicatedStorage:WaitForChild("Progression")

local L = require(Progression:WaitForChild("BeastLore")) :: any
local Deck = require(Progression:WaitForChild("AbilityDeck")) :: any
local SCHOOLS = (require(Progression:WaitForChild("ProgressionConfig")) :: any).Abilities.Schools
local K = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillConfig")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

local ON = (require(Progression:WaitForChild("BodyConfig")) :: any).On

type Fighter = any
type Looking = { at: Fighter?, since: number, seen: number, next: number }

local M = {}
local A: any
local has = CARDS.has
local looks: { [Fighter]: Looking } = setmetatable({}, { __mode = "k" }) :: any
local lessons: { [Fighter]: { [Fighter]: number } } = setmetatable({}, { __mode = "k" }) :: any -- creature -> who taught it -> until when

local function kindOf(id: string): any
	local data = ReplicatedStorage:FindFirstChild("CreatureData")
	return data and (require(data) :: any).Kinds[id] or nil
end
local function row(id: string): any return kindOf(id) or K.Creatures[id] end
local function nameOf(id: string): string
	local def = row(id)
	return def and def.name or id
end
local function tell(f: Fighter, g: Fighter, seconds: number)
	local b = L.of(g.creature)
	CARDS.tell(f, "Beast", { char = g.char, name = nameOf(g.creature), weak = b and b.weak or {}, resists = b and b.resists or {}, time = seconds })
end

-- the creature somebody faces, in the open
local function faced(f: Fighter): Fighter?
	local best: Fighter? = nil
	local most = L.Look.dot
	local look = A.flat(f.root.CFrame.LookVector)
	A.FX.each(function(g: Fighter)
		if not g.creature or not A.alive(g) then return end
		local off = A.flat(g.root.Position - f.root.Position)
		local def = kindOf(g.creature)
		if off.Magnitude > L.Look.studs + (def and def.wide or 0) / 2 or off.Magnitude < 0.1 then return end
		local dot = look.Unit:Dot(off.Unit)
		if dot >= most and not A.wall(f.root.Position, g.root.Position) then best, most = g, dot end
	end)
	return best
end
local function found(f: Fighter, g: Fighter)
	if not has(f, "Lecture") then return tell(f, g, L.Look.known) end
	local list = lessons[g] or {}
	lessons[g] = list
	list[f] = A.now() + L.Lecture.time
	tell(f, g, L.Lecture.time)
	A.FX.each(function(m: Fighter) if m.player and A.mates(f, m) then tell(m, g, L.Lecture.time) end end)
end
local function look(f: Fighter)
	local t = A.now()
	local s = looks[f]
	if not s then
		s = { at = nil, since = t, seen = t, next = t }
		looks[f] = s
	end
	if t < s.next then return end
	s.next = t + L.Look.every
	local g = faced(f)
	if g and g == s.at then
		s.seen = t
		if t - s.since >= L.Look.time then
			s.since = t
			found(f, g)
		end
	elseif g and s.at ~= g and (s.at == nil or t - s.seen > L.Look.lapse) or not g and t - s.seen > L.Look.lapse then
		s.at, s.since, s.seen = g, t, t
	end
end
local function taught(by: Fighter, g: Fighter): boolean
	for who, till in pairs(lessons[g] or {}) do
		if till > A.now() and (who == by or A.mates(who, by)) then return true end
	end
	return false
end

function M.bind(api: any) A = api end
function M.over(hooks: any): any
	local out = setmetatable({}, { __index = hooks })
	function out.tick(f: Fighter)
		hooks.tick(f)
		if ON.weakness == 1 and f.player and (has(f, "ReadTheBeast") or has(f, "Lecture")) and A.alive(f) then look(f) end
	end
	function out.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
		amount = hooks.damage(f, amount, by, atk, a, blocking)
		if ON.weakness ~= 1 or not (f.creature and by and by.player and a) then return amount end
		local def = a.ability and Deck.ById[a.ability]
		local school = def and SCHOOLS[def.group] and def.group or nil
		amount *= L.mul(f.creature, not (def and def.magic) and A.classOf(by) or nil, school)
		if taught(by, f) then amount *= 1 + L.Lecture.more end
		local b = L.of(f.creature)
		if b and b.stone and has(by, "MinersArm") then amount *= 1 + L.Stone end
		return amount
	end
	return out
end

-- F2, tab Fighter, row Creature: what the nearest one is weak to
function M.admin(player: Player): (boolean, string)
	local f = A and player.Character and A.of(player.Character)
	local best: Fighter? = nil
	if f then
		A.FX.each(function(g: Fighter) if g.creature and A.alive(g) and (not best or (g.root.Position - f.root.Position).Magnitude < (best.root.Position - f.root.Position).Magnitude) then best = g end end)
	end
	if not (f and best) then return false, "No creature near." end
	tell(f, best, L.Look.known)
	local b = L.of(best.creature)
	return true, ("%s: weak to %s."):format(nameOf(best.creature), L.line(b and b.weak))
end

return M

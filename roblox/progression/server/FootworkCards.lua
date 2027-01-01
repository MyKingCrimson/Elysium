--!strict
-- Purpose: ten cards about weight, cover and care: Follow the Weight, Dust Cloud, Wind-Up, Let Them Flinch, Half-Sword, Tower and Gate, Slip Away, Gone, Needlework (Loyal Horse lives in MountServer).
-- Dependencies: BodyConfig (Footwork), GearConfig (armour), CardEffects, FearService (dust in the eyes), AbilityService (handed in by bind).
-- Public API: bind(A), over(hooks) -> hooks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Progression = ReplicatedStorage:WaitForChild("Progression")

local N = (require(Progression:WaitForChild("BodyConfig")) :: any).Footwork
local G = require(Progression:WaitForChild("GearConfig")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any
local FEAR = require(ServerScriptService:WaitForChild("FearService")) :: any

type Fighter = any
type State = { atk: any, judged: any, raised: any, foes: { [Fighter]: boolean }, dash: any, slip: { at: number, foe: Fighter }?, dustAt: number, slipAt: number, goneAt: number }

local M = {}
local A: any
local has = CARDS.has
local kept: { [Fighter]: State } = setmetatable({}, { __mode = "k" }) :: any
local function stateOf(f: Fighter): State
	local s = kept[f]
	if not s then
		s = { foes = {}, dustAt = -math.huge, slipAt = -math.huge, goneAt = -math.huge } :: any
		kept[f] = s
	end
	return s
end
local function armed(f: Fighter, id: string, class: string): boolean return has(f, id) and A.classOf(f) == class end
local function gain(f: Fighter, amount: number) f.resolve = math.min(f.char:GetAttribute("MaxResolve") or 100, f.resolve + amount) end
local function heavy(a: any): boolean return a ~= nil and a.kind == "heavy" and not a.ability end

-- a heavy blow that came down on nothing
local function missed(f: Fighter, s: State)
	if armed(f, "FollowTheWeight", "Heavy") then gain(f, N.Weight) end
	if armed(f, "DustCloud", "Heavy") and A.now() - s.dustAt >= N.Dust.wait then
		s.dustAt = A.now()
		A.show(f.root.Position, "Smoke", { at = f.root.Position, radius = N.Dust.studs, time = N.Dust.time })
		for _, g in ipairs(A.near(f, f.root.Position, N.Dust.studs)) do if not A.gentle(f, g) then FEAR.blind(g, "Dark") end end
	end
end

-- the raised blow: who dodges or guards too early pays for it
local function tempt(f: Fighter, s: State)
	local a = f.atk
	local up = a ~= nil and a.charging == true and a or nil
	if up ~= s.raised then
		s.raised = up
		table.clear(s.foes)
		if has(f, "WindUp") then A.FX.speed(f) end
		if up and armed(f, "LetThemFlinch", "Heavy") then for _, g in ipairs(A.near(f, f.root.Position, N.Flinch.studs)) do s.foes[g] = g.blocking == true or g.dash ~= nil end end
		return
	end
	if not up or up.flinched or not armed(f, "LetThemFlinch", "Heavy") then return end
	for _, g in ipairs(A.near(f, f.root.Position, N.Flinch.studs)) do
		local busy = g.blocking == true or g.dash ~= nil
		if busy and s.foes[g] == false then
			up.flinched = true
			A.show(f.root.Position, "Spark", { target = f.char, id = "LetThemFlinch" })
			return
		end
		s.foes[g] = busy
	end
end

-- Slip Away: whoever watched you at the start of the dodge has lost you at its end
local function watcher(f: Fighter): Fighter?
	local last = CARDS.lastFoe(f)
	if last and A.alive(last) and (last.root.Position - f.root.Position).Magnitude <= N.Slip.studs and A.sees(last, f) then return last end
	local best: Fighter? = nil
	local least = N.Slip.studs
	for _, g in ipairs(A.near(f, f.root.Position, N.Slip.studs)) do
		local far = (g.root.Position - f.root.Position).Magnitude
		if far <= least and not A.mates(f, g) and A.sees(g, f) then best, least = g, far end
	end
	return best
end
local function hidden(f: Fighter, by: Fighter): boolean
	if not A.sees(by, f) then return true end
	local from = by.root.Position
	local way = A.flat(f.root.Position - from)
	if way.Magnitude < 1 then return false end
	local found = false
	A.FX.each(function(g: Fighter)
		if g == f or g == by or not A.alive(g) then return end
		local off = A.flat(g.root.Position - from)
		local along = off:Dot(way.Unit)
		if along > 1 and along < way.Magnitude - 1 and (off - way.Unit * along).Magnitude <= N.Slip.wide then found = true end
	end)
	return found
end
local function slip(f: Fighter, s: State)
	local t = A.now()
	if f.dash ~= s.dash then
		s.dash = f.dash
		if f.dash and t - s.slipAt >= N.Slip.wait then
			local by = watcher(f)
			s.slip = by and { at = t + N.Slip.after, foe = by } or nil
		end
	end
	local w = s.slip
	if not w or t < w.at then return end
	s.slip = nil
	if not A.alive(w.foe) or not hidden(f, w.foe) then return end
	s.slipAt = t
	gain(f, N.Slip.stamina)
	if has(f, "Gone") and t - s.goneAt >= N.Gone.wait then
		s.goneAt = t
		A.mod(f, "Gone", N.Gone.time, { good = true, veil = 0, attr = "Veil", value = 0 })
	end
end

function M.bind(api: any)
	A = api
	-- Needlework: a bandage on yourself also helps the friend who needs it most
	function CARDS.bandaged(f: Fighter, amount: number)
		if not has(f, "Needlework") then return end
		local best: Fighter? = nil
		local least = 1
		for _, g in ipairs(A.friends(f, N.Needle.studs)) do
			local share = g.hum.Health / g.hum.MaxHealth
			if g ~= f and A.mates(f, g) and share < least then best, least = g, share end
		end
		if best then best.hum.Health = math.min(best.hum.MaxHealth, best.hum.Health + amount * N.Needle.share) end
	end
end
function M.over(hooks: any): any
	local o = setmetatable({}, { __index = hooks })
	function o.tick(f: Fighter)
		hooks.tick(f)
		if not f.player and not f.cards then return end
		local s = stateOf(f)
		if f.state == "recovery" and heavy(f.atk) and s.judged ~= f.atk then
			s.judged = f.atk
			if next(f.atk.hits) == nil then missed(f, s) end
		end
		if s.raised or f.atk and f.atk.charging then tempt(f, s) end
		if s.slip or f.dash ~= s.dash then
			if has(f, "SlipAway") then slip(f, s) else s.dash, s.slip = f.dash, nil end
		end
	end
	function o.speed(f: Fighter, speed: number): number
		speed = hooks.speed(f, speed)
		return f.atk and f.atk.charging and not f.atk.freed and armed(f, "WindUp", "Heavy") and speed / N.AttackMove or speed
	end
	function o.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
		amount = hooks.damage(f, amount, by, atk, a, blocking)
		if not by or by == f or not heavy(a) then return amount end
		if a.flinched then amount *= 1 + N.Flinch.more end
		if armed(by, "HalfSword", "Medium") then
			-- give back a fifth of what the armour took
			local stops = G.guard(f.char:GetAttribute("GearArmor") or 0)
			amount *= (1 - stops * (1 - N.Half.less)) / (1 - stops)
		end
		return amount
	end
	function o.poise(f: Fighter, amount: number, by: Fighter, a: any, blocking: boolean?): number
		amount = hooks.poise(f, amount, by, a, blocking)
		if heavy(a) and armed(by, "HalfSword", "Medium") then amount *= 1 - N.Half.poise end
		if blocking and a.ability and a.magic and armed(f, "TowerAndGate", "Heavy") then amount *= 1 - N.Gate end
		return amount
	end
	return o
end

return M

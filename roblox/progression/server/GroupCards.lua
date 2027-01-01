--!strict
-- Purpose: groups of players in a fight: how much friends hurt each other, and the perk cards that need a group.
-- Dependencies: GroupService (who belongs together), AbilityService (its helpers, handed in), CardDeeds (the card key), CardEffects (who has which card), LimbService (Shared Burden).
-- Public API: require(GroupCards)(AbilityService, CardDeeds) -> { over(hooks) -> hooks, mates(f, studs?) }. CombatServer asks over() for gentle(f, by), groupShare(f, by) and poiseRegen(f) besides the hooks it already knew.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GROUPS = require(ServerScriptService:WaitForChild("GroupService")) :: any
local LIMB = require(ReplicatedStorage:WaitForChild("LimbData")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any
type Dict = { [any]: any }

-- the numbers of these cards. One that a card's text names must be the same here (tests compare them)
local N = {
	Look = 0.5, -- seconds between two looks at who is near
	NeverAlone = { studs = 25, more = 0.15 }, BadCompany = 8, LastOneUp = 0.15, LoneWolf = { studs = 60, share = 0.04 },
	BattleCry = { studs = 20, stamina = 20 }, PointThemOut = { studs = 80, aim = 0.8, time = 10 },
	TradingPlaces = { ahead = 3.5, side = 2, every = 15 },
	BehindYou = { studs = 30, back = -0.35, rest = 8 }, -- back: how far behind counts (dot); rest: seconds between two warnings for the same friend
	SharedBurden = 15, InOneVoice = { within = 1, share = 0.5 },
	UpYouGo = { reach = 6, aim = 0.3, high = 14, spare = 1.5, studs = 5, wait = 0.3 }, -- spare: studs above the ledge; then studs forward, once they are this many seconds in the air
}

return function(A: any, CDEEDS: any): any
	local M: Dict = { N = N }
	local has = CARDS.has
	local function key(f: Fighter): any return f.player or f.char end
	local function friends(f: Fighter, g: Fighter): boolean return GROUPS.mates(key(f), key(g)) end
	local function share(by: Fighter?, f: Fighter): number return by and GROUPS.share(key(by), key(f)) or 1 end
	-- a friend whose blows count for less: they hurt and make you flinch, nothing more
	local function gentle(f: Fighter, g: Fighter): boolean return share(f, g) < 1 end
	A.mates, A.gentle = friends, gentle
	function CARDS.share(by: any, target: any): number -- both characters (LimbService)
		local f, g = by and A.of(by), target and A.of(target)
		return f and g and share(f, g) or 1
	end

	local kept: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any
	local function of(f: Fighter): Dict
		local s = kept[f]
		if not s then
			s = {}
			kept[f] = s
		end
		return s
	end
	local function up(f: Fighter): boolean return f.state ~= "downed" and f.state ~= "dead" and f.hum.Health > 0 end
	local function apart(f: Fighter, g: Fighter): number return (f.root.Position - g.root.Position).Magnitude end
	-- the others of the group who are in the world, lying down or not
	local function all(f: Fighter): { Fighter }
		local out = {}
		if GROUPS.size(key(f)) > 1 then A.FX.each(function(g: Fighter) if friends(f, g) then table.insert(out, g) end end) end
		return out
	end
	local function near(f: Fighter, studs: number): { Fighter }
		local out = {}
		for _, g in ipairs(all(f)) do if up(g) and apart(f, g) <= studs then table.insert(out, g) end end
		return out
	end
	function M.mates(f: Fighter, studs: number?): { Fighter } return studs and near(f, studs) or all(f) end

	-- g is seen through walls by `viewer` for some seconds, because of this card
	local function reveal(viewer: Fighter, card: string, g: Fighter, seconds: number)
		local s = of(viewer)
		s.seen = s.seen or {}
		local list = s.seen[card] or {}
		s.seen[card] = list
		list[g.char] = A.now() + seconds
		local function send()
			local chars = {}
			for char, till in pairs(list) do
				if till > A.now() + 0.01 and char.Parent then table.insert(chars, char) else list[char] = nil end
			end
			CARDS.tell(viewer, "See", { what = card, list = chars })
		end
		send()
		A.later(seconds, send)
	end

	-------------------------------------------------------------------------
	-- With the card key
	-------------------------------------------------------------------------
	local KEYED = CDEEDS.Keyed
	local function say(f: Fighter, words: string): boolean
		A.FX.say(f, words)
		return false
	end
	KEYED.BattleCry = function(f: Fighter): boolean
		local list = near(f, N.BattleCry.studs)
		table.insert(list, f)
		for _, g in ipairs(list) do
			A.gain(g, "stamina", N.BattleCry.stamina)
			A.show(g.root.Position, "Spark", { target = g.char, id = "BattleCry" })
		end
		return true
	end
	KEYED.PointThemOut = function(f: Fighter, dir: Vector3): boolean
		local n = N.PointThemOut
		local g = A.aimed(f, dir, n.studs, n.aim)
		if not g then return say(f, "Nobody there.") end
		reveal(f, "PointThemOut", g, n.time)
		for _, m in ipairs(all(f)) do reveal(m, "PointThemOut", g, n.time) end
		return true
	end
	KEYED.UpYouGo = function(f: Fighter, dir: Vector3): boolean
		local n = N.UpYouGo
		local best, far = nil, n.reach
		for _, g in ipairs(near(f, n.reach)) do
			local off = A.flat(g.root.Position - f.root.Position)
			if g.state == "idle" and not g.hum.Sit and (off.Magnitude < 1 or off.Unit:Dot(dir) >= n.aim) and apart(f, g) <= far then best, far = g, apart(f, g) end
		end
		if not best then return say(f, "Nobody of your group stands before you.") end
		A.FX.motion(f, "Heavy", 0.2)
		A.toss(best, dir, 0, math.sqrt(2 * workspace.Gravity * (n.high + n.spare)))
		A.later(n.wait, function() if A.alive(best) then A.toss(best, dir, n.studs, 0) end end)
		return true
	end

	-------------------------------------------------------------------------
	-- By themselves
	-------------------------------------------------------------------------
	-- Shared Burden: somebody close takes the wound. Never handed on a second time
	local taking = false
	function CARDS.burden(f: Fighter, limb: string): boolean
		if taking then return false end
		for _, g in ipairs(near(f, N.SharedBurden)) do
			local s = CARDS.stateOf(g)
			if has(g, "SharedBurden") and not s.fight.burden then
				s.fight.burden, s.last = true, A.now()
				local LIMBS = require(ServerScriptService:WaitForChild("LimbService")) :: any
				local wound = LIMB.CFG.Wound -- limb wounds (PR 53) begin above zero
				local own = LIMBS.get(g.char)
				local hp = own and own[limb] and own[limb].hp or 100
				taking = true
				local ok, err = pcall(LIMBS.damage, g.char, limb, math.max(0, hp - (wound and wound.At or 0)))
				taking = false
				if not ok then warn("[GroupCards] " .. tostring(err)) return false end
				A.show(g.root.Position, "Spark", { target = g.char, id = "SharedBurden" })
				return true
			end
		end
		return false
	end

	-- In One Voice: the same spell from two friends, nearly together
	local voices: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any
	function A.voice(c: Dict)
		local f, n = c.f, N.InOneVoice
		voices[f] = { c = c, at = A.now() }
		for _, g in ipairs(all(f)) do
			local v = voices[g]
			if v and not v.done and v.c.id == c.id and A.now() - v.at <= n.within and (has(f, "InOneVoice") or has(g, "InOneVoice")) then
				v.done, voices[f].done = true, true
				for _, x in ipairs({ c, v.c }) do
					local back = (x.paid or 0) * n.share
					x.paid = (x.paid or 0) - back
					A.gain(x.f, "mana", back)
					A.show(x.f.root.Position, "Spark", { target = x.f.char, id = c.id })
				end
				return
			end
		end
	end

	local function enemy(g: Fighter): boolean
		if g.player then return g.weapon ~= "Fists" or g.state == "casting" end
		return CARDS.wild(g)
	end
	-- Behind You: an enemy steps behind a friend
	local function watchBacks(f: Fighter, s: Dict, t: number)
		s.backs = s.backs or setmetatable({}, { __mode = "k" })
		for _, m in ipairs(all(f)) do
			if up(m) then
				local b = s.backs[m] or { who = setmetatable({}, { __mode = "k" }), at = -math.huge }
				s.backs[m] = b
				local new = false
				A.FX.each(function(g: Fighter)
					local off = A.flat(g.root.Position - m.root.Position)
					local behind = g ~= f and g ~= m and up(g) and apart(m, g) <= N.BehindYou.studs and off.Magnitude > 0.1 and off.Unit:Dot(m.root.CFrame.LookVector) < N.BehindYou.back
						and A.FX.foe(f, g) and not friends(f, g) and enemy(g)
					if behind and not b.who[g] then new = true end
					b.who[g] = behind or nil
				end)
				if new and t - b.at >= N.BehindYou.rest then
					b.at = t
					CARDS.tell(f, "Behind", { char = m.char })
					CARDS.tell(m, "Behind", {})
				end
			end
		end
	end
	-- Trading Places: a dodge through a friend
	local function trade(f: Fighter, s: Dict, t: number)
		local n, d = N.TradingPlaces, f.dash
		for _, g in ipairs(near(f, n.ahead + 2)) do
			local off = A.flat(g.root.Position - f.root.Position)
			local along = off:Dot(d.dir)
			if along > 0 and along <= n.ahead and (off - d.dir * along).Magnitude <= n.side and not g.hum.Sit and not g.char:GetAttribute("Swim") then
				s.tradeAt = t + n.every
				local mine, theirs = f.root.Position, g.root.Position
				local look = g.root.CFrame.LookVector
				d.from = theirs -- CombatServer measures the dodge from here
				A.place(f, theirs, theirs + d.dir)
				A.place(g, mine, mine + look)
				return
			end
		end
	end

	local stepAt = 0
	local function tick(f: Fighter)
		local t = A.now()
		if t >= stepAt then
			stepAt = t + 1
			GROUPS.step()
		end
		local s = kept[f]
		if GROUPS.size(key(f)) < 2 then
			if s then s.calm = nil end
			return
		end
		s = s or of(f)
		if not up(f) then return end
		if f.dash and t >= (s.tradeAt or 0) and has(f, "TradingPlaces") then trade(f, s, t) end
		if t < (s.lookAt or 0) then return end
		s.lookAt = t + N.Look
		local own, calm = has(f, "NeverAlone"), false
		for _, g in ipairs(near(f, N.NeverAlone.studs)) do calm = calm or own or has(g, "NeverAlone") end
		s.calm = calm
		if has(f, "BehindYou") then watchBacks(f, s, t) end
	end

	function M.over(hooks: any): any
		local out = setmetatable({}, { __index = hooks })
		function out.gentle(f: Fighter, by: Fighter): boolean return gentle(by, f) end
		function out.groupShare(f: Fighter, by: Fighter?): number return share(by, f) end
		function out.poiseRegen(f: Fighter): number return kept[f] and kept[f].calm and 1 + N.NeverAlone.more or 1 end
		function out.tick(f: Fighter)
			hooks.tick(f)
			tick(f)
		end
		function out.poise(f: Fighter, amount: number, by: Fighter, a: any, blocking: boolean?): number
			return hooks.poise(f, amount, by, a, blocking) * share(by, f)
		end
		function out.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
			amount = hooks.damage(f, amount, by, atk, a, blocking)
			if by and by ~= f and has(by, "LoneWolf") then amount *= 1 + (#near(by, N.LoneWolf.studs) > 0 and -N.LoneWolf.share or N.LoneWolf.share) end
			if GROUPS.size(key(f)) > 1 and has(f, "LastOneUp") then
				local last = true
				for _, g in ipairs(all(f)) do last = last and not up(g) end
				if last then amount *= 1 - N.LastOneUp end
			end
			return amount
		end
		-- what cards do to whoever is hit, they do not do to a friend
		function out.hit(f: Fighter, by: Fighter, a: any, broke: any)
			if not gentle(by, f) then hooks.hit(f, by, a, broke) end
		end
		function out.beaten(f: Fighter, by: Fighter?, a: any)
			hooks.beaten(f, by, a)
			if not by or by == f or friends(f, by) then return end
			local list, holder = all(f), false
			for _, g in ipairs(list) do holder = holder or has(g, "BadCompany") end
			if not holder then return end
			table.insert(list, f)
			for _, g in ipairs(list) do reveal(g, "BadCompany", by, N.BadCompany) end
		end
		return out
	end
	return M
end

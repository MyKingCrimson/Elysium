-- Elysium: Card deeds installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[Card deedsInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ServerScriptService.CardDeeds', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the perk cards you use yourself (the card key) and the ones that need an ability's tools: throwing, holding, marking, storing a spell. Cards that only change numbers live in CardEffects.
-- Dependencies: AbilityService (its helpers, handed in), CardEffects (who has which card), ProgressionService (what a card keeps for good), ProgressionConfig.Perks.Keyed; GameServer's hooks CountItem and TakeItem.
-- Public API: require(CardDeeds)(AbilityService) -> { over(hooks) -> hooks, use(f, id, aim), Keyed = { [id] = fn }, swapSeal(f, c, id), slipped(f, id), friendOf(f) }.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local C = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")) :: any
local Deck = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("AbilityDeck")) :: any
local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any
type Dict = { [any]: any }

-- the numbers of these cards. One that a card's text names must be the same here (tests compare them)
local N = {
	FlightSpeed = 70, FlightLeast = 0.35, FlightMost = 0.6, ThrowAim = 0.8, -- studs a second; seconds a thrown thing can be seen coming; how straight you must look (dot)
	ComeBackHere = { damage = 8, studs = 40, back = 10, near = 4, cost = 15 },
	Knives = { most = 3, damage = 4, studs = 30, gap = 0.5, rest = 5 },
	KnifeSaysIt = 3, -- studs round where the weapon lands, at least
	ShieldThrow = { studs = 30, damage = 9, poise = 20, back = 12 },
	Hanging = { time = 6, studs = 12, radius = 3.5, wait = 0.5 },
	LivingShield = { reach = 5, time = 1.5, walk = 0.35 },
	HookAndBlade = 30, RopeAndRider = { studs = 30, pull = 10 }, HookTime = 0.35,
	SayItAloud = { studs = 60, less = 0.15, start = 10, time = 600 },
	CleanSlate = 50,
	Borrowed = { within = 10, last = 0.12 },
	FalseSeal = { from = 0.3, studs = 60, every = 15 },
	SmokeFlower = { radius = 5, time = 4, see = 4 }, FireWater = { studs = 25, radius = 3, time = 4, each = 3, wait = 0.6 }, GoodSnare = { radius = 1.6, time = 120, hold = 1.5, wait = 0.8 },
	LongHunt = { studs = 60, time = 30, more = 0.4, behind = -0.2 },
	CloakStays = { time = 2, copy = 4 },
	Theft = { studs = 8, most = 3 }, -- with one crack more the ring would be one blow from breaking
	OneSeal = { studs = 8, facing = 0.8 },
	Calm = { radius = 10, time = 6 }, Roots = { studs = 25, radius = 6, time = 5, slow = 0.4, wait = 0.4 }, Harvest = { radius = 10, time = 10, each = 3 },
	Moon = { studs = 20, time = 8 }, Counterweight = { radius = 9, windup = 0.55, damage = 24, poise = 30 },
	QuickHands = 1.5, BeltGrab = { reach = 6, every = 20 }, SendThemBack = { studs = 10, damage = 10 },
	Pommel = { damage = 4, reach = 5.5, dot = 0.4, windup = 0.12, every = 6 },
	UnderTheGuard = { reach = 5, every = 12 }, FullLoad = { above = 0.6, damage = 5, reach = 3.5 },
	PastTheLimit = { frames = 60, more = 0.25, poise = 10 }, TurnWithIt = { studs = 8, time = 0.25, every = 8 }, DragTheIron = { toss = 4, up = 32 }, OldFriend = 0.06,
}

return function(A: any): any
	local D: Dict = { N = N, Keyed = {} }
	local KEYED, INFO = D.Keyed, C.Perks.Keyed
	type Kept = Dict
	local kept: { [Fighter]: Kept } = setmetatable({}, { __mode = "k" }) :: any
	local function of(f: Fighter): Kept
		local s = kept[f]
		if not s then
			s = {}
			kept[f] = s
		end
		return s
	end
	local has = CARDS.has
	local function armed(f: Fighter, id: string, with: string): boolean return A.classOf(f) == with and has(f, id) end
	local function ready(f: Fighter, key: string, seconds: number): boolean
		local s, t = of(f), A.now()
		if t < (s[key] or -math.huge) then return false end
		s[key] = t + seconds
		return true
	end
	local function say(f: Fighter, words: string): boolean
		A.FX.say(f, words)
		return false
	end
	-- stands in for a cast, so that the helpers of abilities work for a card
	local function cast(f: Fighter, id: string, dir: Vector3, more: Dict?): Dict
		local c: Dict = { f = f, id = id, def = { id = id, group = "Card", magic = false, answer = "P", cost = 0, cooldown = 0, damage = 0, poise = 0 }, deed = {}, power = 1, charge = 0, stage = "act", loose = true, dir = dir, aim = dir }
		for k, v in pairs(more or {}) do c[k] = v end
		return c
	end
	-- a moment in which the body does this and nothing else; a stagger in it ends it
	local function wind(f: Fighter, seconds: number, fn: () -> ())
		A.FX.state(f, "casting")
		local token = {}
		of(f).token = token
		A.later(seconds, function()
			if of(f).token ~= token then return end
			of(f).token = nil
			if f.state ~= "casting" or not A.alive(f) then return end
			A.FX.idle(f)
			fn()
		end)
	end
	local function hook(name: string, player: any, ...): any
		local b = ServerStorage:FindFirstChild(name)
		if not b then return nil end
		local ok, res = pcall(b.Invoke, b, player, ...)
		return ok and res or nil
	end
	local function hasHook(f: Fighter): boolean
		if not f.player or (hook("CountItem", f.player, "GrapplingHook") or 0) > 0 then return true end
		return say(f, "You need a grappling hook.")
	end

	-------------------------------------------------------------------------
	-- Throwing: it is seen coming for a moment, and a guard, a parry or a dodge answers it
	-------------------------------------------------------------------------
	-- land(at, target or nil): where it came down; target only when it struck
	local function throw(f: Fighter, id: string, dir: Vector3, o: Dict): boolean
		local c = cast(f, id, dir, { deed = { thrown = true } })
		local g = A.aimed(f, dir, o.studs, N.ThrowAim)
		local at = g and g.root.Position or A.ground(f, dir, o.studs)
		local time = math.clamp((at - f.root.Position).Magnitude / N.FlightSpeed, N.FlightLeast, N.FlightMost)
		A.FX.motion(f, "Light", time)
		A.show(f.root.Position, "Sign", { char = f.char, target = g and g.char or nil, id = id, answer = "R", time = time, shape = "bolt", fly = true, at = not g and at or nil, r = not g and 1.5 or nil })
		wind(f, time, function()
			if not g then return o.land and o.land(at, nil) end
			if not A.alive(g) or A.gap(f, g) > o.studs * 1.25 or A.wall(f.root.Position, g.root.Position) then return o.land and o.land(at, nil) end
			at = g.root.Position
			A.blow(c, g, { damage = o.damage, poise = o.poise, answer = "R", react = "flinch", done = function(x: Fighter, what: string) if o.land then o.land(at, what == "hit" and x or nil) end end })
		end)
		return true
	end

	-------------------------------------------------------------------------
	-- Light weapons
	-------------------------------------------------------------------------
	local function weaponModel(name: string, at: Vector3): any
		local folder = ReplicatedStorage:FindFirstChild("Weapons")
		local from = folder and folder:FindFirstChild(name)
		if not from then return nil end
		local m = from:Clone()
		for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false end end
		m:PivotTo(CFrame.new(at + Vector3.new(0, 1, 0)) * CFrame.Angles(math.rad(-150), 0, 0))
		m.Parent = workspace
		return m
	end
	local function takeBack(f: Fighter, picked: boolean)
		local s = of(f)
		local w = s.away
		if not w then return end
		s.away = nil
		if w.model then w.model:Destroy() end
		if not A.alive(f) then return end
		if picked then A.gain(f, "stamina", N.ComeBackHere.cost) end
		if f.weapon == "Fists" then A.FX.hold(f, w.name) end
	end
	local function mayTake(f: Fighter): boolean return f.state == "idle" and not f.blocking end
	KEYED.ComeBackHere = function(f: Fighter, dir: Vector3): boolean
		local s, n = of(f), N.ComeBackHere
		if s.away then return say(f, "Your weapon is still out there.") end
		if A.classOf(f) ~= "Light" or f.weapon == "Fists" then return say(f, "You need a light weapon.") end
		-- a spell that is being charged goes along (The Knife Says It)
		local load = A.casting(f) and has(f, "TheKnifeSaysIt") and A.unload(f) or nil
		if f.state ~= "idle" then return false end
		if f.resolve < n.cost then return say(f, "Not enough stamina.") end
		A.gain(f, "stamina", -n.cost)
		local name = f.weapon
		local w: Dict = { name = name, till = A.now() + n.back }
		return throw(f, "ComeBackHere", dir, { studs = n.studs, damage = n.damage, poise = 5, land = function(at: Vector3, g: Fighter?)
			if f.weapon == name then A.FX.hold(f, "Fists") end
			w.at, w.till = at, A.now() + n.back
			w.model = weaponModel(name, A.floor(at))
			A.later(n.back + 2, function() if w.model then w.model:Destroy() end end) -- whatever became of its owner
			s.away = w
			if load then A.land(load, at, g, N.KnifeSaysIt) end
		end })
	end
	KEYED.PocketFullOfKnives = function(f: Fighter, dir: Vector3): boolean
		local s, n = of(f), N.Knives
		s.knives = s.knives or n.most
		if s.knives <= 0 then return say(f, "No knives left. Rest for a moment.") end
		s.knives -= 1
		if f.player then f.player:SetAttribute("Left_PocketFullOfKnives", s.knives) end
		return throw(f, "PocketFullOfKnives", dir, { studs = n.studs, damage = n.damage, poise = 3 })
	end

	-------------------------------------------------------------------------
	-- Strength and dexterity
	-------------------------------------------------------------------------
	KEYED.ShieldThrow = function(f: Fighter, dir: Vector3): boolean
		local n = N.ShieldThrow
		if not C.Abilities.Cast.Shields[f.weapon] then return say(f, "You need a shield.") end
		A.FX.shield(f, false)
		A.mod(f, "ShieldAway", n.back, { noGuard = true, stays = true, ends = function() if f.char.Parent and C.Abilities.Cast.Shields[f.weapon] then A.FX.shield(f, true) end end })
		return throw(f, "ShieldThrow", dir, { studs = n.studs, damage = n.damage, poise = n.poise })
	end
	KEYED.LivingShield = function(f: Fighter, dir: Vector3): boolean
		local n = N.LivingShield
		local g = A.aimed(f, dir, n.reach, 0.3)
		if not (g and g.state == "stunned") then return say(f, "Nobody staggered within reach.") end
		if A.has(g, "Thrown") or A.any(g, "sturdy") or (g.scale or 1) > 1.3 then return say(f, "You can't hold them.") end
		if CARDS.tearFree(g, f) then return true end
		A.mod(g, "Thrown", C.Abilities.Cast.GrabAgain)
		A.stop(g, n.time, dir)
		if g.state ~= "stunned" then return true end
		A.mod(f, "LivingShield", n.time, { good = true, speed = n.walk, noDodge = true, wall = g, every = 0.1, fn = function()
			if g.state ~= "stunned" then return A.unmod(f, "LivingShield", true) end
			local to = f.root.Position + f.root.CFrame.LookVector * 3
			if A.flat(to - g.root.Position).Magnitude > 1 then A.place(g, Vector3.new(to.X, g.root.Position.Y, to.Z), to + f.root.CFrame.LookVector * 4) end
		end })
		return true
	end
	local function rope(f: Fighter, g: Fighter, id: string, done: (Dict) -> ())
		local c = cast(f, id, f.root.CFrame.LookVector)
		A.FX.motion(f, "Light", N.HookTime)
		A.show(f.root.Position, "Sign", { char = f.char, target = g.char, id = id, answer = "P", time = N.HookTime, shape = "bolt", fly = true })
		wind(f, N.HookTime, function()
			if not A.alive(g) or A.gap(f, g) > N.HookAndBlade * 1.25 or A.wall(f.root.Position, g.root.Position) then return end
			A.blow(c, g, { damage = 0, react = "none", on = function()
				A.show(f.root.Position, "Tether", { char = f.char, target = g.char, time = 0.5 })
				done(c)
			end })
		end)
	end
	KEYED.HookAndBlade = function(f: Fighter, dir: Vector3): boolean
		if not hasHook(f) then return false end
		local g = A.aimed(f, dir, N.HookAndBlade, 0.85)
		if not g then return say(f, "Nobody there.") end
		rope(f, g, "HookAndBlade", function()
			local off = A.flat(g.root.Position - f.root.Position)
			if off.Magnitude > 3.5 then A.dash(f, off.Unit, off.Magnitude - 3.5, { time = math.clamp(off.Magnitude / 70, 0.15, 0.45) }) end
		end)
		return true
	end
	KEYED.RopeAndRider = function(f: Fighter, dir: Vector3): boolean
		local n = N.RopeAndRider
		if not hasHook(f) then return false end
		local g = A.aimed(f, dir, n.studs, 0.8)
		local seat = g and g.hum.SeatPart
		if not (g and seat and seat.Parent and seat.Parent:GetAttribute("GallopSpeed")) then return say(f, "Nobody on a horse there.") end
		rope(f, g, "RopeAndRider", function(c)
			g.hum.Sit = false
			local weld = seat:FindFirstChild("SeatWeld")
			if weld then weld:Destroy() end
			A.knock(g, A.flat(f.root.Position - g.root.Position).Unit, 3)
			A.pull(c, g, n.pull)
		end)
		return true
	end

	-------------------------------------------------------------------------
	-- Spells: one that hangs, one that is borrowed, one that is stored, one with a false face
	-------------------------------------------------------------------------
	KEYED.LeaveItHanging = function(f: Fighter, dir: Vector3): boolean
		local c, n = A.casting(f), N.Hanging
		if not (c and c.def.group == "Storm") then return say(f, "Charge a storm spell first.") end
		local load = A.unload(f)
		if not load then return false end
		local stand = cast(f, load.id, dir)
		A.zone(stand, { at = A.ground(f, dir, n.studs), radius = n.radius, time = n.time, every = 0.1, wait = n.wait, each = function(g: Fighter, z: Dict)
			if z.gone then return end
			z.gone = true
			A.land(load, z.at, g, n.radius)
		end })
		return true
	end
	-- a spell was dodged by f: at the last moment it can be taken
	function D.slipped(f: Fighter, id: string)
		if A.now() - (f.iStart or 0) > N.Borrowed.last or not has(f, "BorrowedSpell") or not A.lands(id) then return end
		if (A.readyAt(f).BorrowedSpell or 0) > A.now() then return end
		of(f).borrowed = { id = id, till = A.now() + N.Borrowed.within }
		say(f, Deck.ById[id].name .. " is yours, once.")
	end
	KEYED.BorrowedSpell = function(f: Fighter, dir: Vector3): boolean
		local s = of(f)
		local b = s.borrowed
		if not b or b.till < A.now() then return say(f, "Dodge a spell at the last moment first.") end
		s.borrowed = nil
		A.speak(f, b.id, dir, false, wind)
		return true
	end
	KEYED.TwoHandsOneSeal = function(f: Fighter, dir: Vector3): boolean
		local s, n = of(f), N.OneSeal
		if s.seal then
			if f.state ~= "idle" then return false end
			local id = s.seal
			s.seal = nil
			if f.player then f.player:SetAttribute("Left_TwoHandsOneSeal", nil) end
			A.speak(f, id, dir, true, wind)
			return true
		end
		if f.weapon == "Fists" then return say(f, "You need a weapon in your hand.") end
		-- the friend stands close, turned to you, with a spell in their hand
		for _, g in ipairs(A.friends(f, n.studs)) do
			local c = g ~= f and A.casting(g)
			local to = A.flat(f.root.Position - g.root.Position)
			if c and A.lands(c.id) and to.Magnitude > 0.1 and g.root.CFrame.LookVector:Dot(to.Unit) >= n.facing then
				local load = A.unload(g)
				if load then
					s.seal = load.id
					if f.player then f.player:SetAttribute("Left_TwoHandsOneSeal", 1) end
					A.show(f.root.Position, "Spark", { target = f.char, id = load.id })
					say(f, Deck.ById[load.id].name .. " waits in your weapon.")
					say(g, Deck.ById[load.id].name .. " is in their weapon now.")
					return true
				end
			end
		end
		return say(f, "A friend beside you must face you and charge a spell.")
	end
	-- False Seal: another slot is pressed while a spell is charged. The seal others see stays the first one.
	function D.swapSeal(f: Fighter, c: Dict, id: string): boolean
		local def = Deck.ById[id]
		if not def or not def.magic or not c.def.magic or c.stage ~= "charge" or id == c.id or A.now() - c.t0 < N.FalseSeal.from or not has(f, "FalseSeal") then return false end
		if (A.readyAt(f)[id] or 0) > A.now() or (A.readyAt(f).FalseSeal or 0) > A.now() or not A.Deeds.ById[id] then return false end
		A.setReady(f, "FalseSeal", A.now() + N.FalseSeal.every)
		local was = c.face or c.id
		c.id, c.def, c.deed, c.held, c.letGo, c.face = id, def, A.Deeds.ById[id], true, nil, was
		A.FX.each(function(g: Fighter)
			if g ~= f and has(g, "LookTwice") and (g.root.Position - f.root.Position).Magnitude <= N.FalseSeal.studs then A.tell(g, "Charge", { char = f.char, id = was, held = A.now() - c.t0, faded = true }) end
		end)
		return true
	end

	-------------------------------------------------------------------------
	-- Will and mind
	-------------------------------------------------------------------------
	KEYED.SayItAloud = function(f: Fighter, dir: Vector3): boolean
		local s, n = CARDS.stateOf(f), N.SayItAloud
		local t = A.now()
		if t - s.last <= CARDS.N.FightEnds and t - s.first > n.start then return say(f, "Only at the start of a fight.") end
		local g = A.aimed(f, dir, n.studs, 0.8)
		if not g then return say(f, "Nobody there.") end
		s.calm = g
		local began = t
		A.mod(f, "SayItAloud", n.time, { good = true, deal = 1 - n.less, only = g, every = 1, fn = function()
			local now = A.now()
			if g.state == "dead" or not g.char.Parent or now - math.max(s.last, began) > CARDS.N.FightEnds then A.unmod(f, "SayItAloud", true) end
		end, ends = function() s.calm = nil end })
		A.show(g.root.Position, "Spark", { target = g.char, id = "SayItAloud" })
		say(f, ("You named %s."):format(g.player and (g.player:GetAttribute("CharacterName") or g.player.Name) or g.hum.DisplayName or "them"))
		return true
	end
	KEYED.CleanSlate = function(f: Fighter): boolean
		if (f.char:GetAttribute("Mana") or 0) < N.CleanSlate then return say(f, "Not enough mana.") end
		A.gain(f, "mana", -N.CleanSlate)
		for name, m in pairs(A.modsOf(f)) do if m.bad and m.speed then A.unmod(f, name, true) end end
		CARDS.unslow(f)
		CARDS.cure(f, "Burning")
		CARDS.cure(f, "Bleeding")
		A.show(f.root.Position, "Spark", { target = f.char, id = "CleanSlate" })
		return true
	end
	KEYED.OldFriend = function(f: Fighter): boolean
		if not f.player or PROG.keep(f.player, "oldFriend") then return say(f, "You have chosen. Only a respec undoes it.") end
		if f.weapon == "Fists" then return say(f, "Take the weapon in your hand first.") end
		PROG.keep(f.player, "oldFriend", f.weapon)
		say(f, "This weapon is your old friend now.")
		return true
	end
	function D.friendOf(f: Fighter): string? return f.player and PROG.keep(f.player, "oldFriend") or f.oldFriend end

	-------------------------------------------------------------------------
	-- Cards of jobs
	-------------------------------------------------------------------------
	-- Safety Line: the sailing job knows whose ship lies near
	local function sailing(): any
		local m = ServerScriptService:FindFirstChild("SailingJob")
		return m and require(m) :: any or nil
	end
	-- First Aboard: the share of damage that still gets through
	function D.guarded(player: any): number
		local s = sailing()
		return s and s.guarded(player) or 1
	end
	KEYED.SafetyLine = function(f: Fighter): boolean
		local s = f.player and sailing()
		if not s then return say(f, "You are not overboard.") end
		local ok, words = s.rope(f.player)
		return ok or say(f, words)
	end
	KEYED.SmokeFlower = function(f: Fighter): boolean
		local n = N.SmokeFlower
		if f.player then
			local alchemy = ReplicatedStorage:FindFirstChild("Alchemy")
			local flowers = alchemy and require(alchemy:WaitForChild("AlchemyFlowers")) :: any
			local paid = false
			for _, id in ipairs(flowers and flowers.Order or {}) do -- the commonest first
				if (hook("CountItem", f.player, id) or 0) > 0 then
					paid = (hook("TakeItem", f.player, id, 1) or 0) > 0
					break
				end
			end
			if not paid then return say(f, "You need a flower.") end
		end
		local function veil(g: Fighter) A.mod(g, "Smoke", 0.35, { veil = n.see, attr = "Veil", value = n.see }) end
		A.zone(cast(f, "SmokeFlower", f.root.CFrame.LookVector), { at = f.root.Position, radius = n.radius, time = n.time, every = 0.2, each = veil, friends = veil })
		A.show(f.root.Position, "Smoke", { at = f.root.Position, radius = n.radius, time = n.time })
		return true
	end
	KEYED.FireWater = function(f: Fighter, dir: Vector3): boolean
		local n = N.FireWater
		local at = A.ground(f, dir, n.studs)
		A.FX.motion(f, "Light", n.wait)
		A.show(at, "Sign", { char = f.char, id = "FireWater", answer = "D", time = n.wait, shape = "spot", at = at, r = n.radius })
		wind(f, n.wait, function()
			A.zone(cast(f, "FireWater", dir), { at = at, radius = n.radius, time = n.time, every = 1, each = function(g: Fighter) A.FX.hurt(g, n.each, f, { Fire = true, Ill = "Burning" }) end })
		end)
		return true
	end
	KEYED.GoodSnare = function(f: Fighter): boolean
		local s, n = of(f), N.GoodSnare
		if s.snare then s.snare.gone = true end
		local at = A.floor(f.root.Position + f.root.CFrame.LookVector * 2)
		s.snare = A.zone(cast(f, "GoodSnare", f.root.CFrame.LookVector), { at = at, radius = n.radius, time = n.time, every = 0.1, wait = n.wait, each = function(g: Fighter, z: Dict)
			if z.gone or A.FX.airborne(g) then return end
			z.gone = true
			A.show(z.at, "Unzone", { id = "GoodSnare", at = z.at })
			A.stop(g, n.hold)
		end })
		return true
	end

	-------------------------------------------------------------------------
	-- Capstones
	-------------------------------------------------------------------------
	KEYED.TheLongHunt = function(f: Fighter, dir: Vector3): boolean
		local n = N.LongHunt
		local g = A.aimed(f, dir, n.studs, 0.85)
		if not g then return say(f, "Nobody there.") end
		A.mod(f, "TheLongHunt", n.time, { good = true, hunted = g, ends = function() CARDS.tell(g, "Hush", { char = f.char, on = false }) end })
		CARDS.tell(g, "Hush", { char = f.char, on = true })
		CARDS.tell(f, "See", { what = "TheLongHunt", list = { g.char } })
		A.later(1.5, function() CARDS.tell(f, "See", { what = "TheLongHunt", list = {} }) end)
		return true
	end
	KEYED.TheCloakStays = function(f: Fighter): boolean
		A.show(f.root.Position, "Decoy", { char = f.char, time = N.CloakStays.copy })
		A.mod(f, "TheCloakStays", N.CloakStays.time, { good = true, veil = 0, attr = "Veil", value = 0 })
		return true
	end
	KEYED.TheKindestTheft = function(f: Fighter, dir: Vector3): boolean
		if not f.player or PROG.keep(f.player, "theft") then return say(f, "You have done this once.") end
		local g = A.aimed(f, dir, N.Theft.studs, 0.6, "friend")
		local theirs = g and g.player and (g.player:GetAttribute("RingCracks") or 0) or 0
		if not (g and g.player) or theirs < 1 then return say(f, "Nobody there with a cracked ring.") end
		local mine = f.player:GetAttribute("RingCracks") or 0
		if mine >= N.Theft.most + 1 then return say(f, "Your own ring could not bear it.") end
		PROG.keep(f.player, "theft", true)
		f.player:SetAttribute("RingCracks", mine + 1)
		g.player:SetAttribute("RingCracks", theirs - 1)
		A.show(f.root.Position, "Tether", { char = f.char, target = g.char, time = 1.2 })
		say(f, "One of their cracks is yours now.")
		say(g, "A crack has left your ring.")
		return true
	end
	KEYED.TheCalm = function(f: Fighter): boolean
		local n = N.Calm
		local function hush(g: Fighter)
			A.mod(g, "Calm", 0.35, { silent = true })
			A.drop(g, "hit")
		end
		A.zone(cast(f, "TheCalm", f.root.CFrame.LookVector), { at = f.root.Position, radius = n.radius, time = n.time, every = 0.2, each = hush, friends = hush })
		return true
	end
	KEYED.RingOfRoots = function(f: Fighter, dir: Vector3): boolean
		local n = N.Roots
		local c = cast(f, "RingOfRoots", dir)
		A.zone(c, { at = A.ground(f, dir, n.studs), radius = n.radius, time = n.time, every = 0.2, wait = n.wait, each = function(g: Fighter) A.slow(c, g, n.slow, 0.35) end })
		return true
	end
	KEYED.HarvestHome = function(f: Fighter): boolean
		local n = N.Harvest
		local c = cast(f, "HarvestHome", f.root.CFrame.LookVector)
		A.zone(c, { at = f.root.Position, radius = n.radius, time = n.time, every = 1, friends = function(g: Fighter) A.heal(c, g, n.each) end })
		return true
	end
	KEYED.MoonOnAHook = function(f: Fighter, dir: Vector3): boolean
		local n = N.Moon
		local g = A.aimed(f, dir, n.studs, 0.8)
		if not g then return say(f, "Nobody there.") end
		A.show(f.root.Position, "Tether", { char = f.char, target = g.char, time = n.time })
		A.mod(f, "MoonOnAHook", n.time, { good = true, every = 0.2, fn = function()
			if not A.alive(g) then return A.unmod(f, "MoonOnAHook", true) end
			local off = A.flat(g.root.Position - f.root.Position)
			local over = off.Magnitude - n.studs
			if over > 0 then
				A.push(g, -off, over / 2 + 1, 8)
				A.push(f, off, over / 2 + 1, 8)
			end
		end })
		return true
	end
	KEYED.Counterweight = function(f: Fighter, dir: Vector3): boolean
		local n = N.Counterweight
		if A.classOf(f) ~= "Heavy" then return say(f, "You need a heavy weapon.") end
		if not hasHook(f) then return false end
		local heavy = A.FX.heavy(f)
		local c = cast(f, "Counterweight", dir)
		A.FX.motion(f, "Heavy", n.windup)
		A.show(f.root.Position, "Sign", { char = f.char, id = c.id, answer = "P", time = n.windup, shape = "around", r = n.radius })
		wind(f, n.windup, function()
			A.show(f.root.Position, "Land", { char = f.char, id = c.id, shape = "around", r = n.radius })
			for _, g in ipairs(A.near(f, f.root.Position, n.radius)) do
				if not A.wall(f.root.Position, g.root.Position) then A.blow(c, g, { damage = heavy and heavy.Damage or n.damage, poise = heavy and heavy.Poise or n.poise, react = "stagger", push = 3 }) end
			end
		end)
		return true
	end

	-------------------------------------------------------------------------
	-- The card key
	-------------------------------------------------------------------------
	local WHILE_CHARGING = { LeaveItHanging = true, ComeBackHere = true }
	function D.use(f: Fighter, id: string, aim: any): boolean
		local fn, info = KEYED[id], INFO[id]
		if not (fn and info and has(f, id)) or not A.alive(f) then return false end
		if f.char:GetAttribute("Swim") or f.char:GetAttribute("Skinning") or f.hum.Sit then return say(f, "Not here.") end
		if (A.readyAt(f)[id] or 0) > A.now() then return false end
		local charging = WHILE_CHARGING[id] and A.casting(f) ~= nil
		if not charging and (f.state ~= "idle" or f.blocking) then return false end
		local dir = typeof(aim) == "Vector3" and aim.Magnitude > 0.05 and aim.Magnitude < 10 and A.flat(aim) or f.root.CFrame.LookVector
		dir = dir.Magnitude > 0.05 and dir.Unit or f.root.CFrame.LookVector
		if not fn(f, dir) then return false end
		if info.wait > 0 then A.setReady(f, id, A.now() + info.wait) end
		return true
	end

	-------------------------------------------------------------------------
	-- What happens by itself: hooks that CombatServer asks, in front of those of the abilities
	-------------------------------------------------------------------------
	local slide = { slide = true }
	local function tick(f: Fighter)
		local s = kept[f]
		if not s then
			if not (f.player or f.cards) then return end
			s = of(f)
		end
		local t = A.now()
		if s.away then
			local w = s.away
			if not A.alive(f) then takeBack(f, false)
			elseif not mayTake(f) then -- busy hands: a moment later
			elseif A.flat(f.root.Position - w.at).Magnitude <= N.ComeBackHere.near and math.abs(f.root.Position.Y - w.at.Y) < 8 then takeBack(f, true)
			elseif t >= w.till then takeBack(f, false) end
		end
		if not A.alive(f) then return end
		if f.sprinting then s.ranFrom = s.ranFrom or t s.ranTill = t elseif s.ranFrom and t - s.ranTill > 0.5 then s.ranFrom = nil end
		local d = f.dash
		if d and d.full then
			for _, g in ipairs(A.near(f, f.root.Position, N.FullLoad.reach - C.Abilities.Cast.Body)) do
				if not d.full[g] then
					d.full[g] = true
					A.blow(cast(f, "FullLoad", d.dir), g, { damage = N.FullLoad.damage, poise = 8, react = "flinch" })
				end
			end
		end
		if (d and slide[d.kind] or slide[f.char:GetAttribute("Parkour")]) and t >= (s.underAt or 0) and armed(f, "UnderTheGuard", "Light") then
			local look = d and d.dir or f.root.CFrame.LookVector
			for _, g in ipairs(A.near(f, f.root.Position, N.UnderTheGuard.reach - C.Abilities.Cast.Body)) do
				local off = A.flat(g.root.Position - f.root.Position)
				if g.blocking and not A.gentle(f, g) and off.Magnitude > 0.1 and off.Unit:Dot(look) > 0.4 then
					s.underAt = t + N.UnderTheGuard.every
					local behind = g.root.Position - A.flat(g.root.CFrame.LookVector).Unit * 3.5
					A.place(f, Vector3.new(behind.X, f.root.Position.Y, behind.Z), g.root.Position)
					break
				end
			end
		end
		if t < (s.slowAt or 0) then return end
		s.slowAt = t + 0.5
		local more = armed(f, "PastTheLimit", "Heavy") and N.PastTheLimit.frames or nil -- CombatServer and the player's own screen both read it
		if f.char:GetAttribute("ChargeMore") ~= more then f.char:SetAttribute("ChargeMore", more) end
		-- three knives are there again after a rest
		if s.knives and s.knives < N.Knives.most then
			local c = CARDS.stateOf(f)
			if t - c.last <= CARDS.N.FightEnds or A.flat(f.root.AssemblyLinearVelocity).Magnitude > 0.5 then s.restAt = nil else s.restAt = s.restAt or t end
			if s.restAt and t - s.restAt >= N.Knives.rest then
				s.knives, s.restAt = N.Knives.most, nil
				if f.player then f.player:SetAttribute("Left_PocketFullOfKnives", s.knives) end
			end
		end
	end

	function D.over(hooks: any): any
		local out = setmetatable({}, { __index = hooks })
		function out.tick(f: Fighter)
			hooks.tick(f)
			tick(f)
		end
		-- may this weapon be taken in the hand? Not while it lies out there
		function out.canHold(f: Fighter, name: string): boolean
			local w = kept[f] and kept[f].away
			return not (w and w.name == name)
		end
		function out.dodgeCost(f: Fighter, cost: number, pay: boolean?): number
			if pay and armed(f, "QuickHands", "Light") then of(f).quickTill = A.now() + 1 + 0.4 end -- the dodge itself and one second
			return hooks.dodgeCost(f, cost, pay)
		end
		function out.swing(f: Fighter, a: any)
			hooks.swing(f, a)
			local s, t = of(f), A.now()
			if s.quickTill and a.slot ~= "Heavy" and a.slot ~= "Skill" then
				-- a longer step, so that the blade is seen where it strikes
				if t <= s.quickTill then
					a.quick = true
					A.dash(f, f.root.CFrame.LookVector, N.QuickHands, { time = 0.15 })
				end
				s.quickTill = nil
			end
			if a.slot == "Heavy" and s.ranFrom and s.ranTill - s.ranFrom >= 2 and t - s.ranTill <= 0.5 and armed(f, "DragTheIron", "Heavy") then
				a.react = function(g: Fighter, dir: Vector3): string
					A.knock(g, dir, 1)
					if g.state == "knockdown" then A.toss(g, dir, N.DragTheIron.toss, N.DragTheIron.up) end
					return "knockdown"
				end
			end
			if a.slot == "Heavy" then s.ranFrom = nil end
		end
		-- Quicker Still: the blow after a dodge can be feinted too, and for nothing
		function out.feintable(f: Fighter, a: any): boolean return a.quick == true and armed(f, "QuickerStill", "Light") end
		function out.feintCost(f: Fighter, cost: number): number
			if f.atk and out.feintable(f, f.atk) then return 0 end
			return hooks.feintCost(f, cost)
		end
		-- the guard key goes down. True: it did something else
		function out.guardKey(f: Fighter): boolean
			local t, look = A.now(), f.root.CFrame.LookVector
			local a = f.atk
			if a and a.slot == "Light" and f.state == "recovery" and (a.kind == "light") and armed(f, "PommelStrike", "Medium") and ready(f, "pommelAt", N.Pommel.every) then
				-- beside the swing that is ending: the pause in the chain stays as long as it is
				local c, p = cast(f, "PommelStrike", look), N.Pommel
				A.later(p.windup, function()
					if not A.alive(f) or f.state == "stunned" or f.state == "knockdown" then return end
					local g = A.aimed(f, f.root.CFrame.LookVector, p.reach - C.Abilities.Cast.Body, p.dot)
					if not g then return end
					A.blow(c, g, { damage = p.damage, react = "none", on = function(x: Fighter) if A.casting(x) then A.drop(x, "hit") end end })
				end)
				return true
			end
			if has(f, "BeltGrab") and t >= (of(f).beltAt or 0) then
				for _, g in ipairs(A.near(f, f.root.Position, N.BeltGrab.reach - C.Abilities.Cast.Body)) do
					if g.dash and not A.any(g, "sturdy") and not A.gentle(f, g) then
						ready(f, "beltAt", N.BeltGrab.every)
						g.iEnd = 0
						A.FX.stun(g, 0.3, "flinch", A.flat(g.root.Position - f.root.Position))
						if has(f, "SendThemBack") then
							local away = A.flat(g.root.Position - f.root.Position)
							A.toss(g, away.Magnitude > 0.1 and away.Unit or look, N.SendThemBack.studs, 10)
							A.FX.hurt(g, N.SendThemBack.damage, f, { Ill = "Thrown" })
						end
						break
					end
				end
			end
			return false
		end
		-- a dodge while a heavy blow is charged: the blow stays raised
		function out.turnWith(f: Fighter, dir: Vector3, price: number): boolean
			local n = N.TurnWithIt
			if not (f.atk and f.atk.charging) or not armed(f, "TurnWithIt", "Heavy") or f.resolve < price or not ready(f, "turnAt", n.every) then return false end
			A.gain(f, "stamina", -price)
			A.dash(f, dir, n.studs, { time = n.time, slip = n.time })
			return true
		end
		function out.dashKind(f: Fighter, kind: string): string
			return (f.char:GetAttribute("Load") or 0) > N.FullLoad.above and has(f, "FullLoad") and "charge" or kind
		end
		function out.dashed(f: Fighter)
			if f.dash and f.dash.kind == "charge" and (f.char:GetAttribute("Load") or 0) > N.FullLoad.above and has(f, "FullLoad") then f.dash.full = {} end
		end
		-- Past the Limit: a full charge held for one second more
		function out.chargeMore(f: Fighter): number return f.char:GetAttribute("ChargeMore") or 0 end
		function out.charged(f: Fighter, a: any)
			hooks.charged(f, a)
			if a.chargeT0 and a.move.charge and armed(f, "PastTheLimit", "Heavy") and (A.now() - a.chargeT0) * 60 >= a.move.charge.max + N.PastTheLimit.frames - 1 then
				a.dmgMul *= 1 + N.PastTheLimit.more
				f.poise = math.max(1, f.poise - N.PastTheLimit.poise)
			end
		end
		function out.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
			amount = hooks.damage(f, amount, by, atk, a, blocking)
			if f.player and by and by ~= f then amount *= D.guarded(f.player) end
			if not by or by == f or not a or a.kind == "spell" or a.kind == "shock" then return amount end
			if has(by, "OldFriend") then
				local friend = D.friendOf(by)
				if friend then amount *= 1 + (friend == by.weapon and N.OldFriend or -N.OldFriend) end
			end
			local hunt = A.has(by, "TheLongHunt")
			if hunt and hunt.hunted == f and not blocking then
				local off = A.flat(by.root.Position - f.root.Position)
				if off.Magnitude > 0.1 and off.Unit:Dot(f.root.CFrame.LookVector) < N.LongHunt.behind then
					amount *= 1 + N.LongHunt.more
					A.unmod(by, "TheLongHunt", true)
				end
			end
			return amount
		end
		function out.hit(f: Fighter, by: Fighter, a: any, broke: any)
			hooks.hit(f, by, a, broke)
			if a.star then
				local load = a.star
				a.star = nil
				A.later(0, function() if A.alive(f) then A.land(load, f.root.Position, f, 3) end end)
			end
		end
		return out
	end

	return D
end
]=] })
table.insert(NEW, { path = 'ServerScriptService.CardEffects', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what the perk cards do in a fight. CombatServer tells what happens, this module answers with numbers and pushes; it never touches a swing's timing.
-- Dependencies: ProgressionService (which cards a player has awake), Skills.SkillConfig (weapon classes).
-- Public API: bind, has, rise, hold, tearFree, spawned, swing, charged, damage, poise, stunFor, armored, parryFrames, canBlock, canSprint, canDodge, dodgeCost, feintCost, feinted, dodged, parried, blocked, hit, guardBroken, beaten, deadly, drew, stance, speed, blockSpeed, pushMul, regen, tick;
--   for other scripts: touched, swapped, unshaken (bandages), steady (work), spared (death), breaks, healed, stubborn (limbs), woundChance (limbs), medicine (healing), turnPage (slots), unslow, skinTime, cowed (hunting), begins, answered, bled (spells); what only one player sees goes through tell (CardClient).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local K = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillConfig")) :: any

type Fighter = any -- CombatServer's own state table of a fighter
type Swing = any -- CombatServer's running attack
type Dict = { [any]: any }

-- the numbers of the cards. A number a card's text names must be the same here (tests compare them)
local N = {
	FightEnds = 12, -- seconds without a blow after which "a fight" is over
	LastMoment = 0.12, -- a blow that lands this early in the dodge was slipped at the last moment
	FeintBait = 0.6, -- a dodge this short before the feint was made because of it
	ToughStart = { less = 0.15, time = 60 },
	Finisher = 25, Grudge = 0.06, LastCrack = { cracks = 4, more = 0.05 },
	KnuckleTap = { stamina = 6, every = 4 }, Hamstring = 2, DrawnIsStruck = { time = 1, more = 0.15 }, BleedingEdge = { damage = 6, time = 6 },
	CloseQuarters = { studs = 4, less = 0.08 }, OffBalance = 20, SevenSmallWounds = 7, HeldBack = { wait = 4, more = 0.4 },
	NowhereToRun = { within = 5, time = 1, every = 12 },
	WideBerth = { studs = 6, push = 5 }, SteelRhythm = { more = 0.04, time = 5, most = 3 }, SameAgain = { time = 10, frames = 2 },
	Riposte = { time = 1, more = 0.12 }, OldAcquaintance = 15, AnswerInKind = { health = 5, every = 8 }, ChangeOfStance = { share = 0.08, every = 5 },
	LeanOnIt = { wait = 1, more = 0.2 }, TreeFeller = { within = 10, kneel = 1, every = 30 }, Momentum = 6, Shieldbreaker = 0.25, SplitTheShield = 1.5,
	Grip = 0.15, HeavyHitter = 0.2, CrushingWeight = 0.15, ShoulderFirst = { studs = 4, every = 12 },
	Untouched = 0.25, FreeStep = { within = 1, every = 6 },
	Rooted = 0.3, ThreeStepsBack = 4, SecondWind = { stamina = 30, every = 45, sooner = 15, poise = 30 }, QuickRecovery = 0.15, EmptyLungs = 8, NotYet = 0.5,
	BloodUp = { damage = 25, stamina = 15 }, PaidBack = { within = 5, health = 8, every = 15 }, SecondBreath = 0.3, Clotting = 0.5, LongGoodbye = { time = 2, health = 5 },
	HoldFast = 0.25, Unmoved = 0.5, StillUnmoved = 4, Again = 0.06, OnlyPushed = { studs = 5, every = 15 },
	Spellblade = 10, Duellist = { studs = 20, share = 0.03 }, WardensStance = { after = 2, less = 0.1 }, DancingGuard = { studs = 8, slow = 0.2, time = 2 },
	GlassEdge = 0.08, NoGuard = { more = 0.15, dodge = 0.5, frames = 5 }, AllIn = 4, SlowToAnger = { before = 10, less = 0.03, after = 20, more = 0.1 }, ColdShoulder = 0.3,
	Kick = { damage = 5, push = 6, reach = 10 }, KipUp = 20,
	HoldMost = 0.25, HoldLeast = 10 / 60, -- seconds; least: once begun, for a blow that opens no string, so that it can still be parried on sight
	 WrongBeat = 5, LastWord = 0.2, WaitForIt = 5, NeverRushed = { gain = 20, lose = 15 }, -- held blows, agreed with the combat thread
	ThreeGoodCuts = { within = 10, poise = 15 }, BellRinger = { time = 5, less = 0.2 }, SlowBlood = 0.5, Kindling = 0.25, SpreadingFire = 10,
	WhatTheTideOwes = { studs = 15, push = 12 }, HeartOfTheMountain = 1, FractureLine = { after = 10, poise = 40 }, TearFree = 10,
	OffTheWall = { within = 1, more = 0.15 }, EmptySaddle = { within = 1.5, gallop = 0.7, studs = 5, poise = 15 }, KnowYourPrey = { skins = 10, more = 0.1 },
	Measure = { from = 0.75, more = 0.06 }, QuickSwap = 8, RedIron = { hold = 2, near = 5, hits = 3, burn = 4, time = 4, lasts = 30 },
	LetItFall = { studs = 7, share = 0.5 }, Aftershock = { time = 4, slow = 0.2 },
	BeneathYou = { above = 40, within = 60 }, ScarTissue = { chance = 0.5, time = 3600 }, StubbornBones = 10,
	SteadyHands = { every = 30, grace = 1.5 }, FieldButcher = 0.6, FieldDressing = 0.75, StareItDown = { dot = 0.6, speed = 17, angry = 10 },
	BattleReader = 3, LongGame = 45, MarginNotes = 60, ToldYouSo = 10, RedThread = { time = 15, every = 0.4, faster = 0.1, near = 5 },
	LoudHeart = { below = 0.4, studs = 20 }, WarmShapes = 40, Canary = 40, StoneSense = 40, SeeAgain = 3,
	LanceArm = { more = 0.25, every = 10, within = 1 }, LateMedicine = { after = 4, more = 0.4 }, BiteTheTongue = 0.5, PaperCuts = 0.1, TurnThePage = 2, -- PaperCuts: what it adds to the chance of 15%
	MostParryFrames = 15, -- agreed with the combat thread: never a wider window than this, whatever adds to it
}

local M = { N = N }
local FX: any = nil -- what CombatServer lends: now, each, stun, knockdown, push, damagePoise, hurt, speed, say, maxPoise

type State = { fight: Dict, first: number, last: number, [string]: any }
local states: { [Fighter]: State } = setmetatable({}, { __mode = "k" }) :: any
type Life = { died: boolean?, killer: any, killedAt: number?, scars: { [string]: number }?, spells: { [string]: boolean }? }
local lives: { [any]: Life } = setmetatable({}, { __mode = "k" }) :: any -- per player, over their deaths
local bodies: { [any]: Fighter } = setmetatable({}, { __mode = "k" }) :: any -- the fighter of a character, for scripts that only know the character
local function jobs(): any return require(ServerScriptService:WaitForChild("JobPerkService")) end -- asked for late: it is newer than this module
local random = Random.new()
function M.roll(): number return random:NextNumber() end -- the tests put their own here
-- something only this player sees or hears (CardClient)
local remote: any = nil
local function wire(): any
	remote = remote or ReplicatedStorage:FindFirstChild("CardRemote")
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = "CardRemote"
		remote.Parent = ReplicatedStorage
	end
	return remote
end
function M.send(player: any, kind: string, data: Dict) wire():FireClient(player, kind, data) end
function M.tell(f: Fighter, kind: string, data: Dict) if f.player then M.send(f.player, kind, data) end end

function M.bind(fx: any)
	FX = fx
	wire() -- there from the start: a player's CardClient listens for it once
end

local function stateOf(f: Fighter): State
	local s = states[f]
	if not s then
		s = { fight = {}, first = 0, last = -math.huge }
		states[f] = s
	elseif next(s.fight) ~= nil and FX.now() - s.last > N.FightEnds then
		s.fight = {} -- that fight is over: what counts once per fight is ready again
	end
	return s
end
M.stateOf = stateOf

function M.has(f: Fighter, id: string): boolean
	if not f then return false end
	if f.cards then return f.cards[id] == true end -- a creature or a dummy that was given cards
	return f.player ~= nil and PROG.awake(f.player, id)
end
local has = M.has

local HEAVY = { heavy = true, skill = true, air = true }
local function class(f: Fighter): string? return K.Mastery.Class[f.weapon] end
-- the cards of a weapon class ask for that weapon in the hand
local function armed(f: Fighter, id: string, with: string): boolean return class(f) == with and has(f, id) end

-- true once every `seconds` for this key
local function ready(s: State, key: string, seconds: number): boolean
	local t = FX.now()
	if t < (s[key] or -math.huge) then return false end
	s[key] = t + seconds
	return true
end
local function flat(v: Vector3): Vector3 return Vector3.new(v.X, 0, v.Z) end
local function apart(a: Fighter, b: Fighter): number return (a.root.Position - b.root.Position).Magnitude end
local function gain(f: Fighter, amount: number)
	f.resolve = math.min(f.char:GetAttribute("MaxResolve") or 100, f.resolve + amount)
end
local function lose(f: Fighter, amount: number) f.resolve = math.max(0, f.resolve - amount) end
local function heal(f: Fighter, amount: number)
	local function give(n: number) if f.hum.Health > 0 then f.hum.Health = math.min(f.hum.MaxHealth, f.hum.Health + n) end end
	amount *= f.char:GetAttribute("SkillHealMul") or 1
	if not M.medicine(f.char, amount, give) then give(amount) end
end
-- who someone is, over their deaths: the player, or the kind of creature
local function identity(f: Fighter): any return f.player or f.creature or f.char.Name end

-- both are trading blows. After a quiet spell a new fight begins and everything "once per fight" is ready again
local function touch(f: Fighter): State
	local s, t = stateOf(f), FX.now()
	if t - s.last > N.FightEnds then
		s.first, s.fight = t, {}
	end
	s.last = t
	return s
end
local function fighting(s: State): boolean return FX.now() - s.last <= N.FightEnds end

---------------------------------------------------------------------------
-- Life and death
---------------------------------------------------------------------------
function M.spawned(f: Fighter)
	bodies[f.char] = f
	local life = f.player and lives[f.player]
	if life and life.died then
		life.died = false
		if has(f, "ToughStart") then stateOf(f).tough = FX.now() + N.ToughStart.time end
	end
end
function M.died(f: Fighter, by: Fighter?)
	if not f.player then return end
	local life = lives[f.player] or {}
	lives[f.player] = life
	life.died = true
	if by and by ~= f then life.killer, life.killedAt = identity(by), FX.now() end
end

-- by beat f: a creature died, a fighter went down. a: the swing, or nil
function M.beaten(f: Fighter, by: Fighter?, a: Swing?)
	if f.player and by then
		local life = lives[f.player] or {}
		lives[f.player] = life
		life.killer, life.killedAt = identity(by), FX.now()
	end
	if not by then return end
	local fire = states[f] and states[f].ills and states[f].ills.Burning
	if fire and has(fire.by, "SpreadingFire") then
		local best, far = nil, N.SpreadingFire
		FX.each(function(g: Fighter)
			if g ~= f and FX.foe(fire.by, g) and g.state ~= "downed" and apart(f, g) <= far then best, far = g, apart(f, g) end
		end)
		if best then M.burn(best, fire.by, "Burning", fire.each * fire.left, fire.left) end
	end
	local s = stateOf(by)
	if has(by, "Finisher") then gain(by, N.Finisher) end
	if a and (a.charge or 0) > 0 and armed(by, "Momentum", "Heavy") then s.momentum = FX.now() + N.Momentum end
	local life = by.player and lives[by.player]
	if life and life.killer == identity(f) then life.killer = nil end
	if s.dying and s.dying.by == f then
		s.dying = nil
		by.hum.Health = math.max(by.hum.Health, N.LongGoodbye.health)
	end
end

-- a blow that would end f. True when the card keeps them standing for now
function M.deadly(f: Fighter, by: Fighter?): boolean
	local s = stateOf(f)
	if s.dying then return true end
	if by and by ~= f and not s.fight.tide and has(f, "WhatTheTideOwes") then
		touch(f).fight.tide = true
		f.hum.Health = 1
		FX.each(function(g: Fighter)
			if FX.foe(f, g) and apart(f, g) <= N.WhatTheTideOwes.studs then
				local away = flat(g.root.Position - f.root.Position)
				FX.push(g, away.Magnitude > 0.1 and away.Unit or f.root.CFrame.LookVector, N.WhatTheTideOwes.push, 20)
			end
		end)
		return true
	end
	if not by or s.fight.goodbye or not has(f, "LongGoodbye") then return false end
	touch(f).fight.goodbye = true
	f.hum.Health = 1
	s.dying = { by = by, till = FX.now() + N.LongGoodbye.time }
	return true
end

---------------------------------------------------------------------------
-- Swinging
---------------------------------------------------------------------------
-- a new attack a of f has begun
function M.swing(f: Fighter, a: Swing)
	local s, t = stateOf(f), FX.now()
	s.tough, s.stillAt = nil, nil
	if a.slot == "Light" and f.chain == 1 or a.slot == "Heavy" then s.held = nil end
	local quiet = t - (s.swungAt or s.first)
	s.swungAt = t
	a.offWall = s.wallAt ~= nil and t - s.wallAt <= N.OffTheWall.within and has(f, "OffTheWall") or nil
	a.saddle = s.saddleAt ~= nil and t - s.saddleAt <= N.EmptySaddle.within and has(f, "EmptySaddle") or nil
	if a.slot == "Air" and f.heavyHeld and armed(f, "LetItFall", "Heavy") then s.falling = a end
	a.drawn = s.drewAt ~= nil and t - s.drewAt <= N.DrawnIsStruck.time and armed(f, "DrawnIsStruck", "Light") or nil
	s.drewAt = nil
	if a.slot == "Light" then -- Paper Cuts: how many blows of this chain have landed
		if f.chain == 1 then s.landed = 0 end
		s.strokes = f.chain
	end
	a.heldBack = quiet >= N.HeldBack.wait and fighting(s) and a.kind == "light" and armed(f, "HeldBack", "Light") or nil
	if a.slot == "Light" and f.chain == 1 and a.kind == "light" then s.feinted = nil end
	if a.canCharge and (s.momentum or 0) > t and armed(f, "Momentum", "Heavy") then
		s.momentum = nil
		a.charged, a.charge = true, 1
		a.dmgMul = 1 + (a.move.charge.bonus or 0)
		M.charged(f, a)
	end
end
function M.drew(f: Fighter) stateOf(f).drewAt = FX.now() end
-- where on the blade a sweep met g: The Measure counts the last quarter
function M.touched(f: Fighter, g: Fighter, a: Swing, at: Vector3, from: Vector3, tip: Vector3)
	if not armed(f, "TheMeasure", "Medium") then return end
	local blade = tip - from
	if (at - from):Dot(blade) < N.Measure.from * blade:Dot(blade) then return end
	a.tips = a.tips or {}
	a.tips[g] = true
end
-- another weapon in the hand: how far the chain is now
function M.swapped(f: Fighter, before: string, chain: number): number
	if chain > 0 and K.Mastery.Class[before] == "Light" and armed(f, "QuickSwap", "Heavy") and ready(stateOf(f), "swapAt", N.QuickSwap) then return chain end
	return 0
end

-- a charge was let go (a.charge 0 to 1)
function M.charged(f: Fighter, a: Swing)
	if a.charge >= 0.99 and has(f, "StrikeTheSeam") then a.seam = true end
	if a.charge >= 0.99 and has(f, "AllIn") then
		a.allIn = f.resolve / N.AllIn / 100
		f.resolve = 0
	end
end

function M.feintCost(f: Fighter, cost: number): number
	local s = stateOf(f)
	if not s.feinted and armed(f, "ChangeOfMind", "Medium") then return 0 end
	return cost
end
function M.feinted(f: Fighter)
	stateOf(f).feinted = true
	local t = FX.now()
	FX.each(function(g: Fighter)
		local d = g ~= f and stateOf(g).lastDodge
		if d and t - d.at <= N.FeintBait and apart(f, g) <= 14 and has(g, "BaitTaken") then
			gain(g, d.cost)
			d.cost = 0
		end
	end)
end

-- block and heavy together: another stance
function M.stance(f: Fighter): boolean
	if not armed(f, "ChangeOfStance", "Medium") then return false end
	local s = stateOf(f)
	if not ready(s, "stanceAt", N.ChangeOfStance.every) then return true end
	s.stance = s.stance == "Open" and "Closed" or "Open"
	f.char:SetAttribute("CardStance", s.stance)
	FX.say(f, s.stance == "Open" and "Open stance: you deal and take 8% more." or "Closed stance: you deal and take 8% less.")
	return true
end

-- may this blow wait at the top of its swing while the key is down? Seconds, 0: no. opens: it begins a new string of light blows, after a pause
function M.hold(f: Fighter, a: Swing, opens: boolean?): number
	local s = stateOf(f)
	if s.held or a.canCharge then return 0 end
	local last = a.slot == "Light" and a.set ~= nil and f.chain == a.set.Chain
	local price = nil
	if f.weapon == "Fists" then
		if (last or a.slot == "Heavy") and has(f, "WaitForIt") then price = N.WaitForIt end
	elseif opens and f.chain > 1 and a.slot == "Light" and armed(f, "WrongBeat", "Light") then
		price = N.WrongBeat
	elseif last and armed(f, "LastWord", "Medium") then
		price = 0
		a.late = true
	end
	if not price or f.resolve < price then return 0 end
	lose(f, price)
	s.held, a.held = true, true
	a.holdLeast = opens and 0 or N.HoldLeast
	return N.HoldMost
end
-- lying on the ground: a key brings f back up at once. True when it did
function M.rise(f: Fighter, action: string): boolean
	if action == "Dodge" then
		if f.resolve < N.KipUp or not has(f, "KipUp") or not FX.rise(f) then return false end
		lose(f, N.KipUp)
		return true
	end
	if not has(f, "BackOnYourFeet") or not FX.rise(f) then return false end
	local by = stateOf(f).hurtBy
	if by and FX.foe(f, by) and by.state ~= "downed" and apart(f, by) <= N.Kick.reach then
		FX.hurt(by, N.Kick.damage, f, { Ill = "Kick" })
		local away = flat(by.root.Position - f.root.Position)
		FX.push(by, away.Magnitude > 0.1 and away.Unit or f.root.CFrame.LookVector, N.Kick.push, 14)
	end
	return true
end
-- someone grabs f. True: f tears free
function M.tearFree(f: Fighter, by: Fighter): boolean
	if stateOf(f).fight.torn or not has(f, "TearFree") then return false end
	touch(f).fight.torn = true
	FX.hurt(by, N.TearFree, f, { Ill = "Torn" })
	return true
end

---------------------------------------------------------------------------
-- Damage: `amount` that by's blow or spell is about to do to f
---------------------------------------------------------------------------
local function lone(f: Fighter): boolean
	local n = 0
	FX.each(function(g: Fighter) if g ~= f and FX.foe(f, g) and apart(f, g) <= N.Duellist.studs then n += 1 end end)
	return n == 1
end

function M.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: Swing?, blocking: boolean?): number
	if amount <= 0 then return amount end
	local t, more, less = FX.now(), 0, 0
	if by and by ~= f then
		local s = stateOf(by)
		if has(by, "GlassEdge") then more += N.GlassEdge end
		if has(by, "NoGuard") then more += N.NoGuard.more end
		if s.stance and armed(by, "ChangeOfStance", "Medium") then more += s.stance == "Open" and N.ChangeOfStance.share or -N.ChangeOfStance.share end
		if has(by, "LastCrack") and by.player and (by.player:GetAttribute("RingCracks") or 0) >= N.LastCrack.cracks then more += N.LastCrack.more end
		if s.fight.grudge and s.fight.grudge[f] and fighting(s) and has(by, "Grudge") then more += N.Grudge end
		if has(by, "Duellist") and lone(by) then more += N.Duellist.share end
		local life = by.player and lives[by.player]
		if life and life.killer ~= nil and life.killer == identity(f) and has(by, "Again") then more += N.Again end
		local kind = by.player and f.creature
		if kind and has(by, "KnowYourPrey") and PROG.prey(by.player, kind) >= N.KnowYourPrey.skins then more += N.KnowYourPrey.more end
		if has(by, "SlowToAnger") and fighting(s) then
			local into = t - s.first
			if into <= N.SlowToAnger.before then more -= N.SlowToAnger.less elseif into >= N.SlowToAnger.after then more += N.SlowToAnger.more end
		end
		if a and a.kind ~= "spell" and a.kind ~= "shock" and by.hum.SeatPart and s.gallopAt and t - s.gallopAt <= N.LanceArm.within and not blocking and armed(by, "LanceArm", "Medium") and ready(s, "lanceAt", N.LanceArm.every) then
			more += N.LanceArm.more
		end
		if a then -- a blow with the weapon
			if s.rhythm and s.rhythm.till > t and armed(by, "SteelRhythm", "Medium") then more += N.SteelRhythm.more * s.rhythm.n end
			if s.riposteTill and s.riposteTill > t and not blocking and armed(by, "Riposte", "Medium") then
				more += N.Riposte.more
				a.riposte = true
			end
			if a.drawn then more += N.DrawnIsStruck.more end
			if a.heldBack then more += N.HeldBack.more end
			if a.allIn then more += a.allIn end
			if a.offWall then more += N.OffTheWall.more end
			if a.tips and a.tips[f] then more += N.Measure.more end
			if f.state == "knockdown" and has(by, "CrushingWeight") then more += N.CrushingWeight end
			local count = s.small and s.small.on == f and s.small.n or 0
			if a.kind == "light" or a.kind == "finisher" then
				if count == N.SevenSmallWounds - 1 and not blocking and armed(by, "SevenSmallWounds", "Light") then amount *= 2 end
			end
		end
	end
	local s = stateOf(f)
	if s.tough and s.tough > t and has(f, "ToughStart") then less += N.ToughStart.less end
	if has(f, "GlassEdge") then less -= N.GlassEdge end
	if s.stance and armed(f, "ChangeOfStance", "Medium") then less += s.stance == "Open" and -N.ChangeOfStance.share or N.ChangeOfStance.share end
	if f.blocking and not M.noGuard(f) and s.guardAt and t - s.guardAt >= N.WardensStance.after and has(f, "WardensStance") then less += N.WardensStance.less end
	if by and by ~= f then
		if a and apart(f, by) <= N.CloseQuarters.studs and class(by) ~= "Light" and armed(f, "CloseQuarters", "Light") then less += N.CloseQuarters.less end
		if has(f, "Duellist") and lone(f) then less += N.Duellist.share end
	end
	return amount * math.max(0, 1 + more) * math.max(0, 1 - less)
end

-- after the damage. before, after: f's health around it
function M.damaged(f: Fighter, by: Fighter?, before: number, after: number)
	local lost = before - after
	if lost <= 0 then return end
	local s = touch(f)
	s.hurtAt = FX.now()
	if by and by ~= f then
		local o = touch(by)
		s.hurtBy = by
		s.fight.foes, o.fight.foes = s.fight.foes or {}, o.fight.foes or {}
		s.fight.foes[by], o.fight.foes[f] = s.fight.foes[by] or FX.now(), o.fight.foes[f] or FX.now()
	end
	if after <= 0 or f.state == "downed" or f.state == "dead" then return end
	if lost >= N.BloodUp.damage and has(f, "BloodUp") then
		gain(f, N.BloodUp.stamina)
		if has(f, "PaidBack") and ready(s, "paidAt", N.PaidBack.every) then s.payBack = FX.now() + N.PaidBack.within end
	end
	if not s.fight.breath and after < f.hum.MaxHealth * N.SecondBreath and has(f, "SecondBreath") then
		s.fight.breath = true
		gain(f, math.huge)
	end
end

-- poise damage of a blow
function M.poise(f: Fighter, amount: number, by: Fighter, a: Swing, blocking: boolean?): number
	if a.kind == "finisher" and has(by, "HeavyHitter") then amount *= 1 + N.HeavyHitter end
	if a.late then amount *= 1 + N.LastWord end
	if blocking then
		if HEAVY[a.kind] and armed(by, "Shieldbreaker", "Heavy") then amount *= 1 + N.Shieldbreaker end
		if HEAVY[a.kind] and has(f, "Grip") then amount *= 1 - N.Grip end
	end
	return amount
end

---------------------------------------------------------------------------
-- Stuns
---------------------------------------------------------------------------
-- how long a stun lasts on f; 0: none at all. The opening a parry earns is never made shorter, nor the flinch that links a string of light blows
-- Heart of the Mountain: who stands still for a second is as firm as a rock
local function rock(f: Fighter): boolean
	local s = stateOf(f)
	return s.stillAt ~= nil and FX.now() - s.stillAt >= N.HeartOfTheMountain and has(f, "HeartOfTheMountain")
end
-- It Said No: the first thing in a fight that would hold f
local function no(f: Fighter): boolean
	if stateOf(f).fight.no or not has(f, "ItSaidNo") then return false end
	touch(f).fight.no = true
	return true
end
function M.stunFor(f: Fighter, seconds: number, reaction: string?): number
	if reaction == "parried" or reaction == "flinch" or f.atk then return seconds end -- a parry can also break the poise of the attacker: that is why f.atk
	local s, t = stateOf(f), FX.now()
	if s.cannotStun and t < s.cannotStun and has(f, "StillUnmoved") then return 0 end
	if reaction == "guardbreak" and f.blocking and not s.fight.notYet and has(f, "NotYet") then
		touch(f).fight.notYet = true
		f.poise = FX.maxPoise * N.NotYet
		f.guardBrokenUntil = 0
		return 0
	end
	if reaction ~= "guardbreak" and (rock(f) or no(f)) then return 0 end
	local share = 1
	if reaction == "stagger" and has(f, "QuickRecovery") then share -= N.QuickRecovery end
	if has(f, "ColdShoulder") then share *= 1 - N.ColdShoulder end
	if has(f, "Unmoved") and not touch(f).fight.unmoved then
		s.fight.unmoved = true
		share *= N.Unmoved
	end
	if has(f, "StillUnmoved") then s.cannotStun = t + seconds * share + N.StillUnmoved end
	return seconds * share
end

-- by's blow meets f in the middle of their own: does it leave them standing?
function M.armored(f: Fighter, by: Fighter, a: Swing): boolean
	local own = f.atk
	if not own then return false end
	if own.charging and a.kind == "light" and has(f, "WeightOfTheSwing") then return true end
	if f.state == "active" and by.state == "active" and not own.simple and armed(f, "TheBind", "Medium") then
		task.defer(FX.stun, by, 0.3, "flinch", (by.root.Position - f.root.Position))
		return true
	end
	return false
end

-- true: f is pushed back instead of falling
function M.onlyPushed(f: Fighter, dir: Vector3): boolean
	if rock(f) or no(f) then return true end
	if not (has(f, "OnlyPushed") and ready(stateOf(f), "pushedAt", N.OnlyPushed.every)) then return false end
	FX.push(f, dir, N.OnlyPushed.studs, 14)
	return true
end

---------------------------------------------------------------------------
-- Guard and parry
---------------------------------------------------------------------------
function M.parryFrames(f: Fighter, frames: number, by: Fighter?, a: Swing?): number
	if has(f, "NoGuard") then frames += N.NoGuard.frames end
	if a and a.move then
		local seen = stateOf(f).seen
		if seen and seen.move == a.move.id and seen.till > FX.now() and armed(f, "SameAgain", "Medium") then frames += N.SameAgain.frames end
	end
	return math.min(frames, N.MostParryFrames)
end
-- a guard that may still parry, but holds nothing back
function M.noGuard(f: Fighter): boolean
	return has(f, "NoGuard") or (stateOf(f).split or 0) > FX.now()
end
function M.guardUp(f: Fighter) stateOf(f).guardAt = FX.now() end

function M.parried(f: Fighter, by: Fighter, a: Swing)
	local s, t = touch(f), FX.now()
	touch(by)
	if a.held and has(f, "NeverRushed") then
		gain(f, N.NeverRushed.gain)
		lose(by, N.NeverRushed.lose)
	end
	if armed(f, "SteelRhythm", "Medium") then
		local r = s.rhythm
		s.rhythm = { n = math.min(N.SteelRhythm.most, (r and r.till > t and r.n or 0) + 1), till = t + N.SteelRhythm.time }
	end
	s.riposteTill = t + N.Riposte.time
	if has(f, "BattleReader") then
		s.fight.read = s.fight.read or {}
		s.fight.read[by] = (s.fight.read[by] or 0) + 1
		if s.fight.read[by] == N.BattleReader then M.tell(f, "Bars", { char = by.char, on = true }) end
	end
	local seen = s.seen
	if seen and a.move and seen.move == a.move.id and seen.till > t and armed(f, "OldAcquaintance", "Medium") then lose(by, N.OldAcquaintance) end
	if has(f, "Spellblade") then
		local char = f.char
		char:SetAttribute("Mana", math.min(char:GetAttribute("MaxMana") or 0, (char:GetAttribute("Mana") or 0) + N.Spellblade))
	end
	if has(f, "DancingGuard") then
		FX.each(function(g: Fighter) if FX.foe(f, g) and apart(f, g) <= N.DancingGuard.studs then M.slow(g, N.DancingGuard.slow, N.DancingGuard.time) end end)
	end
end

function M.blocked(f: Fighter, by: Fighter)
	touch(f)
	touch(by)
	local v, away = flat(f.root.AssemblyLinearVelocity), flat(f.root.Position - by.root.Position)
	if away.Magnitude > 0.1 and v:Dot(away.Unit) > 2 and has(f, "ThreeStepsBack") then gain(f, N.ThreeStepsBack) end
end
function M.guardBroken(f: Fighter, by: Fighter)
	if armed(by, "SplitTheShield", "Heavy") and f.state == "stunned" then stateOf(f).split = (f.stateUntil or FX.now()) + N.SplitTheShield end
end

---------------------------------------------------------------------------
-- A clean hit, before its reaction of by's swing a on f. broke: it broke a limb
---------------------------------------------------------------------------
function M.hit(f: Fighter, by: Fighter, a: Swing, broke: boolean?)
	local s, o, t = touch(by), touch(f), FX.now()
	s.hitAt = t
	o.small = nil
	if a.move then o.seen = { move = a.move.id, till = t + N.SameAgain.time } end
	if broke then
		o.fight.grudge = o.fight.grudge or {}
		o.fight.grudge[by] = true
	end
	if s.payBack and s.payBack > t then
		s.payBack = nil
		heal(by, N.PaidBack.health)
	end
	if a.riposte then
		s.riposteTill, a.riposte = nil, nil
		if has(by, "AnswerInKind") and ready(s, "answerAt", N.AnswerInKind.every) then heal(by, N.AnswerInKind.health) end
	end
	if a.kind == "light" then o.lightAt = t end
	if a.slot == "Light" and not a.counted then
		a.counted = true
		s.landed = (s.landed or 0) + 1
	end
	if a.saddle then
		a.saddle = nil
		s.saddleAt = nil
		FX.each(function(g: Fighter) if FX.foe(by, g) and apart(f, g) <= N.EmptySaddle.studs then FX.damagePoise(g, N.EmptySaddle.poise) end end)
	end
	if s.redHot and a.kind ~= "spell" and a.kind ~= "shock" then
		if s.redHot.till > t and armed(by, "RedIron", "Heavy") then
			M.burn(f, by, "Burning", N.RedIron.burn, N.RedIron.time)
			s.redHot.left -= 1
		else
			s.redHot.left = 0
		end
		if s.redHot.left <= 0 then
			s.redHot = nil
			by.char:SetAttribute("RedHot", nil)
		end
	end
	local mine = class(by)
	local sort = a.kind == "spell" and "ability" or a.kind == "heavy" and "heavy" or (a.kind == "light" or a.kind == "finisher") and "light" or nil
	if sort and armed(by, "ThreeGoodCuts", "Medium") then
		s.cuts = s.cuts and s.cuts.on == f and s.cuts or { on = f }
		s.cuts[sort] = t
		local since = t - N.ThreeGoodCuts.within
		if (s.cuts.ability or 0) >= since and (s.cuts.heavy or 0) >= since and (s.cuts.light or 0) >= since then
			s.cuts = nil
			FX.damagePoise(f, N.ThreeGoodCuts.poise)
		end
	end
	if a.kind == "heavy" and (a.charge or 0) >= 0.99 and armed(by, "BellRinger", "Heavy") then
		o.bellTill = t + N.BellRinger.time
		f.char:SetAttribute("Deaf", true)
	end
	if a.kind == "heavy" and s.weak and s.weak[f] then
		s.weak[f] = false
		f.char:SetAttribute("WeakPoint", nil)
		FX.damagePoise(f, N.FractureLine.poise)
	end
	if a.kind == "light" or a.kind == "finisher" then
		if mine == "Light" then
			local n = (s.small and s.small.on == f and s.small.n or 0) + 1
			s.small = { on = f, n = n % N.SevenSmallWounds }
			if f.sprinting and has(by, "Hamstring") then
				f.sprinting = false
				f.char:SetAttribute("Sprinting", false)
				o.lameTill, o.lameBy = t + N.Hamstring, { by = by, at = t }
				FX.speed(f)
			end
		end
	end
	if a.kind == "finisher" then
		if mine == "Light" then
			o.taps = o.taps or {}
			if has(by, "KnuckleTap") and t >= (o.taps[by] or 0) then
				o.taps[by] = t + N.KnuckleTap.every
				lose(f, N.KnuckleTap.stamina)
			end
			if has(by, "BleedingEdge") then M.burn(f, by, "Bleeding", N.BleedingEdge.damage, N.BleedingEdge.time) end
			local lame = o.lameBy
			if lame and lame.by == by and t - lame.at <= N.NowhereToRun.within and has(by, "NowhereToRun") and ready(s, "nowhereAt", N.NowhereToRun.every) then
				o.pinnedTill = t + N.NowhereToRun.time
			end
		elseif mine == "Medium" and has(by, "WideBerth") then
			FX.each(function(g: Fighter)
				if g ~= f and FX.foe(by, g) and apart(by, g) <= N.WideBerth.studs then
					local away = flat(g.root.Position - by.root.Position)
					FX.push(g, away.Magnitude > 0.1 and away.Unit or by.root.CFrame.LookVector, N.WideBerth.push, 14)
				end
			end)
		end
	elseif a.kind == "heavy" and mine == "Heavy" and has(by, "TreeFeller") then
		o.felled = o.felled or {}
		local mark = o.felled[by]
		if mark and mark.rest and t < mark.rest then return end
		if mark and mark.at and t - mark.at <= N.TreeFeller.within then
			o.felled[by] = { rest = t + N.TreeFeller.every }
			task.defer(function() -- after the blow's own reaction
				if f.state ~= "downed" and f.state ~= "dead" and f.state ~= "knockdown" then
					FX.stun(f, N.TreeFeller.kneel, "stagger", flat(f.root.Position - by.root.Position))
				end
			end)
		else
			o.felled[by] = { at = t }
		end
	end
end

---------------------------------------------------------------------------
-- Dodging and moving
---------------------------------------------------------------------------
function M.canDodge(f: Fighter): boolean return (stateOf(f).pinnedTill or 0) <= FX.now() end
function M.canSprint(f: Fighter): boolean return (stateOf(f).lameTill or 0) <= FX.now() end

-- what this dodge costs f. pay = false: only asking
function M.dodgeCost(f: Fighter, cost: number, pay: boolean?): number
	local s, t = stateOf(f), FX.now()
	if s.hitAt and t - s.hitAt <= N.FreeStep.within and t >= (s.freeStepAt or 0) and has(f, "FreeStep") then
		if pay then s.freeStepAt = t + N.FreeStep.every end
		cost = 0
	end
	if has(f, "NoGuard") then cost *= N.NoGuard.dodge end
	if f.hum.Health >= f.hum.MaxHealth - 0.5 and has(f, "Untouched") then cost *= 1 - N.Untouched end
	if f.resolve < cost and f.hum.Health > N.EmptyLungs and has(f, "EmptyLungs") then
		if pay then f.hum.Health -= N.EmptyLungs end
		return 0
	end
	if pay then s.lastDodge = { at = t, cost = cost } end
	return cost
end
-- f slipped by's blow, which met them `into` seconds into the dodge
function M.dodged(f: Fighter, by: Fighter, into: number)
	touch(f)
	touch(by)
	if into <= N.LastMoment and armed(f, "OffBalance", "Light") then FX.damagePoise(by, N.OffBalance) end
end

function M.slow(f: Fighter, share: number, seconds: number)
	if has(f, "HoldFast") then share *= 1 - N.HoldFast end
	if has(f, "ColdShoulder") then seconds *= 1 - N.ColdShoulder end
	local s, t = stateOf(f), FX.now()
	if s.slow and s.slow.till > t and s.slow.share > share then return end
	s.slow = { share = share, till = t + seconds }
	FX.speed(f)
end
-- Clean Slate
function M.unslow(f: Fighter)
	local s = stateOf(f)
	s.slow, s.lameTill, s.pinnedTill = nil, nil, nil
	FX.speed(f)
end
function M.speed(f: Fighter, speed: number): number
	local slow, held = stateOf(f).slow, f.char:GetAttribute("HeldMul")
	if type(held) == "number" and held > 0 and held < 1 and has(f, "HoldFast") then speed *= (1 - (1 - held) * (1 - N.HoldFast)) / held end
	if stateOf(f).following then speed *= 1 + N.RedThread.faster end
	return slow and slow.till > FX.now() and speed * (1 - slow.share) or speed
end
function M.blockSpeed(f: Fighter, speed: number, full: number): number return has(f, "MovingWall") and full or speed end
function M.pushMul(f: Fighter): number return rock(f) and 0 or has(f, "Rooted") and 1 - N.Rooted or 1 end

---------------------------------------------------------------------------
-- Questions of the other scripts
---------------------------------------------------------------------------
local function of(who: any): Fighter? return bodies[who] or bodies[who and who.Character] end -- a character or a player

-- groups (GroupCards puts the real ones here): what a blow is worth between friends; somebody near takes the wound
function M.share(_attacker: any, _target: any): number return 1 end
function M.burden(_f: Fighter, _limb: string): boolean return false end
-- is a player (or a dummy's model) in a fight? Blows within the last seconds, or lying down
function M.fighting(who: any): boolean
	local f = of(who)
	local s = f and states[f]
	return f ~= nil and f.state ~= "dead" and (f.state == "downed" or s ~= nil and fighting(s))
end
-- the admin menu: the model of the nearest body without a player
function M.nearestDummy(player: any, test: (any) -> boolean): any
	local f = of(player)
	local best, far = nil, 60
	if f then
		FX.each(function(g: Fighter) if not g.player and g.state ~= "dead" and apart(f, g) < far and test(g.char) then best, far = g.char, apart(f, g) end end)
	end
	return best
end

-- LimbService: the chance that this blow wounds. blow "Ending" is the last one of a light chain
function M.woundChance(attacker: any, target: any, blow: string?, chance: number): number
	local f = of(attacker)
	local s = f and states[f]
	if blow == "Ending" and f and s and (s.strokes or 0) > 1 and (s.landed or 0) >= s.strokes - 1 and armed(f, "PaperCuts", "Light") then chance += N.PaperCuts end
	return chance * M.share(attacker, target)
end
-- healing is about to reach someone. True: it comes later and stronger, through give(amount)
function M.medicine(char: any, amount: number, give: (number) -> ()): boolean
	local f = of(char)
	if not f or not fighting(stateOf(f)) or not has(f, "LateMedicine") then return false end
	local s = stateOf(f)
	s.medicine = s.medicine or {}
	table.insert(s.medicine, { at = FX.now() + N.LateMedicine.after, amount = amount * (1 + N.LateMedicine.more), give = give })
	return true
end
-- Turn the Page: another spell in a slot in the middle of a fight, once. done() runs when the page has turned
function M.turnPage(player: any, done: () -> ()): boolean
	local f = of(player)
	if not f or f.state ~= "idle" or not has(f, "TurnThePage") or not fighting(stateOf(f)) or stateOf(f).fight.page then return false end
	stateOf(f).fight.page = true
	task.delay(N.TurnThePage, function() if f.char.Parent and f.hum.Health > 0 and f.state ~= "downed" then done() end end)
	return true
end
-- GameServer: a bandage was hit. True: it was only a light blow, the bandage stays
function M.unshaken(char: any): boolean
	local f = of(char)
	if not f or not has(f, "ThickSkin") then return false end
	local s = stateOf(f)
	return s.lightAt ~= nil and s.hurtAt ~= nil and math.abs(s.hurtAt - s.lightAt) < 0.05
end
function M.bandageTime(player: any, seconds: number): number return PROG.awake(player, "FieldDressing") and seconds * N.FieldDressing or seconds end
-- mining and skinning: does the work go on although they were hit? For a moment after it nothing about the blow counts
function M.steady(player: any, hit: boolean?): boolean
	local f = of(player)
	if not f then return false end
	local s, t = stateOf(f), FX.now()
	if (s.steadyTill or 0) > t then return true end
	if not hit or not has(f, "SteadyHands") or not ready(s, "steadyAt", N.SteadyHands.every) then return false end
	s.steadyTill = t + N.SteadyHands.grace
	return true
end
-- death: does the bag stay shut, because someone far above them did it?
function M.spared(player: any): boolean
	local life = lives[player]
	local by = life and life.killer
	if not by or by == player or type(by) == "string" or FX.now() - (life.killedAt or -math.huge) > N.BeneathYou.within then return false end
	return PROG.awake(player, "BeneathYou") and PROG.rating(by) - PROG.rating(player) >= N.BeneathYou.above
end
-- limbs: a limb is about to break. False: the scar holds
function M.breaks(char: any, limb: string): boolean
	local f = of(char)
	local life = f and f.player and lives[f.player]
	local scar = life and life.scars and life.scars[limb]
	if scar and scar > FX.now() and has(f, "ScarTissue") and M.roll() < N.ScarTissue.chance then return false end
	return not (f and M.burden(f, limb))
end
function M.healed(char: any, limb: string)
	local f = of(char)
	if not (f and f.player) then return end
	local life = lives[f.player] or {}
	lives[f.player] = life
	life.scars = life.scars or {}
	;(life.scars :: any)[limb] = FX.now() + N.ScarTissue.time
end
-- seconds a limb that just broke keeps working
function M.stubborn(char: any, limb: string): number
	local f = of(char)
	if not f or not has(f, "StubbornBones") then return 0 end
	local s = touch(f)
	if s.fight["bone" .. limb] then return 0 end
	s.fight["bone" .. limb] = true
	return N.StubbornBones
end
-- hunting
function M.skinTime(player: any, seconds: number): number
	local f = of(player)
	return f and armed(f, "FieldButcher", "Light") and seconds * N.FieldButcher or seconds
end
-- does a wild animal of this level leave them alone, because they face it and walk? angryFor: seconds since they hurt it
function M.cowed(player: any, at: Vector3, level: number, angryFor: number): boolean
	local f = of(player)
	if not f or angryFor < N.StareItDown.angry or not has(f, "StareItDown") or level >= PROG.rating(player) then return false end
	local to = flat(at - f.root.Position)
	if to.Magnitude < 0.1 or f.sprinting or flat(f.root.AssemblyLinearVelocity).Magnitude > N.StareItDown.speed then return false end
	return f.root.CFrame.LookVector:Dot(to.Unit) >= N.StareItDown.dot
end

-- spells. f begins to charge this one: who has met it before reads its name
local function knows(g: Fighter, id: string): boolean
	local life = g.player and lives[g.player]
	return life ~= nil and life.spells ~= nil and life.spells[id] == true and has(g, "MarginNotes")
end
function M.begins(f: Fighter, id: string)
	FX.each(function(g: Fighter)
		if g ~= f and knows(g, id) and FX.foe(g, f) and apart(f, g) <= N.MarginNotes then M.tell(g, "Named", { char = f.char, id = id }) end
	end)
end
-- what became of a spell of f on g: "hit", "dodged", "blocked", "parried"
function M.answered(g: Fighter, f: Fighter, id: string, group: string, what: string)
	if what == "hit" then
		if g.player then
			local life = lives[g.player] or {}
			lives[g.player] = life
			life.spells = life.spells or {}
			;(life.spells :: any)[id] = true
		end
		if group == "Blood" and has(f, "RedThread") and not has(g, "SoftFeet") then -- who walks on soft feet leaves no tracks
			stateOf(f).thread = { on = g, till = FX.now() + N.RedThread.time, next = 0, steps = {} }
			M.tell(f, "Thread", { char = g.char, time = N.RedThread.time })
		end
	elseif (what == "dodged" or what == "blocked") and knows(g, id) and has(g, "ToldYouSo") then
		local char = g.char
		char:SetAttribute("Mana", math.min(char:GetAttribute("MaxMana") or 0, (char:GetAttribute("Mana") or 0) + N.ToldYouSo))
	end
end

---------------------------------------------------------------------------
-- What a card lets its owner see: looked up twice a second, sent only when it changed
---------------------------------------------------------------------------
-- a creature that would come for you; a hare or a deer is no danger
local function wild(g: Fighter): boolean
	local def = g.creature and K.Creatures[g.creature]
	return def == nil or def.behaviour ~= "flee"
end
-- a creature or a bandit that means harm
function M.wild(g: Fighter): boolean return g.creature ~= nil and wild(g) or g.char:GetAttribute("NpcMode") == "bandit" end
local function look(f: Fighter, s: State, t: number)
	local function show(what: string, on: boolean, studs: number, test: ((Fighter) -> boolean)?)
		local list, key = {}, {}
		if on then
			FX.each(function(g: Fighter)
				if g ~= f and g.state ~= "dead" and apart(f, g) <= studs and (not test or test(g)) then table.insert(list, g.char) key[g.char] = true end
			end)
		end
		s.shown = s.shown or {}
		local old = s.shown[what] or {}
		local same = true
		for c in pairs(old) do if not key[c] then same = false end end
		for c in pairs(key) do if not old[c] then same = false end end
		s.shown[what] = key
		if not same then M.tell(f, "See", { what = what, list = list }) end
	end
	local function foe(g: Fighter): boolean return FX.foe(f, g) end
	if has(f, "StoneSense") then
		local veins = jobs().nearVeins(f.player, f.root.Position, N.StoneSense)
		local key = {}
		for _, v in ipairs(veins) do key[v] = true end
		local same = true
		for v in pairs(s.veins or {}) do if not key[v] then same = false end end
		for v in pairs(key) do if not (s.veins and s.veins[v]) then same = false end end
		s.veins = key
		-- told again now and then: a vein that had not streamed in yet reached the player as nothing
		if not same or #veins > 0 and t >= (s.veinsAt or 0) then
			s.veinsAt = t + N.SeeAgain
			M.tell(f, "See", { what = "StoneSense", list = veins })
		end
	elseif s.veins then
		s.veins = nil
		M.tell(f, "See", { what = "StoneSense", list = {} })
	end
	show("LoudHeart", f.hum.Health < f.hum.MaxHealth * N.LoudHeart.below and has(f, "LoudHeart"), N.LoudHeart.studs, foe)
	show("WarmShapes", FX.night() and has(f, "WarmShapes"), N.WarmShapes, function(g) return g.player ~= nil or g.creature ~= nil end)
	show("Canary", f.player:GetAttribute("InCave") ~= nil and has(f, "Canary"), N.Canary, function(g)
		return g.player == nil and foe(g) and M.wild(g)
	end)
	if has(f, "LongGame") then
		for g, since in pairs(fighting(s) and s.fight.foes or {}) do
			s.fight.studied = s.fight.studied or {}
			if g.player and not s.fight.studied[g] and t - since >= N.LongGame then
				s.fight.studied[g] = true
				M.tell(f, "Skills", { char = g.char, player = g.player, on = true })
			end
		end
	end
	if not fighting(s) and s.reading then
		s.reading = nil
		M.tell(f, "Bars", { on = false })
		M.tell(f, "Skills", { on = false })
	elseif fighting(s) and (s.fight.read or s.fight.studied) then
		s.reading = true
	end
end

-- Red Thread and Follow the Red: where the bleeding one walked, and whether f runs along it
local function follow(f: Fighter, s: State, t: number)
	local th = s.thread
	local on = false
	if th and (t >= th.till or th.on.state == "dead") then
		s.thread, th = nil, nil
	end
	if th then
		if t >= th.next then
			th.next = t + N.RedThread.every
			table.insert(th.steps, th.on.root.Position)
		end
		if has(f, "FollowTheRed") and f.sprinting then
			for i = 1, #th.steps - 1 do if flat(th.steps[i] - f.root.Position).Magnitude <= N.RedThread.near then on = true break end end
		end
	end
	if on ~= (s.following == true) then
		s.following = on or nil
		FX.speed(f)
	end
end

function M.shake(_at: Vector3, _studs: number, _seconds: number) end -- AbilityService draws it
-- Let It Fall: the blow that came down with f strikes the ground
local function land(f: Fighter, s: State, a: Swing)
	local at, t = f.root.Position, FX.now()
	local atk = { Damage = (a.atk and a.atk.Damage or 0) * N.LetItFall.share, Poise = (a.atk and a.atk.Poise or 0) * N.LetItFall.share }
	FX.each(function(g: Fighter)
		if FX.foe(f, g) and not a.hits[g] and g.state ~= "downed" and flat(g.root.Position - at).Magnitude <= N.LetItFall.studs and math.abs(g.root.Position.Y - at.Y) <= 6 then
			FX.hit(f, g, { kind = "shock", slot = "Card", move = { id = "LetItFall" }, atk = atk, charge = 0, dmgMul = 1, hits = {}, wdef = a.wdef, set = a.set })
		end
	end)
	if has(f, "Aftershock") then s.broken = { at = at, till = t + N.Aftershock.time } end
	M.shake(at, N.LetItFall.studs, has(f, "Aftershock") and N.Aftershock.time or 0)
end

---------------------------------------------------------------------------
-- What runs on
---------------------------------------------------------------------------
-- bleeding or burning: one of a kind on a fighter at a time
function M.burn(f: Fighter, by: Fighter, kind: string, damage: number, seconds: number)
	local s = stateOf(f)
	s.ills = s.ills or {}
	if s.ills[kind] then return end
	if kind == "Bleeding" and has(f, "Clotting") then
		seconds *= N.Clotting
		damage *= N.Clotting
	end
	if kind ~= "Bleeding" and has(f, "SlowBlood") then
		seconds *= N.SlowBlood
		damage *= N.SlowBlood
	end
	s.ills[kind] = { by = by, left = math.floor(seconds + 0.5), each = damage / math.max(1, math.floor(seconds + 0.5)), at = FX.now() + 1 }
	f.char:SetAttribute(kind, true)
end

-- how fast stamina comes back
function M.regen(f: Fighter): number
	local s = stateOf(f)
	local more = s.stillAt and FX.now() - s.stillAt >= N.LeanOnIt.wait and armed(f, "LeanOnIt", "Heavy") and 1 + N.LeanOnIt.more or 1
	return s.bellTill and s.bellTill > FX.now() and more * (1 - N.BellRinger.less) or more
end

function M.cure(f: Fighter, kind: string)
	local s = states[f]
	if not (s and s.ills and s.ills[kind]) then return end
	s.ills[kind] = nil
	f.char:SetAttribute(kind, nil)
end

function M.tick(f: Fighter)
	local s = states[f]
	if not s then
		if not (f.player or f.cards) then return end
		s = stateOf(f)
	end
	local t = FX.now()
	if s.ills then
		for kind, ill in pairs(s.ills) do
			if f.state == "dead" or f.state == "downed" then
				s.ills[kind] = nil
				f.char:SetAttribute(kind, nil)
			elseif t >= ill.at then
				ill.at += 1
				ill.left -= 1
				if ill.left <= 0 then
					s.ills[kind] = nil
					f.char:SetAttribute(kind, nil)
				end
				FX.hurt(f, ill.each * (kind == "Burning" and f.sprinting and has(ill.by, "Kindling") and 1 + N.Kindling or 1), ill.by, { Ill = kind })
			end
		end
	end
	if s.slow and s.slow.till <= t then
		s.slow = nil
		FX.speed(f)
	end
	if s.bellTill and t >= s.bellTill then
		s.bellTill = nil
		f.char:SetAttribute("Deaf", nil)
	end
	while s.medicine and s.medicine[1] and t >= s.medicine[1].at do
		local m = table.remove(s.medicine, 1)
		if f.state ~= "dead" and f.state ~= "downed" then m.give(m.amount) end
	end
	if s.dying and t >= s.dying.till then
		local by = s.dying.by
		s.dying = nil
		if f.state ~= "dead" and f.state ~= "downed" then FX.finish(f, by) end
	end
	if not (f.player or f.cards) or f.state == "dead" or f.state == "downed" then return end
	if flat(f.root.AssemblyLinearVelocity).Magnitude > 0.5 then s.stillAt = nil elseif not s.stillAt then s.stillAt = t end
	local move = f.char:GetAttribute("Parkour")
	if move == "wallrunL" or move == "wallrunR" then s.wallAt = t end
	if s.falling and not FX.airborne(f) then
		local a = s.falling
		s.falling = nil
		if f.atk == a and f.state ~= "windup" then land(f, s, a) elseif f.atk == a then s.falling = a end -- it strikes when the blow does
	elseif s.falling and f.atk ~= s.falling then
		s.falling = nil
	end
	if s.broken then
		if t >= s.broken.till then s.broken = nil else
			FX.each(function(g: Fighter)
				if FX.foe(f, g) and flat(g.root.Position - s.broken.at).Magnitude <= N.LetItFall.studs and not (s.slowed and (s.slowed[g] or 0) > t) then
					s.slowed = s.slowed or {}
					s.slowed[g] = t + 0.25
					M.slow(g, N.Aftershock.slow, 0.35)
				end
			end)
		end
	end
	if s.thread or s.following then follow(f, s, t) end
	if f.atk and f.atk.seam and f.state == "active" then
		f.atk.seam = nil
		if f.player then jobs().seam(f.player, f.root.Position, f.root.CFrame.LookVector) end
	end
	if f.player and t >= (s.eyesAt or 0) then
		s.eyesAt = t + 0.5
		look(f, s, t)
		if has(f, "BiteTheTongue") or s.hides then
			s.hides = has(f, "BiteTheTongue") or nil
			local want = s.hides and f.hum.Health >= f.hum.MaxHealth * N.BiteTheTongue and Enum.HumanoidHealthDisplayType.AlwaysOff or Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
			if f.hum.HealthDisplayType ~= want then f.hum.HealthDisplayType = want end
		end
		local seat = f.hum.SeatPart
		local horse = seat and seat.Parent
		local gallop = horse and horse:GetAttribute("GallopSpeed")
		if gallop and flat(seat.AssemblyLinearVelocity).Magnitude >= gallop * N.EmptySaddle.gallop then s.gallopAt = t end
		-- Red Iron: standing still with the weapon at a fire
		if s.stillAt and t - s.stillAt >= N.RedIron.hold and not s.redHot and f.state == "idle" and armed(f, "RedIron", "Heavy") and FX.fire(f.root.Position, N.RedIron.near) then
			s.redHot = { left = N.RedIron.hits, till = t + N.RedIron.lasts }
			f.char:SetAttribute("RedHot", true)
			FX.say(f, "Your weapon glows. Its next three hits burn.")
		elseif s.redHot and s.redHot.till <= t then
			s.redHot = nil
			f.char:SetAttribute("RedHot", nil)
		end
	end
	if f.hum.SeatPart then s.seated = true elseif s.seated then
		s.seated = nil
		if s.gallopAt and t - s.gallopAt <= 1 then s.saddleAt = t end
	end
	if (s.fight.foes or s.weak) and t >= (s.lookAt or 0) then -- the weak point of who you have fought for a while
		s.lookAt = t + 0.5
		local on = fighting(s) and has(f, "FractureLine")
		s.weak = s.weak or setmetatable({}, { __mode = "k" }) -- true: it shows, false: already struck
		if on then
			for g, since in pairs(s.fight.foes or {}) do
				if s.weak[g] == nil and t - since >= N.FractureLine.after and g.state ~= "dead" and g.state ~= "downed" then
					s.weak[g] = true
					g.char:SetAttribute("WeakPoint", true)
				end
			end
		else
			for g, shows in pairs(s.weak) do
				if shows then
					s.weak[g] = nil
					g.char:SetAttribute("WeakPoint", nil)
				end
			end
		end
	end
	if f.resolve < 1 and has(f, "SecondWind") then
		local third = has(f, "ThirdWind")
		if ready(s, "windAt", N.SecondWind.every - (third and N.SecondWind.sooner or 0)) then
			gain(f, N.SecondWind.stamina)
			if third then f.poise = math.min(FX.maxPoise, f.poise + N.SecondWind.poise) end
		end
	end
	if f.sprinting and f.state == "idle" and t >= (s.shoulderAt or 0) and has(f, "ShoulderFirst") then
		FX.each(function(g: Fighter)
			if t >= (s.shoulderAt or 0) and FX.foe(f, g) and g.state == "stunned" and apart(f, g) <= N.ShoulderFirst.studs then
				local way = flat(g.root.Position - f.root.Position)
				if way.Magnitude < 0.5 or way.Unit:Dot(f.root.CFrame.LookVector) > 0.5 then
					s.shoulderAt = t + N.ShoulderFirst.every
					FX.knockdown(g, way.Magnitude > 0.1 and way.Unit or f.root.CFrame.LookVector, 4)
				end
			end
		end)
	end
end

return M
]=] })
table.insert(NEW, { path = 'ServerScriptService.AbilityService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: using abilities in a fight: charge, sign, hit, answer. The server decides everything; AbilityClient sends keys and draws. What each ability does: AbilityDeeds.
-- Dependencies: ProgressionService (what a player has equipped), SkillService (XP, heals, shields), SpellService (mana), AbilityDeck, ProgressionConfig, CardEffects, AbilityDeeds, CardDeeds; CombatServer lends its hands through bind.
-- Public API: bind(fx), over(cards) -> the hooks CombatServer calls, start(), hold(f, slot, aim), release(f, aim), drop(f, why), setBack(f), casting(f), step(), use(f, id, aim, full); helpers for AbilityDeeds: see "What a deed may do".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Progression = ReplicatedStorage:WaitForChild("Progression")
local C = require(Progression:WaitForChild("ProgressionConfig")) :: any
local R = require(Progression:WaitForChild("ProgressionRules")) :: any
local Deck = require(Progression:WaitForChild("AbilityDeck")) :: any
local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local S = require(ServerScriptService:WaitForChild("SkillService")) :: any
local SPELL = require(ServerScriptService:WaitForChild("SpellService")) :: any
local LIMBS = require(ServerScriptService:WaitForChild("LimbService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any
local K = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillConfig")) :: any

type Fighter = any -- CombatServer's own state table of a fighter
type Cast = any
type Dict = { [any]: any }

local N = C.Abilities.Cast -- every number of casting lies in ProgressionConfig

local A = {}
local FX: any = nil
local DEEDS: any = nil
local CDEEDS: any = nil -- the cards you use yourself (CardDeeds)
local remote: RemoteEvent? = nil

local casts: { [Fighter]: Cast } = {}
local mods: { [Fighter]: { [string]: Dict } } = {} -- what lies on a fighter for a while
local fought: { [Fighter]: { [Fighter]: number } } = setmetatable({}, { __mode = "k" }) :: any
local ready: { [any]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any -- per player (or fighter): ability -> when it is ready
local soon: { Dict } = {} -- things to do later: { at, fn }
local zones: { Dict } = {}
local arts: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any -- what the cards of magic count: signs, the last spells
local taken: { [Fighter]: { Dict } } = setmetatable({}, { __mode = "k" }) :: any -- damage of the last seconds, for abilities that count it

local function flat(v: Vector3): Vector3 return Vector3.new(v.X, 0, v.Z) end
local function alive(f: Fighter?): boolean return f ~= nil and f.char.Parent ~= nil and f.state ~= "dead" and f.state ~= "downed" end
local function key(f: Fighter): any return f.player or f end
A.flat, A.alive = flat, alive
local P = N.Cards
local function art(f: Fighter): Dict
	local s = arts[f]
	if not s then
		s = { signs = 0, row = {}, full = 0 }
		arts[f] = s
	end
	return s
end
function A.card(f: Fighter, id: string): boolean return CARDS.has(f, id) end
local card = A.card
local function setSigns(f: Fighter, n: number)
	art(f).signs = n
	f.char:SetAttribute("Signs", n > 0 and n or nil)
end
local function raining(): boolean
	local now = ReplicatedStorage:GetAttribute("W_To")
	return now == "Rain" or now == "Storm"
end

---------------------------------------------------------------------------
-- Telling the clients
---------------------------------------------------------------------------
local function show(at: Vector3, kind: string, data: Dict)
	if not remote then return end
	for _, p in ipairs(Players:GetPlayers()) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - at).Magnitude <= N.ShowRange then remote:FireClient(p, kind, data) end
	end
end
local function tell(f: Fighter, kind: string, data: Dict?)
	if remote and f.player then remote:FireClient(f.player, kind, data) end
end
A.show, A.tell = show, tell

---------------------------------------------------------------------------
-- What lies on a fighter for a while (mods). Fields: see `over`
---------------------------------------------------------------------------
function A.gentle(_f: Fighter, _g: Fighter): boolean return false end -- friends of one group, whose blows count for less (GroupCards puts the real ones here)
function A.mates(_f: Fighter, _g: Fighter): boolean return false end
function A.mod(f: Fighter, name: string, seconds: number, fields: Dict?): Dict
	local list = mods[f]
	if not list then
		list = {}
		mods[f] = list
	end
	local m: Dict = fields or {}
	m.name, m.till = name, FX.now() + seconds
	if m.bad and (m.by and A.gentle(m.by, f) or A.spared(f)) then -- between friends nothing bad stays
		m.till = 0
		return m
	end
	if m.bad and m.speed and m.by and CARDS.stateOf(f).calm == m.by then m.speed = nil end -- Say It Aloud: the one you named can't slow you
	if m.bad and m.speed and CARDS.has(f, "HoldFast") then m.speed = 1 - (1 - m.speed) * 0.75 end
	list[name] = m
	if m.attr then f.char:SetAttribute(m.attr, m.value == nil and true or m.value) end
	if m.speed then FX.speed(f) end
	return m
end
function A.has(f: Fighter, name: string): Dict?
	local m = mods[f] and mods[f][name]
	return m and m.till > FX.now() and m or nil
end
function A.unmod(f: Fighter, name: string, early: boolean?)
	local m = mods[f] and mods[f][name]
	if not m then return end
	mods[f][name] = nil
	if m.attr then
		-- another one may still ask for the same thing
		local still = nil
		for _, o in pairs(mods[f]) do if o.attr == m.attr and o.till > FX.now() then still = o end end
		f.char:SetAttribute(m.attr, still and (still.value == nil and true or still.value) or nil)
	end
	if m.speed then FX.speed(f) end
	if m.ends then m.ends(early == true) end
end
function A.modsOf(f: Fighter): { [string]: Dict } return mods[f] or {} end
-- the product of one field over everything that lies on f
local function product(f: Fighter, field: string): number
	local v, t = 1, FX.now()
	for _, m in pairs(mods[f] or {}) do
		if m[field] and m.till > t then v *= m[field] end
	end
	return v
end
local function any(f: Fighter, field: string): Dict?
	local t = FX.now()
	for _, m in pairs(mods[f] or {}) do
		if m[field] and m.till > t then return m end
	end
	return nil
end
A.any = any

---------------------------------------------------------------------------
-- What a deed may do
---------------------------------------------------------------------------
function A.now(): number return FX.now() end
-- who acts right now: what they do to a friend of their group holds nobody, pushes nobody and throws nobody, while blows between them count for less
local acting: Fighter? = nil
local function as(f: Fighter?, fn: (...any) -> (), ...: any)
	local was = acting
	acting = f
	fn(...)
	acting = was
end
local function spared(g: Fighter): boolean return acting ~= nil and A.gentle(acting, g) end
A.spared = spared
function A.later(seconds: number, fn: () -> ())
	local who = acting
	table.insert(soon, { at = FX.now() + seconds, fn = who and function() as(who, fn) end or fn })
end
function A.of(char: any): Fighter? return FX.of(char) end

local eyes = RaycastParams.new()
eyes.FilterType = Enum.RaycastFilterType.Exclude
eyes.RespectCanCollide = true
-- walls count, bodies do not
local function wall(from: Vector3, to: Vector3): RaycastResult?
	local skip = {}
	FX.each(function(g) table.insert(skip, g.char) end)
	eyes.FilterDescendantsInstances = skip
	return workspace:Raycast(from, to - from, eyes)
end
A.wall = wall
local function sees(f: Fighter, g: Fighter): boolean
	return wall(f.root.Position + Vector3.new(0, 1.5, 0), g.root.Position + Vector3.new(0, 1, 0)) == nil
end

-- friend: a player who has not traded blows with you lately
function A.friendly(f: Fighter, g: Fighter): boolean
	if f == g then return true end
	if A.mates(f, g) then return true end
	if not (g.player or g.friend) then return false end
	local t, a, b = FX.now(), fought[f], fought[g]
	return t - (a and a[g] or -math.huge) > N.FriendAfter and t - (b and b[f] or -math.huge) > N.FriendAfter
end
function A.gap(f: Fighter, g: Fighter): number return math.max(0, (g.root.Position - f.root.Position).Magnitude - (g.hitRadius or N.Body)) end

local function hiddenFrom(f: Fighter, g: Fighter): boolean
	local m = any(g, "veil")
	return m ~= nil and (g.root.Position - f.root.Position).Magnitude > m.veil
end

-- the one in front within range, nearest to where f looks
function A.aimed(f: Fighter, dir: Vector3, range: number, dot: number?, want: string?): Fighter?
	local best, score = nil, -math.huge
	FX.each(function(g: Fighter)
		if g == f then return end
		local friend = want == "friend" or want == "fallen"
		if want == "fallen" and not A.mates(f, g) or friend and not A.friendly(f, g) or not friend and (not FX.foe(f, g) or A.gentle(f, g)) then return end
		if (want == "fallen") ~= (g.state == "downed") or hiddenFrom(f, g) then return end
		local off = g.root.Position - f.root.Position
		local d = A.gap(f, g)
		if d > range then return end
		local face = flat(off).Magnitude < 0.5 and 1 or flat(off).Unit:Dot(dir)
		if face < (dot or N.Aim) then return end
		local s = face * 40 - d
		if s > score and sees(f, g) then best, score = g, s end
	end)
	return best
end
-- everyone f may harm around a point; reach counts from their skin
function A.near(f: Fighter, at: Vector3, radius: number, tall: number?): { Fighter }
	local out = {}
	FX.each(function(g: Fighter)
		if not (alive(g) and FX.foe(f, g)) then return end
		local off = g.root.Position - at
		if flat(off).Magnitude <= radius + (g.hitRadius or N.Body) and math.abs(off.Y) <= (tall or N.Tall) + (g.hitHalf or 0) then table.insert(out, g) end
	end)
	return out
end
function A.friends(f: Fighter, radius: number): { Fighter }
	local out = {}
	FX.each(function(g: Fighter)
		if alive(g) and A.friendly(f, g) and (g.root.Position - f.root.Position).Magnitude <= radius then table.insert(out, g) end
	end)
	return out
end
-- the ground where f aims, at most range away
function A.ground(f: Fighter, dir: Vector3, range: number): Vector3
	local from = f.root.Position
	local hit = wall(from, from + dir * range)
	local at = hit and hit.Position - dir * 2 or from + dir * range
	local floor = wall(at + Vector3.new(0, 4, 0), at - Vector3.new(0, 40, 0))
	return floor and floor.Position or Vector3.new(at.X, from.Y - 3, at.Z)
end

function A.heal(c: Cast?, g: Fighter, amount: number)
	if not alive(g) or amount <= 0 then return end
	local f = c and c.f or g
	S.heal(f.player, g.char, amount * (c and c.power or 1))
end
function A.gain(f: Fighter, what: string, amount: number): number
	if what == "mana" then
		local had = f.char:GetAttribute("Mana") or 0
		local new = math.clamp(had + amount, 0, f.char:GetAttribute("MaxMana") or had)
		f.char:SetAttribute("Mana", new)
		return new - had
	end
	local had = f.resolve
	f.resolve = math.clamp(had + amount, 0, f.char:GetAttribute("MaxResolve") or 100)
	return f.resolve - had
end
function A.burn(c: Cast, g: Fighter, damage: number, seconds: number) CARDS.burn(g, c.f, "Burning", damage, seconds) end
function A.bleed(c: Cast, g: Fighter, damage: number, seconds: number) CARDS.burn(g, c.f, "Bleeding", damage, seconds) end
function A.slow(c: Cast, g: Fighter, share: number, seconds: number)
	if any(g, "sturdy") or A.gentle(c.f, g) then return end
	A.mod(g, "Slow", seconds, { speed = 1 - share, bad = true, by = c.f })
end
local function held(g: Fighter): boolean return spared(g) or any(g, "sturdy") ~= nil or any(g, "anchor") ~= nil end
function A.push(g: Fighter, dir: Vector3, studs: number, frames: number?)
	if held(g) or flat(dir).Magnitude < 0.01 then return end
	FX.push(g, flat(dir).Unit, studs * CARDS.pushMul(g), frames or 14)
end
function A.pull(c: Cast, g: Fighter, studs: number)
	local off = flat(c.f.root.Position - g.root.Position)
	A.push(g, off, math.min(studs, math.max(0, off.Magnitude - 3)))
	if c.def.group == "Sea" and card(c.f, "OffYourFeet") then A.mod(g, "OffFeet", P.OffYourFeet, { bad = true, by = c.f, noDodge = true, attr = "NoJump" }) end
end
function A.stop(g: Fighter, seconds: number, dir: Vector3?)
	if alive(g) and not any(g, "sturdy") and not spared(g) then FX.stun(g, seconds, "stagger", dir or Vector3.zero) end
end
function A.knock(g: Fighter, dir: Vector3, studs: number?)
	if not alive(g) or any(g, "sturdy") or any(g, "steady") or spared(g) then return end
	if g.noKnockdown then return FX.stun(g, 0.55, "stagger", dir) end
	if CARDS.onlyPushed(g, dir) then return end
	FX.knockdown(g, dir, held(g) and 0 or studs or 3)
end
-- throws a fighter through the air: a player's own body moves on their machine, everyone else is slid
function A.toss(g: Fighter, dir: Vector3, studs: number, up: number?)
	if held(g) then return end
	if g.player then tell(g, "Move", { dir = dir, dist = studs, time = 0.45, up = up or 6, thrown = true }) else A.push(g, dir, studs, 26) end
end
-- moves the caster. opts: up, through (bodies), time, slip (seconds nothing can hit them)
function A.dash(f: Fighter, dir: Vector3, studs: number, opts: Dict?)
	local o = opts or {}
	local time = o.time or math.clamp(studs / 60, 0.15, 0.6)
	if o.slip then
		f.iStart, f.iEnd = FX.now(), FX.now() + o.slip
	end
	if f.player then
		tell(f, "Move", { dir = dir, dist = studs, time = time, up = o.up })
	else
		FX.push(f, flat(dir).Unit, studs, math.floor(time * 60))
	end
end
-- vanish here, stand there. Stops before a wall
function A.blink(f: Fighter, dir: Vector3, studs: number): (Vector3, Vector3)
	local from = f.root.Position
	local hit = wall(from, from + dir * (studs + 2))
	local go = hit and math.max(0, (hit.Position - from).Magnitude - 2) or studs
	local to = from + dir * go
	f.root.CFrame = f.root.CFrame.Rotation + to
	show(from, "Blink", { char = f.char, from = from, to = to })
	return from, to
end
-- a place that keeps doing something. z: at (or on = fighter), radius, till, every, each(g), friends(g), ends()
function A.zone(c: Cast, z: Dict): Dict
	z.c, z.born, z.next = c, FX.now(), FX.now() + (z.wait or 0)
	z.till = z.born + z.time
	if #zones >= N.MostZones then table.remove(zones, 1) end
	table.insert(zones, z)
	show(z.at or z.on.root.Position, "Zone", { id = c.id, at = z.at, on = z.on and z.on.char, radius = z.radius, time = z.time, width = z.width, dir = z.dir, answer = z.answer })
	return z
end
function A.shield(c: Cast, g: Fighter, points: number, seconds: number)
	if c.id == "Aegis" and card(c.f, "GlassShield") then art(g).glass = { by = c.f, till = FX.now() + seconds - 0.05 } end
	S.setShield(g.char, points * c.power, seconds, c.f.player)
end
function A.unshield(g: Fighter) if g.char:GetAttribute("Shield") then S.setShield(g.char, 0, 0, nil) g.char:SetAttribute("Shield", nil) end end
-- the caster's next blows with a weapon. o: count, damage, only ("heavy"), fn(by, g, swing)
function A.next(c: Cast, seconds: number, o: Dict) o.nextBlow = true o.good = true A.mod(c.f, c.id, seconds, o) end
function A.cleanse(g: Fighter): { Dict }
	local out = {}
	for name, m in pairs(mods[g] or {}) do
		if m.bad then
			table.insert(out, m)
			A.unmod(g, name, true)
		end
	end
	return out
end
function A.recent(f: Fighter, seconds: number, by: Fighter?): number
	local sum, t = 0, FX.now()
	for _, d in ipairs(taken[f] or {}) do
		if t - d.at <= seconds and (by == nil or d.by == by) then sum += d.amount end
	end
	return sum
end
function A.readyAt(f: Fighter): { [string]: number }
	local list = ready[key(f)]
	if not list then
		list = {}
		ready[key(f)] = list
	end
	return list
end
function A.setReady(f: Fighter, id: string, at: number)
	A.readyAt(f)[id] = at
	if f.player then f.player:SetAttribute("CD_" .. id, workspace:GetServerTimeNow() + math.max(0, at - FX.now())) end
end

function A.floor(at: Vector3): Vector3
	local hit = wall(at + Vector3.new(0, 1, 0), at - Vector3.new(0, 40, 0))
	return hit and hit.Position or at - Vector3.new(0, 3, 0)
end
-- puts the caster somewhere near, looking at a point; never through a wall
function A.place(f: Fighter, at: Vector3, look: Vector3)
	local from = f.root.Position
	local hit = wall(from, at)
	if hit then at = hit.Position - (at - from).Unit * 2 end
	local face = flat(look - at)
	f.root.CFrame = if face.Magnitude > 0.1 then CFrame.lookAt(at, at + face) else f.root.CFrame.Rotation + at
	show(from, "Blink", { char = f.char, from = from, to = at })
end
-- stands open for `seconds`: a melee blow that comes is slipped, and fn(by) answers it
function A.wait(c: Cast, seconds: number, fn: (Fighter) -> (), test: ((Fighter) -> boolean)?) A.mod(c.f, c.id, seconds, { good = true, catch = fn, test = test, cast = c }) end
function A.height(f: Fighter): number
	local at = f.root.Position
	local floor = wall(at, at - Vector3.new(0, 60, 0))
	return floor and (at - floor.Position).Magnitude - 3 or 60
end
-- lets someone go who is held
function A.free(g: Fighter) if g.state == "stunned" then FX.idle(g) end end
function A.douse(g: Fighter) CARDS.cure(g, "Burning") end
function A.stanch(g: Fighter) CARDS.cure(g, "Bleeding") end
function A.eatZones(at: Vector3, radius: number, group: string): number
	local n = 0
	for _, z in ipairs(zones) do
		if z.at and z.c.def.group == group and not z.gone and flat(z.at - at).Magnitude <= radius then
			z.gone = true
			n += 1
		end
	end
	return n
end
function A.wounded(g: Fighter): boolean return LIMBS.isHurt(g.char) end
function A.mendLimbs(f: Fighter, g: Fighter, amount: number) LIMBS.treat(g.char, amount) show(g.root.Position, "Mended", { char = f.char, target = g.char }) end
function A.classOf(f: Fighter): string? return K.Mastery.Class[f.weapon] end
function A.slotOf(f: Fighter, slot: number): string?
	local b = f.player and PROG.data(f.player)
	local id = b and b.slots[slot] or f.slots and f.slots[slot]
	return if id ~= "" then id else nil -- an empty place is nothing, for every ability that looks at its neighbour
end
function A.isSpell(id: string): boolean return Deck.ById[id].magic end
function A.kindOf(id: string): string return Deck.ById[id].kind end
function A.costOf(id: string): number return Deck.ById[id].cost end
function A.answerOf(id: string): string return Deck.ById[id].answer end
function A.windupOf(id: string): number return Deck.ById[id].windup end

-- does the way from one to the other go through a standing wall of water?
local function crosses(from: Vector3, to: Vector3, z: Dict): boolean
	local at, side = z.at, Vector3.new(-z.dir.Z, 0, z.dir.X)
	local a, b = flat(from - at):Dot(z.dir), flat(to - at):Dot(z.dir)
	if a * b > 0 or a == b then return false end
	local p = from + (to - from) * (a / (a - b))
	return math.abs(flat(p - at):Dot(side)) <= z.width / 2
end

---------------------------------------------------------------------------
-- One hit of an ability, through CombatServer: dodge, parry and block count as they do for a weapon
---------------------------------------------------------------------------
-- o: damage, poise, answer, frames (parry window), react, push, hold, on(g), back (thrown back already)
function A.blow(c: Cast, g: Fighter, o: Dict)
	local f, def = o.from or c.f, c.def
	local answer = o.answer or def.answer
	if o.grab and A.has(g, "Thrown") then return end -- nobody is grabbed again so soon
	local thrown = answer == "R" or c.deed.thrown
	local other = casts[g]
	if thrown and def.magic and not o.back and other and other.stage == "sign" and other.def.magic and other.def.group == def.group and (card(f, "FireWithFire") or card(g, "FireWithFire")) then
		-- two spells of one school meet: both are gone
		show(g.root.Position, "Parried", { char = f.char, by = g.char, id = c.id })
		if card(f, "FireWithFire") then A.gain(f, "mana", c.paid or 0) end
		if card(g, "FireWithFire") then A.gain(g, "mana", other.paid or 0) end
		c.parried = true
		A.drop(g, "hit")
		return
	end
	local body = thrown and any(g, "wall") -- Living Shield: what is thrown hits the one held in front
	if body and body.wall ~= f and alive(body.wall) and not o.back then return A.blow(c, body.wall, o) end
	if def.group == "Storm" then
		for _, z in ipairs(zones) do
			if z.pin and z.c.f ~= f and flat(z.at - g.root.Position).Magnitude <= z.radius then
				z.stored = true
				show(z.at, "Spark", { at = z.at, id = z.c.id })
				return
			end
		end
	end
	if thrown then
		for _, z in ipairs(zones) do
			if z.stops and crosses(f.root.Position, g.root.Position, z) then return show(z.at, "Spark", { at = z.at, id = z.c.id }) end
		end
		local mirror = any(g, "sender")
		if not mirror then FX.each(function(x) if not mirror and x ~= f and (x.root.Position - g.root.Position).Magnitude <= 8 then local m = any(x, "sender") mirror = m and m.breaks and m end end) end
		if mirror then
			show(g.root.Position, "Parried", { char = f.char, by = g.char, id = c.id })
			if not mirror.breaks and not o.back then A.blow(c, f, { from = g, damage = o.damage, poise = o.poise, answer = "R", back = true, on = o.on }) end
			return
		end
	end
	local a: Dict
	a = {
		kind = "spell", slot = "Ability", move = { id = "Ability" .. c.id }, charge = 0, dmgMul = 1, hits = {}, ability = c.id, magic = def.magic,
		atk = { Damage = o.damage * c.power, Poise = o.poise or 0, Tag = def.magic and { MAG = 100 } or nil, Fire = def.group == "Fire", Spell = def.magic and c.id or nil, Ability = c.id },
		frames = o.frames or N.ParryFrames,
		unblockable = answer == "G" or answer == "D" or c.deed.overGuard and N.Shields[g.weapon] or nil, dodgeOnly = answer == "D" or nil,
	}
	a.parried = function(target: Fighter): boolean
		c.parried = true
		show(target.root.Position, "Parried", { char = f.char, by = target.char, id = c.id })
		if o.parried then o.parried(target) end
		if c.deed.onParried then c.deed.onParried(c, target) end
		local far = (target.root.Position - f.root.Position).Magnitude
		if far <= N.Near then
			-- the caster is held for as long as the parrier needs to reach them
			a.longer = math.clamp((far - 4) / N.ReachSpeed, 0, N.LongerMost)
			return false
		end
		if thrown and not o.back and alive(f) then
			-- from afar a thrown one flies back at half its strength; parried once more it is gone
			show(target.root.Position, "Sign", { char = target.char, target = f.char, id = c.id, answer = "R", time = N.BackAfter, shape = "bolt", back = true })
			A.later(N.BackAfter, function()
				if alive(f) and alive(target) then A.blow(c, f, { from = target, damage = o.damage / 2, poise = (o.poise or 0) / 2, answer = "R", back = true, on = o.on and function(x) o.on(x) end }) end
			end)
		end
		return true
	end
	a.react = function(target: Fighter, dir: Vector3): string
		if o.grab then
			A.mod(target, "Thrown", N.GrabAgain)
			if CARDS.tearFree(target, f) then return "armor" end
		end
		local pull = def.group == "Sea" and def.magic and o.push and card(f, "Undertow")
		if o.react == "none" then return "armor" end
		if o.hold then
			A.stop(target, o.hold, dir)
			return "stagger"
		end
		if o.react == "down" then
			A.knock(target, pull and -dir or dir, pull and P.Undertow or o.push)
			return "knockdown"
		end
		local heavy = o.react == "stagger" or (o.poise or 0) >= N.StaggerPoise and o.react ~= "flinch"
		FX.stun(target, heavy and 0.55 or 0.3, heavy and "stagger" or "flinch", dir)
		if pull then A.pull(c, target, P.Undertow) elseif o.push then A.push(target, dir, o.push) end
		return heavy and "stagger" or "flinch"
	end
	a.done = function(target: Fighter, what: string)
		if what == "dodged" and def.magic then CDEEDS.slipped(target, c.id) end
		if def.magic then CARDS.answered(target, o.from or f, c.id, def.group, what) end
		if what == "hit" then
			c.landed = (c.landed or 0) + 1
			if c.landed == 1 and def.magic and not o.back then A.struck(c) end
		end
		if what == "hit" and o.on and target.state ~= "dead" then as(f, o.on, target) end
		if o.done then as(f, o.done, target, what) end
	end
	FX.hit(f, g, a)
	return a
end

---------------------------------------------------------------------------
-- Casting
---------------------------------------------------------------------------
function A.casting(f: Fighter): Cast? return casts[f] end

local function finish(c: Cast)
	if casts[c.f] ~= c then return end
	casts[c.f] = nil
	c.f.char:SetAttribute("CastMoveMul", nil)
	c.f.char:SetAttribute("Ability", nil)
	if c.f.state == "casting" then FX.idle(c.f) end
end
function A.drop(f: Fighter, why: string): boolean
	local c = casts[f]
	if not c or c.stage == "act" and why ~= "hit" then return false end
	if why == "guard" then
		if c.stage ~= "charge" and c.stage ~= "wait" then return false end
		A.gain(f, "stamina", -N.DropCost)
	end
	c.over = true
	show(f.root.Position, "Drop", { char = f.char, id = c.id })
	finish(c)
	return true
end
-- a light hit does not ruin a spell, it only sets the charge back
function A.setBack(f: Fighter): boolean
	local c = casts[f]
	if not (c and c.stage == "charge" and c.def.magic) then return false end
	c.t0 = math.min(FX.now(), c.t0 + N.SetBack)
	show(f.root.Position, "Charge", { char = f.char, id = c.face or c.id, held = FX.now() - c.t0 }) -- face: what False Seal lets them see
	return true
end

local ARMED = { ["Light weapons"] = "Light", ["Medium weapons"] = "Medium", ["Heavy weapons"] = "Heavy", Brawler = "Fists", Wrestler = "Fists" }
local function armedFor(f: Fighter, def: Dict): string?
	local need = ARMED[def.group]
	if not need or f.anyWeapon then return nil end
	if need == "Fists" then return f.weapon ~= "Fists" and "You need empty hands." or nil end
	return (f.weapon == "Fists" or K.Mastery.Class[f.weapon] ~= need) and ("You need a %s weapon."):format(need:lower()) or nil
end
-- Pay in Red: health in place of mana
local function red(c: Cast): boolean
	return c.def.group == "Blood" and c.def.magic and c.f.hum.Health < c.f.hum.MaxHealth * P.PayInRed.below and c.f.hum.Health > P.PayInRed.health and card(c.f, "PayInRed")
end
local function price(c: Cast): number
	local mul = c.def.magic and (c.f.char:GetAttribute("SkillSpellCost") or 1) or 1
	if c.def.magic then
		if red(c) then return 0 end
		if card(c.f, "OneSong") then mul *= 1 - P.OneSong.cost end
		if (c.def.group == "Sea" or c.def.group == "Storm") and raining() and card(c.f, "BorrowTheRain") then mul *= 1 - P.BorrowTheRain end
		if c.full and (art(c.f).quickTill or 0) > FX.now() and card(c.f, "UnfinishedSign") then mul *= 1 - P.UnfinishedSign.less end
	end
	return c.def.cost * mul * (c.perfect and 1 - N.PerfectSaves or 1) * (c.cheap or 1)
end
local function canPay(c: Cast): boolean
	if c.def.magic then
		local missing = price(c) - (c.f.char:GetAttribute("Mana") or 0)
		return c.f.char:GetAttribute("MaxMana") == nil or missing <= 0 or card(c.f, "Overdraw") and c.f.hum.Health > missing / P.Overdraw
	end
	return c.f.resolve >= price(c)
end
local function pay(c: Cast)
	local f, cost = c.f, price(c)
	c.paid = cost
	if not c.def.magic then return A.gain(f, "stamina", -cost) end
	if red(c) then f.hum.Health -= P.PayInRed.health end
	local missing = cost - (f.char:GetAttribute("Mana") or cost)
	if missing > 0 and f.char:GetAttribute("MaxMana") then f.hum.Health = math.max(1, f.hum.Health - missing / P.Overdraw) end
	return A.gain(f, "mana", -cost)
end
local function refund(c: Cast) A.gain(c.f, c.def.magic and "mana" or "stamina", c.paid or price(c)) end
local function cooldown(c: Cast): number
	return c.def.cooldown * (c.def.magic and card(c.f, "OneSong") and 1 - P.OneSong.cooldown or 1) + (c.more or 0)
end
function A.voice(_c: Cast) end -- In One Voice (GroupCards)
-- the cards of magic, as a spell is paid for: how much stronger it is. mana: the share left before paying
local function spoken(c: Cast, mana: number): number
	local f, s, t, power = c.f, art(c.f), FX.now(), 1
	if s.last == c.id and card(f, "SecondSignature") then power *= 1 + P.SecondSignature end
	s.last = c.id
	if card(f, "BurningLow") then power *= mana < 0.5 and 1 + P.BurningLow.more or 1 - P.BurningLow.less end
	if c.full and s.signs > 0 then
		if card(f, "RingOfSigns") then power *= 1 + P.RingOfSigns.each * s.signs end
		setSigns(f, 0)
	end
	s.quickTill = not c.full and t + P.UnfinishedSign.within or nil
	if card(f, "TrainOfThought") then
		if table.find(s.row, c.id) then s.row = {} end
		table.insert(s.row, c.id)
		if #s.row == 3 then
			s.row = {}
			A.gain(f, "mana", P.TrainOfThought)
		end
	end
	if c.def.group == "Storm" and card(f, "LightningInTheHeel") then s.heelTill, s.heel = t + P.LightningInTheHeel.within, {} end
	if c.def.group == "Fire" and f.char:GetAttribute("Bleeding") and f.hum.Health > P.BurnItShut and card(f, "BurnItShut") then
		A.stanch(f)
		f.hum.Health -= P.BurnItShut
	end
	return power
end
-- the first hit of a spell
function A.struck(c: Cast)
	local f = c.f
	if card(f, "RingOfSigns") then setSigns(f, math.min(P.RingOfSigns.most, art(f).signs + 1)) end
	if card(f, "ShorterBreath") then
		for id, at in pairs(A.readyAt(f)) do
			if id ~= c.id and at > FX.now() and Deck.ById[id].magic then
				A.setReady(f, id, at - P.ShorterBreath)
				tell(f, "Cooldown", { id = id, time = math.max(0, at - P.ShorterBreath - FX.now()) })
			end
		end
	end
end
-- nil when it may start, else the reason
local function refused(f: Fighter, id: string, def: Dict): string?
	if not alive(f) then return "" end
	if casts[f] then return "" end
	if not DEEDS.ById[id] then return "Using this ability comes later." end
	if f.char:GetAttribute("Swim") or f.char:GetAttribute("Skinning") or f.hum.Sit then return "Not here." end
	if A.readyAt(f)[id] and A.readyAt(f)[id] > FX.now() then return "" end
	if def.magic and any(f, "silent") then return "Your magic doesn't answer." end
	if def.magic and card(f, "OneSong") then
		local n = 0
		for slot = 1, #C.Abilities.Slots do
			local x = A.slotOf(f, slot)
			if x and x ~= "" and Deck.ById[x].magic then n += 1 end
		end
		if n > 1 then return "One Song: you can carry only one spell." end
	end
	return armedFor(f, def)
end

local function aimOf(f: Fighter, aim: any): Vector3
	if typeof(aim) == "Vector3" and aim == aim and aim.Magnitude > 0.5 and aim.Magnitude < 2 then return aim.Unit end
	return f.root.CFrame.LookVector
end
local function level(f: Fighter, def: Dict): number
	local b = f.player and PROG.data(f.player)
	return b and (R.abilityLevel(def, b.stats)) or 1
end

-- the ability found nothing to work on: the price comes back
function A.refund(c: Cast, words: string)
	FX.say(c.f, words)
	refund(c)
	A.setReady(c.f, c.id, FX.now())
	tell(c.f, "Cooldown", { id = c.id, time = 0 })
end

local function run(c: Cast)
	local f, deed = c.f, c.deed
	c.stage = "act"
	as(f, function()
		if deed.act then deed.act(c) end
		if deed.s then A.strike(c) end
		if deed.after then deed.after(c) end
	end)
	local stay = deed.stay or (deed.s and N.Stay or 0)
	if deed.grab and not c.landed then stay = math.max(stay, N.MissedGrab) end -- a missed grab leaves you open
	stay += ((deed.n or 1) - 1) * (deed.gap or 0)
	c.stage, c.till = "stay", FX.now() + stay
	if stay <= 0 then finish(c) end
	return f
end

-- how to answer it, where and when
function A.sign(c: Cast, time: number)
	local f, def, deed = c.f, c.def, c.deed
	show(f.root.Position, "Sign", {
		char = f.char, target = deed.s == "bolt" and c.target and c.target.char or nil, id = c.id, answer = def.answer, time = time, shape = deed.s or "around",
		r = deed.w or deed.r, long = deed.r, arc = deed.dot, dir = c.dir, at = deed.s == "spot" and c.at or nil, n = deed.n, gap = deed.gap, full = c.full or nil,
	})
end
-- pays, starts the cooldown and shows the sign
local function go(c: Cast)
	local f, def = c.f, c.def
	c.full = def.magic and def.charged ~= "" and c.charge >= N.Full
	if not canPay(c) then
		FX.say(f, def.magic and "Not enough mana." or "Not enough stamina.")
		A.drop(f, "cost")
		return
	end
	if c.full and c.deed.full then
		local merged = table.clone(c.deed)
		for k, v in pairs(c.deed.full) do merged[k] = v end
		c.deed = merged
	end
	local mana = (f.char:GetAttribute("Mana") or 0) / math.max(1, f.char:GetAttribute("MaxMana") or 1)
	pay(c)
	local wait = cooldown(c)
	A.setReady(f, c.id, FX.now() + wait)
	if f.player then
		if def.magic then
			SPELL.state(f.player).lastCast = FX.now()
			S.addXP(f.player, "Magic", def.cost * K.SpellXP.CastShare, "cast")
		end
		tell(f, "Cooldown", { id = c.id, time = wait })
	end
	c.power = (1 + N.PerLevel * (level(f, def) - 1)) * (c.power or 1)
	if def.magic and def.damage == 0 then c.power *= f.char:GetAttribute("SkillSpellEffect") or 1 end
	c.dir = flat(c.aim).Magnitude > 0.05 and flat(c.aim).Unit or f.root.CFrame.LookVector
	f.last = c.id -- what Mirror Lesson copies
	f.lastAt = FX.now()
	local deed = c.deed
	if deed.s or deed.pick then
		c.target = A.aimed(f, c.dir, deed.r or 8, deed.dot)
	end
	if deed.needs and not c.target then
		-- nobody there: nothing is spent
		refund(c)
		A.setReady(f, c.id, FX.now())
		FX.say(f, "Nobody there.")
		A.drop(f, "cost")
		return
	end
	if def.magic then
		c.power *= spoken(c, mana)
		A.voice(c)
	end
	if def.windup <= 0 or deed.now then return run(c) end
	c.stage, c.till = "sign", FX.now() + def.windup
	c.at = c.target and c.target.root.Position or A.ground(f, c.dir, deed.s == "spot" and deed.r or 1)
	f.char:SetAttribute("CastMoveMul", def.magic and N.SignWalk or N.BlowWalk)
	FX.speed(f)
	if not def.magic then FX.motion(f, deed.body or (def.poise >= 18 and "Heavy" or "Light"), def.windup) end
	if deed.lunge then
		local far = c.target and math.max(0, A.gap(f, c.target) - 2) or deed.lunge
		A.dash(f, c.target and flat(c.target.root.Position - f.root.Position) or c.dir, math.min(far, deed.lunge), { time = def.windup, up = deed.leap })
	end
	if deed.start then as(f, deed.start, c) end
	A.sign(c, def.windup)
end

-- the ones an ability of this shape meets now
function A.met(c: Cast): { Fighter }
	local f, d = c.f, c.deed
	local out = {}
	if d.s == "bolt" then
		local g = c.target
		if g and alive(g) and A.gap(f, g) <= d.r * N.Follow and sees(f, g) then out[1] = g end
	elseif d.s == "around" then
		out = A.near(f, f.root.Position, d.r)
	elseif d.s == "spot" then
		out = A.near(f, c.at, d.w)
	else
		local look = c.def.magic and c.dir or f.root.CFrame.LookVector
		for _, g in ipairs(A.near(f, f.root.Position, d.r)) do
			local off = flat(g.root.Position - f.root.Position)
			local along = off:Dot(look)
			local ok
			if d.s == "line" then
				ok = along > -1 and (off - look * along).Magnitude <= d.w / 2 + (g.hitRadius or N.Body)
			else
				ok = off.Magnitude < 2 or off.Unit:Dot(look) >= (d.dot or 0.5)
			end
			if ok and sees(f, g) then table.insert(out, g) end
		end
		if d.one and #out > 1 then
			table.sort(out, function(x, y) return A.gap(f, x) < A.gap(f, y) end)
			out = { out[1] }
		end
	end
	if d.low then
		for i = #out, 1, -1 do if FX.airborne(out[i]) or any(out[i], "overLow") then table.remove(out, i) end end
	end
	if d.only then
		for i = #out, 1, -1 do if not d.only(c, out[i]) then table.remove(out, i) end end
	end
	return out
end
function A.strike(c: Cast)
	local d, def, f = c.deed, c.def, c.f
	local n = d.n or 1
	local total = (type(d.damage) == "function" and d.damage(c) or d.damage or def.damage) * (c.share or 1)
	local function once(i: number)
		if c.over or i > 1 and (c.parried and not d.all or not alive(f) or f.state ~= "casting" and not d.free) then return end
		if d.each then d.each(c, i) end
		d = c.deed
		for _, g in ipairs(A.met(c)) do
			A.blow(c, g, {
				damage = total / n, poise = def.poise / n, frames = i > 1 and N.ParryFramesNext or nil, grab = d.grab,
				react = i < n and "flinch" or d.react, push = i == n and d.push or nil, hold = i == n and d.hold or nil,
				on = d.hit and function(x) d.hit(c, x, i) end,
			})
		end
	end
	once(1)
	for i = 2, n do A.later((i - 1) * (d.gap or 0.2), function() once(i) end) end
	show(f.root.Position, "Land", { char = f.char, id = c.id, shape = d.s, r = d.w or d.r, long = d.r, arc = d.dot, dir = c.dir, at = d.s == "spot" and c.at or nil,
		target = d.s == "bolt" and c.target and c.target.char or nil, n = n, gap = d.gap })
end

---------------------------------------------------------------------------
-- A spell that is not cast but carried: by a blow, a thrown weapon, the air, a friend's blade (cards)
---------------------------------------------------------------------------
-- only those that strike a body by themselves can be carried
function A.lands(id: string): boolean
	local def, deed = Deck.ById[id], DEEDS.ById[id]
	return def ~= nil and deed ~= nil and def.magic == true and deed.s ~= nil and deed.act == nil and deed.each == nil and type(deed.damage) ~= "function" and (def.damage or 0) > 0
end
local function carry(c: Cast): Dict?
	local f, def = c.f, c.def
	if not canPay(c) then
		FX.say(f, "Not enough mana.")
		return nil
	end
	local mana = (f.char:GetAttribute("Mana") or 0) / math.max(1, f.char:GetAttribute("MaxMana") or 1)
	pay(c)
	local wait = cooldown(c)
	A.setReady(f, c.id, FX.now() + wait)
	tell(f, "Cooldown", { id = c.id, time = wait })
	if f.player then
		SPELL.state(f.player).lastCast = FX.now()
		S.addXP(f.player, "Magic", def.cost * K.SpellXP.CastShare, "cast")
	end
	A.voice(c)
	return { f = f, id = c.id, full = c.full, power = (1 + N.PerLevel * (level(f, def) - 1)) * spoken(c, mana) }
end
-- takes the spell f is charging out of their hand, paid for
function A.unload(f: Fighter): Dict?
	local c = casts[f]
	if not (c and c.stage == "charge" and c.def.magic and FX.now() - c.t0 >= N.Least) then return nil end
	if not A.lands(c.id) then
		FX.say(f, "This spell can't be carried.")
		return nil
	end
	c.charge = FX.now() - c.t0
	c.full = c.def.charged ~= "" and c.charge >= N.Full
	local load = carry(c)
	c.over = true
	show(f.root.Position, "Drop", { char = f.char, id = c.id })
	finish(c)
	return load
end
-- Falling Star: a spell key while a heavy blow is raised
local function onBlow(f: Fighter, id: string, def: Dict): boolean
	local a = f.atk
	if not (a and a.charging and a.slot == "Heavy" and not a.star and def.magic and A.classOf(f) == "Heavy" and card(f, "FallingStar") and A.lands(id)) then return false end
	a.star = carry({ f = f, id = id, def = def, deed = DEEDS.ById[id], charge = 0 })
	if a.star then show(f.root.Position, "Spark", { target = f.char, id = id }) end
	return true
end
-- it goes off at a place; everyone it reaches may still parry, block or dodge it
function A.land(load: Dict, at: Vector3, target: Fighter?, least: number)
	local deed = table.clone(DEEDS.ById[load.id])
	if load.full and deed.full then for k, v in pairs(deed.full) do deed[k] = v end end
	deed.w = math.max(least, deed.s == "spot" and deed.w or deed.s == "around" and deed.r or 0)
	deed.s, deed.free = "spot", true
	local f = load.f
	local c: Cast = { f = f, id = load.id, def = Deck.ById[load.id], deed = deed, t0 = FX.now(), aim = f.root.CFrame.LookVector, dir = f.root.CFrame.LookVector, charge = 0, full = load.full, power = load.power, stage = "act", loose = true, at = at, target = target }
	A.strike(c)
end
-- a spell that costs nothing now, with its sign: wind(f, seconds, fn) keeps the body busy meanwhile
function A.speak(f: Fighter, id: string, aim: Vector3, full: boolean, wind: (Fighter, number, () -> ()) -> ())
	local def, deed = Deck.ById[id], DEEDS.ById[id]
	local c: Cast = { f = f, id = id, def = def, deed = deed, dir = aim, full = full, charge = 0 }
	if full and deed.full then
		c.deed = table.clone(deed)
		for k, v in pairs(deed.full) do c.deed[k] = v end
	end
	c.target = A.aimed(f, aim, c.deed.r or 8, c.deed.dot)
	c.at = c.target and c.target.root.Position or A.ground(f, aim, c.deed.s == "spot" and c.deed.r or 1)
	local time = math.max(def.windup, N.Least)
	A.sign(c, time)
	wind(f, time, function() A.use(f, id, aim, full) end)
end

-- the key goes down
function A.hold(f: Fighter, slot: number, aim: any): (boolean, string?)
	local b = f.player and PROG.data(f.player)
	local id = b and b.slots[slot] or f.slots and f.slots[slot]
	if not id or id == "" then return false, "" end
	local open = casts[f]
	if open and open.id == id and open.deed.again and open.stage == "stay" then open.deed.again(open, aimOf(f, aim)) return true, nil end
	local m = mods[f] and mods[f][id]
	if m and m.again and m.till > FX.now() then -- the second press of an ability that has one
		m.again(aimOf(f, aim))
		return true, nil
	end
	if open and CDEEDS.swapSeal(f, open, id) then return true, nil end -- False Seal
	return A.begin(f, id, aim, true)
end
function A.begin(f: Fighter, id: string, aim: any, holding: boolean): (boolean, string?)
	local def = Deck.ById[id]
	if not def then return false, "" end
	local deed = DEEDS.ById[id]
	if deed and deed.evenHeld and f.state == "stunned" and (A.has(f, "Thrown") or A.has(f, "Chained")) then A.free(f) end
	local why = refused(f, id, def)
	if why then
		if why ~= "" then FX.say(f, why) end
		return false, why
	end
	if onBlow(f, id, def) then return true, nil end
	local t = FX.now()
	if f.state ~= "idle" and not (f.atk or f.state == "dash" or f.state == "recovery") then return false, "" end
	local c: Cast = { f = f, id = id, def = def, deed = DEEDS.ById[id], t0 = t, asked = t, held = holding and def.magic, aim = aimOf(f, aim), stage = "wait", charge = 0 }
	if not canPay(c) then
		FX.say(f, def.magic and "Not enough mana." or "Not enough stamina.")
		return false, "cost"
	end
	if deed.whileSwinging and f.state ~= "idle" then -- a step inside a chain: the swing goes on
		if f.state == "dash" then return false, "" end
		c.power, c.dir = 1, f.root.CFrame.LookVector
		A.gain(f, "stamina", -price(c))
		A.setReady(f, id, t + def.cooldown)
		tell(f, "Cooldown", { id = id, time = def.cooldown })
		deed.act(c)
		return true, nil
	end
	casts[f] = c
	if def.magic then
		show(f.root.Position, "Charge", { char = f.char, id = id, held = 0 })
		CARDS.begins(f, id)
	end
	A.tick(c)
	return true, nil
end
function A.release(f: Fighter, aim: any)
	local c = casts[f]
	if not c or not c.held then return end
	c.held = false
	c.aim = aimOf(f, aim)
	c.letGo = FX.now()
	A.tick(c)
end
-- for tests, creatures and abilities that set off another one: no charging, no price
function A.use(f: Fighter, id: string, aim: any, full: boolean?, share: number?): Cast?
	local def = Deck.ById[id]
	local deed = def and DEEDS.ById[id]
	if not deed then return nil end
	local c: Cast = { f = f, id = id, def = def, deed = deed, t0 = FX.now(), aim = aimOf(f, aim), dir = aimOf(f, aim), charge = 0, full = full, power = share or 1, stage = "act", loose = true }
	c.dir = flat(c.dir).Magnitude > 0.05 and flat(c.dir).Unit or f.root.CFrame.LookVector
	if full and deed.full then
		local merged = table.clone(deed)
		for k, v in pairs(deed.full) do merged[k] = v end
		c.deed = merged
	end
	c.target = A.aimed(f, c.dir, c.deed.r or 8, c.deed.dot)
	c.at = c.target and c.target.root.Position or A.ground(f, c.dir, c.deed.r or 1)
	if c.deed.needs and not c.target then return nil end
	as(f, function()
		if c.deed.act then c.deed.act(c) end
		if c.deed.s then A.strike(c) end
	end)
	return c
end

function A.tick(c: Cast)
	local f, t = c.f, FX.now()
	if casts[f] ~= c then return end
	if c.stage == "wait" then
		if not alive(f) or f.state == "stunned" or f.state == "knockdown" or t - c.asked > (c.def.magic and N.WaitSpell or N.WaitBlow) then return A.drop(f, "late") end
		if f.state ~= "idle" or f.blocking then return end
		c.stage = "charge"
		FX.state(f, "casting")
		f.char:SetAttribute("Ability", c.id)
		f.char:SetAttribute("CastMoveMul", c.def.magic and card(f, "WalkingWord") and 1 or N.ChargeWalk)
		FX.speed(f)
	end
	if f.state ~= "casting" then
		c.over = true
		show(f.root.Position, "Drop", { char = f.char, id = c.id })
		return finish(c)
	end
	if c.stage == "charge" then
		if not c.def.magic then return go(c) end
		c.charge = (c.letGo or t) - c.t0
		if c.held and c.charge < N.Full + N.HoldFor then return end
		if t - c.t0 < N.Least then return end
		c.charge = math.max(c.charge, N.Least)
		c.perfect = c.letGo ~= nil and math.abs(c.letGo - c.t0 - N.Full) <= N.Perfect
		if c.perfect then c.charge = math.max(c.charge, N.Full) end
		c.held = false
		go(c)
	elseif c.stage == "sign" and t >= c.till then
		run(c)
	elseif c.stage == "stay" and t >= c.till then
		finish(c)
	end
end

local zoneAt, brimAt = 0, 0
function A.step()
	local t = FX.now()
	acting = nil -- an error inside a deed may have left somebody here
	for i = #soon, 1, -1 do
		if t >= soon[i].at then
			local fn = table.remove(soon, i).fn
			local ok, err = pcall(fn)
			if not ok then warn("[Abilities] " .. tostring(err)) end
		end
	end
	for f, c in pairs(casts) do
		if f.char.Parent then
			local ok, err = pcall(A.tick, c)
			if not ok then
				warn("[Abilities] " .. tostring(err))
				finish(c)
			end
		else
			casts[f] = nil
		end
	end
	for f, s in pairs(arts) do
		if s.heelTill and f.dash and s.heelTill > t then
			for _, g in ipairs(A.near(f, f.root.Position, P.LightningInTheHeel.studs)) do
				if s.heel[g] ~= f.dash then
					s.heel[g] = f.dash
					FX.hurt(g, P.LightningInTheHeel.damage, f, { Ability = "StaticStep" })
				end
			end
		end
	end
	if t < zoneAt then return end
	zoneAt = t + N.Slowly
	if t >= brimAt then
		brimAt = t + 1
		FX.each(function(f: Fighter)
			if not (alive(f) and (f.player or f.cards)) or not card(f, "RunningOver") then return end
			local s, has = art(f), f.char:GetAttribute("Shield") or 0
			if has > (s.brim or 0) or (f.char:GetAttribute("Mana") or 0) < (f.char:GetAttribute("MaxMana") or math.huge) then
				s.brim = has <= (s.brim or 0) and has or nil
				if s.brim and s.brim > 0 then S.setShield(f.char, s.brim, 2.5, nil) end -- what was built stays, but grows no more
				return
			end
			s.brim = math.min(P.RunningOver, has + 1)
			S.setShield(f.char, s.brim, 2.5, nil)
		end)
	end
	for f, list in pairs(mods) do
		if not f.char.Parent then
			mods[f] = nil
		else
			for name, m in pairs(list) do
				if f.state == "dead" or f.state == "downed" and not m.stays then
					A.unmod(f, name, true)
				else
					if m.every and t >= (m.nextAt or 0) then
						m.nextAt = t + m.every
						m.fn(f)
					end
					if t >= m.till and list[name] == m then A.unmod(f, name, false) end
				end
			end
			if next(list) == nil then mods[f] = nil end
		end
	end
	for i = #zones, 1, -1 do
		local z = zones[i]
		local at = z.on and z.on.root.Position or z.at
		if t >= z.till or z.gone or z.on and not alive(z.on) then
			table.remove(zones, i)
			if z.ends and not z.gone then z.ends(z) end
		elseif t >= z.next then
			z.next = t + (z.every or 0.2)
			if z.each then
				for _, g in ipairs(z.width and A.near(z.c.f, at, z.radius) or A.near(z.c.f, at, z.radius)) do
					if z.gone then break end
					if not z.width or math.abs(flat(g.root.Position - at):Dot(Vector3.new(-z.dir.Z, 0, z.dir.X))) <= z.width / 2 + N.Body then as(z.c.f, z.each, g, z) end
				end
			end
			if z.friends then
				FX.each(function(g) if alive(g) and A.friendly(z.c.f, g) and flat(g.root.Position - at).Magnitude <= z.radius then z.friends(g, z) end end)
			end
		end
	end
end

---------------------------------------------------------------------------
-- What CombatServer asks: the cards answer first, then what lies on the fighters
---------------------------------------------------------------------------
-- Fields of a mod: speed, take, takeBlow (weapon blows), deal, regen, dodgeCost (all factors); noDodge, noSprint, noGuard, silent, anchor (no pushes),
-- sturdy (nothing holds them), steady (no stagger or fall from a blow), kindsOnly, stubborn (health stops at 1); nextBlow (with count, damage, only, fn);
-- onHurt(f, by, amount), onParry(f, by, a), onDodge(f, by, into), onBlock(f, by), veil (studs), store (damage waits), every + fn, ends(early), bad / good.
function A.over(cards: any): any
	local out = setmetatable({}, { __index = cards })
	function out.speed(f: Fighter, v: number): number return cards.speed(f, v) * product(f, "speed") end
	function out.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
		amount = cards.damage(f, amount, by, atk, a, blocking)
		local weapon = a ~= nil and a.kind ~= "spell" and a.kind ~= "shock"
		if by then
			local t = FX.now()
			for _, m in pairs(mods[by] or {}) do
				if m.till > t then
					if m.deal and (not m.only or m.only ~= f) then amount *= m.deal end
					if weapon and not blocking and m.nextBlow and (m.only ~= "heavy" or a.kind == "heavy") then amount += type(m.damage) == "function" and m.damage(by, f) or m.damage or 0 end
				end
			end
		end
		for _, m in pairs(mods[f] or {}) do
			if m.till > FX.now() then
				if m.take and (not m.from or m.from == by) then amount *= m.take end
				if weapon and m.takeBlow then amount *= m.takeBlow end
				if m.duel and m.duel ~= by then amount *= m.takeOther end
				if m.halve and alive(m.halve) then
					local mate = m.halve
					local half = amount * 0.5 * 0.9
					amount = half
					A.later(0, function() if alive(mate) then FX.hurt(mate, half, by, { Ill = "Shared" }) end end)
				end
			end
		end
		if a and a.magic and f.player then
			local b = PROG.data(f.player)
			if b and b.abilities[1] and Deck.ById[b.abilities[1]].group == "Godless" then amount *= N.GodlessTakes end
		end
		local store = any(f, "store")
		if store then
			store.sum = (store.sum or 0) + amount
			store.who = by
			return 0
		end
		return amount
	end
	-- a blow that someone was waiting for
	function out.caught(f: Fighter, by: Fighter, a: any): boolean
		local m = any(f, "catch")
		if not m or a.kind == "spell" or m.test and not m.test(by) then return false end
		A.unmod(f, m.name, true)
		m.cast.landed = 1
		m.catch(by)
		if casts[f] == m.cast then finish(m.cast) end
		return true
	end
	function out.wideGuard(f: Fighter): boolean return any(f, "wideGuard") ~= nil end
	function out.poise(f: Fighter, amount: number, by: Fighter, a: any, blocking: boolean?): number return cards.poise(f, amount, by, a, blocking) * product(f, "shaken") end
	function out.setBack(f: Fighter): boolean return A.setBack(f) end
	function out.drop(f: Fighter): boolean return A.drop(f, "guard") end
	function out.damaged(f: Fighter, by: Fighter?, before: number, after: number)
		cards.damaged(f, by, before, after)
		local glass = arts[f] and arts[f].glass
		if glass and not f.char:GetAttribute("Shield") then
			arts[f].glass = nil
			if FX.now() < glass.till then
				for _, g in ipairs(A.near(glass.by, f.root.Position, P.GlassShield.studs)) do if g ~= f then FX.hurt(g, P.GlassShield.damage, glass.by, { Ability = "Aegis" }) end end
				show(f.root.Position, "Spark", { at = f.root.Position, id = "Aegis" })
			end
		end
		local lost = before - after
		if lost <= 0 then return end
		local t = FX.now()
		if by and by ~= f then
			fought[f] = fought[f] or setmetatable({}, { __mode = "k" }) :: any
			fought[f][by] = t
		end
		local list = taken[f] or {}
		taken[f] = list
		table.insert(list, { at = t, amount = lost, by = by })
		while list[1] and t - list[1].at > N.Remember do table.remove(list, 1) end
		for _, m in pairs(mods[f] or {}) do if m.onHurt and m.till > t then m.onHurt(f, by, lost) end end
		if by then for _, m in pairs(mods[by] or {}) do if m.onDeal and m.till > t then m.onDeal(by, f, lost) end end end
	end
	function out.hit(f: Fighter, by: Fighter, a: any, broke: any)
		if a.kind ~= "spell" and a.kind ~= "shock" then
			local c = casts[f]
			if c and c.def.magic and not c.more and A.classOf(by) == "Light" and card(by, "CutTheWord") then c.more = P.CutTheWord end
			for name, m in pairs(mods[by] or {}) do
				if m.nextBlow and m.till > FX.now() and (m.only ~= "heavy" or a.kind == "heavy") then
					m.count = (m.count or 1) - 1
					if m.fn then m.fn(by, f, a) end
					if m.count <= 0 then A.unmod(by, name, true) end
				end
			end
		end
		cards.hit(f, by, a, broke)
	end
	function out.swing(f: Fighter, a: any)
		cards.swing(f, a)
		for name, m in pairs(mods[f] or {}) do if m.onSwing then m.onSwing(f, a) end end
	end
	function out.parried(f: Fighter, by: Fighter, a: any)
		cards.parried(f, by, a)
		for _, m in pairs(mods[f] or {}) do if m.onParry and m.till > FX.now() then m.onParry(f, by, a) end end
	end
	function out.dodged(f: Fighter, by: Fighter, into: number)
		cards.dodged(f, by, into)
		for _, m in pairs(mods[f] or {}) do if m.onDodge and m.till > FX.now() then m.onDodge(f, by, into) end end
	end
	function out.blocked(f: Fighter, by: Fighter)
		cards.blocked(f, by)
		for _, m in pairs(mods[f] or {}) do if m.onBlock and m.till > FX.now() then m.onBlock(f, by) end end
	end
	function out.canDodge(f: Fighter): boolean return not any(f, "noDodge") and cards.canDodge(f) end
	function out.canSprint(f: Fighter): boolean return not any(f, "noSprint") and cards.canSprint(f) end
	function out.dodgeCost(f: Fighter, cost: number, pay: boolean?): number
		cost = cards.dodgeCost(f, cost, pay) * product(f, "dodgeCost")
		local free = any(f, "freeDodge")
		if free then
			if pay then A.unmod(f, free.name, true) end
			return 0
		end
		return cost
	end
	function out.noGuard(f: Fighter): boolean return any(f, "noGuard") ~= nil or cards.noGuard(f) end
	function out.pushMul(f: Fighter): number return held(f) and 0 or cards.pushMul(f) end
	function out.onlyPushed(f: Fighter, dir: Vector3): boolean return any(f, "sturdy") ~= nil or any(f, "steady") ~= nil or cards.onlyPushed(f, dir) end
	function out.regen(f: Fighter): number return cards.regen(f) * product(f, "regen") end
	function out.stunFor(f: Fighter, seconds: number, reaction: string?): number
		-- what a parry or a broken guard earns is never taken away
		if reaction ~= "parried" and reaction ~= "guardbreak" and any(f, "sturdy") then return 0 end
		seconds = cards.stunFor(f, seconds, reaction)
		if seconds > 0 and reaction ~= "flinch" and arts[f] and arts[f].signs > 0 then setSigns(f, 0) end
		return seconds
	end
	function out.armored(f: Fighter, by: Fighter, a: any): boolean
		local m = any(f, "steady")
		if m and (not m.kinds or m.kinds[a.kind]) then
			if m.once then A.unmod(f, m.name, true) end
			return true
		end
		return cards.armored(f, by, a)
	end
	function out.deadly(f: Fighter, by: Fighter?): boolean
		if any(f, "stubborn") then
			f.hum.Health = 1
			return true
		end
		return cards.deadly(f, by)
	end
	CDEEDS = require(ServerScriptService:WaitForChild("CardDeeds"))(A)
	A.CardDeeds = CDEEDS
	return require(ServerScriptService:WaitForChild("GroupCards"))(A, CDEEDS).over(CDEEDS.over(out))
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
function A.bind(fx: any)
	FX = fx
	A.FX = fx
	S.medicine = CARDS.medicine -- Late Medicine: healing waits
	-- what a card does to the ground
	function CARDS.shake(at: Vector3, studs: number, seconds: number)
		show(at, "Quake", { at = at, r = studs, id = "Down" })
		if seconds > 0 then show(at, "Zone", { id = "Down", at = at, radius = studs, time = seconds }) end
	end
	DEEDS = require(ServerScriptService:WaitForChild("AbilityDeeds"))(A)
	A.Deeds = DEEDS
end

local budget: { [Player]: Dict } = {}
local function allow(p: Player): boolean
	local t = os.clock()
	local b = budget[p] or { left = N.Requests, at = t }
	budget[p] = b
	b.left = math.min(N.Requests, b.left + (t - b.at) * N.RequestsPerSecond)
	b.at = t
	if b.left < 1 then return false end
	b.left -= 1
	return true
end
function A.start()
	if remote then return end
	local r = ReplicatedStorage:FindFirstChild("AbilityRemote") or Instance.new("RemoteEvent")
	r.Name = "AbilityRemote"
	r.Parent = ReplicatedStorage
	remote = r :: RemoteEvent
	;(r :: RemoteEvent).OnServerEvent:Connect(function(player: Player, what: unknown, slot: unknown, aim: unknown)
		if not allow(player) then return end
		local f = player.Character and FX.of(player.Character)
		if not f then return end
		if what == "hold" and type(slot) == "number" and C.Abilities.Slots[slot] then
			A.hold(f, slot, aim)
		elseif what == "release" then
			A.release(f, aim)
		elseif what == "card" and type(slot) == "string" then
			CDEEDS.use(f, slot, aim)
		end
	end)
	Players.PlayerRemoving:Connect(function(p) budget[p] = nil end)
	RunService.Heartbeat:Connect(A.step)
end

return A
]=] })
table.insert(NEW, { path = 'ServerScriptService.ProgressionService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: Combat Rating, stats, cards, abilities and job perks of the players on this server: joins the pure rules (ProgressionBuild) to profiles, characters and clients.
-- Dependencies: ReplicatedStorage.Progression (rules), Skills.SkillData (the job curve), CraftService (gold; asked for when needed). SkillService and GameServer call in here.
-- Public API: load, packAccount, init, onPlay, onLost, data, stat, level, award, use, fight, keep, publish, apply, effects, awake, damage, setPush, request, handles, jobChanged, admin.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local Progression = ReplicatedStorage:WaitForChild("Progression")
local R = require(Progression:WaitForChild("ProgressionRules")) :: any
local B = require(Progression:WaitForChild("ProgressionBuild")) :: any
local D = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillData")) :: any
local C = R.C

type Player_ = Player
type Dict = { [string]: any }

local P = { R = R, B = B }
local api: any = {} -- { current(player), account(player), sync(player), notify(player, text) }
local push: (Player, ...any) -> () = function() end
local random = Random.new()
local function craft(): any return require(ServerScriptService:WaitForChild("CraftService")) end -- asked for late: it needs this module too
local function rng(): number return random:NextNumber() end
local fights: { [Player]: number } = {} -- until when a player counts as fighting an enemy of the world

---------------------------------------------------------------------------
-- Saving (GameServer calls these; the profile is session-locked and saved there)
---------------------------------------------------------------------------
-- after GameServer has read the slots: the player's account, and a build for every character
function P.load(profile: Dict, raw: any)
	local account, moved = B.migrate(raw, D.levelForXp)
	profile.account = account
	for slot, c in pairs(profile.slots) do
		if type(c) == "table" then
			local saved = raw and raw.slots and raw.slots[slot]
			c.build = moved[slot] or B.clean(saved and saved.build)
		end
	end
end
function P.packAccount(profile: Dict): any return profile.account end

function P.init(a: Dict) api = a end
function P.setPush(fn: (Player, ...any) -> ()) push = fn end

---------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------
-- the build, account and character of the slot being played, or nil
function P.data(player: Player): (any, any, any)
	local c = api.current and api.current(player)
	local account = c and api.account(player)
	if not (c and account) then return nil, nil, nil end
	if not c.build then
		c.build = B.new()
	end
	return c.build, account, c
end

local function jobLevels(account: any): { [string]: number }
	local out = {}
	for id, xp in pairs(account.xp) do out[id] = D.levelForXp(id, xp) end
	return out
end
P.jobLevels = jobLevels

function P.stat(player: Player, name: string): number
	local b = P.data(player)
	local id = R.stat(name)
	return b and id and b.stats[id] or 0
end
-- what older scripts call a skill level: never below 1
function P.level(player: Player, name: string): number return math.max(1, P.stat(player, name)) end
function P.rating(player: Player): number
	local b = P.data(player)
	return b and R.ratingForXP(b.xp) or 1
end

local function bonuses(b: any, account: any): { [string]: number }
	return #b.perks > 0 and R.bonuses(B.who(b, jobLevels(account))) or {}
end
-- cached per build: a blow asks for these several times a second. Cleared by publish.
local cache: { [any]: Dict } = setmetatable({}, { __mode = "k" }) :: any
local function worked(b: any, account: any): Dict
	local hit = cache[b]
	if not hit then
		local bonus = bonuses(b, account)
		hit = { bonus = bonus, effects = R.effects(b.stats, bonus), awake = R.awake(B.who(b, jobLevels(account))) }
		cache[b] = hit
	end
	return hit
end
function P.effects(player: Player): any
	local b, account = P.data(player)
	return b and worked(b, account).effects or nil
end
-- does this player have the card, and is it awake?
function P.awake(player: Player, id: string): boolean
	local b, account = P.data(player)
	return b ~= nil and #b.perks > 0 and worked(b, account).awake[id] == true
end
-- for the carry limit, which GameServer works out from the character
function P.carry(c: any): (number, number)
	local hit = c and c.build and cache[c.build]
	if not hit then return c and c.build and R.effects(c.build.stats, {}).Carry or 1, 0 end
	return hit.effects.Carry, hit.effects.CarryFlat
end
-- job perks (JobPerkService): chosen for good, shared by all characters
function P.jobPerk(player: Player, name: string): boolean
	local b, account = P.data(player)
	return b ~= nil and B.hasJobPerk(account, name)
end
function P.daily(player: Player, name: string, spend: boolean?): boolean
	local b, account = P.data(player)
	return b ~= nil and B.daily(account, name, os.time(), spend)
end
-- how many of a kind of animal this character has skinned (Know Your Prey counts to ten)
function P.prey(player: Player, kind: string): number
	local b = P.data(player)
	return b and b.prey[kind] or 0
end
function P.skinned(player: Player, kind: string)
	local b = P.data(player)
	if b then b.prey[kind] = math.min(C.Perks.PreyMost, (b.prey[kind] or 0) + 1) end
end
-- what a card keeps for this character: "oldFriend" (a weapon's name), "theft" (used). With a value: write it
local KEEPS = { oldFriend = true, theft = true }
function P.keep(player: Player, name: string, value: any): any
	local b = P.data(player)
	if not b or not KEEPS[name] then return nil end
	if value ~= nil then b[name] = value end
	return b[name]
end
function P.damage(player: Player, class: string, magic: number?, pvp: boolean?): number
	local b, account = P.data(player)
	return b and R.damage(b.stats, worked(b, account).bonus, class, magic, pvp) or 1
end
-- percent more XP in a job from cards
function P.jobBonus(player: Player, job: string): number
	local b, account = P.data(player)
	return b and 1 + (worked(b, account).bonus["XP " .. job] or 0) / 100 or 1
end

---------------------------------------------------------------------------
-- Publishing: player attributes (levels) and character attributes (what combat, magic and movement read)
---------------------------------------------------------------------------
function P.apply(player: Player)
	local e, char = P.effects(player), player.Character
	if not (e and char) then return end
	local function set(name: string, v: number)
		v = math.floor(v * 10000 + 0.5) / 10000
		if char:GetAttribute(name) ~= v then char:SetAttribute(name, v) end
	end
	set("SkillRunMul", e.Run)
	set("SkillResolveMul", e.StaminaReturn)
	set("SkillPoiseMul", 1 / (1 + e.Poise / 100))
	set("SkillSpellCost", 1)
	set("SkillSpellEffect", e.SpellEffect)
	set("SkillStunMul", 1 - e.Resist)
	set("SkillManaReturn", e.ManaReturn)
	set("SkillHealMul", e.Healing)
	set("MaxResolve", e.Stamina)
	set("SkillManaSooner", P.awake(player, "ClearMind") and C.Perks.ManaSooner or 0)
	set("WoundCloseMul", P.awake(player, "WalkItOff") and C.Perks.WalkItOff or 1)
	set("CarryGrace", P.awake(player, "TravellersPack") and C.Perks.TravellersPack or 1)
	set("LungsMul", P.awake(player, "DeepLungs") and C.Perks.DeepLungs or 1)
	set("PlatePoise", P.awake(player, "IronMantle") and C.Perks.IronMantle or 0)
	set("BarePoise", P.awake(player, "BareChest") and C.Perks.BareChest or 0)
	char:SetAttribute("SoftFeet", P.awake(player, "SoftFeet") or nil)
	set("ColdMul", P.awake(player, "Weathered") and C.Perks.Weathered or 1)
	local full = char:GetAttribute("MaxMana")
	if full ~= e.Mana then
		local mana = char:GetAttribute("Mana")
		char:SetAttribute("MaxMana", e.Mana)
		if type(mana) == "number" and type(full) == "number" and full > 0 then char:SetAttribute("Mana", math.floor(mana / full * e.Mana + 0.5)) end
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 and hum.MaxHealth ~= e.Health then
		local share = hum.Health / math.max(1, hum.MaxHealth)
		hum.MaxHealth = e.Health
		hum.Health = math.max(1, share * e.Health)
	end
end

function P.publish(player: Player)
	local b, account, c = P.data(player)
	if not b then return end
	cache[b] = nil
	local function set(name: string, v: any) if player:GetAttribute(name) ~= v then player:SetAttribute(name, v) end end
	for id in pairs(C.Perks.Keyed) do set("Card" .. id, P.awake(player, id) or nil) end -- the cards you use yourself (CardKeyClient)
	set("CombatRating", R.ratingForXP(b.xp))
	for _, id in ipairs(C.Stats.Order) do set(id .. "Level", math.max(1, b.stats[id])) end
	for old, id in pairs(C.Stats.Alias) do set(old .. "Level", math.max(1, b.stats[id])) end
	for i = 1, #C.Abilities.Slots do set("Slot" .. i, b.slots[i] and b.slots[i] ~= "" and b.slots[i] or nil) end -- AbilityClient draws them
	c.attributes = c.attributes or {}
	c.attributes.Vigor = b.stats.Vigor -- carry weight and breath under water read it there
	-- the crafting book lets one bandage or bag be made without materials
	for _, id in ipairs(C.Perks.OnClient) do set("Card" .. id, P.awake(player, id) or nil) end -- cards that move the player's own body
	for name, a in pairs(C.Jobs.OnClient) do set(a[1], P.jobPerk(player, name) and C.Jobs.Sailing[a[2]] or nil) end
	set("NeverEmpty", P.daily(player, "Never Empty") or nil)
	P.apply(player)
end

-- everything the screens draw. Small: ids and numbers, the texts are on the client.
function P.state(player: Player): Dict?
	local b, account = P.data(player)
	if not b then return nil end
	local cr = R.ratingForXP(b.xp)
	return {
		rating = cr, xp = b.xp, from = R.xpForRating(cr), to = R.xpForRating(math.min(cr + 1, C.Rating.Max)),
		free = b.free, stats = b.stats, locks = b.locks, perks = b.perks, hand = b.hand and b.hand.cards or nil, owed = B.owed(b),
		frozen = b.frozen, marked = b.marked, burned = b.burned, burnsLeft = B.burnsLeft(b), picksLeft = B.picksLeft(b),
		abilities = b.abilities, abilityHand = b.abilityHand and b.abilityHand.cards or nil, slots = b.slots,
		jobXP = account.xp, jobPerks = account.perks, echoes = account.echoes,
		respec = B.refundPrice(cr),
	}
end
local function send(player: Player, news: Dict?) push(player, "Progress", P.state(player), news) end

-- hands that are owed are dealt at once and saved, so nobody can leave to be dealt better ones
local function deal(b: any, account: any)
	local jobs = jobLevels(account)
	B.passed(b, jobs)
	B.deal(b, jobs, rng)
	B.dealAbilities(b, jobs, rng)
end

-- a slot starts. The jobs of the account take the place of the old per-character ones, in the tables
-- SkillService (c.skills.xp) and CraftService (c.craft.xp) already work with.
function P.onPlay(player: Player, c: any)
	local b, account = P.data(player)
	if not b then return end
	c.skills = c.skills or { weapons = {} }
	craft().data(player).xp = account.xp
	c.skills.xp = account.xp
	if next(b.passed) == nil then B.passed(b, jobLevels(account), true) end
	deal(b, account)
	P.publish(player)
	send(player)
end

-- the ring has shattered: the character is gone, the jobs stay, a far-travelled one leaves an Echo
function P.onLost(player: Player, c: any)
	local account = api.account(player)
	if account and c.build and B.lose(account, c.build, tostring(c.created or c.name)) then
		api.notify(player, "An Echo stays behind. Your next life learns to fight faster.")
	end
end

---------------------------------------------------------------------------
-- Growing
---------------------------------------------------------------------------
-- trading blows with an enemy of the world: for a while, stamina and mana spent count toward stats
function P.fight(player: Player) fights[player] = os.clock() + C.Use.InFight end
function P.inFight(player: Player): boolean return (fights[player] or 0) > os.clock() end

function P.use(player: Player, name: string, weight: number)
	local b = P.data(player)
	local id = R.stat(name)
	if b and id then B.use(b, id, weight) end
end

-- combat XP. The stats behind it are told apart by P.use, before this.
function P.award(player: Player, amount: number): number
	local b, account = P.data(player)
	if not b or not (amount > 0) then return 0 end
	if P.awake(player, "LightPurse") then amount *= (player:GetAttribute("Gold") or 0) < C.Perks.LightPurse.under and C.Perks.LightPurse.more or C.Perks.LightPurse.less end
	local before: any = table.clone(b.stats)
	local gained = B.gain(b, amount, account)
	if gained > 0 then
		deal(b, account)
		P.publish(player)
		if api.sync then api.sync(player) end -- the carry limit
		local marks = {}
		for _, id in ipairs(C.Stats.Order) do
			for _, at in ipairs(C.Stats.Marks) do
				if before[id] < at and b.stats[id] >= at then table.insert(marks, { id, at }) end
			end
		end
		send(player, { level = R.ratingForXP(b.xp), marks = marks })
	end
	return amount
end

-- a job rose (SkillService, CraftService): its cards may join the deck
function P.jobChanged(player: Player)
	local b, account = P.data(player)
	if not b then return end
	deal(b, account)
	P.publish(player)
	send(player)
end

---------------------------------------------------------------------------
-- What a player may ask for. Everything is checked here; the client only shows.
---------------------------------------------------------------------------
local function idle(player: Player): boolean
	local state = player.Character and player.Character:GetAttribute("CombatState")
	return (state == nil or state == "idle") and not P.inFight(player)
end
local BUSY = "Not while fighting."

local function atShrine(player: Player): boolean
	local shrines = CollectionService:GetTagged(C.Respec.ShrineTag)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if #shrines == 0 then return true end
	if not root then return false end
	for _, s in ipairs(shrines :: { any }) do
		if s:IsA("BasePart") and (s.Position - root.Position).Magnitude <= C.Respec.Range then return true end
	end
	return false
end

local actions: { [string]: (Player, any, any, any, any) -> ...any } = {}
function actions.place(_, b, _, wanted) return B.allocate(b, wanted) end
function actions.lock(_, b, _, how)
	if type(how) ~= "table" then return false end
	return B.lock(b, how[1], how[2])
end
function actions.keep(_, b, _, id) return B.keep(b, id) end
function actions.freeze(_, b, _, id) return B.freeze(b, id) end
function actions.burn(_, b, _, id) return B.burn(b, id) end
function actions.mark(_, b, _, id) return B.mark(b, id) end
function actions.pick(_, b, account, id) return B.pick(b, id, jobLevels(account)) end
function actions.keepAbility(_, b, _, id) return B.keepAbility(b, id) end
function actions.equip(player, b, _, how)
	if type(how) ~= "table" then return false end
	if not idle(player) then
		-- Turn the Page: one spell for another, once in a fight
		local function spell(id: any): boolean return type(id) == "string" and R.Abilities.ById[id] ~= nil and R.Abilities.ById[id].magic == true end
		local slot, id = how[1], how[2]
		if not (type(slot) == "number" and spell(b.slots[slot]) and spell(id) and table.find(b.abilities, id) and not table.find(b.slots, id)) then return false, BUSY end
		local cards = require(ServerScriptService:WaitForChild("CardEffects")) :: any
		local turning = cards.turnPage(player, function()
			if P.data(player) ~= b or not B.equip(b, slot, id) then return end
			P.publish(player)
			send(player)
		end)
		return false, turning and "The page turns." or BUSY
	end
	return B.equip(b, how[1], how[2])
end
function actions.jobPerk(_, _, account, how)
	if type(how) ~= "table" then return false end
	return B.chooseJobPerk(account, jobLevels(account), how[1], how[2], how[3])
end
function actions.respec(player, b, _, id)
	if not idle(player) then return false, BUSY end
	if not atShrine(player) then return false, "Stand at a shrine." end
	if type(id) ~= "string" or (b.stats[id] or 0) <= 0 then return false end
	local price = B.refundPrice(R.ratingForXP(b.xp))
	if not craft().spendGold(player, price) then return false, ("It costs %d gold."):format(price) end
	B.refund(b, id)
	return true
end

function P.handles(action: any): boolean return action == "progress" or action == "group" or (type(action) == "string" and actions[action] ~= nil) end

-- returns ok, message, state
local function groups(): any return require(ServerScriptService:WaitForChild("GroupService")) end -- asked for late: it needs the combat modules
function P.request(player: Player, action: string, a: any): (boolean, string?, Dict?)
	if action == "group" then return groups().request(player, a) end
	local b, account = P.data(player)
	if not b then return false, nil, nil end
	if action == "progress" then return true, nil, P.state(player) end
	local ok, msg = actions[action](player, b, account, a)
	if ok then
		deal(b, account)
		P.publish(player)
		if api.sync and (action == "place" or action == "respec" or action == "keep" or action == "pick" or action == "jobPerk") then api.sync(player) end
	end
	return ok, msg, P.state(player)
end

---------------------------------------------------------------------------
-- Admin (F2) and tests: every card, ability, stat and job perk can be set by hand
---------------------------------------------------------------------------
local function toggle(list: { string }, id: string)
	local at = table.find(list, id)
	if at then table.remove(list, at) else table.insert(list, id) end
end
function P.admin(player: Player, op: string, a: any): (boolean, string)
	local b, account, c = P.data(player)
	if not b then return false, "Play a character first." end
	a = type(a) == "table" and a or {}
	if op == "group" then return groups().admin(player, a.how) end
	local n = tonumber(a.level)
	local whole = n and n == n and math.floor(n) or nil
	local msg
	if op == "rating" and whole then
		-- a real character of that rating: its points are there to place
		local cr = math.clamp(whole, 1, C.Rating.Max)
		b.xp = R.xpForRating(cr)
		b.free = math.max(0, R.pointsAt(cr) - R.spent(b.stats))
		msg = ("Combat Rating %d, %d points to place."):format(cr, b.free)
	elseif op == "stat" and whole and b.stats[a.id] then
		b.stats[a.id] = math.clamp(whole, 0, C.Stats.Devoted)
		msg = ("%s is %d."):format(a.id, b.stats[a.id])
	elseif op == "points" and whole then
		b.free = math.clamp(whole, 0, 1000)
		msg = ("%d points to place."):format(b.free)
	elseif op == "xp" and whole then
		P.award(player, math.clamp(whole, 1, 1e7))
		msg = ("%d combat XP."):format(whole)
	elseif op == "perk" and R.Perks.ById[a.id] then
		toggle(b.perks, a.id)
		msg = R.Perks.ById[a.id].name .. (table.find(b.perks, a.id) and " is yours." or " is gone.")
	elseif op == "ability" and R.Abilities.ById[a.id] then
		toggle(b.abilities, a.id)
		for i, id in ipairs(b.slots) do if id == a.id then b.slots[i] = "" end end
		msg = R.Abilities.ById[a.id].name .. (table.find(b.abilities, a.id) and " is learned." or " is forgotten.")
	elseif op == "hand" then -- one more hand than the rating gives
		b.hand = nil
		b.hands = R.handsDue(R.ratingForXP(b.xp)) - 1
		msg = "A hand of cards is waiting."
	elseif op == "abilityHand" then
		b.abilityHand = nil
		b.abilityHands = R.abilityHandsDue(R.ratingForXP(b.xp)) - 1
		msg = "A hand of abilities is waiting."
	elseif op == "refill" then
		b.burned, b.picks = {}, 0
		msg = "Burns and picks are back."
	elseif op == "jobPerks" then
		account.perks, account.daily = {}, {}
		msg = "Job perks can be chosen again."
	elseif op == "echoes" and whole then
		account.echoes = math.clamp(whole, 0, C.Rating.Echo.Most)
		msg = ("%d Echoes."):format(account.echoes)
	elseif op == "all" then
		for _, id in ipairs(C.Stats.Order) do b.stats[id] = a.max == true and C.Stats.Cap or 0 end
		b.xp = R.xpForRating(a.max == true and C.Rating.Max or 1)
		b.free = a.max == true and 0 or C.Rating.StartPoints
		msg = a.max == true and "Every stat is 100." or "Every stat is 0."
	elseif op == "reset" then
		c.build = B.new()
		msg = "A new fighter. Jobs are kept."
	else
		return false, "That can't be set."
	end
	b, account = P.data(player)
	deal(b, account)
	P.publish(player)
	if api.sync then api.sync(player) end
	send(player)
	return true, msg
end

Players.PlayerRemoving:Connect(function(p: Player) fights[p] = nil end)

return P
]=] })
table.insert(NEW, { path = 'ServerScriptService.SkillService', class = 'ModuleScript', source = [=[
-- Elysium: Ringbearers — combat and gathering skills: XP, bonuses, gates, damage attribution (server)
-- Put this ModuleScript in ServerScriptService, named "SkillService".
--
-- GameServer owns the profile and calls in here ([ElysiumSkills] patches):
--   SKILLS.init(api)                 api = { current, sync, notify }
--   SKILLS.pack(c) / SKILLS.unpackInto(slot, raw)   the "skills" part of a character save
--   SKILLS.onPlay(player, c)         a character slot starts
--   SKILLS.carryMul(c)               carry limit multiplier (Strength)
-- The save is GameServer's session-locked profile, so skill XP is written with
-- the rest of the character (and the craft data) in one UpdateAsync.
--
-- CombatServer calls the damage hooks ([ElysiumSkills] patch) with its fighter
-- tables (f.char, f.player, f.weapon, f.creature, f.hum ...):
--   SKILLS.scaleAttack(f, atk) -> atk     DEX attack speed
--   SKILLS.outgoing(attacker, target, amount, atk) -> amount   STR / DEX / MAG damage
--   SKILLS.absorb(target, amount, attacker) -> amount          Aegis shields
--   SKILLS.damaged(target, attacker, before, after, requested, atk)   XP and kill credit
--   SKILLS.poiseMul(char)                 poise damage and knockback taken
--   SKILLS.use(f, deed, other)            a dodge or a broken guard ([ElysiumProgression])
-- [ElysiumProgression] fighting skills are STATS now (0 to 150, ProgressionService, c.build): fighting gives one combat XP,
-- the Combat Rating rises with it and the points go where the fighting was. level(), levels() and the <Skill>Level
-- attributes still answer for Strength, Dexterity, Magic, Light, Medium and Heavy. Hunting and Alchemy are jobs: their XP
-- lies in the player's account, shared by every character (c.skills.xp is that table).
-- Per character (c.skills): weapons = { [weapon] = xp } for every weapon used ([ElysiumMastery]; SKILLS.weaponLevel(player, weapon))
--
-- Phase 1 rules (the damage ledger):
--   * XP comes only from HP that was actually removed (before - after).
--     Overkill, damage a shield took, damage to invulnerable or dead targets: 0.
--   * Per target, XP-eligible damage is capped at its max HP for its whole life,
--     so healing a creature (or a dummy getting back up) never makes more XP.
--   * Only creatures and hostile NPCs give full XP. Players give 0. Dummies give
--     CombatXP.Dummy.Mult while the skill is below Dummy.UntilLevel.
--   * Targets far below the skill's level give less (CombatXP.LevelPenalty).
--   * Hybrid attacks split the XP by their tag.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Skills = ReplicatedStorage:WaitForChild("Skills")
local D = require(Skills:WaitForChild("SkillData"))
local K = D.K
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items

local PROG = require(game:GetService("ServerScriptService"):WaitForChild("ProgressionService")) -- [ElysiumProgression]

local S = { D = D, K = K, PROG = PROG }
local api = {}

-- the jobs kept here (Hunting, Alchemy); [ElysiumMastery] the levels at which attacks look adept and master
local ALL = K.Skills.Order
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local GRADES = { { name = "adept" }, { name = "master" } }
do
	local mod = ReplicatedStorage:FindFirstChild("AnimConfig")
	local ok, cfg = pcall(function() return mod and require(mod) end)
	local from = ok and cfg and cfg.Mastery and cfg.Mastery.From or {}
	for i, g in ipairs(GRADES) do g.from = from[i + 1] or math.huge end
end

---------------------------------------------------------------------------
-- Profile glue
---------------------------------------------------------------------------
local function defaults(raw)
	raw = type(raw) == "table" and raw or {}
	local out = { xp = {}, weapons = {} } -- xp: the account's table takes its place when the slot starts
	for weapon in pairs(K.Mastery.Class) do -- [ElysiumMastery] weapons no longer in the game are dropped
		local v = type(raw.weapons) == "table" and tonumber(raw.weapons[weapon]) or 0
		if v == v and v > 0 then out.weapons[weapon] = v end
	end
	return out
end

function S.init(a)
	api = a
	PROG.init(a)
end
function S.pack(c)
	local k = c.skills or defaults(nil)
	return { weapons = k.weapons }
end
function S.unpackInto(slot, raw)
	slot.skills = defaults(raw and raw.skills)
end

function S.current(player)
	return api.current and api.current(player) or nil
end
function S.data(player)
	local c = S.current(player)
	if not c then return nil end
	c.skills = c.skills or defaults(nil)
	return c.skills, c
end
function S.notify(player, text)
	if api.notify then api.notify(player, text) end
end

local event -- RemoteEvent (SkillServer sets it)
function S.setEvent(ev) event = ev end
function S.fire(player, ...)
	if event and player and player.Parent then event:FireClient(player, ...) end
end

---------------------------------------------------------------------------
-- Levels, XP, published attributes
---------------------------------------------------------------------------
-- a stat's value (never below 1) or a job's level
function S.level(player, skill)
	if PROG.R.stat(skill) then return PROG.level(player, skill) end
	local k = S.data(player)
	return k and D.levelForXp(skill, k.xp[skill] or 0) or 1
end

local FIGHTING = { "Strength", "Dexterity", "Magic", "Light", "Medium", "Heavy" }
function S.levels(player)
	local out = {}
	for _, skill in ipairs(FIGHTING) do out[skill] = PROG.level(player, skill) end
	for _, skill in ipairs(ALL) do out[skill] = S.level(player, skill) end
	return out
end

-- the numbers combat, magic and movement read from the character
S.applyBonuses = PROG.apply

-- [ElysiumMastery] how well this character knows a weapon: its own level and its class level together
function S.weaponLevel(player, weapon)
	local k = S.data(player)
	if not k then return 1 end
	local own = D.levelForXp("Weapon", k.weapons and k.weapons[weapon] or 0)
	local class = K.Mastery.Class[weapon]
	return class and D.mastery(own, math.min(PROG.level(player, class), K.Skills.MaxLevel)) or own
end

function S.publish(player)
	local k = S.data(player)
	if not k then return end
	for _, skill in ipairs(ALL) do
		local xp = k.xp[skill] or 0
		player:SetAttribute(skill .. "XP", math.floor(xp))
		player:SetAttribute(skill .. "Level", D.levelForXp(skill, xp))
	end
	for weapon in pairs(K.Mastery.Class) do
		local xp = k.weapons and k.weapons[weapon]
		player:SetAttribute("WeaponXP_" .. weapon, xp and math.floor(xp) or nil)
	end
	PROG.publish(player)
end

local pending = {} -- [player] = { [skill] = xp } for batched popups
local function popup(player, skill, amount)
	local p = pending[player] or {}
	pending[player] = p
	p[skill] = (p[skill] or 0) + amount
end
-- [ElysiumProgression] combat XP: the rating rises with it, and stat says where the points go (nil: told before)
function S.addCombatXP(player, stat, amount)
	if not (type(amount) == "number" and amount > 0 and amount == amount) then return 0 end
	if stat then PROG.use(player, stat, amount) end
	if PROG.award(player, amount) <= 0 then return 0 end
	popup(player, "Combat", amount)
	return amount
end
function S.addXP(player, skill, amount, why)
	if PROG.R.stat(skill) then
		-- a cast that hit nothing teaches where the points go, not more: only enemies of the world give combat XP
		if why == "cast" then
			if PROG.inFight(player) then PROG.use(player, skill, amount) end
			return 0
		end
		return S.addCombatXP(player, skill, amount)
	end
	local k = S.data(player)
	if not (k and type(amount) == "number" and amount > 0 and amount == amount and k.xp[skill]) then return 0 end
	amount *= PROG.jobBonus(player, skill)
	local before = D.levelForXp(skill, k.xp[skill])
	local cap = D.xpForLevel(skill, K.Skills.MaxLevel) + 200000000
	k.xp[skill] = math.min(k.xp[skill] + amount, cap)
	local after = D.levelForXp(skill, k.xp[skill])
	popup(player, skill, amount)
	player:SetAttribute(skill .. "XP", math.floor(k.xp[skill]))
	if after ~= before then
		player:SetAttribute(skill .. "Level", after)
		PROG.jobChanged(player)
		S.notify(player, ("%s level %d."):format(K.Skills.Names[skill] or skill, after))
		S.fire(player, "LevelUp", skill, after)
	end
	return amount
end

-- [ElysiumMastery] one hit with a weapon: the weapon learns
function S.addWeaponXP(player, weapon, base, factor)
	local k = S.data(player)
	local class = K.Mastery.Class[weapon]
	if not (k and class and type(base) == "number" and base > 0 and base == base) then return end
	k.weapons = k.weapons or {}
	local before = S.weaponLevel(player, weapon)
	local had = k.weapons[weapon] or 0
	local cap = D.xpForLevel("Weapon", K.Skills.MaxLevel)
	k.weapons[weapon] = math.min(had + base * factor(D.levelForXp("Weapon", had)), cap)
	if math.floor(had) ~= math.floor(k.weapons[weapon]) then
		player:SetAttribute("WeaponXP_" .. weapon, math.floor(k.weapons[weapon]))
	end
	local after = S.weaponLevel(player, weapon)
	for _, g in ipairs(GRADES) do
		if before < g.from and after >= g.from then
			local def = WEAPONS[weapon]
			S.notify(player, ("%s: you now fight as %s %s."):format(def and def.Name or weapon, g.name == "adept" and "an" or "a", g.name))
		end
	end
end

-- [ElysiumStats] set one weapon's own XP directly (admin / tests)
function S.setWeaponXP(player, weapon, xp)
	local k = S.data(player)
	if not (k and K.Mastery.Class[weapon] and type(xp) == "number" and xp == xp) then return false end
	k.weapons = k.weapons or {}
	k.weapons[weapon] = xp > 0 and math.min(xp, D.xpForLevel("Weapon", K.Skills.MaxLevel)) or nil
	S.publish(player)
	return true
end

-- set XP directly (admin / tests)
function S.setXP(player, skill, xp)
	if type(xp) ~= "number" then return false end
	local stat = PROG.R.stat(skill)
	if stat then return (PROG.admin(player, "stat", { id = stat, level = D.levelForXp(skill, xp) })) end
	local k = S.data(player)
	if not (k and k.xp[skill]) then return false end
	k.xp[skill] = math.max(0, xp)
	PROG.jobChanged(player)
	S.publish(player)
	if api.sync then api.sync(player) end
	return true
end

task.spawn(function()
	while true do
		task.wait(K.CombatXP.PopupEvery)
		for player, p in pairs(pending) do
			pending[player] = nil
			if player.Parent then
				for skill, amount in pairs(p) do S.fire(player, "XP", skill, amount) end
			end
		end
	end
end)

function S.onPlay(player, c)
	c.skills = c.skills or defaults(nil)
	PROG.onPlay(player, c) -- the build, the shared jobs, hands of cards that are owed
	S.publish(player)
end

-- the Strength carry bonus (GameServer's carry limit x this), and what cards add on top
function S.carryMul(c)
	return PROG.carry(c)
end

---------------------------------------------------------------------------
-- Gates
---------------------------------------------------------------------------
-- [ElysiumProgression] owner's ruling Dec 31: armour is never locked by a skill; weight is what it costs
function S.canWear() return true end
function S.canInstallImplant(player, upgradeId)
	local u = K.Gates.Implants[upgradeId]
	if not (u and u.skill) then return true end
	return D.meetsGate(u.skill, S.levels(player))
end

---------------------------------------------------------------------------
-- Combat hooks
---------------------------------------------------------------------------
-- the item def in the active hotbar slot (forged weapons carry their metal)
function S.heldDef(player)
	local c = S.current(player)
	local inv = c and c.inv
	local s = inv and inv.active and inv.active > 0 and inv.bar[inv.active]
	return s and DEF[s.id] or nil, s and s.id
end

-- scaling tag of an attack: atk.Tag (spells), or the fighter's weapon
function S.tagOf(f, atk)
	if atk and atk.Tag then return atk.Tag end
	if not f or f.creature then return nil end
	local def = f.player and S.heldDef(f.player) or nil
	return D.weaponTag(f.weapon, def)
end

-- what kind of target f is for XP: creature | hostile | dummy | player | neutral
function S.classify(f)
	if not f then return "neutral" end
	if f.player then return "player" end
	if f.creature then return "creature" end
	local char = f.char
	local mode = char and char:GetAttribute("NpcMode")
	if char and (char:GetAttribute("Hostile") == true or mode == "bandit") then return "hostile" end
	if f.provoked or mode == "training" or mode == "passive" or mode == "wanderer"
		or (char and char.Name == "Training Dummy") then
		return "dummy"
	end
	return "neutral"
end
local function hostileSource(f)
	local k = S.classify(f)
	return k == "creature" or k == "hostile"
end
S.hostileSource = hostileSource

-- attacks keep their timing: a parry window must not depend on the attacker's stats
function S.scaleAttack(_, atk) return atk end

-- weapon class of a blow, and the share of it that a silver or gold blade deals as magic
local function classOf(f, atk)
	if atk and atk.Tag then
		if (atk.Tag.MAG or 0) > 0 then return "Spell", 0 end
	end
	if not f or f.creature then return nil, 0 end
	local weapon = f.weapon
	if weapon == "Fists" then return "Fists", 0 end
	local tag = D.weaponTag(weapon, f.player and S.heldDef(f.player) or nil)
	local total = 0
	for _, v in pairs(tag or {}) do total += v end
	return K.Mastery.Class[weapon], total > 0 and (tag.MAG or 0) / total or 0
end

function S.outgoing(attacker, target, amount, atk)
	if not (attacker and attacker.player and type(amount) == "number") then return amount end
	local class, magic = classOf(attacker, atk)
	if not class then return amount end
	return amount * PROG.damage(attacker.player, class, magic, target ~= nil and target.player ~= nil)
end

function S.poiseMul(char)
	if not char then return 1 end
	local mul = char:GetAttribute("SkillPoiseMul") or 1
	local more = (char:GetAttribute("PlatePoise") or 0) * (char:GetAttribute("WornPlate") or 0) + (char:GetAttribute("BareChest") and char:GetAttribute("BarePoise") or 0) -- [ElysiumCards]
	return more > 0 and 1 / (1 / mul + more / 100) or mul
end

---------------------------------------------------------------------------
-- Shields (Aegis) and wound pools (heal XP)
---------------------------------------------------------------------------
local shields = setmetatable({}, { __mode = "k" }) -- [char] = { hp, untilT, caster }
local wounds = setmetatable({}, { __mode = "k" }) -- [char] = hostile damage not yet healed for XP

function S.setShield(char, hp, duration, caster)
	shields[char] = { hp = hp, untilT = os.clock() + duration, caster = caster }
	char:SetAttribute("Shield", math.floor(hp))
	task.delay(duration, function()
		local s = shields[char]
		if s and os.clock() >= s.untilT - 0.01 then
			shields[char] = nil
			if char.Parent then char:SetAttribute("Shield", nil) end
		end
	end)
end

function S.absorb(target, amount, attacker)
	local char = target and target.char
	local s = char and shields[char]
	if not s or os.clock() > s.untilT or amount <= 0 then return amount, 0 end
	local took = math.min(s.hp, amount)
	s.hp -= took
	if s.hp <= 0.001 then
		shields[char] = nil
		char:SetAttribute("Shield", nil)
	else
		char:SetAttribute("Shield", math.floor(s.hp))
	end
	-- the caster learns from shield points that stopped hostile damage
	if took > 0 and s.caster and s.caster.Parent and hostileSource(attacker) then
		S.addXP(s.caster, "Magic", took * K.SpellXP.ShieldXPPerPoint, "shield")
	end
	return amount - took, took
end

-- heal a character; XP for the healer from hostile wounds only. Returns healed, xp
-- late: healing that a card had put off (S.medicine, set by AbilityService)
function S.heal(healer, char, amount, late)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hum and hum.Health > 0 and amount > 0) then return 0, 0 end
	if char:GetAttribute("CombatState") == "downed" then return 0, 0 end
	local receiver = Players:GetPlayerFromCharacter(char)
	if healer and receiver and receiver ~= healer and PROG.awake(receiver, "ColdShoulder") then return 0, 0 end -- [ElysiumCards]
	if not late and S.medicine and S.medicine(char, amount, function(n) S.heal(healer, char, n, true) end) then return 0, 0 end -- [ElysiumCards] Late Medicine
	local before = hum.Health
	hum.Health = math.min(hum.MaxHealth, before + amount * (char:GetAttribute("SkillHealMul") or 1))
	local healed = hum.Health - before
	local pool = wounds[char] or 0
	local eligible = math.min(healed, pool)
	wounds[char] = pool - eligible
	local xp = 0
	if eligible > 0 and healer then
		xp = S.addXP(healer, "Magic", eligible * K.SpellXP.HealXPPerPoint, "heal")
	end
	return healed, xp
end
function S.wounds(char) return wounds[char] or 0 end

---------------------------------------------------------------------------
-- The damage ledger
---------------------------------------------------------------------------
local ledgers = setmetatable({}, { __mode = "k" }) -- [target char] = ledger
-- ledger = { maxHp, credited (XP-eligible total), dealt = { [player] = effective }, last = {fire, overkill, player} }
local function ledgerOf(f)
	local l = ledgers[f.char]
	if not l then
		l = { maxHp = f.hum.MaxHealth, credited = 0, dealt = {}, last = nil }
		ledgers[f.char] = l
	end
	return l
end
function S.ledger(char) return ledgers[char] end

local function targetInfo(f)
	local kind = S.classify(f)
	if kind == "creature" then
		local c = K.Creatures[f.creature]
		return kind, c and c.xpMult or 1, c and c.level or 1
	elseif kind == "hostile" then
		return kind, K.CombatXP.HostileNpcMult, (f.char:GetAttribute("Level") or K.CombatXP.HostileNpcLevel)
	elseif kind == "dummy" then
		return kind, K.CombatXP.Dummy.Mult, K.CombatXP.Dummy.Level
	end
	return kind, 0, 1
end
S.targetInfo = targetInfo

local USE, RATE = PROG.R.C.Use, PROG.R.C.Rating
local creatureListeners = {}
function S.onCreatureDamaged(fn) table.insert(creatureListeners, fn) end

function S.damaged(target, attacker, before, after, requested, atk)
	if not (target and target.hum) then return end
	local eff = math.max(0, (before or 0) - math.max(after or 0, 0))
	if before <= 0 then eff = 0 end -- already dead
	-- players hurt by hostile NPCs and creatures build a wound pool (heal XP), and learn to take it
	if target.player and eff > 0 and hostileSource(attacker) then
		wounds[target.char] = (wounds[target.char] or 0) + eff
		PROG.fight(target.player)
		PROG.use(target.player, "Vigor", eff * USE.Taken)
	end
	if not (attacker and attacker.player) then return end
	local l = ledgerOf(target)
	l.dealt[attacker.player] = (l.dealt[attacker.player] or 0) + eff
	l.last = { player = attacker.player, fire = atk and atk.Fire == true, overkill = math.max(0, (requested or 0) - (before or 0)), killed = (after or 1) <= 0 }
	if target.creature then
		for _, fn in ipairs(creatureListeners) do task.spawn(fn, target, attacker, eff, l) end
	end
	-- XP
	local kind, mult, tLevel = targetInfo(target)
	if mult <= 0 or eff <= 0 then return end
	local eligible = math.min(eff, math.max(0, l.maxHp - l.credited))
	if eligible <= 0 then return end
	l.credited += eligible
	local class = classOf(attacker, atk)
	if not class then return end
	local player = attacker.player
	local function factor(lvl) -- what a target is worth to a skill of this level
		if kind == "dummy" and lvl >= K.CombatXP.Dummy.UntilLevel then return 0 end
		return mult * D.levelPenalty(lvl, tLevel)
	end
	if class ~= "Spell" then S.addWeaponXP(player, attacker.weapon, eligible * K.CombatXP.XPPerDamage, factor) end -- [ElysiumMastery] spells train no weapon
	-- [ElysiumProgression] one combat XP for the blow; what it was made of decides where the points go
	local xp = eligible * K.CombatXP.XPPerDamage * factor(math.max(1, PROG.rating(player) * RATE.CreatureScale))
	if xp <= 0 then return end
	if kind ~= "dummy" then PROG.fight(player) end
	if class == "Spell" then
		PROG.use(player, "Attunement", xp * USE.Spell)
	else
		if class ~= "Fists" then PROG.use(player, class, xp * USE.Class) end
		local swing = attacker.atk and attacker.atk.kind
		if swing == "heavy" or swing == "finisher" or swing == "skill" or swing == "air" or class == "Heavy" then
			PROG.use(player, "Strength", xp * USE.Heavy)
		else
			PROG.use(player, "Dexterity", xp * USE.Light)
		end
		PROG.use(player, "Endurance", (atk and atk.Cost or 0) * USE.Stamina)
	end
	local hum = attacker.hum
	if l.last.killed and hum and hum.Health < hum.MaxHealth * 0.25 then
		PROG.use(player, "Willpower", l.maxHp * USE.LastQuarter * mult)
	end
	S.addCombatXP(player, nil, xp)
end

-- [ElysiumProgression] deeds without damage. deed: "dodge" (f slipped a blow of other), "guard" (f broke other's guard),
-- "block" (f held a blow of other; amount = stamina it cost)
function S.use(f, deed, other, amount)
	if not (f and f.player and hostileSource(other)) then return end
	PROG.fight(f.player)
	if deed == "dodge" then
		PROG.use(f.player, "Dexterity", USE.Dodge)
	elseif deed == "guard" then
		PROG.use(f.player, "Strength", USE.GuardBreak)
	elseif deed == "block" then
		PROG.use(f.player, "Endurance", (amount or 0) * USE.Stamina)
	end
end

Players.PlayerRemoving:Connect(function(p)
	pending[p] = nil
end)

return S
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number of Combat Rating, stats, cards, abilities, jobs and respec. Change balance here, nowhere else.
-- Dependencies: none.
-- Public API: a plain table (see the sections below).

local C = {}

---------------------------------------------------------------------------
-- SAVES
-- The main game and older copies save in "ElysiumProfiles_v1" and cannot read a version 2 save. This file never opens that
-- store. The day the system goes into the main game: set Store to "ElysiumProfiles_v1" THERE. Every save is then converted
-- when it is loaded, and the old one is kept once under the player's key + "_v1".
---------------------------------------------------------------------------
C.Save = { Store = "ElysiumProfiles_Playtest_v2" }

---------------------------------------------------------------------------
-- STATS
---------------------------------------------------------------------------
C.Stats = {
	Order = { "Light", "Medium", "Heavy", "Ranged", "Strength", "Dexterity", "Endurance", "Vigor", "Attunement", "Intelligence", "Willpower" },
	Groups = {
		{ name = "Weapons", stats = { "Light", "Medium", "Heavy", "Ranged" } },
		{ name = "Body", stats = { "Strength", "Dexterity", "Endurance", "Vigor" } },
		{ name = "Mind", stats = { "Attunement", "Intelligence", "Willpower" } },
	},
	-- names other scripts used before this system: they keep working
	Alias = { Magic = "Attunement" },
	Text = {
		Light = "Light weapons deal more damage.",
		Medium = "Medium weapons deal more damage.",
		Heavy = "Heavy weapons deal more damage.",
		Ranged = "Bows deal more damage.",
		Strength = "Heavy and medium weapons hit harder, and you carry more.",
		Dexterity = "Light and medium weapons hit harder, and you run a little faster.",
		Endurance = "More stamina, and you hold your ground.",
		Vigor = "More health, and you carry a little more.",
		Attunement = "Your spells are stronger.",
		Intelligence = "More mana, and it returns faster.",
		Willpower = "It does not say.",
	},
	Soft = 75, -- points above this cost 2 each
	Cap = 100, -- one stat, and only one, may go past this (devotion); points above it cost 3
	Devoted = 150,
	DevotionLimit = 50, -- once devoted, cards asking for more than this in another stat fall asleep
	Marks = { 25, 50, 75, 100, 125 }, -- passing one puts its new cards in the next hand
	-- per point: percent, or units for Health / Stamina / Mana (the bases are 100)
	Per = {
		Class = 0.3, Main = 0.3, Half = 0.15, -- weapon class, its stat, and the two halves of a medium weapon
		FistStrength = 0.36, FistDexterity = 0.24,
		Spell = 0.9, SpellMetal = 0.6, SpellEffect = 0.45, -- spell damage; the magic share of a silver blade; heals and shields
		Health = 0.4, Stamina = 0.5, Mana = 1, ManaReturn = 0.5,
		Carry = 0.25, Run = 0.04, Resist = 0.3,
	},
	Base = { Health = 100, Stamina = 100, Mana = 100 },
	PvPDamage = 0.5, -- damage from stats and cards counts this much against players
	-- who fights with what: weapon class -> the stats that carry its second half
	Support = { Light = { Dexterity = 0.3 }, Medium = { Strength = 0.15, Dexterity = 0.15 }, Heavy = { Strength = 0.3 }, Ranged = { Dexterity = 0.3 } },
}

---------------------------------------------------------------------------
-- COMBAT RATING
-- Time to a rating (design): hours = Linear * (CR - 1) + Square * (CR - 1)^2, so 4.4 h to 50 and 25 h to 150.
-- XP a rating needs = those hours x what a fighter of that rating earns in an hour (XPPerHour, a model:
-- 12 damage per second for 40 % of the hour at 0.4 XP per damage, on creatures worth more as they get harder).
---------------------------------------------------------------------------
C.Rating = {
	Max = 150,
	Hours = { Linear = 0.0517, Square = 0.000783 },
	XPPerHour = { Base = 7000, PerLevel = 200, Max = 19000 },
	StartPoints = 15,
	FreePoints = 1, UsePoints = 2, -- a level gives one point to place and two to what you fought with
	HeldMost = 2, -- waits when everything you used is locked
	CreatureScale = 2 / 3, -- creature levels run to about 100, Combat Rating to 150
	Echo = { From = 75, Bonus = 0.25, Most = 4 }, -- a lost character of this rating speeds up the next ones
}

-- What a deed is worth to the stat behind it. It only decides where the two points go, never how fast you level.
C.Use = {
	Class = 1, Heavy = 0.6, Light = 0.5, -- per XP of a hit: the weapon class, then Strength (heavy blows) or Dexterity (light ones)
	Spell = 1, Taken = 0.4, Stamina = 0.14, Mana = 0.2, -- per XP of a spell; per health lost, stamina and mana spent
	Dodge = 3, GuardBreak = 6, LastQuarter = 0.4, -- a dodge, a guard broken, per health of a foe beaten while under a quarter health
	InFight = 12, -- seconds after trading blows with an enemy of the world that count as a fight
}

---------------------------------------------------------------------------
-- PERK CARDS
---------------------------------------------------------------------------
C.Perks = {
	-- a hand every 5 ratings to 50, then every 10
	Every = 5, Until = 50, Then = 10,
	Hand = 3, FourthAt = 30, FifthAt = 75, -- Willpower
	Weight = { Common = 10, Rare = 7, Legendary = 2 },
	Legendaries = 2,
	FreezeFrom = 20,
	BurnFrom = 40, Burns = 3, MoreBurns = 3, -- the second three come with the fifth card
	Pick = { 75, 150 }, -- at these ratings one hand may be answered with any card you qualify for
	MarkWithin = 3, -- a marked card comes within this many hands once you qualify
	JobMarks = { 25, 50, 75, 93 },
	-- small stat bonuses: how much of each one point buys, and the most points of one kind
	Point = { Health = 1, Stamina = 2, Mana = 4, Poise = 2, Carry = 2, Light = 1, Medium = 1, Heavy = 1, Ranged = 1, Spell = 1, Resist = 2, Healing = 2, StaminaReturn = 2, ManaReturn = 2 },
	PointsMost = 15,
	-- cards whose main effect works in a fight already (their small bonus always does)
	ManaSooner = 0.3, -- Clear Mind, seconds
	WalkItOff = 0.5, TravellersPack = 1.1, DeepLungs = 1.5, IronMantle = 1, BareChest = 15, -- wounds close in half the time, load before you slow down, breath, poise for each piece of plate and without a chestpiece
	Weathered = 0.5, PreyMost = 10,
	Sight = { fill = 0.86, tag = 60, most = 12, step = 0.35, steps = 48, stepSize = 0.7, tone = "rbxasset://sounds/electronicpingshort.wav", volume = 0.18, speed = 0.5 }, -- what CardClient draws: outlines, names, footprints; the tone of Canary
	OnClient = { "KeepTheSpeed", "SecondHandhold", "TwiceInTheAir", "CloakOnTheWind", "LookTwice", "FalseSeal", "SwimInIron" }, -- published as Card<id>: the player's own movement asks for them
	Move = { keep = 3, reach = 2, dashes = 1, cloak = 3 }, -- seconds a speed is kept, studs a ledge may be missed by, dashes more, seconds a cloak carries
	LightPurse = { under = 100, more = 1.1, less = 0.95 }, -- combat XP by the gold carried
	-- cards you use yourself, with the card key (CardKeyClient, CardDeeds). wait: seconds until the next time
	Key = "Tab", Pad = "ButtonY", PadNext = "DPadRight", -- by place on the keyboard; on a pad together with the left trigger
	Keyed = {
		ComeBackHere = { wait = 0 }, PocketFullOfKnives = { wait = 0.5 }, ShieldThrow = { wait = 12 }, LivingShield = { wait = 25 }, HookAndBlade = { wait = 20 }, RopeAndRider = { wait = 20 },
		LeaveItHanging = { wait = 0 }, BorrowedSpell = { wait = 40 }, TwoHandsOneSeal = { wait = 0 }, SayItAloud = { wait = 120 }, CleanSlate = { wait = 30 }, OldFriend = { wait = 0 },
		SmokeFlower = { wait = 40 }, FireWater = { wait = 30 }, GoodSnare = { wait = 0 }, TheLongHunt = { wait = 180 }, TheCloakStays = { wait = 45 }, TheKindestTheft = { wait = 0 },
		TheCalm = { wait = 90 }, RingOfRoots = { wait = 60 }, HarvestHome = { wait = 180 }, MoonOnAHook = { wait = 60 }, Counterweight = { wait = 45 },
		SafetyLine = { wait = 120 },
		BattleCry = { wait = 45 }, PointThemOut = { wait = 60 }, UpYouGo = { wait = 8 },
	} :: { [string]: { wait: number } },
	Working = {
		QuickHands = true, QuickerStill = true, ComeBackHere = true, PocketFullOfKnives = true, PommelStrike = true, PastTheLimit = true, DragTheIron = true, LeaveItHanging = true,
		BeltGrab = true, SendThemBack = true, LivingShield = true, HookAndBlade = true, SoftFeet = true, FalseSeal = true, CleanSlate = true, TurnThePage = true, BiteTheTongue = true,
		SayItAloud = true, LookTwice = true, UnderTheGuard = true, TheKnifeSaysIt = true, FallingStar = true, FullLoad = true, RopeAndRider = true, BorrowedSpell = true,
		ShieldThrow = true, LanceArm = true, TurnWithIt = true, OldFriend = true, LateMedicine = true, SmokeFlower = true, FireWater = true, GoodSnare = true,
		TheLongHunt = true, TheCloakStays = true, TheKindestTheft = true, TwoHandsOneSeal = true, TheCalm = true, RingOfRoots = true, HarvestHome = true, MoonOnAHook = true, Counterweight = true,
		NeverAlone = true, BadCompany = true, LastOneUp = true, LoneWolf = true, BattleCry = true, PointThemOut = true, TradingPlaces = true, BehindYou = true, SharedBurden = true, InOneVoice = true, UpYouGo = true,
		SafetyLine = true, FirstAboard = true, SingThemOn = true, UsedToTheDeep = true, SwimInIron = true, WhereItSank = true,
		ToughStart = true, Finisher = true, Grudge = true, LastCrack = true, KnuckleTap = true, Hamstring = true, DrawnIsStruck = true, BleedingEdge = true,
		CloseQuarters = true, OffBalance = true, SevenSmallWounds = true, HeldBack = true, NowhereToRun = true, WideBerth = true, ChangeOfMind = true, SteelRhythm = true,
		TheBind = true, SameAgain = true, OldAcquaintance = true, Riposte = true, AnswerInKind = true, ChangeOfStance = true, LeanOnIt = true, TreeFeller = true,
		Momentum = true, Shieldbreaker = true, SplitTheShield = true, Grip = true, HeavyHitter = true, CrushingWeight = true, ShoulderFirst = true, Untouched = true,
		FreeStep = true, Rooted = true, ThreeStepsBack = true, SecondWind = true, ThirdWind = true, QuickRecovery = true, EmptyLungs = true, NotYet = true,
		MovingWall = true, BloodUp = true, PaidBack = true, SecondBreath = true, Clotting = true, LongGoodbye = true, ClearMind = true, HoldFast = true,
		Unmoved = true, StillUnmoved = true, Again = true, OnlyPushed = true, Spellblade = true, WeightOfTheSwing = true, Duellist = true, WardensStance = true,
		DancingGuard = true, BaitTaken = true, GlassEdge = true, LightPurse = true, NoGuard = true, AllIn = true, SlowToAnger = true, ColdShoulder = true,
		BackOnYourFeet = true, KipUp = true, WrongBeat = true, LastWord = true, WaitForIt = true, NeverRushed = true, ThreeGoodCuts = true, BellRinger = true,
		SlowBlood = true, WhatTheTideOwes = true, HeartOfTheMountain = true, ItSaidNo = true, FractureLine = true, TearFree = true, IronMantle = true, BareChest = true,
		SteadyLight = true, CleanLight = true, Kindling = true, Undertow = true, OffYourFeet = true, SpreadingFire = true, StruckTwice = true, FireWithFire = true,
		BorrowTheRain = true, GlassShield = true, UnfinishedSign = true, SecondSignature = true, RingOfSigns = true, RunningOver = true, TrainOfThought = true, WalkingWord = true,
		PayInRed = true, Overdraw = true, OneSong = true, BurningLow = true, ShorterBreath = true, CutTheWord = true, LightningInTheHeel = true, BurnItShut = true,
		WalkItOff = true, TravellersPack = true, DeepLungs = true,
		FieldDressing = true, SteadyHands = true, BeneathYou = true, ThickSkin = true, ScarTissue = true, StubbornBones = true, Weathered = true, LoudHeart = true,
		StareItDown = true, FieldButcher = true, KnowYourPrey = true, WarmShapes = true, OffTheWall = true, EmptySaddle = true, KeepTheSpeed = true, SecondHandhold = true,
		TwiceInTheAir = true, CloakOnTheWind = true, TheMeasure = true, QuickSwap = true, LetItFall = true, Aftershock = true, RedIron = true, StoneSense = true,
		StrikeTheSeam = true, Canary = true, BattleReader = true, LongGame = true, MarginNotes = true, ToldYouSo = true, RedThread = true, FollowTheRed = true,
	} :: { [string]: boolean },
}

---------------------------------------------------------------------------
-- ABILITIES
---------------------------------------------------------------------------
C.Abilities = {
	First = 2, Every = 12, Last = 144, -- draws at Combat Rating 2, then 12, 24 ... 144
	Hand = 3, FirstAsks = 5, -- the first hand ignores requirements up to this
	SecondSchool = 60, -- Attunement
	LevelEvery = 20, Levels = 5,
	Schools = { Fire = true, Storm = true, Sea = true, Holy = true, Blood = true, Nature = true, Death = true, Force = true, Ash = true },
	Open = { Mend = true }, -- taught to every school
	Slots = { "CU", "CU", "CU", "M", "S", "CUMS" },
	SlotNames = { "Combat", "Combat", "Combat", "Movement", "Support", "Any" },
	KindNames = { C = "Combat", M = "Movement", S = "Support", U = "Special" },
	Castable = {} :: { [string]: boolean }, -- abilities that can already be used (filled below)
	Cast = { -- seconds and studs unless it says otherwise
		Least = 0.3, Full = 0.9, HoldFor = 2, Perfect = 0.12, PerfectSaves = 0.25, -- a spell: earliest release, fully charged, how long it can be kept, releasing on the ring
		SetBack = 0.3, DropCost = 10, -- a light hit; the stamina it costs to give up a charge
		ChargeWalk = 0.7, SignWalk = 0.5, BlowWalk = 0.4, -- shares of walk speed
		WaitSpell = 1.2, WaitBlow = 0.35, -- how long a key pressed during a swing or a dodge is kept
		ParryFrames = 10, ParryFramesNext = 8, -- agreed with the combat thread: 0.17 s, and 0.13 s for the later blows of one ability
		Near = 12, ReachSpeed = 20, LongerMost = 0.5, BackAfter = 0.6, -- a parried caster this near is held until the parrier can reach them; from further away a thrown spell flies back
		Stay = 0.25, MissedGrab = 0.8, GrabAgain = 8, StaggerPoise = 22,
		Aim = 0.7, Body = 1.5, Tall = 8, Follow = 1.25, -- how straight you must look (dot), a body's radius, height of what hits around a point, how far past its range a thrown thing still arrives (factor)
		FriendAfter = 30, Remember = 12, PerLevel = 0.08, GodlessTakes = 0.8,
		Shields = { Gladius = true, Hoplite = true, VikingAxe = true }, -- weapons whose guard is a shield
		Cards = { -- what perk cards do to spells
			OffYourFeet = 0.5, Undertow = 6, UnfinishedSign = { within = 4, less = 0.3 }, SecondSignature = 0.15, BorrowTheRain = 0.15, RingOfSigns = { most = 5, each = 0.04 },
			GlassShield = { damage = 10, studs = 8 }, RunningOver = 10, TrainOfThought = 20, PayInRed = { below = 0.4, health = 5 }, Overdraw = 2, -- mana for one health
			OneSong = { cost = 0.4, cooldown = 0.3 }, BurningLow = { more = 0.15, less = 0.05 }, ShorterBreath = 1, CutTheWord = 3,
			LightningInTheHeel = { within = 3, damage = 8, studs = 3 }, BurnItShut = 5,
		},
		ShowRange = 160, MostZones = 40, Slowly = 0.1, Requests = 12, RequestsPerSecond = 8,
	},
	Keys = { "Z", "V", "G", "LeftAlt", "X", "U" }, -- by place on the keyboard (C slides, Y throws the hook). X stays Mend while the support slot is empty
	Pads = { "ButtonX", "ButtonB", "ButtonR1", "ButtonA", "ButtonR3", "ButtonL1" }, -- together with the left trigger; R3 alone
	PadNames = { "LT X", "LT B", "LT RB", "LT A", "R3", "LT LB" },
}

---------------------------------------------------------------------------
-- JOBS (shared by all characters of a player)
---------------------------------------------------------------------------
C.Jobs = {
	Live = { Mining = true, Smithing = true, Hunting = true, Crafting = true, Alchemy = true, Sailing = true }, -- the jobs that give XP today; only their cards are in the deck
	Max = 100,
	Echoes = 4,
	-- the job perks that do something today (JobPerkService); the screens say "Comes later" on every other one
	Working = {
		["Good Basket"] = true, ["Follow the Vein"] = true, ["First Light"] = true,
		["Warm Hammer"] = true, ["Full Furnace"] = true, ["Coal Saver"] = true, ["Steady Grade"] = true,
		["Nothing Wasted"] = true, ["Light Bundle"] = true,
		["Many Hands"] = true, ["Never Empty"] = true,
		["Gentle Fingers"] = true, ["Regrowth"] = true, ["Garden of One"] = true,
		["Trim Sails"] = true, ["Good Pay"] = true, ["Slow Breath"] = true, ["Sharp Glass"] = true, ["Lift Bag"] = true, ["Pearl Hand"] = true, ["Wreck Rights"] = true,
	},
	OnClient = { ["Sharp Glass"] = { "SharpGlass", "SharpGlass" }, ["Good Pay"] = { "GoodPay", "GoodPay" } }, -- published as a player attribute with a number of Sailing below: the player's own screen asks
	Sailing = { -- SailingJob. XP is meant to reach level 100 in about 80 hours
		Ships = { 1, 15, 35, 55, 75 }, Depths = { 1, 20, 45, 70 }, -- the levels from which a ship of that tier, or water that deep, teaches its full worth
		Voyage = { 0.12, 0.25, 0.55, 1.05, 2.4 }, -- XP for each stud between two piers, by the ship's tier
		VoyageFrom = 1500, Rough = 0.5, Serve = 30, -- studs; deep water and night add up to this share; seconds aboard before a hand has a part
		Sunk = { 400, 1500, 5000, 10000, 18000 }, Beast = { 1500, 4000, 9000, 16000, 25000 }, -- a ship sunk, a leviathan slain
		Again = 0.75, Least = 0.2, Rest = 7200, -- the same class pays this share less each time, never under Least, until Rest seconds without one
		Finds = { 120, 450, 1200, 2600 }, Page = 300, -- one find, by depth; a new harbour or a new sea
		TrimSails = 1.1, GoodPay = 0.8, SlowBreath = 1.15, SharpGlass = 1.25,
		LiftBag = { weight = 6, full = 0.9 }, -- finds this heavy go up by themselves, and everything that floats once the pack is this full
		PearlHand = { chance = 1 / 8, shells = { clam = "SeaPearl", dark_clam = "BlackPearl" } },
		SingThemOn = 0.6, FirstAboard = { time = 6, less = 0.1, every = 20 }, Rope = 60, UsedToTheDeep = 1.3, WhereItSank = 300,
		Look = 5, LookEvery = 5, -- seconds between two looks for wrecks (a swimmer), beats between two (a ship)
		Wrecks = { iron = true, oak = true, copper = true, cask = true, bell = true, chest = true }, -- a site with one of these is a wreck
		MarkFor = 1200, MarkNear = 60, -- seconds the mark of Wreck Rights stays, studs at which it goes
	},
	Day = 86400, -- seconds in "once a day"; a day starts at midnight UTC
	Perks = {
		OreWeight = 0.85, GameWeight = 0.75, -- Good Basket; Light Bundle
		CritOre = 1, -- Double Strike: ore for each critical hit
		FurnaceTime = 0.7, Coal = 0.25, -- Full Furnace; Coal Saver: chance to get each piece of coal back
		BandagesAtOnce = 5, FreeKinds = { Bandages = true, Bags = true }, -- Many Hands; Never Empty: recipe categories
		PickTwice = 0.2, PickAgain = 2, Regrow = 0.7, -- Gentle Fingers: chance, seconds until it stands again; Regrowth
		SeamReach = 7, SeenVeins = 6, -- Strike the Seam (studs), Stone Sense (outlines at once)
		VeinShown = 90, VeinNear = 14, -- Follow the Vein: seconds the mark stays, studs at which it goes
	},
}

---------------------------------------------------------------------------
-- RESPEC
---------------------------------------------------------------------------
C.Respec = {
	Points = 10, -- given back at a time
	GoldBase = 20, GoldPerRating = 4,
	-- parts tagged with this are the shrines; while the world has none, it works anywhere out of a fight
	ShrineTag = "RespecShrine", Range = 14,
}

-- the same list as AbilityDeeds (tests compare them)
for id in string.gmatch([[
	EmberBolt TongueOfFire BurntPath HotEdge ItFollowsYou Backdraft SwallowFire Kiln NothingLeftToBurn HangingBolt StaticStep ThirdStrike GroundingPin Fork Clap
	EyeOfTheStorm LateVerdict BurstMain Breaker RideTheSwell SaltInTheWound DeepWater SeaWall Squeeze ThreeFathoms TheSeaStandsUp Mend FirstLink StandHere Hoist
	BoundTogether Smite VowOfPeace FourChains PulledApart RedLash CallItBack OpenVein Scab Leash RedMist SharedWound RedRain EveryDrop PetalCut Briar OnTheWind Pollen
	WaitingBud TurnOfTheSeason RingOfPetals ThousandSmallCuts TheWholeMeadow BlackSplinter ComeApart DeadGround NotQuiteHere Rust BorrowedTime Unravel OldWound TheLastBound
	Shove Aegis GatherStones LongStep Heavier Lift StonesThrow ReturnToSender Down MountainOnYourBack GreyTouch CloakOfAsh WhyGoOn Dull WeightOfYears LongSorrow Colourless
	Viper HeelCut CutTheBreath ReverseGrip RoundTheSide EmptySleeve ThroughAndOut RainOfPoints OneThinLine LongThrust WheelCut BeatAside PassingStep HighGuard Moulinet
	HiltAndEdge ChooseYourEnding EveningCut FellingBlow LowSweep NotMoving DragAndRun SplitTheGround GraveDigger GuardCrusher HammerFall WorldSplitter BodyBlow BullRush
	OneTwoBreak RollWithIt Headbutt Haymaker LiverShot ClinchAndKnee IronJaw FlyingKnee HundredFists LightsOut HipThrow AnklePick CatchTheWrist Suplex ChokeHold
	WallMeetsFace SwingRound FromTheTop Piledriver ThrowTheWorld LongChain ZeroDistance CutTheSpell LeaveItIn KickOffTheAir WhereItWillBe ReelIn JustStrength EveryStepCounts
	EverythingIHave Stomp NearestThing WarShout BreakLoose Overpower ShakeTheEarth SideStep CartwheelKick WallSpring SpinningHeel Flicker PlantYourFeet ShoulderCheck Outlast
	RollingStone Shell Unstoppable Grit ReturnTheFavour WalkThroughIt SecondHeart TooStubborn NameTheWeakness SnareSeal CalledShot MirrorLesson StartOver SteelGaze
	SteadyBreath Refuse GetUp HeavyPresence NotYours BladeAndWord ThrownSign FallingMountain Duel BattleMedic CounterTackle FeatherAndStone SmokeAndTeeth
]], "%a+") do C.Abilities.Castable[id] = true end

-- Paper Cuts asks the limbs for a better chance: only where the limb rules that know it are in the place
do
	local ok, limb = pcall(function(): any return (require :: any)((game:GetService("ReplicatedStorage") :: any).LimbData) end)
	if ok and type(limb) == "table" and limb.woundChance then C.Perks.Working.PaperCuts = true end
end

-- groups of players. Two choices of the game's owner: how many, and how much a blow between friends does
C.Groups = {
	Most = 8,
	Share = { two = 0.25, full = 1 }, -- of damage, poise and wounds: this much in a group of two, in even steps up to a group of Most
	Invite = { time = 30, every = 2, again = 20 }, -- seconds an invitation stands, between two invitations, before the same player can be asked again
	Near = 100, -- studs: players this close stand first in the list
}

return C
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionBuild', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: one character's fighting build and one player's jobs as saved data, and every rule that changes them: levels, growth by use, points, locks, hands of cards, abilities, respec, moving old saves over.
-- Dependencies: ProgressionRules (and its config and decks). Pure data in, pure data out: no players, no instances, so it runs in the offline tests. Only the server calls the functions that change something.
-- Public API: new, clean, account, cleanAccount, migrate, who, gain, use, allocate, lock, deal, keep, freeze, burn, mark, pick, dealAbilities, keepAbility, equip, chooseJobPerk, hasJobPerk, daily, refund, refundPrice, passed.

local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local C = R.C

export type Hand = { cards: { string }, picked: boolean? }
export type Build = {
	v: number, xp: number, free: number, held: number,
	stats: { [string]: number }, part: { [string]: number }, use: { [string]: number }, locks: { [string]: boolean },
	perks: { string }, hand: Hand?, hands: number, frozen: string?, marked: string?, markAge: number,
	burned: { string }, picks: number, passed: { [string]: boolean }, fresh: { any },
	abilities: { string }, abilityHand: Hand?, abilityHands: number, slots: { string },
	oldFriend: string?, theft: boolean?, -- what two cards keep: the weapon chosen (Old Friend), already used (The Kindest Theft)
	prey: { [string]: number }, -- animals skinned, by kind (Know Your Prey)
}
export type Account = { v: number, xp: { [string]: number }, perks: { [string]: { [string]: number } }, daily: { [string]: number }, echoes: number, lost: { [string]: boolean } }

local B = { Version = 1, AccountVersion = 1 }

---------------------------------------------------------------------------
-- New, and cleaned from a save (a save is never trusted to be whole)
---------------------------------------------------------------------------
local function num(v: any, default: number?, least: number?): number
	local n = tonumber(v)
	if not n or n ~= n or n == math.huge or n == -math.huge then return default or 0 end
	return math.max(least or 0, n)
end
local function tab(v: any): any return type(v) == "table" and v or {} end

function B.new(): Build
	local b: any = {
		v = B.Version, xp = 0, free = C.Rating.StartPoints, held = 0, stats = {}, part = {}, use = {}, locks = {},
		perks = {}, hands = 0, markAge = 0, burned = {}, picks = 0, passed = {}, fresh = {},
		abilities = {}, abilityHands = 0, slots = {}, prey = {},
	}
	for _, id in ipairs(C.Stats.Order) do b.stats[id] = 0 end
	for i = 1, #C.Abilities.Slots do b.slots[i] = "" end
	return b
end

local function ids(list: any, deck: any, most: number?): { string }
	local out, seen = {}, {}
	for _, id in ipairs(tab(list)) do
		if type(id) == "string" and deck.ById[id] and not seen[id] and #out < (most or 1000) then
			seen[id] = true
			table.insert(out, id)
		end
	end
	return out
end
local function hand(raw: any, deck: any): Hand?
	if type(raw) ~= "table" then return nil end
	local cards = ids(raw.cards, deck, 5)
	if #cards == 0 then return nil end
	return { cards = cards }
end

function B.clean(raw: any): Build
	local b: any = B.new()
	raw = tab(raw)
	b.xp, b.free, b.held = num(raw.xp), math.floor(num(raw.free)), num(raw.held)
	for _, id in ipairs(C.Stats.Order) do
		b.stats[id] = math.min(C.Stats.Devoted, math.floor(num(tab(raw.stats)[id])))
		local part, used = num(tab(raw.part)[id]), num(tab(raw.use)[id])
		b.part[id], b.use[id] = part > 0 and part or nil, used > 0 and used or nil
		b.locks[id] = tab(raw.locks)[id] == true or nil
	end
	b.perks = ids(raw.perks, R.Perks)
	b.burned = ids(raw.burned, R.Perks)
	b.hands, b.picks, b.markAge = num(raw.hands), num(raw.picks), num(raw.markAge)
	b.hand = hand(raw.hand, R.Perks)
	b.frozen = R.Perks.ById[raw.frozen] and raw.frozen or nil
	b.marked = R.Perks.ById[raw.marked] and raw.marked or nil
	for key, on in pairs(tab(raw.passed)) do if on == true and type(key) == "string" then b.passed[key] = true end end
	for _, f in ipairs(tab(raw.fresh)) do
		if type(f) == "table" and type(f[1]) == "string" and tonumber(f[2]) then table.insert(b.fresh, { f[1], tonumber(f[2]) }) end
	end
	for kind, n in pairs(tab(raw.prey)) do if type(kind) == "string" and #kind <= 40 then b.prey[kind] = math.clamp(math.floor(num(n)), 0, C.Perks.PreyMost) end end
	b.oldFriend = type(raw.oldFriend) == "string" and #raw.oldFriend <= 40 and raw.oldFriend or nil
	b.theft = raw.theft == true or nil
	b.abilities = ids(raw.abilities, R.Abilities)
	b.abilityHands, b.abilityHand = num(raw.abilityHands), hand(raw.abilityHand, R.Abilities)
	for i = 1, #C.Abilities.Slots do
		local id = tab(raw.slots)[i]
		b.slots[i] = type(id) == "string" and table.find(b.abilities, id) and id or ""
	end
	return b
end

function B.account(): Account
	local xp = {}
	for _, j in ipairs(R.Jobs.List) do xp[j.id] = 0 end
	return { v = B.AccountVersion, xp = xp, perks = {}, daily = {}, echoes = 0, lost = {} }
end
function B.cleanAccount(raw: any): Account
	local a = B.account()
	raw = tab(raw)
	for _, j in ipairs(R.Jobs.List) do
		a.xp[j.id] = num(tab(raw.xp)[j.id])
		for _, p in ipairs(j.perks) do
			local key = tostring(p[1])
			local pick = tab(tab(raw.perks)[j.id])[key]
			if pick == 1 or pick == 2 then
				a.perks[j.id] = a.perks[j.id] or {}
				a.perks[j.id][key] = pick
			end
			for i = 2, 3 do
				local day = num(tab(raw.daily)[p[i][1]])
				if day > 0 then a.daily[p[i][1]] = day end
			end
		end
	end
	a.echoes = math.min(C.Rating.Echo.Most, math.floor(num(raw.echoes)))
	for key, on in pairs(tab(raw.lost)) do if on == true and type(key) == "string" then a.lost[key] = true end end
	return a
end

---------------------------------------------------------------------------
-- Old saves. Version 1 kept XP per skill in every slot: jobs in craft.xp and skills.xp, fighting in skills.xp.
-- Jobs: the best of all slots becomes the player's own. Fighting: old levels (1 to 99) become points in the stat
-- they stand for, and the rating is the one that many points belong to. Nobody loses a point until the last rating.
---------------------------------------------------------------------------
local OLD = { Strength = "Strength", Dexterity = "Dexterity", Magic = "Attunement", Light = "Light", Medium = "Medium", Heavy = "Heavy" }

-- raw: the whole save as it lies on disk. levelOf(skill, xp): the old curve. Returns the account; builds[slot] for slots without one.
function B.migrate(raw: any, levelOf: (string, number) -> number): (Account, { [number]: Build })
	raw = tab(raw)
	local acc = B.cleanAccount(raw.account)
	local builds = {}
	for slot, c in pairs(tab(raw.slots)) do
		if type(c) == "table" and type(slot) == "number" then
			local fight, craft = tab(tab(c.skills).xp), tab(tab(c.craft).xp)
			if type(raw.account) ~= "table" then
				for _, j in ipairs(R.Jobs.List) do
					acc.xp[j.id] = math.max(acc.xp[j.id], num(fight[j.id]), num(craft[j.id]))
				end
			end
			if type(c.build) ~= "table" then
				local b = B.new()
				local want: { [string]: number } = {}
				for old, id in pairs(OLD) do want[id] = math.min(C.Stats.Cap, levelOf(old, num(fight[old])) - 1) end
				want.Vigor = math.min(C.Stats.Cap, math.floor(num(tab(c.attributes).Vigor)))
				-- more points than the last rating has: everything shrinks alike
				local most, scale = R.pointsAt(C.Rating.Max), 1
				while true do
					for id, v in pairs(want) do b.stats[id] = math.floor(v * scale) end
					if R.spent(b.stats) <= most then break end
					scale -= 0.01
				end
				local spent = R.spent(b.stats)
				local cr = 1
				while R.pointsAt(cr) < spent do cr += 1 end
				b.xp = R.xpForRating(cr)
				b.free = R.pointsAt(cr) - spent
				builds[slot] = b
			end
		end
	end
	return acc, builds
end

---------------------------------------------------------------------------
-- Looking at a build
---------------------------------------------------------------------------
function B.who(b: Build, jobs: { [string]: number }): any
	return { rating = R.ratingForXP(b.xp), stats = b.stats, jobs = jobs, perks = b.perks }
end

-- notes which marks (25, 50, 75 ...) are passed; new ones put their cards in the coming hands.
-- quiet: a new or moved character starts with what it has, without a queue of old marks.
function B.passed(b: Build, jobs: { [string]: number }, quiet: boolean?)
	local function look(name: string, value: number, marks: { number })
		for _, at in ipairs(marks) do
			local key = name .. at
			if value >= at and not b.passed[key] then
				b.passed[key] = true
				if not quiet then table.insert(b.fresh, 1, { name, at }) end
			end
		end
	end
	for _, id in ipairs(C.Stats.Order) do look(id, b.stats[id], C.Stats.Marks) end
	for id in pairs(C.Jobs.Live) do look(id, jobs[id] or 1, C.Perks.JobMarks) end
	while #b.fresh > 12 do table.remove(b.fresh) end
end

---------------------------------------------------------------------------
-- Growing by fighting
---------------------------------------------------------------------------
function B.use(b: Build, stat: string, weight: number)
	if weight > 0 and weight == weight and b.stats[stat] then b.use[stat] = (b.use[stat] or 0) + weight end
end

local function room(b: Build, id: string): boolean
	-- fighting never devotes you by itself: past 100 is a point you place
	return b.stats[id] < (R.devoted(b.stats) == id and C.Stats.Devoted or C.Stats.Cap)
end

-- gives points to what was fought with, each stat its share; fractions wait in b.part for the next level
local function grow(b: Build, points: number)
	local total, uses = 0, b.use
	for id, w in pairs(uses) do if not b.locks[id] and room(b, id) then total += w end end
	b.use = {}
	points += b.held
	b.held = 0
	if total <= 0 then
		b.held = math.min(C.Rating.HeldMost, points)
		return
	end
	local open: { string } = {}
	for id in pairs(uses) do if not b.locks[id] and room(b, id) then table.insert(open, id) end end
	for _, id in ipairs(open) do
		local part = (b.part[id] or 0) + points * uses[id] / total
		while room(b, id) and part + 1e-6 >= R.stepCost(b.stats[id] + 1) do
			b.stats[id] += 1
			part -= R.stepCost(b.stats[id])
		end
		if not room(b, id) then -- full: what is left over waits
			b.held = math.min(C.Rating.HeldMost, b.held + math.max(0, part))
			part = 0
		end
		b.part[id] = part > 1e-6 and part or nil
	end
end

-- XP from an enemy of the world. Returns how many ratings were gained.
function B.gain(b: Build, amount: number, account: Account?): number
	if not (amount > 0 and amount == amount and amount < math.huge) then return 0 end
	local before = R.ratingForXP(b.xp)
	local echo = account and account.echoes or 0
	b.xp = math.min(b.xp + amount * (1 + C.Rating.Echo.Bonus * math.min(echo, C.Rating.Echo.Most)), R.xpForRating(C.Rating.Max))
	local after = R.ratingForXP(b.xp)
	if after > before then
		b.free += C.Rating.FreePoints * (after - before)
		grow(b, C.Rating.UsePoints * (after - before))
	end
	return after - before
end

---------------------------------------------------------------------------
-- Points you place, locks, respec
---------------------------------------------------------------------------
-- wanted: { [stat] = points of value }. All of it or nothing.
function B.allocate(b: Build, wanted: any): (boolean, string?)
	if type(wanted) ~= "table" then return false, nil end
	local stats, cost, any = table.clone(b.stats), 0, false
	for id, n in pairs(wanted) do
		if type(id) ~= "string" or not stats[id] or type(n) ~= "number" or n ~= math.floor(n) or n < 0 or n > C.Stats.Devoted then return false, nil end
		if n > 0 then
			any = true
			cost += R.spentOn(stats[id] + n) - R.spentOn(stats[id])
			stats[id] += n
		end
	end
	if not any then return false, nil end
	if cost > b.free then return false, "You have " .. b.free .. " to place." end
	local over = 0
	for _, id in ipairs(C.Stats.Order) do
		if stats[id] > C.Stats.Devoted then return false, "That is as far as it goes." end
		if stats[id] > C.Stats.Cap then over += 1 end
	end
	if over > 1 then return false, "Only one stat can go past " .. C.Stats.Cap .. "." end
	b.stats = stats
	b.free -= cost
	return true, nil
end

function B.lock(b: Build, stat: any, on: any): boolean
	if type(stat) ~= "string" or not b.stats[stat] then return false end
	b.locks[stat] = on == true or nil
	return true
end

function B.refundPrice(cr: number): number
	return C.Respec.GoldBase + C.Respec.GoldPerRating * cr
end
-- takes up to ten points out of a stat and gives them back to place. Returns how many came back.
function B.refund(b: Build, stat: any): number
	if type(stat) ~= "string" or not b.stats[stat] then return 0 end
	local back = 0
	while b.stats[stat] > 0 and back + R.stepCost(b.stats[stat]) <= C.Respec.Points do
		back += R.stepCost(b.stats[stat])
		b.stats[stat] -= 1
	end
	b.free += back
	if back > 0 then b.oldFriend = nil end -- it may be chosen again
	return back
end

---------------------------------------------------------------------------
-- Hands of cards. rng() gives 0 to 1. A hand is saved as dealt, so leaving and coming back never deals another.
---------------------------------------------------------------------------
type Rng = () -> number

local function takeWeighted(pool: { any }, weight: (any) -> number, rng: Rng): any
	local total = 0
	for _, c in ipairs(pool) do total += weight(c) end
	if total <= 0 then return nil end
	local at = rng() * total
	for i, c in ipairs(pool) do
		at -= weight(c)
		if at <= 0 or i == #pool then return table.remove(pool, i) end
	end
	return nil
end
local function takeId(pool: { any }, id: string): any
	for i, c in ipairs(pool) do if c.id == id then return table.remove(pool, i) end end
	return nil
end

-- every card this character could be dealt now
function B.pool(b: Build, jobs: { [string]: number }): { any }
	local who = B.who(b, jobs)
	local legends = 0
	for _, id in ipairs(b.perks) do if R.Perks.ById[id].rarity == "Legendary" then legends += 1 end end
	local out = {}
	for _, c in ipairs(R.Perks.List) do
		if R.inDeck(c) and not table.find(b.perks, c.id) and not table.find(b.burned, c.id)
			and not (c.rarity == "Legendary" and legends >= C.Perks.Legendaries) and not R.asleep(c, who) then
			table.insert(out, c)
		end
	end
	return out
end

function B.owed(b: Build): number
	return math.max(0, R.handsDue(R.ratingForXP(b.xp)) - b.hands)
end
function B.abilityOwed(b: Build): number
	return math.max(0, R.abilityHandsDue(R.ratingForXP(b.xp)) - b.abilityHands)
end

-- deals the next perk hand when one is owed and none is waiting. True when there is a hand.
function B.deal(b: Build, jobs: { [string]: number }, rng: Rng): boolean
	if b.hand then return true end
	if B.owed(b) == 0 then return false end
	local size, pool, cards = R.handSize(b.stats), B.pool(b, jobs), {}
	local function add(c: any) if c then table.insert(cards, c.id) end end
	if b.frozen then
		add(takeId(pool, b.frozen))
		b.frozen = nil
	end
	if b.marked then
		if table.find(b.perks, b.marked) or table.find(b.burned, b.marked) then
			b.marked = nil
		elseif table.find(cards, b.marked) then
			b.markAge = 0
		else
			local card = R.Perks.ById[b.marked]
			if table.find(pool, card) then
				b.markAge += 1
				if #cards < size and rng() * (C.Perks.MarkWithin - b.markAge + 1) <= 1 then
					add(takeId(pool, b.marked))
					b.markAge = 0
				end
			end
		end
	end
	-- what a stat or a job just opened: each mark brings one of its cards
	local later = {}
	for _, f in ipairs(b.fresh) do
		local new = {}
		for _, c in ipairs(pool) do
			for _, a in ipairs(c.asks) do
				if a[1] == f[1] and a[2] == f[2] then table.insert(new, c) break end
			end
		end
		if #new > 0 then
			if #cards < size then
				add(takeId(pool, new[math.min(#new, 1 + math.floor(rng() * #new))].id))
			else
				table.insert(later, f)
			end
		end
	end
	b.fresh = later
	while #cards < size and #pool > 0 do
		add(takeWeighted(pool, function(c) return C.Perks.Weight[c.rarity] or 1 end, rng))
	end
	if #cards == 0 then return false end -- nothing qualifies yet: the hand waits
	b.hand = { cards = cards }
	return true
end

local function inHand(h: Hand?, id: any): number?
	return h and type(id) == "string" and table.find(h.cards, id) or nil
end

local function take(b: Build, id: string)
	table.insert(b.perks, id)
	if b.marked == id then b.marked, b.markAge = nil, 0 end
	if b.frozen == id then b.frozen = nil end
	b.hand = nil
	b.hands += 1
end

function B.keep(b: Build, id: any): boolean
	if not inHand(b.hand, id) then return false end
	take(b, id)
	return true
end

function B.freeze(b: Build, id: any): (boolean, string?)
	if R.ratingForXP(b.xp) < C.Perks.FreezeFrom then return false, "Freezing opens at Combat Rating " .. C.Perks.FreezeFrom .. "." end
	if not inHand(b.hand, id) then return false, nil end
	b.frozen = b.frozen ~= id and id or nil
	return true, nil
end

function B.burnsLeft(b: Build): number
	return math.max(0, R.burns(R.ratingForXP(b.xp), b.stats) - #b.burned)
end
function B.burn(b: Build, id: any): (boolean, string?)
	local cr = R.ratingForXP(b.xp)
	if cr < C.Perks.BurnFrom then return false, "Burning opens at Combat Rating " .. C.Perks.BurnFrom .. "." end
	if B.burnsLeft(b) == 0 then return false, "You have no burns left." end
	local at = inHand(b.hand, id)
	if not at or not b.hand then return false, nil end
	if #b.hand.cards <= 1 then return false, "Keep this one. It is the last of the hand." end
	table.remove(b.hand.cards, at)
	table.insert(b.burned, id)
	if b.frozen == id then b.frozen = nil end
	if b.marked == id then b.marked = nil end
	return true, nil
end

function B.mark(b: Build, id: any): boolean
	if id == nil or id == b.marked then
		b.marked, b.markAge = nil, 0
		return true
	end
	local card = type(id) == "string" and R.Perks.ById[id]
	if not card or not R.inDeck(card) or table.find(b.perks, id) or table.find(b.burned, id) then return false end
	b.marked, b.markAge = id, 0
	return true
end

function B.picksLeft(b: Build): number
	return math.max(0, R.picks(R.ratingForXP(b.xp)) - b.picks)
end
-- answers a waiting hand with any card you qualify for
function B.pick(b: Build, id: any, jobs: { [string]: number }): (boolean, string?)
	if B.picksLeft(b) == 0 then return false, nil end
	if not b.hand then return false, "It takes the place of a hand. Wait for the next one." end
	for _, c in ipairs(B.pool(b, jobs)) do
		if c.id == id then
			b.picks += 1
			take(b, id)
			return true, nil
		end
	end
	return false, "You don't meet what it asks for yet."
end

---------------------------------------------------------------------------
-- Abilities
---------------------------------------------------------------------------
local function schools(b: Build): ({ [string]: boolean }, number, boolean)
	local own, n, godless = {}, 0, false
	for _, id in ipairs(b.abilities) do
		local a = R.Abilities.ById[id]
		if a.group == "Godless" then godless = true end
		if C.Abilities.Schools[a.group] and not C.Abilities.Open[id] and not own[a.group] then
			own[a.group] = true
			n += 1
		end
	end
	return own, n, godless
end

function B.abilityPool(b: Build, jobs: { [string]: number }): { any }
	local who = B.who(b, jobs)
	local own, n, godless = schools(b)
	local first = b.abilityHands == 0
	local anyMagic = false
	for _, id in ipairs(b.abilities) do if R.Abilities.ById[id].magic then anyMagic = true end end
	local out = {}
	for _, a in ipairs(R.Abilities.List) do
		local ok = not table.find(b.abilities, a.id)
		if ok then
			ok = R.meets(who, a.asks)
			if not ok and first then
				ok = true
				for _, q in ipairs(a.asks) do if q[2] > C.Abilities.FirstAsks then ok = false end end
			end
		end
		if ok and a.magic and godless then ok = false end
		if ok and a.group == "Godless" and anyMagic then ok = false end
		if ok and C.Abilities.Schools[a.group] and not C.Abilities.Open[a.id] and not own[a.group] then
			ok = n == 0 or (n == 1 and (b.stats.Attunement or 0) >= C.Abilities.SecondSchool)
		end
		if ok then table.insert(out, a) end
	end
	return out
end

function B.dealAbilities(b: Build, jobs: { [string]: number }, rng: Rng): boolean
	if b.abilityHand then return true end
	if B.abilityOwed(b) == 0 then return false end
	local pool, cards = B.abilityPool(b, jobs), {}
	-- one is always of your highest stat
	local best, most = nil, 0
	for _, id in ipairs(C.Stats.Order) do if b.stats[id] > most then best, most = id, b.stats[id] end end
	if best then
		local own = {}
		for _, a in ipairs(pool) do
			for _, q in ipairs(a.asks) do if q[1] == best and q[2] > 0 then table.insert(own, a) break end end
		end
		if #own > 0 then
			local a = own[math.min(#own, 1 + math.floor(rng() * #own))]
			table.insert(cards, takeId(pool, a.id).id)
		end
	end
	while #cards < C.Abilities.Hand and #pool > 0 do
		table.insert(cards, takeWeighted(pool, function() return 1 end, rng).id)
	end
	if #cards == 0 then return false end
	b.abilityHand = { cards = cards }
	return true
end

function B.keepAbility(b: Build, id: any): boolean
	if not inHand(b.abilityHand, id) then return false end
	table.insert(b.abilities, id)
	b.abilityHand = nil
	b.abilityHands += 1
	local kind = R.Abilities.ById[id].kind
	for i, now in ipairs(b.slots) do
		if now == "" and R.fits(i, kind) then
			B.equip(b, i, id)
			break
		end
	end
	return true
end

-- puts an ability in a slot; what was there goes to the place it came from when it fits. id "" empties the slot.
function B.equip(b: Build, slot: any, id: any): (boolean, string?)
	if type(slot) ~= "number" or not b.slots[slot] or type(id) ~= "string" then return false, nil end
	if id == "" then
		b.slots[slot] = ""
		return true, nil
	end
	local a = R.Abilities.ById[id]
	if not a or not table.find(b.abilities, id) or not R.fits(slot, a.kind) then return false, nil end
	local from, other = table.find(b.slots, id), b.slots[slot]
	if a.kind == "U" then
		for i, x in ipairs(b.slots) do
			if i ~= slot and x ~= id and x ~= "" and R.Abilities.ById[x].kind == "U" then return false, "You can carry one special at a time." end
		end
	end
	if from then
		b.slots[from] = other ~= "" and R.fits(from, R.Abilities.ById[other].kind) and other or ""
	end
	b.slots[slot] = id
	return true, nil
end

---------------------------------------------------------------------------
-- Jobs
---------------------------------------------------------------------------
-- a job's level picks one of two perks, for good and for every character
function B.chooseJobPerk(acc: Account, jobs: { [string]: number }, job: any, level: any, pick: any): boolean
	local def = type(job) == "string" and R.Jobs.ById[job]
	if not def or not C.Jobs.Live[job] or (pick ~= 1 and pick ~= 2) then return false end
	for _, p in ipairs(def.perks) do
		if p[1] == level then
			local key = tostring(level)
			local own = acc.perks[job] or {}
			if (jobs[job] or 1) < level or own[key] then return false end
			own[key] = pick
			acc.perks[job] = own
			return true
		end
	end
	return false
end

-- where each job perk stands: { job, level as text, 1 or 2 }
local perkAt: { [string]: { any } } = {}
for _, j in ipairs(R.Jobs.List) do
	for _, p in ipairs(j.perks) do
		for i = 1, 2 do perkAt[p[1 + i][1]] = { j.id, tostring(p[1]), i } end
	end
end
function B.hasJobPerk(acc: Account, name: string): boolean
	local at = perkAt[name]
	local own = at and acc.perks[at[1]]
	return own ~= nil and own[at[2]] == at[3]
end
-- perks that work once a day: still unused today? spend: use it now
function B.daily(acc: Account, name: string, seconds: number, spend: boolean?): boolean
	if not B.hasJobPerk(acc, name) then return false end
	local today = math.floor(seconds / C.Jobs.Day)
	if acc.daily[name] == today then return false end
	if spend then acc.daily[name] = today end
	return true
end

-- a character lost for good leaves an Echo when it had come far enough. id: that character, so it counts once.
function B.lose(acc: Account, b: Build, id: string): boolean
	if acc.echoes >= C.Rating.Echo.Most or acc.lost[id] or R.ratingForXP(b.xp) < C.Rating.Echo.From then return false end
	acc.lost[id] = true
	acc.echoes = math.min(C.Rating.Echo.Most, acc.echoes + 1)
	return true
end

return B
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.AbilityFX', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: draws abilities on this client: the seal that fills while a spell is charged, the sign that says how to answer it, where it lands, and what lies on the ground or on a fighter. Cosmetic only.
-- Dependencies: AbilityDeck (school, answer), ProgressionConfig (times), ElysiumTheme through ElysiumUI (colours), ObjectPool, QualityService. Pictures: none, everything is drawn from thin frames.
-- Public API: charge(d), sign(d), land(d), drop(d), zone(d), quake(d), crawl(d), spark(d), blink(d), parried(d), tether(d), smoke(d), decoy(d), unzone(d), line(char, reach, seconds), watch(char) -> stop, stats(), stop().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Folder = ReplicatedStorage:WaitForChild("Progression")
local Deck = require(Folder:WaitForChild("AbilityDeck")) :: any
local C = require(Folder:WaitForChild("ProgressionConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

type Data = { [string]: any }
type Effect = { key: any, kind: string, step: (number) -> boolean, done: () -> (), data: Data? }
type Glyph = { part: any, gui: any, fill: any, still: any, moving: any, kind: string, on: any? }

local CAST = C.Abilities.Cast
local CFG = {
	Range = 130, -- studs from the camera; further away nothing is drawn
	Most = 40, -- effects at once; the oldest goes first
	Segments = { [0] = 12, 18, 26, 32 }, -- how many strokes make a ring, by quality level
	Wedges = { [0] = 0, 6, 8, 8 },
	Sparks = { [0] = 0, 8, 16, 26 },
	SealSize = 3.4, BlowSize = 2.1, TargetSize = 4.2, MarkSize = 1.1, -- studs
	SealAhead = 1.8, SealUp = 0.9,
	Middle = 1.5, Spikes = 10, -- the school's symbol against its drawing below; spikes round a sign that can only be dodged
	Faint = 0.55, Fill = 0.86, -- how see-through the small wedges and the ground of a spot are
	Closing = 1.9, -- how much wider the closing ring starts
	Stroke = 0.026, Fine = 0.016, -- as a share of the sign
	BoltSpeed = 85, BoltShare = 0.75, BoltSize = 0.55, -- studs a second; at most this share of the sign's time is flight
	Fade = 0.22, Pulse = 0.35, Lift = 0.3, Grass = 1, Step = 2, Hump = 1.5, Look = 0.15, -- a ground sign: studs over a floor, over open land with grass on it, a step that still counts as ground, the most a hump lifts it, seconds between two looks
	FadedSeal = 0.8, FadedBody = 0.6, Tether = 0.14, -- what Look Twice sees through; studs
	Canvas = 512,
}
local Col, Strike = UI.Color, UI.Strike
local WHITE: Color3 = Strike.Cut
local SCHOOL: { [string]: Color3 } = {
	Fire = Strike.Fire, Storm = Strike.StormGlow, Sea = Strike.Sea, Holy = Col.CastGold, Blood = Strike.BloodEdge:Lerp(Col.Ink, 0.25), Nature = Col.Verdigris,
	Death = Col.Alarm:Lerp(Col.Wax, 0.5):Lerp(Col.Bg, 0.12), -- rust, much duller than fire
	Force = Col.InkSoft, Ash = Col.Tide:Lerp(Col.Ink, 0.5), -- a cold pale grey-blue
}
-- the middle of a seal, in wedge strokes: { x, y, x2, y2 } from -1 to 1
local MIDDLE: { [string]: { { number } } } = {
	Fire = { { 0, 0.3, 0, -0.35 }, { -0.2, 0.3, -0.1, -0.1 }, { 0.2, 0.3, 0.1, -0.1 } },
	Storm = { { 0.12, -0.35, -0.12, 0 }, { -0.12, 0, 0.12, 0 }, { 0.12, 0, -0.12, 0.35 } },
	Sea = { { -0.32, 0.1, -0.1, -0.1 }, { -0.1, -0.1, 0.1, 0.1 }, { 0.1, 0.1, 0.32, -0.1 } },
	Holy = { { 0, -0.34, 0.24, 0 }, { 0.24, 0, 0, 0.34 }, { 0, 0.34, -0.24, 0 }, { -0.24, 0, 0, -0.34 } },
	Blood = { { -0.24, -0.25, 0, 0.1 }, { 0.24, -0.25, 0, 0.1 }, { 0, 0.1, 0, 0.35 } },
	Nature = { { 0, 0.35, 0, -0.3 }, { 0, 0, -0.25, -0.22 }, { 0, 0, 0.25, -0.22 } },
	Death = { { -0.22, 0.32, -0.22, -0.28 }, { 0.22, 0.32, 0.22, -0.28 }, { -0.3, -0.28, 0.3, -0.28 } },
	Force = { { -0.3, 0, 0.3, 0 }, { 0.1, -0.18, 0.3, 0 }, { 0.1, 0.18, 0.3, 0 } },
	Ash = { { -0.34, 0.26, 0, -0.26 }, { 0, -0.26, 0.34, 0.26 }, { -0.16, 0.26, 0.16, 0.26 } },
}
-- what lies on a fighter and can be seen by everyone: attribute -> colour and strokes over the head
local MARKS: { [string]: { color: Color3, lines: { { number } }, count: boolean? } } = {
	Named = { color = Col.Alarm, lines = { { -0.8, -0.8, 0, 0 }, { 0.8, -0.8, 0, 0 }, { 0, 0, 0, 0.9 } } },
	WeakPoint = { color = Col.Alarm, lines = { { -0.7, 0, -0.2, 0 }, { 0.7, 0, 0.2, 0 }, { 0, -0.7, 0, -0.2 }, { 0, 0.7, 0, 0.2 } } },
	Signs = { color = Col.InkSoft, lines = { { -0.8, -0.4, -0.8, 0.4 }, { -0.4, -0.4, -0.4, 0.4 }, { 0, -0.4, 0, 0.4 }, { 0.4, -0.4, 0.4, 0.4 }, { 0.8, -0.4, 0.8, 0.4 } }, count = true }, -- Ring of Signs: one stroke for each
	BloodMark = { color = Strike.BloodEdge, lines = MIDDLE.Blood },
	Bud = { color = Col.Verdigris, lines = MIDDLE.Nature },
	Stubborn = { color = Col.Wine, lines = { { -0.7, 0, 0.7, 0 }, { 0, -0.7, 0, 0.7 } } },
	Mirror = { color = Col.InkSoft, lines = { { 0.7, -0.4, -0.5, -0.4 }, { -0.7, 0.4, 0.5, 0.4 } } },
	Borrowed = { color = SCHOOL.Death, lines = { { -0.5, -0.8, 0.5, 0.8 }, { 0.5, -0.8, -0.5, 0.8 }, { -0.5, -0.8, 0.5, -0.8 }, { -0.5, 0.8, 0.5, 0.8 } } },
}

local FX = {}
local effects: { Effect } = {}
local loop: RBXScriptConnection? = nil
local holder = Instance.new("Folder")
holder.Name = "AbilityFX"
holder.Parent = workspace

local function quality(): number return QualityService.GetLevel() end
local function rootOf(char: any): any return typeof(char) == "Instance" and char.Parent and char:FindFirstChild("HumanoidRootPart") or nil end
local function near(at: Vector3): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - at).Magnitude <= CFG.Range
end
-- a card that acts like an ability (CardDeeds) has no entry in the deck: it is drawn plainly, without a seal
local PLAIN = { group = "Card", magic = false, answer = "P" }
local function defOf(id: string): any return Deck.ById[id] or PLAIN end
local function colorOf(id: string): Color3
	local def = Deck.ById[id]
	return def and SCHOOL[def.group] or WHITE
end
local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return f.Magnitude > 0.01 and f.Unit or Vector3.new(0, 0, -1)
end

---------------------------------------------------------------------------
-- The frame loop: runs only while something is drawn
---------------------------------------------------------------------------
local function finish(i: number)
	local e = table.remove(effects, i)
	if e then e.done() end
end
local function frame()
	local t = os.clock()
	for i = #effects, 1, -1 do
		local e = effects[i]
		if e and not e.step(t) then finish(i) end
	end
	if #effects == 0 and loop then
		loop:Disconnect()
		loop = nil
	end
end
local function add(kind: string, key: any, step: (number) -> boolean, done: () -> (), data: Data?): Effect
	local e: Effect = { kind = kind, key = key, step = step, done = done, data = data }
	table.insert(effects, e)
	if #effects > CFG.Most then finish(1) end
	if not loop then loop = RunService.RenderStepped:Connect(frame) end
	return e
end
local function clear(kind: string, key: any)
	for i = #effects, 1, -1 do
		local e = effects[i]
		if e and e.kind == kind and e.key == key then finish(i) end
	end
end

---------------------------------------------------------------------------
-- Glyphs: signs drawn from thin frames, facing the camera or flat on the ground
---------------------------------------------------------------------------
local function canvas(parent: any): any
	return UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = parent })
end
local function newGlyph(flatOne: boolean): Glyph
	local part = Instance.new("Part")
	part.Name = flatOne and "GroundSign" or "Sign"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency, part.Size = 1, Vector3.new(0.1, 0.1, 0.1)
	local gui: any = Instance.new(flatOne and "SurfaceGui" or "BillboardGui")
	gui.LightInfluence, gui.Brightness, gui.MaxDistance = 0, 1.6, CFG.Range
	gui.ClipsDescendants = false
	if flatOne then
		gui.Face, gui.SizingMode, gui.CanvasSize = Enum.NormalId.Top, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(CFG.Canvas, CFG.Canvas)
	end
	gui.Adornee, gui.Parent = part, part
	local fill = canvas(gui)
	fill.Name = "Round"
	fill.Size, fill.BackgroundTransparency, fill.Visible = UDim2.fromScale(0.96, 0.96), CFG.Fill, false
	UI.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = fill })
	return { part = part, gui = gui, fill = fill, still = canvas(gui), moving = canvas(gui), kind = flatOne and "flat" or "board" }
end
local spare: { [string]: { Glyph } } = { flat = {}, board = {} }
local strokes = ObjectPool.new(function(): Instance
	return UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0 })
end, 600)

local function takeGlyph(kind: string, size: number): Glyph
	local g = table.remove(spare[kind]) or newGlyph(kind == "flat")
	if kind == "board" then g.gui.Size = UDim2.fromScale(size, size) else g.part.Size = Vector3.new(size, 0.05, size) end
	g.moving.Size, g.fill.Visible = UDim2.fromScale(1, 1), false
	g.part.Parent = holder
	return g
end
local function wipe(parent: any) for _, s in ipairs(parent:GetChildren()) do strokes:give(s) end end
local function giveGlyph(g: Glyph)
	wipe(g.still)
	wipe(g.moving)
	g.part.Parent, g.on = nil, nil
	if #spare[g.kind] < 16 then table.insert(spare[g.kind], g) else g.part:Destroy() end
end
-- one stroke between two points; the sign's own square goes from -1 to 1
local function stroke(parent: any, x: number, y: number, x2: number, y2: number, thick: number, color: Color3): any
	local s = strokes:take() :: any
	local dx, dy = x2 - x, y2 - y
	s.Position = UDim2.fromScale(0.5 + (x + x2) / 4, 0.5 + (y + y2) / 4)
	s.Size = UDim2.fromScale(math.sqrt(dx * dx + dy * dy) / 2 + thick * 0.35, thick)
	s.Rotation = math.deg(math.atan2(dy, dx))
	s.BackgroundColor3, s.BackgroundTransparency = color, 0
	s.Parent = parent
	return s
end
-- a wedge pressed into clay: a broad head and a thin tail; on the lowest levels one plain stroke
local function wedge(parent: any, x: number, y: number, x2: number, y2: number, color: Color3, share: number?, clear: number?)
	local thick, see = CFG.Stroke * (share or 1), clear or 0
	if quality() < 2 then
		stroke(parent, x, y, x2, y2, thick * 1.4, color).BackgroundTransparency = see
		return
	end
	local hx, hy = x + (x2 - x) * 0.3, y + (y2 - y) * 0.3
	stroke(parent, x, y, hx, hy, thick * 2.6, color).BackgroundTransparency = see
	stroke(parent, hx, hy, x + (x2 - x) * 0.6, y + (y2 - y) * 0.6, thick * 1.5, color).BackgroundTransparency = see
	stroke(parent, x + (x2 - x) * 0.6, y + (y2 - y) * 0.6, x2, y2, thick * 0.7, color).BackgroundTransparency = see
end
local function arc(parent: any, radius: number, from: number, to: number, count: number, thick: number, color: Color3, skip: number?)
	for i = 1, count do
		if not skip or i % skip ~= 0 then
			local a, b = from + (to - from) * (i - 1) / count, from + (to - from) * i / count
			stroke(parent, math.sin(a) * radius, -math.cos(a) * radius, math.sin(b) * radius, -math.cos(b) * radius, thick, color)
		end
	end
end
local function ring(parent: any, radius: number, thick: number, color: Color3, skip: number?)
	local n = CFG.Segments[quality()]
	arc(parent, radius, 0, math.pi * 2, skip and 24 or n, thick, color, skip)
end
local function fade(parent: any, to: number) for _, s in ipairs(parent:GetChildren()) do (s :: any).BackgroundTransparency = to end end

-- How to answer it is told by the outline alone, on a fighter and on the ground, always in the school's own colour:
--   P (and N) a whole ring: parry or block. R a ring with one arrowhead outside, turned back at the caster: a parry sends it back.
--   G four thick pieces with wide gaps: it goes through a guard. D no ring, spikes outward: only a dodge helps.
-- A shape on the ground ends exactly where the blow ends, so there the spikes and the arrowhead lie inside.
local function spikes(parent: any, count: number, from: number, to: number, a: number, b: number, thick: number, color: Color3)
	for i = 1, count do
		local at = a + (b - a) * (i - 0.5) / count
		local x, y, mid = math.sin(at), -math.cos(at), from + (to - from) * 0.55
		stroke(parent, x * from, y * from, x * mid, y * mid, thick * 2.6, color)
		stroke(parent, x * mid, y * mid, x * to, y * to, thick * 1.2, color)
	end
end
local function pieces(parent: any, r: number, a: number, b: number, count: number, thick: number, color: Color3)
	local part = (b - a) / count
	for i = 1, count do
		local mid = a + part * (i - 0.5)
		arc(parent, r, mid - part * 0.28, mid + part * 0.28, 4, thick * 2.4, color)
	end
end
local function arrow(parent: any, x: number, y: number, size: number, thick: number, color: Color3) -- its tip points down, to the caster
	stroke(parent, x - size, y - size * 0.75, x, y, thick * 3.4, color)
	stroke(parent, x + size, y - size * 0.75, x, y, thick * 3.4, color)
end
-- bare: the closing copy of an outline, without the arrowhead
local function outline(parent: any, answer: string, thick: number, color: Color3, onGround: boolean?, bare: boolean?)
	local r = onGround and 0.97 or 0.86
	if answer == "G" then
		pieces(parent, r, 0, math.pi * 2, 4, thick, color)
	elseif answer == "D" then
		spikes(parent, CFG.Spikes, onGround and 0.5 or 0.74, onGround and 0.97 or 1.18, 0, math.pi * 2, onGround and thick * 0.6 or thick, color)
	else
		ring(parent, r, thick, color)
		if answer == "R" and not bare then arrow(parent, 0, onGround and 0.86 or 1.62, onGround and 0.2 or 0.55, thick, color) end
	end
end

local function seal(parent: any, id: string, color: Color3)
	local def = defOf(id)
	for _, l in ipairs(MIDDLE[def.group] or {}) do wedge(parent, l[1] * CFG.Middle, l[2] * CFG.Middle, l[3] * CFG.Middle, l[4] * CFG.Middle, color, 1.3) end
	local n = CFG.Wedges[quality()]
	for i = 1, n do -- wedges round the middle, one long, one short
		local a = (i - 0.5) / n * math.pi * 2
		local from, to = 0.6, i % 2 == 0 and 0.76 or 0.71
		wedge(parent, math.sin(a) * to, -math.cos(a) * to, math.sin(a) * from, -math.cos(a) * from, color, 0.6, CFG.Faint)
	end
end
-- in front of the caster's chest, at the side of the casting hand
local function sealAt(root: any): Vector3
	local cf = root.CFrame
	return cf.Position + cf.LookVector * CFG.SealAhead + cf.RightVector * 0.7 + Vector3.new(0, CFG.SealUp, 0)
end

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
rays.RespectCanCollide = true
local UP = Vector3.new(0, 1, 0)
local function floorAt(at: Vector3, char: any, more: number): (Vector3?, boolean)
	rays.FilterDescendantsInstances = { holder, char or holder }
	local hit = workspace:Raycast(at + UP * (3 + more), UP * -(16 + 2 * more), rays)
	if not hit then return nil, false end
	return hit.Position, hit.Instance:FindFirstAncestor("Ground") ~= nil -- the land of the map; roads and floors are other parts
end
-- How the ground lies under a sign: its middle, its upward direction, and how high a sign must float so that no hump of it sticks through.
local function under(at: Vector3, dir: Vector3, long: number, wide: number, char: any): (Vector3, Vector3)
	local hit, grass = floorAt(at, char, 0)
	local middle = hit or at - Vector3.new(0, 2.8, 0)
	local side = dir:Cross(UP)
	-- a ledge or a roof beside it is not this ground: there the middle's own height counts
	local steep = CFG.Step + 0.5 * math.max(long, wide)
	local function height(x: number, y: number): number
		local p = floorAt(middle + dir * y * long + side * x * wide, char, steep)
		return p and math.abs(p.Y - middle.Y) <= steep and p.Y - middle.Y or 0
	end
	local ahead, behind, right, left = height(0, 0.9), height(0, -0.9), height(0.9, 0), height(-0.9, 0)
	local up = (side * wide * 1.8 + UP * (right - left)):Cross(dir * long * 1.8 + UP * (ahead - behind)).Unit
	if up.Y < 0 then up = -up end
	-- the plane through the middle of the four; what stands above it lifts the sign
	local along, across = (ahead + behind) / 2, (right + left) / 2
	local base = (along + across) / 2
	local lift = math.max(-base, along - base, across - base, 0)
	for _, c in ipairs({ { 0.5, 0.5 }, { -0.5, 0.5 }, { 0.5, -0.5 }, { -0.5, -0.5 } }) do
		lift = math.max(lift, height(c[1], c[2]) - base - (right - left) / 1.8 * c[1] - (ahead - behind) / 1.8 * c[2])
	end
	return middle + UP * (base + math.min(lift, CFG.Hump) + (grass and CFG.Grass or CFG.Lift)), up
end
-- Flat on the ground, the top of its canvas pointing where dir points. The top of a SurfaceGui on a part's upper face lies towards the
-- part's -X, so the part's X runs along dir and its Z across. A sign that moves with its caster looks at the ground again now and then.
local function lay(g: Glyph, at: Vector3, dir: Vector3, char: any)
	local t = os.clock()
	local on = g.on
	if not on or t - on.t >= CFG.Look or (on.dir - dir).Magnitude > 0.05 then
		local spot, up = under(at, dir, g.part.Size.X / 2, g.part.Size.Z / 2, char)
		on = { t = t, dir = dir, up = up, high = spot.Y, x = at.X, z = at.Z }
		g.on = on
	end
	local o = on :: any
	local up = o.up :: Vector3
	local spot = Vector3.new(at.X, o.high - (up.X * (at.X - o.x) + up.Z * (at.Z - o.z)) / up.Y, at.Z)
	g.part.CFrame = CFrame.lookAt(spot, spot + dir:Cross(up), up)
end

---------------------------------------------------------------------------
-- Small things that fly off
---------------------------------------------------------------------------
local bursts = ObjectPool.new(function(): Instance
	local p = Instance.new("Part")
	p.Name = "Burst"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency, p.Size = 1, Vector3.new(0.2, 0.2, 0.2)
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Enabled, e.Rate = "Sparks", false, 0
	e.LightEmission, e.LightInfluence = 0.7, 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime, e.Speed = NumberRange.new(0.25, 0.5), NumberRange.new(5, 12)
	e.SpreadAngle, e.Drag, e.Acceleration = Vector2.new(180, 180), 4, Vector3.new(0, -8, 0)
	e.Parent = p
	return p
end, 12)
local function burst(at: Vector3, color: Color3, share: number?)
	local n = math.floor(CFG.Sparks[quality()] * (share or 1))
	if n <= 0 or not near(at) then return end
	local p = bursts:take() :: any
	p.CFrame, p.Parent = CFrame.new(at), holder
	p.Sparks.Color = ColorSequence.new(color)
	p.Sparks:Emit(n)
	local ends = os.clock() + 0.6
	add("burst", nil, function(t) return t < ends end, function() bursts:give(p) end)
end
-- a ring that runs outward over the ground: the one thing every hit shows, also on the lowest level
local function pulse(at: Vector3, radius: number, color: Color3, char: any?, seconds: number?)
	if not near(at) then return end
	local g = takeGlyph("flat", radius * 2)
	ring(g.moving, 0.96, math.min(0.06, 0.5 / radius), color)
	lay(g, at, Vector3.new(0, 0, -1), char)
	local t0, time = os.clock(), seconds or CFG.Pulse
	add("pulse", nil, function(t)
		local u = (t - t0) / time
		if u >= 1 then return false end
		local e = 1 - (1 - u) * (1 - u)
		g.moving.Size = UDim2.fromScale(0.25 + 0.75 * e, 0.25 + 0.75 * e)
		fade(g.moving, u * u)
		return true
	end, function() giveGlyph(g) end)
end

local bolts = ObjectPool.new(function(): Instance
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Material = "Bolt", Enum.PartType.Ball, Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size = Vector3.one * CFG.BoltSize
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, CFG.BoltSize / 2, 0), Vector3.new(0, -CFG.BoltSize / 2, 0)
	a.Parent, b.Parent = p, p
	local trail = Instance.new("Trail")
	trail.Name, trail.Attachment0, trail.Attachment1 = "Trail", a, b
	trail.Lifetime, trail.LightEmission, trail.LightInfluence, trail.FaceCamera = 0.18, 0.7, 0, true
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = p
	return p
end, 12)
-- leaves the hand so that it arrives when the sign ends: what you see is what you parry
local function fly(from: any, target: any, id: string, ends: number, seconds: number)
	local a, b = rootOf(from), rootOf(target)
	if not (a and b) then return end
	local time = math.clamp((a.Position - b.Position).Magnitude / CFG.BoltSpeed, 0.12, math.max(0.12, seconds * CFG.BoltShare))
	local p: any, start: Vector3? = nil, nil
	local color = colorOf(id)
	add("bolt", from, function(t)
		if t < ends - time then return true end
		local to = rootOf(target)
		if t >= ends or not to then return false end
		if not p then
			local r = rootOf(from)
			if not r then return false end
			start = sealAt(r)
			p = bolts:take()
			p.Color, p.Trail.Color = color, ColorSequence.new(color)
			p.CFrame, p.Parent = CFrame.new(start :: Vector3), holder
			p.Trail:Clear()
		end
		local u = 1 - (ends - t) / time
		p.CFrame = CFrame.lookAt((start :: Vector3):Lerp(to.Position, u), to.Position)
		return true
	end, function() if p then bolts:give(p) end end)
end

---------------------------------------------------------------------------
-- Charging: the ring draws itself, stroke by stroke, and is whole when the spell is full
---------------------------------------------------------------------------
function FX.charge(d: Data)
	local root = rootOf(d.char)
	if not root or not near(root.Position) then return end
	clear("charge", d.char)
	local color = colorOf(d.id)
	local g = takeGlyph("board", CFG.SealSize)
	seal(g.still, d.id, color)
	outline(g.moving, defOf(d.id).answer, CFG.Stroke, color)
	local parts = g.moving:GetChildren()
	local t0 = os.clock() - (d.held or 0)
	local most = CAST.Full + CAST.HoldFor + 1.5
	add("charge", d.char, function(t)
		local r = rootOf(d.char)
		if not r or t - t0 > most then return false end
		g.part.CFrame = CFrame.new(sealAt(r))
		local u = math.clamp((t - t0) / CAST.Full, 0, 1)
		for i, s in ipairs(parts) do (s :: any).BackgroundTransparency = d.faded and CFG.FadedSeal or u * #parts >= i and 0 or 0.85 end -- faded: Look Twice sees that this seal lies
		-- whole: it breathes a little, so that the caster feels the moment without looking
		local size = u >= 1 and 1 + 0.03 * math.sin((t - t0) * 9) or 0.8 + 0.2 * u
		g.moving.Size = UDim2.fromScale(size, size)
		return true
	end, function() giveGlyph(g) end)
end
function FX.drop(d: Data)
	local root = rootOf(d.char)
	clear("charge", d.char)
	clear("sign", d.char)
	clear("bolt", d.char)
	if not root or not near(root.Position) then return end
	burst(sealAt(root), Col.Fog, 0.5) -- it flakes off like clay
end

---------------------------------------------------------------------------
-- The sign: how to answer, where, and when
---------------------------------------------------------------------------
local function closing(d: Data, on: any, size: number, color: Color3, ends: number, seconds: number, withSeal: boolean)
	local g = takeGlyph("board", size)
	if withSeal then seal(g.still, d.id, color) end
	outline(g.still, d.answer, CFG.Stroke, color)
	outline(g.moving, d.answer, CFG.Fine, color, false, true)
	add("sign", d.char, function(t)
		local r = rootOf(on)
		if not r or t >= ends then return false end
		g.part.CFrame = CFrame.new(on == d.target and r.Position or sealAt(r))
		local s = 1 + (CFG.Closing - 1) * math.clamp((ends - t) / seconds, 0, 1)
		g.moving.Size = UDim2.fromScale(s, s)
		return true
	end, function() giveGlyph(g) end)
end
-- the ground it will hit, in the same outlines. From the caster outward the inner line reaches the edge as it lands; a spot is filled faintly and closes to its middle.
local function ground(d: Data, color: Color3, ends: number, seconds: number)
	local shape = d.shape
	local size = shape == "line" and 1 or (d.r or d.long or 6) * 2
	if shape == "cone" then size = (d.long or d.r) * 2 end
	local g = takeGlyph("flat", size)
	local mark, answer = color, d.answer
	local thin = math.min(0.05, 0.22 / size * 2)
	if shape == "line" then
		g.part.Size = Vector3.new(d.long, 0.05, d.r)
		local side = math.min(0.2, 0.2 / d.r)
		local function bar(x: number, y: number, w: number, h: number)
			local s = strokes:take() :: any
			s.Rotation, s.Position, s.Size = 0, UDim2.fromScale(x, y), UDim2.fromScale(w, h)
			s.BackgroundColor3, s.BackgroundTransparency, s.Parent = mark, 0.1, g.still
		end
		for _, x in ipairs({ -1, 1 }) do
			if answer == "D" then -- teeth along both sides, pointing out
				local count = math.max(4, math.floor(d.long / 1.4))
				local long, thick = 0.34, math.min(0.5 / count, 0.4 / d.long)
				for i = 1, count do
					bar(0.5 + x * (0.5 - long * 0.75), (i - 0.5) / count, long / 2, thick * 1.8)
					bar(0.5 + x * (0.5 - long * 0.25), (i - 0.5) / count, long / 2, thick * 0.8)
				end
			elseif answer == "G" then
				for i = 1, 3 do bar(0.5 + x * (0.5 - side), (i - 0.5) / 3, side * 2, 0.19) end
			else
				bar(0.5 + x * (0.5 - side / 2), 0.5, side, 1)
			end
		end
		if answer == "R" then -- the arrowhead at the caster's end, as steps because a long face stretches slanted strokes
			for i = 0, 2 do bar(0.5, 1 - (0.35 + i * 0.35) / d.long, 0.12 + i * 0.16, 0.3 / d.long) end
		end
		local front = strokes:take() :: any
		front.Rotation, front.Size, front.BackgroundColor3, front.BackgroundTransparency, front.Parent = 0, UDim2.fromScale(1, 0.2 / d.long), mark, 0, g.moving
	elseif shape == "cone" then
		local half = math.acos(math.clamp(d.arc or 0.5, -1, 1))
		for _, p in ipairs({ g.still, g.moving }) do
			if answer == "D" then
				spikes(p, math.max(4, math.floor(half * 5)), 0.55, 0.97, -half, half, thin * 0.6, mark)
			elseif answer == "G" then
				pieces(p, 0.95, -half, half, 3, thin, mark)
			else
				arc(p, 0.97, -half, half, math.max(6, math.floor(CFG.Segments[quality()] / 2)), thin, mark)
			end
		end
		if answer == "R" then arrow(g.still, 0, -0.28, 0.14, thin, mark) end
		for _, s in ipairs({ -1, 1 }) do stroke(g.still, 0, 0, math.sin(half) * s * 0.97, -math.cos(half) * 0.97, thin, mark) end
	else
		outline(g.still, answer, thin, mark, true)
		outline(g.moving, answer, thin * 0.7, mark, true, true)
		if shape == "spot" then g.fill.BackgroundColor3, g.fill.Visible = mark, true end
	end
	add("sign", d.char, function(t)
		if t >= ends then return false end
		local r = rootOf(d.char)
		local at, dir = d.at, d.dir or Vector3.new(0, 0, -1)
		if not at then
			if not r then return false end
			at = r.Position
			if not defOf(d.id).magic then dir = flat(r.CFrame.LookVector) end
			if shape == "line" then at += flat(dir) * d.long / 2 end
		end
		lay(g, at, flat(dir), d.char)
		local u = 1 - math.clamp((ends - t) / seconds, 0, 1)
		if shape == "line" then
			local front = g.moving:GetChildren()[1] :: any
			if front then front.Position = UDim2.fromScale(0.5, 1 - u) end
		else
			local wide = math.max(0.02, shape == "spot" and 1 - u or u)
			g.moving.Size = UDim2.fromScale(wide, wide)
		end
		return true
	end, function() giveGlyph(g) end)
end

function FX.sign(d: Data)
	local root = rootOf(d.char)
	local def = defOf(d.id)
	if not root or not near(d.at or root.Position) then return end
	if not d.back then clear("charge", d.char) end
	local color = colorOf(d.id)
	local now = os.clock()
	local function one(ends: number, seconds: number, first: boolean)
		if d.target then
			closing(d, d.target, CFG.TargetSize, color, ends, seconds, false)
			if def.magic or d.fly then fly(d.char, d.target, d.id, ends, seconds) end
		elseif d.at or d.shape == "around" or d.shape == "cone" or d.shape == "line" then
			if d.r then ground(d, color, ends, seconds) end
		end
		if first and (def.magic or not d.target) then closing({ char = d.char, id = d.id, answer = d.answer }, d.char, def.magic and CFG.SealSize or CFG.BlowSize, color, ends, seconds, def.magic) end
	end
	one(now + d.time, d.time, true)
	-- each later blow of the same ability gets a closing ring of its own
	for i = 2, d.n or 1 do
		local gap = d.gap or 0.2
		local starts = now + d.time + (i - 2) * gap
		local key = d.char
		add("sign", key, function(t)
			if t < starts then return true end
			one(starts + gap, gap, false)
			return false
		end, function() end)
	end
end

function FX.land(d: Data)
	local root = rootOf(d.char)
	if not root then return end
	local color = colorOf(d.id)
	local target = rootOf(d.target)
	if target then
		pulse(target.Position, 3, color, d.target)
		burst(target.Position, color)
	elseif d.at then
		pulse(d.at, d.r or 4, color, nil)
		burst(d.at + Vector3.new(0, 1, 0), color)
	elseif d.shape == "around" then
		pulse(root.Position, d.r or 6, color, d.char)
		burst(root.Position, color)
	elseif d.shape == "line" or d.shape == "cone" then
		local dir = flat(d.dir or root.CFrame.LookVector)
		for i = 1, quality() + 1 do burst(root.Position + dir * (d.long or 6) * i / (quality() + 1), color, 0.5) end
		pulse(root.Position + dir * (d.long or 6) * 0.6, math.min(4, (d.long or 6) / 2), color, d.char)
	end
end

---------------------------------------------------------------------------
-- Things that stay on the ground
---------------------------------------------------------------------------
function FX.zone(d: Data)
	local color = colorOf(d.id)
	local wide = d.width
	local g = takeGlyph("flat", d.radius * 2)
	local thin = math.min(0.05, 0.3 / d.radius)
	if wide then
		g.part.Size = Vector3.new(math.max(1, d.radius), 0.05, wide)
		local s = strokes:take() :: any
		s.Rotation, s.Position, s.Size = 0, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 0.5)
		s.BackgroundColor3, s.BackgroundTransparency, s.Parent = color, 0.2, g.still
	else
		ring(g.still, 0.96, thin, color)
		ring(g.moving, 0.88, thin * 0.6, color)
	end
	local t0 = os.clock()
	local data: Data = { at = d.at, id = d.id }
	local laid: Vector3? = nil
	add("zone", d.id, function(t)
		if t - t0 >= d.time then return false end
		local on = d.on and rootOf(d.on)
		if d.on and not on then return false end
		local at = on and on.Position or data.at
		-- it is laid down anew only when it has moved
		if not laid or (laid - at).Magnitude > 0.2 then
			laid = at
			lay(g, at, flat(d.dir or Vector3.new(0, 0, -1)), d.on)
		end
		local left = d.time - (t - t0)
		if left < CFG.Fade then fade(g.still, 1 - left / CFG.Fade) end
		if not wide then
			local s = 0.94 + 0.06 * math.sin((t - t0) * 3)
			g.moving.Size = UDim2.fromScale(s, s)
		end
		return true
	end, function() giveGlyph(g) end, data)
end
-- a blow that struck the ground (Let It Fall)
function FX.quake(d: Data)
	local color = colorOf(d.id)
	pulse(d.at, d.r, color, nil)
	burst(d.at, color)
end
function FX.crawl(d: Data)
	local best, far = nil, 9
	for _, e in ipairs(effects) do
		if e.kind == "zone" and e.key == d.id and e.data and e.data.at then
			local off = (e.data.at - d.at).Magnitude
			if off < far then best, far = e, off end
		end
	end
	if best and best.data then best.data.at = d.at end
	if quality() >= 1 then burst(d.at, colorOf(d.id), 0.2) end
end

-- a zone that ended before its time (Good Snare)
function FX.unzone(d: Data)
	for i = #effects, 1, -1 do
		local e = effects[i]
		if e and e.kind == "zone" and e.key == d.id and e.data and e.data.at and (e.data.at - d.at).Magnitude < 1 then finish(i) end
	end
	burst(d.at, colorOf(d.id))
end
-- a line between two fighters: a hook, a line of light
function FX.tether(d: Data)
	local a, b = rootOf(d.char), rootOf(d.target)
	if not (a and b) or not near(a.Position) then return end
	clear("tether", d.char)
	local from, to, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	from.Parent, to.Parent = a, b
	beam.Attachment0, beam.Attachment1, beam.Color, beam.LightEmission = from, to, ColorSequence.new(WHITE), 0.6
	beam.Width0, beam.Width1, beam.FaceCamera, beam.Transparency = CFG.Tether, CFG.Tether, true, NumberSequence.new(0.25)
	beam.Parent = a
	local ends = os.clock() + d.time
	add("tether", d.char, function(t) return t < ends and rootOf(d.char) ~= nil and rootOf(d.target) ~= nil end, function()
		beam:Destroy()
		from:Destroy()
		to:Destroy()
	end)
end
-- Smoke Flower: a low cloud, thinner on a low quality level, never gone
function FX.smoke(d: Data)
	if not near(d.at) then return end
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = true, false, false, false, false, 1
	p.Size, p.CFrame = Vector3.new(d.radius * 1.4, 3, d.radius * 1.4), CFrame.new(d.at)
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color, e.Rate = "rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(Col.Fog), 8 * (1 + quality())
	e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(0.9, 1.4), NumberRange.new(0.5, 1.5), Vector2.new(180, 180)
	e.Size, e.Transparency = NumberSequence.new(3, 5), NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Parent, p.Parent = p, holder
	local ends = os.clock() + d.time
	add("smoke", d.char, function(t)
		if t >= ends then e.Enabled = false end
		return t < ends + 1.4
	end, function() p:Destroy() end)
end
-- The Cloak Stays: a copy of the body, standing as it stood. faded: Look Twice knows better
function FX.decoy(d: Data)
	local root = rootOf(d.char)
	if not root or not near(root.Position) then return end
	local char = d.char
	local was = char.Archivable
	char.Archivable = true
	local copy = char:Clone()
	char.Archivable = was
	if not copy then return end
	-- the copy of a body forgets its pose, so every part is put where the real one is now
	local now, then_ = char:GetDescendants(), copy:GetDescendants()
	local same = #now == #then_
	for i, x in ipairs(then_) do
		local o = same and now[i] or nil
		if x:IsA("BasePart") then
			x.Anchored, x.CanCollide, x.CanQuery, x.CanTouch, x.LocalTransparencyModifier = true, false, false, false, d.faded and CFG.FadedBody or 0
			if o and o:IsA("BasePart") then x.CFrame = o.CFrame end
		elseif x:IsA("Bone") and o and o:IsA("Bone") then
			x.Transform = o.Transform
		end
	end
	for _, x in ipairs(then_) do
		if x:IsA("LuaSourceContainer") or x:IsA("JointInstance") or x:IsA("Sound") or x:IsA("Animator") then x:Destroy() end
	end
	local hum = copy:FindFirstChildOfClass("Humanoid")
	if hum then hum.RequiresNeck, hum.BreakJointsOnDeath, hum.EvaluateStateMachine = false, false, false end
	copy.Name, copy.Parent = "Decoy", holder
	local ends = os.clock() + d.time
	add("decoy", d.char, function(t) return t < ends end, function() copy:Destroy() end)
end
function FX.spark(d: Data)
	local r = rootOf(d.target)
	local at = d.at or r and r.Position
	if at then burst(at, colorOf(d.id), d.n and math.clamp(d.n / 4, 0.3, 1) or 0.6) end
end
function FX.blink(d: Data)
	pulse(d.from, 3, Col.InkSoft, d.char)
	pulse(d.to, 3, Col.InkSoft, d.char)
	burst(d.from, Col.InkSoft, 0.6)
end
function FX.parried(d: Data)
	local r = rootOf(d.by)
	if not r then return end
	clear("bolt", d.char)
	pulse(r.Position, 4, WHITE, d.by, 0.25)
	burst(r.Position + r.CFrame.LookVector * 1.5, colorOf(d.id), 0.7)
end

-- "Where It Will Be": a thin line along the way an attack is going to take
function FX.line(char: any, reach: number, seconds: number)
	local root = rootOf(char)
	if not root or not near(root.Position) then return end
	clear("line", char)
	local g = takeGlyph("flat", 1)
	g.part.Size = Vector3.new(reach, 0.05, 0.35)
	local s = strokes:take() :: any
	s.Rotation, s.Position, s.Size, s.BackgroundColor3, s.BackgroundTransparency, s.Parent = 0, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), Col.Alarm, 0.25, g.still
	local ends = os.clock() + seconds
	add("line", char, function(t)
		local r = rootOf(char)
		if not r or t >= ends then return false end
		local dir = flat(r.CFrame.LookVector)
		lay(g, r.Position + dir * reach / 2, dir, char)
		return true
	end, function() giveGlyph(g) end)
end

---------------------------------------------------------------------------
-- What lies on a fighter: a small mark over the head
---------------------------------------------------------------------------
function FX.watch(char: any): () -> ()
	local shown: { [string]: Glyph } = {}
	local links: { RBXScriptConnection } = {}
	local function refresh(name: string)
		local look = MARKS[name]
		local me = Players.LocalPlayer and Players.LocalPlayer.Character
		local on = char:GetAttribute(name) ~= nil and not (me and me:GetAttribute("Colourless") and me ~= char)
		if look.count and shown[name] then
			local g = shown[name]
			shown[name] = nil
			g.gui.Adornee, g.gui.StudsOffsetWorldSpace = g.part, Vector3.zero
			giveGlyph(g)
		end
		if on and not shown[name] then
			local head = char:FindFirstChild("Head")
			if not head then return end
			local g = takeGlyph("board", CFG.MarkSize)
			local most = look.count and tonumber(char:GetAttribute(name)) or #look.lines
			for i, l in ipairs(look.lines) do if i > most then break end stroke(g.still, l[1], l[2], l[3], l[4], 0.12, look.color) end
			g.gui.Adornee, g.gui.StudsOffsetWorldSpace = head, Vector3.new(0, 1.9, 0)
			shown[name] = g
		elseif not on and shown[name] then
			local g = shown[name]
			shown[name] = nil
			g.gui.Adornee, g.gui.StudsOffsetWorldSpace = g.part, Vector3.zero
			giveGlyph(g)
		end
	end
	for name in pairs(MARKS) do
		table.insert(links, char:GetAttributeChangedSignal(name):Connect(function() refresh(name) end))
		refresh(name)
	end
	return function()
		for _, l in ipairs(links) do l:Disconnect() end
		for name, g in pairs(shown) do
			shown[name] = nil
			g.gui.Adornee, g.gui.StudsOffsetWorldSpace = g.part, Vector3.zero
			giveGlyph(g)
		end
	end
end

function FX.stats(): { active: number, spare: number, strokes: number }
	return { active = #effects, spare = #spare.flat + #spare.board, strokes = strokes:size() }
end
function FX.stop()
	for i = #effects, 1, -1 do finish(i) end
	if loop then loop:Disconnect() loop = nil end
end

return FX
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.AbilityClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: using abilities on this client: keys, pad and touch, the slots on the screen, being moved by an ability, and what a spell does to your eyes, ears and legs. The server decides everything.
-- Dependencies: AbilityService (ReplicatedStorage.AbilityRemote), AbilityFX (drawing), ProgressionKit and ProgressionArt (slot pictures), AbilityDeck, ProgressionConfig; player attributes Slot1 to Slot6 (ProgressionService) and CD_<ability>.
-- Public API: none. Player attribute SupportSlot is read by MagicClient: with an ability in the support slot the old Mend key is that ability's.

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer :: Player
local Folder = ReplicatedStorage:WaitForChild("Progression")
local C = require(Folder:WaitForChild("ProgressionConfig")) :: any
local Deck = require(Folder:WaitForChild("AbilityDeck")) :: any
local Kit = require(Folder:WaitForChild("ProgressionKit")) :: any
local Art = require(Folder:WaitForChild("ProgressionArt")) :: any
local FX = require(Folder:WaitForChild("AbilityFX")) :: any
local remote = ReplicatedStorage:WaitForChild("AbilityRemote") :: RemoteEvent
local UI = Kit.UI
local Col = UI.Color

local A = C.Abilities
local CAST = A.Cast
local SLOTS = #A.Slots
local SUPPORT = 5
local CFG = {
	Tile = 52, TouchTile = 88, Gap = 6, Bottom = 118, TouchBottom = 124, -- pixels at 1080p; the hotbar lies below
	Order = 6, -- above the other bars of the HUD
	Priority = Enum.ContextActionPriority.High.Value - 50, -- the wheel of a ship and open windows come first
	GlideFall = 9, -- studs a second
	WatchRange = 60, WatchEvery = 0.25, -- hiding, and marks over heads
	ForesightRange = 22, ForesightReach = 7,
	WallGap = 1.5,
	SealFrom = 0.35, -- False Seal: seconds of charge before the change (the server asks for 0.3)
	SoftStep = 10, Step = 150, -- Soft Feet: studs at which footsteps are heard, and those of everyone else
	Grey = -0.92,
}

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
type Held = { slot: number, id: string, at: number }
local held: Held? = nil

local function character(): (any, any, any)
	local char = player.Character :: any
	return char, char and char:FindFirstChild("HumanoidRootPart"), char and char:FindFirstChildOfClass("Humanoid")
end
local function inSlot(slot: number): any
	local id = player:GetAttribute("Slot" .. slot)
	return type(id) == "string" and Deck.ById[id] or nil
end
local function left(id: string): number
	local at = player:GetAttribute("CD_" .. id)
	return typeof(at) == "number" and at - workspace:GetServerTimeNow() or 0
end
local function free(): boolean
	local char, root, hum = character()
	if not (char and root and hum) or hum.Health <= 0 or hum.Sit or char:GetAttribute("Swim") then return false end
	return player:GetAttribute("CharacterName") ~= nil and not UI.anyOverlay("SkillsHUD")
end
local function aim(): Vector3
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
end

---------------------------------------------------------------------------
-- The slots on the screen
---------------------------------------------------------------------------
local hudRoot, hudGui = UI.screen("AbilityHUD", CFG.Order)
local bar = UI.new("Frame", { Name = "Slots", AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1, Parent = hudRoot })
UI.list(bar, CFG.Gap, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
type Tile = { id: string, button: any, shade: any, count: any, charge: any, picture: any, stroke: any, total: number }
local tiles: { [number]: Tile } = {}

local press: (number) -> boolean
local letGo: (number) -> ()

local function buildTile(slot: number, def: any): Tile
	local touch = UI.isTouch()
	local size = touch and CFG.TouchTile or CFG.Tile
	local b = UI.new("TextButton", {
		Name = def.id, LayoutOrder = slot, Text = "", AutoButtonColor = false, Selectable = false, Active = touch,
		Size = UDim2.fromOffset(size, size), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = bar,
	})
	local stroke = UI.stroke(b, Col.Rule)
	local picture = Kit.picture(Art.ability(def), { Size = UDim2.fromScale(1, 1), Parent = b })
	local shade = UI.new("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Col.Bg, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 2, Parent = b })
	local charge = UI.new("Frame", { Name = "Charge", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(0, 0.09), BackgroundColor3 = Col.Ink, BorderSizePixel = 0, ZIndex = 3, Parent = b })
	local count = UI.text("Number", "", { TextSize = 22, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 4, Parent = b })
	UI.halo(count)
	if not touch then UI.keycap(Kit.abilityKey(slot), { Position = UDim2.fromOffset(-4, -8), Size = UDim2.fromOffset(18, 16), TextSize = 10, ZIndex = 5, Parent = b }) end
	if touch then
		b.InputBegan:Connect(function(input: InputObject) if input.UserInputType == Enum.UserInputType.Touch then press(slot) end end)
		b.InputEnded:Connect(function(input: InputObject) if input.UserInputType == Enum.UserInputType.Touch then letGo(slot) end end)
	end
	return { id = def.id, button = b, shade = shade, count = count, charge = charge, picture = picture, stroke = stroke, total = def.cooldown }
end

local MEND = Deck.ById.Mend
local function build()
	for slot, t in pairs(tiles) do
		t.button:Destroy()
		tiles[slot] = nil
	end
	local touch = UI.isTouch()
	local size, shown = touch and CFG.TouchTile or CFG.Tile, 0
	for slot = 1, SLOTS do
		-- with nothing in the support slot its key still mends, as before (MagicService)
		local def = inSlot(slot) or slot == SUPPORT and MEND or nil
		if def then
			tiles[slot] = buildTile(slot, def)
			shown += 1
		end
	end
	bar.Size = UDim2.fromOffset(shown * (size + CFG.Gap), size)
	bar.Position = UDim2.new(0.5, 0, 1, -(touch and CFG.TouchBottom or CFG.Bottom))
	local support = inSlot(SUPPORT)
	player:SetAttribute("SupportSlot", support and support.id or nil)
end

local function price(def: any): number
	local char = player.Character :: any
	return def.cost * (def.magic and char and char:GetAttribute("SkillSpellCost") or 1)
end
local function put(o: any, name: string, v: any) if o[name] ~= v then o[name] = v end end -- a resting bar writes nothing
local function paint()
	local char = player.Character :: any
	for slot, t in pairs(tiles) do
		local def = Deck.ById[t.id]
		local wait = left(t.id)
		put(t.shade, "Size", UDim2.fromScale(1, wait > 0 and math.clamp(wait / t.total, 0, 1) or 0))
		local words = wait > 0 and (wait >= 1 and tostring(math.ceil(wait)) or ("%.1f"):format(wait)) or ""
		if t.count.Text ~= words then t.count.Text = words end
		local have = char and char:GetAttribute(def.magic and "Mana" or "Resolve")
		local poor = type(have) == "number" and have < price(def)
		local dim = (poor or not C.Abilities.Castable[t.id]) and 0.6 or 0
		if t.picture:IsA("ImageLabel") and t.picture.ImageTransparency ~= dim then t.picture.ImageTransparency = dim end
		local h = held
		local mine = h ~= nil and h.slot == slot and def.magic
		local u = mine and math.clamp((os.clock() - (h :: Held).at) / CAST.Full, 0, 1) or 0
		put(t.charge, "Size", UDim2.fromScale(u, 0.09))
		put(t.stroke, "Color", u >= 1 and Col.Ink or mine and Col.InkSoft or Col.Rule)
	end
end

local function refreshHUD()
	local char = player.Character
	hudGui.Enabled = char ~= nil and player:GetAttribute("CharacterName") ~= nil and not UI.anyOverlay("SkillsHUD")
end

---------------------------------------------------------------------------
-- Keys: down = begin (a spell charges while it is held), up = let go
---------------------------------------------------------------------------
function press(slot: number): boolean
	local def = inSlot(slot)
	if not def or not free() then return false end
	local wait = left(def.id)
	local char = player.Character :: any
	-- False Seal: another spell key halfway through a charge changes the spell, the charge goes on
	local h = held
	if h and def.magic and h.slot ~= slot and wait <= 0 and Deck.ById[h.id].magic and player:GetAttribute("CardFalseSeal") and left("FalseSeal") <= 0 and os.clock() - h.at >= CFG.SealFrom then
		remote:FireServer("hold", slot, aim())
		held = { slot = slot, id = def.id, at = h.at }
		return true
	end
	if held then letGo((held :: Held).slot) end
	-- a second press of the same ability may mean something while it runs, so a cooldown does not stop the message
	if wait > 0 and wait < def.cooldown - 15 then return true end
	remote:FireServer("hold", slot, aim())
	if wait <= 0 and char then held = { slot = slot, id = def.id, at = os.clock() } end
	return true
end
function letGo(slot: number)
	local h = held
	if not h or h.slot ~= slot then return end
	held = nil
	remote:FireServer("release", nil, aim())
end

local padHeld: { [number]: boolean } = {}
for slot = 1, SLOTS do
	ContextActionService:BindActionAtPriority("Ability" .. slot, function(_, state: Enum.UserInputState): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then
			return press(slot) and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
		end
		letGo(slot)
		return Enum.ContextActionResult.Pass
	end, false, CFG.Priority, (Enum.KeyCode :: any)[A.Keys[slot]])
	-- on a pad: the button together with the left trigger; the support slot has a button of its own
	local pad = (Enum.KeyCode :: any)[A.Pads[slot]]
	ContextActionService:BindActionAtPriority("AbilityPad" .. slot, function(_, state: Enum.UserInputState): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then
			local with = slot == SUPPORT or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2)
			if not with or not press(slot) then return Enum.ContextActionResult.Pass end
			padHeld[slot] = true
			return Enum.ContextActionResult.Sink
		end
		if not padHeld[slot] then return Enum.ContextActionResult.Pass end
		padHeld[slot] = nil
		letGo(slot)
		return Enum.ContextActionResult.Sink
	end, false, CFG.Priority + 5, pad)
end
UserInputService.WindowFocusReleased:Connect(function() if held then letGo((held :: Held).slot) end end)

---------------------------------------------------------------------------
-- Being moved by an ability (your own body moves on your own machine)
---------------------------------------------------------------------------
type Move = { dir: Vector3, dist: number, time: number, t0: number, last: number }
local move: Move? = nil
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
rays.RespectCanCollide = true

local function startMove(d: any)
	local _, root = character()
	if not root or typeof(d.dir) ~= "Vector3" then return end
	local f = Vector3.new(d.dir.X, 0, d.dir.Z)
	if d.dist and d.dist > 0 and f.Magnitude > 0.01 then move = { dir = f.Unit, dist = d.dist, time = math.max(0.05, d.time or 0.3), t0 = os.clock(), last = 0 } end
	if d.up and d.up ~= 0 then
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, d.up, v.Z)
	end
end
local function stepMove(root: any)
	local m = move
	if not m then return end
	local u = math.clamp((os.clock() - m.t0) / m.time, 0, 1)
	local e = 1 - (1 - u) * (1 - u)
	local step = (e - m.last) * m.dist
	m.last = e
	rays.FilterDescendantsInstances = { player.Character :: Instance }
	local hit = workspace:Raycast(root.Position, m.dir * (step + CFG.WallGap), rays)
	if hit then
		step = math.min(step, math.max(0, hit.Distance - CFG.WallGap))
		u = 1 -- a wall ends it
	end
	if step > 0 then root.CFrame += m.dir * step end
	if u >= 1 then move = nil end
end

---------------------------------------------------------------------------
-- What lies on you: legs, eyes, ears
---------------------------------------------------------------------------
local grey: ColorCorrectionEffect? = nil
local dulled: { [any]: boolean } = {}
local function colourless(on: boolean)
	if on and not grey then
		local g = Instance.new("ColorCorrectionEffect")
		g.Name, g.Parent = "AbilityColourless", Lighting
		grey = g
		UI.tween(g, UI.Motion.Panel, { Saturation = CFG.Grey })
	elseif not on and grey then
		local g = grey
		grey = nil
		UI.tween(g, UI.Motion.Panel, { Saturation = 0 })
		task.delay(UI.Motion.Panel, function() g:Destroy() end)
	end
	-- names and health bars over other heads go away with the colours
	for _, p in ipairs(Players:GetPlayers()) do
		local hum = p ~= player and p.Character and p.Character:FindFirstChildOfClass("Humanoid") :: any
		if hum and on and not dulled[hum] and hum.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
			dulled[hum] = hum.DisplayDistanceType
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	if not on then
		for hum, was in pairs(dulled) do hum.DisplayDistanceType = was end
		table.clear(dulled)
	end
end
local deaf = false
local function setDeaf(on: boolean)
	if on == deaf then return end
	deaf = on
	-- the ears are put far away: every sound of the world falls silent, the interface stays
	if on then SoundService:SetListener(Enum.ListenerType.CFrame, CFrame.new(0, 1e6, 0)) else SoundService:SetListener(Enum.ListenerType.Camera) end
end
local function setJump(char: any, hum: any)
	local phase = char:GetAttribute("CombatPhase") or "idle"
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, not char:GetAttribute("NoJump") and (phase == "idle" or phase == "dash"))
end

local links: { RBXScriptConnection } = {}
local function watchSelf(char: any)
	for _, l in ipairs(links) do l:Disconnect() end
	table.clear(links)
	held, move = nil, nil
	setDeaf(false)
	colourless(false)
	local hum = char:WaitForChild("Humanoid", 20)
	if not hum then return end
	local function on(name: string, fn: () -> ())
		table.insert(links, char:GetAttributeChangedSignal(name):Connect(fn))
	end
	on("NoJump", function() setJump(char, hum) end)
	on("Deaf", function() setDeaf(char:GetAttribute("Deaf") ~= nil) end)
	on("Colourless", function() colourless(char:GetAttribute("Colourless") ~= nil) end)
	refreshHUD()
end

-- the things that need every physics step, and only while one of them is on
local function stepBody(dt: number)
	local char, root, hum = character()
	if not (root and hum) then move = nil return end
	stepMove(root)
	local gliding, heavy, gazer = char:GetAttribute("Glide"), char:GetAttribute("Heavier"), char:GetAttribute("GazeOf")
	if not (gliding or heavy == 2 or gazer) then return end
	local v = root.AssemblyLinearVelocity
	if gliding and v.Y < -CFG.GlideFall then
		root.AssemblyLinearVelocity = Vector3.new(v.X, -CFG.GlideFall, v.Z)
	elseif heavy == 2 and hum.FloorMaterial == Enum.Material.Air and v.Y < 0 then
		root.AssemblyLinearVelocity = Vector3.new(v.X, v.Y - workspace.Gravity * dt, v.Z)
	end
	if gazer then
		-- you can't turn your back on them
		local who = nil
		for _, p in ipairs(Players:GetPlayers()) do if p.Character and p.Character.Name == gazer then who = p.Character:FindFirstChild("HumanoidRootPart") end end
		if who then
			local to = (who.Position - root.Position) * Vector3.new(1, 0, 1)
			local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			if to.Magnitude > 0.5 and look.Magnitude > 0.01 and look.Unit:Dot(to.Unit) < 0 then
				local side = Vector3.new(-to.Unit.Z, 0, to.Unit.X)
				if side:Dot(look) < 0 then side = -side end
				root.CFrame = CFrame.lookAt(root.Position, root.Position + side)
			end
		end
	end
end
RunService.Heartbeat:Connect(stepBody)

---------------------------------------------------------------------------
-- What lies on others: hidden ones, marks over heads
---------------------------------------------------------------------------
local hidden: { [any]: { [any]: number } } = {}
local function setHidden(char: any, on: number?)
	local parts = hidden[char]
	if on and not parts then
		parts = {}
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") then
				parts[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = on
			end
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and on >= 1 then
			parts[hum] = hum.NameDisplayDistance
			hum.NameDisplayDistance = 0
		end
		hidden[char] = parts
	elseif not on and parts then
		for d, was in pairs(parts) do
			if d.Parent then if d:IsA("Humanoid") then d.NameDisplayDistance = was else d.LocalTransparencyModifier = was end end
		end
		hidden[char] = nil
	end
end
local watched: { [any]: () -> () } = {}
local softened: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function look()
	local cam = workspace.CurrentCamera
	local mine, root = character()
	if not cam then return end
	local eye = root and root.Position or cam.CFrame.Position
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character :: any
		local r = char and char:FindFirstChild("HumanoidRootPart")
		if r then
			local far = (r.Position - eye).Magnitude
			local close = far <= CFG.WatchRange
			if close and not watched[char] then watched[char] = FX.watch(char) elseif not close and watched[char] then
				watched[char]()
				watched[char] = nil
			end
			local veil = char:GetAttribute("Veil")
			local apart = char:GetAttribute("Apart")
			local gone = apart or veil and char ~= mine and far > veil
			setHidden(char, gone and 1 or nil)
			if char ~= mine and (char:GetAttribute("SoftFeet") or softened[char]) then
				local steps = r:FindFirstChild("Running")
				local soft = char:GetAttribute("SoftFeet") and not char:GetAttribute("Sprinting")
				softened[char] = char:GetAttribute("SoftFeet") and true or nil
				if steps and steps:IsA("Sound") then steps.RollOffMaxDistance = soft and CFG.SoftStep or CFG.Step end
			end
		end
	end
	for char, stop in pairs(watched) do
		if not char.Parent then
			stop()
			watched[char] = nil
		end
	end
	for char in pairs(hidden) do if not char.Parent then hidden[char] = nil end end
end
task.spawn(function()
	while true do
		task.wait(CFG.WatchEvery)
		look()
	end
end)

---------------------------------------------------------------------------
-- From the server
---------------------------------------------------------------------------
local SHOW: { [string]: (any) -> () } = {
	Charge = FX.charge, Sign = FX.sign, Land = FX.land, Zone = FX.zone, Quake = FX.quake, Crawl = FX.crawl, Spark = FX.spark, Blink = FX.blink, Parried = FX.parried, Tether = FX.tether, Smoke = FX.smoke, Unzone = FX.unzone,
	Decoy = function(d)
		d.faded = player:GetAttribute("CardLookTwice") == true and d.char ~= player.Character
		FX.decoy(d)
	end,
	Mended = function(d) FX.spark({ target = d.target, id = "Mend" }) end,
	Move = startMove,
	Drop = function(d)
		FX.drop(d)
		if d.char == player.Character then held = nil end
	end,
	Cooldown = function(d)
		for slot, t in pairs(tiles) do if t.id == d.id then t.total = math.max(0.1, d.time) end end
		if held and held.id == d.id and d.time > 0 then held = nil end
	end,
}
remote.OnClientEvent:Connect(function(kind: string, d: any)
	local fn = SHOW[kind]
	if fn and type(d) == "table" then fn(d) end
end)

-- "Where It Will Be": a line under every swing near you
local combat = ReplicatedStorage:WaitForChild("CombatRemote", 60) :: RemoteEvent?
if combat then
	combat.OnClientEvent:Connect(function(kind: string, char: any, _: any, _: any, _: any, windup: any)
		if kind ~= "Swing" or type(windup) ~= "number" or typeof(char) ~= "Instance" then return end
		local mine, root = character()
		if not root or char == mine or not mine:GetAttribute("Foresight") then return end
		local r = char:FindFirstChild("HumanoidRootPart") :: any
		if r and (r.Position - root.Position).Magnitude <= CFG.ForesightRange then FX.line(char, CFG.ForesightReach, windup) end
	end)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
for slot = 1, SLOTS do player:GetAttributeChangedSignal("Slot" .. slot):Connect(build) end
player:GetAttributeChangedSignal("CharacterName"):Connect(refreshHUD)
UI.OverlayChanged:Connect(function()
	refreshHUD()
	if held and not free() then letGo((held :: Held).slot) end
end)
UI.InputModeChanged:Connect(build)
player.CharacterAdded:Connect(watchSelf)
if player.Character then task.spawn(watchSelf, player.Character) end
build()
refreshHUD()
RunService.RenderStepped:Connect(function() if hudGui.Enabled then paint() end end)
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.CardClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: what perk cards show or do only for their owner: outlines behind walls, a name over a caster, bars and ready skills over an enemy, footprints, a warning tone, falling slowly under a cloak. Cosmetic, but for the cloak, which moves only the player's own body.
-- Dependencies: CardEffects (ReplicatedStorage.CardRemote says what to show), player attribute CardCloakOnTheWind (ProgressionService), character attribute WornCloak (EquipmentService), ProgressionConfig.Perks, AbilityDeck (names), ElysiumUI, ObjectPool, Parkour.
-- Public API: none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Folder = ReplicatedStorage:WaitForChild("Progression")
local C = (require(Folder:WaitForChild("ProgressionConfig")) :: any)
local Deck = require(Folder:WaitForChild("AbilityDeck")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local PARKOUR = require(ReplicatedStorage:WaitForChild("Parkour")) :: any
local player = Players.LocalPlayer :: Player
local SIGHT, MOVE, SLOTS = C.Perks.Sight, C.Perks.Move, #C.Abilities.Slots

local function rootOf(char: any): BasePart? return typeof(char) == "Instance" and char.Parent and char:FindFirstChild("HumanoidRootPart") or nil end

---------------------------------------------------------------------------
-- Outlines through walls: people and animals in ink, veins in the pale colour of stone
---------------------------------------------------------------------------
local folder = Instance.new("Folder")
folder.Name = "CardSight"
folder.Parent = workspace
type Outline = { light: Highlight, by: { [string]: boolean } }
local outlines: { [any]: Outline } = {}
local spare: { Highlight } = {}

local function drop(model: any)
	local o = outlines[model]
	if not o then return end
	outlines[model] = nil
	o.light.Enabled, o.light.Adornee = false, nil
	table.insert(spare, o.light)
end
local function tone()
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.Parent = SIGHT.tone, SIGHT.volume, SIGHT.speed, folder
	s.Ended:Once(function() s:Destroy() end)
	s:Play()
	task.delay(4, function() if s.Parent then s:Destroy() end end)
end
local heard = false
local function see(what: string, list: { any })
	if what == "Canary" then
		-- a creature came near underground: one soft tone, not one for every step it takes
		if #list > 0 and not heard then tone() end
		heard = #list > 0
		return
	end
	local want, count = {}, 0
	for _, model in pairs(list) do -- a gap in the list: something that has not streamed in
		if typeof(model) == "Instance" and count < SIGHT.most then want[model] = true count += 1 end
	end
	for model, o in pairs(outlines) do
		if o.by[what] and not want[model] then
			o.by[what] = nil
			if next(o.by) == nil then drop(model) end
		end
	end
	for model in pairs(want) do
		local o = outlines[model]
		if not o then
			local light = table.remove(spare)
			if not light then
				light = Instance.new("Highlight")
				light.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				light.Parent = folder
			end
			local h = light :: Highlight
			local color = what == "StoneSense" and UI.Color.Tide or UI.Color.Ink
			h.FillColor, h.OutlineColor, h.FillTransparency, h.OutlineTransparency = color, color, SIGHT.fill, 0.35
			h.Adornee, h.Enabled = model, true
			o = { light = h, by = {} }
			outlines[model] = o
		end
		(o :: Outline).by[what] = true
	end
end

---------------------------------------------------------------------------
-- Over an enemy: the name of the spell they charge, their stamina and poise, their ready skills
---------------------------------------------------------------------------
type Board = { gui: BillboardGui, name: TextLabel, skills: TextLabel, bars: Frame, fills: { [string]: Frame }, spell: string?, reads: boolean?, who: Player?, clean: { RBXScriptConnection } }
local boards: { [any]: Board } = {}

local function refresh(char: any)
	local b = boards[char]
	if not b then return end
	if b.spell and char:GetAttribute("Ability") ~= b.spell and char:GetAttribute("CombatState") ~= "casting" then b.spell = nil end
	b.name.Text = b.spell and Deck.ById[b.spell].name or ""
	b.name.Visible = b.spell ~= nil
	b.bars.Visible = b.reads == true
	for name, fill in pairs(b.fills) do
		local most = char:GetAttribute("Max" .. name) or 100
		fill.Size = UDim2.fromScale(math.clamp((char:GetAttribute(name) or 0) / math.max(1, most), 0, 1), 1)
	end
	local who = b.who
	if who then
		local now, ready = workspace:GetServerTimeNow(), {}
		for i = 1, SLOTS do
			local id = who:GetAttribute("Slot" .. i) :: any
			if id and Deck.ById[id] and ((who:GetAttribute("CD_" .. id) :: any) or 0) <= now then table.insert(ready, Deck.ById[id].name) end
		end
		b.skills.Text = #ready > 0 and "Ready: " .. table.concat(ready, ", ") or "Nothing ready"
	end
	b.skills.Visible = who ~= nil
	if not (b.spell or b.reads or b.who) or not char.Parent then
		boards[char] = nil
		for _, c in ipairs(b.clean) do c:Disconnect() end
		b.gui:Destroy()
	end
end
local function boardOf(char: any): Board?
	if boards[char] then return boards[char] end
	local root = rootOf(char)
	if not root then return nil end
	local gui = UI.new("BillboardGui", { Size = UDim2.fromOffset(260, 56), StudsOffsetWorldSpace = Vector3.new(0, 4.4, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = SIGHT.tag, Adornee = root, Parent = folder })
	UI.list(gui, 2, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
	local centre = Enum.TextXAlignment.Center
	local name = UI.text("Small", "", { Size = UDim2.new(1, 0, 0, 18), TextXAlignment = centre, TextColor3 = UI.Color.Ink, LayoutOrder = 1, Parent = gui })
	local skills = UI.text("Small", "", { Size = UDim2.new(1, 0, 0, 16), TextXAlignment = centre, TextColor3 = UI.Color.InkSoft, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 2, Parent = gui })
	UI.halo(name)
	UI.halo(skills)
	local bars = UI.new("Frame", { Size = UDim2.fromOffset(90, 9), BackgroundTransparency = 1, LayoutOrder = 3, Parent = gui })
	local fills = {}
	for i, id in ipairs({ "Resolve", "Poise" }) do
		local back = UI.new("Frame", { Position = UDim2.fromOffset(0, (i - 1) * 5), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = UI.Color.Bg, BackgroundTransparency = 0.35, BorderSizePixel = 0, Parent = bars })
		fills[id] = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.Color[id], BorderSizePixel = 0, Parent = back })
	end
	local b: Board = { gui = gui, name = name, skills = skills, bars = bars, fills = fills, clean = {} }
	boards[char] = b
	for _, id in ipairs({ "Resolve", "Poise", "Ability", "CombatState" }) do table.insert(b.clean, char:GetAttributeChangedSignal(id):Connect(function() refresh(char) end)) end
	table.insert(b.clean, char.AncestryChanged:Connect(function() refresh(char) end))
	return b
end
-- skills come back by the clock, nothing tells it: looked at while such a board stands
local ticking = false
local function watchClock()
	if ticking then return end
	ticking = true
	task.spawn(function()
		while true do
			local any = false
			for char, b in pairs(boards) do if b.who then any = true refresh(char) end end
			if not any then break end
			task.wait(0.5)
		end
		ticking = false
	end)
end
local function clearAll(field: string)
	for char, b in pairs(boards) do
		(b :: any)[field] = nil
		refresh(char)
	end
end

---------------------------------------------------------------------------
-- Red Thread: footprints
---------------------------------------------------------------------------
local prints: { Part } = {}
local nextPrint, threads = 0, {} :: { [any]: number }
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
local function step(root: BasePart, char: any, left: boolean, till: number)
	rays.FilterDescendantsInstances = { char, folder }
	local side = root.CFrame.RightVector * (left and -0.5 or 0.5)
	local hit = workspace:Raycast(root.Position + side, Vector3.new(0, -8, 0), rays)
	if not hit then return end
	nextPrint = nextPrint % SIGHT.steps + 1
	local p = prints[nextPrint]
	if not p then
		p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material, p.Color, p.Size = Enum.Material.Neon, UI.Strike.BloodEdge, Vector3.new(SIGHT.stepSize * 0.45, 0.05, SIGHT.stepSize)
		prints[nextPrint] = p
	end
	local look = root.CFrame.LookVector
	local ahead = look - hit.Normal * look:Dot(hit.Normal)
	if ahead.Magnitude < 0.05 then return end
	p.CFrame = CFrame.lookAt(hit.Position + hit.Normal * 0.03, hit.Position + hit.Normal * 0.03 + ahead, hit.Normal)
	p.Transparency, p.Parent = 0.25, folder
	local stamp = os.clock()
	p:SetAttribute("Made", stamp)
	task.delay(math.max(0.5, till - stamp), function() if p:GetAttribute("Made") == stamp then p.Parent = nil end end)
end
local function thread(char: any, seconds: number)
	local running = threads[char] ~= nil
	threads[char] = os.clock() + seconds
	if running then return end
	task.spawn(function()
		local last: Vector3? = nil
		local left = false
		while threads[char] and os.clock() < threads[char] do
			local root = rootOf(char)
			if not root then break end
			if not last or (root.Position - last).Magnitude > 2.2 then
				last, left = root.Position, not left
				step(root, char, left, threads[char])
			end
			task.wait(SIGHT.step / 3)
		end
		threads[char] = nil
	end)
end

---------------------------------------------------------------------------
-- Cloak on the Wind: hold jump in the air
---------------------------------------------------------------------------
local gliding: RBXScriptConnection? = nil
local used = 0 -- seconds of this fall already carried
local function stopGlide()
	if gliding then gliding:Disconnect() end
	gliding = nil
end
local function jumpHeld(hum: Humanoid): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA) or hum.Jump
end
local function glide(char: Model, hum: Humanoid)
	local root = rootOf(char)
	if gliding or not root or player:GetAttribute("CardCloakOnTheWind") ~= true or not char:GetAttribute("WornCloak") then return end
	local fallen = 0
	gliding = RunService.Heartbeat:Connect(function(dt: number)
		if hum.FloorMaterial ~= Enum.Material.Air or hum.Health <= 0 or not root.Parent or char:GetAttribute("Swim") then
			used = 0
			return stopGlide()
		end
		local v = root.AssemblyLinearVelocity
		if v.Y >= 0 or PARKOUR.Local.busy or used >= MOVE.cloak or not jumpHeld(hum) then
			fallen = 0
			return
		end
		used += dt
		-- a third of the speed they would fall at
		fallen = math.max(fallen, -v.Y / 3) + workspace.Gravity * dt / 9
		root.AssemblyLinearVelocity = Vector3.new(v.X, -fallen, v.Z)
	end)
end
local function onCharacter(char: Model)
	stopGlide()
	local hum = char:WaitForChild("Humanoid", 20) :: Humanoid?
	if not hum then return end
	hum.StateChanged:Connect(function(_, new) if new == Enum.HumanoidStateType.Freefall then glide(char, hum) end end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then task.spawn(onCharacter, player.Character) end

---------------------------------------------------------------------------
-- The Long Hunt: the one who hunts you can't be heard
---------------------------------------------------------------------------
local hushed: { [any]: { link: RBXScriptConnection, was: { [Sound]: number } } } = {}
local function hush(char: any, on: boolean)
	local h = hushed[char]
	if h then
		hushed[char] = nil
		h.link:Disconnect()
		for s, v in pairs(h.was) do if s.Parent then s.Volume = v end end
	end
	if not on or typeof(char) ~= "Instance" then return end
	local was: { [Sound]: number } = {}
	local function mute(x: Instance)
		if x:IsA("Sound") then
			was[x] = x.Volume
			x.Volume = 0
		end
	end
	for _, x in ipairs(char:GetDescendants()) do mute(x) end
	hushed[char] = { link = char.DescendantAdded:Connect(mute), was = was }
end

---------------------------------------------------------------------------
-- From the server
---------------------------------------------------------------------------
local SHOW: { [string]: (any) -> () } = {
	See = function(d) see(d.what, d.list) end,
	Named = function(d)
		local b = Deck.ById[d.id] and d.char and boardOf(d.char)
		if not b then return end
		b.spell = d.id
		b.name.Text, b.name.Visible = Deck.ById[d.id].name, true
		-- the charge may never be seen here (it came and went between two messages)
		task.delay(6, function() if b.spell == d.id then b.spell = nil refresh(d.char) end end)
		task.delay(0.4, function() refresh(d.char) end)
	end,
	Bars = function(d)
		if not d.on then return clearAll("reads") end
		local b = d.char and boardOf(d.char)
		if b then b.reads = true refresh(d.char) end
	end,
	Skills = function(d)
		if not d.on then return clearAll("who") end
		local b = d.char and boardOf(d.char)
		if b then
			b.who = d.player
			refresh(d.char)
			watchClock()
		end
	end,
	Thread = function(d) if d.char then thread(d.char, d.time) end end,
	Hush = function(d) if d.char then hush(d.char, d.on == true) end end,
}
local remote = ReplicatedStorage:WaitForChild("CardRemote") :: RemoteEvent?
if remote then
	remote.OnClientEvent:Connect(function(kind: string, d: any)
		local fn = SHOW[kind]
		if fn and type(d) == "table" then fn(d) end
	end)
end
]=] })
table.insert(NEW, { path = 'ServerScriptService.GroupService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: groups of players: who belongs together, invitations, leaving, and how much friends hurt each other. Knows nothing of fights but what it is told.
-- Dependencies: ProgressionConfig.Groups (numbers), ReputationService (sworn rivals; asked for when needed), CardEffects (is somebody in a fight; a way to tell a player's screen).
-- Public API: of(key) -> Group?, members(key), size(key), mates(a, b), share(a, b) -> 0..1, request(player, { op, id }) -> ok, message, state, state(player), drop(key), step(), admin(player, how).
--   A key is a Player, or the model of a dummy that the admin menu put into a group. The first of a group leads it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local C = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")) :: any
local CFG = C.Groups

type Key = any
type Group = { members: { Key }, going: { [Key]: string } } -- going: who leaves as soon as their fight is over, and the words the others read then
type Dict = { [string]: any }

local G = {}
local groups: { [Key]: Group } = {}
local invites: { [Player]: { [Player]: number } } = {} -- to whom, from whom, until when
local asked: { [Player]: { at: number, who: { [Player]: number } } } = {}
local goers = 0

local function cards(): any return require(ServerScriptService:WaitForChild("CardEffects")) end -- asked for late: it needs the combat modules
local function isPlayer(key: Key): boolean return typeof(key) == "Instance" and key:IsA("Player") end
local function nameOf(key: Key): string
	if not isPlayer(key) then return key.Name end
	return key:GetAttribute("CharacterName") or key.DisplayName
end
local function say(key: Key, words: string) if isPlayer(key) then cards().send(key, "GroupSays", { text = words }) end end
local function inFight(key: Key): boolean return cards().fighting(key) end

---------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------
function G.of(key: Key): Group? return groups[key] end
function G.members(key: Key): { Key }
	local g = groups[key]
	return g and g.members or {}
end
function G.size(key: Key): number return #G.members(key) end
function G.mates(a: Key, b: Key): boolean return a ~= b and groups[a] ~= nil and groups[a] == groups[b] end
-- what a blow from a to b is worth between friends; strangers: all of it
function G.shareAt(size: number): number
	local s = CFG.Share
	return s.two + (s.full - s.two) * math.clamp((size - 2) / math.max(1, CFG.Most - 2), 0, 1)
end
function G.share(a: Key, b: Key): number
	if not G.mates(a, b) then return 1 end
	return G.shareAt(#groups[a].members)
end

function G.state(player: Player): Dict
	local g, list = groups[player], {}
	for i, key in ipairs(g and g.members or {}) do
		list[i] = { id = isPlayer(key) and key.UserId or nil, char = not isPlayer(key) and key or nil, name = nameOf(key), lead = i == 1, going = (g :: Group).going[key] ~= nil }
	end
	return { members = list, share = g and G.shareAt(#list) or nil, most = CFG.Most }
end

---------------------------------------------------------------------------
-- Changing
---------------------------------------------------------------------------
local function tell(g: Group)
	for _, key in ipairs(g.members) do if isPlayer(key) then cards().send(key, "Group", G.state(key)) end end
end
-- out of the group now. words: what the others read
function G.drop(key: Key, words: string?)
	local g = groups[key]
	if not g then return end
	groups[key] = nil
	if g.going[key] then goers -= 1 end
	g.going[key] = nil
	table.remove(g.members, table.find(g.members, key) :: number)
	if isPlayer(key) then cards().send(key, "Group", { members = {}, most = CFG.Most }) end
	if words then for _, other in ipairs(g.members) do say(other, words) end end
	local players = 0
	for _, other in ipairs(g.members) do if isPlayer(other) then players += 1 end end
	if #g.members < 2 or players == 0 then
		for _, other in ipairs(table.clone(g.members)) do
			if g.going[other] then goers -= 1 end
			groups[other] = nil
			if isPlayer(other) then cards().send(other, "Group", { members = {}, most = CFG.Most }) end
		end
		g.members, g.going = {}, {}
		return
	end
	tell(g)
end
-- at once, or after the fight: nobody turns into a stranger between two blows
local function goes(key: Key, words: string): boolean
	local g = groups[key] :: Group
	if not inFight(key) then
		G.drop(key, words)
		return true
	end
	if not g.going[key] then goers += 1 end
	g.going[key] = words
	tell(g)
	return false
end
function G.step()
	if goers <= 0 then return end
	for key, g in pairs(table.clone(groups)) do
		local words = g.going[key]
		if words and not inFight(key) then G.drop(key, words) end
	end
end

local function rivals(a: Player, b: Player): boolean
	local service = ServerScriptService:FindFirstChild("ReputationService")
	if not service then return false end
	local ok, hostile = pcall(function(): boolean return (require(service) :: any).hostile(a, b) end)
	return ok and hostile == true
end
local function playing(p: Player): boolean return p.Parent ~= nil and p:GetAttribute("CharacterName") ~= nil end
local function join(key: Key, lead: Player)
	local g: Group = groups[lead] or { members = { lead }, going = {} }
	groups[lead], groups[key] = g, g
	table.insert(g.members, key)
	tell(g)
end

---------------------------------------------------------------------------
-- What a player may ask for
---------------------------------------------------------------------------
-- why `to` can't join the group of `from` now, or nil. The same things are asked when the invitation goes out and when it is accepted
local function against(from: Player, to: Player): string?
	local g = groups[from]
	if not playing(to) or not playing(from) then return "They are not here." end
	if g and g.members[1] ~= from then return "Only the one who leads can ask people in." end
	if g and #g.members >= CFG.Most then return ("A group holds %d."):format(CFG.Most) end
	if groups[to] then return nameOf(to) .. " already has a group." end
	if inFight(from) or inFight(to) then return "Not during a fight." end
	if rivals(from, to) then return "You are sworn to rivals." end
	return nil
end
local actions: { [string]: (Player, any) -> (boolean, string?) } = {}
function actions.state() return true end
function actions.ask(player, id)
	local to = type(id) == "number" and Players:GetPlayerByUserId(id) or nil
	if not to or to == player then return false, "They are not here." end
	local why, t = against(player, to), os.clock()
	if why then return false, why end
	local a = asked[player] or { at = -math.huge, who = setmetatable({}, { __mode = "k" }) :: any }
	asked[player] = a
	if t - a.at < CFG.Invite.every or t < (a.who[to] or 0) then return false, "Give them a moment." end
	a.at, a.who[to] = t, t + CFG.Invite.time
	invites[to] = invites[to] or {}
	invites[to][player] = t + CFG.Invite.time
	cards().send(to, "GroupAsk", { id = player.UserId, name = nameOf(player), time = CFG.Invite.time, size = math.max(1, G.size(player)) })
	return true, "You asked " .. nameOf(to) .. "."
end
local function invitation(player: Player, id: any): Player?
	local from = type(id) == "number" and Players:GetPlayerByUserId(id) or nil
	local till = from and invites[player] and invites[player][from]
	if not (from and till) then return nil end
	invites[player][from] = nil
	return till > os.clock() and from or nil
end
function actions.accept(player, id)
	local from = invitation(player, id)
	if not from then return false, "That invitation is over." end
	local why = against(from, player)
	if why then return false, groups[player] and "You already have a group." or why end
	for _, other in ipairs(G.members(from)) do say(other, nameOf(player) .. " joins your group.") end
	if not groups[from] then say(from, nameOf(player) .. " joins your group.") end
	join(player, from)
	return true
end
function actions.decline(player, id)
	local from = invitation(player, id)
	if not from then return true end
	if asked[from] then asked[from].who[player] = os.clock() + CFG.Invite.again end
	say(from, nameOf(player) .. " would rather not.")
	return true
end
function actions.leave(player)
	if not groups[player] then return false end
	return true, goes(player, nameOf(player) .. " left the group.") and "You left the group." or "You leave the group once this fight is over."
end
function actions.stay(player) -- thought better of it, before the fight was over
	local g = groups[player]
	if not (g and g.going[player]) or g.going[player] ~= nameOf(player) .. " left the group." then return false end
	g.going[player] = nil
	goers -= 1
	tell(g)
	return true
end
-- id: a user id, or the place in the list for somebody without one
function actions.remove(player, id)
	local g = groups[player]
	if not g or g.members[1] ~= player then return false end
	local who: Key = type(id) == "number" and id > 0 and Players:GetPlayerByUserId(id) or nil
	if type(id) == "string" then
		local key = g.members[tonumber(id) or 0]
		who = key and not isPlayer(key) and key or nil
	end
	if not who or who == player or groups[who] ~= g then return false end
	local name = nameOf(who)
	local now = goes(who, name .. " is no longer in your group.")
	say(who, now and "You are no longer in the group." or "You are out of the group once this fight is over.")
	return true, not now and name .. " goes once this fight is over." or nil
end

function G.request(player: Player, a: any): (boolean, string?, Dict?)
	local fn = type(a) == "table" and type(a.op) == "string" and actions[a.op]
	if not fn then return false, nil, nil end
	local ok, words = fn(player, a.id)
	return ok, words, G.state(player)
end

---------------------------------------------------------------------------
-- Admin (F2): groups can be tried alone, with dummies as friends
---------------------------------------------------------------------------
function G.admin(player: Player, how: any): (boolean, string)
	if how == "leave" then
		if not groups[player] then return false, "You have no group." end
		G.drop(player)
		return true, "You left the group."
	elseif how ~= "dummy" then
		return false, "That can't be set."
	end
	if groups[player] and groups[player].members[1] ~= player then return false, "Only the one who leads can do that." end
	if G.size(player) >= CFG.Most then return false, ("A group holds %d."):format(CFG.Most) end
	local char = cards().nearestDummy(player, function(key: Key): boolean return groups[key] == nil end)
	if not char then return false, "No dummy or creature near you." end
	join(char, player)
	char.Destroying:Once(function() G.drop(char) end)
	return true, ("%s is in your group of %d."):format(char.Name, G.size(player))
end

---------------------------------------------------------------------------
-- Who comes and goes
---------------------------------------------------------------------------
local function watch(p: Player)
	p:GetAttributeChangedSignal("CharacterName"):Connect(function()
		if groups[p] and p:GetAttribute("CharacterName") == nil then G.drop(p, p.DisplayName .. " left the group.") end -- back to the list of characters
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in ipairs(Players:GetPlayers()) do watch(p) end
Players.PlayerRemoving:Connect(function(p: Player)
	G.drop(p, nameOf(p) .. " left the group.")
	invites[p], asked[p] = nil, nil
	for _, from in pairs(invites) do from[p] = nil end
end)

return G
]=] })
table.insert(NEW, { path = 'ServerScriptService.GroupCards', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionAdmin', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the "Fighter" tab of the F2 admin menu: Combat Rating, stats, points, hands, every perk card, every ability, jobs' choices and Echoes.
-- Dependencies: ProgressionRules (decks and stats), the menu's own building blocks (handed in by AdminClient). The server checks and does everything (ProgressionService.admin).
-- Public API: build(parts).

local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local C = R.C

local SHOWN = 24 -- list rows on screen at once

local M = {}

-- parts: { player, list (scrolling frame), row, textBox, label, call, heading }
function M.build(parts: any)
	local player, list, row, textBox = parts.player, parts.list, parts.row, parts.textBox
	local order = 0
	local function nextO(): number order += 1 return order end
	local function ask(op: string, a: any?) return parts.call("Stats", "fighter", { op = op, a = a or {} }) end

	local function number(name: string, note: string, least: number, most: number, read: () -> number, attr: string?, op: string, id: string?)
		local function set(n: number) ask(op, { id = id, level = math.clamp(n, least, most) }) end
		local buttons = {}
		for _, step in ipairs({ -10, -1, 1, 10 }) do
			table.insert(buttons, { text = (step > 0 and "+" or "") .. step, width = 48, onClick = function() set(read() + step) end })
		end
		local r = row(list, name, nil, note, buttons, nextO())
		local box = textBox(r, tostring(least), 60, tostring(read()))
		box.AnchorPoint = Vector2.new(1, 0.5)
		box.Position = UDim2.new(1, -228, 0.5, 0)
		box.FocusLost:Connect(function()
			local n = tonumber(box.Text)
			if n and math.floor(n) ~= read() then set(math.floor(n)) end
			box.Text = tostring(read())
		end)
		if attr then
			player:GetAttributeChangedSignal(attr):Connect(function() if not box:IsFocused() then box.Text = tostring(read()) end end)
		end
	end

	row(list, "Everything at once", nil, "RATING AND ALL STATS", {
		{ text = "New fighter", width = 110, onClick = function() ask("reset") end },
		{ text = "All to 100", width = 100, variant = "primary", onClick = function() ask("all", { max = true }) end },
	}, nextO())
	number("Combat Rating", "1 TO " .. C.Rating.Max .. ". ITS POINTS ARE THERE TO PLACE", 1, C.Rating.Max, function() return player:GetAttribute("CombatRating") or 1 end, "CombatRating", "rating")
	local gifts = {}
	for _, n in ipairs({ 100, 1000, 10000 }) do table.insert(gifts, { text = "+" .. n, width = 70, onClick = function() ask("xp", { level = n }) end }) end
	row(list, "Combat XP", nil, "AS IF WON IN A FIGHT", gifts, nextO())
	local points = {}
	for _, n in ipairs({ 0, 10, 50, 200 }) do table.insert(points, { text = tostring(n), width = 48, onClick = function() ask("points", { level = n }) end }) end
	row(list, "Points to place", nil, "SETS HOW MANY ARE WAITING", points, nextO())

	parts.heading("Stats", nextO())
	for _, id in ipairs(C.Stats.Order) do
		number(id, "0 TO " .. C.Stats.Devoted .. ", ANY MIX", 0, C.Stats.Devoted, function()
			local v = player:GetAttribute(id .. "Level") or 1
			return v <= 1 and 0 or v
		end, id .. "Level", "stat", id)
	end

	parts.heading("Cards, abilities, jobs", nextO())
	row(list, "Deal a hand", nil, "FROM WHAT YOUR STATS AND JOBS ALLOW", {
		{ text = "Abilities", width = 90, onClick = function() ask("abilityHand") end },
		{ text = "Perk cards", width = 100, variant = "primary", onClick = function() ask("hand") end },
	}, nextO())
	row(list, "Burns and picks", nil, "BURNED CARDS COME BACK TOO", { { text = "Refill", width = 80, onClick = function() ask("refill") end } }, nextO())
	row(list, "Job perks", nil, "CHOOSE THEM AGAIN", { { text = "Clear", width = 80, onClick = function() ask("jobPerks") end } }, nextO())
	local echoes = {}
	for n = 0, C.Rating.Echo.Most do table.insert(echoes, { text = tostring(n), width = 40, onClick = function() ask("echoes", { level = n }) end }) end
	row(list, "Group", nil, "THE NEAREST DUMMY OR CREATURE JOINS YOU, UP TO " .. C.Groups.Most, {
		{ text = "Joins", width = 70, onClick = function() ask("group", { how = "dummy" }) end },
		{ text = "Leave", width = 70, onClick = function() ask("group", { how = "leave" }) end },
	}, nextO())
	row(list, "Echoes", nil, "LOST LIVES THAT SPEED UP THIS ONE", echoes, nextO())

	-- every card and ability, found by name
	local finder = row(list, "Find a card or ability", nil, "NAME, GROUP OR RARITY. GIVE AND TAKE", {}, nextO())
	local box = textBox(finder, "Type a name", 240, "")
	box.AnchorPoint = Vector2.new(1, 0.5)
	box.Position = UDim2.new(1, -8, 0.5, 0)
	local all: { any } = {}
	for _, c in ipairs(R.Perks.List) do table.insert(all, { op = "perk", id = c.id, name = c.name, note = ("CARD · %s · %s"):format(c.group, c.rarity) }) end
	for _, a in ipairs(R.Abilities.List) do table.insert(all, { op = "ability", id = a.id, name = a.name, note = ("ABILITY · %s"):format(a.group) }) end
	for _, e in ipairs(all) do e.find = (e.name .. " " .. e.note):lower() end
	local shown: { GuiObject } = {}
	local first = order
	local function search()
		for _, r in ipairs(shown) do r:Destroy() end
		table.clear(shown)
		local want = box.Text:lower()
		for _, e in ipairs(all) do
			if #shown >= SHOWN then break end
			if want == "" or e.find:find(want, 1, true) then
				table.insert(shown, row(list, e.name, nil, e.note:upper(), { { text = "Give / take", width = 100, onClick = function() ask(e.op, { id = e.id }) end } }, first + 1 + #shown))
			end
		end
	end
	box:GetPropertyChangedSignal("Text"):Connect(search)
	search()
end

return M
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.GroupClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: your group on the screen: who is in it and how they fare, a mark over each of them, invitations, the Group window (asking people in, leaving) and the warning of Behind You. The server decides everything.
-- Dependencies: GroupService (SkillRemote "group"; CardRemote "Group", "GroupAsk", "GroupSays"), GroupCards (CardRemote "Behind"), ProgressionConfig.Groups, ElysiumUI; MenuClient opens the window through _G.GroupUI.
-- Public API: _G.GroupUI.open(on).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer :: Player
local C = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local skills = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local remote = ReplicatedStorage:WaitForChild("CardRemote") :: RemoteEvent
local Col = UI.Color
local U, off, V2 = UDim2.new, UDim2.fromOffset, Vector2.new
local CUT, RIGHT, CENTRE = Enum.TextTruncate.AtEnd, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

local CFG = {
	Row = 34, Wide = 210, Order = 7, -- the list at the edge of the screen: pixels at 1080p
	TouchTop = 232, TouchList = 1.4, -- on touch the bars stand in the upper left corner: below them
	MarkFar = 300, MarkHigh = 4.2, -- studs: how far the mark over a friend is seen, and how high it stands
	Window = { 440, 760 }, WindowOrder = 30, Line = 52,
	Warn = 2.5, -- seconds a warning stands
}

type Member = { id: number?, char: Model?, name: string, lead: boolean, going: boolean }
type State = { members: { Member }, share: number?, most: number }
type Row = { frame: any, name: any, fill: any, note: any, mark: any?, at: string, clean: { RBXScriptConnection } }
local state: State = { members = {}, most = C.Groups.Most }
local rows: { Row } = {}
local render: () -> ()

local function mine(m: Member): boolean return m.id == player.UserId end
local function charOf(m: Member): Model?
	if m.char then return m.char end
	local p = m.id and Players:GetPlayerByUserId(m.id)
	return p and p.Character or nil
end
local notice: any, noticed = nil, 0 -- a line in the window: notices would cover its corner
local function toast(words: string, bad: boolean?)
	if not (notice and notice.Visible) then return UI.toast("Group", words, nil, bad and "warn" or nil, 4) end
	noticed += 1
	local this = noticed
	notice.Text, notice.TextColor3 = words, bad and Col.Alarm or Col.Ink
	task.delay(5, function() if noticed == this then notice.Text = "" end end)
end
-- asks the server; what it answers is the state as it stands now
local function ask(op: string, id: any?)
	task.spawn(function()
		local sent, ok, words, now = pcall(function(): (any, any, any) return skills:InvokeServer("group", { op = op, id = id }) end)
		if not sent then return end
		if words then toast(words, not ok) end
		if now then
			state = now
			render()
		end
	end)
end

---------------------------------------------------------------------------
-- The others at the edge of the screen, and a mark over each of them
---------------------------------------------------------------------------
local hudRoot, hudGui = UI.screen("GroupHUD", CFG.Order)
local list = UI.new("Frame", { Name = "Friends", BackgroundTransparency = 1, Size = off(CFG.Wide, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = hudRoot })
UI.list(list, 4)
local listScale, cardScale, warnScale = UI.new("UIScale", { Parent = list }), UI.new("UIScale", {}), UI.new("UIScale", {})
-- on a phone the 1080p design is drawn at half size: what a finger has to hit gets its size back
local function finger(screen: any): number
	local scale = screen:FindFirstChildOfClass("UIScale")
	return UI.isTouch() and math.clamp(1 / (scale and scale.Scale or 1), 1, 2) or 1
end
local function place()
	local touch = UI.isTouch()
	local s = finger(hudRoot)
	listScale.Scale, cardScale.Scale, warnScale.Scale = math.min(s, CFG.TouchList), s, math.min(s, CFG.TouchList)
	list.AnchorPoint = V2(0, touch and 0 or 0.5)
	list.Position = touch and off(UI.Size.HudMargin, CFG.TouchTop) or U(0, UI.Size.HudMargin, 0.5, 0)
end

local function fare(row: Row, m: Member)
	local char = charOf(m)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local down = char and char:GetAttribute("CombatState") == "downed"
	local full = hum and math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1) or 0
	row.fill.Size = UDim2.fromScale(full, 1)
	row.note.Text = not hum and "Far away" or down and "Down" or hum.Health <= 0 and "Fallen" or m.going and "Leaving" or ""
	row.name.Size = U(1, row.note.Text == "" and -20 or -86, 0, 16)
	row.note.TextColor3 = (down or hum and hum.Health <= 0) and Col.WineOnSurface or Col.InkFaint
end
local function unwatch(row: Row)
	for _, c in ipairs(row.clean) do c:Disconnect() end
	table.clear(row.clean)
	if row.mark then
		row.mark:Destroy()
		row.mark = nil
	end
end
local function watch(row: Row, m: Member)
	unwatch(row)
	local char = charOf(m)
	local owner = m.id and Players:GetPlayerByUserId(m.id)
	if owner then table.insert(row.clean, owner.CharacterAdded:Connect(function() watch(row, m) end)) end
	if char then
		-- the body may still be streaming in, or go and come back
		table.insert(row.clean, char.ChildAdded:Connect(function(x) if x:IsA("Humanoid") or x.Name == "HumanoidRootPart" then watch(row, m) end end))
		table.insert(row.clean, char:GetAttributeChangedSignal("CombatState"):Connect(function() fare(row, m) end))
		local hum, root = char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
		if hum then table.insert(row.clean, hum.HealthChanged:Connect(function() fare(row, m) end)) end
		if root then
			local gui = UI.new("BillboardGui", { Name = "Friend", Size = off(180, 20), StudsOffsetWorldSpace = Vector3.new(0, CFG.MarkHigh, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = CFG.MarkFar, Adornee = root, Parent = hudGui })
			UI.halo(UI.text("Small", m.name, { Size = UDim2.fromScale(1, 1), TextXAlignment = CENTRE, TextColor3 = Col.Tide, TextTruncate = CUT, Parent = gui }))
			row.mark = gui
		end
	end
	fare(row, m)
end
local function newRow(i: number): Row
	local f = UI.panel({ Name = "Friend", Size = U(1, 0, 0, CFG.Row), LayoutOrder = i, Parent = list }, { plate = true })
	local name = UI.text("Small", "", { Position = off(10, 5), Size = U(1, -80, 0, 16), TextColor3 = Col.Ink, TextTruncate = CUT, Parent = f })
	local note = UI.text("Small", "", { Position = U(1, -80, 0, 5), Size = off(70, 16), TextXAlignment = RIGHT, Parent = f })
	local back = UI.new("Frame", { Position = U(0, 10, 1, -9), Size = U(1, -20, 0, 4), BackgroundColor3 = Col.Panel2, BorderSizePixel = 0, Parent = f })
	local fill = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Col.Health, BorderSizePixel = 0, Parent = back })
	return { frame = f, name = name, note = note, fill = fill, at = "", clean = {} }
end
local function shown(): boolean return #state.members > 1 and player:GetAttribute("CharacterName") ~= nil and not UI.anyOverlay("GroupHUD") end
local function renderHud()
	local n = 0
	for _, m in ipairs(state.members) do
		if not mine(m) then
			n += 1
			local row = rows[n] or newRow(n)
			rows[n] = row
			row.frame.Visible = true
			row.name.Text = m.name
			local at = ("%s/%s"):format(tostring(m.id or m.char), m.name)
			if row.at ~= at then
				row.at = at
				watch(row, m)
			else
				fare(row, m)
			end
		end
	end
	for i = n + 1, #rows do
		if rows[i].at ~= "" then unwatch(rows[i]) end
		rows[i].at = ""
		rows[i].frame.Visible = false
	end
	list.Visible = shown()
end

---------------------------------------------------------------------------
-- An invitation
---------------------------------------------------------------------------
type Invite = { id: number, name: string, size: number }
local invites: { Invite } = {}
local KEYS = "GroupAnswer"
local card = UI.panel({ Name = "Invitation", AnchorPoint = V2(1, 0.5), Position = U(1, -UI.Size.HudMargin, 0.5, 0), Size = off(320, 124), Visible = false, Parent = hudRoot }, { plate = true })
UI.padding(card, 14, 16)
cardScale.Parent = card
local cardTitle = UI.text("CardTitle", "", { Size = U(1, 0, 0, 22), TextTruncate = CUT, Parent = card })
local cardNote = UI.text("Small", "", { Position = off(0, 23), Size = U(1, 0, 0, 18), TextTruncate = CUT, Parent = card })
local keys = {}
local showCard: () -> ()
local function answer(yes: boolean)
	local i = table.remove(invites, 1)
	showCard()
	if i then ask(yes and "accept" or "decline", i.id) end
end
UI.button("Join", function() answer(true) end, { Position = off(0, 52), Size = off(138, 44), Parent = card }, "primary")
UI.button("Not now", function() answer(false) end, { Position = off(150, 52), Size = off(138, 44), Parent = card })
for i, letter in ipairs({ "Y", "N" }) do keys[i] = UI.keycap(letter, { AnchorPoint = V2(1, 0), Position = off(i == 1 and 138 or 288, 44), ZIndex = 3, Parent = card }) end
local bound = false
function showCard()
	local i = invites[1]
	card.Visible = i ~= nil
	if i then
		cardTitle.Text = i.name .. " asks you along"
		cardNote.Text = i.size > 1 and ("Their group has %d people."):format(i.size) or "The two of you would be a group."
		if UI.isGamepad() then cardNote.Text = "Answer in the menu, under Group." end
		for _, k in ipairs(keys) do k.Visible = not (UI.isTouch() or UI.isGamepad()) end
	end
	-- the two keys belong to the card while it stands
	if i and not bound then
		bound = true
		ContextActionService:BindActionAtPriority(KEYS, function(_, press: Enum.UserInputState, input: InputObject)
			if UI.anyOverlay("GroupHUD") then return Enum.ContextActionResult.Pass end
			if press == Enum.UserInputState.Begin then answer(input.KeyCode == Enum.KeyCode.Y) end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Y, Enum.KeyCode.N)
	elseif not i and bound then
		bound = false
		ContextActionService:UnbindAction(KEYS)
	end
end
local function invited(d: any)
	for _, i in ipairs(invites) do if i.id == d.id then return end end
	local one: Invite = { id = d.id, name = d.name, size = d.size or 1 }
	table.insert(invites, one)
	showCard()
	render()
	task.delay(d.time or C.Groups.Invite.time, function()
		local at = table.find(invites, one)
		if not at then return end
		table.remove(invites, at)
		showCard()
		render()
	end)
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumGroup", CFG.WindowOrder)
gui.Enabled = false
local window = UI.panel({ Name = "Group", Size = off(CFG.Window[1], CFG.Window[2]), Visible = false, Parent = root })
local dock = UI.dock(window, "right", CFG.Window[1], CFG.Window[2])
UI.padding(window, 18, 22)
UI.text("WindowTitle", "Group", { Size = U(1, -100, 0, 28), Parent = window })
local windowScale = UI.new("UIScale", { Parent = window })
local function fit()
	local s = finger(root)
	local cam = workspace.CurrentCamera
	local own = root:FindFirstChildOfClass("UIScale")
	local high = (cam and cam.ViewportSize.Y or 1080) / (own and own.Scale or 1) / s
	windowScale.Scale = s
	window.Size = off(CFG.Window[1], math.min(CFG.Window[2], high - 2 * UI.Size.HudMargin / s))
end
notice = UI.text("Small", "", { Name = "Notice", Position = off(0, 32), Size = U(1, -100, 0, 18), TextTruncate = CUT, Visible = false, Parent = window })
local open = false
local setOpen: (boolean) -> ()
local close = UI.button("Close", function() setOpen(false) end, { AnchorPoint = V2(1, 0), Position = U(1, 0, 0, -6), Size = off(88, 44), Parent = window })
local page = UI.new("ScrollingFrame", {
	Name = "Page", BackgroundTransparency = 1, BorderSizePixel = 0, Position = off(0, 54), Size = U(1, 0, 1, -54), CanvasSize = U(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = Col.Rule, Parent = window,
})
UI.list(page, 6)
UI.new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2), Parent = page }) -- room for the edges

local order = 0
local function nextO(): number order += 1 return order end
local function prose(kind: string, words: string) UI.text(kind, words, { Size = U(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = nextO(), Parent = page }) end
-- one line: a name, a word under it, and what you can do about it
local function line(name: string, note: string?, button: string?, act: (() -> ())?, primary: boolean?): any
	local f = UI.panel({ Size = U(1, -8, 0, CFG.Line), LayoutOrder = nextO(), Parent = page }, { raised = true })
	local wide = button and -140 or -24
	UI.text("CardTitle", name, { Position = off(12, note and 7 or 16), Size = U(1, wide, 0, 20), TextTruncate = CUT, Parent = f })
	if note then UI.text("Small", note, { Position = off(12, 28), Size = U(1, wide, 0, 16), TextTruncate = CUT, Parent = f }) end
	if button and act then UI.button(button, act, { AnchorPoint = V2(1, 0.5), Position = U(1, -4, 0.5, 0), Size = off(116, 44), Parent = f }, primary and "primary" or nil) end
	return f
end
local function heading(words: string) UI.text("Eyebrow", words, { Size = U(1, -8, 0, 24), TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = nextO(), Parent = page }) end
local function percent(n: number): string
	local p = n * 100
	return (p % 1 == 0 and "%d%%" or "%.1f%%"):format(p)
end

local function others(): { Player }
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local near, out = {}, {}
	local inGroup = {}
	for _, m in ipairs(state.members) do if m.id then inGroup[m.id] = true end end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and not inGroup[p.UserId] and p:GetAttribute("CharacterName") then
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			near[p] = root ~= nil and r ~= nil and (r.Position - root.Position).Magnitude <= C.Groups.Near
			table.insert(out, p)
		end
	end
	table.sort(out, function(a, b)
		if near[a] ~= near[b] then return near[a] end
		return tostring(a:GetAttribute("CharacterName")):lower() < tostring(b:GetAttribute("CharacterName")):lower()
	end)
	return out
end

local function renderWindow()
	if not open then return end
	for _, x in ipairs(page:GetChildren()) do if x:IsA("GuiObject") then x:Destroy() end end
	order = 0
	local n, lead = #state.members, false
	for _, i in ipairs(invites) do
		line(i.name .. " asks you along", nil, "Join", function()
			table.remove(invites, table.find(invites, i) or 1)
			showCard()
			ask("accept", i.id)
		end, true)
	end
	if n > 1 then
		local going = false
		heading(("%d of %d"):format(n, state.most))
		for at, m in ipairs(state.members) do
			if mine(m) then lead, going = m.lead, m.going end
		end
		for at, m in ipairs(state.members) do
			local note = m.going and "Goes once this fight is over" or m.lead and "Leads the group" or nil
			line(mine(m) and m.name .. " (you)" or m.name, note, lead and not mine(m) and not m.going and "Remove" or nil, function() ask("remove", m.id or tostring(at)) end)
		end
		prose("Small", (state.share or 1) < 1 and ("Blows between you do %s of their damage. The bigger the group, the more they do: everything in a group of %d."):format(percent(state.share or 1), state.most)
			or "In a group this big, blows between you do all of their damage.")
		UI.button(going and "Stay after all" or "Leave the group", function() ask(going and "stay" or "leave") end, { Size = off(190, 44), LayoutOrder = nextO(), Parent = page })
	else
		prose("Lede", ("Up to %d people can travel and fight as one group. Blows between you do less, and some perk cards work only with friends beside you."):format(state.most))
	end
	if n <= 1 or lead and n < state.most then
		heading("Ask somebody along")
		local found = others()
		for _, p in ipairs(found) do line(tostring(p:GetAttribute("CharacterName")), nil, "Ask", function() ask("ask", p.UserId) end) end
		if #found == 0 then prose("Small", "Nobody else is awake in this world.") end
	elseif n > 1 and not lead then
		prose("Small", "Only the one who leads can ask people along.")
	end
	if UI.isGamepad() then UI.select(close) end
end
function setOpen(on: boolean)
	if on == open or on and (player:GetAttribute("CharacterName") == nil or UI.anyOverlay("Group")) then return end
	open = on
	notice.Visible, notice.Text = on, ""
	UI.setOverlay("Group", on)
	if on then
		gui.Enabled = true
		fit()
		renderWindow()
		dock.show()
		ask("state")
	else
		dock.hide()
		if UI.isGamepad() then UI.clearSelection() end
		task.delay(UI.dur(UI.Motion.Panel) + 0.05, function() if not open then gui.Enabled = false end end)
	end
end
_G.GroupUI = { open = function(on: any) setOpen(on ~= false) end }
-- people come and go while the window stands
Players.PlayerAdded:Connect(function(p)
	p:GetAttributeChangedSignal("CharacterName"):Connect(renderWindow)
end)
Players.PlayerRemoving:Connect(function() task.defer(renderWindow) end)
game:GetService("UserInputService").InputBegan:Connect(function(input)
	if open and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then setOpen(false) end
end)

---------------------------------------------------------------------------
-- Behind You
---------------------------------------------------------------------------
local warning = UI.text("CardTitle", "", { Name = "Warning", AnchorPoint = V2(0.5, 1), Position = U(0.5, 0, 0.68, 0), Size = off(420, 26), TextXAlignment = CENTRE, TextColor3 = Col.WineOnSurface, Visible = false, Parent = hudRoot })
UI.halo(warning)
warnScale.Parent = warning
local warned = 0
local function behind(d: any)
	local name = nil
	for _, m in ipairs(state.members) do if d.char and charOf(m) == d.char then name = m.name end end
	if d.char and not name then return end
	warned += 1
	local this = warned
	warning.Text = name and "Somebody is behind " .. name or "Somebody is behind you"
	warning.Visible = true
	local tone = C.Perks.Sight
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.Parent = tone.tone, tone.volume, tone.speed, hudGui
	s:Play()
	task.delay(CFG.Warn, function()
		s:Destroy()
		if warned == this then warning.Visible = false end
	end)
end

---------------------------------------------------------------------------
-- From the server
---------------------------------------------------------------------------
function render()
	place()
	renderHud()
	renderWindow()
end
remote.OnClientEvent:Connect(function(kind: string, d: any)
	if type(d) ~= "table" then return end
	if kind == "Group" then
		state = d
		render()
	elseif kind == "GroupAsk" then
		invited(d)
	elseif kind == "GroupSays" then
		toast(d.text)
	elseif kind == "Behind" then
		behind(d)
	end
end)
UI.InputModeChanged:Connect(function()
	place()
	showCard()
end)
UI.OverlayChanged:Connect(function() list.Visible = shown() end)
player:GetAttributeChangedSignal("CharacterName"):Connect(function()
	if player:GetAttribute("CharacterName") == nil then
		table.clear(invites)
		showCard()
		setOpen(false)
	end
	renderHud()
end)
render()
ask("state")
]=] })
table.insert(NEW, { path = 'ServerScriptService.SailingJob', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the job Sailing (sailing and diving in one): what earns its XP, its permanent perks, and the sailing cards that need the sea. The ship and dive scripts each ask one small question here.
-- Dependencies: ProgressionService (perks, cards), ProgressionConfig.Jobs.Sailing (numbers), SkillService (XP). ShipService, MusterService, DiveService and LeviathanService are looked up when needed, so a place without them still runs.
-- Public API: start, launched(ship, harbour), moored(ship, harbour), page(player), beat(ship, place), stats(player, stats, shipId), wages(player, gold), boarded(player, shipId, before), found(player, site), atSea(player, x, z),
--   still(player), depth(player), bag(player, kind, share), pearls(player, kindId), rope(player) -> ok, words, guarded(player) -> share of damage taken.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local C = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")) :: any
local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local N = C.Jobs.Sailing

local J = {}
local random = Random.new()
function J.roll(): number return random:NextNumber() end -- the tests put their own here

local has = PROG.jobPerk
local found: { [string]: any } = {}
local function service(name: string): any
	if found[name] == nil then
		local m = ServerScriptService:FindFirstChild(name)
		if not m then return nil end
		found[name] = require(m) :: any
	end
	return found[name]
end
local function shared(folder: string, name: string): any
	local f = ReplicatedStorage:FindFirstChild(folder)
	local m = f and f:FindFirstChild(name)
	return m and require(m :: ModuleScript) :: any or nil
end

---------------------------------------------------------------------------
-- XP. Nothing is paid for time: a ship at anchor teaches nobody anything.
---------------------------------------------------------------------------
local function earn(player: Player, amount: number)
	if player.Parent and amount > 0 then service("SkillService").addXP(player, "Sailing", amount) end
end
-- a beginner on a great ship learns what a beginner can: the step of the ladder a level stands on
local function step(player: Player, opens: { number }, at: number): number
	local level, top = service("SkillService").level(player, "Sailing"), 1
	for i, from in ipairs(opens) do if level >= from then top = i end end
	return math.clamp(at, 1, top)
end

-- the same class of prize pays less each time, and is whole again after a rest
local tired: { [Player]: { [string]: { n: number, at: number } } } = setmetatable({}, { __mode = "k" }) :: any
local function fresh(player: Player, what: string): number
	local mine = tired[player] or {}
	tired[player] = mine
	local t = mine[what]
	if not t or os.clock() - t.at > N.Rest then
		t = { n = 0, at = 0 }
		mine[what] = t
	end
	t.n += 1
	t.at = os.clock()
	return math.max(N.Least, N.Again ^ (t.n - 1))
end

type Hand = { player: Player, served: number, captain: boolean }
local function crewOf(ship: any): { Hand }
	local out: { Hand } = {}
	local muster = service("MusterService")
	local m = muster and muster.of(ship.id)
	for id, sailor in pairs(m and m.roll or {}) do
		local p = Players:GetPlayerByUserId(id)
		if p then table.insert(out, { player = p, served = sailor.served, captain = m.captain == id }) end
	end
	if #out == 0 and ship.owner and ship.owner.Parent then table.insert(out, { player = ship.owner, served = math.huge, captain = true }) end
	return out
end
local function tier(hull: string): number
	local config = shared("Ships", "ShipConfig")
	return config and config.hull(hull).tier or 1
end

-- put to sea from a pier; brought home to one. A voyage counts the straight way between two piers, or the way out to the furthest point when she comes back to the same one.
function J.launched(ship: any, harbour: string?)
	ship.job = { from = harbour, x = ship.state.x, z = ship.state.z, far = 0, rough = 0, n = 0, at = os.clock() }
end
function J.beat(ship: any, place: any)
	local v = ship.job
	if not v then return end
	local far = math.sqrt((ship.state.x - v.x) ^ 2 + (ship.state.z - v.z) ^ 2)
	v.far = math.max(v.far, far)
	v.rough += place.deep + (place.night and 0.5 or 0)
	v.n += 1
	if v.n % N.LookEvery == 1 then
		for _, h in ipairs(crewOf(ship)) do J.atSea(h.player, ship.state.x, ship.state.z, true) end
	end
end
function J.moored(ship: any, harbour: string?)
	local v = ship.job
	ship.job = nil -- once
	if not v then return end
	local way = harbour ~= v.from and math.sqrt((ship.state.x - v.x) ^ 2 + (ship.state.z - v.z) ^ 2) or v.far
	if way < N.VoyageFrom then return end
	local wild = 1 + N.Rough * math.min(1, v.n > 0 and v.rough / v.n or 0)
	local time = math.max(1, os.clock() - v.at)
	for _, h in ipairs(crewOf(ship)) do
		if h.captain or h.served >= N.Serve then
			earn(h.player, way * N.Voyage[step(h.player, N.Ships, tier(ship.hull))] * wild * (h.captain and 1 or math.min(1, h.served / time)))
		end
	end
end
-- a harbour or a sea that was never seen before: a page in the log
function J.page(player: Player) earn(player, N.Page) end

-- a ship taken or sunk, a leviathan brought down: everybody aboard who had a part in it, the same for each
local function prize(ship: any, kind: string, hull: string?, list: { number })
	for _, h in ipairs(crewOf(ship)) do
		if h.captain or h.served >= N.Serve then
			earn(h.player, list[step(h.player, N.Ships, hull and tier(hull) or #list)] * fresh(h.player, kind .. (hull or "")))
		end
	end
end

---------------------------------------------------------------------------
-- Ships: Trim Sails, Good Pay, Sing Them On, First Aboard, Safety Line
---------------------------------------------------------------------------
-- stats: the multipliers of a ship or her company, made new for this question
function J.stats(captain: Player, stats: { [string]: number }, shipId: number?): { [string]: number }
	if has(captain, "Trim Sails") then stats.turn = (stats.turn or 1) * N.TrimSails end
	local muster = shipId and service("MusterService")
	local m = muster and muster.of(shipId)
	for _, id in pairs(m and m.at or {}) do
		local p = Players:GetPlayerByUserId(id)
		if p and PROG.awake(p, "SingThemOn") then
			stats.dread = (stats.dread or 1) * N.SingThemOn
			break -- one voice is enough
		end
	end
	return stats
end
function J.wages(captain: Player, gold: number): number
	return has(captain, "Good Pay") and math.ceil(gold * N.GoodPay) or gold
end

local guards: { [Player]: { till: number, again: number } } = setmetatable({}, { __mode = "k" }) :: any
-- before: the ship they stood on until now, or nil out of the water or off a pier
function J.boarded(player: Player, shipId: number?, _before: number?)
	local ships, muster = service("ShipService"), service("MusterService")
	local ship = shipId and ships and ships.get(shipId)
	if not ship or ship.owner == player or not PROG.awake(player, "FirstAboard") then return end
	local m = muster and muster.of(shipId)
	if m and m.roll[player.UserId] then return end
	if not ship.owner and not ship.captain then return end -- nobody's ship
	local g, t = guards[player], os.clock()
	if g and t < g.again then return end
	guards[player] = { till = t + N.FirstAboard.time, again = t + N.FirstAboard.every }
end
function J.guarded(player: Player?): number
	local g = player and guards[player]
	return g and os.clock() < g.till and 1 - N.FirstAboard.less or 1
end

function J.rope(player: Player): (boolean, string?)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local ships, muster = service("ShipService"), service("MusterService")
	if not (char and root and ships and muster) or not char:GetAttribute("SeaSwim") then return false, "You are not overboard." end
	local deck, sim, config = shared("Ships", "ShipDeck"), shared("Ships", "ShipSim"), shared("Ships", "ShipConfig")
	local at = root.Position
	local best, near = nil, math.huge
	for _, ship in pairs(ships.world().ships) do
		local m = muster.of(ship.id)
		if (ship.owner == player or m and m.roll[player.UserId]) and not ship.damage.sinkingAt then
			local hull = config.hull(ship.hull)
			local x, _, z = sim.toShip(ship.state, at.X, at.Y, at.Z)
			local gap = math.sqrt(math.max(0, math.abs(x) - hull.beam / 2) ^ 2 + math.max(0, math.abs(z) - hull.length / 2) ^ 2)
			if gap <= N.Rope and gap < near then best, near = { ship = ship, side = x < 0 and -1 or 1, z = math.clamp(z, -hull.length * 0.35, hull.length * 0.35) }, gap end
		end
	end
	if not best then return false, "Your ship is too far." end
	local px, py, pz = deck.side(best.ship.hull, best.side, best.z)
	ships.send(player, "board", best.ship.id, px, py, pz)
	return true, nil
end

---------------------------------------------------------------------------
-- Diving: Slow Breath, Used to the Deep, Lift Bag, Pearl Hand
---------------------------------------------------------------------------
-- how fast still lungs use their air, as a share of the usual; how much less the deep presses
function J.still(player: Player): number? return has(player, "Slow Breath") and 1 / N.SlowBreath or nil end
function J.depth(player: Player): number return PROG.awake(player, "UsedToTheDeep") and 1 / N.UsedToTheDeep or 1 end

-- true: this find goes up by itself. kind: DiveSites.Kinds row; share: how full the pack is, 0 to 1
function J.bag(player: Player, kind: any, share: number?): boolean
	if not has(player, "Lift Bag") then return false end
	local items = shared("Diving", "DiveItems")
	local weight, floats = 0, true
	for _, i in ipairs(kind.items) do
		floats = floats and items and items.Finds[i[1]] == true
		local def = items and items.Items[i[1]]
		weight += (def and def.weight or 0) * (i[2] + i[3]) / 2 * (i[4] or 1)
	end
	-- a pack without room: only if nothing of it has to go into the pack, or it would be lost
	if (share or 0) >= N.LiftBag.full then return floats end
	return weight >= N.LiftBag.weight
end
function J.pearls(player: Player, kindId: string): { any }?
	local pearl = N.PearlHand.shells[kindId]
	if pearl and has(player, "Pearl Hand") and J.roll() < N.PearlHand.chance then return { { pearl, 1, 1, 1 } } end
	return nil
end
-- something was taken from the sea floor
function J.found(player: Player, site: any)
	local config = shared("Diving", "DiveConfig")
	local band = 1
	for i, b in ipairs(config and config.Bands or {}) do if -site.floor >= b.from then band = i end end
	earn(player, N.Finds[step(player, N.Depths, band)])
end

---------------------------------------------------------------------------
-- Wreck Rights (once a day the richest wreck of these waters), Where It Sank (wrecks near the ship). JobPerkClient draws the mark.
---------------------------------------------------------------------------
local function wreck(site: any): boolean
	for _, f in ipairs(site.finds) do if N.Wrecks[f.kind] then return true end end
	return false
end
-- gold still lying there
local function worth(site: any): number
	local sites, items, dive = shared("Diving", "DiveSites"), shared("Diving", "DiveItems"), service("DiveService")
	local gold = 0
	for i, f in ipairs(site.finds) do
		if not (dive and dive.spent and dive.spent[site.id .. ":" .. i]) then
			for _, it in ipairs(sites.Kinds[f.kind].items) do gold += (items.Value[it[1]] or 0) * (it[2] + it[3]) / 2 * (it[4] or 1) end
		end
	end
	return gold
end
local function mark(player: Player, site: any?, name: string)
	local at = site and Vector3.new(site.x, site.floor, site.z) or nil
	if player:GetAttribute(name) ~= at then
		player:SetAttribute(name .. "Name", site and site.name or nil)
		player:SetAttribute(name, at)
	end
end
local looked: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
function J.atSea(player: Player, x: number, z: number, aboard: boolean?)
	local t = os.clock()
	if not aboard and t < (looked[player] or 0) then return end
	looked[player] = t + N.Look
	local sites = shared("Diving", "DiveSites")
	if not sites then return end
	if PROG.daily(player, "Wreck Rights") then
		local sea = shared("Diving", "InnerWater") or nil
		local region = sea and (sea.region(x, z)) or nil
		local best, most = nil, 0
		for _, s in ipairs(sites.Sites) do
			if s.region == region and wreck(s) then
				local gold = worth(s)
				if gold > most then best, most = s, gold end
			end
		end
		if best then -- a sea without one doesn't use up the day
			PROG.daily(player, "Wreck Rights", true)
			mark(player, best, "RichWreck")
		end
	end
	if aboard then
		local best, near = nil, N.WhereItSank
		if PROG.awake(player, "WhereItSank") then
			for _, s in ipairs(sites.Sites) do
				local gap = math.sqrt((s.x - x) ^ 2 + (s.z - z) ^ 2)
				if gap <= near and wreck(s) then best, near = s, gap end
			end
		end
		mark(player, best, "NearWreck")
	end
end

---------------------------------------------------------------------------
-- GameServer may start the ship scripts more than once: this listens once.
---------------------------------------------------------------------------
local started = false
function J.start()
	if started then return end
	started = true
	local ships, beasts = service("ShipService"), service("LeviathanService")
	if ships and ships.Sunk then
		ships.Sunk:Connect(function(_, hull, _, _, by)
			local ship = by and ships.get(by)
			if ship then prize(ship, "Ship ", hull, N.Sunk) end
		end)
	end
	if beasts and beasts.Slain then
		beasts.Slain:Connect(function(record)
			local captain = record.captain
			local id = captain and ships and ships.riderAt(captain)
			local ship = id and ships.get(id)
			if ship then prize(ship, "Beast " .. tostring(record.kind), nil, N.Beast)
			elseif captain then earn(captain, N.Beast[step(captain, N.Ships, #N.Beast)] * fresh(captain, "Beast " .. tostring(record.kind))) end
		end)
	end
end

return J
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.JobPerkClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: quiet marks with the way in studs: Follow the Vein (the next vein of the same ore), Wreck Rights and Where It Sank (wrecks). Cosmetic; the server chose the place.
-- Dependencies: player attributes NextVein (Vector3) and NextVeinOre (JobPerkService), RichWreck and NearWreck with their Name (SailingJob), ProgressionConfig.Jobs.Perks, CraftConfig (the ore's name), ElysiumUI.
-- Public API: none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer :: Player
local Jobs = (require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")) :: any).Jobs
local N, S = Jobs.Perks, Jobs.Sailing
local Ores = (require(ReplicatedStorage:WaitForChild("Craft"):WaitForChild("CraftConfig")) :: any).Ores
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local EVERY = 0.25 -- seconds between two looks at how far it still is

type Mark = { anchor: Part?, turn: number }

-- attr: a player attribute with the place; word: what it says; near, lasts: studs at which it goes, seconds it stays
local function follow(attr: string, word: () -> string, near: number, lasts: number)
	local m: Mark = { anchor = nil, turn = 0 }
	local function clear()
		m.turn += 1
		if m.anchor then m.anchor:Destroy() end
		m.anchor = nil
	end
	local function show()
		clear()
		local at = player:GetAttribute(attr)
		if typeof(at) ~= "Vector3" then return end
		local mine, name = m.turn, word()
		local part = Instance.new("Part")
		part.Name = attr .. "Mark"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = true, false, false, false, 1
		part.Size, part.Position, part.Parent = Vector3.one, at, workspace
		m.anchor = part
		local board = UI.new("BillboardGui", { Size = UDim2.fromOffset(200, 44), StudsOffsetWorldSpace = Vector3.new(0, 4, 0), AlwaysOnTop = true, LightInfluence = 0, Parent = part })
		local label = UI.text("Small", "", { Size = UDim2.fromScale(1, 0.6), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.Ink, Parent = board })
		local stem = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(9, 9), Rotation = 45, BackgroundTransparency = 1, Parent = board })
		UI.stroke(stem, UI.Color.Ink, 1.5)
		task.spawn(function()
			local ends = os.clock() + lasts
			while m.turn == mine and os.clock() < ends do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local far = root and (root.Position - at).Magnitude
				if far and far <= near then break end
				label.Text = far and ("%s, %d studs"):format(name, math.floor(far + 0.5)) or ""
				task.wait(EVERY)
			end
			if m.turn == mine then clear() end
		end)
	end
	player:GetAttributeChangedSignal(attr):Connect(show)
	player.CharacterRemoving:Connect(clear)
	show()
end

follow("NextVein", function()
	local ore = Ores[player:GetAttribute("NextVeinOre")]
	return ore and ore.name or "Vein"
end, N.VeinNear, N.VeinShown)
for _, attr in ipairs({ "RichWreck", "NearWreck" }) do
	follow(attr, function() return tostring(player:GetAttribute(attr .. "Name") or "Wreck") end, S.MarkNear, attr == "RichWreck" and S.MarkFor or math.huge)
end
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.CardKeyClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: the perk cards you use yourself: one key, and their tiles beside the abilities. Tap the key to use the chosen card, hold it to step to the next one. The server decides everything.
-- Dependencies: CardDeeds through ReplicatedStorage.AbilityRemote ("card", id, aim); ProgressionKit, ProgressionArt, PerkDeck, ProgressionConfig.Perks.Keyed; player attributes Card<id> (ProgressionService), CD_<id> (AbilityService), Left_<id> (CardDeeds).
-- Public API: none.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer :: Player
local Folder = ReplicatedStorage:WaitForChild("Progression")
local C = require(Folder:WaitForChild("ProgressionConfig")) :: any
local Deck = require(Folder:WaitForChild("PerkDeck")) :: any
local Kit = require(Folder:WaitForChild("ProgressionKit")) :: any
local Art = require(Folder:WaitForChild("ProgressionArt")) :: any
local remote = ReplicatedStorage:WaitForChild("AbilityRemote") :: RemoteEvent
local UI = Kit.UI
local Col = UI.Color
local KEYED = C.Perks.Keyed

local CFG = {
	Tile = 40, TouchTile = 88, Gap = 6, Bottom = 176, TouchBottom = 218, -- pixels at 1080p: a smaller row above the abilities
	Order = 6, Hold = 0.25, -- seconds of holding that mean "the next card"
	Priority = Enum.ContextActionPriority.High.Value - 50,
}

local order: { string } = {} -- every card with a key, in the deck's order
for _, card in ipairs(Deck.List) do if KEYED[card.id] then table.insert(order, card.id) end end

local hudRoot, hudGui = UI.screen("CardKeyHUD", CFG.Order)
local bar = UI.new("Frame", { Name = "Cards", AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1, Parent = hudRoot })
UI.list(bar, CFG.Gap, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
local label = UI.text("Small", "", { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(260, 18), TextXAlignment = Enum.TextXAlignment.Center, Parent = hudRoot })
UI.halo(label)

type Tile = { button: any, shade: any, count: any, stroke: any }
local tiles: { [string]: Tile } = {}
local mine: { string } = {}
local chosen: string? = nil

local function left(id: string): number
	local at = player:GetAttribute("CD_" .. id)
	return typeof(at) == "number" and at - workspace:GetServerTimeNow() or 0
end
local function free(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0 and player:GetAttribute("CharacterName") ~= nil and not UI.anyOverlay("SkillsHUD")
end
local function use(id: string?)
	if not id or not free() or left(id) > 0 then return end
	local cam = workspace.CurrentCamera
	remote:FireServer("card", id, cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1))
end
local function choose(id: string?)
	chosen = id
	label.Text = id and Deck.ById[id].name or ""
end
local function nextOne()
	if #mine > 0 then choose(mine[(table.find(mine, chosen or "") or 0) % #mine + 1]) end
end

local function refresh()
	hudGui.Enabled = #mine > 0 and player.Character ~= nil and player:GetAttribute("CharacterName") ~= nil and not UI.anyOverlay("SkillsHUD")
end
-- The key is also the one that opens Roblox's list of players. It stays in the Esc menu; only while you have such a card the key is the card's.
local listOff = false
local function playerList()
	local off = #mine > 0
	if off == listOff then return end
	local ok = pcall(function()
		if off and not StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList) then return end
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not off)
		listOff = off
	end)
	if not ok then listOff = false end
end
local function build()
	for id, t in pairs(tiles) do
		t.button:Destroy()
		tiles[id] = nil
	end
	table.clear(mine)
	for _, id in ipairs(order) do if player:GetAttribute("Card" .. id) then table.insert(mine, id) end end
	local touch = UI.isTouch()
	local size = touch and CFG.TouchTile or CFG.Tile
	for i, id in ipairs(mine) do
		local b = UI.new("TextButton", { Name = id, LayoutOrder = i, Text = "", AutoButtonColor = false, Selectable = false, Active = touch, Size = UDim2.fromOffset(size, size), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = bar })
		local stroke = UI.stroke(b, Col.Rule)
		Kit.picture(Art.card(Deck.ById[id]), { Size = UDim2.fromScale(1, 1), Parent = b })
		local shade = UI.new("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Col.Bg, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 2, Parent = b })
		local count = UI.text("Number", "", { TextSize = 18, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 4, Parent = b })
		UI.halo(count)
		if touch then b.Activated:Connect(function() choose(id) use(id) end) end
		tiles[id] = { button = b, shade = shade, count = count, stroke = stroke }
	end
	local bottom = touch and CFG.TouchBottom or CFG.Bottom
	bar.Size, bar.Position = UDim2.fromOffset(#mine * (size + CFG.Gap), size), UDim2.new(0.5, 0, 1, -bottom)
	label.Position, label.Visible = UDim2.new(0.5, 0, 1, -bottom - size - 2), not touch
	if not (chosen and table.find(mine, chosen)) then choose(mine[1]) end
	if chosen and not touch then UI.keycap("Tab", { Position = UDim2.fromOffset(-34, 12), Size = UDim2.fromOffset(30, 16), TextSize = 10, Parent = tiles[mine[1]].button }) end
	playerList()
	refresh()
end

local function put(o: any, name: string, v: any) if o[name] ~= v then o[name] = v end end -- a resting row writes nothing
local function paint()
	for id, t in pairs(tiles) do
		local wait, n = left(id), player:GetAttribute("Left_" .. id)
		put(t.shade, "Size", UDim2.fromScale(1, wait > 0 and math.clamp(wait / math.max(0.1, KEYED[id].wait), 0, 1) or 0))
		local words = wait >= 1 and tostring(math.ceil(wait)) or wait <= 0 and n ~= nil and tostring(n) or ""
		if t.count.Text ~= words then t.count.Text = words end
		put(t.stroke, "Color", id == chosen and Col.Ink or Col.Rule)
	end
end

---------------------------------------------------------------------------
-- The key: a tap uses, holding steps on
---------------------------------------------------------------------------
local down: number? = nil
local function pressed()
	local at = os.clock()
	down = at
	task.delay(CFG.Hold, function()
		while down == at do
			nextOne()
			task.wait(CFG.Hold * 2)
		end
	end)
end
local function released()
	local at = down
	down = nil
	if at and os.clock() - at < CFG.Hold then use(chosen) end
end
ContextActionService:BindActionAtPriority("CardKey", function(_, state: Enum.UserInputState): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		released()
		return Enum.ContextActionResult.Pass
	end
	if #mine == 0 or not free() then return Enum.ContextActionResult.Pass end
	pressed()
	return Enum.ContextActionResult.Sink
end, false, CFG.Priority, (Enum.KeyCode :: any)[C.Perks.Key])
ContextActionService:BindActionAtPriority("CardPad", function(_, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin or #mine == 0 or not free() or not UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2) then return Enum.ContextActionResult.Pass end
	if input.KeyCode == (Enum.KeyCode :: any)[C.Perks.Pad] then use(chosen) else nextOne() end
	return Enum.ContextActionResult.Sink
end, false, CFG.Priority + 5, (Enum.KeyCode :: any)[C.Perks.Pad], (Enum.KeyCode :: any)[C.Perks.PadNext])
UserInputService.WindowFocusReleased:Connect(function() down = nil end)

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
local waiting = false
local function later() -- several cards change at once when a character starts
	if waiting then return end
	waiting = true
	task.defer(function()
		waiting = false
		build()
	end)
end
for _, id in ipairs(order) do player:GetAttributeChangedSignal("Card" .. id):Connect(later) end
player:GetAttributeChangedSignal("CharacterName"):Connect(refresh)
player.CharacterAdded:Connect(refresh)
UI.OverlayChanged:Connect(refresh)
UI.InputModeChanged:Connect(later)
build()
RunService.RenderStepped:Connect(function() if hudGui.Enabled then paint() end end)
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.CombatServer', hunks = { { [=[
	if not a or f.state ~= "windup" or a.kind ~= "light" or a.simple then return end
]=], [=[
	if not a or f.state ~= "windup" or a.kind ~= "light" and not card("feintable", false, f, a) or a.simple then return end -- [ElysiumDeeds]
]=] }, { [=[
		if f.heavyHeld and (t - a.chargeT0) * FPS < a.move.charge.max then return end
]=], [=[
		if f.heavyHeld and (t - a.chargeT0) * FPS < a.move.charge.max + card("chargeMore", 0, f) then return end -- [ElysiumDeeds]
]=] }, { [=[
	if t < f.dodgeReadyAt or not card("canDodge", true, f) then return false end -- [ElysiumCards]
]=], [=[
	if t < f.dodgeReadyAt or not card("canDodge", true, f) then return false end -- [ElysiumCards]
	if f.atk and f.atk.charging and card("turnWith", false, f, f.root.CFrame.LookVector * fwd + f.root.CFrame.RightVector * side, ACFG.Dash.Kinds.roll.cost) then -- [ElysiumDeeds] the raised blow stays raised
		f.dodgeReadyAt = t + ACFG.Dash.Cooldown
		return true
	end
]=] }, { [=[
	local kind = dashKind(f, fwd, side)
]=], [=[
	local kind = dashKind(f, fwd, side)
	kind = card("dashKind", kind, f, kind) -- [ElysiumDeeds]
]=] }, { [=[
	f.dash = { kind = kind, def = def, t0 = t, dir = dir, from = f.root.Position, bumped = {} }
]=], [=[
	f.dash = { kind = kind, def = def, t0 = t, dir = dir, from = f.root.Position, bumped = {} }
	card("dashed", nil, f) -- [ElysiumDeeds]
]=] }, { [=[
		card("drop", false, f) -- [ElysiumAbilities]
		blockStart(f)
]=], [=[
		card("drop", false, f) -- [ElysiumAbilities]
		if card("guardKey", false, f) then return end -- [ElysiumDeeds] the key struck with the hilt
		blockStart(f)
]=] }, { [=[
	if f.weapon == name then return true end
]=], [=[
	if f.weapon == name then return true end
	if not card("canHold", true, f, name) then return false end -- [ElysiumDeeds]
]=] }, { [=[
	amount = skillsCall(SKILLS.outgoing, amount, attacker, target, amount, atk)
]=], [=[
	amount = skillsCall(SKILLS.outgoing, amount, attacker, target, amount, atk)
	if attacker and attacker ~= target then amount *= card("groupShare", 1, target, attacker) end -- [ElysiumGroups]
]=] }, { [=[
	if target.state == "downed" then
		if lk == "Heavy" then
]=], [=[
	if target.state == "downed" then
		if lk == "Heavy" and not card("gentle", false, target, attacker) then -- [ElysiumGroups]
]=] }, { [=[
		elseif a.react then -- [ElysiumAbilities]]=], [=[
		elseif card("gentle", false, target, attacker) then -- [ElysiumGroups] a blow of a friend
			stun(target, ACFG.React.Flinch, "Stunned", "flinch", dir)
		elseif a.react then -- [ElysiumAbilities]]=] }, { [=[
			if damagePoise(target, atk.Poise * ACFG.React.ArmorPoise) then
]=], [=[
			if damagePoise(target, atk.Poise * ACFG.React.ArmorPoise * card("groupShare", 1, target, attacker)) then -- [ElysiumGroups]
]=] }, { [=[
		target.resolve = math.max(0, target.resolve - atk.Poise * B.StaminaPerPoise)
]=], [=[
		target.resolve = math.max(0, target.resolve - atk.Poise * B.StaminaPerPoise * card("groupShare", 1, target, attacker)) -- [ElysiumGroups]
]=] }, { [=[
			if not d.bumped[target] and canHit(f, target) and target.state ~= "knockdown"]=], [=[
			if not d.bumped[target] and canHit(f, target) and not card("gentle", false, target, f) and target.state ~= "knockdown"]=] }, { [=[
CFG.PoiseRegen * (char:GetAttribute("PoiseRegenMul") or 1) * dt]=], [=[
CFG.PoiseRegen * (char:GetAttribute("PoiseRegenMul") or 1) * card("poiseRegen", 1, f) * dt]=] }, { [=[
		foe = function(f, g) return canHit(f, g) and ]=], [=[
		foe = function(f, g) return canHit(f, g) and not card("gentle", false, g, f) and ]=] }, { [=[
		of = function(char) return fighters[char] end,
]=], [=[
		of = function(char) return fighters[char] end,
		-- [ElysiumDeeds] a weapon in the hand, a shield gone for a while, the numbers of the heavy blow
		hold = function(f, name) equip(f, name) end,
		shield = function(f, on)
			local off = f.char:FindFirstChild("OffHandWeapon")
			if on then giveWeapon(f.char, f.weapon) elseif off then off:Destroy() end
		end,
		heavy = function(f)
			local set, wdef = movesetOf(f), styledWeapon(f)
			local move = set and wdef and MOVESETS.move(set, "Heavy", 1)
			return move and MOVESETS.attackOf(wdef, move)
		end,
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.MenuClient', hunks = { { [=[
{ "Journal", "journal" }, { "Characters", "tomenu" }]=], [=[
{ "Journal", "journal" }, { "Group", "group" }, { "Characters", "tomenu" }]=] }, { [=[
			elseif e[2] == "tomenu" then
]=], [=[
			elseif e[2] == "group" then -- [ElysiumGroups]
				closeMenu()
				if _G.GroupUI then task.delay(0.2, _G.GroupUI.open, true) end
			elseif e[2] == "tomenu" then
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.MenuMouse', hunks = { { [=[
"LoreHUD", "LoreMenus",
]=], [=[
"LoreHUD", "LoreMenus",
	"ElysiumGroup", -- [ElysiumGroups]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
(t - p.holdT0) * FPS >= clip.charge.max) then
]=], [=[
(t - p.holdT0) * FPS >= clip.charge.max + (r.char:GetAttribute("ChargeMore") or 0)) then -- [ElysiumDeeds]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
	if char:GetAttribute("CarrySlow") ~= slow then char:SetAttribute("CarrySlow", slow) end
]=], [=[
	if char:GetAttribute("CarrySlow") ~= slow then char:SetAttribute("CarrySlow", slow) end
	char:SetAttribute("Load", math.floor(load / math.max(1, capacity) * 100) / 100) -- [ElysiumDeeds]
]=] }, { [=[
hum.Health = math.min(hum.MaxHealth, hum.Health + use.heal)
]=], [=[
if not CARDS.medicine(char, use.heal, function(n) if hum.Health > 0 then hum.Health = math.min(hum.MaxHealth, hum.Health + n) end end) then hum.Health = math.min(hum.MaxHealth, hum.Health + use.heal) end -- [ElysiumDeeds]
]=] }, { [=[
hum.Health = math.min(hum.MaxHealth, hum.Health + per)
]=], [=[
if not CARDS.medicine(char, per, function(n) if hum.Health > 0 then hum.Health = math.min(hum.MaxHealth, hum.Health + n) end end) then hum.Health = math.min(hum.MaxHealth, hum.Health + per) end -- [ElysiumDeeds]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
		{ text = "Journal: quests and standing",]=], [=[
		{ text = "Your group: ask people in, leave", kb = { "Menu, then Group" }, pad = { "Menu, then Group" } }, -- [ElysiumGroups]
		{ text = "An invitation into a group: yes, no", kb = { K.Y, K.N }, pad = { "Menu, then Group" } },
		{ text = "Journal: quests and standing",]=] }, { [=[
		{ text = "The ability in your support slot; while it is empty,]=], [=[
		{ text = "The cards you use yourself: tap for the chosen one, hold for the next (gamepad: with LT)", kb = { K.Tab }, pad = { K.ButtonY, K.DPadRight } }, -- [ElysiumDeeds]
		{ text = "The ability in your support slot; while it is empty,]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.SkillConfig', hunks = { { [=[
	Order = { "Hunting", "Alchemy" },]=], [=[
	Order = { "Hunting", "Alchemy", "Sailing" },]=] }, { [=[
Alchemy = "Alchemy" },]=], [=[
Alchemy = "Alchemy", Sailing = "Sailing" },]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.CompanyService', hunks = { { [=[
local MusterService = require(ServerScriptService:WaitForChild("MusterService")) :: any
]=], [=[
local MusterService = require(ServerScriptService:WaitForChild("MusterService")) :: any
local SAILING = require(ServerScriptService:WaitForChild("SailingJob")) :: any -- [ElysiumJobPerks]
]=] }, { [=[
	stats.oil = (stats.oil or 1) * (boons.oil or 1)
	return stats
]=], [=[
	stats.oil = (stats.oil or 1) * (boons.oil or 1)
	return SAILING.stats(player, stats, afloat[player]) -- [ElysiumJobPerks]
]=] }, { [=[
wages = Company.wages(c), prayed = 0,]=], [=[
wages = SAILING.wages(player, Company.wages(c)), prayed = 0, -- [ElysiumJobPerks]]=] }, { [=[
wages = Company.wages(c), prayed = math.max]=], [=[
wages = SAILING.wages(player, Company.wages(c)), prayed = math.max]=] }, { [=[
	local wages, bank = Company.wages(c), craft()
]=], [=[
	local wages, bank = SAILING.wages(player, Company.wages(c)), craft() -- [ElysiumJobPerks]
]=] }, { [=[
		owner = player, stats = Company.stats(c), hp]=], [=[
		owner = player, stats = SAILING.stats(player, Company.stats(c)), hp]=] }, { [=[
	afloat[player], captains[ship.id], ship.book = ship.id, player, c
	c.away = 0
]=], [=[
	afloat[player], captains[ship.id], ship.book = ship.id, player, c
	SAILING.launched(ship, place.harbour) -- [ElysiumJobPerks]
	c.away = 0
]=] }, { [=[
	settle(player, c, ship)
	ShipService.remove]=], [=[
	SAILING.moored(ship, place.harbour) -- [ElysiumJobPerks]
	settle(player, c, ship)
	ShipService.remove]=] }, { [=[
			mendBeat(player, c, ship, dt)
]=], [=[
			mendBeat(player, c, ship, dt)
			SAILING.beat(ship, place) -- [ElysiumJobPerks]
]=] }, { [=[
"You have not sailed these waters before.")
]=], [=[
"You have not sailed these waters before.")
				SAILING.page(player) -- [ElysiumJobPerks]
]=] }, { [=[
"A new page in the log.")
]=], [=[
"A new page in the log.")
				SAILING.page(player) -- [ElysiumJobPerks]
]=] }, { [=[
	local paid, short = pay(player, cost)
	if not paid then
		return false, short
]=], [=[
	if what == "hands" then cost.gold = SAILING.wages(player, cost.gold) end -- [ElysiumJobPerks]
	local paid, short = pay(player, cost)
	if not paid then
		return false, short
]=] }, { [=[
what == "choose") then
		ShipService.world():refit(ship.id, Company.stats(c),]=], [=[
what == "choose") then
		ShipService.world():refit(ship.id, SAILING.stats(player, Company.stats(c)),]=] }, { [=[
	local ship = shipOf(player)
	if ship then
		ShipService.world():refit(ship.id, Company.stats(c),]=], [=[
	local ship = shipOf(player)
	if ship then
		ShipService.world():refit(ship.id, SAILING.stats(player, Company.stats(c)),]=] }, { [=[
	watchShips()
	watchBeasts()
]=], [=[
	watchShips()
	watchBeasts()
	SAILING.start() -- [ElysiumJobPerks]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.MusterService', hunks = { { [=[
function on.rider(player: Player, shipId: number?, before: number?)
]=], [=[
function on.rider(player: Player, shipId: number?, before: number?)
	require(ServerScriptService:WaitForChild("SailingJob")).boarded(player, shipId, before) -- [ElysiumJobPerks]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Ships.CompanyClient', hunks = { { [=[
	return Company.quote(view.c, what, args, view.place.harbour, view.place)
]=], [=[
	local cost, why = Company.quote(view.c, what, args, view.place.harbour, view.place)
	if cost and what == "hands" then cost.gold = hire(cost.gold) end
	return cost, why
]=] }, { [=[
local function quote(what: string, args: any): (any, string?)
]=], [=[
-- [ElysiumJobPerks] Good Pay: the server asks the same price
local function hire(gold: number): number
	local share = game:GetService("Players").LocalPlayer:GetAttribute("GoodPay")
	return share and math.ceil(gold * share) or gold
end

local function quote(what: string, args: any): (any, string?)
]=] }, { [=[
("Hire one  ·  %d g"):format(each)]=], [=[
("Hire one  ·  %d g"):format(hire(each))]=] }, { [=[
("Hire %d  ·  %d g"):format(all, all * each)]=], [=[
("Hire %d  ·  %d g"):format(all, hire(all * each))]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.DiveService', hunks = { { [=[
local Items = require(set:WaitForChild("DiveItems")) :: any
]=], [=[
local Items = require(set:WaitForChild("DiveItems")) :: any
local job = game:GetService("ServerScriptService"):FindFirstChild("SailingJob") -- [ElysiumJobPerks]
local SAILING = if job then require(job) :: any else setmetatable({}, { __index = function() return function() return nil end end }) :: any
]=] }, { [=[
local lifts: { Lift } = {}
]=], [=[
local lifts: { Lift } = {}
Service.spent = spent -- [ElysiumJobPerks] what the wrecks still hold
local raise: (Diver, string, number) -> ()
]=] }, { [=[
	made.rules.breath = Rules.full(made.rules)
]=], [=[
	made.rules.still = SAILING.still(player) -- [ElysiumJobPerks]
	made.rules.breath = Rules.full(made.rules)
]=] }, { [=[
gives.cold or 1, gives.press or 1
]=], [=[
gives.cold or 1, (gives.press or 1) * (SAILING.depth(player) or 1) -- [ElysiumJobPerks]
	d.rules.still = SAILING.still(player)
	SAILING.atSea(player, d.root.Position.X, d.root.Position.Z)
]=] }, { [=[
			lungs = s.lungs,
]=], [=[
			lungs = s.lungs, still = s.still,
]=] }, { [=[
	a.finds[index] = nil -- claimed before anything can yield: nobody gets it twice
	if not hand(player, kind.items) then
]=], [=[
	a.finds[index] = nil -- claimed before anything can yield: nobody gets it twice
	-- [ElysiumJobPerks] Lift Bag: what is heavy goes up by itself, the rest into the pack
	local sent = #lifts < LIFT.Most and d.under and SAILING.bag(player, kind, d.char:GetAttribute("CarryShare"))
	if sent then
		for _, item in kind.items do
			if rng:NextNumber() <= (item[4] or 1) then
				local count = rng:NextInteger(item[2], item[3])
				if count > 0 and Items.Finds[item[1]] and #lifts < LIFT.Most then
					raise(d, item[1], count)
				elseif count > 0 then
					hand(player, { { item[1], count, count, 1 } })
				end
			end
		end
	end
	local pearls = SAILING.pearls(player, kindId)
	if not sent and not hand(player, kind.items) then
]=] }, { [=[
	model:Destroy()
	spent[a.site.id]=], [=[
	if pearls then hand(player, pearls) end
	SAILING.found(player, a.site) -- [ElysiumJobPerks]
	model:Destroy()
	spent[a.site.id]=] }, { [=[
local function liftUp(player: Player, d: Diver): (boolean, string?)
]=], [=[
-- [ElysiumJobPerks] ties a bladder to something and lets go
function raise(d: Diver, id: string, count: number)
	local p, now = d.root.Position, SeaClock.now()
	local part = plain(Vector3.new(2.4, 2.4, 2.4), CFrame.new(p), Theme.Dive.Bladder, "Ball", folder)
	part.Name = "DiveLift"
	local l: Lift = { part = part, x = p.X, z = p.Z, y0 = p.Y, t0 = now, id = id, count = count }
	part:SetAttribute("Y0", p.Y)
	part:SetAttribute("T0", now)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Take", ("%s x%d"):format(Items.Items[id].name, count)
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = Config.Finds.Hold, LIFT.Reach, false
	prompt.Parent = part
	prompt.Triggered:Connect(function(who) -- goes with the part
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if l.count <= 0 or not root or ((root :: BasePart).Position - part.Position).Magnitude > LIFT.Reach + 8 then
			return
		end
		local had = l.count
		l.count = 0
		local left = hook("GiveItem", who, id, had)
		l.count = if type(left) == "number" then left else had
		if l.count <= 0 then
			endLift(l)
		end
	end)
	table.insert(lifts, l)
end

local function liftUp(player: Player, d: Diver): (boolean, string?)
]=] }, { [=[
	local p, now = d.root.Position, SeaClock.now()
	local part = plain(Vector3.new(2.4, 2.4, 2.4), CFrame.new(p), Theme.Dive.Bladder, "Ball", folder)
	part.Name = "DiveLift"
	local l: Lift = { part = part, x = p.X, z = p.Z, y0 = p.Y, t0 = now, id = id, count = count }
	part:SetAttribute("Y0", p.Y)
	part:SetAttribute("T0", now)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Take", ("%s x%d"):format(Items.Items[id].name, count)
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = Config.Finds.Hold, LIFT.Reach, false
	prompt.Parent = part
	prompt.Triggered:Connect(function(who) -- goes with the part
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if l.count <= 0 or not root or ((root :: BasePart).Position - part.Position).Magnitude > LIFT.Reach + 8 then
			return
		end
		local had = l.count
		l.count = 0
		local left = hook("GiveItem", who, id, had)
		l.count = if type(left) == "number" then left else had
		if l.count <= 0 then
			endLift(l)
		end
	end)
	table.insert(lifts, l)
	return true, nil
end
]=], [=[
	raise(d, id, count)
	return true, nil
end
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Diving.DiveRules', hunks = { { [=[
	lungs: number?, --]=], [=[
	still: number?, -- [ElysiumJobPerks] a perk makes still lungs use less
	lungs: number?, --]=] }, { [=[
elseif env.effort >= 1 then B.Swim else B.Idle
]=], [=[
elseif env.effort >= 1 then B.Swim else B.Idle * (s.still or 1) -- [ElysiumJobPerks]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Diving.DiveClient', hunks = { { [=[
		rules.hardy = a.hardy -- [ElysiumCards]
]=], [=[
		rules.hardy = a.hardy -- [ElysiumCards]
		rules.still = a.still -- [ElysiumJobPerks]
]=] }, { [=[
	env.armour = tonumber(char:GetAttribute("GearArmor")) or 0
]=], [=[
	env.armour = player:GetAttribute("CardSwimInIron") and 0 or tonumber(char:GetAttribute("GearArmor")) or 0 -- [ElysiumJobPerks]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Diving.DiveLook', hunks = { { [=[
	Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = fog, from, sight
]=], [=[
	sight *= game:GetService("Players").LocalPlayer:GetAttribute("SharpGlass") or 1 -- [ElysiumJobPerks]
	Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = fog, from, sight
]=] } }, either = {  } })
local WAS = {  }

-- What a hunk adds beside its anchor. Other threads write between the two, so a piece is known by itself and not by its neighbour.
local MARK = "this set has no mark"
local function own(a, r)
	local piece = r
	if #r > #a and r:sub(1, #a) == a then piece = r:sub(#a + 1) elseif #r > #a and r:sub(-#a) == a then piece = r:sub(1, #r - #a) end
	return string.find(piece, MARK, 1, true) and piece or r
end
-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for _, w in ipairs(WAS) do -- an earlier install of this set: its old lines first
		local at = w[1] == p.path and not string.find(src, w[3], 1, true) and string.find(src, w[2], 1, true)
		if at then
			src = src:sub(1, at - 1) .. w[3] .. src:sub(at + #w[2])
			applied += 1
		end
	end
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		local piece = own(a, r)
		local there = string.find(src, piece, 1, true)
		while there do -- earlier installs wrote the same piece again when another thread's lines had come between: one stays
			local again = string.find(src, piece, there + #piece, true)
			if not again then break end
			src = src:sub(1, again - 1) .. src:sub(again + #piece)
			applied += 1
		end
		if not there then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	for i, alts in ipairs(p.either) do
		local there, fits = false, nil
		for _, h in ipairs(alts) do
			if string.find(src, h[2], 1, true) then there = true end
			if string.find(src, h[1], 1, true) then fits = fits or h end
		end
		if not there then
			assert(fits, ("choice %d not found in %s"):format(i, p.path))
			local at = string.find(src, fits[1], 1, true)
			src = src:sub(1, at - 1) .. fits[2] .. src:sub(at + #fits[1])
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("Card deedsInstallBackup") or Instance.new("Folder")
backup.Name = "Card deedsInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("Card deedsInstallReport") or Instance.new("StringValue")
rv.Name = "Card deedsInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[Card deedsInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


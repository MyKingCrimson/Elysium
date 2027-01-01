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

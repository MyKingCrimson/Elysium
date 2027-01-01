-- Elysium: Abilities installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[AbilitiesInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ServerScriptService.CardEffects', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what the perk cards do in a fight. CombatServer tells what happens, this module answers with numbers and pushes; it never touches a swing's timing.
-- Dependencies: ProgressionService (which cards a player has awake), Skills.SkillConfig (weapon classes).
-- Public API: bind, has, rise, hold, tearFree, spawned, swing, charged, damage, poise, stunFor, armored, parryFrames, canBlock, canSprint, canDodge, dodgeCost, feintCost, feinted, dodged, parried, blocked, hit, guardBroken, beaten, deadly, drew, stance, speed, blockSpeed, pushMul, regen, tick;
--   for other scripts: touched, swapped, unshaken (bandages), steady (work), spared (death), breaks, healed, stubborn (limbs), skinTime, cowed (hunting), begins, answered, bled (spells); what only one player sees goes through tell (CardClient).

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
function M.tell(f: Fighter, kind: string, data: Dict)
	if f.player then wire():FireClient(f.player, kind, data) end
end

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
	if f.hum.Health > 0 then f.hum.Health = math.min(f.hum.MaxHealth, f.hum.Health + amount * (f.char:GetAttribute("SkillHealMul") or 1)) end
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
	return not (scar and scar > FX.now() and has(f, "ScarTissue") and M.roll() < N.ScarTissue.chance)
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
		if group == "Blood" and has(f, "RedThread") then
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
		return g.player == nil and foe(g) and (g.creature ~= nil and wild(g) or g.char:GetAttribute("NpcMode") == "bandit")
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
table.insert(NEW, { path = 'ServerScriptService.ProgressionService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: Combat Rating, stats, cards, abilities and job perks of the players on this server: joins the pure rules (ProgressionBuild) to profiles, characters and clients.
-- Dependencies: ReplicatedStorage.Progression (rules), Skills.SkillData (the job curve), CraftService (gold; asked for when needed). SkillService and GameServer call in here.
-- Public API: load, packAccount, init, onPlay, onLost, data, stat, level, award, use, fight, publish, apply, effects, awake, damage, setPush, request, handles, jobChanged, admin.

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
	set("CombatRating", R.ratingForXP(b.xp))
	for _, id in ipairs(C.Stats.Order) do set(id .. "Level", math.max(1, b.stats[id])) end
	for old, id in pairs(C.Stats.Alias) do set(old .. "Level", math.max(1, b.stats[id])) end
	for i = 1, #C.Abilities.Slots do set("Slot" .. i, b.slots[i] and b.slots[i] ~= "" and b.slots[i] or nil) end -- AbilityClient draws them
	c.attributes = c.attributes or {}
	c.attributes.Vigor = b.stats.Vigor -- carry weight and breath under water read it there
	-- the crafting book lets one bandage or bag be made without materials
	for _, id in ipairs(C.Perks.OnClient) do set("Card" .. id, P.awake(player, id) or nil) end -- cards that move the player's own body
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
	if not idle(player) then return false, BUSY end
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

function P.handles(action: any): boolean return action == "progress" or (type(action) == "string" and actions[action] ~= nil) end

-- returns ok, message, state
function P.request(player: Player, action: string, a: any): (boolean, string?, Dict?)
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
function S.heal(healer, char, amount)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hum and hum.Health > 0 and amount > 0) then return 0, 0 end
	if char:GetAttribute("CombatState") == "downed" then return 0, 0 end
	local receiver = Players:GetPlayerFromCharacter(char)
	if healer and receiver and receiver ~= healer and PROG.awake(receiver, "ColdShoulder") then return 0, 0 end -- [ElysiumCards]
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
	OnClient = { "KeepTheSpeed", "SecondHandhold", "TwiceInTheAir", "CloakOnTheWind" }, -- published as Card<id>: the player's own movement asks for them
	Move = { keep = 3, reach = 2, dashes = 1, cloak = 3 }, -- seconds a speed is kept, studs a ledge may be missed by, dashes more, seconds a cloak carries
	LightPurse = { under = 100, more = 1.1, less = 0.95 }, -- combat XP by the gold carried
	Working = {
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
	Live = { Mining = true, Smithing = true, Hunting = true, Crafting = true, Alchemy = true }, -- the jobs that give XP today; only their cards are in the deck
	Max = 100,
	Echoes = 4,
	-- the job perks that do something today (JobPerkService); the screens say "Comes later" on every other one
	Working = {
		["Good Basket"] = true, ["Follow the Vein"] = true, ["First Light"] = true,
		["Warm Hammer"] = true, ["Full Furnace"] = true, ["Coal Saver"] = true, ["Steady Grade"] = true,
		["Nothing Wasted"] = true, ["Light Bundle"] = true,
		["Many Hands"] = true, ["Never Empty"] = true,
		["Gentle Fingers"] = true, ["Regrowth"] = true, ["Garden of One"] = true,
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

return C
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionRules', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the arithmetic of progression, the same on the server (which decides) and the client (which previews): levels, costs, stat effects, what a card asks for.
-- Dependencies: ProgressionConfig, PerkDeck, AbilityDeck, JobPerks beside it.
-- Public API: ratingForXP, xpForRating, stepCost, spent, handsDue, abilityHandsDue, handSize, burns, picks, bonuses, effects, damage, meets, asleep, abilityLevel, opens, stat.

local Folder = script.Parent
local C = require(Folder:WaitForChild("ProgressionConfig")) :: any
local Perks = require(Folder:WaitForChild("PerkDeck")) :: any
local Abilities = require(Folder:WaitForChild("AbilityDeck")) :: any
local Jobs = require(Folder:WaitForChild("JobPerks")) :: any

export type Stats = { [string]: number }
export type Who = { rating: number, stats: Stats, jobs: Stats, perks: { string } }

local R = { C = C, Perks = Perks, Abilities = Abilities, Jobs = Jobs }

local isStat: { [string]: boolean } = {}
for _, id in ipairs(C.Stats.Order) do isStat[id] = true end

-- the stat a name stands for ("Magic" is Attunement), or nil
function R.stat(name: any): string?
	if type(name) ~= "string" then return nil end
	local id = C.Stats.Alias[name] or name
	return isStat[id] and id or nil
end

---------------------------------------------------------------------------
-- Combat Rating
---------------------------------------------------------------------------
local XP = { 0 }
do
	local H, P = C.Rating.Hours, C.Rating.XPPerHour
	local function hours(cr: number): number return H.Linear * (cr - 1) + H.Square * (cr - 1) ^ 2 end
	for cr = 1, C.Rating.Max - 1 do
		local rate = math.min(P.Max, P.Base + P.PerLevel * cr)
		XP[cr + 1] = XP[cr] + math.floor((hours(cr + 1) - hours(cr)) * rate + 0.5)
	end
end

function R.xpForRating(cr: number): number
	return XP[math.clamp(math.floor(cr), 1, C.Rating.Max)]
end

function R.ratingForXP(xp: number): number
	local lo, hi = 1, C.Rating.Max
	while lo < hi do
		local mid = math.ceil((lo + hi) / 2)
		if XP[mid] <= xp then lo = mid else hi = mid - 1 end
	end
	return lo
end

---------------------------------------------------------------------------
-- Points
---------------------------------------------------------------------------
-- what the step from value - 1 to value costs
function R.stepCost(value: number): number
	return value > C.Stats.Cap and 3 or value > C.Stats.Soft and 2 or 1
end
function R.spentOn(value: number): number
	local S = C.Stats
	return math.min(value, S.Soft) + 2 * math.clamp(value - S.Soft, 0, S.Cap - S.Soft) + 3 * math.max(0, value - S.Cap)
end
function R.spent(stats: Stats): number
	local n = 0
	for _, id in ipairs(C.Stats.Order) do n += R.spentOn(stats[id] or 0) end
	return n
end
function R.pointsAt(cr: number): number
	return C.Rating.StartPoints + (C.Rating.FreePoints + C.Rating.UsePoints) * (cr - 1)
end
-- the one stat past 100, or nil
function R.devoted(stats: Stats): string?
	for _, id in ipairs(C.Stats.Order) do
		if (stats[id] or 0) > C.Stats.Cap then return id end
	end
	return nil
end
-- how high this stat may go now
function R.capOf(stats: Stats, id: string): number
	local d = R.devoted(stats)
	return (d == nil or d == id) and C.Stats.Devoted or C.Stats.Cap
end

---------------------------------------------------------------------------
-- Hands
---------------------------------------------------------------------------
function R.handsDue(cr: number): number
	local P = C.Perks
	return math.min(cr, P.Until) // P.Every + math.max(0, cr - P.Until) // P.Then
end
function R.abilityHandsDue(cr: number): number
	local A = C.Abilities
	return (cr >= A.First and 1 or 0) + math.min(cr, A.Last) // A.Every
end
function R.handSize(stats: Stats): number
	local w, P = stats.Willpower or 0, C.Perks
	return P.Hand + (w >= P.FourthAt and 1 or 0) + (w >= P.FifthAt and 1 or 0)
end
function R.burns(cr: number, stats: Stats): number
	local P = C.Perks
	if cr < P.BurnFrom then return 0 end
	return P.Burns + ((stats.Willpower or 0) >= P.FifthAt and P.MoreBurns or 0)
end
function R.picks(cr: number): number
	local n = 0
	for _, at in ipairs(C.Perks.Pick) do if cr >= at then n += 1 end end
	return n
end

---------------------------------------------------------------------------
-- What a card or an ability asks for
---------------------------------------------------------------------------
local ANY = { ["any job"] = 1, ["any two jobs"] = 2, ["any eight jobs"] = 8 }

-- one line of a requirement: does it hold, and how far off is it?
function R.ask(who: Who, name: string, value: number): (boolean, number)
	local after = string.match(name, "^after (.+)$")
	if after then
		local held = table.find(who.perks, after) ~= nil
		return held, held and 0 or 1
	end
	local have: number
	if name == "CR" then
		have = who.rating
	elseif isStat[name] then
		have = who.stats[name] or 0
		if value == 0 then return have == 0, have end -- the Godless: none at all
	elseif ANY[name] then
		local best: { number } = {}
		for id in pairs(C.Jobs.Live) do table.insert(best, who.jobs[id] or 1) end
		table.sort(best, function(a, b) return a > b end)
		have = best[ANY[name]] or 0
	else
		have = who.jobs[name] or 1
	end
	return have >= value, math.max(0, value - have)
end

function R.meets(who: Who, asks: { any }): (boolean, number)
	local ok, off = true, 0
	for _, a in ipairs(asks) do
		local good, by = R.ask(who, a[1], a[2])
		ok = ok and good
		off += by
	end
	return ok, off
end

-- cards of jobs that are not in the game yet stay out of the deck
function R.inDeck(card: any): boolean
	for _, a in ipairs(card.asks) do
		if Jobs.ById[a[1]] and not C.Jobs.Live[a[1]] then return false end
		local after = string.match(a[1], "^after (.+)$")
		if after and not R.inDeck(Perks.ById[after]) then return false end
		if ANY[a[1]] then
			local live = 0
			for _ in pairs(C.Jobs.Live) do live += 1 end
			if live < ANY[a[1]] then return false end
		end
	end
	return true
end

-- a devoted character's other strong cards
function R.closed(card: any, stats: Stats): boolean
	local d = R.devoted(stats)
	if not d then return false end
	local strong = false
	for _, a in ipairs(card.asks) do
		if a[1] == d then return false end
		if isStat[a[1]] and a[2] > C.Stats.DevotionLimit then strong = true end
	end
	return strong
end
function R.asleep(card: any, who: Who): boolean
	return R.closed(card, who.stats) or not R.meets(who, card.asks)
end

local function askText(a: any): string
	local after = string.match(a[1], "^after (.+)$")
	if after then return "After " .. Perks.ById[after].name end
	if a[1] == "CR" then return "Combat Rating " .. a[2] end
	if a[2] == 0 then return "No " .. a[1] end
	return string.upper(string.sub(a[1], 1, 1)) .. string.sub(a[1], 2) .. " " .. a[2]
end
function R.askText(asks: { any }): string
	local out = {}
	for i, a in ipairs(asks) do out[i] = askText(a) end
	return table.concat(out, ", ")
end

---------------------------------------------------------------------------
-- What stats and cards do
---------------------------------------------------------------------------
-- the cards that are awake, as a set
function R.awake(who: Who): { [string]: boolean }
	local out = {}
	for _, id in ipairs(who.perks) do
		local card = Perks.ById[id]
		if card and not R.asleep(card, who) then out[id] = true end
	end
	return out
end

-- the small bonuses of the cards that are awake, each kind capped
function R.bonuses(who: Who): { [string]: number }
	local out: { [string]: number } = {}
	for _, id in ipairs(who.perks) do
		local card = Perks.ById[id]
		if card and not R.asleep(card, who) then
			for _, b in ipairs(card.bonus :: { any }) do out[b[1]] = (out[b[1]] or 0) + b[2] end
		end
	end
	for kind, v in pairs(out) do
		out[kind] = math.min(v, (C.Perks.Point[kind] or 1) * C.Perks.PointsMost)
	end
	return out
end

-- a stat's worth: past 100 each point counts half, so 150 is a quarter more
local function worth(v: number?): number
	local n = v or 0
	return math.min(n, C.Stats.Cap) + math.max(0, n - C.Stats.Cap) / 2
end
R.worth = worth

export type Effects = {
	Health: number, Stamina: number, Mana: number, ManaReturn: number, StaminaReturn: number, Poise: number, Carry: number,
	CarryFlat: number, Run: number, Resist: number, Healing: number, SpellEffect: number,
}
function R.effects(stats: Stats, bonus: { [string]: number }): Effects
	local P, B = C.Stats.Per, C.Stats.Base
	return {
		Health = math.floor(B.Health * (1 + P.Health * worth(stats.Vigor) / 100) + (bonus.Health or 0) + 0.5),
		Stamina = math.floor(B.Stamina * (1 + P.Stamina * worth(stats.Endurance) / 100) + (bonus.Stamina or 0) + 0.5),
		Mana = math.floor(B.Mana * (1 + P.Mana * worth(stats.Intelligence) / 100) + (bonus.Mana or 0) + 0.5),
		ManaReturn = 1 + (P.ManaReturn * worth(stats.Intelligence) + (bonus.ManaReturn or 0)) / 100,
		StaminaReturn = 1 + (bonus.StaminaReturn or 0) / 100,
		Poise = bonus.Poise or 0,
		Carry = 1 + P.Carry * worth(stats.Strength) / 100,
		CarryFlat = bonus.Carry or 0,
		Run = 1 + P.Run * worth(stats.Dexterity) / 100,
		Resist = math.min(0.75, (P.Resist * worth(stats.Willpower) + (bonus.Resist or 0)) / 100),
		Healing = 1 + (bonus.Healing or 0) / 100,
		SpellEffect = 1 + P.SpellEffect * worth(stats.Attunement) / 100,
	}
end

-- damage multiplier of a blow. class: a weapon class, "Fists" or "Spell"; magic: share of a weapon that hits as magic (0 to 1)
function R.damage(stats: Stats, bonus: { [string]: number }, class: string, magic: number?, pvp: boolean?): number
	local P = C.Stats.Per
	local pct: number
	if class == "Spell" then
		pct = P.Spell * worth(stats.Attunement) + (bonus.Spell or 0)
	else
		if class == "Fists" then
			pct = P.FistStrength * worth(stats.Strength) + P.FistDexterity * worth(stats.Dexterity)
		else
			pct = P.Class * worth(stats[class]) + (bonus[class] or 0)
			for id, per in pairs((C.Stats.Support[class] or {}) :: Stats) do pct += per * worth(stats[id]) end
		end
		local m = math.clamp(magic or 0, 0, 1)
		pct = pct * (1 - m) + P.SpellMetal * worth(stats.Attunement) * m
	end
	return 1 + pct / 100 * (pvp and C.Stats.PvPDamage or 1)
end

-- the lines under a stat: { {name, value text} }
function R.lines(id: string, value: number): { { string } }
	local P, w = C.Stats.Per, worth(value)
	local function pct(per: number): string return "+" .. math.floor(per * w + 0.5) .. "%" end
	if id == "Light" or id == "Medium" or id == "Heavy" then return { { id .. " weapon damage", pct(P.Class) } } end
	if id == "Ranged" then return { { "Bow damage", pct(P.Class) } } end
	if id == "Strength" then return { { "Heavy weapon damage", pct(P.Main) }, { "Medium weapon damage", pct(P.Half) }, { "Carry weight", pct(P.Carry) } } end
	if id == "Dexterity" then return { { "Light weapon damage", pct(P.Main) }, { "Medium weapon damage", pct(P.Half) } } end
	if id == "Endurance" then return { { "Stamina", pct(P.Stamina) } } end
	if id == "Vigor" then return { { "Health", pct(P.Health) } } end
	if id == "Attunement" then return { { "Spell damage", pct(P.Spell) }, { "Heals and shields", pct(P.SpellEffect) } } end
	if id == "Intelligence" then return { { "Mana", pct(P.Mana) }, { "Mana return", pct(P.ManaReturn) } } end
	return {}
end

---------------------------------------------------------------------------
-- Abilities
---------------------------------------------------------------------------
-- the requirement an ability grows with: its highest stat
local function mainAsk(a: any): (string?, number)
	local id, v = nil, 0
	for _, q in ipairs(a.asks) do
		if isStat[q[1]] and q[2] > v then id, v = q[1], q[2] end
	end
	return id, v
end
-- level now, and what the next level asks for (nil at the last)
function R.abilityLevel(a: any, stats: Stats): (number, string?, number?)
	local A = C.Abilities
	local id, from = mainAsk(a)
	if not id then return 1, nil, nil end
	local lvl = math.clamp(1 + ((stats[id] or 0) - from) // A.LevelEvery, 1, A.Levels)
	local at = from + A.LevelEvery * lvl
	if lvl >= A.Levels or at > C.Stats.Devoted then return lvl, nil, nil end
	return lvl, id, at
end
function R.fits(slot: number, kind: string): boolean
	local s = C.Abilities.Slots[slot]
	return s ~= nil and string.find(s, kind, 1, true) ~= nil
end

---------------------------------------------------------------------------
-- The next thing a stat opens: { at, cards, abilities, names }
---------------------------------------------------------------------------
local openCache: { [string]: { any } } = {}
function R.opens(id: string): { any }
	local hit = openCache[id]
	if hit then return hit end
	local at: { [number]: any } = {}
	local function add(list: { any }, field: string)
		for _, c in ipairs(list) do
			for _, a in ipairs(c.asks) do
				if a[1] == id and a[2] > 0 and (field == "abilities" or R.inDeck(c)) then
					local row = at[a[2]] or { at = a[2], cards = 0, abilities = 0, names = {} }
					at[a[2]] = row
					row[field] += 1
					if #row.names < 4 then table.insert(row.names, c.name) end
				end
			end
		end
	end
	add(Perks.List, "cards")
	add(Abilities.List, "abilities")
	local out: { any } = {}
	for _, row in pairs(at) do table.insert(out, row) end
	table.sort(out, function(a, b) return a.at < b.at end)
	openCache[id] = out
	return out
end

return R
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
}
local remote = ReplicatedStorage:WaitForChild("CardRemote") :: RemoteEvent?
if remote then
	remote.OnClientEvent:Connect(function(kind: string, d: any)
		local fn = SHOW[kind]
		if fn and type(d) == "table" then fn(d) end
	end)
end
]=] })
table.insert(NEW, { path = 'ServerScriptService.JobPerkService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what the permanent job perks do in mining, smithing, hunting, crafting and alchemy. The craft scripts each ask one small question here.
-- Dependencies: ProgressionService (which perks a player chose, once a day), ProgressionConfig.Jobs.Perks (numbers), ItemData.
-- Public API: weights(player) -> (id, def) -> share, vein, veinGone, beats, grade, time, coal, skin, free, regrow, bloom. seam (Strike the Seam), nearVeins (Stone Sense). Each answers "no change" for a player without the perk.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Folder = ReplicatedStorage:WaitForChild("Progression")
local C = require(Folder:WaitForChild("ProgressionConfig")) :: any
local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local N = C.Jobs.Perks

local J = {}
local random = Random.new()
function J.roll(): number return random:NextNumber() end -- the tests put their own here

local has = PROG.jobPerk
local COAL = "Ore_Coal"
local GAME = { hide = true, meat = true } -- the icons of what an animal gives to carry

---------------------------------------------------------------------------
-- Carrying: Good Basket, Light Bundle
---------------------------------------------------------------------------
-- share of its weight an item keeps. Asked once per pack, so the two answers are worked out first.
function J.weights(player: Player?): (string, any) -> number
	local ore = player and has(player, "Good Basket") and N.OreWeight or 1
	local meat = player and has(player, "Light Bundle") and N.GameWeight or 1
	return function(id: string, def: any): number
		if ore ~= 1 and string.sub(id, 1, 4) == "Ore_" then return ore end
		if meat ~= 1 and def and GAME[def.icon] then return meat end
		return 1
	end
end

---------------------------------------------------------------------------
-- Mining
---------------------------------------------------------------------------
-- extra ore of a vein that just broke, as lines { text, ore, kind } (the tally of the new minigame shows them).
-- n: what it gives so far; active: CraftConfig.Mining.Active; crits: critical hits on this vein, where there are any
function J.vein(player: Player, n: number, active: any, crits: number?): { any }
	local lines = {}
	if (crits or 0) > 0 and has(player, "Double Strike") then table.insert(lines, { "Double Strike", (crits :: number) * N.CritOre, "luck" }) end
	if PROG.daily(player, "First Light", true) then
		table.insert(lines, { "First Light", math.max(1, active.Yield[2] + active.BonusRolls - n), "luck" })
	end
	return lines
end

-- Follow the Vein: the nearest vein of the same ore that still stands. The client draws the mark from the attribute.
function J.veinGone(player: Player, vein: any, depleted: (any) -> boolean)
	if not has(player, "Follow the Vein") then return end
	local ore, from = vein:GetAttribute("Ore"), vein:GetPivot().Position
	local best, near = nil, math.huge
	for _, v in ipairs(vein.Parent and vein.Parent:GetChildren() or {}) do
		if v ~= vein and v:GetAttribute("Ore") == ore and not depleted(v) then
			local d = (v:GetPivot().Position - from).Magnitude
			if d < near then best, near = v, d end
		end
	end
	player:SetAttribute("NextVein", best and best:GetPivot().Position or nil)
	player:SetAttribute("NextVeinOre", best and ore or nil)
end

-- set by MiningService: every vein { id = model }, whether this player worked one out, and taking one down by a blow
J.veins = nil :: any
J.depleted = nil :: any
J.strike = nil :: any
-- the vein in front of someone, or nil
local function reach(vein: any): number return vein.PrimaryPart and vein.PrimaryPart.Size.Magnitude / 2 or 2 end
function J.seam(player: Player, at: Vector3, dir: Vector3): boolean
	if not (J.veins and PROG.awake(player, "StrikeTheSeam")) then return false end
	local best, near = nil, N.SeamReach
	for _, v in pairs(J.veins()) do
		local to = v:GetPivot().Position - at
		local gap = to.Magnitude - reach(v)
		if gap < near and (to * Vector3.new(1, 0, 1)):Dot(dir) > 0.4 * to.Magnitude and not J.depleted(player, v:GetAttribute("VeinId")) then best, near = v, gap end
	end
	return best ~= nil and J.strike(player, best) == true
end
-- half of what a vein gives on average
function J.half(yield: { number }): number return math.max(1, math.floor((yield[1] + yield[2]) / 4 + 0.5)) end
-- Stone Sense: the nearest veins that still stand
function J.nearVeins(player: Player, at: Vector3, studs: number): { any }
	local list = {}
	for _, v in pairs(J.veins and J.veins() or {}) do
		local far = (v:GetPivot().Position - at).Magnitude
		if far <= studs and v.Parent and not J.depleted(player, v:GetAttribute("VeinId")) then table.insert(list, { v, far }) end
	end
	table.sort(list, function(a, b) return a[2] < b[2] end)
	local out = {}
	for i = 1, math.min(#list, N.SeenVeins) do out[i] = list[i][1] end
	return out
end

---------------------------------------------------------------------------
-- Smithing
---------------------------------------------------------------------------
-- Warm Hammer: the first beat counts as struck well, whatever the hand did. The other taps are untouched.
function J.beats(player: Player, plan: any, inputs: any): any
	local first = plan and plan.beats and plan.beats[1]
	if not first or type(inputs) ~= "table" or not has(player, "Warm Hammer") then return inputs end
	local out, second = table.clone(inputs), plan.beats[2]
	local hits = {}
	-- the tap that was meant for it goes, so that it isn't counted for the second beat
	local till = second and (first.t + second.t) / 2 or math.huge
	for _, h in ipairs(type(inputs.hits) == "table" and inputs.hits or {}) do
		if type(h) == "table" and type(h[1]) == "number" and h[1] >= till then table.insert(hits, h) end
	end
	table.insert(hits, 1, { first.t, first.x })
	out.hits = hits
	return out
end

-- Steady Grade: work done by hand is never more than one grade below the smith's best at that piece.
-- The best is kept for every smith, in the recipe book that saves with the character.
function J.grade(player: Player, book: any, rec: any, grade: string?, order: { string }): string?
	local at = grade and table.find(order, grade)
	if not at or rec.skill ~= "Smithing" or type(book) ~= "table" then return grade end
	book.grades = type(book.grades) == "table" and book.grades or {}
	local best = tonumber(book.grades[rec.id]) or 0
	if has(player, "Steady Grade") then at = math.max(at, math.min(best - 1, #order)) end
	book.grades[rec.id] = math.max(best, at :: number)
	return order[at :: number]
end

-- how long one piece of a bulk craft takes, as a share: Full Furnace, Many Hands
function J.time(player: Player, rec: any): number
	if rec.minigame == "smelt" and has(player, "Full Furnace") then return N.FurnaceTime end
	if rec.category == "Bandages" and has(player, "Many Hands") then return 1 / N.BandagesAtOnce end
	return 1
end

-- Coal Saver: how much of the coal of one smelt comes back
function J.coal(player: Player, rec: any, inputs: any): number
	local coal = rec.minigame == "smelt" and inputs[COAL] or 0
	if coal <= 0 or not has(player, "Coal Saver") then return 0 end
	local back = 0
	for _ = 1, coal do if J.roll() < N.Coal then back += 1 end end
	return back
end

---------------------------------------------------------------------------
-- Hunting: Nothing Wasted
---------------------------------------------------------------------------
function J.skin(player: Player, loot: { [string]: number }): { [string]: number }
	if has(player, "Nothing Wasted") then
		local id = J.roll() < 0.5 and "Sinew" or "Bone"
		loot[id] = (loot[id] or 0) + 1
	end
	return loot
end

---------------------------------------------------------------------------
-- Crafting: Never Empty. True once a day, when this may be made without materials and some are missing.
---------------------------------------------------------------------------
function J.free(player: Player, rec: any, enough: boolean): boolean
	if enough or not N.FreeKinds[rec.category] then return false end
	if not PROG.daily(player, "Never Empty", true) then return false end
	player:SetAttribute("NeverEmpty", nil)
	return true
end

---------------------------------------------------------------------------
-- Alchemy
---------------------------------------------------------------------------
-- seconds until a picked flower stands again. twice: a table kept per player, so a flower is never picked a third time.
local again: { [Player]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
function J.regrow(player: Player, siteId: string, seconds: number): number
	local mine = again[player]
	if mine and mine[siteId] then
		mine[siteId] = nil
	elseif has(player, "Gentle Fingers") and J.roll() < N.PickTwice then
		mine = mine or {}
		mine[siteId] = true
		again[player] = mine
		return N.PickAgain
	end
	return has(player, "Regrowth") and seconds * N.Regrow or seconds
end

-- Garden of One: the rare bloom beside today's first flower, one this player has the level for and nobody hunts them for
function J.bloom(player: Player, flowers: { [string]: any }, level: number): string?
	if not PROG.daily(player, "Garden of One") then return nil end
	local list = {}
	for id, f in pairs(flowers) do
		if f.rare and not f.inquisition and f.level <= level then table.insert(list, id) end
	end
	if #list == 0 then return nil end
	table.sort(list)
	PROG.daily(player, "Garden of One", true)
	return list[math.min(#list, 1 + math.floor(J.roll() * #list))]
end

return J
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.JobPerkClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: Follow the Vein: a quiet mark on the next vein of the same ore, with the way to it in studs. Cosmetic; the server chose the vein.
-- Dependencies: player attributes NextVein (Vector3) and NextVeinOre (JobPerkService), ProgressionConfig.Jobs.Perks, CraftConfig (the ore's name), ElysiumUI.
-- Public API: none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer :: Player
local N = (require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")) :: any).Jobs.Perks
local Ores = (require(ReplicatedStorage:WaitForChild("Craft"):WaitForChild("CraftConfig")) :: any).Ores
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local EVERY = 0.25 -- seconds between two looks at how far it still is

local anchor: Part? = nil
local turn = 0

local function clear()
	turn += 1
	if anchor then anchor:Destroy() end
	anchor = nil
end

local function show()
	clear()
	local at = player:GetAttribute("NextVein")
	if typeof(at) ~= "Vector3" then return end
	local mine = turn
	local part = Instance.new("Part")
	part.Name = "NextVeinMark"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = true, false, false, false, 1
	part.Size, part.Position, part.Parent = Vector3.one, at, workspace
	anchor = part
	local board = UI.new("BillboardGui", { Size = UDim2.fromOffset(160, 44), StudsOffsetWorldSpace = Vector3.new(0, 4, 0), AlwaysOnTop = true, LightInfluence = 0, Parent = part })
	local ore = Ores[player:GetAttribute("NextVeinOre")]
	local label = UI.text("Small", "", { Size = UDim2.fromScale(1, 0.6), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.Ink, Parent = board })
	local stem = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(9, 9), Rotation = 45, BackgroundTransparency = 1, Parent = board })
	UI.stroke(stem, UI.Color.Ink, 1.5)
	task.spawn(function()
		local ends = os.clock() + N.VeinShown
		while turn == mine and os.clock() < ends do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local far = root and (root.Position - at).Magnitude
			if far and far <= N.VeinNear then break end
			label.Text = far and ("%s, %d studs"):format(ore and ore.name or "Vein", math.floor(far + 0.5)) or ""
			task.wait(EVERY)
		end
		if turn == mine then clear() end
	end)
end

player:GetAttributeChangedSignal("NextVein"):Connect(show)
player.CharacterRemoving:Connect(clear)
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
table.insert(NEW, { path = 'ServerScriptService.AbilityService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: using abilities in a fight: charge, sign, hit, answer. The server decides everything; AbilityClient sends keys and draws. What each ability does: AbilityDeeds.
-- Dependencies: ProgressionService (what a player has equipped), SkillService (XP, heals, shields), SpellService (mana), AbilityDeck, ProgressionConfig, CardEffects, AbilityDeeds; CombatServer lends its hands through bind.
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
function A.mod(f: Fighter, name: string, seconds: number, fields: Dict?): Dict
	local list = mods[f]
	if not list then
		list = {}
		mods[f] = list
	end
	local m: Dict = fields or {}
	m.name, m.till = name, FX.now() + seconds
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
function A.later(seconds: number, fn: () -> ()) table.insert(soon, { at = FX.now() + seconds, fn = fn }) end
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
		if friend and not A.friendly(f, g) or not friend and not FX.foe(f, g) then return end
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
	if any(g, "sturdy") then return end
	A.mod(g, "Slow", seconds, { speed = 1 - share, bad = true, by = c.f })
end
local function held(g: Fighter): boolean return any(g, "sturdy") ~= nil or any(g, "anchor") ~= nil end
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
	if alive(g) and not any(g, "sturdy") then FX.stun(g, seconds, "stagger", dir or Vector3.zero) end
end
function A.knock(g: Fighter, dir: Vector3, studs: number?)
	if not alive(g) or any(g, "sturdy") or any(g, "steady") then return end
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
	return b and b.slots[slot] or f.slots and f.slots[slot]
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
		if def.magic then CARDS.answered(target, o.from or f, c.id, def.group, what) end
		if what == "hit" then
			c.landed = (c.landed or 0) + 1
			if c.landed == 1 and def.magic and not o.back then A.struck(c) end
		end
		if what == "hit" and o.on and target.state ~= "dead" then o.on(target) end
		if o.done then o.done(target, what) end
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
	show(f.root.Position, "Charge", { char = f.char, id = c.id, held = FX.now() - c.t0 })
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
	if deed.act then deed.act(c) end
	if deed.s then A.strike(c) end
	if deed.after then deed.after(c) end
	local stay = deed.stay or (deed.s and N.Stay or 0)
	if deed.grab and not c.landed then stay = math.max(stay, N.MissedGrab) end -- a missed grab leaves you open
	stay += ((deed.n or 1) - 1) * (deed.gap or 0)
	c.stage, c.till = "stay", FX.now() + stay
	if stay <= 0 then finish(c) end
	return f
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
	if def.magic then c.power *= spoken(c, mana) end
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
	if deed.start then deed.start(c) end
	show(f.root.Position, "Sign", {
		char = f.char, target = deed.s == "bolt" and c.target and c.target.char or nil, id = c.id, answer = def.answer, time = def.windup, shape = deed.s or "around",
		r = deed.w or deed.r, long = deed.r, arc = deed.dot, dir = c.dir, at = deed.s == "spot" and c.at or nil, n = deed.n, gap = deed.gap, full = c.full or nil,
	})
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
	if c.deed.act then c.deed.act(c) end
	if c.deed.s then A.strike(c) end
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
					if not z.width or math.abs(flat(g.root.Position - at):Dot(Vector3.new(-z.dir.Z, 0, z.dir.X))) <= z.width / 2 + N.Body then z.each(g, z) end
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
	return out
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
function A.bind(fx: any)
	FX = fx
	A.FX = fx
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
		end
	end)
	Players.PlayerRemoving:Connect(function(p) budget[p] = nil end)
	RunService.Heartbeat:Connect(A.step)
end

return A
]=] })
table.insert(NEW, { path = 'ServerScriptService.AbilityDeeds', class = 'ModuleScript', source = [=[
--!nocheck
-- Purpose: what every ability does, one line of data or a short function each. Its damage, poise, cost, cooldown, wind-up and answer stay in AbilityDeck.
-- Dependencies: AbilityService hands itself over as A. An ability missing here can be learned, but not used yet (tests keep ProgressionConfig.Castable the same as this list).
-- Public API: returns function(A) -> { ById = { [id] = deed } }. Deed: s (shape: bolt cone around line spot), r (reach), w (radius or width), dot (half angle as a dot),
--   n + gap (blows of one ability), all (each is parried by itself), damage (instead of the deck's), react (none flinch stagger down), push, hold (seconds), lunge, leap, grab, low (a jump avoids it),
--   one (only the nearest), hit(c, g, i), act(c), each(c, i), full (what a full charge changes), needs (nothing is spent without a target), now (no sign of the caster's own), after(c), pick, stay, body (which swing the body shows).

return function(A)
	local D = {}
	local UP = Vector3.new(0, 1, 0)
	local flat = A.flat
	local function away(c, g) local d = flat(g.root.Position - c.f.root.Position) return d.Magnitude > 0.1 and d.Unit or c.dir end
	local function hurt(c, g, n) A.FX.hurt(g, n * c.power, c.f, { Tag = c.def.magic and { MAG = 100 } or nil, Ability = c.id }) end
	-- a second blow of its own with its own sign, after `wait`
	local function second(c, g, wait, o)
		A.show(g.root.Position, "Sign", { char = c.f.char, target = g.char, id = c.id, answer = o.answer or c.def.answer, time = wait, shape = "bolt" })
		A.later(wait, function() if A.alive(g) and A.alive(c.f) then A.blow(c, g, o) end end)
	end
	-- a strike at a place, after `wait`. o: damage, poise, answer, react, on
	local function strikeAt(c, at, radius, wait, o)
		A.show(at, "Sign", { char = c.f.char, id = c.id, answer = o.answer or c.def.answer, time = wait, shape = "spot", at = at, r = radius })
		A.later(wait, function()
			A.show(at, "Land", { char = c.f.char, id = c.id, shape = "spot", at = at, r = radius })
			for _, g in ipairs(A.near(c.f, at, radius)) do A.blow(c, g, o) end
		end)
	end
	local LIGHT_BLOWS = { light = true, sprint = true, spell = true }

	----------------------------------------------------------------- FIRE
	D.EmberBolt = { s = "bolt", r = 60, thrown = true, hit = function(c, g) if c.full then A.burn(c, g, 6, 3) end end }
	D.TongueOfFire = { s = "cone", r = 12, dot = 0.8, n = 3, gap = 0.18, full = { r = 20 } }
	D.BurntPath = { act = function(c)
		local at, dir = c.f.root.Position, c.dir
		A.dash(c.f, dir, 14)
		for i = 0, 3 do
			A.zone(c, { at = at + dir * (i * 4 + 1), radius = 2.5, time = c.full and 4 or 2, every = 1, wait = 0.25, each = function(g)
				if (g.pathBurn or 0) <= A.now() then
					g.pathBurn = A.now() + 0.95
					hurt(c, g, 3)
				end
			end })
		end
	end }
	D.HotEdge = { act = function(c) A.next(c, 12, { count = c.full and 5 or 3, fn = function(_, g) A.burn(c, g, 3, 3) end }) end }
	D.ItFollowsYou = { now = true, pick = true, r = 40, dot = -1, act = function(c)
		for i = 1, c.full and 2 or 1 do
			local z
			z = A.zone(c, { at = c.f.root.Position + c.dir * 3 + (i == 2 and Vector3.new(c.dir.Z, 0, -c.dir.X) * 4 or Vector3.zero), radius = 1.5, time = 5, every = 0.1, each = function(g)
				z.gone = true
				strikeAt(c, g.root.Position, 3, 0.4, { damage = c.full and 10 or c.def.damage, poise = c.def.poise, on = function(x) A.burn(c, x, 2, 2) end })
			end })
			A.mod(c.f, "Crawl" .. i, 5, { every = 0.1, stays = true, fn = function() -- it crawls 11 studs a second
				if z.gone then return end
				local g = A.aimed(c.f, c.dir, 40, -1)
				local off = g and flat(g.root.Position - z.at)
				if off and off.Magnitude > 0.5 then
					z.at += off.Unit * math.min(off.Magnitude, 1.1)
					A.show(z.at, "Crawl", { id = c.id, at = z.at, n = i, char = c.f.char })
				end
			end })
		end
	end }
	D.Backdraft = { s = "around", r = 10, start = function(c) for _, g in ipairs(A.near(c.f, c.f.root.Position, 10)) do A.pull(c, g, c.full and 9 or 5) end end }
	D.SwallowFire = { act = function(c)
		local n = 0
		A.FX.each(function(g)
			if (g.root.Position - c.f.root.Position).Magnitude <= 12 and g.char:GetAttribute("Burning") then
				n += 1
				A.douse(g)
			end
		end)
		n = math.min(5, n + A.eatZones(c.f.root.Position, 12, "Fire"))
		A.gain(c.f, "mana", n * 5)
		if c.full then A.heal(c, c.f, n * 2) end
	end }
	D.Kiln = { s = "spot", r = 40, w = 8, act = function(c)
		local at = c.at
		A.zone(c, { at = at, radius = 9.5, time = 4, every = 0.1, answer = "N", each = function(g, z)
			local edge = z.edge or 8
			if c.full then
				edge = math.max(4, 8 - (A.now() - z.born))
				z.edge = edge
			end
			local d = flat(g.root.Position - at).Magnitude
			local inside = d < edge
			z.was = z.was or {}
			if z.was[g] ~= nil and z.was[g] ~= inside and (g.kilnAt or 0) <= A.now() then
				g.kilnAt = A.now() + 0.8
				hurt(c, g, 8)
				A.burn(c, g, 2, 2)
			end
			z.was[g] = inside
		end })
	end }
	D.NothingLeftToBurn = { s = "line", r = 30, w = 6, full = { w = 12 }, react = "stagger", hit = function(c, g)
		if g.char:GetAttribute("Burning") then hurt(c, g, 6) end
		A.burn(c, g, 4, 4)
	end }

	----------------------------------------------------------------- STORM
	D.HangingBolt = { now = true, pick = true, r = 45, act = function(c)
		local at = c.target and c.target.root.Position or A.ground(c.f, c.dir, 45)
		local function fall(where)
			strikeAt(c, where, 3.5, 0.6, { damage = c.def.damage, poise = c.def.poise })
			if not A.card(c.f, "StruckTwice") then return end
			local best, far = nil, 10
			for _, g in ipairs(A.near(c.f, where, 10)) do
				local off = (g.root.Position - where).Magnitude
				if off > 5 and off <= far then best, far = g, off end
			end
			if best then strikeAt(c, best.root.Position, 2, 0.6, { damage = c.def.damage / 2, poise = c.def.poise / 2 }) end
		end
		if not c.full then return A.later(0.4, function() fall(at) end) end
		local z
		z = A.zone(c, { at = at, radius = 3, time = 6, wait = 0.4, every = 0.1, each = function()
			z.gone = true
			fall(at)
		end })
	end }
	D.StaticStep = { now = true, act = function(c)
		local dir = c.full and c.aim.Magnitude > 0.5 and c.aim.Unit or c.dir
		local from = A.blink(c.f, dir, 12)
		strikeAt(c, from, 5, 0.6, { damage = c.def.damage, poise = c.def.poise })
	end }
	D.ThirdStrike = { s = "bolt", r = 40, thrown = true, react = "none", hit = function(c, g)
		local sparks = c.full and 2 or 1
		A.next(c, 6, { count = 3 - sparks, fn = function(_, x)
			if x ~= g then return end
			sparks += 1
			A.show(g.root.Position, "Spark", { target = g.char, n = sparks, id = c.id })
			if sparks >= 3 then second(c, g, 0.35, { damage = 10, poise = 6, answer = "P" }) end
		end })
	end }
	D.GroundingPin = { act = function(c)
		local at = A.ground(c.f, c.dir, 6)
		A.zone(c, { at = at, radius = 15, time = 8, pin = true, ends = function(z)
			if c.full and z.stored then
				local g = A.aimed(c.f, c.dir, 30, -1)
				if g then second(c, g, 0.4, { damage = 10, poise = 8, answer = "P" }) end
			end
		end })
	end }
	D.Fork = { s = "bolt", r = 35, thrown = true, act = function(c)
		local met, from = {}, c.target
		local function jump(i, at, left)
			if left <= 0 then return end
			local best, d = nil, 18
			for _, g in ipairs(A.near(c.f, at.root.Position, 18)) do
				local off = (g.root.Position - at.root.Position).Magnitude
				if g ~= at and (met[g] or 0) < (c.full and 2 or 1) and off < d then best, d = g, off end
			end
			if not best then return end
			met[best] = (met[best] or 0) + 1
			second(c, best, 0.4, { damage = c.def.damage, poise = c.def.poise, answer = "P", done = function() jump(i + 1, best, left - 1) end })
		end
		if from then
			met[from] = 1
			jump(1, from, 2)
		end
	end }
	D.Clap = { s = "around", r = 8, full = { r = 12 }, hit = function(c, g) A.mod(g, "Deaf", 3, { bad = true, by = c.f, attr = "Deaf" }) end }
	D.EyeOfTheStorm = { act = function(c)
		A.mod(c.f, c.id, c.full and 8 or 5, { good = true, onParry = function(_, by) second(c, by, 0.35, { damage = 8, poise = 5, answer = "R" }) end })
	end }
	D.LateVerdict = { s = "bolt", r = 40, react = "none", damage = 0.1, hit = function(c, g)
		local sum, time = 0, c.full and 4 or 3
		A.mod(c.f, "Verdict", time, { onDeal = function(_, x, n) if x == g then sum += n end end })
		A.mod(g, "Verdict mark", time - 0.8, { bad = true, by = c.f, ends = function()
			if not A.alive(g) then return end
			strikeAt(c, g.root.Position, 4, 0.8, { damage = 0.1, poise = 20, react = "stagger", on = function(x) if x == g then A.FX.hurt(g, math.min(26, sum / 2), c.f, { Ill = "Verdict" }) end end })
		end })
	end }

	----------------------------------------------------------------- SEA
	D.BurstMain = { s = "line", r = 25, w = 2.5, push = 6, full = { push = 12 }, one = true, hit = function(c, g)
		if c.full and A.wall(g.root.Position, g.root.Position + away(c, g) * 13) then A.later(0.25, function() if A.alive(g) then hurt(c, g, 5) end end) end
	end }
	D.Breaker = { s = "line", r = 18, w = 6, full = { w = 12 }, react = "stagger" }
	D.RideTheSwell = { act = function(c)
		A.dash(c.f, c.dir, 14, { up = 34, time = 0.7 })
		if c.full then A.next(c, 1.6, { count = 1, fn = function(_, g) A.FX.damagePoise(g, 20) end }) end
	end }
	D.SaltInTheWound = { act = function(c)
		A.next(c, 12, { count = 1, damage = function(_, g) return (g.char:GetAttribute("Bleeding") or A.wounded(g)) and (c.full and 10 or 6) or 0 end })
	end }
	D.DeepWater = { s = "bolt", r = 40, thrown = true, hit = function(c, g) A.mod(g, "Deep", c.full and 5 or 3, { bad = true, by = c.f, noJump = true, attr = "NoJump", dodgeCost = 2, speed = 0.9 }) end }
	D.SeaWall = { act = function(c)
		local dir = c.dir
		local z = A.zone(c, { at = c.f.root.Position + dir * 5, radius = 5, time = 3, stops = true, width = 10, dir = dir })
		if c.full then A.mod(c.f, c.id, 3, { every = 0.1, fn = function(f) z.at = f.root.Position + f.root.CFrame.LookVector * 5 A.show(z.at, "Crawl", { id = c.id, at = z.at, n = 1, char = f.char }) end }) end
	end }
	D.Squeeze = { s = "bolt", r = 30, hit = function(c, g) if c.full then A.slow(c, g, 0.2, 2) end end }
	D.ThreeFathoms = { s = "bolt", r = 35, n = 3, gap = 0.7, all = true, free = true, stay = -1, hit = function(c, g, i) if c.full and i == 2 then A.mod(g, "Fathom", 0.7, { bad = true, by = c.f, noDodge = true }) end end }
	D.TheSeaStandsUp = { s = "line", r = 40, w = 24, react = "down", push = 6 }

	----------------------------------------------------------------- HOLY
	D.Mend = { act = function(c)
		local g = A.aimed(c.f, c.dir, 28, 0.8, "friend") or c.f
		A.heal(c, g, c.full and 22 or 14)
		A.mendLimbs(c.f, g, c.full and 60 or 35)
		local healed = { g }
		if A.card(c.f, "SteadyLight") then
			for _, x in ipairs(A.friends(c.f, 40)) do
				if x ~= g and x ~= c.f and (x.root.Position - g.root.Position).Magnitude <= 10 then
					A.heal(c, x, (c.full and 22 or 14) * 0.4)
					A.mendLimbs(c.f, x, (c.full and 60 or 35) * 0.4)
					table.insert(healed, x)
					break
				end
			end
		end
		if A.card(c.f, "CleanLight") then for _, x in ipairs(healed) do A.stanch(x) A.douse(x) end end
	end }
	D.FirstLink = { s = "bolt", r = 35, thrown = true, hit = function(c, g) A.mod(g, "Chained", 2, { bad = true, by = c.f, chained = true }) A.slow(c, g, c.full and 0.35 or 0.2, 2) end }
	D.StandHere = { act = function(c)
		A.zone(c, { at = c.f.root.Position, radius = 5, time = 6, every = 1, friends = function(g)
			A.heal(c, g, 2)
			if c.full then A.mod(g, "Stands", 1.1, { good = true, anchor = true }) end
		end })
	end }
	D.Hoist = { act = function(c)
		local to = A.aimed(c.f, c.dir, 40, 0.8, "friend")
		local from = c.f.root.Position
		local hit = A.wall(from, from + c.aim * 40)
		local goal = to and to.root.Position or hit and hit.Position or from + c.aim * 40
		local off = goal - from
		A.dash(c.f, off.Unit, math.max(0, off.Magnitude - 3), { up = math.clamp(off.Y * 1.4, 6, 50), time = 0.6 })
		if c.full then
			for _, g in ipairs(A.friends(c.f, 6)) do
				if g ~= c.f then
					A.toss(g, off.Unit, math.max(0, off.Magnitude - 4), 14)
					break
				end
			end
		end
	end }
	D.BoundTogether = { act = function(c)
		local g = A.aimed(c.f, c.dir, 25, 0.5, "friend")
		if not g then return A.refund(c, "No friend there.") end
		A.mod(c.f, c.id, 8, { good = true, halve = g })
		A.mod(g, c.id, 8, { good = true, halve = c.f })
	end }
	D.Smite = { s = "spot", r = 35, w = 4, react = "stagger", hit = function(c, g) if A.any(g, "chained") then hurt(c, g, 5) end end, act = function(c)
		if c.full then
			local g = c.target
			A.later(0.3, function() if g and A.alive(g) then strikeAt(c, g.root.Position, 4, 0.6, { damage = c.def.damage * 0.5, poise = c.def.poise, answer = "P" }) end end)
		end
	end }
	D.VowOfPeace = { act = function(c)
		A.mod(c.f, c.id, 5, { good = true, take = 0.6, onSwing = function(f)
			A.unmod(f, c.id, true)
			A.gain(f, "mana", -30)
		end })
		if c.full then for _, g in ipairs(A.friends(c.f, 8)) do if g ~= c.f then A.mod(g, c.id, 5, { good = true, take = 0.8 }) end end end
	end }
	D.FourChains = { s = "bolt", r = 25, grab = true, hold = 1.2, hit = function(c, g)
		A.mod(g, "Chained", 1.2, { bad = true, by = c.f, chained = true, attr = "NoJump" })
	end }
	D.PulledApart = { s = "around", r = 14, full = { r = 18 }, start = function(c) A.later(0.7, function() for _, g in ipairs(A.near(c.f, c.f.root.Position, c.deed.r)) do A.pull(c, g, 6) end end) end, react = "stagger" }

	----------------------------------------------------------------- BLOOD
	local function mark(c, g) A.mod(g, "Blood", 10, { bad = true, by = c.f, attr = "BloodMark" }) end
	local function blooded(c, r)
		local out = {}
		for _, g in ipairs(A.near(c.f, c.f.root.Position, r, 20)) do
			local m = A.has(g, "Blood")
			if m and m.by == c.f then table.insert(out, g) end
		end
		return out
	end
	D.RedLash = { s = "cone", r = 14, dot = 0.75, one = true, full = { one = false }, hit = mark }
	D.CallItBack = { s = "around", r = 25, damage = function(c) return c.full and 15 or 10 end, act = function(c)
		c.bloody = {}
		for _, g in ipairs(blooded(c, 25)) do c.bloody[g] = true end
	end, only = function(c, g) return c.bloody[g] end, hit = function(c, g)
		A.unmod(g, "Blood", true)
		c.back = (c.back or 0) + 4
		if c.back <= 12 then A.heal(c, c.f, 4) end
	end }
	D.OpenVein = { act = function(c)
		local pay = c.full and 15 or 10
		if c.f.hum.Health <= pay + 1 then return A.refund(c, "You have no blood to spare.") end
		c.f.hum.Health -= pay
		A.gain(c.f, "mana", c.full and 40 or 25)
	end }
	D.Scab = { act = function(c)
		A.shield(c, c.f, 12, 6)
		A.stanch(c.f)
		if c.full then
			local left = true
			A.mod(c.f, c.id, 6, { good = true, every = 0.1, onHurt = function(_, by) if by then c.last = by end end, fn = function(f)
				if left and not f.char:GetAttribute("Shield") then
					left = false
					local g = c.last or A.aimed(f, f.root.CFrame.LookVector, 10, 0)
					if g and A.alive(g) then hurt(c, g, 6) end
				end
			end })
		end
	end }
	D.Leash = { s = "bolt", r = 25, thrown = true, hit = function(c, g)
		A.mod(g, "Leashed", 5, { bad = true, by = c.f, every = 0.2, fn = function()
			local off = (g.root.Position - c.f.root.Position).Magnitude
			if off > 18 then A.pull(c, g, math.min(6, off - 16)) end
		end })
		A.mod(c.f, c.id, 5, { again = function()
			A.unmod(c.f, c.id, true)
			A.unmod(g, "Leashed", true)
			if A.alive(g) then
				A.pull(c, g, 10)
				if c.full then A.stop(g, 0.55) end
			end
		end })
	end }
	D.RedMist = { act = function(c)
		local from, to = A.blink(c.f, c.dir, 12)
		if c.full then
			for _, g in ipairs(A.near(c.f, (from + to) / 2, (to - from).Magnitude / 2)) do
				local off = flat(g.root.Position - from)
				if (off - c.dir * off:Dot(c.dir)).Magnitude <= 3 then mark(c, g) end
			end
		end
	end }
	D.SharedWound = { s = "bolt", r = 20, thrown = true, react = "none", damage = 0.1, hit = function(c, g)
		local share = c.full and 0.45 or 0.3
		A.mod(c.f, c.id, 5, { good = true, onHurt = function(_, _, n) if A.alive(g) then A.later(0, function() A.FX.hurt(g, n * share, c.f, { Ill = "Shared" }) end) end end })
	end }
	D.RedRain = { s = "spot", r = 35, w = 5, full = { n = 2, gap = 0.6, all = true, damage = 30 }, hit = mark }
	D.EveryDrop = { s = "bolt", r = 30, react = "stagger", hit = function(c, g)
		A.heal(c, c.f, c.def.damage / 2)
		if c.full and not c.two then
			c.two = true
			for _, x in ipairs(blooded(c, 30)) do
				if x ~= g then
					second(c, x, 0.8, { damage = c.def.damage, poise = c.def.poise, on = function() A.heal(c, c.f, c.def.damage / 2) end })
					break
				end
			end
		end
	end }

	----------------------------------------------------------------- NATURE
	D.PetalCut = { s = "bolt", r = 35, thrown = true, hit = function(c, g, i)
		if c.full and not c.turned then
			c.turned = true
			second(c, g, 0.6, { damage = 5, poise = 3, answer = "P" })
		end
	end }
	D.Briar = { s = "bolt", r = 30, hold = 0.8, full = { s = "line", r = 16, w = 4 } }
	D.OnTheWind = { act = function(c) A.dash(c.f, c.dir, 12, { up = c.full and 46 or 24, time = 0.4 }) A.mod(c.f, c.id, 3, { attr = "Glide" }) end }
	D.Pollen = { act = function(c)
		A.zone(c, { at = not c.full and c.f.root.Position or nil, on = c.full and c.f or nil, radius = 4, time = 3, every = 0.2, wait = 0.05, friends = function(g) A.mod(g, "Pollen", 0.4, { veil = 4 }) end })
	end }
	D.WaitingBud = { act = function(c)
		local g = A.aimed(c.f, c.dir, 25, 0.6, "friend") or c.f
		A.mod(g, c.id, 20, { good = true, attr = "Bud", every = 0.2, fn = function(x)
			if x.hum.Health < x.hum.MaxHealth / 2 then
				A.unmod(x, c.id, true)
				A.heal(c, x, c.full and 18 or 12)
			end
		end })
	end }
	D.TurnOfTheSeason = { act = function(c)
		-- a full charge lets you choose: standing still spring, walking forward summer, back autumn, sideways winter
		local v = flat(c.f.root.AssemblyLinearVelocity)
		local season = math.random(4)
		if c.full then
			local ahead = v.Magnitude > 2 and v.Unit:Dot(c.f.root.CFrame.LookVector)
			season = not ahead and 1 or ahead > 0.6 and 2 or ahead < -0.6 and 3 or 4
		end
		local m = ({
			{ every = 1, fn = function(f) A.heal(c, f, 1) end },
			{ deal = 1.05 },
			{ freeDodge = true },
			{ onHurt = function(_, by) if by then A.slow(c, by, 0.2, 2) end end },
		})[season]
		m.good = true
		A.mod(c.f, c.id, 8, m)
		A.FX.say(c.f, ({ "Spring: you heal.", "Summer: you hit harder.", "Autumn: one dodge is free.", "Winter: whoever hits you slows down." })[season])
	end }
	D.RingOfPetals = { now = true, act = function(c)
		local z
		z = A.zone(c, { on = c.f, radius = 6, time = 5, every = 0.1, answer = "P", each = function(g)
			z.cut = z.cut or {}
			if z.cut[g] then return end
			z.cut[g] = true
			A.blow(c, g, { damage = c.def.damage, poise = c.def.poise, react = "none", parried = function() z.gone = true end })
		end })
		if c.full then
			A.mod(c.f, c.id, 5, { again = function(aim)
				A.unmod(c.f, c.id, true)
				if z.gone then return end
				z.gone = true
				local g = A.aimed(c.f, flat(aim).Unit, 30)
				if g then second(c, g, 0.4, { damage = 10, poise = 4 }) end
			end })
		end
	end }
	D.ThousandSmallCuts = { s = "bolt", r = 35, n = 3, gap = 0.6, all = true, free = true, stay = -0.95 }
	D.TheWholeMeadow = { s = "spot", r = 40, w = 8, react = "stagger", each = function(c)
		if c.full then
			local g = A.aimed(c.f, c.f.root.CFrame.LookVector, 40)
			if g and flat(g.root.Position - c.at).Magnitude < 12 then c.at = g.root.Position end
		end
	end }

	----------------------------------------------------------------- DEATH
	local function splinter(c, g, n)
		local m = A.has(g, "Splinters")
		A.mod(g, "Splinters", 8, { bad = true, by = c.f, count = math.min(3, (m and m.by == c.f and m.count or 0) + n) })
	end
	D.BlackSplinter = { s = "bolt", r = 40, thrown = true, hit = function(c, g) splinter(c, g, c.full and 2 or 1) end }
	D.ComeApart = { s = "bolt", r = 40, needs = true, damage = function(c)
		local m = c.target and A.has(c.target, "Splinters")
		c.n = m and m.by == c.f and m.count or 0
		return math.max(0.1, 8 * c.n)
	end, hit = function(c, g)
		A.unmod(g, "Splinters", true)
		if c.full then A.FX.damagePoise(g, 8 * c.n) end
	end }
	local function noHealing(c, g, seconds, cap) A.mod(g, "Unhealing", seconds, { bad = true, by = c.f, cap = cap or g.hum.Health, every = 0.05, fn = function(x)
		local m = A.has(x, "Unhealing")
		if not m then return end
		m.cap = math.min(m.cap, x.hum.Health)
		if x.hum.Health > m.cap then x.hum.Health = m.cap end
	end, attr = "NoHeal" }) end
	D.DeadGround = { act = function(c)
		local at = A.ground(c.f, c.dir, 25)
		local function lies(g)
			local m = A.has(g, "Unhealing")
			if m then m.till = math.max(m.till, A.now() + 0.4) else noHealing(c, g, 0.4) end
		end
		A.zone(c, { at = at, radius = 10, time = c.full and 8 or 5, every = 0.1, each = lies, friends = lies })
	end }
	D.NotQuiteHere = { act = function(c)
		if not c.full then
			A.blink(c.f, c.dir, 12)
			c.f.iStart, c.f.iEnd = A.now(), A.now() + 0.3
			return
		end
		c.f.iStart, c.f.iEnd = A.now(), A.now() + 0.3
		local done = false
		local function stand(aim)
			if done or not A.alive(c.f) then return end
			done = true
			A.unmod(c.f, c.id, true)
			local d = aim and flat(aim).Magnitude > 0.1 and flat(aim).Unit or c.f.root.CFrame.LookVector
			A.blink(c.f, d, 12)
		end
		A.mod(c.f, c.id, 1, { again = stand, attr = "Apart" })
		A.later(1, function() stand(nil) end)
	end }
	D.Rust = { s = "bolt", r = 35, thrown = true, hit = function(c, g)
		A.mod(g, "Rust", 6, { bad = true, by = c.f, take = c.full and 1.05 or nil, onBlock = function(f) f.resolve = math.max(0, f.resolve - 1.5) end })
	end }
	D.BorrowedTime = { act = function(c)
		A.mod(c.f, c.id, 3, { good = true, store = true, attr = "Borrowed", ends = function()
			local m = c.m
			if m.sum and A.alive(c.f) then A.FX.hurt(c.f, m.sum * (c.full and 0.7 or 0.8), m.who, { Ill = "Borrowed" }) end
		end })
		c.m = A.modsOf(c.f)[c.id]
	end }
	D.Unravel = { s = "bolt", r = 35, hit = function(c, g)
		local shield = g.char:GetAttribute("Shield")
		A.unshield(g)
		local got
		for name, m in pairs(A.modsOf(g)) do
			if m.good then
				A.unmod(g, name, true)
				if c.full and not got and not m.again and not m.halve then
					got = true
					A.mod(c.f, name, math.max(1, m.till - A.now()), m)
				end
			end
		end
		if c.full and shield and not got then A.shield(c, c.f, shield, 5) end
	end }
	D.OldWound = { s = "bolt", r = 40, thrown = true, hit = function(c, g) noHealing(c, g, c.full and 12 or 8) end }
	D.TheLastBound = { s = "bolt", r = 30, react = "stagger", hit = function(c, g)
		if g.hum.Health < g.hum.MaxHealth * (c.full and 0.45 or 0.35) then hurt(c, g, 12) end
	end }

	----------------------------------------------------------------- FORCE
	D.Shove = { s = "cone", r = 10, dot = 0.5, push = 10, act = function(c)
		-- fully charged it throws you off a wall or the ground instead, when that is what you look at
		if not c.full then return end
		local hit = A.wall(c.f.root.Position, c.f.root.Position + c.aim * 8)
		if hit and not A.aimed(c.f, c.dir, 10) then A.dash(c.f, -c.dir, 14, { up = 38, time = 0.5 }) end
	end }
	D.Aegis = { act = function(c) A.shield(c, c.f, c.full and 30 or 18, 8) end }
	D.GatherStones = { act = function(c) A.next(c, 8, { count = c.full and 2 or 1, only = "heavy", damage = 5, fn = function(_, g, a) A.FX.damagePoise(g, (a.atk.Poise or 0) * 0.3) end }) end }
	D.LongStep = { act = function(c) A.dash(c.f, c.dir, c.full and 35 or 20, { up = c.full and 34 or 24, time = c.full and 0.8 or 0.55 }) end }
	D.Heavier = { s = "bolt", r = 40, thrown = true, react = "flinch", hit = function(c, g)
		A.mod(g, "Heavier", 5, { bad = true, by = c.f, attr = "Heavier", value = c.full and 2 or 1 }) -- the dodge in CombatServer and the climbing on the client read it
	end }
	D.Lift = { s = "bolt", r = 30, grab = true, hold = 0.9, hit = function(c, g)
		A.toss(g, c.full and c.dir or UP, c.full and 15 or 0, 26)
	end }
	D.StonesThrow = { s = "bolt", r = 50, thrown = true, react = "stagger" }
	D.ReturnToSender = { act = function(c)
		for _, g in ipairs(c.full and A.friends(c.f, 6) or { c.f }) do A.mod(g, c.id, 0.5, { good = true, sender = c, attr = "Mirror" }) end
	end }
	D.Down = { s = "around", r = 12, react = "down", push = 0, act = function(c)
		if c.full then
			for _, g in ipairs(A.near(c.f, c.f.root.Position, 30, 40)) do
				if A.FX.airborne(g) and A.gap(c.f, g) > 12 then A.blow(c, g, { damage = c.def.damage / 2, poise = c.def.poise, react = "down" }) end
			end
		end
	end }
	D.MountainOnYourBack = { s = "bolt", r = 35, react = "none", full = { s = "spot", r = 35, w = 6 }, hit = function(c, g)
		A.mod(g, "Mountain", 2, { bad = true, by = c.f, speed = 0.5, noDodge = true, noSprint = true, attr = "NoJump" })
	end }

	----------------------------------------------------------------- ASH
	D.GreyTouch = { s = "bolt", r = 30, thrown = true, hit = function(c, g)
		local m, s = -A.gain(g, "mana", -12), -A.gain(g, "stamina", -8)
		if c.full then
			A.gain(c.f, "mana", m)
			A.gain(c.f, "stamina", s)
		end
	end }
	D.CloakOfAsh = { act = function(c) A.mod(c.f, c.id, c.full and 7 or 4, { good = true, veil = 15, attr = "Veil", value = 15 }) end }
	D.WhyGoOn = { s = "bolt", r = 40, thrown = true, hit = function(c, g) A.mod(g, "WhyGoOn", 6, { bad = true, by = c.f, regen = 0.6, attr = c.full and "ManaSlow" or nil, value = 0.6 }) end }
	D.Dull = { s = "bolt", r = 35, thrown = true, hit = function(c, g)
		local left = c.full and 5 or 3
		A.mod(g, "Dull", 20, { bad = true, by = c.f, deal = 0.8, onDeal = function(x)
			left -= 1
			if left <= 0 then A.unmod(x, "Dull", true) end
		end })
	end }
	D.WeightOfYears = { s = "bolt", r = 30, hold = 0.6, full = { s = "spot", r = 30, w = 5 } }
	D.LongSorrow = { s = "spot", r = 30, w = 6, full = { w = 9 }, react = "none", act = function(c)
		c.free = {}
		A.later(0.05, function()
			A.zone(c, { at = c.at, radius = c.deed.w, time = 6, every = 0.1, each = function(g)
				if not c.free[g] then A.mod(g, "Sorrow", 0.3, { bad = true, by = c.f, regen = 0, attr = "ManaSlow", value = 0 }) end
			end })
		end)
	end, onParried = function(c, g) c.free[g] = true end }
	D.Colourless = { s = "bolt", r = 40, react = "stagger", hit = function(c, g) A.mod(g, "Colourless", c.full and 11 or 8, { bad = true, by = c.f, deal = 0.85, attr = "Colourless" }) end }

	----------------------------------------------------------------- LIGHT WEAPONS
	D.Viper = { s = "cone", r = 6, dot = 0.6, n = 3, gap = 0.22, lunge = 5 }
	D.HeelCut = { s = "cone", r = 6, dot = 0.5, low = true, lunge = 5, hit = function(c, g) A.slow(c, g, 0.25, 3) end }
	D.CutTheBreath = { s = "cone", r = 5, dot = 0.6, one = true, lunge = 5, start = function(c)
		c.was = c.target and A.casting(c.target)
	end, hit = function(c, g) A.drop(g, "hit") A.mod(g, "Breath", 0.6, { bad = true, by = c.f, silent = true }) end }
	D.ReverseGrip = { act = function(c) A.mod(c.f, c.id, 6, { good = true, nextBlow = true, count = math.huge, fn = function(_, g, a) if a.kind == "light" then A.FX.damagePoise(g, 5) end end }) end }
	D.RoundTheSide = { needs = true, pick = true, r = 8, act = function(c)
		local g = c.target
		local off = flat(c.f.root.Position - g.root.Position)
		local side = off.Magnitude > 0.1 and Vector3.new(-off.Z, 0, off.X).Unit or g.root.CFrame.RightVector
		A.place(c.f, g.root.Position + side * 4, g.root.Position)
	end }
	D.EmptySleeve = { now = true, stay = 0.6, act = function(c) A.wait(c, 0.6, function(by)
		A.place(c.f, by.root.Position - by.root.CFrame.LookVector * 4, by.root.Position)
		second(c, by, 0.3, { damage = c.def.damage, poise = c.def.poise, react = "stagger" })
	end) end }
	D.ThroughAndOut = { s = "line", r = 14, w = 4, after = function(c) A.dash(c.f, c.f.root.CFrame.LookVector, 15, { time = 0.25 }) end }
	D.RainOfPoints = { s = "cone", r = 7, dot = 0.6, n = 8, gap = 0.12, lunge = 4 }
	D.OneThinLine = { s = "line", r = 20, w = 4, react = "stagger" }

	----------------------------------------------------------------- MEDIUM WEAPONS
	D.LongThrust = { s = "line", r = 8, w = 3, lunge = 10, one = true }
	D.WheelCut = { s = "around", r = 8, push = 5, react = "stagger", body = "Heavy" }
	D.BeatAside = { s = "cone", r = 7, dot = 0.6, one = true, lunge = 4, hit = function(c, g) A.mod(g, "BeatAside", 0.6, { bad = true, by = c.f, noGuard = true }) end }
	D.PassingStep = { needs = true, pick = true, r = 10, act = function(c)
		local g = c.target
		A.place(c.f, g.root.Position + away(c, g) * 4, g.root.Position)
	end }
	D.HighGuard = { act = function(c)
		local n = 0
		A.mod(c.f, c.id, 5, { good = true, wideGuard = true, nextBlow = true, count = 1, onBlock = function() n = math.min(5, n + 1) end, damage = function() return n end })
	end }
	D.Moulinet = { s = "cone", r = 8, dot = 0.4, n = 2, gap = 0.4, all = true, lunge = 4, react = "stagger" }
	D.HiltAndEdge = { s = "cone", r = 6, dot = 0.6, one = true, lunge = 4, react = "stagger", body = "Heavy" }
	D.ChooseYourEnding = { s = "cone", r = 8, dot = 0.5, n = 3, gap = 0.4, all = true, lunge = 5, react = "stagger", each = function(c, i)
		if i == 3 then
			-- how you move picks the ending: forward a thrust, standing an overhead blow, back a leap away
			local v = flat(c.f.root.AssemblyLinearVelocity)
			local ahead = v.Magnitude > 2 and v.Unit:Dot(c.f.root.CFrame.LookVector) or 0
			if ahead > 0.3 then A.dash(c.f, c.f.root.CFrame.LookVector, 5, { time = 0.15 }) elseif ahead < -0.3 then A.dash(c.f, -c.f.root.CFrame.LookVector, 10, { up = 16, time = 0.35 }) end
		end
	end }
	D.EveningCut = { s = "cone", r = 14, dot = 0.2, react = "stagger", body = "Heavy" }

	----------------------------------------------------------------- HEAVY WEAPONS
	D.FellingBlow = { s = "line", r = 8, w = 4, react = "stagger", lunge = 4 }
	D.LowSweep = { s = "around", r = 7, low = true, react = "down", push = 1 }
	D.NotMoving = { act = function(c) A.mod(c.f, c.id, 1.5, { good = true, steady = true, kinds = LIGHT_BLOWS }) end }
	D.DragAndRun = { act = function(c)
		A.dash(c.f, c.dir, 20, { time = 0.7 })
		A.next(c, 2.7, { count = 1, only = "heavy", damage = 5 })
	end }
	D.SplitTheGround = { s = "line", r = 20, w = 4, react = "stagger" }
	D.GraveDigger = { s = "cone", r = 8, dot = 0.5, one = true, lunge = 4, hold = 0.7, hit = function(c, g) A.toss(g, UP, 0, 34) end }
	D.GuardCrusher = { s = "line", r = 8, w = 4, react = "stagger", lunge = 4 }
	D.HammerFall = { s = "around", r = 8, lunge = 16, leap = 34, react = "stagger", push = 4 }
	D.WorldSplitter = { s = "line", r = 30, w = 6, react = "down", act = function(c)
		A.zone(c, { at = c.f.root.Position + c.f.root.CFrame.LookVector * 15, radius = 15, width = 6, dir = c.f.root.CFrame.LookVector, time = 5, every = 0.2, each = function(g) A.slow(c, g, 0.3, 0.4) end })
	end }

	----------------------------------------------------------------- BRAWLER
	D.BodyBlow = { s = "cone", r = 5, dot = 0.6, one = true, lunge = 4, hit = function(c, g) A.gain(g, "stamina", -8) end }
	D.BullRush = { act = function(c)
		A.mod(c.f, c.id, 0.6, { good = true, steady = true, once = true })
		A.dash(c.f, c.dir, 12, { time = 0.35 })
	end }
	D.OneTwoBreak = { s = "cone", r = 5.5, dot = 0.5, n = 3, gap = 0.25, lunge = 4, react = "stagger" }
	D.RollWithIt = { act = function(c) A.mod(c.f, c.id, 1, { good = true, takeBlow = 0.6, onHurt = function(f) A.gain(f, "stamina", 10) end }) end }
	D.Headbutt = { s = "cone", r = 4.5, dot = 0.6, one = true, react = "stagger", lunge = 3, hit = function(c, g) c.f.hum.Health = math.max(1, c.f.hum.Health - 3) A.FX.hurt(g, 3, c.f, { Ill = "Headbutt" }) end }
	D.Haymaker = { s = "cone", r = 6, dot = 0.4, react = "stagger", push = 4, lunge = 5, body = "Heavy" }
	D.LiverShot = { s = "cone", r = 5, dot = 0.6, one = true, lunge = 4, hit = function(c, g) A.later(0.5, function() if A.alive(g) then A.mod(g, "Liver", 0.7, { bad = true, by = c.f, noDodge = true, noSprint = true }) end end) end }
	D.ClinchAndKnee = { s = "cone", r = 5, dot = 0.6, one = true, grab = true, lunge = 3, damage = 4.4, hold = 1.1, stay = 1, hit = function(c, g)
		-- the first knee can be answered: parried, the target is free
		for i = 1, 2 do
			A.later(0.4 * i, function()
				if c.freed or not A.alive(g) or not A.alive(c.f) then return end
				A.blow(c, g, { damage = c.def.damage * 0.33, poise = 6, answer = "G", react = "none", parried = function(x)
					c.freed = true
					A.free(x)
				end })
			end)
		end
	end }
	D.IronJaw = { act = function(c) A.mod(c.f, c.id, 5, { good = true, steady = true, once = true, kinds = { heavy = true, skill = true, air = true, finisher = true } }) end }
	D.FlyingKnee = { s = "cone", r = 6, dot = 0.4, one = true, lunge = 14, leap = 18, react = "stagger" }
	D.HundredFists = { s = "cone", r = 5.5, dot = 0.5, n = 12, gap = 0.12, lunge = 4, each = function(c, i)
		if i == 12 and (c.landed or 0) >= 11 then c.deed = table.clone(c.deed) c.deed.push = 15 c.deed.react = "stagger" end
	end }
	D.LightsOut = { s = "cone", r = 6, dot = 0.5, one = true, react = "down", push = 8, lunge = 6, body = "Heavy" }

	----------------------------------------------------------------- WRESTLER
	D.HipThrow = { s = "cone", r = 4.5, dot = 0.5, one = true, grab = true, react = "down", push = 8 }
	D.AnklePick = { s = "cone", r = 6, dot = 0.5, one = true, grab = true, lunge = 5, react = "down", push = 0 }
	D.CatchTheWrist = { stay = 0.5, act = function(c) A.wait(c, 0.5, function(by)
		if A.has(by, "Thrown") then return end
		A.mod(by, "Thrown", 8)
		A.FX.hurt(by, 12 * c.power, c.f, { Ability = c.id })
		A.knock(by, -away(c, by), 6)
	end, function(by) return by.weapon == "Fists" or A.classOf(by) == "Light" or by.weapon == "Sword" end) end }
	D.Suplex = { s = "cone", r = 4.5, dot = 0.4, one = true, grab = true, react = "down", push = 0, lunge = 3 }
	D.ChokeHold = { s = "cone", r = 4.5, dot = 0.4, one = true, grab = true, lunge = 3, hold = 2, stay = 2, hit = function(c, g)
		A.mod(g, "Choke", 2, { bad = true, by = c.f, every = 0.25, fn = function(x) if A.casting(c.f) == c then A.gain(x, "stamina", -3.75) else A.free(x) A.unmod(x, "Choke", true) end end })
	end }
	D.WallMeetsFace = { s = "cone", r = 5, dot = 0.5, one = true, grab = true, react = "stagger", push = 15, lunge = 3, hit = function(c, g)
		if A.wall(g.root.Position, g.root.Position + away(c, g) * 16) then
			A.later(0.3, function() if A.alive(g) then hurt(c, g, 8) A.stop(g, 0.55) end end)
		end
	end }
	D.SwingRound = { s = "cone", r = 5, dot = 0.4, one = true, grab = true, react = "down", push = 14, lunge = 3, hit = function(c, g)
		for _, x in ipairs(A.near(c.f, g.root.Position + away(c, g) * 7, 6)) do if x ~= g then A.blow(c, x, { damage = 10, poise = 15, react = "down" }) end end
	end }
	D.FromTheTop = { s = "around", r = 5, react = "down", lunge = 14, leap = 6, only = function(c) return c.high end, start = function(c)
		c.high = A.height(c.f) >= 5
		if not c.high then A.FX.say(c.f, "You need to jump from somewhere high.") end
	end }
	D.Piledriver = { s = "cone", r = 4.5, dot = 0.5, one = true, grab = true, react = "down", push = 0, lunge = 3, body = "Heavy" }
	D.ThrowTheWorld = { s = "line", r = 40, w = 6, react = "down", push = 6, body = "Heavy" }

	----------------------------------------------------------------- GODLESS
	D.LongChain = { s = "around", r = 16, push = 3, body = "Heavy" }
	D.ZeroDistance = { act = function(c) A.dash(c.f, c.dir, 30, { time = 0.5 }) end }
	D.CutTheSpell = { s = "cone", r = 8, dot = 0.3, one = true, start = function(c)
		A.mod(c.f, c.id, c.def.windup + 0.15, { sender = c, breaks = true })
	end, hit = function(c, g) A.drop(g, "hit") A.mod(g, "Breath", 1.5, { bad = true, by = c.f, silent = true }) end }
	D.LeaveItIn = { s = "cone", r = 6, dot = 0.6, one = true, lunge = 4, hit = function(c, g)
		A.mod(c.f, c.id, 8, { again = function()
			if not A.alive(g) or A.gap(c.f, g) > 6 then return end
			A.unmod(c.f, c.id, true)
			A.FX.hurt(g, 10 * c.power, c.f, { Ability = c.id })
			A.bleed(c, g, 3, 3)
		end })
	end }
	D.KickOffTheAir = { act = function(c)
		A.dash(c.f, c.dir, 10, { up = 34, time = 0.3 })
		A.mod(c.f, c.id, 3, { again = function(aim)
			A.unmod(c.f, c.id, true)
			A.dash(c.f, flat(aim).Unit, 10, { up = 34, time = 0.3 })
		end })
	end }
	D.WhereItWillBe = { act = function(c) A.mod(c.f, c.id, 5, { good = true, attr = "Foresight" }) end }
	D.ReelIn = { s = "bolt", r = 25, grab = true, react = "stagger", hit = function(c, g)
		if (g.scale or 1) > 1.5 then A.dash(c.f, away(c, g), A.gap(c.f, g) - 2, { time = 0.35 }) else A.pull(c, g, 22) end
	end }
	D.JustStrength = { s = "cone", r = 7, dot = 0.5, one = true, lunge = 4, react = "down", push = 25, body = "Heavy" }
	D.EveryStepCounts = { act = function(c)
		local n = 0
		A.mod(c.f, c.id, 6, { good = true, nextBlow = true, count = 1, onDodge = function(_, _, into) if into <= 0.12 then n += 5 end end, damage = function() return n end })
	end }
	D.EverythingIHave = { s = "cone", r = 8, dot = 0.4, n = 4, gap = 0.25, all = true, free = false, lunge = 6, react = "stagger", body = "Heavy" }

	----------------------------------------------------------------- STRENGTH, DEXTERITY, ENDURANCE
	D.Stomp = { s = "around", r = 7, low = true, react = "stagger", body = "Heavy" }
	D.NearestThing = { s = "bolt", r = 35, thrown = true, react = "stagger" }
	D.WarShout = { act = function(c) for _, g in ipairs(A.near(c.f, c.f.root.Position, 15)) do A.mod(g, "WarShout", 6, { bad = true, by = c.f, shaken = 1.1 }) end end }
	D.BreakLoose = { evenHeld = true, act = function(c)
		A.cleanse(c.f)
		for _, g in ipairs(A.near(c.f, c.f.root.Position, 6)) do A.push(g, away(c, g), 6) end
	end }
	D.Overpower = { s = "cone", r = 6, dot = 0.5, one = true, lunge = 3, hold = 0.9, body = "Heavy" }
	D.ShakeTheEarth = { s = "around", r = 5, n = 3, gap = 0.45, all = true, low = true, react = "stagger", body = "Heavy", each = function(c, i) c.deed = table.clone(c.deed) c.deed.r = i * 5 end }
	D.SideStep = { whileSwinging = true, act = function(c)
		local v, right = flat(c.f.root.AssemblyLinearVelocity), c.f.root.CFrame.RightVector
		A.dash(c.f, v:Dot(right) < 0 and -right or right, 5, { time = 0.12 })
	end }
	D.CartwheelKick = { s = "cone", r = 6, dot = 0.4, lunge = 5, start = function(c) A.mod(c.f, c.id, 0.5, { good = true, overLow = true }) end }
	D.WallSpring = { s = "cone", r = 6, dot = 0.3, one = true, lunge = 12, leap = 20, react = "stagger", only = function(c) return c.sprung end, start = function(c)
		for _, d in ipairs({ -c.dir, Vector3.new(c.dir.Z, 0, -c.dir.X), Vector3.new(-c.dir.Z, 0, c.dir.X) }) do
			if A.wall(c.f.root.Position, c.f.root.Position + d * 5) then c.sprung = true end
		end
		if not c.sprung then A.FX.say(c.f, "You need a wall or a tree behind you.") end
	end }
	D.SpinningHeel = { s = "cone", r = 6, dot = 0.4, one = true, lunge = 4, react = "stagger", overGuard = true }
	D.Flicker = { act = function(c)
		A.dash(c.f, c.dir, 6, { time = 0.12, slip = 0.1 })
		local left = 2
		A.mod(c.f, c.id, 1.5, { again = function(aim)
			left -= 1
			A.dash(c.f, flat(aim).Unit, 6, { time = 0.12, slip = 0.1 })
			if left <= 0 then A.unmod(c.f, c.id, true) end
		end })
	end }
	D.PlantYourFeet = { act = function(c) A.mod(c.f, c.id, 3, { good = true, anchor = true }) end }
	D.ShoulderCheck = { s = "cone", r = 4.5, dot = 0.5, one = true, lunge = 5, push = 4, react = "stagger", start = function(c) A.mod(c.f, c.id, 0.5, { good = true, take = 0.4 }) end }
	D.Outlast = { act = function(c)
		A.mod(c.f, c.id, 5, { good = true, every = 0.5, fn = function(f) A.gain(f, "stamina", 3.5) end, onSwing = function(f) A.unmod(f, c.id, true) end })
	end }
	D.RollingStone = { s = "around", r = 4, react = "down", lunge = 18, n = 1 }
	D.Shell = { act = function(c) A.mod(c.f, c.id, 2, { good = true, take = 0.2, speed = 0, steady = true, attr = "NoJump" }) end }
	D.Unstoppable = { act = function(c)
		A.mod(c.f, c.id, 4, { good = true, steady = true, sturdy = true, speed = 1.45, every = 0.2, fn = function(f)
			for _, g in ipairs(A.near(f, f.root.Position + f.root.CFrame.LookVector * 2, 3)) do A.push(g, away(c, g), 5) end
		end, onSwing = function(f) A.unmod(f, c.id, true) end })
	end }

	----------------------------------------------------------------- VIGOR, INTELLIGENCE, WILLPOWER
	D.Grit = { act = function(c) A.mod(c.f, c.id, 4, { good = true, take = 0.85 }) end }
	D.ReturnTheFavour = { s = "cone", r = 7, dot = 0.5, one = true, lunge = 5, react = "stagger", damage = function(c) return c.def.damage + math.min(10, math.floor(A.recent(c.f, 5) / 5)) end }
	D.WalkThroughIt = { act = function(c)
		A.mod(c.f, c.id, 0.9, { good = true, steady = true, sturdy = true })
		A.dash(c.f, c.dir, 12, { time = 0.8 })
	end }
	D.SecondHeart = { act = function(c) A.mod(c.f, c.id, 6, { good = true, every = 1, fn = function(f) A.heal(c, f, 2.5) end, onHurt = function(f) A.unmod(f, c.id, true) end }) end }
	D.TooStubborn = { act = function(c) A.mod(c.f, c.id, 3, { good = true, stubborn = true, attr = "Stubborn" }) end }
	D.NameTheWeakness = { s = "bolt", r = 30, react = "none", damage = 0.1, hit = function(c, g)
		A.next(c, 12, { count = 1, damage = function(_, x) return x == g and 6 or 0 end })
		A.mod(g, "Named", 12, { bad = true, by = c.f, attr = "Named", woundMore = 0.1 })
	end }
	D.SnareSeal = { now = true, act = function(c)
		local z
		z = A.zone(c, { at = A.ground(c.f, c.dir, 8), radius = 3, time = 30, wait = 1, every = 0.1, hidden = true, each = function(g)
			z.gone = true
			strikeAt(c, z.at, 3.5, 0.5, { damage = c.def.damage, poise = c.def.poise, on = function(x) A.stop(x, 0.8) end })
		end })
	end }
	D.CalledShot = { act = function(c)
		-- press again to change the guess: light, heavy, spell
		local names, n = { "light", "heavy", "spell" }, 1
		A.FX.say(c.f, "You name a light attack.")
		A.mod(c.f, c.id, 3, { good = true, again = function()
			n = n % 3 + 1
			A.FX.say(c.f, "You name a " .. names[n] .. (n == 3 and "." or " attack."))
		end, onParry = function(f, by, a)
			local kind = a.kind == "spell" and 3 or (a.kind == "light" or a.kind == "sprint") and 1 or 2
			A.unmod(f, c.id, true)
			if kind == n then A.later(0, function() A.FX.hurt(by, 10 * c.power, f, { Ability = c.id }) end) else A.gain(f, "stamina", -10) end
		end })
	end }
	D.MirrorLesson = { act = function(c)
		local best, at
		A.FX.each(function(g)
			if g ~= c.f and g.last and g.last ~= "MirrorLesson" and (g.root.Position - c.f.root.Position).Magnitude <= 30 and A.now() - g.lastAt < 15 and g.lastAt > (at or 0) then best, at = g.last, g.lastAt end
		end)
		if not best then return A.refund(c, "Nobody here has used one.") end
		A.mod(c.f, c.id, 15, { good = true, again = function(aim)
			A.unmod(c.f, c.id, true)
			local deed = D[best]
			A.show(c.f.root.Position, "Sign", { char = c.f.char, id = best, answer = A.answerOf(best), time = math.max(0.3, A.windupOf(best)), shape = deed.s or "around", r = deed.w or deed.r or 4, dir = aim })
			A.later(math.max(0.3, A.windupOf(best)), function() if A.alive(c.f) then A.use(c.f, best, aim, false, 0.8) end end)
		end })
	end }
	D.StartOver = { act = function(c)
		local pick, most = nil, A.now()
		for id, at in pairs(A.readyAt(c.f)) do
			if id ~= c.id and at > most and A.kindOf(id) ~= "U" then pick, most = id, at end
		end
		if not pick then return A.refund(c, "Everything is ready.") end
		A.setReady(c.f, pick, A.now())
	end }
	D.SteelGaze = { s = "bolt", r = 25, react = "none", damage = 0.1, hit = function(c, g) A.mod(g, "Gaze", 3, { bad = true, by = c.f, noSprint = true, attr = "GazeOf", value = c.f.char.Name }) end }
	D.SteadyBreath = { act = function(c) A.cleanse(c.f) end }
	D.Refuse = { act = function(c) A.cleanse(c.f) A.mod(c.f, c.id, 1, { good = true, sturdy = true, steady = true }) end }
	D.GetUp = { act = function(c)
		local g = A.aimed(c.f, c.dir, 20, 0.3, "fallen")
		if not g then return A.refund(c, "No fallen friend there.") end
		A.FX.raise(g, 15)
	end }
	D.HeavyPresence = { s = "around", r = 12, hold = 0.5 }
	D.NotYours = { act = function(c)
		for _, m in ipairs(A.cleanse(c.f)) do
			if m.by and A.alive(m.by) and not m.ends then
				local left = m.till - A.now()
				local copy = table.clone(m)
				copy.by = c.f
				if left > 0 then A.mod(m.by, m.name, left, copy) end
			end
		end
	end }

	----------------------------------------------------------------- TWO PATHS
	D.BladeAndWord = { s = "cone", r = 7, dot = 0.5, one = true, lunge = 4, act = function(c)
		local id = A.slotOf(c.f, 2)
		if id and id ~= c.id and A.isSpell(id) and D[id] and A.kindOf(id) == "C" then
			local cost = A.costOf(id) / 2
			if not c.f.player or (c.f.char:GetAttribute("Mana") or 0) >= cost then
				A.gain(c.f, "mana", -cost)
				A.later(0.35, function() if A.alive(c.f) then A.use(c.f, id, c.f.root.CFrame.LookVector, false, 0.5) end end)
			end
		end
	end }
	D.ThrownSign = { s = "bolt", r = 30, act = function(c)
		local at = c.target and c.target.root.Position - away(c, c.target) * 3.5 or A.ground(c.f, c.dir, 25) + UP * 3
		A.place(c.f, at, at + c.dir)
	end }
	D.FallingMountain = { s = "line", r = 9, w = 5, lunge = 5, react = "stagger", body = "Heavy" }
	D.Duel = { needs = true, pick = true, r = 30, act = function(c)
		local g = c.target
		A.mod(c.f, c.id, 10, { good = true, deal = 0.75, only = g, duel = g, takeOther = 0.75 })
		A.mod(g, c.id, 10, { deal = 0.75, only = c.f, duel = c.f, takeOther = 0.75 })
	end }
	D.BattleMedic = { act = function(c)
		local g = A.aimed(c.f, c.dir, 25, 0.3, "fallen")
		if not g then return A.refund(c, "No fallen friend there.") end
		local back = -away(c, g)
		A.dash(c.f, away(c, g), A.gap(c.f, g), { time = 0.35 })
		A.later(0.45, function()
			A.dash(c.f, back, 15, { time = 0.5 })
			A.toss(g, back, 15, 4)
		end)
	end }
	D.CounterTackle = { now = true, stay = 1, act = function(c) A.wait(c, 1, function(by)
		A.dash(c.f, away(c, by), A.gap(c.f, by), { time = 0.2 })
		second(c, by, 0.3, { damage = c.def.damage, poise = c.def.poise, react = "down" })
	end) end }
	D.FeatherAndStone = { s = "line", r = 9, w = 5, lunge = 10, leap = 26, react = "stagger", body = "Heavy" }
	D.SmokeAndTeeth = { act = function(c)
		A.mod(c.f, c.id, 1.5, { good = true, veil = 0, attr = "Veil", value = 0, nextBlow = true, count = 1, damage = 6 })
	end }

	return { ById = D }
end
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.AbilityFX', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: draws abilities on this client: the seal that fills while a spell is charged, the sign that says how to answer it, where it lands, and what lies on the ground or on a fighter. Cosmetic only.
-- Dependencies: AbilityDeck (school, answer), ProgressionConfig (times), ElysiumTheme through ElysiumUI (colours), ObjectPool, QualityService. Pictures: none, everything is drawn from thin frames.
-- Public API: charge(d), sign(d), land(d), drop(d), zone(d), quake(d), crawl(d), spark(d), blink(d), parried(d), line(char, reach, seconds), watch(char) -> stop, stats(), stop().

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
	local def = Deck.ById[id]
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
	outline(g.moving, Deck.ById[d.id].answer, CFG.Stroke, color)
	local parts = g.moving:GetChildren()
	local t0 = os.clock() - (d.held or 0)
	local most = CAST.Full + CAST.HoldFor + 1.5
	add("charge", d.char, function(t)
		local r = rootOf(d.char)
		if not r or t - t0 > most then return false end
		g.part.CFrame = CFrame.new(sealAt(r))
		local u = math.clamp((t - t0) / CAST.Full, 0, 1)
		for i, s in ipairs(parts) do (s :: any).BackgroundTransparency = u * #parts >= i and 0 or 0.85 end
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
			if not Deck.ById[d.id].magic then dir = flat(r.CFrame.LookVector) end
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
	local def = Deck.ById[d.id]
	if not (root and def) or not near(d.at or root.Position) then return end
	if not d.back then clear("charge", d.char) end
	local color = colorOf(d.id)
	local now = os.clock()
	local function one(ends: number, seconds: number, first: boolean)
		if d.target then
			closing(d, d.target, CFG.TargetSize, color, ends, seconds, false)
			if def.magic then fly(d.char, d.target, d.id, ends, seconds) end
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
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionKit', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the building blocks the character screens share: the page grid for wide screens and phones, pictures, rows, tracks, flags.
-- Dependencies: ElysiumUI (and through it ElysiumTheme: every colour, size and time), ProgressionArt.
-- Public API: layout(), stage(root), text, picture, prose, track, scroll, pair, rule, flag, rarity, press, button, ground, arrive, clear, count.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local Art = require(script.Parent:WaitForChild("ProgressionArt")) :: any
local Col = UI.Color

local Kit = { UI = UI }

---------------------------------------------------------------------------
-- The grid. The screens were drawn at 1600 x 900, and at 844 x 390 for phones; the stage keeps that height and is as
-- wide as the screen allows.
---------------------------------------------------------------------------
export type Layout = { [string]: any }
local WIDE: Layout = {
	phone = false, height = 900, least = 1600,
	margin = 28, top = 28, left = 408, right = 408, pad = 24, tabHeight = 46, picture = 236, footer = 74,
	row = 46, gap = 10, tiles = 3, tileHeight = 126, tilePicture = 82, jobPicture = 76, jobHeight = 112,
	slot = 122, slotPicture = 92, slotRows = 1, centre = 660,
	card = { lift = 10, top = 168, height = 548, width = 324, gap = 24, picture = 234, pad = 24 },
}
local PHONE: Layout = {
	phone = true, height = 390, least = 844,
	margin = 0, top = 46, left = 300, right = 288, pad = 14, tabHeight = 46, picture = 92, footer = 56,
	row = 46, gap = 6, tiles = 2, tileHeight = 100, tilePicture = 58, jobPicture = 56, jobHeight = 90,
	slot = 52, slotPicture = 52, slotRows = 2, centre = 246,
	card = { lift = 4, top = 52, height = 268, width = 270, peek = 238, gap = 8, picture = 88, pad = 12 },
}

-- the layout for this screen and the scale that fits it
function Kit.layout(): (Layout, number)
	local camera = workspace.CurrentCamera
	local v = camera and camera.ViewportSize or Vector2.new(1920, 1080)
	local L = (v.Y < 560 or v.X < 900) and PHONE or WIDE
	return L, math.min(v.Y / L.height, v.X / L.least) * (L.phone and 1 or UI.Settings.UIScale or 1)
end

-- a frame inside a UI.screen root, in the units of the layout
function Kit.stage(root: any): (Frame, Layout)
	local L, scale = Kit.layout()
	local base = root:FindFirstChildOfClass("UIScale")
	local s = scale / (base and base.Scale or 1)
	local stage = UI.new("Frame", { Name = "Stage", BackgroundTransparency = 1, Size = UDim2.fromScale(1 / s, 1 / s), Parent = root })
	UI.new("UIScale", { Scale = s, Parent = stage })
	return stage, L
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
-- a style of ElysiumTheme.Type; on a phone the style's phone size
function Kit.text(L: Layout, kind: string, text: string, props: any?): any
	local t = UI.Type[kind]
	local size = L.phone and t.phone or t.size
	local p = props or {}
	p.TextSize = p.TextSize or size
	p.Size = p.Size or UDim2.new(1, 0, 0, math.ceil(size * 1.35))
	return UI.text(kind, text, p)
end
-- a paragraph: as high as its text
function Kit.prose(L: Layout, kind: string, text: string, props: any?): any
	local p = props or {}
	p.TextWrapped, p.AutomaticSize, p.TextYAlignment = true, Enum.AutomaticSize.Y, Enum.TextYAlignment.Top
	p.Size = p.Size or UDim2.new(1, 0, 0, 0)
	p.LineHeight = 1.12
	return Kit.text(L, kind, text, p)
end

---------------------------------------------------------------------------
-- Pictures, tracks, flags
---------------------------------------------------------------------------
function Kit.picture(key: string, props: any): any
	local id = Art.image(key)
	local frame: any
	if id then
		frame = UI.new("ImageLabel", { Image = id, ScaleType = Enum.ScaleType.Crop, BackgroundColor3 = Col.Bg, BorderSizePixel = 0 })
		if Art.Part[key] then frame.ImageRectSize = Art.Part[key] end
	else
		frame = UI.new("Frame", { BackgroundColor3 = Col.Bg, BorderSizePixel = 0 })
		UI.image("Tailpiece", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.36), Parent = frame }, Col.Fog)
	end
	frame.Name = "Picture"
	for k, v in pairs(props) do if k ~= "Parent" then frame[k] = v end end
	frame.Parent = props.Parent
	return frame
end

-- a thin line that fills. set(part) moves it; set(part, true) puts it there at once
function Kit.track(height: number, props: any, color: any?): (any, (number, boolean?) -> ())
	local back = UI.new("Frame", { Name = "Track", BackgroundColor3 = Col.Rule, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, height) })
	local fill = UI.new("Frame", { Name = "Fill", BackgroundColor3 = color or Col.InkSoft, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), Parent = back })
	for k, v in pairs(props) do if k ~= "Parent" then back[k] = v end end
	back.Parent = props.Parent
	return back, function(part: number, now: boolean?)
		local size = UDim2.fromScale(math.clamp(part, 0, 1), 1)
		if now then fill.Size = size else UI.tween(fill, UI.Motion.Travel, { Size = size }) end
	end
end

function Kit.scroll(props: any, gap: number?): any
	local s = UI.new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = Col.Fog,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Selectable = false,
	})
	if gap then UI.list(s, gap) end
	for k, v in pairs(props) do if k ~= "Parent" then s[k] = v end end
	s.Parent = props.Parent
	return s
end

function Kit.rule(props: any?): any
	local r = UI.new("Frame", { Name = "Rule", BackgroundColor3 = Col.Rule, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1) })
	for k, v in pairs(props or {}) do if k ~= "Parent" then r[k] = v end end
	if props and props.Parent then r.Parent = props.Parent end
	return r
end

-- a name on the left, a number on the right
function Kit.pair(L: Layout, name: string, value: string, props: any?, color: any?): any
	local row = UI.new("Frame", { Name = "Pair", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, L.phone and 26 or 34) })
	Kit.text(L, "Soft", name, { Size = UDim2.new(0.7, 0, 1, 0), Parent = row })
	Kit.text(L, "Figure", value, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color or Col.Ink, Parent = row })
	for k, v in pairs(props or {}) do if k ~= "Parent" then row[k] = v end end
	if props and props.Parent then row.Parent = props.Parent end
	return row
end

-- a small filled word on a picture
function Kit.flag(L: Layout, text: string, color: any, parent: any): any
	local f = UI.new("Frame", { Name = "Flag", BackgroundColor3 = color, BorderSizePixel = 0, Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = parent })
	UI.corner(f, UI.RadiusXS)
	UI.padding(f, 0, 6)
	Kit.text(L, "Key", text, { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 10, TextColor3 = Col.OnAlarm, ZIndex = 3, Parent = f })
	return f
end

-- one to three wedges and the card's rarity in words
local RARITY = { Common = { 1, Col.InkSoft }, Rare = { 2, UI.Grade.superior.color }, Legendary = { 3, UI.Grade.masterwork.color } } :: { [string]: { any } }
function Kit.rarity(L: Layout, word: string, props: any?): any
	local r = RARITY[word] or RARITY.Common
	local row = UI.new("Frame", { Name = "Rarity", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16) })
	UI.list(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	UI.pips(r[1], r[2], row, 12)
	Kit.text(L, "Key", word, { LayoutOrder = 2, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextColor3 = r[2], Parent = row })
	for k, v in pairs(props or {}) do if k ~= "Parent" then row[k] = v end end
	if props and props.Parent then row.Parent = props.Parent end
	return row
end

---------------------------------------------------------------------------
-- Things to press
---------------------------------------------------------------------------
-- a bare button with a border; paint(on) shows whether it is the chosen one. plain: no border until hovered or chosen
function Kit.press(props: any, onClick: () -> (), plain: boolean?): (any, (boolean) -> (), any)
	local b = UI.new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = plain and Col.Wine or Col.Surface2, BackgroundTransparency = plain and 1 or 0, BorderSizePixel = 0 })
	local stroke = UI.stroke(b, Col.Rule, 1, plain and 1 or 0)
	local on, over = false, false
	local function paint()
		stroke.Color = on and Col.Wine or over and Col.WineSoft or Col.Rule
		stroke.Thickness = (on and not plain) and 2 or 1
		if plain then
			stroke.Transparency = on and 0 or 1
			UI.tween(b, UI.Motion.State, { BackgroundTransparency = on and UI.Alpha.Wash or over and 0.95 or 1 })
		else
			b.BackgroundColor3 = on and Col.Wine:Lerp(Col.Surface, UI.Alpha.Wash) or Col.Surface2
		end
	end
	b.MouseEnter:Connect(function() over = true paint() end)
	b.MouseLeave:Connect(function() over = false paint() end)
	UI.selectable(b)
	b.Activated:Connect(onClick)
	for k, v in pairs(props) do if k ~= "Parent" then b[k] = v end end
	b.Parent = props.Parent
	return b, function(chosen: boolean) on = chosen paint() end, stroke
end

function Kit.button(L: Layout, text: string, onClick: () -> (), props: any, variant: string?): (any, any)
	local b, label = UI.button(text, onClick, props, variant)
	label.TextSize = L.phone and 11 or 12
	if not variant then b.BackgroundColor3 = Col.Surface end
	return b, label
end

-- a button that stands on the world gets the plate's ground behind it
function Kit.ground(button: any)
	local g = UI.new("Frame", { Name = "Ground", BackgroundColor3 = Col.HudPlate, BackgroundTransparency = UI.Alpha.HudPlate, BorderSizePixel = 0, AnchorPoint = button.AnchorPoint, Position = button.Position, Size = button.Size, ZIndex = 0, Parent = button.Parent })
	UI.corner(g, UI.Radius)
	button.ZIndex = 2
end

-- new things arrive: they slide 8 px and are simply there afterwards
function Kit.arrive(frame: any, dx: number?, dy: number?)
	local at = frame.Position
	frame.Position = at + UDim2.fromOffset(dx or 0, dy or 0)
	UI.tween(frame, UI.Motion.Panel, { Position = at })
end

function Kit.clear(frame: any)
	for _, child in ipairs(frame:GetChildren()) do
		if child:IsA("GuiObject") then child:Destroy() end
	end
end

-- the key that uses the ability in a slot, as it is printed on this keyboard
function Kit.abilityKey(slot: number): string
	local keys = require(script.Parent:WaitForChild("ProgressionConfig")) :: any
	if UI.isTouch() then return tostring(slot) end
	if UI.isGamepad() then return keys.Abilities.PadNames[slot] end
	local name = keys.Abilities.Keys[slot]
	if name == "LeftAlt" then return "Alt" end
	local service = game:GetService("UserInputService")
	local ok, printed = pcall(service.GetStringForKeyCode, service, (Enum.KeyCode :: any)[name])
	return ok and type(printed) == "string" and printed ~= "" and string.upper(printed) or name
end
function Kit.count(n: number, one: string, many: string): string return n .. " " .. (n == 1 and one or many) end

return Kit
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionPages', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the four pages of the character window: stats, abilities, perk cards, jobs. Each draws the server's last state and asks for changes.
-- Dependencies: ProgressionKit (blocks and grid), ProgressionRules (previews with the server's own arithmetic), SkillData (job curve, weapon levels).
-- Public API: pages[name](ctx) -> { update(), first }. ctx: { stage, L, player, state(), ask(action, value), jobLevel(id), jobPart(id), openDraw(kind), knife() }.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(script.Parent:WaitForChild("ProgressionKit")) :: any
local Art = require(script.Parent:WaitForChild("ProgressionArt")) :: any
local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local D = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillData")) :: any
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData")) :: any
local UI, C, K = Kit.UI, R.C, D.K
local Col = UI.Color
local new, text, prose = UI.new, Kit.text, Kit.prose
local X, Y = Enum.AutomaticSize.X, Enum.AutomaticSize.Y
local Right, Centre = Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

local DECK_SHOWN = 60 -- cards listed in the deck, nearest first
local HOLD = { Wait = 0.4, Every = 0.07 } -- a held + keeps adding

local Pages: { [string]: (any) -> any } = {}

---------------------------------------------------------------------------
-- The two sides
---------------------------------------------------------------------------
-- left: header (small line, title, number), a scrolling list, a footer. On a phone the header gives its place to the list.
local function leftSide(ctx: any, small: string, title: string, footer: boolean): any
	local L = ctx.L
	local p = UI.panel({ Name = "Left", Position = UDim2.fromOffset(L.margin, L.top), Size = UDim2.new(0, L.left, 1, -L.top - L.margin), Parent = ctx.stage }, { frieze = not L.phone })
	local top = 0
	local side: any = { frame = p }
	if not L.phone then
		text(L, "Key", small, { Position = UDim2.fromOffset(L.pad, 32), Size = UDim2.new(1, -2 * L.pad, 0, 18), Parent = p })
		text(L, "PageTitle", title, { Position = UDim2.fromOffset(L.pad, 50), Size = UDim2.new(1, -2 * L.pad, 0, 34), Parent = p })
		side.number = text(L, "PageNumber", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -L.pad, 0, 34), Size = UDim2.fromOffset(150, 52), TextXAlignment = Right, Parent = p })
		top = 98
	end
	local foot = footer and L.footer or 0
	side.top = top
	side.list = Kit.scroll({ Name = "List", Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 1, -top - foot), Parent = p })
	if footer then
		side.foot = new("Frame", { Name = "Footer", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, foot), Parent = p })
		Kit.rule({ Parent = side.foot })
	end
	Kit.arrive(p, -8)
	return side
end

-- right: what is chosen. body scrolls, picture first; foot is as high as asked
local function rightSide(ctx: any): any
	local L = ctx.L
	local p = UI.panel({ Name = "Right", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -L.margin, 0, L.top), Size = UDim2.new(0, L.right, 1, -L.top - L.margin), Parent = ctx.stage })
	Kit.arrive(p, 8)
	local side: any = { frame = p }
	-- draws the chosen thing anew: returns the column to fill and the footer (nil when footHeight is 0)
	function side.open(picture: string, footHeight: number): (any, any)
		Kit.clear(p)
		local body = Kit.scroll({ Name = "Detail", Size = UDim2.new(1, 0, 1, -footHeight), Parent = p }, 0)
		Kit.picture(picture, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, L.picture), Parent = body })
		Kit.rule({ LayoutOrder = 2, Parent = body })
		local column = new("Frame", { Name = "Column", LayoutOrder = 3, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Y, Parent = body })
		UI.padding(column, L.phone and 10 or 18, L.pad)
		UI.list(column, L.phone and 6 or 10)
		local foot: any
		if footHeight > 0 then
			foot = new("Frame", { Name = "Footer", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, footHeight), Parent = p })
			Kit.rule({ Parent = foot })
		end
		return column, foot
	end
	return side
end

local function counter(): () -> number
	local n = 0
	return function(): number n += 1 return n end
end

-- the name line of a detail: a large name, and a number when it has one
local function nameLine(L: any, name: string, value: string?, order: number, parent: any, color: any?): any
	local row = new("Frame", { Name = "Name", LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Y, Parent = parent })
	prose(L, "ThingName", name, { Size = UDim2.new(value and 0.74 or 1, 0, 0, 0), Parent = row })
	if value then
		text(L, "ThingNumber", value, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.3, 0, 0, L.phone and 28 or 40), TextXAlignment = Right, TextColor3 = color or Col.Ink, Parent = row })
	end
	return row
end

-- the footer's sentence on the left and a button on the right
local function footLine(L: any, foot: any, words: string, button: string?, onClick: (() -> ())?, variant: string?, color: any?)
	local w = button and (L.phone and 84 or 116) or 0
	prose(L, "Soft", words, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, L.pad, 0.5, 0), Size = UDim2.new(1, -2 * L.pad - w - 8, 0, 0), TextColor3 = color or Col.InkSoft, Parent = foot })
	if button and onClick then
		Kit.button(L, button, onClick, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -L.pad, 0.5, 0), Size = UDim2.fromOffset(w, 44), Parent = foot }, variant)
	end
end

-- a plate under the character that says a hand is waiting
local function waitingPlate(ctx: any, words: string, kind: string, bottom: number): any
	local L = ctx.L
	local p = UI.panel({ Name = "Waiting", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, (L.left - L.right) / 2, 1, -bottom), Size = UDim2.fromOffset(L.phone and L.centre - 8 or 480, L.phone and 60 or 76), Visible = false, Parent = ctx.stage }, { plate = true })
	UI.stroke(p, Col.WineSoft)
	prose(L, "Reading", words, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, L.phone and 10 or 22, 0.5, 0), Size = UDim2.new(1, L.phone and -96 or -150, 0, 0), Parent = p })
	Kit.button(L, "Draw", function() ctx.openDraw(kind) end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, L.phone and -8 or -16, 0.5, 0), Size = UDim2.fromOffset(L.phone and 72 or 90, 46), Parent = p }, "primary")
	return p
end

---------------------------------------------------------------------------
-- CHARACTER
---------------------------------------------------------------------------
local VITALS = { { "Health", "Health", "Health" }, { "Stamina", "Stamina", "Stamina" }, { "Mana", "Mana", "Mana" } }

-- the weapons of a class this character has used: "Katana 24"
local function weaponsOf(player: Player, class: string): { { any } }
	local out = {}
	for weapon, of in pairs(K.Mastery.Class) do
		local xp = of == class and player:GetAttribute("WeaponXP_" .. weapon)
		if type(xp) == "number" then
			table.insert(out, { WEAPONS[weapon] and WEAPONS[weapon].Name or weapon, D.levelForXp("Weapon", xp) })
		end
	end
	table.sort(out, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
	return out
end

function Pages.Character(ctx: any): any
	local L, player = ctx.L, ctx.player
	local add: { [string]: number } = {} -- points placed here, not confirmed yet
	local chosen, takeBack = "Vigor", false
	local page: any = {}
	local left = leftSide(ctx, player:GetAttribute("CharacterName") or player.Name, "Combat Rating", true)
	local right = rightSide(ctx)
	UI.list(left.list, 0)

	local ratingLine, setRating
	if L.phone then
		local r = new("Frame", { LayoutOrder = 0, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Parent = left.list })
		text(L, "StatName", "Combat Rating", { Position = UDim2.fromOffset(L.pad, 0), Size = UDim2.new(0.7, 0, 0, 32), Parent = r })
		ratingLine = text(L, "StatValue", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -L.pad, 0, 0), Size = UDim2.fromOffset(70, 32), TextXAlignment = Right, Parent = r })
		local _, set = Kit.track(3, { Position = UDim2.fromOffset(L.pad, 34), Size = UDim2.new(1, -2 * L.pad, 0, 3), Parent = r })
		setRating = set
	else
		ratingLine = left.number
		local _, set = Kit.track(4, { Position = UDim2.fromOffset(L.pad, 94), Size = UDim2.new(1, -2 * L.pad, 0, 4), Parent = left.frame })
		setRating = set
		left.list.Position, left.list.Size = UDim2.fromOffset(0, 104), UDim2.new(1, 0, 1, -104 - L.footer)
	end

	local function wanted(id: string): number return (ctx.state().stats[id] or 0) + (add[id] or 0) end
	local function planned(): { [string]: number }
		local out = {}
		for _, id in ipairs(C.Stats.Order) do out[id] = wanted(id) end
		return out
	end
	local function pointsLeft(): number
		local s = ctx.state()
		return s.free - (R.spent(planned()) - R.spent(s.stats))
	end
	local function canAdd(id: string): boolean
		local v = wanted(id)
		return v < R.capOf(planned(), id) and pointsLeft() >= R.stepCost(v + 1)
	end

	-- rows
	local rows: { [string]: any } = {}
	local order = counter()
	local function plus(id: string): boolean
		if not canAdd(id) then return false end
		add[id] = (add[id] or 0) + 1
		if chosen ~= id then chosen, takeBack = id, false end
		page.update()
		return true
	end
	for _, g in ipairs(C.Stats.Groups) do
		local title = text(L, "Key", g.name, { LayoutOrder = order(), Size = UDim2.new(1, 0, 0, L.phone and 28 or 38), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = left.list })
		UI.padding(title, 0, L.pad)
		for _, id in ipairs(g.stats) do
			local holder = new("Frame", { Name = "Row", LayoutOrder = order(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, L.row), Parent = left.list })
			local row, paint = Kit.press({ Name = id, Position = UDim2.fromOffset(L.phone and 4 or 14, 0), Size = UDim2.new(1, L.phone and -8 or -28, 1, 0), Parent = holder }, function()
				chosen, takeBack = id, false
				page.update()
			end, true)
			local nameWidth = L.phone and 108 or 134
			text(L, "StatName", id, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, nameWidth, 1, 0), Parent = row })
			local barEnd = L.phone and 96 or 104
			local bar = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, nameWidth + 12, 0.5, -8), Size = UDim2.new(1, -nameWidth - 12 - barEnd, 0, 16), Parent = row })
			local _, set = Kit.track(4, { Position = UDim2.fromOffset(0, 10), Parent = bar })
			local marks = {}
			for i, at in ipairs({ 25, 50, 75 }) do
				marks[i] = { at = at, mark = text(L, "Mark", "\u{25BC}", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(at / 100, 0, 0, -2), Size = UDim2.fromOffset(12, 10), TextXAlignment = Centre, Parent = bar }) }
			end
			local value = text(L, "StatValue", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -52, 0, 0), Size = UDim2.new(0, 44, 1, 0), TextXAlignment = Right, Parent = row })
			local lock = text(L, "Key", "Locked", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(46, 16), TextXAlignment = Right, TextSize = 9, Visible = false, Parent = row })
			local button = Kit.button(L, "+", function() end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -2, 0.5, 0), Size = UDim2.fromOffset(44, 44), Parent = row })
			button.Label.TextSize = 20
			-- a tap adds one; holding keeps adding
			local held = 0
			button.InputBegan:Connect(function(input: any)
				local t = input.UserInputType
				if not (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonA) then return end
				held += 1
				local mine = held
				if not plus(id) then return end
				task.delay(HOLD.Wait, function()
					while held == mine and button.Parent and plus(id) do task.wait(HOLD.Every) end
				end)
			end)
			button.InputEnded:Connect(function() held += 1 end)
			button.MouseLeave:Connect(function() held += 1 end)
			rows[id] = { paint = paint, set = set, marks = marks, value = value, button = button, lock = lock, press = row }
		end
	end

	-- footer: points
	local pointsRow = new("Frame", { Name = "Points", BackgroundTransparency = 1, Position = UDim2.fromOffset(L.pad, 0), Size = UDim2.new(0.5, 0, 1, 0), Parent = left.foot })
	UI.list(pointsRow, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local points = text(L, "Points", "", { LayoutOrder = 1, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = X, Parent = pointsRow })
	local pointsText = text(L, "Soft", "", { LayoutOrder = 2, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = X, Parent = pointsRow })
	local undo = Kit.button(L, "Undo", function() table.clear(add) page.update() end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, L.phone and -96 or -132, 0.5, 0), Size = UDim2.fromOffset(L.phone and 60 or 74, 44), Parent = left.foot })
	local confirm = Kit.button(L, "Confirm", function()
		local want = table.clone(add)
		table.clear(add)
		ctx.ask("place", want)
	end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, L.phone and -8 or -L.pad, 0.5, 0), Size = UDim2.fromOffset(L.phone and 82 or 100, 44), Parent = left.foot }, "primary")

	-- health, stamina and mana under the character
	local vitals: { [string]: any } = {}
	do
		local h = L.phone and 84 or 82
		local plate = UI.panel({ Name = "Vitals", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, (L.left - L.right) / 2, 1, L.phone and -8 or -L.margin), Size = UDim2.fromOffset(L.phone and L.centre - 8 or L.centre, h), Parent = ctx.stage }, { plate = true })
		for i, v in ipairs(VITALS) do
			local cell: any
			if L.phone then
				cell = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 6 + (i - 1) * 25), Size = UDim2.new(1, -20, 0, 22), Parent = plate })
			else
				cell = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new((i - 1) / 3, 14, 0, 12), Size = UDim2.new(1 / 3, -28, 1, -24), Parent = plate })
			end
			text(L, "Key", v[1], { Size = UDim2.new(0, 90, 0, 24), Parent = cell })
			local value = text(L, "Figure", "", { AnchorPoint = L.phone and Vector2.zero or Vector2.new(1, 0), Position = L.phone and UDim2.fromOffset(74, 0) or UDim2.fromScale(1, 0), Size = UDim2.new(0, L.phone and 46 or 120, 0, 24), TextXAlignment = Right, Parent = cell })
			local _, set = Kit.track(L.phone and 6 or 9, { Position = L.phone and UDim2.fromOffset(128, 9) or UDim2.fromOffset(0, 40), Size = L.phone and UDim2.new(1, -128, 0, 6) or UDim2.new(1, 0, 0, 9), Parent = cell }, Col[v[3]])
			vitals[v[2]] = { value = value, set = set }
		end
	end

	local function showVitals()
		local s = ctx.state()
		local who = ctx.who()
		local bonus = R.bonuses(who)
		local now, after = R.effects(s.stats, bonus), R.effects(planned(), bonus)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local have = {
			Health = hum and hum.Health / math.max(1, hum.MaxHealth) or 1,
			Stamina = char and (char:GetAttribute("Resolve") or 0) / math.max(1, char:GetAttribute("MaxResolve") or 1) or 1,
			Mana = char and (char:GetAttribute("Mana") or 0) / math.max(1, char:GetAttribute("MaxMana") or 1) or 1,
		} :: { [string]: number }
		for key, v in pairs(vitals) do
			v.value.Text = tostring(after[key])
			v.value.TextColor3 = after[key] > now[key] and Col.Verdigris or Col.Ink
			v.set(have[key])
		end
	end

	local function showDetail()
		local s = ctx.state()
		local before, value = s.stats[chosen], wanted(chosen)
		local column, foot = right.open(Art.stat(chosen), L.footer)
		local at = counter()
		nameLine(L, chosen, tostring(value), at(), column, value > before and Col.Verdigris or nil)
		prose(L, "Reading", C.Stats.Text[chosen], { LayoutOrder = at(), Parent = column })
		local old = R.lines(chosen, before)
		for i, line in ipairs(R.lines(chosen, value)) do
			Kit.pair(L, line[1], line[2], { LayoutOrder = at(), Parent = column }, old[i][2] ~= line[2] and Col.Verdigris or nil)
			Kit.rule({ LayoutOrder = at(), Parent = column })
		end
		if chosen ~= "Willpower" then
			local nextRow, opened
			for _, row in ipairs(R.opens(chosen)) do
				if row.at > value then nextRow = row break end
				if row.at > before then opened = row end
			end
			local function count(row: any): string
				local parts: { string } = {}
				if row.cards > 0 then table.insert(parts, Kit.count(row.cards, "card", "cards")) end
				if row.abilities > 0 then table.insert(parts, Kit.count(row.abilities, "ability", "abilities")) end
				return table.concat(parts, " and ")
			end
			if opened then
				prose(L, "Reading", "Opens " .. count(opened) .. ".", { LayoutOrder = at(), TextColor3 = Col.Verdigris, Parent = column })
			end
			if nextRow then
				text(L, "Key", "Next", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, L.phone and 22 or 34), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = column })
				local head = new("Frame", { LayoutOrder = at(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, L.phone and 22 or 28), Parent = column })
				text(L, "StatName", chosen .. " " .. nextRow.at, { Size = UDim2.new(0.7, 0, 1, 0), Parent = head })
				text(L, "Soft", (nextRow.at - value) .. " to go", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0), TextXAlignment = Right, Parent = head })
				local _, set = Kit.track(4, { LayoutOrder = at(), Parent = column })
				set(value / nextRow.at, true)
				prose(L, "Reading", count(nextRow), { LayoutOrder = at(), Parent = column })
				local more = nextRow.cards + nextRow.abilities > 3
				prose(L, "Soft", table.concat(nextRow.names, ", ", 1, math.min(3, #nextRow.names)) .. (more and " and more" or ""), { LayoutOrder = at(), Parent = column })
			end
		end
		-- what a point costs up here
		if value >= C.Stats.Cap then
			local devoted = R.devoted(planned())
			local words = (devoted == nil or devoted == chosen) and "Past 100 this is your one devotion. Each point costs 3." or devoted .. " is your devotion. This stops at 100."
			prose(L, "Soft", words, { LayoutOrder = at(), Parent = column })
		elseif value >= C.Stats.Soft then
			prose(L, "Soft", "From here each point costs 2.", { LayoutOrder = at(), Parent = column })
		end
		-- weapons of this class
		local used = C.Stats.Support[chosen] and weaponsOf(player, chosen) or {}
		if #used > 0 then
			text(L, "Key", "Your weapons", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, L.phone and 22 or 34), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = column })
			for _, w in ipairs(used) do Kit.pair(L, w[1], tostring(w[2]), { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, 26), Parent = column }) end
		end
		-- respec, in two taps
		if before > 0 and next(add) == nil then
			local b = Kit.button(L, takeBack and ("Pay %d gold"):format(s.respec) or ("Take back %d points"):format(C.Respec.Points), function()
				if takeBack then
					takeBack = false
					ctx.ask("respec", chosen)
				else
					takeBack = true
					page.update()
				end
			end, { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, 44), Parent = column })
			if takeBack then b.UIStroke.Color = Col.Alarm end
			if takeBack then prose(L, "Soft", "The points come back to place again.", { LayoutOrder = at(), Parent = column }) end
		end
		local locked = s.locks[chosen] == true
		footLine(L, foot, locked and "Locked. It stays as it is." or "Grows as you fight.", locked and "Unlock" or "Lock", function() ctx.ask("lock", { chosen, not locked }) end)
	end

	function page.update()
		local s = ctx.state()
		local n = pointsLeft()
		if n < 0 then table.clear(add) n = pointsLeft() end
		ratingLine.Text = tostring(s.rating)
		setRating(s.to > s.from and (s.xp - s.from) / (s.to - s.from) or 1)
		for id, r in pairs(rows) do
			local v, more = wanted(id), (add[id] or 0) > 0
			r.paint(id == chosen)
			r.set(v / 100)
			r.value.Text = tostring(v)
			r.value.TextColor3 = more and Col.Verdigris or Col.Ink
			for _, m in ipairs(r.marks) do m.mark.TextColor3 = v >= m.at and Col.Ink or Col.Fog end
			local open = n > 0
			r.button.Visible = open
			r.button.Active = canAdd(id)
			r.button.UIStroke.Color = r.button.Active and Col.WineSoft or Col.Rule
			r.lock.Visible = s.locks[id] == true and not open
		end
		local placing = next(add) ~= nil
		points.Text = tostring(n)
		points.Visible = n > 0
		pointsText.Text = n > 0 and (L.phone and placing and "" or n == 1 and "point to place" or "points to place") or placing and "" or "All points placed"
		undo.Visible, confirm.Visible = placing, placing
		showVitals()
		showDetail()
	end
	page.vitals = showVitals
	page.first = rows.Light.press
	return page
end

---------------------------------------------------------------------------
-- ABILITIES
---------------------------------------------------------------------------
local ANSWER = {
	P = "Enemies can parry or block it.", R = "Enemies can parry it, or send it back from afar.", G = "It breaks a block. Enemies must parry or dodge.",
	D = "Enemies can only dodge it.", N = "Enemies see no sign.",
} :: { [string]: string }

function Pages.Abilities(ctx: any): any
	local L = ctx.L
	local page: any = {}
	local left = leftSide(ctx, "Learned", "Abilities", false)
	local right = rightSide(ctx)
	UI.list(left.list, 0)
	UI.padding(left.list, 2, L.phone and 4 or 14)
	local chosen: string? = nil
	local moving = false
	local rowHeight = L.phone and 60 or 74

	local plate = waitingPlate(ctx, "A new ability is waiting", "ability", L.phone and 124 or L.margin + L.slot + 14)
	-- six slots under the character
	local slots: { any } = {}
	local across = #C.Abilities.Slots / L.slotRows
	local width = L.phone and L.centre - 8 or L.centre
	local bar = new("Frame", { Name = "Slots", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, (L.left - L.right) / 2, 1, L.phone and -6 or -L.margin), Size = UDim2.fromOffset(width, L.slot * L.slotRows + 4 * (L.slotRows - 1)), BackgroundTransparency = 1, Parent = ctx.stage })
	new("UIGridLayout", { CellPadding = UDim2.fromOffset(L.phone and 4 or 8, 4), CellSize = UDim2.fromOffset((width - (across - 1) * (L.phone and 4 or 8)) / across, L.slot), SortOrder = Enum.SortOrder.LayoutOrder, Parent = bar })
	local function fits(i: number): boolean
		local a = chosen and R.Abilities.ById[chosen]
		return a ~= nil and R.fits(i, a.kind)
	end
	for i = 1, #C.Abilities.Slots do
		local b, _, stroke = Kit.press({ Name = "Slot" .. i, LayoutOrder = i, ClipsDescendants = true, Parent = bar }, function()
			local s = ctx.state()
			local here = s.slots[i]
			local placed = chosen and table.find(s.slots, chosen)
			if chosen and (moving or not placed) and fits(i) and here ~= chosen then
				moving = false
				ctx.ask("equip", { i, chosen })
			elseif here ~= "" then
				chosen, moving = here, false
				page.update()
			end
		end)
		slots[i] = { press = b, stroke = stroke }
	end

	local list: { [string]: any } = {}
	local shown = ""
	local function showList()
		local s = ctx.state()
		local key = table.concat(s.abilities, " ") .. "|" .. table.concat(s.slots, " ")
		if key ~= shown then
			shown = key
			Kit.clear(left.list)
			table.clear(list)
			local order = counter()
			if #s.abilities == 0 then
				local none = prose(L, "Soft", s.abilityHand and "None yet. Your first is waiting." or "None yet. The first comes at Combat Rating " .. C.Abilities.First .. ".", { LayoutOrder = order(), Parent = left.list })
				new("UIPadding", { PaddingLeft = UDim.new(0, L.phone and 4 or 10), Parent = none })
			end
			for _, id in ipairs(s.abilities) do
				local a = R.Abilities.ById[id]
				local row, paint = Kit.press({ Name = id, LayoutOrder = order(), Size = UDim2.new(1, 0, 0, rowHeight), Parent = left.list }, function()
					chosen, moving = id, false
					page.update()
				end, true)
				local pw, ph = L.phone and 60 or 80, L.phone and 46 or 60
				Kit.picture(Art.ability(a), { Position = UDim2.new(0, 6, 0.5, -ph / 2), Size = UDim2.fromOffset(pw, ph), Parent = row })
				text(L, "StatName", a.name, { Position = UDim2.new(0, pw + 18, 0.5, -24), Size = UDim2.new(1, -pw - 60, 0, 24), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
				text(L, "Soft", a.group .. ", " .. string.lower(C.Abilities.KindNames[a.kind]), { Position = UDim2.new(0, pw + 18, 0.5, 0), Size = UDim2.new(1, -pw - 60, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
				local slot = table.find(s.slots, id)
				if slot then UI.keycap(Kit.abilityKey(slot), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(24, 24), Parent = row }) end
				list[id] = { paint = paint, press = row }
			end
			-- the first spells of the game, with keys of their own
			local title = text(L, "Key", "Known by everyone", { LayoutOrder = order(), Size = UDim2.new(1, 0, 0, 44), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = left.list })
			UI.padding(title, 4, 6)
			for _, id in ipairs(K.Spells.Order) do
				local sp = K.Spells[id]
				local row = new("Frame", { Name = id, LayoutOrder = order(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 48), Parent = left.list })
				text(L, "StatName", sp.name, { Position = UDim2.fromOffset(6, 2), Size = UDim2.new(1, -50, 0, 22), Parent = row })
				text(L, "Soft", ("%d mana, %g s"):format(sp.cost, sp.cooldown), { Position = UDim2.fromOffset(6, 24), Size = UDim2.new(1, -50, 0, 20), Parent = row })
				UI.keycap(ctx.spellKey(sp), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(24, 24), Parent = row })
			end
		end
		for id, r in pairs(list) do r.paint(id == chosen) end
	end

	local function showSlots()
		local s = ctx.state()
		local placed = chosen and table.find(s.slots, chosen)
		local choosing = chosen ~= nil and (moving or not placed)
		for i, slot in ipairs(slots) do
			local id = s.slots[i]
			local b = slot.press
			Kit.clear(b)
			local a = R.Abilities.ById[id]
			local go = choosing and fits(i) and id ~= chosen
			if a then Kit.picture(Art.ability(a), { Size = UDim2.new(1, 0, 0, L.slotPicture), Parent = b }) end
			UI.keycap(Kit.abilityKey(i), { Position = UDim2.fromOffset(5, 5), ZIndex = 3, Parent = b })
			if not L.phone then
				text(L, "Key", C.Abilities.SlotNames[i], { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -6), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Centre, TextSize = 10, TextColor3 = go and Col.Verdigris or Col.InkSoft, Parent = b })
			elseif not a then
				text(L, "Key", C.Abilities.SlotNames[i], { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -3), Size = UDim2.new(1, 0, 0, 14), TextXAlignment = Centre, TextSize = 9, TextColor3 = go and Col.Verdigris or Col.InkSoft, Parent = b })
			end
			slot.stroke.Color = go and Col.Verdigris or (id ~= "" and id == chosen) and Col.Wine or Col.Fog
			slot.stroke.Thickness = (go or (id ~= "" and id == chosen)) and 2 or 1
		end
	end

	local function showDetail()
		local s = ctx.state()
		local a = chosen and R.Abilities.ById[chosen]
		if not a then
			local column = right.open("storm", 0)
			nameLine(L, "No ability yet", nil, 1, column)
			prose(L, "Reading", s.abilityHand and "Draw, and choose your first from three." or "At Combat Rating " .. C.Abilities.First .. " you choose your first from three.", { LayoutOrder = 2, Parent = column })
			return
		end
		local column, foot = right.open(Art.ability(a), L.footer)
		local at = counter()
		nameLine(L, a.name, nil, at(), column)
		local level, stat, from = R.abilityLevel(a, s.stats)
		local line = new("Frame", { LayoutOrder = at(), Visible = stat ~= nil or level > 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), Parent = column })
		local _, pips = UI.pips(C.Abilities.Levels, Col.Ink, line, 11)
		pips[1].Parent.Position = UDim2.fromOffset(0, 4)
		for i, p in ipairs(pips) do
			if i > level then if p:IsA("ImageLabel") then p.ImageColor3 = Col.Fog else p.BackgroundColor3 = Col.Fog end end
		end
		text(L, "Key", "Level " .. level, { Position = UDim2.fromOffset(76, 0), Size = UDim2.new(0, 80, 1, 0), Parent = line })
		text(L, "Soft", stat and (L.phone and "%s %d" or "Next at %s %d"):format(stat, from or 0) or "Highest level", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(1, -150, 1, 0), TextXAlignment = Right, TextTruncate = Enum.TextTruncate.AtEnd, Parent = line })
		prose(L, "Reading", a.effect, { LayoutOrder = at(), Parent = column })
		if a.charged ~= "" then
			text(L, "Key", "Hold to charge", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, 24), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = column })
			prose(L, "Reading", a.charged, { LayoutOrder = at(), Parent = column })
		end
		local facts = new("Frame", { LayoutOrder = at(), Visible = a.damage > 0 or a.cost > 0 or a.cooldown > 0, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, L.phone and 54 or 74), Parent = column })
		Kit.rule({ Parent = facts })
		Kit.rule({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Parent = facts })
		for i, f in ipairs({ { a.damage > 0 and tostring(a.damage) or "None", "Damage" }, { a.cost > 0 and tostring(a.cost) or "None", a.magic and "Mana" or "Stamina" }, { a.cooldown > 0 and a.cooldown .. " s" or "None", "Cooldown" } }) do
			local cell = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromScale((i - 1) / 3, 0), Size = UDim2.fromScale(1 / 3, 1), Parent = facts })
			text(L, "Fact", f[1], { Position = UDim2.fromOffset(0, L.phone and 6 or 10), Size = UDim2.new(1, 0, 0, L.phone and 24 or 32), TextXAlignment = Centre, Parent = cell })
			text(L, "Key", f[2], { Position = UDim2.fromOffset(0, L.phone and 30 or 44), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Centre, Parent = cell })
		end
		prose(L, "Soft", ANSWER[a.answer], { LayoutOrder = at(), Parent = column })
		if not C.Abilities.Castable[a.id] then
			prose(L, "Soft", "You can learn and place it. Using it in a fight comes later.", { LayoutOrder = at(), Parent = column })
		end
		local slot = table.find(s.slots, a.id)
		if slot and not moving then
			footLine(L, foot, "In slot " .. slot, "Move", function() moving = true page.update() end)
		elseif slot then
			footLine(L, foot, "Choose a lit slot", "Take out", function() moving = false ctx.ask("equip", { slot, "" }) end)
		else
			footLine(L, foot, "Choose a lit slot for " .. a.name)
		end
	end

	function page.update()
		local s = ctx.state()
		if not (chosen and table.find(s.abilities, chosen)) then chosen, moving = s.abilities[1], false end
		if left.number then left.number.Text = tostring(#s.abilities) end
		plate.Visible = s.abilityHand ~= nil
		showList()
		showSlots()
		showDetail()
		page.first = chosen and list[chosen] and list[chosen].press or slots[1].press
	end
	return page
end

---------------------------------------------------------------------------
-- PERKS
---------------------------------------------------------------------------
local BONUS = {
	{ "Health", "Health", "" }, { "Stamina", "Stamina", "" }, { "Mana", "Mana", "" }, { "Poise", "Poise", "" }, { "Carry", "Carry weight", "" },
	{ "Light", "Light weapon damage", "%" }, { "Medium", "Medium weapon damage", "%" }, { "Heavy", "Heavy weapon damage", "%" }, { "Ranged", "Bow damage", "%" },
	{ "Spell", "Spell damage", "%" }, { "Resist", "Resistance", "%" }, { "Healing", "Healing received", "%" }, { "StaminaReturn", "Stamina return", "%" }, { "ManaReturn", "Mana return", "%" },
}
local MOST = R.handsDue(C.Rating.Max)

function Pages.Perks(ctx: any): any
	local L = ctx.L
	local page: any = {}
	local deck, chosen = false, nil :: string?
	local left = leftSide(ctx, "Your cards", "Perks", false)
	local right = rightSide(ctx)
	local plate = waitingPlate(ctx, "A new card is waiting", "perk", L.phone and 8 or L.margin)

	-- yours, or the deck
	local switch = new("Frame", { Name = "Switch", BackgroundTransparency = 1, Position = UDim2.fromOffset(L.phone and 8 or 20, left.top + (L.phone and 6 or 0)), Size = UDim2.new(1, L.phone and -16 or -40, 0, 44), Parent = left.frame })
	local setYours, setDeck
	for i, name in ipairs({ "Yours", "Deck" }) do
		local b, set = UI.tabButton(name, switch)
		b.Position, b.Size = UDim2.new((i - 1) / 2, i == 2 and 4 or 0, 0, 0), UDim2.new(0.5, -4, 1, 0)
		b.TextSize = L.phone and 11 or 12
		b.Activated:Connect(function()
			deck, chosen = i == 2, nil
			page.update(true)
		end)
		if i == 1 then setYours = set else setDeck = set end
	end
	local under = left.top + (L.phone and 56 or 54)
	left.list.Position, left.list.Size = UDim2.fromOffset(0, under), UDim2.new(1, 0, 1, -under)
	local gap = L.phone and 6 or 9
	UI.padding(left.list, L.phone and 2 or 4, L.phone and 8 or 20)
	new("UIGridLayout", { CellPadding = UDim2.fromOffset(gap, gap), CellSize = UDim2.new(1 / L.tiles, -math.ceil(gap * (L.tiles - 1) / L.tiles) - 1, 0, L.tileHeight), SortOrder = Enum.SortOrder.LayoutOrder, Parent = left.list })

	local tiles: { [string]: any } = {}
	local function nearest(): { any }
		local s, who = ctx.state(), ctx.who()
		local out: { any } = {}
		for _, c in ipairs(R.Perks.List) do
			if R.inDeck(c) and not table.find(s.perks, c.id) and not table.find(s.burned, c.id) then
				local ok, off = R.meets(who, c.asks)
				table.insert(out, { card = c, off = ok and -1 or off })
			end
		end
		table.sort(out, function(a, b) return a.off < b.off or (a.off == b.off and a.card.order < b.card.order) end)
		local cards = {}
		if s.marked then table.insert(cards, R.Perks.ById[s.marked]) end
		for _, e in ipairs(out) do
			if #cards >= DECK_SHOWN then break end
			if e.card.id ~= s.marked then table.insert(cards, e.card) end
		end
		return cards
	end
	local cards: { any } = {}
	local shown = ""
	local function showTiles()
		local s, who = ctx.state(), ctx.who()
		cards = {}
		if deck then
			cards = nearest()
		else
			for i = #s.perks, 1, -1 do table.insert(cards, R.Perks.ById[s.perks[i]]) end -- the newest first
			if s.marked then table.insert(cards, R.Perks.ById[s.marked]) end
		end
		local ids = {}
		for i, c in ipairs(cards) do ids[i] = c.id .. (R.asleep(c, who) and "-" or "") end
		local key = tostring(deck) .. table.concat(ids, " ") .. tostring(s.marked)
		if key == shown then return end
		shown = key
		Kit.clear(left.list)
		table.clear(tiles)
		for i, c in ipairs(cards) do
			local tile, paint = Kit.press({ Name = c.id, LayoutOrder = i, Parent = left.list }, function() chosen = c.id page.update() end)
			local asleep = R.asleep(c, who)
			local pic = Kit.picture(Art.card(c), { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 0, L.tilePicture), Parent = tile })
			if asleep and pic:IsA("ImageLabel") then pic.ImageTransparency = 0.55 end
			prose(L, "TileName", c.name, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 1, -(L.tileHeight - L.tilePicture) / 2), Size = UDim2.new(1, -8, 0, 0), TextXAlignment = Centre, TextColor3 = asleep and Col.InkFaint or Col.Ink, Parent = tile })
			if c.id == s.marked then Kit.flag(L, "Marked", Col.Alarm, tile)
			elseif asleep and not deck then Kit.flag(L, "Asleep", Col.InkFaint, tile) end
			tiles[c.id] = { paint = paint, press = tile }
		end
	end

	local function totals(foot: any)
		local s = R.bonuses(ctx.who())
		text(L, "Key", "All cards together", { Position = UDim2.fromOffset(L.pad, 12), Size = UDim2.new(1, -2 * L.pad, 0, 20), Parent = foot })
		local list = Kit.scroll({ Position = UDim2.fromOffset(L.pad, 36), Size = UDim2.new(1, -2 * L.pad, 1, -42), Parent = foot }, 0)
		local n = 0
		for i, b in ipairs(BONUS) do
			if s[b[1]] then n += 1 Kit.pair(L, b[2], "+" .. s[b[1]] .. b[3], { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 30), Parent = list }, Col.Verdigris) end
		end
		for _, j in ipairs(R.Jobs.List) do
			local v = s["XP " .. j.id]
			if v then n += 1 Kit.pair(L, j.id .. " XP", "+" .. v .. "%", { LayoutOrder = 100, Size = UDim2.new(1, 0, 0, 30), Parent = list }, Col.Verdigris) end
		end
		if n == 0 then prose(L, "Soft", "Nothing yet.", { Parent = list }) end
	end

	local function showDetail()
		local s, who = ctx.state(), ctx.who()
		local c = chosen and R.Perks.ById[chosen]
		if not c then
			local column = right.open("spellblade", 0)
			nameLine(L, "No cards yet", nil, 1, column)
			prose(L, "Reading", s.hand and "Draw, and choose your first card from three." or "At Combat Rating " .. C.Perks.Every .. " you choose your first card from three.", { LayoutOrder = 2, Parent = column })
			prose(L, "Soft", "Look through the deck to see what your stats and jobs can bring you.", { LayoutOrder = 3, Parent = column })
			return
		end
		local mine = table.find(s.perks, c.id) ~= nil
		local ready = R.meets(who, c.asks)
		local canPick = not mine and s.picksLeft > 0 and s.hand ~= nil and ready
		local column, foot = right.open(Art.card(c), mine and (L.phone and 0 or 226) or (canPick and L.footer * 2 or L.footer))
		local at = counter()
		nameLine(L, c.name, nil, at(), column)
		Kit.rarity(L, c.rarity, { LayoutOrder = at(), Parent = column })
		prose(L, "Reading", c.effect, { LayoutOrder = at(), Parent = column })
		prose(L, "Reading", c.bonusText, { LayoutOrder = at(), TextColor3 = Col.Verdigris, Parent = column })
		if not C.Perks.Working[c.id] then
			prose(L, "Soft", "For now only the green line works.", { LayoutOrder = at(), Parent = column })
		end
		if mine and R.asleep(c, who) then
			prose(L, "Soft", R.closed(c, s.stats) and "Asleep: it does not go with your devotion." or "Asleep until you meet what it asks for.", { LayoutOrder = at(), TextColor3 = Col.Alarm, Parent = column })
		end
		text(L, "Key", "Asks for", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, L.phone and 22 or 34), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = column })
		for _, a in ipairs(c.asks :: { any }) do
			local ok, off = R.ask(who, a[1], a[2])
			Kit.pair(L, R.askText({ a }), ok and "Met" or a[2] == 0 and "" or string.find(a[1], "^after ") and "" or off .. " to go", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, 28), Parent = column }, ok and Col.Verdigris or Col.InkSoft)
		end
		if mine then
			if foot then totals(foot) end
			return
		end
		local marked = s.marked == c.id
		local markFoot = foot
		if canPick then
			local pickFoot = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0.5, 0), Parent = foot })
			footLine(L, pickFoot, "Take it instead of the waiting hand.", "Take it", function() ctx.ask("pick", c.id) end, "primary")
			markFoot = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0.5, 0), Parent = foot })
			Kit.rule({ Parent = markFoot })
		end
		footLine(L, markFoot, marked and (ready and "Marked. It comes within three hands." or "Marked. It comes once you meet it.") or "Mark it and it comes sooner.", marked and "Unmark" or "Mark", function() ctx.ask("mark", c.id) end)
	end

	function page.update(jump: boolean?)
		local s = ctx.state()
		setYours(not deck)
		setDeck(deck)
		if left.number then left.number.Text = ('%d<font size="16" color="#%s"> of %d</font>'):format(#s.perks, Col.InkSoft:ToHex(), MOST) end
		plate.Visible = s.hand ~= nil
		showTiles()
		if not (chosen and tiles[chosen]) then chosen = cards[1] and cards[1].id or nil end
		for id, t in pairs(tiles) do t.paint(id == chosen) end
		showDetail()
		if jump then left.list.CanvasPosition = Vector2.zero end
		page.first = chosen and tiles[chosen] and tiles[chosen].press or switch:FindFirstChildOfClass("TextButton")
	end
	return page
end

---------------------------------------------------------------------------
-- JOBS
---------------------------------------------------------------------------
-- the first level whose perk is still to be chosen, or nil
local function choiceOf(ctx: any, job: any): number?
	if not C.Jobs.Live[job.id] then return nil end
	local own = ctx.state().jobPerks[job.id] or {}
	for _, p in ipairs(job.perks) do
		if ctx.jobLevel(job.id) >= p[1] and not own[tostring(p[1])] then return p[1] end
	end
	return nil
end
function Pages.jobChoices(ctx: any): number
	local n = 0
	for _, j in ipairs(R.Jobs.List) do if choiceOf(ctx, j) then n += 1 end end
	return n
end

local LATER = "Does nothing yet. It comes later."
function Pages.Jobs(ctx: any): any
	local L = ctx.L
	local page: any = {}
	local left = leftSide(ctx, "Shared by all your characters", "Jobs", false)
	local right = rightSide(ctx)
	local chosen, sure = "Mining", nil :: string?
	local gap = L.phone and 6 or 9
	UI.padding(left.list, L.phone and 6 or 2, L.phone and 8 or 20)
	new("UIGridLayout", { CellPadding = UDim2.fromOffset(gap, gap), CellSize = UDim2.new(0.5, -math.ceil(gap / 2) - 1, 0, L.jobHeight), SortOrder = Enum.SortOrder.LayoutOrder, Parent = left.list })

	local tiles: { [string]: any } = {}
	for i, j in ipairs(R.Jobs.List) do
		local live = C.Jobs.Live[j.id] == true
		local tile, paint = Kit.press({ Name = j.id, LayoutOrder = live and i or 100 + i, Parent = left.list }, function() chosen, sure = j.id, nil page.update() end)
		local pic = Kit.picture(Art.job(j.id), { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 0, L.jobPicture), Parent = tile })
		if not live and pic:IsA("ImageLabel") then pic.ImageTransparency = 0.55 end
		text(L, "TileTitle", j.id, { Position = UDim2.fromOffset(L.phone and 8 or 10, L.jobPicture), Size = UDim2.new(1, -50, 0, L.jobHeight - L.jobPicture - 3), TextColor3 = live and Col.Ink or Col.InkFaint, Parent = tile })
		local level = text(L, "Figure", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, L.phone and -8 or -10, 0, L.jobPicture), Size = UDim2.fromOffset(40, L.jobHeight - L.jobPicture - 3), TextXAlignment = Right, Parent = tile })
		local track, set = Kit.track(3, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Parent = tile })
		track.Visible = live
		local flag = Kit.flag(L, "Choose", Col.Alarm, tile)
		tiles[j.id] = { paint = paint, press = tile, level = level, set = set, flag = flag, live = live, job = j }
	end

	local function showDetail()
		local j = R.Jobs.ById[chosen]
		local live, level = C.Jobs.Live[j.id] == true, ctx.jobLevel(j.id)
		local own = ctx.state().jobPerks[j.id] or {}
		local column = right.open(Art.job(j.id), 0)
		local at = counter()
		nameLine(L, j.id, live and tostring(level) or nil, at(), column)
		if live then
			local _, set = Kit.track(4, { LayoutOrder = at(), Parent = column })
			set(ctx.jobPart(j.id), true)
		else
			prose(L, "Soft", "Not in the game yet.", { LayoutOrder = at(), Parent = column })
		end
		prose(L, "Reading", j.text, { LayoutOrder = at(), Parent = column })
		for _, o in ipairs(j.opens) do
			if o[1] > level then prose(L, "Soft", ("At %d: %s"):format(o[1], o[2]), { LayoutOrder = at(), Parent = column }) break end
		end
		if j.id == "Hunting" then
			local knife = ctx.knife()
			prose(L, "Soft", knife and ("Skinning knife: %s"):format(knife.mat) or "No skinning knife. Forge one at an anvil.", { LayoutOrder = at(), Parent = column })
		end
		for _, p in ipairs(j.perks) do
			local reached, pick = live and level >= p[1], own[tostring(p[1])]
			Kit.rule({ LayoutOrder = at(), Parent = column })
			local row = new("Frame", { LayoutOrder = at(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Y, Parent = column })
			text(L, "Figure", tostring(p[1]), { Size = UDim2.fromOffset(44, 24), TextColor3 = reached and Col.Ink or Col.InkFaint, Parent = row })
			local cell = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(44, 0), Size = UDim2.new(1, -44, 0, 0), AutomaticSize = Y, Parent = row })
			UI.list(cell, 6)
			if pick then
				prose(L, "TileTitle", p[1 + pick][1], { LayoutOrder = 1, Parent = cell })
				prose(L, "Soft", p[1 + pick][2], { LayoutOrder = 2, Parent = cell })
				if not C.Jobs.Working[p[1 + pick][1]] then prose(L, "Soft", LATER, { LayoutOrder = 3, TextColor3 = Col.InkFaint, Parent = cell }) end
			elseif reached then
				text(L, "Key", "Choose one, for good", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 22), TextColor3 = Col.Alarm, Parent = cell })
				for i = 1, 2 do
					local key = p[1] .. "/" .. i
					local b, _, stroke = Kit.press({ LayoutOrder = 1 + i, Size = UDim2.new(1, 0, 0, 44), AutomaticSize = Y, Parent = cell }, function()
						if sure == key then
							sure = nil
							ctx.ask("jobPerk", { j.id, p[1], i })
						else
							sure = key
							page.update()
						end
					end)
					stroke.Color = Col.Alarm
					UI.padding(b, 9, 12)
					UI.list(b, 2)
					prose(L, "TileTitle", p[1 + i][1], { LayoutOrder = 1, Parent = b })
					prose(L, "Soft", p[1 + i][2], { LayoutOrder = 2, Parent = b })
					if not C.Jobs.Working[p[1 + i][1]] then prose(L, "Soft", LATER, { LayoutOrder = 3, TextColor3 = Col.InkFaint, Parent = b }) end
					if sure == key then prose(L, "Key", "Tap again to choose it", { LayoutOrder = 4, TextColor3 = Col.Alarm, Parent = b }) end
				end
			else
				prose(L, "Soft", p[2][1] .. " or " .. p[3][1], { TextColor3 = Col.InkFaint, Parent = cell })
			end
		end
	end

	function page.update()
		for id, t in pairs(tiles) do
			t.paint(id == chosen)
			t.level.Text = t.live and tostring(ctx.jobLevel(id)) or ""
			t.set(t.live and ctx.jobPart(id) or 0)
			t.flag.Visible = choiceOf(ctx, t.job) ~= nil
		end
		showDetail()
		page.first = tiles[chosen].press
	end
	return page
end

return Pages
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.PerkDeck', class = 'ModuleScript', source = [=[
-- Purpose: every perk card: what it asks for, what it does, its small stat bonus.
-- Dependencies: none. GENERATED by roblox/progression/gen_data.py from the approved design files: change those, not this.
-- Public API: PerkDeck.List, PerkDeck.ById -> { id, name, group, rarity, asks, effect, bonusText, bonus }.

local ROWS = {
	{"ToughStart","Tough Start","Anyone","Common",{{"CR",1}},"After a respawn, you take 15% less damage for 60 seconds, until you attack someone.","+4 health",{{"Health",4}}},
	{"BackOnYourFeet","Back on Your Feet","Anyone","Common",{{"CR",1}},"When you are knocked down, press attack to get up with a kick. It deals 5 damage and pushes the attacker back 6 studs.","+6 poise",{{"Poise",6}}},
	{"FieldDressing","Field Dressing","Anyone","Common",{{"CR",1}},"Bandages take 25% less time to apply, to yourself and to others.","+8% healing received",{{"Healing",8}}},
	{"TravellersPack","Traveller's Pack","Anyone","Common",{{"CR",1}},"You move at full speed until you carry 10% more than your limit.","+10 carry weight",{{"Carry",10}}},
	{"SteadyHands","Steady Hands","Anyone","Common",{{"CR",1}},"Being hit while you mine, pick or skin no longer interrupts the work, once every 30 seconds.","+10 stamina",{{"Stamina",10}}},
	{"LoyalHorse","Loyal Horse","Anyone","Common",{{"CR",10}},"Whistle and your horse comes from up to 400 studs away. It never throws you off when it is hit.","+8 stamina",{{"Stamina",8}}},
	{"Finisher","Finisher","Anyone","Common",{{"CR",10}},"Killing an enemy returns 25 stamina.","+6 stamina",{{"Stamina",6}}},
	{"BeneathYou","Beneath You","Anyone","Common",{{"CR",10}},"If a player 40 or more CR above you kills you, no items drop from your bag. Gold still drops.","+3 health",{{"Health",3}}},
	{"Grudge","Grudge","Anyone","Common",{{"CR",20}},"Whoever wounds one of your limbs takes 6% more damage from you until the fight ends.","+3 health",{{"Health",3}}},
	{"NeverAlone","Never Alone","Anyone","Common",{{"CR",20}},"While a group member is within 25 studs, you both regain poise 15% faster.","+6 poise",{{"Poise",6}}},
	{"BadCompany","Bad Company","Anyone","Common",{{"CR",40}},"When a group member falls, their killer is visible to your group through walls for 8 seconds.","+3 health",{{"Health",3}}},
	{"LastCrack","Last Crack","Anyone","Common",{{"CR",40}},"With four or more ring cracks, you deal 5% more damage.","+6 stamina",{{"Stamina",6}}},
	{"QuickHands","Quick Hands","Light weapons","Common",{{"Light",10}},"After a dodge, your next light attack within 1 second reaches 1.5 studs further.","+3% light weapon damage",{{"Light",3}}},
	{"KnuckleTap","Knuckle Tap","Light weapons","Common",{{"Light",10}},"The last light hit of a chain costs the target 6 stamina. Works on the same target every 4 seconds.","+8 stamina",{{"Stamina",8}}},
	{"PaperCuts","Paper Cuts","Light weapons","Common",{{"Light",25}},"Land every hit of a light chain and its last hit has a 25% chance to wound instead of 15%.","+3% light weapon damage",{{"Light",3}}},
	{"Hamstring","Hamstring","Light weapons","Common",{{"Light",25}},"A light hit on a sprinting enemy stops their sprint for 2 seconds.","+6 stamina",{{"Stamina",6}}},
	{"DrawnIsStruck","Drawn Is Struck","Light weapons","Common",{{"Light",25}},"Attack within 1 second of drawing your weapon and that hit deals 15% more damage.","+4% light weapon damage",{{"Light",4}}},
	{"ComeBackHere","Come Back Here","Light weapons","Common",{{"Light",50}},"Throw your light weapon for 8 damage, up to 40 studs. Pick it up within 10 seconds and the throw costs no stamina.","+6 stamina",{{"Stamina",6}}},
	{"BleedingEdge","Bleeding Edge","Light weapons","Common",{{"Light",50}},"The last hit of a full light chain causes bleeding: 6 damage over 6 seconds. It does not stack.","+2% light weapon damage",{{"Light",2}}},
	{"CloseQuarters","Close Quarters","Light weapons","Common",{{"Light",50}},"Within 4 studs of your target, you take 8% less damage from medium and heavy weapons.","+3 health",{{"Health",3}}},
	{"OffBalance","Off Balance","Light weapons","Rare",{{"Light",75}},"When you dodge an attack at the last moment, the attacker loses 20 poise.","+6 stamina",{{"Stamina",6}}},
	{"SevenSmallWounds","Seven Small Wounds","Light weapons","Rare",{{"Light",75}},"Land seven light hits on one enemy without being hit, and the seventh deals double damage.","+3% light weapon damage",{{"Light",3}}},
	{"HeldBack","Held Back","Light weapons","Common",{{"Light",25}},"Don't attack for 4 seconds during a fight, and your next light attack deals 40% more damage.","+2% light weapon damage",{{"Light",2}}},
	{"WrongBeat","Wrong Beat","Light weapons","Common",{{"Light",50}},"With a light weapon, hold the button in the pause of your chain to delay the next hit by up to 0.25 seconds. Once per chain, for 5 stamina.","+1% light weapon damage",{{"Light",1}}},
	{"PocketFullOfKnives","Pocket Full of Knives","Light weapons","Common",{{"Light",50}},"You carry three throwing knives. Each deals 4 damage at up to 30 studs. Resting for 5 seconds outside a fight refills them.","+2% light weapon damage",{{"Light",2}}},
	{"QuickerStill","Quicker Still","Light weapons","Rare",{{"after QuickHands",0},{"Light",75}},"You can feint the attack from Quick Hands, and that feint costs no stamina.","+6 stamina",{{"Stamina",6}}},
	{"NowhereToRun","Nowhere to Run","Light weapons","Rare",{{"after Hamstring",0},{"Light",75}},"Finish a chain on the same enemy within 5 seconds of a Hamstring and they can't dodge for 1 second. 12 second cooldown.","+2% light weapon damage",{{"Light",2}}},
	{"TheMeasure","The Measure","Medium weapons","Common",{{"Medium",10}},"Hits with the last quarter of your blade deal 6% more damage.","+4% medium weapon damage",{{"Medium",4}}},
	{"WideBerth","Wide Berth","Medium weapons","Common",{{"Medium",10}},"The last hit of your chain also pushes back every other enemy within 6 studs of you.","+8 poise",{{"Poise",8}}},
	{"HalfSword","Half-Sword","Medium weapons","Common",{{"Medium",25}},"Your heavy attack becomes a short thrust. It loses 1 stud of reach and ignores 20% of the target's armour.","+3 health",{{"Health",3}}},
	{"ChangeOfMind","Change of Mind","Medium weapons","Common",{{"Medium",25}},"The first feint in each chain costs no stamina.","+6 stamina",{{"Stamina",6}}},
	{"SteelRhythm","Steel Rhythm","Medium weapons","Common",{{"Medium",25}},"Each parry gives you 4% more damage for 5 seconds, up to 3 times.","+3% medium weapon damage",{{"Medium",3}}},
	{"TheBind","The Bind","Medium weapons","Common",{{"Medium",50}},"If your attack and an enemy's attack hit each other at the same time, only theirs is stopped.","+4 poise",{{"Poise",4}}},
	{"SameAgain","Same Again","Medium weapons","Common",{{"Medium",50}},"For 10 seconds after a move hits you, your parry window against that same move is 2 frames longer.","+6 stamina",{{"Stamina",6}}},
	{"Riposte","Riposte","Medium weapons","Common",{{"Medium",50}},"Your first hit within 1 second after a parry deals 12% more damage.","+2% medium weapon damage",{{"Medium",2}}},
	{"PommelStrike","Pommel Strike","Medium weapons","Rare",{{"Medium",75}},"Press block during the pause in your chain to strike with the hilt. It deals 4 damage and interrupts a spell. 6 second cooldown.","+8 poise",{{"Poise",8}}},
	{"LastWord","Last Word","Medium weapons","Rare",{{"Medium",75}},"Hold the button to delay the final hit of a chain by up to 0.25 seconds. A delayed hit deals 20% more poise damage.","+4% medium weapon damage",{{"Medium",4}}},
	{"ThreeGoodCuts","Three Good Cuts","Medium weapons","Common",{{"Medium",25}},"Hit an enemy with a light attack, a heavy attack and an ability within 10 seconds and they lose 15 poise.","+3% medium weapon damage",{{"Medium",3}}},
	{"ChangeOfStance","Change of Stance","Medium weapons","Common",{{"Medium",50}},"Hold block and press heavy to switch stance. Open: you deal and take 8% more damage. Closed: you deal and take 8% less. 5 second cooldown.","+1% medium weapon damage",{{"Medium",1}}},
	{"OldAcquaintance","Old Acquaintance","Medium weapons","Rare",{{"after SameAgain",0},{"Medium",75}},"Parry the move that Same Again is watching for, and the attacker loses 15 stamina.","+6 stamina",{{"Stamina",6}}},
	{"AnswerInKind","Answer in Kind","Medium weapons","Rare",{{"after Riposte",0},{"Medium",75}},"Your Riposte hit also gives you back 5 health. 8 second cooldown.","+3 health",{{"Health",3}}},
	{"FollowTheWeight","Follow the Weight","Heavy weapons","Common",{{"Heavy",10}},"When a heavy attack misses, you recover 20% faster.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"LeanOnIt","Lean on It","Heavy weapons","Common",{{"Heavy",10}},"Stand still for 1 second with a heavy weapon drawn and stamina returns 20% faster until you move.","+4 health",{{"Health",4}}},
	{"LetItFall","Let It Fall","Heavy weapons","Common",{{"Heavy",25}},"A heavy attack made while falling hits everyone within 7 studs of where you land for half its damage.","+6 poise",{{"Poise",6}}},
	{"DoorBreaker","Door Breaker","Heavy weapons","Common",{{"Heavy",25}},"One heavy attack breaks wooden doors, barricades and barrels. Two break a weak stone wall.","+4% heavy weapon damage",{{"Heavy",4}}},
	{"WindUp","Wind-Up","Heavy weapons","Common",{{"Heavy",25}},"You can turn freely while charging a heavy attack, instead of at half speed.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"DragTheIron","Drag the Iron","Heavy weapons","Common",{{"Heavy",50}},"After sprinting for 2 seconds, your next heavy attack knocks the target into the air.","+4 stamina",{{"Stamina",4}}},
	{"BellRinger","Bell Ringer","Heavy weapons","Common",{{"Heavy",50}},"A fully charged heavy hit leaves the target almost deaf for 5 seconds and slows their stamina return by 20%.","+6 poise",{{"Poise",6}}},
	{"TreeFeller","Tree Feller","Heavy weapons","Common",{{"Heavy",50}},"Two heavy hits on the same target within 10 seconds bring them to one knee for 1 second. Works once per target every 30 seconds.","+2 health",{{"Health",2}}},
	{"Momentum","Momentum","Heavy weapons","Rare",{{"Heavy",75}},"Killing an enemy with a charged attack fully charges your next one for 6 seconds.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"Shieldbreaker","Shieldbreaker","Heavy weapons","Rare",{{"Heavy",75}},"Your heavy attacks deal 25% more poise damage to anyone who is blocking.","+6 poise",{{"Poise",6}}},
	{"DustCloud","Dust Cloud","Heavy weapons","Common",{{"Heavy",25}},"A heavy attack that misses throws up dust. Enemies within 5 studs lose their lock on you. 15 second cooldown.","+3 health",{{"Health",3}}},
	{"Aftershock","Aftershock","Heavy weapons","Rare",{{"after LetItFall",0},{"Heavy",75}},"Where you land, the ground stays broken for 4 seconds and slows enemies by 20%.","+6 poise",{{"Poise",6}}},
	{"PastTheLimit","Past the Limit","Heavy weapons","Rare",{{"after WindUp",0},{"Heavy",75}},"Hold a full charge for 1 more second and the attack deals 25% more damage. Holding it costs you 10 poise.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"LetThemFlinch","Let Them Flinch","Heavy weapons","Common",{{"Heavy",50}},"Hold the button to delay a heavy attack by up to 0.25 seconds at the top of the swing. Works with Felling Blow too. Costs 8 stamina.","+1% heavy weapon damage",{{"Heavy",1}}},
	{"SplitTheShield","Split the Shield","Heavy weapons","Rare",{{"after Shieldbreaker",0},{"Heavy",100}},"An enemy whose guard you break can't block again for 1.5 seconds longer.","+2% heavy weapon damage",{{"Heavy",2}}},
	{"HeldBreath","Held Breath","Ranged weapons","Common",{{"Ranged",10}},"Stand still for 1 second while aiming and your sway drops by 80%.","+4% ranged damage",{{"Ranged",4}}},
	{"SecondQuiver","Second Quiver","Ranged weapons","Common",{{"Ranged",10}},"You can pick up 60% of the arrows you shoot.","+8 carry weight",{{"Carry",8}}},
	{"WhereItFalls","Where It Falls","Ranged weapons","Common",{{"Ranged",25}},"While you crouch and aim, a faint line shows where your shot will land.","+4% ranged damage",{{"Ranged",4}}},
	{"CutTheRope","Cut the Rope","Ranged weapons","Common",{{"Ranged",25}},"Your shots cut ropes, lamp chains and snares, for you and against you.","+8 stamina",{{"Stamina",8}}},
	{"Backpedal","Backpedal","Ranged weapons","Common",{{"Ranged",25}},"You walk backwards at full speed while aiming.","+6 stamina",{{"Stamina",6}}},
	{"Pinned","Pinned","Ranged weapons","Common",{{"Ranged",50}},"A shot that hits an enemy within 3 studs of a wall holds them in place for 0.8 seconds. 15 second cooldown.","+2% ranged damage",{{"Ranged",2}}},
	{"LimbShot","Limb Shot","Ranged weapons","Common",{{"Ranged",50}},"Your critical shots have a 55% chance to wound instead of 40%.","+3% ranged damage",{{"Ranged",3}}},
	{"BackwardsInTheSaddle","Backwards in the Saddle","Ranged weapons","Common",{{"Ranged",50}},"You can aim in every direction while riding, and your horse does not slow down.","+6 stamina",{{"Stamina",6}}},
	{"AtTheFlash","At the Flash","Ranged weapons","Rare",{{"Ranged",75}},"A shot that hits someone while they cast interrupts the spell and burns 15 of their mana.","+3 health",{{"Health",3}}},
	{"TwoOnTheString","Two on the String","Ranged weapons","Rare",{{"Ranged",75}},"Shoot two arrows at once, each for 60% damage. 10 second cooldown.","+3% ranged damage",{{"Ranged",3}}},
	{"HighArc","High Arc","Ranged weapons","Common",{{"Ranged",25}},"Aim upwards to drop an arrow behind a raised guard. It can't be blocked, but deals 35% less damage.","+2% ranged damage",{{"Ranged",2}}},
	{"BrokenShaft","Broken Shaft","Ranged weapons","Common",{{"Ranged",50}},"Your arrows stay in the target for 10 seconds. The next melee hit on them, by anyone, deals 4 extra damage.","+2% ranged damage",{{"Ranged",2}}},
	{"WalkAndWait","Walk and Wait","Ranged weapons","Rare",{{"after HeldBreath",0},{"Ranged",50}},"You can walk with a drawn bow for up to 10 seconds without using stamina.","+6 stamina",{{"Stamina",6}}},
	{"MarkedQuarry","Marked Quarry","Ranged weapons","Rare",{{"after LimbShot",0},{"Ranged",75}},"Shoot the same enemy twice within 8 seconds and you see them through walls for 10 seconds.","+3% ranged damage",{{"Ranged",3}}},
	{"WarmHands","Warm Hands","Attunement","Common",{{"Attunement",10}},"Touch a campfire, lamp or torch to light it without tools.","+20 mana",{{"Mana",20}}},
	{"SteadyLight","Steady Light","Attunement","Common",{{"Attunement",10}},"Mend heals a second friend within 10 studs for 40% of its value.","+6% healing received",{{"Healing",6}}},
	{"Kindling","Kindling","Attunement","Common",{{"Attunement",25}},"Your fire deals 25% more burning damage to an enemy who is sprinting.","+3% spell damage",{{"Spell",3}}},
	{"LeaveItHanging","Leave It Hanging","Attunement","Common",{{"Attunement",25}},"You can place a storm strike in the air for 6 seconds. It hits the first enemy to walk under it.","+12 mana",{{"Mana",12}}},
	{"Undertow","Undertow","Attunement","Common",{{"Attunement",25}},"Your sea spells pull targets 6 studs towards you instead of pushing them away.","+3% spell damage",{{"Spell",3}}},
	{"UnfinishedSign","Unfinished Sign","Attunement","Common",{{"Attunement",25}},"After a quick cast, your next fully charged spell within 4 seconds costs 30% less.","+6% mana return",{{"ManaReturn",6}}},
	{"RedThread","Red Thread","Attunement","Common",{{"Attunement",50}},"An enemy hit by your blood magic leaves glowing footprints that you can see for 15 seconds.","+3 health",{{"Health",3}}},
	{"GlassShield","Glass Shield","Attunement","Common",{{"Attunement",50}},"When your Aegis breaks, it deals 10 damage to everyone within 8 studs.","+4 poise",{{"Poise",4}}},
	{"SecondSignature","Second Signature","Attunement","Rare",{{"Attunement",75}},"Cast the same spell twice in a row and the second cast is 15% stronger.","+3% spell damage",{{"Spell",3}}},
	{"FireWithFire","Fire With Fire","Attunement","Rare",{{"Attunement",75}},"If your spell meets an enemy spell of the same school, both vanish and you regain what yours cost.","+12 mana",{{"Mana",12}}},
	{"BorrowTheRain","Borrow the Rain","Attunement","Common",{{"Attunement",50}},"In rain, your sea and storm spells cost 15% less.","+6% mana return",{{"ManaReturn",6}}},
	{"RingOfSigns","Ring of Signs","Attunement","Common",{{"Attunement",50}},"Every spell that hits adds a sign around you, up to five. Your next charged spell uses them all and gains 4% power for each. Being staggered breaks them.","+8 mana",{{"Mana",8}}},
	{"SpreadingFire","Spreading Fire","Attunement","Rare",{{"after Kindling",0},{"Attunement",75}},"When a burning enemy falls, the fire jumps to the nearest enemy within 10 studs.","+3% spell damage",{{"Spell",3}}},
	{"StruckTwice","Struck Twice","Attunement","Rare",{{"after LeaveItHanging",0},{"Attunement",75}},"Your hanging storm strike also hits a second enemy within 10 studs for half its damage.","+3% spell damage",{{"Spell",3}}},
	{"OffYourFeet","Off Your Feet","Attunement","Rare",{{"after Undertow",0},{"Attunement",75}},"Enemies pulled by your sea spells can't jump or dodge for 0.5 seconds.","+8 mana",{{"Mana",8}}},
	{"FollowTheRed","Follow the Red","Attunement","Rare",{{"after RedThread",0},{"Attunement",75}},"You run 10% faster while you follow the footprints of Red Thread.","+8% mana return",{{"ManaReturn",8}}},
	{"CleanLight","Clean Light","Attunement","Rare",{{"after SteadyLight",0},{"Attunement",75}},"Your Mend also stops bleeding, burning and poison on everyone it heals.","+6% healing received",{{"Healing",6}}},
	{"BroadBack","Broad Back","Strength","Common",{{"Strength",10}},"Carrying a fallen friend no longer slows you.","+6 carry weight, +2 health",{{"Carry",6},{"Health",2}}},
	{"Grip","Grip","Strength","Common",{{"Strength",10}},"Blocking a heavy attack costs you 15% less poise.","+6 poise",{{"Poise",6}}},
	{"BeltGrab","Belt Grab","Strength","Common",{{"Strength",25}},"Press block as an enemy dodges past you to stop their dodge. 20 second cooldown.","+3 health",{{"Health",3}}},
	{"UpYouGo","Up You Go","Strength","Common",{{"Strength",25}},"Throw a friend up onto a ledge up to 14 studs high.","+8 stamina",{{"Stamina",8}}},
	{"ClimbersArms","Climber's Arms","Strength","Common",{{"Strength",25}},"Climbing costs 30% less stamina.","+8 carry weight",{{"Carry",8}}},
	{"ShoulderFirst","Shoulder First","Strength","Common",{{"Strength",50}},"Sprint into a staggered enemy to knock them down. 12 second cooldown.","+4 poise",{{"Poise",4}}},
	{"WhateverIsNearest","Whatever Is Nearest","Strength","Common",{{"Strength",50}},"Pick up stools, barrels and stones and throw them for 10 damage and 15 poise damage.","+3 health",{{"Health",3}}},
	{"TearFree","Tear Free","Strength","Common",{{"Strength",50}},"Once per fight, break out of a grab at once and deal 10 damage to whoever held you.","+2 health",{{"Health",2}}},
	{"HeavyHitter","Heavy Hitter","Strength","Rare",{{"Strength",75}},"Your last hit in any chain deals 20% more poise damage.","+3 health",{{"Health",3}}},
	{"CrushingWeight","Crushing Weight","Strength","Rare",{{"Strength",75}},"Hitting a knocked-down enemy deals 15% more damage.","+6 poise",{{"Poise",6}}},
	{"TwoOnTheHandle","Two on the Handle","Strength","Common",{{"Strength",25}},"Help a friend carry a great block of ore, a trophy or a log, and you both walk at full speed.","+6 carry weight",{{"Carry",6}}},
	{"LivingShield","Living Shield","Strength","Common",{{"Strength",50}},"Grab a staggered enemy and hold them for 1.5 seconds. Arrows and spells hit them instead of you. 25 second cooldown.","+1 health",{{"Health",1}}},
	{"WaitForIt","Wait for It","Strength","Rare",{{"Strength",50},{"Dexterity",25}},"With bare hands, hold the button to delay a Haymaker or the last punch of a chain by up to 0.25 seconds. Costs 5 stamina.","+6 stamina",{{"Stamina",6}}},
	{"SendThemBack","Send Them Back","Strength","Rare",{{"after BeltGrab",0},{"Strength",75}},"An enemy you stop with Belt Grab is thrown 10 studs and takes 10 damage.","+6 poise",{{"Poise",6}}},
	{"ThroughTheWall","Through the Wall","Strength","Rare",{{"after ShoulderFirst",0},{"Strength",75}},"Your shoulder charge breaks wooden walls. Enemies you push into stone take 8 extra damage.","+3 health",{{"Health",3}}},
	{"SecondHandhold","Second Handhold","Dexterity","Common",{{"Dexterity",10}},"If you miss a ledge by less than 2 studs, you grab it anyway.","+8 stamina",{{"Stamina",8}}},
	{"SoftFeet","Soft Feet","Dexterity","Common",{{"Dexterity",10}},"Your footsteps can't be heard beyond 10 studs while you walk or crouch, and you leave no tracks.","+8% stamina return",{{"StaminaReturn",8}}},
	{"TurnInTheAir","Turn in the Air","Dexterity","Common",{{"Dexterity",25}},"You can change direction once during each jump.","+6 stamina",{{"Stamina",6}}},
	{"BeamWalker","Beam Walker","Dexterity","Common",{{"Dexterity",25}},"You run at full speed on ropes, beams and rails, and can't be pushed off them by wind.","+6 stamina, +2 health",{{"Stamina",6},{"Health",2}}},
	{"TuckAndRoll","Tuck and Roll","Dexterity","Common",{{"Dexterity",25}},"Rolling as you land removes all fall damage from up to 40 studs.","+4 health",{{"Health",4}}},
	{"OffTheWall","Off the Wall","Dexterity","Common",{{"Dexterity",50}},"An attack made straight out of a wall run deals 15% more damage.","+6 stamina",{{"Stamina",6}}},
	{"EmptySaddle","Empty Saddle","Dexterity","Common",{{"Dexterity",50}},"Jump off a galloping horse straight into an attack that deals 15 poise damage in a 5 stud circle.","+3 health",{{"Health",3}}},
	{"SlipAway","Slip Away","Dexterity","Common",{{"Dexterity",50}},"Dodging behind a tree, a wall or a fighter breaks the enemy's lock on you.","+4% stamina return",{{"StaminaReturn",4}}},
	{"HookAndBlade","Hook and Blade","Dexterity","Rare",{{"Dexterity",75}},"Your grappling hook can catch an enemy up to 30 studs away and pulls you to them. 20 second cooldown.","+6 stamina",{{"Stamina",6}}},
	{"Untouched","Untouched","Dexterity","Rare",{{"Dexterity",75}},"While you are at full health, your dodges cost 25% less stamina.","+3 health",{{"Health",3}}},
	{"KeepTheSpeed","Keep the Speed","Dexterity","Common",{{"Dexterity",25}},"After a pole swing or a slide, you keep your speed for 3 more seconds.","+8 stamina",{{"Stamina",8}}},
	{"FreeStep","Free Step","Dexterity","Common",{{"Dexterity",50}},"The first dodge within 1 second after you land a hit costs no stamina. 6 second cooldown.","+4 stamina",{{"Stamina",4}}},
	{"TwiceInTheAir","Twice in the Air","Dexterity","Rare",{{"after TurnInTheAir",0},{"Dexterity",75}},"You can dash a second time in one jump.","+6 stamina",{{"Stamina",6}}},
	{"Gone","Gone","Dexterity","Rare",{{"after SlipAway",0},{"Dexterity",100}},"When Slip Away breaks a lock, you are also invisible for 1.5 seconds. 30 second cooldown.","+4% stamina return",{{"StaminaReturn",4}}},
	{"Rooted","Rooted","Endurance","Common",{{"Endurance",10}},"You are pushed back 30% less while blocking.","+6 poise",{{"Poise",6}}},
	{"ShortRest","Short Rest","Endurance","Common",{{"Endurance",10}},"Sitting still outside a fight restores health and stamina twice as fast.","+8 stamina",{{"Stamina",8}}},
	{"LongRoad","Long Road","Endurance","Common",{{"Endurance",25}},"Sprinting outside a fight costs half the stamina.","+10 stamina",{{"Stamina",10}}},
	{"Weathered","Weathered","Endurance","Common",{{"Endurance",25}},"Cold, ash and marsh mist take twice as long to harm you.","+4 health",{{"Health",4}}},
	{"ThreeStepsBack","Three Steps Back","Endurance","Common",{{"Endurance",25}},"Each hit you block while walking backwards gives you 4 stamina.","+6% stamina return",{{"StaminaReturn",6}}},
	{"ArrowHabit","Arrow Habit","Endurance","Common",{{"Endurance",50}},"You can block arrows and thrown weapons from the front while sprinting.","+6 poise",{{"Poise",6}}},
	{"SecondWind","Second Wind","Endurance","Common",{{"Endurance",50}},"When your stamina reaches 0, you regain 30. 45 second cooldown.","+4% stamina return",{{"StaminaReturn",4}}},
	{"QuickRecovery","Quick Recovery","Endurance","Common",{{"Endurance",50}},"You recover from stagger 15% faster, except when you were parried.","+4 poise",{{"Poise",4}}},
	{"EmptyLungs","Empty Lungs","Endurance","Rare",{{"Endurance",75}},"With no stamina left, you can still dodge at a cost of 8 health.","+4 health",{{"Health",4}}},
	{"NotYet","Not Yet","Endurance","Rare",{{"Endurance",75}},"The first time your guard breaks in a fight, you keep half your poise and are not staggered.","+4 stamina",{{"Stamina",4}}},
	{"SmallAppetite","Small Appetite","Endurance","Common",{{"Endurance",25}},"You need food half as often.","+8 stamina",{{"Stamina",8}}},
	{"Braced","Braced","Endurance","Common",{{"Endurance",50}},"Crouch while blocking, and a horse, a boar or a sprinting enemy that runs into you is knocked down. 15 second cooldown.","+4 poise",{{"Poise",4}}},
	{"MovingWall","Moving Wall","Endurance","Rare",{{"after Rooted",0},{"Endurance",75}},"You walk at full speed while blocking.","+6 poise",{{"Poise",6}}},
	{"ThirdWind","Third Wind","Endurance","Rare",{{"after SecondWind",0},{"Endurance",100}},"Second Wind also gives you 30 poise, and its cooldown is 15 seconds shorter.","+4% stamina return",{{"StaminaReturn",4}}},
	{"ThickSkin","Thick Skin","Vigor","Common",{{"Vigor",10}},"Light hits don't interrupt you while you drink or bandage.","+4 health",{{"Health",4}}},
	{"IronStomach","Iron Stomach","Vigor","Common",{{"Vigor",10}},"Raw or spoiled food never makes you ill, and meals last 20% longer.","+5 health",{{"Health",5}}},
	{"ScarTissue","Scar Tissue","Vigor","Common",{{"Vigor",25}},"A limb that has healed from a wound is half as likely to be wounded again for one hour.","+3 health",{{"Health",3}}},
	{"WalkItOff","Walk It Off","Vigor","Common",{{"Vigor",25}},"Your wounds close 5 seconds after a fight instead of 10.","+8% healing received",{{"Healing",8}}},
	{"BloodUp","Blood Up","Vigor","Common",{{"Vigor",25}},"Taking 25 or more damage from one hit gives you 15 stamina.","+6 stamina",{{"Stamina",6}}},
	{"SecondBreath","Second Breath","Vigor","Common",{{"Vigor",50}},"Once per fight, falling below 30% health restores all your stamina.","+2 health",{{"Health",2}}},
	{"Clotting","Clotting","Vigor","Common",{{"Vigor",50}},"Bleeding lasts half as long on you.","+6% healing received",{{"Healing",6}}},
	{"LoudHeart","Loud Heart","Vigor","Common",{{"Vigor",50}},"Below 40% health, you can see enemies through walls within 20 studs.","+3 health",{{"Health",3}}},
	{"LastOneUp","Last One Up","Vigor","Rare",{{"Vigor",75}},"When everyone else in your group is down, you take 15% less damage.","+3 health",{{"Health",3}}},
	{"LongGoodbye","Long Goodbye","Vigor","Rare",{{"Vigor",75}},"A blow that would kill you leaves you fighting for 2 more seconds. Kill your attacker in that time and you survive with 5 health. Once per fight.","+3 health",{{"Health",3}}},
	{"WarmCompany","Warm Company","Vigor","Common",{{"Vigor",25}},"Friends who rest within 10 studs of you heal 25% faster.","+4 health",{{"Health",4}}},
	{"StubbornBones","Stubborn Bones","Vigor","Common",{{"Vigor",50}},"A wounded limb keeps working normally for another 10 seconds. Once per limb in each fight.","+2 health",{{"Health",2}}},
	{"PaidBack","Paid Back","Vigor","Rare",{{"after BloodUp",0},{"Vigor",75}},"After a hit that triggers Blood Up, your next hit within 5 seconds gives you back 8 health. 15 second cooldown.","+3 health",{{"Health",3}}},
	{"SlowBlood","Slow Blood","Vigor","Rare",{{"after Clotting",0},{"Vigor",75}},"Poison and burning also last half as long on you.","+6% healing received",{{"Healing",6}}},
	{"ClearMind","Clear Mind","Intelligence","Common",{{"Intelligence",10}},"Mana starts to return 0.3 seconds sooner after a cast.","+16 mana",{{"Mana",16}}},
	{"ReadTheBeast","Read the Beast","Intelligence","Common",{{"Intelligence",10}},"Look at a creature for 5 seconds to see its health, its weakness and what it resists.","+4 health",{{"Health",4}}},
	{"MarginNotes","Margin Notes","Intelligence","Common",{{"Intelligence",25}},"Once a spell has hit you, you see its name as soon as an enemy begins to cast it.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"Mapmaker","Mapmaker","Intelligence","Common",{{"Intelligence",25}},"Everything you discover is added to the map of every group member.","+12 mana, +4 stamina",{{"Mana",12},{"Stamina",4}}},
	{"FalseSeal","False Seal","Intelligence","Common",{{"Intelligence",25}},"Start charging one spell and switch to another halfway. The enemy sees only the first seal. 15 second cooldown.","+12 mana",{{"Mana",12}}},
	{"SpareThought","Spare Thought","Intelligence","Common",{{"Intelligence",50}},"You get one more ability slot, for spells only.","+8 mana",{{"Mana",8}}},
	{"RunningOver","Running Over","Intelligence","Common",{{"Intelligence",50}},"At full mana, you slowly build a shield of up to 10 health.","+4% mana return",{{"ManaReturn",4}}},
	{"DeadLanguages","Dead Languages","Intelligence","Common",{{"Intelligence",50}},"You can read old inscriptions. They open sealed rooms and show where treasure lies.","+8% mana return",{{"ManaReturn",8}}},
	{"CleanSlate","Clean Slate","Intelligence","Rare",{{"Intelligence",75}},"Spend 50 mana to remove poison, bleeding, burning and slowing from yourself. 30 second cooldown.","+12 mana",{{"Mana",12}}},
	{"LongGame","Long Game","Intelligence","Rare",{{"Intelligence",75}},"After 45 seconds of fighting an enemy, you see which of their skills are ready.","+6% mana return",{{"ManaReturn",6}}},
	{"Lecture","Lecture","Intelligence","Common",{{"Intelligence",25}},"Weaknesses you find with a long look at a creature are shown to your whole group. You all deal 5% more damage to it for 5 minutes.","+12 mana",{{"Mana",12}}},
	{"TrainOfThought","Train of Thought","Intelligence","Common",{{"Intelligence",50}},"Three different spells in a row give back 20 mana.","+8 mana",{{"Mana",8}}},
	{"ToldYouSo","Told You So","Intelligence","Rare",{{"after MarginNotes",0},{"Intelligence",75}},"Dodge or block a spell whose name you could read, and you gain 10 mana.","+12 mana",{{"Mana",12}}},
	{"TurnThePage","Turn the Page","Intelligence","Rare",{{"after SpareThought",0},{"Intelligence",100}},"You can swap one equipped spell during a fight. It takes 2 seconds. Once per fight.","+4% mana return",{{"ManaReturn",4}}},
	{"EyesFront","Eyes Front","Willpower","Common",{{"Willpower",10}},"Bright flashes and sudden darkness can't blind you.","+8% resistance to stuns, fear and slows",{{"Resist",8}}},
	{"StareItDown","Stare It Down","Willpower","Common",{{"Willpower",10}},"Wild animals of a lower level than you won't attack while you face them and walk slowly.","+4 health",{{"Health",4}}},
	{"NoNameForIt","No Name for It","Willpower","Common",{{"Willpower",25}},"Fear slows you by 20% instead of making you run.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"BiteTheTongue","Bite the Tongue","Willpower","Common",{{"Willpower",25}},"Enemies can't see your health bar until it falls below half.","+8 poise",{{"Poise",8}}},
	{"HoldFast","Hold Fast","Willpower","Common",{{"Willpower",25}},"Slowing effects on you are 25% weaker.","+3 health",{{"Health",3}}},
	{"NeverRushed","Never Rushed","Willpower","Common",{{"Willpower",50}},"When you parry an attack that was held back, you regain 20 stamina and the attacker loses 15 stamina.","+4 poise",{{"Poise",4}}},
	{"Unmoved","Unmoved","Willpower","Common",{{"Willpower",50}},"The first stun in each fight lasts half as long.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"Again","Again","Willpower","Common",{{"Willpower",50}},"You deal 6% more damage to the last player or creature that killed you, until you beat them.","+3 health",{{"Health",3}}},
	{"SteadyCompany","Steady Company","Willpower","Common",{{"Willpower",50}},"Group members within 20 studs resist fear 25% better.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"OnlyPushed","Only Pushed","Willpower","Rare",{{"Willpower",75}},"Attacks that would knock you down push you back instead. 15 second cooldown.","+6 poise",{{"Poise",6}}},
	{"SayItAloud","Say It Aloud","Willpower","Rare",{{"Willpower",75}},"Name one enemy at the start of a fight. They can't slow you, and your damage to everyone else falls by 15%. 2 minute cooldown.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"QuietRoom","Quiet Room","Willpower","Common",{{"Willpower",25}},"Stand still for 3 seconds and you hear hidden players and secret doors within 20 studs.","+3 health",{{"Health",3}}},
	{"LookTwice","Look Twice","Willpower","Common",{{"Willpower",50}},"Decoys, disguises and false seals look faded to you.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"HardStareBack","Hard Stare Back","Willpower","Rare",{{"after NoNameForIt",0},{"Willpower",75}},"When fear on you ends, whoever caused it is slowed by 20% for 3 seconds.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"StillUnmoved","Still Unmoved","Willpower","Rare",{{"after Unmoved",0},{"Willpower",100}},"After a stun ends, you can't be stunned again for 4 seconds.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"Spellblade","Spellblade","Two paths","Rare",{{"Medium",50},{"Attunement",50}},"Each parry restores 10 mana.","+12 mana",{{"Mana",12}}},
	{"UnderTheGuard","Under the Guard","Two paths","Rare",{{"Light",50},{"Dexterity",50}},"Slide into a blocking enemy to come up behind them. 12 second cooldown.","+6 stamina",{{"Stamina",6}}},
	{"TheKnifeSaysIt","The Knife Says It","Two paths","Rare",{{"Light",50},{"Attunement",50}},"Load a spell into a thrown light weapon. The spell goes off where the weapon lands.","+2% spell damage",{{"Spell",2}}},
	{"WeightOfTheSwing","Weight of the Swing","Two paths","Rare",{{"Heavy",50},{"Strength",50}},"While you charge a heavy attack, light hits can't stagger you.","+4 poise",{{"Poise",4}}},
	{"FallingStar","Falling Star","Two paths","Rare",{{"Heavy",50},{"Attunement",75}},"Cast a spell while charging a heavy attack and it goes off on the target when the attack hits.","+2% spell damage",{{"Spell",2}}},
	{"TowerAndGate","Tower and Gate","Two paths","Rare",{{"Heavy",50},{"Endurance",50}},"A heavy weapon blocks arrows and spells from the front as well as a shield does.","+3 health",{{"Health",3}}},
	{"FullLoad","Full Load","Two paths","Rare",{{"Strength",75},{"Endurance",50}},"When your load is above 60%, your dodge becomes a short charge that can't be staggered and deals 5 damage.","+4 poise",{{"Poise",4}}},
	{"WalkingWord","Walking Word","Two paths","Rare",{{"Attunement",50},{"Intelligence",25}},"You walk at full speed while you charge a spell.","+12 mana",{{"Mana",12}}},
	{"QuietCasting","Quiet Casting","Two paths","Rare",{{"Attunement",50},{"Dexterity",25}},"Spells you cast while crouching make no sound and no light until they hit.","+8% mana return",{{"ManaReturn",8}}},
	{"PayInRed","Pay in Red","Two paths","Rare",{{"Attunement",50},{"Vigor",50}},"Below 40% health, your blood spells cost 5 health instead of mana.","+3 health",{{"Health",3}}},
	{"QuickSwap","Quick Swap","Two paths","Rare",{{"Light",50},{"Heavy",50}},"Change from a light to a heavy weapon in the middle of a chain without ending it. 8 second cooldown.","+4 stamina",{{"Stamina",4}}},
	{"Duellist","Duellist","Two paths","Rare",{{"Medium",50},{"Dexterity",50}},"With only one enemy within 20 studs, you deal 3% more damage and take 3% less.","+3% medium weapon damage",{{"Medium",3}}},
	{"RopeAndRider","Rope and Rider","Two paths","Rare",{{"Strength",50},{"Dexterity",25}},"Your grappling hook can pull a rider off a horse from up to 30 studs away. 20 second cooldown.","+8 poise",{{"Poise",8}}},
	{"HitAndRun","Hit and Run","Two paths","Rare",{{"Ranged",50},{"Dexterity",50}},"After a dodge, your next shot within 2 seconds deals 3 more damage.","+3% ranged damage",{{"Ranged",3}}},
	{"TradingPlaces","Trading Places","Two paths","Rare",{{"Willpower",25},{"Dexterity",25}},"Dodge through a group member to swap places with them. 15 second cooldown.","+4 health",{{"Health",4}}},
	{"SharedBurden","Shared Burden","Two paths","Rare",{{"Vigor",50},{"Willpower",25}},"When a group member within 15 studs would be wounded, you take the wound for them. Once per fight.","+4 health",{{"Health",4}}},
	{"WardensStance","Warden's Stance","Two paths","Rare",{{"Endurance",50},{"Willpower",50}},"After you block for 2 seconds without pause, you take 10% less damage until you lower your guard.","+4 poise",{{"Poise",4}}},
	{"BattleReader","Battle Reader","Two paths","Rare",{{"Intelligence",50},{"Medium",25}},"After you parry the same enemy three times, you see their stamina and poise for the rest of the fight.","+6 stamina",{{"Stamina",6}}},
	{"RunnersHeart","Runner's Heart","Two paths","Rare",{{"Dexterity",50},{"Vigor",25}},"Sprinting straight away from a fight costs no stamina for 4 seconds. 40 second cooldown.","+8% stamina return",{{"StaminaReturn",8}}},
	{"IronMantle","Iron Mantle","Two paths","Rare",{{"Strength",50},{"Vigor",50}},"Each piece of plate you wear gives 1 more poise.","+3 health",{{"Health",3}}},
	{"DancingGuard","Dancing Guard","Two paths","Rare",{{"Medium",50},{"Endurance",50}},"A parry slows every enemy within 8 studs by 20% for 2 seconds.","+4 poise",{{"Poise",4}}},
	{"CutTheWord","Cut the Word","Two paths","Rare",{{"Light",50},{"Willpower",50}},"Hit a casting enemy with a light weapon, and that spell's cooldown lasts 3 seconds longer.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"BorrowedSpell","Borrowed Spell","Two paths","Rare",{{"Dexterity",50},{"Attunement",50}},"Dodge a spell at the last moment and you can cast it once yourself within 10 seconds. 40 second cooldown.","+1% spell damage",{{"Spell",1}}},
	{"LightningInTheHeel","Lightning in the Heel","Two paths","Rare",{{"Dexterity",75},{"Attunement",50}},"Within 3 seconds after a storm spell, dashing through an enemy deals 8 damage to them.","+3% spell damage",{{"Spell",3}}},
	{"BurnItShut","Burn It Shut","Two paths","Rare",{{"Attunement",50},{"Endurance",25}},"Use your own fire to stop your bleeding at once. It costs 5 health.","+8% healing received",{{"Healing",8}}},
	{"RedIron","Red Iron","Two paths","Rare",{{"Heavy",50},{"Attunement",50}},"Hold your weapon in any fire for 2 seconds. Its next three hits burn for 4 damage each.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"ShieldThrow","Shield Throw","Two paths","Rare",{{"Strength",50},{"Endurance",25}},"Throw your shield up to 30 studs for 9 damage and 20 poise damage. It returns after 12 seconds.","+6 poise",{{"Poise",6}}},
	{"LanceArm","Lance Arm","Two paths","Rare",{{"Medium",50},{"Endurance",25}},"From a galloping horse, your first hit deals 25% more damage. 10 second cooldown.","+3% medium weapon damage",{{"Medium",3}}},
	{"LightningRod","Lightning Rod","Two paths","Rare",{{"Ranged",50},{"Attunement",50}},"Your storm spells always strike an enemy who has your arrow in them, up to 40 studs away. The arrow breaks.","+2% ranged damage",{{"Ranged",2}}},
	{"TooClose","Too Close","Two paths","Rare",{{"Ranged",50},{"Strength",50}},"A shot at an enemy within 8 studs pushes them back 8 studs. 12 second cooldown.","+3% ranged damage",{{"Ranged",3}}},
	{"TheGapInThePlate","The Gap in the Plate","Two paths","Rare",{{"Ranged",75},{"Intelligence",50}},"Aim at one enemy for 4 seconds and your next shot ignores 30% of their armour.","+2% ranged damage",{{"Ranged",2}}},
	{"BehindYou","Behind You","Two paths","Rare",{{"Willpower",50},{"Dexterity",50}},"When an enemy comes within 30 studs behind a group member, both of you see a warning.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"BattleCry","Battle Cry","Two paths","Rare",{{"Strength",50},{"Willpower",50}},"Shout to give yourself and your group within 20 studs 20 stamina. 45 second cooldown.","+6 stamina",{{"Stamina",6}}},
	{"PointThemOut","Point Them Out","Two paths","Rare",{{"Intelligence",50},{"Willpower",50}},"Mark one enemy for 10 seconds. Your group sees them through walls. 60 second cooldown.","+12 mana",{{"Mana",12}}},
	{"Crawl","Crawl","Two paths","Rare",{{"Vigor",50},{"Endurance",50}},"While you are down, you can crawl, and you last 10 seconds longer before you die.","+3 health",{{"Health",3}}},
	{"KipUp","Kip-Up","Two paths","Rare",{{"Vigor",25},{"Dexterity",50}},"When you are knocked down, press dodge to roll straight back onto your feet. It costs 20 stamina.","+6 stamina",{{"Stamina",6}}},
	{"ShorterBreath","Shorter Breath","Two paths","Rare",{{"Intelligence",75},{"Attunement",75}},"Each spell that hits takes 1 second off the cooldown of your other spells.","+4% mana return",{{"ManaReturn",4}}},
	{"InOneVoice","In One Voice","Two paths","Rare",{{"Attunement",50},{"Willpower",50}},"When you and a group member cast the same spell within 1 second of each other, both cost half.","+12 mana",{{"Mana",12}}},
	{"QuietPlate","Quiet Plate","Two paths","Rare",{{"Dexterity",50},{"Strength",50}},"Heavy armour makes no more noise on you than leather.","+6% stamina return",{{"StaminaReturn",6}}},
	{"TurnWithIt","Turn With It","Two paths","Rare",{{"Heavy",50},{"Dexterity",50}},"You can dodge once while charging a heavy attack without losing the charge. 8 second cooldown.","+2% heavy weapon damage",{{"Heavy",2}}},
	{"BaitTaken","Bait Taken","Two paths","Rare",{{"Intelligence",50},{"Dexterity",50}},"When you dodge because of an enemy's feint, you get the stamina back.","+6 stamina",{{"Stamina",6}}},
	{"GlassEdge","Glass Edge","Bargains","Common",{{"CR",20}},"You deal 8% more damage and take 8% more damage.","+4 stamina",{{"Stamina",4}}},
	{"LoneWolf","Lone Wolf","Bargains","Common",{{"CR",20}},"With no group member within 60 studs, you deal 4% more damage. With one nearby, you deal 4% less.","+6% stamina return",{{"StaminaReturn",6}}},
	{"LightPurse","Light Purse","Bargains","Common",{{"CR",10}},"You earn 10% more combat XP while you carry less than 100 gold, and 5% less while you carry more.","+3 health",{{"Health",3}}},
	{"OldFriend","Old Friend","Bargains","Common",{{"CR",40}},"Choose one weapon. You deal 6% more damage with it and 6% less with every other weapon. You can choose again after a respec.","+3 health",{{"Health",3}}},
	{"NoGuard","No Guard","Bargains","Common",{{"Light",50}},"You can no longer block. You deal 15% more damage, your dodges cost half as much stamina and your parry window is 5 frames longer.","+2% light weapon damage",{{"Light",2}}},
	{"AllIn","All In","Bargains","Common",{{"Heavy",50}},"A fully charged attack spends all your stamina. It deals 1% more damage for every 4 stamina spent.","+2% heavy weapon damage",{{"Heavy",2}}},
	{"BareChest","Bare Chest","Bargains","Common",{{"Strength",50}},"Without chest armour, you have 15 more poise.","+2 health",{{"Health",2}}},
	{"Overdraw","Overdraw","Bargains","Common",{{"Attunement",50}},"You can cast without enough mana. Each 2 missing mana costs you 1 health.","+8 mana",{{"Mana",8}}},
	{"OneSong","One Song","Bargains","Common",{{"Attunement",50}},"You can equip only one spell. It costs 40% less and its cooldown is 30% shorter.","+1% spell damage",{{"Spell",1}}},
	{"BurningLow","Burning Low","Bargains","Rare",{{"Attunement",75}},"Your spells are 15% stronger below half mana and 5% weaker above it.","+6% mana return",{{"ManaReturn",6}}},
	{"NightEyes","Night Eyes","Bargains","Common",{{"Dexterity",25}},"You see clearly in the dark, but bright flashes blind you for twice as long.","+8 stamina",{{"Stamina",8}}},
	{"MeatEater","Meat Eater","Bargains","Common",{{"Vigor",25}},"Meals with meat last twice as long. Other meals give you nothing.","+4 health",{{"Health",4}}},
	{"SlowToAnger","Slow to Anger","Bargains","Common",{{"Endurance",50}},"You deal 3% less damage in the first 10 seconds of a fight and 10% more after 20 seconds.","+4 stamina",{{"Stamina",4}}},
	{"LateMedicine","Late Medicine","Bargains","Rare",{{"Vigor",75}},"Healing you receive in a fight arrives 4 seconds later and is 40% stronger.","+6% healing received",{{"Healing",6}}},
	{"ColdShoulder","Cold Shoulder","Bargains","Rare",{{"Willpower",75}},"Friends can't heal you. Stuns, slows and fear last 30% shorter on you.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"SecondHelping","Second Helping","Bargains","Common",{{"Endurance",25}},"You can have two meal bonuses at once, but you need food twice as often.","+8 carry weight",{{"Carry",8}}},
	{"CaveLungs","Cave Lungs","Mining","Rare",{{"Mining",25},{"Vigor",25}},"You can breathe bad air in caves for 5 minutes longer.","+2% Mining XP, +2 health",{{"XP Mining",2},{"Health",2}}},
	{"EchoTap","Echo Tap","Mining","Rare",{{"Mining",25},{"Intelligence",25}},"Tap a cave wall to see hidden rooms and weak walls within 25 studs. 30 second cooldown.","+2% Mining XP, +8 mana",{{"XP Mining",2},{"Mana",8}}},
	{"StoneSense","Stone Sense","Mining","Rare",{{"Mining",50},{"Endurance",25}},"You see ore through rock within 40 studs.","+2% Mining XP, +2 stamina",{{"XP Mining",2},{"Stamina",2}}},
	{"StrikeTheSeam","Strike the Seam","Mining","Rare",{{"Mining",50},{"Heavy",25}},"A charged heavy attack mines a vein at once, for half of its ore.","+2% Mining XP, +2% heavy weapon damage",{{"XP Mining",2},{"Heavy",2}}},
	{"BeforeItFalls","Before It Falls","Mining","Rare",{{"Mining",50},{"Dexterity",25}},"You are warned 1.5 seconds before rock falls, and see where it will land.","+2% Mining XP, +4 stamina",{{"XP Mining",2},{"Stamina",4}}},
	{"MinersArm","Miner's Arm","Mining","Rare",{{"Mining",75},{"Strength",50}},"Your hits deal 25% more damage to stone creatures and to armour made of stone.","+2% Mining XP, +2 poise",{{"XP Mining",2},{"Poise",2}}},
	{"Canary","Canary","Mining","Rare",{{"Mining",25},{"Willpower",25}},"Underground, you hear a soft tone when an unfriendly creature is within 40 studs.","+2% Mining XP, +2 health",{{"XP Mining",2},{"Health",2}}},
	{"LongerLight","Longer Light","Mining","Rare",{{"Mining",25},{"Intelligence",10}},"Lamps you carry shine 40% further underground.","+2% Mining XP, +8 mana",{{"XP Mining",2},{"Mana",8}}},
	{"HoldItUp","Hold It Up","Mining","Rare",{{"Mining",50},{"Strength",25}},"Hold up a falling roof with your back for 6 seconds, so your group can get out.","+2% Mining XP, +2 carry weight",{{"XP Mining",2},{"Carry",2}}},
	{"GemSplitter","Gem Splitter","Mining","Rare",{{"Mining",75},{"Light",25}},"Finish a gem vein with a light weapon and there is a 20% chance of a second gem.","+2% Mining XP, +1% light weapon damage",{{"XP Mining",2},{"Light",1}}},
	{"LooseCeiling","Loose Ceiling","Mining","Rare",{{"Mining",75},{"Heavy",50}},"Hit a cave wall with a charged attack to bring rocks down within 8 studs. They deal 12 damage. 40 second cooldown.","+1% Mining XP, +1% heavy weapon damage",{{"XP Mining",1},{"Heavy",1}}},
	{"CampHammer","Camp Hammer","Smithing","Rare",{{"Smithing",25},{"Strength",25}},"Repair gear at any campfire, up to 50% of its condition.","+2% Smithing XP, +4 carry weight",{{"XP Smithing",2},{"Carry",4}}},
	{"SmithsEye","Smith's Eye","Smithing","Rare",{{"Smithing",50},{"Strength",25}},"You see how worn an enemy's weapon and armour are.","+2% Smithing XP, +2 health",{{"XP Smithing",2},{"Health",2}}},
	{"CutToFit","Cut to Fit","Smithing","Rare",{{"Smithing",50},{"Endurance",25}},"Armour you forge for yourself weighs 10% less on you.","+2% Smithing XP, +2 stamina",{{"XP Smithing",2},{"Stamina",2}}},
	{"FreshFromTheFire","Fresh from the Fire","Smithing","Rare",{{"Smithing",50},{"Attunement",25}},"A weapon you forged deals 5% more damage to monsters for one hour after you sharpen it at a forge.","+2% Smithing XP, +2% spell damage",{{"XP Smithing",2},{"Spell",2}}},
	{"TwiceFolded","Twice Folded","Smithing","Rare",{{"Smithing",75},{"Medium",50}},"Weapons you forge lose condition 40% slower, no matter who uses them.","+2% Smithing XP, +1% medium weapon damage",{{"XP Smithing",2},{"Medium",1}}},
	{"LooseRivet","Loose Rivet","Smithing","Rare",{{"Smithing",75},{"Dexterity",50}},"Your hits wear down enemy armour 50% faster.","+1% Smithing XP, +2 stamina",{{"XP Smithing",1},{"Stamina",2}}},
	{"BorrowedEdge","Borrowed Edge","Smithing","Rare",{{"Smithing",25},{"Light",25}},"Sharpen a friend's weapon at a camp. It deals 3% more damage to monsters for 30 minutes.","+2% Smithing XP, +2% light weapon damage",{{"XP Smithing",2},{"Light",2}}},
	{"WellShod","Well Shod","Smithing","Rare",{{"Smithing",25},{"Dexterity",25}},"Horses you shoe run 5% faster on roads for one day.","+2% Smithing XP, +4 stamina",{{"XP Smithing",2},{"Stamina",4}}},
	{"BackToTheFire","Back to the Fire","Smithing","Rare",{{"Smithing",50},{"Intelligence",25}},"Melt down anything forged and get 70% of its metal back.","+2% Smithing XP, +4 mana",{{"XP Smithing",2},{"Mana",4}}},
	{"RingingSteel","Ringing Steel","Smithing","Rare",{{"Smithing",50},{"Medium",25}},"Parry with a weapon you forged and the attacker's weapon loses 2% of its condition.","+2% Smithing XP, +1% medium weapon damage",{{"XP Smithing",2},{"Medium",1}}},
	{"TwoHeads","Two Heads","Smithing","Rare",{{"Smithing",75},{"Strength",50}},"Forge a weapon that has two heads. Outside a fight, you can switch it between two weight classes.","+1% Smithing XP, +2 carry weight",{{"XP Smithing",1},{"Carry",2}}},
	{"SameWind","Same Wind","Hunting","Rare",{{"Hunting",25},{"Dexterity",25}},"Animals notice you from half the distance while you crouch.","+2% Hunting XP, +4 stamina",{{"XP Hunting",2},{"Stamina",4}}},
	{"FieldButcher","Field Butcher","Hunting","Rare",{{"Hunting",25},{"Light",25}},"You skin animals 40% faster with a light weapon in hand.","+2% Hunting XP, +2% light weapon damage",{{"XP Hunting",2},{"Light",2}}},
	{"ColdTracks","Cold Tracks","Hunting","Rare",{{"Hunting",50},{"Intelligence",25}},"Tracks show you what passed, how long ago and in which direction, for animals and players.","+2% Hunting XP, +8 mana",{{"XP Hunting",2},{"Mana",8}}},
	{"OneCleanShot","One Clean Shot","Hunting","Rare",{{"Hunting",50},{"Ranged",50}},"Killing an animal with one shot always gives its best hide.","+2% Hunting XP, +1% ranged damage",{{"XP Hunting",2},{"Ranged",1}}},
	{"BaitTheOldOne","Bait the Old One","Hunting","Rare",{{"Hunting",50},{"Willpower",25}},"Lay bait that draws the rarest animal of the area within 3 minutes. Once an hour.","+2% Hunting XP, +1 health",{{"XP Hunting",2},{"Health",1}}},
	{"KnowYourPrey","Know Your Prey","Hunting","Rare",{{"Hunting",75},{"Medium",25}},"After you have skinned ten of a creature, you deal 10% more damage to its kind.","+2% Hunting XP, +2 stamina",{{"XP Hunting",2},{"Stamina",2}}},
	{"BorrowedVoice","Borrowed Voice","Hunting","Rare",{{"Hunting",25},{"Willpower",10}},"Make an animal's call come from any spot within 100 studs. Animals and players both hear it. 30 second cooldown.","+2% Hunting XP, +2 health",{{"XP Hunting",2},{"Health",2}}},
	{"TrophyOnTheWall","Trophy on the Wall","Hunting","Rare",{{"Hunting",50},{"Strength",25}},"Hang a rare animal's head at your camp. Everyone who rests there takes 5% less damage from its kind for one hour.","+2% Hunting XP, +2 health",{{"XP Hunting",2},{"Health",2}}},
	{"LieLow","Lie Low","Hunting","Rare",{{"Hunting",50},{"Endurance",25}},"Lie down in tall grass and nobody can see you from more than 15 studs away until you move.","+2% Hunting XP, +2 stamina",{{"XP Hunting",2},{"Stamina",2}}},
	{"WarmShapes","Warm Shapes","Hunting","Rare",{{"Hunting",75},{"Dexterity",50}},"At night, you see animals and players within 40 studs as faint outlines.","+1% Hunting XP, +2 stamina",{{"XP Hunting",1},{"Stamina",2}}},
	{"Needlework","Needlework","Crafting","Rare",{{"Crafting",25},{"Light",10}},"You can walk while you bandage yourself.","+2% Crafting XP, +4% healing received",{{"XP Crafting",2},{"Healing",4}}},
	{"QuickStrap","Quick Strap","Crafting","Rare",{{"Crafting",25},{"Endurance",25}},"You can change one piece of armour during a fight. It takes 2 seconds.","+2% Crafting XP, +4 poise",{{"XP Crafting",2},{"Poise",4}}},
	{"HiddenPocket","Hidden Pocket","Crafting","Rare",{{"Crafting",50},{"Willpower",25}},"Choose one item that weighs less than 1. It never drops when you die.","+1% Crafting XP, +1 health",{{"XP Crafting",1},{"Health",1}}},
	{"GoodSnare","Good Snare","Crafting","Rare",{{"Crafting",50},{"Strength",25}},"Set a rope snare that holds whoever steps in it for 1.5 seconds. You can have one out at a time.","+2% Crafting XP, +2 stamina",{{"XP Crafting",2},{"Stamina",2}}},
	{"SewnSpell","Sewn Spell","Crafting","Rare",{{"Crafting",50},{"Attunement",25}},"Sew one of your spells into a scroll that anyone can use once, at 60% power.","+2% Crafting XP, +4 mana",{{"XP Crafting",2},{"Mana",4}}},
	{"CloakOnTheWind","Cloak on the Wind","Crafting","Rare",{{"Crafting",75},{"Dexterity",50}},"Hold jump while wearing a cloak to fall at a third of the speed for 3 seconds.","+2% Crafting XP, +2 stamina",{{"XP Crafting",2},{"Stamina",2}}},
	{"Patchwork","Patchwork","Crafting","Rare",{{"Crafting",25},{"Vigor",10}},"Repair cloth and leather anywhere, up to 60% of its condition.","+2% Crafting XP, +2 health",{{"XP Crafting",2},{"Health",2}}},
	{"Banner","Banner","Crafting","Rare",{{"Crafting",25},{"Willpower",10}},"Sew a banner for your group and plant it. Members within 30 studs heal 20% faster outside fights.","+2% Crafting XP, +4% resistance to stuns, fear and slows",{{"XP Crafting",2},{"Resist",4}}},
	{"RopeBridge","Rope Bridge","Crafting","Rare",{{"Crafting",50},{"Strength",25}},"Stretch a rope between two points up to 60 studs apart. Anyone can cross it for 10 minutes.","+2% Crafting XP, +2 carry weight",{{"XP Crafting",2},{"Carry",2}}},
	{"SecondLining","Second Lining","Crafting","Rare",{{"Crafting",75},{"Attunement",25}},"Clothing you make has room for one more charm.","+1% Crafting XP, +4 mana",{{"XP Crafting",1},{"Mana",4}}},
	{"ShakeWell","Shake Well","Alchemy","Rare",{{"Alchemy",25},{"Dexterity",25}},"You can throw a potion. It works at 60% strength on everyone within 6 studs.","+2% Alchemy XP, +4 stamina",{{"XP Alchemy",2},{"Stamina",4}}},
	{"SmokeFlower","Smoke Flower","Alchemy","Rare",{{"Alchemy",50},{"Light",25}},"Use one flower to make smoke 10 studs wide for 4 seconds. 40 second cooldown.","+2% Alchemy XP, +1% light weapon damage",{{"XP Alchemy",2},{"Light",1}}},
	{"DippedArrows","Dipped Arrows","Alchemy","Rare",{{"Alchemy",50},{"Ranged",25}},"One vial of poison or oil coats 10 arrows instead of 3.","+2% Alchemy XP, +2% ranged damage",{{"XP Alchemy",2},{"Ranged",2}}},
	{"Hothouse","Hothouse","Alchemy","Rare",{{"Alchemy",50},{"Intelligence",25}},"Plant one wild flower at your camp. It grows back there every day.","+2% Alchemy XP, +8 mana",{{"XP Alchemy",2},{"Mana",8}}},
	{"SteepedBlade","Steeped Blade","Alchemy","Rare",{{"Alchemy",75},{"Intelligence",50}},"Weapon oils last twice as long.","+2% Alchemy XP, +4 mana",{{"XP Alchemy",2},{"Mana",4}}},
	{"BuiltUp","Built Up","Alchemy","Rare",{{"Alchemy",75},{"Vigor",50}},"Poison deals 30% less damage to you.","+2% Alchemy XP, +1 health",{{"XP Alchemy",2},{"Health",1}}},
	{"TasteTest","Taste Test","Alchemy","Rare",{{"Alchemy",25},{"Vigor",25}},"Taste any flower or potion to learn what it does. It can't harm you.","+2% Alchemy XP, +2 health",{{"XP Alchemy",2},{"Health",2}}},
	{"UnderTheTongue","Under the Tongue","Alchemy","Rare",{{"Alchemy",50},{"Endurance",25}},"Drink one potion ahead of time. It starts working when your health falls below 40%.","+1% Alchemy XP, +1 health",{{"XP Alchemy",1},{"Health",1}}},
	{"FireWater","Fire Water","Alchemy","Rare",{{"Alchemy",50},{"Strength",25}},"Throw a flask that burns the ground 6 studs wide for 4 seconds, for 3 damage each second. 30 second cooldown.","+2% Alchemy XP, +2 poise",{{"XP Alchemy",2},{"Poise",2}}},
	{"ThreeForOne","Three for One","Alchemy","Rare",{{"Alchemy",75},{"Intelligence",50}},"Turn three flowers of one kind into one rarer flower from the same region.","+1% Alchemy XP, +4 mana",{{"XP Alchemy",1},{"Mana",4}}},
	{"CompanyTable","Company Table","Cooking","Rare",{{"Cooking",25},{"Endurance",25}},"Everyone who eats at your fire gets your meal's bonus for 50% longer.","+2% Cooking XP, +4 stamina",{{"XP Cooking",2},{"Stamina",4}}},
	{"WellSalted","Well Salted","Cooking","Rare",{{"Cooking",25},{"Strength",25}},"Food you cook never spoils and weighs half as much.","+3% Cooking XP, +4 carry weight",{{"XP Cooking",3},{"Carry",4}}},
	{"SmellOfHome","Smell of Home","Cooking","Rare",{{"Cooking",50},{"Willpower",25}},"A travelling merchant with rare goods visits your campfire once a day.","+2% Cooking XP, +2 health",{{"XP Cooking",2},{"Health",2}}},
	{"GoodMorning","Good Morning","Cooking","Rare",{{"Cooking",50},{"Dexterity",25}},"For 20 minutes after a breakfast you cooked, sprinting and climbing cost 20% less stamina outside fights.","+2% Cooking XP, +4% stamina return",{{"XP Cooking",2},{"StaminaReturn",4}}},
	{"BoneBroth","Bone Broth","Cooking","Rare",{{"Cooking",50},{"Vigor",25}},"Everyone who shares your broth is 25% less likely to be wounded for 20 minutes.","+2% Cooking XP, +2% healing received",{{"XP Cooking",2},{"Healing",2}}},
	{"PetalsInThePot","Petals in the Pot","Cooking","Rare",{{"Cooking",75},{"Attunement",25}},"Cook with a rare bloom and the meal also gives 15 mana for one hour.","+2% Cooking XP, +2% mana return",{{"XP Cooking",2},{"ManaReturn",2}}},
	{"PackedLunch","Packed Lunch","Cooking","Rare",{{"Cooking",25},{"Endurance",10}},"You can eat while walking or riding.","+3% Cooking XP, +4 stamina",{{"XP Cooking",3},{"Stamina",4}}},
	{"TasteItFirst","Taste It First","Cooking","Rare",{{"Cooking",50},{"Intelligence",25}},"Before you cook, you see exactly which meal your ingredients will make.","+2% Cooking XP, +8 mana",{{"XP Cooking",2},{"Mana",8}}},
	{"PepperInTheEyes","Pepper in the Eyes","Cooking","Rare",{{"Cooking",50},{"Light",25}},"Throw a handful of spice to blur an enemy's sight for 1.5 seconds. 30 second cooldown.","+2% Cooking XP, +1% light weapon damage",{{"XP Cooking",2},{"Light",1}}},
	{"LongTable","Long Table","Cooking","Rare",{{"Cooking",75},{"Willpower",25}},"When four or more people eat your food together, each of them gets a second meal bonus.","+1% Cooking XP, +2% resistance to stuns, fear and slows",{{"XP Cooking",1},{"Resist",2}}},
	{"StillWater","Still Water","Fishing","Rare",{{"Fishing",25},{"Willpower",25}},"Creatures don't notice you while you stand still within 5 studs of water.","+2% Fishing XP, +2 health",{{"XP Fishing",2},{"Health",2}}},
	{"LineAndHook","Line and Hook","Fishing","Rare",{{"Fishing",50},{"Dexterity",25}},"Cast your line to pull an item on the ground to you from up to 50 studs away.","+2% Fishing XP, +4 stamina",{{"XP Fishing",2},{"Stamina",4}}},
	{"CastNet","Cast Net","Fishing","Rare",{{"Fishing",50},{"Strength",25}},"Throw a net that holds a creature for 3 seconds, or a player for 0.8. 30 second cooldown.","+2% Fishing XP, +2 poise",{{"XP Fishing",2},{"Poise",2}}},
	{"NightCatch","Night Catch","Fishing","Rare",{{"Fishing",75},{"Attunement",25}},"With a lamp lit at night, rare fish bite 30% more often.","+2% Fishing XP, +4 mana",{{"XP Fishing",2},{"Mana",4}}},
	{"ReadTheWater","Read the Water","Fishing","Rare",{{"Fishing",25},{"Intelligence",25}},"Ripples show you which kind of fish is there before you cast.","+2% Fishing XP, +8 mana",{{"XP Fishing",2},{"Mana",8}}},
	{"LetItTire","Let It Tire","Fishing","Rare",{{"Fishing",50},{"Endurance",25}},"Big fish on your line tire 25% faster.","+2% Fishing XP, +2 stamina",{{"XP Fishing",2},{"Stamina",2}}},
	{"LetterInABottle","Letter in a Bottle","Fishing","Rare",{{"Fishing",50},{"Willpower",10}},"About 2 in 100 catches are a bottle with a map to sunken treasure.","+2% Fishing XP, +2 health",{{"XP Fishing",2},{"Health",2}}},
	{"Harpoon","Harpoon","Fishing","Rare",{{"Fishing",75},{"Ranged",50}},"Throw a harpoon on a line for 10 damage. For 4 seconds, the target can't get more than 30 studs away from you. 30 second cooldown.","+1% Fishing XP, +1% ranged damage",{{"XP Fishing",1},{"Ranged",1}}},
	{"WeatherNose","Weather Nose","Sailing and diving","Rare",{{"Sailing",25},{"Intelligence",25}},"You see a storm on your map 10 minutes before it comes.","+3% Sailing XP, +8 mana",{{"XP Sailing",3},{"Mana",8}}},
	{"SeaLegs","Sea Legs","Sailing and diving","Rare",{{"Sailing",25},{"Dexterity",25}},"Waves and rolling decks no longer slow you or push you.","+2% Sailing XP, +4 stamina",{{"XP Sailing",2},{"Stamina",4}}},
	{"DeepLungs","Deep Lungs","Sailing and diving","Rare",{{"Sailing",50},{"Vigor",25}},"You can hold your breath 50% longer.","+2% Sailing XP, +1 health",{{"XP Sailing",2},{"Health",1}}},
	{"SwimInIron","Swim in Iron","Sailing and diving","Rare",{{"Sailing",50},{"Strength",25}},"Heavy armour no longer slows you under water.","+2% Sailing XP, +4 carry weight",{{"XP Sailing",2},{"Carry",4}}},
	{"SingThemOn","Sing Them On","Sailing and diving","Rare",{{"Sailing",50},{"Willpower",25}},"The crew's dread rises 40% slower while you are at your post.","+2% Sailing XP, +4% resistance to stuns, fear and slows",{{"XP Sailing",2},{"Resist",4}}},
	{"SafetyLine","Safety Line","Sailing and diving","Rare",{{"Sailing",50},{"Endurance",25}},"If you fall overboard within 60 studs of your ship, you can pull yourself back on deck once every 2 minutes.","+2% Sailing XP, +4 stamina",{{"XP Sailing",2},{"Stamina",4}}},
	{"FirstAboard","First Aboard","Sailing and diving","Rare",{{"Sailing",50},{"Medium",25}},"After you jump onto an enemy ship, you take 10% less damage for 6 seconds.","+2% Sailing XP, +1% medium weapon damage",{{"XP Sailing",2},{"Medium",1}}},
	{"FireOnTheWater","Fire on the Water","Sailing and diving","Rare",{{"Sailing",75},{"Attunement",50}},"You can light spilled oil with a spell from up to 120 studs away.","+1% Sailing XP, +1% spell damage",{{"XP Sailing",1},{"Spell",1}}},
	{"SwingAcross","Swing Across","Sailing and diving","Rare",{{"Sailing",50},{"Dexterity",50}},"Swing on a rope from your ship to another one up to 50 studs away.","+2% Sailing XP, +2 stamina",{{"XP Sailing",2},{"Stamina",2}}},
	{"WhereItSank","Where It Sank","Sailing and diving","Rare",{{"Sailing",75},{"Intelligence",25}},"You see wrecks on the sea floor within 300 studs of your ship.","+2% Sailing XP, +4 mana",{{"XP Sailing",2},{"Mana",4}}},
	{"UsedToTheDeep","Used to the Deep","Sailing and diving","Rare",{{"Sailing",75},{"Endurance",50}},"You can dive 30% deeper before the pressure harms you.","+1% Sailing XP, +2 stamina",{{"XP Sailing",1},{"Stamina",2}}},
	{"GunnersEye","Gunner's Eye","Sailing and diving","Rare",{{"Sailing",75},{"Ranged",25}},"When you fire a ship's weapon, you see where the shot will land.","+2% Sailing XP, +1% ranged damage",{{"XP Sailing",2},{"Ranged",1}}},
	{"Timber","Timber","Forestry","Rare",{{"Forestry",25},{"Strength",25}},"You choose which way a tree falls. It deals 25 damage to whoever it lands on.","+2% Forestry XP, +1 health",{{"XP Forestry",2},{"Health",1}}},
	{"Charcoal","Charcoal","Forestry","Rare",{{"Forestry",25},{"Attunement",10}},"Turn two logs into one coal at any campfire.","+2% Forestry XP, +8 mana",{{"XP Forestry",2},{"Mana",8}}},
	{"AskTheTree","Ask the Tree","Forestry","Rare",{{"Forestry",25},{"Intelligence",25}},"Touch a tree to see who passed within 20 studs of it in the last 10 minutes.","+2% Forestry XP, +8 mana",{{"XP Forestry",2},{"Mana",8}}},
	{"UpTheTrunk","Up the Trunk","Forestry","Rare",{{"Forestry",50},{"Dexterity",25}},"You can climb any tree thick enough to hold you.","+2% Forestry XP, +4 stamina",{{"XP Forestry",2},{"Stamina",4}}},
	{"AnyAxeWillDo","Any Axe Will Do","Forestry","Rare",{{"Forestry",50},{"Heavy",25}},"Heavy weapons fell trees as well as a good axe.","+2% Forestry XP, +2% heavy weapon damage",{{"XP Forestry",2},{"Heavy",2}}},
	{"TenLogs","Ten Logs","Forestry","Rare",{{"Forestry",50},{"Endurance",25}},"Build a raft for two people from ten logs. It takes 30 seconds.","+2% Forestry XP, +2 carry weight",{{"XP Forestry",2},{"Carry",2}}},
	{"Barricade","Barricade","Forestry","Rare",{{"Forestry",50},{"Strength",50}},"Set up a wooden wall 6 studs wide with 60 health. 60 second cooldown.","+2% Forestry XP, +2 poise",{{"XP Forestry",2},{"Poise",2}}},
	{"GoodBowWood","Good Bow Wood","Forestry","Rare",{{"Forestry",75},{"Ranged",50}},"Bows made from wood you cut shoot 10 studs further, no matter who uses them.","+1% Forestry XP, +1% ranged damage",{{"XP Forestry",1},{"Ranged",1}}},
	{"UnderTheLeaves","Under the Leaves","Forestry","Rare",{{"Forestry",75},{"Willpower",25}},"In the woods, your whole group leaves no tracks and makes half as much noise.","+2% Forestry XP, +2% resistance to stuns, fear and slows",{{"XP Forestry",2},{"Resist",2}}},
	{"GreenHand","Green Hand","Farming","Rare",{{"Farming",25},{"Attunement",10}},"Cast Mend on a crop to move it one stage closer to ripe. Once per crop.","+2% Farming XP, +8 mana",{{"XP Farming",2},{"Mana",8}}},
	{"Scarecrow","Scarecrow","Farming","Rare",{{"Farming",25},{"Willpower",10}},"Put up a scarecrow and wild animals stay 30 studs away from your camp for the night.","+2% Farming XP, +2 health",{{"XP Farming",2},{"Health",2}}},
	{"Pitchfork","Pitchfork","Farming","Rare",{{"Farming",25},{"Medium",25}},"You can fight with farm tools as medium weapons, at 80% of a sword's damage.","+2% Farming XP, +2% medium weapon damage",{{"XP Farming",2},{"Medium",2}}},
	{"StrongBeer","Strong Beer","Farming","Rare",{{"Farming",50},{"Vigor",25}},"Beer you brew protects against cold and fear for 10 minutes.","+2% Farming XP, +1 health",{{"XP Farming",2},{"Health",1}}},
	{"HandfulOfSeed","Handful of Seed","Farming","Rare",{{"Farming",50},{"Dexterity",25}},"Throw seed to grow tall grass 8 studs wide. It hides people for 60 seconds.","+2% Farming XP, +2 stamina",{{"XP Farming",2},{"Stamina",2}}},
	{"OpenGranary","Open Granary","Farming","Rare",{{"Farming",50},{"Endurance",25}},"Group members can take food from your store in any town.","+2% Farming XP, +4 stamina",{{"XP Farming",2},{"Stamina",4}}},
	{"ThornHedge","Thorn Hedge","Farming","Rare",{{"Farming",75},{"Strength",25}},"Grow a hedge 10 studs long for 15 seconds. Pushing through it deals 10 damage and slows by 30%. 60 second cooldown.","+2% Farming XP, +2 poise",{{"XP Farming",2},{"Poise",2}}},
	{"TwoInOne","Two in One","Farming","Rare",{{"Farming",75},{"Intelligence",50}},"Cross two crops to grow one that has both their effects.","+1% Farming XP, +4 mana",{{"XP Farming",1},{"Mana",4}}},
	{"Packhorse","Packhorse","Taming","Rare",{{"Taming",50},{"Endurance",25}},"You can lead a second horse that carries goods.","+2% Taming XP, +2 carry weight",{{"XP Taming",2},{"Carry",2}}},
	{"SecondSaddle","Second Saddle","Taming","Rare",{{"Taming",25},{"Strength",10}},"A friend can ride behind you without slowing your horse.","+2% Taming XP, +4 carry weight",{{"XP Taming",2},{"Carry",4}}},
	{"GoodDog","Good Dog","Taming","Rare",{{"Taming",25},{"Willpower",25}},"Raise a dog that follows you and barks at hidden enemies within 30 studs.","+2% Taming XP, +1 health",{{"XP Taming",2},{"Health",1}}},
	{"CarrierBird","Carrier Bird","Taming","Rare",{{"Taming",50},{"Intelligence",25}},"Send an item that weighs up to 2 to any friend by bird. 10 minute cooldown.","+2% Taming XP, +8 mana",{{"XP Taming",2},{"Mana",8}}},
	{"HushNow","Hush Now","Taming","Rare",{{"Taming",50},{"Attunement",25}},"Touch an angry animal and it stops fighting for 20 seconds. It doesn't work on bosses.","+2% Taming XP, +4 mana",{{"XP Taming",2},{"Mana",4}}},
	{"StrongSwimmer","Strong Swimmer","Taming","Rare",{{"Taming",50},{"Endurance",25}},"Your horse can swim, and it jumps 30% further.","+2% Taming XP, +4 stamina",{{"XP Taming",2},{"Stamina",4}}},
	{"Kick","Kick","Taming","Rare",{{"Taming",50},{"Strength",25}},"Your horse kicks when you tell it to, for 12 damage, and pushes the target back 8 studs. 20 second cooldown.","+2% Taming XP, +2 poise",{{"XP Taming",2},{"Poise",2}}},
	{"BirdsEye","Bird's Eye","Taming","Rare",{{"Taming",75},{"Ranged",25}},"Send up a hawk that shows you everyone within 150 studs for 10 seconds. 2 minute cooldown.","+1% Taming XP, +1% ranged damage",{{"XP Taming",1},{"Ranged",1}}},
	{"WarHorse","War Horse","Taming","Rare",{{"Taming",75},{"Endurance",50}},"Your horse takes 40% less damage and never runs from a fight.","+1% Taming XP, +2 stamina",{{"XP Taming",1},{"Stamina",2}}},
	{"RideThemDown","Ride Them Down","Taming","Rare",{{"Taming",75},{"Heavy",50}},"Your horse knocks down anyone it hits at full gallop. 30 second cooldown.","+1% Taming XP, +1% heavy weapon damage",{{"XP Taming",1},{"Heavy",1}}},
	{"LockHand","Lock Hand","Delving","Rare",{{"Delving",25},{"Dexterity",25}},"You can open simple locks without tools.","+2% Delving XP, +4 stamina",{{"XP Delving",2},{"Stamina",4}}},
	{"LooseTile","Loose Tile","Delving","Rare",{{"Delving",25},{"Intelligence",10}},"You see traps within 15 studs, including the snares of other players.","+2% Delving XP, +8 mana",{{"XP Delving",2},{"Mana",8}}},
	{"WayBack","Way Back","Delving","Rare",{{"Delving",50},{"Endurance",25}},"In ruins and caves, a faint thread shows you the way to the exit.","+2% Delving XP, +4 stamina",{{"XP Delving",2},{"Stamina",4}}},
	{"DustOnTheBlade","Dust on the Blade","Delving","Rare",{{"Delving",50},{"Medium",25}},"You deal 10% more damage to the guardians of tombs and ruins.","+2% Delving XP, +1% medium weapon damage",{{"XP Delving",2},{"Medium",1}}},
	{"DigHere","Dig Here","Delving","Rare",{{"Delving",50},{"Strength",25}},"Once every 30 minutes, you see buried treasure within 200 studs.","+2% Delving XP, +2 carry weight",{{"XP Delving",2},{"Carry",2}}},
	{"GoodCopy","Good Copy","Delving","Rare",{{"Delving",50},{"Crafting",25}},"Make a copy of one item you carry. If you die, the copy drops instead of the real one. A copy works once.","+1% Delving XP, +1 health",{{"XP Delving",1},{"Health",1}}},
	{"LongerRope","Longer Rope","Delving","Rare",{{"Delving",75},{"Dexterity",50}},"Your grappling hook reaches 40% further.","+2% Delving XP, +2 stamina",{{"XP Delving",2},{"Stamina",2}}},
	{"OneMoreRelic","One More Relic","Delving","Rare",{{"Delving",75},{"Willpower",50}},"You can wear one more accessory.","+1% Delving XP",{{"XP Delving",1}}},
	{"HammerAndAnvil","Hammer and Anvil","Legendary","Legendary",{{"Heavy",100},{"Strength",75},{"Smithing",93}},"When you break an enemy's guard, their armour counts for 30% less for 8 seconds.","+2% heavy weapon damage",{{"Heavy",2}}},
	{"WhatTheTideOwes","What the Tide Owes","Legendary","Legendary",{{"Attunement",75},{"Willpower",50},{"Fishing",93}},"A blow that would kill you leaves you at 1 health and throws every enemy within 15 studs back. Once per fight.","+2 health",{{"Health",2}}},
	{"TheLongHunt","The Long Hunt","Legendary","Legendary",{{"Light",100},{"Dexterity",75},{"Hunting",95}},"Mark one enemy for 30 seconds. They can't hear you, and your first hit from behind deals 40% more damage. 3 minute cooldown.","+2% light weapon damage",{{"Light",2}}},
	{"HeartOfTheMountain","Heart of the Mountain","Legendary","Legendary",{{"Vigor",100},{"Endurance",75},{"Mining",95}},"Stand still for 1 second and you can't be pushed, staggered or knocked down until you move or attack.","+3 health",{{"Health",3}}},
	{"ItSaidNo","It Said No","Legendary","Legendary",{{"Willpower",100},{"any two jobs",93}},"The first stun, knockdown, fear or grab in each fight has no effect on you.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"TheUnfinishedBlade","The Unfinished Blade","Legendary","Legendary",{{"Medium",100},{"Intelligence",50},{"Smithing",95}},"Forge one sword that is yours alone. Once a week, choose a new trait for it: lighter, heavier, longer, or stronger with magic.","+3% medium weapon damage",{{"Medium",3}}},
	{"TheTableIsSet","The Table Is Set","Legendary","Legendary",{{"Vigor",75},{"Willpower",50},{"Cooking",95}},"Light a fire of truce. For 3 minutes, nobody within 15 studs of it can deal or take damage. Can't be used in a fight. Once a day.","+4 health",{{"Health",4}}},
	{"AQuietPoison","A Quiet Poison","Legendary","Legendary",{{"Light",75},{"Intelligence",75},{"Alchemy",95}},"Your poison does nothing until you press the skill key. Then all of its damage lands within 2 seconds, at 80%.","+2% light weapon damage",{{"Light",2}}},
	{"TheCloakStays","The Cloak Stays","Legendary","Legendary",{{"Dexterity",100},{"Light",75},{"Crafting",95}},"Leave a copy of yourself standing where you were and turn invisible for 2 seconds. 45 second cooldown.","+6 stamina",{{"Stamina",6}}},
	{"Keelbreaker","Keelbreaker","Legendary","Legendary",{{"Heavy",100},{"Strength",100},{"Sailing",95}},"Your charged attacks deal triple damage to ships, gates and walls.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"TheCalm","The Calm","Legendary","Legendary",{{"Attunement",100},{"Willpower",50},{"Sailing",93}},"Create a circle 20 studs wide for 6 seconds in which nobody can cast, you included. 90 second cooldown.","+8 mana",{{"Mana",8}}},
	{"OneWhiteArrow","One White Arrow","Legendary","Legendary",{{"Ranged",100},{"Dexterity",50},{"Hunting",95}},"A shot that takes 3 seconds to draw, flies straight at any distance and can't be blocked, only dodged. 2 minute cooldown.","+2% ranged damage",{{"Ranged",2}}},
	{"SomeoneElsesFace","Someone Else's Face","Legendary","Legendary",{{"Willpower",75},{"Intelligence",75},{"Crafting",93}},"Wear the look and name of a player you have met, for 10 minutes or until you attack. Once an hour.","+12 mana",{{"Mana",12}}},
	{"CalledHome","Called Home","Legendary","Legendary",{{"Strength",75},{"Willpower",75},{"Smithing",93}},"If your weapon breaks or leaves your hand, call any weapon you forged and still own to your hand. 2 minute cooldown.","+3 health",{{"Health",3}}},
	{"MoonOnAHook","Moon on a Hook","Legendary","Legendary",{{"Attunement",75},{"Dexterity",50},{"Fishing",95}},"Tie yourself to one enemy with a line of light. For 8 seconds, neither of you can get more than 20 studs away. 60 second cooldown.","+8 mana",{{"Mana",8}}},
	{"WhereTheyFell","Where They Fell","Legendary","Legendary",{{"Attunement",75},{"Vigor",50},{"Alchemy",93}},"When a group member falls, flowers cover 12 studs around them for 10 seconds. Friends inside can't be staggered and revive others twice as fast.","+4% healing received",{{"Healing",4}}},
	{"YouAreWhatYouAte","You Are What You Ate","Legendary","Legendary",{{"Heavy",75},{"Vigor",100},{"Cooking",93}},"Eat a creature you killed and cooked to gain its gift for a day. Wolf: hear enemies further away. Bear: 10 poise. Hare: jump higher.","+3 health",{{"Health",3}}},
	{"TwoHandsOneSeal","Two Hands, One Seal","Legendary","Legendary",{{"Medium",75},{"Attunement",75},{"Smithing",95}},"A friend can store one of their spells in your weapon. You release it once, at full power, without spending mana.","+12 mana",{{"Mana",12}}},
	{"TheKindestTheft","The Kindest Theft","Legendary","Legendary",{{"Attunement",75},{"Willpower",75},{"Crafting",95}},"Take one ring crack from another player onto your own ring. Once per character.","+1 health",{{"Health",1}}},
	{"FractureLine","Fracture Line","Legendary","Legendary",{{"Intelligence",100},{"Medium",50},{"Mining",95}},"After 10 seconds of fighting an enemy, a weak point shows on them. Your next heavy hit on it deals 40 extra poise damage. Once per enemy.","+8 mana",{{"Mana",8}}},
	{"HarbourInTheDark","Harbour in the Dark","Legendary","Legendary",{{"Willpower",75},{"Vigor",50},{"Sailing",100}},"While your ship's lantern is lit, your crew gains no dread, and your group sees the ship on the map from anywhere.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"TheBeastKnowsYou","The Beast Knows You","Legendary","Legendary",{{"Willpower",75},{"Strength",50},{"Taming",95}},"Tame one wild animal. It follows you, fights for you, and comes back a day after it falls.","+2 health",{{"Health",2}}},
	{"TheRoadRemembers","The Road Remembers","Legendary","Legendary",{{"Endurance",100},{"Willpower",25},{"any job",93}},"Outside a fight, you and everyone within 20 studs of you sprint without using stamina.","+6 stamina",{{"Stamina",6}}},
	{"EightTrades","Eight Trades","Legendary","Legendary",{{"Intelligence",50},{"any eight jobs",93}},"Once a day, craft any item in the game without knowing its recipe. You still need the materials.","+8 mana, +1 health",{{"Mana",8},{"Health",1}}},
	{"RingOfRoots","Ring of Roots","Legendary","Legendary",{{"Attunement",100},{"Willpower",50},{"Forestry",95}},"Raise roots in a circle 12 studs wide for 5 seconds. They slow enemies inside by 40%. 60 second cooldown.","+8 mana",{{"Mana",8}}},
	{"TheOldestTree","The Oldest Tree","Legendary","Legendary",{{"Vigor",75},{"Endurance",75},{"Forestry",95}},"Plant one great tree. Your group can return to life beside it instead of in a town. You can move it once a week.","+3 health",{{"Health",3}}},
	{"HarvestHome","Harvest Home","Legendary","Legendary",{{"Attunement",75},{"Vigor",75},{"Farming",95}},"Create a field of wheat 20 studs wide for 10 seconds. Friends in it regain 3 health each second. 3 minute cooldown.","+4% healing received",{{"Healing",4}}},
	{"TheLastSeed","The Last Seed","Legendary","Legendary",{{"Willpower",75},{"Intelligence",50},{"Farming",93}},"You can grow every flower in the game on your farm, even the rarest blooms.","+12 mana",{{"Mana",12}}},
	{"AtAFullGallop","At a Full Gallop","Legendary","Legendary",{{"Dexterity",75},{"Endurance",75},{"Taming",93}},"Call your horse in the middle of a fight. It arrives within 2 seconds, and you mount without stopping. 60 second cooldown.","+4 stamina",{{"Stamina",4}}},
	{"AnyDoor","Any Door","Legendary","Legendary",{{"Dexterity",75},{"Willpower",50},{"Delving",95}},"Once a day, open any lock or sealed door in the world.","+6 stamina",{{"Stamina",6}}},
	{"TheStatueWakes","The Statue Wakes","Legendary","Legendary",{{"Intelligence",75},{"Attunement",50},{"Delving",93}},"In a ruin, wake a stone guardian. It fights for you for 60 seconds. 30 minute cooldown.","+8 mana",{{"Mana",8}}},
	{"KingOfEveryRiver","King of Every River","Legendary","Legendary",{{"Endurance",75},{"Strength",50},{"Fishing",95}},"Each region has one named fish. The first time you catch it, you gain 1 health for good, up to 8.","+3 health",{{"Health",3}}},
	{"Counterweight","Counterweight","Legendary","Legendary",{{"Heavy",75},{"Dexterity",100},{"Delving",93}},"Hook a heavy weapon to your grappling rope and swing it in a full circle, 18 studs wide, for one heavy hit on everyone. 45 second cooldown.","+2% heavy weapon damage",{{"Heavy",2}}},
}
local Deck = { List = {}, ById = {} }
for i, r in ipairs(ROWS) do
	local c = { id = r[1], name = r[2], group = r[3], rarity = r[4], asks = r[5], effect = r[6], bonusText = r[7], bonus = r[8], order = i }
	Deck.List[i] = c
	Deck.ById[c.id] = c
end
return Deck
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
	Tile = 52, TouchTile = 60, Gap = 6, Bottom = 118, TouchBottom = 124, -- pixels at 1080p; the hotbar lies below
	Order = 6, -- above the other bars of the HUD
	Priority = Enum.ContextActionPriority.High.Value - 50, -- the wheel of a ship and open windows come first
	GlideFall = 9, -- studs a second
	WatchRange = 60, WatchEvery = 0.25, -- hiding, and marks over heads
	ForesightRange = 22, ForesightReach = 7,
	WallGap = 1.5,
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
local function paint()
	local char = player.Character :: any
	for slot, t in pairs(tiles) do
		local def = Deck.ById[t.id]
		local wait = left(t.id)
		t.shade.Size = UDim2.fromScale(1, wait > 0 and math.clamp(wait / t.total, 0, 1) or 0)
		local words = wait > 0 and (wait >= 1 and tostring(math.ceil(wait)) or ("%.1f"):format(wait)) or ""
		if t.count.Text ~= words then t.count.Text = words end
		local have = char and char:GetAttribute(def.magic and "Mana" or "Resolve")
		local poor = type(have) == "number" and have < price(def)
		local dim = (poor or not C.Abilities.Castable[t.id]) and 0.6 or 0
		if t.picture:IsA("ImageLabel") and t.picture.ImageTransparency ~= dim then t.picture.ImageTransparency = dim end
		local h = held
		local mine = h ~= nil and h.slot == slot and def.magic
		local u = mine and math.clamp((os.clock() - (h :: Held).at) / CAST.Full, 0, 1) or 0
		t.charge.Size = UDim2.fromScale(u, 0.09)
		t.stroke.Color = u >= 1 and Col.Ink or mine and Col.InkSoft or Col.Rule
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
	Charge = FX.charge, Sign = FX.sign, Land = FX.land, Zone = FX.zone, Quake = FX.quake, Crawl = FX.crawl, Spark = FX.spark, Blink = FX.blink, Parried = FX.parried,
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
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.SkillsClient', class = 'LocalScript', source = [=[
-- Elysium: Ringbearers — mana, spells, skinning and creature animation (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "SkillsClient".
--
--   The window (key J) is ProgressionClient's since [ElysiumProgression].
--   Abilities, their keys and slots are AbilityClient's; Mend without a slot is MagicClient's.
--   XP popups, the mana bar, the skinning progress bar and the shield around a body.
--   Creature legs, necks and tails swing from their speed (CreatureModels.animate).
-- The server decides everything; this script draws it and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local Skills = ReplicatedStorage:WaitForChild("Skills")
local D = require(Skills:WaitForChild("SkillData"))
local MODELS = require(Skills:WaitForChild("CreatureModels"))
local K = D.K
local skillEvent = ReplicatedStorage:WaitForChild("SkillEvent", 60)
local Col = UI.Color

local CFG = {
	ManaColor = Col.Mana,
	AnimRadius = 260,
}

-- the character menu's "Skills" button fires this; ProgressionClient opens the window
local toggleHook = Instance.new("BindableEvent")
toggleHook.Name = "ToggleSkills"
toggleHook.Parent = script

local function playing() return player:GetAttribute("CharacterName") ~= nil end

---------------------------------------------------------------------------
-- HUD: mana, shield, XP popups, skinning bar
---------------------------------------------------------------------------
local hudRoot = UI.screen("SkillsHUD", 5)
local hud = UI.new("Frame", {
	Name = "Magic", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -178), -- the slots of AbilityClient stand below it
	Size = UDim2.fromOffset(300, 6), BackgroundTransparency = 1, Visible = false, Parent = hudRoot,
})
local manaBar = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = hud })
UI.stroke(manaBar, Col.Line)
local manaFill = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = CFG.ManaColor, BorderSizePixel = 0, Parent = manaBar })
local shieldLabel = UI.text("Caption", "", { Position = UDim2.fromOffset(0, -18), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Col.Tide, Parent = hud })
local skinBack = UI.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.62, 0), Size = UDim2.fromOffset(260, 34),
	BackgroundColor3 = Col.Panel, BackgroundTransparency = 0.15, BorderSizePixel = 0, Visible = false, Parent = hudRoot,
})
UI.stroke(skinBack, Col.Line)
local skinText = UI.text("Caption", "Skinning", { Position = UDim2.fromOffset(10, 2), Size = UDim2.new(1, -20, 0, 16), Parent = skinBack })
local skinTrack = UI.new("Frame", { Position = UDim2.fromOffset(10, 21), Size = UDim2.new(1, -20, 0, 5), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = skinBack })
local skinFill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.InkSoft, BorderSizePixel = 0, Parent = skinTrack })
local skinning = nil -- { t0, dur }

local popY = 0
local function popup(text, color)
	popY = (popY + 1) % 4
	local t = UI.text("Number", text, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 500 + popY * 20), Size = UDim2.fromOffset(300, 20),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color or Col.Ink, Parent = hudRoot,
	})
	UI.halo(t)
	UI.tween(t, 1.8, { TextTransparency = 1 })
	Debris:AddItem(t, 1.9)
end

local function refreshHUD()
	local char = player.Character
	local mx = char and char:GetAttribute("MaxMana")
	hud.Visible = playing() and mx ~= nil and not UI.anyOverlay("SkillsHUD")
	if mx then
		manaFill.Size = UDim2.fromScale(math.clamp((char:GetAttribute("Mana") or 0) / mx, 0, 1), 1)
		local sh = char:GetAttribute("Shield")
		shieldLabel.Text = sh and ("Aegis  %d"):format(sh) or ""
	end
end

player:GetAttributeChangedSignal("CharacterName"):Connect(function()
	refreshHUD()
end)
UI.OverlayChanged:Connect(refreshHUD)

---------------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------------
local fxFolder = Instance.new("Folder")
fxFolder.Name = "SkillFX"
fxFolder.Parent = workspace

skillEvent.OnClientEvent:Connect(function(kind, a, b, c, d, e)
	if kind == "XP" then
		-- a = skill, b = amount (SkillService batches them)
		local n = tonumber(b) or 0
		popup(("+%s %s"):format(n >= 10 and tostring(math.floor(n)) or ("%.1f"):format(n), K.Skills.Names[a] or tostring(a)), Col.InkSoft)
	elseif kind == "LevelUp" then
		-- a level gained is announced, not cheered: the one gold thing on the HUD
		UI.toast("Level gained", ("%s %d"):format(K.Skills.Names[a] or a, b), nil, "hope")
	elseif kind == "Kill" then
		popup(("%s hunted"):format(a), Col.Ink)
	elseif kind == "SkinStart" then
		skinning = { t0 = os.clock(), dur = a }
		skinText.Text = "Skinning " .. tostring(b or "")
		skinBack.Visible = true
	elseif kind == "SkinEnd" then
		skinning = nil
		skinBack.Visible = false
		local why = ({ moved = "You moved: skinning stopped.", hit = "You were struck: skinning stopped.", taken = "Someone else took it first." })[a]
		if why then UI.toast("Skinning", why, nil, "warn") end
	elseif kind == "SkinDone" then
		skinning = nil
		skinBack.Visible = false
		for _, g in ipairs(a or {}) do
			local def = require(ReplicatedStorage:WaitForChild("ItemData")).Items[g.id]
			popup(("%d x %s"):format(g.n, def and def.name or g.id), Col.Ink)
		end
	end
end)

---------------------------------------------------------------------------
-- Per frame: HUD bars, shields, creatures
---------------------------------------------------------------------------
local animState = setmetatable({}, { __mode = "k" })
local bubbles = {} -- [char] = sphere
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	if skinning then
		skinFill.Size = UDim2.fromScale(math.clamp((t - skinning.t0) / skinning.dur, 0, 1), 1)
	end
	local char = player.Character
	if char and char:GetAttribute("MaxMana") then
		manaFill.Size = UDim2.fromScale(math.clamp((char:GetAttribute("Mana") or 0) / char:GetAttribute("MaxMana"), 0, 1), 1)
	end
	-- Aegis bubbles on every shielded character in view
	for _, p in ipairs(Players:GetPlayers()) do
		local ch = p.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		local sh = ch and ch:GetAttribute("Shield")
		local b = ch and bubbles[ch]
		if sh and r then
			if not b then
				b = Instance.new("Part")
				b.Shape = Enum.PartType.Ball
				b.Size = Vector3.new(7, 7, 7)
				b.Material = Enum.Material.ForceField
				b.Color = Color3.fromHex("#9fb4ff")
				b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.CastShadow = true, false, false, false, false
				b.Parent = fxFolder
				bubbles[ch] = b
			end
			b.CFrame = r.CFrame
		elseif b then
			b:Destroy()
			bubbles[ch] = nil
		end
	end
	for ch, b in pairs(bubbles) do
		if not ch.Parent then b:Destroy() bubbles[ch] = nil end
	end
	-- creatures
	local cf = workspace:FindFirstChild("Creatures")
	local cam = workspace.CurrentCamera
	if cf and cam then
		local cp = cam.CFrame.Position
		for _, m in ipairs(cf:GetChildren()) do
			local r = m.PrimaryPart
			if r and (r.Position - cp).Magnitude < CFG.AnimRadius then
				local st = animState[m]
				if not st then st = {} animState[m] = st end
				MODELS.animate(m, st, dt)
			end
		end
	end
end)

local function watchChar(char)
	char:GetAttributeChangedSignal("Mana"):Connect(refreshHUD)
	char:GetAttributeChangedSignal("Shield"):Connect(refreshHUD)
	char:GetAttributeChangedSignal("MaxMana"):Connect(refreshHUD)
	refreshHUD()
end
player.CharacterAdded:Connect(watchChar)
if player.Character then watchChar(player.Character) end
refreshHUD()
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.CombatServer', hunks = { { [=[
local function skillsCall(fn, fallback, ...)
	local ok, res = pcall(fn, ...)
	if not ok then warn("[ElysiumSkills] " .. tostring(res)) return fallback end
	return res
end
]=], [=[
local function skillsCall(fn, fallback, ...)
	local ok, res = pcall(fn, ...)
	if not ok then warn("[ElysiumSkills] " .. tostring(res)) return fallback end
	return res
end
-- [ElysiumCards] what perk cards do (CardEffects). card(name, fallback, ...) asks it; without the module every answer is the fallback
local CARDS
do
	local mod = ServerScriptService:FindFirstChild("CardEffects")
	local ok, res = pcall(function() return mod and require(mod) end)
	if ok and res then CARDS = res elseif not ok then warn("[ElysiumCards] " .. tostring(res)) end
end
local function card(name, fallback, ...)
	if not CARDS then return fallback end
	return skillsCall(CARDS[name], fallback, ...)
end
]=] }, { [=[
			setState(f, "dead")
			crackRing(f)
		end
	end)
]=], [=[
			setState(f, "dead")
			crackRing(f)
			card("died", nil, f) -- [ElysiumCards]
		end
	end)
]=] }, { [=[
	giveWeapon(char, f.weapon)
	publishBuild(f)
	publishWeaponLevel(f)
	local onPlayer]=], [=[
	giveWeapon(char, f.weapon)
	publishBuild(f)
	publishWeaponLevel(f)
	card("spawned", nil, f) -- [ElysiumCards]
	local onPlayer]=] }, { [=[
		f.hum.WalkSpeed = ACFG.Block.WalkSpeed
]=], [=[
		f.hum.WalkSpeed = card("speed", ACFG.Block.WalkSpeed, f, card("blockSpeed", ACFG.Block.WalkSpeed, f, ACFG.Block.WalkSpeed, CFG.WalkSpeed)) -- [ElysiumCards]
]=] }, { [=[
set by MagicService while a spell is being cast
		f.hum.WalkSpeed = speed
]=], [=[
set by MagicService while a spell is being cast
		f.hum.WalkSpeed = card("speed", speed, f, speed) -- [ElysiumCards]
]=] }, { [=[
	cancelSwing(f, "hit")
	f.chain = 0
	f.buffered = nil
	f.blocking = false
]=], [=[
	duration = card("stunFor", duration, f, duration, reaction) -- [ElysiumCards] 0: the card keeps them on their feet
	if duration <= 0 then return end
	cancelSwing(f, "hit")
	f.chain = 0
	f.buffered = nil
	f.blocking = false
]=] }, { [=[
local function applyDamage(target, amount, attacker, atk)
	amount = skillsCall(SKILLS.outgoing, amount, attacker, target, amount, atk)
]=], [=[
local function applyDamage(target, amount, attacker, atk, swing, guarded) -- [ElysiumCards] swing: the running attack; guarded: it met a guard
	amount = skillsCall(SKILLS.outgoing, amount, attacker, target, amount, atk)
	if not (atk and atk.Ill) then amount = card("damage", amount, target, amount, attacker, atk, swing, guarded) end -- [ElysiumCards]
]=] }, { [=[
		if before - amount <= 0 then
			if target.creature then
				target.hum.Health = 0
]=], [=[
		if before - amount <= 0 and card("deadly", false, target, attacker) then -- [ElysiumCards]
			-- the card keeps them up for a moment: CardEffects ends it
		elseif before - amount <= 0 then
			if target.creature then
				target.hum.Health = 0
				if before > 0 then card("beaten", nil, target, attacker, swing) end -- [ElysiumCards]
]=] }, { [=[
				if target.yields then yield(target) else down(target) end
]=], [=[
				if target.yields then yield(target) else down(target) end
				card("beaten", nil, target, attacker, swing) -- [ElysiumCards]
]=] }, { [=[
	skillsCall(SKILLS.damaged, nil, target, attacker, before, target.hum.Health, amount, atk)
]=], [=[
	skillsCall(SKILLS.damaged, nil, target, attacker, before, target.hum.Health, amount, atk)
	card("damaged", nil, target, attacker, before, target.hum.Health) -- [ElysiumCards]
]=] }, { [=[
		if lk == "Heavy" then execute(target) end
]=], [=[
		if lk == "Heavy" then
			execute(target)
			card("died", nil, target, attacker) -- [ElysiumCards]
		end
]=] }, { [=[
		send("Dodged", target.char, attacker.char)
]=], [=[
		send("Dodged", target.char, attacker.char)
		card("dodged", nil, target, attacker, th - target.iStart) -- [ElysiumCards]
]=] }, { [=[
			flash(target, "Parry")
]=], [=[
			flash(target, "Parry")
			card("parried", nil, target, attacker, a) -- [ElysiumCards]
]=] }, { [=[
		applyDamage(target, atk.Damage * a.dmgMul * B.Chip, attacker, atk)
]=], [=[
		applyDamage(target, atk.Damage * a.dmgMul * B.Chip, attacker, atk, a, true) -- [ElysiumCards]
		card("blocked", nil, target, attacker)
]=] }, { [=[
			send("GuardBreak", target.char)
			if SKILLS.use]=], [=[
			send("GuardBreak", target.char)
			card("guardBroken", nil, target, attacker) -- [ElysiumCards]
			if SKILLS.use]=] }, { [=[
	applyDamage(target, dmg, attacker, atk)
	local region = target.unhurt]=], [=[
	applyDamage(target, dmg, attacker, atk, a) -- [ElysiumCards]
	local region, broke = target.unhurt]=] }, { [=[
	local reaction = "flinch"
	if target.state ~= "downed"]=], [=[
	card("hit", nil, target, attacker, a, broke) -- [ElysiumCards]
	local reaction = "flinch"
	if target.state ~= "downed"]=] }, { [=[
			or t < target.immuneUntil
]=], [=[
			or t < target.immuneUntil
		local bound = not atk.Finisher and card("armored", false, target, attacker, a) -- [ElysiumCards] a blow the card shrugs off
]=] }, { [=[
			reaction = "grounded"
		elseif armored then
]=], [=[
			reaction = "grounded"
		elseif armored or bound then -- [ElysiumCards]
]=] }, { [=[
		elseif move and move.knockdown and not target.noKnockdown then
]=], [=[
		elseif move and move.knockdown and not target.noKnockdown and card("onlyPushed", false, target, dir) then -- [ElysiumCards]
			reaction = "armor"
		elseif move and move.knockdown and not target.noKnockdown then
]=] }, { [=[
			push(target, dir, B.PushHeavy.dist, B.PushHeavy.frames)
]=], [=[
			push(target, dir, B.PushHeavy.dist * card("pushMul", 1, target), B.PushHeavy.frames) -- [ElysiumCards]
]=] }, { [=[
			push(target, dir, p.dist, p.frames)
]=], [=[
			push(target, dir, p.dist * card("pushMul", 1, target), p.frames) -- [ElysiumCards]
]=] }, { [=[
	send("Swing", f.char, f.weapon, legacyKind(move.kind), index,]=], [=[
	card("swing", nil, f, a) -- [ElysiumCards]
	send("Swing", f.char, f.weapon, legacyKind(move.kind), index,]=] }, { [=[
	a.dmgMul = 1 + a.charge * (a.move.charge.bonus or 0)
]=], [=[
	a.dmgMul = 1 + a.charge * (a.move.charge.bonus or 0)
	card("charged", nil, f, a) -- [ElysiumCards]
]=] }, { [=[
	if f.resolve < ACFG.Input.FeintCost then return end
	f.resolve -= ACFG.Input.FeintCost
]=], [=[
	local price = card("feintCost", ACFG.Input.FeintCost, f, ACFG.Input.FeintCost) -- [ElysiumCards]
	if f.resolve < price then return end
	f.resolve -= price
	card("feinted", nil, f)
]=] }, { [=[
	if f.state ~= "idle" or f.blocking then
		-- an input made]=], [=[
	if kind == "Heavy" and f.blocking and f.state == "idle" and card("stance", false, f) then return false end -- [ElysiumCards]
	if f.state ~= "idle" or f.blocking then
		-- an input made]=] }, { [=[
	local a = f.atk
	local clip = a.clip
	if a.charging then
]=], [=[
	local a = f.atk
	local clip = a.clip
	if a.heldAt then -- [ElysiumCards] a blow held back
		if t - a.heldAt < ((a.slot == "Heavy" and f.heavyHeld or a.slot == "Light" and f.lightHeld) and a.holdFor or a.holdLeast or 0) then return end
		a.t0 = t - a.heldFrame / FPS / a.rate
		a.heldAt = nil
		send("Charge", f.char, false, 0)
	end
	if a.charging then
]=] }, { [=[
	if a.charging then return a.clip.marks.ChargeAt end
]=], [=[
	if a.charging then return a.clip.marks.ChargeAt end
	if a.heldAt then return a.heldFrame end -- [ElysiumCards]
]=] }, { [=[
	if action == "Light" or action == "Heavy" or action == "Skill" then
		if action == "Heavy" then f.heavyHeld = arg == true end
]=], [=[
	if f.state == "knockdown" and (action == "Light" or action == "Heavy" or action == "Dodge") and card("rise", false, f, action) then return end -- [ElysiumCards]
	if action == "LightRelease" then f.lightHeld = false return end
	if action == "Light" or action == "Heavy" or action == "Skill" then
		if action == "Heavy" then f.heavyHeld = arg == true end
		if action == "Light" then f.lightHeld = arg == true end
]=] }, { [=[
	setTell(f, "Block")
	updateSpeed(f)
end
]=], [=[
	if card("noGuard", false, f) then f.blockFrom = math.huge end -- [ElysiumCards] a parry still counts, the guard behind it holds nothing
	card("guardUp", nil, f)
	setTell(f, "Block")
	updateSpeed(f)
end
]=] }, { [=[
	if t < f.dodgeReadyAt then return false end
]=], [=[
	if t < f.dodgeReadyAt or not card("canDodge", true, f) then return false end -- [ElysiumCards]
]=] }, { [=[
	if f.resolve < def.cost + (cancelling]=], [=[
	local price = card("dodgeCost", def.cost, f, def.cost) -- [ElysiumCards]
	if f.resolve < price + (cancelling]=] }, { [=[
	f.resolve -= def.cost
]=], [=[
	f.resolve -= card("dodgeCost", price, f, def.cost, true) -- [ElysiumCards]
]=] }, { [=[
		local on = arg == true and f.state == "idle" and not f.blocking
]=], [=[
		local on = arg == true and f.state == "idle" and not f.blocking and card("canSprint", true, f) -- [ElysiumCards]
]=] }, { [=[
	send("Equip", f.char, name)
]=], [=[
	card("drew", nil, f) -- [ElysiumCards]
	send("Equip", f.char, name)
]=] }, { [=[
			if f.dash then stepDash(f, t, dt) end
]=], [=[
			if f.dash then stepDash(f, t, dt) end
			card("tick", nil, f) -- [ElysiumCards]
]=] }, { [=[
(char:GetAttribute("SkillResolveMul") or 1) * dt)]=], [=[
(char:GetAttribute("SkillResolveMul") or 1) * card("regen", 1, f) * dt)]=] }, { [=[
				queueHit(f, target, a, fr)
]=], [=[
				card("touched", nil, f, target, a, pos, wb, wt) -- [ElysiumCards]
				queueHit(f, target, a, fr)
]=] }, { [=[
	f.weapon = name
	f.chain = 0
]=], [=[
	local before = f.weapon -- [ElysiumCards]
	f.weapon = name
	f.chain = card("swapped", 0, f, before, f.chain)
]=] }, { [=[
---------------------------------------------------------------------------
-- The frame loop
]=], [=[
-- [ElysiumCards] what CardEffects may do here
if CARDS then
	CARDS.bind({
		now = now, stun = function(f, seconds, reaction, dir) stun(f, seconds, "Stunned", reaction, dir.Magnitude > 0.1 and dir.Unit or nil) end,
		knockdown = knockdown, push = push, damagePoise = damagePoise, speed = updateSpeed, maxPoise = CFG.MaxPoise,
		each = function(fn) for _, f in pairs(fighters) do if f.char.Parent and f.state ~= "dead" then fn(f) end end end,
		-- up from the ground at once; the fall itself is never cut short
		rise = function(f)
			if f.state ~= "knockdown" or not f.stateUntil or f.stateUntil - now() > ACFG.React.Knockdown.lie then return false end
			f.stateUntil, f.stateNext = nil, nil
			getUp(f)
			return true
		end,
		airborne = airborne, hit = function(f, g, a) queueHit(f, g, a, 0) end,
		-- a fire to hold a blade in: a furnace or forge, or a part that burns
		fire = function(at, reach)
			for _, part in ipairs(workspace:GetPartBoundsInRadius(at, reach)) do
				local prompt = part:FindFirstChildWhichIsA("ProximityPrompt", true)
				local station = prompt and prompt:GetAttribute("Station")
				if station == "Furnace" or station == "GreatFurnace" or station == "CrimsonForge" or part:FindFirstChildWhichIsA("Fire") then return true end
				local p = part:FindFirstChildWhichIsA("ParticleEmitter", true)
				if p and (p.Name:find("Fire") or p.Name:find("Flame")) then return true end
			end
			return false
		end,
		night = function() local hour = game:GetService("Lighting").ClockTime return hour < 6 or hour > 18.5 end,
		foe = function(f, g) return canHit(f, g) and (g.player ~= nil or not SKILLS.classify or SKILLS.classify(g) ~= "neutral") end,
		hurt = function(f, amount, by, atk) if f.char.Parent and f.state ~= "dead" and f.state ~= "downed" then applyDamage(f, amount, by, atk) end end,
		finish = function(f, by)
			if f.creature then f.hum.Health = 0 else down(f) end
			card("beaten", nil, f, by)
		end,
		say = function(f, words) if f.player and SKILLS.notify then SKILLS.notify(f.player, words) end end,
	})
end

---------------------------------------------------------------------------
-- The frame loop
]=] }, { [=[
	if ok and res then CARDS = res elseif not ok then warn("[ElysiumCards] " .. tostring(res)) end
end
local function card(name, fallback, ...)
	if not CARDS then return fallback end
	return skillsCall(CARDS[name], fallback, ...)
end
]=], [=[
	if ok and res then CARDS = res elseif not ok then warn("[ElysiumCards] " .. tostring(res)) end
end
-- [ElysiumAbilities] AbilityService stands before the cards: every question below is answered by both
local ABILITIES
do
	local mod = CARDS and ServerScriptService:FindFirstChild("AbilityService")
	local ok, res = pcall(function() return mod and require(mod) end)
	if ok and res then ABILITIES = res elseif not ok then warn("[ElysiumAbilities] " .. tostring(res)) end
end
local asked = ABILITIES and ABILITIES.over(CARDS) or CARDS
local function card(name, fallback, ...)
	local fn = asked and asked[name]
	if not fn then return fallback end
	return skillsCall(fn, fallback, ...)
end
]=] }, { [=[
	duration = card("stunFor", duration, f, duration, reaction)]=], [=[
	if f.state == "casting" and reaction == "flinch" and card("setBack", false, f) then return end -- [ElysiumAbilities]
	duration = card("stunFor", duration, f, duration, reaction)]=] }, { [=[
	local P, B = ACFG.Parry, ACFG.Block
	local tdef = WEAPONS[target.weapon] or {}
	-- PARRY]=], [=[
	if card("caught", false, target, attacker, a) then return end -- [ElysiumAbilities] someone stood ready for this blow
	local P, B = ACFG.Parry, ACFG.Block
	local tdef = WEAPONS[target.weapon] or {}
	-- PARRY]=] }, { [=[
	if target.parryAt and not target.customWeapon then
]=], [=[
	if target.parryAt and not target.customWeapon and not a.dodgeOnly then -- [ElysiumAbilities]
]=] }, { [=[
			if damagePoise(attacker, P.PoiseDamage) then
]=], [=[
			if a.done then a.done(target, "parried") end -- [ElysiumAbilities]
			if a.parried and a.parried(target) then return end -- thrown from afar: nobody is left open
			if damagePoise(attacker, P.PoiseDamage) then
]=] }, { [=[
		card("blocked", nil, target, attacker)
]=], [=[
		card("blocked", nil, target, attacker)
		if a.done then a.done(target, "blocked") end -- [ElysiumAbilities]
]=] }, { [=[
		if a.creature then struck:Fire(attacker.char, target.char, a.creature, "dodged") end
]=], [=[
		if a.creature then struck:Fire(attacker.char, target.char, a.creature, "dodged") end
		if a.done then a.done(target, "dodged") end -- [ElysiumAbilities]
]=] }, { [=[
	if a.creature then struck:Fire(attacker.char, target.char, a.creature, "hit") end
]=], [=[
	if a.creature then struck:Fire(attacker.char, target.char, a.creature, "hit") end
	if a.done then a.done(target, "hit") end -- [ElysiumAbilities]
]=] }, { [=[
			reaction = "armor"
		elseif move and move.knockdown and not target.noKnockdown and card(]=], [=[
			reaction = "armor"
		elseif a.react then -- [ElysiumAbilities] an ability says itself what it does to a body
			reaction = a.react(target, dir)
		elseif move and move.knockdown and not target.noKnockdown and card(]=] }, { [=[
	elseif action == "Feint" then
		feint(f)
]=], [=[
	elseif action == "Feint" then
		if not card("drop", false, f) then feint(f) end -- [ElysiumAbilities]
]=] }, { [=[
		f.blockHeld = true
		blockStart(f)
]=], [=[
		f.blockHeld = true
		card("drop", false, f) -- [ElysiumAbilities]
		blockStart(f)
]=] }, { [=[
	elseif action == "Dodge" then
		dodge(f, arg, arg2)
]=], [=[
	elseif action == "Dodge" then
		card("drop", false, f) -- [ElysiumAbilities]
		dodge(f, arg, arg2)
]=] }, { [=[
---------------------------------------------------------------------------
-- The frame loop
---------------------------------------------------------------------------
]=], [=[
-- [ElysiumAbilities] what AbilityService may do here
if ABILITIES then
	ABILITIES.bind({
		now = now, foe = canHit, push = push, damagePoise = damagePoise, speed = updateSpeed, idle = toIdle, airborne = airborne, knockdown = knockdown,
		of = function(char) return fighters[char] end,
		each = function(fn) for _, f in pairs(fighters) do if f.char.Parent and f.state ~= "dead" then fn(f) end end end,
		hit = function(f, g, a) queueHit(f, g, a, 0) end,
		stun = function(f, seconds, reaction, dir) stun(f, seconds, "Stunned", reaction, dir.Magnitude > 0.1 and dir.Unit or nil) end,
		hurt = function(f, amount, by, atk) if f.char.Parent and f.state ~= "dead" and f.state ~= "downed" then applyDamage(f, amount, by, atk) end end,
		raise = function(f, health)
			if f.state ~= "downed" then return end
			f.stateUntil, f.stateNext = nil, nil
			f.hum.Health, f.poise, f.state = health, CFG.MaxPoise, "knockdown"
			getUp(f)
		end,
		-- a fighter busy with an ability: no swing, no guard, no dodge until idle
		state = function(f, name)
			cancelSwing(f, "cast")
			f.chain, f.buffered, f.stateUntil, f.stateNext = 0, nil, nil, nil
			setState(f, name)
			updateSpeed(f)
		end,
		-- the body shows a swing of the weapon in hand, timed so that it strikes when the sign ends
		motion = function(f, slot, seconds)
			local set, wdef = movesetOf(f), styledWeapon(f)
			local move = set and wdef and MOVESETS.move(set, slot, 1)
			if not move then return end
			local clip = MOVESETS.clip(f.weapon, wdef, set, move)
			local rate = clip.startup / FPS / seconds
			setTell(f, legacyKind(move.kind), seconds)
			send("Swing", f.char, f.weapon, legacyKind(move.kind), 1, seconds, clip.recovery / FPS / rate, { set = set.id, move = move.id, rate = rate, slot = slot, ability = true })
		end,
		say = function(f, words) if f.player and SKILLS.notify then SKILLS.notify(f.player, words) end end,
	})
	ABILITIES.start()
end

---------------------------------------------------------------------------
-- The frame loop
---------------------------------------------------------------------------
]=] } }, either = { { { [=[
	if f.state == "windup" and frame >= marks.HitStart then
		setState(f, "active")
		a.lastFrame = marks.HitStart
	end
]=], [=[
	if f.state == "windup" and not a.asked and not a.simple and frame >= marks.HitStart - 8 and frame < marks.HitStart then -- [ElysiumCards] may it wait here?
		a.asked = true
		if a.slot == "Heavy" and f.heavyHeld or a.slot == "Light" and f.lightHeld then
			local most = card("hold", 0, f, a, f.chain > 1)
			if most > 0 then
				a.heldAt, a.holdFor, a.heldFrame = t, most, frame
				send("Charge", f.char, true, 0, frame)
				return
			end
		end
	end
	if f.state == "windup" and frame >= marks.HitStart then
		setState(f, "active")
		a.lastFrame = marks.HitStart
	end
]=] }, { [=[
	if f.state == "windup" and frame >= marks.HitStart then
		setState(f, "active")
		a.lastFrame = marks.HitStart
		if a.slot == "Light"]=], [=[
	if f.state == "windup" and not a.asked and not a.simple and frame >= marks.HitStart - 8 and frame < marks.HitStart then -- [ElysiumCards] may it wait here?
		a.asked = true
		if a.slot == "Heavy" and f.heavyHeld or a.slot == "Light" and f.lightHeld then
			local most = card("hold", 0, f, a, BOXES.opens(f.weapon, f.chain, a.set.Chain))
			if most > 0 then
				a.heldAt, a.holdFor, a.heldFrame = t, most, frame
				send("Charge", f.char, true, 0, frame)
				return
			end
		end
	end
	if f.state == "windup" and frame >= marks.HitStart then
		setState(f, "active")
		a.lastFrame = marks.HitStart
		if a.slot == "Light"]=] } }, { { [=[
		local window = (P.Window + (tdef.ParryBonus or (tset and tset.ParryBonus) or 0)) * (]=], [=[
		local window = card("parryFrames", P.Window, target, P.Window + (tdef.ParryBonus or (tset and tset.ParryBonus) or 0), attacker, a) * (]=] }, { [=[
		local window = ((target.parryFrames or P.Window) + (tdef.ParryBonus or (tset and tset.ParryBonus) or 0)) * (]=], [=[
		local window = card("parryFrames", P.Window, target, (target.parryFrames or P.Window) + (tdef.ParryBonus or (tset and tset.ParryBonus) or 0), attacker, a) * (]=] } }, { { [=[
		local window = (P.Window + (tdef.ParryBonus or 0)) / FPS
]=], [=[
		local window = card("parryFrames", P.Window, f, P.Window + (tdef.ParryBonus or 0)) / FPS -- [ElysiumCards]
]=] }, { [=[
		local window = (f.parryFrames + (tdef.ParryBonus or 0)) / FPS
]=], [=[
		local window = card("parryFrames", P.Window, f, f.parryFrames + (tdef.ParryBonus or 0)) / FPS -- [ElysiumCards]
]=] } }, { { [=[
		local broke = damagePoise(target, atk.Poise)
]=], [=[
		local broke = damagePoise(target, card("poise", atk.Poise, target, atk.Poise, attacker, a, true)) -- [ElysiumCards]
]=] }, { [=[
		local broke = damagePoise(target, atk.Poise * (target.char:GetAttribute("GuardCostMul") or 1))]=], [=[
		local broke = damagePoise(target, card("poise", atk.Poise, target, atk.Poise, attacker, a, true) * (target.char:GetAttribute("GuardCostMul") or 1))]=] } }, { { [=[
				stun(attacker, P.Stagger, "Stunned", "parried", -dir)
]=], [=[
				stun(attacker, P.Stagger + (a.longer or 0), "Stunned", "parried", -dir) -- [ElysiumAbilities]
]=] }, { [=[
				stun(attacker, math.max(P.Stagger, own), "Stunned", "parried", -dir)
]=], [=[
				stun(attacker, math.max(P.Stagger, own) + (a.longer or 0), "Stunned", "parried", -dir) -- [ElysiumAbilities]
]=] } }, { { [=[
	if target.blocking and th >= target.blockFrom and facing(target, attacker, B.Arc) then
]=], [=[
	if target.blocking and th >= target.blockFrom and not a.unblockable and (facing(target, attacker, B.Arc) or card("wideGuard", false, target)) then -- [ElysiumAbilities]
]=] }, { [=[
	if target.blocking and th >= (target.parryAt or target.blockFrom) and facing(target, attacker, B.Arc) then
]=], [=[
	if target.blocking and th >= (target.parryAt or target.blockFrom) and not a.unblockable and (facing(target, attacker, B.Arc) or card("wideGuard", false, target)) then -- [ElysiumAbilities]
]=] } }, { { [=[
CLIPS.track(ACFG.Dash.Curve, u0)) * def.dist
]=], [=[
CLIPS.track(ACFG.Dash.Curve, u0)) * def.dist * (f.char:GetAttribute("Heavier") and 0.75 or 1) -- [ElysiumAbilities]
]=] }, { [=[
CLIPS.track(ACFG.Dash.Curve, u0)) * def.dist * (f.char:GetAttribute("DashMul") or 1)
]=], [=[
CLIPS.track(ACFG.Dash.Curve, u0)) * def.dist * (f.char:GetAttribute("DashMul") or 1) * (f.char:GetAttribute("Heavier") and 0.75 or 1) -- [ElysiumAbilities]
]=] } }, { { [=[
card("parryFrames", P.Window, target, P.Window + ]=], [=[
card("parryFrames", P.Window, target, (a.frames or P.Window) + ]=] }, { [=[
card("parryFrames", P.Window, target, (target.parryFrames or P.Window) + ]=], [=[
card("parryFrames", P.Window, target, (a.frames or target.parryFrames or P.Window) + ]=] } } } })
table.insert(PATCHES, { path = 'ServerScriptService.SpellService', hunks = { { [=[
t - st.lastCast >= K.Mana.RegenDelay then]=], [=[
t - st.lastCast >= K.Mana.RegenDelay - (char:GetAttribute("SkillManaSooner") or 0) then -- [ElysiumCards]]=] }, { [=[
(char:GetAttribute("SkillManaReturn") or 1) * step)]=], [=[
(char:GetAttribute("SkillManaReturn") or 1) * (tonumber(char:GetAttribute("ManaSlow")) or 1) * step)]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
local function useItem(player, list, i)
]=], [=[
local CARDS = require(game:GetService("ServerScriptService"):WaitForChild("CardEffects")) -- [ElysiumCards]
local function useItem(player, list, i)
]=] }, { [=[
	invRemote:FireClient(player, "Used", s.id, use.over)
]=], [=[
	local over = CARDS.bandageTime(player, use.over) -- [ElysiumCards]
	invRemote:FireClient(player, "Used", s.id, over)
]=] }, { [=[
		local steps = math.max(1, math.floor(use.over / 0.25))
]=], [=[
		local steps = math.max(1, math.floor(over / 0.25))
]=] }, { [=[
			task.wait(use.over / steps)
]=], [=[
			task.wait(over / steps)
]=] }, { [=[
			if hum.Health < last - 0.01 then
				notify(player, "The bandage slips.")
]=], [=[
			if hum.Health < last - 0.01 and not CARDS.unshaken(char) then -- [ElysiumCards]
				notify(player, "The bandage slips.")
]=] }, { [=[
	if not c then return end
	local lost, names = {}, {}
]=], [=[
	if not c then return end
	if CARDS.spared(player) then -- [ElysiumCards]
		notify(player, "Beneath You: your bag stayed shut.")
		return
	end
	local lost, names = {}, {}
]=] }, { [=[
	elseif load > capacity then
		slow = ITEMS.Carry.Slow
]=], [=[
	elseif load > capacity * (char:GetAttribute("CarryGrace") or 1) then -- [ElysiumAbilities]
		slow = ITEMS.Carry.Slow
]=] }, { [=[
local function carry(c)
	local load, bagBonus = 0, 0
]=], [=[
local JOBS = require(game:GetService("ServerScriptService"):WaitForChild("JobPerkService")) -- [ElysiumJobPerks]
local function carry(c, player)
	local share = JOBS.weights(player) -- [ElysiumJobPerks] ore, hides and meat
	local load, bagBonus = 0, 0
]=] }, { [=[
				load += (def.weight or 0) * s.count
]=], [=[
				load += (def.weight or 0) * s.count * share(s.id, def) -- [ElysiumJobPerks]
]=] }, { [=[
	local load, capacity = carry(c)
	local slow = 0
]=], [=[
	local load, capacity = carry(c, player)
	local slow = 0
]=] }, { [=[
	local load, capacity = carry(c)
]=], [=[
	local load, capacity = carry(c, player)
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.LimbService', hunks = { { [=[
local S = {}
local tracked = {}]=], [=[
local CARDS = require(game:GetService("ServerScriptService"):WaitForChild("CardEffects")) -- [ElysiumCards]
local S = {}
local tracked = {}]=] }, { [=[
	local e = LIMB.effects(st.limbs, twoHanded(char))
]=], [=[
	local works = st.limbs -- [ElysiumCards] a limb that broke a moment ago can still work
	for _, id in ipairs(LIMB.Regions) do
		local l = st.limbs[id]
		if l.broken and (l.worksUntil or 0) > os.clock() then
			if works == st.limbs then works = table.clone(st.limbs) end
			works[id] = { hp = LIMB.CFG.MaxHP, broken = false }
		end
		if l.wasBroken and not l.broken then CARDS.healed(char, id) end
		l.wasBroken = l.broken
	end
	local e = LIMB.effects(works, twoHanded(char))
]=] }, { [=[
	if l.hp <= 0 and not l.broken then
		l.broken = true
		broke = true
	end
]=], [=[
	if l.hp <= 0 and not l.broken and not CARDS.breaks(char, regionId) then -- [ElysiumCards]
		l.hp = 1
	elseif l.hp <= 0 and not l.broken then
		l.broken = true
		broke = true
		local works = CARDS.stubborn(char, regionId)
		if works > 0 then
			l.worksUntil = os.clock() + works
			task.delay(works + 0.05, function() if tracked[char] == st then publish(char, st) end end)
		end
	end
]=] }, { [=[
t - st.lastHit >= LIMB.CFG.RegenDelay
]=], [=[
t - st.lastHit >= LIMB.CFG.RegenDelay * (char:GetAttribute("WoundCloseMul") or 1) -- [ElysiumAbilities]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.HuntingService', hunks = { { [=[
local function nearestPlayer(pos, radius)
]=], [=[
local CARDS = require(game:GetService("ServerScriptService"):WaitForChild("CardEffects")) -- [ElysiumCards]
local function cowed(st, r)
	return CARDS.cowed(r.player, st.root.Position, st.def.level, os.clock() - (st.angryAt or -math.huge))
end
local function nearestPlayer(pos, radius, st)
]=] }, { [=[
		if d < radius and (not bd or d < bd) then best, bd = r, d end
]=], [=[
		if d < radius and (not bd or d < bd) and not (st and cowed(st, r)) then best, bd = r, d end
]=] }, { [=[
		if target and not (target.root.Parent and target.char.Parent) then target = nil end
]=], [=[
		if target and not (target.root.Parent and target.char.Parent) then target = nil end
		if target and cowed(st, target) then -- [ElysiumCards] Stare It Down
			target, st.target = nil, nil
			hum:MoveTo(pos)
		end
]=] }, { [=[
nearestPlayer(pos, def.aggro or 40)
]=], [=[
nearestPlayer(pos, def.aggro or 40, st)
]=] }, { [=[
	elseif r then
		st.target = {]=], [=[
	elseif r then
		st.angryAt = os.clock() -- [ElysiumCards]
		st.target = {]=] }, { [=[
	local dur = D.skinSeconds(knife.tier)
]=], [=[
	local dur = CARDS.skinTime(player, D.skinSeconds(knife.tier)) -- [ElysiumCards]
]=] }, { [=[
			if (root.Position - s.start).Magnitude > HK.SkinMove then]=], [=[
			local steady = CARDS.steady(player, hum.Health < s.hp - 0.01) -- [ElysiumCards] a blow does not end the work
			if steady then s.start, s.hp = root.Position, math.min(s.hp, hum.Health) end
			if (root.Position - s.start).Magnitude > HK.SkinMove then]=] }, { [=[
			if cs and cs ~= "idle" then return endSession(player, "cancel") end
]=], [=[
			if cs and cs ~= "idle" and not (steady and cs == "stunned") then return endSession(player, "cancel") end
]=] }, { [=[
				cc.skinned[player] = true
]=], [=[
				cc.skinned[player] = true
				PROG.skinned(player, cc.id) -- [ElysiumCards] Know Your Prey
]=] }, { [=[
-- the loot of one skin: { [itemId] = n }
]=], [=[
local PROG = require(game:GetService("ServerScriptService"):WaitForChild("ProgressionService")) -- [ElysiumCards]
-- the loot of one skin: { [itemId] = n }
]=] }, { [=[
local function fits(player, adds)
]=], [=[
local JOBS = require(game:GetService("ServerScriptService"):WaitForChild("JobPerkService")) -- [ElysiumJobPerks]
local function fits(player, adds)
]=] }, { [=[
	local loot = H.roll(c.id, lvl, knife, c.scorched)
]=], [=[
	local loot = JOBS.skin(player, H.roll(c.id, lvl, knife, c.scorched)) -- [ElysiumJobPerks]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.MiningService', hunks = { { [=[
local M = {}
local S, D, C, W
]=], [=[
local CARDS = require(game:GetService("ServerScriptService"):WaitForChild("CardEffects")) -- [ElysiumCards]
local M = {}
local S, D, C, W
]=] }, { [=[
	if state and state ~= "idle" then return nil, "Not while fighting." end
]=], [=[
	if state and state ~= "idle" and not (state == "stunned" and CARDS.steady(player, true)) then return nil, "Not while fighting." end -- [ElysiumCards]
]=] }, { [=[
M.stop = stop
]=], [=[
M.stop = stop

-- [ElysiumCards] Strike the Seam: a charged blow takes the vein down at once, for half of its ore. Stone Sense asks for the veins
JOBS.veins = function() return W and W.veins or {} end
JOBS.depleted = isDepleted
JOBS.strike = function(player, vein)
	local oreId, id = vein:GetAttribute("Ore"), vein:GetAttribute("VeinId")
	local ore = oreId and C.Ores[oreId]
	if not ore or isDepleted(player, id) then return false end
	if S.level(player, "Mining") < ore.lvl then
		S.notify(player, ("Needs Mining level %d."):format(ore.lvl))
		return false
	end
	local got = math.min(JOBS.half(C.Mining.Active.Yield), S.space(player, "Ore_" .. oreId))
	if got <= 0 then
		S.notify(player, "Your pack is full.")
		return false
	end
	if sessions[player] then stop(player, "") end
	S.add(player, "Ore_" .. oreId, got)
	S.addXP(player, "Mining", ore.xp * got)
	deplete(player, vein, prog(player, id))
	S.notify(player, ("Strike the Seam: %d %s."):format(got, ore.name or "ore"))
	return true
end
]=] }, { [=[
local M = {}
local S, D, C, W
]=], [=[
local M = {}
local S, D, C, W
local JOBS = require(game:GetService("ServerScriptService"):WaitForChild("JobPerkService")) -- [ElysiumJobPerks]
]=] }, { [=[
	S.fire(player, "VeinState", vein, "crumble", 3, respawn)
]=], [=[
	S.fire(player, "VeinState", vein, "crumble", 3, respawn)
	JOBS.veinGone(player, vein, function(other) return isDepleted(player, other:GetAttribute("VeinId")) end) -- [ElysiumJobPerks]
]=] } }, either = { { { [=[
	local n = 0
	for _, l in ipairs(lines) do n += l[2] end
]=], [=[
	local n = 0
	for _, l in ipairs(JOBS.vein(player, base + luck, A, s.crits)) do table.insert(lines, l) end -- [ElysiumJobPerks]
	for _, l in ipairs(lines) do n += l[2] end
]=] }, { [=[
		end
	end
	local room = S.space(player, "Ore_" .. oreId)
]=], [=[
		end
	end
	for _, l in ipairs(JOBS.vein(player, n, A, s.crits)) do n += l[2] end -- [ElysiumJobPerks]
	local room = S.space(player, "Ore_" .. oreId)
]=] } } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Diving.DiveRules', hunks = { { [=[
	squeezed: number, -- studs too deep
]=], [=[
	hardy: number?, -- [ElysiumCards] a card slows the cold down
	squeezed: number, -- studs too deep
]=] }, { [=[
* env.kit.cold * env.cold
]=], [=[
* env.kit.cold * env.cold * (s.hardy or 1) -- [ElysiumCards]
]=] }, { [=[
	squeezed: number, -- studs too deep
}
]=], [=[
	squeezed: number, -- studs too deep
	lungs: number?, -- [ElysiumAbilities] a card makes the breath last longer
}
]=] }, { [=[
	local most = math.min(B.Most, B.Full + s.vigor * B.PerVigor)
]=], [=[
	local most = math.min(B.Most, B.Full + s.vigor * B.PerVigor) * (s.lungs or 1) -- [ElysiumAbilities]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.DiveService', hunks = { { [=[
	divers[player] = made
]=], [=[
	made.rules.hardy = char:GetAttribute("ColdMul") -- [ElysiumCards]
	divers[player] = made
]=] }, { [=[
		local s = d.rules
]=], [=[
		d.rules.hardy = d.char:GetAttribute("ColdMul") -- [ElysiumCards]
		local s = d.rules
]=] }, { [=[
			breath = s.breath, cold = s.cold,]=], [=[
			hardy = s.hardy, -- [ElysiumCards]
			breath = s.breath, cold = s.cold,]=] }, { [=[
	divers[player] = made
]=], [=[
	made.rules.lungs = char:GetAttribute("LungsMul") -- [ElysiumAbilities]
	made.rules.breath = Rules.full(made.rules)
	divers[player] = made
]=] }, { [=[
		local s = d.rules
		remote:FireClient(player, "state", {
]=], [=[
		local s = d.rules
		s.lungs = d.char:GetAttribute("LungsMul") -- [ElysiumAbilities]
		remote:FireClient(player, "state", {
			lungs = s.lungs,
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Diving.DiveClient', hunks = { { [=[
a.breath, a.cold, a.greased, a.wort, a.vigor
]=], [=[
a.breath, a.cold, a.greased, a.wort, a.vigor
		rules.hardy = a.hardy -- [ElysiumCards]
]=] }, { [=[
a.breath, a.cold, a.greased, a.wort, a.vigor
]=], [=[
a.breath, a.cold, a.greased, a.wort, a.vigor
		rules.lungs = a.lungs -- [ElysiumAbilities]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.EquipmentService', hunks = { { [=[
	for k, v in pairs(totals(c)) do char:SetAttribute("Gear" .. k, v) end
]=], [=[
	for k, v in pairs(totals(c)) do char:SetAttribute("Gear" .. k, v) end
	local cloak = false -- [ElysiumCards]
	for _, worn in pairs(c.equipment) do if type(worn) == "table" and type(worn.id) == "string" and worn.id:find("Cloak") then cloak = true end end
	char:SetAttribute("WornCloak", cloak or nil)
]=] }, { [=[
	for k, v in pairs(totals(c)) do char:SetAttribute("Gear" .. k, v) end
]=], [=[
	for k, v in pairs(totals(c)) do char:SetAttribute("Gear" .. k, v) end
	local plate = 0 -- [ElysiumAbilities] what the poise cards count
	for slot, worn in pairs(c.equipment) do
		local def = worn and DEF[worn.id]
		if def and def.look and def.look.style == "plate" and slot ~= "Underarmor" then plate += 1 end
	end
	char:SetAttribute("WornPlate", plate)
	char:SetAttribute("BareChest", not c.equipment.Chest and true or nil)
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.ParkourClient', hunks = { { [=[
local jumped, wantJump = false, 0]=], [=[
local MOVE = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")).Perks.Move -- [ElysiumCards]
local keepUntil = 0 -- Keep the Speed: until then the speed of a slide or a swing does not fade
local function hasCard(id) return player:GetAttribute("Card" .. id) == true end
local jumped, wantJump = false, 0]=] }, { [=[
	launch(velocity, pose, pose and (seconds or PARKOUR.PoseTime[pose] or 0.3))
]=], [=[
	launch(velocity, pose, pose and (seconds or PARKOUR.PoseTime[pose] or 0.3))
	if hasCard("KeepTheSpeed") then keepUntil = clock() + MOVE.keep end -- [ElysiumCards]
]=] }, { [=[
		carryDir = slideDir
]=], [=[
		carryDir = slideDir
		if hasCard("KeepTheSpeed") then keepUntil = clock() + MOVE.keep end -- [ElysiumCards]
]=] }, { [=[
		if time > 0.1 then leave(true) clearShown() end
]=], [=[
		if time > 0.1 then
			leave(true)
			clearShown()
			if hasCard("KeepTheSpeed") then keepUntil = clock() + MOVE.keep end -- [ElysiumCards]
		end
]=] }, { [=[
or isWall(blocked) or not free() then
		leave(true)
]=], [=[
or isWall(blocked) or not free() then
		leave(true)
		if hasCard("KeepTheSpeed") then keepUntil = clock() + MOVE.keep end -- [ElysiumCards]
]=] }, { [=[
			carry = math.max(0, carry - CFG.Carry.Decay * dt)
]=], [=[
			if clock() >= keepUntil then carry = math.max(0, carry - CFG.Carry.Decay * dt) end -- [ElysiumCards]
]=] }, { [=[
airDashes < CFG.AirDash.Charges then
]=], [=[
airDashes < CFG.AirDash.Charges + (hasCard("TwiceInTheAir") and MOVE.dashes or 0) then -- [ElysiumCards]
]=] }, { [=[
local function tryVault(fromAir)
	local V = CFG.Vault
]=], [=[
local function tryVault(fromAir, missed) -- [ElysiumCards] missed: a hand that finds an edge a little out of reach
	local V = CFG.Vault
	if missed then
		V = table.clone(V)
		V.Reach += MOVE.reach
		V.AirMax += MOVE.reach
	end
]=] }, { [=[
			if hum.MoveDirection.Magnitude > 0.5 and vel.Y < 6 and tryVault(true) then return end
]=], [=[
			if hum.MoveDirection.Magnitude > 0.5 and vel.Y < 6 and tryVault(true) then return end
			if hum.MoveDirection.Magnitude > 0.5 and vel.Y < -2 and hasCard("SecondHandhold") and tryVault(true, true) then return end -- [ElysiumCards]
]=] }, { [=[
	if not climbed then
		local hit = ray(pos, look * CFG.Climb.Reach)
]=], [=[
	if not climbed and not (char and char:GetAttribute("Heavier")) then -- [ElysiumAbilities]
		local hit = ray(pos, look * CFG.Climb.Reach)
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
		local def = d.def
		local frame = (t - d.t0) * FPS
]=], [=[
		local def = d.def
		local reach = def.dist * (char:GetAttribute("Heavier") and 0.75 or 1) -- [ElysiumAbilities]
		local frame = (t - d.t0) * FPS
]=] }, { [=[
			add += d.dir * ((s - d.last) * def.dist)
]=], [=[
			add += d.dir * ((s - d.last) * reach)
]=] }, { [=[
		act("Light")
	elseif input.UserInputType == Enum.UserInputType.MouseButton2]=], [=[
		act("Light", true) -- [ElysiumAbilities]
	elseif input.UserInputType == Enum.UserInputType.MouseButton2]=] }, { [=[
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.F then
]=], [=[
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then remote:FireServer("LightRelease") end -- [ElysiumAbilities]
	if input.KeyCode == Enum.KeyCode.F then
]=] }, { [=[
	if action == "Light" or action == "Skill" then
		act(action)
]=], [=[
	if action == "Light" or action == "Skill" then
		act(action)
	elseif action == "LightHold" then -- [ElysiumAbilities]
		act("Light", true)
	elseif action == "LightRelease" then
		remote:FireServer("LightRelease")
]=] }, { [=[
handlers.Charge = function(char, holding)
]=], [=[
handlers.Charge = function(char, holding, _, at) -- [ElysiumAbilities] at: the frame a card holds the blow at
]=] }, { [=[
	if not (p and p.kind == "attack" and p.clip.marks.ChargeAt) or char == player.Character then return end
	local t = clock()
	if holding then
		p.holdAt = p.clip.marks.ChargeAt
]=], [=[
	if not (p and p.kind == "attack") then return end
	if not (at or p.cardHold) and (not p.clip.marks.ChargeAt or char == player.Character) then return end
	local t = clock()
	if holding then
		p.holdAt = at and math.max(at, math.min(frameOf(p, t), p.clip.marks.HitStart - 1)) or p.clip.marks.ChargeAt
		p.cardHold = at ~= nil
]=] }, { [=[
phase == "idle" or phase == "dash")
]=], [=[
(phase == "idle" or phase == "dash") and not char:GetAttribute("NoJump")) -- [ElysiumAbilities]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.HUDClient', hunks = { { [=[
	Name = "Notice",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -128),
]=], [=[
	Name = "Notice",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -256), -- [ElysiumAbilities] above the ability slots and the waiting card
]=] }, { [=[
	Position = UDim2.new(0.5, 0, 1, -170),
]=], [=[
	Position = UDim2.new(0.5, 0, 1, -296), -- [ElysiumAbilities]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.ControlsClient', hunks = { { [=[
touchButton("Strike", 140, Vector2.new(-360, -150), function() act("Light") end, nil, true)
]=], [=[
touchButton("Strike", 140, Vector2.new(-360, -150), function() act("LightHold") end, function() act("LightRelease") end, true) -- [ElysiumAbilities]
]=] }, { [=[
	if k == K.ButtonR1 then
		act("Light")
]=], [=[
	if k == K.ButtonR1 then
		act("LightHold") -- [ElysiumAbilities]
]=] }, { [=[
-- X is also the prompt button:]=], [=[
UserInputService.InputEnded:Connect(function(input) if input.KeyCode == K.ButtonR1 then act("LightRelease") end end) -- [ElysiumAbilities]
-- X is also the prompt button:]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.MagicClient', hunks = { { [=[
	if UI.anyOverlay() or player:GetAttribute("CharacterName") == nil then return false end
]=], [=[
	if UI.anyOverlay() or player:GetAttribute("CharacterName") == nil then return false end
	if player:GetAttribute("SupportSlot") ~= nil then return false end -- [ElysiumAbilities] the key belongs to the ability in the support slot
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
		{ text = "Ember Bolt", kb = { spellKey("EmberBolt") or K.Z } },
]=], [=[
		{ text = "Abilities in your slots 1 to 4 and 6: hold a spell to charge it, let go to cast (gamepad: with LT)", kb = { K.Z, K.V, K.G, K.LeftAlt, K.U }, pad = { K.ButtonX, K.ButtonB, K.ButtonR1, K.ButtonA, K.ButtonL1 }, hud = "Abilities" }, -- [ElysiumAbilities]
]=] }, { [=[
		{ text = "Mend: close wounds and set broken limbs (you or the ally you face)"]=], [=[
		{ text = "The ability in your support slot; while it is empty, Mend: close wounds and set broken limbs (you or the ally you face)"]=] }, { [=[
		{ text = "Aegis (shield)", kb = { spellKey("Aegis") or "=V" } },
]=], [=[
]=] }, { [=[
[K.LeftControl] = "Ctrl",]=], [=[
[K.LeftControl] = "Ctrl", [K.LeftAlt] = "Alt",]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.SkillServer', hunks = { { [=[
		if type(a) ~= "string" then return false end
]=], [=[
		if type(a) ~= "string" or not table.find(K.Spells.Order, a) then return false end -- [ElysiumAbilities] the old test spells are abilities now
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.SkillConfig', hunks = { { [=[
	Order = { "EmberBolt", "Mend", "Aegis" },]=], [=[
	Order = { "Mend" }, -- [ElysiumAbilities] Ember Bolt and Aegis below are only for the self-tests; players draw abilities]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.CraftFramework', hunks = { { [=[
local F = {}
local S, D, C, RS, SMITH
]=], [=[
local F = {}
local S, D, C, RS, SMITH
local JOBS = require(game:GetService("ServerScriptService"):WaitForChild("JobPerkService")) -- [ElysiumJobPerks]
]=] }, { [=[
	return rec, Recipes.inputs(rec, gemId), lvl
]=], [=[
	local need = Recipes.inputs(rec, gemId)
	if JOBS.free(player, rec, F.maxCraftable(player, need) > 0) then -- [ElysiumJobPerks] Never Empty hands over the materials once a day
		local _, c = S.data(player)
		for id, n in pairs(need) do RS.giveOrBox(player, c, kind, id, n) end
		S.notify(player, "Never Empty: this one needs no materials.")
	end
	return rec, need, lvl
]=] }, { [=[
		score, parts = SMITH.scoreInputs(player, run.plan, inputs)
]=], [=[
		score, parts = SMITH.scoreInputs(player, run.plan, JOBS.beats(player, run.plan, inputs)) -- [ElysiumJobPerks]
]=] }, { [=[
Random.new():NextNumber() * 2 - 1)
	end
]=], [=[
Random.new():NextNumber() * 2 - 1)
		grade = JOBS.grade(player, k.book, rec, grade, C.Smithing.Grades.Order) -- [ElysiumJobPerks]
	end
	local used = k.reserved.inputs
]=] }, { [=[
	local boxed = RS.giveOrBox(player, c, run.kind, outId, rec.outputQty)
]=], [=[
	local boxed = RS.giveOrBox(player, c, run.kind, outId, rec.outputQty)
	local coal = JOBS.coal(player, rec, used) -- [ElysiumJobPerks]
	if coal > 0 then RS.giveOrBox(player, c, run.kind, "Ore_Coal", coal) end
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.BulkService', hunks = { { [=[
local S, D, C, RS, F
]=], [=[
local S, D, C, RS, F
local JOBS = require(game:GetService("ServerScriptService"):WaitForChild("JobPerkService")) -- [ElysiumJobPerks]
]=] }, { [=[
dur = rec.baseCraftTime }]=], [=[
dur = rec.baseCraftTime * JOBS.time(player, rec) } -- [ElysiumJobPerks]]=] }, { [=[
		local boxed = RS.giveOrBox(player, q.c, q.station, outId, rec.outputQty)
]=], [=[
		local boxed = RS.giveOrBox(player, q.c, q.station, outId, rec.outputQty)
		local coal = JOBS.coal(player, rec, inputs) -- [ElysiumJobPerks]
		if coal > 0 then RS.giveOrBox(player, q.c, q.station, "Ore_Coal", coal) end
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.AlchemyServer', hunks = { { [=[
local function pick(player, siteId)
]=], [=[
local JOBS = require(game:GetService("ServerScriptService"):WaitForChild("JobPerkService")) -- [ElysiumJobPerks]
local function pick(player, siteId)
]=] }, { [=[
	mine[site.id] = now() + f.regrow * CFG.Regrow.Mult
]=], [=[
	mine[site.id] = now() + JOBS.regrow(player, site.id, f.regrow * CFG.Regrow.Mult) -- [ElysiumJobPerks]
	local bloom = JOBS.bloom(player, F, lvl)
	if bloom and give(player, bloom, 1) == 0 then notify(player, ("Garden of One: a %s grew beside it."):format(F[bloom].name)) end
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CraftBookClient', hunks = { { [=[
	elseif missing then why = "You're missing materials." end
]=], [=[
	elseif missing and not (player:GetAttribute("NeverEmpty") and (rec.category == "Bandages" or rec.category == "Bags")) then why = "You're missing materials." end -- [ElysiumJobPerks]
]=] } }, either = {  } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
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
local backup = ServerStorage:FindFirstChild("AbilitiesInstallBackup") or Instance.new("Folder")
backup.Name = "AbilitiesInstallBackup"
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
local rv = ServerStorage:FindFirstChild("AbilitiesInstallReport") or Instance.new("StringValue")
rv.Name = "AbilitiesInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[AbilitiesInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


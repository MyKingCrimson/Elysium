--!strict
-- Purpose: what the perk cards do in a fight. CombatServer tells what happens, this module answers with numbers and pushes; it never touches a swing's timing.
-- Dependencies: ProgressionService (which cards a player has awake), Skills.SkillConfig (weapon classes).
-- Public API: bind, has, rise, hold, tearFree, spawned, swing, charged, damage, poise, stunFor, armored, parryFrames, canBlock, canSprint, canDodge, dodgeCost, feintCost, feinted, dodged, parried, blocked, hit, guardBroken, beaten, deadly, drew, stance, speed, blockSpeed, pushMul, regen, tick.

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
	MostParryFrames = 15, -- agreed with the combat thread: never a wider window than this, whatever adds to it
}

local M = { N = N }
local FX: any = nil -- what CombatServer lends: now, each, stun, knockdown, push, damagePoise, hurt, speed, say, maxPoise

type State = { fight: Dict, first: number, last: number, [string]: any }
local states: { [Fighter]: State } = setmetatable({}, { __mode = "k" }) :: any
type Life = { died: boolean?, killer: any }
local lives: { [any]: Life } = setmetatable({}, { __mode = "k" }) :: any -- per player, over their deaths

function M.bind(fx: any) FX = fx end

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
	if by and by ~= f then life.killer = identity(by) end
end

-- by beat f: a creature died, a fighter went down. a: the swing, or nil
function M.beaten(f: Fighter, by: Fighter?, a: Swing?)
	if f.player and by then
		local life = lives[f.player] or {}
		lives[f.player] = life
		life.killer = identity(by)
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

-- a charge was let go (a.charge 0 to 1)
function M.charged(f: Fighter, a: Swing)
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
	return slow and slow.till > FX.now() and speed * (1 - slow.share) or speed
end
function M.blockSpeed(f: Fighter, speed: number, full: number): number return has(f, "MovingWall") and full or speed end
function M.pushMul(f: Fighter): number return rock(f) and 0 or has(f, "Rooted") and 1 - N.Rooted or 1 end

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

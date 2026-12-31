-- Elysium: Cards installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[CardsInstall] " .. s) end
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
-- Public API: bind, has, spawned, swing, charged, damage, poise, stunFor, armored, parryFrames, canBlock, canSprint, canDodge, dodgeCost, feintCost, feinted, dodged, parried, blocked, hit, guardBroken, beaten, deadly, drew, stance, speed, blockSpeed, pushMul, regen, tick.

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
	s.tough = nil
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
	if by and by ~= f then touch(by) end
	local s = touch(f)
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
function M.pushMul(f: Fighter): number return has(f, "Rooted") and 1 - N.Rooted or 1 end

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
	s.ills[kind] = { by = by, left = math.floor(seconds + 0.5), each = damage / math.max(1, math.floor(seconds + 0.5)), at = FX.now() + 1 }
	f.char:SetAttribute(kind, true)
end

-- how fast stamina comes back
function M.regen(f: Fighter): number
	local s = stateOf(f)
	return s.stillAt and FX.now() - s.stillAt >= N.LeanOnIt.wait and armed(f, "LeanOnIt", "Heavy") and 1 + N.LeanOnIt.more or 1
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
				FX.hurt(f, ill.each, ill.by, { Ill = kind })
			end
		end
	end
	if s.slow and s.slow.till <= t then
		s.slow = nil
		FX.speed(f)
	end
	if s.dying and t >= s.dying.till then
		local by = s.dying.by
		s.dying = nil
		if f.state ~= "dead" and f.state ~= "downed" then FX.finish(f, by) end
	end
	if not (f.player or f.cards) or f.state == "dead" or f.state == "downed" then return end
	if flat(f.root.AssemblyLinearVelocity).Magnitude > 0.5 then s.stillAt = nil elseif not s.stillAt then s.stillAt = t end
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
	c.attributes = c.attributes or {}
	c.attributes.Vigor = b.stats.Vigor -- carry weight and breath under water read it there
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
		if api.sync and (action == "place" or action == "respec" or action == "keep" or action == "pick") then api.sync(player) end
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
		account.perks = {}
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
	return char and char:GetAttribute("SkillPoiseMul") or 1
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
	Castable = {} :: { [string]: boolean }, -- abilities that can already be cast
}

---------------------------------------------------------------------------
-- JOBS (shared by all characters of a player)
---------------------------------------------------------------------------
C.Jobs = {
	Live = { Mining = true, Smithing = true, Hunting = true, Crafting = true, Alchemy = true }, -- the jobs that give XP today; only their cards are in the deck
	Max = 100,
	Echoes = 4,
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
---------------------------------------------------------------------------
-- The frame loop
]=], [=[
-- [ElysiumCards] what CardEffects may do here
if CARDS then
	CARDS.bind({
		now = now, stun = function(f, seconds, reaction, dir) stun(f, seconds, "Stunned", reaction, dir.Magnitude > 0.1 and dir.Unit or nil) end,
		knockdown = knockdown, push = push, damagePoise = damagePoise, speed = updateSpeed, maxPoise = CFG.MaxPoise,
		each = function(fn) for _, f in pairs(fighters) do if f.char.Parent and f.state ~= "dead" then fn(f) end end end,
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
]=] } }, either = { { { [=[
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
		local broke = damagePoise(target, card("poise", atk.Poise, target, atk.Poise, attacker, a, true) * (target.char:GetAttribute("GuardCostMul") or 1))]=] } } } })
table.insert(PATCHES, { path = 'ServerScriptService.SpellService', hunks = { { [=[
t - st.lastCast >= K.Mana.RegenDelay then]=], [=[
t - st.lastCast >= K.Mana.RegenDelay - (char:GetAttribute("SkillManaSooner") or 0) then -- [ElysiumCards]]=] } }, either = {  } })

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
local backup = ServerStorage:FindFirstChild("CardsInstallBackup") or Instance.new("Folder")
backup.Name = "CardsInstallBackup"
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
local rv = ServerStorage:FindFirstChild("CardsInstallReport") or Instance.new("StringValue")
rv.Name = "CardsInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[CardsInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


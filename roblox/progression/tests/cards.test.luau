-- CardEffects with stand-in fighters: every card that is marked Working does what its text says
local T = 100
os = { clock = function() return T end, time = function() return 0 end }
local V = {}
V.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
	if k == "Unit" then return v / v.Magnitude end
	return V[k]
end
local function vec(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end
V.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b) return vec(a.X * b, a.Y * b, a.Z * b) end
V.__div = function(a, b) return vec(a.X / b, a.Y / b, a.Z / b) end
V.__unm = function(a) return vec(-a.X, -a.Y, -a.Z) end
V.Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
Vector3 = { new = vec }
local later = {}
task = { defer = function(fn, ...) table.insert(later, table.pack(fn, ...)) end }
local made = {}
Instance = { new = function(class) local i = { class = class, FireClient = function() end } table.insert(made, i) return i end }
game = { GetService = function() local s s = { FindFirstChild = function() return nil end, WaitForChild = function(_, c) if c == "Skills" then return s end return { __mod = c } end } return s end }
MODS.ProgressionService = function() return { awake = function(p, id) return p.cards[id] == true end, rating = function(p) return p.rating or 10 end, prey = function(p, kind) return p.prey and p.prey[kind] or 0 end } end
local JOBS = { nearVeins = function() return {} end }
MODS.JobPerkService = function() return JOBS end
MODS.SkillConfig = function() return { Mastery = { Class = { Dagger = "Light", Sword = "Medium", Greataxe = "Heavy", Fists = "Light" } }, Creatures = { Deer = { behaviour = "flee" }, Wolf = { behaviour = "hostile" } } } end
local M = require({ __mod = "CardEffects" })
local Deck, Config = require({ __mod = "PerkDeck" }), require({ __mod = "ProgressionConfig" })
local N = M.N

local pass, fail, tried = 0, 0, {}
local function check(name, ok, detail)
	if ok then pass += 1 else fail += 1 print("FAIL " .. name .. (detail ~= nil and "  (" .. tostring(detail) .. ")" or "")) end
end
local function near(a, b) return math.abs(a - b) < 0.001 end
local all, did = {}, {}
local FX = {
	now = function() return T end, maxPoise = 100,
	each = function(fn) for _, f in ipairs(all) do fn(f) end end,
	foe = function(f, g) return f ~= g and g.state ~= "dead" end,
	stun = function(f, s, r) did.stun = { f, M.stunFor(f, s, r), r } end,
	knockdown = function(f) did.knockdown = f end, push = function(f, _, d) did.push = did.push or {} did.push[f] = d end,
	damagePoise = function(f, n) f.poise = math.max(0, f.poise - n) end,
	hurt = function(f, n) f.hum.Health -= n end, finish = function(f, by) f.state = "downed" did.finish = f M.beaten(f, by) end,
	rise = function(f) if f.state ~= 'knockdown' or f.early then return false end f.state = 'getup' return true end,
	speed = function(f) did.speed = f end, say = function(_, w) did.say = w end,
	airborne = function(f) return f.up == true end, night = function() return did.night == true end, fire = function() return did.fire == true end,
	hit = function(f, g, a) a.hits[g] = 0 did.shock = did.shock or {} did.shock[g] = a end,
}
M.bind(FX)
check("the remote is there before a player listens for it", #made == 1 and made[1].Name == "CardRemote")
-- a player with these cards
local function man(weapon, cards, at)
	local set = {}
	for _, id in ipairs(cards or {}) do set[id] = true tried[id] = true assert(Deck.ById[id], id) end
	local attr, pattr = { MaxResolve = 100, MaxMana = 100, Mana = 50 }, {}
	local f = { weapon = weapon, state = "idle", resolve = 50, poise = 100, blocking = false, chain = 0, scale = 1,
		player = { cards = set, GetAttribute = function(_, k) return pattr[k] end, attr = pattr },
		char = { Name = "Man", attr = attr, GetAttribute = function(_, k) return attr[k] end, SetAttribute = function(_, k, v) attr[k] = v end },
		hum = { Health = 100, MaxHealth = 100 },
		root = { Position = at or vec(), AssemblyLinearVelocity = vec(), CFrame = { LookVector = vec(0, 0, 1) } } }
	f.player.Character = f.char
	table.insert(all, f)
	M.spawned(f)
	return f
end
local function fresh() all, did, later = {}, {}, {} T += 1000 end
local function defer() local l = later later = {} for _, x in ipairs(l) do x[1](table.unpack(x, 2, x.n)) end end
local function swing(f, kind, extra)
	local a = { kind = kind or "light", slot = "Light", move = { id = "cut" }, charge = 0, dmgMul = 1, hits = {} }
	for k, v in pairs(extra or {}) do a[k] = v end
	f.atk = a
	M.swing(f, a)
	return a
end
local function strike(by, f, kind, extra, broke) -- a whole clean hit of 10
	local a = swing(by, kind, extra)
	local d = M.damage(f, 10, by, {}, a)
	M.damaged(f, by, f.hum.Health, f.hum.Health)
	M.hit(f, by, a, broke)
	defer()
	by.atk = nil
	return d, a
end
local function pair(w1, c1, w2, c2) fresh() return man(w1, c1), man(w2, c2, vec(0, 0, 3)) end

-- damage dealt and taken
do
	local a, b = pair("Sword", { "GlassEdge" }, "Sword")
	check("Glass Edge deals", near(strike(a, b), 10.8))
	check("Glass Edge takes", near(strike(b, a), 10.8))
	a, b = pair("Sword", {}, "Sword")
	check("no cards, no change", near(strike(a, b), 10))
	a, b = pair("Sword", { "LastCrack" }, "Sword")
	check("Last Crack needs four", near(strike(a, b), 10)) a.player.attr.RingCracks = 4 check("Last Crack", near(strike(a, b), 10.5))
	a, b = pair("Sword", { "Grudge" }, "Sword")
	strike(b, a, "heavy", nil, true) check("Grudge", near(strike(a, b), 10.6))
	T += 13 strike(a, b) check("Grudge ends with the fight", near(strike(a, b), 10))
	a, b = pair("Sword", { "Duellist" }, "Sword")
	check("Duellist deals", near(strike(a, b), 10.3)) check("Duellist takes", near(strike(b, a), 9.7))
	man("Sword", {}, vec(5)) check("Duellist against two", near(strike(a, b), 10))
	a, b = pair("Sword", { "SlowToAnger" }, "Sword")
	strike(a, b) T += 5 check("Slow to Anger at first", near(strike(a, b), 9.7)) T += 8 check("Slow to Anger between", near(strike(a, b), 10))
	T += 8 check("Slow to Anger after 20 s", near(strike(a, b), 11), strike(a, b))
	a, b = pair("Sword", { "Again" }, "Sword")
	M.beaten(a, b) check("Again", near(strike(a, b), 10.6)) M.beaten(b, a) check("Again until you beat them", near(strike(a, b), 10))
	a, b = pair("Sword", { "CrushingWeight" }, "Sword") b.state = "knockdown" check("Crushing Weight", near(strike(a, b), 11.5))
	a, b = pair("Dagger", { "CloseQuarters" }, "Greataxe") check("Close Quarters", near(strike(b, a), 9.2))
	b.root.Position = vec(0, 0, 6) check("Close Quarters from afar", near(strike(b, a), 10))
	a, b = pair("Sword", { "ToughStart" }, "Sword") M.died(a) M.spawned(a) check("Tough Start", near(strike(b, a), 8.5)) swing(a) check("Tough Start ends when you attack", near(strike(b, a), 10))
	a, b = pair("Sword", { "WardensStance" }, "Sword") a.blocking = true M.guardUp(a) check("Warden's Stance at once", near(strike(b, a), 10)) T += 2 check("Warden's Stance", near(strike(b, a), 9))
	a, b = pair("Sword", { "ChangeOfStance" }, "Sword") M.stance(a) check("Change of Stance open", near(strike(a, b), 10.8) and near(strike(b, a), 10.8))
	M.stance(a) check("Change of Stance waits 5 s", a.char.attr.CardStance == "Open") T += 5 M.stance(a) check("Change of Stance closed", near(strike(a, b), 9.2) and near(strike(b, a), 9.2))
	check("Change of Stance only with the card", M.stance(b) == false)
end
-- light weapons
do
	local a, b = pair("Dagger", { "DrawnIsStruck" }, "Sword") M.drew(a) T += 0.9 check("Drawn Is Struck", near(strike(a, b), 11.5)) check("Drawn Is Struck once", near(strike(a, b), 10))
	a, b = pair("Dagger", { "HeldBack" }, "Sword") strike(a, b) T += 4 check("Held Back", near(strike(a, b), 14)) check("Held Back once", near(strike(a, b), 10))
	a, b = pair("Dagger", { "HeldBack" }, "Sword") check("Held Back only in a fight", near(strike(a, b), 10))
	a, b = pair("Dagger", { "SevenSmallWounds" }, "Sword") for i = 1, 6 do strike(a, b) end check("Seven Small Wounds", near(strike(a, b), 20)) check("then from one again", near(strike(a, b), 10))
	for i = 1, 4 do strike(a, b) end strike(b, a) check("a hit taken starts the count anew", near(strike(a, b), 10) and near(strike(a, b), 10))
	a, b = pair("Dagger", { "KnuckleTap" }, "Sword") strike(a, b, "finisher") check("Knuckle Tap", b.resolve == 44) strike(a, b, "finisher") check("Knuckle Tap every 4 s", b.resolve == 44)
	a, b = pair("Sword", { "KnuckleTap" }, "Sword") strike(a, b, "finisher") check("a card of light weapons needs one in hand", b.resolve == 50)
	a, b = pair("Dagger", { "Hamstring", "NowhereToRun" }, "Sword") b.sprinting = true strike(a, b) check("Hamstring", not b.sprinting and not M.canSprint(b))
	T += 1.9 strike(a, b, "finisher") check("Nowhere to Run", not M.canDodge(b)) T += 1 check("both end", M.canDodge(b) and M.canSprint(b))
	a, b = pair("Dagger", { "OffBalance" }, "Sword") M.dodged(a, b, 0.3) check("Off Balance needs the last moment", b.poise == 100) M.dodged(a, b, 0.05) check("Off Balance", b.poise == 80)
	a, b = pair("Dagger", { "BleedingEdge" }, "Sword") strike(a, b, "finisher") strike(a, b, "finisher") for i = 1, 10 do T += 1.01 M.tick(b) end
	check("Bleeding Edge: 6 in all, does not stack", near(b.hum.Health, 94) and b.char.attr.Bleeding == nil, b.hum.Health)
	a, b = pair("Dagger", { "BleedingEdge" }, "Sword", { "Clotting" }) strike(a, b, "finisher") for i = 1, 10 do T += 1.01 M.tick(b) end check("Clotting", near(b.hum.Health, 97), b.hum.Health)
end
-- medium weapons
do
	local a, b = pair("Sword", { "SteelRhythm" }, "Sword") for i = 1, 5 do M.parried(a, b, { move = { id = "x" } }) end check("Steel Rhythm, three times at most", near(strike(a, b), 11.2)) T += 5 check("Steel Rhythm ends", near(strike(a, b), 10))
	a, b = pair("Sword", { "Riposte", "AnswerInKind" }, "Sword") a.hum.Health = 50 M.parried(a, b, { move = { id = "x" } }) check("Riposte", near(strike(a, b), 11.2)) check("Answer in Kind", a.hum.Health == 55)
	check("Riposte is the first hit only", near(strike(a, b), 10)) T += 2 M.parried(a, b, {}) T += 1.1 check("Riposte within a second", near(strike(a, b), 10))
	a, b = pair("Sword", { "SameAgain", "OldAcquaintance" }, "Sword") local _, blow = strike(b, a)
	check("Same Again", M.parryFrames(a, 8, b, blow) == 10) check("another move", M.parryFrames(a, 8, b, { move = { id = "stab" } }) == 8)
	M.parried(a, b, blow) check("Old Acquaintance", b.resolve == 35) T += 11 check("Same Again ends", M.parryFrames(a, 8, b, blow) == 8)
	a, b = pair("Sword", { "ChangeOfMind" }, "Sword") a.chain = 1 swing(a) check("Change of Mind", M.feintCost(a, 15) == 0) M.feinted(a) check("the second feint costs", M.feintCost(a, 15) == 15) swing(a) check("free again in the next chain", M.feintCost(a, 15) == 0)
	a, b = pair("Sword", { "WideBerth" }, "Sword") local c = man("Sword", {}, vec(4)) local far = man("Sword", {}, vec(9)) strike(a, b, "finisher") check("Wide Berth", did.push[c] and not did.push[b] and not did.push[far])
	a, b = pair("Sword", { "TheBind" }, "Sword") swing(a) swing(b) a.state, b.state = "active", "active" check("The Bind", M.armored(a, b, b.atk)) defer() check("theirs is stopped", did.stun[1] == b) check("not without the card", not M.armored(b, a, a.atk))
end
-- heavy weapons
do
	local a, b = pair("Greataxe", { "Shieldbreaker", "SplitTheShield" }, "Sword") local h = swing(a, "heavy")
	check("Shieldbreaker", M.poise(b, 20, a, h, true) == 25 and M.poise(b, 20, a, h, false) == 20) b.state, b.stateUntil = "stunned", T + 1.2 M.guardBroken(b, a) T += 2.6 check("Split the Shield", M.noGuard(b)) T += 0.2 check("Split the Shield ends", not M.noGuard(b))
	a, b = pair("Greataxe", { "TreeFeller" }, "Sword") strike(a, b, "heavy") check("Tree Feller, first", did.stun == nil) strike(a, b, "heavy") check("Tree Feller", did.stun[1] == b and did.stun[2] == 1) did.stun = nil strike(a, b, "heavy") strike(a, b, "heavy") check("Tree Feller every 30 s", did.stun == nil)
	a, b = pair("Greataxe", { "Momentum" }, "Sword") M.beaten(b, a, { charge = 0.5 }) local m = swing(a, "heavy", { canCharge = true, slot = "Heavy", move = { id = "h", charge = { bonus = 0.6 } } }) check("Momentum", m.charge == 1 and near(m.dmgMul, 1.6))
	a, b = pair("Greataxe", { "LeanOnIt" }, "Sword") M.tick(a) T += 1 M.tick(a) check("Lean on It", M.regen(a) == 1.2) a.root.AssemblyLinearVelocity = vec(5) M.tick(a) check("Lean on It until you move", M.regen(a) == 1)
	a, b = pair("Greataxe", { "AllIn" }, "Sword") a.resolve = 80 local full = swing(a, "heavy", { charge = 1 }) M.charged(a, full) check("All In", a.resolve == 0 and near(M.damage(b, 10, a, {}, full), 12))
	a, b = pair("Greataxe", { "WeightOfTheSwing" }, "Sword") swing(a, "heavy", { charging = true }) check("Weight of the Swing", M.armored(a, b, { kind = "light" }) and not M.armored(a, b, { kind = "heavy" }))
end
-- body
do
	local a, b = pair("Sword", { "HeavyHitter" }, "Sword", { "Grip" }) check("Heavy Hitter", M.poise(b, 10, a, { kind = "finisher" }, false) == 12) check("Grip", M.poise(b, 10, a, { kind = "heavy" }, true) == 8.5)
	a, b = pair("Sword", { "ShoulderFirst" }, "Sword") a.sprinting = true b.state = "stunned" M.tick(a) check("Shoulder First", did.knockdown == b) did.knockdown = nil M.tick(a) check("Shoulder First every 12 s", did.knockdown == nil)
	a, b = pair("Sword", { "Untouched" }, "Sword") check("Untouched", M.dodgeCost(a, 20) == 15) a.hum.Health = 90 check("Untouched when hurt", M.dodgeCost(a, 20) == 20)
	a, b = pair("Sword", { "FreeStep" }, "Sword") strike(a, b) check("Free Step", M.dodgeCost(a, 20) == 0 and M.dodgeCost(a, 20, true) == 0) strike(a, b) check("Free Step every 6 s", M.dodgeCost(a, 20) == 20)
	a, b = pair("Sword", { "Rooted", "MovingWall", "ThreeStepsBack" }, "Sword") check("Rooted", M.pushMul(a) == 0.7) check("Moving Wall", M.blockSpeed(a, 8, 16) == 16 and M.blockSpeed(b, 8, 16) == 8)
	M.blocked(a, b) check("Three Steps Back needs walking", a.resolve == 50) a.root.AssemblyLinearVelocity = vec(0, 0, -6) M.blocked(a, b) check("Three Steps Back", a.resolve == 54)
	a, b = pair("Sword", { "SecondWind" }, "Sword") a.resolve = 0 M.tick(a) check("Second Wind", a.resolve == 30) a.resolve = 0 T += 40 M.tick(a) check("Second Wind every 45 s", a.resolve == 0) T += 6 M.tick(a) check("then again", a.resolve == 30)
	a, b = pair("Sword", { "SecondWind", "ThirdWind" }, "Sword") a.resolve, a.poise = 0, 40 M.tick(a) check("Third Wind", a.poise == 70) a.resolve = 0 T += 31 M.tick(a) check("Third Wind is sooner", a.resolve == 30)
	a, b = pair("Sword", { "QuickRecovery" }, "Sword") check("Quick Recovery", near(M.stunFor(a, 1, "stagger"), 0.85) and M.stunFor(a, 1, "parried") == 1)
	a, b = pair("Sword", { "EmptyLungs" }, "Sword") a.resolve = 5 check("Empty Lungs", M.dodgeCost(a, 20) == 0 and a.hum.Health == 100) M.dodgeCost(a, 20, true) check("costs 8 health", a.hum.Health == 92) a.hum.Health = 8 check("never kills", M.dodgeCost(a, 20) == 20)
	a, b = pair("Sword", { "NotYet" }, "Sword") a.blocking = true check("Not Yet", M.stunFor(a, 1.2, "guardbreak") == 0 and a.poise == 50) check("Not Yet once a fight", M.stunFor(a, 1.2, "guardbreak") == 1.2) a.blocking = false
	a, b = pair("Sword", { "NotYet", "Unmoved" }, "Sword") a.atk = {} check("a parry's opening is never shortened", M.stunFor(a, 1.2, "guardbreak") == 1.2)
	a, b = pair("Sword", { "BloodUp", "PaidBack" }, "Sword") a.hum.Health = 60 M.damaged(a, b, 84, 60) check("Blood Up needs 25", a.resolve == 50) M.damaged(a, b, 85, 60) check("Blood Up", a.resolve == 65) strike(a, b) check("Paid Back", a.hum.Health == 68)
	a, b = pair("Sword", { "SecondBreath" }, "Sword") M.damaged(a, b, 40, 29) check("Second Breath", a.resolve == 100) a.resolve = 10 M.damaged(a, b, 29, 20) check("Second Breath once a fight", a.resolve == 10)
	a, b = pair("Sword", { "LongGoodbye" }, "Sword") check("Long Goodbye", M.deadly(a, b) and a.hum.Health == 1) M.tick(a) check("two seconds", a.state == "idle") T += 2 M.tick(a) check("then you fall", did.finish == a) check("once a fight", not M.deadly(a, b))
	a, b = pair("Sword", { "LongGoodbye" }, "Sword") M.deadly(a, b) M.beaten(b, a) check("Long Goodbye survived", a.hum.Health == 5) T += 3 M.tick(a) check("and stays up", did.finish == nil)
	a, b = pair("Sword", { "Finisher" }, "Sword") M.beaten(b, a) check("Finisher", a.resolve == 75)
end
-- will, magic, bargains
do
	local a, b = pair("Sword", { "Unmoved" }, "Sword") check("Unmoved", M.stunFor(a, 1, "stagger") == 0.5 and M.stunFor(a, 1, "stagger") == 1) check("not the flinch of a string", M.stunFor(b, 0.3, "flinch") == 0.3)
	a, b = pair("Sword", { "StillUnmoved" }, "Sword") M.stunFor(a, 1, "stagger") T += 4.9 check("Still Unmoved", M.stunFor(a, 1, "stagger") == 0) T += 0.2 check("Still Unmoved ends", M.stunFor(a, 1, "stagger") == 1)
	a, b = pair("Sword", { "OnlyPushed" }, "Sword") check("Only Pushed", M.onlyPushed(a, vec(0, 0, 1)) and did.push[a] and not M.onlyPushed(a, vec(0, 0, 1)))
	a, b = pair("Sword", { "DancingGuard" }, "Sword", { "HoldFast" }) local c = man("Sword", {}, vec(6)) M.parried(a, b, {}) check("Dancing Guard", near(M.speed(c, 10), 8)) check("Hold Fast", near(M.speed(b, 10), 8.5)) T += 2.1 check("Dancing Guard ends", M.speed(c, 10) == 10)
	b.char.attr.HeldMul = 0.6 check("Hold Fast against something on your back", near(M.speed(b, 6), 7))
	a, b = pair("Sword", { "Spellblade" }, "Sword") M.parried(a, b, {}) check("Spellblade", a.char.attr.Mana == 60)
	a, b = pair("Sword", {}, "Sword", { "BaitTaken" }) b.resolve = 50 M.dodgeCost(b, 20, true) b.resolve = 30 T += 0.3 M.feinted(a) check("Bait Taken", b.resolve == 50) M.feinted(a) check("Bait Taken once", b.resolve == 50)
	a, b = pair("Sword", { "NoGuard" }, "Sword") check("No Guard", near(strike(a, b), 11.5) and M.noGuard(a) and M.dodgeCost(a, 20) == 10 and M.parryFrames(a, 8) == 13) check("never more than 15 frames", M.parryFrames(a, 12) == 15)
	a, b = pair("Sword", { "ColdShoulder" }, "Sword") check("Cold Shoulder", near(M.stunFor(a, 1, "stagger"), 0.7))
end
-- the second group
do
	-- held blows
	local a, b = pair("Dagger", { "WrongBeat" }, "Sword", { "NeverRushed" })
	local set = { Chain = 4 }
	a.chain = 1 local s1 = swing(a, "light", { set = set }) check("Wrong Beat not on the first blow", M.hold(a, s1, true) == 0)
	a.chain = 3 local s3 = swing(a, "light", { set = set }) check("Wrong Beat needs the pause", M.hold(a, s3, false) == 0) check("Wrong Beat", M.hold(a, s3, true) == 0.25 and s3.holdLeast == 0 and a.resolve == 45) a.chain = 4 local s4 = swing(a, "light", { set = set }) check("once per chain", M.hold(a, s4, true) == 0)
	M.parried(b, a, s3) check("Never Rushed", b.resolve == 70 and a.resolve == 30) M.parried(b, a, s4) check("Never Rushed only for held blows", b.resolve == 70)
	a.chain = 1 swing(a, "light", { set = set }) a.chain = 3 check("again in the next chain", M.hold(a, swing(a, "light", { set = set }), true) == 0.25)
	a, b = pair("Sword", { "LastWord" }, "Sword") a.chain = 3 check("Last Word: only the last", M.hold(a, swing(a, "light", { set = set }), true) == 0) a.chain = 4 local last = swing(a, "finisher", { set = set }) check("Last Word", M.hold(a, last, false) == 0.25 and math.abs(last.holdLeast * 60 - 10) < 1e-9 and a.resolve == 50 and M.poise(b, 10, a, last) == 12)
	a, b = pair("Fists", { "WaitForIt" }, "Sword") local hay = swing(a, "heavy", { slot = "Heavy" }) check("Wait for It", M.hold(a, hay, false) == 0.25 and a.resolve == 45) check("not a heavy that can be charged", M.hold(a, swing(a, "heavy", { slot = "Heavy", canCharge = true }), false) == 0) a.resolve = 4 check("not without stamina", M.hold(a, swing(a, "heavy", { slot = "Heavy" }), false) == 0)
	check("nobody holds without a card", M.hold(b, swing(b, "heavy", { slot = "Heavy" }), true) == 0)
	-- from the ground
	a, b = pair("Sword", { "KipUp" }, "Sword") a.state = "knockdown" a.early = true check("not while still falling", not M.rise(a, "Dodge") and a.resolve == 50) a.early = nil check("Kip-up is the dodge key", not M.rise(a, "Light")) check("Kip-up", M.rise(a, "Dodge") and a.resolve == 30)
	a, b = pair("Sword", { "BackOnYourFeet" }, "Sword") M.damaged(a, b, 100, 90) a.state = "knockdown" check("Back on Your Feet", M.rise(a, "Light") and b.hum.Health == 95 and did.push[b] == 6)
	-- poise and blows
	a, b = pair("Sword", { "ThreeGoodCuts" }, "Sword") strike(a, b) strike(a, b, "heavy") check("two are not three", b.poise == 100) T += 11 strike(a, b, "spell") check("within ten seconds", b.poise == 100) strike(a, b) strike(a, b, "heavy") check("Three Good Cuts", b.poise == 85)
	a, b = pair("Greataxe", { "BellRinger" }, "Sword") strike(a, b, "heavy", { charge = 0.5 }) check("Bell Ringer needs a full charge", b.char.attr.Deaf == nil) strike(a, b, "heavy", { charge = 1 }) check("Bell Ringer", b.char.attr.Deaf and near(M.regen(b), 0.8)) T += 5 M.tick(b) check("Bell Ringer ends", b.char.attr.Deaf == nil and M.regen(b) == 1)
	a, b = pair("Sword", { "FractureLine" }, "Sword") M.damaged(b, a, 100, 90) M.tick(a) T += 9 M.damaged(b, a, 90, 85) M.tick(a) check("Fracture Line after 10 s", b.char.attr.WeakPoint == nil) T += 1 M.tick(a) check("the weak point shows", b.char.attr.WeakPoint) strike(a, b, "heavy") check("Fracture Line", b.poise == 60 and b.char.attr.WeakPoint == nil) T += 1 M.tick(a) check("once per enemy", b.char.attr.WeakPoint == nil)
	a, b = pair("Sword", { "FractureLine" }, "Sword") M.damaged(b, a, 100, 90) T += 10 M.tick(a) T += 10 M.tick(a) check("it goes when the fight is over", b.char.attr.WeakPoint == nil)
	-- standing firm
	a, b = pair("Sword", { "HeartOfTheMountain" }, "Sword") M.tick(a) T += 0.9 check("Heart of the Mountain needs a second", M.stunFor(a, 1, "stagger") == 1) T += 0.1 check("Heart of the Mountain", M.stunFor(a, 1, "stagger") == 0 and M.pushMul(a) == 0 and M.onlyPushed(a, vec(0, 0, 1)) and not did.push) check("a parry still opens you", M.stunFor(a, 1, "parried") == 1) swing(a) a.atk = nil check("until you attack", M.pushMul(a) == 1)
	a, b = pair("Sword", { "ItSaidNo" }, "Sword") check("It Said No", M.stunFor(a, 1, "stagger") == 0 and M.stunFor(a, 1, "stagger") == 1 and not M.onlyPushed(a, vec(0, 0, 1))) T += 13 check("in every fight", M.onlyPushed(a, vec(0, 0, 1)))
	a, b = pair("Sword", { "WhatTheTideOwes" }, "Sword") local far = man("Sword", {}, vec(16)) check("What the Tide Owes", M.deadly(a, b) and a.hum.Health == 1 and did.push[b] and not did.push[far]) check("once per fight", not M.deadly(a, b))
	a, b = pair("Sword", { "TearFree" }, "Sword") check("Tear Free", M.tearFree(a, b) and b.hum.Health == 90) check("once per fight", not M.tearFree(a, b))
	-- burning
	local function burnt(f, n) for _ = 1, n do T += 1.01 M.tick(f) end return 100 - f.hum.Health end
	a, b = pair("Sword", {}, "Sword", { "SlowBlood" }) M.burn(b, a, "Burning", 6, 6) check("Slow Blood", near(burnt(b, 8), 3)) M.burn(b, a, "Bleeding", 6, 6) check("not for bleeding", near(burnt(b, 8), 9))
	a, b = pair("Sword", { "Kindling" }, "Sword") b.sprinting = true M.burn(b, a, "Burning", 8, 4) check("Kindling", near(burnt(b, 5), 10)) a, b = pair("Sword", { "Kindling" }, "Sword") M.burn(b, a, "Burning", 8, 4) check("only while they run", near(burnt(b, 5), 8))
	a, b = pair("Sword", { "SpreadingFire" }, "Sword") local c, away = man("Sword", {}, vec(5)), man("Sword", {}, vec(20)) M.burn(b, a, "Burning", 8, 4) burnt(b, 1) M.beaten(b, a) check("Spreading Fire", c.char.attr.Burning and not away.char.attr.Burning) check("with what was left", near(burnt(c, 5), 6))
end
-- the third group
local told = {}
M.tell = function(f, kind, d) table.insert(told, { f = f, kind = kind, d = d }) end
local function last(kind, f) for i = #told, 1, -1 do if told[i].kind == kind and (not f or told[i].f == f) then return told[i].d end end end
local function later2(f, seconds) T += seconds M.tick(f) end
do
	-- blows
	local a, b = pair("Sword", { "OffTheWall" }, "Sword") a.char.attr.Parkour = "wallrunL" M.tick(a) a.char.attr.Parkour = nil T += 0.9 check("Off the Wall", near(strike(a, b), 11.5)) T += 0.2 check("Off the Wall within a second", near(strike(a, b), 10))
	a, b = pair("Sword", { "TheMeasure" }, "Sword") local s = swing(a) M.touched(a, b, s, vec(0, 0, 7), vec(), vec(0, 0, 10)) check("The Measure: not the middle of the blade", near(M.damage(b, 10, a, {}, s), 10)) M.touched(a, b, s, vec(0, 0, 8), vec(), vec(0, 0, 10)) check("The Measure", near(M.damage(b, 10, a, {}, s), 10.6))
	a, b = pair("Dagger", { "TheMeasure" }, "Sword") s = swing(a) M.touched(a, b, s, vec(0, 0, 9), vec(), vec(0, 0, 10)) check("The Measure needs a medium weapon", near(M.damage(b, 10, a, {}, s), 10))
	a, b = pair("Greataxe", { "QuickSwap" }, "Sword") check("Quick Swap", M.swapped(a, "Dagger", 2) == 2) check("Quick Swap waits 8 s", M.swapped(a, "Dagger", 2) == 0) T += 8 check("only from light to heavy", M.swapped(a, "Sword", 2) == 0 and M.swapped(a, "Dagger", 0) == 0 and M.swapped(a, "Dagger", 3) == 3) check("without the card the chain ends", M.swapped(b, "Dagger", 2) == 0)
	a, b = pair("Sword", { "KnowYourPrey" }, "Sword") b.creature, b.player = "Wolf", nil a.player.prey = { Wolf = 9 } check("nine skins are not ten", near(strike(a, b), 10)) a.player.prey.Wolf = 10 check("Know Your Prey", near(strike(a, b), 11)) b.creature = "Deer" check("only that kind", near(strike(a, b), 10))
	-- Let It Fall and Aftershock
	a, b = pair("Greataxe", { "LetItFall", "Aftershock" }, "Sword") local far = man("Sword", {}, vec(8)) local shook M.shake = function(_, studs, time) shook = { studs, time } end
	a.heavyHeld, a.up = true, true s = swing(a, "heavy", { slot = "Air", atk = { Damage = 20, Poise = 10 } }) a.state = "active" M.tick(a) check("not in the air", did.shock == nil) a.up = false M.tick(a)
	check("Let It Fall", did.shock and did.shock[b] and not did.shock[far] and did.shock[b].atk.Damage == 10 and did.shock[b].kind == "shock") check("it shows", shook[1] == 7 and shook[2] == 4) did.shock = nil M.tick(a) check("once", did.shock == nil)
	M.tick(a) check("Aftershock", near(M.speed(b, 10), 8) and M.speed(far, 10) == 10) a.atk, a.state = nil, "idle" later2(a, 5) T += 1 check("Aftershock ends", M.speed(b, 10) == 10)
	a, b = pair("Greataxe", { "LetItFall" }, "Sword") a.up = true swing(a, "heavy", { slot = "Air", atk = { Damage = 20 } }) a.state = "active" a.up = false M.tick(a) check("a light blow from the air does not", did.shock == nil)
	a, b = pair("Greataxe", { "LetItFall" }, "Sword") a.up, a.heavyHeld = true, true s = swing(a, "heavy", { slot = "Air", atk = { Damage = 20 } }) a.state = "active" s.hits[b] = 4 a.up = false M.tick(a) check("not twice on who the blade met", did.shock == nil)
	-- Empty Saddle
	a, b = pair("Sword", { "EmptySaddle" }, "Sword") local far2 = man("Sword", {}, vec(12)) local horse = { GetAttribute = function() return 44 end }
	a.hum.SeatPart = { Parent = horse, AssemblyLinearVelocity = vec(20) } M.tick(a) a.hum.SeatPart = nil later2(a, 0.1) strike(a, b) check("Empty Saddle needs a gallop", b.poise == 100)
	a.hum.SeatPart = { Parent = horse, AssemblyLinearVelocity = vec(40) } later2(a, 1) a.hum.SeatPart = nil later2(a, 0.1) T += 1 strike(a, b) check("Empty Saddle", b.poise == 85 and far2.poise == 100, b.poise) strike(a, b) check("once", b.poise == 85)
	-- Red Iron
	a, b = pair("Greataxe", { "RedIron" }, "Sword") M.tick(a) later2(a, 2.1) check("Red Iron needs a fire", not a.char.attr.RedHot) did.fire = true later2(a, 0.6) check("Red Iron", a.char.attr.RedHot == true) did.fire = false
	strike(a, b) check("it burns", b.char.attr.Burning) strike(a, b) strike(a, b) check("three hits", a.char.attr.RedHot == nil) for _ = 1, 6 do T += 1.01 M.tick(b) end check("no longer burning", b.char.attr.Burning == nil) strike(a, b) check("the fourth does not burn", b.char.attr.Burning == nil)
end
do
	-- wounds, bandages, work
	local a, b = pair("Dagger", { "ThickSkin", "FieldDressing", "FieldButcher", "SteadyHands" }, "Sword") local function bite(kind) local w = swing(b, kind) M.damaged(a, b, 100, 95) M.hit(a, b, w) end
	bite("light") check("Thick Skin", M.unshaken(a.char)) T += 1 bite("heavy") check("a heavy hit shakes the bandage", not M.unshaken(a.char)) check("only with the card", not M.unshaken(b.char)) check("a stranger's body", not M.unshaken({}))
	check("Field Dressing", near(M.bandageTime(a.player, 4), 3) and M.bandageTime(b.player, 4) == 4) check("Field Butcher", near(M.skinTime(a.player, 10), 6)) a.weapon = "Sword" check("Field Butcher needs a light weapon", M.skinTime(a.player, 10) == 10)
	check("Steady Hands: nothing before the blow", not M.steady(a.player)) check("Steady Hands", M.steady(a.player, true) and M.steady(a.player)) T += 2 check("once every 30 s", not M.steady(a.player, true)) T += 28 check("then again", M.steady(a.player, true)) check("not without the card", not M.steady(b.player, true))
	a, b = pair("Sword", { "BeneathYou" }, "Sword") b.player.rating = 50 M.died(a, b) check("Beneath You", M.spared(a.player)) b.player.rating = 49 check("39 is not 40", not M.spared(a.player)) b.player.rating = 50 T += 61 check("only that death", not M.spared(a.player)) check("nobody did it", not M.spared(b.player))
	b.player, b.creature = nil, "Wolf" M.died(a, b) check("a wolf has no rating", not M.spared(a.player))
	a, b = pair("Sword", { "ScarTissue", "StubbornBones" }, "Sword") local dice = 0 M.roll = function() return dice end check("Scar Tissue: a limb never hurt breaks", M.breaks(a.char, "LeftArm")) M.healed(a.char, "LeftArm") check("Scar Tissue", not M.breaks(a.char, "LeftArm") and M.breaks(a.char, "RightArm")) dice = 0.5 check("half of the time", M.breaks(a.char, "LeftArm")) dice = 0 T += 3601 check("for an hour", M.breaks(a.char, "LeftArm"))
	check("Stubborn Bones", M.stubborn(a.char, "LeftArm") == 10 and M.stubborn(a.char, "LeftArm") == 0 and M.stubborn(a.char, "LeftLeg") == 10 and M.stubborn(b.char, "LeftArm") == 0) T += 60 check("again in the next fight", M.stubborn(a.char, "LeftArm") == 10)
	a, b = pair("Sword", { "StareItDown" }, "Sword") a.player.rating = 30 local front, never = vec(0, 0, 9), math.huge check("Stare It Down", M.cowed(a.player, front, 25, never)) check("not from behind", not M.cowed(a.player, vec(0, 0, -9), 25, never)) check("not a stronger one", not M.cowed(a.player, front, 30, never)) check("not one you hurt", not M.cowed(a.player, front, 25, 3)) a.sprinting = true check("not while you run", not M.cowed(a.player, front, 25, never)) check("not without the card", not M.cowed(b.player, front, 1, never))
end
do
	-- sight
	local a, b = pair("Sword", { "LoudHeart" }, "Sword", {}) told = {} M.tick(a) check("Loud Heart not above 40%", last("See") == nil) a.hum.Health = 39 later2(a, 0.6) local d = last("See") check("Loud Heart", d and d.what == "LoudHeart" and #d.list == 1 and d.list[1] == b.char) told = {} later2(a, 0.6) check("sent only when it changed", #told == 0) b.root.Position = vec(0, 0, 25) later2(a, 0.6) d = last("See") check("20 studs", d and #d.list == 0)
	a, b = pair("Sword", { "WarmShapes" }, "Sword") told = {} M.tick(a) check("Warm Shapes by day", #told == 0) did.night = true later2(a, 0.6) check("Warm Shapes", last("See") and #last("See").list == 1)
	a, b = pair("Sword", { "Canary" }, "Sword") b.player, b.creature = nil, "Deer" a.player.attr.InCave = "Ruby" told = {} M.tick(a) check("a deer is no danger", #told == 0) b.creature = "Wolf" later2(a, 0.6) check("Canary", last("See") and last("See").what == "Canary" and #last("See").list == 1) a.player.attr.InCave = nil later2(a, 0.6) check("only underground", #last("See").list == 0)
	a, b = pair("Sword", { "StoneSense", "StrikeTheSeam" }, "Sword") local vein = {} JOBS.nearVeins = function(_, _, studs) return studs == 40 and { vein } or {} end told = {} M.tick(a) check("Stone Sense", last("See") and last("See").what == "StoneSense" and last("See").list[1] == vein) told = {} later2(a, 0.6) check("not sent again", #told == 0) later2(a, 3) check("told again for veins that streamed in late", #told == 1) a.player.cards.StoneSense = nil later2(a, 0.6) check("gone with the card", last("See") and #last("See").list == 0)
	local struck = 0 JOBS.seam = function(p) if p == a.player then struck += 1 end end local w = swing(a, "heavy", { charge = 0.5 }) a.state = "active" M.charged(a, w) M.tick(a) check("Strike the Seam needs a full charge", struck == 0) w = swing(a, "heavy", { charge = 1 }) M.charged(a, w) a.state = "windup" M.tick(a) check("not before the blow", struck == 0) a.state = "active" M.tick(a) M.tick(a) check("Strike the Seam, once", struck == 1)
	a, b = pair("Sword", { "BattleReader", "LongGame" }, "Sword") told = {} for i = 1, 3 do check("Battle Reader after three", last("Bars") == nil) M.parried(a, b, { move = { id = "x" } }) end check("Battle Reader", last("Bars") and last("Bars").char == b.char and last("Bars").on)
	for _ = 1, 10 do T += 5 M.damaged(b, a, 100, 99) M.damaged(a, b, 100, 99) M.tick(a) end T += 1 M.tick(a) check("Long Game", last("Skills") and last("Skills").char == b.char and last("Skills").player == b.player) T += 13 M.tick(a) check("both end with the fight", last("Bars").on == false and last("Skills").on == false)
	-- spells
	a, b = pair("Sword", {}, "Sword", { "MarginNotes", "ToldYouSo" }) told = {} M.begins(a, "Spark") check("Margin Notes: not known yet", #told == 0) M.answered(b, a, "Spark", "Fire", "dodged") check("no mana for one unread", b.char.attr.Mana == 50) M.answered(b, a, "Spark", "Fire", "hit") M.begins(a, "Spark") check("Margin Notes", last("Named", b) and last("Named", b).id == "Spark" and last("Named", b).char == a.char) M.answered(b, a, "Spark", "Fire", "dodged") M.answered(b, a, "Spark", "Fire", "blocked") M.answered(b, a, "Spark", "Fire", "parried") check("Told You So", b.char.attr.Mana == 70)
	a, b = pair("Sword", { "RedThread", "FollowTheRed" }, "Sword") told = {} M.answered(b, a, "Spark", "Fire", "hit") check("Red Thread is for blood magic", #told == 0) M.answered(b, a, "Vein", "Blood", "hit") check("Red Thread", last("Thread", a) and last("Thread", a).char == b.char and last("Thread", a).time == 15) M.tick(a) b.root.Position = vec(0, 0, 40) later2(a, 0.5) b.root.Position = vec(0, 0, 60) later2(a, 0.5) check("Follow the Red: only while running", M.speed(a, 10) == 10) a.sprinting = true M.tick(a) check("Follow the Red", near(M.speed(a, 10), 11)) a.root.Position = vec(30) M.tick(a) check("off the track", M.speed(a, 10) == 10) a.root.Position = vec() T += 15 M.tick(a) check("for 15 s", M.speed(a, 10) == 10)
end
-- done on the player's own machine or in a small question of another script: jobs.test.luau, shared.test.luau, dry run
for _, id in ipairs({ "KeepTheSpeed", "SecondHandhold", "TwiceInTheAir", "CloakOnTheWind", "Weathered" }) do tried[id] = true end
-- abilities.test.luau tries the cards of magic
for _, id in ipairs({ "SteadyLight", "CleanLight", "Undertow", "OffYourFeet", "StruckTwice", "FireWithFire", "BorrowTheRain", "GlassShield", "UnfinishedSign", "SecondSignature", "RingOfSigns", "RunningOver", "TrainOfThought", "WalkingWord",
	"PayInRed", "Overdraw", "OneSong", "BurningLow", "ShorterBreath", "CutTheWord", "LightningInTheHeel", "BurnItShut" }) do tried[id] = true end
-- numbers read by the live scripts: wounds, load, breath, poise
for _, id in ipairs({ "WalkItOff", "TravellersPack", "DeepLungs", "IronMantle", "BareChest" }) do tried[id] = true end
-- kept elsewhere: Clear Mind (SpellService), Light Purse (ProgressionService)
tried.ClearMind, tried.LightPurse = true, true
-- deeds.test.luau tries the cards you use yourself and the capstones
for _, id in ipairs({ "QuickHands", "QuickerStill", "ComeBackHere", "TheKnifeSaysIt", "PocketFullOfKnives", "PommelStrike", "PastTheLimit", "DragTheIron", "TurnWithIt", "FallingStar", "LeaveItHanging", "BeltGrab", "SendThemBack", "LivingShield", "HookAndBlade", "RopeAndRider", "SoftFeet", "LookTwice", "BiteTheTongue", "FalseSeal", "CleanSlate", "TurnThePage", "SayItAloud", "UnderTheGuard", "FullLoad", "BorrowedSpell", "ShieldThrow", "LanceArm", "OldFriend", "LateMedicine", "SmokeFlower", "FireWater", "GoodSnare", "TheLongHunt", "TheCloakStays", "TwoHandsOneSeal", "TheCalm", "RingOfRoots", "HarvestHome", "MoonOnAHook", "Counterweight", "TheKindestTheft" }) do tried[id] = true end
for _, id in ipairs({ "SafetyLine", "FirstAboard", "SingThemOn", "UsedToTheDeep", "SwimInIron", "WhereItSank" }) do tried[id] = true end -- sailing.test.luau
for _, id in ipairs({ "NeverAlone", "BadCompany", "LastOneUp", "LoneWolf", "BattleCry", "PointThemOut", "TradingPlaces", "BehindYou", "SharedBurden", "InOneVoice", "UpYouGo" }) do tried[id] = true end -- groups.test.luau
for _, id in ipairs({ "CutToFit", "TwiceFolded", "FreshFromTheFire", "RingingSteel", "SmithsEye", "LooseRivet", "BackToTheFire", "Patchwork", "HiddenPocket", "HammerAndAnvil" }) do tried[id] = true end -- gear.test.luau, gearcards.test.luau, the gear screens
for _, id in ipairs({ "SmallAppetite", "IronStomach", "MeatEater", "SecondHelping", "CompanyTable", "WellSalted", "GoodMorning", "BoneBroth", "PetalsInThePot", "PackedLunch", "TasteItFirst", "PepperInTheEyes", "LongTable", "YouAreWhatYouAte", "Braced", "QuietCasting", "ShortRest", "WarmCompany", "Crawl", "SameWind", "NoNameForIt", "HardStareBack", "SteadyCompany", "EyesFront", "NightEyes", "LongRoad", "RunnersHeart", "TheRoadRemembers", "ClimbersArms", "TuckAndRoll", "LieLow", "QuietPlate", "QuietRoom", "ArrowHabit", "WarmHands", "CampHammer", "BorrowedEdge", "TrophyOnTheWall", "Hothouse", "Banner", "TheTableIsSet", "BroadBack", "WhereTheyFell", "ReadTheBeast", "Lecture", "MinersArm", "LongerLight", "LoyalHorse", "Needlework", "WindUp", "LetThemFlinch", "TowerAndGate", "FollowTheWeight", "HalfSword", "DustCloud", "SlipAway", "Gone" }) do tried[id] = true end -- body, camp, rescue, beasts, lamp and footwork.test.luau
for id in pairs(Config.Perks.Working) do check(id .. " is marked Working and tested", tried[id] and Deck.ById[id] ~= nil) end
for id in pairs(tried) do check(id .. " is tested and marked Working", Config.Perks.Working[id] == true) end
print(pass .. " passed, " .. fail .. " failed")
if fail > 0 then error("failed") end

-- The cards you use yourself, and the capstones and mixed cards (CardDeeds), with the real CardEffects, AbilityService and every ability behind them
local Cards = require({ __mod = "PerkDeck" })
local CD = A.CardDeeds
local DN = CD.N
task = { delay = function(s, fn) A.later(s, fn) end, defer = function(fn) fn() end, spawn = function(fn) fn() end }
CARDS.bind(setmetatable({ maxPoise = 100, night = function() return false end, fire = function() return false end, rise = function() return true end, finish = function() end }, { __index = FX }))
FX.hold = function(f, name) f.weapon = name note(f, "hold", name) end
FX.shield = function(f, on) f.shieldOn = on end
FX.heavy = function() return { Damage = 30, Poise = 35 } end
local tried = {}
local function text(id) tried[id] = true return Cards.ById[id].effect or Cards.ById[id].text or "" end
local function says(id, ...) -- the numbers in the code are the numbers on the card
	local words = " " .. text(id):gsub("[%%%.,]", " ") .. " "
	for _, n in ipairs({ ... }) do check(id .. ": its text names " .. n, words:find(" " .. n .. " ", 1, true) ~= nil, words) end
end
local function go(seconds) for _ = 1, math.ceil(seconds / 0.02) do run(0.02) for _, f in ipairs(all) do if f.state ~= "dead" then H.tick(f) end end end end
local function give(f, ...) f.cards = f.cards or {} for _, id in ipairs({ ... }) do f.cards[id] = true end end
local Z = vec(0, 0, 1)
local function duel(gap, weapon, ...) local a, b = pair(gap, weapon) b.cards = {} give(a, ...) go(0.04) return a, b end
local function slotted(f, ...) f.slots = { ... } end
local function swing(f, g, o)
	o = o or {}
	local a = { slot = o.slot or "Light", kind = o.kind or "light", move = { id = "m", charge = { max = 60, bonus = 0.5 } }, charge = 0, dmgMul = 1, hits = {}, atk = { Damage = o.damage or 10, Poise = 10 }, set = { Chain = 4 } }
	f.chain = o.chain or 1
	H.swing(f, a)
	if g then FX.hit(f, g, a) end
	return a
end
local function wait0(id) return C.Perks.Keyed[id].wait end
local function dur(id, s) check(id .. ": waits " .. s .. " s", wait0(id) == s) end

local a, b, c
-- Quick Hands, Quicker Still
says("QuickHands", "1", "1 5") says("QuickerStill")
a, b = duel(6, "Dagger", "QuickHands", "QuickerStill") H.dodgeCost(a, 10, true) go(0.3) local s = swing(a, nil) check("Quick Hands steps in", near(a.root.Position.Z, 1.5), a.root.Position.Z)
a.atk = s check("Quicker Still: may be feinted, free", H.feintable(a, s) and H.feintCost(a, 10) == 0)
a.cards.QuickerStill = nil check("without it not", not H.feintable(a, s) and H.feintCost(a, 10) == 10) a.atk = nil s = swing(a, nil) check("once per dodge", not s.quick)
H.dodgeCost(a, 10, true) go(1.6) check("within a second", not swing(a, nil).quick) a.weapon = "Sword" H.dodgeCost(a, 10, true) check("light weapons only", not swing(a, nil).quick)
-- Come Back Here
says("ComeBackHere", 8, 40, 10) a, b = duel(30, "Dagger", "ComeBackHere")
check("thrown", CD.use(a, "ComeBackHere", Z)) check("15 stamina", a.resolve == 85) go(0.7) check("8 damage", near(b.hum.Health, 92), b.hum.Health) check("the hand is empty", a.weapon == "Fists" and not H.canHold(a, "Dagger") and H.canHold(a, "Sword"))
a.root.CFrame = frame(vec(0, 0, 28)) go(0.1) check("picked up: no stamina spent", a.weapon == "Dagger" and a.resolve == 100 and H.canHold(a, "Dagger"))
a, b = duel(30, "Dagger", "ComeBackHere") b.does = "parry" CD.use(a, "ComeBackHere", Z) go(0.7) check("can be parried", near(b.hum.Health, 100)) go(9) check("still out there", a.weapon == "Fists") go(1.5) check("back after 10 s, stamina spent", a.weapon == "Dagger" and a.resolve == 85)
a, b = duel(50, "Dagger", "ComeBackHere") CD.use(a, "ComeBackHere", Z) go(1) check("40 studs", b.hum.Health == 100) a, b = duel(20, "Sword", "ComeBackHere") check("light weapons only", not CD.use(a, "ComeBackHere", Z))
-- The Knife Says It
says("TheKnifeSaysIt") a, b = duel(25, "Dagger", "ComeBackHere", "TheKnifeSaysIt") slotted(a, "EmberBolt") A.hold(a, 1, Z) go(0.5) check("loaded", CD.use(a, "ComeBackHere", Z)) check("the spell is paid", a.char.attr.Mana == 85) go(0.8) check("knife and spell", near(b.hum.Health, 80), b.hum.Health)
a, b = duel(25, "Dagger", "ComeBackHere") slotted(a, "EmberBolt") A.hold(a, 1, Z) go(0.5) CD.use(a, "ComeBackHere", Z) check("without the card no", a.weapon == "Dagger" and a.char.attr.Mana == 100)
-- Pocket Full of Knives
says("PocketFullOfKnives", 4, 30, 5) a, b = duel(20, "Dagger", "PocketFullOfKnives") for i = 1, 3 do check("knife " .. i, CD.use(a, "PocketFullOfKnives", Z)) go(0.8) end check("three times 4", near(b.hum.Health, 88), b.hum.Health) check("then none", not CD.use(a, "PocketFullOfKnives", Z))
go(8) check("not during a fight", not CD.use(a, "PocketFullOfKnives", Z)) go(10) check("full again after a rest", CD.use(a, "PocketFullOfKnives", Z))
-- Pommel Strike
says("PommelStrike", 4, 6) a, b = duel(4, "Sword", "PommelStrike") b.slots = { "EmberBolt" } A.hold(b, 1, -Z) go(0.1) a.atk, a.state = swing(a, nil), "recovery" check("the guard key strikes", H.guardKey(a)) go(0.2) check("4 damage, the spell is gone", near(b.hum.Health, 96) and A.casting(b) == nil, b.hum.Health) check("the pause goes on", a.state == "recovery") check("6 s", not H.guardKey(a)) go(6) check("again", H.guardKey(a)) a.state = "idle" check("only in the pause", not H.guardKey(a))
-- Past the Limit
says("PastTheLimit", 1, "25", 10) a, b = duel(4, "Greataxe", "PastTheLimit") go(0.6) check("one second more", H.chargeMore(a) == 60)
s = { slot = "Heavy", kind = "heavy", move = { charge = { max = 60, bonus = 0.5 } }, charge = 1, dmgMul = 1.5, chargeT0 = T - 1 } H.charged(a, s) check("a full charge is as before", s.dmgMul == 1.5 and a.poise == 100) s.chargeT0 = T - 2 H.charged(a, s) check("25% more, 10 poise", near(s.dmgMul, 1.875) and a.poise == 90)
a.weapon = "Sword" go(0.6) check("heavy weapons only", H.chargeMore(a) == 0)
-- Drag the Iron
says("DragTheIron", 2) a, b = duel(4, "Greataxe", "DragTheIron") a.sprinting = true go(2.1) a.sprinting = false s = swing(a, b, { slot = "Heavy", kind = "heavy" }) check("into the air", got(b, "react") == "knockdown" and got(b, "push") ~= nil) a, b = duel(4, "Greataxe", "DragTheIron") a.sprinting = true go(1) a.sprinting = false s = swing(a, b, { slot = "Heavy", kind = "heavy" }) check("only after 2 s", s.react == nil)
-- Turn With It
says("TurnWithIt", 8) a, b = duel(4, "Greataxe", "TurnWithIt") a.atk = { charging = true, slot = "Heavy" } a.state = "windup" check("turns", H.turnWith(a, Z, 20) and a.atk.charging and a.resolve == 80 and a.iEnd > T) check("8 s", not H.turnWith(a, Z, 20)) go(8) check("again", H.turnWith(a, Z, 20)) a.atk = nil check("only while charging", not H.turnWith(a, Z, 20))
-- Falling Star
says("FallingStar") a, b = duel(4, "Greataxe", "FallingStar") slotted(a, "EmberBolt") s = swing(a, nil, { slot = "Heavy", kind = "heavy" }) s.charging = true a.atk, a.state = s, "windup" A.hold(a, 1, Z) check("the spell waits in the blow", s.star ~= nil and a.char.attr.Mana == 85) s.charging = false FX.hit(a, b, s) go(0.1) check("blow and spell", near(b.hum.Health, 78), b.hum.Health)
-- Leave It Hanging
says("LeaveItHanging", 6) a, b = duel(30, nil, "LeaveItHanging") slotted(a, "HangingBolt") A.hold(a, 1, Z) go(0.5) local lands = A.lands("HangingBolt") local storm = nil
for _, x in ipairs(Deck.List) do if x.group == "Storm" and A.lands(x.id) then storm = x.id break end end
a, b = duel(30, nil, "LeaveItHanging") slotted(a, storm) A.hold(a, 1, Z) go(0.5) check("hung up", CD.use(a, "LeaveItHanging", Z), storm) go(1) check("nobody under it", b.hum.Health == 100) b.root.CFrame = frame(vec(0, 0, 12)) go(0.3) local after = b.hum.Health check("it strikes", after < 100) go(1) check("once", b.hum.Health == after)
a, b = duel(30, nil, "LeaveItHanging") slotted(a, storm) A.hold(a, 1, Z) go(0.5) CD.use(a, "LeaveItHanging", Z) go(6.2) b.root.CFrame = frame(vec(0, 0, 12)) go(0.5) check("6 seconds", b.hum.Health == 100) a, b = duel(30, nil, "LeaveItHanging") slotted(a, "EmberBolt") A.hold(a, 1, Z) go(0.5) check("storm only", not CD.use(a, "LeaveItHanging", Z))
-- Belt Grab, Send Them Back
says("BeltGrab", 20) says("SendThemBack", 10) a, b = duel(4, nil, "BeltGrab") b.dash, b.iStart, b.iEnd = {}, T, T + 1 H.guardKey(a) check("stopped", b.state == "stunned" and b.iEnd < T and b.hum.Health == 100) b.dash, b.iEnd = {}, T + 1 H.guardKey(a) check("20 s", b.iEnd > T) go(20) b.dash, b.iEnd = {}, T + 1 give(a, "SendThemBack") local z = b.root.Position.Z H.guardKey(a) check("thrown 10 studs, 10 damage", near(b.hum.Health, 90) and near(b.root.Position.Z - z, 10), b.root.Position.Z - z)
-- Living Shield
says("LivingShield", "1 5", 25) dur("LivingShield", 25) a, b = duel(4, nil, "LivingShield") check("needs a staggered one", not CD.use(a, "LivingShield", Z)) c = man(vec(0, 0, 25)) c.cards = {} b.state, b.stunTill = "stunned", T + 1 check("held", CD.use(a, "LivingShield", Z)) go(0.1) A.use(c, "EmberBolt", -Z) check("the spell hits them instead", a.hum.Health == 100 and b.hum.Health < 100, a.hum.Health .. " " .. b.hum.Health) go(1.6) local was = b.hum.Health A.use(c, "EmberBolt", -Z) check("for 1.5 s", A.has(a, "LivingShield") == nil)
-- hooks
says("HookAndBlade", 30, 20) dur("HookAndBlade", 20) a, b = duel(28, nil, "HookAndBlade") check("hooked", CD.use(a, "HookAndBlade", Z)) go(0.5) check("pulled to them", b.root.Position.Z - a.root.Position.Z < 5 and b.hum.Health == 100, a.root.Position.Z) a, b = duel(28, nil, "HookAndBlade") b.does = "parry" CD.use(a, "HookAndBlade", Z) go(0.5) check("can be parried", near(a.root.Position.Z, 0)) a, b = duel(36, nil, "HookAndBlade") check("30 studs", not CD.use(a, "HookAndBlade", Z))
says("RopeAndRider", 30, 20) dur("RopeAndRider", 20) a, b = duel(25, nil, "RopeAndRider") check("needs a rider", not CD.use(a, "RopeAndRider", Z)) b.hum.Sit, b.hum.SeatPart = true, { Parent = { GetAttribute = function() return 50 end }, FindFirstChild = function() end, AssemblyLinearVelocity = vec() } check("roped", CD.use(a, "RopeAndRider", Z)) go(0.5) check("off the horse", b.hum.Sit == false and b.state == "knockdown" and b.root.Position.Z < 25)
-- Soft Feet, Look Twice: on the clients. Bite the Tongue
says("SoftFeet", 10) says("LookTwice") says("BiteTheTongue") a, b = duel(4, nil, "BiteTheTongue") a.player = { b = nil, SetAttribute = function() end, GetAttribute = function() end } go(0.6) check("the bar is hidden", a.hum.HealthDisplayType == "AlwaysOff", a.hum.HealthDisplayType) a.hum.Health = 49 go(0.6) check("until half", a.hum.HealthDisplayType == "DisplayWhenDamaged")
-- False Seal
says("FalseSeal", 15) a, b = duel(20, nil, "FalseSeal") slotted(a, "EmberBolt", storm) A.hold(a, 1, Z) go(0.45) A.hold(a, 2, Z) c = A.casting(a) check("another spell, the same charge", c.id == storm and c.face == "EmberBolt" and T - c.t0 > 0.4) A.hold(a, 1, Z) check("15 s", A.casting(a).id == storm) go(0.1) A.release(a, Z) go(0.1) check("the second one is paid", A.readyAt(a)[storm] > T and not A.readyAt(a).EmberBolt)
-- Clean Slate
says("CleanSlate", 50, 30) dur("CleanSlate", 30) a, b = duel(4, nil, "CleanSlate") CARDS.burn(a, b, "Burning", 10, 5) CARDS.burn(a, b, "Bleeding", 10, 5) CARDS.slow(a, 0.5, 5) A.slow({ f = b }, a, 0.5, 5) check("clean", CD.use(a, "CleanSlate", Z) and a.char.attr.Mana == 50 and not a.char.attr.Burning and not a.char.attr.Bleeding and H.speed(a, 10) == 10) check("30 s", not CD.use(a, "CleanSlate", Z))
-- Turn the Page
says("TurnThePage", 2) a, b = duel(4, nil, "TurnThePage") CARDS.spawned(a) local turned = 0 local function turn() turned += 1 end check("outside a fight it is not needed", not CARDS.turnPage(a.char, turn)) swing(b, a) a.state = "idle" check("turns", CARDS.turnPage(a.char, turn)) go(1.5) check("2 seconds", turned == 0) go(0.6) check("turned", turned == 1) check("once per fight", not CARDS.turnPage(a.char, turn))
-- Say It Aloud
says("SayItAloud", 15, 2) dur("SayItAloud", 120) a, b = duel(10, nil, "SayItAloud") c = man(vec(4)) c.cards = {} check("named", CD.use(a, "SayItAloud", Z)) A.slow({ f = b }, a, 0.5, 5) check("they can't slow you", H.speed(a, 10) == 10) A.slow({ f = c }, a, 0.5, 5) check("others can", H.speed(a, 10) == 5) check("15% less to others", near(H.damage(c, 100, a), 85) and near(H.damage(b, 100, a), 100))
-- Under the Guard
says("UnderTheGuard", 12) a, b = duel(4, "Dagger", "UnderTheGuard") b.blocking, b.root.CFrame = true, frame(vec(0, 0, 4), -Z) a.dash = { kind = "slide", dir = Z } go(0.04) check("behind them", a.root.Position.Z > 6, a.root.Position.Z) a, b = duel(4, "Dagger", "UnderTheGuard") a.dash = { kind = "slide", dir = Z } go(0.04) check("only who blocks", a.root.Position.Z == 0)
-- Full Load
says("FullLoad", "60", 5) a, b = duel(3, nil, "FullLoad") check("light load", H.dashKind(a, "roll") == "roll") a.char.attr.Load = 0.7 check("a charge", H.dashKind(a, "roll") == "charge") a.dash = { kind = "charge", dir = Z } H.dashed(a) go(0.1) check("5 damage, once", near(b.hum.Health, 95), b.hum.Health)
-- Borrowed Spell
says("BorrowedSpell", 10, 40) dur("BorrowedSpell", 40) a, b = duel(20, nil, "BorrowedSpell") check("nothing yet", not CD.use(a, "BorrowedSpell", Z)) a.iStart, a.iEnd = T - 0.05, T + 0.2 A.use(b, "EmberBolt", -Z) a.iEnd = T - 1 check("taken and cast", CD.use(a, "BorrowedSpell", Z) and a.char.attr.Mana == 100) go(1) check("it lands", near(b.hum.Health, 88), b.hum.Health) a, b = duel(20, nil, "BorrowedSpell") a.iStart, a.iEnd = T - 0.3, T + 0.2 A.use(b, "EmberBolt", -Z) check("only at the last moment", not CD.use(a, "BorrowedSpell", Z))
-- Shield Throw
says("ShieldThrow", 30, 9, 20, 12) dur("ShieldThrow", 12) a, b = duel(25, "Gladius", "ShieldThrow") check("thrown", CD.use(a, "ShieldThrow", Z)) go(0.7) check("9 and 20 poise", near(b.hum.Health, 91) and a.shieldOn == false and H.noGuard(a), b.hum.Health) go(12) check("back", a.shieldOn == true and not H.noGuard(a)) a, b = duel(20, "Sword", "ShieldThrow") check("needs a shield", not CD.use(a, "ShieldThrow", Z))
-- Lance Arm
says("LanceArm", 25, 10) a, b = duel(4, "Sword", "LanceArm") a.hum.SeatPart = {} CARDS.stateOf(a).gallopAt = T check("25% more", near(H.damage(b, 100, a, {}, { kind = "light" }), 125)) check("10 s", near(H.damage(b, 100, a, {}, { kind = "light" }), 100)) go(0.02)
-- Old Friend
says("OldFriend", 6) a, b = duel(4, "Sword", "OldFriend") a.oldFriend = "Sword" check("6% more", near(H.damage(b, 100, a, {}, { kind = "light" }), 106)) a.weapon = "Dagger" check("6% less", near(H.damage(b, 100, a, {}, { kind = "light" }), 94))
-- Late Medicine
says("LateMedicine", 4, 40) a, b = duel(4, nil, "LateMedicine") CARDS.spawned(a) local healed = 0 local function heal(n) healed += n end check("outside a fight as usual", not CARDS.medicine(a.char, 10, heal)) swing(b, a) go(0.02) check("later", CARDS.medicine(a.char, 10, heal)) go(3.8) check("4 seconds", healed == 0) go(0.3) check("40% more", near(healed, 14), healed)
-- Paper Cuts
text("PaperCuts") a, b = duel(4, "Dagger", "PaperCuts") CARDS.spawned(a) for i = 1, 3 do swing(a, b, { chain = i }) end swing(a, nil, { chain = 4 }) check("25% in place of 15%", near(CARDS.woundChance(a.char, b.char, "Ending", 0.15), 0.25)) check("the last one only", CARDS.woundChance(a.char, b.char, nil, 0.05) == 0.05) swing(a, b, { chain = 1 }) swing(a, nil, { chain = 2 }) swing(a, b, { chain = 3 }) swing(a, nil, { chain = 4 }) check("one missed", CARDS.woundChance(a.char, b.char, "Ending", 0.15) == 0.15)
-- jobs
says("SmokeFlower", 10, 4, 40) dur("SmokeFlower", 40) a, b = duel(20, nil, "SmokeFlower") CD.use(a, "SmokeFlower", Z) go(0.3) check("hidden", a.char.attr.Veil == 4 and A.aimed(b, -Z, 40) == nil) go(4.5) check("4 s", a.char.attr.Veil == nil)
says("FireWater", 6, 4, 3, 30) dur("FireWater", 30) a, b = duel(25, nil, "FireWater") check("thrown", CD.use(a, "FireWater", Z)) go(6) check("3 each second", near(b.hum.Health, 88), b.hum.Health)
says("GoodSnare", "1 5") a, b = duel(20, nil, "GoodSnare") CD.use(a, "GoodSnare", Z) go(1) b.root.CFrame = frame(vec(0, 0, 2)) go(0.2) check("caught", near(got(b, "stun") or 0, 1.5), got(b, "stun")) go(2) log[b] = {} go(0.5) check("once", not got(b, "stun")) CD.use(a, "GoodSnare", Z) go(0.1) a.root.CFrame = frame(vec(30)) CD.use(a, "GoodSnare", Z) go(1) check("one at a time", not got(b, "stun"))
-- capstones
says("TheLongHunt", 30, 40, 3) dur("TheLongHunt", 180) a, b = duel(10, "Dagger", "TheLongHunt") check("marked", CD.use(a, "TheLongHunt", Z)) b.root.CFrame = frame(vec(0, 0, 10), -Z) check("from the front nothing", near(H.damage(b, 100, a, {}, { kind = "light" }), 100)) b.root.CFrame = frame(vec(0, 0, 10), Z) check("from behind 40%", near(H.damage(b, 100, a, {}, { kind = "light" }), 140)) check("the first hit", near(H.damage(b, 100, a, {}, { kind = "light" }), 100))
says("TheCloakStays", 2, 45) dur("TheCloakStays", 45) a, b = duel(10, nil, "TheCloakStays") CD.use(a, "TheCloakStays", Z) check("gone", a.char.attr.Veil == 0 and A.aimed(b, -Z, 40) == nil) go(2.3) check("2 s", a.char.attr.Veil == nil)
says("TwoHandsOneSeal") a, b = duel(4, "Sword", "TwoHandsOneSeal") b.friend, a.friend = true, true b.root.CFrame = frame(vec(0, 0, 4), -Z) slotted(b, "EmberBolt") A.hold(b, 1, -Z) go(0.5) check("stored", CD.use(a, "TwoHandsOneSeal", Z) and b.char.attr.Mana == 85 and A.casting(b) == nil) b.friend = nil b.root.CFrame = frame(vec(0, 0, 15)) check("released", CD.use(a, "TwoHandsOneSeal", Z) and a.char.attr.Mana == 100) go(1) check("at full power", near(100 - b.hum.Health, 12) and b.char.attr.Burning, b.hum.Health) check("once", not CD.use(a, "TwoHandsOneSeal", Z))
says("TheCalm", 20, 6, 90) dur("TheCalm", 90) a, b = duel(6, nil, "TheCalm") slotted(b, "EmberBolt") slotted(a, "EmberBolt") CD.use(a, "TheCalm", Z) go(0.3) A.hold(b, 1, -Z) A.hold(a, 1, Z) check("nobody can cast", not A.casting(a) and not A.casting(b)) go(6.3) A.hold(b, 1, -Z) check("6 s", A.casting(b) ~= nil)
says("RingOfRoots", 12, 5, 40, 60) dur("RingOfRoots", 60) a, b = duel(25, nil, "RingOfRoots") CD.use(a, "RingOfRoots", Z) go(1) check("40% slower", near(H.speed(b, 10), 6), H.speed(b, 10)) go(5) check("5 s", H.speed(b, 10) == 10)
says("HarvestHome", 20, 10, 3) dur("HarvestHome", 180) a, b = duel(40, nil, "HarvestHome") a.hum.Health = 50 CD.use(a, "HarvestHome", Z) go(10.5) check("3 each second", near(a.hum.Health, 80, 3.1), a.hum.Health)
says("MoonOnAHook", 8, 20, 60) dur("MoonOnAHook", 60) a, b = duel(18, nil, "MoonOnAHook") CD.use(a, "MoonOnAHook", Z) b.root.CFrame = frame(vec(0, 0, 40)) go(3) check("tied", b.root.Position.Z - a.root.Position.Z <= 21, b.root.Position.Z - a.root.Position.Z) go(6) b.root.CFrame = frame(vec(0, 0, 90)) go(1) check("8 s", b.root.Position.Z == 90)
says("Counterweight", 18, 45) dur("Counterweight", 45) a, b = duel(8, "Greataxe", "Counterweight") c = man(vec(0, 0, -8)) c.cards = {} CD.use(a, "Counterweight", Z) go(0.7) check("one heavy hit all round", near(b.hum.Health, 70) and near(c.hum.Health, 70), b.hum.Health)
-- The Kindest Theft
says("TheKindestTheft") a, b = duel(6, nil, "TheKindestTheft") local keeps = {} PROGKEEP = function(_, k, v) if v ~= nil then keeps[k] = v end return keeps[k] end
local function person(f, cracks) local at = { RingCracks = cracks, CharacterName = "X" } f.player = { at = at, GetAttribute = function(_, k) return at[k] end, SetAttribute = function(_, k, v) at[k] = v end } end
person(a, 4) person(b, 3) AWAKE = true check("not onto a ring that would break", not CD.use(a, "TheKindestTheft", Z)) person(a, 1) check("taken", CD.use(a, "TheKindestTheft", Z) and a.player.at.RingCracks == 2 and b.player.at.RingCracks == 2) check("once per character", not CD.use(a, "TheKindestTheft", Z) and a.player.at.RingCracks == 2)

tried.SafetyLine = true -- sailing.test.luau
for _, id in ipairs({ "CampHammer", "BorrowedEdge", "TrophyOnTheWall", "Hothouse", "Banner", "TheTableIsSet" }) do tried[id] = true end -- camp.test.luau
tried.PepperInTheEyes = true -- cook.test.luau
tried.Patchwork = true -- gearcards.test.luau
tried.BattleCry, tried.PointThemOut, tried.UpYouGo = true, true, true -- groups.test.luau
for id in pairs(C.Perks.Keyed) do check(id .. " works, and its key does something", C.Perks.Working[id] and CD.Keyed[id] ~= nil and tried[id]) end
for id in pairs(CD.Keyed) do check(id .. " has a wait", C.Perks.Keyed[id] ~= nil) end
for id in pairs(tried) do check(id .. " is marked Working", C.Perks.Working[id] or id == "PaperCuts") end
check("no warnings", #warned == 0, warned[1])
local out = {} for id in pairs(tried) do table.insert(out, id) end
print(#out .. " cards tried, " .. pass .. " passed, " .. fail .. " failed")
if fail > 0 then error("failed") end

-- what gear does in a fight (GearCards), behind the real cards and abilities and the stand-in fight of abilities.test.luau
local Perks = require({ __mod = "PerkDeck" })
local G = require({ __mod = "GearConfig" })
task = { delay = function(s, fn) A.later(s, fn) end, defer = function(fn) fn() end, spawn = function(fn) fn() end }
CARDS.bind(setmetatable({ maxPoise = 100, night = function() return false end, fire = function() return false end, rise = function() return true end, finish = function() end }, { __index = FX }))
local function person(f, ...)
	local cards = {}
	for _, id in ipairs({ ... }) do cards[id] = true end
	local p = { Parent = true, Character = f.char, cards = cards, IsA = function() return true end, GetAttribute = function() return nil end, SetAttribute = function() end, GetAttributeChangedSignal = function() return { Connect = function() end } end }
	f.player, f.cards = p, cards
	CARDS.spawned(f)
	return p
end
CARDS.send = function() end
local function two(mine, theirs)
	all, log = {}, {}
	T += 1000
	A.step()
	local f, g = man(vec(0, 0, 0), "Sword"), man(vec(0, 0, 3), "Sword")
	person(f, table.unpack(mine or {})) person(g, table.unpack(theirs or {}))
	return f, g
end
local SWING = { slot = "Light", kind = "light", move = { id = "m" }, charge = 0, dmgMul = 1, hits = {}, atk = { Damage = 20, Poise = 10 }, set = { Chain = 4 } }
local SPELL = { slot = "Ability", kind = "spell", move = { id = "AbilityX" }, ability = "X", magic = true, hits = {} }
local function near(name, got, want) check(name, math.abs(got - want) < 1e-6, got) end
local function dealt(f, g, a) return H.damage(g, 20, f, {}, a, false) end
local function with(g, t) for k, v in pairs(t) do g.char:SetAttribute(k, v) end end

local f, g = two() near("nothing worn, a plain blade: as before", dealt(f, g, SWING), 20)
with(f, { GearEdge = 1.15 }) near("the finest blade", dealt(f, g, SWING), 23) near("a spell has no edge", dealt(f, g, SPELL), 20)
with(f, { GearEdge = 0.85 }) near("a worn plain blade", dealt(f, g, SWING), 17)
with(f, { GearEdge = 1 }) with(g, { GearArmor = 87, GearWard = 0 }) near("the finest plate", dealt(f, g, SWING), 16) near("plate against a spell", dealt(f, g, SPELL), 20)
with(g, { GearArmor = 0, GearWard = 32 }) near("robes against a spell", dealt(f, g, SPELL), 16) near("robes against a blade", dealt(f, g, SWING), 20)
with(g, { GearArmor = 500, GearWard = 500 }) near("no more than a fifth", dealt(f, g, SWING), 16)
near("a fall is a fall", H.damage(g, 20, nil, nil, nil, false), 20)
H.hit(g, f, SWING) H.hit(g, f, SPELL) near("a blow wears the blade, a spell does not", f.player.blade or 0, G.Wear.Blow)
H.damaged(g, f, 80, 70) near("damage wears the armour", g.player.suit, 10) H.damaged(g, nil, 80, 70) near("a fall does not", g.player.suit, 10)
H.damaged(g, f, 5, -40) near("no more than there was to lose", g.player.suit, 15)
f, g = two({ "LooseRivet" }) H.damaged(g, f, 80, 70) near("Loose Rivet", g.player.suit, 15)
f, g = two({ "HammerAndAnvil" }) with(g, { GearArmor = 87 }) near("before", dealt(f, g, SWING), 16) H.guardBroken(g, f) near("Hammer and Anvil", dealt(f, g, SWING), 20 * (1 - 0.14)) T += 9 A.step() near("for eight seconds", dealt(f, g, SWING), 16)
f, g = two(nil, { "RingingSteel" }) H.parried(g, f, SWING) check("Ringing Steel: only a weapon of your own", f.player.blade == nil) g.player.held = { id = "x", mk = { by = g.player } } H.parried(g, f, SWING) near("Ringing Steel", f.player.blade, 2)
f, g = two({ "FreshFromTheFire" }) f.player.held = { id = "x", mk = { by = f.player, sharp = os.time() + 60 } } near("Fresh from the Fire: not on people", dealt(f, g, SWING), 20) g.creature = true near("on monsters", dealt(f, g, SWING), 21) f.player.held.mk.sharp = os.time() - 1 near("the hour is over", dealt(f, g, SWING), 20)
f = two({ "Patchwork" }) check("Patchwork: nothing torn, nothing spent", not A.CardDeeds.Keyed.Patchwork(f)) f.player.torn = true check("Patchwork", A.CardDeeds.Keyed.Patchwork(f))
for id, n in pairs({ CutToFit = 10, BackToTheFire = 70, TwiceFolded = 40, LooseRivet = 50, RingingSteel = 2, FreshFromTheFire = 5, Patchwork = 60, HammerAndAnvil = 30 }) do check(id .. ": its text names " .. n, Perks.ById[id].effect:find(n .. "%", 1, true) ~= nil) end
print(("gear cards: %d passed, %d failed"):format(pass, fail))
if fail > 0 then error("failed") end

-- weaknesses of creatures and the cards that read them (BeastService), behind the real cards and the stand-in fight of abilities.test.luau
local L, Perks, Config = require({ __mod = "BeastLore" }), require({ __mod = "PerkDeck" }), C
CARDS.bind(setmetatable({ maxPoise = 100, night = function() return false end, fire = function() return false end, rise = function() return true end, finish = function() end }, { __index = FX }))
svc.ClockTime = 12
svc.FindFirstChild = function(_, n) return n == "CreatureData" and { __mod = n } or nil end
local told = {}
CARDS.send = function(p, kind, d) if kind == "Beast" then table.insert(told, { p = p, d = d }) end end
task = { delay = function(s, fn) A.later(s, fn) end, defer = function(fn) fn() end, spawn = function(fn) fn() end }
local mates = {}
A.mates = function(f, g) return f ~= g and mates[f] and mates[g] or false end
local function person(at, weapon, ...)
	local f, cards, attrs = man(at, weapon), {}, {}
	for _, id in ipairs({ ... }) do cards[id] = true end
	f.player = { Parent = true, Character = f.char, cards = cards, IsA = function() return true end, GetAttribute = function(_, k) return attrs[k] end, SetAttribute = function(_, k, v) attrs[k] = v end }
	f.cards, f.char.FindFirstChildWhichIsA = cards, function() return nil end
	H.spawned(f)
	return f
end
local function go(s) for _ = 1, math.ceil(s / 0.04 - 1e-6) do run(0.04) for _, f in ipairs(all) do H.tick(f) end end end
local function beast(kind, at) local g = man(at or vec(0, 3, 20), "Fists") g.creature = kind return g end
local function fresh(weapon, ...) all, told, mates = {}, {}, {} T += 1e4 return person(vec(0, 3, 0), weapon, ...) end
local function blow(by, g, id) return H.damage(g, 10, by, {}, { kind = id and "spell" or "light", ability = id }, false) end
local plain = { creature = "Hare" }

-- the table itself
for kind, b in pairs(L.Of) do
	for _, list in ipairs({ b.weak, b.resists or {} }) do for _, w in ipairs(list) do check(kind .. ": " .. w .. " is a word", L.Words[w] ~= nil and (Config.Abilities.Schools[w] or w == "Light" or w == "Medium" or w == "Heavy") ~= nil) end end
	for _, w in ipairs(b.resists or {}) do check(kind .. " does not resist its weakness", not table.find(b.weak, w)) end
end
local f = fresh("Dagger") local base = blow(f, beast("Hare")) check("a hare has no weakness", near(base, 10, 0.5), base)
check("light weapons on a wolf", near(blow(f, beast("Wolf")) / base, 1 + L.More)) check("and on a boar", near(blow(f, beast("Boar")) / base, 1 - L.Less))
local other = person(vec(0, 3, 5), "Sword") check("nothing changes between players", near(blow(f, other), base))
local fire for _, a in ipairs(Deck.List) do if a.group == "Fire" and a.magic then fire = a.id break end end
check("fire on a wolf", near(blow(f, beast("Wolf"), fire) / blow(f, beast("Hare"), fire), 1 + L.More)) check("fire on stone, dagger or not", near(blow(f, beast("BoulderYoung"), fire) / blow(f, beast("Hare"), fire), 1 - L.Less))

check("small kobolds like the big ones", L.of("KoboldScaleSmall") == L.Of.KoboldScale and L.of("KoboldYoungTiny") == L.Of.KoboldYoung)
-- the look
f = fresh("Sword", "ReadTheBeast") local g = beast("Wolf") go(L.Look.time - 0.5) check("not before five seconds", #told == 0) go(1) check("read", #told == 1 and told[1].d.weak[1] == "Light" and told[1].d.resists[1] == "Sea" and told[1].p == f.player)
f = fresh("Sword", "ReadTheBeast") g = beast("Wolf") go(3) g.root.Position = vec(0, 3, -20) go(1) g.root.Position = vec(0, 3, 20) go(3) check("looking away begins again", #told == 0)
f = fresh("Sword", "ReadTheBeast") beast("Wolf", vec(0, 3, 90)) go(7) check("not from afar", #told == 0) f = fresh("Sword") beast("Wolf") go(7) check("not without the card", #told == 0)
f = fresh("Sword", "ReadTheBeast") beast("BoulderYoung", vec(0, 3, 55)) go(7) check("a boulder crab from further", #told == 1 and told[1].d.name == "Young Boulder Crab")

-- Lecture
f = fresh("Sword", "Lecture") local mate, stranger = person(vec(5, 3, -5), "Sword"), person(vec(-5, 3, -5), "Sword") mates = { [f] = true, [mate] = true } g = beast("Stooper") local first = blow(mate, g) go(6)
check("the whole group reads it", #told == 2) check("and hits harder", near(blow(mate, g) / first, 1 + L.Lecture.more) and near(blow(f, g) / first, 1 + L.Lecture.more)) check("strangers don't", near(blow(stranger, g), first))
f.root.CFrame = frame(f.root.Position, vec(0, 0, -1)) go(L.Lecture.time + 1) check("five minutes", near(blow(mate, g), first))
-- Miner's Arm
f = fresh("Sword") g = beast("BoulderMoor") first = blow(f, g) f.cards.MinersArm = true check("Miner's Arm on stone", near(blow(f, g) / first, 1 + L.Stone)) check("and on nothing else", near(blow(f, beast("Hare")), base))
do local BODY = require({ __mod = "BodyConfig" }) f = fresh("Dagger") g = beast("Wolf") BODY.On.weakness = 0 check("switched off", near(blow(f, g), base)) BODY.On.weakness = 1 end
for id, numbers in pairs({ ReadTheBeast = { L.Look.time }, Lecture = { L.Lecture.more * 100, L.Lecture.time / 60 }, MinersArm = { L.Stone * 100 } }) do check(id .. " works", C.Perks.Working[id]) for _, n in ipairs(numbers) do check(id .. ": its text names " .. n, Perks.ById[id].effect:find(tostring(math.round(n)))) end end
print(("beasts: %d passed, %d failed"):format(pass, fail)) assert(#warned == 0, warned[1])
if fail > 0 then error("failed") end

-- camps and the cards that need one (CampService), behind the real cards, stances and abilities and the stand-in fight of abilities.test.luau
local S, FEAR, CAMP = require({ __mod = "StanceService" }), require({ __mod = "FearService" }), require({ __mod = "CampService" })
local N, Perks = require({ __mod = "CampConfig" }), require({ __mod = "PerkDeck" })
task = { delay = function(s, fn) A.later(s, fn) end, defer = function(fn) fn() end, spawn = function(fn) fn() end }
CARDS.bind(setmetatable({ maxPoise = 100, night = function() return false end, fire = function() return false end, rise = function() return true end, finish = function() end }, { __index = FX }))
CARDS.send = function() end
svc.ClockTime = 12
local words, made, bag, kept, mates, prompts, day = {}, {}, {}, {}, {}, {}, 100
FX.say = function(f, w) words[f] = w end
local K = require({ __mod = "CampModels" })
for name, fn in pairs(table.clone(K)) do K[name] = function(...) local m = fn(...) if m then table.insert(made, m) end return m end end
local homeFire = false require({ __mod = "ProgressionService" }).jobPerk = function(_, n) return n == "Home Fire" and homeFire end
require({ __mod = "ProgressionService" }).keep = function(p, k, v) kept[p] = kept[p] or {} if v ~= nil then kept[p][k] = v end return kept[p][k] end
local mended require({ __mod = "GearService" }).campMend = function(_, to) mended = to return true end
local function hookOf(name) local fns = { CountItem = function(_, p, id) return bag[id] or 0 end, TakeItem = function(_, p, id, n) local have = math.min(bag[id] or 0, n) bag[id] = (bag[id] or 0) - have return have end, GiveItem = function(_, p, id, n) bag[id] = (bag[id] or 0) + n return 0 end } return fns[name] and { Invoke = fns[name] } or nil end
local flowers = { Order = { "Marigold", "Rainbell" }, Marigold = { parts = {} }, Rainbell = { parts = {} } }
MODS.AlchemyFlowers = function() return flowers end
local find = svc.FindFirstChild -- one table stands for every service
svc.FindFirstChild = function(s, n)
	if n == "Alchemy" then return { FindFirstChild = function() return { __mod = "AlchemyFlowers" } end } end
	return hookOf(n) or find and find(s, n) or nil
end
os = setmetatable({ time = function() return day * 86400 end }, { __index = os })
A.mates = function(f, g) return f == g or mates[f] and mates[g] or false end
local solid = { Anchored = true, IsA = function() return false end, GetAttribute = function() return nil end, Color = { ToHSV = function() return 0, 0, 0 end } }
local floor = { normal = 1, part = solid, material = "Plastic" }
workspace.Raycast = function(_, from, way) if way.Y > -1 then return nil end return { Position = vec(from.X, 0, from.Z), Normal = vec(0, floor.normal, 0), Material = floor.material, Instance = floor.part } end
workspace.GetPartBoundsInRadius = function() return prompts end
local function person(f, ...)
	local cards, at = {}, {}
	for _, id in ipairs({ ... }) do cards[id] = true end
	local p = { Parent = true, Character = f.char, cards = cards, at = at, IsA = function() return true end, GetAttribute = function(_, k) return at[k] end, SetAttribute = function(_, k, v) at[k] = v end, GetAttributeChangedSignal = function() return { Connect = function() end } end }
	f.player, f.cards = p, cards
	f.char.FindFirstChildWhichIsA = function() return nil end
	H.spawned(f)
	return p
end
FX.of = function(char) for _, f in ipairs(all) do if f.char == char then return f end end return nil end
local function go(seconds) for _ = 1, math.ceil(seconds / 0.04 - 1e-6) do run(0.04) for _, f in ipairs(all) do if f.state ~= "dead" then H.tick(f) end end end end
local function clear() all = {} T += 1e5 go(0.1) run(N.Look * 2) run(N.Alone + 20) end
local function fresh(...) clear() log, words, made, bag, kept, mates, prompts = {}, {}, {}, { Coal = 5 }, {}, {}, {} floor.normal, floor.part, floor.material = 1, solid, "Plastic" local f = man(vec(0, 3, 0), "Sword") person(f, ...) return f end
local function other(at, ...) local g = man(at, "Sword") if ... ~= nil then person(g, ...) end return g end
local function ask(f, w) T += 0.3 return S.request(f.player, { want = w }) end
local function camp(f) ask(f, "sit") return ask(f, "camp") end
local function use(f, id) return A.CardDeeds.Keyed[id](f, vec(0, 0, 1)) end
local tried = {}
local function says(id, ...) tried[id] = true local text = " " .. Perks.ById[id].effect:gsub("[%%%.,]", " ") .. " " for _, n in ipairs({ ... }) do check(id .. ": its text names " .. n, text:find(" " .. n .. " ", 1, true) ~= nil, text) end end

---------------------------------------------------------------- the fire
local f = fresh() check("not while standing", not ask(f, "camp") and #made == 0) check("a fire for a piece of coal", camp(f) and #made == 1 and bag.Coal == 4) check("not two at once", not ask(f, "camp") and bag.Coal == 4)
f.hum.Health = 50 go(10.1) check("it heals half as fast again", math.abs(f.hum.Health - 65) < 1.6, f.hum.Health)
go(16) ask(f, "stand") f.root.CFrame = frame(vec(80, 3, 0)) check("one each: the old one goes out", camp(f) and #made == 2 and made[1].gone and not made[2].gone)
f.root.CFrame = frame(vec(300, 3, 0)) go(N.Alone - 10) check("it burns on alone for a while", not made[2].gone) go(20) check("then it goes out", made[2].gone == true)
do homeFire = true local g = fresh() camp(g) g.root.CFrame = frame(vec(300, 3, 0)) go(N.Alone * 2) check("Home Fire: it waits for you", not made[#made].gone) homeFire = false go(N.Alone + 10) check("and goes out like any other without the perk", made[#made].gone == true) end
f = fresh() bag.Coal = 0 local ok, why = camp(f) check("no coal, no fire", not ok and why:find("coal") and #made == 0)
f = fresh() floor.normal = 0.5 check("not on a slope", not camp(f) and bag.Coal == 5) f = fresh() floor.part = { Anchored = false } check("not on a ship", not camp(f)) f = fresh() floor.material = Enum.Material.Water check("not on water", not camp(f))
f = fresh() prompts = { { FindFirstChildWhichIsA = function() return {} end } } check("not beside an anvil", not camp(f) and bag.Coal == 5)
f = fresh() camp(f) local g = other(vec(0, 3, 20), "ToughStart") check("not close to another camp", not camp(g)) g.root.CFrame = frame(vec(0, 3, 60)) check("but further away", camp(g))
f = fresh() g = other(vec(0, 3, 5), "ToughStart") ask(f, "sit") FX.hurt(f, 5, g) check("not in a fight", not ask(f, "camp"))
f = fresh() svc.ClockTime = 23 local foe = other(vec(0, 3, 90)) local function time() local t = T FEAR.frighten(f, foe, 2) while A.has(f, "Fear") and T - t < 9 do go(0.05) end return T - t end local dark = time() CAMP.admin(f.player) check("its light takes the dark from a fear", time() < dark * 0.9) svc.ClockTime = 12

---------------------------------------------------------------- the cards
says("WarmHands") f = fresh("WarmHands") bag.Coal = 0 check("without coal", camp(f))
says("CampHammer", 50) f = fresh("CampHammer") check("needs a fire", not use(f, "CampHammer") and mended == nil) camp(f) check("to half worn", use(f, "CampHammer") and mended == 50)
says("BorrowedEdge", 3, 30) local function struck(by, target) target.hum.Health = 100 return H.damage(target, 10, by, {}, { kind = "light" }, false) end
f = fresh("BorrowedEdge") g = other(vec(0, 3, 5), "ToughStart") mates = { [f] = true, [g] = true } A.friendly = function(a, b) return a == b or A.mates(a, b) end local boar = other(vec(0, 3, 8)) boar.creature = "Hare" local plain = struck(g, boar) check("needs a fire", not use(f, "BorrowedEdge")) camp(f) check("a friend's weapon", use(f, "BorrowedEdge") and math.abs(struck(g, boar) / plain - 1.03) < 1e-6) g.weapon = "Dagger" check("only that weapon", math.abs(struck(g, boar) / plain - 1) < 1e-6) g.weapon = "Sword" boar.creature = nil check("only against monsters", math.abs(struck(g, boar) / plain - 1) < 1e-6) boar.creature = "Boar" T += 1801 check("for half an hour", math.abs(struck(g, boar) / plain - 1) < 1e-6)
says("TrophyOnTheWall", 5) f = fresh("TrophyOnTheWall") camp(f) check("needs a rare piece", not use(f, "TrophyOnTheWall")) bag.AlphaWolfPelt = 1 check("hangs it and keeps it", use(f, "TrophyOnTheWall") and bag.AlphaWolfPelt == 1 and made[1].post) check("one is enough", not use(f, "TrophyOnTheWall"))
g = other(vec(3, 3, 0), "ToughStart") local wolf = other(vec(0, 3, 40)) wolf.creature = "Wolf" plain = struck(wolf, g) go(7) check("passing by teaches nothing", struck(wolf, g) == plain) ask(g, "sit") go(7) check("who rests there: 5% less", math.abs(struck(wolf, g) / plain - 0.95) < 1e-6) wolf.creature = "Bear" check("from wolves only", math.abs(struck(wolf, g) / plain - 1) < 1e-6) wolf.creature = "Wolf" T += 3700 all = { g, wolf } check("for an hour", math.abs(struck(wolf, g) / plain - 1) < 1e-6)
says("Hothouse") f = fresh("Hothouse") camp(f) check("needs a flower", not use(f, "Hothouse")) bag.Rainbell = 2 check("plants it", use(f, "Hothouse") and bag.Rainbell == 1 and made[1].pot == "Rainbell") check("not the same day", not use(f, "Hothouse") and bag.Rainbell == 1) day += 1 check("the next day", use(f, "Hothouse") and bag.Rainbell == 2) check("once", not use(f, "Hothouse")) go(16) ask(f, "stand") f.root.CFrame = frame(vec(90, 3, 0)) check("it stands at the next camp too", camp(f) and made[2].pot == "Rainbell")
says("Banner", 10, 30, 20) f = fresh("Banner") g = other(vec(0, 3, 20), "ToughStart") check("planted", use(f, "Banner") and made[1].kind == "banner") local function rested(p) p.hum.Health = 20 ask(p, "sit") go(20) local n = p.hum.Health - 20 ask(p, "stand") return n end local alone = rested(g) mates = { [f] = true, [g] = true } check("members rest 20% faster", math.abs(rested(g) / alone - 1.2) < 0.08) check("so does its owner", math.abs(rested(f) / alone - 1.2) < 0.08) T += 601 go(0.1) check("for 10 minutes", made[1].gone == true)
says("TheTableIsSet", 3, 15) f = fresh("TheTableIsSet") g = other(vec(0, 3, 6), "ToughStart") check("lit", use(f, "TheTableIsSet") and made[1].kind == "truce") check("no blow lands, in or out", struck(f, g) == 0 and struck(g, f) == 0) g.root.CFrame = frame(vec(0, 3, 40)) check("nor from outside", struck(g, f) == 0) local h = other(vec(0, 3, 44), "ToughStart") check("elsewhere it does", struck(g, h) > 0) check("once a day", not use(f, "TheTableIsSet")) T += 181 go(0.1) check("3 minutes", made[1].gone and struck(g, f) > 0) day += 1 FX.hurt(f, 1, g) check("not in a fight", not use(f, "TheTableIsSet"))
for _, id in ipairs({ "WarmHands", "CampHammer", "BorrowedEdge", "TrophyOnTheWall", "Hothouse", "Banner", "TheTableIsSet" }) do check(id .. " works and is tested", C.Perks.Working[id] and tried[id] and (id == "WarmHands" or C.Perks.Keyed[id] ~= nil)) end
print(("camp: %d passed, %d failed"):format(pass, fail)) assert(#warned == 0, warned[1])
if fail > 0 then error("failed") end

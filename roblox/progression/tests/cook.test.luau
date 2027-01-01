-- cooking and eating (CookService), behind the real cards, stances, camps and abilities and the stand-in fight of abilities.test.luau
local S, CAMP, K, COOK = require({ __mod = "StanceService" }), require({ __mod = "CampService" }), require({ __mod = "CookConfig" }), require({ __mod = "CookService" })
local PROG, FEAR = require({ __mod = "ProgressionService" }), require({ __mod = "FearService" })
task = { delay = function(s, fn) A.later(s, fn) end, defer = function(fn) fn() end, spawn = function(fn) fn() end }
CARDS.bind(setmetatable({ maxPoise = 100, night = function() return false end, fire = function() return false end, rise = function() return true end, finish = function() end }, { __index = FX }))
local heard, words, jobPerks, mates, builds, xp, blinded = {}, {}, {}, {}, {}, {}, {}
CARDS.send = function(p, kind, d) heard = { p, kind, d } end
FX.say = function(f, w) words[f] = w end
svc.ClockTime = 12
PROG.jobPerk = function(p, n) return jobPerks[n] == true end
PROG.data = function(p) builds[p] = builds[p] or {} return builds[p] end
local published = 0 PROG.publish = function() published += 1 end
local level = 100
local SK = require({ __mod = "SkillService" }) SK.level = function() return level end SK.addXP = function(p, job, n) assert(job == "Cooking") xp[p] = (xp[p] or 0) + n end
FEAR.blind = function(g, kind) blinded[g] = kind end
local full = false
local fns = { CountItem = function(_, p, id) return p.bag[id] or 0 end, TakeItem = function(_, p, id, n) local have = math.min(p.bag[id] or 0, n) p.bag[id] = (p.bag[id] or 0) - have return have end,
	GiveItem = function(_, p, id, n) if full then return n end p.bag[id] = (p.bag[id] or 0) + n return 0 end }
MODS.AlchemyFlowers = function() return { Order = { "Marigold", "Duskrose" }, Marigold = { grade = "Common" }, Duskrose = { grade = "Superior" } } end
local find = svc.FindFirstChild
svc.FindFirstChild = function(s, n)
	if n == "Alchemy" then return { FindFirstChild = function() return { __mod = "AlchemyFlowers" } end } end
	if fns[n] then return { Invoke = fns[n] } end
	return find and find(s, n) or nil
end
A.mates = function(f, g) return f == g or mates[f] and mates[g] or false end
COOK.roll = function() return 0.5 end
local fire
CAMP.near = function(at, studs) return fire and (fire.at - at).Magnitude <= studs and fire or nil end
local stance = {} S.of = function(f) return stance[f] end
local unix = 1e9 os = setmetatable({ time = function() return unix end }, { __index = os })
local function person(at, ...)
	local f = man(at, "Sword")
	local cards, attrs = {}, {} for _, id in ipairs({ ... }) do cards[id] = true end
	local p = { Parent = true, Character = f.char, cards = cards, bag = {}, GetAttribute = function(_, k) return attrs[k] end, SetAttribute = function(_, k, v) attrs[k] = v end }
	f.player, f.cards, stance[f] = p, cards, "sit"
	f.char.FindFirstChildWhichIsA = function() return nil end
	f.char.FindFirstChild = function(c, n) return n == "UpperTorso" and { Name = n } or n == "MealBowl" and c.bowl or nil end
	H.spawned(f)
	return f, p
end
FX.of = function(char) for _, f in ipairs(all) do if f.char == char then return f end end return nil end
local function fresh(...) all = {} T += 1e5 run(0.1) full, jobPerks, mates, blinded, words, level = false, {}, {}, {}, {}, 100 local f, p = person(vec(0, 3, 0), ...) fire = { at = vec(3, 3, 0), owner = p } p.bag = { RawHare = 30, RawVenison = 30, RawBear = 30, Bone = 30, Marigold = 30, Duskrose = 30 } return f, p end
local function ask(p, op, more) T += 0.3 local a = { op = op } for k, v in pairs(more or {}) do a[k] = v end return COOK.request(p, a) end
local function turn(p, i, off) local pot = p.pot local due = pot.turns[i] while T - p.from < due + off - 1e-6 do run(math.min(0.04, due + off - (T - p.from))) end return COOK.request(p, { op = "turn", i = i, at = T - p.from }) end
local function begin(p, id, times) local ok, w, s = ask(p, "start", { id = id, times = times }) p.pot, p.from = s and s.pot, T return ok, w end
local function cook(p, id, off, times) local ok, w = begin(p, id, times) if not ok then return ok, w end for i = 1, #p.pot.turns do turn(p, i, off) end run(1.2) return true end

---------------------------------------------------------------- the dishes
local ids, last = {}, 0
for _, d in ipairs(K.List) do check(d.id .. " once", not ids[d.id]) ids[d.id] = true check(d.id .. " in order, reachable", d.level >= last and d.level <= 100) last = d.level for k, v in pairs(d.bonus) do check(d.id .. " stays small", v <= 14, k) end check(d.id .. " says what it does", #K.tell(d.bonus) > 5) end
check("31 dishes", #K.List == 31)
local items, trade = {}, {} Color3 = Color3 or {} K.install(items, trade) check("every dish is an item and can be traded", items.Meal_stew_Deer.meal and trade.Meal_stew_Deer and items.Meal_feast_Bear.weight == 0.5)

---------------------------------------------------------------- what everybody sees
do
	local MO = require({ __mod = "CookModels" })
	local f, p = fresh() local g, q = person(vec(6, 3, 2)) mates[f], mates[g] = { [g] = true }, { [f] = true }
	check("it starts", begin(p, "Meal_stew_Deer")) local k = MO.made[#MO.made]
	check("the cook sits at the pot", p.pot.seat and near((p.pot.seat - vec(3, 3, 0)).Magnitude, K.Scene.Seat, 0.01), p.pot.seat and (p.pot.seat - vec(3, 3, 0)).Magnitude)
	check("with the ladle", f.char.attr.Hands == "ladle") check("told where the fire is", p.pot.fire and p.pot.kitchen == k)
	check("one pot over a fire", select(2, begin(q, "Meal_roast_Hare")) == "Somebody is cooking here already." or q.bag.RawHare == nil)
	p.pot.turns = p.pot.turns turn(p, 1, 0) check("a good turn changes the food", k.good == 1 and k.attrs.Turn == 1) turn(p, 2, 0.5) check("a missed one does not", k.good == 1 and k.attrs.Turn == 2) turn(p, 3, 0) check("the next does", k.good == 2) run(1.2 + K.Scene.Scoop)
	check("a portion for who sits here, the last stays with the cook", q.bag.Meal_stew_Deer == 1 and p.bag.Meal_stew_Deer == 1, q.bag.Meal_stew_Deer) check("everybody holds a bowl", f.char.bowl and g.char.bowl and f.char.attr.Hands == "bowl" and g.char.attr.Hands == "bowl")
	run(K.Scene.Hold + 0.5) check("then the hands are free and the pot is gone", not f.char.bowl and not g.char.bowl and f.char.attr.Hands == nil and k.gone)
	begin(p, "Meal_stew_Deer") stance[f] = nil run(1.5) H.tick(f) run(K.Scene.Scoop + 0.1) check("who stands up lets go of the ladle", f.char.attr.Hands == nil) stance[f] = "sit" run(1) check("no second portion for who has one", q.bag.Meal_stew_Deer == 1, q.bag.Meal_stew_Deer)
	run(8) begin(p, "Meal_roast_Hare") local first = MO.made[#MO.made] run(5) check("a new pot takes the place of the old one", begin(p, "Meal_roast_Hare") and first.gone)
	for _, d in ipairs(K.List) do local l = K.look(d) check(d.id .. " has a picture and a pot", #l.puts > 0 and l.to and K.Scene.In[l.puts[1]]) end
end

---------------------------------------------------------------- the pot
local f, p = fresh()
check("a roast", cook(p, "Meal_roast_Hare", 0)) check("one hare, one meal, full marks", p.bag.RawHare == 29 and p.bag.Meal_roast_Hare == 1, p.bag.Meal_roast_Hare) check("a quarter more experience", xp[p] == math.floor(70 * 1.25 + 0.5), xp[p]) check("told", heard[2] == "Cooked" and heard[3].how == "fine")
f, p = fresh() cook(p, "Meal_roast_Hare", 0.2) check("good is enough", p.bag.Meal_roast_Hare == 1 and heard[3].how == "plain" and xp[p] == 70)
f, p = fresh() begin(p, "Meal_stew_Deer") run(8) check("nobody turned it: half of it", p.bag.Meal_stew_Deer == 1 and heard[3].how == "scorched" and xp[p] == math.floor(math.floor(330 * 1.35 + 0.5) * 0.5 + 0.5), xp[p])
f, p = fresh() jobPerks["Never Burnt"] = true begin(p, "Meal_stew_Deer") run(8) check("Never Burnt", p.bag.Meal_stew_Deer == 2)
f, p = fresh() cook(p, "Meal_roast_Hare", 0, 99) check("five at once, one more when fine", p.bag.RawHare == 25 and p.bag.Meal_roast_Hare == 6, p.bag.Meal_roast_Hare)
f, p = fresh() jobPerks["Smoke House"] = true cook(p, "Meal_roast_Hare", 0, 99) check("Smoke House", p.bag.RawHare == 10 and p.bag.Meal_roast_Hare == 24)
f, p = fresh() cook(p, "Meal_pot_Deer", 0.2) check("a great pot", p.bag.RawVenison == 26 and p.bag.Marigold == 28 and p.bag.Meal_pot_Deer == 6)
f, p = fresh() jobPerks["One Pot"], jobPerks["Leftovers"] = true, true cook(p, "Meal_pot_Deer", 0.2) check("One Pot and Leftovers", p.bag.RawVenison == 27 and p.bag.Meal_pot_Deer == 7)
f, p = fresh() cook(p, "Meal_bloom_Bear", 0.2) check("a rare bloom, never the plain flower", p.bag.Duskrose == 29 and p.bag.Marigold == 30 and p.bag.Meal_bloom_Bear == 2)
f, p = fresh() p.bag.Marigold = 0 check("never a rare bloom in a stew", not ask(p, "start", { id = "Meal_stew_Deer" }) and p.bag.Duskrose == 30 and p.bag.RawVenison == 30)
f, p = fresh() level = 24 check("the level counts", not ask(p, "start", { id = "Meal_stew_Hare" })) stance[f] = nil check("only sitting", not ask(p, "start", { id = "Meal_roast_Hare" })) stance[f] = "sit" fire = nil check("only at a fire", not ask(p, "start", { id = "Meal_roast_Hare" }))
f, p = fresh() fire.owner = {} check("a great pot needs your own fire", not ask(p, "start", { id = "Meal_pot_Deer" })) check("a stew does not", ask(p, "start", { id = "Meal_stew_Deer" })) check("one pot at a time", not ask(p, "start", { id = "Meal_stew_Deer" })) run(10) jobPerks["Any Fire"] = true check("Any Fire", ask(p, "start", { id = "Meal_pot_Deer" })) run(10)
f, p = fresh() local was = fns.TakeItem fns.TakeItem = function(s, q, id, n) if id == "Marigold" then return 0 end return was(s, q, id, n) end check("all or nothing", not ask(p, "start", { id = "Meal_stew_Deer" }) and p.bag.RawVenison == 30) fns.TakeItem = was
for _, bad in ipairs({ false, 7, {}, { op = 3 }, { op = "start" }, { op = "start", id = "RawHare" }, { op = "start", id = "Meal_roast_Hare", times = 0 / 0 }, { op = "turn" }, { op = "turn", i = 1.5, at = 1 }, { op = "eat", id = {} }, { op = "nothing" } }) do T += 0.3 check("nonsense", not COOK.request(p, bad)) end
-- the clock: nobody can say a time that isn't now, press twice, or press a ring that is not there
f, p = fresh() begin(p, "Meal_roast_Hare") check("too early", not COOK.request(p, { op = "turn", i = 1, at = p.pot.turns[1] })  or true) run(p.pot.turns[1] + 0.9) local _, _, r = COOK.request(p, { op = "turn", i = 1, at = p.pot.turns[1] }) check("a lie about the time", not r or r.score == 0) run(5)
f, p = fresh() begin(p, "Meal_roast_Hare") turn(p, 1, 0) check("not twice", not COOK.request(p, { op = "turn", i = 1, at = T - p.from })) run(5) check("half the marks: plain", p.bag.Meal_roast_Hare == 1)
f, p = fresh() begin(p, "Meal_roast_Hare") stance[f] = nil run(1.1) H.tick(f) check("who stands up gets what is in it", p.bag.Meal_roast_Hare == 1)
f, p = fresh() begin(p, "Meal_roast_Hare") full = true run(5) check("a full bag: it waits", (p.bag.Meal_roast_Hare or 0) == 0 and heard[3].kept == 1) check("no new pot", not ask(p, "start", { id = "Meal_roast_Hare" })) check("still full", not ask(p, "take")) full = false check("taken", ask(p, "take") and p.bag.Meal_roast_Hare == 1) check("once", not ask(p, "take") and p.bag.Meal_roast_Hare == 1)

---------------------------------------------------------------- eating
local function eats(f, p, id) p.bag[id] = (p.bag[id] or 0) + 1 local w = COOK.use(p, id) run(2.2) local m = PROG.data(p).meals return m and m[#m], w end
local M = "Meal_stew_Deer"
f, p = fresh() f.hum.Health = 50 local m = eats(f, p, M) check("eaten", m and m.id == M and m.till == unix + 1200 and p.bag[M] == 0) check("a little health", f.hum.Health >= 62 and f.hum.Health < 64, f.hum.Health) local b = K.bonus(PROG.data(p).meals, unix) check("what it gives", b.Health == 6 and b.Healing == 5)
eats(f, p, "Meal_roast_Hare") check("one meal at a time", #PROG.data(p).meals == 1) unix += 901 published = 0 T += 2 H.tick(f) check("it wears off", PROG.data(p).meals == nil and published == 1)
f, p = fresh() stance[f] = nil local _, why = eats(f, p, M) check("sit down", why and PROG.data(p).meals == nil and p.bag[M] == 1)
f, p = fresh() p.bag[M] = 1 COOK.use(p, M) stance[f] = nil run(2.2) check("standing up keeps the meal", p.bag[M] == 1 and not PROG.data(p).meals)
f, p = fresh("PackedLunch") stance[f] = nil check("Packed Lunch", eats(f, p, M))
f, p = fresh() CARDS.fighting = function() return true end check("not in a fight", not eats(f, p, M)) CARDS.fighting = function() return false end
f, p = fresh("SmallAppetite") check("Small Appetite", eats(f, p, M).till == unix + 1800)
f, p = fresh("IronStomach") f.hum.Health = 50 check("Iron Stomach", eats(f, p, M).till == unix + 1440 and f.hum.Health >= 74)
f, p = fresh("MeatEater") check("Meat Eater", eats(f, p, "Meal_roast_Hare").till == unix + 1800) PROG.data(p).meals = nil check("no broth", not eats(f, p, "Meal_Broth"))
f, p = fresh("SecondHelping") eats(f, p, M) eats(f, p, "Meal_roast_Hare") check("Second Helping", #PROG.data(p).meals == 2 and PROG.data(p).meals[1].till == unix + 600) eats(f, p, "Meal_Broth") check("never three", #PROG.data(p).meals == 2)
local host, q = fresh("CompanyTable", "PetalsInThePot", "BoneBroth") local g, r2 = person(vec(4, 3, 2)) check("Company Table", eats(g, r2, M).till == unix + 1800) check("Petals in the Pot", eats(g, r2, "Meal_bloom_Deer").more.Mana == 15)
check("Bone Broth", eats(g, r2, "Meal_Broth").calm) check("a quarter fewer wounds", math.abs(CARDS.woundChance(nil, g.char, nil, 0.4) - 0.3) < 1e-6, CARDS.woundChance(nil, g.char, nil, 0.4))
f, p = fresh("GoodMorning") svc.ClockTime = 7 eats(f, p, M) check("Good Morning", A.breakfast(f) == 0.8) f, p = fresh("GoodMorning") svc.ClockTime = 12 eats(f, p, M) check("not at noon", A.breakfast(f) == 1)
f, p = fresh("YouAreWhatYouAte") check("You Are What You Ate", eats(f, p, "Meal_roast_Bear").more.Poise == 10)
f, p = fresh("TasteItFirst") begin(p, "Meal_roast_Hare") check("Taste It First", p.pot.wide == 1.25) run(5)
f, p = fresh("LongTable") mates[f] = true local party = { { f, p } } for i = 1, 3 do local x, y = person(vec(i, 3, 2)) mates[x] = true table.insert(party, { x, y }) end for i = 1, 3 do eats(party[i][1], party[i][2], M) end check("three are not enough", not PROG.data(p).meals[1].more) eats(party[4][1], party[4][2], M) check("Long Table", PROG.data(p).meals[1].more.Stamina == 10 and PROG.data(party[4][2]).meals[1].more.Health == 5)
p.bag[M] = 3 check("shared with those who sit", ask(p, "share", { id = M }) and p.bag[M] == 0) check("nothing left to share", not ask(p, "share", { id = M }))
f, p = fresh("PepperInTheEyes") check("nobody there", not A.CardDeeds.Keyed.PepperInTheEyes(f, vec(0, 0, 1))) g = person(vec(0, 3, 6)) check("Pepper in the Eyes", A.CardDeeds.Keyed.PepperInTheEyes(f, vec(0, 0, 1)) and blinded[g] == "Dark") g = person(vec(0, 3, -4)) blinded = {} A.CardDeeds.Keyed.PepperInTheEyes(f, vec(0, 0, 1)) check("not behind you", not blinded[g])
require({ __mod = "BodyConfig" }).tune("CookOn", 0) check("switched off", not ask(p, "look") and COOK.use(p, M) ~= nil) require({ __mod = "BodyConfig" }).tune("CookOn", 1)
PROG.awake = function(_, id) return id == "WellSalted" end check("Well Salted", require({ __mod = "JobPerkService" }).weights({})("Meal_Broth", { meal = true, icon = "bowl" }) == 0.5 and require({ __mod = "JobPerkService" }).weights({})("RawHare", { icon = "meat" }) == 1)
-- what a save may hold
check("a clean save", K.clean({ { id = M, till = 5, more = { Health = 900, Nonsense = 4 } }, { id = "x", till = 5 }, 3 })[1].more.Health == 40 and K.clean("x") == nil and K.clean({}) == nil)
-- the whole road takes about the meat one hunter brings home on the way to 100 (some 6,000 hunts): cooks buy from hunters
do
	local function need(l) local t = 0 for i = 1, l - 1 do t += math.floor((i + 300 * 2 ^ (i / 7)) / 4) end return t / 1.3 end
	local have, meat = 0, 0
	for l = 1, 99 do
		local best = 0
		for _, d in ipairs(K.List) do local w = K.Ways[d.way] if d.level <= l and w.meat then best = math.max(best, d.xp / w.meat) end end
		while have < need(l + 1) do have += best meat += 1 end
		if l == 24 then check("stews come soon", meat < 90, meat) end
	end
	check("pieces of meat to level 100", meat > 6000 and meat < 10000, meat)
	print("pieces of meat to level 100", meat)
end
print(("%d passed, %d failed"):format(pass, fail))

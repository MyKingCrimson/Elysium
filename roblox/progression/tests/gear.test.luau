-- single pieces of gear: GearConfig and GearService with the game's own CraftData, CraftService, SmithingService, Wardrobe, EquipmentData and the saving lines of GameServer, as the installer leaves them
local pass, fail = 0, 0
local function check(name, ok, detail) if ok then pass += 1 else fail += 1 print("FAIL", name, detail) end end
local T = 1000
os = { clock = function() return T end, time = function() return 1800000000 + math.floor(T) end }
task = { spawn = function(fn) fn() end, delay = function() end, defer = function(fn) fn() end, wait = function() end }
local V = {}
V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.x * v.x) end end
V.__sub = function(a, b) return setmetatable({ x = a.x - b.x }, V) end
local function at(x) return setmetatable({ x = x }, V) end
local people = {}
local any any = setmetatable({}, { __index = function(t, k) return any end, __call = function() return any end, __add = function() return any end, __sub = function() return any end, __mul = function() return any end, __unm = function() return any end, __div = function() return any end })
Enum, CFrame, UDim2, Color3, Vector2, ColorSequence, NumberRange = any, any, any, any, any, any, any
local filter = function(w) return w end
local function signal() return { Connect = function() end } end
local service = { Players = { PlayerRemoving = signal(), PlayerAdded = signal(), GetPlayers = function() return people end, GetPlayerByUserId = function(_, id) for _, p in ipairs(people) do if p.UserId == id then return p end end return nil end },
	TextService = { FilterStringAsync = function(_, w) return { GetNonChatStringForBroadcastAsync = function() return filter(w) end } end },
	HttpService = {}, RunService = { IsStudio = function() return true end } }
game = { GetService = function(_, n)
	if service[n] then return service[n] end
	return { WaitForChild = function(_, c)
		if c == "Progression" or c == "Craft" then return { WaitForChild = function(_, m) return { __mod = m } end, FindFirstChild = function(_, m) return MODS[m] and { __mod = m } or nil end } end
		if c == "Diving" then return nil end
		return { __mod = c }
	end, FindFirstChild = function() return nil end }
end, BindToClose = function() end }
typeof = function(v) return type(v) == "table" and v.part and "Instance" or type(v) end
warn = print
local D = require({ __mod = "CraftData" })
MODS.ItemData = function() return ITEMSMOD end
local items = setmetatable({}, { __index = function(_, id) return id and D.get(id) or nil end })
ITEMSMOD = { Items = items, get = function(id) return items[id] end }
local perks, cards, sent = {}, {}, {}
MODS.ProgressionService = function() return { jobPerk = function(p, n) return perks[n] == true end, awake = function(p, id) return cards[id] == true end, inFight = function(p) return p.fight == true end,
	gained = function(_, _, n) return n end, jobXP = function(_, _, n) return n end } end
MODS.CardEffects = function() return { send = function(p, kind, d) table.insert(sent, { p, kind, d }) end } end
local S = require({ __mod = "CraftService" })
S.addXP = function(p, job, n) p.xp = (p.xp or 0) + n end -- its own tests are elsewhere
S.level = function(p, job) return p.levels[job] or 1 end
local SM, GEAR, G, EQ, W = require({ __mod = "SmithingService" }), require({ __mod = "GearService" }), require({ __mod = "GearConfig" }), require({ __mod = "EquipmentData" }), require({ __mod = "Wardrobe" })
local pack, unpack = table.unpack(require({ __mod = "PackLists" }))
local refreshed = 0
local function give(p, id, n)
	local def = items[id]
	for _, s in ipairs(p.c.inv.bag) do if s and s.id == id and s.count < def.stack and n > 0 then local m = math.min(n, def.stack - s.count) s.count += m n -= m end end
	for i, s in ipairs(p.c.inv.bag) do if not s and n > 0 then local m = math.min(n, def.stack) p.c.inv.bag[i] = { id = id, count = m } n -= m end end
	return n
end
local api = { current = function(p) return p.c end, sync = function() end, notify = function(p, w) p.heard = w end, refresh = function() refreshed += 1 end, addItem = give }
S.init(api) GEAR.init(api) SM.init(S)
local function person(id, name)
	local p = { UserId = id, DisplayName = name, Parent = true, at = {}, levels = { Smithing = 100, Crafting = 100 } }
	local root = { Position = at(id * 2) }
	local hum = { Health = 100 }
	p.Character = { at = {}, FindFirstChild = function(_, n) return n == "HumanoidRootPart" and root or nil end, FindFirstChildOfClass = function() return hum end, GetAttribute = function(s, k) return s.at[k] end, SetAttribute = function(s, k, v) s.at[k] = v end }
	p.root = root
	function p:GetAttribute(k) return k == "CharacterName" and name or self.at[k] end
	function p:SetAttribute(k, v) self.at[k] = v end
	p.c = { created = id, name = name, inv = { bag = {}, bar = {}, active = 1 }, equipment = {}, wardrobe = {} }
	for i = 1, 28 do p.c.inv.bag[i] = false end
	for i = 1, 8 do p.c.inv.bar[i] = false end
	S.data(p).gold = 1000
	table.insert(people, p)
	return p
end
local function place(kind) return { part = true, IsA = function() return true end, Position = at(3), FindFirstChildOfClass = function() return { GetAttribute = function(_, k) return k == "Station" and kind or nil end } end } end
local anvil, furnace, bench = place("Anvil"), place("Furnace"), place("Workbench")
local a, b = person(1, "Mira"), person(2, "Oswin")
local function ask(p, op, more) T += 1 local t = { op = op, where = "bag", i = 1 } for k, v in pairs(more or {}) do t[k] = v end return GEAR.request(p, t) end
local SWORD, FINE, PLATE = "Sword_Steel@Common", "Sword_Adamantine@Mythic", nil
local C = S.C.Smithing.Types
for id, t in pairs(C) do if t.kind == "armor" and (t.armorCut or "plate") == "plate" and not PLATE and items[id .. "_Steel@Common"] then PLATE = id .. "_Steel@Common" end end
check("the pieces exist", items[SWORD] and items[FINE] and PLATE)
EQ.Items[PLATE] = items[PLATE] -- as ItemData joins them in the game

---------------------------------------------------------------- numbers
check("new and half worn gear is whole", G.strength(nil) == 1 and G.strength(50) == 1)
check("worn through: 15% weaker, never more", math.abs(G.strength(100) - 0.85) < 1e-9 and G.strength(900) == G.strength(100))
check("a plain blade has no edge, the finest 15%", G.better(items["Sword_Copper@Poor"]) == 0 and G.better(items["Sword_Copper@Common"]) < 0.005 and math.abs(G.better(items[FINE]) - 0.15) < 0.002, G.better(items[FINE]))
local order, low = { "Copper", "Iron", "Steel", "Mithral", "Adamantine" }, -1
for _, m in ipairs(order) do local n = G.better(items["Sword_" .. m .. "@Common"]) check("better metal, better edge: " .. m, n >= low) low = n end
for id in pairs(C) do for _, m in ipairs({ "Copper", "Adamantine" }) do local d = items[id .. "_" .. m .. "@Mythic"] if d then local n = G.better(d) check("edge within 15%: " .. d.name, n >= 0 and n <= 0.15) end end end
check("finest armour: a fifth, and no more", math.abs(G.guard(87) - 0.2) < 1e-9 and G.guard(900) == 0.2 and G.guard(0) == 0 and G.ward(900) == 0.2)
-- a day of fighting: half worn after about 1000 blows
check("slow: 1000 blows to half worn", math.abs(50 / G.Wear.Blow - 1000) < 1)
-- nonsense out of a save
check("a broken mark is dropped", G.clean("x") == nil and G.clean({ by = 1, who = "a" }) == nil and G.clean({ by = "u1_1", who = ("x"):rep(99) }) == nil and G.clean({ by = "u1_1", who = "A", long = 0/0, name = ("x"):rep(999), job = "Sealcraft", junk = 1 }).name == nil)
check("wear out of a save", G.wearOf(0/0) == nil and G.wearOf(-3) == nil and G.wearOf(500) == 100 and G.wearOf("9") == nil)

---------------------------------------------------------------- made by hand
local rec = { skill = "Smithing" }
local function no() error("must not be used") end
check("a forged sword", GEAR.made(a, a.c, "Anvil", rec, SWORD, 1, no) == 0)
local s = a.c.inv.bag[1]
check("bears the mark", s.mk.by == "u1_1" and s.mk.who == "Mira" and s.mk.job == "Smithing" and s.mk.long == nil)
cards.TwiceFolded = true GEAR.made(a, a.c, "Anvil", rec, SWORD, 1, no) check("Twice Folded lasts longer", math.abs(a.c.inv.bag[2].mk.long - 1 / 0.6) < 1e-9) cards.TwiceFolded = nil
local used = false
GEAR.made(a, a.c, "Furnace", rec, "Bar_Iron", 1, function() used = true return 0 end) check("bars are given as before", used)
for i = 1, 28 do a.c.inv.bag[i] = a.c.inv.bag[i] or { id = SWORD, count = 1 } end
check("a full pack: the box, and a word about it", GEAR.made(a, a.c, "Anvil", rec, SWORD, 1, function() return 1 end) == 1 and a.heard:find("box") ~= nil)
for i = 3, 28 do a.c.inv.bag[i] = false end

---------------------------------------------------------------- its own name, and saving
local ok, words = ask(a, "sign", { text = "Dawnbringer" }) check("needs the perk", not ok and words:find("Signature"))
perks.Signature = true
check("too short", not ask(a, "sign", { text = " a " })) check("too long", not ask(a, "sign", { text = ("a"):rep(25) })) check("no text", not ask(a, "sign", { text = 5 }))
filter = function() return "####" end check("a filtered name is refused", not ask(a, "sign", { text = "Badword" })) check("and nothing is written", s.mk.name == nil)
filter = function(w) a.c.inv.bag[1] = false return w end check("gone while it was checked", not ask(a, "sign", { text = "Dawnbringer" }) and s.mk.name == nil) a.c.inv.bag[1] = s
filter = function() error("down") end check("the check is down", not ask(a, "sign", { text = "Dawnbringer" }))
filter = function(w) return w end check("named", ask(a, "sign", { text = "  Dawn\n  bringer " }) and s.mk.name == "Dawn bringer", s.mk.name)
check("once", not ask(a, "sign", { text = "Other" }))
b.c.inv.bag[1] = { id = SWORD, count = 1, mk = { by = "u1_1", who = "Mira" } } check("not somebody else's", not ask(b, "sign", { text = "Mine" })) b.c.inv.bag[1] = false
s.wear = 33.5
local kept = unpack(pack(a.c.inv.bag), 28)
check("saved and loaded", kept[1].mk.name == "Dawn bringer" and kept[1].mk.who == "Mira" and kept[1].wear == 33.5 and kept[1].count == 1 and kept[3] == false)
check("an old save without marks", unpack({ { id = SWORD, count = 1 } }, 28)[1].mk == nil)
local worn = EQ.unpack(EQ.pack({ Chest = { id = "x" } })) check("unknown armour does not stop loading", type(worn) == "table")
-- a named piece is no goods and no material
local M = require({ __mod = "MarketPart" })(S, D)
check("material: only the nameless one", S.count(a, SWORD) == 1) check("goods: only the nameless one", M[1](a, SWORD) == 1)
a.c.inv.bag[2].wear = 20 check("a worn piece is not for the market", M[1](a, SWORD) == 0 and not M[2](a, SWORD, 1)) a.c.inv.bag[2].wear = nil
check("sold: the nameless one goes", M[2](a, SWORD, 1) and a.c.inv.bag[1] == s and a.c.inv.bag[2] == false)
check("nothing left to take", not S.remove(a, SWORD, 1) and a.c.inv.bag[1] == s)
a.c.inv.bag[4] = { id = SWORD, count = 1, mk = { by = "u1_1", who = "Mira", job = "Smithing" } }

---------------------------------------------------------------- wear
a.c.inv.bar[1] = s s.wear = nil
for _ = 1, 999 do GEAR.wearHeld(a, G.Wear.Blow) end check("999 blows: no weaker", G.strength(s.wear) == 1 and a.heard:find("wearing") == nil)
for _ = 1, 3 do GEAR.wearHeld(a, G.Wear.Blow) end check("then it is said", a.heard:find("Dawn bringer is wearing down") ~= nil, a.heard)
GEAR.publish(a) check("published", a.Character.at.WeaponWear == 50 and a.Character.at.GearEdge > 1)
for _ = 1, 9999 do GEAR.wearHeld(a, 1) end check("never breaks", s.wear == 100)
GEAR.publish(a) check("15% weaker", math.abs(a.Character.at.GearEdge - G.edge(items[SWORD], 0) * 0.85) < 1e-9)
a.c.equipment.Chest = { id = PLATE } GEAR.wearWorn(a, 100, 1) check("armour: 2 for 100 damage", math.abs(a.c.equipment.Chest.wear - 2) < 1e-9) GEAR.wearWorn(a, 100, 1.5) check("Loose Rivet: half more", math.abs(a.c.equipment.Chest.wear - 5) < 1e-9)
local t0 = EQ.totals({ Chest = { id = PLATE } }) local t1 = EQ.totals({ Chest = { id = PLATE, wear = 100 } }) check("worn armour gives 15% less", t0.Armor > 0 and math.abs(t1.Armor - t0.Armor * 0.85) < 1e-6, t0.Armor)
a.c.inv.bar[1] = { id = SWORD, count = 1, mk = { by = "u1_1", who = "Mira", long = 2 } } GEAR.wearHeld(a, 10) check("lasts twice as long", a.c.inv.bar[1].wear == 5) a.c.inv.bar[1] = false

---------------------------------------------------------------- mending
a.c.inv.bag[1] = s s.wear = 100
local total = SM.repairQuote(a) local pays = S.gold(a)
check("the anvil counts weapon and armour", total >= 2 and total == G.price(items[SWORD], D.guideValue(SWORD), 100) + G.price(items[PLATE], D.guideValue(PLATE), 5), total)
check("not at a furnace", not SM.repair(a, furnace)) check("mended for gold", SM.repair(a, anvil) and s.wear == nil and a.c.equipment.Chest.wear == nil and S.gold(a) == pays - total)
s.wear = 80 check("by hand: no bars", not ask(a, "mend", { part = anvil })) give(a, "Bar_Steel", 3) check("by hand: not here", not ask(a, "mend", { part = furnace }) and not ask(a, "mend"))
a.levels.Smithing = 1 check("by hand: too little skill", not ask(a, "mend", { part = anvil })) a.levels.Smithing = 100
pays = S.gold(a) check("by hand: two bars, no gold", ask(a, "mend", { part = anvil }) and s.wear == nil and S.count(a, "Bar_Steel") == 1 and S.gold(a) == pays) check("practice counts", (a.xp or 0) > 0)
check("whole already", not ask(a, "mend", { part = anvil }))
-- by another
s.wear = 100 give(b, "Bar_Steel", 2) local pay = math.max(1, math.floor(G.price(items[SWORD], D.guideValue(SWORD), 100) * 0.6 + 0.5))
b.root.Position = at(99) check("too far", not ask(a, "askMend", { id = 2 })) b.root.Position = at(4)
check("asked", ask(a, "askMend", { id = 2 }) and sent[#sent][1] == b and sent[#sent][3].pay == pay and sent[#sent][3].n == 2) check("once at a time", not ask(a, "askMend", { id = 2 }))
local ga, gb = S.gold(a), S.gold(b)
check("not at the anvil: the question stands", not ask(b, "mendYes", { id = 1 }) and s.wear == 100 and S.gold(a) == ga)
S.data(a).gold = 0 check("no gold: nothing happens", not ask(b, "mendYes", { id = 1, part = anvil }) and s.wear == 100 and S.count(b, "Bar_Steel") == 2) S.data(a).gold = ga
check("mended", ask(b, "mendYes", { id = 1, part = anvil }) and s.wear == nil and S.gold(a) == ga - pay and S.gold(b) == gb + pay and S.count(b, "Bar_Steel") == 0)
check("not twice", not ask(b, "mendYes", { id = 1, part = anvil }) and S.gold(b) == gb + pay)
s.wear = 60 give(b, "Bar_Steel", 2) ask(a, "askMend", { id = 2 }) a.c.inv.bag[1] = false ga = S.gold(a) check("the piece left meanwhile", not ask(b, "mendYes", { id = 1, part = anvil }) and S.gold(a) == ga) a.c.inv.bag[1] = s
ask(a, "askMend", { id = 2 }) T += 40 check("too late", not ask(b, "mendYes", { id = 1, part = anvil }) and s.wear == 60)
ask(a, "askMend", { id = 2 }) ask(b, "mendNo", { id = 1 }) check("declined", a.heard:find("rather not") and not ask(b, "mendYes", { id = 1, part = anvil }))
a.fight = true check("not in a fight", not ask(a, "mend", { part = anvil })) a.fight = nil

---------------------------------------------------------------- melting
check("no card, no melting", not ask(a, "melt", { part = furnace }))
local bars = D.forgeInputs("Sword", "Steel").Bar_Steel
cards.BackToTheFire = true S.remove(a, "Bar_Steel", S.count(a, "Bar_Steel"))
check("not at an anvil", not ask(a, "melt", { part = anvil, i = 4 })) check("70%", ask(a, "melt", { part = furnace, i = 4 }) and S.count(a, "Bar_Steel") == math.floor(bars * 0.7 + 0.5) and a.c.inv.bag[4] ~= nil, S.count(a, "Bar_Steel"))
perks["Nothing Lost"] = true S.remove(a, "Bar_Steel", S.count(a, "Bar_Steel"))
check("own work: everything", ask(a, "melt", { part = furnace, i = 1 }) and S.count(a, "Bar_Steel") == bars, S.count(a, "Bar_Steel"))
S.remove(a, "Bar_Steel", bars) for i = 1, 28 do a.c.inv.bag[i] = { id = PLATE, count = 1 } end
local n = 0 a.c.inv.bag[2] = { id = SWORD, count = 1 } local real = api.addItem api.addItem = function(p, id, k) return k end
check("no room: the piece stays", not ask(a, "melt", { part = furnace, i = 2 }) and a.c.inv.bag[2].id == SWORD) api.addItem = real
for i = 1, 28 do a.c.inv.bag[i] = false end

---------------------------------------------------------------- weight, pocket, sharpening, patching
local chest = { id = PLATE, mk = { by = "u1_1", who = "Mira", job = "Smithing" } } a.c.equipment.Chest = chest
check("plain weight", GEAR.lighter(a)(chest, items[PLATE]) == 1) cards.CutToFit = true check("Cut to Fit", GEAR.lighter(a)(chest, items[PLATE]) == 0.9 and math.abs(GEAR.wornLighter(a, a.c) - items[PLATE].weight * 0.1) < 1e-9)
check("not on another", GEAR.lighter(b)(chest, items[PLATE]) == 1) cards.CutToFit = nil
perks["Made to Measure"] = true a.c.inv.bag[1] = { id = PLATE, count = 1, mk = { by = "u1_1", who = "Mira", job = "Crafting" } }
check("made for another", ask(a, "fit", { id = 2 }) and a.c.inv.bag[1].mk.to.who == "Oswin" and GEAR.lighter(b)(a.c.inv.bag[1], items[PLATE]) == 0.9 and GEAR.lighter(a)(a.c.inv.bag[1], items[PLATE]) == 1) check("once", not ask(a, "fit", { id = 1 }))
local small for _, id in ipairs({ "Comp_LeatherStrap", "Comp_Grip", "Bar_Iron", "Ore_Copper", "Bandage" }) do local d = items[id] if d and (d.weight or 0) < 1 then small = small or id end end
check("something small exists", small) a.c.inv.bag[2] = { id = small, count = 1 } a.c.inv.bag[3] = { id = small, count = 1 }
check("no card", not ask(a, "pocket", { i = 2 })) cards.HiddenPocket = true check("too heavy", not ask(a, "pocket", { i = 1 })) check("hidden: one, not all of a kind", ask(a, "pocket", { i = 2 }) and GEAR.pocketed(a, a.c, a.c.inv.bag[2]) and not GEAR.pocketed(a, a.c, a.c.inv.bag[3]))
check("out again", ask(a, "pocket", { i = 2 }) and not GEAR.pocketed(a, a.c, a.c.inv.bag[2]))
a.c.inv.bag[4] = { id = SWORD, count = 1, mk = { by = "u1_1", who = "Mira", job = "Smithing" } } check("no card, no sharpening", not ask(a, "sharpen", { i = 4, part = anvil })) cards.FreshFromTheFire = true check("sharp for an hour", ask(a, "sharpen", { i = 4, part = anvil }) and a.c.inv.bag[4].mk.sharp == os.time() + 3600)
local cloth for id, d in pairs(EQ.Items or {}) do if d.kind == "armor" and d.look and d.look.style == "cloth" and d.slot ~= "Underarmor" then cloth = id items[id] = d end end
if cloth then a.c.equipment.Cloak = { id = cloth, wear = 90 } check("Patchwork", GEAR.patch(a) and a.c.equipment.Cloak.wear == 40 and not GEAR.patch(a)) a.c.equipment.Cloak = nil else print("no cloth piece outside CraftData: Patchwork not tried here") end
---------------------------------------------------------------- nonsense from a client
for _, junk in ipairs({ 5, "x", {}, { op = "nope" }, { op = "melt", where = "bar", i = "1" }, { op = "mend", where = "worn", i = 3 }, { op = "sign", where = "bag", i = 1.5 }, { op = "fit", where = "bag", i = 1, id = {} }, { op = "askMend", where = "bag", i = 99, id = "x" }, { op = "mendYes", id = "q" } }) do T += 1 check("nonsense is refused", not GEAR.request(a, junk)) end
T += 1 GEAR.request(a, { op = "look" }) check("not too fast", not GEAR.request(a, { op = "look" }))
T += 1 local _, _, seen = GEAR.request(a, { op = "look", where = "bag", i = 4 }) check("the window's answer", seen.piece and #seen.worn == 1 and seen.piece.sign)
for _, how in ipairs({ "wear", "mend" }) do check("F2 " .. how, GEAR.admin(a, how)) end
check("F2 mark needs a weapon", not GEAR.admin(a, "mark")) a.c.inv.bar[1] = { id = SWORD, count = 1 } check("F2 mark", GEAR.admin(a, "mark") and a.c.inv.bar[1].mk)
print(("gear: %d passed, %d failed"):format(pass, fail))
if fail > 0 then error("failed") end

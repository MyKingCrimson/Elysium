-- Purpose: the ship's company: deals, stories, stores, dread, repairs, saves, and whole voyages. Run from roblox/ships: luau offline-tests/company_test.lua
local Company = require("../Company")
local Data = require("../CompanyData")
local ShipConfig = require("../ShipConfig")

local fails = 0
local function check(name, ok, note)
	print((ok and "ok    " or "FAIL  ") .. name .. (note and ("  [" .. tostring(note) .. "]") or ""))
	if not ok then fails += 1 end
end
local function deal(c, what, args, at, place)
	local cost, why = Company.quote(c, what, args or {}, at, place)
	if not cost then return nil, why end
	return cost, Company.apply(c, what, args or {}, at)
end
local function jaeger()
	local c = Company.new()
	deal(c, "buyShip", { id = "Jaeger" }, "sirens_end")
	deal(c, "hands", { n = 28 }, "sirens_end")
	deal(c, "buy", { id = "stores", n = 30 }, "sirens_end")
	deal(c, "buy", { id = "oil", n = 16 }, "sirens_end")
	deal(c, "buy", { id = "timber", n = 16 }, "sirens_end")
	deal(c, "buy", { id = "canvas", n = 8 }, "sirens_end")
	return c
end
local DAY = { deep = 0, shore = 2000, night = false, beast = false }
local NIGHT = { deep = 1, shore = 6000, night = true, beast = false }
local LAND = { deep = 0, shore = 300, night = true, beast = false }
local PIER = { deep = 0, shore = 0, night = false, beast = false, harbour = "sirens_end" }

do -- the data itself
	local bad = {}
	for id, o in Data.Officers do
		if not Data.Posts[o.post] or not Data.Harbours[o.harbour] or #o.chapters ~= 3 then table.insert(bad, id) end
		for _, ch in o.chapters do
			if ch.need.harbour and not Data.Harbours[ch.need.harbour] then table.insert(bad, id .. " harbour") end
		end
		for _, path in o.paths do
			for _, st in { path.stats, path.keeps or {} } do
				for stat in st do
					if not table.find(ShipConfig.Stats, stat) and not table.find(Data.CompanyStats, stat) then table.insert(bad, id .. " " .. stat) end
				end
			end
		end
	end
	for id, p in Data.Parts do
		if not table.find(ShipConfig.Slots, p.slot) or not Data.Harbours[p.yard] or not table.find(Data.PartOrder, id) then table.insert(bad, id) end
		for stat in p.stats do
			if not table.find(ShipConfig.Stats, stat) and not table.find(Data.CompanyStats, stat) then table.insert(bad, id .. " " .. stat) end
		end
	end
	for id in ShipConfig.Hulls do
		if not Data.Ships[id] then table.insert(bad, id) end
		local sold = false
		for _, h in Data.Harbours do sold = sold or table.find(h.hulls, id) ~= nil end
		if not sold then table.insert(bad, id .. " is sold nowhere") end
	end
	check("every id in the data points at something", #bad == 0, table.concat(bad, ", "))
	local posts = {}
	for _, o in Data.Officers do posts[o.post] = true end
	for _, p in Data.PostOrder do check("someone can be " .. p, posts[p] == true) end
end

do -- buying, hiring, limits
	local c = Company.new()
	check("no hands without a ship", Company.quote(c, "hands", { n = 2 }, "hearthholm") == nil)
	check("a Jaeger only at Siren's End", Company.quote(c, "buyShip", { id = "Jaeger" }, "hearthholm") == nil)
	check("first coaster", deal(c, "buyShip", { id = "Coaster" }, "hearthholm").gold == 120)
	check("not twice", Company.quote(c, "buyShip", { id = "Coaster" }, "hearthholm") == nil)
	check("four berths, not five", Company.quote(c, "hands", { n = 5 }, "hearthholm") == nil and deal(c, "hands", { n = 4 }, "hearthholm") ~= nil)
	for _, n in { 0, -3, 1.5, 1 / 0, 0 / 0, "2" } do
		check("nonsense count refused: " .. tostring(n), Company.quote(c, "buy", { id = "stores", n = n }, "hearthholm") == nil)
	end
	check("the hold has an end", Company.quote(c, "buy", { id = "stores", n = 15 }, "hearthholm") == nil)
	check("nothing sold at sea", Company.quote(c, "buy", { id = "stores", n = 1 }, nil) == nil)
	check("officers wait in their own harbour", Company.quote(c, "hire", { id = "Bram" }, "dalbry") == nil and deal(c, "hire", { id = "Bram" }, "hearthholm") ~= nil)
	deal(c, "hire", { id = "Corrin" }, "hearthholm")
	local _, why = Company.quote(c, "hire", { id = "Anselm" }, "hearthholm")
	check("a coaster has two cabins", why == "No cabin left on this ship.", why)
end

do -- upgrades and parts
	local c = jaeger()
	local paid = 0
	for lv = 1, 5 do
		local cost = Company.quote(c, "upgrade", { key = "Hull" }, "sirens_end")
		paid += cost.gold
		if lv == 5 then check("the last level wants a leviathan's rib", cost.items.LeviathanRib == 1) end
		deal(c, "upgrade", { key = "Hull" }, "sirens_end")
	end
	check("five levels and no sixth", Company.quote(c, "upgrade", { key = "Hull" }, "sirens_end") == nil, paid .. " gold in all")
	check("hull almost doubled", math.abs(Company.stats(c).hullHealth - 1.9) < 1e-6)
	check("Hearthholm's yard does only the first", (function()
		local d = jaeger()
		return deal(d, "upgrade", { key = "Sails" }, "hearthholm") ~= nil and Company.quote(d, "upgrade", { key = "Sails" }, "hearthholm") == nil
	end)())
	local _, got = deal(c, "fit", { id = "RedLantern" }, "sirens_end")
	check("a part goes on", got == nil and c.ships.Jaeger.fit.lantern == "RedLantern")
	_, got = deal(c, "fit", { id = "SeamLantern" }, "sirens_end")
	check("the old one comes back", got == "give:RedLantern", got)
	Company.learn({ CoilKeel = { slot = "keel", stats = { turn = 1.14, slopePull = 0.85 }, from = "Lotan" } }, { CoilKeel = { name = "Coil Keel" } })
	check("great parts only at Siren's End", Company.quote(c, "fit", { id = "CoilKeel" }, "dalbry") == nil and deal(c, "fit", { id = "CoilKeel" }, "sirens_end") ~= nil)
	check("and they count", math.abs(Company.stats(c).turn - 1.14) < 1e-9)
	_, got = deal(c, "unfit", { slot = "keel" }, "dalbry")
	check("and come out whole", got == "give:CoilKeel" and Company.stats(c).turn == nil)
end

do -- stories
	local c = jaeger()
	deal(c, "hire", { id = "Perrin" }, "ashenfell")
	check("he tells nothing yet", not Company.chapter(c, "Perrin", PIER))
	Company.see(c, "a"); Company.see(c, "a"); Company.see(c, "b")
	check("a place counts once", c.sound == 2)
	check("first chapter", deal(c, "story", { id = "Perrin" }, nil, DAY) ~= nil)
	check("second wants timber", deal(c, "story", { id = "Perrin" }, nil, DAY).items.ShipTimber == 6)
	check("third wants AshenFell", deal(c, "story", { id = "Perrin" }, "sirens_end", PIER) == nil)
	check("no choice before the end", deal(c, "choose", { id = "Perrin", path = "b" }) == nil)
	deal(c, "story", { id = "Perrin" }, "ashenfell", { deep = 0, shore = 0, night = false, beast = false, harbour = "ashenfell" })
	local was = Company.stats(c).hullHealth
	deal(c, "choose", { id = "Perrin", path = "b" })
	check("he is gone, his plank stays", c.offs.Perrin == nil and c.gone.Perrin and was == nil and math.abs(Company.stats(c).hullHealth - 1.12) < 1e-9)
	check("nobody hires the dead", Company.quote(c, "hire", { id = "Perrin" }, "ashenfell") == nil)
	deal(c, "hire", { id = "Maelis" }, "sirens_end")
	c.offs.Maelis.ch = 2
	deal(c, "dismiss", { id = "Maelis" }, "dalbry")
	deal(c, "hire", { id = "Maelis" }, "sirens_end")
	check("a story keeps its place ashore", c.offs.Maelis.ch == 2)
	for id, def in Data.Officers do -- every story can be finished and both ends differ
		local s = jaeger()
		s.offs[id] = { ch = 3, since = 0 }
		check(id .. ": both ends work", Company.quote(s, "choose", { id = id, path = "a" }) ~= nil and def.paths.a.label ~= def.paths.b.label)
	end
end

local function voyage(c, place, minutes, each)
	local stats = Company.stats(c)
	local log = {}
	for s = 1, minutes * 60 do
		for _, e in Company.tick(c, type(place) == "function" and place(s) or place, 1, stats) do
			e.at = s
			table.insert(log, e)
		end
		if each and each(s) then return s / 60, log end
	end
	return minutes, log
end

do -- dread
	local dark = jaeger()
	local m1 = voyage(dark, NIGHT, 90, function() return dark.hands < 28 end)
	local lit = jaeger()
	deal(lit, "lamp")
	local m2 = voyage(lit, NIGHT, 90, function() return lit.hands < 28 end)
	check("an unlit night on the deep breaks them in 10 to 18 minutes", m1 > 10 and m1 < 18, m1)
	check("a lantern more than doubles that", m2 > m1 * 2 and m2 < 60, m2)
	local day = jaeger()
	voyage(day, DAY, 30)
	check("the shelf by day frightens nobody", day.dread < 1, day.dread)
	local c = jaeger()
	c.dread = 60
	voyage(c, LAND, 6)
	check("land in sight calms them", c.dread < 32, c.dread)
	c.dread = 90
	voyage(c, PIER, 3)
	check("a pier more so", c.dread == 0)
	c = jaeger()
	c.offs.Sigrun = { ch = 3, path = "a", since = 0 }
	c.dread = 99.9
	local out = {}
	Company.addDread(c, 1, out)
	check("a loyal mate stands between once", out[#out].kind == "steadied" and c.hands == 28)
	c.dread = 99.9
	out = {}
	Company.addDread(c, 1, out)
	check("not twice", out[#out].kind == "break" and c.hands == 21, c.hands)
end

do -- stores, oil, blows
	local c = jaeger()
	local m = voyage(c, LAND, 200, function() return c.hold.stores == 0 end)
	check("30 barrels feed 28 hands for about 90 minutes", m > 80 and m < 100, m)
	local _, log = voyage(c, LAND, 5)
	check("then they are afraid", c.dread > 40, c.dread)
	c = jaeger()
	deal(c, "lamp")
	m = voyage(c, LAND, 200, function() return not c.lamp end)
	check("16 flasks burn about 40 minutes", m > 38 and m < 42, m)
	check("a dark lantern cannot be lit", Company.quote(c, "lamp", {}) == nil)
	check("no oil, no oil bolts", not Company.spend(c, "OilBolt", {}) and Company.spend(c, "RibBow", {}))
	c = jaeger()
	local out = {}
	for _ = 1, 40 do Company.struck(c, 1 / 40, {}, out) end
	check("a whole hull lost costs half of the crew", c.hands >= 13 and c.hands <= 15 and c.lost == 28 - c.hands, c.hands)
	local crew = Company.crew(c)
	check("half her hands still work her", crew.speed > 0.9 and crew.accel == 1)
	c.hands = 7
	crew = Company.crew(c)
	check("a quarter does not", crew.speed < 0.8 and crew.reload > 1.25, string.format("%.2f %.2f", crew.speed, crew.reload))
	check("the funeral names them", deal(c, "funeral", {}, "dalbry") == nil and deal(c, "funeral", {}, "sirens_end").gold == c.lost * 4 + (c.lost == 0 and 4 * 14 or 0) and c.lost == 0 and c.dread == 0)
end

do -- repairs at sea
	local c = jaeger()
	local hull, sails, mast, steps, secs = 0.3, 0.2, false, 0, 0
	while steps < 99 do
		local job = Company.mendCost(c, hull, sails, mast, {})
		if not job then break end
		c.hold.timber = math.max(0, c.hold.timber - job.timber)
		c.hold.canvas -= job.canvas
		hull += job.hull; sails += job.sails; mast = mast or job.mast
		steps += 1; secs += Company.mendSeconds(c)
	end
	check("she sails again, not whole", mast and math.abs(hull - 0.7) < 0.01 and sails >= 0.69, string.format("%d steps, %.0f s, %d timber, %d canvas left", steps, secs, c.hold.timber, c.hold.canvas))
	c.ships.Jaeger.hp = hull
	check("the yard does the rest for a fair price", Company.yardRepair(c, "sirens_end") > 100 and Company.yardRepair(c, "sirens_end") < 400, Company.yardRepair(c, "sirens_end"))
	Company.sunk(c)
	check("sunk: the hold is lost, half the hands, she can be raised", Company.load(c) == 0 and c.hands == 14 and c.ships.Jaeger.down and Company.quote(c, "repair", {}, "sirens_end") == nil and deal(c, "raise", {}, "sirens_end").gold == 1120)
end

do -- saves
	local c = jaeger()
	deal(c, "hire", { id = "Ashka" }, "sirens_end")
	deal(c, "fit", { id = "RedLantern" }, "sirens_end")
	Company.see(c, "north")
	c.dread = 33
	local again = Company.clean(c)
	local function same(a, b)
		for k, v in a do
			if type(v) == "table" then if type(b[k]) ~= "table" or not same(v, b[k]) then return false end
			elseif b[k] ~= v then return false end
		end
		return true
	end
	check("a save comes back the same", same(c, again) and same(again, c))
	local junk = Company.clean({ ship = "Titan", ships = { Titan = {}, Jaeger = { lv = { Hull = 99 }, hp = 0 / 0, fit = { ram = 5, hat = "x" } } }, hands = 1e9, dread = -4, offs = { Nobody = {}, Bram = { ch = 88, path = "z" } }, hold = { stores = "all" }, seen = 3 })
	check("a broken save still gives a sound company", junk.ship == "Jaeger" and junk.ships.Jaeger.lv.Hull == 5 and junk.ships.Jaeger.hp == 1 and junk.hands == 28 and junk.dread == 0 and junk.offs.Bram.ch == 3 and junk.offs.Bram.path == nil and junk.hold.stores == 0)
	check("nothing saved, nothing owned", Company.clean(nil).ship == nil)
end

do -- fear in the air
	local dark, lit = Company.mood(80, false, 23), Company.mood(80, true, 23)
	check("at night fear closes in, the lantern keeps most of it off", dark.Density == 0.14 and lit.Density < dark.Density / 2)
	check("not by day, not for a steady crew, and thicker with the hour", Company.mood(80, false, 12) == nil and Company.mood(10, false, 1) == nil and Company.mood(80, false, 19).Density < dark.Density and Company.mood(80, false, 5).Density < dark.Density)
end

print(fails == 0 and "ALL OK" or fails .. " FAILED")

-- Purpose: the small works: deeds, steps, prices, saves. Run from roblox/ships: luau offline-tests/works_test.lua
local Company = require("../Company")
local Data = require("../CompanyData")
local ShipConfig = require("../ShipConfig")
local fails = 0
local function check(name, ok, note)
	print((ok and "ok    " or "FAIL  ") .. name .. "  " .. tostring(note or ""))
	if not ok then fails += 1 end
end
local function new(hull)
	local c = Company.new()
	c.ships[hull] = { lv = {}, fit = {}, hp = 1, sl = 1, down = false, gift = {}, work = {} }
	c.ship = hull
	return Company.clean(c)
end
local known, whole = {}, #Data.WorkOrder == 10
for _, list in { ShipConfig.Stats, Data.CompanyStats } do for _, s in list do known[s] = true end end
for _, id in Data.WorkOrder do local w = Data.Works[id] whole = whole and w ~= nil and known[w.stat] and #w.need == 3 and w.need[1] < w.need[2] and w.need[2] < w.need[3] end
check("ten works, three rising steps each, all on numbers the game reads", whole)
local c = new("Jaeger")
local _, why = Company.quote(c, "work", { id = "StemBands" }, "sirens_end")
check("nothing for sale before it is earned", why == "Not earned yet.", why)
local got = {}
for i = 1, 40 do local s = Company.deed(c, "StemBands", 1) if s then table.insert(got, i .. ":" .. s) end end
check("steps come at 3, 10 and 30, and the count stops there", table.concat(got, " ") == "3:1 10:2 30:3" and c.deeds.StemBands == 30, table.concat(got, " "))
local _, sea = Company.quote(c, "work", { id = "StemBands" }, nil)
check("paid for at a yard, not at sea", sea == "Earned. Any yard can do it.")
local tier, prices = ShipConfig.hull("Jaeger").tier, {}
for step = 1, 3 do
	local p = Company.quote(c, "work", { id = "StemBands" }, "hearthholm")
	table.insert(prices, p.gold .. "g+" .. p.items.Bar_Iron)
	Company.apply(c, "work", { id = "StemBands" }, "hearthholm")
end
check("dearer each step, by the class of the ship", prices[1] == 15 * tier .. "g+2" and prices[3] == 45 * tier .. "g+6", table.concat(prices, " "))
check("after three there is no more", Company.quote(c, "work", { id = "StemBands" }, "hearthholm") == nil)
check("she rams 15% harder and it is drawn on her", math.abs(Company.stats(c).ram - 1.15) < 1e-6 and table.find(Company.fitted(c), "Work_StemBands3") ~= nil)
local again = Company.clean(c)
check("saved and read back", again.deeds.StemBands == 30 and again.ships.Jaeger.work.StemBands == 3)
local other = new("Skiff") other.deeds = c.deeds
check("deeds go along to the next ship, the work does not", Company.stats(other).ram == nil and Company.quote(other, "work", { id = "StemBands" }, "hearthholm").gold == 15 * ShipConfig.hull("Skiff").tier)
local junk = Company.clean({ ship = "Skiff", ships = { Skiff = { work = { StemBands = 99, Nonsense = 2, Caulking = "x" } } }, deeds = { StemBands = 1 / 0, Foo = 3, Caulking = -4 } })
check("a broken save does no harm", junk.ships.Skiff.work.StemBands == 3 and junk.ships.Skiff.work.Nonsense == nil and junk.ships.Skiff.work.Caulking == nil and junk.deeds.Foo == nil and junk.deeds.Caulking == nil and junk.deeds.StemBands == 30)
check("an old save without works", next(Company.clean({ ship = "Skiff", ships = { Skiff = {} } }).deeds) == nil)
check("nonsense asked", Company.quote(c, "work", { id = 5 }, "hearthholm") == nil and Company.quote(c, "work", {}, "hearthholm") == nil)
print(fails == 0 and "ALL OK" or fails .. " FAILED")

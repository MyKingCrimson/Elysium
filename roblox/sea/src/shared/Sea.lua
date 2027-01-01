--!strict
-- Purpose: THE water. Three bodies of it, one above the other, all the same pure functions of place and server time (SeaWater).
--   Sea itself is the sea under the sky (level 0). Sea.under is the sea under the continent (-3,000), Sea.core the ring in the core's hall (-6,400): calm, no tide, their water goes south.
-- Dependencies: SeaWater, SeaField, SeaConfig. Same on server, client and in the offline Luau tool.
-- Public: at(y) -> the water for that height, all = { Sea, under, core }, setClock. Every water has: id, base, bottom, whirlpool (numbers or nil), sunk, height, sample, level, tide, depth, bed, shore, current,
--         region, deepness, open, covers, nextGreat, whirl, rough, place + surface + mercy (drawing), ride (what floats out at sea), setRough, setDisturbances, setBeasts, beasts.
--         Heights are the world's; t is always workspace:GetServerTimeNow(). A place belongs to the water that made it.

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local Field = require(here:WaitForChild("SeaField"))
local SeaWater = require(here:WaitForChild("SeaWater"))

local Sea = SeaWater.build({ id = "upper", base = 0, bottom = Config.Below.Top, field = Field, whirl = Config.Whirls.upper, tide = true }) :: any
Sea.setClock = SeaWater.setClock

Sea.all = { Sea }
for _, own in Config.Below.Waters do
	local water = SeaWater.build({ id = own.id, base = own.base, bottom = own.bottom, field = Field.below(own), whirl = (Config.Whirls :: any)[own.id], tide = false })
	Sea[own.id] = water
	table.insert(Sea.all, water)
end

-- The water somebody at this height has to do with.
function Sea.at(y: number): any
	for _, water in Sea.all do
		if y > water.bottom then
			return water
		end
	end
	return Sea.all[#Sea.all]
end

return Sea

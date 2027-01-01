--!strict
-- Purpose: which sea a patch of oil lies on: the upper one, or one of those under the continent, and which whirlpool carries it there.
-- Dependencies: none of its own; it is handed the Sea module and, for a sea that knows no others, SeaConfig.
-- Public: new(Sea?, SeaConfig?) -> waters; waters:index(y?) -> 1 (upper), 2, 3; waters:of(index) -> sea?; waters:whirl(index, x, z) -> whirl?

local OilWater = {}
OilWater.__index = OilWater

function OilWater.new(sea: any, config: any): any
	local list, old = { sea }, nil
	if sea and sea.at then
		-- the order is the number a patch carries over the network
		for _, below in { sea.under or false, sea.core or false } do
			if below then
				table.insert(list, below)
			end
		end
	elseif config and config.SunlessOurs and config.Whirls then
		old = config.Whirls.upper -- a whirlpool that is not in the sea carries nothing
	end
	return setmetatable({ list = list, many = #list > 1, old = old }, OilWater)
end

function OilWater.index(self: any, y: number?): number
	return if y and self.many then table.find(self.list, self.list[1].at(y)) or 1 else 1
end

function OilWater.of(self: any, index: number): any
	return self.list[index] or self.list[1]
end

function OilWater.whirl(self: any, index: number, x: number, z: number): any
	local w = if self.many then self:of(index).whirlpool else self.old
	return if w and (x - w.x) ^ 2 + (z - w.z) ^ 2 < w.reach ^ 2 then w else nil
end

return OilWater

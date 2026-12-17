--!strict
-- Purpose: quest items the questlines hand out (keys, chits, the road fund chest), in ItemData's item shape.
-- Dependencies: none. ItemData merges this table into ItemData.Items (patch marker [ElysiumLore]), so the
-- inventory, the F2 admin menu and GiveItem all see them like any other item.
-- Public API: returns { [itemId] = itemDef }.

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

return {
	CryptGrateKey = {
		name = "Crypt Grate Key", kind = "quest", rarity = "uncommon", stack = 1, weight = 0.2,
		icon = "charm", iconColor = hex("#8C7A5B"), caption = "Quest",
		desc = "Brannock iron, three generations old. It opens the grate at the foot of the lord's cellar stair.",
		quest = "sealed_keep",
	},
	RoadFundChest = {
		name = "Brewham Road Fund", kind = "quest", rarity = "uncommon", stack = 1, weight = 3,
		icon = "bag", iconColor = hex("#7A5A3A"), caption = "Quest",
		desc = "A small iron-bound chest, heavier than it looks. Every coin in it is owed to the road.",
		quest = "second_pour",
	},
	ReserveStoreChit = {
		name = "Reserve Store Chit", kind = "quest", rarity = "rare", stack = 1, weight = 0.05,
		icon = "roll", iconColor = hex("#B9B2A6"), caption = "Quest",
		desc = "Stamped by a Senior Inquisitor. Shown at the third reservoir, it opens the reserve stores.",
		quest = "eleventh_day",
	},
	ReservoirComponent = {
		name = "Reservoir Component", kind = "quest", rarity = "rare", stack = 1, weight = 4,
		icon = "flask", iconColor = hex("#C2A059"), caption = "Quest",
		desc = "A part of the Wall's reservoirs, warm to the touch. The protocol cannot be carried out without it.",
		quest = "eleventh_day",
	},
}

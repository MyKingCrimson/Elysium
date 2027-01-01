-- Elysium: Ringbearers — item definitions (shared by server and client)
-- Put this ModuleScript in ReplicatedStorage, named "ItemData".
--
-- kind:   "weapon" (equips through the combat system; Weapon = key in WeaponData)
--         "consumable" (Use = what the server does), "currency", "material"
-- rarity: common | uncommon | rare | legendary | unique (colours in ElysiumUI.Rarity)
-- stack:  most of one item a slot holds (1 = does not stack)
-- model:  weapon model name in ReplicatedStorage.Weapons, drawn as the icon
-- icon:   drawn shape for items without a model: coin | flask | roll | loaf | bag
-- weight: carry weight of one; the carry limit is Carry.Base + Strength * Carry.PerStrength
--         + Vigor * Carry.PerVigor
-- capacity: bags add this to the carry limit while carried (only the best bag counts)
-- Text comes from the Elysium world database where the item exists there.

local Items = {
	-- [ElysiumTraverse] the rope hook: carried, not equipped; TraverseData.Grapple holds its numbers
	GrapplingHook = {
		name = "Grappling Hook", kind = "material", rarity = "uncommon", stack = 1,
		icon = "roll", weight = 3, iconColor = Color3.fromHex("#a79f94"),
		caption = "Tool · carried",
		desc = "Three iron flukes on a coil of tarred hemp, the kind Tidewall riggers throw. Carry it and you can cast a line at anything that will hold your weight.",
	},
	Dagger = {
		name = "Dagger", kind = "weapon", rarity = "common", stack = 1,
		weapon = "Dagger", weight = 2, model = "Dagger", iconYaw = 0,
		caption = "Knife · one hand",
		desc = "A short double-edged blade. Fought close and low, with the off hand checking and a kick to make room.",
	},
	Sword = {
		name = "Arming Sword", kind = "weapon", rarity = "common", stack = 1,
		weapon = "Sword", weight = 5, model = "Sword", iconYaw = 0,
		caption = "Sword · one hand",
		desc = "A plain cross-hilted sword of the Orchard smiths. Cuts from the roof, from below and across, and a pommel strike when the binds close.",
	},
	Spear = {
		name = "Infantry Spear", kind = "weapon", rarity = "common", stack = 1,
		weapon = "Spear", weight = 7, model = "Spear", iconYaw = 0,
		caption = "Spear · two hands",
		desc = "Ash shaft, leaf head, iron butt-spike. Keeps a duel at the length you choose.",
	},
	Greataxe = {
		name = "Dane Axe", kind = "weapon", rarity = "common", stack = 1,
		weapon = "Greataxe", weight = 12, model = "Greataxe", iconYaw = 0,
		caption = "Axe · two hands",
		desc = "A broad bit on a long haft. Slow to start, impossible to ignore once it moves.",
	},

	Bandage = {
		name = "Linen Bandage", kind = "consumable", rarity = "common", stack = 10,
		icon = "roll", weight = 0.2, iconColor = Color3.fromHex("#e8ddc8"),
		caption = "Consumable",
		desc = "Clean linen from the tavern in Hearthholm. Binds wounds over a few seconds. Breaks if you are struck.",
		use = { heal = 30, over = 3, needIdle = true, cooldown = 4 },
	},
	Ration = {
		name = "Travel Ration", kind = "consumable", rarity = "common", stack = 10,
		icon = "loaf", weight = 0.5, iconColor = Color3.fromHex("#b98a52"),
		caption = "Consumable",
		desc = "Hard bread and dried apple from the Orchard. Eaten quickly, mends a little.",
		use = { heal = 12, over = 0, needIdle = true, cooldown = 6 },
	},
	PathCoin = {
		name = "Path Coin", kind = "currency", rarity = "uncommon", stack = 99,
		icon = "coin", weight = 0.02, iconColor = Color3.fromHex("#c9a14a"),
		caption = "Coin",
		desc = "Travelers press coins into the Gilded Path for luck. Pressed in at a shrine, one will mark where you wake. (Shrines are not built yet.)",
	},
	WhaleOil = {
		name = "Dwarf Whale Oil", kind = "material", rarity = "rare", stack = 20,
		icon = "flask", weight = 2, iconColor = Color3.fromHex("#6f8fa6"),
		caption = "Material",
		desc = "Rendered oil, a rare trade good. Burns clean and bright; the dwarves will not say how they come by it.",
	},

	Satchel = {
		name = "Traveler's Satchel", kind = "bag", rarity = "uncommon", stack = 1,
		icon = "bag", iconColor = Color3.fromHex("#8a6a44"), weight = 1, capacity = 15,
		caption = "Bag",
		desc = "Waxed leather with a brass buckle. Lets you carry more while it is in your pack.",
	},
	BagOfHolding = {
		name = "Bag of Holding", kind = "bag", rarity = "legendary", stack = 1,
		icon = "bag", iconColor = Color3.fromHex("#6f5a8a"), weight = 1, capacity = 45,
		caption = "Bag",
		desc = "Fey work from the Marketplace beneath Auramvale. Bigger inside than out, and it does not like being asked how.",
	},
}

-- [ElysiumEquip] armor, rings and accessories are defined in EquipmentData
do
	local ok, EQ = pcall(function() return require(script.Parent:WaitForChild("EquipmentData", 10)) end)
	if ok and EQ then
		for id, def in pairs(EQ.Items) do
			if not def.locked then Items[id] = def end
		end
	end
end

-- [ElysiumLore] quest items (ReplicatedStorage.Lore.LoreItems)
do
	local lore = script.Parent:WaitForChild("Lore", 5)
	local m = lore and lore:FindFirstChild("LoreItems")
	if m then
		local ok, L = pcall(require, m)
		if ok and type(L) == "table" then
			for id, def in pairs(L) do Items[id] = def end
		end
	end
end

-- [ElysiumLeviathans] salvage, heart-bones and great ship parts (ReplicatedStorage.Leviathans.LeviathanItems)
do
	local set = script.Parent:WaitForChild("Leviathans", 5)
	local m = set and set:FindFirstChild("LeviathanItems")
	if m then
		local ok, L = pcall(require, m)
		if ok and type(L) == "table" then
			for id, def in pairs(L.Items) do Items[id] = def end
		end
	end
end -- [ElysiumLeviathans] end

-- What a new Ringbearer starts with. bar = hotbar slots (keys 1-9), bag = backpack.
local Starter = {
	bar = { { "Dagger", 1 }, { "Sword", 1 }, { "Spear", 1 }, { "Greataxe", 1 }, { "Bandage", 5 } },
	bag = { { "Ration", 3 }, { "PathCoin", 3 }, { "WhaleOil", 1 } },
	active = 2, -- hotbar slot held at spawn (the sword, matching the combat default)
}

return {
	Items = Items,
	Starter = Starter,
	BagSize = 24,
	BarSize = 9,
	-- display order when sorting the backpack
	KindOrder = { weapon = 1, armor = 2, ring = 3, accessory = 4, consumable = 5, bag = 6, material = 7, currency = 8, quest = 9 }, -- [ElysiumLore] quest
	-- carry limit; over it you slow down, well over it you crawl
	Carry = { Base = 40, PerStrength = 3, PerVigor = 1, Slow = 4, HeavyAt = 1.5, HeavySlow = 8 },
	-- dying (without shattering the ring) drops some of the pack in a pouch;
	-- the hotbar is kept
	DeathLoss = { Chance = 0.35, PouchSeconds = 120 },
}

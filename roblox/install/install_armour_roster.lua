-- Elysium: armour roster data (hunting and lore items, forged armour in four cuts, Steelmaw's two-skill recipes, optional thigh guards, race parts under armour). Edit mode. Safe to run again.
local SS = game:GetService("ServerStorage")
local lines = {}
local function note(text) table.insert(lines, text) end
local function find(name)
	local found
	for _, d in ipairs(game:GetDescendants()) do
		local ok, isModule = pcall(function() return d:IsA("LuaSourceContainer") and d.Name == name end)
		if ok and isModule and not d:IsDescendantOf(SS) then
			if found then note(name .. ": more than one copy, not patched: " .. d:GetFullName()) end
			found = found or d
		end
	end
	return found
end
-- Replaces `old` by `new` once; reports when the place already has it or has drifted.
local function hunk(name, index, old, new)
	local m = find(name)
	if not m then note(name .. ": NOT FOUND") return end
	local src = m.Source
	if string.find(src, new, 1, true) then note(name .. " hunk " .. index .. ": already in place") return end
	local a, b = string.find(src, old, 1, true)
	if not a then note(name .. " hunk " .. index .. ": NOT APPLIED (the place differs here)") return end
	m.Source = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
	note(name .. " hunk " .. index .. ": applied")
end

-- Hide and lore armour items, in EquipmentData. The outfits' block sits before the armour sets', and both before the belts.
do
	local m = find("EquipmentData")
	local block = [==[	-- [ArmourSets] hide and lore armour (roblox/tools/make_armour_items.py). Stats are first proposals.
	HareHelm = {
		name = "Harehide Rider Helm", kind = "armor", slot = "Helmet", set = "Hare", rarity = "common", stack = 1, weight = 0.6, hidesHair = true,
		caption = "Helmet · leather",
		desc = "A fawn riding jacket and a cap with long ear flaps. Light enough to run in.",
		stats = { Armor = 2, Speed = 0.1 },
		look = { set = "Hare", style = "leather", color = hex("#ffffff"), helm = "HareHelm" },
	},
	HareChest = {
		name = "Harehide Rider Jacket", kind = "armor", slot = "Chest", set = "Hare", rarity = "common", stack = 1, weight = 1.8,
		caption = "Chestpiece · leather",
		desc = "A fawn riding jacket and a cap with long ear flaps. Light enough to run in.",
		stats = { Armor = 4, Poise = 1, Speed = 0.1 },
		look = { set = "Hare", style = "leather", color = hex("#ffffff") },
	},
	HareGloves = {
		name = "Harehide Rider Gloves", kind = "armor", slot = "Gloves", set = "Hare", rarity = "common", stack = 1, weight = 0.4,
		caption = "Gloves · leather",
		desc = "A fawn riding jacket and a cap with long ear flaps. Light enough to run in.",
		stats = { Armor = 1, Speed = 0.1 },
		look = { set = "Hare", style = "leather", color = hex("#ffffff") },
	},
	HareGreaves = {
		name = "Harehide Rider Greaves", kind = "armor", slot = "Pants", set = "Hare", rarity = "common", stack = 1, weight = 0.7,
		caption = "Pants · leather",
		desc = "A fawn riding jacket and a cap with long ear flaps. Light enough to run in.",
		stats = { Armor = 2, Speed = 0.1 },
		look = { set = "Hare", style = "leather", color = hex("#ffffff") },
	},
	HareBoots = {
		name = "Harehide Rider Boots", kind = "armor", slot = "Boots", set = "Hare", rarity = "common", stack = 1, weight = 0.5,
		caption = "Boots · leather",
		desc = "A fawn riding jacket and a cap with long ear flaps. Light enough to run in.",
		stats = { Armor = 1, Speed = 0.1 },
		look = { set = "Hare", style = "leather", color = hex("#ffffff") },
	},
	DeerHelm = {
		name = "Stalker's Suede Helm", kind = "armor", slot = "Helmet", set = "Deer", rarity = "common", stack = 1, weight = 0.9, hidesHair = true,
		caption = "Helmet · leather",
		desc = "Knee-length suede and a soft hat banded with stag tines. Quiet in the brush.",
		stats = { Armor = 3, Poise = 1, Speed = 0.05 },
		look = { set = "Deer", style = "leather", color = hex("#ffffff"), helm = "DeerHelm" },
	},
	DeerChest = {
		name = "Stalker's Suede Coat", kind = "armor", slot = "Chest", set = "Deer", rarity = "common", stack = 1, weight = 2.7,
		caption = "Chestpiece · leather",
		desc = "Knee-length suede and a soft hat banded with stag tines. Quiet in the brush.",
		stats = { Armor = 6, Poise = 2, Speed = 0.05 },
		look = { set = "Deer", style = "leather", color = hex("#ffffff") },
	},
	DeerGloves = {
		name = "Stalker's Suede Gloves", kind = "armor", slot = "Gloves", set = "Deer", rarity = "common", stack = 1, weight = 0.6,
		caption = "Gloves · leather",
		desc = "Knee-length suede and a soft hat banded with stag tines. Quiet in the brush.",
		stats = { Armor = 1, Speed = 0.05 },
		look = { set = "Deer", style = "leather", color = hex("#ffffff") },
	},
	DeerGreaves = {
		name = "Stalker's Suede Greaves", kind = "armor", slot = "Pants", set = "Deer", rarity = "common", stack = 1, weight = 1.1,
		caption = "Pants · leather",
		desc = "Knee-length suede and a soft hat banded with stag tines. Quiet in the brush.",
		stats = { Armor = 3, Poise = 1, Speed = 0.05 },
		look = { set = "Deer", style = "leather", color = hex("#ffffff") },
	},
	DeerBoots = {
		name = "Stalker's Suede Boots", kind = "armor", slot = "Boots", set = "Deer", rarity = "common", stack = 1, weight = 0.7,
		caption = "Boots · leather",
		desc = "Knee-length suede and a soft hat banded with stag tines. Quiet in the brush.",
		stats = { Armor = 1, Speed = 0.05 },
		look = { set = "Deer", style = "leather", color = hex("#ffffff") },
	},
	BoarHelm = {
		name = "Bristleback Helm", kind = "armor", slot = "Helmet", set = "Boar", rarity = "uncommon", stack = 1, weight = 1.3, hidesHair = true,
		caption = "Helmet · leather",
		desc = "Oxblood leather, double-breasted, crossed tusks at the throat. It takes a blow like its first owner.",
		stats = { Armor = 4, Poise = 3 },
		look = { set = "Boar", style = "leather", color = hex("#ffffff"), helm = "BoarHelm" },
	},
	BoarChest = {
		name = "Bristleback Coat", kind = "armor", slot = "Chest", set = "Boar", rarity = "uncommon", stack = 1, weight = 4,
		caption = "Chestpiece · leather",
		desc = "Oxblood leather, double-breasted, crossed tusks at the throat. It takes a blow like its first owner.",
		stats = { Armor = 8, Poise = 4 },
		look = { set = "Boar", style = "leather", color = hex("#ffffff") },
	},
	BoarGloves = {
		name = "Bristleback Gloves", kind = "armor", slot = "Gloves", set = "Boar", rarity = "uncommon", stack = 1, weight = 0.9,
		caption = "Gloves · leather",
		desc = "Oxblood leather, double-breasted, crossed tusks at the throat. It takes a blow like its first owner.",
		stats = { Armor = 2, Poise = 2 },
		look = { set = "Boar", style = "leather", color = hex("#ffffff") },
	},
	BoarGreaves = {
		name = "Bristleback Greaves", kind = "armor", slot = "Pants", set = "Boar", rarity = "uncommon", stack = 1, weight = 1.6,
		caption = "Pants · leather",
		desc = "Oxblood leather, double-breasted, crossed tusks at the throat. It takes a blow like its first owner.",
		stats = { Armor = 4, Poise = 2 },
		look = { set = "Boar", style = "leather", color = hex("#ffffff") },
	},
	BoarBoots = {
		name = "Bristleback Boots", kind = "armor", slot = "Boots", set = "Boar", rarity = "uncommon", stack = 1, weight = 1.1,
		caption = "Boots · leather",
		desc = "Oxblood leather, double-breasted, crossed tusks at the throat. It takes a blow like its first owner.",
		stats = { Armor = 2, Poise = 2 },
		look = { set = "Boar", style = "leather", color = hex("#ffffff") },
	},
	WolfHelm = {
		name = "Greycoat Helm", kind = "armor", slot = "Helmet", set = "Wolf", rarity = "uncommon", stack = 1, weight = 1.1, hidesHair = true,
		caption = "Helmet · leather",
		desc = "Smoke-grey, collar up, a wolf's muzzle over the mouth. Packs give it a wide berth.",
		stats = { Armor = 4, Poise = 1, Resolve = 1 },
		look = { set = "Wolf", style = "leather", color = hex("#ffffff"), helm = "WolfHelm" },
	},
	WolfChest = {
		name = "Greycoat", kind = "armor", slot = "Chest", set = "Wolf", rarity = "uncommon", stack = 1, weight = 3.1,
		caption = "Chestpiece · leather",
		desc = "Smoke-grey, collar up, a wolf's muzzle over the mouth. Packs give it a wide berth.",
		stats = { Armor = 8, Poise = 3, Resolve = 1 },
		look = { set = "Wolf", style = "leather", color = hex("#ffffff") },
	},
	WolfGloves = {
		name = "Greycoat Gloves", kind = "armor", slot = "Gloves", set = "Wolf", rarity = "uncommon", stack = 1, weight = 0.7,
		caption = "Gloves · leather",
		desc = "Smoke-grey, collar up, a wolf's muzzle over the mouth. Packs give it a wide berth.",
		stats = { Armor = 2, Poise = 1, Resolve = 1 },
		look = { set = "Wolf", style = "leather", color = hex("#ffffff") },
	},
	WolfGreaves = {
		name = "Greycoat Greaves", kind = "armor", slot = "Pants", set = "Wolf", rarity = "uncommon", stack = 1, weight = 1.3,
		caption = "Pants · leather",
		desc = "Smoke-grey, collar up, a wolf's muzzle over the mouth. Packs give it a wide berth.",
		stats = { Armor = 3, Poise = 1, Resolve = 1 },
		look = { set = "Wolf", style = "leather", color = hex("#ffffff") },
	},
	WolfBoots = {
		name = "Greycoat Boots", kind = "armor", slot = "Boots", set = "Wolf", rarity = "uncommon", stack = 1, weight = 0.8,
		caption = "Boots · leather",
		desc = "Smoke-grey, collar up, a wolf's muzzle over the mouth. Packs give it a wide berth.",
		stats = { Armor = 2, Poise = 1, Resolve = 1 },
		look = { set = "Wolf", style = "leather", color = hex("#ffffff") },
	},
	BearHelm = {
		name = "Bearhide Greatcoat Helm", kind = "armor", slot = "Helmet", set = "Bear", rarity = "rare", stack = 1, weight = 1.9, hidesHair = true,
		caption = "Helmet · leather",
		desc = "Umber leather under a bear's mantle, claws at the throat. Berserkers swear it remembers.",
		stats = { Armor = 5, Poise = 2, Health = 4 },
		look = { set = "Bear", style = "leather", color = hex("#ffffff"), helm = "BearHelm" },
	},
	BearChest = {
		name = "Bearhide Greatcoat", kind = "armor", slot = "Chest", set = "Bear", rarity = "rare", stack = 1, weight = 5.9,
		caption = "Chestpiece · leather",
		desc = "Umber leather under a bear's mantle, claws at the throat. Berserkers swear it remembers.",
		stats = { Armor = 11, Poise = 5, Health = 4 },
		look = { set = "Bear", style = "leather", color = hex("#ffffff") },
	},
	BearGloves = {
		name = "Bearhide Greatcoat Gloves", kind = "armor", slot = "Gloves", set = "Bear", rarity = "rare", stack = 1, weight = 1.3,
		caption = "Gloves · leather",
		desc = "Umber leather under a bear's mantle, claws at the throat. Berserkers swear it remembers.",
		stats = { Armor = 3, Poise = 1, Health = 4 },
		look = { set = "Bear", style = "leather", color = hex("#ffffff") },
	},
	BearGreaves = {
		name = "Bearhide Greatcoat Greaves", kind = "armor", slot = "Pants", set = "Bear", rarity = "rare", stack = 1, weight = 2.3,
		caption = "Pants · leather",
		desc = "Umber leather under a bear's mantle, claws at the throat. Berserkers swear it remembers.",
		stats = { Armor = 5, Poise = 2, Health = 4 },
		look = { set = "Bear", style = "leather", color = hex("#ffffff") },
	},
	BearBoots = {
		name = "Bearhide Greatcoat Boots", kind = "armor", slot = "Boots", set = "Bear", rarity = "rare", stack = 1, weight = 1.6,
		caption = "Boots · leather",
		desc = "Umber leather under a bear's mantle, claws at the throat. Berserkers swear it remembers.",
		stats = { Armor = 3, Poise = 1, Health = 4 },
		look = { set = "Bear", style = "leather", color = hex("#ffffff") },
	},
	AlphaWolfHelm = {
		name = "Alpha's Greatcoat Helm", kind = "armor", slot = "Helmet", set = "AlphaWolf", rarity = "rare", stack = 1, weight = 1.2, hidesHair = true,
		caption = "Helmet · leather",
		desc = "Near black, lined in wine, a wide hood, white-tipped fur and one fang on a chain. Taken from the one the pack followed.",
		stats = { Armor = 4, Poise = 2, Resolve = 2 },
		look = { set = "AlphaWolf", style = "leather", color = hex("#ffffff"), helm = "AlphaWolfHelm" },
	},
	AlphaWolfChest = {
		name = "Alpha's Greatcoat", kind = "armor", slot = "Chest", set = "AlphaWolf", rarity = "rare", stack = 1, weight = 3.6,
		caption = "Chestpiece · leather",
		desc = "Near black, lined in wine, a wide hood, white-tipped fur and one fang on a chain. Taken from the one the pack followed.",
		stats = { Armor = 9, Poise = 4, Resolve = 2 },
		look = { set = "AlphaWolf", style = "leather", color = hex("#ffffff") },
	},
	AlphaWolfGloves = {
		name = "Alpha's Greatcoat Gloves", kind = "armor", slot = "Gloves", set = "AlphaWolf", rarity = "rare", stack = 1, weight = 0.8,
		caption = "Gloves · leather",
		desc = "Near black, lined in wine, a wide hood, white-tipped fur and one fang on a chain. Taken from the one the pack followed.",
		stats = { Armor = 2, Poise = 1, Resolve = 2 },
		look = { set = "AlphaWolf", style = "leather", color = hex("#ffffff") },
	},
	AlphaWolfGreaves = {
		name = "Alpha's Greatcoat Greaves", kind = "armor", slot = "Pants", set = "AlphaWolf", rarity = "rare", stack = 1, weight = 1.4,
		caption = "Pants · leather",
		desc = "Near black, lined in wine, a wide hood, white-tipped fur and one fang on a chain. Taken from the one the pack followed.",
		stats = { Armor = 4, Poise = 2, Resolve = 2 },
		look = { set = "AlphaWolf", style = "leather", color = hex("#ffffff") },
	},
	AlphaWolfBoots = {
		name = "Alpha's Greatcoat Boots", kind = "armor", slot = "Boots", set = "AlphaWolf", rarity = "rare", stack = 1, weight = 1,
		caption = "Boots · leather",
		desc = "Near black, lined in wine, a wide hood, white-tipped fur and one fang on a chain. Taken from the one the pack followed.",
		stats = { Armor = 2, Poise = 1, Resolve = 2 },
		look = { set = "AlphaWolf", style = "leather", color = hex("#ffffff") },
	},
	MoonmarkedHelm = {
		name = "Moonmarked Greatcoat Helm", kind = "armor", slot = "Helmet", set = "Moonmarked", rarity = "legendary", stack = 1, weight = 1.2, hidesHair = true,
		caption = "Helmet · leather",
		desc = "Ash-blue to the ankle, stitched with the moon's phases. The collar rises over the mouth at night.",
		stats = { Armor = 5, Poise = 2, Ward = 2 },
		look = { set = "Moonmarked", style = "leather", color = hex("#ffffff"), helm = "MoonmarkedHelm" },
	},
	MoonmarkedChest = {
		name = "Moonmarked Greatcoat", kind = "armor", slot = "Chest", set = "Moonmarked", rarity = "legendary", stack = 1, weight = 3.6,
		caption = "Chestpiece · leather",
		desc = "Ash-blue to the ankle, stitched with the moon's phases. The collar rises over the mouth at night.",
		stats = { Armor = 10, Poise = 4, Ward = 2 },
		look = { set = "Moonmarked", style = "leather", color = hex("#ffffff") },
	},
	MoonmarkedGloves = {
		name = "Moonmarked Greatcoat Gloves", kind = "armor", slot = "Gloves", set = "Moonmarked", rarity = "legendary", stack = 1, weight = 0.8,
		caption = "Gloves · leather",
		desc = "Ash-blue to the ankle, stitched with the moon's phases. The collar rises over the mouth at night.",
		stats = { Armor = 2, Poise = 1, Ward = 2 },
		look = { set = "Moonmarked", style = "leather", color = hex("#ffffff") },
	},
	MoonmarkedGreaves = {
		name = "Moonmarked Greatcoat Greaves", kind = "armor", slot = "Pants", set = "Moonmarked", rarity = "legendary", stack = 1, weight = 1.4,
		caption = "Pants · leather",
		desc = "Ash-blue to the ankle, stitched with the moon's phases. The collar rises over the mouth at night.",
		stats = { Armor = 4, Poise = 2, Ward = 2 },
		look = { set = "Moonmarked", style = "leather", color = hex("#ffffff") },
	},
	MoonmarkedBoots = {
		name = "Moonmarked Greatcoat Boots", kind = "armor", slot = "Boots", set = "Moonmarked", rarity = "legendary", stack = 1, weight = 1,
		caption = "Boots · leather",
		desc = "Ash-blue to the ankle, stitched with the moon's phases. The collar rises over the mouth at night.",
		stats = { Armor = 2, Poise = 1, Ward = 2 },
		look = { set = "Moonmarked", style = "leather", color = hex("#ffffff") },
	},
	SteelmawHelm = {
		name = "Steelmaw Helm", kind = "armor", slot = "Helmet", set = "Steelmaw", rarity = "rare", stack = 1, weight = 2.2, hidesHair = true,
		caption = "Helmet · plate",
		desc = "Forged steel laced to wolf hide, closed below by the wolf's own jaw. It took a smith and a hunter, or one stubborn enough to be both.",
		stats = { Armor = 6, Poise = 3, Resolve = 1 },
		look = { set = "Steelmaw", style = "plate", color = hex("#ffffff"), helm = "SteelmawHelm" },
	},
	SteelmawChest = {
		name = "Steelmaw Harness", kind = "armor", slot = "Chest", set = "Steelmaw", rarity = "rare", stack = 1, weight = 6.8,
		caption = "Chestpiece · plate",
		desc = "Forged steel laced to wolf hide, closed below by the wolf's own jaw. It took a smith and a hunter, or one stubborn enough to be both.",
		stats = { Armor = 13, Poise = 5, Resolve = 1, Speed = -0.4 },
		look = { set = "Steelmaw", style = "plate", color = hex("#ffffff") },
	},
	SteelmawGloves = {
		name = "Steelmaw Gloves", kind = "armor", slot = "Gloves", set = "Steelmaw", rarity = "rare", stack = 1, weight = 1.5,
		caption = "Gloves · plate",
		desc = "Forged steel laced to wolf hide, closed below by the wolf's own jaw. It took a smith and a hunter, or one stubborn enough to be both.",
		stats = { Armor = 3, Poise = 1, Resolve = 1 },
		look = { set = "Steelmaw", style = "plate", color = hex("#ffffff") },
	},
	SteelmawGreaves = {
		name = "Steelmaw Greaves", kind = "armor", slot = "Pants", set = "Steelmaw", rarity = "rare", stack = 1, weight = 2.7,
		caption = "Pants · plate",
		desc = "Forged steel laced to wolf hide, closed below by the wolf's own jaw. It took a smith and a hunter, or one stubborn enough to be both.",
		stats = { Armor = 5, Poise = 2, Resolve = 1 },
		look = { set = "Steelmaw", style = "plate", color = hex("#ffffff") },
	},
	SteelmawBoots = {
		name = "Steelmaw Boots", kind = "armor", slot = "Boots", set = "Steelmaw", rarity = "rare", stack = 1, weight = 1.8,
		caption = "Boots · plate",
		desc = "Forged steel laced to wolf hide, closed below by the wolf's own jaw. It took a smith and a hunter, or one stubborn enough to be both.",
		stats = { Armor = 3, Poise = 1, Resolve = 1 },
		look = { set = "Steelmaw", style = "plate", color = hex("#ffffff") },
	},
	WallPaladinHelm = {
		name = "Wall Paladin Helm", kind = "armor", slot = "Helmet", set = "WallPaladin", rarity = "legendary", stack = 1, weight = 3.9, hidesHair = true,
		caption = "Helmet · plate",
		desc = "Plate charged by small reservoirs and a cleric's prayer. On the Wall it glows like moving gold.",
		stats = { Armor = 8, Poise = 4, Ward = 2 },
		look = { set = "WallPaladin", style = "plate", color = hex("#FFE6A0"), helm = "WallPaladinHelm" },
	},
	WallPaladinChest = {
		name = "Wall Paladin Harness", kind = "armor", slot = "Chest", set = "WallPaladin", rarity = "legendary", stack = 1, weight = 11.7,
		caption = "Chestpiece · plate",
		desc = "Plate charged by small reservoirs and a cleric's prayer. On the Wall it glows like moving gold.",
		stats = { Armor = 17, Poise = 8, Ward = 2, Speed = -0.4 },
		look = { set = "WallPaladin", style = "plate", color = hex("#FFE6A0") },
	},
	WallPaladinGloves = {
		name = "Wall Paladin Gloves", kind = "armor", slot = "Gloves", set = "WallPaladin", rarity = "legendary", stack = 1, weight = 2.6,
		caption = "Gloves · plate",
		desc = "Plate charged by small reservoirs and a cleric's prayer. On the Wall it glows like moving gold.",
		stats = { Armor = 4, Poise = 2, Ward = 2 },
		look = { set = "WallPaladin", style = "plate", color = hex("#FFE6A0") },
	},
	WallPaladinGreaves = {
		name = "Wall Paladin Greaves", kind = "armor", slot = "Pants", set = "WallPaladin", rarity = "legendary", stack = 1, weight = 4.7,
		caption = "Pants · plate",
		desc = "Plate charged by small reservoirs and a cleric's prayer. On the Wall it glows like moving gold.",
		stats = { Armor = 7, Poise = 4, Ward = 2 },
		look = { set = "WallPaladin", style = "plate", color = hex("#FFE6A0") },
	},
	WallPaladinBoots = {
		name = "Wall Paladin Boots", kind = "armor", slot = "Boots", set = "WallPaladin", rarity = "legendary", stack = 1, weight = 3.1,
		caption = "Boots · plate",
		desc = "Plate charged by small reservoirs and a cleric's prayer. On the Wall it glows like moving gold.",
		stats = { Armor = 4, Poise = 2, Ward = 2 },
		look = { set = "WallPaladin", style = "plate", color = hex("#FFE6A0") },
	},
	InquisitorHelm = {
		name = "Inquisitor Helm", kind = "armor", slot = "Helmet", set = "Inquisitor", rarity = "rare", stack = 1, weight = 1.2, hidesHair = true,
		caption = "Helmet · leather",
		desc = "Black coat, iron seal, red cord. It is meant to be seen arriving.",
		stats = { Armor = 4, Poise = 1, Ward = 2 },
		look = { set = "Inquisitor", style = "leather", color = hex("#C8223A"), helm = "InquisitorHelm" },
	},
	InquisitorChest = {
		name = "Inquisitor Jerkin", kind = "armor", slot = "Chest", set = "Inquisitor", rarity = "rare", stack = 1, weight = 3.6,
		caption = "Chestpiece · leather",
		desc = "Black coat, iron seal, red cord. It is meant to be seen arriving.",
		stats = { Armor = 8, Poise = 3, Ward = 2 },
		look = { set = "Inquisitor", style = "leather", color = hex("#C8223A") },
	},
	InquisitorGloves = {
		name = "Inquisitor Gloves", kind = "armor", slot = "Gloves", set = "Inquisitor", rarity = "rare", stack = 1, weight = 0.8,
		caption = "Gloves · leather",
		desc = "Black coat, iron seal, red cord. It is meant to be seen arriving.",
		stats = { Armor = 2, Poise = 1, Ward = 2 },
		look = { set = "Inquisitor", style = "leather", color = hex("#C8223A") },
	},
	InquisitorGreaves = {
		name = "Inquisitor Greaves", kind = "armor", slot = "Pants", set = "Inquisitor", rarity = "rare", stack = 1, weight = 1.4,
		caption = "Pants · leather",
		desc = "Black coat, iron seal, red cord. It is meant to be seen arriving.",
		stats = { Armor = 3, Poise = 1, Ward = 2 },
		look = { set = "Inquisitor", style = "leather", color = hex("#C8223A") },
	},
	InquisitorBoots = {
		name = "Inquisitor Boots", kind = "armor", slot = "Boots", set = "Inquisitor", rarity = "rare", stack = 1, weight = 1,
		caption = "Boots · leather",
		desc = "Black coat, iron seal, red cord. It is meant to be seen arriving.",
		stats = { Armor = 2, Poise = 1, Ward = 2 },
		look = { set = "Inquisitor", style = "leather", color = hex("#C8223A") },
	},
	ViaticHelm = {
		name = "Viatic Pilgrim Helm", kind = "armor", slot = "Helmet", set = "Viatic", rarity = "uncommon", stack = 1, weight = 0.8, hidesHair = true,
		caption = "Helmet · cloth",
		desc = "A road priest's hat and mantle, hung with charms from every waystation passed.",
		stats = { Armor = 2, Poise = 1, Resolve = 1 },
		look = { set = "Viatic", style = "cloth", color = hex("#E8C070"), helm = "ViaticHelm" },
	},
	ViaticChest = {
		name = "Viatic Pilgrim Jerkin", kind = "armor", slot = "Chest", set = "Viatic", rarity = "uncommon", stack = 1, weight = 2.2,
		caption = "Chestpiece · cloth",
		desc = "A road priest's hat and mantle, hung with charms from every waystation passed.",
		stats = { Armor = 4, Poise = 1, Resolve = 1 },
		look = { set = "Viatic", style = "cloth", color = hex("#E8C070") },
	},
	ViaticGloves = {
		name = "Viatic Pilgrim Gloves", kind = "armor", slot = "Gloves", set = "Viatic", rarity = "uncommon", stack = 1, weight = 0.5,
		caption = "Gloves · cloth",
		desc = "A road priest's hat and mantle, hung with charms from every waystation passed.",
		stats = { Armor = 1, Resolve = 1 },
		look = { set = "Viatic", style = "cloth", color = hex("#E8C070") },
	},
	ViaticGreaves = {
		name = "Viatic Pilgrim Greaves", kind = "armor", slot = "Pants", set = "Viatic", rarity = "uncommon", stack = 1, weight = 0.9,
		caption = "Pants · cloth",
		desc = "A road priest's hat and mantle, hung with charms from every waystation passed.",
		stats = { Armor = 2, Poise = 1, Resolve = 1 },
		look = { set = "Viatic", style = "cloth", color = hex("#E8C070") },
	},
	ViaticBoots = {
		name = "Viatic Pilgrim Boots", kind = "armor", slot = "Boots", set = "Viatic", rarity = "uncommon", stack = 1, weight = 0.6,
		caption = "Boots · cloth",
		desc = "A road priest's hat and mantle, hung with charms from every waystation passed.",
		stats = { Armor = 1, Resolve = 1 },
		look = { set = "Viatic", style = "cloth", color = hex("#E8C070") },
	},
	LeviathanHelm = {
		name = "Leviathan Bone Helm", kind = "armor", slot = "Helmet", set = "Leviathan", rarity = "rare", stack = 1, weight = 2.2, hidesHair = true,
		caption = "Helmet · mail",
		desc = "Siren's End armour of old leviathan bone, handed down from a founder's kill and sealed like a ship's hull.",
		stats = { Armor = 6, Poise = 3 },
		look = { set = "Leviathan", style = "mail", color = hex("#7FD0D8"), helm = "LeviathanHelm" },
	},
	LeviathanChest = {
		name = "Leviathan Bone Harness", kind = "armor", slot = "Chest", set = "Leviathan", rarity = "rare", stack = 1, weight = 6.8,
		caption = "Chestpiece · mail",
		desc = "Siren's End armour of old leviathan bone, handed down from a founder's kill and sealed like a ship's hull.",
		stats = { Armor = 12, Poise = 6, Speed = -0.2 },
		look = { set = "Leviathan", style = "mail", color = hex("#7FD0D8") },
	},
	LeviathanGloves = {
		name = "Leviathan Bone Gloves", kind = "armor", slot = "Gloves", set = "Leviathan", rarity = "rare", stack = 1, weight = 1.5,
		caption = "Gloves · mail",
		desc = "Siren's End armour of old leviathan bone, handed down from a founder's kill and sealed like a ship's hull.",
		stats = { Armor = 3, Poise = 2 },
		look = { set = "Leviathan", style = "mail", color = hex("#7FD0D8") },
	},
	LeviathanGreaves = {
		name = "Leviathan Bone Greaves", kind = "armor", slot = "Pants", set = "Leviathan", rarity = "rare", stack = 1, weight = 2.7,
		caption = "Pants · mail",
		desc = "Siren's End armour of old leviathan bone, handed down from a founder's kill and sealed like a ship's hull.",
		stats = { Armor = 5, Poise = 3 },
		look = { set = "Leviathan", style = "mail", color = hex("#7FD0D8") },
	},
	LeviathanBoots = {
		name = "Leviathan Bone Boots", kind = "armor", slot = "Boots", set = "Leviathan", rarity = "rare", stack = 1, weight = 1.8,
		caption = "Boots · mail",
		desc = "Siren's End armour of old leviathan bone, handed down from a founder's kill and sealed like a ship's hull.",
		stats = { Armor = 3, Poise = 2 },
		look = { set = "Leviathan", style = "mail", color = hex("#7FD0D8") },
	},
	StormWallHelm = {
		name = "StormWall Guard Helm", kind = "armor", slot = "Helmet", set = "StormWall", rarity = "rare", stack = 1, weight = 2.7, hidesHair = true,
		caption = "Helmet · plate",
		desc = "Granite-grey steel and green copper. Every helm carries a rod, as every roof does.",
		stats = { Armor = 6, Poise = 3, Ward = 1 },
		look = { set = "StormWall", style = "plate", color = hex("#BFE8FF"), helm = "StormWallHelm" },
	},
	StormWallChest = {
		name = "StormWall Guard Harness", kind = "armor", slot = "Chest", set = "StormWall", rarity = "rare", stack = 1, weight = 8.1,
		caption = "Chestpiece · plate",
		desc = "Granite-grey steel and green copper. Every helm carries a rod, as every roof does.",
		stats = { Armor = 13, Poise = 6, Ward = 1, Speed = -0.4 },
		look = { set = "StormWall", style = "plate", color = hex("#BFE8FF") },
	},
	StormWallGloves = {
		name = "StormWall Guard Gloves", kind = "armor", slot = "Gloves", set = "StormWall", rarity = "rare", stack = 1, weight = 1.8,
		caption = "Gloves · plate",
		desc = "Granite-grey steel and green copper. Every helm carries a rod, as every roof does.",
		stats = { Armor = 3, Poise = 1, Ward = 1 },
		look = { set = "StormWall", style = "plate", color = hex("#BFE8FF") },
	},
	StormWallGreaves = {
		name = "StormWall Guard Greaves", kind = "armor", slot = "Pants", set = "StormWall", rarity = "rare", stack = 1, weight = 3.2,
		caption = "Pants · plate",
		desc = "Granite-grey steel and green copper. Every helm carries a rod, as every roof does.",
		stats = { Armor = 6, Poise = 3, Ward = 1 },
		look = { set = "StormWall", style = "plate", color = hex("#BFE8FF") },
	},
	StormWallBoots = {
		name = "StormWall Guard Boots", kind = "armor", slot = "Boots", set = "StormWall", rarity = "rare", stack = 1, weight = 2.2,
		caption = "Boots · plate",
		desc = "Granite-grey steel and green copper. Every helm carries a rod, as every roof does.",
		stats = { Armor = 3, Poise = 1, Ward = 1 },
		look = { set = "StormWall", style = "plate", color = hex("#BFE8FF") },
	},
	AstorreHelm = {
		name = "Astorre Deepguard Helm", kind = "armor", slot = "Helmet", set = "Astorre", rarity = "legendary", stack = 1, weight = 4.2, hidesHair = true,
		caption = "Helmet · plate",
		desc = "Dwarven plate from under the mountain, rune-banded, its mask forged with a braided beard.",
		stats = { Armor = 8, Poise = 4, Health = 4 },
		look = { set = "Astorre", style = "plate", color = hex("#FF9A3C"), helm = "AstorreHelm" },
	},
	AstorreChest = {
		name = "Astorre Deepguard Harness", kind = "armor", slot = "Chest", set = "Astorre", rarity = "legendary", stack = 1, weight = 12.6,
		caption = "Chestpiece · plate",
		desc = "Dwarven plate from under the mountain, rune-banded, its mask forged with a braided beard.",
		stats = { Armor = 18, Poise = 9, Health = 4, Speed = -0.4 },
		look = { set = "Astorre", style = "plate", color = hex("#FF9A3C") },
	},
	AstorreGloves = {
		name = "Astorre Deepguard Gloves", kind = "armor", slot = "Gloves", set = "Astorre", rarity = "legendary", stack = 1, weight = 2.8,
		caption = "Gloves · plate",
		desc = "Dwarven plate from under the mountain, rune-banded, its mask forged with a braided beard.",
		stats = { Armor = 4, Poise = 2, Health = 4 },
		look = { set = "Astorre", style = "plate", color = hex("#FF9A3C") },
	},
	AstorreGreaves = {
		name = "Astorre Deepguard Greaves", kind = "armor", slot = "Pants", set = "Astorre", rarity = "legendary", stack = 1, weight = 5,
		caption = "Pants · plate",
		desc = "Dwarven plate from under the mountain, rune-banded, its mask forged with a braided beard.",
		stats = { Armor = 8, Poise = 4, Health = 4 },
		look = { set = "Astorre", style = "plate", color = hex("#FF9A3C") },
	},
	AstorreBoots = {
		name = "Astorre Deepguard Boots", kind = "armor", slot = "Boots", set = "Astorre", rarity = "legendary", stack = 1, weight = 3.4,
		caption = "Boots · plate",
		desc = "Dwarven plate from under the mountain, rune-banded, its mask forged with a braided beard.",
		stats = { Armor = 4, Poise = 2, Health = 4 },
		look = { set = "Astorre", style = "plate", color = hex("#FF9A3C") },
	},
	FellLegionHelm = {
		name = "Fell-Legion Helm", kind = "armor", slot = "Helmet", set = "FellLegion", rarity = "legendary", stack = 1, weight = 3.3, hidesHair = true,
		caption = "Helmet · plate",
		desc = "Black iron from the City of Kairos. Fell-fire burns in the seams and behind the mask.",
		stats = { Armor = 7, Poise = 3, Resolve = 2 },
		look = { set = "FellLegion", style = "plate", color = hex("#5CFF8A"), helm = "FellLegionHelm" },
	},
	FellLegionChest = {
		name = "Fell-Legion Harness", kind = "armor", slot = "Chest", set = "FellLegion", rarity = "legendary", stack = 1, weight = 9.9,
		caption = "Chestpiece · plate",
		desc = "Black iron from the City of Kairos. Fell-fire burns in the seams and behind the mask.",
		stats = { Armor = 15, Poise = 7, Resolve = 2, Speed = -0.4 },
		look = { set = "FellLegion", style = "plate", color = hex("#5CFF8A") },
	},
	FellLegionGloves = {
		name = "Fell-Legion Gloves", kind = "armor", slot = "Gloves", set = "FellLegion", rarity = "legendary", stack = 1, weight = 2.2,
		caption = "Gloves · plate",
		desc = "Black iron from the City of Kairos. Fell-fire burns in the seams and behind the mask.",
		stats = { Armor = 4, Poise = 2, Resolve = 2 },
		look = { set = "FellLegion", style = "plate", color = hex("#5CFF8A") },
	},
	FellLegionGreaves = {
		name = "Fell-Legion Greaves", kind = "armor", slot = "Pants", set = "FellLegion", rarity = "legendary", stack = 1, weight = 4,
		caption = "Pants · plate",
		desc = "Black iron from the City of Kairos. Fell-fire burns in the seams and behind the mask.",
		stats = { Armor = 6, Poise = 3, Resolve = 2 },
		look = { set = "FellLegion", style = "plate", color = hex("#5CFF8A") },
	},
	FellLegionBoots = {
		name = "Fell-Legion Boots", kind = "armor", slot = "Boots", set = "FellLegion", rarity = "legendary", stack = 1, weight = 2.6,
		caption = "Boots · plate",
		desc = "Black iron from the City of Kairos. Fell-fire burns in the seams and behind the mask.",
		stats = { Armor = 4, Poise = 2, Resolve = 2 },
		look = { set = "FellLegion", style = "plate", color = hex("#5CFF8A") },
	},
	VessinaHelm = {
		name = "Vessina Veil Helm", kind = "armor", slot = "Helmet", set = "Vessina", rarity = "rare", stack = 1, weight = 1.1, hidesHair = true,
		caption = "Helmet · leather",
		desc = "A courtier's coat with a pane of house glass over the heart, and a veil against the sun.",
		stats = { Armor = 3, Poise = 1, Ward = 2 },
		look = { set = "Vessina", style = "leather", color = hex("#B01830"), helm = "VessinaHelm" },
	},
	VessinaChest = {
		name = "Vessina Veil Jerkin", kind = "armor", slot = "Chest", set = "Vessina", rarity = "rare", stack = 1, weight = 3.1,
		caption = "Chestpiece · leather",
		desc = "A courtier's coat with a pane of house glass over the heart, and a veil against the sun.",
		stats = { Armor = 7, Poise = 2, Ward = 2 },
		look = { set = "Vessina", style = "leather", color = hex("#B01830") },
	},
	VessinaGloves = {
		name = "Vessina Veil Gloves", kind = "armor", slot = "Gloves", set = "Vessina", rarity = "rare", stack = 1, weight = 0.7,
		caption = "Gloves · leather",
		desc = "A courtier's coat with a pane of house glass over the heart, and a veil against the sun.",
		stats = { Armor = 2, Ward = 2 },
		look = { set = "Vessina", style = "leather", color = hex("#B01830") },
	},
	VessinaGreaves = {
		name = "Vessina Veil Greaves", kind = "armor", slot = "Pants", set = "Vessina", rarity = "rare", stack = 1, weight = 1.3,
		caption = "Pants · leather",
		desc = "A courtier's coat with a pane of house glass over the heart, and a veil against the sun.",
		stats = { Armor = 3, Poise = 1, Ward = 2 },
		look = { set = "Vessina", style = "leather", color = hex("#B01830") },
	},
	VessinaBoots = {
		name = "Vessina Veil Boots", kind = "armor", slot = "Boots", set = "Vessina", rarity = "rare", stack = 1, weight = 0.8,
		caption = "Boots · leather",
		desc = "A courtier's coat with a pane of house glass over the heart, and a veil against the sun.",
		stats = { Armor = 2, Ward = 2 },
		look = { set = "Vessina", style = "leather", color = hex("#B01830") },
	},
	ArrendellHelm = {
		name = "Arrendell Grownwood Helm", kind = "armor", slot = "Helmet", set = "Arrendell", rarity = "rare", stack = 1, weight = 1.3, hidesHair = true,
		caption = "Helmet · leather",
		desc = "Plates of living wood, grown to the wearer and bound in bark. Nobody left in Arrendell knows how to grow another.",
		stats = { Armor = 4, Poise = 2, Health = 3 },
		look = { set = "Arrendell", style = "leather", color = hex("#9AD86A"), helm = "ArrendellHelm" },
	},
	ArrendellChest = {
		name = "Arrendell Grownwood Jerkin", kind = "armor", slot = "Chest", set = "Arrendell", rarity = "rare", stack = 1, weight = 4,
		caption = "Chestpiece · leather",
		desc = "Plates of living wood, grown to the wearer and bound in bark. Nobody left in Arrendell knows how to grow another.",
		stats = { Armor = 9, Poise = 3, Health = 3 },
		look = { set = "Arrendell", style = "leather", color = hex("#9AD86A") },
	},
	ArrendellGloves = {
		name = "Arrendell Grownwood Gloves", kind = "armor", slot = "Gloves", set = "Arrendell", rarity = "rare", stack = 1, weight = 0.9,
		caption = "Gloves · leather",
		desc = "Plates of living wood, grown to the wearer and bound in bark. Nobody left in Arrendell knows how to grow another.",
		stats = { Armor = 2, Poise = 1, Health = 3 },
		look = { set = "Arrendell", style = "leather", color = hex("#9AD86A") },
	},
	ArrendellGreaves = {
		name = "Arrendell Grownwood Greaves", kind = "armor", slot = "Pants", set = "Arrendell", rarity = "rare", stack = 1, weight = 1.6,
		caption = "Pants · leather",
		desc = "Plates of living wood, grown to the wearer and bound in bark. Nobody left in Arrendell knows how to grow another.",
		stats = { Armor = 4, Poise = 1, Health = 3 },
		look = { set = "Arrendell", style = "leather", color = hex("#9AD86A") },
	},
	ArrendellBoots = {
		name = "Arrendell Grownwood Boots", kind = "armor", slot = "Boots", set = "Arrendell", rarity = "rare", stack = 1, weight = 1.1,
		caption = "Boots · leather",
		desc = "Plates of living wood, grown to the wearer and bound in bark. Nobody left in Arrendell knows how to grow another.",
		stats = { Armor = 2, Poise = 1, Health = 3 },
		look = { set = "Arrendell", style = "leather", color = hex("#9AD86A") },
	},
	AesirHelm = {
		name = "Aesir Runescale Helm", kind = "armor", slot = "Helmet", set = "Aesir", rarity = "rare", stack = 1, weight = 2.1, hidesHair = true,
		caption = "Helmet · mail",
		desc = "Sun-bronze scale cut with runes, winged helm, fur at the shoulders.",
		stats = { Armor = 5, Poise = 2, Ward = 1 },
		look = { set = "Aesir", style = "mail", color = hex("#8EC8FF"), helm = "AesirHelm" },
	},
	AesirChest = {
		name = "Aesir Runescale Harness", kind = "armor", slot = "Chest", set = "Aesir", rarity = "rare", stack = 1, weight = 6.3,
		caption = "Chestpiece · mail",
		desc = "Sun-bronze scale cut with runes, winged helm, fur at the shoulders.",
		stats = { Armor = 11, Poise = 4, Ward = 1, Speed = -0.2 },
		look = { set = "Aesir", style = "mail", color = hex("#8EC8FF") },
	},
	AesirGloves = {
		name = "Aesir Runescale Gloves", kind = "armor", slot = "Gloves", set = "Aesir", rarity = "rare", stack = 1, weight = 1.4,
		caption = "Gloves · mail",
		desc = "Sun-bronze scale cut with runes, winged helm, fur at the shoulders.",
		stats = { Armor = 3, Poise = 1, Ward = 1 },
		look = { set = "Aesir", style = "mail", color = hex("#8EC8FF") },
	},
	AesirGreaves = {
		name = "Aesir Runescale Greaves", kind = "armor", slot = "Pants", set = "Aesir", rarity = "rare", stack = 1, weight = 2.5,
		caption = "Pants · mail",
		desc = "Sun-bronze scale cut with runes, winged helm, fur at the shoulders.",
		stats = { Armor = 5, Poise = 2, Ward = 1 },
		look = { set = "Aesir", style = "mail", color = hex("#8EC8FF") },
	},
	AesirBoots = {
		name = "Aesir Runescale Boots", kind = "armor", slot = "Boots", set = "Aesir", rarity = "rare", stack = 1, weight = 1.7,
		caption = "Boots · mail",
		desc = "Sun-bronze scale cut with runes, winged helm, fur at the shoulders.",
		stats = { Armor = 3, Poise = 1, Ward = 1 },
		look = { set = "Aesir", style = "mail", color = hex("#8EC8FF") },
	},
	GladiatorHelm = {
		name = "Auramvale Gladiator Helm", kind = "armor", slot = "Helmet", set = "Gladiator", rarity = "rare", stack = 1, weight = 1.8, hidesHair = true,
		caption = "Helmet · plate",
		desc = "The Arena's kit: crested helm, one great armoured arm, the golden road on the belt.",
		stats = { Armor = 5, Poise = 2, Damage = 1 },
		look = { set = "Gladiator", style = "plate", color = hex("#E3B23C"), helm = "GladiatorHelm" },
	},
	GladiatorChest = {
		name = "Auramvale Gladiator Harness", kind = "armor", slot = "Chest", set = "Gladiator", rarity = "rare", stack = 1, weight = 5.4,
		caption = "Chestpiece · plate",
		desc = "The Arena's kit: crested helm, one great armoured arm, the golden road on the belt.",
		stats = { Armor = 10, Poise = 5, Damage = 1, Speed = -0.4 },
		look = { set = "Gladiator", style = "plate", color = hex("#E3B23C") },
	},
	GladiatorGloves = {
		name = "Auramvale Gladiator Gloves", kind = "armor", slot = "Gloves", set = "Gladiator", rarity = "rare", stack = 1, weight = 1.2,
		caption = "Gloves · plate",
		desc = "The Arena's kit: crested helm, one great armoured arm, the golden road on the belt.",
		stats = { Armor = 2, Poise = 1, Damage = 1 },
		look = { set = "Gladiator", style = "plate", color = hex("#E3B23C") },
	},
	GladiatorGreaves = {
		name = "Auramvale Gladiator Greaves", kind = "armor", slot = "Pants", set = "Gladiator", rarity = "rare", stack = 1, weight = 2.2,
		caption = "Pants · plate",
		desc = "The Arena's kit: crested helm, one great armoured arm, the golden road on the belt.",
		stats = { Armor = 4, Poise = 2, Damage = 1 },
		look = { set = "Gladiator", style = "plate", color = hex("#E3B23C") },
	},
	GladiatorBoots = {
		name = "Auramvale Gladiator Boots", kind = "armor", slot = "Boots", set = "Gladiator", rarity = "rare", stack = 1, weight = 1.4,
		caption = "Boots · plate",
		desc = "The Arena's kit: crested helm, one great armoured arm, the golden road on the belt.",
		stats = { Armor = 2, Poise = 1, Damage = 1 },
		look = { set = "Gladiator", style = "plate", color = hex("#E3B23C") },
	},
	UrukHelm = {
		name = "Uruk Helm", kind = "armor", slot = "Helmet", set = "Uruk", rarity = "legendary", stack = 1, weight = 2.7, hidesHair = true,
		caption = "Helmet · mail",
		desc = "The horned cap and lapis scale of the king who united the Unug. No golden age since has matched his.",
		stats = { Armor = 7, Poise = 3, Resolve = 2 },
		look = { set = "Uruk", style = "mail", color = hex("#5FA8FF"), helm = "UrukHelm" },
	},
	UrukChest = {
		name = "Uruk Harness", kind = "armor", slot = "Chest", set = "Uruk", rarity = "legendary", stack = 1, weight = 8.1,
		caption = "Chestpiece · mail",
		desc = "The horned cap and lapis scale of the king who united the Unug. No golden age since has matched his.",
		stats = { Armor = 14, Poise = 6, Resolve = 2, Speed = -0.2 },
		look = { set = "Uruk", style = "mail", color = hex("#5FA8FF") },
	},
	UrukGloves = {
		name = "Uruk Gloves", kind = "armor", slot = "Gloves", set = "Uruk", rarity = "legendary", stack = 1, weight = 1.8,
		caption = "Gloves · mail",
		desc = "The horned cap and lapis scale of the king who united the Unug. No golden age since has matched his.",
		stats = { Armor = 3, Poise = 1, Resolve = 2 },
		look = { set = "Uruk", style = "mail", color = hex("#5FA8FF") },
	},
	UrukGreaves = {
		name = "Uruk Greaves", kind = "armor", slot = "Pants", set = "Uruk", rarity = "legendary", stack = 1, weight = 3.2,
		caption = "Pants · mail",
		desc = "The horned cap and lapis scale of the king who united the Unug. No golden age since has matched his.",
		stats = { Armor = 6, Poise = 3, Resolve = 2 },
		look = { set = "Uruk", style = "mail", color = hex("#5FA8FF") },
	},
	UrukBoots = {
		name = "Uruk Boots", kind = "armor", slot = "Boots", set = "Uruk", rarity = "legendary", stack = 1, weight = 2.2,
		caption = "Boots · mail",
		desc = "The horned cap and lapis scale of the king who united the Unug. No golden age since has matched his.",
		stats = { Armor = 3, Poise = 1, Resolve = 2 },
		look = { set = "Uruk", style = "mail", color = hex("#5FA8FF") },
	},
	ThaneHelm = {
		name = "Unchained Helm", kind = "armor", slot = "Helmet", set = "Thane", rarity = "legendary", stack = 1, weight = 3.9, hidesHair = true,
		caption = "Helmet · plate",
		desc = "An honourable warrior's plate under rust and broken chain. The book on the belt is borrowed and will be brought back.",
		stats = { Armor = 8, Poise = 6 },
		look = { set = "Thane", style = "plate", color = hex("#FF9A50"), helm = "ThaneHelm" },
	},
	ThaneChest = {
		name = "Unchained Harness", kind = "armor", slot = "Chest", set = "Thane", rarity = "legendary", stack = 1, weight = 11.7,
		caption = "Chestpiece · plate",
		desc = "An honourable warrior's plate under rust and broken chain. The book on the belt is borrowed and will be brought back.",
		stats = { Armor = 16, Poise = 10, Speed = -0.4 },
		look = { set = "Thane", style = "plate", color = hex("#FF9A50") },
	},
	ThaneGloves = {
		name = "Unchained Gloves", kind = "armor", slot = "Gloves", set = "Thane", rarity = "legendary", stack = 1, weight = 2.6,
		caption = "Gloves · plate",
		desc = "An honourable warrior's plate under rust and broken chain. The book on the belt is borrowed and will be brought back.",
		stats = { Armor = 4, Poise = 4 },
		look = { set = "Thane", style = "plate", color = hex("#FF9A50") },
	},
	ThaneGreaves = {
		name = "Unchained Greaves", kind = "armor", slot = "Pants", set = "Thane", rarity = "legendary", stack = 1, weight = 4.7,
		caption = "Pants · plate",
		desc = "An honourable warrior's plate under rust and broken chain. The book on the belt is borrowed and will be brought back.",
		stats = { Armor = 7, Poise = 6 },
		look = { set = "Thane", style = "plate", color = hex("#FF9A50") },
	},
	ThaneBoots = {
		name = "Unchained Boots", kind = "armor", slot = "Boots", set = "Thane", rarity = "legendary", stack = 1, weight = 3.1,
		caption = "Boots · plate",
		desc = "An honourable warrior's plate under rust and broken chain. The book on the belt is borrowed and will be brought back.",
		stats = { Armor = 4, Poise = 4 },
		look = { set = "Thane", style = "plate", color = hex("#FF9A50") },
	},
	MournerHelm = {
		name = "Wastes Mourner's Helm", kind = "armor", slot = "Helmet", set = "Mourner", rarity = "rare", stack = 1, weight = 0.9, hidesHair = true,
		caption = "Helmet · cloth",
		desc = "Leaves of a jungle that is gone. You will remember the words, and not the face.",
		stats = { Armor = 3, Poise = 1, Resolve = 2 },
		look = { set = "Mourner", style = "cloth", color = hex("#9AE070"), helm = "MournerHelm" },
	},
	MournerChest = {
		name = "Wastes Mourner's Robe", kind = "armor", slot = "Chest", set = "Mourner", rarity = "rare", stack = 1, weight = 2.7,
		caption = "Chestpiece · cloth",
		desc = "Leaves of a jungle that is gone. You will remember the words, and not the face.",
		stats = { Armor = 6, Poise = 2, Resolve = 2 },
		look = { set = "Mourner", style = "cloth", color = hex("#9AE070") },
	},
	MournerGloves = {
		name = "Wastes Mourner's Gloves", kind = "armor", slot = "Gloves", set = "Mourner", rarity = "rare", stack = 1, weight = 0.6,
		caption = "Gloves · cloth",
		desc = "Leaves of a jungle that is gone. You will remember the words, and not the face.",
		stats = { Armor = 1, Resolve = 2 },
		look = { set = "Mourner", style = "cloth", color = hex("#9AE070") },
	},
	MournerGreaves = {
		name = "Wastes Mourner's Greaves", kind = "armor", slot = "Pants", set = "Mourner", rarity = "rare", stack = 1, weight = 1.1,
		caption = "Pants · cloth",
		desc = "Leaves of a jungle that is gone. You will remember the words, and not the face.",
		stats = { Armor = 3, Poise = 1, Resolve = 2 },
		look = { set = "Mourner", style = "cloth", color = hex("#9AE070") },
	},
	MournerBoots = {
		name = "Wastes Mourner's Boots", kind = "armor", slot = "Boots", set = "Mourner", rarity = "rare", stack = 1, weight = 0.7,
		caption = "Boots · cloth",
		desc = "Leaves of a jungle that is gone. You will remember the words, and not the face.",
		stats = { Armor = 1, Resolve = 2 },
		look = { set = "Mourner", style = "cloth", color = hex("#9AE070") },
	},
	LedgerHelm = {
		name = "Appointed Hour Helm", kind = "armor", slot = "Helmet", set = "Ledger", rarity = "legendary", stack = 1, weight = 0.9, hidesHair = true,
		caption = "Helmet · cloth",
		desc = "Every line on the page is closed but one. The one who wears it is never early.",
		stats = { Armor = 3, Poise = 1, Ward = 3 },
		look = { set = "Ledger", style = "cloth", color = hex("#B8C8FF"), helm = "LedgerHelm" },
	},
	LedgerChest = {
		name = "Appointed Hour Robe", kind = "armor", slot = "Chest", set = "Ledger", rarity = "legendary", stack = 1, weight = 2.7,
		caption = "Chestpiece · cloth",
		desc = "Every line on the page is closed but one. The one who wears it is never early.",
		stats = { Armor = 6, Poise = 2, Ward = 3 },
		look = { set = "Ledger", style = "cloth", color = hex("#B8C8FF") },
	},
	LedgerGloves = {
		name = "Appointed Hour Gloves", kind = "armor", slot = "Gloves", set = "Ledger", rarity = "legendary", stack = 1, weight = 0.6,
		caption = "Gloves · cloth",
		desc = "Every line on the page is closed but one. The one who wears it is never early.",
		stats = { Armor = 1, Ward = 3 },
		look = { set = "Ledger", style = "cloth", color = hex("#B8C8FF") },
	},
	LedgerGreaves = {
		name = "Appointed Hour Greaves", kind = "armor", slot = "Pants", set = "Ledger", rarity = "legendary", stack = 1, weight = 1.1,
		caption = "Pants · cloth",
		desc = "Every line on the page is closed but one. The one who wears it is never early.",
		stats = { Armor = 3, Poise = 1, Ward = 3 },
		look = { set = "Ledger", style = "cloth", color = hex("#B8C8FF") },
	},
	LedgerBoots = {
		name = "Appointed Hour Boots", kind = "armor", slot = "Boots", set = "Ledger", rarity = "legendary", stack = 1, weight = 0.7,
		caption = "Boots · cloth",
		desc = "Every line on the page is closed but one. The one who wears it is never early.",
		stats = { Armor = 1, Ward = 3 },
		look = { set = "Ledger", style = "cloth", color = hex("#B8C8FF") },
	},
	TideHelm = {
		name = "Drowning Light Helm", kind = "armor", slot = "Helmet", set = "Tide", rarity = "legendary", stack = 1, weight = 1.9, hidesHair = true,
		caption = "Helmet · mail",
		desc = "Scale, coral and pearl, given to those who came to the deep with respect.",
		stats = { Armor = 6, Poise = 2, Ward = 2 },
		look = { set = "Tide", style = "mail", color = hex("#6FF0E8"), helm = "TideHelm" },
	},
	TideChest = {
		name = "Drowning Light Harness", kind = "armor", slot = "Chest", set = "Tide", rarity = "legendary", stack = 1, weight = 5.9,
		caption = "Chestpiece · mail",
		desc = "Scale, coral and pearl, given to those who came to the deep with respect.",
		stats = { Armor = 12, Poise = 4, Ward = 2, Speed = -0.2 },
		look = { set = "Tide", style = "mail", color = hex("#6FF0E8") },
	},
	TideGloves = {
		name = "Drowning Light Gloves", kind = "armor", slot = "Gloves", set = "Tide", rarity = "legendary", stack = 1, weight = 1.3,
		caption = "Gloves · mail",
		desc = "Scale, coral and pearl, given to those who came to the deep with respect.",
		stats = { Armor = 3, Poise = 1, Ward = 2 },
		look = { set = "Tide", style = "mail", color = hex("#6FF0E8") },
	},
	TideGreaves = {
		name = "Drowning Light Greaves", kind = "armor", slot = "Pants", set = "Tide", rarity = "legendary", stack = 1, weight = 2.3,
		caption = "Pants · mail",
		desc = "Scale, coral and pearl, given to those who came to the deep with respect.",
		stats = { Armor = 5, Poise = 2, Ward = 2 },
		look = { set = "Tide", style = "mail", color = hex("#6FF0E8") },
	},
	TideBoots = {
		name = "Drowning Light Boots", kind = "armor", slot = "Boots", set = "Tide", rarity = "legendary", stack = 1, weight = 1.6,
		caption = "Boots · mail",
		desc = "Scale, coral and pearl, given to those who came to the deep with respect.",
		stats = { Armor = 3, Poise = 1, Ward = 2 },
		look = { set = "Tide", style = "mail", color = hex("#6FF0E8") },
	},
	FirstFlameHelm = {
		name = "First Flame Helm", kind = "armor", slot = "Helmet", set = "FirstFlame", rarity = "legendary", stack = 1, weight = 1.2, hidesHair = true,
		caption = "Helmet · cloth",
		desc = "Worn by the priests who tend the First Flame. Few have ever walked into it. The hem is always warm.",
		stats = { Armor = 3, Poise = 1, Ward = 3 },
		look = { set = "FirstFlame", style = "cloth", color = hex("#FFA040"), helm = "FirstFlameHelm" },
	},
	FirstFlameChest = {
		name = "First Flame Vestment", kind = "armor", slot = "Chest", set = "FirstFlame", rarity = "legendary", stack = 1, weight = 3.6,
		caption = "Chestpiece · cloth",
		desc = "Worn by the priests who tend the First Flame. Few have ever walked into it. The hem is always warm.",
		stats = { Armor = 7, Poise = 3, Ward = 3 },
		look = { set = "FirstFlame", style = "cloth", color = hex("#FFA040") },
	},
	FirstFlameGloves = {
		name = "First Flame Gloves", kind = "armor", slot = "Gloves", set = "FirstFlame", rarity = "legendary", stack = 1, weight = 0.8,
		caption = "Gloves · cloth",
		desc = "Worn by the priests who tend the First Flame. Few have ever walked into it. The hem is always warm.",
		stats = { Armor = 2, Poise = 1, Ward = 3 },
		look = { set = "FirstFlame", style = "cloth", color = hex("#FFA040") },
	},
	FirstFlameGreaves = {
		name = "First Flame Greaves", kind = "armor", slot = "Pants", set = "FirstFlame", rarity = "legendary", stack = 1, weight = 1.4,
		caption = "Pants · cloth",
		desc = "Worn by the priests who tend the First Flame. Few have ever walked into it. The hem is always warm.",
		stats = { Armor = 3, Poise = 1, Ward = 3 },
		look = { set = "FirstFlame", style = "cloth", color = hex("#FFA040") },
	},
	FirstFlameBoots = {
		name = "First Flame Boots", kind = "armor", slot = "Boots", set = "FirstFlame", rarity = "legendary", stack = 1, weight = 1,
		caption = "Boots · cloth",
		desc = "Worn by the priests who tend the First Flame. Few have ever walked into it. The hem is always warm.",
		stats = { Armor = 2, Poise = 1, Ward = 3 },
		look = { set = "FirstFlame", style = "cloth", color = hex("#FFA040") },
	},
	BornBetweenHelm = {
		name = "Born Between Helm", kind = "armor", slot = "Helmet", set = "BornBetween", rarity = "legendary", stack = 1, weight = 2.2, hidesHair = true,
		caption = "Helmet · mail",
		desc = "One shoulder is claimed by the sea, the other by the wild. The storm has accepted neither.",
		stats = { Armor = 6, Poise = 2, Speed = 0.1 },
		look = { set = "BornBetween", style = "mail", color = hex("#FFE070"), helm = "BornBetweenHelm" },
	},
	BornBetweenChest = {
		name = "Born Between Harness", kind = "armor", slot = "Chest", set = "BornBetween", rarity = "legendary", stack = 1, weight = 6.8,
		caption = "Chestpiece · mail",
		desc = "One shoulder is claimed by the sea, the other by the wild. The storm has accepted neither.",
		stats = { Armor = 13, Poise = 5, Speed = -0.1 },
		look = { set = "BornBetween", style = "mail", color = hex("#FFE070") },
	},
	BornBetweenGloves = {
		name = "Born Between Gloves", kind = "armor", slot = "Gloves", set = "BornBetween", rarity = "legendary", stack = 1, weight = 1.5,
		caption = "Gloves · mail",
		desc = "One shoulder is claimed by the sea, the other by the wild. The storm has accepted neither.",
		stats = { Armor = 3, Poise = 1, Speed = 0.1 },
		look = { set = "BornBetween", style = "mail", color = hex("#FFE070") },
	},
	BornBetweenGreaves = {
		name = "Born Between Greaves", kind = "armor", slot = "Pants", set = "BornBetween", rarity = "legendary", stack = 1, weight = 2.7,
		caption = "Pants · mail",
		desc = "One shoulder is claimed by the sea, the other by the wild. The storm has accepted neither.",
		stats = { Armor = 5, Poise = 2, Speed = 0.1 },
		look = { set = "BornBetween", style = "mail", color = hex("#FFE070") },
	},
	BornBetweenBoots = {
		name = "Born Between Boots", kind = "armor", slot = "Boots", set = "BornBetween", rarity = "legendary", stack = 1, weight = 1.8,
		caption = "Boots · mail",
		desc = "One shoulder is claimed by the sea, the other by the wild. The storm has accepted neither.",
		stats = { Armor = 3, Poise = 1, Speed = 0.1 },
		look = { set = "BornBetween", style = "mail", color = hex("#FFE070") },
	},
	NoctyrHelm = {
		name = "Crimson King's Helm", kind = "armor", slot = "Helmet", set = "Noctyr", rarity = "legendary", stack = 1, weight = 4, hidesHair = true,
		caption = "Helmet · plate",
		desc = "Black plate raised like a cathedral. A continent learned to look down when it passed.",
		stats = { Armor = 8, Poise = 4, Damage = 1 },
		look = { set = "Noctyr", style = "plate", color = hex("#FF4A6A"), helm = "NoctyrHelm" },
	},
	NoctyrChest = {
		name = "Crimson King's Harness", kind = "armor", slot = "Chest", set = "Noctyr", rarity = "legendary", stack = 1, weight = 12.2,
		caption = "Chestpiece · plate",
		desc = "Black plate raised like a cathedral. A continent learned to look down when it passed.",
		stats = { Armor = 18, Poise = 8, Damage = 1, Speed = -0.4 },
		look = { set = "Noctyr", style = "plate", color = hex("#FF4A6A") },
	},
	NoctyrGloves = {
		name = "Crimson King's Gloves", kind = "armor", slot = "Gloves", set = "Noctyr", rarity = "legendary", stack = 1, weight = 2.7,
		caption = "Gloves · plate",
		desc = "Black plate raised like a cathedral. A continent learned to look down when it passed.",
		stats = { Armor = 4, Poise = 2, Damage = 1 },
		look = { set = "Noctyr", style = "plate", color = hex("#FF4A6A") },
	},
	NoctyrGreaves = {
		name = "Crimson King's Greaves", kind = "armor", slot = "Pants", set = "Noctyr", rarity = "legendary", stack = 1, weight = 4.9,
		caption = "Pants · plate",
		desc = "Black plate raised like a cathedral. A continent learned to look down when it passed.",
		stats = { Armor = 8, Poise = 4, Damage = 1 },
		look = { set = "Noctyr", style = "plate", color = hex("#FF4A6A") },
	},
	NoctyrBoots = {
		name = "Crimson King's Boots", kind = "armor", slot = "Boots", set = "Noctyr", rarity = "legendary", stack = 1, weight = 3.2,
		caption = "Boots · plate",
		desc = "Black plate raised like a cathedral. A continent learned to look down when it passed.",
		stats = { Armor = 4, Poise = 2, Damage = 1 },
		look = { set = "Noctyr", style = "plate", color = hex("#FF4A6A") },
	},
	NailwardenHelm = {
		name = "Nail Warden's Helm", kind = "armor", slot = "Helmet", set = "Nailwarden", rarity = "legendary", stack = 1, weight = 4.5, hidesHair = true,
		caption = "Helmet · plate",
		desc = "Iron cut down from a giant's coat. Strike it, listen, and you will know whether the Nails have moved.",
		stats = { Armor = 9, Poise = 5, Health = 4 },
		look = { set = "Nailwarden", style = "plate", color = hex("#FF9040"), helm = "NailwardenHelm" },
	},
	NailwardenChest = {
		name = "Nail Warden's Harness", kind = "armor", slot = "Chest", set = "Nailwarden", rarity = "legendary", stack = 1, weight = 13.5,
		caption = "Chestpiece · plate",
		desc = "Iron cut down from a giant's coat. Strike it, listen, and you will know whether the Nails have moved.",
		stats = { Armor = 18, Poise = 10, Health = 4, Speed = -0.4 },
		look = { set = "Nailwarden", style = "plate", color = hex("#FF9040") },
	},
	NailwardenGloves = {
		name = "Nail Warden's Gloves", kind = "armor", slot = "Gloves", set = "Nailwarden", rarity = "legendary", stack = 1, weight = 3,
		caption = "Gloves · plate",
		desc = "Iron cut down from a giant's coat. Strike it, listen, and you will know whether the Nails have moved.",
		stats = { Armor = 4, Poise = 2, Health = 4 },
		look = { set = "Nailwarden", style = "plate", color = hex("#FF9040") },
	},
	NailwardenGreaves = {
		name = "Nail Warden's Greaves", kind = "armor", slot = "Pants", set = "Nailwarden", rarity = "legendary", stack = 1, weight = 5.4,
		caption = "Pants · plate",
		desc = "Iron cut down from a giant's coat. Strike it, listen, and you will know whether the Nails have moved.",
		stats = { Armor = 8, Poise = 4, Health = 4 },
		look = { set = "Nailwarden", style = "plate", color = hex("#FF9040") },
	},
	NailwardenBoots = {
		name = "Nail Warden's Boots", kind = "armor", slot = "Boots", set = "Nailwarden", rarity = "legendary", stack = 1, weight = 3.6,
		caption = "Boots · plate",
		desc = "Iron cut down from a giant's coat. Strike it, listen, and you will know whether the Nails have moved.",
		stats = { Armor = 4, Poise = 2, Health = 4 },
		look = { set = "Nailwarden", style = "plate", color = hex("#FF9040") },
	},
	OdinUnitHelm = {
		name = "Odin-Unit Helm", kind = "armor", slot = "Helmet", set = "OdinUnit", rarity = "legendary", stack = 1, weight = 3, hidesHair = true,
		caption = "Helmet · plate",
		desc = "Built towards perfect form for its own sake. The gold marks where it met something better.",
		stats = { Armor = 8, Poise = 3, Ward = 2 },
		look = { set = "OdinUnit", style = "plate", color = hex("#7FD0FF"), helm = "OdinUnitHelm" },
	},
	OdinUnitChest = {
		name = "Odin-Unit Harness", kind = "armor", slot = "Chest", set = "OdinUnit", rarity = "legendary", stack = 1, weight = 9,
		caption = "Chestpiece · plate",
		desc = "Built towards perfect form for its own sake. The gold marks where it met something better.",
		stats = { Armor = 16, Poise = 7, Ward = 2, Speed = -0.4 },
		look = { set = "OdinUnit", style = "plate", color = hex("#7FD0FF") },
	},
	OdinUnitGloves = {
		name = "Odin-Unit Gloves", kind = "armor", slot = "Gloves", set = "OdinUnit", rarity = "legendary", stack = 1, weight = 2,
		caption = "Gloves · plate",
		desc = "Built towards perfect form for its own sake. The gold marks where it met something better.",
		stats = { Armor = 4, Poise = 2, Ward = 2 },
		look = { set = "OdinUnit", style = "plate", color = hex("#7FD0FF") },
	},
	OdinUnitGreaves = {
		name = "Odin-Unit Greaves", kind = "armor", slot = "Pants", set = "OdinUnit", rarity = "legendary", stack = 1, weight = 3.6,
		caption = "Pants · plate",
		desc = "Built towards perfect form for its own sake. The gold marks where it met something better.",
		stats = { Armor = 7, Poise = 3, Ward = 2 },
		look = { set = "OdinUnit", style = "plate", color = hex("#7FD0FF") },
	},
	OdinUnitBoots = {
		name = "Odin-Unit Boots", kind = "armor", slot = "Boots", set = "OdinUnit", rarity = "legendary", stack = 1, weight = 2.4,
		caption = "Boots · plate",
		desc = "Built towards perfect form for its own sake. The gold marks where it met something better.",
		stats = { Armor = 4, Poise = 2, Ward = 2 },
		look = { set = "OdinUnit", style = "plate", color = hex("#7FD0FF") },
	},
	CoachmanHelm = {
		name = "Coachman's Helm", kind = "armor", slot = "Helmet", set = "Coachman", rarity = "rare", stack = 1, weight = 1.2, hidesHair = true,
		caption = "Helmet · leather",
		desc = "Someone holds the reins of the Carriage of Appointment. Every coin on this coat was somebody's last.",
		stats = { Armor = 4, Poise = 1, Speed = 0.1 },
		look = { set = "Coachman", style = "leather", color = hex("#FFD060"), helm = "CoachmanHelm" },
	},
	CoachmanChest = {
		name = "Coachman's Greatcoat", kind = "armor", slot = "Chest", set = "Coachman", rarity = "rare", stack = 1, weight = 3.6,
		caption = "Chestpiece · leather",
		desc = "Someone holds the reins of the Carriage of Appointment. Every coin on this coat was somebody's last.",
		stats = { Armor = 8, Poise = 3, Speed = 0.1 },
		look = { set = "Coachman", style = "leather", color = hex("#FFD060") },
	},
	CoachmanGloves = {
		name = "Coachman's Gloves", kind = "armor", slot = "Gloves", set = "Coachman", rarity = "rare", stack = 1, weight = 0.8,
		caption = "Gloves · leather",
		desc = "Someone holds the reins of the Carriage of Appointment. Every coin on this coat was somebody's last.",
		stats = { Armor = 2, Poise = 1, Speed = 0.1 },
		look = { set = "Coachman", style = "leather", color = hex("#FFD060") },
	},
	CoachmanGreaves = {
		name = "Coachman's Greaves", kind = "armor", slot = "Pants", set = "Coachman", rarity = "rare", stack = 1, weight = 1.4,
		caption = "Pants · leather",
		desc = "Someone holds the reins of the Carriage of Appointment. Every coin on this coat was somebody's last.",
		stats = { Armor = 3, Poise = 1, Speed = 0.1 },
		look = { set = "Coachman", style = "leather", color = hex("#FFD060") },
	},
	CoachmanBoots = {
		name = "Coachman's Boots", kind = "armor", slot = "Boots", set = "Coachman", rarity = "rare", stack = 1, weight = 1,
		caption = "Boots · leather",
		desc = "Someone holds the reins of the Carriage of Appointment. Every coin on this coat was somebody's last.",
		stats = { Armor = 2, Poise = 1, Speed = 0.1 },
		look = { set = "Coachman", style = "leather", color = hex("#FFD060") },
	},
	UnnamedKingHelm = {
		name = "Unnamed King's Helm", kind = "armor", slot = "Helmet", set = "UnnamedKing", rarity = "legendary", stack = 1, weight = 1.9, hidesHair = true,
		caption = "Helmet · mail",
		desc = "Elven silver from the city that no longer says his name. The name on the crown has been sanded away.",
		stats = { Armor = 6, Poise = 2, Ward = 2 },
		look = { set = "UnnamedKing", style = "mail", color = hex("#C8FFE8"), helm = "UnnamedKingHelm" },
	},
	UnnamedKingChest = {
		name = "Unnamed King's Harness", kind = "armor", slot = "Chest", set = "UnnamedKing", rarity = "legendary", stack = 1, weight = 5.9,
		caption = "Chestpiece · mail",
		desc = "Elven silver from the city that no longer says his name. The name on the crown has been sanded away.",
		stats = { Armor = 13, Poise = 5, Ward = 2, Speed = -0.2 },
		look = { set = "UnnamedKing", style = "mail", color = hex("#C8FFE8") },
	},
	UnnamedKingGloves = {
		name = "Unnamed King's Gloves", kind = "armor", slot = "Gloves", set = "UnnamedKing", rarity = "legendary", stack = 1, weight = 1.3,
		caption = "Gloves · mail",
		desc = "Elven silver from the city that no longer says his name. The name on the crown has been sanded away.",
		stats = { Armor = 3, Poise = 1, Ward = 2 },
		look = { set = "UnnamedKing", style = "mail", color = hex("#C8FFE8") },
	},
	UnnamedKingGreaves = {
		name = "Unnamed King's Greaves", kind = "armor", slot = "Pants", set = "UnnamedKing", rarity = "legendary", stack = 1, weight = 2.3,
		caption = "Pants · mail",
		desc = "Elven silver from the city that no longer says his name. The name on the crown has been sanded away.",
		stats = { Armor = 5, Poise = 2, Ward = 2 },
		look = { set = "UnnamedKing", style = "mail", color = hex("#C8FFE8") },
	},
	UnnamedKingBoots = {
		name = "Unnamed King's Boots", kind = "armor", slot = "Boots", set = "UnnamedKing", rarity = "legendary", stack = 1, weight = 1.6,
		caption = "Boots · mail",
		desc = "Elven silver from the city that no longer says his name. The name on the crown has been sanded away.",
		stats = { Armor = 3, Poise = 1, Ward = 2 },
		look = { set = "UnnamedKing", style = "mail", color = hex("#C8FFE8") },
	},
	WyrmscaleHelm = {
		name = "Shed Scale Helm", kind = "armor", slot = "Helmet", set = "Wyrmscale", rarity = "legendary", stack = 1, weight = 2.5, hidesHair = true,
		caption = "Helmet · mail",
		desc = "Nobody took it from a dragon. A dragon turned over in its sleep, and somebody was brave enough to pick up what fell.",
		stats = { Armor = 7, Poise = 3, Health = 4 },
		look = { set = "Wyrmscale", style = "mail", color = hex("#FFB030"), helm = "WyrmscaleHelm" },
	},
	WyrmscaleChest = {
		name = "Shed Scale Harness", kind = "armor", slot = "Chest", set = "Wyrmscale", rarity = "legendary", stack = 1, weight = 7.7,
		caption = "Chestpiece · mail",
		desc = "Nobody took it from a dragon. A dragon turned over in its sleep, and somebody was brave enough to pick up what fell.",
		stats = { Armor = 14, Poise = 6, Health = 4, Speed = -0.2 },
		look = { set = "Wyrmscale", style = "mail", color = hex("#FFB030") },
	},
	WyrmscaleGloves = {
		name = "Shed Scale Gloves", kind = "armor", slot = "Gloves", set = "Wyrmscale", rarity = "legendary", stack = 1, weight = 1.7,
		caption = "Gloves · mail",
		desc = "Nobody took it from a dragon. A dragon turned over in its sleep, and somebody was brave enough to pick up what fell.",
		stats = { Armor = 3, Poise = 1, Health = 4 },
		look = { set = "Wyrmscale", style = "mail", color = hex("#FFB030") },
	},
	WyrmscaleGreaves = {
		name = "Shed Scale Greaves", kind = "armor", slot = "Pants", set = "Wyrmscale", rarity = "legendary", stack = 1, weight = 3.1,
		caption = "Pants · mail",
		desc = "Nobody took it from a dragon. A dragon turned over in its sleep, and somebody was brave enough to pick up what fell.",
		stats = { Armor = 6, Poise = 3, Health = 4 },
		look = { set = "Wyrmscale", style = "mail", color = hex("#FFB030") },
	},
	WyrmscaleBoots = {
		name = "Shed Scale Boots", kind = "armor", slot = "Boots", set = "Wyrmscale", rarity = "legendary", stack = 1, weight = 2,
		caption = "Boots · mail",
		desc = "Nobody took it from a dragon. A dragon turned over in its sleep, and somebody was brave enough to pick up what fell.",
		stats = { Armor = 3, Poise = 1, Health = 4 },
		look = { set = "Wyrmscale", style = "mail", color = hex("#FFB030") },
	},
]==]
	if not m then
		note("EquipmentData: NOT FOUND")
	else
		local from = string.find(m.Source, "\t-- [ArmourSets]", 1, true)
		local to = string.find(m.Source, "\t-- Belts", from or 1, true)
		local nextBlock = string.find(m.Source, "\t-- [ArmourSets]", (from or 0) + 1, true)
		if nextBlock and to and nextBlock < to then to = nextBlock end
		if to then
			m.Source = string.sub(m.Source, 1, (from or to) - 1) .. block .. string.sub(m.Source, to)
			note("EquipmentData: Hide and lore armour items " .. (if from then "replaced" else "added"))
		else
			note("EquipmentData: NOT APPLIED (no Belts anchor)")
		end
	end
end

do
	local m, meshes = find("EquipmentData"), game:GetService("ReplicatedStorage"):FindFirstChild("ItemMeshes")
	if m then
		local out, set, named = {}, nil, 0
		for _, line in ipairs(string.split(m.Source, "\n")) do
			if string.find(line, "kind = ", 1, true) then set = if string.find(line, 'slot = "Belt"', 1, true) then nil else string.match(line, 'kind = "armor".- set = "(%w+)"') end
			if (set == "Wayfarer" or set == "Warden" or set == "Vanguard") and meshes and meshes:FindFirstChild(set .. "Torso") then
				local a, b = string.find(line, "look = { ", 1, true)
				if a and not string.find(line, "set = ", b, true) then
					local helm = if meshes:FindFirstChild(set .. "Helm") then string.format('helm = "%sHelm", ', set) else ""
					line = string.sub(line, 1, b) .. string.format('set = "%s", ', set) .. helm .. string.sub(line, b + 1)
					named += 1
				end
			end
			if string.find(line, 'name = "Wayfarer Hood"', 1, true) then line = string.gsub(line, "Wayfarer Hood", "Wayfarer Headgear") named += 1 end -- hers is a rain hat
			table.insert(out, line)
		end
		if named > 0 then m.Source = table.concat(out, "\n") end
		note("EquipmentData: " .. named .. " looks of the first sets named (15 and one new name the first time, 0 after that or while their pack is not imported)")
	end
end
hunk("CraftConfig", 1, [==[

-- Every metal that can be forged into armour: each has its own smithing look in three cuts
-- (Strength plate, Dexterity, Arcane; models in roblox/models/items/armour_forged.py and armour_styles.py).
local ARMOUR_METALS = { "Copper", "Iron", "Silver", "Steel", "ColdIron", "Gold", "Obsidian", "CrimsonSteel", "Platinum", "Mithral", "Adamantine" }
]==], [==[

-- Every metal that can be forged into armour: each has its own smithing look in four cuts
-- (Strength plate, medium, Dexterity, Arcane; models in roblox/models/items/armour_smith/irons/cast/noble.py and armour_cuts.py).
local ARMOUR_METALS = { "Copper", "Iron", "Silver", "Steel", "ColdIron", "Gold", "Obsidian", "CrimsonSteel", "Platinum", "Mithral", "Adamantine" }
]==])
hunk("CraftConfig", 2, [==[			metals = ARMOUR_METALS, base = { Armor = 4, Poise = 2, Weight = 2.5 } },
		-- The Dexterity cut (armorCut = "Dex"): the same smithing cut down to its core over leather. Light, no slow. (proposed)
]==], [==[			metals = ARMOUR_METALS, base = { Armor = 4, Poise = 2, Weight = 2.5 } },
		-- The medium cut (armorCut = "Med"): a harness of fewer plates over a padded coat, between plate and the Duelist cut. (proposed)
		MedHelm = { name = "Skirmisher's Helm", station = "Anvil", bars = 2, comps = { ClothWrap = 1 }, lvl = 4, hits = 5, kind = "armor", slot = "Helmet", armorCut = "Med",
			metals = ARMOUR_METALS, base = { Armor = 4.8, Poise = 2.2, Weight = 2.2 } },
		MedCuirass = { name = "Skirmisher's Cuirass", station = "Anvil", bars = 4, comps = { LeatherStrap = 2, ClothWrap = 1 }, lvl = 9, hits = 9, kind = "armor", slot = "Chest", armorCut = "Med",
			metals = ARMOUR_METALS, base = { Armor = 12.8, Poise = 6.8, Weight = 9, Slow = 0.4 } },
		MedGauntlets = { name = "Skirmisher's Gauntlets", station = "Anvil", bars = 1, comps = { ClothWrap = 1 }, lvl = 3, hits = 4, kind = "armor", slot = "Gloves", armorCut = "Med",
			metals = ARMOUR_METALS, base = { Armor = 3.2, Poise = 1.5, Weight = 1.5 } },
		MedGreaves = { name = "Skirmisher's Greaves", station = "Anvil", bars = 2, comps = { LeatherStrap = 1, ClothWrap = 1 }, lvl = 6, hits = 6, kind = "armor", slot = "Pants", armorCut = "Med",
			metals = ARMOUR_METALS, base = { Armor = 6.4, Poise = 3.8, Weight = 5.2, Slow = 0.2 } },
		MedBoots = { name = "Skirmisher's Boots", station = "Anvil", bars = 1, comps = { LeatherStrap = 1 }, lvl = 3, hits = 4, kind = "armor", slot = "Boots", armorCut = "Med",
			metals = ARMOUR_METALS, base = { Armor = 3.2, Poise = 1.5, Weight = 1.8 } },
		-- The Dexterity cut (armorCut = "Dex"): the same smithing cut down to its core over leather. Light, no slow. (proposed)
]==])
hunk("CraftData", 1, [==[		def.stats = { Armor = stats.Armor, Poise = stats.Poise, Speed = stats.Speed, Ward = stats.Ward, Resolve = stats.Resolve }
		-- Each metal has its own set of models per combat cut (ItemModels: <Metal>Helm, <Metal>DexHelm,
		-- <Metal>ArcaneTorso...); a socketed gem colours its sockets. Metals without a set fall back to
]==], [==[		def.stats = { Armor = stats.Armor, Poise = stats.Poise, Speed = stats.Speed, Ward = stats.Ward, Resolve = stats.Resolve }
		-- Each metal has its own set of models per combat cut (ItemModels: <Metal>Helm, <Metal>MedHelm, <Metal>DexHelm,
		-- <Metal>ArcaneTorso...); a socketed gem colours its sockets. Metals without a set fall back to
]==])
hunk("Recipes", 1, [==[--   unlockSources { {type = starter|scroll|quest|npc|component, ...} }, category,
--   minigame (rhythm | forge | jewel | smelt), hits, gems
--
]==], [==[--   unlockSources { {type = starter|scroll|quest|npc|component, ...} }, category,
--   minigame (rhythm | forge | jewel | smelt), hits, gems,
--   also { skill, level, xp }: a second craft the work asks for and teaches (metal and hide in one piece)
--
]==])
hunk("Recipes", 2, [==[	Helm = "Armor", Cuirass = "Armor", Gauntlets = "Armor", Greaves = "Armor", Sabatons = "Armor",
	DexHelm = "Armor", DexCuirass = "Armor", DexBracers = "Armor", DexGreaves = "Armor", DexBoots = "Armor",
]==], [==[	Helm = "Armor", Cuirass = "Armor", Gauntlets = "Armor", Greaves = "Armor", Sabatons = "Armor",
	MedHelm = "Armor", MedCuirass = "Armor", MedGauntlets = "Armor", MedGreaves = "Armor", MedBoots = "Armor",
	DexHelm = "Armor", DexCuirass = "Armor", DexBracers = "Armor", DexGreaves = "Armor", DexBoots = "Armor",
]==])
hunk("Recipes", 3, [==[			rarity = e.rarity or (outDef and outDef.rarity) or "common", xp = e.xp, category = e.category or "Other",
			minigame = "rhythm", unlockSources = e.unlock or { { type = "starter" } }, baseCraftTime = e.time,
		})
]==], [==[			rarity = e.rarity or (outDef and outDef.rarity) or "common", xp = e.xp, category = e.category or "Other",
			minigame = "rhythm", unlockSources = e.unlock or { { type = "starter" } }, baseCraftTime = e.time, also = e.also,
		})
]==])
hunk("Recipes", 4, [==[	return rec.xp
end
]==], [==[	return rec.xp
end

-- the first skill that is still too low for the recipe, and the level it needs; levelOf(skill) -> number
function Recipes.lacking(rec, gemId, levelOf)
	local req = Recipes.levelReq(rec, gemId)
	if levelOf(rec.skill) < req then return rec.skill, req end
	if rec.also and levelOf(rec.also.skill) < rec.also.level then return rec.also.skill, rec.also.level end
	return nil
end

-- gives one made item's xp to every skill it teaches; share = a bulk item's part; returns the total
function Recipes.award(rec, gemId, share, give)
	local xp = Recipes.xp(rec, gemId) * share
	give(rec.skill, xp)
	if not rec.also then return xp end
	give(rec.also.skill, rec.also.xp * share)
	return xp + rec.also.xp * share
end
]==])
hunk("SkillConfig", 1, [==[		Double = { Max = 0.16, Exp = 1 }, -- "fine bloom" (double pick) chance on top of 4 %
	},
]==], [==[		Double = { Max = 0.16, Exp = 1 }, -- "fine bloom" (double pick) chance on top of 4 %
	},
}
---------------------------------------------------------------------------
-- [ElysiumMastery] WEAPON LEVELS
-- Every weapon has its own level, from hitting with it (curve: Speed.Weapon), and trains the class it belongs to.
-- A fighter's level with a weapon = Own x that weapon's level + (1 - Own) x its class level. It picks the look of
-- the attacks (AnimConfig.Mastery: adept, master) and nothing else: no damage, frames or reach.
---------------------------------------------------------------------------
K.Mastery = {
	Own = 0.5, -- (proposed)
	Class = { -- (proposed)
		Dagger = "Light", Karambit = "Light", Rapier = "Light", Kali = "Light", TwinBlades = "Light", Fists = "Light",
		Sword = "Medium", Katana = "Medium", Sabre = "Medium", Longsword = "Medium", Gladius = "Medium", Spear = "Medium",
		Qiang = "Medium", Hoplite = "Medium", Bo = "Medium", VikingAxe = "Medium", Mace = "Medium", Moonglaive = "Medium",
		Greatsword = "Heavy", Greataxe = "Heavy", Battleaxe = "Heavy", Twinsun = "Heavy",
	},
]==])
hunk("SkillConfig", 2, [==[K.Gates = {
	-- forged armour by metal: the level needed in the cut's skill (Strength for plate, Dexterity for
	-- the Duelist cut, Magic for the Spellward cut)
]==], [==[K.Gates = {
	-- forged armour by metal: the level needed in the cut's skill (Strength for plate and medium, Dexterity for
	-- the Duelist cut, Magic for the Spellward cut)
]==])
hunk("SkillData", 1, [==[	Helm = "Strength", Cuirass = "Strength", Gauntlets = "Strength", Greaves = "Strength", Sabatons = "Strength",
	DexHelm = "Dexterity", DexCuirass = "Dexterity", DexBracers = "Dexterity", DexGreaves = "Dexterity", DexBoots = "Dexterity",
]==], [==[	Helm = "Strength", Cuirass = "Strength", Gauntlets = "Strength", Greaves = "Strength", Sabatons = "Strength",
	MedHelm = "Strength", MedCuirass = "Strength", MedGauntlets = "Strength", MedGreaves = "Strength", MedBoots = "Strength",
	DexHelm = "Dexterity", DexCuirass = "Dexterity", DexBracers = "Dexterity", DexGreaves = "Dexterity", DexBoots = "Dexterity",
]==])
hunk("ItemModels", 1, [==[	LeftSuffix = "L", -- left-limb twin of a model; a MeshPart cannot be mirrored
	-- Worn armour: slot type to the pieces it covers, each { piece, body part, sided }.
	Worn = {
]==], [==[	LeftSuffix = "L", -- left-limb twin of a model; a MeshPart cannot be mirrored
	-- Worn armour: slot type to the pieces it covers, each { piece, body part, sided, optional }.
	-- An optional piece is worn when the set has it (the older sets have no thigh guards).
	Worn = {
]==])
hunk("ItemModels", 2, [==[		Gloves = { { "Glove", "Hand", true } },
		Pants = { { "Greave", "LowerLeg", true } },
		Boots = { { "Boot", "Foot", true } },
]==], [==[		Gloves = { { "Glove", "Hand", true } },
		Pants = { { "Greave", "LowerLeg", true }, { "Cuisse", "UpperLeg", true, true } },
		Boots = { { "Boot", "Foot", true } },
]==])
hunk("ItemModels", 3, [==[	-- the pauldron (UpperArm) sits over the chestpiece's shoulder even as the arm swings.
	Clearance = { Default = 0.03, Head = 0.025, UpperTorso = 0.04, UpperArm = 0.075, LowerArm = 0.035, Hand = 0.025, LowerLeg = 0.035, Foot = 0.025 },
	-- Forged item types (CraftConfig.Smithing.Types) and the model each uses. "<model><metal>" (SwordSilver) is that
]==], [==[	-- the pauldron (UpperArm) sits over the chestpiece's shoulder even as the arm swings.
	Clearance = { Default = 0.03, Head = 0.025, UpperTorso = 0.04, UpperArm = 0.075, LowerArm = 0.035, Hand = 0.025, UpperLeg = 0.02, LowerLeg = 0.035, Foot = 0.025 },
	-- Forged item types (CraftConfig.Smithing.Types) and the model each uses. "<model><metal>" (SwordSilver) is that
]==])
hunk("ItemModels", 4, [==[	EmptySocket = Color3.fromRGB(38, 32, 30),
	-- Items whose model is not the default of their icon.
]==], [==[	EmptySocket = Color3.fromRGB(38, 32, 30),
	-- A female body wears the set's own female cut ("SteelLady..."), when there is one. Same item, same stats, looks only.
	FemaleSuffix = "Lady",
	FemaleAttr = "ElysiumTorso", -- set by RaceBodies on a body with the female torso
	-- Items whose model is not the default of their icon.
]==])
hunk("ItemModels", 5, [==[	return (set and Data[set .. "Torso"]) and set or nil
end
]==], [==[	return (set and Data[set .. "Torso"]) and set or nil
end

-- The cut of a set this character wears: the set itself, or its female cut on a female body.
function ItemModels.cutOf(char: Instance?, set: string): string
	local lady = set .. CFG.FemaleSuffix
	return (char and char:GetAttribute(CFG.FemaleAttr) ~= nil and Data[lady .. "Torso"]) and lady or set
end

-- The race parts (RaceBodies) stand on the body before it is dressed.
local function hasTusks(char: Instance?): boolean
	for _, d in ipairs(char and char:GetDescendants() or {}) do
		if d:GetAttribute("RaceSlot") == "Tusks" then return true end
	end
	return false
end

-- The female cut's own helm on this character ("SteelLadyHelm"), or nil when the set's helm serves: a male body, or a
-- helm that is not in the game yet. A veil that closes over the mouth has a twin with slits for tusks.
function ItemModels.ladyHelm(char: Instance?, set: string): string?
	local cut = ItemModels.cutOf(char, set)
	if cut == set then return nil end
	local slit = cut .. "TusksHelm"
	if Data[slit] and ItemModels.available(slit) and hasTusks(char) then return slit end
	return ItemModels.available(cut .. "Helm") and cut .. "Helm" or nil
end
]==])
hunk("ItemModels", 6, [==[	if not (pieces and style and look) then return false end
	local wanted = {}
]==], [==[	if not (pieces and style and look) then return false end
	local cut = ItemModels.cutOf(char, style)
	local wanted = {}
]==])
hunk("ItemModels", 7, [==[	for _, piece in ipairs(pieces) do
		local base = (slotType == "Helmet" and ((look.helm and Data[look.helm] and look.helm) or CFG.Helmet[look.style])) or (style .. piece[1])
		for _, side in ipairs(piece[3] and { "Right", "Left" } or { "" }) do
]==], [==[	for _, piece in ipairs(pieces) do
		local base = cut .. piece[1]
		if slotType == "Helmet" then -- a female cut may have its own helm; any other set names it
			base = ItemModels.ladyHelm(char, style) or (look.helm and Data[look.helm] and look.helm) or CFG.Helmet[look.style]
		end
		for _, side in ipairs(piece[3] and { "Right", "Left" } or { "" }) do
]==])
hunk("ItemModels", 8, [==[			local bodyPart = char:FindFirstChild(side .. piece[2])
			if not (bodyPart and bodyPart:IsA("BasePart") and ItemModels.available(name)) then return false end
			table.insert(wanted, { name = name, part = bodyPart })
		end
]==], [==[			local bodyPart = char:FindFirstChild(side .. piece[2])
			local ready = bodyPart and bodyPart:IsA("BasePart") and ItemModels.available(name)
			if ready then
				table.insert(wanted, { name = name, part = bodyPart })
			elseif not piece[4] then
				return false
			end
		end
]==])
hunk("ItemModels", 9, [==[	local turn = CFrame.fromAxisAngle(AXES[hinge.axis], math.rad(hinge.open * fraction))
	for _, d in ipairs(model:GetChildren()) do
]==], [==[	local turn = CFrame.fromAxisAngle(AXES[hinge.axis], math.rad(hinge.open * fraction))
	local slide = CFrame.identity
	local shift = (hinge :: any).shift :: Vector3?
	if shift then -- a mask that is lifted off and laid on top of the helm: out in front of the brow, then up
		slide = CFrame.new(scaled(shift * fraction + Vector3.new(0, 0, -0.4 * math.sin(math.pi * fraction)), size))
	end
	for _, d in ipairs(model:GetChildren()) do
]==])
hunk("ItemModels", 10, [==[			if joint then joint.Enabled = false end
			d.CFrame = pivot * turn * pivot:ToObjectSpace(closed)
			if joint then joint.Enabled = true end
]==], [==[			if joint then joint.Enabled = false end
			d.CFrame = pivot * slide * turn * pivot:ToObjectSpace(closed)
			if joint then joint.Enabled = true end
]==])
hunk("ArmorVisuals", 1, [==[

-- Should hair show? The player's choice wins; otherwise the helmet's default.
function ArmorVisuals.hairHidden(equipment, look)
	local helm = EQ.itemAt(equipment, "Helmet")
]==], [==[

local function optional(name)
	local m = script.Parent:FindFirstChild(name)
	return m and m:IsA("ModuleScript") and require(m) or nil
end

-- Open headgear of the female cuts, measured on the helms. "all" = a diadem or crown, every hair shows; "cap" = a real cap,
-- only the hair below its brow band shows; "deep" = a cap down to the nape, long hair is tied under its edge. The hair
-- system trims by the character's attribute HAIR_CAP (add-on install_haircaps.lua, after the armour roster).
-- OPEN_EARS: those that also leave long ears and horns in sight ("ears": the ears only, Iron's raised visor stands where
-- the horns grow); a helmet item can say openCap = true for the same.
local HAIR_CAP = "ElysiumHairCap"
local OPEN_CAP = { MithralLady = "all", CrimsonSteelLady = "all", GoldLady = "all", SteelLady = "cap", IronLady = "cap", PlatinumLady = "cap",
	ColdIronLady = "cap", ObsidianLady = "cap", AdamantineLady = "deep", SilverLady = "deep", CopperLady = "deep",
	WayfarerLady = "cap", WardenLady = "deep", VanguardLady = "cap", WarlordLady = "deep" }
local OPEN_EARS = { MithralLady = true, GoldLady = true, PlatinumLady = true, CrimsonSteelLady = true, IronLady = "ears", WayfarerLady = true }

-- Under these the lower end of the Aesir antler's brace would hang out like a loose strap: it hides, the antler stays.
local OVER_BRACE = { PlatinumLady = true, WayfarerLady = true, CrimsonSteelLady = true }

-- The set name this character wears the helmet in ("SteelLady" on a female body), or nil for a helmet without a set.
-- A female cut whose own helm is not in the game yet wears the set's helm, so it hides hair like that one.
local function helmCut(char, helm)
	local set, models = helm.look and helm.look.set, optional("ItemModels")
	return set and models and (models.ladyHelm(char, set) and models.cutOf(char, set) or set)
end

-- Should hair show? The player's choice wins; otherwise the helmet's default. char (optional): a female cut may be
-- an open cap although the same helmet closes over a male head.
function ArmorVisuals.hairHidden(equipment, look, char)
	local helm = EQ.itemAt(equipment, "Helmet")
]==])
hunk("ArmorVisuals", 2, [==[	if look and type(look.hideHair) == "boolean" then return look.hideHair end
	return helm.hidesHair == true
end
]==], [==[	if look and type(look.hideHair) == "boolean" then return look.hideHair end
	return helm.hidesHair == true and not (char and OPEN_CAP[helmCut(char, helm) or ""])
end

-- "all", "cap", "deep" or nil: how much hair the worn headgear leaves in sight on this body.
local function hairCap(equipment, char)
	local helm = EQ.itemAt(equipment, "Helmet")
	return helm and OPEN_CAP[helmCut(char, helm) or ""] or nil
end

---------------------------------------------------------------------------
-- What the armour covers, for the race parts under it (bristles, tusks, ruffs, tails)
---------------------------------------------------------------------------
local OVER_TAIL = { FoldedCape = true, TornCape = true, ArmingSkirtCoins = true, Cape = true, ArmingSkirt = true, ArmingSkirtLong = true, CoatSkirt = true, BackTabard = true,
	ArmingSkirtVine = true, ArmingSkirtStep = true, ArmingSkirtLace = true, ArmingSkirtPleat = true, LadyGown = true,
	SplitSkirt = true, SplitSkirtKnee = true, SplitSkirtLong = true,
	LeafPetals = true, CaravanTunic = true, SmithApron = true, SentinelCoat = true, DuellistCoat = true, NightCoat = true, TemplePleats = true,
	CourtTails = true, GlassWrap = true, ScarfCape = true, RidingSkirt = true, PathSurcoat = true, CrestCoat = true, BannerCoat = true } -- cloth kinds that hang behind the hips

local FIXED_MASK = { CopperHelm = true, CoachmanHelm = true } -- closed over the mouth with no visor to lift

local function tellRace(char, equipment)
	local Races = optional("RaceBodies")
	if not (Races and Races.setCovered) then return end -- an older race module: nothing hides, as before
	local chest, helm = EQ.itemAt(equipment, "Chest"), EQ.itemAt(equipment, "Helmet")
	local models, cloth = optional("ItemModelData") or {}, optional("ClothWear")
	local cut = helm and helmCut(char, helm)
	-- A closed helm hides ears and horns, also when the player lets the hair show; an open one never does.
	local open = helm and (helm.openCap or OPEN_EARS[cut or ""])
	if helm and helm.hidesHair == true and open ~= true then char:SetAttribute(Races.CFG.HeadCoveredAttr, true) end
	local helmName = helm and helm.look and (if cut ~= helm.look.set then cut .. "Helm" else helm.look.helm)
	local helmModel = helmName and models[helmName]
	local tail = false
	for _, drape in ipairs(chest and cloth and cloth.drapesFor(chest, char) or {}) do
		tail = tail or OVER_TAIL[drape.kind] == true
	end
	-- every key in one call: a key left out counts as open. A visor hinge marks a closed helm.
	Races.setCovered(char, { Torso = chest ~= nil, LeftLowerArm = chest ~= nil, RightLowerArm = chest ~= nil, Ruff = chest ~= nil,
		Tusks = helmModel ~= nil and (helmModel.hinge ~= nil or FIXED_MASK[helmName] == true), Tail = tail,
		OpenCap = open == true or open == "ears", OpenCrown = open == true, Graft = OVER_BRACE[cut or ""] == true })
end
]==])
hunk("EquipmentClient", 1, [==[	remote:FireServer("HideHair", look.hideHair)
	if pv and pv.model then VIS.setHairHidden(pv.model, VIS.hairHidden(shownEquipment(), look)) end
	refreshHairButton()
]==], [==[	remote:FireServer("HideHair", look.hideHair)
	if pv and pv.model then VIS.setHairHidden(pv.model, VIS.hairHidden(shownEquipment(), look, pv.model)) end
	refreshHairButton()
]==])
hunk("RecipeConfig", 1, [==[		materials = { { "Comp_LeatherStrap", 1 }, { "Gem_Amethyst", 1 } }, unlock = { { type = "component", item = "Gem_Amethyst" } } },
	-- [Wardrobe] underarmour recipes: generated by tools/make_underarmour_recipes.py, do not edit by hand
]==], [==[		materials = { { "Comp_LeatherStrap", 1 }, { "Gem_Amethyst", 1 } }, unlock = { { type = "component", item = "Gem_Amethyst" } } },
	-- [Steelmaw] steel plates laced to wolf hide: worked at the bench, but only by hands that also know the forge (owner, Dec 22)
	{ output = "SteelmawHelm", level = 32, xp = 60, category = "Armour", also = { skill = "Smithing", level = 30, xp = 60 },
		materials = { { "Bar_Steel", 3 }, { "WolfPelt", 1 }, { "WolfFang", 6 }, { "Bone", 2 }, { "Comp_LeatherStrap", 2 } }, unlock = { { type = "component", item = "WolfPelt" } } },
	{ output = "SteelmawChest", level = 38, xp = 80, category = "Armour", also = { skill = "Smithing", level = 36, xp = 80 },
		materials = { { "Bar_Steel", 6 }, { "WolfPelt", 3 }, { "Comp_LeatherStrap", 4 }, { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "WolfPelt" } } },
	{ output = "SteelmawGloves", level = 28, xp = 50, category = "Armour", also = { skill = "Smithing", level = 26, xp = 50 },
		materials = { { "Bar_Steel", 2 }, { "WolfPelt", 1 }, { "Comp_LeatherStrap", 2 } }, unlock = { { type = "component", item = "WolfPelt" } } },
	{ output = "SteelmawPants", level = 34, xp = 65, category = "Armour", also = { skill = "Smithing", level = 32, xp = 65 },
		materials = { { "Bar_Steel", 4 }, { "WolfPelt", 1 }, { "Comp_LeatherStrap", 3 } }, unlock = { { type = "component", item = "WolfPelt" } } },
	{ output = "SteelmawBoots", level = 30, xp = 55, category = "Armour", also = { skill = "Smithing", level = 28, xp = 55 },
		materials = { { "Bar_Steel", 2 }, { "WolfPelt", 1 }, { "Comp_LeatherStrap", 3 } }, unlock = { { type = "component", item = "WolfPelt" } } },
	-- [/Steelmaw]
	-- [Wardrobe] underarmour recipes: generated by tools/make_underarmour_recipes.py, do not edit by hand
]==])
hunk("RecipeConfig", 3, [==[}
R.CraftingCategoryOrder = { "Bandages", "Underarmour", "Clothing", "Leather", "Bags", "Charms" }
R.SmithingCategoryOrder = { "Bars & alloys", "Tools", "Weapons", "Armor", "Ammo", "Rings", "Amulets", "Cut gems" }
]==], [==[}
R.CraftingCategoryOrder = { "Bandages", "Underarmour", "Armour", "Clothing", "Leather", "Bags", "Charms" }
R.SmithingCategoryOrder = { "Bars & alloys", "Tools", "Weapons", "Armor", "Ammo", "Rings", "Amulets", "Cut gems" }
]==])
hunk("CraftFramework", 1, [==[	local lvl = S.level(player, rec.skill)
	local req = Recipes.levelReq(rec, gemId)
	if lvl < req then return nil, ("You need %s %d."):format(rec.skill, req) end
	return rec, Recipes.inputs(rec, gemId), lvl
]==], [==[	local lvl = S.level(player, rec.skill)
	local skill, req = Recipes.lacking(rec, gemId, function(s) return S.level(player, s) end)
	if skill then return nil, ("You need %s %d."):format(skill, req) end
	return rec, Recipes.inputs(rec, gemId), lvl
]==])
hunk("CraftFramework", 2, [==[	local boxed = RS.giveOrBox(player, c, run.kind, outId, rec.outputQty)
	S.addXP(player, rec.skill, Recipes.xp(rec, run.gem))
	RS.discover(player)
]==], [==[	local boxed = RS.giveOrBox(player, c, run.kind, outId, rec.outputQty)
	Recipes.award(rec, run.gem, 1, function(skill, xp) S.addXP(player, skill, xp) end)
	RS.discover(player)
]==])
hunk("BulkService", 1, [==[		local lvl = S.level(player, rec.skill)
		if lvl < Recipes.levelReq(rec, q.gem) then Q.stop(player, "level") return end
		-- materials are consumed per item as it starts (journal in the save)
]==], [==[		local lvl = S.level(player, rec.skill)
		if Recipes.lacking(rec, q.gem, function(s) return S.level(player, s) end) then Q.stop(player, "level") return end
		-- materials are consumed per item as it starts (journal in the save)
]==])
hunk("BulkService", 2, [==[		if grade then q.grades[grade] = (q.grades[grade] or 0) + 1 end
		local xp = Recipes.xp(rec, q.gem) * Recipes.bulkXPShare(rec)
		q.xp += xp
		S.addXP(player, rec.skill, xp)
		S.fire(player, "BulkItem", outId, grade, q.done, q.total)
]==], [==[		if grade then q.grades[grade] = (q.grades[grade] or 0) + 1 end
		q.xp += Recipes.award(rec, q.gem, Recipes.bulkXPShare(rec), function(skill, xp) S.addXP(player, skill, xp) end)
		S.fire(player, "BulkItem", outId, grade, q.done, q.total)
]==])
hunk("CraftBookClient", 1, [==[				local can = known and maxCraftable(rec) > 0
				local pass = match and ((sel.filter == "all") or (sel.filter == "craftable" and can and lvl >= rec.levelReq) or (sel.filter == "missing" and known and not can))
				if pass and (known or (sel.filter == "all" and q == "")) then table.insert(shown, { rec = rec, known = known, name = name, can = can }) end
]==], [==[				local can = known and maxCraftable(rec) > 0
				local pass = match and ((sel.filter == "all") or (sel.filter == "craftable" and can and not Recipes.lacking(rec, nil, level)) or (sel.filter == "missing" and known and not can))
				if pass and (known or (sel.filter == "all" and q == "")) then table.insert(shown, { rec = rec, known = known, name = name, can = can }) end
]==])
hunk("CraftBookClient", 2, [==[					if e.known then
						local color = (lvl < e.rec.levelReq) and UI.Color.Muted or (e.can and UI.Color.Ink or UI.Color.InkSoft)
						b = rowButton(e.name .. (e.rec.outputQty > 1 and (" ×" .. e.rec.outputQty) or ""), "lvl " .. e.rec.levelReq, color,
]==], [==[					if e.known then
						local color = Recipes.lacking(e.rec, nil, level) and UI.Color.Muted or (e.can and UI.Color.Ink or UI.Color.InkSoft)
						b = rowButton(e.name .. (e.rec.outputQty > 1 and (" ×" .. e.rec.outputQty) or ""), "lvl " .. e.rec.levelReq, color,
]==])
hunk("CraftBookClient", 3, [==[			mg, secs, diff, rec.baseCraftTime, (st and st.name or stKind):lower())
		if rec.minigame == "rhythm" and book.best[rec.id] then
]==], [==[			mg, secs, diff, rec.baseCraftTime, (st and st.name or stKind):lower())
		if rec.also then
			local have = level(rec.also.skill)
			info.Text = ("<font color='#%s'>Also %s %d</font> (you: %d) · XP %d\n"):format(
				(have >= rec.also.level and UI.Color.Ink or UI.Color.Alarm):ToHex(), rec.also.skill, rec.also.level, have, rec.also.xp) .. info.Text
		end
		if rec.minigame == "rhythm" and book.best[rec.id] then
]==])

local report = SS:FindFirstChild("ArmourRosterReport") or Instance.new("StringValue")
report.Name = "ArmourRosterReport"
report.Value = table.concat(lines, "\n")
report.Parent = SS
print(report.Value)

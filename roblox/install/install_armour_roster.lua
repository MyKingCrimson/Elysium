-- Elysium: armour roster data (hide and lore items, forged armour in three cuts). Edit mode. Safe to run again.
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

-- Hide and lore armour items, before the belts in EquipmentData.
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
		name = "Greycoat Helm", kind = "armor", slot = "Helmet", set = "Wolf", rarity = "uncommon", stack = 1, weight = 1.1,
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
		name = "Inquisitor Helm", kind = "armor", slot = "Helmet", set = "Inquisitor", rarity = "rare", stack = 1, weight = 1.2,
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
		name = "Viatic Pilgrim Helm", kind = "armor", slot = "Helmet", set = "Viatic", rarity = "uncommon", stack = 1, weight = 0.8,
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
		desc = "Siren's End armour cut from a leviathan calf, roped together the way they rig their bone ships.",
		stats = { Armor = 6, Poise = 3 },
		look = { set = "Leviathan", style = "mail", color = hex("#7FD0D8"), helm = "LeviathanHelm" },
	},
	LeviathanChest = {
		name = "Leviathan Bone Harness", kind = "armor", slot = "Chest", set = "Leviathan", rarity = "rare", stack = 1, weight = 6.8,
		caption = "Chestpiece · mail",
		desc = "Siren's End armour cut from a leviathan calf, roped together the way they rig their bone ships.",
		stats = { Armor = 12, Poise = 6, Speed = -0.2 },
		look = { set = "Leviathan", style = "mail", color = hex("#7FD0D8") },
	},
	LeviathanGloves = {
		name = "Leviathan Bone Gloves", kind = "armor", slot = "Gloves", set = "Leviathan", rarity = "rare", stack = 1, weight = 1.5,
		caption = "Gloves · mail",
		desc = "Siren's End armour cut from a leviathan calf, roped together the way they rig their bone ships.",
		stats = { Armor = 3, Poise = 2 },
		look = { set = "Leviathan", style = "mail", color = hex("#7FD0D8") },
	},
	LeviathanGreaves = {
		name = "Leviathan Bone Greaves", kind = "armor", slot = "Pants", set = "Leviathan", rarity = "rare", stack = 1, weight = 2.7,
		caption = "Pants · mail",
		desc = "Siren's End armour cut from a leviathan calf, roped together the way they rig their bone ships.",
		stats = { Armor = 5, Poise = 3 },
		look = { set = "Leviathan", style = "mail", color = hex("#7FD0D8") },
	},
	LeviathanBoots = {
		name = "Leviathan Bone Boots", kind = "armor", slot = "Boots", set = "Leviathan", rarity = "rare", stack = 1, weight = 1.8,
		caption = "Boots · mail",
		desc = "Siren's End armour cut from a leviathan calf, roped together the way they rig their bone ships.",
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
		name = "Vessina Veil Helm", kind = "armor", slot = "Helmet", set = "Vessina", rarity = "rare", stack = 1, weight = 1.1,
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
		desc = "Plates of trained living wood, grown to the wearer and bound in bark. Moss keeps it alive.",
		stats = { Armor = 4, Poise = 2, Health = 3 },
		look = { set = "Arrendell", style = "leather", color = hex("#9AD86A"), helm = "ArrendellHelm" },
	},
	ArrendellChest = {
		name = "Arrendell Grownwood Jerkin", kind = "armor", slot = "Chest", set = "Arrendell", rarity = "rare", stack = 1, weight = 4,
		caption = "Chestpiece · leather",
		desc = "Plates of trained living wood, grown to the wearer and bound in bark. Moss keeps it alive.",
		stats = { Armor = 9, Poise = 3, Health = 3 },
		look = { set = "Arrendell", style = "leather", color = hex("#9AD86A") },
	},
	ArrendellGloves = {
		name = "Arrendell Grownwood Gloves", kind = "armor", slot = "Gloves", set = "Arrendell", rarity = "rare", stack = 1, weight = 0.9,
		caption = "Gloves · leather",
		desc = "Plates of trained living wood, grown to the wearer and bound in bark. Moss keeps it alive.",
		stats = { Armor = 2, Poise = 1, Health = 3 },
		look = { set = "Arrendell", style = "leather", color = hex("#9AD86A") },
	},
	ArrendellGreaves = {
		name = "Arrendell Grownwood Greaves", kind = "armor", slot = "Pants", set = "Arrendell", rarity = "rare", stack = 1, weight = 1.6,
		caption = "Pants · leather",
		desc = "Plates of trained living wood, grown to the wearer and bound in bark. Moss keeps it alive.",
		stats = { Armor = 4, Poise = 1, Health = 3 },
		look = { set = "Arrendell", style = "leather", color = hex("#9AD86A") },
	},
	ArrendellBoots = {
		name = "Arrendell Grownwood Boots", kind = "armor", slot = "Boots", set = "Arrendell", rarity = "rare", stack = 1, weight = 1.1,
		caption = "Boots · leather",
		desc = "Plates of trained living wood, grown to the wearer and bound in bark. Moss keeps it alive.",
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
		desc = "The Colosseum's kit: crested helm, one great armoured arm, the golden road on the belt.",
		stats = { Armor = 5, Poise = 2, Damage = 1 },
		look = { set = "Gladiator", style = "plate", color = hex("#E3B23C"), helm = "GladiatorHelm" },
	},
	GladiatorChest = {
		name = "Auramvale Gladiator Harness", kind = "armor", slot = "Chest", set = "Gladiator", rarity = "rare", stack = 1, weight = 5.4,
		caption = "Chestpiece · plate",
		desc = "The Colosseum's kit: crested helm, one great armoured arm, the golden road on the belt.",
		stats = { Armor = 10, Poise = 5, Damage = 1, Speed = -0.4 },
		look = { set = "Gladiator", style = "plate", color = hex("#E3B23C") },
	},
	GladiatorGloves = {
		name = "Auramvale Gladiator Gloves", kind = "armor", slot = "Gloves", set = "Gladiator", rarity = "rare", stack = 1, weight = 1.2,
		caption = "Gloves · plate",
		desc = "The Colosseum's kit: crested helm, one great armoured arm, the golden road on the belt.",
		stats = { Armor = 2, Poise = 1, Damage = 1 },
		look = { set = "Gladiator", style = "plate", color = hex("#E3B23C") },
	},
	GladiatorGreaves = {
		name = "Auramvale Gladiator Greaves", kind = "armor", slot = "Pants", set = "Gladiator", rarity = "rare", stack = 1, weight = 2.2,
		caption = "Pants · plate",
		desc = "The Colosseum's kit: crested helm, one great armoured arm, the golden road on the belt.",
		stats = { Armor = 4, Poise = 2, Damage = 1 },
		look = { set = "Gladiator", style = "plate", color = hex("#E3B23C") },
	},
	GladiatorBoots = {
		name = "Auramvale Gladiator Boots", kind = "armor", slot = "Boots", set = "Gladiator", rarity = "rare", stack = 1, weight = 1.4,
		caption = "Boots · plate",
		desc = "The Colosseum's kit: crested helm, one great armoured arm, the golden road on the belt.",
		stats = { Armor = 2, Poise = 1, Damage = 1 },
		look = { set = "Gladiator", style = "plate", color = hex("#E3B23C") },
	},
]==]
	if not m then
		note("EquipmentData: NOT FOUND")
	elseif string.find(m.Source, "[ArmourSets]", 1, true) then
		local a = string.find(m.Source, "\t-- [ArmourSets]", 1, true)
		local b = string.find(m.Source, "\t-- Belts", 1, true)
		if a and b and a < b then
			m.Source = string.sub(m.Source, 1, a - 1) .. block .. string.sub(m.Source, b)
			note("EquipmentData: armour sets replaced")
		else
			note("EquipmentData: NOT APPLIED (markers out of order)")
		end
	else
		local b = string.find(m.Source, "\t-- Belts", 1, true)
		if b then
			m.Source = string.sub(m.Source, 1, b - 1) .. block .. string.sub(m.Source, b)
			note("EquipmentData: armour sets added")
		else
			note("EquipmentData: NOT APPLIED (no Belts anchor)")
		end
	end
end
hunk("CraftConfig", 1, [==[	"Emerald", "Ruby", "Platinum", "Diamond", "Mithral", "Adamante", "GlacialObsidian" }

]==], [==[	"Emerald", "Ruby", "Platinum", "Diamond", "Mithral", "Adamante", "GlacialObsidian" }

-- Every metal that can be forged into armour: each has its own smithing look in three cuts
-- (Strength plate, Dexterity, Arcane; models in roblox/models/items/armour_forged.py and armour_styles.py).
local ARMOUR_METALS = { "Copper", "Iron", "Silver", "Steel", "ColdIron", "Gold", "Obsidian", "CrimsonSteel", "Platinum", "Mithral", "Adamantine" }

]==])
hunk("CraftConfig", 2, [==[		Helm = { name = "Helm", station = "Anvil", bars = 2, comps = { LeatherStrap = 1 }, lvl = 3, hits = 6, kind = "armor", slot = "Helmet",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Armor = 6, Poise = 3, Weight = 3 } },
		Cuirass = { name = "Cuirass", station = "Anvil", bars = 5, comps = { LeatherStrap = 2 }, lvl = 8, hits = 10, kind = "armor", slot = "Chest",
]==], [==[		Helm = { name = "Helm", station = "Anvil", bars = 2, comps = { LeatherStrap = 1 }, lvl = 3, hits = 6, kind = "armor", slot = "Helmet",
			metals = ARMOUR_METALS, base = { Armor = 6, Poise = 3, Weight = 3 } },
		Cuirass = { name = "Cuirass", station = "Anvil", bars = 5, comps = { LeatherStrap = 2 }, lvl = 8, hits = 10, kind = "armor", slot = "Chest",
]==])
hunk("CraftConfig", 3, [==[		Cuirass = { name = "Cuirass", station = "Anvil", bars = 5, comps = { LeatherStrap = 2 }, lvl = 8, hits = 10, kind = "armor", slot = "Chest",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Armor = 16, Poise = 9, Weight = 12, Slow = 1 } },
		Gauntlets = { name = "Gauntlets", station = "Anvil", bars = 2, comps = { ClothWrap = 1 }, lvl = 2, hits = 5, kind = "armor", slot = "Gloves",
]==], [==[		Cuirass = { name = "Cuirass", station = "Anvil", bars = 5, comps = { LeatherStrap = 2 }, lvl = 8, hits = 10, kind = "armor", slot = "Chest",
			metals = ARMOUR_METALS, base = { Armor = 16, Poise = 9, Weight = 12, Slow = 1 } },
		Gauntlets = { name = "Gauntlets", station = "Anvil", bars = 2, comps = { ClothWrap = 1 }, lvl = 2, hits = 5, kind = "armor", slot = "Gloves",
]==])
hunk("CraftConfig", 4, [==[		Gauntlets = { name = "Gauntlets", station = "Anvil", bars = 2, comps = { ClothWrap = 1 }, lvl = 2, hits = 5, kind = "armor", slot = "Gloves",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Armor = 4, Poise = 2, Weight = 2 } },
		Greaves = { name = "Greaves", station = "Anvil", bars = 3, comps = { LeatherStrap = 1 }, lvl = 5, hits = 7, kind = "armor", slot = "Pants",
]==], [==[		Gauntlets = { name = "Gauntlets", station = "Anvil", bars = 2, comps = { ClothWrap = 1 }, lvl = 2, hits = 5, kind = "armor", slot = "Gloves",
			metals = ARMOUR_METALS, base = { Armor = 4, Poise = 2, Weight = 2 } },
		Greaves = { name = "Greaves", station = "Anvil", bars = 3, comps = { LeatherStrap = 1 }, lvl = 5, hits = 7, kind = "armor", slot = "Pants",
]==])
hunk("CraftConfig", 5, [==[		Greaves = { name = "Greaves", station = "Anvil", bars = 3, comps = { LeatherStrap = 1 }, lvl = 5, hits = 7, kind = "armor", slot = "Pants",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Armor = 8, Poise = 5, Weight = 7, Slow = 0.5 } },
		Sabatons = { name = "Sabatons", station = "Anvil", bars = 2, comps = { LeatherStrap = 1 }, lvl = 2, hits = 5, kind = "armor", slot = "Boots",
]==], [==[		Greaves = { name = "Greaves", station = "Anvil", bars = 3, comps = { LeatherStrap = 1 }, lvl = 5, hits = 7, kind = "armor", slot = "Pants",
			metals = ARMOUR_METALS, base = { Armor = 8, Poise = 5, Weight = 7, Slow = 0.5 } },
		Sabatons = { name = "Sabatons", station = "Anvil", bars = 2, comps = { LeatherStrap = 1 }, lvl = 2, hits = 5, kind = "armor", slot = "Boots",
]==])
hunk("CraftConfig", 6, [==[		Sabatons = { name = "Sabatons", station = "Anvil", bars = 2, comps = { LeatherStrap = 1 }, lvl = 2, hits = 5, kind = "armor", slot = "Boots",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Armor = 4, Poise = 2, Weight = 2.5 } },
		Ring = { name = "Ring", station = "Jeweller", bars = 1, comps = {}, lvl = 0, hits = 4, kind = "ring", slot = "Ring", gems = true,
]==], [==[		Sabatons = { name = "Sabatons", station = "Anvil", bars = 2, comps = { LeatherStrap = 1 }, lvl = 2, hits = 5, kind = "armor", slot = "Boots",
			metals = ARMOUR_METALS, base = { Armor = 4, Poise = 2, Weight = 2.5 } },
		-- The Dexterity cut (armorCut = "Dex"): the same smithing cut down to its core over leather. Light, no slow. (proposed)
		DexHelm = { name = "Duelist's Helm", station = "Anvil", bars = 1, comps = { LeatherStrap = 1 }, lvl = 5, hits = 5, kind = "armor", slot = "Helmet", armorCut = "Dex",
			metals = ARMOUR_METALS, base = { Armor = 3.6, Poise = 1.5, Weight = 1.5 } },
		DexCuirass = { name = "Duelist's Cuirass", station = "Anvil", bars = 3, comps = { LeatherStrap = 3 }, lvl = 10, hits = 8, kind = "armor", slot = "Chest", armorCut = "Dex",
			metals = ARMOUR_METALS, base = { Armor = 9.6, Poise = 4.5, Weight = 6 } },
		DexBracers = { name = "Duelist's Bracers", station = "Anvil", bars = 1, comps = { LeatherStrap = 1 }, lvl = 4, hits = 4, kind = "armor", slot = "Gloves", armorCut = "Dex",
			metals = ARMOUR_METALS, base = { Armor = 2.4, Poise = 1, Weight = 1 } },
		DexGreaves = { name = "Duelist's Greaves", station = "Anvil", bars = 2, comps = { LeatherStrap = 2 }, lvl = 7, hits = 6, kind = "armor", slot = "Pants", armorCut = "Dex",
			metals = ARMOUR_METALS, base = { Armor = 4.8, Poise = 2.5, Weight = 3.5 } },
		DexBoots = { name = "Duelist's Boots", station = "Anvil", bars = 1, comps = { LeatherStrap = 1 }, lvl = 4, hits = 4, kind = "armor", slot = "Boots", armorCut = "Dex",
			metals = ARMOUR_METALS, base = { Armor = 2.4, Poise = 1, Weight = 1.2 } },
		-- The Arcane cut (armorCut = "Arcane"): the metal as fittings round a focus on cloth. Little armour, Ward instead. (proposed)
		ArcaneCrown = { name = "Spellward Crown", station = "Anvil", bars = 1, comps = { ClothWrap = 2 }, lvl = 6, hits = 5, kind = "armor", slot = "Helmet", armorCut = "Arcane",
			metals = ARMOUR_METALS, base = { Armor = 1.8, Poise = 0.8, Ward = 2, Weight = 0.9 } },
		ArcaneRobe = { name = "Spellward Robe", station = "Anvil", bars = 2, comps = { ClothWrap = 4 }, lvl = 11, hits = 8, kind = "armor", slot = "Chest", armorCut = "Arcane",
			metals = ARMOUR_METALS, base = { Armor = 4.8, Poise = 2.2, Ward = 4, Resolve = 1, Weight = 3.6 } },
		ArcaneCuffs = { name = "Spellward Cuffs", station = "Anvil", bars = 1, comps = { ClothWrap = 1 }, lvl = 5, hits = 4, kind = "armor", slot = "Gloves", armorCut = "Arcane",
			metals = ARMOUR_METALS, base = { Armor = 1.2, Poise = 0.5, Ward = 1, Weight = 0.6 } },
		ArcaneLeggings = { name = "Spellward Leggings", station = "Anvil", bars = 1, comps = { ClothWrap = 2 }, lvl = 8, hits = 6, kind = "armor", slot = "Pants", armorCut = "Arcane",
			metals = ARMOUR_METALS, base = { Armor = 2.4, Poise = 1.2, Ward = 2, Weight = 2.1 } },
		ArcaneShoes = { name = "Spellward Shoes", station = "Anvil", bars = 1, comps = { ClothWrap = 1 }, lvl = 5, hits = 4, kind = "armor", slot = "Boots", armorCut = "Arcane",
			metals = ARMOUR_METALS, base = { Armor = 1.2, Poise = 0.5, Ward = 1, Weight = 0.7 } },
		Ring = { name = "Ring", station = "Jeweller", bars = 1, comps = {}, lvl = 0, hits = 4, kind = "ring", slot = "Ring", gems = true,
]==])
hunk("CraftData", 1, [==[		def.icon = SLOT_ICON[T.slot]
		def.stats = { Armor = stats.Armor, Poise = stats.Poise, Speed = stats.Speed, Ward = stats.Ward }
		def.look = { style = "plate", color = hex(M.color), trim = hex(M.color):Lerp(Color3.new(0, 0, 0), 0.35) }
		def.hidesHair = T.slot == "Helmet"
]==], [==[		def.icon = SLOT_ICON[T.slot]
		def.stats = { Armor = stats.Armor, Poise = stats.Poise, Speed = stats.Speed, Ward = stats.Ward, Resolve = stats.Resolve }
		-- Each metal has its own set of models per combat cut (ItemModels: <Metal>Helm, <Metal>DexHelm,
		-- <Metal>ArcaneTorso...); a socketed gem colours its sockets. Metals without a set fall back to
		-- the plate set tinted by `color`.
		local set = info.mat .. (T.armorCut or "")
		def.look = { style = "plate", color = hex(M.color), trim = hex(M.color):Lerp(Color3.new(0, 0, 0), 0.35),
			set = set, helm = set .. "Helm", socket = true, gem = gem and hex(gem.color) or nil }
		def.hidesHair = T.slot == "Helmet"
]==])
hunk("Recipes", 1, [==[	Helm = "Armor", Cuirass = "Armor", Gauntlets = "Armor", Greaves = "Armor", Sabatons = "Armor",
	Arrowheads = "Ammo", Ring = "Rings", Amulet = "Amulets", Gem = "Cut gems",
]==], [==[	Helm = "Armor", Cuirass = "Armor", Gauntlets = "Armor", Greaves = "Armor", Sabatons = "Armor",
	DexHelm = "Armor", DexCuirass = "Armor", DexBracers = "Armor", DexGreaves = "Armor", DexBoots = "Armor",
	ArcaneCrown = "Armor", ArcaneRobe = "Armor", ArcaneCuffs = "Armor", ArcaneLeggings = "Armor", ArcaneShoes = "Armor",
	Arrowheads = "Ammo", Ring = "Rings", Amulet = "Amulets", Gem = "Cut gems",
]==])
hunk("ForgeClient", 1, [==[	Anvil = { { "Tools", { "Pickaxe", "Hammer", "Hatchet" } }, { "Weapons", { "Dagger", "Sword", "Mace", "Spear", "Battleaxe" } },
		{ "Armour", { "Helm", "Cuirass", "Gauntlets", "Greaves", "Sabatons" } }, { "Ammo", { "Arrowheads" } } },
	Jeweller = { { "Rings", { "Ring" } }, { "Amulets", { "Amulet" } }, { "Cut gems", { "Gem" } } },
]==], [==[	Anvil = { { "Tools", { "Pickaxe", "Hammer", "Hatchet" } }, { "Weapons", { "Dagger", "Sword", "Mace", "Spear", "Battleaxe" } },
		{ "Armour", { "Helm", "Cuirass", "Gauntlets", "Greaves", "Sabatons" } }, { "Duelist armour", { "DexHelm", "DexCuirass", "DexBracers", "DexGreaves", "DexBoots" } },
		{ "Spellward armour", { "ArcaneCrown", "ArcaneRobe", "ArcaneCuffs", "ArcaneLeggings", "ArcaneShoes" } }, { "Ammo", { "Arrowheads" } } },
	Jeweller = { { "Rings", { "Ring" } }, { "Amulets", { "Amulet" } }, { "Cut gems", { "Gem" } } },
]==])
hunk("SkillConfig", 1, [==[K.Gates = {
	-- forged armour (Helm, Cuirass, Gauntlets, Greaves, Sabatons) by metal: Strength level
	ForgedArmour = { Copper = 1, Iron = 10, Steel = 20, ColdIron = 30, CrimsonSteel = 45, Mithral = 55, Adamantine = 70 },
	-- hand-made armour by look style
]==], [==[K.Gates = {
	-- forged armour by metal: the level needed in the cut's skill (Strength for plate, Dexterity for
	-- the Duelist cut, Magic for the Spellward cut)
	ForgedArmour = { Copper = 1, Iron = 10, Silver = 15, Steel = 20, ColdIron = 30, Gold = 35, Obsidian = 40, CrimsonSteel = 45, Platinum = 50, Mithral = 55, Adamantine = 70 },
	-- hand-made armour by look style
]==])
hunk("SkillData", 1, [==[---------------------------------------------------------------------------
local ARMOUR_TYPES = { Helm = true, Cuirass = true, Gauntlets = true, Greaves = true, Sabatons = true }
function D.gateFor(id, def)
]==], [==[---------------------------------------------------------------------------
-- forged armour type -> the skill that gates it: Strength cut, Dexterity cut, Arcane cut
local ARMOUR_TYPES = {
	Helm = "Strength", Cuirass = "Strength", Gauntlets = "Strength", Greaves = "Strength", Sabatons = "Strength",
	DexHelm = "Dexterity", DexCuirass = "Dexterity", DexBracers = "Dexterity", DexGreaves = "Dexterity", DexBoots = "Dexterity",
	ArcaneCrown = "Magic", ArcaneRobe = "Magic", ArcaneCuffs = "Magic", ArcaneLeggings = "Magic", ArcaneShoes = "Magic",
}
function D.gateFor(id, def)
]==])
hunk("SkillData", 2, [==[		local lvl = K.Gates.ForgedArmour[craft.mat]
		if lvl and lvl > 1 then return { Strength = lvl } end
		return nil
]==], [==[		local lvl = K.Gates.ForgedArmour[craft.mat]
		if lvl and lvl > 1 then return { [ARMOUR_TYPES[craft.type]] = lvl } end
		return nil
]==])

local report = SS:FindFirstChild("ArmourRosterReport") or Instance.new("StringValue")
report.Name = "ArmourRosterReport"
report.Value = table.concat(lines, "\n")
report.Parent = SS
print(report.Value)

--!strict
-- Purpose: what a diver finds and what a diver wears, in ItemData's shape, with crafting recipes and guide values.
-- Dependencies: none. ItemData merges .Items (patch marker [ElysiumDiving]), so pack, F2 menu, market and GiveItem see them.
-- Public: .Items { [id] = def }, .Finds { [id] = true } (what a lift bladder may carry), .Value { [id] = gold }, .Recipes (RecipeConfig.Crafting rows),
--   .Opens { [id] = { { id, least, most } } }.

local M = {}
M.Items = {} :: { [string]: any }
M.Finds = {} :: { [string]: boolean }
M.Value = {} :: { [string]: number }

local function find(id: string, name: string, rarity: string, icon: string, color: string, weight: number, value: number, stack: number, desc: string)
	M.Items[id] = { name = name, kind = "material", rarity = rarity, stack = stack, weight = weight, icon = icon, iconColor = Color3.fromHex(color), caption = "From the seabed", desc = desc }
	M.Finds[id], M.Value[id] = true, value
end
-- BogOak, CopperSheathing and ShipsBell are the names the ships' upgrades ask for.
find("OldShipIron", "Old Ship Iron", "common", "bar", "#6B5A4E", 2.5, 14, 20, "Nails and knees from a drowned hull. The rust is only skin deep. It smelts like any other iron.")
find("BogOak", "Black Bog-oak", "uncommon", "bar", "#2B2622", 4, 38, 20, "Ship's oak that lay so long in the dark it turned black and hard as horn. Shipwrights ask for it by name.")
find("CopperSheathing", "Copper Sheathing", "uncommon", "bar", "#6F9A86", 3, 32, 20, "Green plates from below a waterline. Worms do not like the taste.")
find("ShipsBell", "Ship's Bell", "rare", "charm", "#8A7A52", 14, 420, 1, "The name on it is still readable. Somewhere a harbour stopped ringing back.")
find("SealedCask", "Sealed Oil Cask", "uncommon", "bag", "#5D4B3C", 12, 90, 3, "Dwarf whale oil, still tight after all these years. Open it on dry ground.")
find("DrownedAmphora", "Drowned Amphora", "common", "flask", "#A2745A", 5, 45, 5, "Orchard clay with the stopper waxed in. Something moves inside when you tilt it.")
find("RedCoral", "Red Coral", "uncommon", "horn", "#8E3B3A", 0.6, 60, 20, "It grows a finger's width in a lifetime, and only where the light is almost gone.")
find("BlackPearl", "Black Pearl", "rare", "gem", "#3E4650", 0.1, 380, 10, "Clams below the light make these. Hold it to a lamp and there is green in it.")
find("StormGlass", "Storm-glass", "rare", "gem", "#8FB4C6", 1, 260, 10, "Lightning went into the sand here and stayed. It hums before bad weather.")
find("OldHackSilver", "Drowned Hack-silver", "uncommon", "coin", "#A9ABA6", 1.5, 110, 20, "Arm rings and coins chopped up for their weight. Nobody asked the silver whose it was.")
find("BoneScrimshaw", "Sailor's Scrimshaw", "rare", "bone", "#C9BFA6", 0.8, 210, 5, "A dwarf whale's tooth, carved on a long watch: a door, a table, a plate set for one.")
find("TollCoin", "Tolled Coin", "rare", "coin", "#B9A36A", 0.2, 150, 50, "Given to the sea with a fish and a name. It was never yours.")
find("LapisIdol", "Lapis Votive", "legendary", "charm", "#2F4F86", 3, 1900, 1, "A small blue figure with its hands folded. Its eyes are shell, and they are very patient.")
find("AbyssalPearl", "Pearl of the Black Water", "legendary", "gem", "#CFE3EA", 0.2, 2600, 1, "It gives a little cold light of its own. It is brighter on the ebb.")

-- "I will return your dead to your waters with proper words."
M.Items.DrownedName = {
	name = "Name of the Drowned", kind = "quest", rarity = "rare", stack = 10, weight = 0.1, icon = "charm", iconColor = Color3.fromHex("#9AA7A2"), caption = "A sailor's name-tag",
	desc = "A bone tag with a name cut into it. Say the words over deep water and let it go. Or sell it; there are people who buy names.",
}
M.Value.DrownedName = 160

local function gear(id: string, name: string, kind: string, rarity: string, icon: string, color: string, weight: number, value: number, stack: number, caption: string, desc: string)
	M.Items[id] = { name = name, kind = kind, rarity = rarity, stack = stack, weight = weight, icon = icon, iconColor = Color3.fromHex(color), caption = caption, desc = desc, dive = if kind == "consumable" then id else nil }
	M.Value[id] = value
end
gear("DivingStone", "Diving Stone", "consumable", "common", "ore", "#77736A", 4, 12, 5, "Diver's kit", "Flat, smooth, with a hole for the rope. Take it in your arms and you are at the bottom before you have used a breath. It stays there.")
gear("DiversLamp", "Diver's Lamp", "consumable", "uncommon", "flask", "#7A1F1A", 3, 140, 1, "Diver's kit · burns Dwarf Whale Oil", "Whale oil burns dark red under water and does not go out until it is gone. Eels hate it. Larger things are drawn to it.")
gear("DiversHook", "Diver's Hook", "material", "uncommon", "pick", "#6E6A5E", 2.5, 90, 1, "Diver's kit · carried", "Short, flat and mean. What the sea has sealed opens in less than half the time.")
gear("LiftBladder", "Lift Bladder", "consumable", "common", "bag", "#A38B6A", 0.6, 25, 10, "Diver's kit", "Tie it to the heaviest thing you found and let go. It rises to the surface and bobs there for whoever gets to it first.")
gear("AirBladder", "Air Bladder", "consumable", "uncommon", "bag", "#B79F7C", 0.6, 45, 5, "Diver's kit", "A goat's bladder full of morning air. One long breath, twenty seconds, tastes of goat.")
gear("GooseGrease", "Goose Grease", "consumable", "common", "flask", "#D8CFA8", 0.4, 18, 10, "Diver's kit", "Rubbed on thick. The cold needs twice as long to find you. So do your friends.")
gear("Lungwort", "Lungwort Tea", "consumable", "uncommon", "flask", "#6E8C6A", 0.4, 40, 10, "Diver's kit", "Bitter and grey-green. For five minutes the chest feels one size larger.")
gear("SaltDrakeSkins", "Salt-drake Skins", "material", "rare", "hide", "#3F5358", 6, 900, 1, "Diver's kit · carried, worn in the water", "Cut from the medium beasts of the Cradle and sewn with sinew. Sixty studs deeper before the sea begins to lean on you.")
gear("DeepSkins", "Deepwalker's Skins", "material", "legendary", "hide", "#22303A", 8, 4800, 1, "Diver's kit · carried, worn in the water", "Drake skin over black coral rings, as the divers of the deep-water clergy wear. The Black lets you in. It does not promise to let you out.")

M.Opens = {
	SealedCask = { { "WhaleOil", 6, 10 } },
	DrownedAmphora = { { "PathCoin", 1, 4 }, { "SeaPearl", 0, 1 } },
}
M.Items.SealedCask.dive, M.Items.DrownedAmphora.dive, M.Items.DrownedName.dive = "Open", "Open", "Name"

local COMPONENT = function(item: string) return { { type = "component", item = item } } end
M.Recipes = {
	{ output = "DivingStone", level = 1, xp = 8, category = "Diving", materials = { { "Comp_ClothWrap", 1 } }, unlock = { { type = "starter" } } },
	{ output = "GooseGrease", qty = 2, level = 4, xp = 16, category = "Diving", materials = { { "WhaleOil", 1 }, { "Comp_ClothWrap", 1 } }, unlock = { { type = "starter" } } },
	{ output = "LiftBladder", qty = 2, level = 6, xp = 22, category = "Diving", materials = { { "Comp_LeatherStrap", 1 }, { "Comp_ClothWrap", 1 } }, unlock = COMPONENT("Comp_LeatherStrap") },
	{ output = "AirBladder", level = 10, xp = 34, category = "Diving", materials = { { "Comp_LeatherStrap", 2 } }, unlock = COMPONENT("Comp_LeatherStrap") },
	{ output = "DiversHook", level = 12, xp = 44, category = "Diving", materials = { { "OldShipIron", 4 }, { "Comp_LeatherStrap", 1 } }, unlock = COMPONENT("OldShipIron") },
	{ output = "DiversLamp", level = 16, xp = 58, category = "Diving", materials = { { "CopperSheathing", 2 }, { "WhaleOil", 1 }, { "Comp_LeatherStrap", 1 } }, unlock = COMPONENT("CopperSheathing") },
	{ output = "Lungwort", qty = 2, level = 18, xp = 60, category = "Diving", materials = { { "SeaCoral", 2 }, { "Comp_ClothWrap", 1 } }, unlock = COMPONENT("SeaCoral") },
	{ output = "SaltDrakeSkins", level = 30, xp = 140, category = "Diving", materials = { { "Comp_LeatherStrap", 8 }, { "RedCoral", 4 }, { "WhaleOil", 4 } }, unlock = COMPONENT("RedCoral") },
	{ output = "DeepSkins", level = 55, xp = 420, category = "Diving", materials = { { "SaltDrakeSkins", 1 }, { "BlackPearl", 6 }, { "StormGlass", 3 }, { "RedCoral", 10 } }, unlock = COMPONENT("BlackPearl") },
}
-- old iron is straightened and forged into bars like any other
table.insert(M.Recipes, { output = "Bar_Iron", level = 8, xp = 20, category = "Diving", materials = { { "OldShipIron", 2 } }, unlock = COMPONENT("OldShipIron") })
for _, row in M.Recipes do
	(row :: any).graded = false -- a stone is a stone: kit has no grades, so its id stays the same in every pack
end

return M

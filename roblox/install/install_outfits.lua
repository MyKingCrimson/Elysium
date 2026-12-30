-- Elysium: drawn outfits (underarmour with its own legs), their recipes and the bigger wardrobe. Edit mode. Safe to run again.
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

-- Drawn outfits, in EquipmentData. The outfits' block sits before the armour sets', and both before the belts.
do
	local m = find("EquipmentData")
	local block = [==[	-- [Outfits] drawn outfits, shirt and legs in one (roblox/tools/make_wardrobe_items.py, do not edit by hand). Stats are first proposals.
	CopperOutfit = {
		name = "Tinker's Jack", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 2.5,
		caption = "Underarmour · copper, heavy",
		desc = "Laced at the side with copper tips. It smells of flux and other people's kettles.",
		stats = { Armor = 1, Poise = 2 },
		look = { style = "cloth", color = hex("#a9793c"), trim = hex("#6a4426"), sheet = "CopperShirt", legs = "CopperLegs", asPainted = true },
	},
	IronOutfit = {
		name = "Forge Shirt", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 2.5,
		caption = "Underarmour · iron, heavy",
		desc = "Madder wool under a leather bib, and a hem that has met the fire before.",
		stats = { Armor = 1, Poise = 2 },
		look = { style = "cloth", color = hex("#7a3b30"), trim = hex("#4a3226"), sheet = "IronShirt", legs = "IronLegs", asPainted = true },
	},
	ColdIronOutfit = {
		name = "Frostwool", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 2.5,
		caption = "Underarmour · cold iron, heavy",
		desc = "Knitted thick for the high passes. The blue nails in the band keep more than wind out.",
		stats = { Armor = 2, Poise = 3 },
		look = { style = "cloth", color = hex("#b9bcbc"), trim = hex("#41607a"), sheet = "ColdIronShirt", legs = "ColdIronLegs", asPainted = true },
	},
	SteelOutfit = {
		name = "Knight's Pourpoint", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 2.5,
		caption = "Underarmour · steel, heavy",
		desc = "Midnight quilting drawn in at the waist, with mail where a blade would look first.",
		stats = { Armor = 2, Poise = 3 },
		look = { style = "cloth", color = hex("#26335a"), trim = hex("#d0ac58"), sheet = "SteelShirt", legs = "SteelLegs", asPainted = true },
	},
	ObsidianOutfit = {
		name = "Ash Bindings", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 2.5,
		caption = "Underarmour · obsidian, heavy",
		desc = "Ash-grey linen wound tight and knotted. Glass armour forgives no loose thread.",
		stats = { Armor = 3, Poise = 4 },
		look = { style = "cloth", color = hex("#8c8680"), trim = hex("#3a3432"), sheet = "ObsidianShirt", legs = "ObsidianLegs", asPainted = true },
	},
	CrimsonOutfit = {
		name = "Cooling-Drop Gambeson", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 2.5,
		caption = "Underarmour · crimson, heavy",
		desc = "Black silk, sewn in long drops, the way the metal looks as it leaves the river.",
		stats = { Armor = 3, Poise = 4 },
		look = { style = "cloth", color = hex("#2a2024"), trim = hex("#7a2430"), sheet = "CrimsonShirt", legs = "CrimsonLegs", asPainted = true },
	},
	MithralOutfit = {
		name = "Leafstitch", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 2.5,
		caption = "Underarmour · mithral, heavy",
		desc = "Sage linen under a shoulder of sewn leaves. It weighs about as much as a promise.",
		stats = { Armor = 4, Poise = 5 },
		look = { style = "cloth", color = hex("#a9b596"), trim = hex("#6e8060"), sheet = "MithralShirt", legs = "MithralLegs", asPainted = true },
	},
	AdamantineOutfit = {
		name = "Delver's Hide", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 2.5,
		caption = "Underarmour · adamantine, heavy",
		desc = "A few heavy panels of hide and stone toggles. Made to be leaned on by a mountain.",
		stats = { Armor = 4, Poise = 5 },
		look = { style = "leather", color = hex("#6a4c34"), trim = hex("#3e2c20"), sheet = "AdamantineShirt", legs = "AdamantineLegs", asPainted = true },
	},
	SilverOutfit = {
		name = "Night Watch", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 2.5,
		caption = "Underarmour · silver, heavy",
		desc = "Black velvet, with the moon counted down the front so the wearer never has to look up.",
		stats = { Armor = 2, Poise = 3 },
		look = { style = "cloth", color = hex("#1e1e2a"), trim = hex("#c9cdd6"), sheet = "SilverShirt", legs = "SilverLegs", asPainted = true },
	},
	GoldOutfit = {
		name = "Sun Vestment", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 2.5,
		caption = "Underarmour · gold, heavy",
		desc = "Fine pleats that open from a golden yoke. It is always a little warm.",
		stats = { Armor = 3, Poise = 4 },
		look = { style = "cloth", color = hex("#ede3c8"), trim = hex("#d0a040"), sheet = "GoldShirt", legs = "GoldLegs", asPainted = true },
	},
	PlatinumOutfit = {
		name = "Court Silk", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 2.5,
		caption = "Underarmour · platinum, heavy",
		desc = "Plum silk, padded in scales and crossed at the breast. Nobody at court calls it armour.",
		stats = { Armor = 4, Poise = 5 },
		look = { style = "cloth", color = hex("#5a3552"), trim = hex("#d8d4dc"), sheet = "PlatinumShirt", legs = "PlatinumLegs", asPainted = true },
	},
	HunterOutfit = {
		name = "Tracker's Wool", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · hunting",
		desc = "Moss-grey homespun, a fur collar, horn toggles. The woods stop noticing it after an hour.",
		stats = { Speed = 0.2, Health = 3 },
		look = { style = "cloth", color = hex("#6a705a"), trim = hex("#5a4230"), sheet = "HunterShirt", legs = "HunterLegs", asPainted = true },
	},
	SmockOutfit = {
		name = "Fieldhand's Smock", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · farm",
		desc = "Sun-bleached linen, patched at the knee. Somebody has walked a long way behind an ox in it.",
		stats = { Health = 3 },
		look = { style = "cloth", color = hex("#d9cca8"), trim = hex("#b79c6a"), sheet = "SmockShirt", legs = "SmockLegs", asPainted = true },
	},
	DungareesOutfit = {
		name = "Orchard Dungarees", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · farm",
		desc = "Deep pockets, strong braces. The left one always has an apple in it.",
		stats = { Health = 3 },
		look = { style = "cloth", color = hex("#d8cdb0"), trim = hex("#6e7e4a"), sheet = "DungareesShirt", legs = "DungareesLegs", asPainted = true },
	},
	FairOutfit = {
		name = "Harvest Fair Dress", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · farm",
		desc = "Worn once a year when the last cart is in, and talked about until the next.",
		stats = { Health = 3 },
		look = { style = "cloth", color = hex("#efe6d0"), trim = hex("#2e4a38"), sheet = "FairShirt", legs = "FairLegs", asPainted = true },
	},
	SundayOutfit = {
		name = "Sunday Waistcoat", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · town",
		desc = "Brushed, buttoned, and never worn on a day with work in it.",
		stats = { Resolve = 3 },
		look = { style = "cloth", color = hex("#e2dccb"), trim = hex("#6a3a3a"), sheet = "SundayShirt", legs = "SundayLegs", asPainted = true },
	},
	JumperOutfit = {
		name = "Netmender's Jumper", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · trade",
		desc = "Every family on the quay knits its own pattern, so the sea knows whom to bring home.",
		stats = { Poise = 2, Health = 1 },
		look = { style = "cloth", color = hex("#2f4a5e"), trim = hex("#24394a"), sheet = "JumperShirt", legs = "JumperLegs", asPainted = true },
	},
	MasqueOutfit = {
		name = "Vessina Masque Gown", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "In Vessina a bare shoulder is a greeting. The black diamonds are a warning, and nobody says of what.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#5a1a2c"), trim = hex("#17121a"), sheet = "MasqueShirt", legs = "MasqueLegs", asPainted = true },
	},
	TempleOutfit = {
		name = "Lumengard Day-robe", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "White for the morning, gold for the oath. The hem is let down each year you keep it.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#e9e2d0"), trim = hex("#c89a3c"), sheet = "TempleShirt", legs = "TempleLegs", asPainted = true },
	},
	DeephallOutfit = {
		name = "Astorre Deep-hall Tunic", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "Wool thick enough for the under-roads. The knot on the chest is a clan's whole address.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#8a4a2c"), trim = hex("#2e3a40"), sheet = "DeephallShirt", legs = "DeephallLegs", asPainted = true },
	},
	UnugOutfit = {
		name = "Fleece of the Unug", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "Combed wool in tiers, the way kings were carved before anyone wrote why.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#c8a678"), trim = hex("#24407a"), sheet = "UnugShirt", legs = "UnugLegs", asPainted = true },
	},
	LeafsongOutfit = {
		name = "Leaf-song Shift", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "One leaf sewn on for every verse still remembered. There is room left on purpose.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#3c4a36"), trim = hex("#7a8a4e"), sheet = "LeafsongShirt", legs = "LeafsongLegs", asPainted = true },
	},
	RuneweaveOutfit = {
		name = "Aesir Runeweave", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "Close-woven and wasteless. Where it was torn by a better fighter, the seam was filled with gold.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#59646c"), trim = hex("#2a3036"), sheet = "RuneweaveShirt", legs = "RuneweaveLegs", asPainted = true },
	},
	SteelMedOutfit = {
		name = "Squire's Half-quilt", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 2,
		caption = "Underarmour · steel, medium",
		desc = "Padding where the blows land, plain wool where they do not.",
		stats = { Poise = 3, Health = 4 },
		look = { style = "cloth", color = hex("#7e8fa6"), trim = hex("#26335a"), sheet = "SteelMedShirt", legs = "SteelMedLegs", asPainted = true },
	},
	SteelDexOutfit = {
		name = "Fencer's Shirt", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · steel, light",
		desc = "Full sleeves hide the wrist. The wrist is the whole secret.",
		stats = { Speed = 0.3, Poise = 2 },
		look = { style = "cloth", color = hex("#e4e0d4"), trim = hex("#26335a"), sheet = "SteelDexShirt", legs = "SteelDexLegs", asPainted = true },
	},
	SteelArcOutfit = {
		name = "Star-reader's Under-robe", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · steel, mystic",
		desc = "A knight's blue, cut long for someone who fights standing still.",
		stats = { Ward = 5, Resolve = 2 },
		look = { style = "cloth", color = hex("#2c3a66"), trim = hex("#c9cdd6"), sheet = "SteelArcShirt", legs = "SteelArcLegs", asPainted = true },
	},
	CopperMedOutfit = {
		name = "Pedlar's Half-jack", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 2,
		caption = "Underarmour · copper, medium",
		desc = "More pockets than padding. Every one of them has been picked at least once.",
		stats = { Poise = 2, Health = 2 },
		look = { style = "cloth", color = hex("#cfc4a8"), trim = hex("#8a5a30"), sheet = "CopperMedShirt", legs = "CopperMedLegs", asPainted = true },
	},
	CopperDexOutfit = {
		name = "Bell-founder's Shirt", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · copper, light",
		desc = "Ochre from the clay moulds. It never quite washes out, and nobody tries.",
		stats = { Speed = 0.2, Poise = 1 },
		look = { style = "cloth", color = hex("#b8863e"), trim = hex("#4e7a6a"), sheet = "CopperDexShirt", legs = "CopperDexLegs", asPainted = true },
	},
	CopperArcOutfit = {
		name = "Verdigris Wrap", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · copper, mystic",
		desc = "The green that copper earns by waiting. Tinkers call it patience.",
		stats = { Ward = 3, Resolve = 1 },
		look = { style = "cloth", color = hex("#5e8e80"), trim = hex("#c87848"), sheet = "CopperArcShirt", legs = "CopperArcLegs", asPainted = true },
	},
	IronMedOutfit = {
		name = "Ploughman's Quilting", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 2,
		caption = "Underarmour · iron, medium",
		desc = "Quilted by lamplight between harvests, for a war that kept not coming.",
		stats = { Poise = 2, Health = 2 },
		look = { style = "cloth", color = hex("#9a8468"), trim = hex("#5e3426"), sheet = "IronMedShirt", legs = "IronMedLegs", asPainted = true },
	},
	IronDexOutfit = {
		name = "Nailmaker's Vest", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · iron, light",
		desc = "A thousand nails a day, and the sleeves were always in the way.",
		stats = { Speed = 0.2, Poise = 1 },
		look = { style = "cloth", color = hex("#b4a488"), trim = hex("#7a3e26"), sheet = "IronDexShirt", legs = "IronDexLegs", asPainted = true },
	},
	IronArcOutfit = {
		name = "Rust-prayer Robe", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · iron, mystic",
		desc = "Rust climbs it from the hem, one prayer at a time.",
		stats = { Ward = 3, Resolve = 1 },
		look = { style = "cloth", color = hex("#6e6660"), trim = hex("#8a4426"), sheet = "IronArcShirt", legs = "IronArcLegs", asPainted = true },
	},
	ColdIronMedOutfit = {
		name = "Snow-watch Tunic", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 2,
		caption = "Underarmour · cold iron, medium",
		desc = "For the long hour before dawn when the snow stops and the listening starts.",
		stats = { Poise = 3, Health = 4 },
		look = { style = "cloth", color = hex("#7e94a2"), trim = hex("#e2e6e2"), sheet = "ColdIronMedShirt", legs = "ColdIronMedLegs", asPainted = true },
	},
	ColdIronDexOutfit = {
		name = "Ice-runner's Knit", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · cold iron, light",
		desc = "Tight at the wrist, tight at the neck. The river only forgives the quick.",
		stats = { Speed = 0.3, Poise = 2 },
		look = { style = "cloth", color = hex("#e0e4e4"), trim = hex("#3e5a74"), sheet = "ColdIronDexShirt", legs = "ColdIronDexLegs", asPainted = true },
	},
	ColdIronArcOutfit = {
		name = "Hoarfrost Shift", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · cold iron, mystic",
		desc = "Frost ferns, stitched by someone who sat very still at a very cold window.",
		stats = { Ward = 5, Resolve = 2 },
		look = { style = "cloth", color = hex("#b8ccd8"), trim = hex("#f0f4f4"), sheet = "ColdIronArcShirt", legs = "ColdIronArcLegs", asPainted = true },
	},
	CrimsonMedOutfit = {
		name = "Red Banner Jack", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 2,
		caption = "Underarmour · crimson, medium",
		desc = "Cut from the banner that came back when the company did not.",
		stats = { Poise = 4, Health = 6 },
		look = { style = "cloth", color = hex("#8e2a2a"), trim = hex("#2a2224"), sheet = "CrimsonMedShirt", legs = "CrimsonMedLegs", asPainted = true },
	},
	CrimsonDexOutfit = {
		name = "Quench-runner's Wrap", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1,
		caption = "Underarmour · crimson, light",
		desc = "The one who carries the bright bar to the water does not stop to button a shirt.",
		stats = { Speed = 0.4, Poise = 3 },
		look = { style = "cloth", color = hex("#b25444"), trim = hex("#3a2424"), sheet = "CrimsonDexShirt", legs = "CrimsonDexLegs", asPainted = true },
	},
	CrimsonArcOutfit = {
		name = "Vow-red Vestment", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1,
		caption = "Underarmour · crimson, mystic",
		desc = "Sworn in, once. It is the same red on both sides.",
		stats = { Ward = 7, Resolve = 3 },
		look = { style = "cloth", color = hex("#7a2028"), trim = hex("#e0c080"), sheet = "CrimsonArcShirt", legs = "CrimsonArcLegs", asPainted = true },
	},
	MithralMedOutfit = {
		name = "Glade-warden's Tunic", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 2,
		caption = "Underarmour · mithral, medium",
		desc = "The green of the third week of spring, exactly, because an elf was asked to match it.",
		stats = { Poise = 5, Health = 8 },
		look = { style = "cloth", color = hex("#6e8e5e"), trim = hex("#d8dcc8"), sheet = "MithralMedShirt", legs = "MithralMedLegs", asPainted = true },
	},
	MithralDexOutfit = {
		name = "Moth-silk Shirt", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · mithral, light",
		desc = "It weighs what a held breath weighs.",
		stats = { Speed = 0.5, Poise = 4 },
		look = { style = "cloth", color = hex("#dce2d4"), trim = hex("#8ea894"), sheet = "MithralDexShirt", legs = "MithralDexLegs", asPainted = true },
	},
	MithralArcOutfit = {
		name = "Silver-leaf Song-robe", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · mithral, mystic",
		desc = "The embroidery is a melody. Turn the hem and it changes key.",
		stats = { Ward = 9, Resolve = 4 },
		look = { style = "cloth", color = hex("#9cb8a8"), trim = hex("#f0f0e0"), sheet = "MithralArcShirt", legs = "MithralArcLegs", asPainted = true },
	},
	AdamantineMedOutfit = {
		name = "Lift-hand's Jerkin", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 2,
		caption = "Underarmour · adamantine, medium",
		desc = "The great lift is held by counterweights, rope, and people wearing this.",
		stats = { Poise = 5, Health = 8 },
		look = { style = "cloth", color = hex("#6a6258"), trim = hex("#3e5650"), sheet = "AdamantineMedShirt", legs = "AdamantineMedLegs", asPainted = true },
	},
	AdamantineDexOutfit = {
		name = "Rope-climber's Harness Shirt", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · adamantine, light",
		desc = "If the knot on the back is neat, somebody checked it. If it is not, climb with someone else.",
		stats = { Speed = 0.5, Poise = 4 },
		look = { style = "cloth", color = hex("#a8b0a8"), trim = hex("#2e3a38"), sheet = "AdamantineDexShirt", legs = "AdamantineDexLegs", asPainted = true },
	},
	AdamantineArcOutfit = {
		name = "Stone-listener's Mantle", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · adamantine, mystic",
		desc = "Put an ear to the wall. Stay an hour. It will not be the first thing it says.",
		stats = { Ward = 9, Resolve = 4 },
		look = { style = "cloth", color = hex("#4e5e5c"), trim = hex("#a8b8a8"), sheet = "AdamantineArcShirt", legs = "AdamantineArcLegs", asPainted = true },
	},
	SilverMedOutfit = {
		name = "Watchman's Half-coat", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 2,
		caption = "Underarmour · silver, medium",
		desc = "Two rows of buttons, polished so the dark can see you coming.",
		stats = { Poise = 3, Health = 4 },
		look = { style = "cloth", color = hex("#2a2e3a"), trim = hex("#a8b0bc"), sheet = "SilverMedShirt", legs = "SilverMedLegs", asPainted = true },
	},
	SilverDexOutfit = {
		name = "Quiet-foot's Blacks", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · silver, light",
		desc = "No buckle, no bell, no button. The pale thread is for the friend behind you.",
		stats = { Speed = 0.3, Poise = 2 },
		look = { style = "cloth", color = hex("#24262e"), trim = hex("#5a6070"), sheet = "SilverDexShirt", legs = "SilverDexLegs", asPainted = true },
	},
	SilverArcOutfit = {
		name = "Moon-tide Robe", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · silver, mystic",
		desc = "The hem keeps the moon's hours. On the dark night it is only grey.",
		stats = { Ward = 5, Resolve = 2 },
		look = { style = "cloth", color = hex("#8e98ac"), trim = hex("#e8ecf0"), sheet = "SilverArcShirt", legs = "SilverArcLegs", asPainted = true },
	},
	GoldMedOutfit = {
		name = "Herald's Tunic", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 2,
		caption = "Underarmour · gold, medium",
		desc = "Half the job is the voice. The other half is being seen from the back of the square.",
		stats = { Poise = 4, Health = 6 },
		look = { style = "cloth", color = hex("#d8a840"), trim = hex("#8a2e2a"), sheet = "GoldMedShirt", legs = "GoldMedLegs", asPainted = true },
	},
	GoldDexOutfit = {
		name = "Sun-dancer's Wrap", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1,
		caption = "Underarmour · gold, light",
		desc = "The coins are not for spending. They are for being heard.",
		stats = { Speed = 0.4, Poise = 3 },
		look = { style = "cloth", color = hex("#e8c878"), trim = hex("#a84a2a"), sheet = "GoldDexShirt", legs = "GoldDexLegs", asPainted = true },
	},
	GoldArcOutfit = {
		name = "Dawn Cope", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1,
		caption = "Underarmour · gold, mystic",
		desc = "Night at the hem, morning at the collar. It is put on in that order.",
		stats = { Ward = 7, Resolve = 3 },
		look = { style = "cloth", color = hex("#f0d490"), trim = hex("#fff4d8"), sheet = "GoldArcShirt", legs = "GoldArcLegs", asPainted = true },
	},
	PlatinumMedOutfit = {
		name = "Courtier's Doublet", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 2,
		caption = "Underarmour · platinum, medium",
		desc = "Slashed so the lining shows, because the lining cost more.",
		stats = { Poise = 5, Health = 8 },
		look = { style = "cloth", color = hex("#6a3a5e"), trim = hex("#d8d4dc"), sheet = "PlatinumMedShirt", legs = "PlatinumMedLegs", asPainted = true },
	},
	PlatinumDexOutfit = {
		name = "Duellist's Silks", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · platinum, light",
		desc = "Grey on the side you show. Plum on the side you mean.",
		stats = { Speed = 0.5, Poise = 4 },
		look = { style = "cloth", color = hex("#c4c0cc"), trim = hex("#6a3a5e"), sheet = "PlatinumDexShirt", legs = "PlatinumDexLegs", asPainted = true },
	},
	PlatinumArcOutfit = {
		name = "Star-court Gown", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · platinum, mystic",
		desc = "One star for every ruler who sat in judgement and was sorry later.",
		stats = { Ward = 9, Resolve = 4 },
		look = { style = "cloth", color = hex("#6e5884"), trim = hex("#e4e0ec"), sheet = "PlatinumArcShirt", legs = "PlatinumArcLegs", asPainted = true },
	},
	ObsidianMedOutfit = {
		name = "Glass-cutter's Jack", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 2,
		caption = "Underarmour · obsidian, medium",
		desc = "The scars are where the glass won. There are fewer on the newer panels.",
		stats = { Poise = 4, Health = 6 },
		look = { style = "leather", color = hex("#4a4446"), trim = hex("#8a7a74"), sheet = "ObsidianMedShirt", legs = "ObsidianMedLegs", asPainted = true },
	},
	ObsidianDexOutfit = {
		name = "Ember-walker's Strips", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1,
		caption = "Underarmour · obsidian, light",
		desc = "Wound on damp before the crossing. By the far side it is dry.",
		stats = { Speed = 0.4, Poise = 3 },
		look = { style = "cloth", color = hex("#8e8680"), trim = hex("#c86a34"), sheet = "ObsidianDexShirt", legs = "ObsidianDexLegs", asPainted = true },
	},
	ObsidianArcOutfit = {
		name = "Smoke-reader's Robe", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1,
		caption = "Underarmour · obsidian, mystic",
		desc = "Smoke is a slow handwriting. This is a page of it.",
		stats = { Ward = 7, Resolve = 3 },
		look = { style = "cloth", color = hex("#3a3638"), trim = hex("#a89c98"), sheet = "ObsidianArcShirt", legs = "ObsidianArcLegs", asPainted = true },
	},
	CoinroadOutfit = {
		name = "Coin-road Layers", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "Ochre from the dust of the Gilded Path. The sun on the chest is worn by those who mend it.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#c0924e"), trim = hex("#7a4a2a"), sheet = "CoinroadShirt", legs = "CoinroadLegs", asPainted = true },
	},
	WalkerOutfit = {
		name = "Walker's Layers", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · road",
		desc = "Take one off at noon, put it back at dusk, and sleep in all of them.",
		stats = { Speed = 0.2, Health = 1 },
		look = { style = "cloth", color = hex("#8a9270"), trim = hex("#c8b48a"), sheet = "WalkerShirt", legs = "WalkerLegs", asPainted = true },
	},
	MuleteerOutfit = {
		name = "Muleteer's Poncho", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · road",
		desc = "Blanket at night, coat by day. The mule has slept under it more often than the owner.",
		stats = { Speed = 0.2, Health = 1 },
		look = { style = "cloth", color = hex("#d0c0a0"), trim = hex("#9a4a34"), sheet = "MuleteerShirt", legs = "MuleteerLegs", asPainted = true },
	},
	MasonOutfit = {
		name = "Mason's Dust-shirt", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · trade",
		desc = "Mortar on the cuffs, a coin in the apron. The coin is for the road, not for the mason.",
		stats = { Poise = 2, Health = 1 },
		look = { style = "cloth", color = hex("#c8c0ae"), trim = hex("#8a8272"), sheet = "MasonShirt", legs = "MasonLegs", asPainted = true },
	},
	CaravanOutfit = {
		name = "Caravan Guard's Jack", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · road",
		desc = "Paid by the mile, padded by the pound.",
		stats = { Speed = 0.2, Health = 1 },
		look = { style = "cloth", color = hex("#5e6e62"), trim = hex("#3a2e28"), sheet = "CaravanShirt", legs = "CaravanLegs", asPainted = true },
	},
	HareUnderOutfit = {
		name = "Burrow Linen", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · hunting",
		desc = "Small prints run up the side seam. They always run away from the wearer.",
		stats = { Speed = 0.2, Health = 3 },
		look = { style = "cloth", color = hex("#cdb48a"), trim = hex("#7a5a38"), sheet = "HareUnderShirt", legs = "HareUnderLegs", asPainted = true },
	},
	DeerUnderOutfit = {
		name = "Stalker's Moss Shirt", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · hunting",
		desc = "Green on the outside, patient on the inside.",
		stats = { Speed = 0.2, Health = 3 },
		look = { style = "cloth", color = hex("#66734a"), trim = hex("#a8845a"), sheet = "DeerUnderShirt", legs = "DeerUnderLegs", asPainted = true },
	},
	BoarUnderOutfit = {
		name = "Bristle Jerkin", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · hunting",
		desc = "Thick at the front, because a boar only ever comes from the front.",
		stats = { Speed = 0.2, Health = 3 },
		look = { style = "cloth", color = hex("#dccfb2"), trim = hex("#6e2e2a"), sheet = "BoarUnderShirt", legs = "BoarUnderLegs", asPainted = true },
	},
	WolfUnderOutfit = {
		name = "Pack-runner's Greys", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · hunting",
		desc = "Pale at the throat, like the ones it was cut to follow.",
		stats = { Speed = 0.2, Health = 3 },
		look = { style = "cloth", color = hex("#6a7078"), trim = hex("#2e3238"), sheet = "WolfUnderShirt", legs = "WolfUnderLegs", asPainted = true },
	},
	BearUnderOutfit = {
		name = "Den Woollens", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · hunting",
		desc = "Knitted for sleeping through a winter. Good for most other things too.",
		stats = { Speed = 0.2, Health = 3 },
		look = { style = "cloth", color = hex("#8e6236"), trim = hex("#d8b878"), sheet = "BearUnderShirt", legs = "BearUnderLegs", asPainted = true },
	},
	AlphaUnderOutfit = {
		name = "Winter-kill Wraps", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · hunting",
		desc = "Wine for the winner, black for the winter, bone for whoever argued.",
		stats = { Speed = 0.2, Health = 3 },
		look = { style = "cloth", color = hex("#5a1e2a"), trim = hex("#1a171a"), sheet = "AlphaUnderShirt", legs = "AlphaUnderLegs", asPainted = true },
	},
	MoonUnderOutfit = {
		name = "Phase-stitched Shirt", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · hunting",
		desc = "Turn round slowly and a month goes by.",
		stats = { Speed = 0.2, Health = 3 },
		look = { style = "cloth", color = hex("#7a8ca2"), trim = hex("#dce2e8"), sheet = "MoonUnderShirt", legs = "MoonUnderLegs", asPainted = true },
	},
	GrudgeOutfit = {
		name = "Borrowed-book Shirt", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "Mended by eleven different hands. The pocket is exactly the size of one overdue book.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#8a5236"), trim = hex("#5a3626"), sheet = "GrudgeShirt", legs = "GrudgeLegs", asPainted = true },
	},
	AppointedOutfit = {
		name = "Closed-line Shirt", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "Every line is ruled off but one. Do not ask whose.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#1e1e24"), trim = hex("#8e9098"), sheet = "AppointedShirt", legs = "AppointedLegs", asPainted = true },
	},
	DrowningOutfit = {
		name = "Pearl-diver's Skin", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "It closes over like water. Nobody has found the seam.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "mail", color = hex("#4e9a94"), trim = hex("#e8d8c0"), sheet = "DrowningShirt", legs = "DrowningLegs", asPainted = true },
	},
	WarmhemOutfit = {
		name = "Warm-hem Shift", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "The hem is always warm. The one who sews it has never said how.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#f0e8d8"), trim = hex("#c8582e"), sheet = "WarmhemShirt", legs = "WarmhemLegs", asPainted = true },
	},
	BetweenOutfit = {
		name = "Two-shored Tunic", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "The lacing holds, for now. Both sides pull.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#3e6e88"), trim = hex("#d8d0b4"), sheet = "BetweenShirt", legs = "BetweenLegs", asPainted = true },
	},
	CathedralOutfit = {
		name = "Cathedral Doublet", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "Ribbed like a vault. Speak in it and the room listens.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#1e1c20"), trim = hex("#7a1e24"), sheet = "CathedralShirt", legs = "CathedralLegs", asPainted = true },
	},
	GiantsthreadOutfit = {
		name = "Giant's Thread", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "Darned with a giant's idea of a small needle.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#8a8880"), trim = hex("#4a4a48"), sheet = "GiantsthreadShirt", legs = "GiantsthreadLegs", asPainted = true },
	},
	LastcoinOutfit = {
		name = "Last-coin Lining", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "The inside of a coachman's coat. It rings a little when the road is bad.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#232a44"), trim = hex("#8e7a4a"), sheet = "LastcoinShirt", legs = "LastcoinLegs", asPainted = true },
	},
	UnpickedOutfit = {
		name = "Unpicked Regalia", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "The crest was taken out stitch by stitch. The cloth remembers the shape.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#c8ccd4"), trim = hex("#e8ecf0"), sheet = "UnpickedShirt", legs = "UnpickedLegs", asPainted = true },
	},
	SleeperOutfit = {
		name = "Sleeper's Warmth", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "A dragon's idea of a blanket, cut down to fit someone smaller and braver.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#b8602e"), trim = hex("#e8b060"), sheet = "SleeperShirt", legs = "SleeperLegs", asPainted = true },
	},
	WhalerOutfit = {
		name = "Whaler's Oilcloth", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "Tar, salt and old smoke. The sea does not want it back.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "leather", color = hex("#4a4a40"), trim = hex("#8a7e5e"), sheet = "WhalerShirt", legs = "WhalerLegs", asPainted = true },
	},
	UnderroofOutfit = {
		name = "Under-roof Quilting", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "Braided at every seam. Three clans argue over who first did it.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#3e5058"), trim = hex("#c8803e"), sheet = "UnderroofShirt", legs = "UnderroofLegs", asPainted = true },
	},
	FogboundOutfit = {
		name = "Fogbound Drab", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "The thread is dyed with something from the ferry docks. It looks green in any light.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#3e403e"), trim = hex("#1e2020"), sheet = "FogboundShirt", legs = "FogboundLegs", asPainted = true },
	},
	BarkclothOutfit = {
		name = "Bark-cloth Shift", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "Beaten thin on a flat stone, dyed in moss, laced with something still growing.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "leather", color = hex("#9a7a52"), trim = hex("#6e8a48"), sheet = "BarkclothShirt", legs = "BarkclothLegs", asPainted = true },
	},
	ArenafloorOutfit = {
		name = "Sand-floor Wraps", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · lore",
		desc = "One arm padded, one arm bare. The crowd decides which is braver.",
		stats = { Ward = 4, Resolve = 4, Health = 4 },
		look = { style = "cloth", color = hex("#c8a878"), trim = hex("#8a3a2a"), sheet = "ArenafloorShirt", legs = "ArenafloorLegs", asPainted = true },
	},
	KeephillOutfit = {
		name = "Keep-hill Tunic", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "Hearthholm red. Dyed in one vat, for one village, by one very stubborn family.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#9a3e30"), trim = hex("#e0c890"), sheet = "KeephillShirt", legs = "KeephillLegs", asPainted = true },
	},
	RiverbankOutfit = {
		name = "Hop-yard Checks", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "In Brewham a clean cuff means a slow day.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#c89a54"), trim = hex("#5a3a24"), sheet = "RiverbankShirt", legs = "RiverbankLegs", asPainted = true },
	},
	GoldenwardOutfit = {
		name = "Golden-ward Finery", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "To live over the golden road is a blessing. To dress for it is a second rent.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#f0e6d0"), trim = hex("#d8a840"), sheet = "GoldenwardShirt", legs = "GoldenwardLegs", asPainted = true },
	},
	LowwardOutfit = {
		name = "Low-ward Patches", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "The same cut they wear over the golden road, four owners later.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#c0b498"), trim = hex("#8e7a4a"), sheet = "LowwardShirt", legs = "LowwardLegs", asPainted = true },
	},
	BoatmanOutfit = {
		name = "Boatman's Veil-shirt", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "Red glass keeps the sun off the passengers. The boatman gets sleeves.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#1e1a20"), trim = hex("#8e1e2e"), sheet = "BoatmanShirt", legs = "BoatmanLegs", asPainted = true },
	},
	SupplyOutfit = {
		name = "Supply-line Coat", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "Counted out in the camps behind the Wall, one to a person, no matter whose person.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#8a8468"), trim = hex("#5a5440"), sheet = "SupplyShirt", legs = "SupplyLegs", asPainted = true },
	},
	CopperroofOutfit = {
		name = "Copper-roof Jacket", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "The human terraces of Astorre, slate and copper, buttoned to the chin.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#5e6c78"), trim = hex("#6ea08c"), sheet = "CopperroofShirt", legs = "CopperroofLegs", asPainted = true },
	},
	OilskinsOutfit = {
		name = "Keel-street Oilskins", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "In Siren's End the rain comes from three directions and the ash from the fourth.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "leather", color = hex("#c8983a"), trim = hex("#4a4438"), sheet = "OilskinsShirt", legs = "OilskinsLegs", asPainted = true },
	},
	RodclimberOutfit = {
		name = "Rod-climber's Coat", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "Climb after the thunder, never before. The copper on the sleeve is a reminder, not a charm.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#6a6e74"), trim = hex("#5e8a7c"), sheet = "RodclimberShirt", legs = "RodclimberLegs", asPainted = true },
	},
	StiltOutfit = {
		name = "Stilt-walker's Shift", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "Rolled high, tied higher. The water comes up when it likes.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#7e8e5a"), trim = hex("#c8b078"), sheet = "StiltShirt", legs = "StiltLegs", asPainted = true },
	},
	GreenguildOutfit = {
		name = "Green Guild Coat", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "The guild decides who may prune a house in Arrendell. The coat decides who is in the guild.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#3e6a4a"), trim = hex("#c8a85a"), sheet = "GreenguildShirt", legs = "GreenguildLegs", asPainted = true },
	},
	HighseerOutfit = {
		name = "High Seer's Robe", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "Pale as the inside of bark. Nobody in Arrendell touches the sleeve without being asked.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#e0dcc4"), trim = hex("#5e7e4e"), sheet = "HighseerShirt", legs = "HighseerLegs", asPainted = true },
	},
	FogbankOutfit = {
		name = "Fogbank Coat", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "Kairos issues one to everybody. Pressed, mended, and free, like the medicine.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#7e8488"), trim = hex("#3e7a5a"), sheet = "FogbankShirt", legs = "FogbankLegs", asPainted = true },
	},
	TabletOutfit = {
		name = "Tablet-hall Wrap", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "In Babili the border of your wrap is also your receipt.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#c87e52"), trim = hex("#2e4e8a"), sheet = "TabletShirt", legs = "TabletLegs", asPainted = true },
	},
	HedgelaneOutfit = {
		name = "Hedge-lane Jumper", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · city",
		desc = "Sedgecombe wool. Every sheep it came from had a name and an opinion.",
		stats = { Resolve = 3, Ward = 2 },
		look = { style = "cloth", color = hex("#5e8258"), trim = hex("#f0e6cc"), sheet = "HedgelaneShirt", legs = "HedgelaneLegs", asPainted = true },
	},
	ShepherdOutfit = {
		name = "Shepherd's Fleece", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · farm",
		desc = "Warm, waterproof, and it smells of exactly what it is.",
		stats = { Health = 3 },
		look = { style = "cloth", color = hex("#b8a078"), trim = hex("#5e4630"), sheet = "ShepherdShirt", legs = "ShepherdLegs", asPainted = true },
	},
	VinepickerOutfit = {
		name = "Vine-picker's Skirts", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · farm",
		desc = "Dyed purple on purpose, because it was going to happen anyway.",
		stats = { Health = 3 },
		look = { style = "cloth", color = hex("#e8dcc4"), trim = hex("#7a4a72"), sheet = "VinepickerShirt", legs = "VinepickerLegs", asPainted = true },
	},
	BeekeeperOutfit = {
		name = "Beekeeper's Whites", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · farm",
		desc = "Tied at the wrist, tied at the ankle, tied again to be sure.",
		stats = { Health = 3 },
		look = { style = "cloth", color = hex("#f0e8d4"), trim = hex("#d8a83e"), sheet = "BeekeeperShirt", legs = "BeekeeperLegs", asPainted = true },
	},
	DairyOutfit = {
		name = "Dairy Apron", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · farm",
		desc = "Blue for the morning milking. Everything looks clean next to it, except you.",
		stats = { Health = 3 },
		look = { style = "cloth", color = hex("#a8bccc"), trim = hex("#f4f0e4"), sheet = "DairyShirt", legs = "DairyLegs", asPainted = true },
	},
	RaincapeOutfit = {
		name = "Rain Cape and Clogs", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · farm",
		desc = "Waxed twice a year. The clogs float, which has mattered.",
		stats = { Health = 3 },
		look = { style = "cloth", color = hex("#8e8468"), trim = hex("#4e5a48"), sheet = "RaincapeShirt", legs = "RaincapeLegs", asPainted = true },
	},
	BakerOutfit = {
		name = "Baker's Whites", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · trade",
		desc = "Up before the birds, asleep before the news.",
		stats = { Poise = 2, Health = 1 },
		look = { style = "cloth", color = hex("#d9cbae"), trim = hex("#c89a5a"), sheet = "BakerShirt", legs = "BakerLegs", asPainted = true },
	},
	SmithbibOutfit = {
		name = "Smith's Leather Bib", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · trade",
		desc = "Burned in the same three places as every other one. That is where the sparks go.",
		stats = { Poise = 2, Health = 1 },
		look = { style = "cloth", color = hex("#4e4a48"), trim = hex("#6e3e26"), sheet = "SmithbibShirt", legs = "SmithbibLegs", asPainted = true },
	},
	TannerOutfit = {
		name = "Tanner's Hide", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · trade",
		desc = "You will hear about this one before you see it, and smell it before that.",
		stats = { Poise = 2, Health = 1 },
		look = { style = "leather", color = hex("#b07a46"), trim = hex("#4a2e1e"), sheet = "TannerShirt", legs = "TannerLegs", asPainted = true },
	},
	ScribeOutfit = {
		name = "Scribe's Sleeves", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · trade",
		desc = "The dark cuffs are false. Take them off and the shirt is still clean, which is the only lie a scribe is allowed.",
		stats = { Poise = 2, Health = 1 },
		look = { style = "cloth", color = hex("#e4dcc8"), trim = hex("#3a3444"), sheet = "ScribeShirt", legs = "ScribeLegs", asPainted = true },
	},
	ApothecaryOutfit = {
		name = "Apothecary's Coat", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · trade",
		desc = "Eleven pockets, nine labels. Do not reach into the other two.",
		stats = { Poise = 2, Health = 1 },
		look = { style = "cloth", color = hex("#5e7a6a"), trim = hex("#d8cca0"), sheet = "ApothecaryShirt", legs = "ApothecaryLegs", asPainted = true },
	},
	TailorOutfit = {
		name = "Tailor's Waistcoat", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · trade",
		desc = "Pins in the lapel, chalk on the thumb, and an opinion about your shoulders.",
		stats = { Poise = 2, Health = 1 },
		look = { style = "cloth", color = hex("#d8d0c4"), trim = hex("#8e4a5e"), sheet = "TailorShirt", legs = "TailorLegs", asPainted = true },
	},
	FerrymanOutfit = {
		name = "Ferryman's Shirt", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · trade",
		desc = "Two coins across. He has never once said what the second is for.",
		stats = { Poise = 2, Health = 1 },
		look = { style = "cloth", color = hex("#e0dccc"), trim = hex("#3e5a72"), sheet = "FerrymanShirt", legs = "FerrymanLegs", asPainted = true },
	},
	OstlerOutfit = {
		name = "Ostler's Jacket", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · trade",
		desc = "Hay in one pocket, sugar in the other. Horses know which.",
		stats = { Poise = 2, Health = 1 },
		look = { style = "cloth", color = hex("#7a5a38"), trim = hex("#4e3622"), sheet = "OstlerShirt", legs = "OstlerLegs", asPainted = true },
	},
	TavernOutfit = {
		name = "Tavern-keeper's Rolled Shirt", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · trade",
		desc = "The towel is the uniform. The rest is just manners.",
		stats = { Poise = 2, Health = 1 },
		look = { style = "cloth", color = hex("#d8c8a4"), trim = hex("#7a3a2e"), sheet = "TavernShirt", legs = "TavernLegs", asPainted = true },
	},
	MinerOutfit = {
		name = "Miner's Flannel", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · trade",
		desc = "Grey when it was new, or so the others say. The dust has had the last word since.",
		stats = { Poise = 2, Health = 1 },
		look = { style = "cloth", color = hex("#9a9080"), trim = hex("#2e2a28"), sheet = "MinerShirt", legs = "MinerLegs", asPainted = true },
	},
	BlouseOutfit = {
		name = "Market Blouse and Skirt", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · town",
		desc = "Pockets deep enough for a loaf, a purse and somebody else's gossip.",
		stats = { Resolve = 3 },
		look = { style = "cloth", color = hex("#f0e4cc"), trim = hex("#c86a4a"), sheet = "BlouseShirt", legs = "BlouseLegs", asPainted = true },
	},
	ShawlOutfit = {
		name = "Winter Shawl", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · town",
		desc = "Given at a wedding, worn at a funeral, borrowed for everything between.",
		stats = { Resolve = 3 },
		look = { style = "cloth", color = hex("#6e5a66"), trim = hex("#b88a98"), sheet = "ShawlShirt", legs = "ShawlLegs", asPainted = true },
	},
	NightshirtOutfit = {
		name = "Nightshirt", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · town",
		desc = "For when the alarm goes and there is no time to be anyone in particular.",
		stats = { Resolve = 3 },
		look = { style = "cloth", color = hex("#e4e4dc"), trim = hex("#b8c4d0"), sheet = "NightshirtShirt", legs = "NightshirtLegs", asPainted = true },
	},
	HandmeOutfit = {
		name = "Hand-me-downs", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · town",
		desc = "One brother's shirt, another's trousers, a neighbour's knees.",
		stats = { Resolve = 3 },
		look = { style = "cloth", color = hex("#a8926e"), trim = hex("#8a5a42"), sheet = "HandmeShirt", legs = "HandmeLegs", asPainted = true },
	},
	StudentOutfit = {
		name = "Student's Half-cape", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · town",
		desc = "Ink on one hem, wine on the other. The degree takes seven years.",
		stats = { Resolve = 3 },
		look = { style = "cloth", color = hex("#d8d4c8"), trim = hex("#2e3a52"), sheet = "StudentShirt", legs = "StudentLegs", asPainted = true },
	},
	PlaindayOutfit = {
		name = "Plain Day Tunic", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · town",
		desc = "It has never been noticed, which is most of what a tunic can hope for.",
		stats = { Resolve = 3 },
		look = { style = "cloth", color = hex("#7e8a8e"), trim = hex("#4e5a60"), sheet = "PlaindayShirt", legs = "PlaindayLegs", asPainted = true },
	},
	SummerOutfit = {
		name = "Summer Linen Dress", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · town",
		desc = "Cut for the two warm weeks. Worn for six, out of principle.",
		stats = { Resolve = 3 },
		look = { style = "cloth", color = hex("#f0dc9a"), trim = hex("#f8f4e4"), sheet = "SummerShirt", legs = "SummerLegs", asPainted = true },
	},
	RiderOutfit = {
		name = "Rider's Split Skirt", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · road",
		desc = "Looks like a skirt standing, sits like trousers riding. Both sides of the argument are pleased.",
		stats = { Speed = 0.2, Health = 1 },
		look = { style = "cloth", color = hex("#e0d0b0"), trim = hex("#4a2e22"), sheet = "RiderShirt", legs = "RiderLegs", asPainted = true },
	},
	GlasswrapOutfit = {
		name = "Glass-desert Wrap", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · road",
		desc = "Pale outside for the sun, dark inside for the glare that comes back up.",
		stats = { Speed = 0.2, Health = 1 },
		look = { style = "cloth", color = hex("#e8dcc0"), trim = hex("#3e6e78"), sheet = "GlasswrapShirt", legs = "GlasswrapLegs", asPainted = true },
	},
	WeddingOutfit = {
		name = "Wedding Whites", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · occasion",
		desc = "Everyone who loves you sewed one flower. A few of them can sew.",
		stats = { Resolve = 6 },
		look = { style = "cloth", color = hex("#f8f2e8"), trim = hex("#e0c080"), sheet = "WeddingShirt", legs = "WeddingLegs", asPainted = true },
	},
	MotleyOutfit = {
		name = "Masquerader's Motley", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · occasion",
		desc = "Four colours, two faces, no name until the bells stop.",
		stats = { Resolve = 6 },
		look = { style = "cloth", color = hex("#d8a030"), trim = hex("#8e2e3e"), sheet = "MotleyShirt", legs = "MotleyLegs", asPainted = true },
	},
	MourningOutfit = {
		name = "Mourning Black", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · occasion",
		desc = "Black for a year, then grey, then a grey thread nobody else notices.",
		stats = { Resolve = 6 },
		look = { style = "cloth", color = hex("#232126"), trim = hex("#5e5a64"), sheet = "MourningShirt", legs = "MourningLegs", asPainted = true },
	},
]==]
	if not m then
		note("EquipmentData: NOT FOUND")
	else
		local from = string.find(m.Source, "\t-- [Outfits]", 1, true)
		local to = string.find(m.Source, "\t-- Belts", from or 1, true)
		local nextBlock = string.find(m.Source, "\t-- [ArmourSets]", (from or 0) + 1, true)
		if nextBlock and to and nextBlock < to then to = nextBlock end
		if to then
			m.Source = string.sub(m.Source, 1, (from or to) - 1) .. block .. string.sub(m.Source, to)
			note("EquipmentData: Drawn outfits " .. (if from then "replaced" else "added"))
		else
			note("EquipmentData: NOT APPLIED (no Belts anchor)")
		end
	end
end

do
	local m = find("BodyCloth")
	if m then m.Source = [==[--!strict
-- BodyCloth: draws underarmour and cloth trousers straight onto a character's body (classic Shirt / Pants), no extra parts.
-- Dependencies: EquipmentData (slot ids, item looks), OutfitSheets (uploaded sheets of the drawn outfits; optional). Called by ArmorVisuals.apply on the server and on preview clones.
-- Public API: BodyCloth.sheetFor(slotType, def) -> string?, BodyCloth.apply(char, equipment) -> { [slotType]: true }

local EQ = require(script.Parent:WaitForChild("EquipmentData")) :: any

local BodyCloth = {}

-- legs: an outfit brings its own legs (a Pants sheet); asPainted: its sheets carry their own colours, look.color is only the item picture's
type Look = { style: string?, color: Color3?, quilted: boolean?, sheet: string?, coat: boolean?, legs: string?, asPainted: boolean?, set: string? }
type ItemDef = { look: Look? }
type Layer = { class: string, name: string, property: string }

BodyCloth.CFG = {
	-- Uploaded sheets (roblox/assets/cloth, painted by roblox/textures/tools/paint_body_cloth.py). 0 = not uploaded:
	-- that slot is then left to ArmorVisuals, which draws it the old way.
	Sheets = {
		LinenShirt = 120070650768059,
		QuiltedShirt = 76297872841755,
		ClothTrousers = 79425951416390,
		WoolTunic = 71999911220377,
		PilgrimWrap = 87189545269811,
		LeatherJack = 135668855440913,
		MailShirt = 83739511056531,
		ArmingDoublet = 139328130367002,
		Wardweave = 124505435977652,
		FighterWraps = 125611641555083,
		DeckhandStripes = 85426094669978,
		Brocade = 111244622054811,
		Shroud = 81924777537524,
		ScaleVest = 101825580280552,
		FurTunic = 91457509782814,
		MailHauberk = 76446208832057,
		Brigandine = 124735415983601,
		PlateHarness = 102044458029181,
		LamellarCorselet = 82032209319934,
		SplintedGambeson = 105038446286938,
		PaddedHose = 130925401105202,
		LeatherBreeches = 92624652523289,
		SplintedLeggings = 91191834598288,
		MailChausses = 91852752982412,
		PlatedLegs = 98097167225885,
		ViaticCoat = 91664465467017,
		InquisitorCassock = 105761257857296,
		VigilShirt = 79753117366938,
		ShudderingCoat = 121681069198261,
		WailRags = 113569042375903,
		SangiovessaDoublet = 98305939707716,
		SyrahvorraJack = 124887240572776,
		BelethHides = 122975423199220,
		AesirWeave = 87870857449047,
		GuildLivery = 108458899636617,
		GreenGuildSmock = 117021909369824,
		SwampbornWrap = 109495490533020,
		ShipwrightRig = 121962746352245,
		StormwallOilskin = 108722150483988,
		AshMournerShift = 84783045466934,
		ShamanBindings = 137153762260966,
		RebelCoat = 116652257050562,
		ValleyVestment = 90878067621030,
		Tidecloth = 128378719987662,
		Emberwrap = 110921586792191,
		AglioneroDoublet = 121999322611316,
		BarolerisCoat = 105647959985753,
		AmarantisRobe = 79343230259792,
		BrunelciaVest = 92415221461213,
		MontefalcorTunic = 138381745633621,
		NebbiarnoHabit = 71366420092327,
		MalbecariSilks = 91034388656025,
		TempranissioCoat = 88890444801635,
		LevitharCoat = 82376343513120,
		NoNameWaistcoat = 108886400743598,
		CaptainsCoat = 101254041361838,
		NaturalistCoat = 134948153893695,
		ViaticBreeches = 110064727999992,
		InquisitorHose = 119731217204125,
		VessinaHose = 95177739296954,
		BelethLegwraps = 131204089086229,
		DeckSlops = 104850990217763,
		AshLegBindings = 73957014851526,
		AesirGreaveweave = 120460467950594,
		SwampbornLegwraps = 102702274891212,
	} :: { [string]: number },
	-- Which slot is drawn through which clothing instance.
	Layers = {
		Underarmor = { class = "Shirt", name = "ElysiumShirt", property = "ShirtTemplate" },
		Pants = { class = "Pants", name = "ElysiumPants", property = "PantsTemplate" },
	} :: { [string]: Layer },
	-- Slot and look.style to a sheet. A look may name its own with look.sheet. Styles not listed stay sculpted.
	ByStyle = {
		Underarmor = { cloth = "LinenShirt" },
		Pants = { cloth = "ClothTrousers", leather = "LeatherBreeches", mail = "MailChausses", plate = "PaddedHose" },
	} :: { [string]: { [string]: string } },
	-- Slot and look.style whose sculpted pieces are still strapped on over the drawn layer (shin plates over hose).
	-- An item that names its own sheet with look.sheet is drawn only.
	Overlay = {
		Pants = { mail = true, plate = true },
	} :: { [string]: { [string]: boolean } },
	Quilted = { Underarmor = "QuiltedShirt" } :: { [string]: string },
	CoatSlot = "Chest", -- a chestpiece with look.coat and look.sheet is drawn on the body,
	CoatLayer = "Underarmor", -- through the shirt layer, over whatever underarmour is worn
	-- Worn when a drawn slot is empty, so no body is bare under strapped-on armour (owner's rule: underarmour is always the base).
	Base = {
		Underarmor = { sheet = "LinenShirt", color = Color3.fromRGB(196, 184, 160) },
		Pants = { sheet = "ClothTrousers", color = Color3.fromRGB(92, 80, 66) },
	} :: { [string]: { sheet: string, color: Color3 } },
	NoTint = Color3.new(1, 1, 1),
	AssetPrefix = "rbxassetid://",
}
local CFG = BodyCloth.CFG

-- The drawn outfits' sheet ids are written by the upload step into their own module, so this file never changes for them.
local outfitModule = script.Parent:FindFirstChild("OutfitSheets")
if outfitModule and outfitModule:IsA("ModuleScript") then
	for name, id in pairs(require(outfitModule) :: any) do CFG.Sheets[name] = id end
end

local function uploaded(sheet: string?): boolean
	return sheet ~= nil and (CFG.Sheets[sheet] or 0) ~= 0
end

-- The sheet an item is drawn with, or nil when it is not drawn clothing (or its sheet is not uploaded yet).
function BodyCloth.sheetFor(slotType: string, def: ItemDef?): string?
	local look = def and def.look
	if not (look and CFG.Layers[slotType]) then return nil end
	local styles = CFG.ByStyle[slotType]
	local sheet = look.sheet or (look.quilted and CFG.Quilted[slotType]) or (styles and look.style and styles[look.style])
	return if uploaded(sheet) then sheet else nil
end

-- An outfit's legs show wherever no other cloth trousers are worn: on their own, and under legwear that is strapped on
-- (a sculpted set, mail or plate), so armour always lies over one whole outfit (owner's rule: underarmour is the base plate).
local function outfitLegs(equipment: any, pants: ItemDef?): string?
	local under = EQ.itemAt(equipment, "Underarmor") :: ItemDef?
	local legs = under and under.look and under.look.legs
	if not uploaded(legs) then return nil end
	local look = pants and pants.look
	if not look then return legs end
	local overlay = CFG.Overlay.Pants
	local strapped = not look.sheet and (look.set ~= nil or (look.style ~= nil and overlay[look.style] == true))
	return if strapped then legs else nil
end

local function setLayer(char: Model, layer: Layer, sheet: string?, tint: Color3?)
	local existing = char:FindFirstChild(layer.name)
	if not sheet then
		if existing then existing:Destroy() end
		return
	end
	local clothing = existing or Instance.new(layer.class)
	clothing.Name = layer.name;
	(clothing :: any)[layer.property] = CFG.AssetPrefix .. CFG.Sheets[sheet];
	(clothing :: any).Color3 = tint or CFG.NoTint
	clothing.Parent = char
end

-- Draws the worn underarmour and legwear on the body and returns the slot types it covered completely,
-- so the caller skips building parts or meshes for them (overlay styles keep their sculpted pieces). Removes a layer whose slot is empty.
function BodyCloth.apply(char: Model, equipment: any): { [string]: boolean }
	local drawn: { [string]: boolean } = {}
	for slotType, layer in pairs(CFG.Layers) do
		local def = EQ.itemAt(equipment, slotType) :: ItemDef?
		local sheet = BodyCloth.sheetFor(slotType, def)
		local tint: Color3? = def and def.look and not def.look.asPainted and def.look.color or nil
		local base = CFG.Base[slotType]
		if not def and base and (CFG.Sheets[base.sheet] or 0) ~= 0 then
			sheet, tint = base.sheet, base.color
		end
		local legs = if slotType == "Pants" then outfitLegs(equipment, def) else nil
		local look = def and def.look
		local overlay = look and not look.sheet and look.style and CFG.Overlay[slotType] and CFG.Overlay[slotType][look.style]
		if look and base and slotType == "Pants" and look.set and not look.sheet and not overlay then
			-- every set has its own sculpted legs, leather and cloth ones too: they go on over plain hose (a set's colour is its glow, not a dye)
			overlay, sheet, tint = true, if uploaded(base.sheet) then base.sheet else sheet, base.color
		end
		setLayer(char, layer, legs or sheet, if legs then nil else tint)
		if def and sheet and not overlay then drawn[slotType] = true end
	end
	-- A coat is a chestpiece drawn in place of the underarmour it covers; its skirt is ClothWear's.
	local coat = EQ.itemAt(equipment, CFG.CoatSlot) :: ItemDef?
	local coatLook = coat and coat.look
	if coatLook and coatLook.coat and coatLook.sheet and (CFG.Sheets[coatLook.sheet] or 0) ~= 0 then
		setLayer(char, CFG.Layers[CFG.CoatLayer], coatLook.sheet, coatLook.color)
		drawn[CFG.CoatSlot] = true
	end
	return drawn
end

return BodyCloth
]==] note("BodyCloth: written") else note("BodyCloth: NOT FOUND") end
end

do
	local m = find("WardrobeConfig")
	if m then m.Source = [==[--!strict
-- Purpose: every number for underarmour as a permanent, wearing, repairable part of the character (the wardrobe).
-- Dependencies: none. Read by Wardrobe (server), EquipmentService, EquipmentData and WardrobeClient.
-- Public API: the returned table (read only).

-- Owner's rules (Dec 17): underarmour is crafted from recipes, never dropped or lost,
-- stays on the character, wears out and must be repaired. Owned pieces wait in the
-- character's wardrobe, outside the pack, and are changed only at a station.
return {
	Slot = "Underarmor", -- the EquipmentData slot this governs
	MaxDurability = 100,
	WearPerDamage = 0.25, -- durability lost per point of health lost (a full piece lasts about 400 damage taken)
	WarnAt = 20, -- durability at which the wearer is told it is wearing thin
	WardrobeSize = 200, -- pieces kept besides the one worn; a craft beyond this goes to the station's collection box
	-- Where the wardrobe opens: a station prompt's Station attribute, or a teacher prompt's Teacher attribute.
	Stations = { Workbench = true },
	Teachers = { HearthholmTailor = true },
	Reach = 12, -- studs from the station part (as SmithingService.atStation)
	-- Repairing costs this share of the piece's recipe, times how worn it is (rounded up, at least one of each).
	RepairShare = 0.5,
	RepairFallback = { { "Comp_ClothWrap", 2 } }, -- for a piece with no recipe (old starter items)
	SyncStep = 5, -- the client hears of wear every this many points, and at once when it breaks
	-- The client's own "Wardrobe" prompt, made beside each station prompt (U and Y are free near stations)
	Prompt = { ActionText = "Wardrobe", KeyboardKeyCode = Enum.KeyCode.U, GamepadKeyCode = Enum.KeyCode.ButtonY, UIOffset = Vector2.new(0, 76) },
	PanelWidth = 470, -- the wardrobe window (pixels before UI scale)
	Remote = "EquipmentRemote", -- actions WardrobeWear / WardrobeRepair ride the equipment remote
}
]==] note("WardrobeConfig: written") else note("WardrobeConfig: NOT FOUND") end
end

do
	local m = find("Wardrobe")
	if m then m.Source = [==[--!strict
-- Purpose: underarmour as a permanent part of the character: owned pieces wait in a wardrobe (never in the pack, never dropped or lost), the worn one wears out from damage taken and is repaired at a station.
-- Dependencies: WardrobeConfig, ItemData, ReplicatedStorage.Craft.Recipes (repair costs; optional). EquipmentService calls it with the character table.
-- Public API: isUnder(id), claim(c, id, n) -> left, migrate(c), pack(c), unpack(c, raw), list(c, wornOnly?), wear(c, damage) -> event?, atStation(player, part), swap(c, index) -> ok, msg, repairCost(c, which), repair(c, which) -> ok, msg

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CFG = require(ReplicatedStorage:WaitForChild("WardrobeConfig")) :: any
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData")) :: any
local DEF = ITEMS.Items

local Wardrobe = {}

type Piece = { id: string, dur: number }
type Char = { [string]: any }

local recipes: any = nil -- ReplicatedStorage.Craft.Recipes, found on first use
local function recipesModule(): any
	if recipes == nil then
		local craft = ReplicatedStorage:FindFirstChild("Craft")
		local m = craft and craft:FindFirstChild("Recipes")
		local ok, r = false, nil
		if m and m:IsA("ModuleScript") then ok, r = pcall(require, m) end
		recipes = ok and r or false
	end
	return recipes or nil
end

function Wardrobe.isUnder(id: string): boolean
	local def = type(id) == "string" and DEF[id]
	return def ~= nil and def ~= false and def.slot == CFG.Slot
end

local function clampDur(v: any): number
	return type(v) == "number" and math.clamp(math.floor(v + 0.5), 0, CFG.MaxDurability) or CFG.MaxDurability
end

local function ensure(c: Char): { Piece }
	if type(c.wardrobe) ~= "table" then c.wardrobe = {} end
	local worn = c.equipment and c.equipment[CFG.Slot]
	if worn and worn.dur == nil then worn.dur = CFG.MaxDurability end
	return c.wardrobe
end

-- Puts n of an underarmour into the wardrobe. Returns how many did not fit (0 when all went in).
function Wardrobe.claim(c: Char, id: string, n: number): number
	if not Wardrobe.isUnder(id) then return n end
	local list = ensure(c)
	while n > 0 and #list < CFG.WardrobeSize do
		table.insert(list, { id = id, dur = CFG.MaxDurability })
		n -= 1
	end
	return n
end

-- Old saves kept underarmour in the pack: move it to the wardrobe (what does not fit stays put).
function Wardrobe.migrate(c: Char)
	ensure(c)
	if not c.inv then return end
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for i, s in ipairs(list) do
			if s and Wardrobe.isUnder(s.id) then
				local left = Wardrobe.claim(c, s.id, s.count)
				if left > 0 then s.count = left else list[i] = false end
			end
		end
	end
end

-- Saved inside the equipment table under its own key, so GameServer's save needs no change.
function Wardrobe.pack(c: Char): { { id: string, dur: number } }
	local out = {}
	for _, p in ipairs(ensure(c)) do table.insert(out, { id = p.id, dur = p.dur }) end
	return out
end

function Wardrobe.unpack(c: Char, raw: any)
	local list = {}
	if type(raw) == "table" then
		for _, p in ipairs(raw) do
			if type(p) == "table" and Wardrobe.isUnder(p.id) and #list < CFG.WardrobeSize then
				table.insert(list, { id = p.id, dur = clampDur(p.dur) })
			end
		end
	end
	c.wardrobe = list
	Wardrobe.migrate(c)
end

-- What the client shows: the worn piece (index 0), then the wardrobe, each with what mending it costs.
-- wornOnly leaves the wardrobe out: wear in a fight is sent often, and the owned pieces do not change by it.
function Wardrobe.list(c: Char, wornOnly: boolean?): { worn: any, owned: { any }?, max: number, size: number }
	local list = ensure(c)
	local worn = c.equipment and c.equipment[CFG.Slot]
	local owned: { any }? = if wornOnly then nil else {}
	for i, p in ipairs(if owned then list else {}) do
		(owned :: { any })[i] = { id = p.id, dur = p.dur, cost = Wardrobe.repairCost(c, i) }
	end
	return {
		worn = worn and { id = worn.id, dur = worn.dur or CFG.MaxDurability, cost = Wardrobe.repairCost(c, 0) } or nil,
		owned = owned,
		max = CFG.MaxDurability,
		size = CFG.WardrobeSize,
	}
end

-- Damage taken wears the worn piece. Returns "broke", "thin", "step" (crossed a sync step) or nil.
function Wardrobe.wear(c: Char, damage: number): string?
	local worn = c.equipment and c.equipment[CFG.Slot]
	if not worn or damage <= 0 then return nil end
	local before = worn.dur or CFG.MaxDurability
	if before <= 0 then return nil end
	local after = math.max(0, before - damage * CFG.WearPerDamage)
	worn.dur = after
	if after <= 0 then
		worn.dur = 0
		return "broke"
	end
	if before > CFG.WarnAt and after <= CFG.WarnAt then return "thin" end
	if math.floor(before / CFG.SyncStep) ~= math.floor(after / CFG.SyncStep) then return "step" end
	return nil
end

-- The station kind a part is, if the player stands close enough to change there.
function Wardrobe.atStation(player: Player, part: any): boolean
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then return false end
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then return false end
	local station, teacher = prompt:GetAttribute("Station"), prompt:GetAttribute("Teacher")
	if not ((station and CFG.Stations[station]) or (teacher and CFG.Teachers[teacher])) then return false end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and hum and hum.Health > 0) then return false end
	return (root.Position - part.Position).Magnitude <= CFG.Reach
end

-- Puts on the wardrobe piece at index; the one worn takes its place. Never leaves the slot empty.
function Wardrobe.swap(c: Char, index: any): (boolean, string?)
	local list = ensure(c)
	if typeof(index) ~= "number" or index ~= math.floor(index) or not list[index] then return false, nil end
	local piece = list[index]
	local worn = c.equipment[CFG.Slot]
	c.equipment[CFG.Slot] = { id = piece.id, dur = piece.dur }
	if worn then list[index] = { id = worn.id, dur = worn.dur or CFG.MaxDurability } else table.remove(list, index) end
	local def = DEF[piece.id]
	return true, ("You change into the %s."):format(def and def.name or piece.id)
end

local function pieceAt(c: Char, which: any): Piece?
	if which == 0 then return c.equipment and c.equipment[CFG.Slot] or nil end
	local list = ensure(c)
	if typeof(which) == "number" and which == math.floor(which) then return list[which] end
	return nil
end

-- Materials to mend a piece: a share of its recipe, scaled by the wear. { { item, qty } } or nil when whole.
function Wardrobe.repairCost(c: Char, which: any): { { any } }?
	local piece = pieceAt(c, which)
	if not piece or (piece.dur or CFG.MaxDurability) >= CFG.MaxDurability then return nil end
	local worn = 1 - (piece.dur or 0) / CFG.MaxDurability
	local base = string.match(piece.id, "^([%w]+)@") or piece.id
	local r = recipesModule()
	local rec = r and r.get and r.get("Crafting:" .. base)
	local cost = {}
	if rec and rec.materials then
		for _, m in ipairs(rec.materials) do
			table.insert(cost, { m.item, math.max(1, math.ceil(m.qty * CFG.RepairShare * worn)) })
		end
	else
		for _, m in ipairs(CFG.RepairFallback) do
			table.insert(cost, { m[1], math.max(1, math.ceil(m[2] * worn)) })
		end
	end
	return cost
end

local function countOf(c: Char, id: string): number
	local n = 0
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for _, s in ipairs(list) do
			if s and s.id == id then n += s.count end
		end
	end
	return n
end

local function take(c: Char, id: string, n: number)
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for i, s in ipairs(list) do
			if n == 0 then return end
			if s and s.id == id then
				local m = math.min(n, s.count)
				s.count -= m
				n -= m
				if s.count <= 0 then list[i] = false end
			end
		end
	end
end

-- Mends a piece fully, paying from the pack in one step (all or nothing).
function Wardrobe.repair(c: Char, which: any): (boolean, string?)
	local piece = pieceAt(c, which)
	if not piece then return false, nil end
	local cost = Wardrobe.repairCost(c, which)
	if not cost then return false, "It needs no mending." end
	for _, m in ipairs(cost) do
		if countOf(c, m[1]) < m[2] then
			local def = DEF[m[1]]
			return false, ("You need %d %s to mend it."):format(m[2], def and def.name or m[1])
		end
	end
	for _, m in ipairs(cost) do take(c, m[1], m[2]) end
	piece.dur = CFG.MaxDurability
	local def = DEF[piece.id]
	return true, ("The %s is mended."):format(def and def.name or piece.id)
end

return Wardrobe
]==] note("Wardrobe: written") else note("Wardrobe: NOT FOUND") end
end

do
	local m = find("WardrobeClient")
	if m then m.Source = [==[--!strict
-- Purpose: the wardrobe window at a workbench or tailor: the underarmour worn, the ones owned, their wear, Wear and Mend buttons.
-- Dependencies: ElysiumUI (design system), ItemData, WardrobeConfig, ObjectPool; EquipmentRemote (Sync payload .wardrobe; actions WardrobeWear / WardrobeRepair).
-- Public: none. A "Wardrobe" prompt appears beside each station's own prompt; the window closes on Close, B, Escape, walking away or another menu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData")) :: any
local CFG = require(ReplicatedStorage:WaitForChild("WardrobeConfig")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local remote = ReplicatedStorage:WaitForChild(CFG.Remote) :: RemoteEvent

local DEF = ITEMS.Items
local C = UI.Color
local player = Players.LocalPlayer

local ROW_H = 60
local ROW_STEP = ROW_H + 4 -- a row and the gap under it
local LIST_MAX = 6
local PANEL_W = CFG.PanelWidth -- wider than PanelNarrow: a row holds a name, a wear bar and two buttons
local OVERLAY = "Wardrobe"
local FRIENDS = { CraftBook = true, CraftBookResult = true } -- the recipe book may stay open beside it

local root, gui = UI.screen("ElysiumWardrobe", 41)
gui.Enabled = false

local panel = UI.panel({ Name = "WardrobePanel", Visible = false, Parent = root }, { frieze = false })
local dock = UI.dock(panel, "left", PANEL_W, 200 + ROW_H * (LIST_MAX + 1))
UI.padding(panel, UI.Space.l, UI.Space.l)
UI.topRule(panel)

UI.text("Eyebrow", "Underarmour", { Position = UDim2.fromOffset(0, 0), Parent = panel })
UI.text("WindowTitle", "Wardrobe", { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 28), Parent = panel })
local count = UI.text("Small", "", { Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 0, 18), Parent = panel })

local list = UI.new("ScrollingFrame", {
	Name = "Rows",
	Position = UDim2.fromOffset(0, 72),
	Size = UDim2.new(1, 0, 0, ROW_H * (LIST_MAX + 1)),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.Rule,
	CanvasSize = UDim2.new(),
	Parent = panel,
})

local footer = UI.new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 38),
	BackgroundTransparency = 1,
	Parent = panel,
})
UI.list(footer, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
local closeButton = UI.button("Close", nil, { LayoutOrder = 1, Size = UDim2.fromOffset(96, 34), Parent = footer }, "ghost")
UI.selectable(closeButton)

---------------------------------------------------------------------------
-- Rows from a pool: icon, name, a wear bar, and Wear / Mend
---------------------------------------------------------------------------
local function makeRow(): Instance
	local row = UI.panel({ Size = UDim2.new(1, -8, 0, ROW_H), BackgroundTransparency = 0 }, { raised = true })
	local well = UI.new("Frame", { Name = "Well", Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(ROW_H - 8, ROW_H - 8), BackgroundTransparency = 1, Parent = row })
	well:SetAttribute("ItemId", "")
	UI.text("CardTitle", "", { Name = "ItemName", Position = UDim2.fromOffset(ROW_H + 4, 4), Size = UDim2.new(1, -ROW_H - 190, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	UI.bar(C.Verdigris, 6, { Name = "Wear", Position = UDim2.fromOffset(ROW_H + 4, 30), Size = UDim2.new(1, -ROW_H - 190, 0, 6), Parent = row })
	UI.text("Small", "", { Name = "Detail", Position = UDim2.fromOffset(ROW_H + 4, 38), Size = UDim2.new(1, -ROW_H - 190, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	local buttons = UI.new("Frame", { Name = "Buttons", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(176, 32), BackgroundTransparency = 1, Parent = row })
	UI.list(buttons, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	UI.selectable(UI.button("Mend", nil, { Name = "Mend", LayoutOrder = 1, Size = UDim2.fromOffset(84, 32), Parent = buttons }, "ghost"))
	UI.selectable(UI.button("Wear", nil, { Name = "Wear", LayoutOrder = 2, Size = UDim2.fromOffset(84, 32), Parent = buttons }, "primary"))
	return row
end
local rowPool = ObjectPool.new(makeRow, LIST_MAX + 3) -- only the rows in view exist, however many outfits are owned
type Row = { frame: any, conns: { RBXScriptConnection } }
local rows: { [number]: Row } = {} -- wardrobe index (0 = worn) -> its row while it is in view
local bars: { [Instance]: any } = {} -- row frame -> its UI.bar object

local data: any = nil -- the last Sync's wardrobe: { worn, owned, max, size }
local station: BasePart? = nil -- the station part the window was opened at
local isOpen = false

local function dropRow(index: number)
	local r = rows[index]
	if not r then return end
	for _, c in ipairs(r.conns) do c:Disconnect() end
	rowPool:give(r.frame)
	rows[index] = nil
end
local function clearRows()
	for index in pairs(table.clone(rows)) do dropRow(index) end
end

local function setIcon(well: any, id: string)
	if well:GetAttribute("ItemId") == id then return end
	for _, ch in ipairs(well:GetChildren()) do ch:Destroy() end
	well:SetAttribute("ItemId", id)
	local def = DEF[id]
	if def then UI.itemIcon(def, well) end
end

local function costText(cost: any): string
	if not cost then return "" end
	local parts = {}
	for _, m in ipairs(cost) do
		local def = DEF[m[1]]
		table.insert(parts, ("%d %s"):format(m[2], def and def.name or m[1]))
	end
	return "Mend: " .. table.concat(parts, ", ")
end

local function barFor(frame: any): any
	local bar = bars[frame]
	if not bar then
		bar = { frame = frame:FindFirstChild("Wear") }
		bar.fill = bar.frame and bar.frame:FindFirstChild("Fill")
		bars[frame] = bar
	end
	return bar
end

local function addRow(place: number, piece: any, index: number)
	local def = DEF[piece.id]
	local frame = rowPool:take()
	frame.Position = UDim2.fromOffset(0, place * ROW_STEP)
	setIcon(frame.Well, piece.id)
	local name = def and def.name or piece.id
	frame.ItemName.Text = UI.styleText("CardTitle", index == 0 and (name .. "  (worn)") or name)
	local frac = math.clamp((piece.dur or data.max) / data.max, 0, 1)
	local bar = barFor(frame)
	if bar.fill then
		bar.fill.Size = UDim2.fromScale(frac, 1)
		bar.fill.BackgroundColor3 = frac <= 0 and C.Danger or (frac * data.max <= CFG.WarnAt and C.Gold or C.Verdigris)
	end
	local status = frac <= 0 and "Broken: no protection until mended" or ("%d / %d"):format(math.floor(piece.dur or data.max), data.max)
	local cost = costText(piece.cost)
	frame.Detail.Text = UI.styleText("Small", cost ~= "" and (status .. "  ·  " .. cost) or status)
	local mend, wear = frame.Buttons.Mend, frame.Buttons.Wear
	mend.Visible = piece.cost ~= nil
	wear.Visible = index ~= 0
	local conns = {
		mend.Activated:Connect(function()
			if station then remote:FireServer("WardrobeRepair", station, index) end
		end),
		wear.Activated:Connect(function()
			if station then remote:FireServer("WardrobeWear", station, index) end
		end),
	}
	frame.Parent = list
	rows[index] = { frame = frame, conns = conns }
end

-- Builds the rows in view and gives the others back to the pool; runs when the list scrolls or its data changes.
local function showInView()
	if not (isOpen and data) then return end
	local first = if data.worn then 0 else 1
	local top = math.floor(list.CanvasPosition.Y / ROW_STEP) + first
	local from, to = math.max(first, top - 1), math.min(#data.owned, top + LIST_MAX + 1)
	for index in pairs(table.clone(rows)) do
		if index < from or index > to then dropRow(index) end
	end
	for index = from, to do
		if not rows[index] then addRow(index - first, if index == 0 then data.worn else data.owned[index], index) end
	end
end
list:GetPropertyChangedSignal("CanvasPosition"):Connect(showInView)

local function render()
	clearRows()
	if not data then
		count.Text = UI.styleText("Small", "Loading…")
		return
	end
	list.CanvasSize = UDim2.fromOffset(0, (#data.owned + (if data.worn then 1 else 0)) * ROW_STEP)
	showInView()
	count.Text = UI.styleText("Small", ("%d of %d kept besides the one worn. Change or mend here."):format(#data.owned, data.size or CFG.WardrobeSize))
end

---------------------------------------------------------------------------
-- Open and close
---------------------------------------------------------------------------
local watch: { RBXScriptConnection } = {}
local function stopWatching()
	for _, c in ipairs(watch) do c:Disconnect() end
	table.clear(watch)
end

local function close()
	if not isOpen then return end
	isOpen = false
	station = nil
	stopWatching()
	clearRows()
	UI.setOverlay(OVERLAY, false)
	UI.clearSelection()
	dock.hide()
	task.delay(UI.dur(UI.Motion.Panel), function()
		if not isOpen then gui.Enabled = false end
	end)
end

local function open(part: BasePart, prompt: ProximityPrompt)
	station = part
	stopWatching()
	table.insert(watch, prompt.PromptHidden:Connect(close)) -- walked away
	table.insert(watch, part.AncestryChanged:Connect(function(_, parent)
		if not parent then close() end -- streamed out or removed
	end))
	if not isOpen then
		isOpen = true
		gui.Enabled = true
		UI.setOverlay(OVERLAY, true)
		dock.show()
	end
	render()
	remote:FireServer("Request") -- fresh wear and costs from the server
	local first = rows[0] or rows[1]
	UI.select(first and first.frame.Buttons.Mend.Visible and first.frame.Buttons.Mend or closeButton)
end

closeButton.Activated:Connect(close)

---------------------------------------------------------------------------
-- The "Wardrobe" prompt: made once beside each station prompt the player
-- comes near (event driven: no scan of the world). It is destroyed with its part.
---------------------------------------------------------------------------
local function isStation(prompt: ProximityPrompt): boolean
	local s, t = prompt:GetAttribute("Station"), prompt:GetAttribute("Teacher")
	return (s ~= nil and CFG.Stations[s] == true) or (t ~= nil and CFG.Teachers[t] == true)
end

ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
	if not isStation(prompt) then return end
	local part = prompt.Parent
	if not (part and part:IsA("BasePart")) or part:FindFirstChild("WardrobePrompt") then return end
	local p = Instance.new("ProximityPrompt")
	p.Name = "WardrobePrompt"
	p.ActionText = CFG.Prompt.ActionText
	p.ObjectText = prompt.ObjectText
	p.KeyboardKeyCode = CFG.Prompt.KeyboardKeyCode
	p.GamepadKeyCode = CFG.Prompt.GamepadKeyCode
	p.MaxActivationDistance = math.min(prompt.MaxActivationDistance, CFG.Reach)
	p.RequiresLineOfSight = false
	p.UIOffset = CFG.Prompt.UIOffset
	p:SetAttribute("Wardrobe", true)
	p.Parent = part
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
	if prompt:GetAttribute("Wardrobe") and prompt.Parent and prompt.Parent:IsA("BasePart") then
		open(prompt.Parent :: BasePart, prompt)
	end
end)

remote.OnClientEvent:Connect(function(event, payload)
	if event ~= "Sync" or type(payload) ~= "table" then return end
	local fresh = payload.wardrobe
	if fresh and not fresh.owned then fresh.owned = data and data.owned or {} end -- a wear update brings only the worn piece
	data = fresh
	if isOpen then render() end
end)

UserInputService.InputBegan:Connect(function(input)
	if isOpen and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape) then close() end
end)

UI.OverlayChanged:Connect(function(name, opened)
	if opened and isOpen and name ~= OVERLAY and not FRIENDS[name] then close() end
end)
player.CharacterRemoving:Connect(close)
]==] note("WardrobeClient: written") else note("WardrobeClient: NOT FOUND") end
end
hunk("RecipeConfig", 1, [==[		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	-- [/Wardrobe]
]==], [==[		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "CopperOutfit", level = 7, xp = 34, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 4 }, { "Bar_Copper", 2 } }, unlock = { { type = "component", item = "Bar_Copper" } } },
	{ output = "IronOutfit", level = 12, xp = 51, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 4 }, { "Bar_Iron", 2 } }, unlock = { { type = "component", item = "Bar_Iron" } } },
	{ output = "ColdIronOutfit", level = 37, xp = 136, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 4 }, { "Bar_ColdIron", 2 } }, unlock = { { type = "component", item = "Bar_ColdIron" } } },
	{ output = "SteelOutfit", level = 27, xp = 102, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 5 }, { "Comp_LeatherStrap", 4 }, { "Bar_Steel", 2 } }, unlock = { { type = "component", item = "Bar_Steel" } } },
	{ output = "ObsidianOutfit", level = 52, xp = 187, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 7 }, { "Comp_LeatherStrap", 4 }, { "Ore_Obsidian", 2 } }, unlock = { { type = "component", item = "Ore_Obsidian" } } },
	{ output = "CrimsonOutfit", level = 57, xp = 204, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 7 }, { "Comp_LeatherStrap", 4 }, { "Bar_CrimsonSteel", 2 } }, unlock = { { type = "component", item = "Bar_CrimsonSteel" } } },
	{ output = "MithralOutfit", level = 77, xp = 272, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 9 }, { "Comp_LeatherStrap", 4 }, { "Bar_Mithral", 2 } }, unlock = { { type = "component", item = "Bar_Mithral" } } },
	{ output = "AdamantineOutfit", level = 88, xp = 309, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 9 }, { "Comp_LeatherStrap", 4 }, { "Bar_Adamantine", 2 } }, unlock = { { type = "component", item = "Bar_Adamantine" } } },
	{ output = "SilverOutfit", level = 22, xp = 85, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 5 }, { "Comp_LeatherStrap", 4 }, { "Bar_Silver", 2 } }, unlock = { { type = "component", item = "Bar_Silver" } } },
	{ output = "GoldOutfit", level = 42, xp = 153, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 4 }, { "Bar_Gold", 2 } }, unlock = { { type = "component", item = "Bar_Gold" } } },
	{ output = "PlatinumOutfit", level = 67, xp = 238, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 4 }, { "Bar_Platinum", 2 } }, unlock = { { type = "component", item = "Bar_Platinum" } } },
	{ output = "HunterOutfit", level = 23, xp = 88, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 2 }, { "DeerHide", 1 } }, unlock = { { type = "component", item = "DeerHide" } } },
	{ output = "SmockOutfit", level = 10, xp = 44, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "DungareesOutfit", level = 12, xp = 51, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "FairOutfit", level = 9, xp = 41, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "SundayOutfit", level = 7, xp = 34, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "JumperOutfit", level = 4, xp = 24, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "MasqueOutfit", level = 27, xp = 102, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "TempleOutfit", level = 19, xp = 75, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "DeephallOutfit", level = 23, xp = 88, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "UnugOutfit", level = 80, xp = 282, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "LeafsongOutfit", level = 77, xp = 272, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "RuneweaveOutfit", level = 80, xp = 282, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "SteelMedOutfit", level = 25, xp = 95, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 5 }, { "Comp_LeatherStrap", 2 }, { "Bar_Steel", 1 } }, unlock = { { type = "component", item = "Bar_Steel" } } },
	{ output = "SteelDexOutfit", level = 26, xp = 98, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 5 }, { "Comp_LeatherStrap", 2 }, { "Bar_Steel", 1 } }, unlock = { { type = "component", item = "Bar_Steel" } } },
	{ output = "SteelArcOutfit", level = 28, xp = 105, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 7 }, { "Comp_LeatherStrap", 2 }, { "Bar_Steel", 1 } }, unlock = { { type = "component", item = "Bar_Steel" } } },
	{ output = "CopperMedOutfit", level = 5, xp = 27, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 2 }, { "Bar_Copper", 1 } }, unlock = { { type = "component", item = "Bar_Copper" } } },
	{ output = "CopperDexOutfit", level = 6, xp = 30, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 2 }, { "Bar_Copper", 1 } }, unlock = { { type = "component", item = "Bar_Copper" } } },
	{ output = "CopperArcOutfit", level = 8, xp = 37, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 2 }, { "Bar_Copper", 1 } }, unlock = { { type = "component", item = "Bar_Copper" } } },
	{ output = "IronMedOutfit", level = 10, xp = 44, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 2 }, { "Bar_Iron", 1 } }, unlock = { { type = "component", item = "Bar_Iron" } } },
	{ output = "IronDexOutfit", level = 11, xp = 47, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 2 }, { "Bar_Iron", 1 } }, unlock = { { type = "component", item = "Bar_Iron" } } },
	{ output = "IronArcOutfit", level = 13, xp = 54, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 2 }, { "Bar_Iron", 1 } }, unlock = { { type = "component", item = "Bar_Iron" } } },
	{ output = "ColdIronMedOutfit", level = 35, xp = 129, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 2 }, { "Bar_ColdIron", 1 } }, unlock = { { type = "component", item = "Bar_ColdIron" } } },
	{ output = "ColdIronDexOutfit", level = 36, xp = 132, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 2 }, { "Bar_ColdIron", 1 } }, unlock = { { type = "component", item = "Bar_ColdIron" } } },
	{ output = "ColdIronArcOutfit", level = 38, xp = 139, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 2 }, { "Bar_ColdIron", 1 } }, unlock = { { type = "component", item = "Bar_ColdIron" } } },
	{ output = "CrimsonMedOutfit", level = 55, xp = 197, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 7 }, { "Comp_LeatherStrap", 2 }, { "Bar_CrimsonSteel", 1 } }, unlock = { { type = "component", item = "Bar_CrimsonSteel" } } },
	{ output = "CrimsonDexOutfit", level = 56, xp = 200, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 7 }, { "Comp_LeatherStrap", 2 }, { "Bar_CrimsonSteel", 1 } }, unlock = { { type = "component", item = "Bar_CrimsonSteel" } } },
	{ output = "CrimsonArcOutfit", level = 58, xp = 207, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 9 }, { "Comp_LeatherStrap", 2 }, { "Bar_CrimsonSteel", 1 } }, unlock = { { type = "component", item = "Bar_CrimsonSteel" } } },
	{ output = "MithralMedOutfit", level = 75, xp = 265, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 9 }, { "Comp_LeatherStrap", 2 }, { "Bar_Mithral", 1 } }, unlock = { { type = "component", item = "Bar_Mithral" } } },
	{ output = "MithralDexOutfit", level = 76, xp = 268, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 9 }, { "Comp_LeatherStrap", 2 }, { "Bar_Mithral", 1 } }, unlock = { { type = "component", item = "Bar_Mithral" } } },
	{ output = "MithralArcOutfit", level = 78, xp = 275, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 11 }, { "Comp_LeatherStrap", 2 }, { "Bar_Mithral", 1 } }, unlock = { { type = "component", item = "Bar_Mithral" } } },
	{ output = "AdamantineMedOutfit", level = 86, xp = 302, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 9 }, { "Comp_LeatherStrap", 2 }, { "Bar_Adamantine", 1 } }, unlock = { { type = "component", item = "Bar_Adamantine" } } },
	{ output = "AdamantineDexOutfit", level = 87, xp = 306, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 9 }, { "Comp_LeatherStrap", 2 }, { "Bar_Adamantine", 1 } }, unlock = { { type = "component", item = "Bar_Adamantine" } } },
	{ output = "AdamantineArcOutfit", level = 89, xp = 313, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 11 }, { "Comp_LeatherStrap", 2 }, { "Bar_Adamantine", 1 } }, unlock = { { type = "component", item = "Bar_Adamantine" } } },
	{ output = "SilverMedOutfit", level = 20, xp = 78, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 5 }, { "Comp_LeatherStrap", 2 }, { "Bar_Silver", 1 } }, unlock = { { type = "component", item = "Bar_Silver" } } },
	{ output = "SilverDexOutfit", level = 21, xp = 81, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 5 }, { "Comp_LeatherStrap", 2 }, { "Bar_Silver", 1 } }, unlock = { { type = "component", item = "Bar_Silver" } } },
	{ output = "SilverArcOutfit", level = 23, xp = 88, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 7 }, { "Comp_LeatherStrap", 2 }, { "Bar_Silver", 1 } }, unlock = { { type = "component", item = "Bar_Silver" } } },
	{ output = "GoldMedOutfit", level = 40, xp = 146, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 2 }, { "Bar_Gold", 1 } }, unlock = { { type = "component", item = "Bar_Gold" } } },
	{ output = "GoldDexOutfit", level = 41, xp = 149, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 2 }, { "Bar_Gold", 1 } }, unlock = { { type = "component", item = "Bar_Gold" } } },
	{ output = "GoldArcOutfit", level = 43, xp = 156, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 2 }, { "Bar_Gold", 1 } }, unlock = { { type = "component", item = "Bar_Gold" } } },
	{ output = "PlatinumMedOutfit", level = 65, xp = 231, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 2 }, { "Bar_Platinum", 1 } }, unlock = { { type = "component", item = "Bar_Platinum" } } },
	{ output = "PlatinumDexOutfit", level = 66, xp = 234, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 2 }, { "Bar_Platinum", 1 } }, unlock = { { type = "component", item = "Bar_Platinum" } } },
	{ output = "PlatinumArcOutfit", level = 68, xp = 241, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 10 }, { "Comp_LeatherStrap", 2 }, { "Bar_Platinum", 1 } }, unlock = { { type = "component", item = "Bar_Platinum" } } },
	{ output = "ObsidianMedOutfit", level = 50, xp = 180, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 7 }, { "Comp_LeatherStrap", 2 }, { "Ore_Obsidian", 1 } }, unlock = { { type = "component", item = "Ore_Obsidian" } } },
	{ output = "ObsidianDexOutfit", level = 51, xp = 183, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 7 }, { "Comp_LeatherStrap", 2 }, { "Ore_Obsidian", 1 } }, unlock = { { type = "component", item = "Ore_Obsidian" } } },
	{ output = "ObsidianArcOutfit", level = 53, xp = 190, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 9 }, { "Comp_LeatherStrap", 2 }, { "Ore_Obsidian", 1 } }, unlock = { { type = "component", item = "Ore_Obsidian" } } },
	{ output = "CoinroadOutfit", level = 31, xp = 115, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "WalkerOutfit", level = 5, xp = 27, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "MuleteerOutfit", level = 10, xp = 44, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "MasonOutfit", level = 10, xp = 44, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "CaravanOutfit", level = 9, xp = 41, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "HareUnderOutfit", level = 32, xp = 119, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 2 }, { "HarePelt", 1 } }, unlock = { { type = "component", item = "HarePelt" } } },
	{ output = "DeerUnderOutfit", level = 14, xp = 58, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 2 }, { "DeerHide", 1 } }, unlock = { { type = "component", item = "DeerHide" } } },
	{ output = "BoarUnderOutfit", level = 16, xp = 64, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 2 }, { "BoarHide", 1 } }, unlock = { { type = "component", item = "BoarHide" } } },
	{ output = "WolfUnderOutfit", level = 15, xp = 61, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 2 }, { "WolfPelt", 1 } }, unlock = { { type = "component", item = "WolfPelt" } } },
	{ output = "BearUnderOutfit", level = 29, xp = 109, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 2 }, { "BearPelt", 1 } }, unlock = { { type = "component", item = "BearPelt" } } },
	{ output = "AlphaUnderOutfit", level = 16, xp = 64, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 2 }, { "AlphaWolfPelt", 1 } }, unlock = { { type = "component", item = "AlphaWolfPelt" } } },
	{ output = "MoonUnderOutfit", level = 28, xp = 105, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 2 }, { "MoonmarkedPelt", 1 } }, unlock = { { type = "component", item = "MoonmarkedPelt" } } },
	{ output = "GrudgeOutfit", level = 67, xp = 238, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "AppointedOutfit", level = 76, xp = 268, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "DrowningOutfit", level = 71, xp = 251, category = "Underarmour",
		materials = { { "Bar_Iron", 6 }, { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "WarmhemOutfit", level = 69, xp = 245, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "BetweenOutfit", level = 79, xp = 279, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "CathedralOutfit", level = 76, xp = 268, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "GiantsthreadOutfit", level = 76, xp = 268, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "LastcoinOutfit", level = 79, xp = 279, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "UnpickedOutfit", level = 71, xp = 251, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "SleeperOutfit", level = 75, xp = 265, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "WhalerOutfit", level = 66, xp = 234, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 12 }, { "Comp_ClothWrap", 6 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "UnderroofOutfit", level = 82, xp = 289, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "FogboundOutfit", level = 72, xp = 255, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "BarkclothOutfit", level = 82, xp = 289, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 12 }, { "Comp_ClothWrap", 6 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "ArenafloorOutfit", level = 81, xp = 285, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "KeephillOutfit", level = 26, xp = 98, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "RiverbankOutfit", level = 31, xp = 115, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "GoldenwardOutfit", level = 26, xp = 98, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "LowwardOutfit", level = 24, xp = 92, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "BoatmanOutfit", level = 24, xp = 92, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "SupplyOutfit", level = 17, xp = 68, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "CopperroofOutfit", level = 26, xp = 98, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "OilskinsOutfit", level = 22, xp = 85, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "RodclimberOutfit", level = 18, xp = 71, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "StiltOutfit", level = 17, xp = 68, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "GreenguildOutfit", level = 22, xp = 85, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "HighseerOutfit", level = 20, xp = 78, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "FogbankOutfit", level = 14, xp = 58, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "TabletOutfit", level = 28, xp = 105, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "HedgelaneOutfit", level = 26, xp = 98, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "ShepherdOutfit", level = 8, xp = 37, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "VinepickerOutfit", level = 4, xp = 24, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "BeekeeperOutfit", level = 9, xp = 41, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "DairyOutfit", level = 12, xp = 51, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "RaincapeOutfit", level = 8, xp = 37, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "BakerOutfit", level = 11, xp = 47, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "SmithbibOutfit", level = 8, xp = 37, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "TannerOutfit", level = 7, xp = 34, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 4 }, { "Comp_ClothWrap", 2 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "ScribeOutfit", level = 7, xp = 34, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "ApothecaryOutfit", level = 11, xp = 47, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "TailorOutfit", level = 8, xp = 37, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "FerrymanOutfit", level = 9, xp = 41, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "OstlerOutfit", level = 12, xp = 51, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "TavernOutfit", level = 6, xp = 30, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "MinerOutfit", level = 6, xp = 30, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "BlouseOutfit", level = 4, xp = 24, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "ShawlOutfit", level = 5, xp = 27, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "NightshirtOutfit", level = 8, xp = 37, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "HandmeOutfit", level = 5, xp = 27, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "StudentOutfit", level = 10, xp = 44, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "PlaindayOutfit", level = 4, xp = 24, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "SummerOutfit", level = 5, xp = 27, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "RiderOutfit", level = 3, xp = 20, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "GlasswrapOutfit", level = 6, xp = 30, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "WeddingOutfit", level = 32, xp = 119, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "MotleyOutfit", level = 25, xp = 95, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "MourningOutfit", level = 18, xp = 71, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	-- [/Wardrobe]
]==])
hunk("RecipeConfig", 2, [==[			{ recipe = "Crafting:CaptainsCoat", skill = "Crafting", level = 36 },
			-- [/Wardrobe] tailor
]==], [==[			{ recipe = "Crafting:CaptainsCoat", skill = "Crafting", level = 36 },
			{ recipe = "Crafting:UnugOutfit", skill = "Crafting", level = 75 },
			{ recipe = "Crafting:LeafsongOutfit", skill = "Crafting", level = 72 },
			{ recipe = "Crafting:RuneweaveOutfit", skill = "Crafting", level = 75 },
			{ recipe = "Crafting:GrudgeOutfit", skill = "Crafting", level = 62 },
			{ recipe = "Crafting:AppointedOutfit", skill = "Crafting", level = 71 },
			{ recipe = "Crafting:DrowningOutfit", skill = "Crafting", level = 66 },
			{ recipe = "Crafting:WarmhemOutfit", skill = "Crafting", level = 64 },
			{ recipe = "Crafting:BetweenOutfit", skill = "Crafting", level = 74 },
			{ recipe = "Crafting:CathedralOutfit", skill = "Crafting", level = 71 },
			{ recipe = "Crafting:GiantsthreadOutfit", skill = "Crafting", level = 71 },
			{ recipe = "Crafting:LastcoinOutfit", skill = "Crafting", level = 74 },
			{ recipe = "Crafting:UnpickedOutfit", skill = "Crafting", level = 66 },
			{ recipe = "Crafting:SleeperOutfit", skill = "Crafting", level = 70 },
			{ recipe = "Crafting:WhalerOutfit", skill = "Crafting", level = 61 },
			{ recipe = "Crafting:UnderroofOutfit", skill = "Crafting", level = 77 },
			{ recipe = "Crafting:FogboundOutfit", skill = "Crafting", level = 67 },
			{ recipe = "Crafting:BarkclothOutfit", skill = "Crafting", level = 77 },
			{ recipe = "Crafting:ArenafloorOutfit", skill = "Crafting", level = 76 },
			-- [/Wardrobe] tailor
]==])
hunk("EquipmentService", 1, [==[

local function payload(c)
	return {
]==], [==[

local function payload(c, wearOnly)
	return {
]==])
hunk("EquipmentService", 2, [==[		totals = totals(c), name = c.name, cracks = c.cracks or 0,
		wardrobe = WARD.list(c), -- [Wardrobe]
	}
]==], [==[		totals = totals(c), name = c.name, cracks = c.cracks or 0,
		wardrobe = WARD.list(c, wearOnly), -- [Wardrobe]
	}
]==])
hunk("EquipmentService", 3, [==[

function S.sync(player)
	local c = api.current(player)
]==], [==[

function S.sync(player, wearOnly)
	local c = api.current(player)
]==])
hunk("EquipmentService", 4, [==[	ensure(c)
	remote:FireClient(player, "Sync", payload(c))
end
]==], [==[	ensure(c)
	remote:FireClient(player, "Sync", payload(c, wearOnly))
end
]==])
hunk("EquipmentService", 5, [==[				api.notify(player, "Your underarmour is wearing thin.")
				S.sync(player)
			elseif event == "step" then
]==], [==[				api.notify(player, "Your underarmour is wearing thin.")
				S.sync(player, true)
			elseif event == "step" then
]==])
hunk("EquipmentService", 6, [==[			elseif event == "step" then
				S.sync(player)
			end
]==], [==[			elseif event == "step" then
				S.sync(player, true)
			end
]==])

local report = SS:FindFirstChild("OutfitsReport") or Instance.new("StringValue")
report.Name = "OutfitsReport"
report.Value = table.concat(lines, "\n")
report.Parent = SS
print(report.Value)

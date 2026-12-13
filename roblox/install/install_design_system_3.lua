-- Elysium Game design system installer, part 3 of 4. Run in Studio (Edit mode),
-- parts in order. Built by roblox/tools/build_install_design.py: do not edit.
-- Writes a script only when its live source is the one this was built against
-- (or it is already installed); anything else is skipped and reported.
local FORCE = {} -- e.g. { ["ReplicatedStorage.ElysiumUI"] = true } to overwrite a changed script
local report = {}
local function hash(s)
	local h = 5381
	local started = false
	for i = 1, #s do
		local b = string.byte(s, i)
		if b ~= 13 and (started or b ~= 10) then
			started = true
			h = (h * 33 + b) % 4294967296
		end
	end
	return h
end
local function put(path, class, expected, source)
	local parts = string.split(path, ".")
	local parent = game:GetService(parts[1])
	for i = 2, #parts - 1 do
		parent = parent and parent:FindFirstChild(parts[i])
	end
	if not parent then table.insert(report, "MISSING PARENT  " .. path) return end
	local name = parts[#parts]
	local s = parent:FindFirstChild(name)
	if not s then
		if expected ~= "new" then table.insert(report, "NOT FOUND, skipped  " .. path) return end
		s = Instance.new(class)
		s.Name = name
		s.Source = source
		s.Parent = parent
		table.insert(report, "created  " .. path)
		return
	end
	local live = hash(s.Source)
	if live == hash(source) then table.insert(report, "already installed  " .. path) return end
	if expected ~= "new" and live ~= expected and not FORCE[path] then
		table.insert(report, "CHANGED SINCE READ, skipped  " .. path)
		return
	end
	s.Source = source
	table.insert(report, "wrote  " .. path)
end
put("ReplicatedStorage.Craft.CraftConfig", "ModuleScript", 3551338555, [==========[
-- Elysium: Ringbearers — mining, smithing and market numbers (shared)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "CraftConfig".
--
-- Every number the crafting systems use lives here. Values marked (proposed)
-- are defaults chosen for the first build; change them here, nothing else.
-- Text and places follow the Elysium world database. Where it has nothing,
-- the entry says OPEN and is listed in craft\CRAFT-REPORT.md.

local C = {}

---------------------------------------------------------------------------
-- SKILLS (levels 1-99, RuneScape-style curve) (proposed)
---------------------------------------------------------------------------
C.Skills = {
	Order = { "Mining", "Smithing", "Crafting" },
	MaxLevel = 99,
	-- xp needed for level L = floor( sum_{l=1}^{L-1} floor(l + Curve.A * 2^(l / Curve.B)) / Curve.D )
	Curve = { A = 300, B = 7, D = 4 },
}

---------------------------------------------------------------------------
-- MATERIALS
--   props: Hardness, Sharpness, Weight, Durability, MagicAffinity (0-100), BaseValue (gold)
---------------------------------------------------------------------------
-- Raw ores and gems, as mined.
--   lvl        mining level to mine (proposed)
--   xp         mining xp per ore (proposed)
--   pick       pickaxe tier needed (see Mining.Pickaxes)
--   magic      needs a magic-enhanced tool
--   respawn    seconds before a depleted vein regrows for that player (proposed)
--   hp         active vein hit points (proposed)
--   value      guide price of one ore (gold) (proposed)
--   color      vein crystal colour; glint = glow strength
C.Ores = {
	Coal = { name = "Coal", lvl = 1, xp = 12, pick = 1, respawn = 18, hp = 40, value = 6, color = "#2b2a2a", glint = 0.15, rarity = "common" },
	Copper = { name = "Copper Ore", lvl = 1, xp = 15, pick = 1, respawn = 18, hp = 40, value = 5, color = "#c2733b", glint = 0.3, rarity = "common" },
	Iron = { name = "Iron Ore", lvl = 10, xp = 30, pick = 1, respawn = 25, hp = 55, value = 12, color = "#8d6e5f", glint = 0.25, rarity = "common" },
	Lead = { name = "Lead Ore", lvl = 15, xp = 35, pick = 2, respawn = 28, hp = 60, value = 14, color = "#6f7480", glint = 0.25, rarity = "common" },
	Silver = { name = "Silver Ore", lvl = 20, xp = 45, pick = 2, respawn = 35, hp = 65, value = 30, color = "#d9dde2", glint = 0.6, rarity = "uncommon" },
	ColdIron = { name = "Cold Iron Ore", lvl = 35, xp = 70, pick = 3, respawn = 50, hp = 85, value = 60, color = "#5f7a8a", glint = 0.45, rarity = "uncommon" },
	Gold = { name = "Gold Ore", lvl = 40, xp = 80, pick = 3, respawn = 60, hp = 80, value = 95, color = "#e3b23c", glint = 0.8, rarity = "uncommon" },
	Amethyst = { name = "Rough Amethyst", lvl = 45, xp = 90, pick = 3, respawn = 70, hp = 90, value = 120, color = "#8e5ac8", glint = 0.9, rarity = "rare", gem = true },
	Sapphire = { name = "Rough Sapphire", lvl = 50, xp = 100, pick = 3, respawn = 75, hp = 95, value = 155, color = "#2f5fd0", glint = 0.9, rarity = "rare", gem = true },
	Obsidian = { name = "Obsidian", lvl = 50, xp = 105, pick = 3, respawn = 75, hp = 80, value = 175, color = "#151018", glint = 0.5, rarity = "rare" },
	Emerald = { name = "Rough Emerald", lvl = 55, xp = 115, pick = 4, respawn = 80, hp = 105, value = 195, color = "#2fae62", glint = 0.9, rarity = "rare", gem = true },
	Ruby = { name = "Rough Ruby", lvl = 60, xp = 130, pick = 4, respawn = 85, hp = 115, value = 245, color = "#c8223a", glint = 0.95, rarity = "rare", gem = true },
	Platinum = { name = "Platinum Ore", lvl = 65, xp = 150, pick = 4, respawn = 95, hp = 120, value = 330, color = "#cfd6d9", glint = 0.85, rarity = "legendary" },
	Diamond = { name = "Rough Diamond", lvl = 70, xp = 165, pick = 5, respawn = 100, hp = 135, value = 380, color = "#e8fbff", glint = 1, rarity = "legendary", gem = true },
	Mithral = { name = "Mithral Ore", lvl = 75, xp = 190, pick = 5, respawn = 110, hp = 140, value = 540, color = "#9fd3e6", glint = 1, rarity = "legendary" },
	Adamante = { name = "Adamante Ore", lvl = 85, xp = 240, pick = 5, respawn = 130, hp = 190, value = 820, color = "#3f6b4f", glint = 0.8, rarity = "legendary" },
	GlacialObsidian = { name = "Glacial Obsidian", lvl = 95, xp = 320, pick = 7, magic = true, respawn = 160, hp = 230, value = 1450, color = "#b8e6ff", glint = 1, rarity = "unique" },
}
C.OreOrder = { "Coal", "Copper", "Iron", "Lead", "Silver", "ColdIron", "Gold", "Amethyst", "Sapphire", "Obsidian",
	"Emerald", "Ruby", "Platinum", "Diamond", "Mithral", "Adamante", "GlacialObsidian" }

-- Metals, alloys and gems as working materials (bars, cut gems, knapped glass).
-- smith = smithing level of the material's recipes (proposed)
C.Materials = {
	Copper = { name = "Copper", smith = 1, props = { 20, 25, 9, 30, 20 }, color = "#c2733b" },
	Lead = { name = "Lead", smith = 10, props = { 10, 5, 11, 20, 5 }, color = "#6f7480" },
	Iron = { name = "Iron", smith = 10, props = { 45, 45, 8, 55, 10 }, color = "#77706a" },
	Silver = { name = "Silver", smith = 20, props = { 25, 35, 10, 30, 90 }, color = "#d9dde2" },
	Steel = { name = "Steel", smith = 25, props = { 60, 60, 8, 70, 10 }, color = "#a3a9ae", alloy = true },
	ColdIron = { name = "Cold Iron", smith = 35, props = { 55, 50, 8, 65, 5 }, color = "#5f7a8a" },
	Gold = { name = "Gold", smith = 40, props = { 15, 15, 19, 25, 70 }, color = "#e3b23c" },
	Electrum = { name = "Electrum", smith = 42, props = { 25, 25, 14, 30, 85 }, color = "#d8c46a", alloy = true },
	Obsidian = { name = "Obsidian", smith = 50, props = { 50, 98, 3, 15, 25 }, color = "#151018", brittle = true },
	CrimsonSteel = { name = "Crimson Steel", smith = 55, props = { 72, 72, 8, 80, 30 }, color = "#8e1f26", alloy = true },
	Platinum = { name = "Platinum", smith = 65, props = { 35, 30, 21, 60, 60 }, color = "#cfd6d9" },
	Mithral = { name = "Mithral", smith = 75, props = { 80, 80, 3, 85, 60 }, color = "#9fd3e6" },
	Adamante = { name = "Adamante", smith = 85, props = { 92, 70, 12, 95, 20 }, color = "#3f6b4f" },
	Adamantine = { name = "Adamantine", smith = 88, props = { 98, 85, 11, 99, 45 }, color = "#4f8a66", alloy = true },
	GlacialObsidian = { name = "Glacial Obsidian", smith = 95, props = { 70, 99, 3, 60, 95 }, color = "#b8e6ff", alloy = true, enchantable = true },
	-- gems (cut at the jeweller's bench); bonus = what a socketed gem adds (proposed)
	Amethyst = { name = "Amethyst", smith = 45, props = { 70, 0, 1, 70, 60 }, color = "#8e5ac8", gem = true, bonus = { Resolve = 4 } },
	Sapphire = { name = "Sapphire", smith = 50, props = { 90, 0, 1, 80, 70 }, color = "#2f5fd0", gem = true, bonus = { Ward = 4 } },
	Emerald = { name = "Emerald", smith = 55, props = { 78, 0, 1, 75, 65 }, color = "#2fae62", gem = true, bonus = { Health = 8 } },
	Ruby = { name = "Ruby", smith = 60, props = { 90, 0, 1, 80, 75 }, color = "#c8223a", gem = true, bonus = { Poise = 5 } },
	Diamond = { name = "Diamond", smith = 70, props = { 100, 0, 1, 95, 80 }, color = "#e8fbff", gem = true, bonus = { Armor = 4, Ward = 2 } },
}
C.PropNames = { "Hardness", "Sharpness", "Weight", "Durability", "MagicAffinity" }

-- Placeholder components for skills that do not exist yet (woodcutting,
-- leatherworking, tailoring, fletching). Sold by the debug vendor.
C.Components = {
	LeatherStrap = { name = "Leather Strap", price = 4, color = "#7a5434", note = "Leatherworking (not built yet)" },
	WoodenHandle = { name = "Wooden Handle", price = 3, color = "#9a7348", note = "Woodcutting (not built yet)" },
	WoodenShaft = { name = "Wooden Shaft", price = 5, color = "#a07c50", note = "Woodcutting (not built yet)" },
	ClothWrap = { name = "Cloth Wrap", price = 2, color = "#d9cdb4", note = "Tailoring (not built yet)" },
	Bowstring = { name = "Bowstring", price = 6, color = "#e8ddc8", note = "Fletching (not built yet)" },
}

-- Tools the smithy supplier sells for gold, so a new miner can start (proposed).
-- Every better pickaxe is forged at an anvil.
C.SupplierTools = { ["Pickaxe_Copper@Common"] = 30, ["SkinningKnife_Copper@Common"] = 20 } -- a starter knife so anyone can hunt (proposed)

-- By-products
C.ByProducts = {
	IronResidue = { name = "Iron Residue", value = 9, color = "#5a3b2e",
		desc = "Slag and scale skimmed from the iron crucible. The smiths of Vessina Sangrata want it." },
}

---------------------------------------------------------------------------
-- MINING
---------------------------------------------------------------------------
C.Mining = {
	-- Pickaxe tiers gate ore (Ores[x].pick). power drives damage and success.
	-- durability = swings (active clicks cost ActiveDurPerClick); repairGold = gold per point (proposed)
	Pickaxes = {
		{ tier = 1, metal = "Copper", lvl = 1, power = 1, durability = 500, repairGold = 0.05 },
		{ tier = 2, metal = "Iron", lvl = 10, power = 2, durability = 800, repairGold = 0.08 },
		{ tier = 3, metal = "Steel", lvl = 20, power = 3, durability = 1200, repairGold = 0.12 },
		{ tier = 4, metal = "ColdIron", lvl = 35, power = 4, durability = 1600, repairGold = 0.2 },
		{ tier = 5, metal = "Mithral", lvl = 60, power = 6, durability = 2500, repairGold = 0.5 },
		{ tier = 6, metal = "Adamantine", lvl = 80, power = 8, durability = 4000, repairGold = 1 },
		-- the only magic-enhanced pickaxe so far: no recipe makes it (OPEN: enchanting)
		{ tier = 7, metal = "Runed", lvl = 90, power = 9, durability = 6000, repairGold = 2, magic = true, placeholder = true },
	},
	Range = 11, -- studs from the vein's surface to work it
	AutoMoveRange = 16, -- static: next vein must be this close to auto-continue
	Static = {
		SwingSeconds = 2.4, -- base swing interval
		SpeedPerPower = 0.07, -- interval / (1 + SpeedPerPower * (power - 1))
		BaseChance = 0.32, PerLevel = 0.011, PerPowerOver = 0.05, MinChance = 0.06, MaxChance = 0.85,
		Yield = { 3, 5 }, -- ores before the vein crumbles (per player)
		XPRatio = 1.0, -- xp per ore vs active (proposed)
		RespawnMult = 1.6, -- static veins regrow this much slower: with the slower swing this lands static near 50% of active xp/hour (proposed)
		MaxSessionMinutes = 15, -- the swing loop stops after this; one click resumes (Roblox idle kick is 20 min)
	},
	Active = {
		ClickInterval = 0.2, -- fastest accepted strike (s); faster is dropped
		HpMult = 3, -- vein hit points = Ores[x].hp x this
		WeakDamage = 0.6, -- x power
		SpotDamage = 3, -- x power x combo multiplier
		ComboStep = 0.18, ComboMax = 10, -- multiplier = 1 + ComboStep * min(combo, ComboMax)
		SpotRadius = 1.15, SpotShrinkPerCombo = 0.06, SpotShrinkPerTier = 0.06, SpotMinRadius = 0.45,
		SpotMoveSeconds = 2.6, SpotMoveFaster = 0.12, SpotMoveMin = 0.9, -- seconds a spot takes to drift
		SpotDrift = 1.4, -- studs a spot drifts while it waits
		Tolerance = 0.35, -- studs of slack on the spot hit test (lag)
		LagWindow = 0.35, -- s: a hit counts if it matches the spot anywhere in the last LagWindow
		Yield = { 3, 5 }, BonusRolls = 3, BonusChance = 0.3, -- extra rolls on break
		GemChance = 0.05, -- per bonus roll: an embedded gem from the cave's gem table
		DurPerClick = 0.25,
		IdleReset = 6, -- s without a strike: the minigame ends
	},
	-- Static veins give lower quality loot: no bonus rolls, no embedded gems.
	Respawn = { Crumble = 1.2 }, -- crumble animation time before the vein disappears
	VeinYieldGemTable = { -- gems that can come out embedded in an active vein, by cave zone
		[1] = {},
		[2] = { { "Amethyst", 3 }, { "Sapphire", 2 } },
		[3] = { { "Amethyst", 2 }, { "Sapphire", 2 }, { "Emerald", 2 }, { "Ruby", 1 }, { "Diamond", 0.5 } },
	},
	Hazard = { Obsidian = { dps = 2, radius = 60, label = "Volcanic heat" } }, -- (proposed)
}

-- Cave generation. Weights per depth zone (1 = entrance, 2 = middle, 3 = deep).
-- Common ores thin out deeper while cold iron and gold rise. Embedded nodes:
-- cold iron, gold and platinum can replace a vein inside another ore's cluster.
C.Caves = {
	ActiveShare = 0.5, -- share of veins that are active (minigame) veins (proposed)
	VeinsPerZone = { 9, 9, 8 },
	ClusterSize = { 2, 4 },
	Embedded = { { "ColdIron", 0.06 }, { "Gold", 0.05 }, { "Platinum", 0.015 } }, -- chance per vein in a cluster
	EmbeddedDepth = { 0.6, 1, 1.6 }, -- embedded chance x by zone
	Types = {
		General = {
			zones = {
				{ Coal = 4, Copper = 5, Iron = 3, Lead = 2 },
				{ Copper = 2, Iron = 4, Lead = 3, ColdIron = 1.5, Gold = 0.6 },
				{ Iron = 1.5, Lead = 1.5, ColdIron = 3, Gold = 1.5, Mithral = 0.6 },
			},
		},
		Iron = { zones = { { Iron = 8, Coal = 2 }, { Iron = 8, ColdIron = 1 }, { Iron = 6, ColdIron = 3, Gold = 1 } } },
		Copper = { zones = { { Copper = 8, Coal = 2 }, { Copper = 8, Iron = 1 }, { Copper = 6, Gold = 1, ColdIron = 1 } } },
		Lead = { zones = { { Lead = 8, Coal = 2 }, { Lead = 8, Iron = 1 }, { Lead = 6, ColdIron = 2 } } },
		Coal = { zones = { { Coal = 9, Copper = 1 }, { Coal = 8, Iron = 1 }, { Coal = 6, ColdIron = 1 } } },
		ColdIron = { zones = { { Iron = 6, Coal = 2 }, { Iron = 5, ColdIron = 4 }, { ColdIron = 6, Iron = 3, Gold = 1, Mithral = 0.5 } } },
		Gem = { zones = nil }, -- built per gem: one dedicated cave system each
		PlatinumGold = { zones = { { Gold = 5, Platinum = 1 }, { Gold = 4, Platinum = 3 }, { Platinum = 5, Gold = 3 } }, minLevel = 80 },
	},
	-- Mithral "rare veins and pockets worldwide; mostly in the deep cave system
	-- below Aster Eve" (Aster Eve is the continent): every cave's deep zone
	-- leads into the underworld, so it carries mithral pockets.
	UnderworldMithral = 0.6,
}

-- Where veins and caves are. anchor = a location marker in ElysiumMap.Locations.
-- live = placed in the world; studio = only in the Studio test gallery.
-- Anything marked proposed is a placement guess for the owner to move.
C.Sites = {
	{ id = "HearthholmDelve", name = "Hearthholm Delve", kind = "cave", cave = "General", anchor = "Hearthholm", offset = { 230, 0, -60 }, live = true, proposed = true },
	{ id = "AstorreDeeps", name = "The Astorre Deeps", kind = "cave", cave = "ColdIron", anchor = "Astorre City", offset = { 160, 0, 120 }, live = true,
		note = "Cold iron under Astorre, where the sealed dwarven halls lie" },
	{ id = "ColumIronCave", name = "Colum Iron Cave", kind = "cave", cave = "Iron", anchor = "The Colum Falls", offset = { -220, 0, 140 }, live = true, proposed = true },
	{ id = "ColumCopperCave", name = "Colum Copper Cave", kind = "cave", cave = "Copper", anchor = "Astorre City", offset = { -260, 0, -200 }, live = true, proposed = true },
	{ id = "LeadCave", name = "Lead Cave", kind = "cave", cave = "Lead", anchor = "Brewham", offset = { 200, 0, 160 }, live = true, proposed = true },
	{ id = "CoalCave", name = "Coal Cave", kind = "cave", cave = "Coal", anchor = "Axholm", offset = { 180, 0, -150 }, live = true, proposed = true },
	-- surface veins
	{ id = "ColumRidges", name = "Colum ridges", kind = "ridge", anchor = "The Colum Falls", radius = 450, count = 22, live = true,
		weights = { Copper = 5, Iron = 5, Coal = 2, Lead = 1.5 }, note = "Copper and iron are abundant near the Colum" },
	{ id = "AstorreRidges", name = "Astorre foothills", kind = "ridge", anchor = "Astorre City", radius = 420, count = 18, live = true,
		weights = { Copper = 4, Iron = 4, Coal = 3, Lead = 1 } },
	{ id = "AshenFellVolcanoes", name = "AshenFell volcanoes", kind = "ridge", anchor = "AshenFell", radius = 380, count = 14, live = true,
		weights = { Obsidian = 6, Coal = 1 }, hazard = "Obsidian", note = "The Colum's volcanic eastern face" },
	{ id = "ColumPeaks", name = "Colum peaks", kind = "peaks", region = { -3200, -11200, 3600, -5000 }, count = 6, live = true,
		weights = { Adamante = 1 }, note = "Highest peaks of the Colum, found by sampling terrain height" },
	{ id = "BelethWest", name = "Western Beleth", kind = "ridge", anchor = "Dalbry", offset = { -900, 0, 0 }, radius = 200, count = 4, live = true,
		weights = { GlacialObsidian = 1 }, proposed = true, note = "OPEN: exact westernmost point of Beleth" },
	-- dedicated systems whose places the world database does not give yet (OPEN):
	{ id = "AmethystCave", name = "Amethyst Cave", kind = "cave", cave = "Gem", gem = "Amethyst", studio = true },
	{ id = "SapphireCave", name = "Sapphire Cave", kind = "cave", cave = "Gem", gem = "Sapphire", studio = true },
	{ id = "EmeraldCave", name = "Emerald Cave", kind = "cave", cave = "Gem", gem = "Emerald", studio = true },
	{ id = "RubyCave", name = "Ruby Cave", kind = "cave", cave = "Gem", gem = "Ruby", studio = true },
	{ id = "DiamondCave", name = "Diamond Cave", kind = "cave", cave = "Gem", gem = "Diamond", studio = true },
	{ id = "PlatinumGoldCave", name = "Hidden Platinum-Gold Cave", kind = "cave", cave = "PlatinumGold", studio = true },
}
-- Studio only: a gallery by the spawn with one static and one active vein of every ore,
-- and doors to every cave (for testing).
C.Gallery = { anchorOffset = { 60, 0, 40 } }
C.CaveDepth = -260 -- floor of the first cavern (Workspace.FallenPartsDestroyHeight is -500)

-- Cave systems are carved into Terrain, one per cell of an underground grid
-- (the entrance on the surface takes you down a lift). All sizes in studs (proposed).
C.CaveGen = {
	Grid = { origin = { -4000, -8000 }, cell = 1000, perRow = 4 },
	MineTunnel = 40, -- timbered tunnel from the lift to the first cavern
	Shell = 12, -- rock thickness around every tunnel and cavern
	Cavern = { radius = { 26, 34 }, balls = { 5, 7 } },
	Tunnel = { radius = { 6.5, 8.5 }, length = { 70, 100 }, drop = { 18, 26 }, wiggle = 0.6, turn = 0.7 },
	Grotto = { radius = 14, length = 34, veins = 3 }, -- a side passage off caverns 2 and 3
	WallVeinShare = 0.35, -- clusters set into the walls instead of on the floor
	Stalactites = 10, Stalagmites = 6, Fungi = 10, Crystals = 7,
	Torches = { 4, 3, 1 }, -- per cavern, by zone
	Palettes = {
		{ { "Rock", 6 }, { "Slate", 3 }, { "Ground", 1 } },
		{ { "Rock", 5 }, { "Slate", 3 }, { "Basalt", 2 } },
		{ { "Basalt", 5 }, { "Rock", 3 }, { "Slate", 2 } },
	},
	Floors = { "Slate", "Rock", "Basalt" },
	Lava = { ColdIron = true, Coal = true, General = true, PlatinumGold = true },
	CrystalColor = { ColdIron = "#9fd8ff", Iron = "#ffb38a", Copper = "#7fe0b0", Lead = "#c9c2ff", Coal = "#ffcf7a", General = "#9fd8ff", PlatinumGold = "#ffe08a" },
	-- cave lighting on the client while underground
	Light = { Ambient = "#1c1916", Outdoor = "#1a1816", Brightness = 0, Exposure = 0.35, Haze = "#211d19", Density = 0.42 },
}

---------------------------------------------------------------------------
-- SMITHING
---------------------------------------------------------------------------
C.Smithing = {
	SmeltSeconds = 1.6, -- per bar (proposed)
	SmeltBatchMax = 28,
	IronResidueChance = 0.25, -- per iron bar smelted (proposed)
	Stations = {
		Furnace = { name = "Furnace", does = "smelt" },
		Anvil = { name = "Anvil", does = "forge" },
		Jeweller = { name = "Jeweller's Bench", does = "jewel" },
		GreatFurnace = { name = "Great Furnace", does = "smelt", tier = 2, note = "AshenFell, the forge-city among the Colum volcanoes" },
		CrimsonForge = { name = "Crimson Forge", does = "smelt", special = "CrimsonForge", note = "Vessina Sangrata, quenched in the River of Wine" },
		-- the Crafting skill's station (RecipeConfig); one per smithy, by the supplier (proposed)
		Workbench = { name = "Workbench", does = "craft" },
		-- OPEN: where the strong magical fire burns (Glacial Obsidian alloy)
	},
	-- Which cities get which stations (anchor = ElysiumMap.Locations marker).
	Smithies = {
		{ anchor = "Hearthholm", stations = { "Furnace", "Anvil", "Jeweller" } },
		{ anchor = "Auramvale", stations = { "Furnace", "Anvil", "Jeweller" } },
		{ anchor = "Astorre City", stations = { "Furnace", "Anvil", "Jeweller" } },
		{ anchor = "Vessina Sangrata", stations = { "Furnace", "Anvil", "Jeweller", "CrimsonForge" } },
		{ anchor = "Lumengard", stations = { "Furnace", "Anvil", "Jeweller" } },
		{ anchor = "Arrendell", stations = { "Furnace", "Anvil" } },
		{ anchor = "Siren's End", stations = { "Furnace", "Anvil", "Jeweller" } },
		{ anchor = "StormWall", stations = { "Furnace", "Anvil" } },
		{ anchor = "The City of Kairos", stations = { "Furnace", "Anvil", "Jeweller" } },
		{ anchor = "AshenFell", stations = { "Furnace", "Anvil", "GreatFurnace" } },
	},
	-- Smelting: ore -> bar. xp per bar (proposed)
	Smelt = {
		Copper = { inputs = { Ore_Copper = 1 }, lvl = 1, xp = 6 },
		Lead = { inputs = { Ore_Lead = 1 }, lvl = 10, xp = 10 },
		Iron = { inputs = { Ore_Iron = 1 }, lvl = 10, xp = 12, residue = true },
		Silver = { inputs = { Ore_Silver = 1 }, lvl = 20, xp = 14 },
		ColdIron = { inputs = { Ore_ColdIron = 1 }, lvl = 35, xp = 25 },
		Gold = { inputs = { Ore_Gold = 1 }, lvl = 40, xp = 28 },
		Platinum = { inputs = { Ore_Platinum = 1 }, lvl = 65, xp = 45 },
		Mithral = { inputs = { Ore_Mithral = 1 }, lvl = 75, xp = 55 },
		Adamante = { inputs = { Ore_Adamante = 1 }, lvl = 85, xp = 70 },
		-- alloys
		Steel = { inputs = { Bar_Iron = 1, Ore_Coal = 2 }, lvl = 25, xp = 18 },
		Electrum = { inputs = { Bar_Silver = 1, Bar_Gold = 1 }, lvl = 42, xp = 32 },
		CrimsonSteel = { inputs = { Bar_Steel = 1, IronResidue = 2 }, lvl = 55, xp = 40, station = "CrimsonForge" },
		Adamantine = { inputs = { Bar_Adamante = 1, Bar_Silver = 1, Bar_Electrum = 1 }, lvl = 88, xp = 90, station = "GreatFurnace" },
		GlacialObsidian = { inputs = { Ore_GlacialObsidian = 2 }, lvl = 95, xp = 140, station = "MagicalFire", disabled = true,
			note = "OPEN: second ingredient and where the magical fire is" },
	},
	BarValueMarkup = 1.15, -- bar guide value = inputs value x this (proposed)
	ProductValueMarkup = 1.25,

	-- Item types forged at the anvil or the jeweller's bench.
	--   bars, comps: inputs; out: how many made; hits: hammer beats (complexity)
	--   lvl: added to the material's smithing level; xpPerBar: smithing xp per bar used
	--   base: stats before material and grade
	Types = {
		Pickaxe = { name = "Pickaxe", station = "Anvil", bars = 2, comps = { WoodenHandle = 1 }, lvl = 2, hits = 5, kind = "tool", tool = "Pickaxe",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "Mithral", "Adamantine" }, base = { Weight = 4 } },
		Hammer = { name = "Smithing Hammer", station = "Anvil", bars = 1, comps = { WoodenHandle = 1 }, lvl = 1, hits = 4, kind = "tool", tool = "Hammer",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "Mithral", "Adamantine" }, base = { Weight = 2 } },
		Hatchet = { name = "Hatchet", station = "Anvil", bars = 1, comps = { WoodenHandle = 1 }, lvl = 3, hits = 4, kind = "tool", tool = "Hatchet",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "Mithral", "Adamantine" }, base = { Weight = 3 }, note = "Woodcutting is not built yet" },
		Dagger = { name = "Dagger", station = "Anvil", bars = 1, comps = { ClothWrap = 1 }, lvl = 0, hits = 4, kind = "weapon", weapon = "Dagger",
			metals = { "Copper", "Iron", "Silver", "Steel", "ColdIron", "Obsidian", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Damage = 8, Weight = 2 } },
		Sword = { name = "Sword", station = "Anvil", bars = 2, comps = { WoodenHandle = 1, LeatherStrap = 1 }, lvl = 4, hits = 7, kind = "weapon", weapon = "Sword",
			metals = { "Copper", "Iron", "Silver", "Steel", "ColdIron", "Obsidian", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Damage = 14, Weight = 5 } },
		Mace = { name = "Mace", station = "Anvil", bars = 2, comps = { WoodenHandle = 1 }, lvl = 3, hits = 6, kind = "weapon",
			metals = { "Copper", "Lead", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Damage = 13, Weight = 6 },
			note = "No mace fighting style yet: carried, not wielded" },
		Spear = { name = "Spear", station = "Anvil", bars = 1, comps = { WoodenShaft = 1 }, lvl = 2, hits = 5, kind = "weapon", weapon = "Spear",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "Obsidian", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Damage = 12, Weight = 7 } },
		Battleaxe = { name = "Battleaxe", station = "Anvil", bars = 3, comps = { WoodenShaft = 1 }, lvl = 6, hits = 8, kind = "weapon", weapon = "Greataxe",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Damage = 20, Weight = 12 } },
		Arrowheads = { name = "Arrowheads", station = "Anvil", bars = 1, comps = {}, lvl = 1, hits = 3, kind = "material", out = 15, stack = 100,
			metals = { "Copper", "Lead", "Iron", "Silver", "Steel", "ColdIron", "Obsidian", "Mithral", "Adamantine" }, base = { Damage = 3, Weight = 0.05 },
			note = "Archery is not built yet" },
		Helm = { name = "Helm", station = "Anvil", bars = 2, comps = { LeatherStrap = 1 }, lvl = 3, hits = 6, kind = "armor", slot = "Helmet",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Armor = 6, Poise = 3, Weight = 3 } },
		Cuirass = { name = "Cuirass", station = "Anvil", bars = 5, comps = { LeatherStrap = 2 }, lvl = 8, hits = 10, kind = "armor", slot = "Chest",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Armor = 16, Poise = 9, Weight = 12, Slow = 1 } },
		Gauntlets = { name = "Gauntlets", station = "Anvil", bars = 2, comps = { ClothWrap = 1 }, lvl = 2, hits = 5, kind = "armor", slot = "Gloves",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Armor = 4, Poise = 2, Weight = 2 } },
		Greaves = { name = "Greaves", station = "Anvil", bars = 3, comps = { LeatherStrap = 1 }, lvl = 5, hits = 7, kind = "armor", slot = "Pants",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Armor = 8, Poise = 5, Weight = 7, Slow = 0.5 } },
		Sabatons = { name = "Sabatons", station = "Anvil", bars = 2, comps = { LeatherStrap = 1 }, lvl = 2, hits = 5, kind = "armor", slot = "Boots",
			metals = { "Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine" }, base = { Armor = 4, Poise = 2, Weight = 2.5 } },
		Ring = { name = "Ring", station = "Jeweller", bars = 1, comps = {}, lvl = 0, hits = 4, kind = "ring", slot = "Ring", gems = true,
			metals = { "Copper", "Silver", "Gold", "Electrum", "Platinum", "Mithral", "Adamantine" }, base = { Ward = 1, Weight = 0.05 } },
		Amulet = { name = "Amulet", station = "Jeweller", bars = 1, comps = { LeatherStrap = 1 }, lvl = 3, hits = 5, kind = "accessory", slot = "Accessory", gems = true,
			metals = { "Silver", "Gold", "Electrum", "Platinum", "Mithral" }, base = { Ward = 2, Resolve = 1, Weight = 0.1 } },
		-- [ElysiumSkills] Hunting's tool: better metal, more parts, faster skinning, more rare parts (SkillConfig.Knives)
		SkinningKnife = { name = "Skinning Knife", station = "Anvil", bars = 1, comps = { LeatherStrap = 1 }, lvl = 1, hits = 4, kind = "tool", tool = "SkinningKnife",
			icon = "knife", metals = { "Copper", "Iron", "Steel", "ColdIron", "Obsidian", "Mithral", "Adamantine" }, base = { Weight = 0.6 },
			note = "Skins game for Hunting: better metal gives more parts, faster skinning and more rare parts." },
		Gem = { name = "Cut", station = "Jeweller", bars = 0, comps = {}, lvl = 0, hits = 3, kind = "material", cut = true, ungraded = true,
			metals = { "Amethyst", "Sapphire", "Emerald", "Ruby", "Diamond" } },
	},
	GemLevelExtra = 5, -- socketing a gem: recipe level = max(metal, gem) + this
	XPPerBar = 0.6, -- smithing xp = material smelt xp x bars x this x (1 + hits / 10) (proposed)
	-- Item stats = material properties x item type base x grade multiplier
	--   Damage   = base x (0.45 + Sharpness/100 + Hardness/250)
	--   Armor    = base x (0.35 + Hardness/90)
	--   Poise    = base x (0.5 + Weight/20)
	--   Ward     = base x (0.4 + MagicAffinity/40)
	--   Durability (items) = 200 x (0.3 + Durability/60)
	--   Weight   = base x (Weight / 9)
	-- (proposed)
	Grades = {
		-- colours are the design system's grade tokens (ElysiumUI.Grade); a grade
		-- is never shown by colour alone: it carries its word or its wedges
		Order = { "Poor", "Common", "Fine", "Superior", "Masterwork", "Mythic" },
		Poor = { mult = 0.85, min = 0, color = "#8F877D" },
		Common = { mult = 1.0, min = 35, color = "#E9E3D9" },
		Fine = { mult = 1.1, min = 60, color = "#7FB09A" },
		Superior = { mult = 1.25, min = 75, color = "#8FB0D6" },
		Masterwork = { mult = 1.4, min = 87, color = "#D9837B" },
		Mythic = { mult = 1.6, min = 95, color = "#C2A059" },
		-- grade roll = minigame score (0-100) + clamp((level - recipe level) * LevelBonus, 0, LevelBonusMax) + random(-Noise, Noise)
		-- (crafting framework) the level bonus is kept small: the minigame score is the main factor
		LevelBonus = 0.25, LevelBonusMax = 6, Noise = 4,
		-- Mythic needs a near-perfect run at a level at least the recipe's requirement + MythicLevelOverReq.
		-- (Before the crafting framework this was Smithing 80+: MythicMinLevel = 80.) (proposed)
		MythicMinScore = 92, MythicMinLevel = 0, MythicLevelOverReq = 0,
	},
	Minigame = {
		Heat = { Seconds = 5, BandWidth = 0.22, BandSpeed = 0.55, BandAmp = 0.28, Rise = 0.55, Fall = 0.38, Start = 0.15, Weight = 0.3 },
		Hammer = { Interval = 0.72, Lead = 1.0, Perfect = 0.07, Good = 0.16, MarkPerfect = 0.05, MarkGood = 0.11, Weight = 0.5 },
		Quench = { SweepSeconds = 1.5, Window = 0.08, GoodWindow = 0.2, Weight = 0.2 },
		JewelHammerOnly = true, -- jeweller: setting taps only (hammer phase)
		Slack = 0.6, -- s: the run may finish this much earlier than its length (clock drift)
		MaxSeconds = 60,
	},
}

---------------------------------------------------------------------------
-- MARKET (order book, cross-server) — name (proposed): "The Trade Ledger"
---------------------------------------------------------------------------
C.Market = {
	Name = "The Trade Ledger",
	Cities = { "Hearthholm", "Auramvale", "Astorre City", "Vessina Sangrata", "Lumengard", "Arrendell", "Siren's End", "StormWall", "The City of Kairos", "AshenFell" },
	Tax = 0.02, -- sale tax (gold sink)
	BuyLimitHours = 4,
	BuyLimits = { ore = 6000, bar = 6000, gem = 600, material = 4000, component = 2000, gear = 60 }, -- per item per window (proposed)
	PriceMin = 0.5, PriceMax = 2.0, -- order price must sit within guide x [min, max] (proposed)
	NpcBuyRatio = 0.3, -- NPC merchants buy at this x guide (price floor); they never sell rare materials
	MaxOrdersPerCharacter = 12,
	MaxOrdersPerBook = 400,
	MaxQuantity = 100000,
	HistoryDays = 30,
	GuideDays = 7, -- guide price = volume-weighted average of the last GuideDays with trades
	GuideStep = 0.25, -- a day's average may move the guide by at most this share per day (anti-spike)
	LogSize = 60, -- trades kept in a book's log (the full log also goes to ElysiumMarketLog_v1)
	OpKeepDays = 30, -- idempotency records kept this long
	LockSeconds = 10, -- MemoryStore lock lease per order book
	IndexSeconds = 3600 * 24 * 30, -- MemoryStore index entry lifetime
	StartingGold = 100, -- (proposed)
	Stores = { Books = "ElysiumMarketBooks_v1", Log = "ElysiumMarketLog_v1", Index = "ElysiumMarketIndex_v1", Locks = "ElysiumMarketLocks_v1" },
}

---------------------------------------------------------------------------
-- SOUNDS (OPEN: replace with uploaded assets; the built-in ones are stand-ins)
---------------------------------------------------------------------------
C.Sounds = {
	Pick = "rbxasset://sounds/action_jump_land.mp3",
	Spot = "rbxasset://sounds/impact_explosion_03.mp3",
	Crumble = "rbxasset://sounds/action_falling.ogg",
	Hammer = "rbxasset://sounds/action_jump_land.mp3",
	Quench = "rbxasset://sounds/impact_water.mp3",
	Coin = "rbxasset://sounds/volume_slider.ogg",
}

return C
]==========])
put("ReplicatedStorage.Craft.RhythmGame", "ModuleScript", 2420843737, [==========[
-- Elysium: Ringbearers — the Crafting skill's rhythm minigame (client)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "RhythmGame".
--
-- RhythmGame.play(opts) -> raw inputs (yields until the run ends)
--   opts = { parent = Frame, map = RhythmMap.build(...), itemId = string,
--            steps = { "Cut", "Stitch", ... }, reduceFlashing = bool, title = string }
-- Hit circles with closing approach rings; sliders (hold and follow the ball)
-- and spinners (hold and spin) at higher difficulty. Perfect / Great / Good /
-- Miss, a combo counter, a short procedural beat. The item assembles beside
-- the field as notes land: each hit adds a step.
-- Input: mouse / touch direct (Z and X also press at the cursor); gamepad: an
-- assisted cursor that leans toward the next note, A or R2 to press.
-- Only raw input goes back: the server scores the run (RhythmMap.score).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Craft = script.Parent
local RM = require(Craft:WaitForChild("RhythmMap"))
local R = require(Craft:WaitForChild("RecipeConfig"))
local ItemPreview = require(Craft:WaitForChild("ItemPreview"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local Rh = R.Rhythm

local G = {}

local JCOLOR = {
	-- verdicts step down the ink ramp; Perfect is not gold (gold waits for the grade)
	Perfect = UI.Color.Ink, Great = UI.Color.InkSoft,
	Good = UI.Color.InkFaint, Miss = UI.Color.Alarm,
}

local function playSound(id, speed, volume)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1
	s.Volume = volume or 0.4
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 3)
end

local function circle(parent, d, color, z)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(d, d)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z or 2
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = parent
	return f
end

function G.play(opts)
	local map = opts.map
	local p = map.params
	local reduce = opts.reduceFlashing == true
	local A = RM.ASPECT
	local player = Players.LocalPlayer

	-- layout: the playfield in the middle, the item assembling on the left
	local screen = Instance.new("Frame")
	screen.Name = "Rhythm"
	screen.Size = UDim2.fromScale(1, 1)
	screen.BackgroundColor3 = UI.Color.Bg
	screen.BackgroundTransparency = 0.25
	screen.BorderSizePixel = 0
	screen.ZIndex = 1
	screen.Parent = opts.parent

	local field = Instance.new("Frame")
	field.Name = "Field"
	field.AnchorPoint = Vector2.new(0.5, 0.5)
	field.Position = UDim2.fromScale(0.56, 0.52)
	field.Size = UDim2.fromScale(0.62, 0.72)
	field.BackgroundColor3 = UI.Color.Panel
	field.BackgroundTransparency = 0.2
	field.BorderSizePixel = 0
	field.ClipsDescendants = false
	field.Parent = screen
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = A
	ar.Parent = field
	UI.corner(field, 6)
	local glow = UI.stroke(field, UI.Color.Accent, 2, 0.6)

	local side = UI.panel({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.03, 0.52), Size = UDim2.fromScale(0.19, 0.5), Parent = screen })
	UI.text("Caption", opts.title or "Crafting", { Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 16), Parent = side })
	local preview = ItemPreview.viewport(side, { position = UDim2.fromOffset(0, 30), size = UDim2.new(1, 0, 1, -110) })
	preview:set(opts.itemId)
	preview:reveal(0)
	local stepLabel = UI.text("Subheading", "Ready", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -50), Size = UDim2.new(1, -28, 0, 26), Parent = side })
	local progBack = UI.bar(UI.Color.InkSoft, 8, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -20), Size = UDim2.new(1, -28, 0, 8), Parent = side })

	progBack.set(0)
	local comboLabel = UI.text("Title", "", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.25, 0, 0.97, 0), Size = UDim2.fromOffset(300, 50), Parent = screen })
	local accLabel = UI.text("Number", "100.00%", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.97, 0, 0.04, 0), Size = UDim2.fromOffset(200, 24), TextXAlignment = Enum.TextXAlignment.Right, Parent = screen })
	local hint = UI.text("Caption", UI.isGamepad() and "A or R2 to hit · hold through sliders · spin the stick on spinners"
		or (UI.isTouch() and "Tap as the ring meets the circle · hold and follow sliders · spin on spinners"
		or "Click (or Z / X) as the ring meets the circle · hold and follow sliders · spin on spinners"),
		{ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.56, 0, 0.06, 0), Size = UDim2.fromOffset(900, 16), TextXAlignment = Enum.TextXAlignment.Center, Parent = screen })
	local timeBar = UI.bar(UI.Color.InkFaint, 4, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.56, 0, 0.1, 0), Size = UDim2.new(0.62, 0, 0, 4), Parent = screen })

	-- cursor (gamepad / touch feedback)
	local cursor = circle(screen, 18, UI.Color.Ink, 20)
	cursor.BackgroundTransparency = 0.3
	cursor.Visible = UI.isGamepad()

	local function fieldPx() return field.AbsolutePosition, field.AbsoluteSize end
	local function toField(sx, sy)
		local pos, size = fieldPx()
		return (sx - pos.X) / math.max(1, size.Y), (sy - pos.Y) / math.max(1, size.Y)
	end
	local function toScreenScale(x, y) return UDim2.fromScale(x / A, y) end
	local function rpx() return field.AbsoluteSize.Y * map.radius * 2 end

	-- notes' UI, built just before they appear
	local ui = {}
	local judged = {}
	local state = {
		presses = {}, releases = {}, samples = {}, held = false, combo = 0, maxCombo = 0, points = 0, count = 0, hits = 0,
		gx = A / 2, gy = 0.5, lastSample = -1,
	}
	local t0 = os.clock()
	local function now() return os.clock() - t0 end

	local function particles(x, y, color, n)
		n = reduce and math.min(n, 3) or n
		for _ = 1, n do
			local d = circle(field, math.random(4, 9), color, 6)
			d.Position = toScreenScale(x, y)
			local a = math.random() * math.pi * 2
			local r = 0.04 + math.random() * 0.06
			UI.tween(d, 0.45, { Position = toScreenScale(x + math.cos(a) * r, y + math.sin(a) * r), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
			Debris:AddItem(d, 0.5)
		end
	end

	local function popText(x, y, text, color, size)
		local t = UI.text("Subheading", text, { AnchorPoint = Vector2.new(0.5, 0.5), Position = toScreenScale(x, y - 0.06), Size = UDim2.fromOffset(160, 26),
			TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = color, ZIndex = 8, Parent = field })
		if size then t.TextSize = size end
		UI.tween(t, 0.6, { Position = toScreenScale(x, y - 0.11), TextTransparency = 1 }, Enum.EasingStyle.Quad)
		Debris:AddItem(t, 0.65)
	end

	local function crack()
		-- a miss: a small crack on the work, never harsh
		local c = Instance.new("Frame")
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.Position = UDim2.fromScale(0.35 + math.random() * 0.3, 0.3 + math.random() * 0.3)
		c.Size = UDim2.new(0.25, 0, 0, 2)
		c.Rotation = math.random(-50, 50)
		c.BackgroundColor3 = UI.Color.Bg
		c.BackgroundTransparency = 0.2
		c.BorderSizePixel = 0
		c.ZIndex = 5
		c.Parent = preview.vp
		UI.tween(c, 1.2, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		Debris:AddItem(c, 1.3)
	end

	local function award(j, x, y)
		state.count += 1
		state.points += Rh.Points[j]
		if j == "Miss" then
			if state.combo >= 5 then popText(x, y, "combo lost", UI.Color.Muted) end
			state.combo = 0
			playSound(R.Sounds.Miss, 0.6, 0.18)
			crack()
		else
			state.combo += 1
			state.hits += 1
			state.maxCombo = math.max(state.maxCombo, state.combo)
			local step = R.Scale[math.min(#R.Scale, 1 + math.floor(state.combo / 4))]
			playSound(R.Sounds.Hit, 2 ^ (step / 12), 0.35)
			particles(x, y, JCOLOR[j], j == "Perfect" and 10 or 6)
			-- the item takes another step
			local steps = opts.steps or { "Shape", "Fit" }
			stepLabel.Text = steps[(state.hits - 1) % #steps + 1]
			preview:reveal(state.hits / math.max(1, #map.notes))
			progBack.set(state.hits / math.max(1, #map.notes))
			preview:pulse()
			for _, m in ipairs(Rh.Milestones) do
				if state.combo == m then
					popText(A / 2, 0.5, m .. " in a row", UI.Color.InkSoft, 28)
					playSound(R.Sounds.Reveal, 1.5, 0.4)
					if not reduce then
						local ring = circle(field, 10, UI.Color.Accent, 3)
						ring.BackgroundTransparency = 0.6
						ring.Position = UDim2.fromScale(0.5, 0.5)
						UI.tween(ring, 0.6, { Size = UDim2.fromOffset(field.AbsoluteSize.Y, field.AbsoluteSize.Y), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
						Debris:AddItem(ring, 0.7)
					end
				end
			end
		end
		popText(x, y, j, JCOLOR[j])
		comboLabel.Text = state.combo > 1 and (state.combo .. "×") or ""
		accLabel.Text = ("%.2f%%"):format(state.points / (Rh.Points.Perfect * math.max(1, state.count)) * 100)
		-- glow rises with the combo (held back with reduce flashing)
		local g = math.clamp(state.combo / 30, 0, 1)
		glow.Transparency = reduce and 0.6 or (0.6 - g * 0.5)
		glow.Thickness = reduce and 2 or (2 + g * 3)
	end

	local function judgePress(t, x, y)
		local hitR = map.radius * Rh.HitSlack
		for i, n in ipairs(map.notes) do
			if not judged[i] and (n.kind == "circle" or n.kind == "slider") and not (n.kind == "slider" and judged["h" .. i]) then
				local e = t - n.t
				if e > p.good then continue end
				if e < -p.good then break end
				if math.sqrt((x - n.x) ^ 2 + (y - n.y) ^ 2) <= hitR then
					local j = RM.judge(p, e)
					if n.kind == "circle" then
						judged[i] = j
						award(j, n.x, n.y)
						if ui[i] then ui[i].root:Destroy() ui[i] = nil end
					else
						judged["h" .. i] = j -- the slide decides the rest
						particles(n.x, n.y, JCOLOR[j], 4)
					end
					return
				end
			end
		end
	end

	local function press(sx, sy)
		local t = now()
		local x, y = toField(sx, sy)
		if #state.presses > 0 and t - state.presses[#state.presses][1] < Rh.MinClickGap then return end
		table.insert(state.presses, { t, x, y })
		state.held = true
		judgePress(t, x, y)
	end
	local function release()
		if not state.held then return end
		state.held = false
		table.insert(state.releases, now())
	end

	-- the pointer in screen pixels
	local inset = GuiService:GetGuiInset()
	local touchPos
	local function pointer()
		if UI.isGamepad() then
			local pos, size = fieldPx()
			return pos.X + state.gx * size.Y, pos.Y + state.gy * size.Y
		end
		if touchPos then return touchPos.X, touchPos.Y end
		local m = UserInputService:GetMouseLocation()
		return m.X, m.Y
	end

	-- input
	local conns = {}
	table.insert(conns, UserInputService.InputBegan:Connect(function(input)
		local ut = input.UserInputType
		if ut == Enum.UserInputType.MouseButton1 then
			local x, y = pointer()
			press(x, y)
		elseif ut == Enum.UserInputType.Touch then
			touchPos = Vector2.new(input.Position.X, input.Position.Y + inset.Y)
			press(touchPos.X, touchPos.Y)
		elseif input.KeyCode == Enum.KeyCode.Z or input.KeyCode == Enum.KeyCode.X then
			local x, y = pointer()
			press(x, y)
		end
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			touchPos = Vector2.new(input.Position.X, input.Position.Y + inset.Y)
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input)
		local ut = input.UserInputType
		if ut == Enum.UserInputType.MouseButton1 or ut == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Z or input.KeyCode == Enum.KeyCode.X then
			release()
		end
	end))
	ContextActionService:BindActionAtPriority("RhythmPad", function(_, st)
		if st == Enum.UserInputState.Begin then
			local x, y = pointer()
			press(x, y)
		elseif st == Enum.UserInputState.End then
			release()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 70, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2)
	-- the camera and character stay put while the field takes the mouse
	ContextActionService:BindActionAtPriority("RhythmBlock", function() return Enum.ContextActionResult.Sink end, false,
		Enum.ContextActionPriority.High.Value + 69, Enum.KeyCode.Space, Enum.KeyCode.ButtonB)

	-- the beat: kick on the beat, hat on the off-beat, snare on 2 and 4
	local beatIdx = 0
	local rng = Random.new(map.seed + 7)
	local fills = {}
	for b = 0, 200 do fills[b] = rng:NextNumber() < 0.18 end

	local done = false
	local finished = Instance.new("BindableEvent")
	local function build(i, n)
		local root = Instance.new("Frame")
		root.BackgroundTransparency = 1
		root.Size = UDim2.fromScale(1, 1)
		root.ZIndex = 2
		root.Parent = field
		local e = { root = root }
		local d = rpx()
		if n.kind == "spinner" then
			local big = circle(root, field.AbsoluteSize.Y * 0.7, UI.Color.Panel2, 2)
			big.Position = UDim2.fromScale(0.5, 0.5)
			big.BackgroundTransparency = 0.3
			UI.stroke(big, UI.Color.Accent, 3, 0.2)
			local meter = circle(root, 10, UI.Color.Accent, 3)
			meter.Position = UDim2.fromScale(0.5, 0.5)
			meter.BackgroundTransparency = 0.4
			local lab = UI.text("Heading", "Spin", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(200, 30),
				TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = root })
			e.big, e.meter, e.label = big, meter, lab
			e.spin, e.lastA = 0, nil
		else
			if n.kind == "slider" then
				-- the path as a row of beads, and the ball to follow
				local pts = {}
				local steps = 18
				for s = 0, steps do
					local bx, by = RM.ballAt(n, n.t + (n.t2 - n.t) * s / steps)
					local bead = circle(root, d * 0.75, UI.Color.Panel2, 2)
					bead.Position = toScreenScale(bx, by)
					bead.BackgroundTransparency = 0.25
					table.insert(pts, bead)
				end
				local tail = circle(root, d * 0.8, UI.Color.Line, 2)
				local ex, ey = RM.ballAt(n, n.t2)
				tail.Position = toScreenScale(ex, ey)
				e.ball = circle(root, d * 0.9, UI.Color.AccentHi, 5)
				e.ball.Visible = false
				e.follow = circle(root, d * Rh.FollowRadius, UI.Color.Accent, 4)
				e.follow.BackgroundTransparency = 1
				UI.stroke(e.follow, UI.Color.Accent, 2, 0.4)
				e.follow.Visible = false
			end
			local head = circle(root, d, UI.Color.Accent, 3)
			head.Position = toScreenScale(n.x, n.y)
			UI.stroke(head, UI.Color.Ink, 2, 0)
			local num = UI.text("Number", tostring(((i - 1) % 9) + 1), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.Bg, ZIndex = 4, Parent = head })
			num.TextSize = math.max(12, d * 0.45)
			local ring = circle(root, d * 3, UI.Color.Accent, 3)
			ring.BackgroundTransparency = 1
			ring.Position = toScreenScale(n.x, n.y)
			UI.stroke(ring, UI.Color.AccentHi, 3, 0)
			e.head, e.ring = head, ring
		end
		ui[i] = e
		return e
	end

	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if done then return end
		local t = now()
		-- beat track
		while Rh.LeadIn + beatIdx * map.beat * 0.5 <= t + 0.02 do
			local half = beatIdx % 2 == 1
			local bar = beatIdx % 8
			if not half then
				playSound(R.Sounds.Kick, 1.1, 0.22)
				if bar == 2 or bar == 6 then playSound(R.Sounds.Snare, 1.6, 0.08) end
			else
				playSound(R.Sounds.Hat, 1.8, 0.07)
				if fills[math.floor(beatIdx / 2) % 200] then playSound(R.Sounds.Kick, 1.25, 0.12) end
			end
			beatIdx += 1
		end
		timeBar.set(math.clamp(1 - t / map.length, 0, 1))
		-- gamepad assisted cursor: the stick moves it, and it leans toward the next note
		if UI.isGamepad() then
			cursor.Visible = true
			local stick = Vector2.zero
			for _, st in ipairs(UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)) do
				if st.KeyCode == Enum.KeyCode.Thumbstick1 then stick = Vector2.new(st.Position.X, -st.Position.Y) end
			end
			local spinning
			for i, n in ipairs(map.notes) do
				if n.kind == "spinner" and t >= n.t and t <= n.t2 and not judged[i] then spinning = n break end
			end
			if spinning and stick.Magnitude > 0.4 then
				-- spinners: the stick's direction is the cursor around the centre
				local u = stick.Unit
				state.gx, state.gy = A / 2 + u.X * 0.25, 0.5 + u.Y * 0.25
			else
				if stick.Magnitude > 0.15 then
					state.gx = math.clamp(state.gx + stick.X * dt * 1.4, 0, A)
					state.gy = math.clamp(state.gy + stick.Y * dt * 1.4, 0, 1)
				end
				local target
				for i, n in ipairs(map.notes) do
					if not judged[i] and n.kind ~= "spinner" then
						if n.kind == "slider" and judged["h" .. i] and t <= n.t2 then
							target = { RM.ballAt(n, t) }
						elseif not judged["h" .. i] and n.t - t < p.approach + 0.2 then
							target = { n.x, n.y }
						end
						if target then break end
					end
				end
				if target then
					local k = math.min(1, dt * 7)
					state.gx += (target[1] - state.gx) * k
					state.gy += (target[2] - state.gy) * k
				end
			end
			local pos, size = fieldPx()
			cursor.Position = UDim2.fromOffset(pos.X + state.gx * size.Y, pos.Y + state.gy * size.Y)
		else
			cursor.Visible = false
		end
		-- samples while a slider or spinner is live and the button is held
		local live = false
		for _, n in ipairs(map.notes) do
			if n.kind ~= "circle" and t >= n.t - 0.05 and t <= n.t2 then live = true break end
			if n.t > t + 1 then break end
		end
		if live and state.held and t - state.lastSample >= 1 / RM.SAMPLE_RATE then
			local sx, sy = pointer()
			local x, y = toField(sx, sy)
			table.insert(state.samples, { t, x, y })
			state.lastSample = t
		end
		-- notes
		for i, n in ipairs(map.notes) do
			if judged[i] then continue end
			local appear = n.t - p.approach
			if t < appear then break end
			local e = ui[i] or build(i, n)
			local endT = (n.kind == "circle") and (n.t + p.good) or n.t2
			if n.kind == "spinner" then
				if t >= n.t then
					if state.held then
						local sx, sy = pointer()
						local x, y = toField(sx, sy)
						local a = math.atan2(y - 0.5, x - A / 2)
						if e.lastA then
							local da = a - e.lastA
							if da > math.pi then da -= 2 * math.pi elseif da < -math.pi then da += 2 * math.pi end
							e.spin += math.abs(da)
							if math.abs(da) > 0.05 and math.random() < 0.2 then playSound(R.Sounds.Spin, 1 + e.spin / 30, 0.12) end
						end
						e.lastA = a
					else
						e.lastA = nil
					end
					local need = p.spinRate * (n.t2 - n.t) * 2 * math.pi
					local f = math.clamp(e.spin / need, 0, 1)
					local s = field.AbsoluteSize.Y * 0.7 * f
					e.meter.Size = UDim2.fromOffset(s, s)
					e.big.Rotation = math.deg(e.spin)
					e.label.Text = f >= 1 and "Clear" or "Spin"
				end
				if t > endT then
					local ratio = e.spin / (2 * math.pi) / math.max(0.5, p.spinRate * (n.t2 - n.t))
					local j = ratio >= 1 and "Perfect" or (ratio >= 0.75 and "Great" or (ratio >= 0.5 and "Good" or "Miss"))
					judged[i] = j
					award(j, A / 2, 0.5)
					e.root:Destroy()
					ui[i] = nil
				end
			else
				-- approach ring closes onto the circle
				if e.ring then
					local k = math.clamp((n.t - t) / p.approach, 0, 1)
					local d = rpx()
					e.ring.Size = UDim2.fromOffset(d * (1 + 2 * k), d * (1 + 2 * k))
					e.ring.Visible = t < n.t + 0.05
					local fade = math.clamp((t - appear) / 0.2, 0, 1)
					e.head.BackgroundTransparency = 1 - fade
				end
				if n.kind == "slider" and t >= n.t then
					local bx, by = RM.ballAt(n, t)
					e.ball.Visible = true
					e.ball.Position = toScreenScale(bx, by)
					e.follow.Visible = state.held
					e.follow.Position = e.ball.Position
					if e.head then e.head.Visible = false end
				end
				if t > endT then
					if n.kind == "circle" then
						judged[i] = "Miss"
						award("Miss", n.x, n.y)
					else
						-- the slide: same rule the server uses
						local head = judged["h" .. i] or "Miss"
						local expect = math.max(1, math.floor((n.t2 - n.t) * RM.EXPECT_RATE))
						local inside = 0
						for _, s in ipairs(state.samples) do
							if s[1] >= n.t and s[1] <= n.t2 then
								local bx, by = RM.ballAt(n, s[1])
								if math.sqrt((s[2] - bx) ^ 2 + (s[3] - by) ^ 2) <= map.radius * Rh.FollowRadius then inside += 1 end
							end
						end
						local follow = math.min(1, inside / expect)
						local j
						if head == "Miss" then j = follow >= Rh.FollowGreat and "Good" or "Miss"
						elseif follow >= Rh.FollowGreat then j = head
						elseif follow >= Rh.FollowGood then j = RM.Down[head]
						else j = "Miss" end
						judged[i] = j
						local ex, ey = RM.ballAt(n, n.t2)
						award(j, ex, ey)
					end
					e.root:Destroy()
					ui[i] = nil
				end
			end
		end
		if t > map.length + 0.25 then
			done = true
			finished:Fire()
		end
	end)

	finished.Event:Wait()
	conn:Disconnect()
	for _, c in ipairs(conns) do c:Disconnect() end
	ContextActionService:UnbindAction("RhythmPad")
	ContextActionService:UnbindAction("RhythmBlock")
	if state.held then table.insert(state.releases, now()) end
	preview:reveal(1)
	task.delay(0.3, function()
		preview:destroy()
		screen:Destroy()
	end)
	return {
		presses = state.presses, releases = state.releases, samples = state.samples,
	}, { maxCombo = state.maxCombo, accuracy = state.points / (Rh.Points.Perfect * math.max(1, #map.notes)) }
end

return G
]==========])
put("StarterPlayer.StarterPlayerScripts.CraftBookClient", "LocalScript", 488233432, [==========[
-- Elysium: Ringbearers — the shared crafting interface: recipe book, single and bulk craft (client)
-- Put this LocalScript in StarterPlayerScripts, named "CraftBookClient".
--
-- Opens at any crafting station (workbench, furnace, anvil, jeweller's bench,
-- Great Furnace, Crimson Forge):
--   LEFT    recipe book: skill tabs, categories, search, filters (Craftable now /
--           Missing materials / All known); undiscovered recipes as "???" with a hint
--   CENTER  live 3D preview (drag or right stick to rotate) and the grade range
--           your level can reach, single craft and bulk odds
--   RIGHT   materials (have / need, red when missing), level, xp, quantity,
--           SINGLE CRAFT and BULK CRAFT
--   BOTTOM  the bulk queue: current item, remaining, cancel, resume
-- Also: "new recipe" toasts, the AFK warning, a small queue tracker while the
-- book is closed, NPC teacher dialogue, the end screen and the grade reveal.
-- Mouse, touch and gamepad. Renders only: the server decides everything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Craft = ReplicatedStorage:WaitForChild("Craft")
local D = require(Craft:WaitForChild("CraftData"))
local C = D.C
local Recipes = require(Craft:WaitForChild("Recipes"))
local R = Recipes.R
local RM = require(Craft:WaitForChild("RhythmMap"))
local RhythmGame = require(Craft:WaitForChild("RhythmGame"))
local ItemPreview = require(Craft:WaitForChild("ItemPreview"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local craftEvent = ReplicatedStorage:WaitForChild("CraftEvent")
local craftRemote = ReplicatedStorage:WaitForChild("CraftRemote")

local G = C.Smithing.Grades
local root = UI.screen("CraftBook", 13)
if UI.Settings.ReduceFlashing == nil then UI.Settings.ReduceFlashing = R.ReduceFlashingDefault end

---------------------------------------------------------------------------
-- Inventory mirror and helpers
---------------------------------------------------------------------------
local inv = { bag = {}, bar = {} }
local onInventory -- set once the book is built
ReplicatedStorage:WaitForChild("InventoryRemote").OnClientEvent:Connect(function(kind, data)
	if kind == "Sync" and type(data) == "table" then
		inv = data
		if onInventory then onInventory() end
	end
end)
local function have(id)
	local n = 0
	for _, list in ipairs({ inv.bag or {}, inv.bar or {} }) do
		for _, s in ipairs(list) do
			if type(s) == "table" and s.id == id then n += s.count end
		end
	end
	return n
end
local function level(skill) return D.levelForXp(player:GetAttribute(skill .. "XP") or 0) end
local function def(id) return ITEMS.Items[id] end
local function gradeColor(g) return g and G[g] and Color3.fromHex(G[g].color) or UI.Color.Ink end

local function sound(id, speed, vol)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1
	s.Volume = vol or 0.5
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 4)
end

local function clear(f)
	for _, c in ipairs(f:GetChildren()) do
		if not (c:IsA("UIListLayout") or c:IsA("UIPadding") or c:IsA("UIGridLayout")) then c:Destroy() end
	end
end

---------------------------------------------------------------------------
-- Toasts (recipe learned, AFK warning, results)
---------------------------------------------------------------------------
-- They go to the shared toast stack on the right edge (ElysiumUI.toast).
local function toast(title, body, color, seconds)
	UI.toast("Crafting", title, body, color == UI.Color.Danger and "warn" or nil, seconds)
end

---------------------------------------------------------------------------
-- State from the server
---------------------------------------------------------------------------
local book = { known = {}, new = {}, flags = {} }
local boxes = {}
local queue = nil
local station = { part = nil, kind = nil }
local function fetch()
	local ok, st = craftRemote:InvokeServer("BookState")
	if ok and type(st) == "table" then
		book = st.book or book
		boxes = st.boxes or {}
		queue = st.queue
	end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local W, H = 1500, 860
local win = UI.panel({ Name = "RecipeBook", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Visible = false, Parent = root })
UI.padding(win, 16, 20)
local title = UI.text("Title", "Workbench", { Size = UDim2.new(0, 520, 0, 44), Parent = win })
local sub = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(0, 520, 0, 16), Parent = win })
local closeBtn = UI.button("Close", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(110, 34), Parent = win })
local flashBtn = UI.button("", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -120, 0, 0), Size = UDim2.fromOffset(210, 34), Parent = win })
local tabs = UI.new("Frame", { Position = UDim2.fromOffset(540, 6), Size = UDim2.fromOffset(420, 34), BackgroundTransparency = 1, Parent = win })
UI.list(tabs, 6, Enum.FillDirection.Horizontal)

local TOP, BOTTOM = 74, 104
local left = UI.new("Frame", { Position = UDim2.fromOffset(0, TOP), Size = UDim2.new(0, 380, 1, -(TOP + BOTTOM)), BackgroundTransparency = 1, Parent = win })
local center = UI.new("Frame", { Position = UDim2.fromOffset(396, TOP), Size = UDim2.new(0, 560, 1, -(TOP + BOTTOM)), BackgroundColor3 = UI.Color.Panel2, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = win })
UI.corner(center)
local right = UI.new("Frame", { Position = UDim2.fromOffset(972, TOP), Size = UDim2.new(1, -972, 1, -(TOP + BOTTOM)), BackgroundTransparency = 1, Parent = win })
local bottom = UI.panel({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, BOTTOM - 14), Parent = win }, { raised = true })

-- LEFT: search, filters, list
local search = UI.new("TextBox", {
	Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, Text = "", PlaceholderText = "Search recipes…",
	PlaceholderColor3 = UI.Color.Muted, TextColor3 = UI.Color.Ink, FontFace = UI.Font.Body, TextSize = 15, ClearTextOnFocus = false,
	TextXAlignment = Enum.TextXAlignment.Left, Parent = left,
})
UI.corner(search)
UI.padding(search, 0, 10)
local filters = UI.new("Frame", { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = left })
UI.list(filters, 4, Enum.FillDirection.Horizontal)
local listFrame = UI.new("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 78), Size = UDim2.new(1, 0, 1, -78), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 5, ScrollBarImageColor3 = UI.Color.LineHi, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
	Selectable = false, Parent = left,
})
UI.list(listFrame, 3)

-- CENTER: preview, name, stats, grade range
local preview = ItemPreview.viewport(center, { position = UDim2.fromOffset(0, 0), size = UDim2.new(1, 0, 0, 380) })
local itemName = UI.text("Heading", "", { Position = UDim2.fromOffset(18, 384), Size = UDim2.new(1, -36, 0, 34), TextWrapped = true, Parent = center })
local itemCaption = UI.text("Caption", "", { Position = UDim2.fromOffset(18, 418), Size = UDim2.new(1, -36, 0, 16), Parent = center })
local itemStats = UI.text("Small", "", { Position = UDim2.fromOffset(18, 440), Size = UDim2.new(1, -36, 0, 40), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = center })
UI.text("Caption", "Grade range at your level", { Position = UDim2.fromOffset(18, 488), Size = UDim2.new(1, -36, 0, 16), Parent = center })
local gradeSingle = UI.text("Small", "", { Position = UDim2.fromOffset(18, 508), Size = UDim2.new(1, -36, 0, 20), Parent = center })
local oddsBar = UI.new("Frame", { Position = UDim2.fromOffset(18, 536), Size = UDim2.new(1, -36, 0, 16), BackgroundColor3 = UI.Color.Black, BorderSizePixel = 0, ClipsDescendants = true, Parent = center })
UI.list(oddsBar, 0, Enum.FillDirection.Horizontal)
local oddsText = UI.text("Caption", "", { Position = UDim2.fromOffset(18, 556), Size = UDim2.new(1, -36, 0, 30), TextWrapped = true, Parent = center })
local rotateHint = UI.text("Caption", "Drag to rotate", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(200, 14), TextXAlignment = Enum.TextXAlignment.Right, Parent = center })

-- RIGHT: materials, info, quantity, buttons
local matsTitle = UI.text("Caption", "Materials", { Size = UDim2.new(1, 0, 0, 16), Parent = right })
local matsList = UI.new("Frame", { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 1, Parent = right })
UI.list(matsList, 4)
local info = UI.text("Small", "", { Position = UDim2.fromOffset(0, 230), Size = UDim2.new(1, 0, 0, 96), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = right })
local gemRow = UI.new("Frame", { Position = UDim2.fromOffset(0, 330), Size = UDim2.new(1, 0, 0, 70), BackgroundTransparency = 1, Parent = right })
local qtyRow = UI.new("Frame", { Position = UDim2.fromOffset(0, 410), Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Parent = right })
local qtyMinus = UI.button("–", nil, { Size = UDim2.fromOffset(44, 36), Parent = qtyRow })
local qtyBox = UI.new("TextBox", { Position = UDim2.fromOffset(50, 0), Size = UDim2.fromOffset(90, 36), BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, Text = "1",
	TextColor3 = UI.Color.Ink, FontFace = UI.Font.LabelBold, TextSize = 18, ClearTextOnFocus = true, Parent = qtyRow })
UI.corner(qtyBox)
local qtyPlus = UI.button("+", nil, { Position = UDim2.fromOffset(146, 0), Size = UDim2.fromOffset(44, 36), Parent = qtyRow })
local qtyMax = UI.button("Max", nil, { Position = UDim2.fromOffset(196, 0), Size = UDim2.fromOffset(80, 36), Parent = qtyRow })
local qtyNote = UI.text("Caption", "", { Position = UDim2.fromOffset(286, 10), Size = UDim2.new(1, -286, 0, 16), Parent = qtyRow })
local singleBtn = UI.button("Single craft", nil, { Position = UDim2.fromOffset(0, 470), Size = UDim2.new(0.5, -6, 0, 52), Parent = right }, "primary")
local bulkBtn = UI.button("Bulk craft", nil, { Position = UDim2.new(0.5, 6, 0, 470), Size = UDim2.new(0.5, -6, 0, 52), Parent = right }, "primary")
local actionNote = UI.text("Small", "", { Position = UDim2.fromOffset(0, 530), Size = UDim2.new(1, 0, 0, 40), TextWrapped = true, TextColor3 = UI.Color.Danger, Parent = right })
local boxBtn = UI.button("Collection box", nil, { Position = UDim2.fromOffset(0, 580), Size = UDim2.new(1, 0, 0, 36), Visible = false, Parent = right })

-- BOTTOM: the bulk queue
local qTitle = UI.text("Subheading", "No bulk craft running", { Position = UDim2.fromOffset(16, 10), Size = UDim2.new(0.5, 0, 0, 26), Parent = bottom })
local qInfo = UI.text("Caption", "Pick a recipe, a quantity and press Bulk craft. It runs while you play.", { Position = UDim2.fromOffset(16, 40), Size = UDim2.new(0.6, 0, 0, 16), Parent = bottom })
local qBar = UI.bar(UI.Color.InkSoft, 10, { Position = UDim2.fromOffset(16, 64), Size = UDim2.new(0.6, 0, 0, 10), Parent = bottom })
local qCancel = UI.button("Cancel", nil, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(130, 40), Parent = bottom })
local qResume = UI.button("Resume queue", nil, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -156, 0.5, 0), Size = UDim2.fromOffset(170, 40), Parent = bottom }, "primary")

-- the small tracker while the book is closed
local tracker = UI.panel({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -170), Size = UDim2.fromOffset(330, 74), Visible = false, Parent = root })
local tTitle = UI.text("Label", "", { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 18), TextColor3 = UI.Color.Ink, TextTruncate = Enum.TextTruncate.AtEnd, Parent = tracker })
local tInfo = UI.text("Caption", "", { Position = UDim2.fromOffset(12, 28), Size = UDim2.new(1, -24, 0, 14), Parent = tracker })
local tBar = UI.bar(UI.Color.InkSoft, 6, { Position = UDim2.fromOffset(12, 52), Size = UDim2.new(1, -24, 0, 6), Parent = tracker })
local tResume = UI.button("Resume queue", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(130, 26), Visible = false, Parent = tracker }, "primary")
-- progress bars are set directly (the shared bar's chip and tweens are for health and lag behind here)
local function setBar(b, f)
	f = math.clamp(f, 0, 1)
	b.fill.Size = UDim2.fromScale(f, 1)
	local ghost = b.frame:FindFirstChild("Ghost")
	if ghost then ghost.Size = UDim2.fromScale(f, 1) end
	local chip = b.frame:FindFirstChild("Chip")
	if chip then chip.Size = UDim2.fromScale(f, 1) end
end

---------------------------------------------------------------------------
-- Book contents
---------------------------------------------------------------------------
local sel = { skill = "Crafting", recipe = nil, gem = nil, qty = 1, filter = "all", query = "" }
local FILTERS = { { "craftable", "Craftable now" }, { "missing", "Missing materials" }, { "all", "All known" } }
local filterBtns = {}

local function stationOk(rec) return station.kind ~= nil and table.find(rec.stations, station.kind) ~= nil end
local function maxCraftable(rec, gem)
	local n = math.huge
	for id, need in pairs(Recipes.inputs(rec, gem)) do n = math.min(n, math.floor(have(id) / need)) end
	return n == math.huge and 0 or n
end
local function statsText(d)
	if not d then return "" end
	local parts = {}
	local stats = d.stats or (d.craft and d.craft.item) or {}
	for _, k in ipairs({ "Damage", "Armor", "Poise", "Ward", "Health", "Resolve", "Speed", "Durability", "Magic" }) do
		if stats[k] then table.insert(parts, ("%s %s"):format(k == "Armor" and "Armour" or k, tostring(stats[k]))) end
	end
	if d.use and d.use.heal then table.insert(parts, "Heals " .. d.use.heal) end
	if d.capacity then table.insert(parts, "+" .. d.capacity .. " carry") end
	return table.concat(parts, " · ")
end

local showRecipe -- below

local function rowButton(text, rightText, color, onClick, badge, locked)
	local b = UI.new("TextButton", { AutoButtonColor = false, Size = UDim2.new(1, -8, 0, 38), BackgroundColor3 = UI.Color.Panel2,
		BackgroundTransparency = 0.35, BorderSizePixel = 0, Text = "", Selectable = true, Parent = listFrame })
	UI.corner(b)
	local s = UI.stroke(b, UI.Color.Line, 1, 0.3)
	UI.text("Body", text, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -110, 1, 0), TextColor3 = color or UI.Color.Ink,
		TextTruncate = Enum.TextTruncate.AtEnd, FontFace = locked and UI.Font.BodyItalic or UI.Font.Body, Parent = b })
	UI.text("Caption", rightText or "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.fromOffset(90, 38),
		TextXAlignment = Enum.TextXAlignment.Right, Parent = b })
	if badge then
		local nb = UI.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -150, 0.5, 0), Size = UDim2.fromOffset(40, 18), BackgroundColor3 = UI.Color.Accent, BorderSizePixel = 0, Parent = b })
		UI.corner(nb, 9)
		UI.text("Caption", "New", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.Bg, Parent = nb })
	end
	b.MouseEnter:Connect(function() s.Color = UI.Color.LineHi end)
	b.MouseLeave:Connect(function() s.Color = UI.Color.Line end)
	b.SelectionGained:Connect(function() s.Color = UI.Color.Accent end)
	b.SelectionLost:Connect(function() s.Color = UI.Color.Line end)
	if onClick then b.Activated:Connect(onClick) end
	return b, s
end

local function header(text)
	UI.text("Caption", text, { Size = UDim2.new(1, 0, 0, 24), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = listFrame })
end

local rowsByRecipe = {}
local function buildList()
	clear(listFrame)
	rowsByRecipe = {}
	local q = string.lower(sel.query)
	local order = sel.skill == "Crafting" and R.CraftingCategoryOrder or R.SmithingCategoryOrder
	local cats = {}
	for _, rec in ipairs(Recipes.forSkill(sel.skill)) do
		cats[rec.category] = cats[rec.category] or {}
		table.insert(cats[rec.category], rec)
	end
	local lvl = level(sel.skill)
	local firstRow
	for _, cat in ipairs(order) do
		local recs = cats[cat]
		if recs then
			local shown = {}
			for _, rec in ipairs(recs) do
				local known = book.known[rec.id] == true
				local name = Recipes.itemName(Recipes.previewId(rec))
				local match = q == "" or (known and string.find(string.lower(name), q, 1, true) ~= nil)
				local can = known and maxCraftable(rec) > 0
				local pass = match and ((sel.filter == "all") or (sel.filter == "craftable" and can and lvl >= rec.levelReq) or (sel.filter == "missing" and known and not can))
				if pass and (known or (sel.filter == "all" and q == "")) then table.insert(shown, { rec = rec, known = known, name = name, can = can }) end
			end
			if #shown > 0 then
				header(cat)
				for _, e in ipairs(shown) do
					local b
					if e.known then
						local color = (lvl < e.rec.levelReq) and UI.Color.Muted or (e.can and UI.Color.Ink or UI.Color.InkSoft)
						b = rowButton(e.name .. (e.rec.outputQty > 1 and (" ×" .. e.rec.outputQty) or ""), "lvl " .. e.rec.levelReq, color,
							function() showRecipe(e.rec) end, book.new[e.rec.id] == true)
					else
						-- undiscovered: a silhouette and a one-line hint of where it comes from
						b = rowButton("??? · " .. Recipes.hint(e.rec), "lvl " .. e.rec.levelReq, UI.Color.Muted, function() showRecipe(e.rec) end, false, true)
					end
					rowsByRecipe[e.rec.id] = b
					firstRow = firstRow or b
				end
			end
		end
	end
	if not firstRow then
		UI.text("Small", sel.filter == "craftable" and "Nothing you can make right now." or "No recipes match.", { Size = UDim2.new(1, 0, 0, 30), TextColor3 = UI.Color.Muted, Parent = listFrame })
	end
	return firstRow
end

local function setFilter(f)
	sel.filter = f
	for id, b in pairs(filterBtns) do b.Label.TextColor3 = id == f and UI.Color.Ink or UI.Color.InkSoft end
	buildList()
end
for i, f in ipairs(FILTERS) do
	local b = UI.button(f[2], function() setFilter(f[1]) end, { Size = UDim2.fromOffset(i == 3 and 104 or 132, 28), LayoutOrder = i, Parent = filters })
	filterBtns[f[1]] = b
end
search:GetPropertyChangedSignal("Text"):Connect(function()
	sel.query = search.Text
	buildList()
end)

local function setOdds(rec, gem)
	clear(oddsBar)
	if not rec.graded then
		gradeSingle.Text = "Not graded: every craft makes the same " .. Recipes.itemName(rec.outputItem):lower() .. "." .. (rec.bulkOnly and " Made in bulk, no minigame." or "")
		oddsText.Text = ""
		return
	end
	local lvl = level(rec.skill)
	local lo, hi = Recipes.gradeRange(rec, lvl, gem)
	if rec.bulkOnly then
		gradeSingle.Text = "Made in bulk, no minigame: each item rolls a grade from the odds below."
	else
		gradeSingle.Text = ("Single craft: <font color='#%s'>%s</font> to <font color='#%s'>%s</font>, by your minigame score"):format(
			gradeColor(lo):ToHex(), lo, gradeColor(hi):ToHex(), hi)
	end
	local odds = Recipes.bulkOdds(rec, lvl, gem)
	local parts = {}
	for i, g in ipairs(G.Order) do
		local p = odds[g] or 0
		if p > 0.0005 then
			UI.new("Frame", { Size = UDim2.fromScale(p, 1), BackgroundColor3 = gradeColor(g), BorderSizePixel = 0, LayoutOrder = i, Parent = oddsBar })
			table.insert(parts, ("%s %d%%"):format(g, math.floor(p * 100 + 0.5)))
		end
	end
	oddsText.Text = "Bulk: " .. table.concat(parts, " · ") .. (rec.bulkOnly and "" or " · Mythic only from single craft")
end

local qtyMaxN = 1
local function setQty(n)
	sel.qty = math.clamp(math.floor(tonumber(n) or 1), 1, math.max(1, math.min(qtyMaxN, R.Bulk.MaxQuantity)))
	qtyBox.Text = tostring(sel.qty)
end

showRecipe = function(rec)
	sel.recipe = rec
	if sel.gem and not Recipes.gemAllowed(rec, sel.gem) then sel.gem = nil end
	local known = book.known[rec.id] == true
	local gem = sel.gem
	local outId = Recipes.previewId(rec, gem)
	local d = def(outId)
	clear(matsList)
	clear(gemRow)
	actionNote.Text = ""
	if not known then
		preview:set(outId)
		preview:reveal(1)
		for _, e in ipairs(preview.parts) do e.part.Color = UI.Color.Surface end -- a silhouette: an unknown recipe stays unknown
		itemName.Text = "???"
		itemCaption.Text = string.upper(rec.skill .. " · level " .. rec.levelReq)
		itemStats.Text = Recipes.hint(rec) .. "."
		gradeSingle.Text, oddsText.Text = "", ""
		clear(oddsBar)
		info.Text = "You haven't learned this recipe yet."
		singleBtn.Visible, bulkBtn.Visible, qtyRow.Visible = false, false, false
		matsTitle.Visible = false
		return
	end
	matsTitle.Visible = true
	singleBtn.Visible, bulkBtn.Visible, qtyRow.Visible = not rec.bulkOnly, true, true
	-- bulk-only recipes: one full-width Craft button (queue of the chosen quantity)
	if rec.bulkOnly then
		bulkBtn.Position, bulkBtn.Size = UDim2.fromOffset(0, 470), UDim2.new(1, 0, 0, 52)
		bulkBtn.Label.Text = "CRAFT"
	else
		bulkBtn.Position, bulkBtn.Size = UDim2.new(0.5, 6, 0, 470), UDim2.new(0.5, -6, 0, 52)
		bulkBtn.Label.Text = "BULK CRAFT"
	end
	if book.new[rec.id] then
		book.new[rec.id] = nil
		task.spawn(function() craftRemote:InvokeServer("BookSeen", rec.id) end)
	end
	preview:set(outId)
	preview:reveal(1)
	itemName.Text = (d and d.name or outId):gsub("^Common ", "") .. (rec.outputQty > 1 and (" ×" .. rec.outputQty) or "")
	local rar = d and UI.Rarity[d.rarity or "common"]
	itemName.TextColor3 = rar and rar.color or UI.Color.Ink
	itemCaption.Text = string.upper(("%s · %s%s"):format(rec.skill, rec.category, rec.locked and " · special station only" or ""))
	itemStats.Text = statsText(d)
	setOdds(rec, gem)
	-- materials
	local inputs = Recipes.inputs(rec, gem)
	local ids = {}
	for id in pairs(inputs) do table.insert(ids, id) end
	table.sort(ids)
	local missing = false
	for _, id in ipairs(ids) do
		local need, got = inputs[id], have(id)
		if got < need then missing = true end
		local row = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = matsList })
		local ic = UI.new("Frame", { Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1, Parent = row })
		local md = def(id)
		if md then UI.itemIcon(md, ic) end
		UI.text("Body", md and md.name or id, { Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -140, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		UI.text("Number", ("%d / %d"):format(got, need), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(100, 30),
			TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = got >= need and UI.Color.Ink or UI.Color.Alarm, Parent = row })
	end
	-- info
	local lvl = level(rec.skill)
	local req = Recipes.levelReq(rec, gem)
	local xp = Recipes.xp(rec, gem)
	local diff = Recipes.difficulty(rec, lvl, gem)
	local secs = Recipes.minigameSeconds(rec, lvl, gem)
	local mg = rec.minigame == "rhythm" and "rhythm minigame" or (rec.minigame == "smelt" and "heat and quench" or (rec.minigame == "jewel" and "setting taps" or "heat, hammer, quench"))
	local stKind = (station.kind and table.find(rec.stations, station.kind)) and station.kind or rec.station
	local st = C.Smithing.Stations[stKind]
	if rec.bulkOnly then
		info.Text = ("<font color='#%s'>Requires %s %d</font> (you: %d)\nXP %d per item\nMade in bulk (no minigame): %.1f s per item · at the %s"):format(
			(lvl >= req and UI.Color.Ink or UI.Color.Alarm):ToHex(), rec.skill, req, lvl, math.floor(xp * Recipes.bulkXPShare(rec) + 0.5),
			rec.baseCraftTime, (st and st.name or stKind):lower())
	else
		info.Text = ("<font color='#%s'>Requires %s %d</font> (you: %d)\nXP %d single · %d bulk\nSingle craft: %s, %.0f s · difficulty %d/10\nBulk: %.1f s per item · made at the %s"):format(
			(lvl >= req and UI.Color.Ink or UI.Color.Alarm):ToHex(), rec.skill, req, lvl, math.floor(xp + 0.5), math.floor(xp * Recipes.bulkXPShare(rec) + 0.5),
			mg, secs, diff, rec.baseCraftTime, (st and st.name or stKind):lower())
	end
	-- gem sockets (rings and amulets)
	if rec.gems then
		UI.text("Caption", "Set a gem (optional; you must know how to cut it)", { Size = UDim2.new(1, 0, 0, 16), Parent = gemRow })
		local opts = { { "None", nil } }
		for _, g in ipairs({ "Amethyst", "Sapphire", "Emerald", "Ruby", "Diamond" }) do
			if book.known["Smithing:Gem_" .. g] then table.insert(opts, { g, g }) end
		end
		for i, o in ipairs(opts) do
			local b = UI.button(o[1], function() sel.gem = o[2] showRecipe(rec) end,
				{ Position = UDim2.fromOffset((i - 1) * 88, 22), Size = UDim2.fromOffset(84, 30), Parent = gemRow })
			if o[2] == gem then UI.stroke(b, UI.Color.Accent, 2) end
		end
	end
	-- quantity and buttons
	qtyMaxN = math.max(1, maxCraftable(rec, gem))
	setQty(sel.qty)
	qtyNote.Text = ("You can make %d"):format(maxCraftable(rec, gem))
	local why
	if not stationOk(rec) then
		why = rec.locked and ("Only at the %s."):format(st and st.name or rec.station) or ("Made at a %s."):format((st and st.name or stKind):lower())
	elseif lvl < req then why = ("You need %s %d."):format(rec.skill, req)
	elseif missing then why = "You're missing materials." end
	actionNote.Text = why or ""
	local can = why == nil
	for _, b in ipairs({ singleBtn, bulkBtn }) do
		b.Active = can
	end
	if queue and queue.state == "running" then bulkBtn.Label.TextColor3 = UI.Color.Muted end
	local row = rowsByRecipe[rec.id]
	for _, r in pairs(rowsByRecipe) do
		local s = r:FindFirstChildOfClass("UIStroke")
		if s then s.Color = UI.Color.Line s.Thickness = 1 end
	end
	if row then
		local s = row:FindFirstChildOfClass("UIStroke")
		if s then s.Color = UI.Color.Accent s.Thickness = 1.5 end
	end
end

local function refreshBox()
	local n = station.kind and boxes[station.kind] or 0
	boxBtn.Visible = (n or 0) > 0
	boxBtn.Label.Text = string.upper(("Collection box (%d)"):format(n or 0))
end

local function showSkill(skill)
	sel.skill = skill
	clear(tabs)
	for i, s in ipairs(R.Skills) do
		local b = UI.button(("%s %d"):format(s, level(s)), function() showSkill(s) end, { Size = UDim2.fromOffset(190, 32), LayoutOrder = i, Parent = tabs })
		b.Label.TextColor3 = s == skill and UI.Color.Ink or UI.Color.InkSoft
	end
	local first = buildList()
	local pick = sel.recipe and sel.recipe.skill == skill and sel.recipe or nil
	if not pick then
		for _, rec in ipairs(Recipes.forSkill(skill)) do
			if book.known[rec.id] and stationOk(rec) then pick = rec break end
		end
	end
	if not pick then -- nothing for this station: show a known recipe of this skill, never a stale one
		for _, rec in ipairs(Recipes.forSkill(skill)) do
			if book.known[rec.id] then pick = rec break end
		end
	end
	if pick then showRecipe(pick) end
	if UI.isGamepad() and first then GuiService.SelectedObject = first end
end

---------------------------------------------------------------------------
-- Bulk queue panel
---------------------------------------------------------------------------
local function queueLine(q)
	if not q then return "No bulk craft running", "" end
	local left = q.total - q.done
	local words = { running = "Crafting", paused = "Paused", stopped = "Stopped", done = "Finished" }
	local reason = ({ afk = "you were idle", materials = "out of materials", leave = "you left", cancel = "cancelled", level = "level too low" })[q.reason or ""]
	local t1 = ("%s: %s"):format(words[q.state] or q.state, q.item or "?")
	local g = {}
	for _, gname in ipairs(G.Order) do
		if q.grades and q.grades[gname] then table.insert(g, ("%d %s"):format(q.grades[gname], gname)) end
	end
	local t2 = ("%d of %d done · %d left%s%s"):format(q.done, q.total, left, reason and (" · " .. reason) or "", #g > 0 and (" · " .. table.concat(g, ", ")) or "")
	if (q.boxed or 0) > 0 then t2 ..= (" · %d in the collection box"):format(q.boxed) end
	return t1, t2
end

local curStart, curDur = 0, 1
local function refreshQueue()
	local t1, t2 = queueLine(queue)
	qTitle.Text, qInfo.Text = t1, t2
	tTitle.Text, tInfo.Text = t1, t2
	local running = queue and queue.state == "running"
	qCancel.Visible = queue ~= nil and queue.state ~= "done"
	qCancel.Label.Text = running and "CANCEL" or "CLEAR"
	qResume.Visible = queue ~= nil and queue.state == "paused"
	tResume.Visible = qResume.Visible
	tracker.Visible = not win.Visible and queue ~= nil and queue.state ~= "done"
	if queue and queue.cur then
		curStart, curDur = os.clock() - (queue.cur.elapsed or 0), math.max(0.1, queue.cur.dur or 1)
	elseif not running then
		setBar(qBar, queue and queue.state == "done" and 1 or 0)
		setBar(tBar, 0)
	end
	if queue and queue.state == "done" then
		task.delay(6, function()
			if queue and queue.state == "done" and not win.Visible then tracker.Visible = false end
		end)
	end
end
RunService.Heartbeat:Connect(function()
	if queue and queue.state == "running" and queue.cur then
		local f = math.clamp((os.clock() - curStart) / curDur, 0, 1)
		setBar(qBar, f)
		setBar(tBar, f)
	end
end)

qCancel.Activated:Connect(function()
	if queue and queue.state == "running" then
		local ok, left = craftRemote:InvokeServer("BulkCancel")
		if ok then toast("Bulk craft cancelled", ("The item in progress was refunded; %d not started."):format(math.max(0, (left or 1) - 1)), UI.Color.Ink) end
	else
		craftRemote:InvokeServer("BulkClear")
	end
	queue = nil
	refreshQueue()
end)
local function resume()
	local ok, res = craftRemote:InvokeServer("BulkResume")
	if ok then queue = res refreshQueue() else toast(res or "The queue cannot resume.", nil, UI.Color.Danger) end
end
qResume.Activated:Connect(resume)
tResume.Activated:Connect(resume)

---------------------------------------------------------------------------
-- Single craft: the minigame, the end screen and the grade reveal
---------------------------------------------------------------------------
local busy = false
local endScreen = UI.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, 570), Visible = false, Parent = root })
local function reveal(res, rec)
	clear(endScreen)
	endScreen.Visible = true
	UI.setOverlay("CraftBookResult", true)
	local reduce = UI.Settings.ReduceFlashing
	local d = def(res.id)
	UI.text("Title", rec.minigame == "rhythm" and "Finished" or "Forged", { Position = UDim2.fromOffset(24, 16), Size = UDim2.new(1, -48, 0, 44), Parent = endScreen })
	local lines = {}
	table.insert(lines, ("Score  %d"):format(res.score or 0))
	if res.accuracy then
		table.insert(lines, ("Accuracy  %.2f%%"):format(res.accuracy * 100))
		table.insert(lines, ("Max combo  %d / %d"):format(res.maxCombo or 0, res.notes or 0))
		if res.counts then
			table.insert(lines, ("Perfect %d · Great %d · Good %d · Miss %d"):format(res.counts.Perfect or 0, res.counts.Great or 0, res.counts.Good or 0, res.counts.Miss or 0))
		end
	elseif res.parts then
		local p = res.parts
		local t = {}
		if p.heat then table.insert(t, ("Heat %d%%"):format(p.heat * 100)) end
		if p.hammer then table.insert(t, ("Hammer %d%%"):format(p.hammer * 100)) end
		if p.quench then table.insert(t, ("Quench %d%%"):format(p.quench * 100)) end
		table.insert(lines, table.concat(t, " · "))
	end
	local stats = UI.text("Body", "", { Position = UDim2.fromOffset(24, 70), Size = UDim2.new(1, -48, 0, 110), TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Parent = endScreen })
	-- count the lines in one by one
	task.spawn(function()
		for i = 1, #lines do
			stats.Text = table.concat(lines, "\n", 1, i)
			sound(R.Sounds.Hit, 1 + i * 0.1, 0.25)
			task.wait(0.25)
		end
	end)
	local pv = ItemPreview.viewport(endScreen, { position = UDim2.fromOffset(24, 186), size = UDim2.new(1, -48, 0, 200) })
	pv:set(res.id)
	local nameText = UI.text("CardTitle", "", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 452), Size = UDim2.fromOffset(560, 24),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = endScreen })
	task.delay(0.25 * #lines + 0.4, function()
		local g = res.grade
		local idx = g and table.find(G.Order, g) or 2
		nameText.Text = (d and d.name or res.id) .. ((res.count or 1) > 1 and (" ×" .. res.count) or "") .. ((res.boxed or 0) > 0 and " (in the collection box)" or "")
		sound(R.Sounds.Reveal, 0.8 + idx * 0.12, 0.5)
		-- the grade reveal: the wedges count up one at a time, then the word
		-- appears. Mythic alone adds a single gilt sweep. Nothing bursts.
		if g then
			UI.grade(g, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, 410),
				Parent = endScreen,
			}, { reveal = not reduce, size = 22, textKind = "Judgement", centre = true })
		end
	end)
	local okBtn = UI.button("Continue", nil, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(200, 38), Parent = endScreen }, "primary")
	local doneEv = Instance.new("BindableEvent")
	okBtn.Activated:Connect(function() doneEv:Fire() end)
	if UI.isGamepad() then task.delay(0.6, function() GuiService.SelectedObject = okBtn end) end
	task.delay(12, function() doneEv:Fire() end)
	doneEv.Event:Wait()
	pv:destroy()
	endScreen.Visible = false
	UI.setOverlay("CraftBookResult", false)
end

local openBook -- below
local function singleCraft()
	local rec, gem = sel.recipe, sel.gem
	if busy or not rec or not station.part then return end
	busy = true
	local part = station.part
	local ok, info = craftRemote:InvokeServer("CraftBegin", part, rec.id, gem)
	if not ok then
		actionNote.Text = info or "Can't craft that."
		busy = false
		return
	end
	win.Visible = false
	UI.setOverlay("CraftBook", false)
	local inputs
	if info.minigame == "rhythm" then
		local map = RM.build(info.seed, Recipes.rhythmParams(info.difficulty))
		inputs = RhythmGame.play({
			parent = root, map = map, itemId = Recipes.previewId(rec, gem), title = "Crafting · " .. Recipes.itemName(Recipes.previewId(rec, gem)),
			steps = R.AssemblySteps[rec.category] or R.AssemblySteps.default, reduceFlashing = UI.Settings.ReduceFlashing,
		})
	else
		local fc = player:WaitForChild("PlayerScripts"):FindFirstChild("ForgeClient")
		local fr = fc and fc:FindFirstChild("ForgeRun")
		if fr then inputs = fr:Invoke(info, part) end
	end
	if not inputs then
		craftRemote:InvokeServer("CraftCancel")
		busy = false
		openBook(part, station.kind)
		return
	end
	local okF, res = craftRemote:InvokeServer("CraftFinish", inputs)
	if okF and type(res) == "table" then
		reveal(res, rec)
	else
		toast(res or "The work was spoiled.", nil, UI.Color.Danger, 5)
	end
	busy = false
	if station.part == part then openBook(part, station.kind) end
end

local function bulkCraft()
	local rec, gem = sel.recipe, sel.gem
	if not rec or not station.part then return end
	local ok, res = craftRemote:InvokeServer("BulkStart", station.part, rec.id, gem, sel.qty)
	if ok then
		queue = res
		refreshQueue()
		toast("Bulk craft started", ("%d × %s. It keeps going while you play; it stops if you leave or go idle."):format(res.total, res.item or ""), UI.Color.Accent)
	else
		actionNote.Text = res or "Can't start that."
	end
end
singleBtn.Activated:Connect(function() task.spawn(singleCraft) end)
bulkBtn.Activated:Connect(bulkCraft)
qtyMinus.Activated:Connect(function() setQty(sel.qty - 1) end)
qtyPlus.Activated:Connect(function() setQty(sel.qty + 1) end)
qtyMax.Activated:Connect(function() setQty(qtyMaxN) end)
qtyBox.FocusLost:Connect(function() setQty(qtyBox.Text) end)
boxBtn.Activated:Connect(function()
	local ok, res = craftRemote:InvokeServer("BoxCollect", station.part)
	if ok then toast(("Collected %d item%s"):format(res, res == 1 and "" or "s"), nil, UI.Color.Accent2) else toast(res or "Nothing to collect.", nil, UI.Color.Danger) end
	fetch()
	refreshBox()
end)

local function refreshFlashBtn()
	flashBtn.Label.Text = UI.Settings.ReduceFlashing and "REDUCE FLASHING: ON" or "REDUCE FLASHING: OFF"
end
flashBtn.Activated:Connect(function()
	UI.setSetting("ReduceFlashing", not UI.Settings.ReduceFlashing)
	refreshFlashBtn()
end)

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
local function close()
	win.Visible = false
	UI.setOverlay("CraftBook", false)
	station.part, station.kind = nil, nil
	refreshQueue()
end
closeBtn.Activated:Connect(close)

openBook = function(part, kind)
	station.part, station.kind = part, kind
	fetch()
	local st = C.Smithing.Stations[kind]
	title.Text = st and st.name or kind
	sub.Text = string.upper(("%s %d · %d gold"):format(R.StationSkill[kind] or "Crafting", level(R.StationSkill[kind] or "Crafting"), player:GetAttribute("Gold") or 0))
	win.Visible = true
	UI.setOverlay("CraftBook", true)
	refreshFlashBtn()
	setFilter(sel.filter)
	refreshBox()
	refreshQueue()
	rotateHint.Text = UI.isGamepad() and "Right stick to rotate" or "Drag to rotate"
	local skill = R.StationSkill[kind] or "Crafting"
	if sel.recipe and not table.find(sel.recipe.stations, kind) then sel.recipe = nil end
	showSkill(skill)
end

onInventory = function()
	if win.Visible and sel.recipe then showRecipe(sel.recipe) end
end

---------------------------------------------------------------------------
-- NPC teacher dialogue
---------------------------------------------------------------------------
local dialog = UI.panel({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150), Size = UDim2.fromOffset(720, 210), Visible = false, Parent = root })
local function showDialogue(res)
	clear(dialog)
	dialog.Visible = true
	UI.text("Heading", res.name, { Position = UDim2.fromOffset(20, 12), Size = UDim2.new(1, -40, 0, 30), Parent = dialog })
	UI.text("Caption", res.title or "", { Position = UDim2.fromOffset(20, 42), Size = UDim2.new(1, -40, 0, 14), Parent = dialog })
	local body = table.concat(res.lines or {}, "\n")
	for _, m in ipairs(res.missing or {}) do
		local rec = Recipes.get(m.recipe)
		body ..= ("\n<font color='#9b8e76'>Later: %s (needs %s)</font>"):format(rec and Recipes.itemName(Recipes.previewId(rec)) or m.recipe, m.need)
	end
	UI.text("Body", body, { Position = UDim2.fromOffset(20, 62), Size = UDim2.new(1, -40, 0, 100), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = dialog })
	local b = UI.button("Farewell", function() dialog.Visible = false end, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -12), Size = UDim2.fromOffset(140, 34), Parent = dialog })
	if UI.isGamepad() then GuiService.SelectedObject = b end
	task.delay(15, function() dialog.Visible = false end)
end

---------------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------------
craftEvent.OnClientEvent:Connect(function(kind, a, b, c)
	if kind == "OpenStation" then
		if R.StationSkill[b] then openBook(a, b) end
	elseif kind == "RecipesLearned" then
		for _, rid in ipairs(a or {}) do book.known[rid] = true book.new[rid] = true end
		toast(#a == 1 and "New recipe learned" or ("%d new recipes learned"):format(#a), (c and (c .. ": ") or "") .. (b or ""), UI.Color.Accent, 5)
		sound(R.Unlock.ToastSound, 1.2, 0.6)
		if win.Visible then buildList() end
	elseif kind == "BulkState" then
		queue = a
		refreshQueue()
		if win.Visible and sel.recipe then showRecipe(sel.recipe) end
	elseif kind == "BulkItem" then
		local d = def(a)
		local t = UI.text("Label", "+ " .. (d and d.name or a), { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -250), Size = UDim2.fromOffset(330, 18),
			TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = gradeColor(b), Parent = root })
		UI.tween(t, 1.6, { Position = UDim2.new(1, -24, 1, -290), TextTransparency = 1 })
		Debris:AddItem(t, 1.7)
		if win.Visible then task.spawn(function() fetch() refreshBox() end) end
	elseif kind == "AfkWarn" then
		toast("Bulk crafting stops soon", ("You are idle. Move or press anything within %d s to keep it going."):format(a or 120), UI.Color.Danger, 8)
		sound(R.Sounds.Warn, 0.7, 0.8)
	elseif kind == "AfkStopped" then
		toast("Bulk crafting stopped", "You were idle. Everything is saved. Press Resume queue when you are back.", UI.Color.Danger, 10)
		sound(R.Sounds.Warn, 0.5, 0.8)
	elseif kind == "Dialogue" then
		showDialogue(a)
	end
end)

-- walk away or press B / Escape: close
RunService.Heartbeat:Connect(function()
	if win.Visible and station.part then
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not r or (r.Position - station.part.Position).Magnitude > 16 then close() end
	end
end)
UserInputService.InputBegan:Connect(function(input)
	if win.Visible and not busy and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape) then close() end
	-- gamepad: shoulder buttons switch skill tabs
	if win.Visible and (input.KeyCode == Enum.KeyCode.ButtonL1 or input.KeyCode == Enum.KeyCode.ButtonR1) then
		local i = table.find(R.Skills, sel.skill) or 1
		i = (i + (input.KeyCode == Enum.KeyCode.ButtonR1 and 1 or -1) - 1) % #R.Skills + 1
		showSkill(R.Skills[i])
	end
end)
-- gamepad: right stick rotates the preview
RunService.RenderStepped:Connect(function(dt)
	if not (win.Visible and UI.isGamepad()) then return end
	for _, st in ipairs(UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)) do
		if st.KeyCode == Enum.KeyCode.Thumbstick2 and st.Position.Magnitude > 0.2 then
			preview:rotate(st.Position.X * dt * 160, -st.Position.Y * dt * 80)
			preview.spinPause = os.clock() + 2
		end
	end
end)

---------------------------------------------------------------------------
-- AFK heartbeat: the time since this client's last input, every few seconds.
-- (Bulk crafting stops at the cutoff; nothing here ever counts as input.)
---------------------------------------------------------------------------
local lastInput = os.clock()
UserInputService.InputBegan:Connect(function() lastInput = os.clock() end)
UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Gamepad1
		or input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseWheel then
		lastInput = os.clock()
	end
end)
task.spawn(function()
	while true do
		task.wait(R.Bulk.HeartbeatSeconds)
		craftEvent:FireServer("Activity", os.clock() - lastInput)
	end
end)

-- a queue from before this script loaded (respawn, rejoin into the same server)
task.delay(3, function()
	local ok = pcall(fetch)
	if ok then refreshQueue() end
end)
]==========])
put("StarterPlayer.StarterPlayerScripts.CraftClient", "LocalScript", 987793272, [==========[
-- Elysium: Ringbearers — mining input, vein visuals, skills HUD (client)
-- Put this LocalScript in StarterPlayerScripts, named "CraftClient".
--
-- Renders only: the server decides every roll and reward.
--   * your own copy of each vein: cracks in 3 stages, crumble, regrow
--     (depletion is per player), and a subtle glint so ores can be found
--   * static veins: click once (or the prompt) and the server swings for you
--   * active veins: strike the glowing soft spot. Mouse: click. Touch: tap.
--     Gamepad: steer the reticle with the left stick, R2 / A to strike,
--     B to stop. Each spot hit: flash, a chunk flies off, light camera
--     shake, and the pitch rises with the combo.
--   * HUD: gold, Mining and Smithing levels with xp bars, xp drops.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Craft = ReplicatedStorage:WaitForChild("Craft")
local D = require(Craft:WaitForChild("CraftData"))
local C = D.C
local ANIM = require(Craft:WaitForChild("CraftAnim"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local craftEvent = ReplicatedStorage:WaitForChild("CraftEvent")
local craftRemote = ReplicatedStorage:WaitForChild("CraftRemote")

local function serverNow() return workspace:GetServerTimeNow() end
local caveFade -- set in the caves section below

---------------------------------------------------------------------------
-- Sounds (stand-ins until real assets are uploaded: see CraftConfig.Sounds)
---------------------------------------------------------------------------
local function sound(id, parent, speed, volume)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1
	s.Volume = volume or 0.5
	s.RollOffMaxDistance = 80
	s.Parent = parent or workspace
	s:Play()
	Debris:AddItem(s, 3)
	return s
end

---------------------------------------------------------------------------
-- Vein visuals (local copy per player)
---------------------------------------------------------------------------
local veinState = {} -- [vein] = { stage, cracks = {}, hidden, orig = { [part] = {size, transp, cf} } }

local function vs(vein)
	local s = veinState[vein]
	if not s then
		s = { stage = 0, cracks = {}, hidden = false, orig = {} }
		for _, p in ipairs(vein:GetDescendants()) do
			if p:IsA("BasePart") then s.orig[p] = { size = p.Size, tr = p.Transparency, cf = p.CFrame, color = p.Color } end
		end
		veinState[vein] = s
	end
	return s
end

local function setStage(vein, stage)
	local s = vs(vein)
	local rock = vein.PrimaryPart
	if not rock then return end
	stage = math.clamp(stage, 0, 3)
	if stage == s.stage then return end
	s.stage = stage
	for _, c in ipairs(s.cracks) do c:Destroy() end
	s.cracks = {}
	local rng = Random.new(#vein:GetAttribute("VeinId") * 13)
	local h = rock.Size / 2
	for i = 1, stage * 3 do
		local face = rng:NextInteger(1, 4)
		local x = (rng:NextNumber() - 0.5) * rock.Size.X * 0.8
		local y = (rng:NextNumber() - 0.3) * rock.Size.Y * 0.7
		local z = (rng:NextNumber() - 0.5) * rock.Size.Z * 0.8
		local lp = (face == 1 and Vector3.new(h.X + 0.02, y, z)) or (face == 2 and Vector3.new(-h.X - 0.02, y, z))
			or (face == 3 and Vector3.new(x, y, h.Z + 0.02)) or Vector3.new(x, y, -h.Z - 0.02)
		local crack = Instance.new("Part")
		crack.Name = "Crack"
		crack.Anchored = true
		crack.CanCollide = false
		crack.CanQuery = false
		crack.Color = Color3.fromHex("#120f0d")
		crack.Material = Enum.Material.SmoothPlastic
		crack.Size = Vector3.new(0.08, 0.6 + rng:NextNumber() * 1.2 * stage / 2, 0.08)
		crack.CFrame = rock.CFrame * CFrame.new(lp) * CFrame.Angles(0, 0, rng:NextNumber() * 2 - 1)
		crack.Parent = vein
		table.insert(s.cracks, crack)
	end
	rock.Color = s.orig[rock] and s.orig[rock].color:Lerp(Color3.new(0, 0, 0), stage * 0.08) or rock.Color
end

local function setHidden(vein, hidden)
	local s = vs(vein)
	s.hidden = hidden
	for p, o in pairs(s.orig) do
		if p.Parent then
			p.CanCollide = not hidden and (p.Name == "Rock" or p.Name == "Base")
			p.CanQuery = not hidden
			p.Transparency = hidden and 1 or o.tr
			p.Size = o.size
			p.CFrame = o.cf
		end
	end
	for _, d in ipairs(vein:GetDescendants()) do
		if d:IsA("ProximityPrompt") then d.Enabled = not hidden end
		if d:IsA("ClickDetector") then d.MaxActivationDistance = hidden and 0 or (C.Mining.Range + 8) end
		if d:IsA("PointLight") or d:IsA("ParticleEmitter") then d.Enabled = not hidden end
	end
	if hidden then
		for _, c in ipairs(s.cracks) do c:Destroy() end
		s.cracks = {}
		s.stage = 0
	end
end

local function debris(pos, color, n, speed, size)
	for _ = 1, n do
		local p = Instance.new("Part")
		p.Size = Vector3.one * (size or 0.35) * (0.6 + math.random() * 0.8)
		p.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		p.Color = color
		p.Material = Enum.Material.Slate
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		p.Parent = workspace
		p.AssemblyLinearVelocity = Vector3.new(math.random() - 0.5, math.random() * 0.8 + 0.4, math.random() - 0.5) * (speed or 18)
		Debris:AddItem(p, 1.2)
		TweenService:Create(p, TweenInfo.new(1.1), { Transparency = 1 }):Play()
	end
end

local function crumble(vein, respawn)
	local s = vs(vein)
	local rock = vein.PrimaryPart
	if not rock then return end
	sound(C.Sounds.Crumble, rock, 0.8, 0.5)
	for p, o in pairs(s.orig) do
		if p.Parent then
			TweenService:Create(p, TweenInfo.new(C.Mining.Respawn.Crumble, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Size = o.size * 0.35, CFrame = o.cf * CFrame.new(0, -o.size.Y * 0.4, 0), Transparency = 1,
			}):Play()
		end
	end
	debris(rock.Position, rock.Color, 14, 22, 0.5)
	task.delay(C.Mining.Respawn.Crumble, function()
		if veinState[vein] == s then setHidden(vein, true) end
	end)
end

local function regrow(vein)
	local s = vs(vein)
	setHidden(vein, false)
	for p, o in pairs(s.orig) do
		if p.Parent then
			p.Size = o.size * 0.2
			p.CFrame = o.cf * CFrame.new(0, -o.size.Y * 0.4, 0)
			p.Transparency = 1
			TweenService:Create(p, TweenInfo.new(1.4, Enum.EasingStyle.Back), { Size = o.size, CFrame = o.cf, Transparency = o.tr }):Play()
		end
	end
	local rock = vein.PrimaryPart
	if rock and s.orig[rock] then rock.Color = s.orig[rock].color end
end

-- glint: a few slow sparkles on the crystals
local function addGlint(vein)
	local o = C.Ores[vein:GetAttribute("Ore") or ""]
	if not o then return end
	for _, p in ipairs(vein:GetChildren()) do
		if p.Name == "Crystal" and not p:FindFirstChild("Glint") then
			local e = Instance.new("ParticleEmitter")
			e.Name = "Glint"
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Rate = 0.25 + o.glint * 0.6
			e.Lifetime = NumberRange.new(0.4, 0.8)
			e.Speed = NumberRange.new(0)
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.35 + o.glint * 0.3), NumberSequenceKeypoint.new(1, 0) })
			e.Color = ColorSequence.new(p.Color:Lerp(Color3.new(1, 1, 1), 0.6))
			e.LightEmission = 1
			e.Transparency = NumberSequence.new(0.2)
			e.Parent = p
		end
	end
end

task.spawn(function()
	local world = workspace:WaitForChild("CraftWorld", 60)
	local veins = world and world:WaitForChild("Veins", 60)
	if not veins then return end
	for _, v in ipairs(veins:GetChildren()) do addGlint(v) end
	veins.ChildAdded:Connect(function(v) task.wait() addGlint(v) end)
end)

---------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------
-- [ElysiumSkills] combat and hunting skills join the gathering skills in this panel
local SKILL_CFG, SKILL_DATA
do
	local f = game:GetService("ReplicatedStorage"):FindFirstChild("Skills")
	local okC, rc = pcall(function() return require(f.SkillConfig) end)
	local okD, rd = pcall(function() return require(f.SkillData) end)
	if okC and okD then SKILL_CFG, SKILL_DATA = rc, rd end
end
local HUD_SKILLS = table.clone(C.Skills.Order)
if SKILL_CFG then for _, s in ipairs(SKILL_CFG.Skills.Order) do table.insert(HUD_SKILLS, s) end end
local HUD_EXTRA = 34 * (#HUD_SKILLS - #C.Skills.Order)
local function isNewSkill(s) return SKILL_CFG ~= nil and table.find(SKILL_CFG.Skills.Order, s) ~= nil end
local hudRoot = UI.screen("CraftHUD", 4)
local hud = UI.panel({
	Name = "Skills", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 170),
	Size = UDim2.fromOffset(230, 36 + 34 * #HUD_SKILLS), Visible = false, Parent = hudRoot,
}, { transparency = 0.18 })
UI.padding(hud, 10, 12)
local goldLabel = UI.text("Number", "0 g", { Size = UDim2.new(1, 0, 0, 20), Parent = hud })
local bars = {}
for i, skill in ipairs(HUD_SKILLS) do
	local y = 24 + (i - 1) * 34
	local name = UI.text("Label", (isNewSkill(skill) and SKILL_CFG.Skills.Names[skill]) or skill, { Position = UDim2.fromOffset(0, y), Size = UDim2.new(0.6, 0, 0, 16), TextColor3 = UI.Color.Ink, Parent = hud })
	local lvl = UI.text("Number", "1", { Position = UDim2.new(0.6, 0, 0, y), Size = UDim2.new(0.4, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Right, Parent = hud })
	local track = UI.new("Frame", { Position = UDim2.fromOffset(0, y + 19), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, Parent = hud })
	local fill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = UI.Color.InkSoft, BorderSizePixel = 0, Parent = track })
	bars[skill] = { lvl = lvl, fill = fill, name = name }
end

local function refreshHUD()
	local playing = player:GetAttribute("CharacterName") ~= nil
	hud.Visible = playing and not UI.anyOverlay("CraftHUD")
	goldLabel.Text = ("%d gold"):format(player:GetAttribute("Gold") or 0)
	for skill, b in pairs(bars) do
		local xp = player:GetAttribute(skill .. "XP") or 0
		local l, frac
		if isNewSkill(skill) then
			frac, l = SKILL_DATA.progress(skill, xp) -- [ElysiumSkills] own curve (Hunting is 1.3x)
		else
			l = D.levelForXp(xp)
			local a, z = D.xpForLevel(l), D.xpForLevel(l + 1)
			frac = l >= 99 and 1 or math.clamp((xp - a) / math.max(1, z - a), 0, 1)
		end
		b.lvl.Text = tostring(l)
		b.fill.Size = UDim2.fromScale(frac, 1)
	end
end
local watched = { "Gold", "CharacterName" }
for _, skill in ipairs(HUD_SKILLS) do table.insert(watched, skill .. "XP") end -- [ElysiumSkills]
for _, a in ipairs(watched) do
	player:GetAttributeChangedSignal(a):Connect(refreshHUD)
end
UI.OverlayChanged:Connect(refreshHUD)
refreshHUD()

local function drop(text, color)
	local t = UI.text("Number", text, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 214 + 34 * #HUD_SKILLS), Size = UDim2.fromOffset(260, 20),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color or UI.Color.InkSoft, Parent = hudRoot,
	})
	UI.tween(t, 1.6, { Position = UDim2.new(1, -24, 0, 170 + 34 * #HUD_SKILLS), TextTransparency = 1 }, Enum.EasingStyle.Quad)
	Debris:AddItem(t, 1.7)
end

---------------------------------------------------------------------------
-- Active mining
---------------------------------------------------------------------------
local active = nil -- { vein, spot, combo, hp, maxHp, marker }
local camShake = 0

local function spotWorld()
	if not (active and active.spot and active.vein.PrimaryPart) then return nil end
	return active.vein.PrimaryPart.CFrame * D.spotAt(active.spot, serverNow())
end

local function clearMarker()
	if active and active.marker then active.marker:Destroy() active.marker = nil end
end

local function makeMarker(r)
	local m = Instance.new("Part")
	m.Name = "SoftSpot"
	m.Shape = Enum.PartType.Ball
	m.Anchored = true
	m.CanCollide = false
	m.CanQuery = false
	m.Material = Enum.Material.Neon
	m.Color = Color3.fromHex("#ffcf6a")
	m.Transparency = 0.25
	m.Size = Vector3.one * r * 1.6
	local l = Instance.new("PointLight")
	l.Color = Color3.fromHex("#ffb347")
	l.Range = 6
	l.Brightness = 2
	l.Parent = m
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromScale(r * 3.2, r * 3.2)
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.Parent = m
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(1, 1)
	ring.BackgroundTransparency = 1
	ring.Parent = b
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(1, 0)
	cr.Parent = ring
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromHex("#ffe3a0")
	st.Thickness = 2
	st.Transparency = 0.2
	st.Parent = ring
	m.Parent = workspace
	return m
end

-- minigame HUD: hp bar and combo
local mg = UI.panel({ Name = "ActiveMining", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150), Size = UDim2.fromOffset(320, 58), Visible = false, Parent = hudRoot }, { transparency = 0.2 })
UI.padding(mg, 8, 12)
local mgTitle = UI.text("Label", "Vein", { Size = UDim2.new(0.7, 0, 0, 16), TextColor3 = UI.Color.Ink, Parent = mg })
local mgCombo = UI.text("Number", "", { Position = UDim2.new(0.7, 0, 0, 0), Size = UDim2.new(0.3, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = UI.Color.Ink, Parent = mg })
local mgTrack = UI.new("Frame", { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, Parent = mg })
local mgFill = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.Color.Danger, BorderSizePixel = 0, Parent = mgTrack })
local mgHint = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 14), Parent = mg })

local reticle = UI.new("Frame", { Name = "Reticle", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, Visible = false, Parent = hudRoot })
do
	UI.corner(reticle, 13)
	UI.stroke(reticle, UI.Color.Ink, 2)
	UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = UI.Color.Ink, BorderSizePixel = 0, Parent = reticle })
end
local reticlePos = nil -- screen position (pixels) for the gamepad reticle

local function hintText()
	if UI.isGamepad() then return "Left stick aims · R2 / A strike · B stop" end
	if UI.isTouch() then return "Tap the glowing spot" end
	return "Click the glowing spot · move away to stop"
end

local function setActiveHUD()
	if not active then
		mg.Visible = false
		reticle.Visible = false
		return
	end
	mg.Visible = true
	local o = C.Ores[active.vein:GetAttribute("Ore")]
	mgTitle.Text = string.upper(o and o.name or "Vein")
	mgCombo.Text = active.combo > 0 and ("COMBO x%d"):format(active.combo) or ""
	mgFill.Size = UDim2.fromScale(math.clamp(active.hp / math.max(1, active.maxHp), 0, 1), 1)
	mgHint.Text = string.upper(hintText())
	reticle.Visible = UI.isGamepad()
end

local function endActive()
	clearMarker()
	active = nil
	reticlePos = nil
	ContextActionService:UnbindAction("CraftAim")
	setActiveHUD()
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function strikeAt(screenPos)
	if not active then return end
	local vein = active.vein
	local cam = workspace.CurrentCamera
	local ray = cam:ViewportPointToRay(screenPos.X, screenPos.Y)
	rayParams.FilterDescendantsInstances = { vein }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, rayParams)
	if not hit then return end
	local t = os.clock()
	if active.lastClick and t - active.lastClick < C.Mining.Active.ClickInterval then return end
	active.lastClick = t
	craftEvent:FireServer("MineHit", vein, hit.Position)
	ANIM.strike(hit.Position)
	-- face the vein
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local look = Vector3.new(hit.Position.X, root.Position.Y, hit.Position.Z)
		if (look - root.Position).Magnitude > 0.5 then root.CFrame = CFrame.lookAt(root.Position, look) end
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not active then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 and not processed then
		strikeAt(UserInputService:GetMouseLocation())
	elseif input.UserInputType == Enum.UserInputType.Touch and not processed then
		strikeAt(Vector2.new(input.Position.X, input.Position.Y + game:GetService("GuiService"):GetGuiInset().Y))
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 or input.KeyCode == Enum.KeyCode.ButtonA then
		if reticlePos then strikeAt(reticlePos) end
	elseif input.KeyCode == Enum.KeyCode.ButtonB then
		craftEvent:FireServer("MineStop")
		endActive()
	end
end)

local function bindGamepadAim()
	ContextActionService:BindActionAtPriority("CraftAim", function(_, state, input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			active = active
			local v = input.Position
			local cam = workspace.CurrentCamera
			reticlePos = reticlePos or cam.ViewportSize / 2
			local dt = 1 / 60
			reticlePos = Vector2.new(
				math.clamp(reticlePos.X + v.X * 900 * dt, 0, cam.ViewportSize.X),
				math.clamp(reticlePos.Y - v.Y * 900 * dt, 0, cam.ViewportSize.Y))
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value + 50, Enum.KeyCode.Thumbstick1)
end

RunService.RenderStepped:Connect(function(dt)
	if active then
		local wpos = spotWorld()
		if wpos then
			if not active.marker then active.marker = makeMarker(active.spot.r) end
			local pulse = 1 + 0.12 * math.sin(os.clock() * 9)
			active.marker.Size = Vector3.one * active.spot.r * 1.5 * pulse
			active.marker.CFrame = CFrame.new(wpos)
		end
		if reticlePos then
			local sc = hudRoot:FindFirstChildOfClass("UIScale")
			local s = sc and sc.Scale or 1
			reticle.Position = UDim2.fromOffset(reticlePos.X / s, reticlePos.Y / s)
		end
	end
	if camShake > 0 then
		local cam = workspace.CurrentCamera
		local a = camShake
		cam.CFrame = cam.CFrame * CFrame.Angles((math.random() - 0.5) * a * 0.02, (math.random() - 0.5) * a * 0.02, 0)
		camShake = math.max(0, camShake - dt * 6)
	end
end)

-- stop static mining when you walk off on purpose
local moveSince, ignoreMoveUntil = nil, 0
local mining = false
RunService.Heartbeat:Connect(function()
	if not mining then return end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	if os.clock() < ignoreMoveUntil then moveSince = nil return end
	if hum.MoveDirection.Magnitude > 0.2 then
		moveSince = moveSince or os.clock()
		if os.clock() - moveSince > 0.35 then
			mining = false
			craftEvent:FireServer("MineStop")
		end
	else
		moveSince = nil
	end
end)

---------------------------------------------------------------------------
-- Sparks and chips at contact, for everyone mining in view
---------------------------------------------------------------------------
ANIM.onContact = function(char, action, aim)
	if not aim or not (action == "MineStatic" or action == "MineActive") then return end
	local att = Instance.new("Attachment")
	att.WorldPosition = aim
	att.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#ffd27a"))
	e.LightEmission = 1
	e.Lifetime = NumberRange.new(0.15, 0.35)
	e.Speed = NumberRange.new(10, 18)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Size = NumberSequence.new(0.25, 0)
	e.Rate = 0
	e.Parent = att
	e:Emit(12)
	Debris:AddItem(att, 1)
	debris(aim, Color3.fromHex("#6a625a"), 3, 12, 0.2)
	if char == player.Character or (player.Character and (char:GetPivot().Position - player.Character:GetPivot().Position).Magnitude < 60) then
		sound(C.Sounds.Pick, att, 1.4 + math.random() * 0.3, 0.35)
	end
end

---------------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------------
craftEvent.OnClientEvent:Connect(function(kind, a, b, c, d, e, f, g, h)
	if kind == "VeinState" then
		local vein, state, stage = a, b, c
		if typeof(vein) ~= "Instance" then return end
		if state == "crumble" then crumble(vein, d)
		elseif state == "regrow" then regrow(vein)
		else setStage(vein, stage) end
	elseif kind == "MineStart" then
		mining = true
		ignoreMoveUntil = os.clock() + 0.5
	elseif kind == "MineSwing" then
		local vein, success, stage = a, b, c
		if typeof(vein) == "Instance" then setStage(vein, stage) end
		if success then
			local o = C.Ores[vein:GetAttribute("Ore")]
			drop("+1 " .. (o and o.name or "ore"), UI.Color.Ink)
		end
		if d and d <= 50 and d > 0 then drop(("Pickaxe worn: %d left"):format(math.floor(d)), UI.Color.Danger) end
	elseif kind == "MineMove" then
		ignoreMoveUntil = os.clock() + 4.5
	elseif kind == "MineEnd" then
		mining = false
		endActive()
	elseif kind == "Spot" then
		local vein, spot, combo, hp, maxHp = a, b, c, d, e
		if not active or active.vein ~= vein then
			endActive()
			active = { vein = vein, combo = 0 }
			if UI.isGamepad() then
				bindGamepadAim()
				-- start the reticle on the rock, not wherever it was last
				local rock = typeof(vein) == "Instance" and vein.PrimaryPart
				if rock then
					local sp, on = workspace.CurrentCamera:WorldToViewportPoint(rock.Position)
					reticlePos = on and Vector2.new(sp.X, sp.Y) or nil
				end
			end
		end
		clearMarker()
		active.spot, active.combo, active.hp, active.maxHp = spot, combo, hp, maxHp
		setActiveHUD()
	elseif kind == "SpotHit" then
		local vein, onSpot, combo, dmg, hp, maxHp, dur, stage = a, b, c, d, e, f, g, h
		if active and active.vein == vein then
			active.combo, active.hp, active.maxHp = combo, hp, maxHp
			setActiveHUD()
		end
		if typeof(vein) == "Instance" then setStage(vein, stage) end
		local rock = vein.PrimaryPart
		if rock then
			if onSpot then
				local hl = Instance.new("Highlight")
				hl.FillColor = Color3.fromHex("#ffe3a0")
				hl.FillTransparency = 0.4
				hl.OutlineTransparency = 1
				hl.Parent = vein
				TweenService:Create(hl, TweenInfo.new(0.18), { FillTransparency = 1 }):Play()
				Debris:AddItem(hl, 0.2)
				local from = active and active.marker and active.marker.Position or rock.Position
				debris(from, rock.Color, 1, 28, 0.9) -- the chunk
				debris(from, Color3.fromHex(C.Ores[vein:GetAttribute("Ore")].color), 4, 20, 0.3)
				camShake = math.min(1.2, 0.5 + combo * 0.05)
				sound(C.Sounds.Spot, rock, 1 + math.min(combo, 12) * 0.07, 0.35)
			else
				sound(C.Sounds.Pick, rock, 0.75, 0.35)
			end
		end
		if dur and dur <= 50 and dur > 0 and math.floor(dur) % 10 == 0 then drop(("Pickaxe worn: %d left"):format(math.floor(dur)), UI.Color.Danger) end
	elseif kind == "ActiveBreak" then
		local loot = b
		for _, l in ipairs(loot or {}) do
			local def = D.get(l[1])
			if l[2] > 0 then drop(("+%d %s"):format(l[2], def and def.name or l[1]), UI.Color.Ink) end
		end
		endActive()
	elseif kind == "XP" then
		drop(("+%d %s xp"):format(math.floor(b + 0.5), a))
	elseif kind == "LevelUp" then
		-- a level gained is announced, not cheered
		UI.toast("Level gained", ("%s %d"):format(a, b), nil, "hope")
	elseif kind == "CaveFade" then
		caveFade(a)
	end
end)

---------------------------------------------------------------------------
-- Caves: fade on the lift, dark cave lighting, echo and drips underground
---------------------------------------------------------------------------
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local fadeGui = Instance.new("ScreenGui")
fadeGui.Name = "CaveFade"
fadeGui.IgnoreGuiInset = true
fadeGui.DisplayOrder = 50
fadeGui.ResetOnSpawn = false
fadeGui.Parent = player:WaitForChild("PlayerGui")
local fadeFrame = Instance.new("Frame")
fadeFrame.Size = UDim2.fromScale(1, 1)
fadeFrame.BackgroundColor3 = UI.Color.Abyss
fadeFrame.BackgroundTransparency = 1
fadeFrame.Parent = fadeGui
local fadeText = Instance.new("TextLabel")
fadeText.BackgroundTransparency = 1
fadeText.Size = UDim2.new(1, 0, 0, 60)
fadeText.Position = UDim2.fromScale(0, 0.45)
fadeText.FontFace = UI.Font[UI.Type.RegionTitle.font]
fadeText.TextSize = UI.Type.RegionTitle.size
fadeText.TextColor3 = UI.Color.Ink
fadeText.TextTransparency = 1
fadeText.Text = ""
fadeText.Parent = fadeFrame

caveFade = function(title)
	fadeText.Text = UI.styleText("RegionTitle", title or "")
	sound(C.Sounds and C.Sounds.Lift or "rbxasset://sounds/action_falling.mp3", workspace.CurrentCamera, 0.5, 0.25)
	TweenService:Create(fadeFrame, TweenInfo.new(0.4), { BackgroundTransparency = 0 }):Play()
	TweenService:Create(fadeText, TweenInfo.new(0.4), { TextTransparency = 0 }):Play()
	task.delay(1.1, function()
		TweenService:Create(fadeFrame, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(fadeText, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
	end)
end

local saved, drips, dripLoop
local function applyCave(inCave)
	local L = C.CaveGen.Light
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if inCave and not saved then
		saved = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, Brightness = Lighting.Brightness,
			ExposureCompensation = Lighting.ExposureCompensation, reverb = SoundService.AmbientReverb,
			envD = Lighting.EnvironmentDiffuseScale, envS = Lighting.EnvironmentSpecularScale, shift = Lighting.ColorShift_Top }
		if atmo then saved.atmo = { atmo.Density, atmo.Haze, atmo.Color, atmo.Decay, atmo.Glare, atmo.Offset } end
		Lighting:SetAttribute("SkyOverride", true) -- the sky system stops writing the lighting
		Lighting.Ambient = Color3.fromHex(L.Ambient)
		Lighting.OutdoorAmbient = Color3.fromHex(L.Outdoor)
		Lighting.Brightness = L.Brightness
		Lighting.ExposureCompensation = L.Exposure
		Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0, 0.15 -- no blue sky light on the rock
		Lighting.ColorShift_Top = Color3.new(0, 0, 0)
		if atmo then
			atmo.Density, atmo.Haze, atmo.Glare, atmo.Offset = L.Density, 0.5, 0, 0
			atmo.Color, atmo.Decay = Color3.fromHex(L.Haze), Color3.fromHex(L.Haze)
		end
		SoundService.AmbientReverb = Enum.ReverbType.Cave
		drips = true
		dripLoop = task.spawn(function()
			local rng = Random.new()
			while drips do
				task.wait(1.5 + rng:NextNumber() * 4)
				if drips then sound(C.Sounds and C.Sounds.Drip or "rbxasset://sounds/impact_water.mp3", workspace.CurrentCamera, 1.6 + rng:NextNumber() * 0.6, 0.12 + rng:NextNumber() * 0.1) end
			end
		end)
	elseif not inCave and saved then
		drips = false
		Lighting.Ambient, Lighting.OutdoorAmbient = saved.Ambient, saved.OutdoorAmbient
		Lighting.Brightness, Lighting.ExposureCompensation = saved.Brightness, saved.ExposureCompensation
		Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale, Lighting.ColorShift_Top = saved.envD, saved.envS, saved.shift
		if atmo and saved.atmo then
			atmo.Density, atmo.Haze, atmo.Color, atmo.Decay, atmo.Glare, atmo.Offset = table.unpack(saved.atmo)
		end
		SoundService.AmbientReverb = saved.reverb
		Lighting:SetAttribute("SkyOverride", nil)
		saved = nil
	end
end
player:GetAttributeChangedSignal("InCave"):Connect(function()
	applyCave(player:GetAttribute("InCave") ~= nil)
end)
applyCave(player:GetAttribute("InCave") ~= nil)

-- veins already worked out when you (re)joined this server
task.spawn(function()
	repeat task.wait(1) until player:GetAttribute("CharacterName")
	local ok, state = pcall(function() return craftRemote:InvokeServer("State") end)
	if ok and type(state) == "table" then
		for _, e in ipairs(state.depleted or {}) do
			if typeof(e[1]) == "Instance" then setHidden(e[1], true) end
		end
	end
end)
]==========])
put("StarterPlayer.StarterPlayerScripts.ForgeClient", "LocalScript", 3188854737, [==========[
-- Elysium: Ringbearers — furnaces, anvils, jeweller's benches, supplier, forging minigame (client)
-- Put this LocalScript in StarterPlayerScripts, named "ForgeClient".
--
-- Opens when the server says a station prompt was used. Lists what can be
-- made here, then plays the forging minigame:
--   1 HEAT    hold (mouse / Space / R2 / the Bellows button) to pump the
--             bellows and keep the temperature inside the moving band
--   2 HAMMER  strike each mark as its ring closes (mouse/touch: click the
--             mark; keyboard/gamepad: Space / A strikes the current mark)
--   3 QUENCH  hold to lift the work, release when the needle is in the gilt zone
-- The client only records inputs; the server re-scores them and rolls the grade.
--
-- (crafting framework) Stations now open the shared recipe book (CraftBookClient).
-- This script keeps the supplier and plays the forging minigame for the book:
--   script.ForgeRun:Invoke(info, stationPart) -> raw inputs { presses, hits, release }
-- info = { seed, hits (0 = smelt: heat + quench), jewel, length } from CraftBegin.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Craft = ReplicatedStorage:WaitForChild("Craft")
local D = require(Craft:WaitForChild("CraftData"))
local C = D.C
local ANIM = require(Craft:WaitForChild("CraftAnim"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local craftEvent = ReplicatedStorage:WaitForChild("CraftEvent")
local craftRemote = ReplicatedStorage:WaitForChild("CraftRemote")

local root = UI.screen("CraftForge", 12)
local inv = { bag = {}, bar = {} }
ReplicatedStorage:WaitForChild("InventoryRemote").OnClientEvent:Connect(function(kind, data)
	if kind == "Sync" and type(data) == "table" then inv = data end
end)
local function have(id)
	local n = 0
	for _, list in ipairs({ inv.bag or {}, inv.bar or {} }) do
		for _, s in ipairs(list) do
			if type(s) == "table" and s.id == id then n += s.count end
		end
	end
	return n
end
local function level(skill) return D.levelForXp(player:GetAttribute(skill .. "XP") or 0) end

-- news goes to the shared toast stack on the right edge
local function notice(text, color)
	UI.toast("Forge", text, nil, color == UI.Color.Danger and "warn" or nil)
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local win = UI.panel({ Name = "Station", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0), Size = UDim2.fromOffset(760, 560), Visible = false, Parent = root })
UI.padding(win, 18, 22)
local title = UI.text("Title", "Anvil", { Size = UDim2.new(1, -120, 0, 44), Parent = win })
local sub = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 16), Parent = win })
local closeBtn = UI.button("Close", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(110, 34), Parent = win })
local tabs = UI.new("Frame", { Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, Parent = win })
UI.list(tabs, 6, Enum.FillDirection.Horizontal)
local listFrame = UI.new("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 110), Size = UDim2.new(0.5, -8, 1, -110), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 4, ScrollBarImageColor3 = UI.Color.LineHi, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = win,
})
UI.list(listFrame, 4)
local detail = UI.new("Frame", { Position = UDim2.new(0.5, 8, 0, 110), Size = UDim2.new(0.5, -8, 1, -110), BackgroundTransparency = 1, Parent = win })

local current = { part = nil, kind = nil }
local function close()
	win.Visible = false
	UI.setOverlay("CraftForge", false)
	current.part = nil
end
closeBtn.Activated:Connect(close)

local function clear(f)
	for _, c in ipairs(f:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
end

local function row(text, rightText, onClick, ok)
	local b = UI.new("TextButton", {
		AutoButtonColor = false, Size = UDim2.new(1, -6, 0, 34), BackgroundColor3 = UI.Color.Panel2, BackgroundTransparency = 0.2,
		BorderSizePixel = 0, Text = "", Parent = listFrame,
	})
	UI.corner(b)
	UI.stroke(b, UI.Color.Line)
	UI.selectable(b)
	UI.text("Body", text, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.72, -10, 1, 0), TextColor3 = ok == false and UI.Color.Muted or UI.Color.Ink, TextTruncate = Enum.TextTruncate.AtEnd, Parent = b })
	UI.text("Small", rightText or "", { Position = UDim2.new(0.72, 0, 0, 0), Size = UDim2.new(0.28, -10, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = UI.Color.Muted, Parent = b })
	b.Activated:Connect(onClick)
	return b
end

local function inputsText(inputs)
	local lines, okAll = {}, true
	for id, n in pairs(inputs) do
		local h = have(id)
		local def = D.get(id)
		local ok = h >= n
		okAll = okAll and ok
		table.insert(lines, ("<font color=\"%s\">%s  %d/%d</font>"):format(ok and "#7c9c84" or "#d0533f", def and def.name or id, h, n))
	end
	table.sort(lines)
	return table.concat(lines, "\n"), okAll
end

local function statsText(stats)
	local out = {}
	for _, k in ipairs({ "Damage", "Armor", "Poise", "Ward", "Health", "Resolve", "Speed", "Durability", "Magic" }) do
		if stats[k] and stats[k] ~= 0 then table.insert(out, ("%s %s"):format(k == "Armor" and "Armour" or k, tostring(stats[k]))) end
	end
	return table.concat(out, " · ")
end

---------------------------------------------------------------------------
-- Furnaces
---------------------------------------------------------------------------
local function showSmelt()
	clear(tabs)
	clear(listFrame)
	clear(detail)
	local ids = {}
	for barId in pairs(C.Smithing.Smelt) do table.insert(ids, barId) end
	table.sort(ids, function(a, b) return C.Smithing.Smelt[a].lvl < C.Smithing.Smelt[b].lvl end)
	local lvl = level("Smithing")
	for _, barId in ipairs(ids) do
		local r = C.Smithing.Smelt[barId]
		local ok = (not r.station or r.station == current.kind) and not r.disabled
		local name = (C.Materials[barId] and C.Materials[barId].name or barId) .. " Bar"
		local right = r.disabled and "not yet" or (r.station and r.station ~= current.kind and (C.Smithing.Stations[r.station] and C.Smithing.Stations[r.station].name or "elsewhere")) or ("lvl " .. r.lvl)
		row(name, right, function()
			clear(detail)
			UI.text("Heading", name, { Size = UDim2.new(1, 0, 0, 34), Parent = detail })
			local txt, okAll = inputsText(r.inputs)
			UI.text("Body", txt, { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 80), TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Parent = detail })
			UI.text("Small", ("Smithing %d · %d xp per bar%s"):format(r.lvl, r.xp, r.residue and (" · %d%% Iron Residue"):format(C.Smithing.IronResidueChance * 100) or ""),
				{ Position = UDim2.fromOffset(0, 124), Size = UDim2.new(1, 0, 0, 18), TextColor3 = lvl >= r.lvl and UI.Color.Muted or UI.Color.Danger, Parent = detail })
			if r.note then UI.text("Small", r.note, { Position = UDim2.fromOffset(0, 144), Size = UDim2.new(1, 0, 0, 36), TextWrapped = true, TextColor3 = UI.Color.Danger, Parent = detail }) end
			local y = 190
			for i, q in ipairs({ 1, 5, 14, 28 }) do
				UI.button(("Smelt %d"):format(q), function()
					local okR, msg = craftRemote:InvokeServer("Smelt", current.part, barId, q)
					if not okR then notice(msg or "That cannot be smelted.", UI.Color.Danger) else notice("Smelting") end
				end, { Position = UDim2.fromOffset(((i - 1) % 2) * 170, y + math.floor((i - 1) / 2) * 44), Size = UDim2.fromOffset(160, 36), Parent = detail }, i == 1 and "primary" or "ghost")
			end
			UI.button("Stop", function() craftRemote:InvokeServer("StopSmelt") end, { Position = UDim2.fromOffset(0, y + 96), Size = UDim2.fromOffset(160, 36), Parent = detail })
		end, ok and lvl >= r.lvl)
	end
end

---------------------------------------------------------------------------
-- Anvil / jeweller's bench
---------------------------------------------------------------------------
local CATS = {
	Anvil = { { "Tools", { "Pickaxe", "Hammer", "Hatchet" } }, { "Weapons", { "Dagger", "Sword", "Mace", "Spear", "Battleaxe" } },
		{ "Armour", { "Helm", "Cuirass", "Gauntlets", "Greaves", "Sabatons" } }, { "Ammo", { "Arrowheads" } } },
	Jeweller = { { "Rings", { "Ring" } }, { "Amulets", { "Amulet" } }, { "Cut gems", { "Gem" } } },
}

local startForge -- defined below

local function showRecipe(typeId, matId, gemId)
	clear(detail)
	local T = C.Smithing.Types[typeId]
	local lvl = T.cut and C.Materials[matId].smith or D.recipeLevel(typeId, matId, gemId)
	local inputs, out = D.forgeInputs(typeId, matId, gemId)
	local name = T.cut and C.Materials[matId].name or (C.Materials[matId].name .. " " .. T.name .. (gemId and (" with " .. C.Materials[gemId].name) or ""))
	UI.text("Heading", name .. (out > 1 and (" x" .. out) or ""), { Size = UDim2.new(1, 0, 0, 34), TextWrapped = true, Parent = detail })
	local txt = inputsText(inputs)
	UI.text("Body", txt, { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 90), TextYAlignment = Enum.TextYAlignment.Top, Parent = detail })
	local my = level("Smithing")
	UI.text("Small", ("Smithing %d · %d hammer strikes · %d xp"):format(lvl, T.hits, T.cut and math.floor(C.Ores[matId].xp * 0.6) or D.forgeXP(typeId, matId, gemId)),
		{ Position = UDim2.fromOffset(0, 134), Size = UDim2.new(1, 0, 0, 18), TextColor3 = my >= lvl and UI.Color.Muted or UI.Color.Danger, Parent = detail })
	if not T.cut then
		local s = D.stats(typeId, matId, gemId, "Common")
		UI.text("Small", "Common: " .. statsText(s), { Position = UDim2.fromOffset(0, 156), Size = UDim2.new(1, 0, 0, 36), TextWrapped = true, Parent = detail })
		UI.text("Caption", "Grade: Poor x0.85 · Common x1 · Fine x1.1 · Superior x1.25 · Masterwork x1.4 · Mythic x1.6", { Position = UDim2.fromOffset(0, 196), Size = UDim2.new(1, 0, 0, 30), TextWrapped = true, Parent = detail })
	end
	if T.note then UI.text("Small", T.note, { Position = UDim2.fromOffset(0, 230), Size = UDim2.new(1, 0, 0, 18), TextColor3 = UI.Color.Danger, Parent = detail }) end
	if T.gems then
		local gy = 256
		UI.text("Caption", "Set a gem (optional)", { Position = UDim2.fromOffset(0, gy), Size = UDim2.new(1, 0, 0, 14), Parent = detail })
		local opts = { { "None", nil } }
		for _, g in ipairs({ "Amethyst", "Sapphire", "Emerald", "Ruby", "Diamond" }) do table.insert(opts, { g, g }) end
		for i, o in ipairs(opts) do
			local b = UI.button(o[1], function() showRecipe(typeId, matId, o[2]) end,
				{ Position = UDim2.fromOffset(((i - 1) % 3) * 118, gy + 18 + math.floor((i - 1) / 3) * 38), Size = UDim2.fromOffset(112, 32), Parent = detail })
			if o[2] == gemId then UI.stroke(b, UI.Color.Accent, 2) end
		end
	end
	UI.button(T.cut and "Cut" or "Forge", function() startForge(typeId, matId, gemId) end,
		{ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.fromOffset(200, 40), Parent = detail }, "primary")
end

local function showForge(kind)
	clear(tabs)
	clear(listFrame)
	clear(detail)
	local cats = CATS[kind]
	local function showCat(i)
		clear(listFrame)
		local my = level("Smithing")
		local entries = {}
		for _, typeId in ipairs(cats[i][2]) do
			local T = C.Smithing.Types[typeId]
			for _, matId in ipairs(T.metals) do
				local lvl = T.cut and C.Materials[matId].smith or D.recipeLevel(typeId, matId)
				table.insert(entries, { typeId = typeId, matId = matId, lvl = lvl, T = T })
			end
		end
		table.sort(entries, function(a, b) if a.lvl ~= b.lvl then return a.lvl < b.lvl end return a.typeId < b.typeId end)
		for _, e in ipairs(entries) do
			local name = e.T.cut and ("Cut " .. C.Materials[e.matId].name) or (C.Materials[e.matId].name .. " " .. e.T.name)
			row(name, "lvl " .. e.lvl, function() showRecipe(e.typeId, e.matId, nil) end, my >= e.lvl)
		end
	end
	for i, cat in ipairs(cats) do
		UI.button(cat[1], function() showCat(i) end, { Size = UDim2.fromOffset(130, 30), LayoutOrder = i, Parent = tabs })
	end
	if kind == "Anvil" then
		UI.button("Repair", function()
			local okQ, cost = craftRemote:InvokeServer("RepairQuote")
			if not okQ or (cost or 0) <= 0 then notice("Nothing needs repair.") return end
			local okR, res = craftRemote:InvokeServer("Repair", current.part)
			if okR then notice(("Repaired for %d g."):format(res), UI.Color.Accent) else notice(res or "That cannot be repaired.", UI.Color.Danger) end
		end, { Size = UDim2.fromOffset(130, 30), LayoutOrder = 99, Parent = tabs }, "primary")
	end
	showCat(1)
end

---------------------------------------------------------------------------
-- Supplier (placeholder components)
---------------------------------------------------------------------------
local function showSupplier()
	clear(tabs)
	clear(listFrame)
	clear(detail)
	local ids = {}
	for id in pairs(C.SupplierTools or {}) do table.insert(ids, id) end
	for id in pairs(C.Components) do table.insert(ids, id) end
	table.sort(ids, function(a, b)
		local ta, tb = C.SupplierTools[a] ~= nil, C.SupplierTools[b] ~= nil
		if ta ~= tb then return ta end
		return a < b
	end)
	for _, id in ipairs(ids) do
		local comp = C.Components[id]
		if not comp then
			local def = D.get(id)
			comp = { name = def and def.name or id, price = C.SupplierTools[id], note = "a starter tool: better pickaxes are forged at an anvil" }
		end
		row(comp.name, ("%d gold"):format(comp.price), function()
			clear(detail)
			UI.text("Heading", comp.name, { Size = UDim2.new(1, 0, 0, 34), Parent = detail })
			local isTool = C.SupplierTools[id] ~= nil
			local blurb = isTool and ("A starter tool. Better pickaxes are forged at an anvil. You have " .. have(id) .. ".")
				or ("Placeholder until " .. comp.note:gsub(" %(not built yet%)", "") .. " exists. You have " .. have("Comp_" .. id) .. ".")
			UI.text("Small", blurb, { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 40), TextWrapped = true, Parent = detail })
			for i, q in ipairs(isTool and { 1 } or { 1, 10 }) do
				UI.button(("Buy %d (%d gold)"):format(q, q * comp.price), function()
					local okB, msg = craftRemote:InvokeServer("BuyComp", current.part, id, q)
					if okB then notice(("Bought %d %s."):format(q, comp.name)) else notice(msg or "That cannot be bought.", UI.Color.Danger) end
				end, { Position = UDim2.fromOffset((i - 1) * 180, 96), Size = UDim2.fromOffset(170, 36), Parent = detail }, i == 1 and "primary" or "ghost")
			end
		end)
	end
end

local function open(part, kind)
	current.part, current.kind = part, kind
	local st = C.Smithing.Stations[kind]
	title.Text = kind == "Supplier" and "Smithy supplier" or (st and st.name or kind)
	sub.Text = string.upper(("Smithing %d · %d gold"):format(level("Smithing"), player:GetAttribute("Gold") or 0))
	win.Visible = true
	UI.setOverlay("CraftForge", true)
	if kind == "Supplier" then showSupplier()
	elseif st and st.does == "smelt" then showSmelt()
	elseif st and st.does == "forge" then showForge("Anvil")
	elseif st and st.does == "jewel" then showForge("Jeweller") end
end

---------------------------------------------------------------------------
-- Forging minigame
---------------------------------------------------------------------------
local game_ = UI.panel({ Name = "Forging", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -130), Size = UDim2.fromOffset(640, 190), Visible = false, Parent = root })
UI.padding(game_, 14, 18)
local gTitle = UI.text("Heading", "Heat", { Size = UDim2.new(1, 0, 0, 30), Parent = game_ })
local gHint = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 14), Parent = game_ })
local gField = UI.new("Frame", { Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, Parent = game_ })
UI.corner(gField)
UI.stroke(gField, UI.Color.Line)
local band = UI.new("Frame", { Size = UDim2.new(0.2, 0, 1, 0), BackgroundColor3 = UI.Color.Alarm, BackgroundTransparency = 0.6, BorderSizePixel = 0, Parent = gField })
local needle = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = UI.Color.Ink, BorderSizePixel = 0, Parent = gField })
local marksFrame = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gField })
local gScore = UI.text("Small", "", { Position = UDim2.fromOffset(0, 128), Size = UDim2.new(1, 0, 0, 18), Parent = game_ })
local bellowsBtn = UI.button("Bellows", nil, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(150, 34), Parent = game_ }, "primary")

local run = nil -- { plan, t0, presses, hits, release, holding, downAt, part, beatIdx }
local bindKeys -- set below

local function runT() return run and (os.clock() - run.t0) or 0 end

local function workPiece(part)
	-- the glowing metal on the anvil (local only)
	local p = Instance.new("Part")
	p.Name = "WorkPiece"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Size = Vector3.new(0.5, 0.25, 1.6)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromHex("#7a3a1a")
	p.CFrame = part.CFrame * CFrame.new(0, part.Size.Y / 2 + 0.15, 0)
	p.Parent = workspace
	return p
end

local function sparks(at, n)
	local a = Instance.new("Attachment")
	a.WorldPosition = at
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#ffb347"))
	e.LightEmission = 1
	e.Lifetime = NumberRange.new(0.2, 0.45)
	e.Speed = NumberRange.new(8, 16)
	e.SpreadAngle = Vector2.new(80, 80)
	e.Acceleration = Vector3.new(0, -30, 0)
	e.Size = NumberSequence.new(0.18, 0)
	e.Rate = 0
	e.Parent = a
	e:Emit(n or 14)
	Debris:AddItem(a, 1)
end

local function snd(id, speed, parent)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1
	s.Volume = 0.45
	s.Parent = parent or workspace
	s:Play()
	Debris:AddItem(s, 3)
end

local function phaseOf(t)
	local p = run.plan
	if p.heat and t < p.heat.t1 then return "heat" end
	if p.quench and (t >= p.quench.t0 - 0.4 or #p.beats == 0) then return "quench" end
	return "hammer"
end

local function press(down)
	if not run then return end
	local t = runT()
	local ph = phaseOf(t)
	if ph == "heat" then
		if down and not run.holding then
			run.holding, run.downAt = true, t
		elseif not down and run.holding then
			run.holding = false
			table.insert(run.presses, { run.downAt, t })
		end
		ANIM.localPhase("heat", down)
	elseif ph == "quench" then
		if down then
			run.lifted = true
			ANIM.localPhase("quench", false)
		elseif run.lifted and not run.release and t >= run.plan.quench.t0 then
			run.release = t
			ANIM.localPhase("quench", true)
			snd(C.Sounds.Quench, 1, run.piece)
			local q = D.quenchScore(run.plan, t)
			gScore.Text = q >= 0.99 and "PERFECT QUENCH" or (q > 0.2 and "Good quench" or "The quench was off")
		end
	end
end

local function strike(x)
	if not run then return end
	local t = runT()
	if phaseOf(t) ~= "hammer" then return end
	-- keyboard / gamepad strike at the mark that is due
	if not x then
		local best, bd
		for _, b in ipairs(run.plan.beats) do
			local d = math.abs(b.t - t)
			if not bd or d < bd then best, bd = b, d end
		end
		x = best and best.x or 0.5
	end
	table.insert(run.hits, { t, x })
	ANIM.tap()
	if run.part then sparks(run.part.Position + Vector3.new(0, run.part.Size.Y / 2 + 0.3, 0), 16) end
	snd(C.Sounds.Hammer, 1.6 + math.random() * 0.2, run.piece)
	local sc, marks = D.hammerScore(run.plan, run.hits)
	local last = 0
	for i, m in ipairs(marks) do if m ~= "miss" or run.plan.beats[i].t < t + 0.2 then last = i end end
	local m = marks[last] or "miss"
	gScore.Text = string.upper(m)
	gScore.TextColor3 = m == "perfect" and UI.Color.Ink or (m == "good" and UI.Color.InkSoft or UI.Color.Alarm)
end

local function finish()
	if not run then return end
	local r = run
	run = nil
	bindKeys(false)
	game_.Visible = false
	UI.setOverlay("CraftForgeGame", false)
	if r.holding then table.insert(r.presses, { r.downAt, os.clock() - r.t0 }) end
	if r.piece then r.piece:Destroy() end
	ANIM.localPhase(nil, nil)
	if r.onDone then -- the recipe book plays this run: hand back the raw inputs
		r.onDone({ presses = r.presses, hits = r.hits, release = r.release })
		return
	end
	local ok, res = craftRemote:InvokeServer("ForgeFinish", { presses = r.presses, hits = r.hits, release = r.release })
	if ok and type(res) == "table" then
		local def = D.get(res.id)
		local gradeColor = res.grade and Color3.fromHex(C.Smithing.Grades[res.grade].color) or UI.Color.Ink
		notice(("%s%s  (score %d)"):format(def and def.name or res.id, res.count > 1 and (" x" .. res.count) or "", res.score), gradeColor)
	else
		notice(res or "The work was spoiled.", UI.Color.Danger)
	end
	if current.part then open(current.part, current.kind) end
end

local function playRun(info, part, onDone)
	local plan = D.forgePlan(info.seed, info.hits, info.jewel)
	run = { plan = plan, t0 = os.clock(), presses = {}, hits = {}, holding = false, part = part, piece = part and workPiece(part), onDone = onDone }
	game_.Visible = true
	UI.setOverlay("CraftForgeGame", true)
	bindKeys(true)
	clear(marksFrame)
	run.markUI = {}
	for i, b in ipairs(plan.beats) do
		local mk = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(b.x, 0.5), Size = UDim2.fromOffset(18, 18), Active = false,
			BackgroundColor3 = UI.Color.Accent, BorderSizePixel = 0, Visible = false, Parent = marksFrame })
		UI.corner(mk, 9)
		local ring = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(60, 60), BackgroundTransparency = 1, Parent = mk })
		UI.corner(ring, 30)
		UI.stroke(ring, UI.Color.AccentHi, 2)
		run.markUI[i] = { mk = mk, ring = ring }
	end
end

startForge = function(typeId, matId, gemId)
	local ok, info = craftRemote:InvokeServer("ForgeBegin", current.part, typeId, matId, gemId)
	if not ok then notice(info or "That cannot be forged.", UI.Color.Danger) return end
	win.Visible = false
	UI.setOverlay("CraftForge", false)
	playRun(info, current.part, nil)
end

-- the recipe book asks for a forging run and waits for its raw inputs
local forgeRun = Instance.new("BindableFunction")
forgeRun.Name = "ForgeRun"
forgeRun.OnInvoke = function(info, part)
	if run then return nil end
	local result
	local doneEv = Instance.new("BindableEvent")
	playRun(info, part, function(inputs)
		result = inputs
		doneEv:Fire()
	end)
	doneEv.Event:Wait()
	doneEv:Destroy()
	return result
end
forgeRun.Parent = script

-- mouse / touch on the field: a strike at that x
gField.InputBegan:Connect(function(input)
	if not run then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local t = runT()
		local ph = phaseOf(t)
		if ph == "hammer" then
			local x = (input.Position.X - gField.AbsolutePosition.X) / math.max(1, gField.AbsoluteSize.X)
			strike(math.clamp(x, 0, 1))
		else
			press(true)
		end
	end
end)
gField.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then press(false) end
end)
bellowsBtn.MouseButton1Down:Connect(function() press(true) end)
bellowsBtn.MouseButton1Up:Connect(function() press(false) end)

-- Space / A / R2 drive the minigame (and do not jump while it runs)
local ContextActionService = game:GetService("ContextActionService")
bindKeys = function(on)
	if not on then
		ContextActionService:UnbindAction("ForgeInput")
		return
	end
	ContextActionService:BindActionAtPriority("ForgeInput", function(_, state)
		if not run then return Enum.ContextActionResult.Pass end
		if state == Enum.UserInputState.Begin then
			if phaseOf(runT()) == "hammer" then strike(nil) else press(true) end
		elseif state == Enum.UserInputState.End then
			press(false)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 60, Enum.KeyCode.Space, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2)
end

RunService.RenderStepped:Connect(function()
	if not run then return end
	local t = runT()
	local p = run.plan
	local ph = phaseOf(t)
	bellowsBtn.Visible = ph ~= "hammer"
	bellowsBtn.Label.Text = ph == "heat" and "BELLOWS" or "LIFT / RELEASE"
	if ph == "heat" then
		gTitle.Text = "1 · Heat"
		gHint.Text = string.upper("Hold to pump the bellows: keep the glow in the band")
		local c = D.heatBand(p, t)
		local w = C.Smithing.Minigame.Heat.BandWidth
		band.Visible = true
		band.Position = UDim2.fromScale(c - w / 2, 0)
		band.Size = UDim2.fromScale(w, 1)
		local presses = table.clone(run.presses)
		if run.holding then table.insert(presses, { run.downAt, t + 1 }) end
		local temp = D.heatTemp(p, presses, t)
		needle.Visible = true
		needle.Position = UDim2.fromScale(temp, 0)
		local inside = math.abs(temp - c) <= w / 2
		needle.BackgroundColor3 = inside and UI.Color.Ink or UI.Color.InkSoft
		if run.piece then run.piece.Color = Color3.fromHex("#5a2a10"):Lerp(Color3.fromHex("#ffd27a"), temp) end
		for _, m in pairs(run.markUI) do m.mk.Visible = false end
	elseif ph == "hammer" then
		gTitle.Text = p.jewel and "Set the stones" or "2 · Hammer"
		gHint.Text = string.upper(UI.isGamepad() and "A strikes as each ring closes" or (UI.isTouch() and "Tap each mark as its ring closes" or "Click each mark as its ring closes (or Space)"))
		band.Visible = false
		needle.Visible = false
		for i, b in ipairs(p.beats) do
			local m = run.markUI[i]
			local dt = b.t - t
			m.mk.Visible = dt < 1.2 and dt > -0.35
			if m.mk.Visible then
				local s = math.clamp(dt / 1.2, 0, 1)
				m.ring.Size = UDim2.fromOffset(18 + s * 70, 18 + s * 70)
			end
		end
	else
		gTitle.Text = "3 · Quench"
		gHint.Text = string.upper("Hold to lift, release in the gilt zone")
		for _, m in pairs(run.markUI) do m.mk.Visible = false end
		local q = p.quench
		local wq = C.Smithing.Minigame.Quench.Window
		band.Visible = true
		band.Position = UDim2.fromScale(q.target - wq / 2, 0)
		band.Size = UDim2.fromScale(wq, 1)
		local pos = math.clamp((t - q.t0) / q.sweep, 0, 1)
		needle.Visible = true
		needle.Position = UDim2.fromScale(pos, 0)
		if run.piece then run.piece.Color = Color3.fromHex("#ffd27a"):Lerp(Color3.fromHex("#3a3c3f"), run.release and 1 or pos * 0.3) end
	end
	if t > p.length + 0.25 then finish() end
end)

---------------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------------
craftEvent.OnClientEvent:Connect(function(kind, a, b)
	if kind == "OpenStation" then
		-- the shared recipe book (CraftBookClient) opens stations now
		if not script.Parent:FindFirstChild("CraftBookClient") then open(a, b) end
	elseif kind == "OpenSupplier" then open(a, "Supplier")
	elseif kind == "Smelted" then
		if win.Visible and current.kind and C.Smithing.Stations[current.kind] and C.Smithing.Stations[current.kind].does == "smelt" then
			sub.Text = string.upper(("Smelted %d %s bars"):format(b, C.Materials[a] and C.Materials[a].name or a))
		end
		local f = current.part
		if f then sparks(f.Position + Vector3.new(0, 1, 0), 6) end
	elseif kind == "SmeltDone" then
		notice(("Smelted %d %s bar%s."):format(b, C.Materials[a] and C.Materials[a].name or a, b == 1 and "" or "s"))
	end
end)

-- walk away: close
RunService.Heartbeat:Connect(function()
	if win.Visible and current.part then
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not r or (r.Position - current.part.Position).Magnitude > 16 then close() end
	end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if win.Visible and (input.KeyCode == Enum.KeyCode.ButtonB or (input.KeyCode == Enum.KeyCode.Escape)) then close() end
end)
]==========])
put("StarterPlayer.StarterPlayerScripts.MarketClient", "LocalScript", 2040926824, [==========[
-- Elysium: Ringbearers — The Trade Ledger and the merchant (client)
-- Put this LocalScript in StarterPlayerScripts, named "MarketClient".
--
-- Opens at a market hall's counter (Trade) or its merchant table (Sell).
-- Search items, see the guide price, best buy / sell, a 30-day price chart and
-- recent trades, place buy or sell orders, and manage your open orders and
-- their collection boxes. Everything is decided on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Craft = ReplicatedStorage:WaitForChild("Craft")
local D = require(Craft:WaitForChild("CraftData"))
local C = D.C
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local craftEvent = ReplicatedStorage:WaitForChild("CraftEvent")
local craftRemote = ReplicatedStorage:WaitForChild("CraftRemote")

local root = UI.screen("CraftMarket", 13)
local inv = { bag = {}, bar = {} }
ReplicatedStorage:WaitForChild("InventoryRemote").OnClientEvent:Connect(function(kind, data)
	if kind == "Sync" and type(data) == "table" then inv = data end
end)

local function call(action, ...)
	local res = table.pack(pcall(function(...) return craftRemote:InvokeServer(action, ...) end, ...))
	if not res[1] then return false, "No answer." end
	return table.unpack(res, 2, res.n)
end

-- news goes to the shared toast stack on the right edge
local function notice(text, color)
	UI.toast("Market", text, nil, color == UI.Color.Danger and "warn" or nil)
end

local function clear(f)
	for _, c in ipairs(f:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
end

local function fmt(n)
	n = math.floor(n or 0)
	local s = tostring(n)
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local win = UI.panel({ Name = "Market", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0), Size = UDim2.fromOffset(1000, 620), Visible = false, Parent = root })
UI.padding(win, 18, 22)
local title = UI.text("Title", C.Market.Name, { Size = UDim2.new(1, -140, 0, 44), Parent = win })
local goldText = UI.text("Number", "", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(0.5, 0, 0, 18), Parent = win })
local closeBtn = UI.button("Close", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(110, 34), Parent = win })
local tabRow = UI.new("Frame", { Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, Parent = win })
UI.list(tabRow, 6, Enum.FillDirection.Horizontal)
local body = UI.new("Frame", { Position = UDim2.fromOffset(0, 110), Size = UDim2.new(1, 0, 1, -110), BackgroundTransparency = 1, Parent = win })

local mode = "market" -- market | merchant
local function close()
	win.Visible = false
	UI.setOverlay("CraftMarket", false)
end
closeBtn.Activated:Connect(close)

local function refreshGold()
	goldText.Text = ("%s GOLD"):format(fmt(player:GetAttribute("Gold") or 0))
end
player:GetAttributeChangedSignal("Gold"):Connect(refreshGold)

local function scroller(parent, pos, size)
	local s = UI.new("ScrollingFrame", {
		Position = pos, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4,
		ScrollBarImageColor3 = UI.Color.LineHi, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = parent,
	})
	UI.list(s, 4)
	return s
end

local function rowButton(parent, cols, onClick, h)
	local b = UI.new("TextButton", {
		AutoButtonColor = false, Size = UDim2.new(1, -6, 0, h or 32), BackgroundColor3 = UI.Color.Panel2, BackgroundTransparency = 0.25,
		BorderSizePixel = 0, Text = "", Parent = parent,
	})
	UI.corner(b)
	UI.stroke(b, UI.Color.Line)
	UI.selectable(b)
	local x = 0
	for _, c in ipairs(cols) do
		UI.text(c[3] or "Small", c[1], {
			Position = UDim2.new(x, 8, 0, 0), Size = UDim2.new(c[2], -8, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = c[4] or UI.Color.Ink, TextXAlignment = c[5] or Enum.TextXAlignment.Left, Parent = b,
		})
		x += c[2]
	end
	if onClick then b.Activated:Connect(onClick) end
	return b
end

local function input(parent, placeholder, pos, size)
	local box = UI.new("TextBox", {
		Position = pos, Size = size, BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, ClearTextOnFocus = false,
		FontFace = UI.Font.Body, TextSize = 15, TextColor3 = UI.Color.Ink, PlaceholderText = placeholder, PlaceholderColor3 = UI.Color.Muted,
		Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = parent,
	})
	UI.corner(box)
	UI.stroke(box, UI.Color.Line)
	UI.padding(box, 0, 8)
	return box
end

---------------------------------------------------------------------------
-- Price chart (30 days): bars for volume, a line of dots for price
---------------------------------------------------------------------------
local function chart(parent, hist, guide)
	local f = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = UI.Color.Panel2, BackgroundTransparency = 0.3, BorderSizePixel = 0, Parent = parent })
	UI.corner(f)
	local maxP, maxV = guide or 1, 1
	for _, h in ipairs(hist) do
		maxP = math.max(maxP, h.p)
		maxV = math.max(maxV, h.v)
	end
	maxP *= 1.15
	local n = #hist
	-- guide line
	local gy = 1 - (guide or 0) / maxP
	UI.new("Frame", { Position = UDim2.new(0, 0, gy, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = UI.Color.InkFaint, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = f })
	for i, h in ipairs(hist) do
		local x = (i - 0.5) / n
		if h.v > 0 then
			UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(x, 0, 1, 0), Size = UDim2.new(0.6 / n, 0, 0.3 * h.v / maxV, 0),
				BackgroundColor3 = UI.Color.InkSoft, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = f })
			UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, 0, 1 - h.p / maxP, 0), Size = UDim2.fromOffset(3, 7),
				BackgroundColor3 = UI.Color.Ink, BorderSizePixel = 0, Parent = f })
		end
	end
	UI.text("Caption", "30 days · dots: average price · bars: volume · line: guide", { Position = UDim2.fromOffset(6, 2), Size = UDim2.new(1, -12, 0, 14), Parent = f })
	return f
end

---------------------------------------------------------------------------
-- Market tab: search + detail + order form
---------------------------------------------------------------------------
local showMarket, showOrders, showMerchant
local selected = nil

local function showDetail(panel, id)
	clear(panel)
	local ok, d = call("MarketDetail", id)
	if not ok or type(d) ~= "table" then
		UI.text("Body", "Could not read that ledger.", { Parent = panel })
		return
	end
	local def = D.get(id)
	local rarity = def and UI.Rarity[def.rarity]
	UI.text("Heading", d.name, { Size = UDim2.new(1, 0, 0, 30), TextColor3 = rarity and rarity.color or UI.Color.Ink, TextTruncate = Enum.TextTruncate.AtEnd, Parent = panel })
	UI.text("Small", ("%sGuide %s · best buy %s · best sell %s"):format(rarity and (rarity.name .. " · ") or "", fmt(d.guide), d.bestBuy and fmt(d.bestBuy) or "—", d.bestSell and fmt(d.bestSell) or "—"),
		{ Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 18), Parent = panel })
	UI.text("Caption", ("Waiting to buy %d · to sell %d · you have %d · buy limit %d of %d / %dh · merchant pays %d"):format(d.depthBuy or 0, d.depthSell or 0, d.have, d.limitLeft, d.limit, C.Market.BuyLimitHours, d.npc),
		{ Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 14), TextWrapped = true, Parent = panel })
	local ch = chart(panel, d.history, d.guide)
	ch.Position = UDim2.fromOffset(0, 74)
	-- order form
	local y = 204
	local side = "buy"
	local sideBtns = {}
	local function paintSide()
		for s, b in pairs(sideBtns) do
			-- the current toggle: wine-wash ground, ink text
			b.BackgroundColor3 = UI.Color.Wine
			b.BackgroundTransparency = s == side and UI.Alpha.Wash or 1
			b.Label.TextColor3 = s == side and UI.Color.Ink or UI.Color.InkSoft
		end
	end
	sideBtns.buy = UI.button("Buy", function() side = "buy" paintSide() end, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(90, 32), Parent = panel })
	sideBtns.sell = UI.button("Sell", function() side = "sell" paintSide() end, { Position = UDim2.fromOffset(96, y), Size = UDim2.fromOffset(90, 32), Parent = panel })
	paintSide()
	local qty = input(panel, "Quantity", UDim2.fromOffset(196, y), UDim2.fromOffset(110, 32))
	qty.Text = "1"
	local price = input(panel, "Price each", UDim2.fromOffset(312, y), UDim2.fromOffset(120, 32))
	price.Text = tostring(d.guide)
	local total = UI.text("Caption", "", { Position = UDim2.fromOffset(0, y + 38), Size = UDim2.new(1, 0, 0, 14), Parent = panel })
	local function updTotal()
		local q, p = tonumber(qty.Text) or 0, tonumber(price.Text) or 0
		local t = q * p
		total.Text = side == "sell" and ("Total %s · after %d%% tax %s · price %d to %d"):format(fmt(t), C.Market.Tax * 100, fmt(math.floor(t * (1 - C.Market.Tax))), d.min, d.max)
			or ("Total %s (held until filled) · price %d to %d"):format(fmt(t), d.min, d.max)
	end
	qty:GetPropertyChangedSignal("Text"):Connect(updTotal)
	price:GetPropertyChangedSignal("Text"):Connect(updTotal)
	for _, b in pairs(sideBtns) do b.Activated:Connect(updTotal) end
	updTotal()
	local placing = false
	UI.button("Place order", function()
		if placing then return end
		placing = true
		local okP, r = call("MarketPlace", id, side, tonumber(qty.Text), tonumber(price.Text))
		placing = false
		if okP then
			notice(r and r.filled and r.filled > 0 and ("Order placed: %d filled at once. Collect it under My orders."):format(r.filled) or "Order placed.", UI.Color.Accent)
			showDetail(panel, id)
		else
			notice(r or "Order refused.", UI.Color.Danger)
		end
	end, { Position = UDim2.fromOffset(440, y), Size = UDim2.fromOffset(150, 32), Parent = panel }, "primary")
	-- recent trades
	local ly = y + 60
	UI.text("Label", "Recent trades", { Position = UDim2.fromOffset(0, ly), Size = UDim2.new(1, 0, 0, 16), Parent = panel })
	for i, tr in ipairs(d.log or {}) do
		UI.text("Small", ("%s  x%d at %s"):format(os.date("!%d %b %H:%M", tr.t), tr.q, fmt(tr.p)), { Position = UDim2.fromOffset(0, ly + 4 + i * 18), Size = UDim2.new(1, 0, 0, 16), TextColor3 = UI.Color.Muted, Parent = panel })
	end
end

showMarket = function()
	clear(body)
	local search = input(body, "Search items (ore, bar, sword, ruby ...)", UDim2.fromOffset(0, 0), UDim2.new(0.42, -8, 0, 34))
	local list = scroller(body, UDim2.fromOffset(0, 42), UDim2.new(0.42, -8, 1, -42))
	local panel = UI.new("Frame", { Position = UDim2.new(0.42, 8, 0, 0), Size = UDim2.new(0.58, -8, 1, 0), BackgroundTransparency = 1, Parent = body })
	local function run(q)
		clear(list)
		local ok, res = call("MarketSearch", q)
		if not ok or type(res) ~= "table" then
			UI.text("Small", tostring(res or "No answer."), { Parent = list })
			return
		end
		rowButton(list, { { "ITEM", 0.55, "Caption" }, { "GUIDE", 0.15, "Caption" }, { "BUY", 0.15, "Caption" }, { "SELL", 0.15, "Caption" } }, nil, 20)
		for _, e in ipairs(res) do
			local r = UI.Rarity[e.rarity]
			rowButton(list, { { (r and r.name ~= "Common") and (e.name .. "  ·  " .. r.name) or e.name, 0.55, "Small", r and r.color or UI.Color.Ink }, { fmt(e.guide), 0.15 }, { e.bb > 0 and fmt(e.bb) or "—", 0.15 }, { e.bs > 0 and fmt(e.bs) or "—", 0.15 } },
				function()
					selected = e.id
					showDetail(panel, e.id)
				end)
		end
	end
	search.FocusLost:Connect(function() run(search.Text) end)
	run("")
	if selected then showDetail(panel, selected) end
end

---------------------------------------------------------------------------
-- My orders
---------------------------------------------------------------------------
showOrders = function()
	clear(body)
	local list = scroller(body, UDim2.fromOffset(0, 44), UDim2.new(1, 0, 1, -44))
	UI.button("Collect all", function()
		local ok, r = call("MarketCollect", nil)
		if ok and type(r) == "table" then notice(("Collected %d items and %s g."):format(r.items, fmt(r.gold)), UI.Color.Accent) end
		showOrders()
	end, { Size = UDim2.fromOffset(160, 34), Parent = body }, "primary")
	local ok, orders = call("MarketMine")
	if not ok or type(orders) ~= "table" then return end
	if #orders == 0 then UI.text("Body", "No open orders.", { Parent = list }) end
	for _, o in ipairs(orders) do
		local def = D.get(o.item)
		local status = o.pending and "waiting for the ledger" or (o.cancelled and "cancelled" or (o.filled >= o.qty and "complete" or ("%d / %d filled"):format(o.filled, o.qty)))
		local box = (o.collItems > 0 or o.collGold > 0) and ("box: %d items, %s gold"):format(o.collItems, fmt(o.collGold)) or ""
		local r = rowButton(list, {
			{ string.upper(o.side), 0.07, "Label", o.side == "buy" and UI.Color.Verdigris or UI.Color.InkSoft },
			{ def and def.name or o.item, 0.33 }, { ("x%d @ %s"):format(o.qty, fmt(o.price)), 0.14 }, { status, 0.18, "Small", UI.Color.Muted }, { box, 0.28, "Small", UI.Color.Ink },
		}, nil, 38)
		if not o.pending then
			UI.button("Collect", function()
				local okC, res = call("MarketCollect", o.id)
				if okC and type(res) == "table" then notice(("Collected %d items and %s g."):format(res.items or 0, fmt(res.gold or 0)), UI.Color.Accent)
				elseif not okC then notice(res or "Could not collect.", UI.Color.Danger) end
				showOrders()
			end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -96, 0.5, 0), Size = UDim2.fromOffset(84, 28), Parent = r })
			if not o.cancelled and o.filled < o.qty then
				UI.button("Cancel", function()
					local okX, res = call("MarketCancel", o.id)
					if not okX then notice(res or "Could not cancel.", UI.Color.Danger) end
					showOrders()
				end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(84, 28), Parent = r })
			end
		end
	end
end

---------------------------------------------------------------------------
-- Merchant (NPC floor)
---------------------------------------------------------------------------
showMerchant = function()
	clear(body)
	UI.text("Small", ("The merchant buys crafting goods at %d%% of the guide price and never sells. Better prices on the ledger."):format(C.Market.NpcBuyRatio * 100),
		{ Size = UDim2.new(1, 0, 0, 18), Parent = body })
	local list = scroller(body, UDim2.fromOffset(0, 28), UDim2.new(1, 0, 1, -28))
	local counts = {}
	for _, l in ipairs({ inv.bag or {}, inv.bar or {} }) do
		for _, s in ipairs(l) do
			if type(s) == "table" and not s.dur and D.category(s.id) and D.guideValue(s.id) > 0 then counts[s.id] = (counts[s.id] or 0) + s.count end
		end
	end
	local any = false
	for id, n in pairs(counts) do
		any = true
		local def = D.get(id)
		local r = rowButton(list, { { def.name, 0.45 }, { ("x%d"):format(n), 0.1 }, { "", 0.45 } }, nil, 38)
		local each = math.floor(D.guideValue(id) * C.Market.NpcBuyRatio)
		for i, q in ipairs({ 1, n }) do
			if i == 1 or n > 1 then
				UI.button(i == 1 and "Sell 1" or ("Sell all"), function()
					local ok, res = call("MerchantSell", id, q)
					if ok then notice(("Sold for %s g."):format(fmt(res)), UI.Color.Accent) else notice(res or "The merchant refused.", UI.Color.Danger) end
					task.wait(0.3)
					showMerchant()
				end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6 - (2 - i) * 96, 0.5, 0), Size = UDim2.fromOffset(88, 28), Parent = r })
			end
		end
		UI.text("Caption", ("~%d each"):format(each), { Position = UDim2.new(0.55, 0, 0, 0), Size = UDim2.new(0.2, 0, 1, 0), Parent = r })
	end
	if not any then UI.text("Body", "You carry nothing the merchant wants.", { Position = UDim2.fromOffset(0, 30), Parent = body }) end
end

local function open(kind)
	mode = kind
	clear(tabRow)
	refreshGold()
	win.Visible = true
	UI.setOverlay("CraftMarket", true)
	if kind == "merchant" then
		title.Text = "Merchant"
		showMerchant()
	else
		title.Text = C.Market.Name
		UI.button("Market", function() showMarket() end, { Size = UDim2.fromOffset(130, 30), LayoutOrder = 1, Parent = tabRow })
		UI.button("My orders", function() showOrders() end, { Size = UDim2.fromOffset(130, 30), LayoutOrder = 2, Parent = tabRow })
		showMarket()
	end
end

local openedAt
craftEvent.OnClientEvent:Connect(function(kind, part)
	if kind == "OpenMarket" then openedAt = part open("market")
	elseif kind == "OpenMerchant" then openedAt = part open("merchant") end
end)

RunService.Heartbeat:Connect(function()
	if win.Visible and openedAt then
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not r or (r.Position - openedAt.Position).Magnitude > 18 then close() end
	end
end)
UserInputService.InputBegan:Connect(function(input)
	if win.Visible and input.KeyCode == Enum.KeyCode.ButtonB then close() end
end)
]==========])

local text = table.concat(report, "\n")
local out = game:GetService("ServerStorage"):FindFirstChild("DesignInstallReport3") or Instance.new("StringValue")
out.Name = "DesignInstallReport3"
out.Value = text
out.Parent = game:GetService("ServerStorage")
print("Elysium design system, part 3:\n" .. text)

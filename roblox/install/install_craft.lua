-- Elysium mining, smithing and Trade Ledger installer. Run in Studio (Edit mode).
-- Writes:
--   ReplicatedStorage.Craft: CraftConfig, CraftData, PickaxeModels, CraftAnim (ModuleScripts)
--   ServerScriptService: CraftService, CraftWorld, MiningService, SmithingService,
--     MarketService, CraftTests (ModuleScripts), CraftServer (Script)
--   StarterPlayerScripts: CraftClient, ForgeClient, MarketClient (LocalScripts)
-- Patches (each once, marked [ElysiumCraft]; all-or-nothing per script):
--   ItemData        crafting items + forged ids (and forged armor in EquipmentData)
--   GameServer      craft save data, tool wear in saves, session-locked load/save
--                   with a per-player save queue, market replay on Play, lock
--                   release on leave and shutdown, CraftService hookup
--   CharacterLayers the mining / smithing pose layer
--   ElysiumUI       icons for ore, bars, gems, components, tools, arrowheads
-- Safe to rerun: modules are rewritten, patches are skipped when present.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local report = {}

local function put(parent, class, name, source)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= class then s:Destroy() s = nil end
	if not s then
		s = Instance.new(class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = source
	table.insert(report, "wrote " .. s:GetFullName() .. " (" .. #source .. ")")
end

local craft = RS:FindFirstChild("Craft")
if craft and not craft:IsA("Folder") then craft:Destroy() craft = nil end
if not craft then
	craft = Instance.new("Folder")
	craft.Name = "Craft"
	craft.Parent = RS
end
put(craft, "ModuleScript", "CraftConfig", [==========[-- Elysium: Ringbearers — mining, smithing and market numbers (shared)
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
	Order = { "Mining", "Smithing" },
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
C.SupplierTools = { ["Pickaxe_Copper@Common"] = 30 }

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
		Order = { "Poor", "Common", "Fine", "Superior", "Masterwork", "Mythic" },
		Poor = { mult = 0.85, min = 0, color = "#8a8172" },
		Common = { mult = 1.0, min = 35, color = "#b9ad95" },
		Fine = { mult = 1.1, min = 60, color = "#7c9c84" },
		Superior = { mult = 1.25, min = 75, color = "#6f8fa6" },
		Masterwork = { mult = 1.4, min = 87, color = "#c9a14a" },
		Mythic = { mult = 1.6, min = 95, color = "#b07cc6" },
		-- grade roll = minigame score (0-100) + clamp((level - recipe level) * LevelBonus, 0, LevelBonusMax) + random(-Noise, Noise)
		LevelBonus = 0.4, LevelBonusMax = 12, Noise = 4,
		MythicMinScore = 92, MythicMinLevel = 80, -- Mythic needs a near-perfect run at high level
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
put(craft, "ModuleScript", "CraftData", [==========[-- Elysium: Ringbearers — crafting items, levels and formulas (shared)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "CraftData".
--
-- Builds every crafting item from CraftConfig and merges it into ItemData:
--   Ore_<Ore>                raw ore / rough gem / obsidian, as mined
--   Bar_<Material>           smelted bars and alloys
--   Gem_<Gem>                cut gems
--   Comp_<Component>         placeholder components (debug vendor)
--   IronResidue              smelting by-product
--   <Type>_<Material>[_<Gem>]@<Grade>   forged items. The grade is part of the
--                            item's identity: separate stacks, separate market books.
-- Forged ids are resolved on demand (ItemData.Items has an __index hook), so
-- the thousands of combinations never have to be listed.
--
-- Also holds the shared formulas (xp curve, success chances, stats, minigame
-- scoring) so the client can preview what the server decides.

local Craft = script.Parent
local C = require(Craft:WaitForChild("CraftConfig"))

local D = { C = C }

local function hex(s) return Color3.fromHex(s) end

---------------------------------------------------------------------------
-- XP curve
---------------------------------------------------------------------------
local XP = { [1] = 0 }
do
	local cv = C.Skills.Curve
	local pts = 0
	for l = 1, C.Skills.MaxLevel - 1 do
		pts += math.floor(l + cv.A * 2 ^ (l / cv.B))
		XP[l + 1] = math.floor(pts / cv.D)
	end
end
D.XPTable = XP
function D.xpForLevel(l) return XP[math.clamp(l, 1, C.Skills.MaxLevel)] end
function D.levelForXp(xp)
	xp = xp or 0
	local lo, hi = 1, C.Skills.MaxLevel
	while lo < hi do
		local mid = math.ceil((lo + hi) / 2)
		if XP[mid] <= xp then lo = mid else hi = mid - 1 end
	end
	return lo
end

---------------------------------------------------------------------------
-- Material helpers
---------------------------------------------------------------------------
function D.props(matId)
	local m = C.Materials[matId]
	if not m then return nil end
	local p = {}
	for i, n in ipairs(C.PropNames) do p[n] = m.props[i] end
	p.BaseValue = D.materialValue(matId)
	return p
end

local valueCache = {}
-- guide value of one unit of an item id from config (ores, bars, comps)
function D.baseValue(id)
	if valueCache[id] then return valueCache[id] end
	local v = 0
	local ore = id:match("^Ore_(.+)$")
	local bar = id:match("^Bar_(.+)$")
	local gem = id:match("^Gem_(.+)$")
	local comp = id:match("^Comp_(.+)$")
	if ore and C.Ores[ore] then
		v = C.Ores[ore].value
	elseif bar and C.Smithing.Smelt[bar] then
		for inId, n in pairs(C.Smithing.Smelt[bar].inputs) do v += D.baseValue(inId) * n end
		v = math.floor(v * C.Smithing.BarValueMarkup + 0.5)
	elseif gem and C.Ores[gem] then
		v = math.floor(C.Ores[gem].value * 1.4 + 0.5)
	elseif comp and C.Components[comp] then
		v = C.Components[comp].price
	elseif C.ByProducts[id] then
		v = C.ByProducts[id].value
	end
	valueCache[id] = v
	return v
end

-- value of one unit of a material as used in forging (bar, cut gem, obsidian)
function D.materialItem(matId)
	if C.Materials[matId] and C.Materials[matId].gem then return "Gem_" .. matId end
	if matId == "Obsidian" then return "Ore_Obsidian" end
	return "Bar_" .. matId
end
function D.materialValue(matId)
	return D.baseValue(D.materialItem(matId))
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
local Items = {} -- base (ungraded) crafting items
D.Items = Items

local RAR = { "common", "common", "uncommon", "rare", "legendary", "unique" }
local function rarityFor(lvl)
	if lvl >= 90 then return "unique" end
	if lvl >= 70 then return "legendary" end
	if lvl >= 45 then return "rare" end
	if lvl >= 20 then return "uncommon" end
	return "common"
end
D.rarityFor = rarityFor

for _, oreId in ipairs(C.OreOrder) do
	local o = C.Ores[oreId]
	Items["Ore_" .. oreId] = {
		name = o.name, kind = "material", rarity = o.rarity, stack = 50, weight = o.gem and 0.3 or 1,
		icon = o.gem and "gem" or "ore", iconColor = hex(o.color), rough = o.gem,
		caption = o.gem and "Rough gem · mining " .. o.lvl or "Ore · mining " .. o.lvl,
		desc = (o.gem and "Uncut, as it came out of the rock. Cut it at a jeweller's bench." or "Smelt it at a furnace.")
			.. (oreId == "Obsidian" and " Obsidian is knapped at the anvil, not smelted." or ""),
		craft = { cat = o.gem and "gem" or "ore", ore = oreId },
	}
end
for barId, r in pairs(C.Smithing.Smelt) do
	local m = C.Materials[barId]
	if m then
		Items["Bar_" .. barId] = {
			name = m.name .. " Bar", kind = "material", rarity = rarityFor(r.lvl), stack = 50, weight = 1,
			icon = "bar", iconColor = hex(m.color),
			caption = (m.alloy and "Alloy" or "Bar") .. " · smithing " .. r.lvl,
			desc = (r.disabled and "Not yet made: " .. (r.note or "") or "Forge it at an anvil or a jeweller's bench."),
			craft = { cat = "bar", mat = barId },
		}
	end
end
for gemId, m in pairs(C.Materials) do
	if m.gem then
		Items["Gem_" .. gemId] = {
			name = m.name, kind = "material", rarity = C.Ores[gemId].rarity, stack = 50, weight = 0.1,
			icon = "gem", iconColor = hex(m.color), cut = true,
			caption = "Cut gem · smithing " .. m.smith,
			desc = "Set it in a ring or an amulet at a jeweller's bench.",
			craft = { cat = "gem", mat = gemId },
		}
	end
end
for compId, comp in pairs(C.Components) do
	Items["Comp_" .. compId] = {
		name = comp.name, kind = "material", rarity = "common", stack = 50, weight = 0.2,
		icon = "strap", iconColor = hex(comp.color),
		caption = "Component (placeholder)",
		desc = "Sold by the smithy's supplier until " .. comp.note:gsub(" %(not built yet%)", "") .. " exists.",
		craft = { cat = "component" },
	}
end
for id, b in pairs(C.ByProducts) do
	Items[id] = {
		name = b.name, kind = "material", rarity = "uncommon", stack = 50, weight = 0.5,
		icon = "ore", iconColor = hex(b.color), caption = "By-product", desc = b.desc,
		craft = { cat = "material" },
	}
end
-- the magic-enhanced pickaxe placeholder (no recipe; admin only)
Items.Pickaxe_Runed = {
	name = "Runed Pickaxe (placeholder)", kind = "tool", rarity = "unique", stack = 1, weight = 4,
	icon = "pick", iconColor = hex("#b8e6ff"), caption = "Pickaxe · tier 7 · magic",
	desc = "Stands in for a magic-enhanced top-tier tool until enchanting exists. Breaks glacial obsidian.",
	craft = { cat = "gear", tool = "Pickaxe", tier = 7, power = 9, magic = true, durability = 6000 },
}

---------------------------------------------------------------------------
-- Forged items (resolved on demand)
---------------------------------------------------------------------------
local G = C.Smithing.Grades
D.GradeOrder = G.Order

local TOOL_TIER = {}
for _, p in ipairs(C.Mining.Pickaxes) do TOOL_TIER[p.metal] = p end

local SLOT_ICON = { Helmet = "armor_helmet", Chest = "armor_chest", Gloves = "armor_gloves", Pants = "armor_pants", Boots = "armor_boots" }

local function round(x, d)
	local m = 10 ^ (d or 0)
	return math.floor(x * m + 0.5) / m
end

-- stats of a forged item from material x type x grade
function D.stats(typeId, matId, gemId, grade)
	local T = C.Smithing.Types[typeId]
	local p = D.props(matId)
	if not (T and p) then return {} end
	local mult = G[grade] and G[grade].mult or 1
	local b = T.base or {}
	local s = {}
	if b.Damage then s.Damage = round(b.Damage * (0.45 + p.Sharpness / 100 + p.Hardness / 250) * mult, 1) end
	if b.Armor then s.Armor = round(b.Armor * (0.35 + p.Hardness / 90) * mult) end
	if b.Poise then s.Poise = round(b.Poise * (0.5 + p.Weight / 20) * mult) end
	if b.Ward then s.Ward = round(b.Ward * (0.4 + p.MagicAffinity / 40) * mult) end
	if b.Resolve then s.Resolve = round(b.Resolve * (0.5 + p.MagicAffinity / 60) * mult) end
	if b.Slow then s.Speed = -round(b.Slow * (p.Weight / 9), 1) end
	if T.kind ~= "material" then s.Durability = round(200 * (0.3 + p.Durability / 60) * mult) end
	if p.MagicAffinity >= 1 and T.kind ~= "material" then s.Magic = round(p.MagicAffinity * mult) end
	if gemId and C.Materials[gemId] and C.Materials[gemId].bonus then
		for k, v in pairs(C.Materials[gemId].bonus) do s[k] = round((s[k] or 0) + v * mult) end
	end
	return s
end

-- parses "Sword_Steel@Fine", "Ring_Gold_Ruby@Common", "Gem_Ruby"
function D.parse(id)
	if type(id) ~= "string" then return nil end
	local body, grade = id:match("^([%w_]+)@(%a+)$")
	if not body then return nil end
	if not G[grade] then return nil end
	local typeId, matId, gemId = body:match("^(%a+)_(%a+)_(%a+)$")
	if not typeId then typeId, matId = body:match("^(%a+)_(%a+)$") end
	local T = typeId and C.Smithing.Types[typeId]
	if not (T and not T.cut and table.find(T.metals, matId)) then return nil end
	if gemId and not (T.gems and C.Materials[gemId] and C.Materials[gemId].gem) then return nil end
	return { type = typeId, mat = matId, gem = gemId, grade = grade, base = body }
end

function D.recipeLevel(typeId, matId, gemId)
	local T = C.Smithing.Types[typeId]
	local lvl = C.Materials[matId].smith + (T.lvl or 0)
	if gemId then lvl = math.max(lvl, C.Materials[gemId].smith) + C.Smithing.GemLevelExtra end
	return math.min(lvl, 99)
end

local resolved = {}
function D.resolve(id)
	local r = resolved[id]
	if r ~= nil then return r or nil end
	local info = D.parse(id)
	if not info then return nil end -- not cached: ids can come from clients
	local T = C.Smithing.Types[info.type]
	local M = C.Materials[info.mat]
	local gem = info.gem and C.Materials[info.gem]
	local lvl = D.recipeLevel(info.type, info.mat, info.gem)
	local stats = D.stats(info.type, info.mat, info.gem, info.grade)
	local gradeName = info.grade ~= "Common" and (info.grade .. " ") or ""
	local name = gradeName .. M.name .. " " .. T.name .. (gem and (" with " .. gem.name) or "")
	local p = D.props(info.mat)
	local weight = round((T.base and T.base.Weight or 1) * (p.Weight / 9), 2)
	local def = {
		id = id, name = name, kind = T.kind == "tool" and "tool" or (T.kind == "weapon" and not T.weapon and "gear" or T.kind),
		rarity = rarityFor(lvl), stack = T.stack or 1, weight = weight,
		iconColor = hex(M.color), grade = info.grade, gradeColor = hex(G[info.grade].color),
		caption = info.grade .. " · " .. T.name .. " · smithing " .. lvl,
		desc = ("Forged from %s. %s"):format(M.name:lower(), T.note or ""),
		stats = {},
		craft = { cat = "gear", type = info.type, mat = info.mat, gem = info.gem, grade = info.grade, lvl = lvl, base = info.base, item = stats },
	}
	if T.kind == "weapon" then
		if T.weapon then
			def.weapon = T.weapon
			def.model = T.weapon
			def.iconYaw = 0
		else
			def.icon = "mace"
		end
		def.stats = { Damage = stats.Damage }
	elseif T.kind == "tool" then
		def.icon = T.tool == "Pickaxe" and "pick" or (T.tool == "Hammer" and "hammer" or "hatchet")
		if T.tool == "Pickaxe" then
			local tier = TOOL_TIER[info.mat]
			def.craft.tool = "Pickaxe"
			def.craft.tier = tier and tier.tier or 1
			def.craft.power = tier and tier.power or 1
			def.craft.magic = tier and tier.magic or false
			def.craft.durability = math.floor((tier and tier.durability or 500) * G[info.grade].mult)
			def.craft.minLevel = tier and tier.lvl or 1
			def.caption = info.grade .. " · Pickaxe · tier " .. def.craft.tier .. " · mining " .. def.craft.minLevel
		else
			def.craft.tool = T.tool
		end
	elseif T.kind == "armor" then
		def.slot = T.slot
		def.icon = SLOT_ICON[T.slot]
		def.stats = { Armor = stats.Armor, Poise = stats.Poise, Speed = stats.Speed, Ward = stats.Ward }
		def.look = { style = "plate", color = hex(M.color), trim = hex(M.color):Lerp(Color3.new(0, 0, 0), 0.35) }
		def.hidesHair = T.slot == "Helmet"
	elseif T.kind == "ring" then
		def.slot = "Ring"
		def.icon = "ring"
		def.stats = { Ward = stats.Ward, Health = stats.Health, Poise = stats.Poise, Resolve = stats.Resolve, Armor = stats.Armor }
		def.look = { color = hex(M.color), gem = gem and hex(gem.color) or nil }
	elseif T.kind == "accessory" then
		def.slot = "Accessory"
		def.icon = "pendant"
		def.iconColor = gem and hex(gem.color) or hex(M.color)
		def.stats = { Ward = stats.Ward, Resolve = stats.Resolve, Health = stats.Health, Poise = stats.Poise, Armor = stats.Armor }
		def.look = { kind = "pendant", color = gem and hex(gem.color) or hex(M.color), trim = hex(M.color) }
	elseif T.kind == "material" then
		def.icon = "arrowheads"
		def.stack = T.stack or 50
	end
	resolved[id] = def
	return def
end

-- every forged base id (no grade) a recipe can make, for menus and the market
function D.forgeables(stationKind)
	local out = {}
	for typeId, T in pairs(C.Smithing.Types) do
		if (not stationKind or T.station == stationKind) and not T.cut then
			for _, matId in ipairs(T.metals) do
				if C.Materials[matId] then
					table.insert(out, { type = typeId, mat = matId, base = typeId .. "_" .. matId, lvl = D.recipeLevel(typeId, matId) })
					if T.gems then
						for gemId, gm in pairs(C.Materials) do
							if gm.gem then
								table.insert(out, { type = typeId, mat = matId, gem = gemId, base = typeId .. "_" .. matId .. "_" .. gemId, lvl = D.recipeLevel(typeId, matId, gemId) })
							end
						end
					end
				end
			end
		end
	end
	table.sort(out, function(a, b)
		if a.lvl ~= b.lvl then return a.lvl < b.lvl end
		return a.base < b.base
	end)
	return out
end

-- inputs of a forge recipe: { [itemId] = count }, output count
function D.forgeInputs(typeId, matId, gemId)
	local T = C.Smithing.Types[typeId]
	local inputs = {}
	if T.cut then
		inputs["Ore_" .. matId] = 1
		return inputs, 1
	end
	if T.bars > 0 then inputs[D.materialItem(matId)] = T.bars end
	for comp, n in pairs(T.comps or {}) do inputs["Comp_" .. comp] = n end
	if gemId then inputs["Gem_" .. gemId] = (inputs["Gem_" .. gemId] or 0) + 1 end
	return inputs, T.out or 1
end

function D.forgeXP(typeId, matId, gemId)
	local T = C.Smithing.Types[typeId]
	local smelt = C.Smithing.Smelt[matId]
	local base = smelt and smelt.xp or (C.Ores[matId] and C.Ores[matId].xp * 0.5) or 10
	local bars = math.max(T.bars, 1) + (gemId and 1 or 0)
	return math.floor(base * bars * C.Smithing.XPPerBar * (1 + T.hits / 10) + 0.5)
end

-- guide value of any item id (base config value, or derived for forged items)
function D.guideValue(id)
	local v = D.baseValue(id)
	if v > 0 then return v end
	local info = D.parse(id)
	if info then
		local inputs, out = D.forgeInputs(info.type, info.mat, info.gem)
		local sum = 0
		for inId, n in pairs(inputs) do sum += D.baseValue(inId) * n end
		return math.max(1, math.floor(sum / out * C.Smithing.ProductValueMarkup * G[info.grade].mult + 0.5))
	end
	if id == "Pickaxe_Runed" then return 0 end
	return 0
end

-- market category for buy limits
function D.category(id)
	if id:match("^Ore_") then
		local o = C.Ores[id:sub(5)]
		return o and o.gem and "gem" or "ore"
	end
	if id:match("^Bar_") then return "bar" end
	if id:match("^Gem_") then return "gem" end
	if id:match("^Comp_") then return "component" end
	if C.ByProducts[id] then return "material" end
	local info = D.parse(id)
	if info then
		local T = C.Smithing.Types[info.type]
		return T.kind == "material" and "material" or "gear"
	end
	return nil
end

-- rare materials NPC merchants never sell (they also only ever buy)
function D.isRare(id)
	local def = D.get(id)
	return def and (def.rarity == "rare" or def.rarity == "legendary" or def.rarity == "unique") or false
end

function D.get(id)
	return Items[id] or D.resolve(id)
end

-- grade id helpers
function D.withGrade(base, grade) return base .. "@" .. grade end

---------------------------------------------------------------------------
-- Mining formulas
---------------------------------------------------------------------------
function D.pickaxeOf(def)
	local c = def and def.craft
	if c and c.tool == "Pickaxe" then return c end
	return nil
end

function D.canMine(oreId, level, pick)
	local o = C.Ores[oreId]
	if not o then return false, "Unknown ore." end
	if level < o.lvl then return false, ("You need Mining %d to mine %s."):format(o.lvl, o.name) end
	if not pick then return false, "You need a pickaxe." end
	if (pick.tier or 0) < o.pick then return false, ("Your pickaxe is too soft for %s (tier %d needed)."):format(o.name, o.pick) end
	if o.magic and not pick.magic then return false, o.name .. " cannot be broken without a magic-enhanced tool." end
	return true
end

function D.staticChance(oreId, level, pick)
	local S = C.Mining.Static
	local o = C.Ores[oreId]
	local p = S.BaseChance + S.PerLevel * (level - o.lvl) + S.PerPowerOver * math.max(0, (pick.power or 1) - o.pick)
	return math.clamp(p, S.MinChance, S.MaxChance)
end

function D.staticInterval(pick)
	local S = C.Mining.Static
	return S.SwingSeconds / (1 + S.SpeedPerPower * ((pick.power or 1) - 1))
end

function D.comboMult(combo)
	local A = C.Mining.Active
	return 1 + A.ComboStep * math.min(combo, A.ComboMax)
end

function D.spotRadius(combo, oreId)
	local A = C.Mining.Active
	local tier = C.Ores[oreId] and C.Ores[oreId].pick or 1
	return math.max(A.SpotMinRadius, A.SpotRadius - A.SpotShrinkPerCombo * combo - A.SpotShrinkPerTier * (tier - 1))
end

function D.spotMoveSeconds(combo, oreId)
	local A = C.Mining.Active
	local tier = C.Ores[oreId] and C.Ores[oreId].pick or 1
	return math.max(A.SpotMoveMin, A.SpotMoveSeconds - A.SpotMoveFaster * (combo + tier - 1))
end

-- where a drifting spot is at time t (shared so the client draws what the server checks)
-- spot = { a = Vector3 (local), b = Vector3 (local), t0 = number, dur = number }
-- the spot drifts a -> b -> a ... (ping-pong) until it is struck
function D.spotAt(spot, t)
	local u = math.max(0, t - spot.t0) / spot.dur
	local k = u % 2
	local a = k <= 1 and k or (2 - k)
	a = a * a * (3 - 2 * a)
	return spot.a:Lerp(spot.b, a)
end

---------------------------------------------------------------------------
-- Forging minigame: deterministic from a seed, scored the same on both sides
---------------------------------------------------------------------------
-- plan(seed, hits, jewel) -> the run's timeline (seconds from the start)
function D.forgePlan(seed, hits, jewel)
	local M = C.Smithing.Minigame
	local rng = Random.new(seed)
	local plan = { seed = seed, jewel = jewel }
	local t = 0
	if not jewel then
		plan.heat = { t0 = 0, t1 = M.Heat.Seconds, phase = rng:NextNumber() * math.pi * 2, speed = M.Heat.BandSpeed * (0.85 + rng:NextNumber() * 0.3) }
		t = M.Heat.Seconds
	end
	plan.beats = {}
	local start = t + M.Hammer.Lead
	for i = 1, hits do
		plan.beats[i] = { t = start + (i - 1) * M.Hammer.Interval * (0.9 + rng:NextNumber() * 0.2), x = 0.15 + rng:NextNumber() * 0.7 }
	end
	t = plan.beats[hits].t + M.Hammer.Interval
	if not jewel then
		plan.quench = { t0 = t + 0.5, sweep = M.Quench.SweepSeconds, target = 0.55 + rng:NextNumber() * 0.35 }
		t = plan.quench.t0 + plan.quench.sweep
	end
	plan.length = t
	return plan
end

-- heat band centre (0..1) at time t
function D.heatBand(plan, t)
	local M = C.Smithing.Minigame.Heat
	return 0.55 + M.BandAmp * math.sin(plan.heat.phase + t * plan.heat.speed * math.pi * 2) * (0.6 + 0.4 * math.sin(t * 0.7))
end

-- temperature from the bellows timeline: presses = { {down, up}, ... } (seconds)
function D.heatScore(plan, presses)
	local M = C.Smithing.Minigame.Heat
	local temp, inside, n = M.Start, 0, 0
	local dt = 1 / 30
	local t = 0
	local pi = 1
	while t < plan.heat.t1 do
		local held = false
		for i = pi, #presses do
			local p = presses[i]
			if t >= p[1] and t < p[2] then held = true break end
		end
		temp = math.clamp(temp + (held and M.Rise or -M.Fall) * dt, 0, 1)
		if t > 0.6 then -- a moment to get going
			n += 1
			if math.abs(temp - D.heatBand(plan, t)) <= M.BandWidth / 2 then inside += 1 end
		end
		t += dt
	end
	return n > 0 and inside / n or 0
end
D.heatTemp = function(plan, presses, at)
	local M = C.Smithing.Minigame.Heat
	local temp, t, dt = M.Start, 0, 1 / 30
	while t < at do
		local held = false
		for _, p in ipairs(presses) do
			if t >= p[1] and t < p[2] then held = true break end
		end
		temp = math.clamp(temp + (held and M.Rise or -M.Fall) * dt, 0, 1)
		t += dt
	end
	return temp
end

-- hits = { {t, x}, ... } one per beat at most; returns score 0..1 and per-beat marks
function D.hammerScore(plan, hits)
	local M = C.Smithing.Minigame.Hammer
	local total, marks = 0, {}
	local used = {}
	for i, b in ipairs(plan.beats) do
		local best, bi
		for j, h in ipairs(hits) do
			if not used[j] then
				local e = math.abs(h[1] - b.t)
				if e <= M.Good and (not best or e < best) then best, bi = e, j end
			end
		end
		local mark = "miss"
		local s = 0
		if bi then
			used[bi] = true
			local dx = math.abs(hits[bi][2] - b.x)
			local timing = best <= M.Perfect and 1 or 0.6
			local aim = dx <= M.MarkPerfect and 1 or (dx <= M.MarkGood and 0.6 or 0.15)
			s = timing * aim
			mark = (s >= 0.99 and "perfect") or (s >= 0.35 and "good") or "miss"
		end
		marks[i] = mark
		total += s
	end
	return total / #plan.beats, marks
end

function D.quenchScore(plan, releaseT)
	local M = C.Smithing.Minigame.Quench
	if not releaseT then return 0 end
	local pos = (releaseT - plan.quench.t0) / plan.quench.sweep
	local e = math.abs(pos - plan.quench.target)
	if e <= M.Window / 2 then return 1 end
	if e <= M.GoodWindow / 2 then return 0.6 * (1 - (e - M.Window / 2) / (M.GoodWindow / 2 - M.Window / 2)) + 0.3 end
	return 0
end

-- total score 0..100 from the recorded inputs
function D.forgeScore(plan, inputs)
	local M = C.Smithing.Minigame
	local h = D.hammerScore(plan, inputs.hits or {})
	if plan.jewel then return h * 100, { hammer = h } end
	local heat = D.heatScore(plan, inputs.presses or {})
	local q = D.quenchScore(plan, inputs.release)
	local total = heat * M.Heat.Weight + h * M.Hammer.Weight + q * M.Quench.Weight
	return total * 100, { heat = heat, hammer = h, quench = q }
end

-- grade from score, level and recipe level; noise in [-1, 1] (server rolls it)
function D.gradeFor(score, level, recipeLevel, noise)
	local bonus = math.clamp((level - recipeLevel) * G.LevelBonus, 0, G.LevelBonusMax)
	local v = score + bonus + (noise or 0) * G.Noise
	local grade = "Poor"
	for _, g in ipairs(G.Order) do
		if v >= G[g].min then grade = g end
	end
	if grade == "Mythic" and (score < G.MythicMinScore or level < G.MythicMinLevel) then grade = "Masterwork" end
	return grade, v
end

---------------------------------------------------------------------------
-- Hook into ItemData: base items get merged, forged ids resolve on demand
---------------------------------------------------------------------------
-- equipTable (EquipmentData.Items, optional): forged armor, rings and amulets
-- resolve there too, so the equipment code can wear and save them.
local WEARABLE = { armor = true, ring = true, accessory = true }
function D.install(itemTable, equipTable)
	for id, def in pairs(Items) do itemTable[id] = def end
	if not getmetatable(itemTable) then
		setmetatable(itemTable, { __index = function(_, k) return D.resolve(k) end })
	end
	if equipTable and not getmetatable(equipTable) then
		setmetatable(equipTable, { __index = function(_, k)
			local def = D.resolve(k)
			return def and WEARABLE[def.kind] and def or nil
		end })
	end
end

return D
]==========])
put(craft, "ModuleScript", "PickaxeModels", [==========[-- Elysium: Ringbearers — pickaxe models, one design per tier (shared, built on clients)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "PickaxeModels".
--
-- P.build(itemId) -> Model built in grip space: the grip (PrimaryPart, invisible)
-- is at the origin, the handle runs along -Z, the head sits at the far end
-- and its points run along +Y / -Y, curving back toward the hand (+Z).
-- Used in the hand while mining (CraftAnim) and slung on the back when carried.
--
-- Tiers (CraftConfig.Mining.Pickaxes): 1 Copper, 2 Iron, 3 Steel, 4 Cold Iron,
-- 5 Mithral, 6 Adamantine, 7 Runed (magic placeholder). Superior grades and
-- better get a collar in the grade's colour.

local Craft = script.Parent
local D = require(Craft:WaitForChild("CraftData"))

local P = {}

local function hex(s) return Color3.fromHex(s) end

---------------------------------------------------------------------------
-- CONFIG: the look of each tier (studs, colours, materials)
--   length   handle length, grip to head
--   handle   { thickness, colour, material }
--   head     { eye size, colour, material, reflectance }
--   up/down  points: { length, thickness, curve (deg per segment), segments, taper }
--            down = false: a blunt hammer face instead
--   wraps    handle bands: { z (0..1 along the handle from the grip), colour, material, width }
--   glow     { colour, range } neon accents and a light
---------------------------------------------------------------------------
P.Looks = {
	[1] = { -- Copper: short, crude, a single point and a blunt back, patina, twine lashing
		length = 2.6,
		handle = { 0.26, hex("#8a6a42"), Enum.Material.WoodPlanks },
		head = { Vector3.new(0.42, 0.46, 0.46), hex("#c2733b"), Enum.Material.Metal, 0 },
		up = { 0.85, 0.26, 10, 2, 0.6 },
		down = false, blunt = Vector3.new(0.4, 0.34, 0.4),
		wraps = { { 0.95, hex("#b59a6a"), Enum.Material.Fabric, 0.28 } },
		patina = hex("#5f9e84"),
	},
	[2] = { -- Iron: the classic double pick, leather grip
		length = 3.0,
		handle = { 0.27, hex("#6b4a2e"), Enum.Material.Wood },
		head = { Vector3.new(0.44, 0.5, 0.5), hex("#6c6560"), Enum.Material.Metal, 0 },
		up = { 1.1, 0.26, 9, 2, 0.55 },
		down = { 1.05, 0.24, 9, 2, 0.55 },
		wraps = { { 0.12, hex("#5a3b24"), Enum.Material.Leather, 0.55 } },
	},
	[3] = { -- Steel: longer, polished, steel bands with rivets and a butt cap
		length = 3.2,
		handle = { 0.27, hex("#5a3e26"), Enum.Material.Wood },
		head = { Vector3.new(0.46, 0.52, 0.52), hex("#a3a9ae"), Enum.Material.Metal, 0.12 },
		up = { 1.25, 0.25, 11, 3, 0.5 },
		down = { 1.2, 0.24, 11, 3, 0.5 },
		wraps = {
			{ 0.1, hex("#2f2a26"), Enum.Material.Leather, 0.6 },
			{ 0.6, hex("#a3a9ae"), Enum.Material.Metal, 0.12 },
			{ 0.9, hex("#a3a9ae"), Enum.Material.Metal, 0.12 },
		},
		cap = hex("#a3a9ae"), rivets = true,
	},
	[4] = { -- Cold Iron: blue-grey, angular, a frost line down the head, dark stained haft
		length = 3.2,
		handle = { 0.28, hex("#3b2a1d"), Enum.Material.Wood },
		head = { Vector3.new(0.5, 0.56, 0.54), hex("#5f7a8a"), Enum.Material.Metal, 0.05 },
		up = { 1.3, 0.28, 6, 3, 0.4 },
		down = { 1.25, 0.27, 6, 3, 0.4 },
		wraps = {
			{ 0.08, hex("#1f2b33"), Enum.Material.Leather, 0.5 },
			{ 0.3, hex("#1f2b33"), Enum.Material.Leather, 0.08 },
			{ 0.45, hex("#1f2b33"), Enum.Material.Leather, 0.08 },
		},
		glow = { hex("#9fd8ff"), 0 }, cap = hex("#5f7a8a"),
	},
	[5] = { -- Mithral: slender, long sweeping points, pale ash haft, a faint shine
		length = 3.3,
		handle = { 0.24, hex("#d8c8a8"), Enum.Material.Wood },
		head = { Vector3.new(0.38, 0.44, 0.44), hex("#9fd3e6"), Enum.Material.Metal, 0.3 },
		up = { 1.5, 0.2, 13, 4, 0.45 },
		down = { 1.45, 0.19, 13, 4, 0.45 },
		wraps = { { 0.1, hex("#c7d8de"), Enum.Material.Fabric, 0.5 }, { 0.93, hex("#9fd3e6"), Enum.Material.Metal, 0.1 } },
		glow = { hex("#cfefff"), 4 }, cap = hex("#9fd3e6"),
	},
	[6] = { -- Adamantine: heavy and broad, dark green steel, gold collar, banded haft and spike pommel
		length = 3.4,
		handle = { 0.3, hex("#2a2420"), Enum.Material.Wood },
		head = { Vector3.new(0.6, 0.66, 0.62), hex("#3c6e52"), Enum.Material.Metal, 0.1 },
		up = { 1.4, 0.36, 8, 3, 0.45 },
		down = { 1.35, 0.34, 8, 3, 0.45 },
		wraps = {
			{ 0.08, hex("#3c6e52"), Enum.Material.Metal, 0.1 },
			{ 0.25, hex("#2a2420"), Enum.Material.Leather, 0.35 },
			{ 0.55, hex("#3c6e52"), Enum.Material.Metal, 0.1 },
			{ 0.92, hex("#c9a14a"), Enum.Material.Metal, 0.14 },
		},
		spike = hex("#3c6e52"), trim = hex("#c9a14a"),
	},
	[7] = { -- Runed: glacial glass head with glowing runes (magic placeholder)
		length = 3.4,
		handle = { 0.28, hex("#2c3e50"), Enum.Material.Wood },
		head = { Vector3.new(0.54, 0.6, 0.58), hex("#b8e6ff"), Enum.Material.Glass, 0.2 },
		up = { 1.45, 0.3, 10, 3, 0.4 },
		down = { 1.4, 0.29, 10, 3, 0.4 },
		wraps = { { 0.1, hex("#1b2633"), Enum.Material.Leather, 0.5 }, { 0.92, hex("#6fe0ff"), Enum.Material.Neon, 0.06 } },
		glow = { hex("#6fe0ff"), 8 }, runes = true, spike = hex("#b8e6ff"),
	},
}

---------------------------------------------------------------------------
local function part(model, size, cf, color, mat, name, refl)
	local p = Instance.new("Part")
	p.Name = name or "Part"
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.Metal
	p.Reflectance = refl or 0
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	p.CastShadow = true
	p.Parent = model
	return p
end

local function cylZ(model, length, thick, cf, color, mat, name, refl)
	local p = part(model, Vector3.new(length, thick, thick), cf * CFrame.Angles(0, math.rad(90), 0), color, mat, name, refl)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- one point of the pick: segments that curve back toward the hand, tapering
local function point(model, head, sign, eyeHalf, spec, color, mat, refl, glow)
	local len, thick, curve, segs, taper = spec[1], spec[2], spec[3], spec[4], spec[5]
	local pos = Vector3.new(0, sign * eyeHalf, 0)
	local angle = 0
	local segLen = len / segs
	for i = 1, segs do
		angle += math.rad(curve)
		local dir = Vector3.new(0, sign * math.cos(angle), math.sin(angle))
		local k = 1 - (1 - taper) * (i - 1) / math.max(segs - 1, 1)
		local t = thick * k
		local cf = head * CFrame.new(pos + dir * segLen / 2) * CFrame.Angles(sign * angle, 0, 0)
		part(model, Vector3.new(t * 0.9, segLen + 0.04, t), cf, color, mat, "Point", refl)
		if glow and i == 1 then
			local g = part(model, Vector3.new(t * 0.95, segLen * 0.8, 0.04), cf * CFrame.new(0, 0, -t / 2 - 0.01), glow, Enum.Material.Neon, "Frost")
			g.Transparency = 0.35
		end
		pos += dir * segLen
	end
	-- the tip: a small sharp wedge
	local dir = Vector3.new(0, sign * math.cos(angle), math.sin(angle))
	local tipT = thick * taper * 0.7
	local tip = Instance.new("WedgePart")
	tip.Size = Vector3.new(tipT * 0.9, 0.28, tipT)
	tip.CFrame = head * CFrame.new(pos + dir * 0.13) * CFrame.Angles(sign * angle, 0, 0) * (sign < 0 and CFrame.Angles(math.pi, 0, 0) or CFrame.new())
	tip.Color = color:Lerp(Color3.new(1, 1, 1), 0.2)
	tip.Material = mat
	tip.Reflectance = refl or 0
	tip.CanCollide, tip.CanQuery, tip.CanTouch, tip.Massless = false, false, false, true
	tip.Name = "Tip"
	tip.Parent = model
end

function P.build(itemId)
	local def = D.get(itemId)
	local pick = def and D.pickaxeOf(def)
	local tier = pick and pick.tier or 1
	local L = P.Looks[tier] or P.Looks[1]
	local m = Instance.new("Model")
	m.Name = "CraftTool"
	m:SetAttribute("Tier", tier)
	local grip = part(m, Vector3.new(0.3, 0.3, 0.3), CFrame.new(), Color3.new(), Enum.Material.Wood, "Grip")
	grip.Transparency = 1
	local length = L.length
	local hThick, hColor, hMat = L.handle[1], L.handle[2], L.handle[3]
	-- haft: a little behind the hand, up to the head
	cylZ(m, length + 0.5, hThick, CFrame.new(0, 0, -(length - 0.5) / 2), hColor, hMat, "Handle")
	for _, w in ipairs(L.wraps or {}) do
		local z = 0.3 - w[1] * (length - 0.1)
		local wrap = cylZ(m, w[4], hThick + 0.05, CFrame.new(0, 0, z), w[2], w[3], "Wrap")
		if w[3] == Enum.Material.Neon then wrap.Transparency = 0.2 end
	end
	if L.cap then cylZ(m, 0.14, hThick + 0.06, CFrame.new(0, 0, 0.5), L.cap, Enum.Material.Metal, "Cap") end
	if L.spike then
		local s = Instance.new("WedgePart")
		s.Size = Vector3.new(hThick * 0.8, hThick * 0.9, 0.35)
		s.CFrame = CFrame.new(0, 0, 0.72) * CFrame.Angles(0, math.pi, 0)
		s.Color, s.Material, s.Name = L.spike, Enum.Material.Metal, "Pommel"
		s.CanCollide, s.CanQuery, s.CanTouch, s.Massless = false, false, false, true
		s.Parent = m
	end
	-- head
	local head = CFrame.new(0, 0, -length)
	local eye, color, mat, refl = L.head[1], L.head[2], L.head[3], L.head[4]
	part(m, eye, head, color, mat, "Eye", refl)
	if L.trim then
		part(m, Vector3.new(eye.X + 0.06, 0.1, eye.Z + 0.06), head * CFrame.new(0, eye.Y / 2 - 0.06, 0), L.trim, Enum.Material.Metal, "Trim")
		part(m, Vector3.new(eye.X + 0.06, 0.1, eye.Z + 0.06), head * CFrame.new(0, -eye.Y / 2 + 0.06, 0), L.trim, Enum.Material.Metal, "Trim")
	end
	local glowColor = L.glow and L.glow[1]
	point(m, head, 1, eye.Y / 2, L.up, color, mat, refl, L.glow and glowColor)
	if L.down then
		point(m, head, -1, eye.Y / 2, L.down, color, mat, refl, L.glow and glowColor)
	else
		part(m, L.blunt, head * CFrame.new(0, -eye.Y / 2 - L.blunt.Y / 2 + 0.02, 0), color:Lerp(Color3.new(0, 0, 0), 0.15), mat, "Blunt", refl)
	end
	if L.patina then
		for i, off in ipairs({ Vector3.new(0.22, 0.1, 0.05), Vector3.new(-0.22, -0.08, -0.1), Vector3.new(0.2, 0.55, 0.12) }) do
			local f = part(m, Vector3.new(0.04, 0.12 + i * 0.03, 0.14), head * CFrame.new(off), L.patina, Enum.Material.SmoothPlastic, "Patina")
			f.Transparency = 0.2
		end
	end
	if L.rivets then
		for _, z in ipairs({ 0.6, 0.9 }) do
			local zz = 0.3 - z * (length - 0.1)
			for _, s in ipairs({ -1, 1 }) do
				local r = part(m, Vector3.new(0.07, 0.07, 0.07), CFrame.new(s * (hThick / 2 + 0.06), 0, zz), hex("#e1e4e6"), Enum.Material.Metal, "Rivet")
				r.Shape = Enum.PartType.Ball
			end
		end
	end
	if L.runes then
		for i, y in ipairs({ -0.16, 0, 0.16 }) do
			local r = part(m, Vector3.new(eye.X + 0.02, 0.05, i == 2 and 0.3 or 0.18), head * CFrame.new(0, y, 0), L.glow[1], Enum.Material.Neon, "Rune")
			r.Transparency = 0.1
		end
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Rate = 6
		sparkle.Lifetime = NumberRange.new(0.4, 0.8)
		sparkle.Speed = NumberRange.new(0.2, 0.6)
		sparkle.Size = NumberSequence.new(0.12, 0)
		sparkle.Color = ColorSequence.new(L.glow[1])
		sparkle.LightEmission = 1
		sparkle.Parent = m:FindFirstChild("Eye")
	end
	if L.glow and L.glow[2] > 0 then
		local light = Instance.new("PointLight")
		light.Color = L.glow[1]
		light.Range = L.glow[2]
		light.Brightness = 0.8
		light.Parent = m:FindFirstChild("Eye")
	end
	-- grade collar (Superior and better)
	local grade = def and def.grade
	if grade == "Superior" or grade == "Masterwork" or grade == "Mythic" then
		local collar = cylZ(m, 0.12, hThick + 0.09, CFrame.new(0, 0, -length + eye.Z / 2 + 0.12), def.gradeColor, Enum.Material.Metal, "GradeCollar", 0.2)
		if grade == "Mythic" then
			collar.Material = Enum.Material.Neon
			collar.Transparency = 0.15
		end
	end
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p ~= grip then
			local w = Instance.new("WeldConstraint")
			w.Part0 = grip
			w.Part1 = p
			w.Parent = p
		end
	end
	m.PrimaryPart = grip
	return m
end

return P
]==========])
put(craft, "ModuleScript", "CraftAnim", [==========[-- Elysium: Ringbearers — mining and smithing animation, tools in hand (client)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "CraftAnim".
--
-- Procedural, like the combat animation: no uploaded animations. It writes a
-- "craft" layer into CharacterLayers (s.craft = pose, s.craftW = weight) that
-- CombatClient blends over movement * combat every frame. Every character in
-- view is animated from replicated attributes the server sets:
--   CraftAction  MineStatic | MineActive | Forge | Smelt | nil
--   CraftPhase   heat | hammer | quench | smelt
--   CraftTool    item id of the tool in hand (pickaxe), or Hammer / Tongs
--   CraftSwing   counter: +1 = one swing (wind-up -> contact -> recovery)
--   CraftAim     world point the swing aims at
-- Your own active strikes and forge taps play at once on your screen
-- (A.strike / A.tap), and the server's echo is skipped for you.
--
-- Every action has wind-up, contact and recovery; each segment eases from
-- wherever the joints are, so actions blend with no snaps, and each swing
-- picks one of three variants with a little random spread.
-- Angles: degrees in the parent's space, as in WeaponAnims.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LAYERS = require(ReplicatedStorage:WaitForChild("CharacterLayers"))
local Craft = ReplicatedStorage:WaitForChild("Craft")
local D = require(Craft:WaitForChild("CraftData"))
local PICKS = require(Craft:WaitForChild("PickaxeModels"))
local C = D.C

local A = {}
local player = Players.LocalPlayer

---------------------------------------------------------------------------
-- Poses
---------------------------------------------------------------------------
local STANCE = { RH = { 12, 0, 0 }, LH = { -8, 0, 0 }, RK = { -14, 0, 0 }, LK = { -10, 0, 0 } }
local function with(base, extra)
	local o = {}
	for k, v in pairs(base) do o[k] = v end
	for k, v in pairs(extra or {}) do o[k] = v end
	return o
end

A.Poses = {
	-- pick held across the body, head up by the right shoulder
	MineReady = with(STANCE, { RS = { 40, 0, 10 }, RE = { 70, 0, 0 }, RW = { -20, 0, 0 }, LS = { 45, 0, -20 }, LE = { 60, 0, 0 }, W = { -4, -8, 0 } }),
	HammerReady = with(STANCE, { RS = { 45, 0, 15 }, RE = { 85, 0, 0 }, RW = { -10, 0, 0 }, LS = { 50, 0, -10 }, LE = { 45, 0, 0 }, W = { -10, 6, 0 } }),
	SmeltReady = with(STANCE, { RS = { 30, 0, 6 }, RE = { 40, 0, 0 }, LS = { 30, 0, -6 }, LE = { 40, 0, 0 }, W = { -8, 0, 0 } }),
}

-- swing variants: { wind, contact, recover } (recover blends back toward ready)
A.Swings = {
	Mine = {
		-- 1 overhead two-hand chop
		{ wind = { RS = { 170, 0, 12 }, RE = { 35, 0, 0 }, RW = { -15, 0, 0 }, LS = { 165, 0, -8 }, LE = { 40, 0, 0 }, W = { 14, 0, 0 }, RK = { -8, 0, 0 }, LK = { -8, 0, 0 } },
			contact = { RS = { 62, 0, 2 }, RE = { 8, 0, 0 }, RW = { -55, 0, 0 }, LS = { 60, 0, -2 }, LE = { 12, 0, 0 }, W = { -24, 0, 0 }, RH = { 20, 0, 0 }, LH = { 6, 0, 0 }, RK = { -28, 0, 0 }, LK = { -20, 0, 0 } },
			recover = { RS = { 75, 0, 8 }, RE = { 30, 0, 0 }, RW = { -40, 0, 0 }, LS = { 70, 0, -8 }, LE = { 30, 0, 0 }, W = { -14, 0, 0 } } },
		-- 2 diagonal from over the right shoulder
		{ wind = { RS = { 150, 0, 48 }, RE = { 45, 0, 0 }, RW = { -10, 0, 0 }, LS = { 140, 0, 20 }, LE = { 55, 0, 0 }, W = { 10, -28, 0 }, RK = { -10, 0, 0 } },
			contact = { RS = { 58, 0, -18 }, RE = { 10, 0, 0 }, RW = { -50, 0, 0 }, LS = { 55, 0, -30 }, LE = { 15, 0, 0 }, W = { -20, 22, 0 }, RH = { 18, 0, 0 }, RK = { -25, 0, 0 }, LK = { -18, 0, 0 } },
			recover = { RS = { 70, 0, -6 }, RE = { 30, 0, 0 }, RW = { -35, 0, 0 }, LS = { 65, 0, -24 }, LE = { 35, 0, 0 }, W = { -10, 12, 0 } } },
		-- 3 low side swing, knees bent
		{ wind = { RS = { 105, 0, 62 }, RE = { 40, 0, 0 }, RW = { -10, 0, 0 }, LS = { 95, 0, 30 }, LE = { 50, 0, 0 }, W = { 4, -38, 0 }, RK = { -30, 0, 0 }, LK = { -30, 0, 0 }, RH = { 22, 0, 0 }, LH = { 14, 0, 0 } },
			contact = { RS = { 72, 0, -26 }, RE = { 6, 0, 0 }, RW = { -40, 0, 0 }, LS = { 68, 0, -40 }, LE = { 12, 0, 0 }, W = { -14, 30, 0 }, RK = { -36, 0, 0 }, LK = { -32, 0, 0 }, RH = { 26, 0, 0 }, LH = { 18, 0, 0 } },
			recover = { RS = { 65, 0, -4 }, RE = { 30, 0, 0 }, RW = { -30, 0, 0 }, LS = { 60, 0, -20 }, LE = { 35, 0, 0 }, W = { -8, 12, 0 }, RK = { -20, 0, 0 }, LK = { -18, 0, 0 } } },
	},
	Hammer = {
		{ wind = { RS = { 150, 0, 25 }, RE = { 50, 0, 0 }, RW = { 10, 0, 0 }, W = { 6, 4, 0 } },
			contact = { RS = { 55, 0, 4 }, RE = { 18, 0, 0 }, RW = { -30, 0, 0 }, W = { -16, 8, 0 } },
			recover = { RS = { 75, 0, 10 }, RE = { 45, 0, 0 }, RW = { -15, 0, 0 }, W = { -12, 6, 0 } } },
		{ wind = { RS = { 135, 0, 40 }, RE = { 60, 0, 0 }, RW = { 15, 0, 0 }, W = { 4, -6, 0 } },
			contact = { RS = { 50, 0, 10 }, RE = { 22, 0, 0 }, RW = { -35, 0, 0 }, W = { -18, 10, 0 } },
			recover = { RS = { 70, 0, 18 }, RE = { 50, 0, 0 }, RW = { -10, 0, 0 }, W = { -12, 6, 0 } } },
		{ wind = { RS = { 160, 0, 12 }, RE = { 40, 0, 0 }, RW = { 5, 0, 0 }, W = { 10, 2, 0 } },
			contact = { RS = { 60, 0, 0 }, RE = { 15, 0, 0 }, RW = { -28, 0, 0 }, W = { -20, 6, 0 } },
			recover = { RS = { 80, 0, 6 }, RE = { 40, 0, 0 }, RW = { -18, 0, 0 }, W = { -14, 5, 0 } } },
	},
	Smelt = {
		{ wind = { RS = { 70, 0, 10 }, RE = { 30, 0, 0 }, LS = { 70, 0, -10 }, LE = { 30, 0, 0 }, W = { -18, 0, 0 } },
			contact = { RS = { 85, 0, 4 }, RE = { 5, 0, 0 }, LS = { 85, 0, -4 }, LE = { 5, 0, 0 }, W = { -26, 0, 0 }, RK = { -22, 0, 0 }, LK = { -18, 0, 0 } },
			recover = { RS = { 40, 0, 6 }, RE = { 40, 0, 0 }, LS = { 40, 0, -6 }, LE = { 40, 0, 0 }, W = { -10, 0, 0 } } },
	},
}
A.Bellows = {
	down = { RS = { 55, 0, 8 }, RE = { 25, 0, 0 }, LS = { 55, 0, -8 }, LE = { 25, 0, 0 }, W = { -22, 0, 0 }, RK = { -24, 0, 0 }, LK = { -20, 0, 0 } },
	up = { RS = { 70, 0, 8 }, RE = { 70, 0, 0 }, LS = { 70, 0, -8 }, LE = { 70, 0, 0 }, W = { -8, 0, 0 }, RK = { -10, 0, 0 }, LK = { -8, 0, 0 } },
}
A.Quench = {
	lift = { RS = { 80, 0, 10 }, RE = { 40, 0, 0 }, LS = { 90, 0, -6 }, LE = { 30, 0, 0 }, W = { -6, 20, 0 } },
	plunge = { RS = { 55, 0, 30 }, RE = { 10, 0, 0 }, LS = { 60, 0, 20 }, LE = { 10, 0, 0 }, W = { -30, 30, 0 }, RK = { -22, 0, 0 }, LK = { -16, 0, 0 } },
}

---------------------------------------------------------------------------
-- Tools in hand (built locally for every character)
---------------------------------------------------------------------------
local function tp(model, size, cf, color, mat, name)
	local p = Instance.new("Part")
	p.Name = name or "Part"
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.Metal
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	p.Parent = model
	return p
end

-- tool built in grip space: grip at the origin, handle along -Z, head "up" (+Y)
function A.buildTool(toolId)
	local def = D.get(toolId)
	if def and D.pickaxeOf(def) then return PICKS.build(toolId) end -- one model per tier
	local metal = def and def.iconColor or Color3.fromHex("#8d8a86")
	local wood = Color3.fromHex("#6b4a2e")
	local m = Instance.new("Model")
	m.Name = "CraftTool"
	local grip = tp(m, Vector3.new(0.3, 0.3, 0.3), CFrame.new(), wood, Enum.Material.Wood, "Grip")
	grip.Transparency = 1
	local kind = (toolId == "Hammer" and "hammer") or (toolId == "Tongs" and "tongs") or "pick"
	if kind == "pick" then
		tp(m, Vector3.new(0.28, 0.28, 3.4), CFrame.new(0, 0, -1.2), wood, Enum.Material.Wood, "Handle")
		local head = CFrame.new(0, 0, -2.85)
		tp(m, Vector3.new(0.42, 0.5, 0.5), head, metal, Enum.Material.Metal, "Eye")
		tp(m, Vector3.new(0.26, 1.25, 0.32), head * CFrame.new(0, 0.62, 0.12) * CFrame.Angles(math.rad(-14), 0, 0), metal, Enum.Material.Metal, "PickUp")
		tp(m, Vector3.new(0.22, 1.25, 0.3), head * CFrame.new(0, -0.62, 0.12) * CFrame.Angles(math.rad(14), 0, 0), metal, Enum.Material.Metal, "PickDown")
		tp(m, Vector3.new(0.12, 0.35, 0.16), head * CFrame.new(0, 1.32, 0.32) * CFrame.Angles(math.rad(-30), 0, 0), metal:Lerp(Color3.new(1, 1, 1), 0.25), Enum.Material.Metal, "TipUp")
	elseif kind == "hammer" then
		tp(m, Vector3.new(0.24, 0.24, 1.9), CFrame.new(0, 0, -0.6), wood, Enum.Material.Wood, "Handle")
		tp(m, Vector3.new(0.5, 1.0, 0.5), CFrame.new(0, 0.1, -1.55), Color3.fromHex("#55585c"), Enum.Material.Metal, "Head")
	else
		tp(m, Vector3.new(0.12, 0.12, 2.2), CFrame.new(0.08, 0, -0.9), Color3.fromHex("#3a3c3f"), Enum.Material.Metal, "ArmA")
		tp(m, Vector3.new(0.12, 0.12, 2.2), CFrame.new(-0.08, 0, -0.9), Color3.fromHex("#3a3c3f"), Enum.Material.Metal, "ArmB")
		local hot = tp(m, Vector3.new(0.3, 0.12, 0.9), CFrame.new(0, 0, -2.2), Color3.fromHex("#ff7a1a"), Enum.Material.Neon, "Work")
		local l = Instance.new("PointLight")
		l.Color = Color3.fromHex("#ff9a4a")
		l.Range = 6
		l.Parent = hot
	end
	for _, p in ipairs(m:GetChildren()) do
		if p ~= grip then
			local w = Instance.new("WeldConstraint")
			w.Part0 = grip
			w.Part1 = p
			w.Parent = p
		end
	end
	m.PrimaryPart = grip
	return m
end

local WEAPON_NAMES = { Dagger = true, Sword = true, Spear = true, Greataxe = true, Fists = true }

local function hideWeapon(char, hide)
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "Grip" then
			local m = d:FindFirstAncestorOfClass("Model")
			if m and m ~= char and WEAPON_NAMES[m.Name] then d.LocalTransparencyModifier = hide and 1 or 0 end
		end
	end
end

---------------------------------------------------------------------------
-- Per-character state
---------------------------------------------------------------------------
local chars = {} -- [char] = state

local function newState(char)
	return { char = char, w = 0, pose = {}, seg = nil, queue = {}, lastSwing = char:GetAttribute("CraftSwing") or 0, variant = 0, rng = Random.new(), tool = nil, toolId = nil }
end

local function copyPose(p)
	local o = {}
	for k, v in pairs(p) do o[k] = { v[1], v[2], v[3] } end
	return o
end

-- go to `to` over dur seconds from wherever the joints are now
local function segment(st, to, dur, ease)
	table.insert(st.queue, { to = to, dur = math.max(dur, 0.03), ease = ease or "inout" })
end

local function easeF(kind, a)
	if kind == "in" then return a * a * a end
	if kind == "out" then return 1 - (1 - a) ^ 3 end
	return a * a * (3 - 2 * a)
end

local function jitter(st, pose, amount)
	local o = {}
	for k, v in pairs(pose) do
		local j = 1 + (st.rng:NextNumber() * 2 - 1) * amount
		o[k] = { v[1] * j, v[2] * j, v[3] * j }
	end
	return o
end

-- aim: bend the strike toward a world point (pitch through shoulders and waist, yaw through the waist)
local function aimed(st, pose, aim)
	if not aim then return pose end
	local root = st.char:FindFirstChild("HumanoidRootPart")
	if not root then return pose end
	local lp = root.CFrame:PointToObjectSpace(aim)
	local flat = math.max(0.5, math.sqrt(lp.X * lp.X + lp.Z * lp.Z))
	local pitch = math.deg(math.atan2(lp.Y + 0.5, flat)) -- + = above the hips
	local yaw = math.deg(math.atan2(-lp.X, -lp.Z))
	local o = copyPose(pose)
	local dp = math.clamp(pitch, -45, 45)
	for _, k in ipairs({ "RS", "LS" }) do
		if o[k] then o[k][1] += dp * 0.55 end
	end
	o.W = o.W or { 0, 0, 0 }
	o.W[1] += -math.clamp(-dp, 0, 45) * 0.35
	o.W[2] += math.clamp(yaw, -35, 35) * 0.6
	if dp < -15 then
		o.RK = { -30 + dp * 0.4, 0, 0 }
		o.LK = { -26 + dp * 0.4, 0, 0 }
	end
	return o
end

local function readyFor(action)
	if action == "MineStatic" or action == "MineActive" then return A.Poses.MineReady end
	if action == "Forge" then return A.Poses.HammerReady end
	if action == "Smelt" then return A.Poses.SmeltReady end
	return nil
end

-- one swing: wind-up, contact (snappy), recovery, back to ready
local function playSwing(st, set, timing, aim)
	local list = A.Swings[set]
	local i = st.variant
	repeat i = st.rng:NextInteger(1, #list) until i ~= st.variant or #list == 1
	st.variant = i
	local v = list[i]
	local ready = readyFor(st.action) or A.Poses.MineReady
	st.queue = {}
	st.seg = nil -- the wind-up starts from wherever the joints are right now
	segment(st, jitter(st, with(ready, v.wind), 0.06), timing.wind, "out")
	segment(st, aimed(st, with(ready, v.contact), aim), timing.contact, "in")
	segment(st, with(ready, v.recover), timing.recover, "out")
	segment(st, ready, timing.settle or 0.35, "inout")
	st.contactAt = os.clock() + timing.wind + timing.contact
end

local function timingFor(st)
	if st.action == "MineStatic" then
		local def = st.toolId and D.get(st.toolId)
		local pick = def and D.pickaxeOf(def)
		local iv = pick and D.staticInterval(pick) or 2.4
		return { wind = iv * 0.42, contact = iv * 0.05, recover = iv * 0.2, settle = iv * 0.25 }
	elseif st.action == "MineActive" then
		return { wind = 0.11, contact = 0.06, recover = 0.14, settle = 0.25 }
	elseif st.action == "Forge" then
		return { wind = 0.2, contact = 0.06, recover = 0.16, settle = 0.3 }
	end
	return { wind = 0.35, contact = 0.12, recover = 0.4, settle = 0.4 }
end

A.onContact = nil -- function(char, action, aim) set by CraftClient for sparks/chips

local function attachTool(st, toolId)
	if st.toolId == toolId then return end
	if st.tool then st.tool:Destroy() st.tool = nil end
	st.toolId = toolId
	if not toolId then
		hideWeapon(st.char, false)
		return
	end
	local hand = st.char:FindFirstChild("RightHand") or st.char:FindFirstChild("Right Arm")
	if not hand then return end
	local tool = A.buildTool(toolId)
	tool:PivotTo(hand.CFrame * CFrame.new(0, -0.2, 0))
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = tool.PrimaryPart
	weld.C0 = CFrame.new(0, -0.2, 0)
	weld.Parent = tool.PrimaryPart
	tool.Parent = st.char
	st.tool = tool
	hideWeapon(st.char, true)
end

local function stateOf(char)
	local st = chars[char]
	if not st then
		st = newState(char)
		chars[char] = st
		char.AncestryChanged:Connect(function(_, parent)
			if not parent then chars[char] = nil end
		end)
	end
	return st
end

-- your own strike / tap: play now (the server's echo is skipped)
function A.strike(aim)
	local char = player.Character
	if not char then return end
	local st = stateOf(char)
	st.action = st.action or "MineActive"
	st.ownUntil = os.clock() + 0.5
	playSwing(st, "Mine", timingFor(st), aim)
end
function A.tap()
	local char = player.Character
	if not char then return end
	local st = stateOf(char)
	st.action = "Forge"
	st.ownUntil = os.clock() + 0.5
	playSwing(st, "Hammer", timingFor(st), nil)
end
-- local forge phase override for your own minigame (bellows / quench)
function A.localPhase(phase, value)
	local char = player.Character
	if not char then return end
	local st = stateOf(char)
	st.localPhase = phase
	st.localValue = value
	st.ownUntil = os.clock() + 0.5
end

---------------------------------------------------------------------------
-- Frame update
---------------------------------------------------------------------------
-- the best pickaxe a character carries hangs across the back (server sets CarriedPick)
local backs = {} -- [char] = { id, model }
A.BackOffset = { pos = Vector3.new(0.45, -0.75, 0.62), dir = Vector3.new(-0.45, 0.89, 0), side = Vector3.new(0.89, 0.45, 0) }
local function updateBack(char)
	local want = char:GetAttribute("CarriedPick")
	local st = chars[char]
	if st and st.toolId then want = nil end -- in the hand instead
	local b = backs[char]
	if b and b.id == want and b.model.Parent then return end
	if b then b.model:Destroy() backs[char] = nil end
	if not want then return end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso then return end
	local model = A.buildTool(want)
	local o = A.BackOffset
	local rel = CFrame.lookAt(o.pos, o.pos + o.dir, o.side)
	model:PivotTo(torso.CFrame * rel)
	local weld = Instance.new("Weld")
	weld.Part0 = torso
	weld.Part1 = model.PrimaryPart
	weld.C0 = rel
	weld.Parent = model.PrimaryPart
	model.Name = "CarriedPick"
	model.Parent = char
	backs[char] = { id = want, model = model }
end

local function step(dt)
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		if char and (char:GetAttribute("CraftAction") or chars[char]) then stateOf(char) end
		if char then updateBack(char) end
	end
	for char in pairs(backs) do
		if not char.Parent then backs[char] = nil end
	end
	for char, st in pairs(chars) do
		if not char.Parent then
			chars[char] = nil
		else
			local action = char:GetAttribute("CraftAction")
			local own = char == player.Character
			if own and st.ownUntil and os.clock() < st.ownUntil and not action then action = st.action end
			if action ~= st.action then
				st.action = action
				st.queue = {}
				st.seg = nil
				local ready = readyFor(action)
				if ready then segment(st, ready, 0.35, "inout") end
			end
			attachTool(st, action and (char:GetAttribute("CraftTool") or (action == "Forge" and "Hammer") or nil) or nil)
			-- swings from the server
			local n = char:GetAttribute("CraftSwing") or 0
			if n ~= st.lastSwing then
				st.lastSwing = n
				local skipOwn = own and (action == "MineActive" or action == "Forge")
				if action and not skipOwn then
					local set = (action == "Forge" and "Hammer") or (action == "Smelt" and "Smelt") or "Mine"
					playSwing(st, set, timingFor(st), char:GetAttribute("CraftAim"))
				end
			end
			-- forge phases that are loops, not swings
			local phase = (own and st.localPhase) or char:GetAttribute("CraftPhase")
			if action == "Forge" and #st.queue == 0 then
				if phase == "heat" then
					local pumping = own and st.localPhase == "heat" and st.localValue or (math.sin(os.clock() * 5) > 0)
					local target = pumping and A.Bellows.down or A.Bellows.up
					segment(st, with(STANCE, target), 0.18, "inout")
				elseif phase == "quench" then
					local down = own and st.localValue
					segment(st, with(STANCE, down and A.Quench.plunge or A.Quench.lift), down and 0.25 or 0.4, "inout")
				end
			end
			-- run the segment queue
			local seg = st.seg
			if not seg and #st.queue > 0 then
				seg = table.remove(st.queue, 1)
				seg.from = copyPose(st.pose)
				seg.t0 = os.clock()
				st.seg = seg
			end
			if seg then
				local a = math.clamp((os.clock() - seg.t0) / seg.dur, 0, 1)
				local e = easeF(seg.ease, a)
				local pose = {}
				local keys = {}
				for k in pairs(seg.to) do keys[k] = true end
				for k in pairs(seg.from) do keys[k] = true end
				for k in pairs(keys) do
					local f = seg.from[k] or { 0, 0, 0 }
					local t = seg.to[k] or { 0, 0, 0 }
					pose[k] = { f[1] + (t[1] - f[1]) * e, f[2] + (t[2] - f[2]) * e, f[3] + (t[3] - f[3]) * e }
				end
				st.pose = pose
				if a >= 1 then st.seg = nil end
			end
			if st.contactAt and os.clock() >= st.contactAt then
				st.contactAt = nil
				if A.onContact then task.spawn(A.onContact, char, st.action, char:GetAttribute("CraftAim")) end
			end
			-- weight: fade in with an action, fade out after (no snap back)
			local wantW = action and 1 or 0
			st.w += (wantW - st.w) * (1 - math.exp(-dt / 0.12))
			if not action and st.w < 0.01 then
				st.w = 0
				attachTool(st, nil)
			end
			-- legs walk normally when moving
			local root = char:FindFirstChild("HumanoidRootPart")
			local moving = root and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 3
			local s = LAYERS.get(char)
			local out = {}
			for k, v in pairs(st.pose) do
				if not (moving and (k == "RH" or k == "LH" or k == "RK" or k == "LK" or k == "R")) then out[k] = v end
			end
			s.craft = out
			s.craftW = st.w
		end
	end
end
RunService.RenderStepped:Connect(step)

return A
]==========])
put(SSS, "ModuleScript", "CraftService", [==========[-- Elysium: Ringbearers — crafting core: skills, gold, inventory helpers, save journal (server)
-- Put this ModuleScript in ServerScriptService, named "CraftService".
--
-- GameServer owns the profile and calls in here ([ElysiumCraft] patches):
--   CRAFT.init(api)            api = { current, sync, notify, addItem, save }
--   CRAFT.pack(c) / CRAFT.unpackInto(slot, raw)   the "craft" part of a character save
--   CRAFT.onPlay(player, c)    a character slot starts: replay any unfinished market step
--   CRAFT.lockedLoad / lockedSave   session-locked profile reads and writes
--
-- Per character (c.craft):
--   xp = { Mining =, Smithing = }   gold = number
--   pending = { [opId] = op }  market steps written to the save before they touch the market
--   orders = { [orderId] = bookItemId }   buys = { [itemId] = { t =, n = } }
-- Every item or gold change that crosses into the market goes through the
-- journal: write the intent to the profile (session-locked save) first, then
-- do the idempotent market step, then clear the intent. A crash anywhere
-- replays the step on the next load and the market answers it the same way.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Craft = ReplicatedStorage:WaitForChild("Craft")
local D = require(Craft:WaitForChild("CraftData"))
local C = D.C
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items

local S = { D = D, C = C }
local api = {}

---------------------------------------------------------------------------
-- Profile glue
---------------------------------------------------------------------------
function S.init(a)
	api = a
end

local function defaults(raw)
	raw = type(raw) == "table" and raw or {}
	local xp = type(raw.xp) == "table" and raw.xp or {}
	local out = {
		xp = { Mining = tonumber(xp.Mining) or 0, Smithing = tonumber(xp.Smithing) or 0 },
		gold = math.max(0, math.floor(tonumber(raw.gold) or C.Market.StartingGold)),
		pending = type(raw.pending) == "table" and raw.pending or {},
		orders = type(raw.orders) == "table" and raw.orders or {},
		buys = type(raw.buys) == "table" and raw.buys or {},
		applied = type(raw.applied) == "table" and raw.applied or {},
	}
	return out
end

function S.pack(c)
	local k = c.craft or defaults(nil)
	return { xp = k.xp, gold = k.gold, pending = k.pending, orders = k.orders, buys = k.buys, applied = k.applied }
end

function S.unpackInto(slot, raw)
	slot.craft = defaults(raw and raw.craft)
end

function S.current(player)
	return api.current and api.current(player) or nil
end

function S.data(player)
	local c = S.current(player)
	if not c then return nil end
	c.craft = c.craft or defaults(nil)
	return c.craft, c
end

function S.notify(player, text)
	if api.notify then api.notify(player, text) end
end

function S.sync(player)
	if api.sync then api.sync(player) end
	S.publish(player)
end

-- Saves the profile now. Returns true when it is on disk (or when this
-- server runs without saving, as in an unpublished Studio place).
function S.save(player)
	if not api.save then return true end
	local ok, res = pcall(api.save, player)
	if not ok then return false end
	return res ~= false
end

-- owner key of the character playing: stable across servers, unique per slot life
function S.ownerKey(player)
	local _, c = S.data(player)
	if not c then return nil end
	local entry = c
	return ("u%d_%d"):format(player.UserId, entry.created or 0)
end

---------------------------------------------------------------------------
-- Skills and gold
---------------------------------------------------------------------------
function S.level(player, skill)
	local k = S.data(player)
	return k and D.levelForXp(k.xp[skill] or 0) or 1
end

function S.publish(player)
	local k = S.data(player)
	if not k then return end
	player:SetAttribute("Gold", k.gold)
	for _, skill in ipairs(C.Skills.Order) do
		player:SetAttribute(skill .. "XP", k.xp[skill] or 0)
		player:SetAttribute(skill .. "Level", D.levelForXp(k.xp[skill] or 0))
	end
end

local craftEvent -- set by CraftServer
function S.setEvent(ev) craftEvent = ev end
function S.fire(player, ...)
	if craftEvent then craftEvent:FireClient(player, ...) end
end

function S.addXP(player, skill, amount)
	local k = S.data(player)
	if not (k and amount and amount > 0) then return end
	local before = D.levelForXp(k.xp[skill] or 0)
	k.xp[skill] = math.min((k.xp[skill] or 0) + amount, D.xpForLevel(C.Skills.MaxLevel) * 1.0 + 200000000)
	local after = D.levelForXp(k.xp[skill])
	S.publish(player)
	S.fire(player, "XP", skill, amount, after)
	if after > before then
		S.notify(player, ("%s level %d."):format(skill, after))
		S.fire(player, "LevelUp", skill, after)
	end
end

function S.gold(player)
	local k = S.data(player)
	return k and k.gold or 0
end

function S.addGold(player, n)
	local k = S.data(player)
	n = math.floor(n or 0)
	if not k or n < 0 then return false end
	k.gold += n
	S.publish(player)
	return true
end

function S.spendGold(player, n)
	local k = S.data(player)
	n = math.floor(n or 0)
	if not k or n < 0 or k.gold < n then return false end
	k.gold -= n
	S.publish(player)
	return true
end

---------------------------------------------------------------------------
-- Inventory helpers (the same tables GameServer saves)
---------------------------------------------------------------------------
local function lists(c) return { c.inv.bar, c.inv.bag } end

function S.count(player, id)
	local _, c = S.data(player)
	if not c then return 0 end
	local n = 0
	for _, list in ipairs(lists(c)) do
		for _, s in ipairs(list) do
			if s and s.id == id then n += s.count end
		end
	end
	return n
end

-- how many of id would fit (stacks first, then empty pack slots)
function S.space(player, id)
	local _, c = S.data(player)
	local def = DEF[id]
	if not (c and def) then return 0 end
	local n = 0
	for _, list in ipairs(lists(c)) do
		for _, s in ipairs(list) do
			if s and s.id == id then n += math.max(0, def.stack - s.count) end
		end
	end
	for _, s in ipairs(c.inv.bag) do
		if not s then n += def.stack end
	end
	return n
end

-- space check for several items at once (each new stack takes a pack slot)
function S.fits(player, adds)
	local _, c = S.data(player)
	if not c then return false end
	local free = 0
	for _, s in ipairs(c.inv.bag) do if not s then free += 1 end end
	for id, n in pairs(adds) do
		local def = DEF[id]
		if not def then return false end
		local room = 0
		for _, list in ipairs(lists(c)) do
			for _, s in ipairs(list) do
				if s and s.id == id then room += math.max(0, def.stack - s.count) end
			end
		end
		local rest = math.max(0, n - room)
		free -= math.ceil(rest / def.stack)
	end
	return free >= 0
end

-- adds; returns how many did not fit. sync = false to batch.
function S.add(player, id, n, noSync)
	if not api.addItem then return n end
	local _, c = S.data(player)
	if not c then return n end
	-- GameServer.addItem syncs on every call; fine for our volumes
	return api.addItem(player, id, n)
end

-- removes exactly n of id or nothing; returns true when removed
function S.remove(player, id, n, noSync)
	local _, c = S.data(player)
	if not c or n <= 0 then return n == 0 end
	if S.count(player, id) < n then return false end
	local left = n
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for i = #list, 1, -1 do
			local s = list[i]
			if left == 0 then break end
			if s and s.id == id then
				local take = math.min(left, s.count)
				s.count -= take
				left -= take
				if s.count <= 0 then
					list[i] = false
					if list == c.inv.bar and c.inv.active == i then c.inv.active = 0 end
				end
			end
		end
	end
	if not noSync then S.sync(player) end
	return true
end

-- removes a whole recipe's inputs atomically ({ [id] = n })
function S.removeAll(player, inputs)
	for id, n in pairs(inputs) do
		if S.count(player, id) < n then return false, id end
	end
	for id, n in pairs(inputs) do S.remove(player, id, n, true) end
	S.sync(player)
	return true
end

-- best pickaxe the player carries that they can use: slot table, def, pick info
function S.findPickaxe(player, oreId)
	local _, c = S.data(player)
	if not c then return nil end
	local level = S.level(player, "Mining")
	local best
	for _, list in ipairs(lists(c)) do
		for _, s in ipairs(list) do
			local def = s and DEF[s.id]
			local pick = def and D.pickaxeOf(def)
			if pick and (pick.minLevel or 1) <= level then
				local dur = s.dur or pick.durability
				if dur > 0 and (not oreId or D.canMine(oreId, level, pick)) then
					if not best or pick.tier > best.pick.tier then best = { slot = s, def = def, pick = pick } end
				end
			end
		end
	end
	return best
end

-- the highest-tier pickaxe carried (any wear), for the model on the back
function S.carriedPick(player)
	local _, c = S.data(player)
	if not c then return nil end
	local bestId, bestTier
	for _, list in ipairs(lists(c)) do
		for _, s in ipairs(list) do
			local def = s and DEF[s.id]
			local pick = def and D.pickaxeOf(def)
			if pick and (not bestTier or pick.tier > bestTier) then bestId, bestTier = s.id, pick.tier end
		end
	end
	return bestId
end

-- uses durability on a carried tool slot; returns remaining
function S.wear(slotTable, def, amount)
	local pick = D.pickaxeOf(def)
	local max = pick and pick.durability or 500
	slotTable.dur = math.max(0, (slotTable.dur or max) - amount)
	return slotTable.dur, max
end

---------------------------------------------------------------------------
-- Journal (pending steps) and op ids
---------------------------------------------------------------------------
function S.newOpId()
	return HttpService:GenerateGUID(false):gsub("-", ""):sub(1, 20)
end

function S.addPending(player, op)
	local k = S.data(player)
	k.pending[op.id] = op
end

function S.clearPending(player, opId)
	local k = S.data(player)
	if k then k.pending[opId] = nil end
end

-- applied op ids (so a replayed collection is never paid twice); kept 30 days
function S.markApplied(player, opId)
	local k = S.data(player)
	k.applied[opId] = os.time()
	local cutoff = os.time() - C.Market.OpKeepDays * 86400
	for id, t in pairs(k.applied) do
		if t < cutoff then k.applied[id] = nil end
	end
end
function S.wasApplied(player, opId)
	local k = S.data(player)
	return k and k.applied[opId] ~= nil
end

local replayHandlers = {}
function S.onReplay(kind, fn) replayHandlers[kind] = fn end

function S.onPlay(player, c)
	c.craft = c.craft or defaults(nil)
	S.publish(player)
	task.spawn(function()
		task.wait(1)
		S.replay(player)
	end)
end

function S.replay(player)
	local k = S.data(player)
	if not k then return end
	for id, op in pairs(k.pending) do
		local h = replayHandlers[op.kind]
		if h then
			local ok, err = pcall(h, player, op)
			if not ok then warn("CraftService: replay " .. tostring(op.kind) .. " failed: " .. tostring(err)) end
		end
	end
end

---------------------------------------------------------------------------
-- Session-locked profile load / save (used by GameServer)
---------------------------------------------------------------------------
S.Lock = { StaleSeconds = 600, Retries = 6, RetryWait = 3 }

-- returns ok, raw (data table or nil) | false, reason
function S.lockedLoad(store, key)
	local jobId = game.JobId ~= "" and game.JobId or ("studio-" .. tostring(RunService:IsStudio()))
	for attempt = 1, S.Lock.Retries do
		local blocked
		local ok, result = pcall(function()
			return store:UpdateAsync(key, function(old)
				blocked = nil
				old = type(old) == "table" and old or nil
				local lock = old and old.lock
				if lock and lock.job ~= jobId and os.time() - (lock.t or 0) < S.Lock.StaleSeconds then
					blocked = lock
					return nil -- cancel: another server holds this save
				end
				old = old or { version = 1 }
				old.lock = { job = jobId, t = os.time() }
				return old
			end)
		end)
		if ok and not blocked then return true, result end
		if not ok then warn("CraftService: locked load error " .. tostring(result)) end
		task.wait(S.Lock.RetryWait)
	end
	return false, "Your save is still open on another server. Rejoin in a minute."
end

-- returns ok, lost (lost = another server took the lock: stop saving)
function S.lockedSave(store, key, data, release)
	local jobId = game.JobId ~= "" and game.JobId or ("studio-" .. tostring(RunService:IsStudio()))
	local lost = false
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(old)
			lost = false
			local lock = type(old) == "table" and old.lock
			if lock and lock.job ~= jobId and os.time() - (lock.t or 0) < S.Lock.StaleSeconds then
				lost = true
				return nil
			end
			data.lock = (not release) and { job = jobId, t = os.time() } or nil
			return data
		end)
	end)
	if not ok then warn("CraftService: save error " .. tostring(err)) end
	return ok and not lost, lost
end

---------------------------------------------------------------------------
-- Stores: real DataStore / MemoryStore when the place can use them, else an
-- in-memory stand-in with the same calls (unpublished Studio places).
-- The stand-in re-runs UpdateAsync transforms when the key changed in
-- between, like the real thing, so the market's retry-safety gets tested.
---------------------------------------------------------------------------
local Mock = {}
Mock.__index = Mock
local mockData = {}
function Mock.new(name)
	mockData[name] = mockData[name] or {}
	return setmetatable({ name = name, data = mockData[name], versions = {}, mock = true }, Mock)
end
local function deep(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in pairs(v) do o[k] = deep(x) end
	return o
end
function Mock:GetAsync(key) return deep(self.data[key]) end
function Mock:SetAsync(key, v) self.data[key] = deep(v) self.versions[key] = (self.versions[key] or 0) + 1 end
function Mock:RemoveAsync(key) local v = self.data[key] self.data[key] = nil return v end
function Mock:UpdateAsync(key, fn, _expiry)
	for _ = 1, 20 do
		local ver = self.versions[key] or 0
		local new = fn(deep(self.data[key]))
		if S.MockYield then task.wait(S.MockYield) end -- tests: let other writers interleave
		if (self.versions[key] or 0) == ver then
			if new == nil then return nil end
			self.data[key] = deep(new)
			self.versions[key] = ver + 1
			return deep(new)
		end
	end
	error("mock UpdateAsync: too much contention")
end
-- sorted map / hash map stand-ins
function Mock:GetRangeAsync() local out = {} for k, v in pairs(self.data) do table.insert(out, { key = k, value = deep(v) }) end return out end

S.Mock = Mock

local storeCache = {}
function S.dataStore(name)
	if storeCache[name] then return storeCache[name] end
	local st
	local ok, res = pcall(function()
		local s = game:GetService("DataStoreService"):GetDataStore(name)
		s:GetAsync("__probe") -- fails in unpublished places
		return s
	end)
	if ok then st = res else st = Mock.new(name) warn("CraftService: DataStore " .. name .. " unavailable, using an in-memory stand-in") end
	storeCache[name] = st
	return st
end

function S.memoryMap(name)
	local key = "mem:" .. name
	if storeCache[key] then return storeCache[key] end
	local st
	local ok, res = pcall(function()
		local m = game:GetService("MemoryStoreService"):GetSortedMap(name)
		m:GetAsync("__probe")
		return m
	end)
	if ok then st = res else st = Mock.new(key) end
	storeCache[key] = st
	return st
end

function S.isMock(store) return type(store) == "table" and store.mock == true end

return S
]==========])
put(SSS, "ModuleScript", "CraftWorld", [==========[-- Elysium: Ringbearers — mining sites, caves, smithies and market halls (server)
-- Put this ModuleScript in ServerScriptService, named "CraftWorld".
--
-- Builds everything at server start from CraftConfig (same seed every server,
-- so vein ids match): workspace.CraftWorld
--   Veins/    one Model per vein: Rock + crystals. Attributes: VeinId, Ore, Mode
--             (static | active), Zone (1-3), Site
--   Caves/    carved terrain cave systems (lift, mine tunnel, three caverns, grottoes)
--   Stations/ furnaces, anvils, jeweller's benches, special forges, suppliers
--   Markets/  Trade Ledger halls with a trading counter and an NPC merchant
-- Surface veins and buildings are dropped onto the map by raycasts; buildings
-- look for a clear spot near their city marker.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local D = require(ReplicatedStorage:WaitForChild("Craft"):WaitForChild("CraftData"))
local C = D.C

local W = {}
W.veins = {} -- [veinId] = model
W.caves = {} -- [siteId] = { entrance = CFrame, inside = CFrame, zones = {CFrame} }
W.hazards = {} -- { pos, radius, dps, label }

local root
local function folder(name, parent)
	local f = parent:FindFirstChild(name) or Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function hex(s) return Color3.fromHex(s) end

local function part(props)
	local p = Instance.new(props.Class or "Part")
	props.Class = nil
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		if k ~= "Parent" then p[k] = v end
	end
	p.Parent = props.Parent
	return p
end

---------------------------------------------------------------------------
-- Map queries
---------------------------------------------------------------------------
local map = workspace:FindFirstChild("ElysiumMap")
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
local groundList = {}
if map then
	for _, n in ipairs({ "Terrain", "Roads", "Towns", "Landmarks" }) do
		local f = map:FindFirstChild(n)
		if f then table.insert(groundList, f) end
	end
end
table.insert(groundList, workspace.Terrain)
ground.FilterDescendantsInstances = groundList

local function anchorPos(name)
	local loc = map and map:FindFirstChild("Locations")
	local m = loc and loc:FindFirstChild(name)
	if not m then return nil end
	return m:IsA("BasePart") and m.Position or m:GetPivot().Position
end
W.anchorPos = anchorPos

local function dropTo(x, z, fromY)
	local hit = workspace:Raycast(Vector3.new(x, fromY or 3000, z), Vector3.new(0, -6000, 0), ground)
	if not hit then return nil end
	local inst = hit.Instance
	local water = map and map:FindFirstChild("Water")
	if water and inst:IsDescendantOf(water) then return nil end
	if hit.Material == Enum.Material.Water then return nil end
	return hit.Position, hit.Normal, inst
end
W.dropTo = dropTo

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
local function clearSpot(center, footprint, height, maxR)
	local excl = { root }
	if map then
		for _, n in ipairs({ "Terrain", "Roads", "Water", "SafeZones", "Sky" }) do
			local f = map:FindFirstChild(n)
			if f then table.insert(excl, f) end
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(excl, p.Character) end end
	overlap.FilterDescendantsInstances = excl
	local rng = Random.new(math.floor(center.X * 7 + center.Z * 13))
	for ring = 0, 10 do
		local r = ring * (maxR or 260) / 10
		local tries = ring == 0 and 1 or 10
		for i = 1, tries do
			local a = (i / tries) * math.pi * 2 + rng:NextNumber() * 0.6
			local x, z = center.X + math.cos(a) * r, center.Z + math.sin(a) * r
			local pos, normal = dropTo(x, z, center.Y + 400)
			if pos and normal.Y > 0.88 then
				local box = CFrame.new(pos + Vector3.new(0, height / 2 + 0.6, 0))
				local hits = workspace:GetPartBoundsInBox(box, Vector3.new(footprint.X, height, footprint.Z), overlap)
				if #hits == 0 then return pos end
			end
		end
	end
	return nil
end
W.clearSpot = clearSpot

---------------------------------------------------------------------------
-- Veins
---------------------------------------------------------------------------
local veinFolder
local veinCount = 0
local ROCK = { Enum.Material.Slate, Enum.Material.Basalt, Enum.Material.Rock }

function W.makeVein(siteId, oreId, mode, zone, cf, rng, embedded)
	local o = C.Ores[oreId]
	veinCount += 1
	local id = siteId .. "_" .. veinCount
	local model = Instance.new("Model")
	model.Name = "Vein_" .. oreId
	local size = Vector3.new(3.6 + rng:NextNumber() * 1.6, 2.6 + rng:NextNumber() * 1.2, 3.4 + rng:NextNumber() * 1.6)
	if oreId == "Adamante" or oreId == "GlacialObsidian" then size *= 1.25 end
	local rockCF = cf * CFrame.new(0, size.Y * 0.32, 0) * CFrame.Angles(rng:NextNumber() * 0.3 - 0.15, rng:NextNumber() * math.pi * 2, rng:NextNumber() * 0.3 - 0.15)
	local rockColor = oreId == "GlacialObsidian" and hex("#c9dbe6") or (oreId == "Obsidian" and hex("#2a2326") or hex("#5c5650"):Lerp(hex("#6f655a"), rng:NextNumber()))
	local rock = part({
		Name = "Rock", Size = size, CFrame = rockCF, Color = rockColor,
		Material = oreId == "GlacialObsidian" and Enum.Material.Glacier or ROCK[rng:NextInteger(1, #ROCK)], Parent = model,
	})
	part({
		Name = "Base", Size = Vector3.new(size.X * 1.15, size.Y * 0.45, size.Z * 0.9),
		CFrame = rockCF * CFrame.new(size.X * 0.12, -size.Y * 0.35, 0) * CFrame.Angles(0, 0.5, 0.1),
		Color = rockColor:Lerp(Color3.new(0, 0, 0), 0.15), Material = rock.Material, Parent = model,
	})
	-- ore crystals poking out of the rock
	local crystalColor = hex(o.color)
	local mat = o.gem and Enum.Material.Glass or (oreId == "Obsidian" and Enum.Material.Glass or (oreId == "Coal" and Enum.Material.Slate or Enum.Material.Metal))
	if oreId == "GlacialObsidian" then mat = Enum.Material.Ice end
	local nCrystal = rng:NextInteger(4, 6)
	for i = 1, nCrystal do
		local dir = Vector3.new(rng:NextNumber() - 0.5, rng:NextNumber() * 0.6 + 0.15, rng:NextNumber() - 0.5).Unit
		local local_ = Vector3.new(dir.X * size.X * 0.48, dir.Y * size.Y * 0.48, dir.Z * size.Z * 0.48)
		local s = 0.45 + rng:NextNumber() * 0.55
		local cp = part({
			Class = o.gem and "Part" or "Part",
			Name = "Crystal", Size = Vector3.new(s * 0.7, s * (o.gem and 1.6 or 0.9), s * 0.7),
			CFrame = rockCF * CFrame.new(local_) * CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(math.rad(90), rng:NextNumber() * 3, 0),
			Color = crystalColor, Material = mat, Reflectance = o.gem and 0.2 or 0.05,
			Transparency = o.gem and 0.15 or 0, CanCollide = false, Parent = model,
		})
		if i == 1 and o.glint > 0.4 then
			local light = Instance.new("PointLight")
			light.Color = crystalColor
			light.Brightness = 0.6 * o.glint
			light.Range = 7
			light.Shadows = false
			light.Parent = cp
		end
	end
	model.PrimaryPart = rock
	model:SetAttribute("VeinId", id)
	model:SetAttribute("Ore", oreId)
	model:SetAttribute("Mode", mode)
	model:SetAttribute("Zone", zone or 1)
	model:SetAttribute("Site", siteId)
	if embedded then model:SetAttribute("Embedded", true) end
	-- interaction: click (mouse/touch) or the prompt (keyboard/gamepad)
	local cd = Instance.new("ClickDetector")
	cd.MaxActivationDistance = C.Mining.Range + 8
	cd.Parent = rock
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = mode == "active" and "Strike" or "Mine"
	prompt.ObjectText = o.name .. (mode == "active" and " (active vein)" or "")
	prompt.MaxActivationDistance = C.Mining.Range
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Style = Enum.ProximityPromptStyle.Default
	prompt.Parent = rock
	model.Parent = veinFolder
	W.veins[id] = model
	return model
end

local function weightedPick(weights, rng)
	local total = 0
	for _, w in pairs(weights) do total += w end
	local r = rng:NextNumber() * total
	local keys = {}
	for k in pairs(weights) do table.insert(keys, k) end
	table.sort(keys)
	for _, k in ipairs(keys) do
		r -= weights[k]
		if r <= 0 then return k end
	end
	return keys[#keys]
end
W.weightedPick = weightedPick

-- a cluster of veins of one ore, with rare embedded nodes, around cf
local function cluster(siteId, zone, weights, centerCF, rng, spread, modeFn)
	local ore = weightedPick(weights, rng)
	local n = rng:NextInteger(C.Caves.ClusterSize[1], C.Caves.ClusterSize[2])
	for i = 1, n do
		local a = rng:NextNumber() * math.pi * 2
		local r = (i == 1) and 0 or (4 + rng:NextNumber() * spread)
		local cf = centerCF * CFrame.new(math.cos(a) * r, 0, math.sin(a) * r)
		local this, embedded = ore, false
		for _, e in ipairs(C.Caves.Embedded) do
			if e[1] ~= ore and rng:NextNumber() < e[2] * (C.Caves.EmbeddedDepth[zone] or 1) then
				this, embedded = e[1], true
				break
			end
		end
		W.makeVein(siteId, this, modeFn(rng), zone, cf, rng, embedded)
	end
end

local function modeRoll(rng)
	return rng:NextNumber() < C.Caves.ActiveShare and "active" or "static"
end

---------------------------------------------------------------------------
-- Caves: carved terrain cave systems (one 1000-stud cell each, deep under the map)
--   lift shaft -> timbered mine tunnel with rails -> cavern 1 (entrance zone)
--   -> winding descending tunnel -> cavern 2 (middle: pool, glowing fungi, side grotto)
--   -> winding tunnel -> cavern 3 (deep: crystals, lava cracks, side grotto)
-- Terrain gives rough rock walls, domed ceilings, stalactites and columns.
---------------------------------------------------------------------------
local caveFolder
local T = workspace.Terrain
local UP = Vector3.new(0, 1, 0)
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { workspace.Terrain }

local function torch(parent, cf)
	local p = part({ Name = "Torch", Size = Vector3.new(0.4, 1.6, 0.4), CFrame = cf, Color = hex("#5a3d26"), Material = Enum.Material.Wood, CanCollide = false, Parent = parent })
	local flame = part({ Name = "Flame", Size = Vector3.new(0.5, 0.6, 0.5), CFrame = cf * CFrame.new(0, 1, 0), Color = hex("#ffb347"), Material = Enum.Material.Neon, CanCollide = false, Parent = parent })
	local l = Instance.new("PointLight")
	l.Color = hex("#ffb066")
	l.Range = 24
	l.Brightness = 1.4
	l.Shadows = true
	l.Parent = flame
	local fire = Instance.new("Fire")
	fire.Size = 2
	fire.Heat = 4
	fire.Parent = flame
	return p
end

local function lantern(parent, pos, range)
	part({ Name = "Chain", Size = Vector3.new(0.12, 1.2, 0.12), CFrame = CFrame.new(pos + Vector3.new(0, 0.9, 0)), Color = hex("#2b2b2b"), Material = Enum.Material.Metal, CanCollide = false, Parent = parent })
	part({ Name = "LanternCap", Size = Vector3.new(0.8, 0.25, 0.8), CFrame = CFrame.new(pos + Vector3.new(0, 0.45, 0)), Color = hex("#2b2b2b"), Material = Enum.Material.Metal, CanCollide = false, Parent = parent })
	local glass = part({ Name = "Lantern", Size = Vector3.new(0.6, 0.7, 0.6), CFrame = CFrame.new(pos), Color = hex("#ffc874"), Material = Enum.Material.Neon, Transparency = 0.15, CanCollide = false, Parent = parent })
	local l = Instance.new("PointLight")
	l.Color = hex("#ffbe73")
	l.Range = range or 18
	l.Brightness = 1.2
	l.Shadows = false
	l.Parent = glass
end

local function rotY(v, a)
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(v.X * c - v.Z * s, v.Y, v.X * s + v.Z * c)
end

local function pickMat(pal, rng)
	local total = 0
	for _, e in ipairs(pal) do total += e[2] end
	local r = rng:NextNumber() * total
	for _, e in ipairs(pal) do
		r -= e[2]
		if r <= 0 then return e[1] end
	end
	return pal[1][1]
end

local function caveWeights(site, zone)
	local Ty = C.Caves.Types[site.cave]
	local w
	if site.cave == "Gem" then
		w = ({ { [site.gem] = 3, Coal = 2, Copper = 1 }, { [site.gem] = 6, Iron = 1 }, { [site.gem] = 8 } })[zone]
	else
		w = {}
		for k, v in pairs(Ty.zones[zone]) do w[k] = v end
	end
	if zone == 3 and site.cave ~= "Gem" and site.cave ~= "PlatinumGold" then
		w.Mithral = (w.Mithral or 0) + C.Caves.UnderworldMithral
	end
	return w
end

-- a cave under construction: every carve is queued, then written shell -> air -> floor
local function newPlan()
	return { shell = {}, air = {}, floors = {}, tubes = {}, caverns = {} }
end

local function planCavern(plan, center, R, rng, zone, pal)
	local G = C.CaveGen.Cavern
	local cav = { center = center, R = R, zone = zone }
	local n = rng:NextInteger(G.balls[1], G.balls[2])
	for i = 1, n do
		local a = rng:NextNumber() * math.pi * 2
		local d = (i == 1) and 0 or rng:NextNumber() * R * 0.45
		local rb = R * (0.55 + rng:NextNumber() * 0.2)
		local c = center + Vector3.new(math.cos(a) * d, rb * (0.45 + rng:NextNumber() * 0.25), math.sin(a) * d)
		table.insert(plan.shell, { c, rb + C.CaveGen.Shell, pickMat(pal, rng) })
		table.insert(plan.air, { c, rb })
	end
	-- a dome or two above, so ceilings are uneven
	for _ = 1, 2 do
		local a = rng:NextNumber() * math.pi * 2
		local c = center + Vector3.new(math.cos(a) * R * 0.3, R * 0.9, math.sin(a) * R * 0.3)
		local rb = R * 0.42
		table.insert(plan.shell, { c, rb + C.CaveGen.Shell, pickMat(pal, rng) })
		table.insert(plan.air, { c, rb })
	end
	table.insert(plan.floors, { kind = "cyl", cf = CFrame.new(center - Vector3.new(0, 8, 0)), h = 16, r = R * 1.05, mat = pal.floor })
	table.insert(plan.caverns, cav)
	return cav
end

-- a tube along points { pos (floor point), r }
local function planTube(plan, pts, pal, rng)
	local tube = { samples = {} }
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local seg = b.pos - a.pos
		local len = seg.Magnitude
		local steps = math.max(1, math.ceil(len / 3))
		for s = 0, steps - 1 do
			local t = s / steps
			local p = a.pos:Lerp(b.pos, t)
			local r = a.r + (b.r - a.r) * t
			local c = p + UP * (r * 0.55)
			table.insert(plan.shell, { c, r + C.CaveGen.Shell, pickMat(pal, rng) })
			table.insert(plan.air, { c, r })
			table.insert(tube.samples, { p, r })
		end
		-- floor slab along the segment
		local flat = Vector3.new(seg.X, 0, seg.Z)
		if flat.Magnitude > 0.1 then
			local mid = (a.pos + b.pos) / 2
			local cf = CFrame.lookAt(mid, mid + seg) * CFrame.new(0, -5, 0)
			table.insert(plan.floors, { kind = "block", cf = cf, size = Vector3.new(math.min(a.r, b.r) * 1.7, 10, len + 4), mat = pal.floor })
		end
	end
	table.insert(plan.tubes, tube)
	return tube
end

-- path between two floor points: flat out of the first cavern, winding descent, flat into the next
local function windingPoints(from, to, flatA, flatB, rng)
	local G = C.CaveGen.Tunnel
	local dir = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local dist = dir.Magnitude
	dir = dir.Unit
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local pts = {}
	local r0 = G.radius[1] + rng:NextNumber() * (G.radius[2] - G.radius[1])
	table.insert(pts, { pos = from, r = r0 })
	table.insert(pts, { pos = from + dir * flatA, r = r0 })
	local n = 5
	local phase = rng:NextNumber() * math.pi * 2
	local wig = G.wiggle * (dist - flatA - flatB) / 4
	for i = 1, n - 1 do
		local t = i / n
		local along = flatA + (dist - flatA - flatB) * t
		local y = from.Y + (to.Y - from.Y) * t
		local lateral = math.sin(phase + t * math.pi * 2) * wig
		local p = from + dir * along + side * lateral
		table.insert(pts, { pos = Vector3.new(p.X, y, p.Z), r = G.radius[1] + rng:NextNumber() * (G.radius[2] - G.radius[1]) })
	end
	table.insert(pts, { pos = to - dir * flatB, r = r0 })
	table.insert(pts, { pos = to, r = r0 })
	return pts
end

local function writePlan(plan)
	local ops = 0
	local function tick()
		ops += 1
		if ops % 150 == 0 then task.wait() end
	end
	for _, s in ipairs(plan.shell) do T:FillBall(s[1], s[2], s[3]) tick() end
	for _, a in ipairs(plan.air) do T:FillBall(a[1], a[2], Enum.Material.Air) tick() end
	for _, f in ipairs(plan.floors) do
		if f.kind == "cyl" then T:FillCylinder(f.cf, f.h, f.r, f.mat) else T:FillBlock(f.cf, f.size, f.mat) end
		tick()
	end
end

local function rayDown(pos, dist)
	return workspace:Raycast(pos, Vector3.new(0, -(dist or 40), 0), terrainOnly)
end

-- the timbered mine tunnel from the lift to the first cavern
local function mineTunnel(model, O, dir, L, pal)
	local G = C.CaveGen
	local look = CFrame.lookAt(O, O + dir)
	-- lift shaft and tunnel, cut as boxes into a rock block
	T:FillBlock(look * CFrame.new(0, 14, -L / 2 + 2), Vector3.new(32, 46, L + 28), pal[1][1])
	T:FillBlock(look * CFrame.new(0, 28, 0), Vector3.new(14, 56, 14), Enum.Material.Air) -- the shaft
	T:FillBlock(look * CFrame.new(0, 5.5, -L / 2), Vector3.new(11, 11, L), Enum.Material.Air)
	T:FillBlock(look * CFrame.new(0, -4, -L / 2), Vector3.new(12, 8, L + 6), pal.floor)
	local wood, dark = hex("#6b4a2e"), hex("#4a3320")
	-- timber sets every 8 studs, lanterns on every other one
	local k = 0
	for z = 6, L - 2, 8 do
		k += 1
		local base = look * CFrame.new(0, 0, -z)
		for _, sx in ipairs({ -1, 1 }) do
			part({ Name = "Post", Size = Vector3.new(1, 10, 1), CFrame = base * CFrame.new(sx * 4.6, 5, 0), Color = wood, Material = Enum.Material.Wood, Parent = model })
		end
		part({ Name = "Cap", Size = Vector3.new(10.6, 1.1, 1.2), CFrame = base * CFrame.new(0, 10.4, 0), Color = dark, Material = Enum.Material.Wood, Parent = model })
		part({ Name = "Lagging", Size = Vector3.new(10.6, 0.3, 6.8), CFrame = base * CFrame.new(0, 11.1, 3.4), Color = dark, Material = Enum.Material.WoodPlanks, CanCollide = false, Parent = model })
		if k % 2 == 1 then lantern(model, (base * CFrame.new(0, 8.6, 0)).Position, 20) end
	end
	-- rails and sleepers
	local railCF = look * CFrame.new(0, 0.15, -L / 2 - 2)
	for _, sx in ipairs({ -1.5, 1.5 }) do
		part({ Name = "Rail", Size = Vector3.new(0.25, 0.3, L + 8), CFrame = railCF * CFrame.new(sx, 0.25, 0), Color = hex("#5d5a57"), Material = Enum.Material.Metal, CanCollide = false, Parent = model })
	end
	for z = 3, L + 4, 2.6 do
		part({ Name = "Sleeper", Size = Vector3.new(4.4, 0.25, 0.8), CFrame = look * CFrame.new(0, 0.1, -z), Color = dark, Material = Enum.Material.Wood, CanCollide = false, Parent = model })
	end
	-- a minecart of ore near the end
	local cart = look * CFrame.new(0, 1.6, -L + 6)
	part({ Name = "Cart", Size = Vector3.new(3.6, 2.2, 4.6), CFrame = cart, Color = hex("#4b3a2a"), Material = Enum.Material.WoodPlanks, Parent = model })
	part({ Name = "CartBand", Size = Vector3.new(3.8, 0.3, 4.8), CFrame = cart * CFrame.new(0, 0.9, 0), Color = hex("#3a3a3a"), Material = Enum.Material.Metal, CanCollide = false, Parent = model })
	part({ Name = "CartOre", Size = Vector3.new(3.1, 0.8, 4.1), CFrame = cart * CFrame.new(0, 1.2, 0), Color = hex("#4a4540"), Material = Enum.Material.Pebble, CanCollide = false, Parent = model })
	for _, sx in ipairs({ -1.5, 1.5 }) do
		for _, sz in ipairs({ -1.5, 1.5 }) do
			local w = part({ Name = "Wheel", Size = Vector3.new(0.3, 1, 1), CFrame = cart * CFrame.new(sx * 1.25, -1.1, sz), Color = hex("#2e2e2e"), Material = Enum.Material.Metal, CanCollide = false, Parent = model })
			w.Shape = Enum.PartType.Cylinder
		end
	end
	-- crates and a pick rack by the lift
	part({ Name = "Crate", Size = Vector3.new(2.6, 2.6, 2.6), CFrame = look * CFrame.new(4, 1.3, -9) * CFrame.Angles(0, 0.3, 0), Color = hex("#8a6a42"), Material = Enum.Material.WoodPlanks, Parent = model })
	part({ Name = "Crate", Size = Vector3.new(2, 2, 2), CFrame = look * CFrame.new(4.2, 3.6, -9.2) * CFrame.Angles(0, -0.2, 0), Color = hex("#7a5c38"), Material = Enum.Material.WoodPlanks, Parent = model })
	-- the lift: a cage at the shaft bottom, cables up into the dark, daylight far above
	local cageCF = look
	part({ Name = "LiftFloor", Size = Vector3.new(9, 0.8, 9), CFrame = cageCF * CFrame.new(0, -0.4, 0), Color = hex("#5a4632"), Material = Enum.Material.WoodPlanks, Parent = model })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part({ Name = "CagePost", Size = Vector3.new(0.5, 9, 0.5), CFrame = cageCF * CFrame.new(sx * 4.2, 4.5, sz * 4.2), Color = hex("#3c3c3c"), Material = Enum.Material.Metal, Parent = model })
		end
		part({ Name = "CageSide", Size = Vector3.new(0.2, 8, 8.4), CFrame = cageCF * CFrame.new(sx * 4.3, 4.5, 0), Color = hex("#3c3c3c"), Material = Enum.Material.DiamondPlate, Transparency = 0.55, CanCollide = true, Parent = model })
	end
	part({ Name = "CageBack", Size = Vector3.new(8.4, 8, 0.2), CFrame = cageCF * CFrame.new(0, 4.5, 4.3), Color = hex("#3c3c3c"), Material = Enum.Material.DiamondPlate, Transparency = 0.55, Parent = model })
	part({ Name = "CageTop", Size = Vector3.new(9, 0.6, 9), CFrame = cageCF * CFrame.new(0, 9.2, 0), Color = hex("#3c3c3c"), Material = Enum.Material.Metal, Parent = model })
	for _, sx in ipairs({ -2, 2 }) do
		part({ Name = "Cable", Size = Vector3.new(0.2, 48, 0.2), CFrame = cageCF * CFrame.new(sx, 33.5, 0), Color = hex("#9a8f7a"), Material = Enum.Material.Fabric, CanCollide = false, Parent = model })
	end
	local sky = part({ Name = "ShaftLight", Size = Vector3.new(10, 0.5, 10), CFrame = cageCF * CFrame.new(0, 55, 0), Color = hex("#dfe9f2"), Material = Enum.Material.Neon, CanCollide = false, Parent = model })
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Bottom
	beam.Angle = 35
	beam.Range = 60
	beam.Brightness = 1.6
	beam.Color = hex("#cfe0ee")
	beam.Parent = sky
	lantern(model, (cageCF * CFrame.new(0, 8.2, 0)).Position, 16)
	-- the lift lever: leave the cave
	local lever = part({ Name = "LiftLever", Size = Vector3.new(0.4, 2.4, 0.4), CFrame = cageCF * CFrame.new(-3.2, 2.2, 3.2) * CFrame.Angles(0.4, 0, 0), Color = hex("#8a2b1e"), Material = Enum.Material.Metal, Parent = model })
	return lever
end

local function decorate(model, cav, rng, site, pal, placed)
	local G = C.CaveGen
	local c, R, zone = cav.center, cav.R, cav.zone
	-- stalactites, stalagmites and the odd column
	for i = 1, G.Stalactites do
		local a = rng:NextNumber() * math.pi * 2
		local d = rng:NextNumber() * R * 0.85
		local p = c + Vector3.new(math.cos(a) * d, 7, math.sin(a) * d)
		local up = workspace:Raycast(p, UP * 80, terrainOnly)
		if up then
			local m = rng:NextInteger(1, 3) == 1 and Enum.Material.Limestone or pickMat(pal, rng)
			local len = 1 + rng:NextNumber() * 0.8
			T:FillBall(up.Position - UP * 1.5 * len, 3.4, m)
			T:FillBall(up.Position - UP * 4 * len, 2.6, m)
			T:FillBall(up.Position - UP * 6.2 * len, 2.1, m)
			if i % 4 == 0 and (up.Position.Y - c.Y) < 34 then -- a full column
				T:FillCylinder(CFrame.new((up.Position + Vector3.new(p.X, c.Y, p.Z)) / 2), up.Position.Y - c.Y, 3, m)
				table.insert(placed, Vector3.new(p.X, c.Y, p.Z))
			end
		end
	end
	for _ = 1, G.Stalagmites do
		local a = rng:NextNumber() * math.pi * 2
		local d = R * (0.35 + rng:NextNumber() * 0.55)
		local p = c + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		local ok = true
		for _, q in ipairs(placed) do if (q - p).Magnitude < 7 then ok = false break end end
		if ok then
			local m = pickMat(pal, rng)
			T:FillBall(p + UP * 0.5, 3.2, m)
			T:FillBall(p + UP * 3, 2.4, m)
			T:FillBall(p + UP * 5, 2, m)
			table.insert(placed, p)
		end
	end
	-- wall torches (the miners lit the first two caverns better than the deep)
	for i = 1, G.Torches[zone] do
		local a = (i / G.Torches[zone]) * math.pi * 2 + rng:NextNumber() * 0.6
		local from = c + UP * 7
		local hit = workspace:Raycast(from, Vector3.new(math.cos(a), 0, math.sin(a)) * (R * 2), terrainOnly)
		if hit then
			local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
			if n.Magnitude > 0.3 then
				torch(model, CFrame.lookAt(hit.Position + n.Unit * 0.6, hit.Position + n.Unit * 2) * CFrame.Angles(math.rad(-20), 0, 0))
			end
		end
	end
	-- zone 2: a still pool and glowing fungi
	if zone == 2 then
		local a = rng:NextNumber() * math.pi * 2
		local p = c + Vector3.new(math.cos(a) * R * 0.45, 0, math.sin(a) * R * 0.45)
		T:FillBall(p - UP * 2, 8, Enum.Material.Air)
		T:FillBall(p - UP * 2.5, 7.5, Enum.Material.Water)
		T:FillCylinder(CFrame.new(p + UP * 5), 10, 10, Enum.Material.Air)
		cav.pool = p
		table.insert(placed, p)
		for k = 1, G.Fungi do
			local fa = a + (rng:NextNumber() - 0.5) * 2.2
			local fd = R * (0.5 + rng:NextNumber() * 0.4)
			local fp = c + Vector3.new(math.cos(fa) * fd, 6, math.sin(fa) * fd)
			local hit = rayDown(fp, 14)
			if hit and (hit.Position - p).Magnitude > 9 then
				local h = 0.8 + rng:NextNumber() * 1.6
				local col = hex(k % 3 == 0 and "#7fe0d0" or "#5fc6ff")
				part({ Name = "FungusStem", Size = Vector3.new(0.35, h, 0.35), CFrame = CFrame.new(hit.Position + UP * h / 2), Color = hex("#d9d2c0"), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = model })
				local cap = part({ Name = "FungusCap", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(hit.Position + UP * h), Color = col, Material = Enum.Material.Neon, CanCollide = false, Parent = model })
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Scale = Vector3.new(1.2 + h * 0.4, 0.45, 1.2 + h * 0.4)
				mesh.Parent = cap
				if k % 3 == 1 then
					local l = Instance.new("PointLight")
					l.Color = col
					l.Range = 12
					l.Brightness = 0.9
					l.Shadows = false
					l.Parent = cap
				end
			end
		end
	end
	-- zone 3: crystals on the walls; lava cracks in hot or iron caves
	if zone == 3 then
		local col = hex(site.gem and C.Ores[site.gem].color or (G.CrystalColor[site.cave] or "#9fd8ff"))
		for k = 1, G.Crystals do
			local a = rng:NextNumber() * math.pi * 2
			local from = c + UP * (6 + rng:NextNumber() * 6)
			local hit = workspace:Raycast(from, Vector3.new(math.cos(a), 0, math.sin(a)) * (R * 2), terrainOnly)
			if hit then
				local base = CFrame.lookAt(hit.Position, hit.Position + hit.Normal)
				for j = 1, 3 do
					local s = 0.6 + rng:NextNumber() * 0.8
					local cp = part({ Name = "Crystal", Size = Vector3.new(s * 0.6, s * 0.6, s * 2.6),
						CFrame = base * CFrame.Angles((rng:NextNumber() - 0.5) * 1.1, (rng:NextNumber() - 0.5) * 1.1, 0) * CFrame.new(0, 0, -s * 0.9),
						Color = col, Material = Enum.Material.Glass, Transparency = 0.2, Reflectance = 0.2, CanCollide = false, Parent = model })
					if j == 1 and k % 2 == 1 then
						local l = Instance.new("PointLight")
						l.Color = col
						l.Range = 14
						l.Brightness = 0.8
						l.Shadows = false
						l.Parent = cp
					end
				end
			end
		end
		if G.Lava[site.cave] then
			for _ = 1, 4 do
				local a = rng:NextNumber() * math.pi * 2
				local p = c + Vector3.new(math.cos(a) * R * 0.6, 0, math.sin(a) * R * 0.6)
				T:FillBall(p - UP * 2.2, 3.2, Enum.Material.CrackedLava)
				local glow = part({ Name = "LavaGlow", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(p + UP * 1), Transparency = 1, CanCollide = false, Parent = model })
				local l = Instance.new("PointLight")
				l.Color = hex("#ff6a2a")
				l.Range = 12
				l.Brightness = 1
				l.Shadows = false
				l.Parent = glow
			end
		end
	end
end

-- veins in a cavern: clusters on the floor along the walls and set into the walls
local function veinsIn(site, cav, count, rng, placed, keepClear)
	local zone = cav.zone
	local weights = caveWeights(site, zone)
	local c, R = cav.center, cav.R
	local made, tries = 0, 0
	cav.dbg = { noHit = 0, noFloor = 0, blocked = 0, wallSteep = 0 }
	local function clear(p)
		for _, q in ipairs(placed) do if (q - p).Magnitude < 6.5 then return false end end
		for _, s in ipairs(keepClear) do
			if (Vector3.new(s[1].X, 0, s[1].Z) - Vector3.new(p.X, 0, p.Z)).Magnitude < s[2] + 3 and math.abs(s[1].Y - p.Y) < 8 then return false end
		end
		if cav.pool and (cav.pool - p).Magnitude < 11 then return false end
		return true
	end
	while made < count and tries < 60 do
		tries += 1
		local ore = weightedPick(weights, rng)
		local n = math.min(rng:NextInteger(C.Caves.ClusterSize[1], C.Caves.ClusterSize[2]), count - made)
		local a0 = rng:NextNumber() * math.pi * 2
		local onWall = rng:NextNumber() < C.CaveGen.WallVeinShare
		for i = 1, n do
			local a = a0 + (i - 1) * 0.22 * (i % 2 == 0 and 1 or -1)
			local dirH = Vector3.new(math.cos(a), 0, math.sin(a))
			local hit = workspace:Raycast(c + UP * 7, dirH * (R * 2), terrainOnly)
			if hit and onWall then -- again at chest height, from just off the wall
				local d = (Vector3.new(hit.Position.X, c.Y, hit.Position.Z) - c).Magnitude
				hit = workspace:Raycast(c + dirH * math.max(d - 7, 0) + UP * (2.5 + rng:NextNumber() * 1.5), dirH * 14, terrainOnly) or hit
			end
			if hit then
				local cf
				if onWall then
					local n3 = hit.Normal
					if math.abs(n3.Y) < 0.6 then
						cf = CFrame.lookAt(hit.Position, hit.Position + n3) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.new(0, -0.8, 0)
					end
				else
					local fp = hit.Position - dirH * (4 + rng:NextNumber() * 3) + UP * 6
					local down = rayDown(fp, 16)
					if down and down.Normal.Y > 0.7 then cf = CFrame.new(down.Position) end
				end
				if not cf then
					if onWall then cav.dbg.wallSteep += 1 else cav.dbg.noFloor += 1 end
				elseif not clear(cf.Position) then
					cav.dbg.blocked += 1
				end
				if cf and clear(cf.Position) then
					local this, embedded = ore, false
					for _, e in ipairs(C.Caves.Embedded) do
						if e[1] ~= ore and rng:NextNumber() < e[2] * (C.Caves.EmbeddedDepth[zone] or 1) then
							this, embedded = e[1], true
							break
						end
					end
					W.makeVein(site.id, this, modeRoll(rng), zone, cf, rng, embedded)
					table.insert(placed, cf.Position)
					made += 1
				end
			else
				cav.dbg.noHit += 1
			end
		end
	end
	return made
end

-- where each cave's interior goes: its own cell of the underground grid
local caveSlot = 0
local function caveOrigin()
	local G = C.CaveGen.Grid
	local i = caveSlot
	caveSlot += 1
	return Vector3.new(G.origin[1] + (i % G.perRow) * G.cell, C.CaveDepth, G.origin[2] + math.floor(i / G.perRow) * G.cell)
end

function W.buildCave(site, entranceCF)
	local G = C.CaveGen
	local rng = Random.new(#site.id * 997 + (site.id:byte(1) or 0) * 31)
	local model = Instance.new("Model")
	model.Name = "Cave_" .. site.id
	model:SetAttribute("Site", site.id)
	model.Parent = caveFolder
	local deep = site.cave == "ColdIron" or site.cave == "PlatinumGold"
	local pals = {}
	for z = 1, 3 do
		local pal = {}
		for _, e in ipairs(G.Palettes[z]) do table.insert(pal, { Enum.Material[e[1]], e[2] }) end
		pal.floor = Enum.Material[G.Floors[z]]
		pals[z] = pal
	end
	if site.cave == "Gem" then
		pals[3] = { { Enum.Material.Basalt, 3 }, { Enum.Material.Slate, 2 }, { Enum.Material.Salt, 1 }, floor = Enum.Material.Slate }
	end
	-- layout
	local O = caveOrigin()
	local dir = Vector3.new(0, 0, 1)
	local L = G.MineTunnel
	local plan = newPlan()
	local R1 = G.Cavern.radius[1] + rng:NextNumber() * (G.Cavern.radius[2] - G.Cavern.radius[1])
	local tunnelEnd = O + dir * L
	local c1 = tunnelEnd + dir * (R1 * 0.9)
	local cav1 = planCavern(plan, c1, R1, rng, 1, pals[1])
	planTube(plan, { { pos = tunnelEnd - dir * 2, r = 6 }, { pos = c1, r = 7 } }, pals[1], rng)
	local prev, prevR, heading = c1, R1, 0
	local cavs = { cav1 }
	for z = 2, 3 do
		local R = G.Cavern.radius[1] + rng:NextNumber() * (G.Cavern.radius[2] - G.Cavern.radius[1])
		heading += (rng:NextNumber() - 0.5) * 2 * G.Tunnel.turn
		local len = G.Tunnel.length[1] + rng:NextNumber() * (G.Tunnel.length[2] - G.Tunnel.length[1])
		local drop = math.floor((G.Tunnel.drop[1] + rng:NextNumber() * (G.Tunnel.drop[2] - G.Tunnel.drop[1])) / 4 + 0.5) * 4 -- floors on the voxel grid
		local d = rotY(dir, heading)
		local cz = prev + d * (prevR + len + R) - UP * drop
		planTube(plan, windingPoints(prev, cz, prevR + 4, R + 4, rng), pals[z], rng)
		local cav = planCavern(plan, cz, R, rng, z, pals[z])
		table.insert(cavs, cav)
		-- a side passage to a small grotto
		local sideA = heading + (rng:NextInteger(0, 1) == 0 and -1 or 1) * (math.pi / 2 + (rng:NextNumber() - 0.5) * 0.6)
		local gr = G.Grotto.radius
		local gc = cz + rotY(dir, sideA) * (R + G.Grotto.length + gr) - UP * 4
		gc = Vector3.new(gc.X, cz.Y - 4, gc.Z)
		planTube(plan, windingPoints(cz, gc, R + 3, gr + 3, rng), pals[z], rng)
		local g = planCavern(plan, gc, gr, rng, z, pals[z])
		g.grotto = true
		table.insert(cavs, g)
		prev, prevR = cz, R
	end
	-- carve: the mine tunnel block first, then the natural rock
	writePlan({ shell = plan.shell, air = {}, floors = {} })
	local lever = mineTunnel(model, O, dir, L, pals[1])
	writePlan({ shell = {}, air = plan.air, floors = plan.floors })
	-- re-cut the timbered tunnel in case a cavern shell crossed it
	local look = CFrame.lookAt(O, O + dir)
	T:FillBlock(look * CFrame.new(0, 5.5, -L / 2), Vector3.new(11, 11, L), Enum.Material.Air)
	T:FillBlock(look * CFrame.new(0, 28, 0), Vector3.new(14, 56, 14), Enum.Material.Air)
	T:FillBlock(look * CFrame.new(0, -4, -L / 2), Vector3.new(12, 8, L + 6), pals[1].floor)
	-- decoration, then veins (keep tunnel mouths and the lift clear)
	local keepClear = { { O, 9 } }
	for _, tube in ipairs(plan.tubes) do
		for _, s in ipairs(tube.samples) do table.insert(keepClear, { s[1], s[2] }) end
	end
	local placed = {}
	for _, cav in ipairs(cavs) do decorate(model, cav, rng, site, pals[cav.zone], placed) end
	-- veins: the zone budget split between the cavern and its grotto
	local zones = {}
	for z = 1, 3 do
		local per = C.Caves.VeinsPerZone[z]
		local main, grotto
		for _, cav in ipairs(cavs) do
			if cav.zone == z then
				if cav.grotto then grotto = cav else main = cav end
			end
		end
		local inGrotto = grotto and math.min(G.Grotto.veins, per) or 0
		-- tube samples inside the cavern itself don't block veins
		local function clearFor(cav)
			local list = {}
			for _, kc in ipairs(keepClear) do
				if (Vector3.new(kc[1].X, cav.center.Y, kc[1].Z) - cav.center).Magnitude > cav.R * 0.75 then table.insert(list, kc) end
			end
			return list
		end
		local made = veinsIn(site, main, per - inGrotto, rng, placed, clearFor(main))
		if grotto then made += veinsIn(site, grotto, per - made, rng, placed, clearFor(grotto)) end
		zones[z] = CFrame.new(main.center)
	end
	-- the lift lever takes you back up
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = "Ride the lift up"
	pr.ObjectText = site.name
	pr.MaxActivationDistance = 9
	pr.RequiresLineOfSight = false
	pr.Parent = lever
	lever:SetAttribute("CaveExit", site.id)
	local inside = CFrame.lookAt(O + UP * 3.2 - dir * 1, O + UP * 3.2 + dir * 10)
	W.caves[site.id] = { entrance = entranceCF, inside = inside, zones = zones, name = site.name, origin = O, cavs = cavs, minLevel = (C.Caves.Types[site.cave] or {}).minLevel }
	return model
end

-- the mine head on the surface: a timbered adit in a rocky outcrop; coal at the mouth
function W.buildEntrance(site, pos, parent, rng)
	local m = Instance.new("Model")
	m.Name = "CaveEntrance_" .. site.id
	local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0)
	local stone, wood, dark = hex("#5d564f"), hex("#6b4a2e"), hex("#4a3320")
	-- outcrop: overlapping boulders behind and around the mouth
	for i = 1, 9 do
		local a = math.pi * (0.15 + 0.7 * (i - 1) / 8)
		local r = 7 + rng:NextNumber() * 3
		local s = 7 + rng:NextNumber() * 6
		part({ Name = "Outcrop", Size = Vector3.new(s, s * (0.8 + rng:NextNumber() * 0.5), s),
			CFrame = cf * CFrame.new(math.cos(a) * r, s * 0.3, -math.sin(a) * r * 0.6 - 3) * CFrame.Angles(rng:NextNumber() * 0.4, rng:NextNumber() * 3, rng:NextNumber() * 0.4),
			Color = stone:Lerp(hex("#4a443e"), rng:NextNumber()), Material = (i % 3 == 0) and Enum.Material.Slate or Enum.Material.Rock, Parent = m })
	end
	part({ Name = "OutcropTop", Size = Vector3.new(16, 7, 12), CFrame = cf * CFrame.new(0, 13, -4) * CFrame.Angles(0.15, 0.2, 0.05), Color = stone, Material = Enum.Material.Rock, Parent = m })
	-- timber frame
	for _, sx in ipairs({ -1, 1 }) do
		part({ Name = "Post", Size = Vector3.new(1.4, 11, 1.4), CFrame = cf * CFrame.new(sx * 4.6, 5.5, 0.5) * CFrame.Angles(0, 0, sx * 0.05), Color = wood, Material = Enum.Material.Wood, Parent = m })
	end
	part({ Name = "Lintel", Size = Vector3.new(12, 1.6, 1.8), CFrame = cf * CFrame.new(0, 11.2, 0.5), Color = dark, Material = Enum.Material.Wood, Parent = m })
	local mouth = part({ Name = "Mouth", Size = Vector3.new(8.2, 10.4, 1), CFrame = cf * CFrame.new(0, 5.2, -0.4), Color = Color3.new(0, 0, 0), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	-- rails out of the mouth and a tipped cart
	for _, sx in ipairs({ -1.5, 1.5 }) do
		part({ Name = "Rail", Size = Vector3.new(0.25, 0.3, 12), CFrame = cf * CFrame.new(sx, 0.2, 6), Color = hex("#5d5a57"), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	end
	for z = 1, 11, 2.6 do
		part({ Name = "Sleeper", Size = Vector3.new(4.4, 0.25, 0.8), CFrame = cf * CFrame.new(0, 0.1, z), Color = dark, Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	end
	part({ Name = "Cart", Size = Vector3.new(3.4, 2, 4.2), CFrame = cf * CFrame.new(5.5, 1.1, 9) * CFrame.Angles(0, 0.5, 0.25), Color = hex("#4b3a2a"), Material = Enum.Material.WoodPlanks, Parent = m })
	lantern(m, (cf * CFrame.new(-3.4, 9.6, 1.6)).Position, 22)
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = "Go down the mine"
	pr.ObjectText = site.name
	pr.MaxActivationDistance = 10
	pr.RequiresLineOfSight = false
	pr.Parent = mouth
	mouth:SetAttribute("CaveEntrance", site.id)
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(220, 40)
	sign.StudsOffset = Vector3.new(0, 4, 0)
	sign.MaxDistance = 120
	sign.Parent = mouth
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(1, 1)
	tl.Font = Enum.Font.Garamond
	tl.TextScaled = true
	tl.TextColor3 = hex("#e8ddc8")
	tl.TextStrokeTransparency = 0.4
	tl.Text = site.name
	tl.Parent = sign
	m.Parent = parent
	-- coal at the mouth (mountain edges, cave entrances)
	for i = 1, 2 do
		W.makeVein(site.id .. "_mouth", "Coal", i == 1 and "static" or "active", 1, cf * CFrame.new((i == 1 and -1 or 1) * 13, 0, 4), rng)
	end
	return cf * CFrame.new(0, 3, 8) * CFrame.Angles(0, 0, 0)
end


---------------------------------------------------------------------------
-- Surface sites
---------------------------------------------------------------------------
local function ridgeSite(site, rng)
	local a = anchorPos(site.anchor)
	if not a then return 0 end
	local off = site.offset and Vector3.new(site.offset[1], 0, site.offset[3]) or Vector3.zero
	a += off
	local made, tries = 0, 0
	while made < site.count and tries < site.count * 12 do
		tries += 1
		local ang = rng:NextNumber() * math.pi * 2
		local r = (0.25 + 0.75 * math.sqrt(rng:NextNumber())) * site.radius
		local pos, normal = dropTo(a.X + math.cos(ang) * r, a.Z + math.sin(ang) * r)
		if pos and normal.Y > 0.55 then
			local before = veinCount
			cluster(site.id, 1, site.weights, CFrame.new(pos - Vector3.new(0, 0.6, 0)), rng, 4, modeRoll)
			made += veinCount - before
			if site.hazard then
				local hz = C.Mining.Hazard[site.hazard]
				table.insert(W.hazards, { pos = pos, radius = hz.radius, dps = hz.dps, label = hz.label })
			end
		end
	end
	return made
end

local function peakSite(site, rng)
	local x0, z0, x1, z1 = site.region[1], site.region[2], site.region[3], site.region[4]
	local samples = {}
	local step = 160
	for x = x0, x1, step do
		for z = z0, z1, step do
			local pos, normal = dropTo(x, z)
			if pos then table.insert(samples, pos) end
		end
	end
	table.sort(samples, function(a, b) return a.Y > b.Y end)
	local chosen = {}
	for _, p in ipairs(samples) do
		local far = true
		for _, q in ipairs(chosen) do
			if (Vector2.new(p.X, p.Z) - Vector2.new(q.X, q.Z)).Magnitude < 500 then far = false break end
		end
		if far then table.insert(chosen, p) end
		if #chosen >= site.count then break end
	end
	for _, p in ipairs(chosen) do
		local pos = dropTo(p.X, p.Z) or p
		W.makeVein(site.id, "Adamante", modeRoll(rng), 3, CFrame.new(pos - Vector3.new(0, 0.6, 0)), rng)
	end
	W.peaks = chosen
	return #chosen
end

---------------------------------------------------------------------------
-- Smithies and markets
---------------------------------------------------------------------------
local stationFolder, marketFolder

local function label(parent, text, offset, size)
	local b = Instance.new("BillboardGui")
	b.Size = size or UDim2.fromOffset(200, 34)
	b.StudsOffset = offset or Vector3.new(0, 3, 0)
	b.MaxDistance = 70
	b.Parent = parent
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.Garamond
	t.TextScaled = true
	t.TextColor3 = hex("#e8ddc8")
	t.TextStrokeTransparency = 0.45
	t.Text = text
	t.Parent = b
	return b
end

local function prompt(parent, action, object, attrs)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.MaxActivationDistance = 9
	p.RequiresLineOfSight = false
	p.Parent = parent
	for k, v in pairs(attrs or {}) do p:SetAttribute(k, v) end
	return p
end

local STATION_BUILD = {}
function STATION_BUILD.Furnace(m, cf, def, great)
	local brick = great and hex("#3d2f2a") or hex("#6b4d3a")
	local size = great and 1.4 or 1
	local body = part({ Name = "Body", Size = Vector3.new(6, 7, 6) * size, CFrame = cf * CFrame.new(0, 3.5 * size, 0), Color = brick, Material = Enum.Material.Brick, Parent = m })
	part({ Name = "Chimney", Size = Vector3.new(2.4, 6, 2.4) * size, CFrame = cf * CFrame.new(0, 10 * size, 1 * size), Color = brick, Material = Enum.Material.Brick, Parent = m })
	local mouth = part({ Name = "Glow", Size = Vector3.new(3, 2.4, 0.4) * size, CFrame = cf * CFrame.new(0, 2.2 * size, -3 * size), Color = hex("#ff7a1a"), Material = Enum.Material.Neon, Parent = m })
	local l = Instance.new("PointLight")
	l.Color = hex("#ff8a3a")
	l.Range = 16
	l.Brightness = 2
	l.Parent = mouth
	local smoke = Instance.new("Smoke")
	smoke.Size = 3
	smoke.RiseVelocity = 4
	smoke.Opacity = 0.15
	smoke.Color = hex("#4a4542")
	smoke.Parent = m:FindFirstChild("Chimney")
	return body
end
function STATION_BUILD.Anvil(m, cf)
	part({ Name = "Stump", Class = "Part", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.6, 3, 3), CFrame = cf * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = hex("#5a3d26"), Material = Enum.Material.Wood, Parent = m })
	local top = part({ Name = "Body", Size = Vector3.new(1.4, 1.2, 3.2), CFrame = cf * CFrame.new(0, 3.2, 0), Color = hex("#3a3c3f"), Material = Enum.Material.Metal, Parent = m })
	part({ Name = "Horn", Size = Vector3.new(0.8, 0.7, 1.4), CFrame = cf * CFrame.new(0, 3.35, -2.1), Color = hex("#3a3c3f"), Material = Enum.Material.Metal, Parent = m })
	part({ Name = "Waist", Size = Vector3.new(1, 0.8, 1.6), CFrame = cf * CFrame.new(0, 2.4, 0), Color = hex("#2f3134"), Material = Enum.Material.Metal, Parent = m })
	-- quench trough beside it
	part({ Name = "Trough", Size = Vector3.new(2, 1.4, 4), CFrame = cf * CFrame.new(3.2, 0.7, 0), Color = hex("#4a3424"), Material = Enum.Material.Wood, Parent = m })
	part({ Name = "Water", Size = Vector3.new(1.6, 0.2, 3.6), CFrame = cf * CFrame.new(3.2, 1.35, 0), Color = hex("#2f4f63"), Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false, Parent = m })
	return top
end
function STATION_BUILD.Jeweller(m, cf)
	local top = part({ Name = "Body", Size = Vector3.new(5, 0.4, 2.6), CFrame = cf * CFrame.new(0, 3, 0), Color = hex("#6b4a2e"), Material = Enum.Material.WoodPlanks, Parent = m })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part({ Name = "Leg", Size = Vector3.new(0.4, 3, 0.4), CFrame = cf * CFrame.new(sx * 2.2, 1.5, sz * 1.0), Color = hex("#5a3d26"), Material = Enum.Material.Wood, Parent = m })
		end
	end
	local lamp = part({ Name = "Lamp", Size = Vector3.new(0.5, 0.5, 0.5), CFrame = cf * CFrame.new(-1.8, 3.6, 0.6), Color = hex("#ffd27a"), Material = Enum.Material.Neon, Parent = m })
	local l = Instance.new("PointLight")
	l.Range = 9
	l.Brightness = 1.2
	l.Color = hex("#ffd9a0")
	l.Parent = lamp
	return top
end
function STATION_BUILD.GreatFurnace(m, cf, def) return STATION_BUILD.Furnace(m, cf, def, true) end
function STATION_BUILD.CrimsonForge(m, cf, def)
	local body = STATION_BUILD.Furnace(m, cf, def, false)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Body" then d.Color = hex("#5a1f22") end
	end
	part({ Name = "WineBasin", Size = Vector3.new(3.4, 1, 3.4), CFrame = cf * CFrame.new(4.6, 0.5, 0), Color = hex("#3a1416"), Material = Enum.Material.Slate, Parent = m })
	part({ Name = "Wine", Size = Vector3.new(3, 0.2, 3), CFrame = cf * CFrame.new(4.6, 1.05, 0), Color = hex("#7e2421"), Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false, Parent = m })
	return body
end

local function supplier(m, cf)
	local stall = part({ Name = "Counter", Size = Vector3.new(5, 3, 2), CFrame = cf * CFrame.new(0, 1.5, 0), Color = hex("#7a5434"), Material = Enum.Material.WoodPlanks, Parent = m })
	part({ Name = "Awning", Size = Vector3.new(6, 0.3, 3.4), CFrame = cf * CFrame.new(0, 6, 0.4) * CFrame.Angles(math.rad(-10), 0, 0), Color = hex("#55705c"), Material = Enum.Material.Fabric, Parent = m })
	for _, sx in ipairs({ -1, 1 }) do
		part({ Name = "Post", Size = Vector3.new(0.3, 6, 0.3), CFrame = cf * CFrame.new(sx * 2.8, 3, 1.5), Color = hex("#5a3d26"), Material = Enum.Material.Wood, Parent = m })
	end
	return stall
end

local smithyN = 0
function W.buildSmithy(entry)
	local a = anchorPos(entry.anchor)
	if not a then return nil, "no marker " .. entry.anchor end
	local pos = clearSpot(a, Vector3.new(30, 0, 16), 14, 300)
	if not pos then return nil, "no clear spot near " .. entry.anchor end
	smithyN += 1
	local m = Instance.new("Model")
	m.Name = "Smithy_" .. entry.anchor
	m:SetAttribute("City", entry.anchor)
	local face = CFrame.lookAt(pos, Vector3.new(a.X, pos.Y, a.Z))
	part({ Name = "Floor", Size = Vector3.new(30, 0.6, 16), CFrame = face * CFrame.new(0, 0.1, 0), Color = hex("#5e5750"), Material = Enum.Material.Cobblestone, Parent = m })
	local x = -11
	for _, kind in ipairs(entry.stations) do
		local def = C.Smithing.Stations[kind]
		local sm = Instance.new("Model")
		sm.Name = kind
		local cf = face * CFrame.new(x, 0.4, 2)
		local body = STATION_BUILD[kind](sm, cf, def)
		prompt(body, "Use", def.name, { Station = kind, City = entry.anchor })
		label(body, def.name, Vector3.new(0, 4, 0))
		sm.Parent = m
		x += (kind == "GreatFurnace") and 9 or 7
	end
	local sup = Instance.new("Model")
	sup.Name = "Supplier"
	local stall = supplier(sup, face * CFrame.new(0, 0.4, -6) * CFrame.Angles(0, math.pi, 0))
	prompt(stall, "Buy components", "Smithy supplier (placeholder)", { Supplier = true })
	label(stall, "Supplier", Vector3.new(0, 4.5, 0))
	sup.Parent = m
	m.Parent = stationFolder
	return m
end

function W.buildMarket(city)
	local a = anchorPos(city)
	if not a then return nil, "no marker " .. city end
	local pos = clearSpot(a + Vector3.new(30, 0, 30), Vector3.new(22, 0, 18), 16, 320)
	if not pos then return nil, "no clear spot near " .. city end
	local m = Instance.new("Model")
	m.Name = "Market_" .. city
	m:SetAttribute("City", city)
	local face = CFrame.lookAt(pos, Vector3.new(a.X, pos.Y, a.Z))
	local stone, wood, cloth = hex("#8c8173"), hex("#5a3d26"), hex("#7e2421")
	part({ Name = "Floor", Size = Vector3.new(22, 1, 18), CFrame = face * CFrame.new(0, 0.3, 0), Color = stone, Material = Enum.Material.Cobblestone, Parent = m })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part({ Name = "Pillar", Size = Vector3.new(1.4, 12, 1.4), CFrame = face * CFrame.new(sx * 10, 6.8, sz * 8), Color = stone, Material = Enum.Material.Slate, Parent = m })
		end
	end
	part({ Name = "Roof", Size = Vector3.new(24, 1, 20), CFrame = face * CFrame.new(0, 13.3, 0), Color = wood, Material = Enum.Material.WoodPlanks, Parent = m })
	part({ Name = "Banner", Size = Vector3.new(8, 3, 0.2), CFrame = face * CFrame.new(0, 11, -9.2), Color = cloth, Material = Enum.Material.Fabric, Parent = m })
	local counter = part({ Name = "Counter", Size = Vector3.new(10, 3.2, 2), CFrame = face * CFrame.new(0, 2.4, -2), Color = wood, Material = Enum.Material.WoodPlanks, Parent = m })
	prompt(counter, "Trade", C.Market.Name, { Market = city })
	label(counter, C.Market.Name, Vector3.new(0, 8, 0), UDim2.fromOffset(260, 40))
	local merchant = part({ Name = "MerchantTable", Size = Vector3.new(4, 3, 2), CFrame = face * CFrame.new(7, 1.8, 3), Color = wood, Material = Enum.Material.Wood, Parent = m })
	prompt(merchant, "Sell", "Merchant", { Merchant = city })
	label(merchant, "Merchant", Vector3.new(0, 3.5, 0))
	m.Parent = marketFolder
	return m
end

---------------------------------------------------------------------------
-- Studio gallery: one static and one active vein of every ore + cave doors
---------------------------------------------------------------------------
function W.buildGallery()
	local spawn = workspace:FindFirstChild("HearthholmSpawn", true)
	if not spawn then return end
	local a = spawn.Position + Vector3.new(C.Gallery.anchorOffset[1], 0, C.Gallery.anchorOffset[3])
	local pos = clearSpot(a, Vector3.new(80, 0, 30), 10, 260) or (a + Vector3.new(0, 40, 0))
	local m = Instance.new("Model")
	m.Name = "MiningGallery"
	local face = CFrame.new(pos)
	part({ Name = "Floor", Size = Vector3.new(4 * #C.OreOrder + 8, 1, 34), CFrame = face * CFrame.new(0, 0, 0), Color = hex("#5e5750"), Material = Enum.Material.Slate, Parent = m })
	m.Parent = root
	local rng = Random.new(77)
	local x0 = -2 * #C.OreOrder
	for i, oreId in ipairs(C.OreOrder) do
		local x = x0 + (i - 1) * 4 + 2
		W.makeVein("Gallery", oreId, "static", 2, face * CFrame.new(x, 0.5, -8), rng)
		W.makeVein("Gallery", oreId, "active", 3, face * CFrame.new(x, 0.5, 8), rng)
	end
	label(m.PrimaryPart or m:FindFirstChild("Floor"), "Mining gallery (Studio only): static row / active row", Vector3.new(0, 6, 0), UDim2.fromOffset(360, 36))
	W.gallery = face
	return face
end

---------------------------------------------------------------------------
-- Build everything
---------------------------------------------------------------------------
function W.build()
	local t0 = os.clock()
	root = folder("CraftWorld", workspace)
	root:ClearAllChildren()
	caveSlot = 0
	veinFolder = folder("Veins", root)
	caveFolder = folder("Caves", root)
	stationFolder = folder("Stations", root)
	marketFolder = folder("Markets", root)
	local entrances = folder("Entrances", root)
	local report = {}
	local studio = RunService:IsStudio()
	local galleryCF = studio and W.buildGallery()
	local doorN = 0
	for _, site in ipairs(C.Sites) do
		local rng = Random.new(#site.id * 131 + 7)
		local ok, err = pcall(function()
			if site.kind == "cave" then
				local pos
				if site.live and site.anchor then
					local a = anchorPos(site.anchor)
					if a then
						local off = site.offset and Vector3.new(site.offset[1], 0, site.offset[3]) or Vector3.zero
						pos = clearSpot(a + off, Vector3.new(20, 0, 10), 16, 200)
					end
				elseif site.studio and galleryCF then
					doorN += 1
					pos = (galleryCF * CFrame.new(-30 + doorN * 20, 0, 40)).Position
					local p2 = dropTo(pos.X, pos.Z, pos.Y + 30)
					pos = p2 or pos
				end
				if pos then
					local entryCF = W.buildEntrance(site, pos, entrances, rng)
					W.buildCave(site, entryCF)
					table.insert(report, ("cave %s at (%d, %d, %d)"):format(site.id, pos.X, pos.Y, pos.Z))
				else
					table.insert(report, "cave " .. site.id .. ": not placed")
				end
			elseif site.kind == "ridge" then
				table.insert(report, ("ridge %s: %d veins"):format(site.id, ridgeSite(site, rng)))
			elseif site.kind == "peaks" then
				table.insert(report, ("peaks %s: %d veins"):format(site.id, peakSite(site, rng)))
			end
		end)
		if not ok then table.insert(report, "site " .. site.id .. " failed: " .. tostring(err)) end
	end
	-- Studio: doors to live caves from the gallery too
	if galleryCF then
		for _, site in ipairs(C.Sites) do
			if site.kind == "cave" and site.live and W.caves[site.id] then
				doorN += 1
				local pos = (galleryCF * CFrame.new(-30 + doorN * 20, 0, 40)).Position
				pos = dropTo(pos.X, pos.Z, pos.Y + 30) or pos
				local door = part({ Name = "Door_" .. site.id, Size = Vector3.new(6, 9, 1), CFrame = CFrame.new(pos + Vector3.new(0, 4.5, 0)), Color = hex("#2a2420"), Material = Enum.Material.Slate, Parent = entrances })
				local pr = Instance.new("ProximityPrompt")
				pr.ActionText = "Enter (test door)"
				pr.ObjectText = site.name
				pr.MaxActivationDistance = 9
				pr.RequiresLineOfSight = false
				pr.Parent = door
				door:SetAttribute("CaveEntrance", site.id)
				label(door, site.name, Vector3.new(0, 6, 0))
			end
		end
	end
	for _, entry in ipairs(C.Smithing.Smithies) do
		local m, err = W.buildSmithy(entry)
		table.insert(report, m and ("smithy " .. entry.anchor) or ("smithy " .. entry.anchor .. ": " .. tostring(err)))
	end
	for _, city in ipairs(C.Market.Cities) do
		local m, err = W.buildMarket(city)
		table.insert(report, m and ("market " .. city) or ("market " .. city .. ": " .. tostring(err)))
	end
	table.insert(report, ("veins: %d, built in %.1fs"):format(veinCount, os.clock() - t0))
	W.report = report
	return report
end

return W
]==========])
put(SSS, "ModuleScript", "MiningService", [==========[-- Elysium: Ringbearers — mining (server)
-- Put this ModuleScript in ServerScriptService, named "MiningService".
--
-- The server owns every roll, the loot, the xp and the pickaxe wear. The
-- client only says "start on this vein", "stop", and, on active veins,
-- "I struck here" (a world point). Each is checked: rate, range, the point
-- lies on the rock, the pickaxe and level allow the ore.
--
-- Veins are shared world objects; depletion is per player (each player has
-- their own progress and respawn timer on every vein, kept for the server's
-- life, so rejoining the same server does not reset them).
--
--   static  click once: the character swings on a rhythm, each swing rolls
--           success from level + pickaxe vs the ore. Stops when the vein
--           crumbles (moves on to the next static vein in range), the pack is
--           full, the pickaxe needs repair, or after MaxSessionMinutes.
--   active  the vein has hit points and a glowing soft spot that drifts on
--           the surface. Striking the spot = big damage x combo, the spot
--           jumps; striking elsewhere = weak hit, combo resets.

local Players = game:GetService("Players")

local M = {}
local S, D, C, W

local sessions = {} -- [player] = session
local progress = {} -- [userId] = { [veinId] = { mined, yield, hp, maxHp, untilT } }
local lastServer = {}

local function now() return workspace:GetServerTimeNow() end

function M.init(service, world)
	S, W = service, world
	D, C = S.D, S.C
end

local function prog(player, veinId)
	local p = progress[player.UserId]
	if not p then
		p = {}
		progress[player.UserId] = p
	end
	local v = p[veinId]
	if not v then
		v = {}
		p[veinId] = v
	end
	return v
end

local function isDepleted(player, veinId)
	local v = progress[player.UserId] and progress[player.UserId][veinId]
	return v and v.untilT and v.untilT > now() or false
end
M.isDepleted = isDepleted

local function rootOf(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root and hum.Health > 0) then return nil end
	return root, hum, char
end

-- distance from the character to the rock's surface (approx: box)
local function distToVein(root, vein)
	local rock = vein.PrimaryPart
	if not rock then return math.huge end
	local lp = rock.CFrame:PointToObjectSpace(root.Position)
	local h = rock.Size / 2
	local c = Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
	return (lp - c).Magnitude
end
M.distToVein = distToVein

local function stageOf(fraction)
	if fraction >= 0.75 then return 3 end
	if fraction >= 0.5 then return 2 end
	if fraction >= 0.2 then return 1 end
	return 0
end

local function setAction(char, action, toolId)
	if not char then return end
	char:SetAttribute("CraftAction", action)
	char:SetAttribute("CraftTool", toolId)
end

local function swing(char, aim)
	local n = (char:GetAttribute("CraftSwing") or 0) + 1
	char:SetAttribute("CraftSwing", n)
	if aim then char:SetAttribute("CraftAim", aim) end
end

local function deplete(player, vein, v)
	local o = C.Ores[vein:GetAttribute("Ore")]
	local respawn = o.respawn * (vein:GetAttribute("Mode") == "static" and C.Mining.Static.RespawnMult or 1)
	v.untilT = now() + respawn
	v.mined, v.yield, v.hp, v.maxHp = nil, nil, nil, nil
	local id = vein:GetAttribute("VeinId")
	S.fire(player, "VeinState", vein, "crumble", 3, respawn)
	task.delay(respawn, function()
		if player.Parent and progress[player.UserId] and progress[player.UserId][id] == v and v.untilT and v.untilT <= now() + 0.05 then
			v.untilT = nil
			S.fire(player, "VeinState", vein, "regrow", 0, 0)
		end
	end)
end

local function stop(player, reason)
	local s = sessions[player]
	if not s then return end
	sessions[player] = nil
	s.alive = false
	local _, _, char = rootOf(player)
	setAction(player.Character, nil, nil)
	S.fire(player, "MineEnd", reason)
end
M.stop = stop

-- common checks; returns pick info or nil, message
local function check(player, vein)
	if typeof(vein) ~= "Instance" or not vein:IsA("Model") or not vein:IsDescendantOf(workspace) then return nil, "No vein there." end
	local oreId = vein:GetAttribute("Ore")
	if not (oreId and C.Ores[oreId]) then return nil, "No vein there." end
	local root, hum, char = rootOf(player)
	if not root then return nil, "" end
	if not S.current(player) then return nil, "" end
	if distToVein(root, vein) > C.Mining.Range then return nil, "Too far from the vein." end
	local state = char:GetAttribute("CombatState")
	if state and state ~= "idle" then return nil, "Not while fighting." end
	if hum.SeatPart then return nil, "Get down first." end
	if isDepleted(player, vein:GetAttribute("VeinId")) then return nil, "This vein is worked out for now." end
	local level = S.level(player, "Mining")
	local best = S.findPickaxe(player, oreId)
	if not best then
		local any = S.findPickaxe(player, nil)
		if any then
			local ok, msg = D.canMine(oreId, level, any.pick)
			return nil, ok and "Your pickaxe needs repair." or msg
		end
		local ok, msg = D.canMine(oreId, level, { tier = 99, magic = true })
		if not ok then return nil, msg end
		return nil, "You need a pickaxe (or yours needs repair)."
	end
	local ok, msg = D.canMine(oreId, level, best.pick)
	if not ok then return nil, msg end
	if S.space(player, "Ore_" .. oreId) <= 0 then return nil, "Your pack is full." end
	return best
end

---------------------------------------------------------------------------
-- Static (AFK) veins
---------------------------------------------------------------------------
local function nextStatic(player, from)
	local root = rootOf(player)
	if not root then return nil end
	local best, bd
	for _, v in ipairs(from.Parent:GetChildren()) do
		if v ~= from and v:GetAttribute("Mode") == "static" and not isDepleted(player, v:GetAttribute("VeinId")) then
			local d = (v:GetPivot().Position - root.Position).Magnitude
			if d <= C.Mining.AutoMoveRange and (not bd or d < bd) then
				local oreId = v:GetAttribute("Ore")
				local pick = S.findPickaxe(player, oreId)
				if pick and S.space(player, "Ore_" .. oreId) > 0 then best, bd = v, d end
			end
		end
	end
	return best
end

local function runStatic(player, s)
	local St = C.Mining.Static
	local started = os.clock()
	while s.alive and sessions[player] == s do
		local vein = s.vein
		local best, msg = check(player, vein)
		if not best then stop(player, msg) return end
		if os.clock() - started > St.MaxSessionMinutes * 60 then
			stop(player, "Your arms ache. Click the vein to carry on.")
			return
		end
		local oreId = vein:GetAttribute("Ore")
		local interval = D.staticInterval(best.pick)
		local _, _, char = rootOf(player)
		setAction(char, "MineStatic", best.slot.id)
		swing(char, vein:GetPivot().Position)
		task.wait(interval * 0.45) -- wind-up to contact
		if not (s.alive and sessions[player] == s) then return end
		best = S.findPickaxe(player, oreId)
		if not best then stop(player, "Your pickaxe needs repair.") return end
		local level = S.level(player, "Mining")
		local chance = D.staticChance(oreId, level, best.pick)
		local dur = S.wear(best.slot, best.def, 1)
		local success = s.rng:NextNumber() < chance
		local v = prog(player, vein:GetAttribute("VeinId"))
		v.yield = v.yield or s.rng:NextInteger(St.Yield[1], St.Yield[2])
		v.mined = v.mined or 0
		if success then
			local left = S.add(player, "Ore_" .. oreId, 1)
			if left > 0 then stop(player, "Your pack is full.") return end
			v.mined += 1
			S.addXP(player, "Mining", C.Ores[oreId].xp * St.XPRatio)
			s.ores += 1
		end
		S.fire(player, "MineSwing", vein, success, stageOf(v.mined / v.yield), dur)
		if dur <= 0 then stop(player, "Your pickaxe needs repair.") return end
		if v.mined >= v.yield then
			deplete(player, vein, v)
			local nxt = nextStatic(player, vein)
			if not nxt then stop(player, "The vein is worked out.") return end
			s.vein = nxt
			S.fire(player, "MineMove", nxt)
			-- walk to it (server MoveTo works on player characters too)
			local root, hum = rootOf(player)
			if hum then
				local target = nxt:GetPivot().Position
				local dir = (root.Position - target) * Vector3.new(1, 0, 1)
				local stand = target + (dir.Magnitude > 0.1 and dir.Unit or Vector3.new(1, 0, 0)) * (nxt.PrimaryPart.Size.Magnitude / 2 + 2)
				hum:MoveTo(stand)
				local t0 = os.clock()
				while os.clock() - t0 < 4 and distToVein(root, nxt) > C.Mining.Range - 3 do task.wait(0.2) end
			end
		end
		task.wait(interval * 0.55)
	end
end

---------------------------------------------------------------------------
-- Active (minigame) veins
---------------------------------------------------------------------------
-- a point on the rock's surface, in the rock's local space
local function surfacePoint(rock, rng, near)
	local h = rock.Size / 2
	for _ = 1, 12 do
		local dir
		if near then
			dir = (near + Vector3.new(rng:NextNumber() - 0.5, rng:NextNumber() - 0.5, rng:NextNumber() - 0.5) * C.Mining.Active.SpotDrift).Unit
		else
			dir = Vector3.new(rng:NextNumber() - 0.5, rng:NextNumber() * 0.9 - 0.1, rng:NextNumber() - 0.5).Unit
		end
		-- box surface along dir
		local tx = dir.X ~= 0 and h.X / math.abs(dir.X) or math.huge
		local ty = dir.Y ~= 0 and h.Y / math.abs(dir.Y) or math.huge
		local tz = dir.Z ~= 0 and h.Z / math.abs(dir.Z) or math.huge
		local t = math.min(tx, ty, tz)
		local p = dir * t
		if p.Y > -h.Y * 0.6 then return p end
	end
	return Vector3.new(0, h.Y, 0)
end

local function newSpot(s)
	local rock = s.vein.PrimaryPart
	local oreId = s.vein:GetAttribute("Ore")
	local a = surfacePoint(rock, s.rng)
	local b = surfacePoint(rock, s.rng, a.Unit)
	s.spot = { a = a, b = b, t0 = now(), dur = D.spotMoveSeconds(s.combo, oreId), r = D.spotRadius(s.combo, oreId) }
	s.prevSpot = nil
	S.fire(s.player, "Spot", s.vein, s.spot, s.combo, s.v.hp, s.v.maxHp)
end

local function startActive(player, vein, best)
	local A = C.Mining.Active
	local oreId = vein:GetAttribute("Ore")
	local v = prog(player, vein:GetAttribute("VeinId"))
	v.maxHp = v.maxHp or C.Ores[oreId].hp * A.HpMult
	v.hp = v.hp or v.maxHp
	local s = { player = player, vein = vein, mode = "active", alive = true, combo = 0, lastHit = 0, lastAct = os.clock(),
		v = v, rng = Random.new(), ores = 0 }
	sessions[player] = s
	local _, _, char = rootOf(player)
	setAction(char, "MineActive", best.slot.id)
	newSpot(s)
	task.spawn(function()
		while s.alive and sessions[player] == s do
			task.wait(0.5)
			if os.clock() - s.lastAct > A.IdleReset then stop(player, "") return end
			local root = rootOf(player)
			if not root or distToVein(root, vein) > C.Mining.Range + 2 then stop(player, "") return end
		end
	end)
end

local function breakActive(player, s)
	local A = C.Mining.Active
	local vein = s.vein
	local oreId = vein:GetAttribute("Ore")
	local zone = vein:GetAttribute("Zone") or 1
	local level = S.level(player, "Mining")
	local n = s.rng:NextInteger(A.Yield[1], A.Yield[2])
	local gems = {}
	for _ = 1, A.BonusRolls do
		if s.rng:NextNumber() < A.BonusChance then n += 1 end
		local tbl = C.Mining.VeinYieldGemTable[zone]
		if tbl and #tbl > 0 and s.rng:NextNumber() < A.GemChance then
			local w = {}
			for _, e in ipairs(tbl) do
				if level >= C.Ores[e[1]].lvl then w[e[1]] = e[2] end
			end
			if next(w) then
				local g = W.weightedPick(w, s.rng)
				gems[g] = (gems[g] or 0) + 1
			end
		end
	end
	local room = S.space(player, "Ore_" .. oreId)
	local got = math.min(n, room)
	if got > 0 then S.add(player, "Ore_" .. oreId, got) end
	S.addXP(player, "Mining", C.Ores[oreId].xp * got)
	local loot = { { "Ore_" .. oreId, got } }
	for g, k in pairs(gems) do
		local left = S.add(player, "Ore_" .. g, k)
		if k - left > 0 then
			S.addXP(player, "Mining", C.Ores[g].xp * 0.5 * (k - left))
			table.insert(loot, { "Ore_" .. g, k - left })
		end
	end
	if got < n then S.notify(player, "Your pack is full: some ore was left behind.") end
	s.ores += got
	deplete(player, vein, s.v)
	S.fire(player, "ActiveBreak", vein, loot)
	stop(player, "")
end

function M.hit(player, vein, point)
	local s = sessions[player]
	local A = C.Mining.Active
	if not (s and s.mode == "active" and s.vein == vein) then return end
	if typeof(point) ~= "Vector3" then return end
	local t = os.clock()
	if t - s.lastHit < A.ClickInterval then return end -- rate limit
	local root = rootOf(player)
	if not root or distToVein(root, vein) > C.Mining.Range + 1.5 then stop(player, "Too far from the vein.") return end
	local rock = vein.PrimaryPart
	local lp = rock.CFrame:PointToObjectSpace(point)
	local h = rock.Size / 2 + Vector3.new(0.8, 0.8, 0.8)
	if math.abs(lp.X) > h.X or math.abs(lp.Y) > h.Y or math.abs(lp.Z) > h.Z then return end -- not on this rock
	local oreId = vein:GetAttribute("Ore")
	local best = S.findPickaxe(player, oreId)
	if not best then stop(player, "Your pickaxe needs repair.") return end
	s.lastHit, s.lastAct = t, t
	-- spot test over the lag window (spots drift; the client saw an older frame)
	local onSpot = false
	local st = now()
	for _, spot in ipairs({ s.spot, s.prevSpot }) do
		if spot and not onSpot then
			for k = 0, 7 do
				local tt = st - A.LagWindow * k / 7
				if tt >= spot.t0 - 0.05 and (not spot.until_ or tt <= spot.until_) then
					local sp = D.spotAt(spot, tt)
					if (lp - sp).Magnitude <= spot.r + A.Tolerance then onSpot = true break end
				end
			end
		end
	end
	local power = best.pick.power
	local dmg
	if onSpot then
		dmg = power * A.SpotDamage * D.comboMult(s.combo)
		s.combo += 1
	else
		dmg = power * A.WeakDamage
		s.combo = 0
	end
	s.v.hp = math.max(0, s.v.hp - dmg)
	local dur = S.wear(best.slot, best.def, A.DurPerClick)
	local char = player.Character
	swing(char, point)
	S.fire(player, "SpotHit", vein, onSpot, s.combo, dmg, s.v.hp, s.v.maxHp, dur, stageOf(1 - s.v.hp / s.v.maxHp))
	if s.v.hp <= 0 then
		breakActive(player, s)
		return
	end
	if onSpot then
		-- the old spot stays valid for the lag window so a late strike still counts
		local old = s.spot
		old.until_ = st + 0.05
		newSpot(s)
		s.prevSpot = old
	end
	if dur <= 0 then stop(player, "Your pickaxe needs repair.") end
end

---------------------------------------------------------------------------
-- Entry points
---------------------------------------------------------------------------
function M.start(player, vein)
	local cur = sessions[player]
	if cur and cur.vein == vein then return end
	if cur then stop(player, "") end
	local best, msg = check(player, vein)
	if not best then
		if msg and msg ~= "" then S.notify(player, msg) end
		S.fire(player, "MineEnd", msg)
		return
	end
	if vein:GetAttribute("Mode") == "active" then
		startActive(player, vein, best)
	else
		local s = { player = player, vein = vein, mode = "static", alive = true, rng = Random.new(), ores = 0 }
		sessions[player] = s
		S.fire(player, "MineStart", vein, "static")
		task.spawn(runStatic, player, s)
	end
end

function M.session(player) return sessions[player] end

-- what a player sees on every vein when they join (depleted ones)
function M.snapshot(player)
	local out = {}
	local p = progress[player.UserId]
	if not p then return out end
	for id, v in pairs(p) do
		if v.untilT and v.untilT > now() then
			local vein = W.veins[id]
			if vein then table.insert(out, { vein, v.untilT - now() }) end
		end
	end
	return out
end

-- hazard zones (volcanic heat near obsidian)
task.spawn(function()
	while true do
		task.wait(1)
		if W and #W.hazards > 0 then
			for _, p in ipairs(Players:GetPlayers()) do
				local root, hum = rootOf(p)
				if root then
					for _, hz in ipairs(W.hazards) do
						if (root.Position - hz.pos).Magnitude < hz.radius then
							hum:TakeDamage(hz.dps)
							if (p:GetAttribute("HazardNoticeAt") or 0) < os.time() - 20 then
								p:SetAttribute("HazardNoticeAt", os.time())
								S.notify(p, hz.label .. ": you are burning slowly here.")
							end
							break
						end
					end
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(p)
	if sessions[p] then sessions[p].alive = false end
	sessions[p] = nil
end)

-- cave doors
function M.enterCave(player, siteId)
	local cave = W.caves[siteId]
	local root, hum, char = rootOf(player)
	if not (cave and root) then return end
	if cave.minLevel and S.level(player, "Mining") < cave.minLevel then
		S.notify(player, ("You need Mining %d to find your way in here."):format(cave.minLevel))
		return
	end
	if player:GetAttribute("CaveMoving") then return end
	player:SetAttribute("CaveMoving", true)
	if hum.SeatPart then hum.Sit = false task.wait(0.1) end
	stop(player, "")
	S.fire(player, "CaveFade", cave.name)
	task.wait(0.45)
	if char.Parent then
		player:SetAttribute("InCave", siteId) -- before the move, so the client never treats the cave as open sea
		char:PivotTo(cave.inside)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	player:SetAttribute("CaveMoving", nil)
end
function M.leaveCave(player, siteId)
	local cave = W.caves[siteId]
	local root, _, char = rootOf(player)
	if not (cave and root) then return end
	if player:GetAttribute("CaveMoving") then return end
	player:SetAttribute("CaveMoving", true)
	stop(player, "")
	S.fire(player, "CaveFade", "")
	task.wait(0.45)
	if char.Parent then
		char:PivotTo(cave.entrance)
		root.AssemblyLinearVelocity = Vector3.zero
		player:SetAttribute("InCave", nil)
	end
	player:SetAttribute("CaveMoving", nil)
end

return M
]==========])
put(SSS, "ModuleScript", "SmithingService", [==========[-- Elysium: Ringbearers — smelting, forging, jewelling, repairs and the supplier (server)
-- Put this ModuleScript in ServerScriptService, named "SmithingService".
--
-- Stations are prompts in workspace.CraftWorld.Stations (attribute Station =
-- Furnace | Anvil | Jeweller | GreatFurnace | CrimsonForge). Every request
-- names the station part; the server checks the player stands at it.
--
-- Forging: the server rolls a seed, both sides build the same timeline from
-- it (CraftData.forgePlan), the client plays the minigame and sends back its
-- raw inputs (bellows presses, hammer taps with time and mark position, the
-- quench release). The server re-scores them, checks the run took at least
-- as long as its timeline in real time, rolls the grade and only then takes
-- the materials and gives the item.

local M = {}
local S, D, C

local smelting = {} -- [player] = { alive }
local forging = {} -- [player] = { plan, started, typeId, matId, gemId, station }

function M.init(service)
	S = service
	D, C = S.D, S.C
end

local function rootOf(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root and hum.Health > 0) then return nil end
	return root, hum, char
end

-- the station kind the part belongs to, if the player is close enough
local function atStation(player, part)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then return nil end
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	local kind = prompt and prompt:GetAttribute("Station")
	if not kind then return nil end
	local root = rootOf(player)
	if not root or (root.Position - part.Position).Magnitude > 12 then return nil end
	return kind, prompt:GetAttribute("City")
end
M.atStation = atStation

local function stationDoes(kind)
	local st = C.Smithing.Stations[kind]
	return st and st.does
end

local function setAction(player, action, phase, tool)
	local char = player.Character
	if not char then return end
	char:SetAttribute("CraftAction", action)
	char:SetAttribute("CraftPhase", phase)
	char:SetAttribute("CraftTool", tool)
end

local function swing(player)
	local char = player.Character
	if char then char:SetAttribute("CraftSwing", (char:GetAttribute("CraftSwing") or 0) + 1) end
end

---------------------------------------------------------------------------
-- Smelting (furnaces): batch, server-timed
---------------------------------------------------------------------------
function M.smeltAllowed(kind, barId)
	local r = C.Smithing.Smelt[barId]
	if not r then return false, "Unknown recipe." end
	if r.disabled then return false, r.note or "Not available yet." end
	if stationDoes(kind) ~= "smelt" then return false, "Use a furnace." end
	if r.station and r.station ~= kind then
		return false, ("%s can only be made at the %s."):format(C.Materials[barId].name, (C.Smithing.Stations[r.station] or {}).name or r.station)
	end
	return true
end

function M.stopSmelt(player)
	local s = smelting[player]
	if s then s.alive = false end
	smelting[player] = nil
	setAction(player, nil, nil, nil)
end

function M.smelt(player, part, barId, qty)
	local kind = atStation(player, part)
	if not kind then return false, "Stand at a furnace." end
	if typeof(barId) ~= "string" then return false, "Unknown recipe." end
	local ok, msg = M.smeltAllowed(kind, barId)
	if not ok then return false, msg end
	qty = math.clamp(math.floor(tonumber(qty) or 1), 1, C.Smithing.SmeltBatchMax)
	local r = C.Smithing.Smelt[barId]
	if S.level(player, "Smithing") < r.lvl then return false, ("You need Smithing %d."):format(r.lvl) end
	for id, n in pairs(r.inputs) do
		if S.count(player, id) < n then return false, "You don't have the materials." end
	end
	M.stopSmelt(player)
	forging[player] = nil
	local s = { alive = true }
	smelting[player] = s
	setAction(player, "Smelt", "smelt", nil)
	task.spawn(function()
		local made = 0
		local rng = Random.new()
		for _ = 1, qty do
			task.wait(C.Smithing.SmeltSeconds)
			if not (s.alive and smelting[player] == s) then return end
			if not atStation(player, part) then S.notify(player, "You stepped away from the furnace.") break end
			if not S.removeAll(player, r.inputs) then S.notify(player, "You ran out of materials.") break end
			if S.space(player, "Bar_" .. barId) <= 0 then
				for id, n in pairs(r.inputs) do S.add(player, id, n) end
				S.notify(player, "Your pack is full.")
				break
			end
			S.add(player, "Bar_" .. barId, 1)
			made += 1
			swing(player)
			S.addXP(player, "Smithing", r.xp)
			if r.residue and rng:NextNumber() < C.Smithing.IronResidueChance then
				S.add(player, "IronResidue", 1)
			end
			S.fire(player, "Smelted", barId, made)
		end
		if smelting[player] == s then M.stopSmelt(player) end
		S.fire(player, "SmeltDone", barId, made)
	end)
	return true
end

---------------------------------------------------------------------------
-- Forging (anvil, jeweller's bench)
---------------------------------------------------------------------------
local function recipeCheck(player, kind, typeId, matId, gemId)
	local T = C.Smithing.Types[typeId]
	if not T then return nil, "Unknown recipe." end
	if T.station ~= kind then return nil, "Use the " .. C.Smithing.Stations[T.station].name .. "." end
	if typeof(matId) ~= "string" or not table.find(T.metals, matId) then return nil, "That can't be made from this." end
	if gemId ~= nil and (typeof(gemId) ~= "string" or not T.gems or not (C.Materials[gemId] and C.Materials[gemId].gem)) then return nil, "That gem can't be set here." end
	local smelt = C.Smithing.Smelt[matId]
	if smelt and smelt.disabled then return nil, "That material can't be made yet." end
	local lvl = T.cut and C.Materials[matId].smith or D.recipeLevel(typeId, matId, gemId)
	if S.level(player, "Smithing") < lvl then return nil, ("You need Smithing %d."):format(lvl) end
	local inputs, out = D.forgeInputs(typeId, matId, gemId)
	for id, n in pairs(inputs) do
		if S.count(player, id) < n then return nil, "You don't have the materials." end
	end
	local outId = T.cut and ("Gem_" .. matId) or nil
	return { T = T, lvl = lvl, inputs = inputs, out = out, outId = outId }
end

function M.forgeBegin(player, part, typeId, matId, gemId)
	local kind = atStation(player, part)
	if not kind then return false, "Stand at an anvil or a jeweller's bench." end
	local stDoes = stationDoes(kind)
	if stDoes ~= "forge" and stDoes ~= "jewel" then return false, "Not at this station." end
	if typeof(typeId) ~= "string" then return false, "Unknown recipe." end
	local r, msg = recipeCheck(player, kind, typeId, matId, gemId)
	if not r then return false, msg end
	M.stopSmelt(player)
	local seed = Random.new():NextInteger(1, 2 ^ 30)
	local jewel = stDoes == "jewel" and C.Smithing.Minigame.JewelHammerOnly
	local plan = D.forgePlan(seed, r.T.hits, jewel)
	local f = { plan = plan, started = os.clock(), typeId = typeId, matId = matId, gemId = gemId, part = part, kind = kind, lvl = r.lvl }
	forging[player] = f
	-- what others see: the phases on the same timeline
	setAction(player, "Forge", jewel and "hammer" or "heat", "Hammer")
	task.spawn(function()
		if plan.heat then task.wait(plan.heat.t1) end
		if forging[player] ~= f then return end
		setAction(player, "Forge", "hammer", "Hammer")
		local t0 = os.clock() - f.started
		for _, b in ipairs(plan.beats) do
			local wait = b.t - (os.clock() - f.started) - 0.25
			if wait > 0 then task.wait(wait) end
			if forging[player] ~= f then return end
			swing(player)
		end
		if plan.quench then
			task.wait(math.max(0, plan.quench.t0 - (os.clock() - f.started)))
			if forging[player] ~= f then return end
			setAction(player, "Forge", "quench", "Tongs")
		end
	end)
	return true, { seed = seed, hits = r.T.hits, jewel = jewel, lvl = r.lvl, length = plan.length }
end

local function cleanList(list, n, width)
	if type(list) ~= "table" then return {} end
	local out = {}
	for i = 1, math.min(#list, n) do
		local e = list[i]
		if width == 0 then
			if type(e) == "number" and e == e then table.insert(out, e) end
		elseif type(e) == "table" and type(e[1]) == "number" and type(e[2]) == "number" and e[1] == e[1] and e[2] == e[2] then
			table.insert(out, { e[1], e[2] })
		end
	end
	return out
end

function M.forgeFinish(player, inputs)
	local f = forging[player]
	forging[player] = nil
	setAction(player, nil, nil, nil)
	if not f then return false, "Nothing on the anvil." end
	if type(inputs) ~= "table" then return false, "The work was spoiled." end
	local Mg = C.Smithing.Minigame
	local elapsed = os.clock() - f.started
	if elapsed < f.plan.length - Mg.Slack then return false, "Too quick: the work was spoiled." end
	if elapsed > Mg.MaxSeconds then return false, "The metal went cold." end
	if not atStation(player, f.part) then return false, "You walked away from the work." end
	-- sanitize: times within the run, bounded counts
	local L = f.plan.length + 1
	local presses = {}
	for _, p in ipairs(cleanList(inputs.presses, 200, 2)) do
		local a, b = math.clamp(p[1], 0, L), math.clamp(p[2], 0, L)
		if b > a then table.insert(presses, { a, b }) end
	end
	local hits = {}
	for _, h in ipairs(cleanList(inputs.hits, #f.plan.beats + 6, 2)) do
		table.insert(hits, { math.clamp(h[1], 0, L), math.clamp(h[2], 0, 1) })
	end
	local release = type(inputs.release) == "number" and inputs.release == inputs.release and math.clamp(inputs.release, 0, L) or nil
	local score, parts = D.forgeScore(f.plan, { presses = presses, hits = hits, release = release })
	-- robotic input guard: every tap within 10 ms of its beat is not human
	local robotic = #hits >= 4
	for _, h in ipairs(hits) do
		local nearest = math.huge
		for _, b in ipairs(f.plan.beats) do nearest = math.min(nearest, math.abs(h[1] - b.t)) end
		if nearest > 0.01 then robotic = false break end
	end
	if robotic then
		score = math.min(score, 85)
		warn(("SmithingService: %s sent machine-perfect taps; score capped"):format(player.Name))
	end
	-- recheck the recipe now (materials may have moved since the start)
	local r, msg = recipeCheck(player, f.kind, f.typeId, f.matId, f.gemId)
	if not r then return false, msg end
	local level = S.level(player, "Smithing")
	local outId, grade
	if r.T.cut or r.T.ungraded then
		outId = r.outId
	else
		local noise = Random.new():NextNumber() * 2 - 1
		grade = D.gradeFor(score, level, r.lvl, noise)
		local base = f.typeId .. "_" .. f.matId .. (f.gemId and ("_" .. f.gemId) or "")
		outId = D.withGrade(base, grade)
	end
	-- take the inputs first: the slots they free count as room for the result
	if not S.removeAll(player, r.inputs) then return false, "You don't have the materials." end
	if not S.fits(player, { [outId] = r.out }) then
		for id, n in pairs(r.inputs) do S.add(player, id, n) end -- the same items, into the room they left
		return false, "Your pack is full."
	end
	local left = S.add(player, outId, r.out)
	S.addXP(player, "Smithing", r.T.cut and C.Ores[f.matId].xp * 0.6 or D.forgeXP(f.typeId, f.matId, f.gemId))
	return true, { id = outId, count = r.out - left, grade = grade, score = math.floor(score + 0.5), parts = parts }
end

function M.cancel(player)
	forging[player] = nil
	M.stopSmelt(player)
end

---------------------------------------------------------------------------
-- Repairs (gold sink) and the supplier
---------------------------------------------------------------------------
function M.repairQuote(player)
	local _, c = S.data(player)
	if not c then return 0, {} end
	local total, list = 0, {}
	for _, l in ipairs({ c.inv.bar, c.inv.bag }) do
		for _, s in ipairs(l) do
			local def = s and D.get(s.id)
			local pick = def and D.pickaxeOf(def)
			if pick and s.dur and s.dur < pick.durability then
				local tier = C.Mining.Pickaxes[pick.tier]
				local cost = math.ceil((pick.durability - s.dur) * (tier and tier.repairGold or 0.1))
				total += cost
				table.insert(list, { slot = s, cost = cost })
			end
		end
	end
	return total, list
end

function M.repair(player, part)
	local kind = atStation(player, part)
	if kind ~= "Anvil" then return false, "Repairs are done at an anvil." end
	local total, list = M.repairQuote(player)
	if total <= 0 then return false, "Nothing needs repair." end
	if not S.spendGold(player, total) then return false, ("Repairs cost %d gold."):format(total) end
	for _, e in ipairs(list) do e.slot.dur = nil end
	S.sync(player)
	return true, total
end

function M.buyComponent(player, part, compId, qty)
	if typeof(part) ~= "Instance" then return false, "Visit a smithy supplier." end
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	local root = rootOf(player)
	if not (prompt and prompt:GetAttribute("Supplier") and root and (root.Position - part.Position).Magnitude < 12) then
		return false, "Visit a smithy supplier."
	end
	if typeof(compId) ~= "string" then return false, "Not sold here." end
	local comp, id = C.Components[compId], "Comp_" .. compId
	if not comp and C.SupplierTools[compId] then
		comp, id = { price = C.SupplierTools[compId] }, compId -- a starter tool
	end
	if not comp then return false, "Not sold here." end
	qty = math.clamp(math.floor(tonumber(qty) or 1), 1, 50)
	if S.space(player, id) < qty then return false, "Your pack is full." end
	if not S.spendGold(player, comp.price * qty) then return false, "Not enough gold." end
	S.add(player, id, qty)
	return true
end

function M.forging(player) return forging[player] end

game:GetService("Players").PlayerRemoving:Connect(function(p)
	forging[p] = nil
	if smelting[p] then smelting[p].alive = false end
	smelting[p] = nil
end)

return M
]==========])
put(SSS, "ModuleScript", "MarketService", [==========[-- Elysium: Ringbearers — The Trade Ledger: cross-server order book market (server)
-- Put this ModuleScript in ServerScriptService, named "MarketService".
--
-- One order book per item id (grade included: "Sword_Steel@Fine" and
-- "Sword_Steel@Masterwork" are different books). A book is ONE DataStore key
-- (ElysiumMarketBooks_v1, "B_<item>") holding its orders, collection boxes,
-- 30 days of price history, its guide price, a short trade log and the ids of
-- every operation applied to it. Matching happens inside a single
-- UpdateAsync on that key, so a fill changes both orders in one atomic write
-- and two servers can never fill the same order. A MemoryStore lease
-- (ElysiumMarketLocks_v1) is taken around each write so servers queue
-- instead of fighting, and a MemoryStore sorted map (ElysiumMarketIndex_v1)
-- keeps each book's best bid / ask / guide for fast search.
--
-- Escrow and the player's save: placing an order first takes the items or
-- gold out of the pack and writes a "pending" step into the character's save
-- (session-locked, CraftService journal), and only then writes the book.
-- Every book write is keyed by an operation id: a retry, a crash or a second
-- server replaying the step gets the same answer and changes nothing twice.
-- Collecting works the same way the other direction.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local M = {}
local S, D, C, MC

local books, locks, index, logStore
local cache = {} -- [item] = { t, book }

function M.init(service)
	S = service
	D, C = S.D, S.C
	MC = C.Market
	books = S.dataStore(MC.Stores.Books)
	logStore = S.dataStore(MC.Stores.Log)
	locks = S.memoryMap(MC.Stores.Locks)
	index = S.memoryMap(MC.Stores.Index)
	S.onReplay("place", function(player, op) M.finishPlace(player, op) end)
	S.onReplay("collect", function(player, op) M.finishCollect(player, op) end)
end

local function day(t) return math.floor((t or os.time()) / 86400) end
local function bookKey(item) return "B_" .. item end

---------------------------------------------------------------------------
-- Tradeable items
---------------------------------------------------------------------------
function M.tradeable(id)
	if type(id) ~= "string" or #id > 44 then return false end
	local def = D.get(id)
	if not def then return false end
	if not D.category(id) then return false end
	return D.guideValue(id) > 0
end

local allIds
function M.allIds()
	if allIds then return allIds end
	allIds = {}
	for id in pairs(D.Items) do
		if M.tradeable(id) then table.insert(allIds, id) end
	end
	for _, f in ipairs(D.forgeables(nil)) do
		for _, g in ipairs(D.GradeOrder) do
			local id = D.withGrade(f.base, g)
			if M.tradeable(id) then table.insert(allIds, id) end
		end
	end
	-- raw goods first (what most people trade), then by value
	local rank = { ore = 1, gem = 2, bar = 3, material = 4, component = 5, gear = 6 }
	table.sort(allIds, function(a, b)
		local ra, rb = rank[D.category(a)] or 9, rank[D.category(b)] or 9
		if ra ~= rb then return ra < rb end
		local va, vb = D.guideValue(a), D.guideValue(b)
		if va ~= vb then return va < vb end
		return a < b
	end)
	return allIds
end

---------------------------------------------------------------------------
-- Book mutation: lease + atomic UpdateAsync, retry-safe transforms
---------------------------------------------------------------------------
local function emptyBook(item)
	return { item = item, orders = {}, hist = {}, guide = D.guideValue(item), guideBase = D.guideValue(item), guideDay = day(), ops = {}, log = {}, v = 1 }
end

local function prune(book, t)
	local cutoff = t - MC.OpKeepDays * 86400
	for id, op in pairs(book.ops) do
		if op.t < cutoff then book.ops[id] = nil end
	end
	local oldest = day(t) - MC.HistoryDays
	for d in pairs(book.hist) do
		if tonumber(d) < oldest then book.hist[d] = nil end
	end
	while #book.log > MC.LogSize do table.remove(book.log, 1) end
end

local function acquire(key)
	local token = HttpService:GenerateGUID(false)
	for _ = 1, 30 do
		local ok, res = pcall(function()
			return locks:UpdateAsync(key, function(old)
				if old ~= nil and old ~= token then return nil end
				return token
			end, MC.LockSeconds)
		end)
		if ok and res == token then return token end
		task.wait(0.12 + math.random() * 0.1)
	end
	return nil
end

local function release(key, token)
	-- clear our own lease (a stale one expires by itself after LockSeconds)
	pcall(function()
		if locks:GetAsync(key) == token then locks:RemoveAsync(key) end
	end)
end

-- fn(book, t) -> result (must only read/write book: it can run more than once)
function M.mutate(item, fn)
	local key = bookKey(item)
	local token = acquire("L_" .. item)
	if not token then error("The Trade Ledger is busy. Try again.") end
	local result
	local ok, err = pcall(function()
		local t = os.time()
		local saved = books:UpdateAsync(key, function(old)
			local book = type(old) == "table" and old or emptyBook(item)
			result = fn(book, t)
			prune(book, t)
			return book
		end)
		cache[item] = { t = os.clock(), book = saved }
	end)
	release("L_" .. item, token)
	if not ok then error(err) end
	M.reindex(item)
	return result
end

function M.read(item, maxAge)
	local c = cache[item]
	if c and os.clock() - c.t < (maxAge or 5) then return c.book end
	local ok, book = pcall(function() return books:GetAsync(bookKey(item)) end)
	if not ok then return c and c.book or nil end
	book = type(book) == "table" and book or emptyBook(item)
	cache[item] = { t = os.clock(), book = book }
	return book
end

local function best(book)
	local bb, bs, depthB, depthS = nil, nil, 0, 0
	for _, o in pairs(book.orders) do
		if not o.cancelled and o.filled < o.qty then
			if o.side == "buy" then
				if not bb or o.price > bb then bb = o.price end
				depthB += o.qty - o.filled
			else
				if not bs or o.price < bs then bs = o.price end
				depthS += o.qty - o.filled
			end
		end
	end
	return bb, bs, depthB, depthS
end
M.best = best

function M.reindex(item)
	local book = cache[item] and cache[item].book
	if not book then return end
	local bb, bs = best(book)
	local v = 0
	local h = book.hist[tostring(day())]
	if h then v = h.v end
	pcall(function()
		index:SetAsync(item, { bb = bb or 0, bs = bs or 0, g = book.guide, v = v }, MC.IndexSeconds)
	end)
end

local idxCache = {}
function M.indexOf(item)
	local c = idxCache[item]
	if c and os.clock() - c.t < 20 then return c.v end
	local ok, v = pcall(function() return index:GetAsync(item) end)
	v = ok and v or nil
	idxCache[item] = { t = os.clock(), v = v }
	return v
end

function M.guide(item)
	local book = cache[item] and cache[item].book
	if book then return book.guide end
	local i = M.indexOf(item)
	if i and i.g and i.g > 0 then return i.g end
	return D.guideValue(item)
end

-- guide: volume-weighted average of the last GuideDays days with trades,
-- moving at most GuideStep from the day's opening guide (anti-spike)
local function updateGuide(book, t)
	local today = day(t)
	if book.guideDay ~= today then
		book.guideBase = book.guide
		book.guideDay = today
	end
	local vol, gold = 0, 0
	for d = today - MC.GuideDays + 1, today do
		local h = book.hist[tostring(d)]
		if h then vol += h.v gold += h.g end
	end
	if vol <= 0 then return end
	local target = gold / vol
	local lo, hi = book.guideBase * (1 - MC.GuideStep), book.guideBase * (1 + MC.GuideStep)
	book.guide = math.max(1, math.floor(math.clamp(target, lo, hi) + 0.5))
end

---------------------------------------------------------------------------
-- Book transforms (pure on the book)
---------------------------------------------------------------------------
local function sortedOpp(book, side, limit, owner)
	local out = {}
	for _, o in pairs(book.orders) do
		if o.side ~= side and not o.cancelled and o.filled < o.qty and o.owner ~= owner then
			if (side == "buy" and o.price <= limit) or (side == "sell" and o.price >= limit) then
				table.insert(out, o)
			end
		end
	end
	table.sort(out, function(a, b)
		if a.price ~= b.price then
			if side == "buy" then return a.price < b.price end
			return a.price > b.price
		end
		if a.t ~= b.t then return a.t < b.t end
		return a.id < b.id
	end)
	return out
end

local function countOrders(book)
	local n = 0
	for _ in pairs(book.orders) do n += 1 end
	return n
end

function M.tPlace(op)
	return function(book, t)
		if book.ops[op.id] then return book.ops[op.id].r end
		local r
		if countOrders(book) >= MC.MaxOrdersPerBook then
			r = { err = "This item's ledger is full. Try again later." }
			book.ops[op.id] = { t = t, r = r }
			return r
		end
		local order = { id = op.id, side = op.side, owner = op.owner, price = op.price, qty = op.qty, filled = 0, t = op.t, coll = { items = 0, gold = 0 } }
		local trades = {}
		for _, o in ipairs(sortedOpp(book, op.side, op.price, op.owner)) do
			local remaining = order.qty - order.filled
			if remaining <= 0 then break end
			local n = math.min(remaining, o.qty - o.filled)
			local price = o.price -- the resting order's price
			o.filled += n
			order.filled += n
			local buyer, seller = order, o
			if op.side == "sell" then buyer, seller = o, order end
			seller.coll.gold += math.floor(n * price * (1 - MC.Tax))
			buyer.coll.items += n
			buyer.coll.gold += (buyer.price - price) * n -- escrow above the trade price comes back
			local dk = tostring(day(t))
			local h = book.hist[dk] or { v = 0, g = 0 }
			h.v += n
			h.g += n * price
			book.hist[dk] = h
			local tr = { t = t, q = n, p = price, b = buyer.owner, s = seller.owner, bo = buyer.id, so = seller.id }
			table.insert(book.log, tr)
			table.insert(trades, tr)
		end
		book.orders[order.id] = order
		if #trades > 0 then updateGuide(book, t) end
		r = { ok = true, filled = order.filled, trades = trades }
		book.ops[op.id] = { t = t, r = { ok = true, filled = order.filled, n = #trades } }
		return r
	end
end

function M.tCancel(orderId, owner)
	return function(book)
		local o = book.orders[orderId]
		if not o then return { err = "No such order." } end
		if o.owner ~= owner then return { err = "Not your order." } end
		if o.cancelled or o.filled >= o.qty then return { ok = true, already = true } end
		local remaining = o.qty - o.filled
		if o.side == "sell" then o.coll.items += remaining else o.coll.gold += remaining * o.price end
		o.cancelled = true
		return { ok = true, remaining = remaining, side = o.side }
	end
end

function M.tCollect(orderId, owner, opId, maxItems)
	return function(book, t)
		if book.ops[opId] then return book.ops[opId].r end
		local o = book.orders[orderId]
		local r
		if not o or o.owner ~= owner then
			r = { items = 0, gold = 0, gone = true }
		else
			local items = math.min(o.coll.items, math.max(0, maxItems))
			local gold = o.coll.gold
			o.coll.items -= items
			o.coll.gold = 0
			local done = (o.cancelled or o.filled >= o.qty) and o.coll.items == 0 and o.coll.gold == 0
			if done then book.orders[orderId] = nil end
			r = { items = items, gold = gold, gone = done }
		end
		book.ops[opId] = { t = t, r = r }
		return r
	end
end

---------------------------------------------------------------------------
-- Player side
---------------------------------------------------------------------------
local function owner(player) return S.ownerKey(player) end

-- full-durability count for tools; plain count otherwise
local function tradeCount(player, id)
	local _, c = S.data(player)
	if not c then return 0 end
	local def = D.get(id)
	local n = 0
	for _, l in ipairs({ c.inv.bar, c.inv.bag }) do
		for _, s in ipairs(l) do
			if s and s.id == id and (not s.dur or not (def and D.pickaxeOf(def))) then n += s.count end
		end
	end
	return n
end
M.tradeCount = tradeCount

local function removeTradeable(player, id, n)
	local _, c = S.data(player)
	if tradeCount(player, id) < n then return false end
	local left = n
	for _, l in ipairs({ c.inv.bag, c.inv.bar }) do
		for i = #l, 1, -1 do
			local s = l[i]
			if left == 0 then break end
			if s and s.id == id and not s.dur then
				local take = math.min(left, s.count)
				s.count -= take
				left -= take
				if s.count <= 0 then
					l[i] = false
					if l == c.inv.bar and c.inv.active == i then c.inv.active = 0 end
				end
			end
		end
	end
	return left == 0
end

local function buyLimitLeft(player, id)
	local k = S.data(player)
	local cat = D.category(id) or "gear"
	local limit = MC.BuyLimits[cat] or 100
	local b = k.buys[id]
	if not b or os.time() - b.t > MC.BuyLimitHours * 3600 then return limit, limit end
	return math.max(0, limit - b.n), limit
end
M.buyLimitLeft = buyLimitLeft

local function useBuyLimit(player, id, n)
	local k = S.data(player)
	local b = k.buys[id]
	if not b or os.time() - b.t > MC.BuyLimitHours * 3600 then
		b = { t = os.time(), n = 0 }
		k.buys[id] = b
	end
	b.n = math.max(0, b.n + n)
end

function M.priceBounds(id)
	local g = M.guide(id)
	return math.max(1, math.floor(g * MC.PriceMin)), math.max(1, math.ceil(g * MC.PriceMax)), g
end

local function orderCount(player)
	local k = S.data(player)
	local n = 0
	for _ in pairs(k.orders) do n += 1 end
	for _, op in pairs(k.pending) do if op.kind == "place" then n += 1 end end
	return n
end

local busy = {} -- [player] = true while a market call runs (double-click guard)

local function guarded(player, fn)
	if busy[player] then return false, "One moment..." end
	busy[player] = true
	local res = table.pack(pcall(fn))
	busy[player] = nil
	if not res[1] then
		warn("MarketService: " .. tostring(res[2]))
		return false, tostring(res[2]):gsub("^.-:%d+: ", "")
	end
	return table.unpack(res, 2, res.n)
end

-- step 3 of placing: write the book, then settle the journal
function M.finishPlace(player, op)
	local ok, r = pcall(M.mutate, op.item, M.tPlace(op))
	if not ok then return false, "The Trade Ledger did not answer. Your order is kept and will be placed when it does." end
	local k = S.data(player)
	if not k or not k.pending[op.id] then return true, r end
	if r.err then
		-- refused: give the escrow back
		if op.side == "sell" then
			if not S.fits(player, { [op.item] = op.qty }) then return false, "Make room in your pack to take back your goods." end
			S.add(player, op.item, op.qty)
		else
			S.addGold(player, op.qty * op.price)
			useBuyLimit(player, op.item, -op.qty)
		end
		S.clearPending(player, op.id)
		S.save(player)
		S.sync(player)
		return false, r.err
	end
	k.orders[op.id] = { item = op.item, side = op.side, qty = op.qty, price = op.price, t = op.t }
	S.clearPending(player, op.id)
	task.spawn(S.save, player)
	if r.trades and #r.trades > 0 then
		pcall(function() logStore:SetAsync("T_" .. op.id, { item = op.item, trades = r.trades }) end)
		for _, tr in ipairs(r.trades) do
			print(("[TradeLedger] %s x%d @ %d  buyer %s  seller %s"):format(op.item, tr.q, tr.p, tr.b, tr.s))
		end
	end
	return true, r
end

function M.place(player, id, side, qty, price)
	return guarded(player, function()
		if not M.tradeable(id) then return false, "That can't be traded." end
		if side ~= "buy" and side ~= "sell" then return false, "Buy or sell?" end
		qty = math.floor(tonumber(qty) or 0)
		price = math.floor(tonumber(price) or 0)
		if qty < 1 or qty > MC.MaxQuantity then return false, "Choose a quantity." end
		local lo, hi = M.priceBounds(id)
		if price < lo or price > hi then return false, ("Price must be between %d and %d gold."):format(lo, hi) end
		if orderCount(player) >= MC.MaxOrdersPerCharacter then return false, "You have too many open orders." end
		local k = S.data(player)
		if not k then return false, "Play a character first." end
		local own = owner(player)
		-- escrow
		if side == "sell" then
			if tradeCount(player, id) < qty then
				return false, D.pickaxeOf(D.get(id) or {}) and "You don't have that many in full repair." or "You don't have that many."
			end
			removeTradeable(player, id, qty)
		else
			local left = buyLimitLeft(player, id)
			if qty > left then return false, ("Buy limit: %d more in the next %d hours."):format(left, MC.BuyLimitHours) end
			if not S.spendGold(player, qty * price) then return false, "Not enough gold." end
			useBuyLimit(player, id, qty)
		end
		local op = { kind = "place", id = S.newOpId(), item = id, side = side, qty = qty, price = price, owner = own, t = os.time() }
		S.addPending(player, op)
		if not S.save(player) then
			-- nothing reached the market: undo in memory (the next good save overwrites)
			S.clearPending(player, op.id)
			if side == "sell" then S.add(player, id, qty) else S.addGold(player, qty * price) useBuyLimit(player, id, -qty) end
			S.sync(player)
			return false, "Could not save. Nothing was placed."
		end
		S.sync(player)
		return M.finishPlace(player, op)
	end)
end

function M.cancel(player, orderId)
	return guarded(player, function()
		local k = S.data(player)
		local o = k and type(orderId) == "string" and k.orders[orderId]
		if not o then return false, "No such order." end
		local r = M.mutate(o.item, M.tCancel(orderId, owner(player)))
		if r.err then return false, r.err end
		if o.side == "buy" and r.remaining then useBuyLimit(player, o.item, -r.remaining) end
		return true, r
	end)
end

-- step 3 of collecting
function M.finishCollect(player, op)
	local k = S.data(player)
	if not k or not k.pending[op.id] then return true end
	local ok, r = pcall(M.mutate, op.item, M.tCollect(op.orderId, owner(player), op.id, op.maxItems))
	if not ok then return false, "The Trade Ledger did not answer. Try again." end
	if S.wasApplied(player, op.id) then
		S.clearPending(player, op.id)
		return true, r
	end
	if r.items > 0 and not S.fits(player, { [op.item] = r.items }) then
		return false, "Make room in your pack to collect." -- stays pending; the book remembers the answer
	end
	if r.items > 0 then S.add(player, op.item, r.items) end
	if r.gold > 0 then S.addGold(player, r.gold) end
	S.markApplied(player, op.id)
	S.clearPending(player, op.id)
	if r.gone then k.orders[op.orderId] = nil end
	S.save(player)
	S.sync(player)
	return true, r
end

function M.collect(player, orderId)
	return guarded(player, function()
		local k = S.data(player)
		local o = k and type(orderId) == "string" and k.orders[orderId]
		if not o then return false, "No such order." end
		for _, p in pairs(k.pending) do
			if p.kind == "collect" and p.orderId == orderId then return M.finishCollect(player, p) end
		end
		local room = S.space(player, o.item)
		local op = { kind = "collect", id = S.newOpId(), item = o.item, orderId = orderId, maxItems = room }
		S.addPending(player, op)
		if not S.save(player) then
			S.clearPending(player, op.id)
			return false, "Could not save. Try again."
		end
		return M.finishCollect(player, op)
	end)
end

function M.collectAll(player)
	local k = S.data(player)
	if not k then return false end
	local got = { items = 0, gold = 0 }
	local ids = {}
	for id in pairs(k.orders) do table.insert(ids, id) end
	for _, id in ipairs(ids) do
		local ok, r = M.collect(player, id)
		if ok and type(r) == "table" then
			got.items += r.items or 0
			got.gold += r.gold or 0
		end
	end
	return true, got
end

-- the player's orders with live status
function M.mine(player)
	local k = S.data(player)
	if not k then return {} end
	local out = {}
	for id, o in pairs(k.orders) do
		local book = M.read(o.item, 4)
		local bo = book and book.orders[id]
		table.insert(out, {
			id = id, item = o.item, side = o.side, qty = o.qty, price = o.price, t = o.t,
			filled = bo and bo.filled or o.qty, cancelled = bo and bo.cancelled or false,
			collItems = bo and bo.coll.items or 0, collGold = bo and bo.coll.gold or 0, gone = bo == nil,
		})
	end
	for _, op in pairs(k.pending) do
		if op.kind == "place" then
			table.insert(out, { id = op.id, item = op.item, side = op.side, qty = op.qty, price = op.price, t = op.t, pending = true, filled = 0, collItems = 0, collGold = 0 })
		end
	end
	table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
	return out
end

-- detail for one item: guide, best prices, depth, history, bounds, limit
function M.detail(player, id)
	if not M.tradeable(id) then return nil end
	local book = M.read(id, 4)
	local bb, bs, db, ds = best(book)
	local hist = {}
	local today = day()
	for d = today - MC.HistoryDays + 1, today do
		local h = book.hist[tostring(d)]
		table.insert(hist, { d = d, p = h and h.v > 0 and math.floor(h.g / h.v + 0.5) or 0, v = h and h.v or 0 })
	end
	local lo, hi, g = M.priceBounds(id)
	local left, limit = buyLimitLeft(player, id)
	local def = D.get(id)
	local log = {}
	for i = math.max(1, #(book.log or {}) - 7), #(book.log or {}) do
		local tr = book.log[i]
		table.insert(log, 1, { t = tr.t, q = tr.q, p = tr.p }) -- newest first, no owners
	end
	return {
		id = id, name = def.name, guide = book.guide or g, bestBuy = bb, bestSell = bs, depthBuy = db, depthSell = ds,
		history = hist, min = lo, max = hi, limitLeft = left, limit = limit, have = tradeCount(player, id),
		npc = math.floor(M.guide(id) * MC.NpcBuyRatio), log = log,
	}
end

function M.search(query)
	query = type(query) == "string" and query:lower():sub(1, 40) or ""
	local out = {}
	for _, id in ipairs(M.allIds()) do
		local def = D.get(id)
		if query == "" or def.name:lower():find(query, 1, true) or id:lower():find(query, 1, true) then
			local i = M.indexOf(id)
			table.insert(out, { id = id, name = def.name, guide = (i and i.g and i.g > 0) and i.g or D.guideValue(id), bb = i and i.bb or 0, bs = i and i.bs or 0, rarity = def.rarity })
			if #out >= 40 then break end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- NPC merchant: buys at a low share of guide (price floor), never sells
---------------------------------------------------------------------------
function M.merchantSell(player, id, qty)
	return guarded(player, function()
		if not M.tradeable(id) then return false, "The merchant isn't interested." end
		qty = math.floor(tonumber(qty) or 0)
		if qty < 1 then return false, "How many?" end
		if tradeCount(player, id) < qty then return false, "You don't have that many." end
		local each = math.floor(M.guide(id) * MC.NpcBuyRatio)
		if each < 1 then return false, "The merchant isn't interested." end
		removeTradeable(player, id, qty)
		S.addGold(player, each * qty)
		S.sync(player)
		return true, each * qty
	end)
end

-- tests only (CraftTests): wipe one book from the stand-in stores
function M._resetBook(item)
	if not S.isMock(books) then return false end
	books:RemoveAsync(bookKey(item))
	cache[item] = nil
	return true
end
M._guarded = guarded

Players.PlayerRemoving:Connect(function(p) busy[p] = nil end)

-- retry unfinished steps every so often (market was down, pack was full)
task.spawn(function()
	while true do
		task.wait(45)
		for _, p in ipairs(Players:GetPlayers()) do
			local k = S.data(p)
			if k and next(k.pending) then task.spawn(S.replay, p) end
		end
	end
end)

return M
]==========])
put(SSS, "ModuleScript", "CraftTests", [==========[-- Elysium: Ringbearers — crafting self-tests and rate tables (server, Studio)
-- Put this ModuleScript in ServerScriptService, named "CraftTests".
-- Run through ServerStorage.CraftDebug:Invoke("selftest") or ("rates").
--
-- selftest: order book matching, partial fills, tax, escrow conservation over
--   a random run, idempotent replays, cancel/collect, concurrent writers on the
--   stand-in DataStore (transforms re-run), session locks, and, when a
--   character is in play, the player side (escrow, double click, a crash
--   between the save and the book write, collect into a full pack).
-- rates: gold/hour and xp/hour per ore, static vs active, from the live
--   config and formulas, plus value added per hour for key smithed items.

local Players = game:GetService("Players")

local T = {}
local S, D, C, MARKET

function T.init(service, market)
	S, MARKET = service, market
	D, C = S.D, S.C
end

---------------------------------------------------------------------------
-- tiny harness
---------------------------------------------------------------------------
local function runner()
	local r = { pass = 0, fail = 0, lines = {} }
	function r.check(name, cond, detail)
		if cond then
			r.pass += 1
			table.insert(r.lines, "PASS  " .. name)
		else
			r.fail += 1
			table.insert(r.lines, "FAIL  " .. name .. (detail and ("  (" .. tostring(detail) .. ")") or ""))
		end
	end
	return r
end

local function book(item, guide)
	local day = math.floor(os.time() / 86400)
	return { item = item, orders = {}, hist = {}, guide = guide, guideBase = guide, guideDay = day, ops = {}, log = {}, v = 1 }
end

local n = 0
local function op(side, owner, qty, price)
	n += 1
	return { kind = "place", id = ("t%06d"):format(n), side = side, owner = owner, qty = qty, price = price, t = os.time() + n }
end

---------------------------------------------------------------------------
-- Order book (pure transforms)
---------------------------------------------------------------------------
local function bookTests(r)
	local tax = C.Market.Tax
	local b = book("Ore_Iron", 12)
	local s1 = op("sell", "A", 10, 5)
	MARKET.tPlace(s1)(b, os.time())
	local b1 = op("buy", "B", 6, 7)
	local res = MARKET.tPlace(b1)(b, os.time())
	r.check("buy fills against the cheaper resting sell", res.filled == 6, res.filled)
	r.check("trade happens at the resting order's price", res.trades[1] and res.trades[1].p == 5)
	r.check("buyer box: 6 items + escrow above the trade price back", b.orders[b1.id].coll.items == 6 and b.orders[b1.id].coll.gold == 12,
		("%d items %d gold"):format(b.orders[b1.id].coll.items, b.orders[b1.id].coll.gold))
	r.check(("seller box: gold after %d%% tax"):format(tax * 100), b.orders[s1.id].coll.gold == math.floor(6 * 5 * (1 - tax)), b.orders[s1.id].coll.gold)
	-- partial fill and resting remainder
	local b2 = op("buy", "C", 10, 5)
	res = MARKET.tPlace(b2)(b, os.time())
	r.check("partial fill: 4 of 10, the rest waits", res.filled == 4 and b.orders[b2.id].filled == 4)
	local bb, bs = MARKET.best(b)
	r.check("best buy is the resting remainder, no sells left", bb == 5 and bs == nil, tostring(bb) .. "/" .. tostring(bs))
	-- idempotent replay
	local again = MARKET.tPlace(b2)(b, os.time())
	r.check("replaying a placed op changes nothing", again.filled == 4 and b.orders[b2.id].filled == 4)
	-- self trade
	local s2 = op("sell", "C", 3, 5)
	res = MARKET.tPlace(s2)(b, os.time())
	r.check("own orders never match each other", res.filled == 0)
	-- price-time priority
	local s3 = op("sell", "D", 2, 6)
	MARKET.tPlace(s3)(b, os.time())
	local s4 = op("sell", "E", 2, 6)
	MARKET.tPlace(s4)(b, os.time())
	local b3 = op("buy", "F", 6, 6)
	res = MARKET.tPlace(b3)(b, os.time())
	r.check("cheapest first, then oldest first", res.trades[1].p == 5 and res.trades[1].s == "C" and res.trades[2].s == "D" and res.trades[3].s == "E",
		res.trades[1] and (res.trades[1].s .. res.trades[1].p) or "none")
	-- cancel
	local c = MARKET.tCancel(b2.id, "C")(b)
	r.check("cancel puts the unfilled escrow in the box", c.ok and c.remaining == 6 and b.orders[b2.id].coll.gold == 6 * 5)
	local c2 = MARKET.tCancel(b2.id, "C")(b)
	r.check("cancel twice is harmless", c2.ok and c2.already and b.orders[b2.id].coll.gold == 30)
	r.check("cancel someone else's order is refused", MARKET.tCancel(b1.id, "X")(b).err ~= nil)
	-- collect, idempotent, limited by pack room
	local col = MARKET.tCollect(b1.id, "B", "col1", 4)(b, os.time())
	r.check("collect respects pack room (4 of 6)", col.items == 4 and col.gold == 12 and not col.gone)
	local col2 = MARKET.tCollect(b1.id, "B", "col1", 4)(b, os.time())
	r.check("replaying a collect pays nothing twice", col2.items == 4 and b.orders[b1.id].coll.items == 2 and b.orders[b1.id].coll.gold == 0)
	local col3 = MARKET.tCollect(b1.id, "B", "col2", 10)(b, os.time())
	r.check("last collect empties the box and removes the order", col3.items == 2 and col3.gone and b.orders[b1.id] == nil)
	r.check("someone else collecting gets nothing", MARKET.tCollect(s1.id, "Z", "col3", 99)(b, os.time()).items == 0)
end

-- random run: every item and gold piece put in must come out (minus tax)
local function conservation(r)
	local rng = Random.new(7)
	local b = book("Bar_Steel", 50)
	local owners = { "A", "B", "C", "D", "E" }
	local inItems, inGold, taxPaid = 0, 0, 0
	local ops = {}
	for _ = 1, 400 do
		local side = rng:NextInteger(0, 1) == 0 and "buy" or "sell"
		local o = op(side, owners[rng:NextInteger(1, 5)], rng:NextInteger(1, 30), rng:NextInteger(25, 100))
		if side == "buy" then inGold += o.qty * o.price else inItems += o.qty end
		local res = MARKET.tPlace(o)(b, os.time())
		for _, tr in ipairs(res.trades or {}) do taxPaid += tr.q * tr.p - math.floor(tr.q * tr.p * (1 - C.Market.Tax)) end
		table.insert(ops, o)
		if rng:NextNumber() < 0.15 then
			local victim = ops[rng:NextInteger(1, #ops)]
			MARKET.tCancel(victim.id, victim.owner)(b)
		end
	end
	for _, o in ipairs(ops) do MARKET.tCancel(o.id, o.owner)(b) end
	local outItems, outGold = 0, 0
	for i, o in ipairs(ops) do
		local res = MARKET.tCollect(o.id, o.owner, "cc" .. i, 1e9)(b, os.time())
		outItems += res.items
		outGold += res.gold
	end
	r.check("400 random orders: every item comes back out", inItems == outItems, ("%d in, %d out"):format(inItems, outItems))
	r.check("400 random orders: gold out + tax = gold in", outGold + taxPaid == inGold, ("%d in, %d out, %d tax"):format(inGold, outGold, taxPaid))
	r.check("book is empty after everyone collects", next(b.orders) == nil)
end

-- several writers on the same stand-in key at once; transforms re-run
local function concurrency(r)
	local item = "Ore_Lead"
	if not MARKET._resetBook(item) then
		r.check("concurrency test (stand-in store only)", true, "skipped: live DataStore")
		return
	end
	S.MockYield = 0.03
	local done, total = 0, 16
	local ok = true
	for i = 1, total do
		task.spawn(function()
			local side = i % 2 == 0 and "buy" or "sell"
			local o = op(side, "W" .. i, 5, 14)
			local s, e
			for _ = 1, 6 do -- the lease queue may say "busy": a real client would retry
				s, e = pcall(MARKET.mutate, item, MARKET.tPlace(o))
				if s then break end
			end
			if not s then ok = false warn(e) end
			-- a retry of the same op must not double anything
			pcall(MARKET.mutate, item, MARKET.tPlace(o))
			done += 1
		end)
	end
	local t0 = os.clock()
	while done < total and os.clock() - t0 < 30 do task.wait(0.05) end
	S.MockYield = nil
	local b = MARKET.read(item, 0)
	local filledBuy, filledSell, count = 0, 0, 0
	for _, o in pairs(b.orders) do
		count += 1
		if o.side == "buy" then filledBuy += o.filled else filledSell += o.filled end
		if o.filled > o.qty then ok = false end
	end
	r.check("16 servers writing one book at once: all landed", done == total and count == total and ok, ("%d done, %d orders"):format(done, count))
	r.check("16 writers: bought = sold, no order over-filled", filledBuy == filledSell and filledBuy == 40, ("%d bought, %d sold"):format(filledBuy, filledSell))
	MARKET._resetBook(item)
end

-- session locks on a stand-in profile store
local function locks(r)
	local store = S.Mock.new("TestProfiles")
	local keep = { Retries = S.Lock.Retries, RetryWait = S.Lock.RetryWait }
	S.Lock.Retries, S.Lock.RetryWait = 1, 0
	store:SetAsync("p1", { version = 1, lock = { job = "other-server", t = os.time() } })
	local ok = S.lockedLoad(store, "p1")
	r.check("load refused while another server holds the save", not ok)
	store:SetAsync("p1", { version = 1, lock = { job = "other-server", t = os.time() - 700 } })
	ok = S.lockedLoad(store, "p1")
	r.check("a stale lock (crashed server) is taken over", ok == true)
	local saved, lost = S.lockedSave(store, "p1", { version = 1, gold = 5 }, false)
	r.check("our own save goes through", saved and not lost)
	store:SetAsync("p1", { version = 1, gold = 99, lock = { job = "other-server", t = os.time() } })
	saved, lost = S.lockedSave(store, "p1", { version = 1, gold = 5 }, false)
	r.check("a save after another server took over is refused (no overwrite)", not saved and lost and store:GetAsync("p1").gold == 99)
	store:SetAsync("p1", { version = 1 })
	S.lockedLoad(store, "p1")
	S.lockedSave(store, "p1", { version = 1 }, true)
	r.check("leaving releases the lock", store:GetAsync("p1").lock == nil)
	S.Lock.Retries, S.Lock.RetryWait = keep.Retries, keep.RetryWait
end

-- with a character in play: the real place / cancel / collect path
local function playerTests(r)
	local player
	for _, p in ipairs(Players:GetPlayers()) do
		if S.current(p) then player = p break end
	end
	if not player then
		table.insert(r.lines, "SKIP  player tests: no character in play")
		return
	end
	local id = "Ore_Copper"
	MARKET._resetBook(id)
	local k = S.data(player)
	S.addGold(player, 100)
	local gold0, have0 = k.gold, S.count(player, id)
	S.add(player, id, 20)
	S.MockYield = 0.03 -- the first order must still be running when the second arrives
	local busyAnswer
	task.spawn(function() busyAnswer = select(2, MARKET.place(player, id, "sell", 10, 5)) end)
	local ok2, msg2 = MARKET.place(player, id, "sell", 10, 5)
	task.wait(0.5)
	S.MockYield = nil
	local refused = (not ok2 and msg2 == "One moment...") or busyAnswer == "One moment..."
	r.check("double click: the second order is turned away while the first runs", refused, tostring(msg2) .. " / " .. tostring(busyAnswer))
	local placed = 0
	for _, o in pairs(k.orders) do if o.item == id then placed += o.qty end end
	r.check("escrow: items left the pack exactly once", S.count(player, id) == have0 + 20 - placed and placed == 10, ("placed %d, have %d"):format(placed, S.count(player, id)))
	-- crash between the save and the book write: the pending step replays once
	local op2 = { kind = "place", id = S.newOpId(), item = id, side = "sell", qty = 5, price = 5, owner = S.ownerKey(player), t = os.time() }
	S.remove(player, id, 5)
	S.addPending(player, op2)
	S.replay(player)
	S.replay(player)
	local b = MARKET.read(id, 0)
	r.check("crash replay: the order is on the book once", b.orders[op2.id] and b.orders[op2.id].qty == 5 and k.pending[op2.id] == nil)
	-- cancel everything and collect: back to the start
	for oid, o in pairs(k.orders) do if o.item == id then MARKET.cancel(player, oid) end end
	local okc, got = MARKET.collectAll(player)
	r.check("cancel + collect all returns every item", okc and S.count(player, id) == have0 + 20, ("have %d"):format(S.count(player, id)))
	S.remove(player, id, 20)
	-- buy side gold escrow
	local okb = MARKET.place(player, id, "buy", 4, 6)
	r.check("buy order holds the gold", okb and k.gold == gold0 - 24, k.gold)
	for oid, o in pairs(k.orders) do if o.item == id then MARKET.cancel(player, oid) end end
	MARKET.collectAll(player)
	r.check("cancelled buy gives all the gold back", k.gold == gold0, k.gold)
	local bad = select(2, MARKET.place(player, id, "buy", 1, 1e6))
	r.check("price outside the guide bounds is refused", type(bad) == "string" and bad:find("between") ~= nil, bad)
	MARKET._resetBook(id)
	S.spendGold(player, 100)
	S.sync(player)
end

function T.selftest()
	local r = runner()
	for _, step in ipairs({ bookTests, conservation, locks, concurrency, playerTests }) do
		local ok, err = pcall(step, r)
		if not ok then r.check("test step crashed", false, err) end
	end
	table.insert(r.lines, 1, ("%d passed, %d failed"):format(r.pass, r.fail))
	return table.concat(r.lines, "\n")
end

---------------------------------------------------------------------------
-- Rates (model; assumptions in Rates config below)
---------------------------------------------------------------------------
T.Rates = {
	VeinsInReach = 3, -- veins of the same ore within auto-move range (static) / a short walk (active)
	WalkSeconds = 3, -- between veins
	StrikeSeconds = 0.45, -- one active strike including aiming
	SpotAccuracy = 0.8, -- share of active strikes on the soft spot
	LevelOver = 10, -- the miner is this many levels above the ore
	Runs = 3000,
}

local function pickFor(level, need, magic)
	local best
	for _, p in ipairs(C.Mining.Pickaxes) do
		if p.lvl <= level and p.tier >= need and (magic or not p.placeholder) then
			if not best or p.tier > best.tier then best = p end
		end
	end
	return best
end

function T.rates()
	local R = T.Rates
	local St, A = C.Mining.Static, C.Mining.Active
	local rng = Random.new(3)
	local lines = { "ORE | lvl | pick | static ore/h, gold/h, xp/h | active ore/h, gold/h, xp/h | static xp share" }
	local rows = {}
	local order = {}
	for id in pairs(C.Ores) do table.insert(order, id) end
	table.sort(order, function(a, b) return C.Ores[a].lvl < C.Ores[b].lvl or (C.Ores[a].lvl == C.Ores[b].lvl and a < b) end)
	for _, id in ipairs(order) do
		local o = C.Ores[id]
		local level = math.min(C.Skills.MaxLevel, o.lvl + R.LevelOver)
		local p = pickFor(level, o.pick, o.magic)
		if p then
			local value = D.guideValue("Ore_" .. id)
			local yS = (St.Yield[1] + St.Yield[2]) / 2
			local chance = D.staticChance(id, level, p)
			local tMine = yS * D.staticInterval(p) / chance
			local sOre = R.VeinsInReach * yS / math.max(R.VeinsInReach * (tMine + R.WalkSeconds), tMine + o.respawn * St.RespawnMult) * 3600
			local strikes = 0
			for _ = 1, R.Runs do
				local hp, combo = o.hp * A.HpMult, 0
				while hp > 0 do
					strikes += 1
					if rng:NextNumber() < R.SpotAccuracy then
						hp -= p.power * A.SpotDamage * D.comboMult(combo)
						combo += 1
					else
						hp -= p.power * A.WeakDamage
						combo = 0
					end
				end
			end
			local tA = strikes / R.Runs * R.StrikeSeconds
			local yA = (A.Yield[1] + A.Yield[2]) / 2 + A.BonusRolls * A.BonusChance
			local aOre = R.VeinsInReach * yA / math.max(R.VeinsInReach * (tA + R.WalkSeconds), tA + o.respawn) * 3600
			local row = {
				id = id, level = level, pick = p.tier, sOre = sOre, sGold = sOre * value, sXP = sOre * o.xp * St.XPRatio,
				aOre = aOre, aGold = aOre * value, aXP = aOre * o.xp,
			}
			row.share = row.sXP / row.aXP
			table.insert(rows, row)
			table.insert(lines, ("%s | %d | T%d | %d, %d, %d | %d, %d, %d | %d%%"):format(id, level, p.tier,
				row.sOre, row.sGold, row.sXP, row.aOre, row.aGold, row.aXP, math.floor(row.share * 100 + 0.5)))
		end
	end
	-- smithing: value added per hour (Common grade, inputs at guide value)
	table.insert(lines, "")
	table.insert(lines, "ITEM | smith lvl | seconds each | guide | inputs | gold/h added | xp/h")
	for _, key in ipairs({ "Sword_Copper", "Sword_Iron", "Sword_Steel", "Sword_ColdIron", "Sword_Mithral", "Sword_Adamantine",
		"Cuirass_Iron", "Cuirass_Steel", "Cuirass_Mithral", "Cuirass_Adamantine", "Pickaxe_Steel", "Pickaxe_Adamantine",
		"Arrowheads_Iron", "Arrowheads_Adamantine", "Ring_Gold_Ruby", "Amulet_Platinum_Diamond" }) do
		local info = D.parse(key .. "@Common")
		if info then
			local Ty = C.Smithing.Types[info.type]
			local inputs, out = D.forgeInputs(info.type, info.mat, info.gem)
			local cost, bars = 0, 0
			for inId, k in pairs(inputs) do
				cost += D.guideValue(inId) * k
				if inId:match("^Bar_") then bars += k end
			end
			local plan = D.forgePlan(1, Ty.hits, Ty.station == "Jeweller")
			local secs = plan.length + 3 + bars * C.Smithing.SmeltSeconds
			local guide = D.guideValue(key .. "@Common") * out
			local perHour = 3600 / secs
			table.insert(lines, ("%s | %d | %.1f | %d | %d | %d | %d"):format(key, D.recipeLevel(info.type, info.mat, info.gem), secs, guide, cost,
				(guide - cost) * perHour, D.forgeXP(info.type, info.mat, info.gem) * perHour))
		else
			table.insert(lines, key .. " | not a recipe")
		end
	end
	-- check: higher tiers pay more per hour (active)
	-- every ore must out-earn every ore of a lower mining level (same-level ores may differ)
	local monotone = true
	for _, row in ipairs(rows) do
		for _, lower in ipairs(rows) do
			if C.Ores[lower.id].lvl < C.Ores[row.id].lvl then
				for _, k in ipairs({ "aGold", "sGold" }) do
					if row[k] < lower[k] then
						monotone = false
						table.insert(lines, ("NOTE: %s pays less than %s per hour (%s)"):format(row.id, lower.id, k))
					end
				end
			end
		end
	end
	table.insert(lines, monotone and "CHECK: every ore pays more gold per hour than every lower-level ore, static and active" or "CHECK FAILED: see notes")
	return table.concat(lines, "\n"), rows
end

return T
]==========])
put(SSS, "Script", "CraftServer", [==========[-- Elysium: Ringbearers — mining, smithing and market wiring (server)
-- Put this Script in ServerScriptService, named "CraftServer".
--
-- Builds the crafting world, then answers the clients:
--   ReplicatedStorage.CraftRemote (RemoteFunction)  requests with an answer
--   ReplicatedStorage.CraftEvent  (RemoteEvent)     mining input, server pushes
-- Every request is rate limited and checked on the server (range, station,
-- level, materials, gold). The client never decides a roll or a result.
--
-- Studio/test hook: ServerStorage.CraftDebug:Invoke(cmd, ...)  (see bottom)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")
local PPS = game:GetService("ProximityPromptService")

local S = require(SSS:WaitForChild("CraftService"))
local W = require(SSS:WaitForChild("CraftWorld"))
local MINE = require(SSS:WaitForChild("MiningService"))
local SMITH = require(SSS:WaitForChild("SmithingService"))
local MARKET = require(SSS:WaitForChild("MarketService"))
local D, C = S.D, S.C

local function remote(class, name)
	local r = ReplicatedStorage:FindFirstChild(name)
	if r and r.ClassName ~= class then r:Destroy() r = nil end
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = ReplicatedStorage
	end
	return r
end
local craftRemote = remote("RemoteFunction", "CraftRemote")
local craftEvent = remote("RemoteEvent", "CraftEvent")
S.setEvent(craftEvent)

MINE.init(S, W)
SMITH.init(S)
MARKET.init(S)

local report = W.build()
for _, line in ipairs(report) do print("[CraftWorld] " .. line) end
ReplicatedStorage:SetAttribute("CraftReady", true)

---------------------------------------------------------------------------
-- Rate limiting (token bucket per player)
---------------------------------------------------------------------------
local buckets = {}
local function allow(player, cost)
	local b = buckets[player]
	local t = os.clock()
	if not b then
		b = { tokens = 20, t = t }
		buckets[player] = b
	end
	b.tokens = math.min(20, b.tokens + (t - b.t) * 12)
	b.t = t
	if b.tokens < (cost or 1) then return false end
	b.tokens -= (cost or 1)
	return true
end

local function nearMarket(player, kind)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	local markets = workspace:FindFirstChild("CraftWorld") and workspace.CraftWorld:FindFirstChild("Markets")
	if not markets then return false end
	for _, m in ipairs(markets:GetChildren()) do
		for _, p in ipairs(m:GetChildren()) do
			local pr = p:IsA("BasePart") and p:FindFirstChildOfClass("ProximityPrompt")
			if pr and pr:GetAttribute(kind or "Market") and (p.Position - root.Position).Magnitude < 16 then return true end
		end
	end
	return false
end

---------------------------------------------------------------------------
-- Prompts and clicks
---------------------------------------------------------------------------
local function veinOf(inst)
	if typeof(inst) ~= "Instance" then return nil end
	if inst:IsA("Model") and inst:GetAttribute("VeinId") then return inst end
	local m = inst:FindFirstAncestorOfClass("Model")
	if m and m:GetAttribute("VeinId") then return m end
	return nil
end

PPS.PromptTriggered:Connect(function(prompt, player)
	local part = prompt.Parent
	if prompt:GetAttribute("Station") then
		craftEvent:FireClient(player, "OpenStation", part, prompt:GetAttribute("Station"))
	elseif prompt:GetAttribute("Supplier") then
		craftEvent:FireClient(player, "OpenSupplier", part)
	elseif prompt:GetAttribute("Market") then
		craftEvent:FireClient(player, "OpenMarket", part)
	elseif prompt:GetAttribute("Merchant") then
		craftEvent:FireClient(player, "OpenMerchant", part)
	elseif part and part:GetAttribute("CaveEntrance") then
		MINE.enterCave(player, part:GetAttribute("CaveEntrance"))
	elseif part and part:GetAttribute("CaveExit") then
		MINE.leaveCave(player, part:GetAttribute("CaveExit"))
	else
		local vein = veinOf(part)
		if vein then MINE.start(player, vein) end
	end
end)

for _, vein in pairs(W.veins) do
	local cd = vein.PrimaryPart and vein.PrimaryPart:FindFirstChildOfClass("ClickDetector")
	if cd then
		cd.MouseClick:Connect(function(player)
			-- active veins are struck through CraftEvent (with the point); a
			-- click only starts the minigame when none is running
			local s = MINE.session(player)
			if not (s and s.vein == vein) then MINE.start(player, vein) end
		end)
	end
end

---------------------------------------------------------------------------
-- Events from clients (mining input)
---------------------------------------------------------------------------
craftEvent.OnServerEvent:Connect(function(player, action, a, b)
	if action == "MineHit" then
		MINE.hit(player, a, b) -- own rate limit inside
		return
	end
	if not allow(player) then return end
	if action == "MineStart" then
		local vein = typeof(a) == "Instance" and veinOf(a) or nil
		if vein then MINE.start(player, vein) end
	elseif action == "MineStop" then
		MINE.stop(player, "")
	end
end)

---------------------------------------------------------------------------
-- Requests
---------------------------------------------------------------------------
local handlers = {}

function handlers.State(player)
	local k = S.data(player)
	local veins = {}
	for _, e in ipairs(MINE.snapshot(player)) do table.insert(veins, e) end
	return {
		gold = k and k.gold or 0,
		xp = k and k.xp or {},
		depleted = veins,
		repair = (SMITH.repairQuote(player)),
	}
end

handlers.Smelt = function(p, part, barId, qty) return SMITH.smelt(p, part, barId, qty) end
handlers.StopSmelt = function(p) SMITH.stopSmelt(p) return true end
handlers.ForgeBegin = function(p, part, t, m, g) return SMITH.forgeBegin(p, part, t, m, g) end
handlers.ForgeFinish = function(p, inputs) return SMITH.forgeFinish(p, inputs) end
handlers.ForgeCancel = function(p) SMITH.cancel(p) return true end
handlers.RepairQuote = function(p) return true, (SMITH.repairQuote(p)) end
handlers.Repair = function(p, part) return SMITH.repair(p, part) end
handlers.BuyComp = function(p, part, id, n) return SMITH.buyComponent(p, part, id, n) end

local function market(fn, kind)
	return function(p, ...)
		if not nearMarket(p, kind) then return false, "Go to a market hall to use " .. C.Market.Name .. "." end
		return fn(p, ...)
	end
end
handlers.MarketSearch = market(function(p, q) return true, MARKET.search(q) end)
handlers.MarketDetail = market(function(p, id) local d = MARKET.detail(p, id) return d ~= nil, d end)
handlers.MarketPlace = market(function(p, id, side, qty, price) return MARKET.place(p, id, side, qty, price) end)
handlers.MarketCancel = market(function(p, id) return MARKET.cancel(p, id) end)
handlers.MarketCollect = market(function(p, id)
	if id == nil then return MARKET.collectAll(p) end
	return MARKET.collect(p, id)
end)
handlers.MarketMine = market(function(p) return true, MARKET.mine(p) end)
handlers.MerchantQuote = market(function(p, id)
	if not MARKET.tradeable(id) then return false, "The merchant isn't interested." end
	return true, { each = math.floor(MARKET.guide(id) * C.Market.NpcBuyRatio), have = MARKET.tradeCount(p, id) }
end, "Merchant")
handlers.MerchantSell = market(function(p, id, qty) return MARKET.merchantSell(p, id, qty) end, "Merchant")

craftRemote.OnServerInvoke = function(player, action, ...)
	if type(action) ~= "string" or not handlers[action] then return false, "Unknown request." end
	if not allow(player, action:find("^Market") and 2 or 1) then return false, "Slow down." end
	if not S.current(player) then return false, "Play a character first." end
	local res = table.pack(pcall(handlers[action], player, ...))
	if not res[1] then
		warn("CraftServer: " .. action .. " failed: " .. tostring(res[2]))
		return false, "Something went wrong."
	end
	return table.unpack(res, 2, res.n)
end

Players.PlayerRemoving:Connect(function(p) buckets[p] = nil end)

-- the best pickaxe each character carries, so every client can draw it on their back
task.spawn(function()
	while true do
		task.wait(1)
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			if char then
				local id = S.carriedPick(p)
				if char:GetAttribute("CarriedPick") ~= id then char:SetAttribute("CarriedPick", id) end
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Debug / test hook (server scripts and Studio MCP only)
--   ServerStorage.CraftDebug:Invoke("give", player, id, n)
--   ("gold", player, n) ("xp", player, skill, xp) ("level", player, skill, level)
--   ("report") world build report     ("rates") gold/xp per hour table
--   ("selftest") runs the market and lock tests on stand-in stores
---------------------------------------------------------------------------
local debugHook = ServerStorage:FindFirstChild("CraftDebug") or Instance.new("BindableFunction")
debugHook.Name = "CraftDebug"
debugHook.Parent = ServerStorage
debugHook.OnInvoke = function(cmd, ...)
	local args = { ... }
	if cmd == "give" then return S.add(args[1], args[2], args[3] or 1)
	elseif cmd == "gold" then return S.addGold(args[1], args[2])
	elseif cmd == "xp" then S.addXP(args[1], args[2], args[3]) return S.level(args[1], args[2])
	elseif cmd == "level" then
		local k = S.data(args[1])
		k.xp[args[2]] = D.xpForLevel(args[3])
		S.publish(args[1])
		return S.level(args[1], args[2])
	elseif cmd == "report" then return table.concat(report or {}, "\n")
	elseif cmd == "selftest" or cmd == "rates" then
		local tests = SSS:FindFirstChild("CraftTests")
		if not tests then return "CraftTests is not installed." end
		local T = require(tests)
		T.init(S, MARKET)
		if cmd == "selftest" then return T.selftest() end
		return (T.rates())
	elseif cmd == "inv" then
		local _, c = S.data(args[1])
		if not c then return "no character" end
		local out = {}
		for _, name in ipairs({ "bar", "bag" }) do
			for i, s in ipairs(c.inv[name]) do
				if s then table.insert(out, ("%s%d %s x%d%s"):format(name, i, s.id, s.count, s.dur and (" dur " .. s.dur) or "")) end
			end
		end
		return table.concat(out, ", ") .. (" | gold %d"):format(S.gold(args[1]))
	elseif cmd == "player" then
		-- first player with a character in play (for MCP tests)
		for _, p in ipairs(Players:GetPlayers()) do
			if S.current(p) then return p end
		end
		return nil
	elseif cmd == "enter" then MINE.enterCave(args[1], args[2]) return args[1].Character and args[1].Character:GetPivot().Position
	elseif cmd == "leave" then MINE.leaveCave(args[1], args[2]) return args[1].Character and args[1].Character:GetPivot().Position
	elseif cmd == "cave" then
		local cave = W.caves[args[1]]
		if not cave then return "no cave" end
		local o = { "origin " .. tostring(cave.origin) }
		for _, cav in ipairs(cave.cavs) do
			local d = cav.dbg or {}
			table.insert(o, ("zone %d%s c=%s R=%.0f noHit=%d noFloor=%d steep=%d blocked=%d"):format(cav.zone, cav.grotto and " grotto" or "", tostring(cav.center), cav.R, d.noHit or 0, d.noFloor or 0, d.wallSteep or 0, d.blocked or 0))
		end
		return table.concat(o, "\n")
	elseif cmd == "modules" then return { S = S, W = W, MINE = MINE, SMITH = SMITH, MARKET = MARKET }
	end
	return nil
end
]==========])
put(SPS, "LocalScript", "CraftClient", [==========[-- Elysium: Ringbearers — mining input, vein visuals, skills HUD (client)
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
local hudRoot = UI.screen("CraftHUD", 4)
local hud = UI.panel({
	Name = "Skills", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 170),
	Size = UDim2.fromOffset(230, 104), Visible = false, Parent = hudRoot,
}, { transparency = 0.18 })
UI.padding(hud, 10, 12)
local goldLabel = UI.text("Number", "0 gold", { Size = UDim2.new(1, 0, 0, 20), TextColor3 = UI.Color.Accent, Parent = hud })
local bars = {}
for i, skill in ipairs(C.Skills.Order) do
	local y = 24 + (i - 1) * 34
	local name = UI.text("Label", skill, { Position = UDim2.fromOffset(0, y), Size = UDim2.new(0.6, 0, 0, 16), TextColor3 = UI.Color.Ink, Parent = hud })
	local lvl = UI.text("Number", "1", { Position = UDim2.new(0.6, 0, 0, y), Size = UDim2.new(0.4, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Right, Parent = hud })
	local track = UI.new("Frame", { Position = UDim2.fromOffset(0, y + 19), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, Parent = hud })
	local fill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = i == 1 and UI.Color.Accent2 or UI.Color.Accent, BorderSizePixel = 0, Parent = track })
	bars[skill] = { lvl = lvl, fill = fill, name = name }
end

local function refreshHUD()
	local playing = player:GetAttribute("CharacterName") ~= nil
	hud.Visible = playing and not UI.anyOverlay("CraftHUD")
	goldLabel.Text = ("%d gold"):format(player:GetAttribute("Gold") or 0)
	for skill, b in pairs(bars) do
		local xp = player:GetAttribute(skill .. "XP") or 0
		local l = D.levelForXp(xp)
		b.lvl.Text = tostring(l)
		local a, z = D.xpForLevel(l), D.xpForLevel(l + 1)
		b.fill.Size = UDim2.fromScale(l >= 99 and 1 or math.clamp((xp - a) / math.max(1, z - a), 0, 1), 1)
	end
end
for _, a in ipairs({ "Gold", "MiningXP", "SmithingXP", "CharacterName" }) do
	player:GetAttributeChangedSignal(a):Connect(refreshHUD)
end
UI.OverlayChanged:Connect(refreshHUD)
refreshHUD()

local function drop(text, color)
	local t = UI.text("Number", text, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 280), Size = UDim2.fromOffset(260, 20),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color or UI.Color.Accent2, Parent = hudRoot,
	})
	UI.tween(t, 1.6, { Position = UDim2.new(1, -24, 0, 236), TextTransparency = 1 }, Enum.EasingStyle.Quad)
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
local mgCombo = UI.text("Number", "", { Position = UDim2.new(0.7, 0, 0, 0), Size = UDim2.new(0.3, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = UI.Color.Accent, Parent = mg })
local mgTrack = UI.new("Frame", { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, Parent = mg })
local mgFill = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.Color.Danger, BorderSizePixel = 0, Parent = mgTrack })
local mgHint = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 14), Parent = mg })

local reticle = UI.new("Frame", { Name = "Reticle", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, Visible = false, Parent = hudRoot })
do
	UI.corner(reticle, 13)
	UI.stroke(reticle, UI.Color.AccentHi, 2)
	UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = UI.Color.AccentHi, BorderSizePixel = 0, Parent = reticle })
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
		drop(("%s level %d!"):format(a, b), UI.Color.Accent)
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
fadeFrame.BackgroundColor3 = Color3.new(0, 0, 0)
fadeFrame.BackgroundTransparency = 1
fadeFrame.Parent = fadeGui
local fadeText = Instance.new("TextLabel")
fadeText.BackgroundTransparency = 1
fadeText.Size = UDim2.new(1, 0, 0, 60)
fadeText.Position = UDim2.fromScale(0, 0.45)
fadeText.Font = Enum.Font.Garamond
fadeText.TextSize = 38
fadeText.TextColor3 = Color3.fromRGB(232, 221, 200)
fadeText.TextTransparency = 1
fadeText.Text = ""
fadeText.Parent = fadeFrame

caveFade = function(title)
	fadeText.Text = title or ""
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
put(SPS, "LocalScript", "ForgeClient", [==========[-- Elysium: Ringbearers — furnaces, anvils, jeweller's benches, supplier, forging minigame (client)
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

local function notice(text, color)
	local t = UI.text("Subheading", text, {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120), Size = UDim2.fromOffset(700, 30),
		TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = color or UI.Color.Ink, Parent = root,
	})
	UI.tween(t, 2.5, { TextTransparency = 1, Position = UDim2.new(0.5, 0, 0, 96) }, Enum.EasingStyle.Quad)
	Debris:AddItem(t, 2.6)
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local win = UI.panel({ Name = "Station", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(760, 560), Visible = false, Parent = root })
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
		if stats[k] and stats[k] ~= 0 then table.insert(out, ("%s %s"):format(k, tostring(stats[k]))) end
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
					if not okR then notice(msg or "Can't smelt that.", UI.Color.Danger) else notice("Smelting...") end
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
		{ "Armor", { "Helm", "Cuirass", "Gauntlets", "Greaves", "Sabatons" } }, { "Ammo", { "Arrowheads" } } },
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
			if okR then notice(("Repaired for %d gold."):format(res), UI.Color.Accent) else notice(res or "Can't repair.", UI.Color.Danger) end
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
					if okB then notice(("Bought %d %s."):format(q, comp.name)) else notice(msg or "Can't buy that.", UI.Color.Danger) end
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
local band = UI.new("Frame", { Size = UDim2.new(0.2, 0, 1, 0), BackgroundColor3 = UI.Color.Accent, BackgroundTransparency = 0.6, BorderSizePixel = 0, Parent = gField })
local needle = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = Color3.fromHex("#ff7a1a"), BorderSizePixel = 0, Parent = gField })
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
	if p.quench and t >= p.quench.t0 - 0.4 then return "quench" end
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
	gScore.TextColor3 = m == "perfect" and UI.Color.Accent or (m == "good" and UI.Color.Accent2 or UI.Color.Danger)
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

startForge = function(typeId, matId, gemId)
	local ok, info = craftRemote:InvokeServer("ForgeBegin", current.part, typeId, matId, gemId)
	if not ok then notice(info or "Can't forge that.", UI.Color.Danger) return end
	win.Visible = false
	UI.setOverlay("CraftForge", false)
	local plan = D.forgePlan(info.seed, info.hits, info.jewel)
	run = { plan = plan, t0 = os.clock(), presses = {}, hits = {}, holding = false, part = current.part, piece = current.part and workPiece(current.part) }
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
		needle.BackgroundColor3 = inside and UI.Color.AccentHi or Color3.fromHex("#ff7a1a")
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
	if kind == "OpenStation" then open(a, b)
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
put(SPS, "LocalScript", "MarketClient", [==========[-- Elysium: Ringbearers — The Trade Ledger and the merchant (client)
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

local function notice(text, color)
	local t = UI.text("Subheading", text, {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120), Size = UDim2.fromOffset(700, 30),
		TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = color or UI.Color.Ink, Parent = root,
	})
	UI.tween(t, 2.5, { TextTransparency = 1, Position = UDim2.new(0.5, 0, 0, 96) }, Enum.EasingStyle.Quad)
	Debris:AddItem(t, 2.6)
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
local win = UI.panel({ Name = "Market", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1000, 620), Visible = false, Parent = root })
UI.padding(win, 18, 22)
local title = UI.text("Title", C.Market.Name, { Size = UDim2.new(1, -140, 0, 44), Parent = win })
local goldText = UI.text("Number", "", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(0.5, 0, 0, 18), TextColor3 = UI.Color.Accent, Parent = win })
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
	UI.new("Frame", { Position = UDim2.new(0, 0, gy, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = UI.Color.Accent, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = f })
	for i, h in ipairs(hist) do
		local x = (i - 0.5) / n
		if h.v > 0 then
			UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(x, 0, 1, 0), Size = UDim2.new(0.6 / n, 0, 0.3 * h.v / maxV, 0),
				BackgroundColor3 = UI.Color.Accent2, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = f })
			UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, 0, 1 - h.p / maxP, 0), Size = UDim2.fromOffset(5, 5), Rotation = 45,
				BackgroundColor3 = UI.Color.AccentHi, BorderSizePixel = 0, Parent = f })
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
	UI.text("Small", ("Guide %s · best buy %s · best sell %s"):format(fmt(d.guide), d.bestBuy and fmt(d.bestBuy) or "—", d.bestSell and fmt(d.bestSell) or "—"),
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
			b.BackgroundColor3 = s == side and UI.Color.Accent or UI.Color.Panel2
			b.Label.TextColor3 = s == side and UI.Color.Black or UI.Color.Ink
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
			rowButton(list, { { e.name, 0.55, "Small", r and r.color or UI.Color.Ink }, { fmt(e.guide), 0.15 }, { e.bb > 0 and fmt(e.bb) or "—", 0.15 }, { e.bs > 0 and fmt(e.bs) or "—", 0.15 } },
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
		if ok and type(r) == "table" then notice(("Collected %d items and %s gold."):format(r.items, fmt(r.gold)), UI.Color.Accent) end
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
			{ string.upper(o.side), 0.07, "Label", o.side == "buy" and UI.Color.Accent2 or UI.Color.Accent },
			{ def and def.name or o.item, 0.33 }, { ("x%d @ %s"):format(o.qty, fmt(o.price)), 0.14 }, { status, 0.18, "Small", UI.Color.Muted }, { box, 0.28, "Small", UI.Color.AccentHi },
		}, nil, 38)
		if not o.pending then
			UI.button("Collect", function()
				local okC, res = call("MarketCollect", o.id)
				if okC and type(res) == "table" then notice(("Collected %d items and %s gold."):format(res.items or 0, fmt(res.gold or 0)), UI.Color.Accent)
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
					if ok then notice(("Sold for %s gold."):format(fmt(res)), UI.Color.Accent) else notice(res or "The merchant refused.", UI.Color.Danger) end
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

---------------------------------------------------------------------------
-- Patches
---------------------------------------------------------------------------
local MARK = "[ElysiumCraft]"

local function patch(script, label, edits, append)
	if not script then
		table.insert(report, label .. " missing: NOT patched")
		return false
	end
	if script.Source:find(MARK, 1, true) then
		table.insert(report, label .. " already patched")
		return true
	end
	local src = script.Source:gsub("\r\n", "\n")
	for i, e in ipairs(edits) do
		local s, f = src:find(e[1], 1, true)
		if not s then
			table.insert(report, label .. " patch " .. i .. " did not match: NOT patched")
			return false
		end
		if src:find(e[1], f + 1, true) then
			table.insert(report, label .. " patch " .. i .. " matched twice: NOT patched")
			return false
		end
		src = src:sub(1, s - 1) .. e[2] .. src:sub(f + 1)
	end
	if append then src ..= append end
	script.Source = src
	table.insert(report, "patched " .. label .. " (" .. #src .. ")")
	return true
end

-- ItemData
patch(RS:FindFirstChild("ItemData"), "ItemData", {
	{ "\nreturn {\n\tItems = Items,", [[

-- [ElysiumCraft] ores, bars, gems, components; forged ids resolve on demand
do
	local craftFolder = script.Parent:FindFirstChild("Craft")
	local data = craftFolder and craftFolder:FindFirstChild("CraftData")
	if data then
		local okE, EQ = pcall(function() return require(script.Parent:WaitForChild("EquipmentData", 10)) end)
		require(data).install(Items, okE and EQ and EQ.Items or nil)
	end
end

return {
	Items = Items,]] },
})

-- GameServer
patch(SSS:FindFirstChild("GameServer"), "GameServer", {
	{
		'local EQUIP = require(game:GetService("ServerScriptService"):WaitForChild("EquipmentService"))\n',
		'local EQUIP = require(game:GetService("ServerScriptService"):WaitForChild("EquipmentService"))\n'
			.. '-- [ElysiumCraft] skills, gold, market journal, session locks\n'
			.. 'local CRAFT = require(game:GetService("ServerScriptService"):WaitForChild("CraftService"))\n',
	},
	{
		"for i, s in ipairs(list) do out[i] = s and { id = s.id, count = s.count } or 0 end",
		"for i, s in ipairs(list) do out[i] = s and { id = s.id, count = s.count, dur = s.dur } or 0 end -- [ElysiumCraft] tool wear",
	},
	{
		"out[i] = (type(s) == \"table\" and DEF[s.id]) and { id = s.id, count = s.count } or false",
		"out[i] = (type(s) == \"table\" and DEF[s.id]) and { id = s.id, count = s.count, dur = tonumber(s.dur) } or false -- [ElysiumCraft]",
	},
	{
		"styles = c.styles, -- [ElysiumFight]\n",
		"styles = c.styles, -- [ElysiumFight]\n\t\t\t\tcraft = CRAFT.pack(c), -- [ElysiumCraft]\n",
	},
	{
		"EQUIP.unpackInto(profile.slots[i], c) -- [ElysiumEquip]\n",
		"EQUIP.unpackInto(profile.slots[i], c) -- [ElysiumEquip]\n\t\t\tCRAFT.unpackInto(profile.slots[i], c) -- [ElysiumCraft]\n",
	},
	{
		[[local function loadProfile(player)
	local entry = { data = deserialize(nil), saving = false }
	if store then
		local ok, raw = pcall(function() return store:GetAsync(key(player)) end)
		if ok then
			entry.data = deserialize(raw)
			entry.saving = true
		else
			warn("GameServer: could not load " .. player.Name .. ": " .. tostring(raw))
		end
	end
	return entry
end

local function saveProfile(player)
	local entry = profiles[player]
	if not (entry and entry.saving and store) then return end
	local data = serialize(entry.data)
	local ok, err = pcall(function()
		store:UpdateAsync(key(player), function() return data end)
	end)
	if not ok then warn("GameServer: could not save " .. player.Name .. ": " .. tostring(err)) end
end]],
		[[-- [ElysiumCraft] session-locked saves: one server owns a save at a time (a
-- second server waits, or the player is told to rejoin), saves for one player
-- never overlap or land out of order, and a server that lost its lock stops
-- writing. With the market journal this keeps items and gold from doubling.
local function loadProfile(player)
	local entry = { data = deserialize(nil), saving = false }
	if store then
		local ok, raw = CRAFT.lockedLoad(store, key(player))
		if ok then
			entry.data = deserialize(raw)
			entry.saving = true
		else
			warn("GameServer: could not load " .. player.Name .. ": " .. tostring(raw))
			entry.blocked = tostring(raw)
		end
	end
	return entry
end

-- returns true when the save is on disk (or this server runs without saving)
local function saveProfile(player, release)
	local entry = profiles[player]
	if not entry then return false end
	if not store then return true end
	if not entry.saving then return false end
	while entry.busy do task.wait(0.05) end
	if not entry.saving then return false end
	entry.busy = true
	local data = serialize(entry.data) -- taken after the queue: the newest state wins
	local ok, lost = CRAFT.lockedSave(store, key(player), data, release)
	entry.busy = false
	if release and ok then entry.saving = false end
	if lost then
		entry.saving = false
		warn("GameServer: " .. player.Name .. "'s save was taken by another server")
		if player.Parent then player:Kick("Your save was opened on another server. Rejoin to continue.") end
	end
	return ok
end]],
	},
	{
		"\tentry.slot = slot\n",
		"\tentry.slot = slot\n\tCRAFT.onPlay(player, c) -- [ElysiumCraft] gold, skills, unfinished market steps\n",
	},
	{
		"if s and math.random() < ITEMS.DeathLoss.Chance then",
		"if s and not s.dur and math.random() < ITEMS.DeathLoss.Chance then -- [ElysiumCraft] worn tools are not dropped",
	},
	{
		"\tprofiles[player] = loadProfile(player)\n",
		"\tprofiles[player] = loadProfile(player)\n"
			.. "\tif profiles[player].blocked then player:Kick(profiles[player].blocked) return end -- [ElysiumCraft]\n",
	},
	{
		"Players.PlayerRemoving:Connect(function(player)\n\tsaveProfile(player)\n",
		"Players.PlayerRemoving:Connect(function(player)\n\tsaveProfile(player, true) -- [ElysiumCraft] and release the lock\n",
	},
	{
		"game:BindToClose(function()\n\tfor _, p in ipairs(Players:GetPlayers()) do saveProfile(p) end\nend)",
		[[game:BindToClose(function()
	-- [ElysiumCraft] everyone at once, releasing the locks, within the shutdown window
	local left = 0
	for _, p in ipairs(Players:GetPlayers()) do
		left += 1
		task.spawn(function()
			pcall(saveProfile, p, true)
			left -= 1
		end)
	end
	local t0 = os.clock()
	while left > 0 and os.clock() - t0 < 25 do task.wait(0.1) end
end)]],
	},
}, [[

-- [ElysiumCraft] hand the crafting core the profile functions
CRAFT.init({ current = current, sync = sync, notify = notify, addItem = addItem, save = saveProfile })
]])

-- CharacterLayers
-- WaterSystem: no wading shelf underground (it read caves under high ground as
-- open sea and pushed players up out of them)
patch(RS:FindFirstChild("WaterSystem"), "WaterSystem", {
	{
		"\tlocal p = root.Position\n\tlocal S = Q.Spacing\n",
		"\tlocal p = root.Position\n\tif plr:GetAttribute(\"InCave\") or p.Y < CFG.SeaLevel - 60 then -- [ElysiumCraft] underground: no sea here\n\t\tif shelf then\n\t\t\tshelf.Parent = nil\n\t\tend\n\t\treturn\n\tend\n\tlocal S = Q.Spacing\n",
	},
})

-- WeatherFX: no rain inside caves (drops spawned in the rock above and fell through)
patch(RS:FindFirstChild("WeatherFX"), "WeatherFX", {
	{
		"local function step(dt)\n\tlocal w = WeatherData.current()\n",
		"local function step(dt)\n\tlocal w = WeatherData.current()\n\tlocal lp = Players.LocalPlayer\n\tif lp and lp:GetAttribute(\"InCave\") then -- [ElysiumCraft] no weather underground\n\t\tw = table.clone(w)\n\t\tw.Rain = 0\n\tend\n",
	},
})

patch(RS:FindFirstChild("CharacterLayers"), "CharacterLayers", {
	{
		"\tif o and w and w > 0.001 then\n\t\tcf = cf:Lerp(ANIM.toJoint(joint, o), math.min(w, 1))\n\tend\n",
		[[	if o and w and w > 0.001 then
		cf = cf:Lerp(ANIM.toJoint(joint, o), math.min(w, 1))
	end
	-- [ElysiumCraft] mining / smithing pose (CraftAnim): s.craft[key] = {x, y, z}, s.craftW = weight
	local cp = s.craft and s.craft[key]
	local cw = s.craftW
	if cp and cw and cw > 0.001 then
		cf = cf:Lerp(ANIM.toJoint(joint, cp), math.min(cw, 1))
	end
]],
	},
})

-- ElysiumUI icons
patch(RS:FindFirstChild("ElysiumUI"), "ElysiumUI", {
	{
		'\telseif shape == "loaf" then\n',
		[[	elseif shape == "ore" then -- [ElysiumCraft] crafting icons
		part(Vector2.new(0.5, 0.57), Vector2.new(0.52, 0.38), UI.Color.Muted, 12, 6)
		part(Vector2.new(0.43, 0.48), Vector2.new(0.3, 0.3), UI.Color.Muted, -20, 4)
		for _, p in ipairs({ { 0.4, 0.5 }, { 0.56, 0.6 }, { 0.62, 0.47 }, { 0.47, 0.64 } }) do
			local f = part(Vector2.new(p[1], p[2]), Vector2.new(0.09, 0.09), c, 45)
			UI.new("UIAspectRatioConstraint", { Parent = f })
		end
	elseif shape == "bar" then
		part(Vector2.new(0.5, 0.6), Vector2.new(0.64, 0.22), c, 0, 3)
		part(Vector2.new(0.5, 0.46), Vector2.new(0.5, 0.1), c:Lerp(Color3.new(1, 1, 1), 0.3), 0, 2)
	elseif shape == "gem" then
		local g = part(Vector2.new(0.5, 0.52), Vector2.new(0.36, 0.36), c, 45, def.rough and 6 or nil)
		UI.new("UIAspectRatioConstraint", { Parent = g })
		if not def.rough then UI.stroke(g, c:Lerp(Color3.new(1, 1, 1), 0.5), 1) end
		local shine = part(Vector2.new(0.45, 0.45), Vector2.new(0.08, 0.08), Color3.new(1, 1, 1), 45)
		shine.BackgroundTransparency = 0.4
	elseif shape == "strap" then
		part(Vector2.new(0.5, 0.5), Vector2.new(0.7, 0.12), c, -35, 3)
		part(Vector2.new(0.36, 0.6), Vector2.new(0.12, 0.12), UI.Color.Accent, -35, 2)
	elseif shape == "pick" or shape == "hammer" or shape == "hatchet" or shape == "mace" then
		part(Vector2.new(0.5, 0.56), Vector2.new(0.07, 0.62), UI.Color.Muted, 35, 2)
		if shape == "pick" then
			part(Vector2.new(0.68, 0.31), Vector2.new(0.58, 0.08), c, 35, 3)
		elseif shape == "hammer" then
			part(Vector2.new(0.68, 0.31), Vector2.new(0.32, 0.16), c, 35, 2)
		elseif shape == "hatchet" then
			part(Vector2.new(0.74, 0.37), Vector2.new(0.24, 0.2), c, 35, 4)
		else
			local h = part(Vector2.new(0.68, 0.31), Vector2.new(0.24, 0.24), c, 0, 99)
			UI.new("UIAspectRatioConstraint", { Parent = h })
		end
	elseif shape == "arrowheads" then
		for i = 0, 2 do
			local f = part(Vector2.new(0.3 + i * 0.2, 0.5 + (i == 1 and -0.08 or 0.04)), Vector2.new(0.14, 0.14), c, 45)
			UI.new("UIAspectRatioConstraint", { Parent = f })
		end
	elseif shape == "loaf" then
]],
	},
})

return table.concat(report, "\n")

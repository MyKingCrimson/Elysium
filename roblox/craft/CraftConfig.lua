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
--   xp         mining xp per ore, fitted to the progression bands (31 Dec, juice/XP-RATES.md)
--   pick       pickaxe tier needed (see Mining.Pickaxes)
--   magic      needs a magic-enhanced tool
--   respawn    seconds before a depleted vein regrows for that player (proposed)
--   hp         active vein hit points (proposed)
--   value      guide price of one ore (gold) (proposed)
--   color      vein crystal colour; glint = glow strength
C.Ores = {
	Coal = { name = "Coal", lvl = 1, xp = 4, pick = 1, respawn = 18, hp = 40, value = 6, color = "#2b2a2a", glint = 0.15, rarity = "common" },
	Copper = { name = "Copper Ore", lvl = 1, xp = 5, pick = 1, respawn = 18, hp = 40, value = 5, color = "#c2733b", glint = 0.3, rarity = "common" },
	Iron = { name = "Iron Ore", lvl = 10, xp = 6, pick = 1, respawn = 25, hp = 55, value = 12, color = "#8d6e5f", glint = 0.25, rarity = "common" },
	Lead = { name = "Lead Ore", lvl = 15, xp = 7, pick = 2, respawn = 28, hp = 60, value = 14, color = "#6f7480", glint = 0.25, rarity = "common" },
	Silver = { name = "Silver Ore", lvl = 20, xp = 10, pick = 2, respawn = 35, hp = 65, value = 30, color = "#d9dde2", glint = 0.6, rarity = "uncommon" },
	ColdIron = { name = "Cold Iron Ore", lvl = 35, xp = 15, pick = 3, respawn = 50, hp = 85, value = 60, color = "#5f7a8a", glint = 0.45, rarity = "uncommon" },
	Gold = { name = "Gold Ore", lvl = 40, xp = 18, pick = 3, respawn = 60, hp = 80, value = 95, color = "#e3b23c", glint = 0.8, rarity = "uncommon" },
	Amethyst = { name = "Rough Amethyst", lvl = 45, xp = 22, pick = 3, respawn = 70, hp = 90, value = 120, color = "#8e5ac8", glint = 0.9, rarity = "rare", gem = true },
	Sapphire = { name = "Rough Sapphire", lvl = 50, xp = 25, pick = 3, respawn = 75, hp = 95, value = 155, color = "#2f5fd0", glint = 0.9, rarity = "rare", gem = true },
	Obsidian = { name = "Obsidian", lvl = 50, xp = 26, pick = 3, respawn = 75, hp = 80, value = 175, color = "#151018", glint = 0.5, rarity = "rare" },
	Emerald = { name = "Rough Emerald", lvl = 55, xp = 35, pick = 4, respawn = 80, hp = 105, value = 195, color = "#2fae62", glint = 0.9, rarity = "rare", gem = true },
	Ruby = { name = "Rough Ruby", lvl = 60, xp = 41, pick = 4, respawn = 85, hp = 115, value = 245, color = "#c8223a", glint = 0.95, rarity = "rare", gem = true },
	Platinum = { name = "Platinum Ore", lvl = 65, xp = 59, pick = 4, respawn = 95, hp = 120, value = 330, color = "#cfd6d9", glint = 0.85, rarity = "legendary" },
	Diamond = { name = "Rough Diamond", lvl = 70, xp = 78, pick = 5, respawn = 100, hp = 135, value = 380, color = "#e8fbff", glint = 1, rarity = "legendary", gem = true },
	Mithral = { name = "Mithral Ore", lvl = 75, xp = 96, pick = 5, respawn = 110, hp = 140, value = 540, color = "#9fd3e6", glint = 1, rarity = "legendary" },
	Adamante = { name = "Adamante Ore", lvl = 85, xp = 131, pick = 5, respawn = 130, hp = 190, value = 820, color = "#3f6b4f", glint = 0.8, rarity = "legendary" },
	GlacialObsidian = { name = "Glacial Obsidian", lvl = 95, xp = 175, pick = 7, magic = true, respawn = 160, hp = 230, value = 1450, color = "#b8e6ff", glint = 1, rarity = "unique" },
}
C.OreOrder = { "Coal", "Copper", "Iron", "Lead", "Silver", "ColdIron", "Gold", "Amethyst", "Sapphire", "Obsidian",
	"Emerald", "Ruby", "Platinum", "Diamond", "Mithral", "Adamante", "GlacialObsidian" }

-- Every metal that can be forged into armour: each has its own smithing look in three cuts
-- (Strength plate, Dexterity, Arcane; models in roblox/models/items/armour_forged.py and armour_styles.py).
local ARMOUR_METALS = { "Copper", "Iron", "Silver", "Steel", "ColdIron", "Gold", "Obsidian", "CrimsonSteel", "Platinum", "Mithral", "Adamantine" }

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
		SpeedPerPower = 0.03, -- interval / (1 + SpeedPerPower * (power - 1))
		BaseChance = 0.32, PerLevel = 0.008, PerPowerOver = 0.05, MinChance = 0.06, MaxChance = 0.85,
		Yield = { 3, 5 }, -- ores before the vein crumbles (per player)
		XPRatio = 1.0, -- xp per ore vs active (proposed)
		RespawnMult = 1.6, -- static veins regrow this much slower: with the slower swing this lands static at 30-45% of active xp/hour (31 Dec, juice/XP-RATES.md)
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
		SpotFacing = 0.35, -- spots only on the rock's side facing you (dot with the direction to you)
		SpotMinHeight = 0.35, -- and no lower than this share of half the rock's height below its middle
		SpotPickSlack = 1.6, -- client: a click whose ray passes within this many spot radii of the spot aims at it
		Tolerance = 0.35, -- studs of slack on the spot hit test (lag)
		LagWindow = 0.35, -- s: a hit counts if it matches the spot anywhere in the last LagWindow
		Yield = { 3, 5 }, BonusRolls = 3, BonusChance = 0.3, -- extra rolls on break
		GemChance = 0.05, -- per bonus roll: an embedded gem from the cave's gem table
		DurPerClick = 0.25,
		IdleReset = 6, -- s without a strike: the minigame ends
		-- [MiningJuice] how the minigame feels and pays (all proposed)
		Juice = {
			RingPeriod = 1.1, -- s: a ring closes on the soft spot this often
			Perfect = 0.12, -- s either side of the close that counts as PERFECT (judged by the server)
			LagJitter = 0.08, -- s: how far a strike's own time may stray from the player's usual delay
			PerfectMult = 1.6, PerfectCombo = 2, -- a perfect hits this much harder and adds this much combo
			CritBase = 0.04, CritPerLevel = 0.0015, CritMax = 0.2, CritMult = 2, CritPerHeat = 0.02, -- crit chance = base + level x per (at most max), + per heat step
			-- heat: from this combo on. ore = extra ore when the vein breaks, xp = mining xp multiplier (kept at 1: the
			-- progression bands, 31 Dec), gem = one sure roll on the cave's gem table. color = an ElysiumTheme token.
			-- Heat also raises the crit chance (CritPerHeat) and carries to your next vein, one step cooler (CarrySeconds).
			Heat = {
				{ combo = 0, name = "Cold", ore = 0, xp = 1, gem = false, color = "Ink" },
				{ combo = 3, name = "Warm", ore = 0, xp = 1, gem = false, color = "Alarm" },
				{ combo = 6, name = "Hot", ore = 1, xp = 1, gem = false, color = "Wine" },
				{ combo = 10, name = "Blazing", ore = 2, xp = 1, gem = true, color = "Tide" },
			},
			CarrySeconds = 12, -- start the next vein within this long of breaking one and its heat carries over, one step cooler
			PerfectsPerOre = 4, -- every this many perfects on one vein: one more ore
			FinishOre = 1, -- the blow that breaks the vein was perfect: one more ore
			-- client only
			-- the camera while you strike: "framed" settles over your shoulder onto the vein (look round it up to Yaw/Pitch degrees,
			-- it drifts back Return seconds after you let go); "free" leaves the usual camera alone
			Camera = { Mode = "framed", Back = 7.5, Up = 3.4, Side = 2.2, LookUp = 0.6, Yaw = 40, Pitch = 18, Return = 1.2, Ease = 0.35 },
			Far = 120, -- studs: no popups, sparks or beams farther from the camera
			RingFrom = 2.6, RingTarget = 1, -- the closing ring's size, as a share of the soft spot's gui
			SpotLight = 7, -- studs (master prompt: at most 8)
			PerfectColor = "Verdigris", CritColor = "Masterwork", LevelColor = "Verdigris", MythicColor = "Ink", -- never gold
			KickHit = 0.4, KickPerfect = 0.9, KickCrit = 1.6, FovPerfect = 1.2, FovCrit = 2.5, KickSettle = 14, -- degrees
			TickSeconds = 0.045, LineSeconds = 0.12, TallyHold = 2.4, TotalForMaxKick = 10,
			BeamSeconds = 6, BeamHeight = { fine = 9, superior = 13, masterwork = 18, mythic = 26 },
			Sounds = { -- stand-ins from Roblox's built-in sounds until real ones are made
				Perfect = "rbxasset://sounds/electronicpingshort.wav",
				Crit = "rbxasset://sounds/impact_explosion_03.mp3",
				Heat = "rbxasset://sounds/swoosh.wav",
				Tick = "rbxasset://sounds/clickfast.wav",
				Total = "rbxasset://sounds/impact_explosion_03.mp3",
				Rare = "rbxasset://sounds/victory.wav",
				Level = "rbxasset://sounds/victory.wav",
			},
		},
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
	{ id = "BelethWest", name = "Western Beleth", kind = "ridge", anchor = "Dalbry", offset = { -250, 0, 0 }, radius = 200, count = 4, live = true,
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
		Lead = { inputs = { Ore_Lead = 1 }, lvl = 10, xp = 8 },
		Iron = { inputs = { Ore_Iron = 1 }, lvl = 10, xp = 9, residue = true },
		Silver = { inputs = { Ore_Silver = 1 }, lvl = 20, xp = 11 },
		ColdIron = { inputs = { Ore_ColdIron = 1 }, lvl = 35, xp = 21 },
		Gold = { inputs = { Ore_Gold = 1 }, lvl = 40, xp = 26 },
		Platinum = { inputs = { Ore_Platinum = 1 }, lvl = 65, xp = 106 },
		Mithral = { inputs = { Ore_Mithral = 1 }, lvl = 75, xp = 143 },
		Adamante = { inputs = { Ore_Adamante = 1 }, lvl = 85, xp = 175 },
		-- alloys
		Steel = { inputs = { Bar_Iron = 1, Ore_Coal = 2 }, lvl = 25, xp = 16 },
		Electrum = { inputs = { Bar_Silver = 1, Bar_Gold = 1 }, lvl = 42, xp = 31 },
		CrimsonSteel = { inputs = { Bar_Steel = 1, IronResidue = 2 }, lvl = 55, xp = 53, station = "CrimsonForge" },
		Adamantine = { inputs = { Bar_Adamante = 1, Bar_Silver = 1, Bar_Electrum = 1 }, lvl = 88, xp = 188, station = "GreatFurnace" },
		GlacialObsidian = { inputs = { Ore_GlacialObsidian = 2 }, lvl = 95, xp = 260, station = "MagicalFire", disabled = true,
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
			metals = ARMOUR_METALS, base = { Armor = 6, Poise = 3, Weight = 3 } },
		Cuirass = { name = "Cuirass", station = "Anvil", bars = 5, comps = { LeatherStrap = 2 }, lvl = 8, hits = 10, kind = "armor", slot = "Chest",
			metals = ARMOUR_METALS, base = { Armor = 16, Poise = 9, Weight = 12, Slow = 1 } },
		Gauntlets = { name = "Gauntlets", station = "Anvil", bars = 2, comps = { ClothWrap = 1 }, lvl = 2, hits = 5, kind = "armor", slot = "Gloves",
			metals = ARMOUR_METALS, base = { Armor = 4, Poise = 2, Weight = 2 } },
		Greaves = { name = "Greaves", station = "Anvil", bars = 3, comps = { LeatherStrap = 1 }, lvl = 5, hits = 7, kind = "armor", slot = "Pants",
			metals = ARMOUR_METALS, base = { Armor = 8, Poise = 5, Weight = 7, Slow = 0.5 } },
		Sabatons = { name = "Sabatons", station = "Anvil", bars = 2, comps = { LeatherStrap = 1 }, lvl = 2, hits = 5, kind = "armor", slot = "Boots",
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

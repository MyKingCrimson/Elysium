-- Elysium: Ringbearers — crafting framework numbers (shared)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "RecipeConfig".
--
-- The shared crafting framework (recipe book, discovery, single craft, bulk
-- craft, grades) reads every number from here and from CraftConfig. Values
-- marked (proposed) are defaults; values marked (confirmed) are design rules.
-- Smithing recipes are generated from CraftConfig.Smithing (bars, alloys,
-- forged types x metals, cut gems); Crafting recipes are listed below.
-- Anything the world database does not say is marked OPEN and listed in
-- craft\CRAFTING-FRAMEWORK-REPORT.md.

local R = {}

---------------------------------------------------------------------------
-- Skills that use the framework, in recipe-book tab order
---------------------------------------------------------------------------
R.Skills = { "Crafting", "Smithing" }
R.Minigame = { Crafting = "rhythm", Smithing = "forge" } -- Smithing: the existing heat/hammer/quench minigame

-- Which station kinds open which skill's recipe book
R.StationSkill = {
	Workbench = "Crafting",
	Furnace = "Smithing", GreatFurnace = "Smithing", CrimsonForge = "Smithing",
	Anvil = "Smithing", Jeweller = "Smithing",
}

---------------------------------------------------------------------------
-- Difficulty (all skills' minigames)
--   The minigame grows with the player's skill (a learning curve): a new
--   crafter gets slow, steady, roomy runs; a master gets fast, dense ones with
--   sliders and spinners. Rarer recipes and materials add a little on top.
--   difficulty = 1 + SkillSpan x (skill / SkillCap) ^ SkillCurve
--              + (rarity - 1) x RarityWeight + material tier x TierWeight, clamped
--   Grades still reward skill (CraftData.gradeFor), so a harder run at a high
--   level is the price of better odds, not a penalty.
-- RecipeDifficulty (the old recipe-only rating) still sets each recipe's own
-- base craft time, so bulk times do not change with this curve.
---------------------------------------------------------------------------
R.Difficulty = {
	Rarity = { common = 1, uncommon = 2, rare = 3, legendary = 4, unique = 5 }, -- recipe rarity points (proposed)
	-- material tier = highest rarity among the inputs: common 0 ... unique 4 (proposed)
	MaterialTier = { common = 0, uncommon = 1, rare = 2, legendary = 3, unique = 4 },
	LevelStep = 10, -- recipe rating only: every 10 levels over the requirement lowers it by 1
	-- the skill curve (proposed)
	SkillCap = 90, -- skill level where the curve tops out
	SkillSpan = 7, -- difficulty the skill adds from level 1 to SkillCap
	SkillCurve = 0.9, -- < 1: the early levels climb a little faster
	RarityWeight = 0.4, TierWeight = 0.25, -- what a rarer recipe / material adds
	Min = 1, Max = 10,
}

---------------------------------------------------------------------------
-- Crafting rhythm minigame (inspired by rhythm-circle games; mechanics only)
-- Every value is given at difficulty 1 (Easy) and 10 (Hard) and lerped.
---------------------------------------------------------------------------
R.Rhythm = {
	Bpm = { 84, 150 }, -- tempo (proposed)
	Seconds = { 12, 28 }, -- run length; never outside MinSeconds..MaxSeconds (confirmed: 10-30 s)
	MinSeconds = 10, MaxSeconds = 30,
	LeadIn = 0.8, -- s of quiet before the count-in starts (counts in the length)
	CountIn = 4, -- beats counted out loud (3, 2, 1, go) before the first note
	HowToRuns = 3, -- the how-to card shows on a player's first runs each session
	HowToSeconds = 12, -- it starts by itself after this (keep well under MaxLate)
	Density = { 0.8, 1.35 }, -- notes per beat (proposed); notes fall on the beat, half beats only from HalfBeatsFrom
	HalfBeatsFrom = 4, -- difficulty where off-beat (half beat) notes start
	Approach = { 1.5, 0.7 }, -- s the approach ring takes to close (proposed)
	-- timing windows (+- seconds) (proposed). Wider than rhythm-game norms at the easy end, so a beginner passes comfortably.
	Perfect = { 0.08, 0.04 },
	Great = { 0.15, 0.08 },
	Good = { 0.24, 0.13 },
	Radius = { 0.1, 0.068 }, -- hit circle radius as a share of the field height (proposed)
	HitSlack = 1.3, -- a click counts within radius x this (touch and lag slack)
	Spacing = { 0.3, 0.36 }, -- distance per beat between consecutive notes (field heights): longer gap, longer jump
	MinSeparation = 2.4, -- notes on screen together stay at least radius x this apart (never overlap)
	MaxJump = 0.45, -- longest jump between two notes (field heights)
	-- sliders and spinners unlock at higher difficulty only (confirmed)
	SliderFrom = 5, SliderShare = { 0.15, 0.3 }, -- share of notes that are sliders at SliderFrom .. 10
	SliderBeats = { 1, 2 }, -- slider length in beats
	SliderLength = { 0.18, 0.32 }, -- slider path length (field heights)
	FollowRadius = 2.4, -- follow the ball within radius x this
	FollowGreat = 0.9, FollowGood = 0.6, -- share of the slide followed: keep the head grade / drop one grade / miss
	SpinnerFrom = 7, Spinners = { 1, 2 }, -- spinners per run at SpinnerFrom .. 10
	SpinnerBeats = { 4, 6 },
	SpinRate = { 1.2, 1.9 }, -- rotations per second needed for a clear spin
	MaxSpinRate = 9, -- rotations per second no human hand makes: faster samples are impossible
	-- judgement points (proposed)
	Points = { Perfect = 300, Great = 200, Good = 100, Miss = 0 },
	-- score for the grade (0-100) = accuracy ^ AccuracyCurve x AccuracyWeight + (max combo / notes) x ComboWeight (proposed)
	-- the curve keeps Mythic for near-perfect runs: 90% accuracy scores about 70 (Fine), 99% about 97
	AccuracyWeight = 90, ComboWeight = 10, AccuracyCurve = 3,
	Milestones = { 10, 25, 50 }, -- combo flourishes
	-- anti-cheat
	Slack = 0.6, -- s: the run may be reported this much earlier than its length (clock drift)
	MaxLate = 20, -- s past its length before a run goes stale
	MinClickGap = 0.025, -- s: clicks closer than this are impossible (dropped)
	MaxClicksPerNote = 3, -- more input than this x notes is spam: the run is spoiled
	RoboticWindow = 0.004, -- s: every judged click this close to its note is machine input
	RoboticCap = 85, -- score cap for machine-perfect input
	MaxSamples = 1600, -- slider / spinner samples per run
}

-- The item assembles on screen as notes are hit; each hit adds a step.
-- Step verbs per recipe category (proposed).
R.AssemblySteps = {
	Bandages = { "Fold", "Wrap", "Bind" },
	Clothing = { "Cut", "Stitch", "Hem", "Stitch" },
	Leather = { "Cut", "Punch", "Stitch", "Fit" },
	Bags = { "Cut", "Stitch", "Fit", "Buckle" },
	Charms = { "Carve", "Wrap", "Fit" },
	default = { "Shape", "Fit", "Finish" },
}

---------------------------------------------------------------------------
-- Single craft
---------------------------------------------------------------------------
R.Single = {
	XPScore = false, -- (proposed) single-craft xp is the recipe's full xp whatever the score
	TimeoutSlack = 15, -- s past the minigame length before a reserved craft is refunded
	RefundRejected = true, -- (proposed) a run the server rejects refunds the materials instead of eating them
}

---------------------------------------------------------------------------
-- Bulk craft (passive, online only; Crafting and Smithing)
---------------------------------------------------------------------------
-- Bulk-only recipes (owner, Dec 13): materials and other stackable items (bars, alloys, cut gems,
-- arrowheads, bandages, components...) have no single craft and no minigame. They are made only
-- through the bulk queue, at full XP. Only equipment (weapons, armor, tools, rings, jewellery,
-- implants, bags, clothing: anything that does not stack) gets the minigame.
R.BulkOnly = {
	Rule = "stackable", -- a recipe whose output item stacks (stack > 1) is bulk-only
	XPShare = 1.0, -- bulk-only recipes give their full xp per item (the 75% bulk share is for minigame recipes)
	Force = {}, -- [recipeId] = true: bulk-only even if the output doesn't stack
	Minigame = {}, -- [recipeId] = true: keep the minigame even if the output stacks
}

R.Bulk = {
	XPShare = 0.75, -- bulk xp = 75% of single-craft xp (proposed)
	-- time per item = the recipe's baseCraftTime (about one single-craft minigame) (proposed)
	MaxQuantity = 500, -- one queue (proposed)
	-- grade odds at the recipe's level: a bell curve whose bins give these shares (proposed)
	Odds = { Poor = 0.10, Common = 0.35, Fine = 0.35, Superior = 0.17, Masterwork = 0.03, Mythic = 0 },
	-- the curve's centre moves up by ShiftPerLevel standard deviations per level over the recipe
	-- level, at most ShiftMax (proposed). Mythic stays 0% in bulk at every level (confirmed).
	ShiftPerLevel = 0.02, ShiftMax = 0.6,
	RefundInProgressOnCancel = true, -- (proposed) cancel also refunds the item being made
	RefundInProgressOnAfk = true, -- (proposed)
	CollectionBox = true, -- finished items go to the station's collection box when the pack is full (proposed)
	-- AFK cutoff (confirmed; Roblox kicks idle players at 20 min)
	HeartbeatSeconds = 15, -- client reports its last input this often
	AFK_WARN = 16 * 60, -- warning toast + sound (confirmed)
	AFK_CUTOFF = 18 * 60, -- queue stops, everything saved (confirmed)
	ProgressEvery = 0.5, -- s between progress pushes to the client
}

---------------------------------------------------------------------------
-- Recipe unlocks
---------------------------------------------------------------------------
R.Unlock = {
	ScrollConsumed = true, -- reading a recipe scroll uses it up (proposed)
	ToastSound = "rbxasset://sounds/electronicpingshort.wav",
}

-- Smithing recipes everyone knows from the start (proposed): enough to begin with copper.
R.SmithingStarter = {
	"Smithing:Bar_Copper", "Smithing:Pickaxe_Copper", "Smithing:Hammer_Copper", "Smithing:Dagger_Copper",
}
-- Smithing recipes that do NOT unlock by finding their material (proposed)
R.SmithingSpecial = {
	["Smithing:Bar_CrimsonSteel"] = { { type = "npc", npc = "CrimsonForgemaster" } },
	["Smithing:Bar_Adamantine"] = { { type = "scroll", item = "Scroll_AdamantineTreatise" } },
}

---------------------------------------------------------------------------
-- Crafting recipes (proposed placeholders built from items the game already has;
-- materials are the placeholder components until leatherworking, tailoring and
-- woodcutting exist). Output items are graded: "<item>@<Grade>".
--   station: Workbench. levelReq, xp, outputQty, category, unlockSources.
---------------------------------------------------------------------------
R.Crafting = {
	{ output = "Bandage", qty = 3, level = 1, xp = 12, category = "Bandages",
		materials = { { "Comp_ClothWrap", 2 } }, unlock = { { type = "starter" } } },
	{ output = "LeatherBelt", level = 5, xp = 26, category = "Leather",
		materials = { { "Comp_LeatherStrap", 2 } }, unlock = { { type = "component", item = "Comp_LeatherStrap" } } },
	{ output = "WayfarerHood", level = 8, xp = 34, category = "Clothing",
		materials = { { "Comp_ClothWrap", 3 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "WayfarerGloves", level = 10, xp = 38, category = "Leather",
		materials = { { "Comp_LeatherStrap", 2 }, { "Comp_ClothWrap", 1 } }, unlock = { { type = "component", item = "Comp_LeatherStrap" } } },
	{ output = "WayfarerBoots", level = 12, xp = 44, category = "Leather",
		materials = { { "Comp_LeatherStrap", 3 } }, unlock = { { type = "component", item = "Comp_LeatherStrap" } } },
	{ output = "WayfarerTrousers", level = 14, xp = 50, category = "Clothing",
		materials = { { "Comp_ClothWrap", 5 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "WayfarerJerkin", level = 18, xp = 64, category = "Leather",
		materials = { { "Comp_LeatherStrap", 4 }, { "Comp_ClothWrap", 4 } }, unlock = { { type = "quest", quest = "WayfarerKit" } } },
	{ output = "Satchel", level = 20, xp = 70, category = "Bags",
		materials = { { "Comp_LeatherStrap", 4 }, { "Comp_ClothWrap", 2 } }, unlock = { { type = "scroll", item = "Scroll_SatchelPattern" } } },
	{ output = "TravelCloak", level = 22, xp = 76, category = "Clothing",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "HuntersCharm", level = 45, xp = 150, category = "Charms",
		materials = { { "Comp_LeatherStrap", 1 }, { "Gem_Amethyst", 1 } }, unlock = { { type = "component", item = "Gem_Amethyst" } } },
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
	{ output = "LinenShirt", level = 3, xp = 20, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
	{ output = "Gambeson", level = 30, xp = 104, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 2 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "WoolTunic", level = 7, xp = 34, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
	{ output = "PilgrimWrap", level = 16, xp = 64, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "LeatherJack", level = 23, xp = 88, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "MailShirt", level = 48, xp = 173, category = "Underarmour",
		materials = { { "Bar_Iron", 4 }, { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "ArmingDoublet", level = 18, xp = 71, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "Wardweave", level = 55, xp = 197, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "FighterWraps", level = 20, xp = 78, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "DeckhandStripes", level = 9, xp = 41, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
	{ output = "Brocade", level = 48, xp = 173, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "Shroud", level = 55, xp = 197, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "ScaleVest", level = 71, xp = 251, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 12 }, { "Comp_ClothWrap", 6 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "FurTunic", level = 22, xp = 85, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "MailHauberk", level = 35, xp = 129, category = "Underarmour",
		materials = { { "Bar_Iron", 4 }, { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "Brigandine", level = 35, xp = 129, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 8 }, { "Comp_ClothWrap", 4 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "PlateHarness", level = 79, xp = 279, category = "Underarmour",
		materials = { { "Bar_Steel", 6 }, { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 6 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "LamellarCorselet", level = 46, xp = 166, category = "Underarmour",
		materials = { { "Bar_Iron", 4 }, { "Comp_ClothWrap", 4 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "SplintedGambeson", level = 27, xp = 102, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "ViaticCoat", level = 20, xp = 78, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "InquisitorCassock", level = 34, xp = 126, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "VigilShirt", level = 21, xp = 81, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "ShudderingCoat", level = 47, xp = 170, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "WailRags", level = 48, xp = 173, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "SangiovessaDoublet", level = 61, xp = 217, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "SyrahvorraJack", level = 42, xp = 153, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 8 }, { "Comp_ClothWrap", 4 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "BelethHides", level = 26, xp = 98, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "AesirWeave", level = 47, xp = 170, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "GuildLivery", level = 6, xp = 30, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
	{ output = "GreenGuildSmock", level = 4, xp = 24, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
	{ output = "SwampbornWrap", level = 7, xp = 34, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
	{ output = "ShipwrightRig", level = 32, xp = 119, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "StormwallOilskin", level = 24, xp = 92, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "AshMournerShift", level = 62, xp = 221, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "ShamanBindings", level = 58, xp = 207, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "RebelCoat", level = 27, xp = 102, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "ValleyVestment", level = 82, xp = 289, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 12 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "Tidecloth", level = 54, xp = 194, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "Emberwrap", level = 39, xp = 143, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "AglioneroDoublet", level = 54, xp = 194, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "BarolerisCoat", level = 60, xp = 214, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "AmarantisRobe", level = 54, xp = 194, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "BrunelciaVest", level = 39, xp = 143, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "MontefalcorTunic", level = 24, xp = 92, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "NebbiarnoHabit", level = 53, xp = 190, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "MalbecariSilks", level = 60, xp = 214, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "TempranissioCoat", level = 34, xp = 126, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 8 }, { "Comp_ClothWrap", 4 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "LevitharCoat", level = 40, xp = 146, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 8 }, { "Comp_ClothWrap", 4 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "NoNameWaistcoat", level = 21, xp = 81, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 6 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
	{ output = "CaptainsCoat", level = 41, xp = 149, category = "Underarmour",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 1 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "NaturalistCoat", level = 21, xp = 81, category = "Underarmour",
		materials = { { "Comp_LeatherStrap", 6 }, { "Comp_ClothWrap", 3 } }, unlock = { { type = "component", item = "Comp_ClothWrap" } } },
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
}
R.CraftingCategoryOrder = { "Bandages", "Underarmour", "Armour", "Clothing", "Leather", "Bags", "Charms" }
R.SmithingCategoryOrder = { "Bars & alloys", "Tools", "Weapons", "Armor", "Ammo", "Rings", "Amulets", "Cut gems" }

-- How graded crafted items scale with grade (uses the smithing grade multipliers):
-- numeric stats, a consumable's heal and a bag's capacity are multiplied.
R.GradedScales = { "heal", "capacity" }

---------------------------------------------------------------------------
-- Recipe scrolls: tradeable items sold on the market (confirmed), consumed on use (proposed).
-- OPEN: where scrolls drop or who sells them (for now: admin menu and the market).
---------------------------------------------------------------------------
R.Scrolls = {
	Scroll_SatchelPattern = { name = "Pattern: Traveler's Satchel", teaches = { "Crafting:Satchel" }, value = 120, rarity = "uncommon",
		desc = "A cut pattern on oiled paper, every seam marked. Reading it teaches the satchel." },
	Scroll_AdamantineTreatise = { name = "Treatise on Adamantine", teaches = { "Smithing:Bar_Adamantine" }, value = 4000, rarity = "legendary",
		desc = "A smith's notes on blending adamante with silver and electrum in the Great Furnace." },
}
R.ScrollBuyLimit = 50 -- market buy limit per 4 hours for scrolls (proposed)

---------------------------------------------------------------------------
-- NPC teachers: dialogue reveals hidden recipes; may need a skill level or a quest flag.
-- OPEN: the NPCs' names and lines (placeholders below). anchor = ElysiumMap.Locations marker.
---------------------------------------------------------------------------
R.Teachers = {
	HearthholmTailor = {
		name = "Tailor", title = "Hearthholm tailor (placeholder)", anchor = "Hearthholm", besideSmithy = true,
		greeting = "Mind the pins. Looking to learn a pattern or two?",
		teaches = {
			{ recipe = "Crafting:TravelCloak", skill = "Crafting", level = 15 },
			{ recipe = "Crafting:Gambeson", skill = "Crafting", level = 25, flag = "WayfarerKit" },
			-- [Wardrobe] tailor teaches the rarer underarmours
			{ recipe = "Crafting:MailShirt", skill = "Crafting", level = 43 },
			{ recipe = "Crafting:Wardweave", skill = "Crafting", level = 50 },
			{ recipe = "Crafting:Brocade", skill = "Crafting", level = 43 },
			{ recipe = "Crafting:Shroud", skill = "Crafting", level = 50 },
			{ recipe = "Crafting:ScaleVest", skill = "Crafting", level = 66 },
			{ recipe = "Crafting:MailHauberk", skill = "Crafting", level = 30 },
			{ recipe = "Crafting:Brigandine", skill = "Crafting", level = 30 },
			{ recipe = "Crafting:PlateHarness", skill = "Crafting", level = 74 },
			{ recipe = "Crafting:LamellarCorselet", skill = "Crafting", level = 41 },
			{ recipe = "Crafting:InquisitorCassock", skill = "Crafting", level = 29 },
			{ recipe = "Crafting:ShudderingCoat", skill = "Crafting", level = 42 },
			{ recipe = "Crafting:WailRags", skill = "Crafting", level = 43 },
			{ recipe = "Crafting:SangiovessaDoublet", skill = "Crafting", level = 56 },
			{ recipe = "Crafting:SyrahvorraJack", skill = "Crafting", level = 37 },
			{ recipe = "Crafting:AesirWeave", skill = "Crafting", level = 42 },
			{ recipe = "Crafting:AshMournerShift", skill = "Crafting", level = 57 },
			{ recipe = "Crafting:ShamanBindings", skill = "Crafting", level = 53 },
			{ recipe = "Crafting:ValleyVestment", skill = "Crafting", level = 77 },
			{ recipe = "Crafting:Tidecloth", skill = "Crafting", level = 49 },
			{ recipe = "Crafting:Emberwrap", skill = "Crafting", level = 34 },
			{ recipe = "Crafting:AglioneroDoublet", skill = "Crafting", level = 49 },
			{ recipe = "Crafting:BarolerisCoat", skill = "Crafting", level = 55 },
			{ recipe = "Crafting:AmarantisRobe", skill = "Crafting", level = 49 },
			{ recipe = "Crafting:BrunelciaVest", skill = "Crafting", level = 34 },
			{ recipe = "Crafting:NebbiarnoHabit", skill = "Crafting", level = 48 },
			{ recipe = "Crafting:MalbecariSilks", skill = "Crafting", level = 55 },
			{ recipe = "Crafting:TempranissioCoat", skill = "Crafting", level = 29 },
			{ recipe = "Crafting:LevitharCoat", skill = "Crafting", level = 35 },
			{ recipe = "Crafting:CaptainsCoat", skill = "Crafting", level = 36 },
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
		},
		notYet = "Come back when your stitches are straighter.",
	},
	CrimsonForgemaster = {
		name = "Forgemaster", title = "Crimson Forge (placeholder)", anchor = "Vessina Sangrata", besideSmithy = true,
		greeting = "Crimson steel is made here or nowhere.",
		teaches = {
			{ recipe = "Smithing:Bar_CrimsonSteel", skill = "Smithing", level = 50 },
		},
		notYet = "Your hands are not ready for crimson steel.",
	},
}

-- Quests that grant recipes (the quest system does not exist yet: ServerStorage.RecipeGrant
-- answers ("quest", player, questId) and sets the quest flag). OPEN: the quests themselves.
R.Quests = {
	WayfarerKit = { name = "A Wayfarer's Kit (placeholder)", grants = { "Crafting:WayfarerJerkin" } },
}

---------------------------------------------------------------------------
-- Sounds and settings (stand-ins until real assets: see the report)
---------------------------------------------------------------------------
R.Sounds = {
	Kick = "rbxasset://sounds/action_jump_land.mp3",
	Hat = "rbxasset://sounds/clickfast.wav",
	Snare = "rbxasset://sounds/impact_explosion_03.mp3",
	Hit = "rbxasset://sounds/electronicpingshort.wav",
	Miss = "rbxasset://sounds/action_falling.ogg",
	Spin = "rbxasset://sounds/swoosh.wav",
	Reveal = "rbxasset://sounds/electronicpingshort.wav",
	Warn = "rbxasset://sounds/electronicpingshort.wav",
	Learn = "rbxasset://sounds/electronicpingshort.wav",
}
R.Scale = { 0, 2, 4, 7, 9, 12, 14, 16 } -- pentatonic semitones for hit sounds rising with combo
R.ReduceFlashingDefault = false -- optional "reduce flashing" setting (client)

return R

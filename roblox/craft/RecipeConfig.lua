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
	Density = { 0.65, 1.35 }, -- notes per beat (proposed); notes fall on the beat, half beats only from HalfBeatsFrom
	HalfBeatsFrom = 4, -- difficulty where off-beat (half beat) notes start
	Approach = { 1.5, 0.7 }, -- s the approach ring takes to close (proposed)
	-- timing windows (+- seconds) (proposed). Wider than rhythm-game norms at the easy end, so a beginner passes comfortably.
	Perfect = { 0.08, 0.04 },
	Great = { 0.15, 0.08 },
	Good = { 0.24, 0.13 },
	Radius = { 0.1, 0.068 }, -- hit circle radius as a share of the field height (proposed)
	HitSlack = 1.3, -- a click counts within radius x this (touch and lag slack)
	Spacing = { 0.2, 0.34 }, -- distance per beat between consecutive notes (field heights): longer gap, longer jump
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
	{ output = "LinenShirt", level = 3, xp = 20, category = "Clothing",
		materials = { { "Comp_ClothWrap", 4 } }, unlock = { { type = "starter" } } },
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
	{ output = "Gambeson", level = 30, xp = 104, category = "Clothing",
		materials = { { "Comp_ClothWrap", 8 }, { "Comp_LeatherStrap", 2 } }, unlock = { { type = "npc", npc = "HearthholmTailor" } } },
	{ output = "HuntersCharm", level = 45, xp = 150, category = "Charms",
		materials = { { "Comp_LeatherStrap", 1 }, { "Gem_Amethyst", 1 } }, unlock = { { type = "component", item = "Gem_Amethyst" } } },
}
R.CraftingCategoryOrder = { "Bandages", "Clothing", "Leather", "Bags", "Charms" }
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

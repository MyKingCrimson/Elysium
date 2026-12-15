-- Elysium: crafting rhythm minigame (rework + add-ons). Run in Studio (Edit mode), command bar.
-- Rewrites ReplicatedStorage.Craft: RecipeConfig, Recipes, RhythmMap, RhythmGame.
-- Patches in place: CraftFramework, RecipeService, CraftBookClient (practice runs, personal bests, timing tip).
-- Safe to rerun.
local craft = game:GetService("ReplicatedStorage"):WaitForChild("Craft")
local report = {}
local function put(name, source)
	local s = craft:FindFirstChild(name)
	if s and not s:IsA("ModuleScript") then s:Destroy() s = nil end
	if not s then s = Instance.new("ModuleScript") s.Name = name s.Parent = craft end
	s.Source = source
	table.insert(report, "wrote " .. name)
end
local function find(path, name)
	local p = game
	for part in string.gmatch(path, "[^.]+") do p = p and (p == game and game:GetService(part) or p:FindFirstChild(part)) end
	return p and p:FindFirstChild(name)
end
local function patch(path, name, hunks)
	local s = find(path, name)
	if not s then table.insert(report, "MISSING " .. name) return end
	local src, done, skip, drift = s.Source, 0, 0, 0
	for _, h in ipairs(hunks) do
		local a = string.find(src, h[1], 1, true)
		if string.find(src, h[2], 1, true) then skip += 1
		elseif a then src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, a + #h[1]) done += 1
		else drift += 1 end
	end
	if drift > 0 then table.insert(report, ("DRIFT %s: %d hunk(s) not found, script left unchanged"):format(name, drift)) return end
	s.Source = src
	table.insert(report, ("patched %s: %d applied, %d already in"):format(name, done, skip))
end
put("RecipeConfig", [==========[-- Elysium: Ringbearers — crafting framework numbers (shared)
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
]==========])
put("Recipes", [==========[-- Elysium: Ringbearers — the shared crafting framework's recipe data and formulas (shared)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "Recipes".
--
-- One recipe list for every production skill:
--   Smithing:Bar_<Material>         smelting and alloys (furnaces)
--   Smithing:<Type>_<Material>      forged at the anvil or the jeweller's bench (gems are an option)
--   Smithing:Gem_<Gem>              cutting a rough gem (jeweller's bench)
--   Crafting:<ItemId>               workbench recipes from RecipeConfig.Crafting
-- Recipe fields: id, skill, levelReq, station, stations, materials { {item, qty} },
--   outputItem, outputQty, graded, rarity, difficulty (base), baseCraftTime, xp,
--   unlockSources { {type = starter|scroll|quest|npc|component, ...} }, category,
--   minigame (rhythm | forge | jewel | smelt), hits, gems
--
-- Also: difficulty, rhythm parameters, grade previews, bulk odds and the
-- graded crafted items ("WayfarerHood@Fine") and recipe scrolls, which resolve
-- through CraftData's extension hook. The server decides; clients preview.
--
-- ItemData calls Recipes.install(Items) ([ElysiumRecipe] patch). This module
-- never requires ItemData at load time (ItemData requires it).

local Craft = script.Parent
local D = require(Craft:WaitForChild("CraftData"))
local R = require(Craft:WaitForChild("RecipeConfig"))
local C = D.C
local G = C.Smithing.Grades

local Recipes = { R = R, D = D, C = C }

local function lerp(a, b, t) return a + (b - a) * t end
local function round(x, d)
	local m = 10 ^ (d or 0)
	return math.floor(x * m + 0.5) / m
end

---------------------------------------------------------------------------
-- Items: base defs (hand-written ItemData + crafting items)
---------------------------------------------------------------------------
local function baseDef(id)
	local base = D.baseItems
	local def = base and rawget(base, id)
	return def or D.Items[id]
end
function Recipes.itemDef(id)
	if type(id) ~= "string" then return nil end
	local def = baseDef(id)
	if def then return def end
	local items = D.baseItems
	if items then return items[id] end -- resolves forged / graded ids
	return D.get(id)
end
function Recipes.itemName(id)
	local def = Recipes.itemDef(id)
	return def and def.name or id
end

---------------------------------------------------------------------------
-- Graded crafted items: "<ItemId>@<Grade>" for every Crafting output
---------------------------------------------------------------------------
local gradedBase = {} -- [itemId] = recipe
for _, e in ipairs(R.Crafting) do gradedBase[e.output] = true end

local function scaledCopy(v, mult, depth)
	if type(v) ~= "table" or depth > 3 then return v end
	local o = {}
	for k, x in pairs(v) do o[k] = scaledCopy(x, mult, depth + 1) end
	return o
end

function Recipes.parseGraded(id)
	if type(id) ~= "string" then return nil end
	local base, grade = id:match("^([%w]+)@(%a+)$")
	if not (base and gradedBase[base] and G[grade]) then return nil end
	return base, grade
end

local function resolveGraded(id)
	local base, grade = Recipes.parseGraded(id)
	if not base then return nil end
	local src = baseDef(base)
	if not src then return nil end
	local mult = G[grade].mult
	local def = scaledCopy(src, 1, 0)
	def.id = id
	def.name = (grade ~= "Common" and (grade .. " ") or "") .. (src.name or base)
	def.grade = grade
	def.gradeColor = Color3.fromHex(G[grade].color)
	def.caption = grade .. " · " .. (src.caption or "Crafted")
	def.craftedFrom = base
	if type(def.stats) == "table" then
		for k, v in pairs(def.stats) do
			if type(v) == "number" then def.stats[k] = (k == "Speed") and v or round(v * mult, 1) end
		end
	end
	if type(def.use) == "table" and type(def.use.heal) == "number" then def.use.heal = round(def.use.heal * mult) end
	if type(def.capacity) == "number" then def.capacity = math.floor(def.capacity * mult + 0.5) end
	def.locked = nil
	return def
end

---------------------------------------------------------------------------
-- Recipe scroll items
---------------------------------------------------------------------------
local scrollItems = {}
for id, s in pairs(R.Scrolls) do
	scrollItems[id] = {
		name = s.name, kind = "consumable", rarity = s.rarity or "uncommon", stack = 10, weight = 0.1,
		icon = "roll", iconColor = Color3.fromHex("#d9c9a0"),
		caption = "Recipe scroll · read to learn",
		desc = (s.desc or "") .. (R.Unlock.ScrollConsumed and " Used up when read." or ""),
		scroll = { teaches = s.teaches },
		craft = { cat = "scroll" }, -- listed in the admin menu's Crafting tab
	}
end
Recipes.ScrollItems = scrollItems

---------------------------------------------------------------------------
-- Install (called by ItemData)
---------------------------------------------------------------------------
local installed = false
function Recipes.install(itemTable)
	if installed then return end
	installed = true
	D.baseItems = D.baseItems or itemTable
	for id, def in pairs(scrollItems) do
		itemTable[id] = def
		D.Items[id] = def
	end
	C.Market.BuyLimits.scroll = C.Market.BuyLimits.scroll or R.ScrollBuyLimit
	D.extend({
		resolve = resolveGraded,
		category = function(id)
			if scrollItems[id] then return "scroll" end
			local base = Recipes.parseGraded(id)
			if base then
				local def = baseDef(base)
				return (def and def.kind == "consumable") and "material" or "gear"
			end
			return nil
		end,
		guide = function(id)
			if scrollItems[id] then return R.Scrolls[id].value end
			local base, grade = Recipes.parseGraded(id)
			if not base then return nil end
			local rec = Recipes.get("Crafting:" .. base)
			if not rec then return nil end
			local sum = 0
			for _, m in ipairs(rec.materials) do sum += D.guideValue(m.item) * m.qty end
			return math.max(1, math.floor(sum / rec.outputQty * C.Smithing.ProductValueMarkup * G[grade].mult + 0.5))
		end,
	})
end

---------------------------------------------------------------------------
-- Recipe list (built lazily, once ItemData exists)
---------------------------------------------------------------------------
local list, byId, bySkill
local SMELT_STATIONS = {}
for kind, st in pairs(C.Smithing.Stations) do
	if st.does == "smelt" then table.insert(SMELT_STATIONS, kind) end
end
-- ordinary furnaces first, so a recipe's default station is never the special forge
local SMELT_ORDER = { Furnace = 1, GreatFurnace = 2 }
table.sort(SMELT_STATIONS, function(a, b)
	local oa, ob = SMELT_ORDER[a] or 9, SMELT_ORDER[b] or 9
	if oa ~= ob then return oa < ob end
	return a < b
end)

local FORGE_CAT = {
	Pickaxe = "Tools", Hammer = "Tools", Hatchet = "Tools",
	Dagger = "Weapons", Sword = "Weapons", Mace = "Weapons", Spear = "Weapons", Battleaxe = "Weapons",
	Helm = "Armor", Cuirass = "Armor", Gauntlets = "Armor", Greaves = "Armor", Sabatons = "Armor",
	Arrowheads = "Ammo", Ring = "Rings", Amulet = "Amulets", Gem = "Cut gems",
}

local function rarityOfItem(id)
	local def = Recipes.itemDef(id)
	return def and def.rarity or "common"
end

local function materialTier(materials)
	local t = 0
	for _, m in ipairs(materials) do
		t = math.max(t, R.Difficulty.MaterialTier[rarityOfItem(m.item)] or 0)
	end
	return t
end

local function sortedMaterials(map)
	local out = {}
	for id, n in pairs(map) do table.insert(out, { item = id, qty = n }) end
	table.sort(out, function(a, b) return a.item < b.item end)
	return out
end

local function forgeLength(minigame, hits)
	local M = C.Smithing.Minigame
	local beats = hits > 0 and (M.Hammer.Lead + (hits - 1) * M.Hammer.Interval + M.Hammer.Interval) or 0
	if minigame == "jewel" then return beats end
	return M.Heat.Seconds + beats + 0.5 + M.Quench.SweepSeconds
end

local starterSet = {}
for _, id in ipairs(R.SmithingStarter) do starterSet[id] = true end

local function smithUnlock(id, pairedItem)
	if R.SmithingSpecial[id] then return R.SmithingSpecial[id] end
	if starterSet[id] then return { { type = "starter" } } end
	return { { type = "component", item = pairedItem } }
end

local function finish(rec)
	rec.materialTier = materialTier(rec.materials)
	rec.difficulty = Recipes.recipeDifficulty(rec, rec.levelReq)
	if not rec.baseCraftTime then
		if rec.minigame == "rhythm" then
			rec.baseCraftTime = Recipes.rhythmParams(rec.difficulty).seconds
		else
			rec.baseCraftTime = forgeLength(rec.minigame, rec.hits or 0)
		end
		rec.baseCraftTime = round(rec.baseCraftTime, 1)
	end
	rec.station = rec.stations[1]
	-- bulk-only: stackable outputs (materials, consumables, components) have no minigame
	local BO = R.BulkOnly or {}
	if BO.Force and BO.Force[rec.id] then
		rec.bulkOnly = true
	elseif BO.Minigame and BO.Minigame[rec.id] then
		rec.bulkOnly = false
	else
		local def = Recipes.itemDef(rec.outputItem)
		local stack = rec.outStack or (def and def.stack) or 1
		rec.bulkOnly = stack > 1
	end
	return rec
end

-- share of a recipe's xp that one bulk item gives
function Recipes.bulkXPShare(rec)
	if rec.bulkOnly then return (R.BulkOnly and R.BulkOnly.XPShare) or 1 end
	return R.Bulk.XPShare
end

local function build()
	list, byId, bySkill = {}, {}, {}
	local function add(rec)
		finish(rec)
		table.insert(list, rec)
		byId[rec.id] = rec
		bySkill[rec.skill] = bySkill[rec.skill] or {}
		table.insert(bySkill[rec.skill], rec)
	end
	-- Smithing: bars and alloys
	for barId, r in pairs(C.Smithing.Smelt) do
		if not r.disabled and C.Materials[barId] then
			local mats = sortedMaterials(r.inputs)
			local paired
			for _, m in ipairs(mats) do if m.item:match("^Bar_") then paired = m.item break end end
			if not paired then for _, m in ipairs(mats) do if m.item:match("^Ore_") then paired = m.item break end end end
			local id = "Smithing:Bar_" .. barId
			add({
				id = id, skill = "Smithing", levelReq = r.lvl, stations = r.station and { r.station } or table.clone(SMELT_STATIONS),
				locked = r.station ~= nil, materials = mats, outputItem = "Bar_" .. barId, outputQty = 1, graded = false,
				rarity = rarityOfItem("Bar_" .. barId), xp = r.xp, category = "Bars & alloys", minigame = "smelt", hits = 0,
				unlockSources = smithUnlock(id, paired or mats[1].item),
			})
		end
	end
	-- Smithing: forged types x metals, cut gems
	for typeId, T in pairs(C.Smithing.Types) do
		for _, matId in ipairs(T.metals) do
			local smelt = C.Smithing.Smelt[matId]
			if C.Materials[matId] and not (smelt and smelt.disabled) then
				if T.cut then
					local id = "Smithing:Gem_" .. matId
					add({
						id = id, skill = "Smithing", levelReq = C.Materials[matId].smith, stations = { T.station },
						materials = { { item = "Ore_" .. matId, qty = 1 } }, outputItem = "Gem_" .. matId, outputQty = 1, graded = false,
						rarity = rarityOfItem("Gem_" .. matId), xp = math.floor(C.Ores[matId].xp * 0.6), category = "Cut gems",
						minigame = "jewel", hits = T.hits, unlockSources = smithUnlock(id, "Ore_" .. matId),
					})
				else
					local inputs, out = D.forgeInputs(typeId, matId, nil)
					local lvl = D.recipeLevel(typeId, matId, nil)
					local id = "Smithing:" .. typeId .. "_" .. matId
					add({
						id = id, skill = "Smithing", levelReq = lvl, stations = { T.station }, typeId = typeId, matId = matId,
						materials = sortedMaterials(inputs), outputItem = typeId .. "_" .. matId, outputQty = out, graded = not T.ungraded, outStack = T.stack,
						rarity = D.rarityFor(lvl), xp = D.forgeXP(typeId, matId, nil), category = FORGE_CAT[typeId] or "Other",
						minigame = T.station == "Jeweller" and "jewel" or "forge", hits = T.hits, gems = T.gems == true,
						unlockSources = smithUnlock(id, D.materialItem(matId)),
					})
				end
			end
		end
	end
	-- Crafting
	for _, e in ipairs(R.Crafting) do
		local mats = {}
		for _, m in ipairs(e.materials) do table.insert(mats, { item = m[1], qty = m[2] }) end
		local outDef = Recipes.itemDef(e.output)
		add({
			id = "Crafting:" .. e.output, skill = "Crafting", levelReq = e.level, stations = { e.station or "Workbench" },
			materials = mats, outputItem = e.output, outputQty = e.qty or 1, graded = true,
			rarity = e.rarity or (outDef and outDef.rarity) or "common", xp = e.xp, category = e.category or "Other",
			minigame = "rhythm", unlockSources = e.unlock or { { type = "starter" } }, baseCraftTime = e.time,
		})
	end
	for _, l in pairs(bySkill) do
		table.sort(l, function(a, b)
			if a.levelReq ~= b.levelReq then return a.levelReq < b.levelReq end
			return a.id < b.id
		end)
	end
end

function Recipes.all() if not list then build() end return list end
function Recipes.get(id) if not list then build() end return type(id) == "string" and byId[id] or nil end
function Recipes.forSkill(skill) if not list then build() end return bySkill[skill] or {} end

---------------------------------------------------------------------------
-- Inputs, outputs, xp (gem = optional socket for rings and amulets)
---------------------------------------------------------------------------
function Recipes.gemAllowed(rec, gemId)
	if gemId == nil then return true end
	return rec.gems == true and type(gemId) == "string" and C.Materials[gemId] ~= nil and C.Materials[gemId].gem == true
end

function Recipes.inputs(rec, gemId)
	local map = {}
	for _, m in ipairs(rec.materials) do map[m.item] = (map[m.item] or 0) + m.qty end
	if gemId then map["Gem_" .. gemId] = (map["Gem_" .. gemId] or 0) + 1 end
	return map
end

function Recipes.levelReq(rec, gemId)
	if gemId and rec.typeId then return D.recipeLevel(rec.typeId, rec.matId, gemId) end
	return rec.levelReq
end

function Recipes.xp(rec, gemId)
	if gemId and rec.typeId then return D.forgeXP(rec.typeId, rec.matId, gemId) end
	return rec.xp
end

function Recipes.outputBase(rec, gemId)
	return rec.outputItem .. (gemId and ("_" .. gemId) or "")
end

function Recipes.outputId(rec, grade, gemId)
	local base = Recipes.outputBase(rec, gemId)
	if not rec.graded then return base end
	return D.withGrade(base, grade or "Common")
end

-- the item to show in previews (Common grade)
function Recipes.previewId(rec, gemId) return Recipes.outputId(rec, "Common", gemId) end

---------------------------------------------------------------------------
-- Difficulty and minigame parameters
---------------------------------------------------------------------------
-- the recipe's own rating (rarity + material tier); sets its base craft time
function Recipes.recipeDifficulty(rec, skillLevel, gemId)
	local Df = R.Difficulty
	local req = Recipes.levelReq(rec, gemId)
	local d = (Df.Rarity[rec.rarity] or 1) + (rec.materialTier or 0) - ((skillLevel or req) - req) / Df.LevelStep
	return math.clamp(math.floor(d + 0.5), Df.Min, Df.Max)
end

-- the minigame's difficulty for this player: rises with their skill level
-- (the learning curve), plus a little for rarer recipes and materials
function Recipes.difficulty(rec, skillLevel, gemId)
	local Df = R.Difficulty
	local lvl = skillLevel or Recipes.levelReq(rec, gemId)
	local s = math.clamp((lvl - 1) / math.max(1, Df.SkillCap - 1), 0, 1)
	local d = 1 + Df.SkillSpan * s ^ Df.SkillCurve
		+ ((Df.Rarity[rec.rarity] or 1) - 1) * Df.RarityWeight
		+ (rec.materialTier or 0) * Df.TierWeight
	return math.clamp(math.floor(d + 0.5), Df.Min, Df.Max)
end

-- rhythm minigame parameters at a difficulty (1-10)
function Recipes.rhythmParams(difficulty)
	local Rh = R.Rhythm
	local Df = R.Difficulty
	local t = math.clamp((difficulty - Df.Min) / (Df.Max - Df.Min), 0, 1)
	local function L(pair) return lerp(pair[1], pair[2], t) end
	local p = {
		difficulty = difficulty,
		bpm = round(L(Rh.Bpm)),
		seconds = math.clamp(L(Rh.Seconds), Rh.MinSeconds, Rh.MaxSeconds),
		density = L(Rh.Density),
		approach = L(Rh.Approach),
		perfect = L(Rh.Perfect), great = L(Rh.Great), good = L(Rh.Good),
		radius = L(Rh.Radius),
		spacing = L(Rh.Spacing),
		halfBeats = difficulty >= Rh.HalfBeatsFrom,
		countIn = Rh.CountIn,
		sliders = difficulty >= Rh.SliderFrom,
		spinners = difficulty >= Rh.SpinnerFrom,
	}
	local ts = math.clamp((difficulty - Rh.SliderFrom) / math.max(1, Df.Max - Rh.SliderFrom), 0, 1)
	p.sliderShare = p.sliders and lerp(Rh.SliderShare[1], Rh.SliderShare[2], ts) or 0
	p.sliderBeats = lerp(Rh.SliderBeats[1], Rh.SliderBeats[2], ts)
	p.sliderLength = lerp(Rh.SliderLength[1], Rh.SliderLength[2], ts)
	local tp = math.clamp((difficulty - Rh.SpinnerFrom) / math.max(1, Df.Max - Rh.SpinnerFrom), 0, 1)
	p.spinnerCount = p.spinners and math.floor(lerp(Rh.Spinners[1], Rh.Spinners[2], tp) + 0.5) or 0
	p.spinnerBeats = lerp(Rh.SpinnerBeats[1], Rh.SpinnerBeats[2], tp)
	p.spinRate = lerp(Rh.SpinRate[1], Rh.SpinRate[2], tp)
	return p
end

-- seconds a single craft's minigame takes at this level (for the UI)
function Recipes.minigameSeconds(rec, skillLevel, gemId)
	if rec.minigame == "rhythm" then
		return round(Recipes.rhythmParams(Recipes.difficulty(rec, skillLevel, gemId)).seconds, 1)
	end
	return round(forgeLength(rec.minigame, rec.hits or 0), 1)
end

---------------------------------------------------------------------------
-- Grades: single craft preview and bulk odds
---------------------------------------------------------------------------
function Recipes.gradeRange(rec, skillLevel, gemId)
	if not rec.graded then return nil end
	local req = Recipes.levelReq(rec, gemId)
	local lo = D.gradeFor(0, skillLevel, req, -1)
	local hi = D.gradeFor(100, skillLevel, req, 1)
	return lo, hi
end

-- standard normal CDF and its inverse (Acklam), for the bulk bell curve
local function phi(x)
	if x == math.huge then return 1 end
	if x == -math.huge then return 0 end
	-- Abramowitz-Stegun 7.1.26 on erf
	local s = x < 0 and -1 or 1
	local z = math.abs(x) / math.sqrt(2)
	local t = 1 / (1 + 0.3275911 * z)
	local y = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * math.exp(-z * z)
	return 0.5 * (1 + s * y)
end
local function invPhi(p)
	if p <= 0 then return -math.huge end
	if p >= 1 then return math.huge end
	local a = { -39.69683028665376, 220.9460984245205, -275.9285104469687, 138.3577518672690, -30.66479806614716, 2.506628277459239 }
	local b = { -54.47609879822406, 161.5858368580409, -155.6989798598866, 66.80131188771972, -13.28068155288572 }
	local c = { -0.007784894002430293, -0.3223964580411365, -2.400758277161838, -2.549732539343734, 4.374664141464968, 2.938163982698783 }
	local d = { 0.007784695709041462, 0.3224671290700398, 2.445134137142996, 3.754408661907416 }
	local q, r
	if p < 0.02425 then
		q = math.sqrt(-2 * math.log(p))
		return (((((c[1] * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) * q + c[6]) / ((((d[1] * q + d[2]) * q + d[3]) * q + d[4]) * q + 1)
	elseif p > 1 - 0.02425 then
		q = math.sqrt(-2 * math.log(1 - p))
		return -(((((c[1] * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) * q + c[6]) / ((((d[1] * q + d[2]) * q + d[3]) * q + d[4]) * q + 1)
	end
	q = p - 0.5
	r = q * q
	return (((((a[1] * r + a[2]) * r + a[3]) * r + a[4]) * r + a[5]) * r + a[6]) * q / (((((b[1] * r + b[2]) * r + b[3]) * r + b[4]) * r + b[5]) * r + 1)
end
Recipes.phi, Recipes.invPhi = phi, invPhi

-- cut points of the bulk curve (upper edge of each grade), from the odds table
local cuts
local function bulkCuts()
	if cuts then return cuts end
	cuts = {}
	local acc = 0
	for i, g in ipairs(G.Order) do
		acc += (g == "Mythic") and 0 or (R.Bulk.Odds[g] or 0)
		cuts[i] = (i == #G.Order or acc >= 0.999999) and math.huge or invPhi(acc)
	end
	return cuts
end

function Recipes.bulkShift(rec, skillLevel, gemId)
	local over = math.max(0, (skillLevel or 1) - Recipes.levelReq(rec, gemId))
	return math.min(R.Bulk.ShiftMax, over * R.Bulk.ShiftPerLevel)
end

-- { Poor = p, ..., Mythic = 0 } for a bulk craft at this level
function Recipes.bulkOdds(rec, skillLevel, gemId)
	local mu = Recipes.bulkShift(rec, skillLevel, gemId)
	local cp = bulkCuts()
	local out, prev = {}, 0
	for i, g in ipairs(G.Order) do
		local c = phi(cp[i] - mu)
		out[g] = (g == "Mythic") and 0 or math.max(0, c - prev)
		prev = math.max(prev, c)
	end
	return out
end

-- one bulk grade roll; rng = Random
function Recipes.rollBulk(rec, skillLevel, rng, gemId)
	local mu = Recipes.bulkShift(rec, skillLevel, gemId)
	local u1 = math.max(1e-9, rng:NextNumber())
	local u2 = rng:NextNumber()
	local z = mu + math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
	local cp = bulkCuts()
	for i, g in ipairs(G.Order) do
		if z < cp[i] then
			if g == "Mythic" then return "Masterwork" end -- confirmed: no Mythic from bulk
			return g
		end
	end
	return "Masterwork"
end

---------------------------------------------------------------------------
-- Unlock text
---------------------------------------------------------------------------
function Recipes.sourceHint(src)
	if src.type == "starter" then return "Known from the start" end
	if src.type == "component" then return "Learned the first time you obtain " .. Recipes.itemName(src.item) end
	if src.type == "scroll" then return "Taught by a recipe scroll" end
	if src.type == "quest" then
		local q = R.Quests[src.quest]
		return "A quest reward" .. (q and (": " .. q.name) or "")
	end
	if src.type == "npc" then
		local t = R.Teachers[src.npc]
		return t and ("Taught by the " .. t.name:lower() .. " in " .. t.anchor) or "Taught by someone, somewhere"
	end
	return "Unknown"
end

function Recipes.hint(rec)
	local src = rec.unlockSources[1]
	return src and Recipes.sourceHint(src) or "Unknown"
end

-- the recipes a scroll teaches
function Recipes.scrollTeaches(itemId)
	local s = R.Scrolls[itemId]
	return s and s.teaches or nil
end

-- recipes paired with an item (component discovery)
local paired
function Recipes.pairedWith(itemId)
	if not paired then
		paired = {}
		for _, rec in ipairs(Recipes.all()) do
			for _, src in ipairs(rec.unlockSources) do
				if src.type == "component" and src.item then
					paired[src.item] = paired[src.item] or {}
					table.insert(paired[src.item], rec.id)
				end
			end
		end
	end
	return paired[itemId]
end

-- strip the grade: "Sword_Steel@Fine" -> "Sword_Steel" (discovery tracks base items)
function Recipes.baseItemOf(id)
	return (type(id) == "string" and id:match("^([^@]+)@") ) or id
end

return Recipes
]==========])
put("RhythmMap", [==========[-- Elysium: Ringbearers — crafting rhythm minigame: map generation and scoring (shared)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "RhythmMap".
--
-- Mechanics are inspired by rhythm-circle games (hit circles with closing
-- approach rings, sliders, spinners); no assets or names are borrowed.
--
-- The server picks a seed; both sides build the same map from it
-- (RhythmMap.build(seed, params)). The client plays it and returns only raw
-- input: press times and positions, release times, and cursor samples while a
-- slider or spinner is live. The server re-scores those with RhythmMap.score,
-- drops impossible input and rejects spam.
--
-- Field coordinates: x in [0, ASPECT], y in [0, 1] (units of the field's height).

local Craft = script.Parent
local R = require(Craft:WaitForChild("RecipeConfig"))
local Rh = R.Rhythm

local M = { ASPECT = 4 / 3, SAMPLE_RATE = 30, EXPECT_RATE = 18 }

local function dist(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

---------------------------------------------------------------------------
-- Map
---------------------------------------------------------------------------
-- Rhythm: notes sit on a steady beat in 4-beat bars, picked from patterns
-- (on the beat only until HalfBeatsFrom; two bars often repeat, like a
-- phrase). Space: the jump to the next note grows with the time to it, the
-- path flows (gentle turns, bounces off the edges) and a note never lands on
-- or near another one that is on screen at the same time.

-- bar patterns: a number is a circle at that beat; { at, len } is a slider
local ON_BEAT = {
	[1] = { { 0 } },
	[2] = { { 0, 2 }, { 0, 3 }, { 0, 1 } },
	[3] = { { 0, 1, 2 }, { 0, 2, 3 }, { 0, 1, 3 } },
	[4] = { { 0, 1, 2, 3 } },
}
local HALF = {
	[5] = { { 0, 1, 1.5, 2, 3 }, { 0, 0.5, 1, 2, 3 }, { 0, 1, 2, 2.5, 3 } },
	[6] = { { 0, 0.5, 1, 2, 2.5, 3 }, { 0, 1, 1.5, 2, 2.5, 3 }, { 0, 0.5, 1, 1.5, 2, 3 } },
}
local SLIDER_BARS = {
	{ { 0, 1 }, 2, 3 }, { 0, { 1, 1 }, 3 }, { { 0, 1 }, { 2, 1 } }, -- one-beat slides
	{ { 0, 2 }, 3 }, { 0, { 1, 2 } }, -- two-beat slides
}
M.Patterns = { onBeat = ON_BEAT, half = HALF, sliders = SLIDER_BARS }

-- params = Recipes.rhythmParams(difficulty)
function M.build(seed, params)
	local rng = Random.new(seed)
	local A = M.ASPECT
	local beat = 60 / params.bpm
	local length = params.seconds
	local r = params.radius
	local margin = r + 0.05
	local minSep = r * (Rh.MinSeparation or 2.4)
	local maxJump = math.max(minSep, Rh.MaxJump or 0.45)
	local lead = Rh.LeadIn + (params.countIn or 0) * beat -- the first note's time
	local endT = length - 0.6
	local notes = {}
	local x, y = A / 2, 0.5
	local ang = rng:NextNumber() * math.pi * 2

	-- the closest any note still on screen at time t comes to (px, py)
	local function crowd(px, py, t)
		local best = math.huge
		for i = #notes, 1, -1 do
			local n = notes[i]
			if (n.t2 or n.t) < t - params.approach - 0.15 then break end
			if n.kind ~= "spinner" then
				best = math.min(best, dist(px, py, n.x, n.y))
				if n.path then
					for k = 2, #n.path do
						local a, b = n.path[k - 1], n.path[k]
						for f = 0.25, 1, 0.25 do
							best = math.min(best, dist(px, py, a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f))
						end
					end
				end
			end
		end
		return best
	end
	local function inside(px, py)
		return px >= margin and px <= A - margin and py >= margin and py <= 1 - margin
	end
	local TRIES = { 0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.0, -2.0, 2.4, -2.4, 2.8, -2.8, math.pi }
	-- the next note, gapBeats after the last one: returns x, y
	local function place(t, gapBeats)
		if #notes == 0 then return x, y end
		local want = math.clamp(params.spacing * gapBeats, minSep, maxJump)
		ang += (rng:NextNumber() * 2 - 1) * 0.9
		local bestX, bestY, bestScore, bestA
		for _, da in ipairs(TRIES) do
			for _, k in ipairs({ 1, 0.8, 1.25, 1.6 }) do
				local a = ang + da
				local d = math.clamp(want * k, minSep, maxJump)
				local nx, ny = x + math.cos(a) * d, y + math.sin(a) * d
				if inside(nx, ny) then
					local c = crowd(nx, ny, t)
					if c >= minSep then return nx, ny, a end
					if not bestScore or c > bestScore then bestX, bestY, bestScore, bestA = nx, ny, c, a end
				end
			end
		end
		-- crowded: search the whole reachable area for the clearest spot
		for gx = margin, A - margin, 0.04 do
			for gy = margin, 1 - margin, 0.04 do
				local d = dist(x, y, gx, gy)
				if d >= minSep and d <= maxJump then
					local c = crowd(gx, gy, t)
					if not bestScore or c > bestScore then
						bestX, bestY, bestScore, bestA = gx, gy, c, math.atan2(gy - y, gx - x)
					end
					if c >= minSep then return gx, gy, bestA end
				end
			end
		end
		if bestX then return bestX, bestY, bestA end
		return math.clamp(x, margin, A - margin), math.clamp(y, margin, 1 - margin), ang
	end
	-- a slider path from (hx, hy): one or two straight runs
	local function path(hx, hy, t, beats)
		local segs = (beats >= 2 and rng:NextNumber() < 0.6) and 2 or 1
		local len = params.sliderLength * (beats >= 2 and 1 or 0.7)
		local best, bestScore
		for _, da in ipairs(TRIES) do
			local a2 = ang + da
			local pts = { { hx, hy } }
			local px, py = hx, hy
			local ok = true
			local turn = (rng:NextNumber() < 0.5 and -1 or 1) * (0.6 + rng:NextNumber() * 0.5)
			for _ = 1, segs do
				local nx, ny = px + math.cos(a2) * len / segs, py + math.sin(a2) * len / segs
				if not inside(nx, ny) then ok = false break end
				table.insert(pts, { nx, ny })
				px, py = nx, ny
				a2 += turn
			end
			if ok then
				local c = math.huge
				for k = 2, #pts do c = math.min(c, crowd(pts[k][1], pts[k][2], t)) end
				if c >= minSep then return pts, a2 end
				if not bestScore or c > bestScore then best, bestScore = { pts, a2 }, c end
			end
		end
		if best then return best[1], best[2] end
		return { { hx, hy }, { math.clamp(hx + len, margin, A - margin), hy } }, ang
	end

	-- spinners go at the start of bars spread through the run
	local barLen = 4 * beat
	local totalBars = math.max(1, math.floor((endT - lead) / barLen))
	local spinBar = {}
	for i = 1, params.spinnerCount or 0 do
		local b = math.max(2, math.floor(totalBars * i / (params.spinnerCount + 1)))
		spinBar[b] = true
	end
	local target = params.density * 4
	local maxCount = params.halfBeats and 6 or 4
	local lastPattern
	local bar = 0
	local lastEnd = nil
	while true do
		local t0 = lead + bar * barLen
		if t0 > endT then break end
		if spinBar[bar] then
			local beats = math.max(3, math.floor(params.spinnerBeats + 0.5))
			local t2 = t0 + beats * beat
			if t2 <= length - 0.4 then
				table.insert(notes, { kind = "spinner", t = t0, t2 = t2, x = A / 2, y = 0.5 })
				x, y = A / 2, 0.5
				lastEnd = t2
				bar += math.ceil((beats + 1) / 4)
				continue
			end
		end
		-- the bar's pattern: sometimes a slide, often the last bar again (a phrase)
		local pattern
		if params.sliders and rng:NextNumber() < params.sliderShare * 1.8 then
			local pool = {}
			for _, pat in ipairs(SLIDER_BARS) do
				local longest = 0
				for _, e in ipairs(pat) do if type(e) == "table" then longest = math.max(longest, e[2]) end end
				if longest <= math.floor(params.sliderBeats + 0.5) then table.insert(pool, pat) end
			end
			pattern = pool[rng:NextInteger(1, #pool)]
		elseif lastPattern and bar % 2 == 1 and rng:NextNumber() < 0.6 then
			pattern = lastPattern
		else
			local n = math.floor(target) + (rng:NextNumber() < target - math.floor(target) and 1 or 0)
			n = math.clamp(n, 1, maxCount)
			local pool = ON_BEAT[n] or HALF[n]
			pattern = pool[rng:NextInteger(1, #pool)]
			lastPattern = pattern
		end
		for _, e in ipairs(pattern) do
			local at, len = e, nil
			if type(e) == "table" then at, len = e[1], e[2] end
			local t = t0 + at * beat
			if t > endT then break end
			local t2 = len and (t + len * beat)
			if t2 and t2 > length - 0.4 then t2, len = nil, nil end
			local gap = lastEnd and (t - lastEnd) / beat or 1
			local nx, ny, na = place(t, math.max(0.5, gap))
			x, y = nx, ny
			if na then ang = na end
			if len then
				local pts, a2 = path(x, y, t, len)
				table.insert(notes, { kind = "slider", t = t, t2 = t2, x = x, y = y, path = pts })
				x, y = pts[#pts][1], pts[#pts][2]
				ang = a2
				lastEnd = t2
			else
				table.insert(notes, { kind = "circle", t = t, x = x, y = y })
				lastEnd = t
			end
		end
		bar += 1
	end
	for i, n in ipairs(notes) do n.i = i end
	return {
		seed = seed, params = params, notes = notes, length = length, beat = beat,
		bpm = params.bpm, radius = r, lead = lead, countIn = params.countIn or 0,
	}
end

-- position of a slider's ball at time t (linear along the path's length)
function M.ballAt(note, t)
	local path = note.path
	local u = math.clamp((t - note.t) / (note.t2 - note.t), 0, 1)
	local total, lens = 0, {}
	for i = 2, #path do
		lens[i] = dist(path[i - 1][1], path[i - 1][2], path[i][1], path[i][2])
		total += lens[i]
	end
	local want = u * total
	for i = 2, #path do
		if want <= lens[i] or i == #path then
			local f = lens[i] > 0 and math.clamp(want / lens[i], 0, 1) or 1
			return path[i - 1][1] + (path[i][1] - path[i - 1][1]) * f, path[i - 1][2] + (path[i][2] - path[i - 1][2]) * f
		end
		want -= lens[i]
	end
	return path[#path][1], path[#path][2]
end

-- judgement for a timing error (seconds)
function M.judge(params, err)
	err = math.abs(err)
	if err <= params.perfect then return "Perfect" end
	if err <= params.great then return "Great" end
	if err <= params.good then return "Good" end
	return "Miss"
end

local DOWN = { Perfect = "Great", Great = "Good", Good = "Miss", Miss = "Miss" }
M.Down = DOWN

---------------------------------------------------------------------------
-- Input cleaning (server)
---------------------------------------------------------------------------
local function num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

-- returns clean input and a count of impossible entries dropped
function M.clean(map, raw)
	raw = type(raw) == "table" and raw or {}
	local A = M.ASPECT
	local L = map.length + 1
	local bad = 0
	local presses, releases, samples = {}, {}, {}
	if type(raw.presses) == "table" then
		for i = 1, math.min(#raw.presses, #map.notes * Rh.MaxClicksPerNote + 40) do
			local p = raw.presses[i]
			if type(p) == "table" and num(p[1]) and num(p[2]) and num(p[3]) and p[1] >= 0 and p[1] <= L
				and p[2] >= -0.05 and p[2] <= A + 0.05 and p[3] >= -0.05 and p[3] <= 1.05 then
				table.insert(presses, { p[1], p[2], p[3] })
			else
				bad += 1
			end
		end
	end
	table.sort(presses, function(a, b) return a[1] < b[1] end)
	-- clicks closer together than a finger can manage are impossible
	local kept, last = {}, -1
	for _, p in ipairs(presses) do
		if p[1] - last >= Rh.MinClickGap then
			table.insert(kept, p)
			last = p[1]
		else
			bad += 1
		end
	end
	presses = kept
	if type(raw.releases) == "table" then
		for i = 1, math.min(#raw.releases, #presses + 4) do
			local t = raw.releases[i]
			if num(t) and t >= 0 and t <= L then table.insert(releases, t) else bad += 1 end
		end
	end
	table.sort(releases)
	if type(raw.samples) == "table" then
		for i = 1, math.min(#raw.samples, Rh.MaxSamples) do
			local s = raw.samples[i]
			if type(s) == "table" and num(s[1]) and num(s[2]) and num(s[3]) and s[1] >= 0 and s[1] <= L then
				table.insert(samples, { s[1], math.clamp(s[2], 0, A), math.clamp(s[3], 0, 1) })
			else
				bad += 1
			end
		end
	end
	table.sort(samples, function(a, b) return a[1] < b[1] end)
	return { presses = presses, releases = releases, samples = samples, spam = type(raw.presses) == "table" and #raw.presses > #map.notes * Rh.MaxClicksPerNote + 40 }, bad
end

-- was the button held at time t (a press before t with no release in between)
local function heldAt(input, t)
	local lastPress
	for _, p in ipairs(input.presses) do
		if p[1] <= t then lastPress = p[1] else break end
	end
	if not lastPress then return false end
	for _, r in ipairs(input.releases) do
		if r > lastPress and r <= t then return false end
	end
	return true
end
M.heldAt = heldAt

---------------------------------------------------------------------------
-- Scoring (server authoritative; the client runs it for the end screen too)
-- returns result { score 0-100, accuracy 0-1, maxCombo, counts, judgements } or nil, reason
---------------------------------------------------------------------------
function M.score(map, input)
	local p = map.params
	local hitR = map.radius * Rh.HitSlack
	if input.spam then return nil, "spam" end
	if #input.presses > #map.notes * Rh.MaxClicksPerNote + 20 then return nil, "spam" end
	local used = {}
	local judgements, errs = {}, {}
	local counts = { Perfect = 0, Great = 0, Good = 0, Miss = 0 }
	local points, combo, maxCombo = 0, 0, 0
	local function award(j)
		judgements[#judgements + 1] = j
		counts[j] += 1
		points += Rh.Points[j]
		if j == "Miss" then combo = 0 else combo += 1 maxCombo = math.max(maxCombo, combo) end
	end
	local function headHit(n)
		local best, bi
		for i, c in ipairs(input.presses) do
			if not used[i] then
				local e = c[1] - n.t
				if e > p.good then break end
				if e >= -p.good and dist(c[2], c[3], n.x, n.y) <= hitR then
					if not best or math.abs(e) < math.abs(best) then best, bi = e, i end
				end
			end
		end
		if bi then used[bi] = true return best end
		return nil
	end
	for _, n in ipairs(map.notes) do
		if n.kind == "circle" then
			local e = headHit(n)
			if e then
				errs[#errs + 1] = e
				award(M.judge(p, e))
			else
				award("Miss")
			end
		elseif n.kind == "slider" then
			local e = headHit(n)
			local head = e and M.judge(p, e) or "Miss"
			if e then errs[#errs + 1] = e end
			-- follow: samples while held, within the follow radius of the ball
			local dur = n.t2 - n.t
			local expect = math.max(1, math.floor(dur * M.EXPECT_RATE))
			local inside = 0
			for _, s in ipairs(input.samples) do
				if s[1] >= n.t and s[1] <= n.t2 and heldAt(input, s[1]) then
					local bx, by = M.ballAt(n, s[1])
					if dist(s[2], s[3], bx, by) <= map.radius * Rh.FollowRadius then inside += 1 end
				end
			end
			local follow = math.min(1, inside / expect)
			local j
			if head == "Miss" then
				j = follow >= Rh.FollowGreat and "Good" or "Miss" -- caught late but followed: a Good
			elseif follow >= Rh.FollowGreat then
				j = head
			elseif follow >= Rh.FollowGood then
				j = DOWN[head]
			else
				j = "Miss"
			end
			award(j)
		elseif n.kind == "spinner" then
			local cx, cy = M.ASPECT / 2, 0.5
			local total, lastA, lastT = 0, nil, nil
			for _, s in ipairs(input.samples) do
				if s[1] >= n.t and s[1] <= n.t2 and heldAt(input, s[1]) then
					local a = math.atan2(s[3] - cy, s[2] - cx)
					if lastA then
						local d = a - lastA
						if d > math.pi then d -= 2 * math.pi elseif d < -math.pi then d += 2 * math.pi end
						local dt = math.max(1e-3, s[1] - lastT)
						-- faster than a hand can spin: impossible, not counted
						if math.abs(d) / dt <= Rh.MaxSpinRate * 2 * math.pi then total += math.abs(d) end
					end
					lastA, lastT = a, s[1]
				else
					lastA = nil
				end
			end
			local need = p.spinRate * (n.t2 - n.t)
			local ratio = (total / (2 * math.pi)) / math.max(0.5, need)
			award(ratio >= 1 and "Perfect" or (ratio >= 0.75 and "Great" or (ratio >= 0.5 and "Good" or "Miss")))
		end
	end
	local N = math.max(1, #map.notes)
	local accuracy = points / (Rh.Points.Perfect * N)
	local score = (accuracy ^ (Rh.AccuracyCurve or 1)) * Rh.AccuracyWeight + (maxCombo / N) * Rh.ComboWeight
	-- machine-perfect input: every judged press within a few ms of its note
	local robotic = #errs >= 8
	for _, e in ipairs(errs) do
		if math.abs(e) > Rh.RoboticWindow then robotic = false break end
	end
	if robotic then score = math.min(score, Rh.RoboticCap) end
	return {
		score = math.clamp(score, 0, 100), accuracy = accuracy, maxCombo = maxCombo, notes = N,
		counts = counts, judgements = judgements, robotic = robotic,
	}
end

return M
]==========])
put("RhythmGame", [==========[-- Elysium: Ringbearers — the Crafting skill's rhythm minigame (client)
-- Put this ModuleScript in ReplicatedStorage.Craft, named "RhythmGame".
--
-- RhythmGame.play(opts) -> raw inputs (yields until the run ends)
--   opts = { parent = Frame, map = RhythmMap.build(...), itemId = string,
--            steps = { "Cut", "Stitch", ... }, reduceFlashing = bool, title = string }
-- Hit circles with closing approach rings; sliders (hold and follow the ball)
-- and spinners (hold and spin) at higher difficulty. Perfect / Great / Good /
-- Miss, a combo counter, a short procedural beat. The item assembles beside
-- the field as notes land: each hit adds a step.
-- Direction: a how-to card for the first runs of a session, a counted lead-in
-- (3, 2, 1, go) on the beat, a line from each note to the next, the next note
-- drawn brightest, and an early / late meter under the field.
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

-- Sounds are made once and reused: a new Sound per beat loads late and
-- drifts off the beat, which made the timing feel wrong.
local ContentProvider = game:GetService("ContentProvider")
local pool = {}
local poolFolder
local function soundFor(id)
	local list = pool[id]
	if not list then
		if not poolFolder or not poolFolder.Parent then
			poolFolder = Instance.new("Folder")
			poolFolder.Name = "RhythmSounds"
			poolFolder.Parent = SoundService
		end
		list = { i = 0 }
		for k = 1, 4 do
			local s = Instance.new("Sound")
			s.Name = id:match("[^/]+$") .. k
			s.SoundId = id
			s.Parent = poolFolder
			table.insert(list, s)
		end
		pool[id] = list
	end
	list.i = list.i % #list + 1
	return list[list.i]
end
local function playSound(id, speed, volume)
	local s = soundFor(id)
	s.PlaybackSpeed = speed or 1
	s.Volume = volume or 0.4
	s.TimePosition = 0
	s:Play()
end
local function preloadSounds()
	local list = {}
	for _, id in pairs(R.Sounds) do
		local s = soundFor(id)
		table.insert(list, s)
	end
	task.spawn(function() pcall(function() ContentProvider:PreloadAsync(list) end) end)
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

	preloadSounds()

	-- layout: a big playfield (most of the screen's height), the item
	-- assembling in a slim column on the left with the combo and the controls
	local screen = Instance.new("Frame")
	screen.Name = "Rhythm"
	screen.Size = UDim2.fromScale(1, 1)
	screen.BackgroundColor3 = UI.Color.Bg
	screen.BackgroundTransparency = 0.12
	screen.BorderSizePixel = 0
	screen.ZIndex = 1
	screen.Parent = opts.parent

	local field = Instance.new("Frame")
	field.Name = "Field"
	field.AnchorPoint = Vector2.new(0.5, 0.5)
	field.Position = UDim2.fromScale(0.555, 0.53)
	field.Size = UDim2.fromScale(0.7, 0.86)
	field.BackgroundColor3 = UI.Color.Surface
	field.BackgroundTransparency = 0.15
	field.BorderSizePixel = 0
	field.ClipsDescendants = false
	field.Parent = screen
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = A
	ar.Parent = field
	UI.corner(field, 6)
	local glow = UI.stroke(field, UI.Color.Accent, 2, 0.6)

	local side = UI.panel({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.015, 0.53), Size = UDim2.fromScale(0.165, 0.86), Parent = screen })
	UI.text("Caption", opts.title or "Crafting", { Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, Parent = side })
	local preview = ItemPreview.viewport(side, { position = UDim2.fromOffset(0, 30), size = UDim2.new(1, 0, 0.45, -30) })
	preview:set(opts.itemId)
	preview:reveal(0)
	local stepLabel = UI.text("Subheading", "Ready", { Position = UDim2.new(0, 12, 0.45, 6), Size = UDim2.new(1, -24, 0, 24), Parent = side })
	local progBack = UI.bar(UI.Color.InkSoft, 8, { Position = UDim2.new(0, 12, 0.45, 36), Size = UDim2.new(1, -24, 0, 8), Parent = side })
	progBack.set(0)
	local comboLabel = UI.text("Title", "", { Position = UDim2.new(0, 12, 0.45, 56), Size = UDim2.new(1, -24, 0, 40), Parent = side })
	comboLabel.TextSize = 34
	local accLabel = UI.text("Number", "100.00%", { Position = UDim2.new(0, 12, 0.45, 98), Size = UDim2.new(1, -24, 0, 20), Parent = side })
	local hint = UI.text("Caption", UI.isGamepad() and "A or R2 on the beat as the ring meets the circle\nHold through slides · spin the stick on spinners"
		or (UI.isTouch() and "Tap as the ring meets the circle\nHold and follow slides · circle your finger on spinners"
		or "Click, Z or X as the ring meets the circle\nHold and follow slides · circle the mouse on spinners"),
		{ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -10), Size = UDim2.new(1, -24, 0, 64), TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Bottom, Parent = side })
	hint.TextSize = 12
	-- time left, along the top edge of the field
	local timeBar = UI.bar(UI.Color.InkFaint, 4, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 0, -6), Size = UDim2.new(1, 0, 0, 4), Parent = field })

	-- early / late meter along the bottom of the field: each hit leaves a tick
	local meter = Instance.new("Frame")
	meter.Name = "Timing"
	meter.AnchorPoint = Vector2.new(0.5, 0)
	meter.Position = UDim2.new(0.5, 0, 1, 8)
	meter.Size = UDim2.new(0.42, 0, 0, 10)
	meter.BackgroundTransparency = 1
	meter.Parent = field
	local function zone(w, color, tr)
		local z = Instance.new("Frame")
		z.AnchorPoint = Vector2.new(0.5, 0.5)
		z.Position = UDim2.fromScale(0.5, 0.5)
		z.Size = UDim2.new(w, 0, 0, 4)
		z.BackgroundColor3 = color
		z.BackgroundTransparency = tr
		z.BorderSizePixel = 0
		z.Parent = meter
	end
	zone(1, UI.Color.InkFaint, 0.6)
	zone(p.great / p.good, UI.Color.InkSoft, 0.5)
	zone(p.perfect / p.good, UI.Color.Ink, 0.35)
	local mid = Instance.new("Frame")
	mid.AnchorPoint = Vector2.new(0.5, 0.5)
	mid.Position = UDim2.fromScale(0.5, 0.5)
	mid.Size = UDim2.new(0, 2, 1, 4)
	mid.BackgroundColor3 = UI.Color.Ink
	mid.BorderSizePixel = 0
	mid.Parent = meter
	UI.text("Caption", "early", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -6, 0.5, 0), Size = UDim2.fromOffset(60, 14), TextXAlignment = Enum.TextXAlignment.Right, Parent = meter })
	UI.text("Caption", "late", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 6, 0.5, 0), Size = UDim2.fromOffset(60, 14), Parent = meter })
	local function tick(err, color)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5 + math.clamp(err / p.good, -1, 1) * 0.5, 0.5)
		f.Size = UDim2.new(0, 3, 1, 6)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.ZIndex = 3
		f.Parent = meter
		UI.tween(f, 2.5, { BackgroundTransparency = 1 })
		Debris:AddItem(f, 2.6)
	end

	-- the count-in: 3, 2, 1, go in the middle of the field
	local countLabel = UI.text("Title", "", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromOffset(300, 90),
		TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 9, Parent = field })
	countLabel.TextSize = 72

	-- cursor (gamepad feedback)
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
	local unbuild -- below, once the layers exist
	local state = {
		presses = {}, releases = {}, samples = {}, held = false, combo = 0, maxCombo = 0, points = 0, count = 0, hits = 0,
		gx = A / 2, gy = 0.5, lastSample = -1, glowBase = 0.6, errSum = 0, errN = 0,
	}
	local t0 -- set when the run starts (after the how-to card)
	local function now() return t0 and (os.clock() - t0) or -1 end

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
		local t = UI.text("Subheading", text, { AnchorPoint = Vector2.new(0.5, 0.5), Position = toScreenScale(x, y - 0.06), Size = UDim2.fromOffset(240, 26),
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

	local function award(j, x, y, err)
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
		-- non-perfect hits say which way they were off
		local side = (err and j ~= "Perfect" and j ~= "Miss") and (err < 0 and " · early" or " · late") or ""
		popText(x, y, j .. side, JCOLOR[j])
		comboLabel.Text = state.combo > 1 and (state.combo .. "×") or ""
		accLabel.Text = ("%.2f%%"):format(state.points / (Rh.Points.Perfect * math.max(1, state.count)) * 100)
		-- glow rises with the combo (held back with reduce flashing)
		local g = math.clamp(state.combo / 30, 0, 1)
		state.glowBase = 0.6 - g * 0.4
		glow.Transparency = reduce and 0.6 or state.glowBase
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
					tick(e, JCOLOR[j])
					state.errSum += e
					state.errN += 1
					if n.kind == "circle" then
						judged[i] = j
						award(j, n.x, n.y, e)
						unbuild(i)
					else
						judged["h" .. i] = j -- the slide decides the rest
						particles(n.x, n.y, JCOLOR[j], 4)
						playSound(R.Sounds.Hit, 1, 0.25)
					end
					return
				end
			end
		end
	end

	local function press(sx, sy)
		if not t0 then return end
		local t = now()
		local x, y = toField(sx, sy)
		if #state.presses > 0 and t - state.presses[#state.presses][1] < Rh.MinClickGap then return end
		table.insert(state.presses, { t, x, y })
		state.held = true
		judgePress(t, x, y)
	end
	local function release()
		if not t0 or not state.held then return end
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
	-- layers: the lines between notes under the notes; earlier notes on top
	local function layer(name, z)
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 1)
		f.ZIndex = z
		f.Parent = field
		return f
	end
	local linkLayer = layer("Links", 2)
	local noteLayer = layer("Notes", 3)
	-- where a note ends (a slide ends at its tail)
	local function noteEnd(n)
		if n.path then return n.path[#n.path][1], n.path[#n.path][2] end
		return n.x, n.y
	end
	-- a line from the previous note to this one: where to go next
	local function link(i, n)
		local prev = map.notes[i - 1]
		if not prev or prev.kind == "spinner" or n.kind == "spinner" then return nil end
		local ax, ay = noteEnd(prev)
		local dx, dy = n.x - ax, n.y - ay
		local dd = math.sqrt(dx * dx + dy * dy)
		local trim = map.radius * 1.15
		if dd <= trim * 2 + 0.02 then return nil end
		local H = field.AbsoluteSize.Y
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = toScreenScale(ax + dx / 2, ay + dy / 2)
		line.Size = UDim2.fromOffset((dd - trim * 2) * H, 3)
		line.Rotation = math.deg(math.atan2(dy, dx))
		line.BackgroundColor3 = UI.Color.Ink
		line.BackgroundTransparency = 1
		line.BorderSizePixel = 0
		line.Parent = linkLayer
		-- a chevron near the far end points the way
		local tip = Instance.new("Frame")
		tip.AnchorPoint = Vector2.new(0.5, 0.5)
		tip.Position = UDim2.new(1, -4, 0.5, 0)
		tip.Size = UDim2.fromOffset(9, 9)
		tip.Rotation = 45
		tip.BackgroundTransparency = 1
		tip.BorderSizePixel = 0
		tip.Parent = line
		local ts = UI.stroke(tip, UI.Color.Ink, 2, 1)
		return line, ts
	end
	function unbuild(i)
		local e = ui[i]
		if not e then return end
		e.root:Destroy()
		if e.link then e.link:Destroy() end
		ui[i] = nil
	end
	local function build(i, n)
		local root = Instance.new("Frame")
		root.BackgroundTransparency = 1
		root.Size = UDim2.fromScale(1, 1)
		root.ZIndex = math.max(1, 5000 - i)
		root.Parent = noteLayer
		local e = { root = root }
		e.link, e.linkTip = link(i, n)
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
					local bead = circle(root, d * 0.75, UI.Color.InkFaint, 2)
					bead.Position = toScreenScale(bx, by)
					bead.BackgroundTransparency = 0.55
					table.insert(pts, bead)
				end
				local tail = circle(root, d * 0.8, UI.Color.InkSoft, 2)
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
			local num = UI.text("Number", tostring(((i - 1) % 9) + 1), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.Bg, ZIndex = 4, Parent = head })
			num.TextSize = math.max(14, d * 0.5)
			local ring = circle(root, d * 3, UI.Color.Accent, 3)
			ring.BackgroundTransparency = 1
			ring.Position = toScreenScale(n.x, n.y)
			e.ringStroke = UI.stroke(ring, UI.Color.Ink, 3, 0)
			e.headStroke = UI.stroke(head, UI.Color.Ink, 2, 0)
			e.head, e.ring, e.num = head, ring, num
		end
		ui[i] = e
		return e
	end

	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if done or not t0 then return end
		local t = now()
		-- the count-in: one call per beat before the first note
		local ci = map.countIn or 0
		if ci > 0 then
			local k = math.floor((t - Rh.LeadIn) / map.beat)
			if k >= 0 and k < ci and k ~= state.countShown then
				state.countShown = k
				local left = ci - k - 1
				countLabel.Text = left > 0 and tostring(math.min(left, 3)) or "Go"
				if left > 3 then countLabel.Text = "Ready" end
				countLabel.TextTransparency = 0
				local shown = countLabel.Text
				task.delay(map.beat * 0.55, function()
					if countLabel.Parent and countLabel.Text == shown then UI.tween(countLabel, map.beat * 0.35, { TextTransparency = 1 }) end
				end)
				playSound(R.Sounds.Hat, left > 0 and 2.2 or 2.8, 0.35)
			end
		end
		-- the field's edge pulses on the beat, so the beat can be seen as well as heard
		local beatPhase = ((t - Rh.LeadIn) / map.beat) % 1
		if t >= Rh.LeadIn and not reduce then
			glow.Transparency = math.clamp(state.glowBase - (1 - beatPhase) ^ 3 * 0.35, 0, 1)
		end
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
		-- notes: the next one to hit is drawn brightest, the ones after it dimmer
		local nextI
		for i, n in ipairs(map.notes) do
			if not judged[i] and not judged["h" .. i] and n.kind ~= "spinner" then nextI = i break end
			if not judged[i] and n.kind == "spinner" then break end
		end
		for i, n in ipairs(map.notes) do
			if judged[i] then continue end
			local appear = n.t - ((n.kind == "spinner") and math.min(p.approach, map.beat) or p.approach)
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
					unbuild(i)
				end
			else
				-- approach ring closes onto the circle
				if e.ring then
					local k = math.clamp((n.t - t) / p.approach, 0, 1)
					local d = rpx()
					e.ring.Size = UDim2.fromOffset(d * (1 + 2 * k), d * (1 + 2 * k))
					e.ring.Visible = t < n.t + 0.05
					local fade = math.clamp((t - appear) / 0.2, 0, 1)
					local isNext = i == nextI
					local dim = isNext and 0 or 0.45
					e.head.BackgroundTransparency = 1 - fade * (1 - dim)
					e.num.TextTransparency = 1 - fade * (1 - dim)
					e.headStroke.Transparency = 1 - fade * (1 - dim)
					e.headStroke.Thickness = isNext and 3 or 2
					e.ringStroke.Transparency = isNext and 0 or 0.6
					if e.link then
						-- a line leads from each waiting note to this one; it goes once the
						-- note it starts from is hit. The way on from the next note is brightest.
						local fromNext = (i - 1) == nextI
						local gone = judged[i - 1] ~= nil
						e.link.BackgroundTransparency = gone and 1 or (1 - fade * (fromNext and 0.8 or 0.4))
						e.linkTip.Transparency = e.link.BackgroundTransparency
					end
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
					unbuild(i)
				end
			end
		end
		if t > map.length + 0.25 then
			done = true
			finished:Fire()
		end
	end)

	-- how to play: a card for the first runs of a session, then the clock starts
	local seen = player:GetAttribute("RhythmHowToSeen") or 0
	if seen < (Rh.HowToRuns or 3) then
		player:SetAttribute("RhythmHowToSeen", seen + 1)
		local card = UI.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.6), ZIndex = 20, Parent = field })
		UI.text("Title", "How to craft", { Position = UDim2.fromOffset(20, 16), Size = UDim2.new(1, -40, 0, 30), ZIndex = 21, Parent = card })
		local pressWord = UI.isGamepad() and "Press A (or R2)" or (UI.isTouch() and "Tap the circle" or "Click it (or press Z / X)")
		local lines = {
			"A ring closes in on each circle. " .. pressWord .. " the moment the ring touches the circle's edge.",
			"Circles come on the beat. Listen to the drum and watch the edge of the board pulse; a 3, 2, 1 count starts the run.",
			"The brightest circle is the next one. A line with an arrow shows where to go after it.",
			"Slides: press on the head, keep holding and follow the ball. Spinners: hold and circle around the middle.",
			"The bar under the board shows each hit: left of centre was early, right was late.",
		}
		UI.text("Body", table.concat(lines, "\n\n"), { Position = UDim2.fromOffset(20, 56), Size = UDim2.new(1, -40, 1, -120), TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 21, Parent = card })
		local go = Instance.new("BindableEvent")
		local btn = UI.button("BEGIN", function() go:Fire() end, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), ZIndex = 21, Parent = card }, "primary")
		for _, d in ipairs(btn:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = 22 end end
		local keyConn = UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.Z or input.KeyCode == Enum.KeyCode.X or input.KeyCode == Enum.KeyCode.ButtonA
				or input.KeyCode == Enum.KeyCode.Return then
				go:Fire()
			end
		end)
		-- never long enough to make the server think the run went stale
		task.delay(Rh.HowToSeconds or 12, function() go:Fire() end)
		go.Event:Wait()
		keyConn:Disconnect()
		card:Destroy()
	end
	t0 = os.clock()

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
	}, { maxCombo = state.maxCombo, accuracy = state.points / (Rh.Points.Perfect * math.max(1, #map.notes)),
		-- mean timing error of the hits (s; below 0 = early), for the end screen's tip
		meanErr = state.errN > 0 and state.errSum / state.errN or nil, hits = state.errN }
end

return G
]==========])
patch("ServerScriptService", "CraftFramework", {
	{ [==========[	RS.discover(player)
	local out = { id = outId, count = rec.outputQty, boxed = boxed, grade = grade, score = math.floor(score + 0.5), recipe = rec.id }
	for kk, v in pairs(extra) do out[kk] = v end
	return true, out
]==========], [==========[	RS.discover(player)
	local out = { id = outId, count = rec.outputQty, boxed = boxed, grade = grade, score = math.floor(score + 0.5), recipe = rec.id }
	-- personal best per recipe (kept in the book, so it saves with it)
	if run.map and k.book then
		k.book.best = type(k.book.best) == "table" and k.book.best or {}
		local prev = tonumber(k.book.best[rec.id]) or 0
		if out.score > prev then k.book.best[rec.id] = out.score end
		out.best, out.prevBest = math.max(prev, out.score), prev
	end
	for kk, v in pairs(extra) do out[kk] = v end
	return true, out
]==========] }
})
patch("ServerScriptService", "RecipeService", {
	{ [==========[	local b = book(player)
	if not b then return nil end
	return { known = b.known, new = b.new, flags = b.flags }
end

]==========], [==========[	local b = book(player)
	if not b then return nil end
	return { known = b.known, new = b.new, flags = b.flags, best = type(b.best) == "table" and b.best or {} }
end

]==========] }
})
patch("StarterPlayer.StarterPlayerScripts", "CraftBookClient", {
	{ [==========[-- State from the server
---------------------------------------------------------------------------
local book = { known = {}, new = {}, flags = {} }
local boxes = {}
local queue = nil
]==========], [==========[-- State from the server
---------------------------------------------------------------------------
local book = { known = {}, new = {}, flags = {}, best = {} }
local boxes = {}
local queue = nil
]==========] },
	{ [==========[	if ok and type(st) == "table" then
		book = st.book or book
		boxes = st.boxes or {}
		queue = st.queue
]==========], [==========[	if ok and type(st) == "table" then
		book = st.book or book
		book.best = book.best or {}
		boxes = st.boxes or {}
		queue = st.queue
]==========] },
	{ [==========[local actionNote = UI.text("Small", "", { Position = UDim2.fromOffset(0, 530), Size = UDim2.new(1, 0, 0, 40), TextWrapped = true, TextColor3 = UI.Color.Danger, Parent = right })
local boxBtn = UI.button("Collection box", nil, { Position = UDim2.fromOffset(0, 580), Size = UDim2.new(1, 0, 0, 36), Visible = false, Parent = right })

-- BOTTOM: the bulk queue
]==========], [==========[local actionNote = UI.text("Small", "", { Position = UDim2.fromOffset(0, 530), Size = UDim2.new(1, 0, 0, 40), TextWrapped = true, TextColor3 = UI.Color.Danger, Parent = right })
local boxBtn = UI.button("Collection box", nil, { Position = UDim2.fromOffset(0, 580), Size = UDim2.new(1, 0, 0, 36), Visible = false, Parent = right })
-- practice: the same minigame at your difficulty, free (no materials, XP or item)
local practiceBtn = UI.button("Practice (free)", nil, { Position = UDim2.fromOffset(0, 626), Size = UDim2.new(1, 0, 0, 34), Visible = false, Parent = right })

-- BOTTOM: the bulk queue
]==========] },
	{ [==========[		info.Text = "You haven't learned this recipe yet."
		singleBtn.Visible, bulkBtn.Visible, qtyRow.Visible = false, false, false
		matsTitle.Visible = false
		return
]==========], [==========[		info.Text = "You haven't learned this recipe yet."
		singleBtn.Visible, bulkBtn.Visible, qtyRow.Visible = false, false, false
		practiceBtn.Visible = false
		matsTitle.Visible = false
		return
]==========] },
	{ [==========[	matsTitle.Visible = true
	singleBtn.Visible, bulkBtn.Visible, qtyRow.Visible = not rec.bulkOnly, true, true
	-- bulk-only recipes: one full-width Craft button (queue of the chosen quantity)
	if rec.bulkOnly then
]==========], [==========[	matsTitle.Visible = true
	singleBtn.Visible, bulkBtn.Visible, qtyRow.Visible = not rec.bulkOnly, true, true
	practiceBtn.Visible = not rec.bulkOnly and rec.minigame == "rhythm"
	-- bulk-only recipes: one full-width Craft button (queue of the chosen quantity)
	if rec.bulkOnly then
]==========] },
	{ [==========[			(lvl >= req and UI.Color.Ink or UI.Color.Alarm):ToHex(), rec.skill, req, lvl, math.floor(xp + 0.5), math.floor(xp * Recipes.bulkXPShare(rec) + 0.5),
			mg, secs, diff, rec.baseCraftTime, (st and st.name or stKind):lower())
	end
	-- gem sockets (rings and amulets)
]==========], [==========[			(lvl >= req and UI.Color.Ink or UI.Color.Alarm):ToHex(), rec.skill, req, lvl, math.floor(xp + 0.5), math.floor(xp * Recipes.bulkXPShare(rec) + 0.5),
			mg, secs, diff, rec.baseCraftTime, (st and st.name or stKind):lower())
		if rec.minigame == "rhythm" and book.best[rec.id] then
			info.Text ..= ("\nYour best: %d"):format(book.best[rec.id])
		end
	end
	-- gem sockets (rings and amulets)
]==========] },
	{ [==========[	local reduce = UI.Settings.ReduceFlashing
	local d = def(res.id)
	UI.text("Title", rec.minigame == "rhythm" and "Finished" or "Forged", { Position = UDim2.fromOffset(24, 16), Size = UDim2.new(1, -48, 0, 44), Parent = endScreen })
	local lines = {}
	table.insert(lines, ("Score  %d"):format(res.score or 0))
]==========], [==========[	local reduce = UI.Settings.ReduceFlashing
	local d = def(res.id)
	UI.text("Title", res.practice and "Practice" or (rec.minigame == "rhythm" and "Finished" or "Forged"), { Position = UDim2.fromOffset(24, 16), Size = UDim2.new(1, -48, 0, 44), Parent = endScreen })
	local lines = {}
	table.insert(lines, ("Score  %d"):format(res.score or 0))
]==========] },
	{ [==========[		if res.counts then
			table.insert(lines, ("Perfect %d · Great %d · Good %d · Miss %d"):format(res.counts.Perfect or 0, res.counts.Great or 0, res.counts.Good or 0, res.counts.Miss or 0))
		end
	elseif res.parts then
]==========], [==========[		if res.counts then
			table.insert(lines, ("Perfect %d · Great %d · Good %d · Miss %d"):format(res.counts.Perfect or 0, res.counts.Great or 0, res.counts.Good or 0, res.counts.Miss or 0))
		end
		-- a timing tip from the hits' average error
		if res.timing and (res.hits or 0) >= 3 then
			local ms = math.floor(math.abs(res.timing) * 1000 + 0.5)
			table.insert(lines, ms < 15 and "Timing: well centred on the beat"
				or ("Timing: about %d ms %s on average, so press a touch %s"):format(ms, res.timing < 0 and "early" or "late", res.timing < 0 and "later" or "sooner"))
		end
		if res.best and not res.practice then
			table.insert(lines, (res.score or 0) > (res.prevBest or 0) and (res.prevBest or 0) > 0 and ("New personal best (was %d)"):format(res.prevBest)
				or ("Your best  %d"):format(res.best))
		end
	elseif res.parts then
]==========] },
	{ [==========[		local g = res.grade
		local idx = g and table.find(G.Order, g) or 2
		nameText.Text = (d and d.name or res.id) .. ((res.count or 1) > 1 and (" ×" .. res.count) or "") .. ((res.boxed or 0) > 0 and " (in the collection box)" or "")
		sound(R.Sounds.Reveal, 0.8 + idx * 0.12, 0.5)
		-- the grade reveal: the wedges count up one at a time, then the word
]==========], [==========[		local g = res.grade
		local idx = g and table.find(G.Order, g) or 2
		nameText.Text = res.practice and "Practice run: nothing was used or made" or (d and d.name or res.id) .. ((res.count or 1) > 1 and (" ×" .. res.count) or "") .. ((res.boxed or 0) > 0 and " (in the collection box)" or "")
		sound(R.Sounds.Reveal, 0.8 + idx * 0.12, 0.5)
		-- the grade reveal: the wedges count up one at a time, then the word
]==========] },
	{ [==========[	win.Visible = false
	UI.setOverlay("CraftBook", false)
	local inputs
	if info.minigame == "rhythm" then
		local map = RM.build(info.seed, Recipes.rhythmParams(info.difficulty))
]==========], [==========[	win.Visible = false
	UI.setOverlay("CraftBook", false)
	local inputs, stats
	if info.minigame == "rhythm" then
		local map = RM.build(info.seed, Recipes.rhythmParams(info.difficulty))
]==========] },
	{ [==========[	if info.minigame == "rhythm" then
		local map = RM.build(info.seed, Recipes.rhythmParams(info.difficulty))
		inputs = RhythmGame.play({
			parent = root, map = map, itemId = Recipes.previewId(rec, gem), title = "Crafting · " .. Recipes.itemName(Recipes.previewId(rec, gem)),
			steps = R.AssemblySteps[rec.category] or R.AssemblySteps.default, reduceFlashing = UI.Settings.ReduceFlashing,
]==========], [==========[	if info.minigame == "rhythm" then
		local map = RM.build(info.seed, Recipes.rhythmParams(info.difficulty))
		inputs, stats = RhythmGame.play({
			parent = root, map = map, itemId = Recipes.previewId(rec, gem), title = "Crafting · " .. Recipes.itemName(Recipes.previewId(rec, gem)),
			steps = R.AssemblySteps[rec.category] or R.AssemblySteps.default, reduceFlashing = UI.Settings.ReduceFlashing,
]==========] },
	{ [==========[	local okF, res = craftRemote:InvokeServer("CraftFinish", inputs)
	if okF and type(res) == "table" then
		reveal(res, rec)
	else
]==========], [==========[	local okF, res = craftRemote:InvokeServer("CraftFinish", inputs)
	if okF and type(res) == "table" then
		if stats then res.timing, res.hits = stats.meanErr, stats.hits end
		if res.best then book.best[rec.id] = res.best end
		reveal(res, rec)
	else
]==========] },
	{ [==========[	end
end
singleBtn.Activated:Connect(function() task.spawn(singleCraft) end)
bulkBtn.Activated:Connect(bulkCraft)
]==========], [==========[	end
end
-- a practice run: built and scored here only; the server is never asked, so it
-- can't give anything, and it costs nothing
local function practice()
	local rec, gem = sel.recipe, sel.gem
	if busy or not rec or rec.minigame ~= "rhythm" then return end
	busy = true
	local part = station.part
	win.Visible = false
	UI.setOverlay("CraftBook", false)
	local diff = Recipes.difficulty(rec, level(rec.skill), gem)
	local map = RM.build(Random.new():NextInteger(1, 2 ^ 30), Recipes.rhythmParams(diff))
	local inputs, stats = RhythmGame.play({
		parent = root, map = map, itemId = Recipes.previewId(rec, gem), title = "Practice · " .. Recipes.itemName(Recipes.previewId(rec, gem)),
		steps = R.AssemblySteps[rec.category] or R.AssemblySteps.default, reduceFlashing = UI.Settings.ReduceFlashing,
	})
	local res = inputs and RM.score(map, (RM.clean(map, inputs)))
	if res then
		reveal({ practice = true, id = Recipes.previewId(rec, gem), score = math.floor(res.score + 0.5), accuracy = res.accuracy,
			maxCombo = res.maxCombo, notes = res.notes, counts = res.counts, timing = stats and stats.meanErr, hits = stats and stats.hits }, rec)
	end
	busy = false
	if part and station.part == part then openBook(part, station.kind) end
end
practiceBtn.Activated:Connect(function() task.spawn(practice) end)
singleBtn.Activated:Connect(function() task.spawn(singleCraft) end)
bulkBtn.Activated:Connect(bulkCraft)
]==========] }
})
print("[ElysiumRhythm] " .. table.concat(report, "; "))
game:GetService("ReplicatedStorage"):SetAttribute("_RhythmInstall", table.concat(report, "; "))

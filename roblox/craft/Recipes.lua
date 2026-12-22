-- Elysium: Ringbearers — the shared crafting framework's recipe data and formulas (shared)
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
--   minigame (rhythm | forge | jewel | smelt), hits, gems,
--   also { skill, level, xp }: a second craft the work asks for and teaches (metal and hide in one piece)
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
	MedHelm = "Armor", MedCuirass = "Armor", MedGauntlets = "Armor", MedGreaves = "Armor", MedBoots = "Armor",
	DexHelm = "Armor", DexCuirass = "Armor", DexBracers = "Armor", DexGreaves = "Armor", DexBoots = "Armor",
	ArcaneCrown = "Armor", ArcaneRobe = "Armor", ArcaneCuffs = "Armor", ArcaneLeggings = "Armor", ArcaneShoes = "Armor",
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
			minigame = "rhythm", unlockSources = e.unlock or { { type = "starter" } }, baseCraftTime = e.time, also = e.also,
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

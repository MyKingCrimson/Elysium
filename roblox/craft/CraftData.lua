-- Elysium: Ringbearers — crafting items, levels and formulas (shared)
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

-- Extensions: other modules (Recipes) add item families that resolve on demand
-- (graded crafted items, recipe scrolls), with their market category and guide value.
--   D.extend({ resolve = fn(id) -> def|nil, category = fn(id) -> string|nil, guide = fn(id) -> number|nil })
D.extensions = {}
function D.extend(ext) table.insert(D.extensions, ext) end

local resolved = {}
function D.resolve(id)
	local r = resolved[id]
	if r ~= nil then return r or nil end
	local info = D.parse(id)
	if not info then
		for _, ext in ipairs(D.extensions) do
			local def = ext.resolve and ext.resolve(id)
			if def then
				resolved[id] = def
				return def
			end
		end
		return nil -- not cached: ids can come from clients
	end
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
		def.icon = T.icon or (T.tool == "Pickaxe" and "pick" or (T.tool == "Hammer" and "hammer" or "hatchet")) -- [ElysiumSkills] T.icon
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
		def.stats = { Armor = stats.Armor, Poise = stats.Poise, Speed = stats.Speed, Ward = stats.Ward, Resolve = stats.Resolve }
		-- Each metal has its own set of models per combat cut (ItemModels: <Metal>Helm, <Metal>DexHelm,
		-- <Metal>ArcaneTorso...); a socketed gem colours its sockets. Metals without a set fall back to
		-- the plate set tinted by `color`.
		local set = info.mat .. (T.armorCut or "")
		def.look = { style = "plate", color = hex(M.color), trim = hex(M.color):Lerp(Color3.new(0, 0, 0), 0.35),
			set = set, helm = set .. "Helm", socket = true, gem = gem and hex(gem.color) or nil }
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
	for _, ext in ipairs(D.extensions) do
		local g = ext.guide and ext.guide(id)
		if g then return g end
	end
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
	for _, ext in ipairs(D.extensions) do
		local c = ext.category and ext.category(id)
		if c then return c end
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

-- [MiningJuice] which heat (0 = Cold) a combo reaches
function D.heatOf(combo)
	local H = C.Mining.Active.Juice.Heat
	local tier = 0
	for i, h in ipairs(H) do
		if (combo or 0) >= h.combo then tier = i - 1 end
	end
	return tier
end

-- seconds from the nearest moment the spot's ring closes (math.huge before the first close)
function D.ringOff(spot, t)
	local P = C.Mining.Active.Juice.RingPeriod
	local u = (t - spot.t0) / P
	if u < 0.5 then return math.huge end
	return math.abs(u - math.floor(u + 0.5)) * P
end

function D.critChance(level, heat)
	local J = C.Mining.Active.Juice
	return math.min(J.CritMax, J.CritBase + J.CritPerLevel * (level or 1)) + (J.CritPerHeat or 0) * (heat or 0)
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
	-- hits = 0: a smelt (furnace) run, heat then quench with no hammer phase
	if hits > 0 then t = plan.beats[hits].t + M.Hammer.Interval end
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
	if #plan.beats == 0 then return 0, {} end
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
	if #plan.beats == 0 then -- smelt run: heat and quench share the weight
		local w = M.Heat.Weight + M.Quench.Weight
		return (heat * M.Heat.Weight + q * M.Quench.Weight) / w * 100, { heat = heat, quench = q }
	end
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
	if grade == "Mythic" and (score < G.MythicMinScore or level < (G.MythicMinLevel or 0)
		or level < recipeLevel + (G.MythicLevelOverReq or 0)) then grade = "Masterwork" end
	return grade, v
end

---------------------------------------------------------------------------
-- Hook into ItemData: base items get merged, forged ids resolve on demand
---------------------------------------------------------------------------
-- equipTable (EquipmentData.Items, optional): forged armor, rings and amulets
-- resolve there too, so the equipment code can wear and save them.
local WEARABLE = { armor = true, ring = true, accessory = true }
function D.install(itemTable, equipTable)
	D.baseItems = itemTable -- the hand-written items (rawget only), for extensions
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

-- Elysium: Ringbearers — skill formulas and hunting items (shared)
-- Put this ModuleScript in ReplicatedStorage.Skills, named "SkillData".
--
-- Formulas the server decides with and the client previews with: levels per
-- skill (same curve as Mining/Smithing, with a per-skill speed), stat
-- bonuses, scaling tags, the combat-XP level penalty and equipment gates.
--
-- SkillData.install(Items) is called by ItemData ([ElysiumSkills] patch). It
-- adds the hunting materials and registers them with the Trade Ledger
-- (CraftConfig.ByProducts, which the market treats as materials), and adds
-- the skill-gated body implants to BodyData.

local Skills = script.Parent
local K = require(Skills:WaitForChild("SkillConfig"))

local D = { K = K }

local function hex(s) return Color3.fromHex(s) end

---------------------------------------------------------------------------
-- XP curve (CraftData's, read from CraftConfig so the two never drift)
---------------------------------------------------------------------------
local curve = K.Skills.Curve
do
	local craft = Skills.Parent:FindFirstChild("Craft")
	local cfg = craft and craft:FindFirstChild("CraftConfig")
	if cfg then
		local ok, C = pcall(require, cfg)
		if ok and C and C.Skills and C.Skills.Curve then curve = C.Skills.Curve end
	end
end
local XP = { [1] = 0 }
do
	local pts = 0
	for l = 1, K.Skills.MaxLevel - 1 do
		pts += math.floor(l + curve.A * 2 ^ (l / curve.B))
		XP[l + 1] = math.floor(pts / curve.D)
	end
end
D.XPTable = XP

local function speed(skill) return K.Skills.Speed[skill] or 1 end

-- [ElysiumMastery] a fighter's level with a weapon, from its own level and its class level
function D.mastery(ownLevel, classLevel)
	local own = K.Mastery.Own
	return math.floor(own * ownLevel + (1 - own) * classLevel)
end

-- XP needed to reach level l in this skill
function D.xpForLevel(skill, l)
	l = math.clamp(l, 1, K.Skills.MaxLevel)
	return math.ceil(XP[l] / speed(skill))
end

function D.levelForXp(skill, xp)
	local v = (xp or 0) * speed(skill)
	local lo, hi = 1, K.Skills.MaxLevel
	while lo < hi do
		local mid = math.ceil((lo + hi) / 2)
		if XP[mid] <= v then lo = mid else hi = mid - 1 end
	end
	return lo
end

-- 0..1 progress through the current level
function D.progress(skill, xp)
	local l = D.levelForXp(skill, xp)
	if l >= K.Skills.MaxLevel then return 1, l end
	local a, z = D.xpForLevel(skill, l), D.xpForLevel(skill, l + 1)
	return math.clamp((xp - a) / math.max(1, z - a), 0, 1), l
end

---------------------------------------------------------------------------
-- Stat bonuses
---------------------------------------------------------------------------
function D.bonus(skill, stat, level)
	local c = K.Curves[skill] and K.Curves[skill][stat]
	if not c then return 0 end
	local t = math.clamp(((level or 1) - 1) / (K.Skills.MaxLevel - 1), 0, 1)
	return c.Max * t ^ (c.Exp or 1)
end

-- every bonus of a skill at a level, for menus: { {stat, value, text} }
local STAT_TEXT = {
	Strength = {
		{ "Damage", "STR-scaled damage +%d%%" }, { "Carry", "Carry limit +%d%%" }, { "Poise", "Poise (stagger, knockback) +%d%%" },
	},
	Dexterity = {
		{ "Damage", "DEX-scaled damage +%d%%" }, { "AttackSpeed", "DEX weapon attack speed +%.1f%%" },
		{ "RunSpeed", "Run speed on foot +%.1f%%" }, { "Stamina", "Resolve recovery +%d%%" },
	},
	Magic = {
		{ "Damage", "Spell damage +%d%%" }, { "Cost", "Spell mana cost -%d%%" }, { "Effect", "Heals, shields, durations +%d%%" },
	},
	Hunting = {
		{ "Yield", "Extra parts per skin +%.2f" }, { "Rare", "Rare part chance +%d%%" },
	},
}
function D.bonusLines(skill, level)
	local out = {}
	for _, e in ipairs(STAT_TEXT[skill] or {}) do
		local v = D.bonus(skill, e[1], level)
		local shown = e[1] == "Yield" and v or v * 100
		if e[2]:find("%%d") then shown = math.floor(shown + 0.5) end -- %d needs a whole number
		table.insert(out, { stat = e[1], value = v, text = e[2]:format(shown) })
	end
	return out
end

---------------------------------------------------------------------------
-- Scaling tags
---------------------------------------------------------------------------
-- normalises { STR = 60, DEX = 40 } to shares { Strength = 0.6, Dexterity = 0.4 }
function D.shares(tag)
	if type(tag) ~= "table" then return nil end
	local total, out = 0, {}
	for k, v in pairs(tag) do
		if K.Skills.TagSkill[k] and type(v) == "number" and v > 0 then total += v end
	end
	if total <= 0 then return nil end
	for k, v in pairs(tag) do
		local skill = K.Skills.TagSkill[k]
		if skill and type(v) == "number" and v > 0 then out[skill] = (out[skill] or 0) + v / total end
	end
	return out
end

-- tag of a combat weapon, shifted toward MAG for magic metals (forged item def optional)
function D.weaponTag(weaponName, itemDef)
	local base = K.Tags.Weapons[weaponName] or K.Tags.Classes[weaponName]
	if not base then return nil end
	local tag = table.clone(base)
	local mat = itemDef and itemDef.craft and itemDef.craft.mat
	if mat then
		local craft = Skills.Parent:FindFirstChild("Craft")
		local cfg = craft and craft:FindFirstChild("CraftConfig")
		local ok, C = false, nil
		if cfg then ok, C = pcall(require, cfg) end
		local m = ok and C and C.Materials and C.Materials[mat]
		local aff = m and m.props and m.props[5] or 0
		local MM = K.Tags.MagicMetal
		if aff >= MM.MinAffinity then
			local magShare = aff / 100 * MM.AffinityShare -- of the whole tag
			local total = 0
			for _, v in pairs(tag) do total += v end
			for k, v in pairs(tag) do tag[k] = v * (1 - magShare) end
			tag.MAG = (tag.MAG or 0) + total * magShare
		end
	end
	return tag
end

-- damage multiplier for an attack with these shares and skill levels
function D.damageMul(shares, levels, pvp)
	if not shares then return 1 end
	local m = 0
	for skill, share in pairs(shares) do
		m += share * (1 + D.bonus(skill, "Damage", levels[skill] or 1))
	end
	if pvp then m = 1 + (m - 1) * K.PvPDamageScale end
	return m
end

---------------------------------------------------------------------------
-- Combat XP level penalty
---------------------------------------------------------------------------
function D.levelPenalty(skillLevel, targetLevel)
	local P = K.CombatXP.LevelPenalty
	local below = (skillLevel or 1) - (targetLevel or 1)
	if below <= P.From then return 1 end
	local t = math.clamp((below - P.From) / math.max(1, P.Span), 0, 1)
	return 1 - P.Max * t
end

---------------------------------------------------------------------------
-- Equipment gates: returns { [skill] = level } or nil
---------------------------------------------------------------------------
-- forged armour type -> the skill that gates it: Strength cut, Dexterity cut, Arcane cut
local ARMOUR_TYPES = {
	Helm = "Strength", Cuirass = "Strength", Gauntlets = "Strength", Greaves = "Strength", Sabatons = "Strength",
	MedHelm = "Strength", MedCuirass = "Strength", MedGauntlets = "Strength", MedGreaves = "Strength", MedBoots = "Strength",
	DexHelm = "Dexterity", DexCuirass = "Dexterity", DexBracers = "Dexterity", DexGreaves = "Dexterity", DexBoots = "Dexterity",
	ArcaneCrown = "Magic", ArcaneRobe = "Magic", ArcaneCuffs = "Magic", ArcaneLeggings = "Magic", ArcaneShoes = "Magic",
}
function D.gateFor(id, def)
	if not def then return nil end
	if K.Gates.Items[id] then return K.Gates.Items[id] end
	if def.skillGate then return def.skillGate end
	local craft = def.craft
	if craft and craft.type and ARMOUR_TYPES[craft.type] then
		local lvl = K.Gates.ForgedArmour[craft.mat]
		if lvl and lvl > 1 then return { [ARMOUR_TYPES[craft.type]] = lvl } end
		return nil
	end
	local style = def.look and def.look.style
	local g = style and K.Gates.Style[style]
	if g and (def.kind == "armor") and g.lvl > 1 then return { [g.skill] = g.lvl } end
	return nil
end

-- ok, reason for a player whose levels are given
function D.meetsGate(gate, levels)
	if not gate then return true end
	for skill, lvl in pairs(gate) do
		if (levels[skill] or 1) < lvl then
			return false, ("Needs %s level %d."):format(K.Skills.Names[skill] or skill, lvl)
		end
	end
	return true
end

---------------------------------------------------------------------------
-- Knives
---------------------------------------------------------------------------
-- knife stats of an item def, or nil
function D.knifeOf(def)
	local craft = def and def.craft
	if not (craft and craft.type == "SkinningKnife") then return nil end
	local k = K.Knives[craft.mat]
	if not k then return nil end
	return { tier = k.tier, yield = k.yield, rare = k.rare, mat = craft.mat }
end

function D.skinSeconds(tier)
	local S = K.Hunting.SkinSeconds
	return math.clamp(S.Base / (1 + S.PerTier * ((tier or 1) - 1)), S.Min, S.Max)
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
local Items = {}
D.Items = Items
local USES_CREATURE = {}
for cid, c in pairs(K.Creatures) do
	for _, l in ipairs(c.loot or {}) do USES_CREATURE[l[1]] = USES_CREATURE[l[1]] or c.name end
	for _, r in ipairs(c.rare or {}) do USES_CREATURE[r[1]] = USES_CREATURE[r[1]] or c.name end
end
local LVL = {}
for _, c in pairs(K.Creatures) do
	for _, l in ipairs(c.loot or {}) do LVL[l[1]] = math.min(LVL[l[1]] or 99, c.huntLvl) end
	for _, r in ipairs(c.rare or {}) do LVL[r[1]] = math.min(LVL[r[1]] or 99, c.huntLvl) end
end

for id, m in pairs(K.Materials) do
	local from = USES_CREATURE[id]
	Items[id] = {
		name = m.name, kind = "material", rarity = m.rarity or "common", stack = 50, weight = m.weight or 0.5,
		icon = m.icon, iconColor = hex(m.color),
		caption = "Hunting · " .. (m.use or "Material"),
		desc = m.desc or ((from and ("Taken from a " .. from:lower() .. ". ") or "") .. "Used in " .. (m.use or "crafting") .. "."),
		craft = { cat = "hunting", lvl = LVL[id] or 1 }, -- listed in the admin menu's Crafting tab
		hunting = true,
	}
end

local installed = false
function D.install(itemTable)
	for id, def in pairs(Items) do rawset(itemTable, id, def) end
	if installed then return end
	installed = true
	-- the Trade Ledger: CraftData treats ByProducts as tradeable materials with a guide value
	local craft = Skills.Parent:FindFirstChild("Craft")
	local data = craft and craft:FindFirstChild("CraftData")
	if data then
		local ok, CD = pcall(require, data)
		if ok and CD and CD.C and CD.C.ByProducts and CD.Items then
			for id, m in pairs(K.Materials) do
				CD.C.ByProducts[id] = CD.C.ByProducts[id] or { name = m.name, value = m.value, color = m.color, desc = m.desc, hunting = true }
				CD.Items[id] = CD.Items[id] or Items[id]
			end
		end
	end
	-- skill-gated implants in the Body menu (listed, not installable until upgrades exist)
	local body = Skills.Parent:FindFirstChild("BodyData")
	if body then
		local ok, B = pcall(require, body)
		if ok and B and B.Upgrades then
			for id, u in pairs(K.Gates.Implants) do
				if not B.Upgrades[id] then
					local copy = table.clone(u)
					copy.id = id
					copy.tint = hex(u.tint)
					local req = {}
					for skill, lvl in pairs(u.skill or {}) do table.insert(req, ("%s %d"):format(K.Skills.Names[skill] or skill, lvl)) end
					copy.desc = u.desc .. (#req > 0 and (" Requires " .. table.concat(req, ", ") .. ".") or "")
					B.Upgrades[id] = copy
				end
			end
		end
	end
end

return D

-- Elysium: Ringbearers — fighting styles (shared)
-- Put this ModuleScript in ReplicatedStorage, named "FightingStyles".
--
-- Since the animation overhaul every weapon has ONE fixed moveset
-- (ReplicatedStorage.Movesets, picked by WeaponData.<weapon>.Moveset), so a
-- weapon no longer has styles to choose from: the old rare styles became
-- weapons of their own (Karambit, Rapier, Qiang, Battleaxe). Bare hands are
-- the exception. They have no item, so the fist styles (Pugilism, Tavern
-- Brawler, Eight Limbs) are still learned ("Style:<id>", see StyleService) and
-- picked in the Fighting Styles menu (K).
--
-- This module keeps the old interface for StyleService, StyleClient,
-- LimbService and the combat scripts:
--   F.Styles, F.ById, F.ByWeapon, F.BaseOf, F.WeaponOrder
--   F.resolve(weapon, styleId)   WeaponData-shaped table for the weapon (fists: in that style)
--   F.styleOf(char, weapon), F.pose(kind, weapon, char), F.zoneOf(moveId), F.knows(...)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local MOVESETS = require(ReplicatedStorage:WaitForChild("Movesets"))

local F = {}

F.CFG = {
	ProficiencyPrefix = "Style:", -- c.proficiencies["Style:EightLimbs"] = true
	StudioUnlocksAll = true, -- in Studio every style can be picked, for testing
	Attribute = "FightStyle", -- character attribute: fist style in use (nil = Pugilism)
}

F.Styles = {}
F.ById = {}
F.ByWeapon = {} -- [weapon] = { styles in menu order }
F.BaseOf = {} -- [weapon] = base style id

local function add(weapon, set, base)
	local s = {
		id = set.id, weapon = weapon, base = base or nil, rarity = set.rarity or "common",
		name = set.name, origin = set.origin, desc = set.desc, Chain = #set.Light,
		Guard = set.Guard, Idle = set.Idle,
	}
	table.insert(F.Styles, s)
	F.ById[s.id] = s
	F.ByWeapon[weapon] = F.ByWeapon[weapon] or {}
	table.insert(F.ByWeapon[weapon], s)
	if base then F.BaseOf[weapon] = s.id end
end

for _, name in ipairs(WEAPONS.All) do
	local set = MOVESETS.get(WEAPONS[name].Moveset)
	if set then add(name, set, true) end
end
do
	local fists = {}
	for _, id in ipairs(MOVESETS.Order) do
		local set = MOVESETS.Sets[id]
		if set.fists then table.insert(fists, set) end
	end
	local rank = { common = 1, uncommon = 2, rare = 3 }
	table.sort(fists, function(a, b) return (rank[a.rarity] or 9) < (rank[b.rarity] or 9) end)
	for _, set in ipairs(fists) do add("Fists", set, set.id == WEAPONS.Fists.Moveset) end
end
-- the menu only lists what can be chosen: bare hands
F.WeaponOrder = { "Fists" }

function F.zoneOf(moveId)
	return MOVESETS.zoneOf(moveId)
end

local cache = {}
-- A WeaponData-shaped table for this weapon (bare hands: in this style).
function F.resolve(weaponName, styleId)
	local base = WEAPONS[weaponName]
	if not base then return nil end
	local set = MOVESETS.forWeapon(base, styleId)
	if not set or set.id == base.Moveset then return base end
	local key = weaponName .. "@" .. set.id
	if cache[key] then return cache[key] end
	local out = table.clone(base)
	out.Moveset = set.id
	out.Style = set.id
	out.ParryBonus = set.ParryBonus or base.ParryBonus
	MOVESETS.fill(out)
	cache[key] = out
	return out
end

-- The style a character is fighting in with this weapon (nil = base).
function F.styleOf(char, weaponName)
	local id = char and char:GetAttribute(F.CFG.Attribute)
	local s = id and F.ById[id]
	if s and s.weapon == weaponName and not s.base then return s end
	return nil
end

-- The moveset a character fights with right now.
function F.movesetOf(char, weaponName)
	weaponName = weaponName or (char and char:GetAttribute("Weapon"))
	return MOVESETS.forWeapon(WEAPONS[weaponName], char and char:GetAttribute(F.CFG.Attribute))
end

-- Guard, Idle or Block pose for a character's weapon.
function F.pose(kind, weaponName, char)
	local set = F.movesetOf(char, weaponName)
	return set and set[kind]
end

-- Can this proficiency list use the style? (StyleService checks on the server)
function F.knows(proficiencies, styleId, isStudio)
	local s = F.ById[styleId]
	if not s then return false end
	if s.weapon == "Fists" and not (proficiencies and proficiencies.Fist) then return false end
	if s.base then return true end
	if isStudio and F.CFG.StudioUnlocksAll then return true end
	return proficiencies ~= nil and proficiencies[F.CFG.ProficiencyPrefix .. styleId] == true
end

return F

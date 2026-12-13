--!strict
-- Purpose: the one place that gives item models their painted materials (design system, 2-textures.md).
-- Dependencies: MaterialService (MaterialVariants named "Ely<Family>", made by ensure()).
-- Public API: ItemMaterials.Families, .ensure(), .familyOf(part, metal?), .apply(part, family), .dress(model, options?)

local MaterialService = game:GetService("MaterialService")

local ItemMaterials = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
export type Family = {
	base: Enum.Material, -- a part must carry this material for the variant to show
	metal: boolean,
	dyed: boolean?, -- true: the map is pale and the part's own colour is the dye
	like: Color3?, -- the plain colour older models used for this metal (for matching only)
	color: string, normal: string, roughness: string, -- asset ids, filled in after upload
}

local METAL, WOOD, LEATHER, FABRIC = Enum.Material.Metal, Enum.Material.Wood, Enum.Material.Leather, Enum.Material.Fabric
local SLATE, GLASS, MAIL, SAND, PLASTIC = Enum.Material.Slate, Enum.Material.Glass, Enum.Material.DiamondPlate, Enum.Material.Sand, Enum.Material.SmoothPlastic

local function family(base: Enum.Material, metal: boolean, like: string?, dyed: boolean?): Family
	return { base = base, metal = metal, dyed = dyed, like = like and Color3.fromHex(like) or nil, color = "", normal = "", roughness = "" }
end

ItemMaterials.CFG = {
	Folder = "ElysiumItemMaterials",
	Prefix = "Ely",
	StudsPerTile = 1.5, -- 512 px maps: about 340 px per stud, items are seen in the hand
	MetalnessMap = "", -- one white map shared by every true metal
	OwnColourTint = Color3.new(1, 1, 1), -- part colour for families whose colour is painted in the map
	DressedAttribute = "ElyDressed",
	MetalAttribute = "ItemMetal", -- on a model: names the family of its metal parts
}
local CFG = ItemMaterials.CFG

ItemMaterials.Families = {
	Iron = family(METAL, true, "#6B6762"), Steel = family(METAL, true, "#C4C8D0"), Copper = family(METAL, true, "#C2733B"),
	Silver = family(METAL, true, "#D9DCE0"), Gold = family(METAL, true, "#C2A059"), CrimsonSteel = family(METAL, true, "#8F2E2E"),
	Lead = family(METAL, true, "#8E99A6"), ColdIron = family(METAL, true, "#5F7A8A"), Platinum = family(METAL, true, "#E0DDD4"),
	Electrum = family(METAL, true, "#D8CB8E"), Brass = family(METAL, true, "#BE9646"), Mithral = family(METAL, true, "#3A4250"),
	Adamantine = family(METAL, true, "#2B2A2C"), Mail = family(MAIL, true),
	Timber = family(WOOD, false), Leather = family(LEATHER, false), Cloth = family(FABRIC, false, nil, true),
	Rock = family(SLATE, false), Coal = family(SLATE, false), Bone = family(PLASTIC, false),
	Obsidian = family(GLASS, false), GlacialObsidian = family(GLASS, false), Gem = family(GLASS, false, nil, true),
	Vellum = family(FABRIC, false), Wax = family(PLASTIC, false), Food = family(SAND, false, nil, true),
} :: { [string]: Family }

-- What a part's plain material becomes when nothing more is known about it.
local BY_MATERIAL: { [Enum.Material]: string } = {
	[WOOD] = "Timber", [Enum.Material.WoodPlanks] = "Timber", [LEATHER] = "Leather", [FABRIC] = "Cloth",
	[SLATE] = "Rock", [MAIL] = "Mail", [SAND] = "Food", [GLASS] = "Gem",
}

---------------------------------------------------------------------------
-- Matching
---------------------------------------------------------------------------
local function distance(a: Color3, b: Color3): number
	return (a.R - b.R) ^ 2 + (a.G - b.G) ^ 2 + (a.B - b.B) ^ 2
end

local function nearestMetal(color: Color3): string
	local best, bestDistance = "Iron", math.huge
	for name, def in pairs(ItemMaterials.Families) do
		if def.like then
			local d = distance(color, def.like)
			if d < bestDistance then best, bestDistance = name, d end
		end
	end
	return best
end

-- The family a part should wear, or nil to leave it as it is (neon accents,
-- plain plastic with no hint). `metal` names the item's metal when it is known.
function ItemMaterials.familyOf(part: BasePart, metal: string?): string?
	local material = part.Material
	if material == METAL then
		return (metal and ItemMaterials.Families[metal] and metal) or nearestMetal(part.Color)
	end
	return BY_MATERIAL[material]
end

---------------------------------------------------------------------------
-- Applying
---------------------------------------------------------------------------
function ItemMaterials.apply(part: BasePart, familyName: string)
	local def = ItemMaterials.Families[familyName]
	if not def then return end
	part.Material = def.base
	part.MaterialVariant = CFG.Prefix .. familyName
	if not def.dyed then part.Color = CFG.OwnColourTint end
end

export type DressOptions = { metal: string?, force: boolean? }

-- Gives every part of an item model its painted material. Safe to call twice.
function ItemMaterials.dress(model: Instance, options: DressOptions?)
	if model:GetAttribute(CFG.DressedAttribute) and not (options and options.force) then return end
	local metal = (options and options.metal) or (model:GetAttribute(CFG.MetalAttribute) :: string?)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local name = (d:GetAttribute("ItemFamily") :: string?) or ItemMaterials.familyOf(d, metal)
			if name then ItemMaterials.apply(d, name) end
		end
	end
	model:SetAttribute(CFG.DressedAttribute, true)
end

-- Creates any missing MaterialVariant. Run once from the installer (edit mode)
-- so the variants are saved with the place; the server calls it again at start
-- so a place that lost them still shows painted items.
function ItemMaterials.ensure(): { string }
	local folder = MaterialService:FindFirstChild(CFG.Folder)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = CFG.Folder
		folder.Parent = MaterialService
	end
	local added = {}
	for name, def in pairs(ItemMaterials.Families) do
		local variantName = CFG.Prefix .. name
		if not folder:FindFirstChild(variantName) and def.color ~= "" then
			local variant = Instance.new("MaterialVariant")
			variant.Name = variantName
			variant.BaseMaterial = def.base
			variant.StudsPerTile = CFG.StudsPerTile
			variant.ColorMap, variant.NormalMap, variant.RoughnessMap = def.color, def.normal, def.roughness
			if def.metal then variant.MetalnessMap = CFG.MetalnessMap end
			variant.Parent = folder
			table.insert(added, name)
		end
	end
	table.sort(added)
	return added
end

return ItemMaterials

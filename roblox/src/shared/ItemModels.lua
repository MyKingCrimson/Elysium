--!strict
-- Purpose: turns an item definition into its mesh model: which model, which tint, sized to a body part, visor open or shut.
-- Dependencies: ItemModelData (generated), meshes in ReplicatedStorage.ItemMeshes (one MeshPart per mesh name, with a SurfaceAppearance).
-- Public API: ItemModels.CFG, .nameFor(def), .available(name), .build(def), .wear(def, bodyPart), .setHinge(model, open)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(script.Parent:WaitForChild("ItemModelData"))

local ItemModels = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
ItemModels.CFG = {
	Folder = "ItemMeshes", -- in ReplicatedStorage; streams with the place, so always check it exists
	TintSuffix = "_Tint", -- meshes painted pale, coloured by the item's metal, stone or dye
	HingeAttribute = "HingeOpen",
	-- Forged item types (CraftConfig.Smithing.Types) and the model each uses.
	Forged = {
		Pickaxe = "Pickaxe", Hammer = "Hammer", Hatchet = "Hatchet", Dagger = "Dagger", Sword = "Sword", Mace = "Mace",
		Spear = "Spear", Battleaxe = "Greataxe", Arrowheads = "Arrowheads", Helm = "PaladinHelm", Cuirass = "PaladinTorso",
		Gauntlets = "PaladinGlove", Greaves = "PaladinGreave",
	},
	-- The `icon` word older item data uses, and the model that replaces the drawn shape.
	Icon = {
		ore = "Ore", bar = "Bar", coin = "Coins", flask = "Flask", roll = "Bandage", bandage = "Bandage", loaf = "Ration",
		bag = "Satchel", ring = "Ring", pendant = "Pendant", amulet = "Pendant", charm = "Charm", cloak = "Cloak",
		pick = "Pickaxe", hatchet = "Hatchet", hammer = "Hammer", mace = "Mace", arrowheads = "Arrowheads",
		knife = "Dagger", blade = "Sword", armor_belt = "Belt",
	},
	-- Worn armour: slot and style (EquipmentData look.style) to the thumbnail model.
	Slot = { Helmet = "Helm", Chest = "Torso", Gloves = "Glove", Pants = "Greave", Boots = "Boot", Underarmor = "Torso" },
	-- Fantasy sets, one silhouette per armour class. The Warlord set is reached by an item's own `model` field.
	Style = { cloth = "Cloth", leather = "Ranger", mail = "Ashen", plate = "Paladin" },
	Helmet = { cloth = "LeatherHood", leather = "RangerHood", mail = "AshenHelm", plate = "PaladinHelm" },
	-- Items whose model is not the default of their icon.
	ById = { BagOfHolding = "BagOfHolding", Ore_Coal = "Coal", Ore_Obsidian = "ObsidianShard", Ore_GlacialObsidian = "GlacialShard" },
}
local CFG = ItemModels.CFG

export type ItemDef = { [string]: any }

---------------------------------------------------------------------------
-- Which model
---------------------------------------------------------------------------
local function armourName(def: ItemDef): string?
	local look = def.look
	local style = look and look.style
	if not (def.slot and style) then return nil end
	if def.slot == "Helmet" then return CFG.Helmet[style] end
	local piece, family = CFG.Slot[def.slot], CFG.Style[style]
	return piece and family and (family .. piece) or nil
end

-- The model an item shows as, or nil when it has none yet (the caller keeps
-- its old drawing: nothing that works today depends on a mesh being present).
function ItemModels.nameFor(def: ItemDef): string?
	local craft = def.craft
	local name = (def.id and CFG.ById[def.id])
		or (craft and craft.ore and CFG.ById["Ore_" .. craft.ore])
		or (craft and craft.type and CFG.Forged[craft.type])
		or (def.model and Data[def.model] and def.model)
		or (craft and craft.cat == "gem" and (def.cut and "CutGem" or "RoughGem"))
		or armourName(def)
		or (def.icon and CFG.Icon[def.icon])
	return (name and Data[name]) and name or nil
end

local function folder(): Instance?
	return ReplicatedStorage:FindFirstChild(CFG.Folder)
end

function ItemModels.available(name: string): boolean
	local meshes, data = folder(), Data[name]
	if not (meshes and data) then return false end
	for _, meshName in ipairs(data.meshes) do
		if not meshes:FindFirstChild(meshName) then return false end
	end
	return true
end

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------
local function tintOf(def: ItemDef): Color3?
	local look = def.look
	return def.iconColor or (look and look.color) or nil
end

local function cloneMeshes(name: string, tint: Color3?): Model?
	local meshes = folder()
	if not (meshes and ItemModels.available(name)) then return nil end
	local model = Instance.new("Model")
	model.Name = name
	for _, meshName in ipairs(Data[name].meshes) do
		local part = (meshes :: Instance):FindFirstChild(meshName) :: BasePart
		local copy = part:Clone()
		copy.Anchored = true
		copy.CanCollide, copy.CanTouch, copy.CanQuery = false, false, false
		copy.Massless = true
		if tint and string.sub(meshName, -#CFG.TintSuffix) == CFG.TintSuffix then
			local surface = copy:FindFirstChildOfClass("SurfaceAppearance")
			if surface then surface.Color = tint end
			copy.Color = tint -- shown where SurfaceAppearance is not drawn (thumbnails, lowest quality)
		end
		copy.Parent = model
		if not model.PrimaryPart then model.PrimaryPart = copy end
	end
	return model
end

-- A free-standing model of the item (thumbnail, hand, ground), or nil.
function ItemModels.build(def: ItemDef): Model?
	local name = ItemModels.nameFor(def)
	return name and cloneMeshes(name, tintOf(def)) or nil
end

-- A model sized and welded to one body part of the wearer. Unit models are
-- built around a 1 x 1 x 1 part, so scaling by the part's own size fits a
-- Dwarf, a Human, a Vampire and a Werewolf alike. mirror = true for a left limb.
function ItemModels.wear(name: string, bodyPart: BasePart, tint: Color3?, mirror: boolean?): Model?
	local data = Data[name]
	if not (data and data.unit) then return nil end
	local model = cloneMeshes(name, tint)
	if not model then return nil end
	local size = bodyPart.Size
	for _, d in ipairs(model:GetChildren()) do
		if d:IsA("MeshPart") then
			local offset = d.Position -- unit space: the body part's centre is the origin
			d.Size = Vector3.new(d.Size.X * size.X, d.Size.Y * size.Y, d.Size.Z * size.Z)
			local turn = mirror and CFrame.Angles(0, math.pi, 0) or CFrame.identity
			d.CFrame = bodyPart.CFrame * turn * CFrame.new(offset.X * size.X, offset.Y * size.Y, offset.Z * size.Z)
			d.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = bodyPart, d
			weld.Parent = d
		end
	end
	model:SetAttribute("UnitScale", size)
	return model
end

---------------------------------------------------------------------------
-- Hinged pieces (a visor up or down). Looks only: no stat reads this.
---------------------------------------------------------------------------
local AXES = { X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis }

function ItemModels.setHinge(model: Model, open: boolean)
	local data = Data[model.Name]
	local hinge = data and data.hinge
	if not hinge or model:GetAttribute(CFG.HingeAttribute) == open then return end
	local root = model.PrimaryPart
	if not root then return end
	local scale = (model:GetAttribute("UnitScale") :: Vector3?) or Vector3.one
	local pivot = root.CFrame * CFrame.new(hinge.pivot * scale - root.CFrame:PointToObjectSpace(root.Position))
	local turn = CFrame.fromAxisAngle(AXES[hinge.axis], math.rad(open and hinge.open or -hinge.open))
	for _, d in ipairs(model:GetChildren()) do
		if d:IsA("BasePart") and string.find(d.Name, "_" .. hinge.piece, 1, true) then
			local weld = d:FindFirstChildOfClass("WeldConstraint")
			if weld then weld.Enabled = false end
			d.CFrame = pivot * turn * pivot:ToObjectSpace(d.CFrame)
			if weld then weld.Enabled = true end
		end
	end
	model:SetAttribute(CFG.HingeAttribute, open)
end

return ItemModels

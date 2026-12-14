--!strict
-- ClothWear: puts a flowing cloth (cape, coat skirt) on a character. It only attaches; ClothSim moves it.
-- Dependencies: ClothData, EquipmentData (slots and item looks). Called by ArmorVisuals.apply (server and previews).
-- Public API: ClothWear.available(kind), ClothWear.kindsFor(def) -> { kind }, ClothWear.attach(parent, char, kind, color, shadows), ClothWear.dress(parent, char, equipment, shadows)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(script.Parent:WaitForChild("ClothData"))
local Shapes = require(script.Parent:WaitForChild("ClothShapeData")) :: { [string]: { PinMid: Vector3, Across: Vector3, Columns: number, Rows: number } }
local EQ = require(script.Parent:WaitForChild("EquipmentData")) :: any

local ClothWear = {}

type Look = { kind: string?, color: Color3?, coat: boolean?, cape: boolean? }
type ItemDef = { look: Look? }

local function template(kind: string): MeshPart?
	local spec = Data.Kinds[kind]
	local folder = ReplicatedStorage:FindFirstChild(Data.Folder)
	local mesh = spec and folder and folder:FindFirstChild(spec.Mesh)
	return (mesh and mesh:IsA("MeshPart")) and mesh or nil
end

function ClothWear.available(kind: string): boolean
	return template(kind) ~= nil
end

-- Which cloths an item brings: cloaks and caped pieces a cape, coats a skirt.
function ClothWear.kindsFor(def: ItemDef?): { string }
	local look = def and def.look
	local kinds = {}
	if look then
		if look.kind == "cloak" or look.cape then table.insert(kinds, "Cape") end
		if look.coat then table.insert(kinds, "CoatSkirt") end
	end
	return kinds
end

-- The frame of the mesh's pinned edge in the part's own space: origin at its middle, X along it, Y up from the cloth.
local function pinFrame(cloth: MeshPart, shape: { Columns: number }): CFrame?
	local first, last, below = cloth:FindFirstChild("C1_1", true), cloth:FindFirstChild("C" .. shape.Columns .. "_1", true), cloth:FindFirstChild("C1_2", true)
	if not (first and last and below and first:IsA("Bone") and last:IsA("Bone") and below:IsA("Bone")) then return nil end
	local function inPart(bone: Bone): Vector3
		local point = cloth.CFrame:PointToObjectSpace(bone.WorldPosition)
		return point
	end
	local a, b = inPart(first), inPart(last)
	local across = (b - a).Unit
	local up = a - inPart(below)
	up = (up - across * up:Dot(across)).Unit
	return CFrame.fromMatrix((a + b) / 2, across, up)
end

-- Clones the cloth onto its body part, scaled to the wearer. Returns nil when the mesh or the body part is missing.
function ClothWear.attach(parent: Instance, char: Model, kind: string, color: Color3?, shadows: boolean): MeshPart?
	local spec, source, shape = Data.Kinds[kind], template(kind), Shapes[kind]
	local anchor = spec and char:FindFirstChild(spec.Anchor)
	local torso = char:FindFirstChild("UpperTorso")
	if not (source and shape and anchor and anchor:IsA("BasePart") and torso and torso:IsA("BasePart")) then return nil end
	local holder = Instance.new("Model")
	holder.Name = "Cloth" .. kind
	local cloth = source:Clone()
	cloth.Anchored, cloth.CanCollide, cloth.CanTouch, cloth.CanQuery, cloth.Massless = false, false, false, false, true
	cloth.CastShadow = shadows
	cloth.DoubleSided = true
	local surface = cloth:FindFirstChildOfClass("SurfaceAppearance")
	if color and surface then
		surface.Color = color
	elseif color then
		cloth.Color = color
	end
	cloth:SetAttribute(Data.KindAttribute, kind)
	cloth.Parent = holder
	holder.PrimaryPart = cloth
	local scale = torso.Size.Y / Data.HumanTorsoHeight
	holder:ScaleTo(scale) -- ScaleTo moves the bones with the mesh
	local seat = pinFrame(cloth, shape)
	if not seat then
		holder:Destroy()
		return nil
	end
	-- lay the mesh's pinned edge on its place on the body, whatever axes the importer gave the mesh
	local target = CFrame.fromMatrix(shape.PinMid * scale, shape.Across, Vector3.yAxis)
	holder:PivotTo(anchor.CFrame * target * seat:Inverse())
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = anchor, cloth
	weld.Parent = cloth
	holder.Parent = parent
	CollectionService:AddTag(cloth, Data.Tag)
	return cloth
end

-- Adds every cloth the worn equipment calls for.
function ClothWear.dress(parent: Instance, char: Model, equipment: any, shadows: boolean)
	local worn: { [string]: boolean } = {}
	for _, slot in ipairs(EQ.Slots) do
		local def = EQ.itemAt(equipment, slot.id) :: ItemDef?
		for _, kind in ipairs(ClothWear.kindsFor(def)) do
			if not worn[kind] then -- one cape and one skirt at most
				worn[kind] = ClothWear.attach(parent, char, kind, def and def.look and def.look.color, shadows) ~= nil
			end
		end
	end
end

return ClothWear

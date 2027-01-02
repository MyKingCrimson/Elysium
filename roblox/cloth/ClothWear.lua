--!strict
-- ClothWear: puts a flowing cloth (cape, coat skirt, armour tabard) on a character. It only attaches; ClothSim moves it.
-- Dependencies: ClothData, ClothSetDrapes (each armour set's cloth), ItemModels (which cut a body wears), EquipmentData (slots and item looks). Called by ArmorVisuals.apply (server and previews).
-- Public API: ClothWear.available(kind), ClothWear.kindsFor(def) -> { kind }, ClothWear.drapesFor(def, char?) -> { {kind, color} } (char: a female body gets its cut's cloth), ClothWear.attach(parent, char, kind, color, shadows), ClothWear.dress(parent, char, equipment, shadows),
-- ClothWear.attachTo(parent, anchor, kind, place) for cloth on anything else (saddle drapes, pennants), ClothWear.size(kind)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(script.Parent:WaitForChild("ClothData"))
local Shapes = require(script.Parent:WaitForChild("ClothShapeData")) :: { [string]: { PinMid: Vector3, Across: Vector3, Up: Vector3, Far: number, Columns: number, Rows: number, Width: number, Length: number } }
local EQ = require(script.Parent:WaitForChild("EquipmentData")) :: any
local ItemModels = require(script.Parent:WaitForChild("ItemModels")) :: any
local SetDrapes = require(script.Parent:WaitForChild("ClothSetDrapes")) :: { [string]: { { kind: string, color: Color3 } } }

local ClothWear = {}

-- drapes: armour cloth that really flows, e.g. { { kind = "Tabard", color = Color3 }, { kind = "Cape", color = Color3 } }
type Drape = { kind: string, color: Color3? }
type Look = { kind: string?, set: string?, color: Color3?, clothColor: Color3?, coat: boolean?, cape: boolean?, drapes: { Drape }? }
type ItemDef = { slot: string?, look: Look? }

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

-- Every cloth an item brings with its colour: its cape or coat skirt, then its armour drapes (tabards, capes):
-- the item's own look.drapes, else, on a chest piece, its armour set's cloth (forged chests come from smithing with only look.set).
function ClothWear.drapesFor(def: ItemDef?, char: Instance?): { Drape }
	local look = def and def.look
	local list: { Drape } = {}
	if not look then return list end
	for _, kind in ipairs(ClothWear.kindsFor(def)) do
		table.insert(list, { kind = kind, color = look.clothColor or look.color })
	end
	local cut = look.set and char and ItemModels.cutOf(char, look.set) or look.set -- a female cut hangs its own cloth
	local drapes = look.drapes or (def and def.slot == "Chest" and cut and SetDrapes[cut]) or {}
	for _, drape in ipairs(drapes) do
		if Data.Kinds[drape.kind] then table.insert(list, drape) end
	end
	return list
end

-- The frame of the mesh's pinned edge in the part's own space: origin between the first pinned bone and the farthest one, X from one to the
-- other, Y along the slope of the first column. ClothShapeData holds the same frame in the body part's space (PinMid, Across, Up).
local function pinFrame(cloth: MeshPart, shape: { Far: number }): CFrame?
	local first, last, below = cloth:FindFirstChild("C1_1", true), cloth:FindFirstChild("C" .. shape.Far .. "_1", true), cloth:FindFirstChild("C1_2", true)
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

-- Clones the cloth and welds it to `anchor` with its pinned edge at `edge` (anchor space: X along the edge, Y up from the cloth).
local function place(parent: Instance, anchor: BasePart, kind: string, edge: CFrame, scale: number, color: Color3?, shadows: boolean): MeshPart?
	local source, shape = template(kind), Shapes[kind]
	if not (source and shape) then return nil end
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
	holder:ScaleTo(scale) -- ScaleTo moves the bones with the mesh
	local seat = pinFrame(cloth, shape)
	if not seat then
		holder:Destroy()
		return nil
	end
	-- lay the mesh's pinned edge on its place, whatever axes the importer gave the mesh
	cloth.CFrame = anchor.CFrame * edge * seat:Inverse() -- not PivotTo: an imported mesh has its own pivot offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = anchor, cloth
	weld.Parent = cloth
	holder.Parent = parent
	return cloth
end

-- Puts a cape or coat skirt on a character, scaled to the wearer. Returns nil when the mesh or the body part is missing.
function ClothWear.attach(parent: Instance, char: Model, kind: string, color: Color3?, shadows: boolean): MeshPart?
	local spec, shape = Data.Kinds[kind], Shapes[kind]
	local anchor = spec and char:FindFirstChild(spec.Anchor)
	local torso = char:FindFirstChild("UpperTorso")
	if not (shape and anchor and anchor:IsA("BasePart") and torso and torso:IsA("BasePart")) then return nil end
	local scale = torso.Size.Y / Data.HumanTorsoHeight
	local cloth = place(parent, anchor, kind, CFrame.fromMatrix(shape.PinMid * scale, shape.Across, shape.Up), scale, color, shadows)
	if cloth then CollectionService:AddTag(cloth, Data.Tag) end
	return cloth
end

export type Place = {
	edge: CFrame, -- the pinned edge in the anchor part's space: position = its middle, X along it, Y up (the cloth hangs toward -Y)
	outward: Vector3?, -- anchor space: the side the cloth must stay on (for a saddle drape, away from the horse's flank)
	scale: number?, -- 1 = the size ClothWear.size(kind) reports
	color: Color3?,
	shadows: boolean?,
	colliders: { BasePart }?, -- parts that push the cloth away (a horse's barrel, its upper legs); at most ClothData.MaxColliders
}

-- Width and length in studs of a cloth kind at scale 1, so a caller can fit it to its saddle.
function ClothWear.size(kind: string): (number, number)
	local shape = Shapes[kind]
	if not shape then return 0, 0 end
	return shape.Width, shape.Length
end

-- Hangs a cloth on any part (a saddle, a banner pole). Returns nil when the mesh is not in the place.
function ClothWear.attachTo(parent: Instance, anchor: BasePart, kind: string, at: Place): MeshPart?
	if not Data.Kinds[kind] then return nil end
	local cloth = place(parent, anchor, kind, at.edge, at.scale or 1, at.color, at.shadows ~= false)
	if not cloth then return nil end
	local link = Instance.new("ObjectValue")
	link.Name, link.Value, link.Parent = Data.AnchorName, anchor, cloth
	if at.outward and at.outward.Magnitude > 1e-3 then
		cloth:SetAttribute(Data.OutwardAttribute, at.outward.Unit)
	end
	for index, part in ipairs(at.colliders or {}) do
		if index > Data.MaxColliders then break end
		local value = Instance.new("ObjectValue")
		value.Name, value.Value, value.Parent = Data.ColliderName, part, cloth
	end
	CollectionService:AddTag(cloth, Data.Tag)
	return cloth
end

-- Adds every cloth the worn equipment calls for.
function ClothWear.dress(parent: Instance, char: Model, equipment: any, shadows: boolean)
	local worn: { [string]: boolean } = {}
	for _, slot in ipairs(EQ.Slots) do
		local def = EQ.itemAt(equipment, slot.id) :: ItemDef?
		for _, drape in ipairs(ClothWear.drapesFor(def, char)) do
			if not worn[drape.kind] then -- one of each kind at most (one cape, one skirt, one tabard front and back)
				worn[drape.kind] = ClothWear.attach(parent, char, drape.kind, drape.color, shadows) ~= nil
			end
		end
	end
end

return ClothWear

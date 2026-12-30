--!strict
-- Purpose: turns an item definition into its mesh model: which model, which tint, sized to a body part, visor open or shut.
-- Dependencies: ItemModelData (generated), meshes in ReplicatedStorage.ItemMeshes (one MeshPart per mesh name, with a SurfaceAppearance).
-- Public API: ItemModels.CFG, .nameFor(def), .available(name), .build(def), .weapon(name), .tint(model, color), .tintHeld(char, color), .wear(name, bodyPart, tint), .cutOf(char, set), .ladyHelm(char, set), .dress(folder, char, slotType, def, shadows), .hinged(char), .setHinge(model, open)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(script.Parent:WaitForChild("ItemModelData"))

local ItemModels = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
ItemModels.CFG = {
	Folder = "ItemMeshes", -- in ReplicatedStorage; streams with the place, so always check it exists
	TintSuffix = "_Tint", -- meshes painted pale, coloured by the item's metal, stone or dye
	HingeAttribute = "HingeOpen", -- on a hinged model: how far its piece is swung, 0 shut to 1 open
	TintAttribute = "Tint",
	DefaultMetal = Color3.fromRGB(128, 135, 143), -- a weapon nobody forged: plain steel
	Held = { "EquippedWeapon", "OffHandWeapon" }, -- the names CombatServer gives the models in the hands
	ArmourModel = "ElysiumArmor", -- ArmorVisuals.CFG.ModelName (that module requires this one, so it cannot be read from there)
	-- Face covers (visor, mask, scarf): a looks-only toggle. The server owns the character attribute.
	FaceCover = {
		Remote = "FaceCoverEvent",
		Attribute = "FaceCoverOpen",
		Cooldown = 0.4, -- seconds between toggles the server accepts from one player
		Key = "^", -- by the printed character, so it follows the keyboard layout
		KeyPosition = Enum.KeyCode.LeftBracket, -- where ^ sits on AZERTY (a dead key prints nothing)
		Gamepad = Enum.KeyCode.ButtonR3, -- pressed twice
		DoubleTap = 0.35,
	},
	RelAttribute = "Rel", -- each stored mesh: its CFrame relative to the model's origin (grip, or centre of the unit body part)
	LeftSuffix = "L", -- left-limb twin of a model; a MeshPart cannot be mirrored
	-- Worn armour: slot type to the pieces it covers, each { piece, body part, sided, optional }.
	-- An optional piece is worn when the set has it (the older sets have no thigh guards).
	Worn = {
		Helmet = { { "Helm", "Head" } },
		-- Armour is strapped on over the drawn underarmour (BodyCloth), so it leaves the waist and thighs to it.
		Chest = { { "Torso", "UpperTorso" }, { "Pauldron", "UpperArm", true }, { "Bracer", "LowerArm", true } },
		Gloves = { { "Glove", "Hand", true } },
		Pants = { { "Greave", "LowerLeg", true }, { "Cuisse", "UpperLeg", true, true } },
		Boots = { { "Boot", "Foot", true } },
	},
	-- Worn armour stands this many studs off its body part on every side, so the body and its drawn underarmour
	-- never show through and the layers never z-fight. Outer layers stand further off than the ones they overlap:
	-- the pauldron (UpperArm) sits over the chestpiece's shoulder even as the arm swings.
	Clearance = { Default = 0.03, Head = 0.025, UpperTorso = 0.04, UpperArm = 0.075, LowerArm = 0.035, Hand = 0.025, UpperLeg = 0.02, LowerLeg = 0.035, Foot = 0.025 },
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
	-- Sets with their own models (look.set = "Copper", "Wolf", "WallPaladin"...): their "_Tint" faces are
	-- gem sockets or glowing details, coloured by look.gem, else this when the socket is empty, else look.color.
	EmptySocket = Color3.fromRGB(38, 32, 30),
	-- A female body wears the set's own female cut ("SteelLady..."), when there is one. Same item, same stats, looks only.
	FemaleSuffix = "Lady",
	FemaleAttr = "ElysiumTorso", -- set by RaceBodies on a body with the female torso
	-- Items whose model is not the default of their icon.
	ById = { BagOfHolding = "BagOfHolding", Ore_Coal = "Coal", Ore_Obsidian = "ObsidianShard", Ore_GlacialObsidian = "GlacialShard" },
}
local CFG = ItemModels.CFG

export type ItemDef = { [string]: any }

---------------------------------------------------------------------------
-- Which model
---------------------------------------------------------------------------
-- The set an item's own models belong to, when those models exist (else nil: the class's fantasy set is used).
local function setOf(look: { [string]: any }?): string?
	local set = look and look.set
	return (set and Data[set .. "Torso"]) and set or nil
end

-- The cut of a set this character wears: the set itself, or its female cut on a female body.
function ItemModels.cutOf(char: Instance?, set: string): string
	local lady = set .. CFG.FemaleSuffix
	return (char and char:GetAttribute(CFG.FemaleAttr) ~= nil and Data[lady .. "Torso"]) and lady or set
end

-- The race parts (RaceBodies) stand on the body before it is dressed.
local function hasTusks(char: Instance?): boolean
	for _, d in ipairs(char and char:GetDescendants() or {}) do
		if d:GetAttribute("RaceSlot") == "Tusks" then return true end
	end
	return false
end

-- The female cut's own helm on this character ("SteelLadyHelm"), or nil when the set's helm serves: a male body, or a
-- helm that is not in the game yet. A veil that closes over the mouth has a twin with slits for tusks.
function ItemModels.ladyHelm(char: Instance?, set: string): string?
	local cut = ItemModels.cutOf(char, set)
	if cut == set then return nil end
	local slit = cut .. "TusksHelm"
	if Data[slit] and ItemModels.available(slit) and hasTusks(char) then return slit end
	return ItemModels.available(cut .. "Helm") and cut .. "Helm" or nil
end

local function armourName(def: ItemDef): string?
	local look = def.look
	local style = look and look.style
	if not (def.slot and style) then return nil end
	local set = setOf(look)
	if def.slot == "Helmet" then return (set and look.helm and Data[look.helm] and look.helm) or CFG.Helmet[style] end
	local piece: string?, family: string? = CFG.Slot[def.slot], set or CFG.Style[style]
	return (piece and family) and (family .. piece) or nil
end

-- The model an item shows as, or nil when it has none yet (the caller keeps
-- its old drawing: nothing that works today depends on a mesh being present).
function ItemModels.nameFor(def: ItemDef): string?
	local craft = def.craft
	local name = (def.id and CFG.ById[def.id])
		or (craft and craft.ore and CFG.ById["Ore_" .. craft.ore])
		or (setOf(def.look) and armourName(def))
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

local function relOf(part: BasePart): CFrame
	return (part:GetAttribute(CFG.RelAttribute) :: CFrame?) or CFrame.identity
end

-- Clones a model's meshes, standing at the world origin as modelled.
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
		copy.CFrame = relOf(copy)
		if tint and string.sub(meshName, -#CFG.TintSuffix) == CFG.TintSuffix then
			local surface = copy:FindFirstChildOfClass("SurfaceAppearance")
			if surface then surface.Color = tint end
			copy.Color = tint -- shown where SurfaceAppearance is not drawn (lowest quality)
		end
		copy.Parent = model
	end
	model.WorldPivot = CFrame.identity
	return model
end

-- A free-standing model of the item (thumbnail, ground), or nil.
function ItemModels.build(def: ItemDef): Model?
	local name = ItemModels.nameFor(def)
	return name and cloneMeshes(name, tintOf(def)) or nil
end

local function weld(part0: BasePart, part1: BasePart)
	part1.Anchored = false
	local joint = Instance.new("WeldConstraint")
	joint.Part0, joint.Part1 = part0, part1
	joint.Parent = part1
end

-- A weapon for the hand: an unseen "Grip" PrimaryPart at the origin with the
-- meshes welded to it, blade along +Y (the contract in WeaponData).
function ItemModels.weapon(name: string, tint: Color3?): Model?
	local model = cloneMeshes(name, tint)
	if not model then return nil end
	local grip = Instance.new("Part")
	grip.Name = "Grip"
	grip.Size = Vector3.new(0.2, 0.2, 0.2)
	grip.Transparency = 1
	grip.CanCollide, grip.CanQuery, grip.CanTouch = false, false, false
	grip.Massless = true
	for _, d in ipairs(model:GetChildren()) do
		if d:IsA("BasePart") then
			d.CastShadow = true
			weld(grip, d)
		end
	end
	grip.Parent = model
	model.PrimaryPart = grip
	return model
end

-- Colours the tinted meshes of a model (a forged weapon shows its metal).
function ItemModels.tint(model: Model, color: Color3)
	if model:GetAttribute(CFG.TintAttribute) == color then return end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and string.sub(d.Name, -#CFG.TintSuffix) == CFG.TintSuffix then
			local surface = d:FindFirstChildOfClass("SurfaceAppearance")
			if surface then surface.Color = color end
			d.Color = color
		end
	end
	model:SetAttribute(CFG.TintAttribute, color)
end

-- Tints what a character holds; nil = the default metal. Part-built weapons are left alone.
function ItemModels.tintHeld(char: Model, color: Color3?)
	for _, name in ipairs(CFG.Held) do
		local held = char:FindFirstChild(name)
		if held and held:IsA("Model") and held:GetAttribute("MeshBuilt") then
			ItemModels.tint(held, color or CFG.DefaultMetal)
		end
	end
end

local function scaled(v: Vector3, size: Vector3): Vector3
	return Vector3.new(v.X * size.X, v.Y * size.Y, v.Z * size.Z)
end

local function placed(base: CFrame, rel: CFrame, size: Vector3): CFrame
	return base * CFrame.new(scaled(rel.Position, size)) * rel.Rotation
end

-- A model sized and welded to one body part of the wearer. Unit models are
-- built around a 1 x 1 x 1 part, so scaling by the part's own size fits a
-- Dwarf, a Human, a Vampire and a Werewolf alike.
function ItemModels.wear(name: string, bodyPart: BasePart, tint: Color3?): Model?
	local data = Data[name]
	if not (data and data.unit) then return nil end
	local model = cloneMeshes(name, tint)
	if not model then return nil end
	-- The unit model is fitted to the part's box grown by the clearance, so it stands that far off the body.
	local partName = string.gsub((string.gsub(bodyPart.Name, "^Left", "")), "^Right", "")
	local pad = CFG.Clearance[partName] or CFG.Clearance.Default
	local size = bodyPart.Size + Vector3.one * (2 * pad)
	for _, d in ipairs(model:GetChildren()) do
		if d:IsA("MeshPart") then
			d.Size = scaled(d.Size, size)
			d.CFrame = placed(bodyPart.CFrame, relOf(d), size)
			weld(bodyPart, d)
		end
	end
	model:SetAttribute("UnitScale", size)
	return model
end

local function styleOf(def: ItemDef): string?
	local look = def.look
	return look and (setOf(look) or CFG.Style[look.style])
end

-- What the worn pieces' "_Tint" faces show: a set's gem or glow, a fantasy set's metal or dye.
local function wornTint(look: { [string]: any }): Color3?
	if not setOf(look) then return look.color end
	return look.gem or (look.socket and CFG.EmptySocket) or look.color
end

-- A tiefling's horns come through an open helm that is made for it with a ring round the foot of each ("PlatinumLadyRamRingsHelm").
local function hornRings(char: Instance, helm: string): string?
	for _, d in ipairs(char:GetDescendants()) do
		local shape = d:GetAttribute("RaceSlot") == "Horns" and string.match(d.Name, "Horns_(%a+)")
		if shape then
			local name = string.gsub(helm, "Helm$", shape .. "RingsHelm")
			return ItemModels.available(name) and name or nil
		end
	end
	return nil
end

-- Dresses one equipment slot in mesh armour. Returns false when any piece is
-- missing, having added nothing, so the caller draws its own shapes instead.
function ItemModels.dress(parent: Instance, char: Model, slotType: string, def: ItemDef, shadows: boolean): boolean
	local pieces, style = CFG.Worn[slotType], styleOf(def)
	local look = def.look
	if not (pieces and style and look) then return false end
	local cut = ItemModels.cutOf(char, style)
	local wanted = {}
	for _, piece in ipairs(pieces) do
		local base = cut .. piece[1]
		if slotType == "Helmet" then -- a female cut may have its own helm; any other set names it
			base = ItemModels.ladyHelm(char, style) or (look.helm and Data[look.helm] and look.helm) or CFG.Helmet[look.style]
		end
		for _, side in ipairs(piece[3] and { "Right", "Left" } or { "" }) do
			local name = (side == "Left" and Data[base .. CFG.LeftSuffix]) and (base .. CFG.LeftSuffix) or base
			local bodyPart = char:FindFirstChild(side .. piece[2])
			local ready = bodyPart and bodyPart:IsA("BasePart") and ItemModels.available(name)
			if ready then
				table.insert(wanted, { name = name, part = bodyPart })
			elseif not piece[4] then
				return false
			end
		end
	end
	local rings = slotType == "Helmet" and wanted[1] and hornRings(char, wanted[1].name)
	if rings then table.insert(wanted, { name = rings, part = wanted[1].part }) end
	for _, entry in ipairs(wanted) do
		local model = ItemModels.wear(entry.name, entry.part, wornTint(look))
		if model then
			for _, d in ipairs(model:GetChildren()) do
				if d:IsA("BasePart") then
					d.CastShadow = shadows
					d:SetAttribute("ArmorSlot", slotType)
					d:SetAttribute("ArmorStyle", look.style) -- InjuryFX picks a tear or a rent by it
					d:SetAttribute("ArmorColor", look.color) -- painted meshes stay white: the torn edge takes its colour from here
					d:SetAttribute("BodyPart", entry.part.Name)
				end
			end
			model.Parent = parent
		end
	end
	return true
end

---------------------------------------------------------------------------
-- Hinged pieces (a visor up or down). Looks only: no stat reads this.
---------------------------------------------------------------------------
local AXES = { X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis }

-- The worn model with a moving face cover on this character, or nil.
function ItemModels.hinged(char: Model): Model?
	local armour = char:FindFirstChild(CFG.ArmourModel)
	if not armour then return nil end
	for _, d in ipairs(armour:GetChildren()) do
		local data = d:IsA("Model") and Data[d.Name]
		if data and data.hinge then return d :: Model end
	end
	return nil
end

-- Swings the hinged piece: true or 1 = open, false or 0 = shut, between = part of the way (for a tween).
function ItemModels.setHinge(model: Model, open: boolean | number)
	local data = Data[model.Name]
	local hinge = data and data.hinge
	local fraction = if type(open) == "number" then math.clamp(open, 0, 1) elseif open then 1 else 0
	if not hinge then return end
	local size = (model:GetAttribute("UnitScale") :: Vector3?) or Vector3.one
	local turn = CFrame.fromAxisAngle(AXES[hinge.axis], math.rad(hinge.open * fraction))
	local slide = CFrame.identity
	local shift = (hinge :: any).shift :: Vector3?
	if shift then -- a mask that is lifted off and laid on top of the helm: out in front of the brow, then up
		slide = CFrame.new(scaled(shift * fraction + Vector3.new(0, 0, -0.4 * math.sin(math.pi * fraction)), size))
	end
	for _, d in ipairs(model:GetChildren()) do
		if d:IsA("BasePart") and string.find(d.Name, "_" .. hinge.piece, 1, true) then
			local joint = d:FindFirstChildOfClass("WeldConstraint")
			local base = if joint and joint.Part0 then joint.Part0.CFrame else model:GetPivot()
			local pivot = base * CFrame.new(scaled(hinge.pivot, size))
			local closed = placed(base, relOf(d), size)
			if joint then joint.Enabled = false end
			d.CFrame = pivot * slide * turn * pivot:ToObjectSpace(closed)
			if joint then joint.Enabled = true end
		end
	end
	model:SetAttribute(CFG.HingeAttribute, fraction)
end

return ItemModels

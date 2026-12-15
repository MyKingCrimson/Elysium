-- Elysium: drawn underarmour (BodyCloth). Run once in Studio, edit mode. Safe to run again.
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local lines = {}
local function note(text) table.insert(lines, text) end

local module = RS:FindFirstChild("BodyCloth") or Instance.new("ModuleScript")
module.Name = "BodyCloth"
module.Source = [==[--!strict
-- BodyCloth: draws underarmour and cloth trousers straight onto a character's body (classic Shirt / Pants), no extra parts.
-- Dependencies: EquipmentData (slot ids, item looks). Called by ArmorVisuals.apply on the server and on preview clones.
-- Public API: BodyCloth.sheetFor(slotType, def) -> string?, BodyCloth.apply(char, equipment) -> { [slotType]: true }

local EQ = require(script.Parent:WaitForChild("EquipmentData")) :: any

local BodyCloth = {}

type Look = { style: string?, color: Color3?, quilted: boolean?, sheet: string?, coat: boolean? }
type ItemDef = { look: Look? }
type Layer = { class: string, name: string, property: string }

BodyCloth.CFG = {
	-- Uploaded sheets (roblox/assets/cloth, painted by roblox/textures/tools/paint_body_cloth.py). 0 = not uploaded:
	-- that slot is then left to ArmorVisuals, which draws it the old way.
	Sheets = {
		LinenShirt = 122787151709538,
		QuiltedShirt = 115066107664715,
		ClothTrousers = 79425951416390,
		WoolTunic = 105547708766969,
		PilgrimWrap = 117643028027488,
		LeatherJack = 82184875450125,
		MailShirt = 120741683696603,
		ArmingDoublet = 124072963858146,
		Wardweave = 93029427889368,
		FighterWraps = 125611641555083,
		DeckhandStripes = 95587819444759,
		Brocade = 83642183488781,
		Shroud = 86866694220063,
		ScaleVest = 103040005405924,
		FurTunic = 95978865408564,
		MailHauberk = 77909939315056,
		Brigandine = 131179175345992,
		PlateHarness = 104631699809671,
		LamellarCorselet = 100768239726870,
		SplintedGambeson = 109462510089834,
		PaddedHose = 130925401105202,
		LeatherBreeches = 92624652523289,
		SplintedLeggings = 91191834598288,
		MailChausses = 91852752982412,
		PlatedLegs = 98097167225885,
		ViaticCoat = 136620252978478,
		InquisitorCassock = 85439915523992,
		VigilShirt = 103322622864682,
		ShudderingCoat = 115990669695840,
		WailRags = 72742599950825,
		SangiovessaDoublet = 129625189281974,
		SyrahvorraJack = 98121357727796,
		BelethHides = 115389586060722,
		AesirWeave = 139236788282624,
		GuildLivery = 117448470017334,
		GreenGuildSmock = 103878433769386,
		SwampbornWrap = 138894745130008,
		ShipwrightRig = 126028777441741,
		StormwallOilskin = 106661788434187,
		AshMournerShift = 72894387375907,
		ShamanBindings = 137153762260966,
		RebelCoat = 135545272119833,
		ValleyVestment = 99495982333220,
		Tidecloth = 116536609196686,
		Emberwrap = 133360504083648,
		AglioneroDoublet = 96173748869328,
		BarolerisCoat = 133010038443360,
		AmarantisRobe = 96605566885580,
		BrunelciaVest = 116982479457377,
		MontefalcorTunic = 92171764429540,
		NebbiarnoHabit = 132203063922462,
		MalbecariSilks = 107653961048555,
		TempranissioCoat = 101534168061138,
		LevitharCoat = 127565131132067,
		NoNameWaistcoat = 73986556045207,
		CaptainsCoat = 93671760858519,
		NaturalistCoat = 87539461326770,
		ViaticBreeches = 110064727999992,
		InquisitorHose = 119731217204125,
		VessinaHose = 95177739296954,
		BelethLegwraps = 131204089086229,
		DeckSlops = 104850990217763,
		AshLegBindings = 73957014851526,
		AesirGreaveweave = 120460467950594,
		SwampbornLegwraps = 102702274891212,
	} :: { [string]: number },
	-- Which slot is drawn through which clothing instance.
	Layers = {
		Underarmor = { class = "Shirt", name = "ElysiumShirt", property = "ShirtTemplate" },
		Pants = { class = "Pants", name = "ElysiumPants", property = "PantsTemplate" },
	} :: { [string]: Layer },
	-- Slot and look.style to a sheet. A look may name its own with look.sheet. Styles not listed stay sculpted.
	ByStyle = {
		Underarmor = { cloth = "LinenShirt" },
		Pants = { cloth = "ClothTrousers", leather = "LeatherBreeches", mail = "MailChausses", plate = "PaddedHose" },
	} :: { [string]: { [string]: string } },
	-- Slot and look.style whose sculpted pieces are still strapped on over the drawn layer (shin plates over hose).
	-- An item that names its own sheet with look.sheet is drawn only.
	Overlay = {
		Pants = { mail = true, plate = true },
	} :: { [string]: { [string]: boolean } },
	Quilted = { Underarmor = "QuiltedShirt" } :: { [string]: string },
	CoatSlot = "Chest", -- a chestpiece with look.coat and look.sheet is drawn on the body,
	CoatLayer = "Underarmor", -- through the shirt layer, over whatever underarmour is worn
	-- Worn when a drawn slot is empty, so no body is bare under strapped-on armour (owner's rule: underarmour is always the base).
	Base = {
		Underarmor = { sheet = "LinenShirt", color = Color3.fromRGB(196, 184, 160) },
		Pants = { sheet = "ClothTrousers", color = Color3.fromRGB(92, 80, 66) },
	} :: { [string]: { sheet: string, color: Color3 } },
	NoTint = Color3.new(1, 1, 1),
	AssetPrefix = "rbxassetid://",
}
local CFG = BodyCloth.CFG

-- The sheet an item is drawn with, or nil when it is not drawn clothing (or its sheet is not uploaded yet).
function BodyCloth.sheetFor(slotType: string, def: ItemDef?): string?
	local look = def and def.look
	if not (look and CFG.Layers[slotType]) then return nil end
	local styles = CFG.ByStyle[slotType]
	local sheet = look.sheet or (look.quilted and CFG.Quilted[slotType]) or (styles and look.style and styles[look.style])
	if sheet and (CFG.Sheets[sheet] or 0) ~= 0 then return sheet end
	return nil
end

local function setLayer(char: Model, layer: Layer, sheet: string?, tint: Color3?)
	local existing = char:FindFirstChild(layer.name)
	if not sheet then
		if existing then existing:Destroy() end
		return
	end
	local clothing = existing or Instance.new(layer.class)
	clothing.Name = layer.name;
	(clothing :: any)[layer.property] = CFG.AssetPrefix .. CFG.Sheets[sheet];
	(clothing :: any).Color3 = tint or CFG.NoTint
	clothing.Parent = char
end

-- Draws the worn underarmour and legwear on the body and returns the slot types it covered completely,
-- so the caller skips building parts or meshes for them (overlay styles keep their sculpted pieces). Removes a layer whose slot is empty.
function BodyCloth.apply(char: Model, equipment: any): { [string]: boolean }
	local drawn: { [string]: boolean } = {}
	for slotType, layer in pairs(CFG.Layers) do
		local def = EQ.itemAt(equipment, slotType) :: ItemDef?
		local sheet = BodyCloth.sheetFor(slotType, def)
		local tint = def and def.look and def.look.color
		local base = CFG.Base[slotType]
		if not def and base and (CFG.Sheets[base.sheet] or 0) ~= 0 then
			sheet, tint = base.sheet, base.color
		end
		setLayer(char, layer, sheet, tint)
		local look = def and def.look
		local overlay = look and not look.sheet and look.style and CFG.Overlay[slotType] and CFG.Overlay[slotType][look.style]
		if def and sheet and not overlay then drawn[slotType] = true end
	end
	-- A coat is a chestpiece drawn in place of the underarmour it covers; its skirt is ClothWear's.
	local coat = EQ.itemAt(equipment, CFG.CoatSlot) :: ItemDef?
	local coatLook = coat and coat.look
	if coatLook and coatLook.coat and coatLook.sheet and (CFG.Sheets[coatLook.sheet] or 0) ~= 0 then
		setLayer(char, CFG.Layers[CFG.CoatLayer], coatLook.sheet, coatLook.color)
		drawn[CFG.CoatSlot] = true
	end
	return drawn
end

return BodyCloth
]==]
module.Parent = RS
note("BodyCloth: written")

-- ItemModels: armour pieces now leave the waist and thighs to the drawn layer (CFG.Worn).
local models = RS:FindFirstChild("ItemModels")
if models then
	models.Source = [==[--!strict
-- Purpose: turns an item definition into its mesh model: which model, which tint, sized to a body part, visor open or shut.
-- Dependencies: ItemModelData (generated), meshes in ReplicatedStorage.ItemMeshes (one MeshPart per mesh name, with a SurfaceAppearance).
-- Public API: ItemModels.CFG, .nameFor(def), .available(name), .build(def), .weapon(name), .tint(model, color), .tintHeld(char, color), .wear(name, bodyPart, tint), .dress(folder, char, slotType, def, shadows), .hinged(char), .setHinge(model, open)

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
	-- Worn armour: slot type to the pieces it covers, each { piece, body part, sided }.
	Worn = {
		Helmet = { { "Helm", "Head" } },
		-- Armour is strapped on over the drawn underarmour (BodyCloth), so it leaves the waist and thighs to it.
		Chest = { { "Torso", "UpperTorso" }, { "Pauldron", "UpperArm", true }, { "Bracer", "LowerArm", true } },
		Gloves = { { "Glove", "Hand", true } },
		Pants = { { "Greave", "LowerLeg", true } },
		Boots = { { "Boot", "Foot", true } },
	},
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
	local size = bodyPart.Size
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
	return look and (look.set or CFG.Style[look.style])
end

-- Dresses one equipment slot in mesh armour. Returns false when any piece is
-- missing, having added nothing, so the caller draws its own shapes instead.
function ItemModels.dress(parent: Instance, char: Model, slotType: string, def: ItemDef, shadows: boolean): boolean
	local pieces, style = CFG.Worn[slotType], styleOf(def)
	local look = def.look
	if not (pieces and style and look) then return false end
	local wanted = {}
	for _, piece in ipairs(pieces) do
		local base = (slotType == "Helmet" and (look.helm or CFG.Helmet[look.style])) or (style .. piece[1])
		for _, side in ipairs(piece[3] and { "Right", "Left" } or { "" }) do
			local name = (side == "Left" and Data[base .. CFG.LeftSuffix]) and (base .. CFG.LeftSuffix) or base
			local bodyPart = char:FindFirstChild(side .. piece[2])
			if not (bodyPart and bodyPart:IsA("BasePart") and ItemModels.available(name)) then return false end
			table.insert(wanted, { name = name, part = bodyPart })
		end
	end
	for _, entry in ipairs(wanted) do
		local model = ItemModels.wear(entry.name, entry.part, look.color)
		if model then
			for _, d in ipairs(model:GetChildren()) do
				if d:IsA("BasePart") then
					d.CastShadow = shadows
					d:SetAttribute("ArmorSlot", slotType)
					d:SetAttribute("ArmorStyle", look.style) -- InjuryFX picks a tear or a rent by it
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
	for _, d in ipairs(model:GetChildren()) do
		if d:IsA("BasePart") and string.find(d.Name, "_" .. hinge.piece, 1, true) then
			local joint = d:FindFirstChildOfClass("WeldConstraint")
			local base = if joint and joint.Part0 then joint.Part0.CFrame else model:GetPivot()
			local pivot = base * CFrame.new(scaled(hinge.pivot, size))
			local closed = placed(base, relOf(d), size)
			if joint then joint.Enabled = false end
			d.CFrame = pivot * turn * pivot:ToObjectSpace(closed)
			if joint then joint.Enabled = true end
		end
	end
	model:SetAttribute(CFG.HingeAttribute, fraction)
end

return ItemModels
]==]
	note("ItemModels: written")
else
	note("ItemModels: MISSING, run the item models installers first")
end

local function patch(script, label, find, replace)
	if not script then note(label .. ": SCRIPT MISSING") return end
	local source = script.Source
	local lastLine = string.match(replace, "([^\n]+)\n?$")
	if string.find(source, replace, 1, true) or (lastLine and lastLine ~= string.match(find, "([^\n]+)\n?$") and string.find(source, lastLine, 1, true)) then
		note(label .. ": already patched") -- another installer may have put its lines between ours, so the last line is proof enough
		return
	end
	local a, b = string.find(source, find, 1, true)
	if not a then note(label .. ": ANCHOR NOT FOUND, left alone") return end
	script.Source = string.sub(source, 1, a - 1) .. replace .. string.sub(source, b + 1)
	note(label .. ": patched")
end
local AV = RS:FindFirstChild("ArmorVisuals")
patch(AV, "ArmorVisuals require",
	"local EQ = require(script.Parent:WaitForChild(\"EquipmentData\"))\n",
	"local EQ = require(script.Parent:WaitForChild(\"EquipmentData\"))\n"
	.. "-- [BodyCloth] underarmour and cloth trousers are drawn on the body itself\n"
	.. "local CLOTH_MODULE = script.Parent:FindFirstChild(\"BodyCloth\")\n"
	.. "local CLOTH = CLOTH_MODULE and require(CLOTH_MODULE)\n")
patch(AV, "ArmorVisuals drawn slots",
	"\tlocal ctx = { char = char, folder = model, slot = \"\", shadows = opts.shadows ~= false }\n",
	"\tlocal ctx = { char = char, folder = model, slot = \"\", shadows = opts.shadows ~= false }\n"
	.. "\tlocal drawn = CLOTH and CLOTH.apply(char, equipment) or {} -- [BodyCloth]\n")
patch(AV, "ArmorVisuals skip drawn",
	"\t\t\telseif build[s.type] and def.look then\n",
	"\t\t\telseif drawn[s.type] then\n"
	.. "\t\t\t\tctx.slot = s.id -- [BodyCloth] drawn on the body: nothing to build\n"
	.. "\t\t\telseif build[s.type] and def.look then\n")
-- InjuryFX (effects) reads ArmorStyle on every worn piece to choose a cloth tear or a metal rent.
patch(AV, "ArmorVisuals style label",
	"\tp:SetAttribute(\"ArmorSlot\", ctx.slot)\n",
	"\tp:SetAttribute(\"ArmorSlot\", ctx.slot)\n"
	.. "\tp:SetAttribute(\"ArmorStyle\", ctx.style) -- [BodyCloth] for InjuryFX\n")
patch(AV, "ArmorVisuals style per slot",
	"\t\t\tctx.slot = s.id\n\t\t\tif s.type",
	"\t\t\tctx.slot = s.id\n\t\t\tctx.style = def.look and def.look.style -- [BodyCloth]\n\t\t\tif s.type")

-- New underarmours, added in front of the belts. Their sheets are named by look.sheet.
local ED = RS:FindFirstChild("EquipmentData")
if ED and string.find(ED.Source, "WoolTunic = {", 1, true) then
	note("EquipmentData underarmours: already patched")
else
	patch(ED, "EquipmentData underarmours", "\t-- Belts\n", [==[	-- [BodyCloth] underarmours drawn on the body. Stats are first proposals, awaiting the owner's numbers.
	WoolTunic = {
		name = "Wool Tunic", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1.5,
		caption = "Underarmour · cloth",
		desc = "Short-sleeved and belted. Shepherds and soldiers wear the same cut.",
		stats = { Health = 4 },
		look = { style = "cloth", color = hex("#5c644e"), trim = hex("#5c644e"), sheet = "WoolTunic" },
	},
	PilgrimWrap = {
		name = "Pilgrim's Wrap", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · cloth",
		desc = "Crossed at the chest and tied with a sash, as the road shrines ask.",
		stats = { Resolve = 5 },
		look = { style = "cloth", color = hex("#a09688"), trim = hex("#a09688"), sheet = "PilgrimWrap" },
	},
	LeatherJack = {
		name = "Leather Jack", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 3,
		caption = "Underarmour · leather",
		desc = "Boiled panels stitched edge to edge. Turns a knife, not a sword.",
		stats = { Armor = 3, Poise = 2 },
		look = { style = "leather", color = hex("#76563e"), trim = hex("#76563e"), sheet = "LeatherJack" },
	},
	MailShirt = {
		name = "Mail Haubergeon", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 6,
		caption = "Underarmour · mail",
		desc = "A short shirt of riveted rings, worn under plate or on its own.",
		stats = { Armor = 7, Poise = 2, Speed = -0.3 },
		look = { style = "mail", color = hex("#7c8086"), trim = hex("#7c8086"), sheet = "MailShirt" },
	},
	ArmingDoublet = {
		name = "Arming Doublet", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 2.5,
		caption = "Underarmour · padded",
		desc = "Quilted, with waxed points to tie your plate to. Armour sits better over it.",
		stats = { Armor = 2, Poise = 5 },
		look = { style = "cloth", color = hex("#762e2c"), trim = hex("#762e2c"), sheet = "ArmingDoublet" },
	},
	Wardweave = {
		name = "Wardweave Shirt", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1,
		caption = "Underarmour · cloth",
		desc = "Marks stitched in brass thread, one row for the heart and one for the gut.",
		stats = { Ward = 8 },
		look = { style = "cloth", color = hex("#46546a"), trim = hex("#46546a"), sheet = "Wardweave" },
	},
	FighterWraps = {
		name = "Pit Fighter's Wraps", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 0.5,
		caption = "Underarmour · cloth",
		desc = "Linen bound tight round the ribs and forearms. Nothing to grab.",
		stats = { Health = 6, Poise = 2 },
		look = { style = "cloth", color = hex("#bcb2a0"), trim = hex("#bcb2a0"), sheet = "FighterWraps" },
	},
	DeckhandStripes = {
		name = "Deckhand's Stripes", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 0.5,
		caption = "Underarmour · cloth",
		desc = "Striped so a man overboard can be seen. Light and quick to dry.",
		stats = { Speed = 0.3, Resolve = 2 },
		look = { style = "cloth", color = hex("#969ca4"), trim = hex("#969ca4"), sheet = "DeckhandStripes" },
	},
	Brocade = {
		name = "Gilded Path Brocade", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1.5,
		caption = "Underarmour · cloth",
		desc = "Wine silk with a diamond figure in gold thread. Worn by those who are listened to.",
		stats = { Resolve = 6, Ward = 3 },
		look = { style = "cloth", color = hex("#60222e"), trim = hex("#60222e"), sheet = "Brocade" },
	},
	Shroud = {
		name = "Sunless Shroud", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 0.5,
		caption = "Underarmour · cloth",
		desc = "Torn at the hem and darker than it should be. It does not show blood.",
		stats = { Ward = 5, Speed = 0.2 },
		look = { style = "cloth", color = hex("#3e3a46"), trim = hex("#3e3a46"), sheet = "Shroud" },
	},
	ScaleVest = {
		name = "Serpent-scale Vest", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 3,
		caption = "Underarmour · scale",
		desc = "Sleeveless, cut from one shed skin. The scales still close over a wound.",
		stats = { Armor = 5, Ward = 3, Health = 4 },
		look = { style = "leather", color = hex("#546a5c"), trim = hex("#546a5c"), sheet = "ScaleVest" },
	},
	FurTunic = {
		name = "Fur-lined Tunic", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 3,
		caption = "Underarmour · fur",
		desc = "Hide outside, fur inside. The cold has to work for it.",
		stats = { Health = 8 },
		look = { style = "leather", color = hex("#7e6650"), trim = hex("#7e6650"), sheet = "FurTunic" },
	},
	-- [BodyCloth] armour drawn on the body: mail, plate, brigandine, lamellar, splint
	MailHauberk = {
		name = "Riveted Hauberk", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 8,
		caption = "Underarmour · mail",
		desc = "Long-sleeved mail to the thigh, every ring closed with a rivet.",
		stats = { Armor = 9, Poise = 3, Speed = -0.4 },
		look = { style = "mail", color = hex("#80848a"), trim = hex("#80848a"), sheet = "MailHauberk" },
	},
	Brigandine = {
		name = "Brigandine Coat", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 6,
		caption = "Underarmour · brigandine",
		desc = "Small plates riveted inside red cloth. Quiet, and stronger than it looks.",
		stats = { Armor = 7, Poise = 4, Speed = -0.2 },
		look = { style = "leather", color = hex("#5c2c2a"), trim = hex("#5c2c2a"), sheet = "Brigandine" },
	},
	PlateHarness = {
		name = "Half-plate Harness", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 11,
		caption = "Underarmour · plate",
		desc = "Breast and back, pauldrons and vambraces, strapped on over mail.",
		stats = { Armor = 12, Poise = 6, Speed = -0.6 },
		look = { style = "plate", color = hex("#969aa0"), trim = hex("#969aa0"), sheet = "PlateHarness" },
	},
	LamellarCorselet = {
		name = "Lamellar Corselet", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 7,
		caption = "Underarmour · lamellar",
		desc = "Rows of small steel leaves laced with hide. A leaf lost is a leaf replaced.",
		stats = { Armor = 8, Poise = 3, Speed = -0.3 },
		look = { style = "mail", color = hex("#8a847a"), trim = hex("#8a847a"), sheet = "LamellarCorselet" },
	},
	SplintedGambeson = {
		name = "Splinted Gambeson", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 4,
		caption = "Underarmour · padded",
		desc = "A quilted coat with steel strips riveted down the forearms.",
		stats = { Armor = 5, Poise = 4 },
		look = { style = "cloth", color = hex("#786852"), trim = hex("#786852"), sheet = "SplintedGambeson" },
	},
	-- [BodyCloth] leg armour drawn on the body
	PaddedHose = {
		name = "Padded Hose", kind = "armor", slot = "Pants", rarity = "common", stack = 1, weight = 1.5,
		caption = "Pants · padded",
		desc = "Quilted leggings, worn alone or under harness.",
		stats = { Armor = 2, Poise = 2 },
		look = { style = "cloth", color = hex("#8c7a60"), trim = hex("#8c7a60"), sheet = "PaddedHose" },
	},
	LeatherBreeches = {
		name = "Leather Breeches", kind = "armor", slot = "Pants", rarity = "common", stack = 1, weight = 2,
		caption = "Pants · leather",
		desc = "Cut in panels, patched at the knee, bound at the shin.",
		stats = { Armor = 2, Speed = 0.1 },
		look = { style = "leather", color = hex("#684e3a"), trim = hex("#684e3a"), sheet = "LeatherBreeches" },
	},
	SplintedLeggings = {
		name = "Splinted Leggings", kind = "armor", slot = "Pants", rarity = "uncommon", stack = 1, weight = 4,
		caption = "Pants · splint",
		desc = "Leather with a steel knee cup and splints down the shin.",
		stats = { Armor = 5, Poise = 3, Speed = -0.1 },
		look = { style = "leather", color = hex("#6e5846"), trim = hex("#6e5846"), sheet = "SplintedLeggings" },
	},
	MailChausses = {
		name = "Riveted Chausses", kind = "armor", slot = "Pants", rarity = "rare", stack = 1, weight = 5,
		caption = "Pants · mail",
		desc = "Mail from hip to ankle, hung from the belt.",
		stats = { Armor = 7, Poise = 2, Speed = -0.3 },
		look = { style = "mail", color = hex("#80848a"), trim = hex("#80848a"), sheet = "MailChausses" },
	},
	PlatedLegs = {
		name = "Plated Leg Harness", kind = "armor", slot = "Pants", rarity = "legendary", stack = 1, weight = 9,
		caption = "Pants · plate",
		desc = "Tassets, cuisses, knee cops and greaves over mail, down to the foot.",
		stats = { Armor = 10, Poise = 5, Speed = -0.5 },
		look = { style = "plate", color = hex("#969aa0"), trim = hex("#969aa0"), sheet = "PlatedLegs" },
	},
	-- [BodyCloth] lore underarmours: sheets carry their own colours, so the look colour is white (no tint)
	ViaticCoat = {
		name = "Viatic Road-coat", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 2,
		caption = "Underarmour · Viatics",
		desc = "The Order of the Road wears its dust as a habit. The ring and line are the Gilded Path.",
		stats = { Speed = 0.3, Resolve = 4 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "ViaticCoat" },
	},
	InquisitorCassock = {
		name = "Inquisitor's Cassock", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 2.5,
		caption = "Underarmour · Inquisition",
		desc = "Black wool, red lining, a flame at the breast. Corruption is meant to see it coming.",
		stats = { Ward = 6, Resolve = 4 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "InquisitorCassock" },
	},
	VigilShirt = {
		name = "Vigil Shirt", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 0.5,
		caption = "Underarmour · Trembling Fraternity",
		desc = "Worn at the nightly vigil, where each terror is said aloud and shared.",
		stats = { Resolve = 7 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "VigilShirt" },
	},
	ShudderingCoat = {
		name = "Shuddering Order Arming Coat", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 3,
		caption = "Underarmour · Shuddering Order",
		desc = "Quilted for harness. The eye is fear, the sword is the answer given to it daily.",
		stats = { Armor = 3, Poise = 6 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "ShudderingCoat" },
	},
	WailRags = {
		name = "Rags of the Echo's Wail", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 0.5,
		caption = "Underarmour · Echo's Wail",
		desc = "Torn on purpose. The mouth on the chest is the last thing some people see.",
		stats = { Ward = 4, Speed = 0.3 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "WailRags" },
	},
	SangiovessaDoublet = {
		name = "House Sangiovessa Doublet", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1.5,
		caption = "Underarmour · Vessina Sangrata",
		desc = "Old wine silk in the oldest house's figure. Tradition, worn.",
		stats = { Resolve = 6, Health = 4 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "SangiovessaDoublet" },
	},
	SyrahvorraJack = {
		name = "Syrahvorra Duelist's Jack", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 3,
		caption = "Underarmour · Vessina Sangrata",
		desc = "The watch captains' leather, cut for the sword arm.",
		stats = { Armor = 4, Poise = 3, Speed = 0.2 },
		look = { style = "leather", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "SyrahvorraJack" },
	},
	BelethHides = {
		name = "Beleth Pack Hides", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 3,
		caption = "Underarmour · Tribes of Beleth",
		desc = "Hide and fur, marked with three claws. The rage is gone; the pack is not.",
		stats = { Health = 8, Poise = 2 },
		look = { style = "leather", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "BelethHides" },
	},
	AesirWeave = {
		name = "Aesir Unit Weave", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 2,
		caption = "Underarmour · The Fringe",
		desc = "Woven to a made people's pattern, with a maker's cog at the heart.",
		stats = { Armor = 3, Ward = 5 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "AesirWeave" },
	},
	GuildLivery = {
		name = "Merchant's Guild Livery", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1.5,
		caption = "Underarmour · Auramvale",
		desc = "Teal and gold, and a coin where the heart should be.",
		stats = { Resolve = 4 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "GuildLivery" },
	},
	GreenGuildSmock = {
		name = "Green Guild Smock", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 1,
		caption = "Underarmour · Arrendell",
		desc = "A botanist's working smock. The stains are mostly plants.",
		stats = { Health = 3, Resolve = 3 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "GreenGuildSmock" },
	},
	SwampbornWrap = {
		name = "Swampborn Wrap", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 0.5,
		caption = "Underarmour · Arrendell",
		desc = "Bound the old way, by people who remember what the city above forgot.",
		stats = { Health = 4, Speed = 0.2 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "SwampbornWrap" },
	},
	ShipwrightRig = {
		name = "Bone-Shipwright's Rig", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 2.5,
		caption = "Underarmour · Siren's End",
		desc = "A leviathan's ribs sewn across the chest. The guild is older than the houses it builds for.",
		stats = { Armor = 4, Health = 4 },
		look = { style = "leather", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "ShipwrightRig" },
	},
	StormwallOilskin = {
		name = "StormWall Oilskin", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 2,
		caption = "Underarmour · StormWall",
		desc = "Oiled against the Sovereign's weather, which does not stop.",
		stats = { Ward = 4, Speed = 0.2 },
		look = { style = "leather", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "StormwallOilskin" },
	},
	AshMournerShift = {
		name = "Ash Mourner's Shift", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 0.5,
		caption = "Underarmour · The Sunless Wastes",
		desc = "Grey from the Wastes, with a hand pressed on it in ash. The land grieves; so do they.",
		stats = { Ward = 7 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "AshMournerShift" },
	},
	ShamanBindings = {
		name = "Tyrraxiel Shaman's Bindings", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 0.5,
		caption = "Underarmour · Tribes of Beleth",
		desc = "Bindings and a root painted in red, for the state before a hunt.",
		stats = { Health = 6, Speed = 0.2 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "ShamanBindings" },
	},
	RebelCoat = {
		name = "Kairos Rebel's Coat", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 2,
		caption = "Underarmour · City of Kairos",
		desc = "Patched and plain, with a broken crown where only friends will look.",
		stats = { Armor = 2, Resolve = 5 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "RebelCoat" },
	},
	ValleyVestment = {
		name = "Vestment of the Valley", kind = "armor", slot = "Underarmor", rarity = "legendary", stack = 1, weight = 1,
		caption = "Underarmour · Valley of Amaria",
		desc = "It was given with love. That is the trouble with it.",
		stats = { Ward = 9, Resolve = 4 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "ValleyVestment" },
	},
	Tidecloth = {
		name = "Tidecloth of the Abyss", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1.5,
		caption = "Underarmour · Thalasys",
		desc = "Scaled like the deep and never quite dry.",
		stats = { Ward = 5, Health = 4 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "Tidecloth" },
	},
	Emberwrap = {
		name = "Emberwrap of the First Flame", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1,
		caption = "Underarmour · Agni",
		desc = "Wrapped as the fire priests wrap, the colour of a coal that has not gone out.",
		stats = { Ward = 6, Speed = 0.1 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "Emberwrap" },
	},
	-- [BodyCloth] lore underarmours, second set: vampire houses, Titan House, Auramvale, StormWall
	AglioneroDoublet = {
		name = "House Aglionero Doublet", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1.5,
		caption = "Underarmour · Vessina Sangrata",
		desc = "Black silk, blood lining, fangs worn openly. Strength in Blood, Power in Dominion.",
		stats = { Poise = 4, Health = 5 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "AglioneroDoublet" },
	},
	BarolerisCoat = {
		name = "House Baroleris Coat", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 2,
		caption = "Underarmour · Vessina Sangrata",
		desc = "A mediator's coat, cut to offend no one. The scales are the house's whole argument.",
		stats = { Resolve = 8 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "BarolerisCoat" },
	},
	AmarantisRobe = {
		name = "House Amarantis Robe", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1,
		caption = "Underarmour · Vessina Sangrata",
		desc = "Salon wear from the house of poets. Ink stains count as ornament.",
		stats = { Resolve = 5, Ward = 4 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "AmarantisRobe" },
	},
	BrunelciaVest = {
		name = "House Brunelcia Vest", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1.5,
		caption = "Underarmour · Vessina Sangrata",
		desc = "Cellar-keeper's quilting. They never act in haste, and dress to wait.",
		stats = { Health = 6, Poise = 3 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "BrunelciaVest" },
	},
	MontefalcorTunic = {
		name = "House Montefalcor Tunic", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · Vessina Sangrata",
		desc = "A steward's working tunic. The vineyard hands like this house, and the house knows it.",
		stats = { Health = 5, Resolve = 2 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "MontefalcorTunic" },
	},
	NebbiarnoHabit = {
		name = "House Nebbiarno Habit", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 1,
		caption = "Underarmour · Vessina Sangrata",
		desc = "Fog grey, stitched with what blood remembers. The Inquisition would like to read it.",
		stats = { Ward = 8, Health = -2 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "NebbiarnoHabit" },
	},
	MalbecariSilks = {
		name = "House Malbecari Silks", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 0.5,
		caption = "Underarmour · Vessina Sangrata",
		desc = "Party silks. The philosophy is written the morning after.",
		stats = { Speed = 0.3, Resolve = 4 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "MalbecariSilks" },
	},
	TempranissioCoat = {
		name = "House Tempranissio Coat", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 2.5,
		caption = "Underarmour · Vessina Sangrata",
		desc = "The youngest house builds things. The cog is not a metaphor.",
		stats = { Armor = 3, Resolve = 4 },
		look = { style = "leather", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "TempranissioCoat" },
	},
	LevitharCoat = {
		name = "House Levithar Sea-coat", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 3,
		caption = "Underarmour · Siren's End",
		desc = "Titan House colours, trimmed in leviathan bone. Founded on a kill, and still paying for it.",
		stats = { Armor = 4, Ward = 4 },
		look = { style = "leather", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "LevitharCoat" },
	},
	NoNameWaistcoat = {
		name = "Waistcoat of No One", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Underarmour · Auramvale",
		desc = "Pinstripe, no mark. On paper the people who wear it do not exist.",
		stats = { Speed = 0.3, Poise = 2 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "NoNameWaistcoat" },
	},
	CaptainsCoat = {
		name = "Captain's Coat", kind = "armor", slot = "Underarmor", rarity = "rare", stack = 1, weight = 2.5,
		caption = "Underarmour · StormWall",
		desc = "Navy and gold. The Council of Captains is not a government, it only governs.",
		stats = { Resolve = 5, Armor = 2 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "CaptainsCoat" },
	},
	NaturalistCoat = {
		name = "Naturalist's Field Coat", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 2,
		caption = "Underarmour · Auramvale",
		desc = "Many pockets, one glass. Chartered to study whatever was made.",
		stats = { Resolve = 4, Health = 3 },
		look = { style = "leather", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "NaturalistCoat" },
	},
	-- [BodyCloth] lore leg wear
	ViaticBreeches = {
		name = "Viatic Road Breeches", kind = "armor", slot = "Pants", rarity = "uncommon", stack = 1, weight = 1.5,
		caption = "Pants · Viatics",
		desc = "Patched at the knee and bound at the shin, for a life spent walking.",
		stats = { Speed = 0.3 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "ViaticBreeches" },
	},
	InquisitorHose = {
		name = "Inquisitor's Hose", kind = "armor", slot = "Pants", rarity = "rare", stack = 1, weight = 1,
		caption = "Pants · Inquisition",
		desc = "Black, with the red at the cuff.",
		stats = { Ward = 3, Resolve = 2 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "InquisitorHose" },
	},
	VessinaHose = {
		name = "Vessina Court Hose", kind = "armor", slot = "Pants", rarity = "rare", stack = 1, weight = 1,
		caption = "Pants · Vessina Sangrata",
		desc = "Figured wine silk, for those who are not expected to run.",
		stats = { Resolve = 4 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "VessinaHose" },
	},
	BelethLegwraps = {
		name = "Beleth Leg Furs", kind = "armor", slot = "Pants", rarity = "uncommon", stack = 1, weight = 2,
		caption = "Pants · Tribes of Beleth",
		desc = "Fur bound with hide thongs.",
		stats = { Health = 4, Poise = 1 },
		look = { style = "leather", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "BelethLegwraps" },
	},
	DeckSlops = {
		name = "Deck Slops", kind = "armor", slot = "Pants", rarity = "common", stack = 1, weight = 1,
		caption = "Pants · StormWall",
		desc = "Wide striped sailor's trousers that dry fast.",
		stats = { Speed = 0.2 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "DeckSlops" },
	},
	AshLegBindings = {
		name = "Ash Mourner's Leg Bindings", kind = "armor", slot = "Pants", rarity = "uncommon", stack = 1, weight = 0.5,
		caption = "Pants · The Sunless Wastes",
		desc = "Strips of grey cloth, wound against the ash.",
		stats = { Ward = 3 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "AshLegBindings" },
	},
	AesirGreaveweave = {
		name = "Aesir Greave-weave", kind = "armor", slot = "Pants", rarity = "rare", stack = 1, weight = 3,
		caption = "Pants · The Fringe",
		desc = "Woven legs with steel splints set in to the maker's pattern.",
		stats = { Armor = 4, Ward = 2, Speed = -0.1 },
		look = { style = "mail", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "AesirGreaveweave" },
	},
	SwampbornLegwraps = {
		name = "Swampborn Leg Wraps", kind = "armor", slot = "Pants", rarity = "common", stack = 1, weight = 0.5,
		caption = "Pants · Arrendell",
		desc = "Torn and tied, quiet in water.",
		stats = { Speed = 0.2 },
		look = { style = "cloth", color = hex("#ffffff"), trim = hex("#ffffff"), sheet = "SwampbornLegwraps" },
	},
]==] .. "\n\t-- Belts\n")
end

local report = SS:FindFirstChild("BodyClothInstallReport") or Instance.new("StringValue")
report.Name = "BodyClothInstallReport"
report.Value = table.concat(lines, "\n")
report.Parent = SS
print(report.Value)

--!strict
-- BodyCloth: draws underarmour and cloth trousers straight onto a character's body (classic Shirt / Pants), no extra parts.
-- Dependencies: EquipmentData (slot ids, item looks). Called by ArmorVisuals.apply on the server and on preview clones.
-- Public API: BodyCloth.sheetFor(slotType, def) -> string?, BodyCloth.apply(char, equipment) -> { [slotType]: true }

local EQ = require(script.Parent:WaitForChild("EquipmentData")) :: any

local BodyCloth = {}

type Look = { style: string?, color: Color3?, quilted: boolean?, sheet: string? }
type ItemDef = { look: Look? }
type Layer = { class: string, name: string, property: string }

BodyCloth.CFG = {
	-- Uploaded sheets (roblox/assets/cloth, painted by roblox/textures/tools/paint_body_cloth.py). 0 = not uploaded:
	-- that slot is then left to ArmorVisuals, which draws it the old way.
	Sheets = {
		LinenShirt = 0,
		QuiltedShirt = 0,
		ClothTrousers = 0,
		WoolTunic = 0,
		PilgrimWrap = 0,
		LeatherJack = 0,
		MailShirt = 0,
		ArmingDoublet = 0,
		Wardweave = 0,
		FighterWraps = 0,
		DeckhandStripes = 0,
		Brocade = 0,
		Shroud = 0,
		ScaleVest = 0,
		FurTunic = 0,
		MailHauberk = 0,
		Brigandine = 0,
		PlateHarness = 0,
		LamellarCorselet = 0,
		SplintedGambeson = 0,
		PaddedHose = 0,
		LeatherBreeches = 0,
		SplintedLeggings = 0,
		MailChausses = 0,
		PlatedLegs = 0,
		ViaticCoat = 0,
		InquisitorCassock = 0,
		VigilShirt = 0,
		ShudderingCoat = 0,
		WailRags = 0,
		SangiovessaDoublet = 0,
		SyrahvorraJack = 0,
		BelethHides = 0,
		AesirWeave = 0,
		GuildLivery = 0,
		GreenGuildSmock = 0,
		SwampbornWrap = 0,
		ShipwrightRig = 0,
		StormwallOilskin = 0,
		AshMournerShift = 0,
		ShamanBindings = 0,
		RebelCoat = 0,
		ValleyVestment = 0,
		Tidecloth = 0,
		Emberwrap = 0,
		AglioneroDoublet = 0,
		BarolerisCoat = 0,
		AmarantisRobe = 0,
		BrunelciaVest = 0,
		MontefalcorTunic = 0,
		NebbiarnoHabit = 0,
		MalbecariSilks = 0,
		TempranissioCoat = 0,
		LevitharCoat = 0,
		NoNameWaistcoat = 0,
		CaptainsCoat = 0,
		NaturalistCoat = 0,
		ViaticBreeches = 0,
		InquisitorHose = 0,
		VessinaHose = 0,
		BelethLegwraps = 0,
		DeckSlops = 0,
		AshLegBindings = 0,
		AesirGreaveweave = 0,
		SwampbornLegwraps = 0,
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
		setLayer(char, layer, sheet, def and def.look and def.look.color)
		local look = def and def.look
		local overlay = look and not look.sheet and look.style and CFG.Overlay[slotType] and CFG.Overlay[slotType][look.style]
		if sheet and not overlay then drawn[slotType] = true end
	end
	return drawn
end

return BodyCloth

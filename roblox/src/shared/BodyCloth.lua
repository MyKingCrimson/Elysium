--!strict
-- BodyCloth: draws underarmour and cloth trousers straight onto a character's body (classic Shirt / Pants), no extra parts.
-- Dependencies: EquipmentData (slot ids, item looks), OutfitSheets (uploaded sheets of the drawn outfits; optional). Called by ArmorVisuals.apply on the server and on preview clones.
-- Public API: BodyCloth.sheetFor(slotType, def) -> string?, BodyCloth.apply(char, equipment) -> { [slotType]: true }

local EQ = require(script.Parent:WaitForChild("EquipmentData")) :: any

local BodyCloth = {}

-- legs: an outfit brings its own legs (a Pants sheet); asPainted: its sheets carry their own colours, look.color is only the item picture's
type Look = { style: string?, color: Color3?, quilted: boolean?, sheet: string?, coat: boolean?, legs: string?, asPainted: boolean?, set: string? }
type ItemDef = { look: Look? }
type Layer = { class: string, name: string, property: string }

BodyCloth.CFG = {
	-- Uploaded sheets (roblox/assets/cloth, painted by roblox/textures/tools/paint_body_cloth.py). 0 = not uploaded:
	-- that slot is then left to ArmorVisuals, which draws it the old way.
	Sheets = {
		LinenShirt = 120070650768059,
		QuiltedShirt = 76297872841755,
		ClothTrousers = 79425951416390,
		WoolTunic = 71999911220377,
		PilgrimWrap = 87189545269811,
		LeatherJack = 135668855440913,
		MailShirt = 83739511056531,
		ArmingDoublet = 139328130367002,
		Wardweave = 124505435977652,
		FighterWraps = 125611641555083,
		DeckhandStripes = 85426094669978,
		Brocade = 111244622054811,
		Shroud = 81924777537524,
		ScaleVest = 101825580280552,
		FurTunic = 91457509782814,
		MailHauberk = 76446208832057,
		Brigandine = 124735415983601,
		PlateHarness = 102044458029181,
		LamellarCorselet = 82032209319934,
		SplintedGambeson = 105038446286938,
		PaddedHose = 130925401105202,
		LeatherBreeches = 92624652523289,
		SplintedLeggings = 91191834598288,
		MailChausses = 91852752982412,
		PlatedLegs = 98097167225885,
		ViaticCoat = 91664465467017,
		InquisitorCassock = 105761257857296,
		VigilShirt = 79753117366938,
		ShudderingCoat = 121681069198261,
		WailRags = 113569042375903,
		SangiovessaDoublet = 98305939707716,
		SyrahvorraJack = 124887240572776,
		BelethHides = 122975423199220,
		AesirWeave = 87870857449047,
		GuildLivery = 108458899636617,
		GreenGuildSmock = 117021909369824,
		SwampbornWrap = 109495490533020,
		ShipwrightRig = 121962746352245,
		StormwallOilskin = 108722150483988,
		AshMournerShift = 84783045466934,
		ShamanBindings = 137153762260966,
		RebelCoat = 116652257050562,
		ValleyVestment = 90878067621030,
		Tidecloth = 128378719987662,
		Emberwrap = 110921586792191,
		AglioneroDoublet = 121999322611316,
		BarolerisCoat = 105647959985753,
		AmarantisRobe = 79343230259792,
		BrunelciaVest = 92415221461213,
		MontefalcorTunic = 138381745633621,
		NebbiarnoHabit = 71366420092327,
		MalbecariSilks = 91034388656025,
		TempranissioCoat = 88890444801635,
		LevitharCoat = 82376343513120,
		NoNameWaistcoat = 108886400743598,
		CaptainsCoat = 101254041361838,
		NaturalistCoat = 134948153893695,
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

-- The drawn outfits' sheet ids are written by the upload step into their own module, so this file never changes for them.
local outfitModule = script.Parent:FindFirstChild("OutfitSheets")
if outfitModule and outfitModule:IsA("ModuleScript") then
	for name, id in pairs(require(outfitModule) :: any) do CFG.Sheets[name] = id end
end

local function uploaded(sheet: string?): boolean
	return sheet ~= nil and (CFG.Sheets[sheet] or 0) ~= 0
end

-- The sheet an item is drawn with, or nil when it is not drawn clothing (or its sheet is not uploaded yet).
function BodyCloth.sheetFor(slotType: string, def: ItemDef?): string?
	local look = def and def.look
	if not (look and CFG.Layers[slotType]) then return nil end
	local styles = CFG.ByStyle[slotType]
	local sheet = look.sheet or (look.quilted and CFG.Quilted[slotType]) or (styles and look.style and styles[look.style])
	return if uploaded(sheet) then sheet else nil
end

-- An outfit's legs show wherever no other cloth trousers are worn: on their own, and under legwear that is strapped on
-- (a sculpted set, mail or plate), so armour always lies over one whole outfit (owner's rule: underarmour is the base plate).
local function outfitLegs(equipment: any, pants: ItemDef?): string?
	local under = EQ.itemAt(equipment, "Underarmor") :: ItemDef?
	local legs = under and under.look and under.look.legs
	if not uploaded(legs) then return nil end
	local look = pants and pants.look
	if not look then return legs end
	local overlay = CFG.Overlay.Pants
	local strapped = not look.sheet and (look.set ~= nil or (look.style ~= nil and overlay[look.style] == true))
	return if strapped then legs else nil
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
		local tint: Color3? = def and def.look and not def.look.asPainted and def.look.color or nil
		local base = CFG.Base[slotType]
		if not def and base and (CFG.Sheets[base.sheet] or 0) ~= 0 then
			sheet, tint = base.sheet, base.color
		end
		local legs = if slotType == "Pants" then outfitLegs(equipment, def) else nil
		local look = def and def.look
		local overlay = look and not look.sheet and look.style and CFG.Overlay[slotType] and CFG.Overlay[slotType][look.style]
		if look and base and slotType == "Pants" and look.set and not look.sheet and not overlay then
			-- every set has its own sculpted legs, leather and cloth ones too: they go on over plain hose (a set's colour is its glow, not a dye)
			overlay, sheet, tint = true, if uploaded(base.sheet) then base.sheet else sheet, base.color
		end
		setLayer(char, layer, legs or sheet, if legs then nil else tint)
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

--!strict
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

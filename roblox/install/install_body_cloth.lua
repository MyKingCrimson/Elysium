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
	} :: { [string]: number },
	-- Which slot is drawn through which clothing instance.
	Layers = {
		Underarmor = { class = "Shirt", name = "ElysiumShirt", property = "ShirtTemplate" },
		Pants = { class = "Pants", name = "ElysiumPants", property = "PantsTemplate" },
	} :: { [string]: Layer },
	-- Slot and look.style to a sheet. A look may name its own with look.sheet. Styles not listed stay sculpted.
	ByStyle = {
		Underarmor = { cloth = "LinenShirt" },
		Pants = { cloth = "ClothTrousers" },
	} :: { [string]: { [string]: string } },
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

-- Draws the worn underarmour and trousers on the body and returns the slot types it covered,
-- so the caller skips building parts or meshes for them. Removes a layer whose slot is empty.
function BodyCloth.apply(char: Model, equipment: any): { [string]: boolean }
	local drawn: { [string]: boolean } = {}
	for slotType, layer in pairs(CFG.Layers) do
		local def = EQ.itemAt(equipment, slotType) :: ItemDef?
		local sheet = BodyCloth.sheetFor(slotType, def)
		setLayer(char, layer, sheet, def and def.look and def.look.color)
		if sheet then drawn[slotType] = true end
	end
	return drawn
end

return BodyCloth
]==]
module.Parent = RS
note("BodyCloth: written")

local function patch(script, label, find, replace)
	if not script then note(label .. ": SCRIPT MISSING") return end
	local source = script.Source
	if string.find(source, replace, 1, true) then note(label .. ": already patched") return end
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
]==] .. "\n\t-- Belts\n")
end

local report = SS:FindFirstChild("BodyClothInstallReport") or Instance.new("StringValue")
report.Name = "BodyClothInstallReport"
report.Value = table.concat(lines, "\n")
report.Parent = SS
print(report.Value)

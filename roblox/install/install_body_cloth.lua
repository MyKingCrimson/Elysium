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

local report = SS:FindFirstChild("BodyClothInstallReport") or Instance.new("StringValue")
report.Name = "BodyClothInstallReport"
report.Value = table.concat(lines, "\n")
report.Parent = SS
print(report.Value)

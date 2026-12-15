"""Builds roblox/install/install_body_cloth.lua: writes the BodyCloth module and hooks it into the live ArmorVisuals.
Dependencies: roblox/src/shared/BodyCloth.lua. Usage: python roblox/tools/build_install_cloth.py
The live ArmorVisuals runs ahead of the repository, so it is patched in place by anchor, never replaced.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

TEMPLATE = r"""-- Elysium: drawn underarmour (BodyCloth). Run once in Studio, edit mode. Safe to run again.
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local lines = {}
local function note(text) table.insert(lines, text) end

local module = RS:FindFirstChild("BodyCloth") or Instance.new("ModuleScript")
module.Name = "BodyCloth"
module.Source = [==[%SERVICE%]==]
module.Parent = RS
note("BodyCloth: written")

-- ItemModels: armour pieces now leave the waist and thighs to the drawn layer (CFG.Worn).
local models = RS:FindFirstChild("ItemModels")
if models then
	models.Source = [==[%MODELS%]==]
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
	patch(ED, "EquipmentData underarmours", "\t-- Belts\n", [==[%ITEMS%]==] .. "\n\t-- Belts\n")
end

local report = SS:FindFirstChild("BodyClothInstallReport") or Instance.new("StringValue")
report.Name = "BodyClothInstallReport"
report.Value = table.concat(lines, "\n")
report.Parent = SS
print(report.Value)
"""

def main():
    service = (ROOT / "src/shared/BodyCloth.lua").read_text()
    assert "]==]" not in service
    out = ROOT / "install/install_body_cloth.lua"
    items = (ROOT / "install/body_cloth_items.lua.txt").read_text()
    out.write_text(TEMPLATE.replace("%SERVICE%", service).replace("%ITEMS%", items).replace("%MODELS%", (ROOT / "src/shared/ItemModels.lua").read_text()))
    print(out, out.stat().st_size)

if __name__ == "__main__":
    main()

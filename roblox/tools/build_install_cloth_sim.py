"""Builds roblox/install/install_cloth_sim.lua: the flowing-cloth modules, the client bootstrap, coat items and the ArmorVisuals hooks.
Dependencies: roblox/cloth/*.lua, roblox/install/cloth_items.lua.txt. Usage: python roblox/tools/build_install_cloth_sim.py
Run in Studio (edit mode) after importing Cape.fbx and CoatSkirt.fbx with the 3D importer; the live scripts are patched in place.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MODULES = ["ClothData", "ClothShapeData", "ClothSetDrapes", "ClothSolver", "ClothWear", "ClothSim"]

HEAD = r"""-- Elysium: flowing cloth (capes, coat skirts). Run once in Studio, edit mode. Safe to run again.
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local lines = {}
local function note(text) table.insert(lines, text) end
local function script(class, parent, name, source)
	local s = parent:FindFirstChild(name)
	if s and not s:IsA(class) then s = nil end
	s = s or Instance.new(class)
	s.Name = name
	s.Source = source
	s.Parent = parent
	note(name .. ": written")
end

-- 1. The imported meshes: a skinned MeshPart named after a kind of ClothData (Cape, CoatSkirt, FoldedCape...) anywhere in the workspace goes to ReplicatedStorage.ClothMeshes.
local folder = RS:FindFirstChild("ClothMeshes") or Instance.new("Folder")
folder.Name = "ClothMeshes"
folder.Parent = RS
for _, name in ipairs({ @MESHES@ }) do
	local found
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("MeshPart") and d.Name == name and d:FindFirstChildWhichIsA("Bone", true) then found = d break end
	end
	if found then
		local old = folder:FindFirstChild(name)
		if old then old.Parent = nil end
		local top = found
		while top.Parent ~= workspace do top = top.Parent end
		found.Anchored = true
		found.Parent = folder
		if top ~= found then top.Parent = nil end
		note(name .. ": mesh filed (" .. #found:GetDescendants() .. " descendants)")
	elseif folder:FindFirstChild(name) then
		note(name .. ": mesh already filed")
	else
		note(name .. ": MESH NOT FOUND, import " .. name .. ".fbx first (cloth of this kind will not show)")
	end
	-- An imported mesh carries its colour map in TextureID, which Color does not tint; a SurfaceAppearance does.
	local filed = folder:FindFirstChild(name)
	if filed and filed.TextureID ~= "" and not filed:FindFirstChildOfClass("SurfaceAppearance") then
		local look = Instance.new("SurfaceAppearance")
		look.ColorMap = filed.TextureID
		look.Parent = filed
		filed.TextureID = ""
		note(name .. ": colour map moved to a SurfaceAppearance")
	end
end

local function patch(target, label, find, replace, marker)
	if not target then note(label .. ": SCRIPT MISSING") return end
	local source = target.Source
	if string.find(source, marker, 1, true) then note(label .. ": already patched") return end
	local a, b = string.find(source, find, 1, true)
	if not a then note(label .. ": ANCHOR NOT FOUND, left alone") return end
	target.Source = string.sub(source, 1, a - 1) .. replace .. string.sub(source, b + 1)
	note(label .. ": patched")
end
"""

BONES = r"""
-- 2b. Studio's importer drops bones that carry no fabric: the two spare columns between panels that stand apart (panel_cloths.py). Without them
-- the grid is incomplete, so the cloth hangs stiff or finds no seat. Each spare column is a copy of the panel edge beside it.
for name, cols, rows in string.gmatch(RS.ClothShapeData.Source, "\n\t(%w+) = {[^\n]-Columns = (%d+), Rows = (%d+)") do
	local mesh = folder:FindFirstChild(name)
	local bones, added = {}, 0
	for _, d in ipairs(mesh and mesh:GetDescendants() or {}) do
		if d:IsA("Bone") then bones[d.Name] = d end
	end
	for row = 1, mesh and tonumber(rows) or 0 do
		for col = 1, tonumber(cols) do
			local id = "C" .. col .. "_" .. row
			local beside = bones["C" .. (col - 1) .. "_" .. row] or bones["C" .. (col + 1) .. "_" .. row]
			if not bones[id] and beside then
				local spare = Instance.new("Bone")
				spare.Name, spare.CFrame, spare.Parent = id, beside.CFrame, beside.Parent
				added += 1
			elseif not bones[id] then
				note(name .. ": bone " .. id .. " MISSING, import the mesh again")
			end
		end
	end
	if added > 0 then note(name .. ": " .. added .. " spare bones added") end
end
"""

TAIL = r"""
-- 3. Coats, in front of the belts.
patch(RS:FindFirstChild("EquipmentData"), "EquipmentData coats", "\t-- Belts\n", [==[%ITEMS%]==] .. "\n\t-- Belts\n", "RoadTrenchcoat = {")

-- 4. ArmorVisuals: the rigid cloak gives way to the flowing cape, and coats get their skirt.
local AV = RS:FindFirstChild("ArmorVisuals")
patch(AV, "ArmorVisuals require",
	"local EQ = require(script.Parent:WaitForChild(\"EquipmentData\"))\n",
	"local EQ = require(script.Parent:WaitForChild(\"EquipmentData\"))\n"
	.. "-- [ClothWear] flowing capes and coat skirts\n"
	.. "local CLOTHWEAR_MODULE = script.Parent:FindFirstChild(\"ClothWear\")\n"
	.. "local CLOTHWEAR = CLOTHWEAR_MODULE and require(CLOTHWEAR_MODULE)\n",
	"local CLOTHWEAR = ")
patch(AV, "ArmorVisuals cloak",
	"\tif look.kind == \"cloak\" then\n",
	"\tif look.kind == \"cloak\" and CLOTHWEAR and CLOTHWEAR.available(\"Cape\") then\n"
	.. "\t\treturn -- [ClothWear] the flowing cape is added by CLOTHWEAR.dress\n"
	.. "\telseif look.kind == \"cloak\" then\n",
	"CLOTHWEAR.available(\"Cape\")")
patch(AV, "ArmorVisuals dress",
	"\tmodel.Parent = char\n\tArmorVisuals.setHairHidden",
	"\tif CLOTHWEAR then CLOTHWEAR.dress(model, char, equipment, ctx.shadows) end -- [ClothWear]\n"
	.. "\tlocal headCovered = ArmorVisuals.hairHidden(equipment, look) == true -- [ClothWear] horns, ears and antlers go under a hood or helm\n"
	.. "\tchar:SetAttribute(\"ElysiumHeadCovered\", headCovered) -- RaceBodies.decorate reads this when it rebuilds the parts\n"
	.. "\tlocal raceParts = char:FindFirstChild(\"ElysiumRaceParts\")\n"
	.. "\tfor _, racePart in ipairs(raceParts and raceParts:GetChildren() or {}) do\n"
	.. "\t\tif racePart:IsA(\"BasePart\") and racePart:GetAttribute(\"HideUnderHelm\") then racePart.Transparency = headCovered and 1 or 0 end\n"
	.. "\tend\n"
	.. "\tmodel.Parent = char\n\tArmorVisuals.setHairHidden",
	"CLOTHWEAR.dress(")

local report = SS:FindFirstChild("ClothInstallReport") or Instance.new("StringValue")
report.Name = "ClothInstallReport"
report.Value = table.concat(lines, "\n")
report.Parent = SS
print(report.Value)
"""


def main():
    cloth = ROOT / "cloth"
    meshes = sorted(set(re.findall(r'Mesh = "(\w+)"', (cloth / "ClothData.lua").read_text())))
    body = HEAD.replace("@MESHES@", ", ".join(f'"{name}"' for name in meshes)) + "\n-- 2. Modules and the client bootstrap.\n"
    for name in MODULES:
        source = (cloth / f"{name}.lua").read_text()
        assert "]==]" not in source
        body += f'script("ModuleScript", RS, "{name}", [==[{source}]==])\n'
    client = (cloth / "ClothClient.client.lua").read_text()
    body += ('script("LocalScript", game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts"), "ClothClient", [==['
             + client + "]==])\n")
    body += BONES + TAIL.replace("%ITEMS%", (ROOT / "install/cloth_items.lua.txt").read_text())
    out = ROOT / "install/install_cloth_sim.lua"
    out.write_text(body)
    print(out, out.stat().st_size)


if __name__ == "__main__":
    main()

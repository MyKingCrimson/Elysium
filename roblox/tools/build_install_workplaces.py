"""Builds roblox/install/install_workplaces.lua and undo_workplaces.lua: modelled veins, mine gear, stations, stall and loot bags.

Purpose: edit-mode scripts that file the imported meshes, add WorkplaceModels and swap a few lines in four live scripts, there and back. Other lines are not touched.
Dependencies: src/server/WorkplaceModels.lua, models/items/workplaces.sizes.json (each mesh's size and centre, measured from the FBX files).
Usage: python roblox/tools/build_install_workplaces.py [--patch-repo]   (--patch-repo puts the same lines into the repo's own copies)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPO = {"CraftWorld": "craft/CraftWorld.lua", "CraftServer": "craft/CraftServer.lua", "CraftClient": "craft/CraftClient.lua", "LootService": "src/server/LootService.lua"}
PLACE = {"CraftWorld": "ServerScriptService", "CraftServer": "ServerScriptService", "LootService": "ServerScriptService", "CraftClient": "StarterPlayer.StarterPlayerScripts"}


def after(anchor: str, added: str) -> tuple[str, str]:
    return anchor, anchor + added


def before(anchor: str, added: str) -> tuple[str, str]:
    return anchor, added + anchor


GLASS = '''Material = Enum.Material.Neon, Transparency = 0.15, CanCollide = false, Parent = parent })\n'''
SWAPS: dict[str, list[tuple[str, str]]] = {
    "CraftWorld": [
        after('local D = require(ReplicatedStorage:WaitForChild("Craft"):WaitForChild("CraftData"))\n',
              'local WM = require(script.Parent:WaitForChild("WorkplaceModels")) -- [Workplaces] modelled looks over the plain parts\n'),
        before('\tmodel.PrimaryPart = rock\n\tmodel:SetAttribute("VeinId", id)\n', '''\t-- [Workplaces]
\tlocal growth = WM.vein(model, rock, oreId, o.gem == true, crystalColor, veinCount)
\tif growth and o.glint > 0.4 then
\t\tlocal light = Instance.new("PointLight")
\t\tlight.Color, light.Brightness, light.Range, light.Shadows = crystalColor, 0.6 * o.glint, 7, false
\t\tlight.Parent = growth
\tend
'''),
        ("\tcd.Parent = rock\n", "\tcd.Parent = model -- [Workplaces] a click on the stone or the ore counts too\n"),
        before("\treturn p\nend\n\nlocal function lantern(", '\tif WM.put("MineTorch", cf, parent) then p.Transparency, flame.Transparency = 1, 1 end -- [Workplaces] the fire itself is the flame\n'),
        after(GLASS, '''\tif WM.put("MineLantern", CFrame.new(pos), parent) then -- [Workplaces]
\t\tWM.clear(parent, { "Chain", "LanternCap" })
\t\tglass.Size = Vector3.new(0.42, 0.62, 0.42)
\tend
'''),
        before('\t\tif k % 2 == 1 then lantern(model,', '''\t\tif WM.put("MineFrame", base, model, { shadow = true }) then -- [Workplaces]
\t\t\tWM.veil(model, { "Post" })
\t\t\tWM.clear(model, { "Cap" })
\t\tend
'''),
        before("\t-- the lift: a cage at the shaft bottom", '''\t-- [Workplaces]
\tif WM.put("MineCart", look * CFrame.new(0, 0.55, -L + 6), model, { shadow = true }) then
\t\tWM.veil(model, { "Cart" })
\t\tWM.clear(model, { "CartBand", "CartOre", "Wheel" })
\tend
\tif WM.put("MineCrate", look * CFrame.new(4, 0, -9) * CFrame.Angles(0, 0.3, 0), model, { scale = 1.06, shadow = true }) then
\t\tWM.put("MineCrate", look * CFrame.new(4.2, 2.52, -9.2) * CFrame.Angles(0, -0.2, 0), model, { scale = 0.82, shadow = true })
\t\tWM.veil(model, { "Crate" })
\tend
'''),
        before("\tlantern(m, (cf * CFrame.new(-3.4, 9.6, 1.6)).Position, 22)\n", '''\t-- [Workplaces]
\tif WM.put("MineFrame", cf * CFrame.new(0, 0, 0.5), m, { scale = Vector3.new(1.02, 1.06, 1.3), shadow = true }) then
\t\tWM.veil(m, { "Post" })
\t\tWM.clear(m, { "Lintel" })
\tend
\tif WM.put("MineCart", cf * CFrame.new(5.5, 1.1, 9) * CFrame.Angles(0, 0.5, 0.25) * CFrame.new(0, -1.05, 0), m, { shadow = true }) then
\t\tWM.veil(m, { "Cart" })
\tend
'''),
        after('\tsmoke.Parent = m:FindFirstChild("Chimney")\n', '''\t-- [Workplaces] the glow becomes the bed under the coals
\tif WM.put("Furnace", cf, m, { scale = size, tint = great and WM.CFG.GreatBrick or nil, shadow = true }) then
\t\tWM.veil(m, { "Body", "Chimney" })
\t\tmouth.CanCollide = false
\t\tmouth.Size = Vector3.new(2.6, 0.12, 1.7) * size
\t\tmouth.CFrame = cf * CFrame.new(0, 0.95 * size, -1.8 * size)
\tend
'''),
        before("\treturn top\nend\nfunction STATION_BUILD.Jeweller(", '''\t-- [Workplaces]
\tif WM.put("SmithAnvil", cf, m, { shadow = true }) then
\t\tWM.veil(m, { "Stump", "Body" })
\t\tWM.clear(m, { "Horn", "Waist" })
\tend
\tif WM.put("QuenchTrough", cf * CFrame.new(3.2, 0, 0), m, { shadow = true }) then
\t\tWM.veil(m, { "Trough" })
\t\tlocal water = m:FindFirstChild("Water")
\t\twater.Size, water.CFrame = Vector3.new(1.6, 0.1, 3.5), cf * CFrame.new(3.2, 1.2, 0)
\tend
'''),
        before("\treturn top\nend\nfunction STATION_BUILD.GreatFurnace(", '''\t-- [Workplaces]
\tif WM.put("JewellerBench", cf, m, { shadow = true }) then
\t\tWM.veil(m, { "Body" })
\t\tWM.clear(m, { "Leg" })
\t\tlamp.CanCollide = false
\t\tlamp.Size, lamp.CFrame = Vector3.new(0.28, 0.4, 0.28), cf * CFrame.new(1.8, 3.95, 0.6)
\tend
'''),
        before('\tpart({ Name = "WineBasin",', '\tlocal brick = m:FindFirstChild("Look") -- [Workplaces]\n\tif brick then WM.tint(brick, WM.CFG.Crimson) end\n'),
        before("\treturn top\nend\n\n-- (crafting framework) an NPC who teaches", '''\t-- [Workplaces]
\tif WM.put("Workbench", cf, m, { shadow = true }) then
\t\tWM.veil(m, { "Body" })
\t\tWM.clear(m, { "Leg", "Cloth", "Strap", "Shears" })
\tend
'''),
        before("\treturn stall\nend\n", '''\t-- [Workplaces]
\tif WM.put("SupplyStall", cf * CFrame.Angles(0, math.pi, 0), m, { shadow = true }) then
\t\tWM.veil(m, { "Counter" })
\t\tWM.clear(m, { "Awning", "Post" })
\tend
'''),
    ],
    "CraftServer": [("\tlocal cd = vein.PrimaryPart and vein.PrimaryPart:FindFirstChildOfClass(\"ClickDetector\")\n",
                     "\tlocal cd = vein:FindFirstChildWhichIsA(\"ClickDetector\", true) -- [Workplaces] on the whole vein\n")],
    "CraftClient": [
        after("\tlocal h = rock.Size / 2\n\tfor i = 1, stage * 3 do\n", ""),
        ("\t\tcrack.CFrame = rock.CFrame * CFrame.new(lp) * CFrame.Angles(0, 0, rng:NextNumber() * 2 - 1)\n",
         '''\t\tlocal roll = rng:NextNumber() * 2 - 1
\t\tcrack.CFrame = rock.CFrame * CFrame.new(lp) * CFrame.Angles(0, 0, roll)
\t\t-- [Workplaces] a modelled stone is rounder than its box: lay the crack on the stone itself
\t\tlocal stone = vein:FindFirstChild("Stone")
\t\tif stone then
\t\t\tlocal look = RaycastParams.new()
\t\t\tlook.FilterType = Enum.RaycastFilterType.Include
\t\t\tlook.FilterDescendantsInstances = { stone }
\t\t\tlocal from = rock.CFrame * (lp * 1.6)
\t\t\tlocal hit = workspace:Raycast(from, (rock.CFrame * Vector3.new(0, lp.Y * 0.5, 0) - from) * 1.2, look)
\t\t\tif hit then
\t\t\t\tcrack.CFrame = CFrame.lookAt(hit.Position, hit.Position + hit.Normal) * CFrame.Angles(0, 0, roll)
\t\t\telse
\t\t\t\tcrack.Transparency = 1
\t\t\tend
\t\tend
'''),
    ],
    "LootService": [
        after('local CFG = require(ReplicatedStorage:WaitForChild("LootConfig"))\n', 'local WM = require(script.Parent:WaitForChild("WorkplaceModels")) -- [Workplaces]\n'),
        before("\tm.PrimaryPart = body\n\t-- the pivot is the spot", '''\t-- [Workplaces] a tied leather sack over the unseen body
\tif WM.put("LootBag", CFrame.identity, m, { tint = WM.CFG.Sack }) then
\t\tWM.veil(m, { "Sack" })
\t\tWM.clear(m, { "Neck", "Cord", "Tuft" })
\tend
'''),
        after('\t\t\t\tif p and p:IsA("BasePart") then p.Color = CFG.Look.DeathSack end\n\t\t\tend\n',
              '\t\t\tlocal look = model:FindFirstChild("Look") -- [Workplaces]\n\t\t\tif look and look:IsA("BasePart") then WM.tint(look, WM.CFG.DeathSack) end\n'),
    ],
}
SWAPS["CraftClient"].pop(0)

SCRIPT = r'''-- %TITLE% (generated by roblox/tools/build_install_workplaces.py; do not edit). Run in Edit mode. Safe to run again.
local SSS, STORE = game:GetService("ServerScriptService"), game:GetService("ServerStorage")
local PLACE = { ServerScriptService = SSS, ["StarterPlayer.StarterPlayerScripts"] = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts") }
local SWAPS = {
%SWAPS%}
local function find(text, piece)
	local a, b = string.find(text, piece, 1, true)
	return a, b
end
-- every text is worked out first; nothing is written unless all of it fits
local ready, trouble, changed = {}, {}, 0
for _, script in ipairs(SWAPS) do
	local target = PLACE[script.place] and PLACE[script.place]:FindFirstChild(script.name)
	if not target then
		table.insert(trouble, script.name .. " is missing")
	else
		local text = target.Source
		for i, swap in ipairs(script) do
			local old, new = swap[1], swap[2]
			local newAt, oldAt = find(text, new), find(text, old)
			if newAt and (#new > #old or not oldAt) then
				continue
			elseif oldAt then
				local a, b = find(text, old)
				if find(string.sub(text, b + 1), old) then table.insert(trouble, script.name .. " " .. i .. " is there twice") end
				text = string.sub(text, 1, a - 1) .. new .. string.sub(text, b + 1)
				changed += 1
			else
				table.insert(trouble, script.name .. " " .. i .. " does not fit")
			end
		end
		table.insert(ready, { target, text })
	end
end
%BODY%'''

INSTALL_BODY = r'''local SIZES = {
%SIZES%}
-- the meshes: from the imported pack models in workspace, seated by their measured middle
local store = STORE:FindFirstChild("WorkplaceMeshes")
local filed, off = 0, {}
if #trouble == 0 then
	if not store then
		store = Instance.new("Folder")
		store.Name, store.Parent = "WorkplaceMeshes", STORE
	end
	for _, pack in ipairs(workspace:GetChildren()) do
		if pack:IsA("Model") and string.sub(pack.Name, 1, 15) == "pack_workplaces" then
			for _, d in ipairs(pack:GetDescendants()) do
				local m = d:IsA("MeshPart") and SIZES[(string.gsub(d.Name, "%.%d+$", ""))]
				if m then
					local k = d.Size / m.size
					if math.max(math.abs(k.X - 1), math.abs(k.Y - 1), math.abs(k.Z - 1)) > 0.05 then
						table.insert(off, d.Name .. " " .. tostring(d.Size))
					else
						d.Name = string.gsub(d.Name, "%.%d+$", "")
						local old = store:FindFirstChild(d.Name)
						if old then old.Parent = nil end
						d.Size = m.size
						d:SetAttribute("Rel", CFrame.new(m.centre))
						d.Anchored, d.CanCollide, d.CanTouch = true, false, false
						pcall(function()
							d.CollisionFidelity = m.solid and Enum.CollisionFidelity.Default or Enum.CollisionFidelity.Box
							d.RenderFidelity = Enum.RenderFidelity.Automatic
						end)
						d.CFrame = CFrame.identity
						d.Parent = store
						filed += 1
					end
				end
			end
			if #off == 0 then pack.Parent = nil end
		end
	end
end
if #trouble > 0 then
	print("Workplaces: nothing changed. " .. table.concat(trouble, "; "))
else
	local module = SSS:FindFirstChild("WorkplaceModels")
	if not module then
		module = Instance.new("ModuleScript")
		module.Name, module.Parent = "WorkplaceModels", SSS
	end
	module.Source = [======[
%MODULE%]======]
	for _, r in ipairs(ready) do r[1].Source = r[2] end
	local absent = {}
	for name in pairs(SIZES) do
		if not store:FindFirstChild(name) then table.insert(absent, name) end
	end
	print(("Workplaces: %d places changed, %d meshes filed, %d still missing (those keep the plain look) %s"):format(changed, filed, #absent, table.concat(absent, " ")))
	if #off > 0 then print("Workplaces: wrong size, left alone: " .. table.concat(off, "; ")) end
end
'''
UNDO_BODY = r'''if #trouble > 0 then
	print("Workplaces: nothing changed. " .. table.concat(trouble, "; "))
else
	for _, r in ipairs(ready) do r[1].Source = r[2] end
	local module = SSS:FindFirstChild("WorkplaceModels")
	if module then module.Parent = nil end
	print(("Workplaces: %d places put back; the meshes stay in ServerStorage"):format(changed))
end
'''


def vec(v: list[float]) -> str:
    return f"Vector3.new({', '.join(f'{x:g}' for x in v)})"


def rows(flip: bool) -> str:
    text = ""
    for name, swaps in SWAPS.items():
        text += f'\t{{ name = "{name}", place = "{PLACE[name]}",\n'
        for old, new in swaps:
            a, b = (new, old) if flip else (old, new)
            text += f"\t\t{{ [=====[\n{a}]=====], [=====[\n{b}]=====] }},\n"
        text += "\t},\n"
    return text


def main() -> None:
    sizes = json.loads((ROOT / "models/items/workplaces.sizes.json").read_text())
    size_rows = "".join(f'\t["{n}"] = {{ size = {vec(m["size"])}, centre = {vec(m["centre"])}{", solid = true" if n.startswith("VeinRock") else ""} }},\n' for n, m in sorted(sizes.items()))
    module = (ROOT / "src/server/WorkplaceModels.lua").read_text()
    body = INSTALL_BODY.replace("%SIZES%", size_rows).replace("%MODULE%", module)
    for name, title, flip, tail in (("install_workplaces", "Modelled mines, smithies, stalls and loot bags", False, body), ("undo_workplaces", "Mines, smithies, stalls and loot bags back to plain parts", True, UNDO_BODY)):
        text = SCRIPT.replace("%TITLE%", title).replace("%SWAPS%", rows(flip)).replace("%BODY%", tail)
        (ROOT / f"install/{name}.lua").write_text(text)
        print(name, len(text), "bytes")
    if "--patch-repo" in sys.argv:
        for name, swaps in SWAPS.items():
            path = ROOT / REPO[name]
            text = path.read_text()
            for old, new in swaps:
                if new in text and len(new) > len(old):
                    continue
                assert text.count(old) == 1, (name, text.count(old), old)
                text = text.replace(old, new)
            path.write_text(text)


if __name__ == "__main__":
    main()

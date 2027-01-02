"""Builds roblox/install/install_workplaces.lua and undo_workplaces.lua: modelled veins with five breaking stages, mine gear, stations, stall, loot bags, lumps and ingots, and their F2 entries.

Purpose: edit-mode scripts that file the imported meshes, add WorkplaceModels and swap a few lines in seven live scripts, there and back. Other lines are not touched.
Dependencies: src/server/WorkplaceModels.lua, src/shared/VeinLook.lua, models/items/workplaces.sizes.json (each mesh's size and centre, measured from the FBX files).
Usage: python roblox/tools/build_install_workplaces.py [--patch-repo]   (--patch-repo puts the same lines into the repo's own copies)
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPO = {"CraftWorld": "craft/CraftWorld.lua", "CraftServer": "craft/CraftServer.lua", "CraftClient": "craft/CraftClient.lua", "LootService": "src/server/LootService.lua",
        "AdminServer": "src/server/AdminServer.server.lua", "ItemModels": "src/shared/ItemModels.lua", "ItemModelData": "src/shared/ItemModelData.lua"}
PLACE = {"CraftWorld": "ServerScriptService", "CraftServer": "ServerScriptService", "LootService": "ServerScriptService", "CraftClient": "StarterPlayer.StarterPlayerScripts",
         "AdminServer": "ServerScriptService", "ItemModels": "ReplicatedStorage", "ItemModelData": "ReplicatedStorage"}


def after(anchor: str, added: str) -> tuple[str, str]:
    return anchor, anchor + added


def before(anchor: str, added: str) -> tuple[str, str]:
    return anchor, added + anchor


GLASS = '''Material = Enum.Material.Neon, Transparency = 0.15, CanCollide = false, Parent = parent })\n'''
_ids = ROOT / "models/items/workplaces.pictures.json"  # asset ids of the grey "Vein<Ore>_Emissive" pictures, filled in after their upload
PICTURES = json.loads(_ids.read_text()) if _ids.exists() else {}
SIZES = json.loads((ROOT / "models/items/workplaces.sizes.json").read_text())
GOODS = sorted(n for n in SIZES if n.startswith("OreGoods_"))  # carried pieces: filed with the other item meshes
SWAPS: dict[str, list[tuple[str, str]]] = {
    "CraftWorld": [
        after('local D = require(ReplicatedStorage:WaitForChild("Craft"):WaitForChild("CraftData"))\n',
              'local WM = require(script.Parent:WaitForChild("WorkplaceModels")) -- [Workplaces] modelled looks over the plain parts\n'),
        before('\tmodel.PrimaryPart = rock\n\tmodel:SetAttribute("VeinId", id)\n', '''\t-- [Workplaces]
\tlocal growth = WM.vein(model, rock, oreId, kind == "Face" and cf * CFrame.Angles(0, rng:NextNumber() * 0.7 - 0.35, 0) or kind and cf or cf * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0), kind)
\tif growth and o.glint > 0.4 then
\t\tlocal light = Instance.new("PointLight")
\t\tlight.Color, light.Brightness, light.Range, light.Shadows = crystalColor, 0.6 * o.glint, 9, false
\t\tlight.Parent = growth
\tend
'''),
        ("function W.makeVein(siteId, oreId, mode, zone, cf, rng, embedded)\n",
         "function W.makeVein(siteId, oreId, mode, zone, cf, rng, embedded, kind) -- [Workplaces] kind: \"Face\" (on the floor, looks along cf), \"Wall\" (cf on the wall's plane, looking out) or a seam by name (\"CopperWall\")\n"),
        # modelled veins are wider than the old boxes: they stand in a ring that leaves room for each
        after("\t\tlocal r = (i == 1) and 0 or (4 + rng:NextNumber() * spread)\n", """\t\tlocal span = WM.span(ore) -- [Workplaces]
\t\tif span > 0 and i > 1 then a, r = (i + a / 20) * 2 * math.pi / (n - 1), math.max(r, span * 1.15) end
"""),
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
        after('\tsmoke.Parent = m:FindFirstChild("Chimney")\n', '''\t-- [Workplaces] the old glow keeps the light and carries the flames
\tif WM.put("Furnace", cf, m, { scale = size, tint = great and WM.CFG.GreatBrick or nil, shadow = true }) then
\t\tWM.veil(m, { "Body", "Chimney" })
\t\tmouth.CanCollide, mouth.Transparency = false, 1
\t\tmouth.Size = Vector3.new(1.6, 0.2, 1) * size
\t\tmouth.CFrame = cf * CFrame.new(0, 1.3 * size, -1.3 * size)
\t\tlocal fire = Instance.new("Fire") -- the flames; the coals and the white heart are meshes
\t\tfire.Size, fire.Heat = 4 * size, 5
\t\tfire.Color, fire.SecondaryColor = hex("#ff9a3c"), hex("#7a1e08")
\t\tfire.Parent = mouth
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
        before("\tlocal x = -11\n\tfor _, kind in ipairs(entry.stations) do\n", """\t-- [Workplaces] what a smith keeps at hand: the crucible before the furnace, the tools behind the anvil
\tWM.put("Crucible", face * CFrame.new(-12, 0.4, -5), m, { shadow = true })
\tWM.put("ToolRack", face * CFrame.new(-4, 0.4, 6.6), m, { shadow = true })
"""),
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
    "CraftServer": [
        ("for _, vein in pairs(W.veins) do\n\tlocal cd = vein.PrimaryPart and vein.PrimaryPart:FindFirstChildOfClass(\"ClickDetector\")\n",
         "local function clickable(vein) -- [Workplaces] the click counts on the whole vein, also on one made later\n\tlocal cd = vein:FindFirstChildWhichIsA(\"ClickDetector\", true)\n"),
        ("\t\t\tif not (s and s.vein == vein) then MINE.start(player, vein) end\n\t\tend)\n\tend\nend\n",
         "\t\t\tif not (s and s.vein == vein) then MINE.start(player, vein) end\n\t\tend)\n\tend\nend\nfor _, vein in pairs(W.veins) do clickable(vein) end\nW.added = clickable -- [Workplaces] the F2 menu calls it\n"),
    ],
    "CraftClient": [
        after('local craftRemote = ReplicatedStorage:WaitForChild("CraftRemote")\n', 'local VeinLook = require(ReplicatedStorage:WaitForChild("VeinLook")) -- [Workplaces] modelled veins break in stages\n'),
        ('\t\t\tif p:IsA("BasePart") then s.orig[p] =', '\t\t\tif p:IsA("BasePart") and p:GetAttribute("Piece") == nil then s.orig[p] ='),
        after("\tif stage == s.stage then return end\n\ts.stage = stage\n", "\tif VeinLook.owns(vein) then VeinLook.stage(vein, stage) return end -- [Workplaces]\n"),
        ("\t\t\t\tdebris(from, rock.Color, 1, 28, 0.9) -- the chunk\n\t\t\t\tdebris(from, Color3.fromHex(C.Ores[vein:GetAttribute(\"Ore\")].color), 4, 20, 0.3)\n",
         "\t\t\t\tif VeinLook.owns(vein) then -- [Workplaces]\n\t\t\t\t\tVeinLook.hit(vein, from, true)\n\t\t\t\telse\n\t\t\t\t\tdebris(from, rock.Color, 1, 28, 0.9) -- the chunk\n\t\t\t\t\tdebris(from, Color3.fromHex(C.Ores[vein:GetAttribute(\"Ore\")].color), 4, 20, 0.3)\n\t\t\t\tend\n"),
        ("\tdebris(rock.Position, rock.Color, 14, 22, 0.5)\n", "\tif not VeinLook.owns(vein) then debris(rock.Position, rock.Color, 14, 22, 0.5) end -- [Workplaces]\n"),
        after("\tlocal s = vs(vein)\n\ts.hidden = hidden\n", "\tif hidden and VeinLook.owns(vein) then VeinLook.hide(vein) end -- [Workplaces]\n"),
        after("\tsound(C.Sounds.Crumble, rock, 0.8, 0.5)\n", "\tif VeinLook.owns(vein) then VeinLook.burst(vein) end -- [Workplaces]\n"),
        after("\tlocal s = vs(vein)\n\tsetHidden(vein, false)\n", "\tif VeinLook.owns(vein) then VeinLook.whole(vein) end -- [Workplaces]\n"),
    ],
    "AdminServer": [
        after("local function loreEntities()\n\tlocal list = table.clone(ENTITIES)\n", "\tfor _, e in ipairs(workplaceEntities()) do table.insert(list, e) end -- [Workplaces]\n"),
        before("local function loreEntities()\n", """-- [Workplaces] every ore vein and every piece of the mine and the smithy, listed from the modules themselves
local function workplaceModels()
\tlocal m = game:GetService("ServerScriptService"):FindFirstChild("WorkplaceModels")
\tlocal ok, WM = pcall(function() return m and require(m) end)
\treturn ok and WM or nil
end
local function workplaceEntities()
\tlocal list, C, WM = {}, craftConfig(), workplaceModels()
\tfor _, ore in ipairs(C and C.OreOrder or {}) do
\t\ttable.insert(list, { id = "vein:" .. ore, name = "Vein: " .. C.Ores[ore].name, desc = "A vein to mine. Strike it to see it crack, split and burst." })
\tend
\tif not WM then return list end
\tfor kind in pairs(WM.CFG.VeinGlow) do
\t\tif not (C and C.Ores[kind]) and WM.ready("Vein" .. kind) then table.insert(list, { id = "vein:" .. kind, name = "Vein: " .. kind, desc = "A seam that grows out of a wall." }) end
\tend
\tfor id, name in pairs(WM.CFG.Props) do
\t\tif WM.ready(id) then table.insert(list, { id = "prop:" .. id, name = name, desc = "Mine and smithy, looks only." }) end
\tend
\ttable.sort(list, function(a, b) return a.id < b.id end)
\treturn list
end

"""),
        before("handlers.SpawnEntity = function(player, opts)\n", """-- [Workplaces]
local function spawnWorkplace(player, kind, n)
\tlocal what, id = string.match(kind, "^(%a+):(%w+)$")
\tlocal C, WM = craftConfig(), workplaceModels()
\tlocal wall = string.match(id or "", "^(%a+)Wall")
\tlocal ore = wall or id
\tlocal W
\tif what == "vein" then
\t\tif not (C and C.Ores[ore]) then return { ok = false, msg = "Unknown ore." } end
\t\tlocal ok, world = pcall(function() return require(game:GetService("ServerScriptService").CraftWorld) end)
\t\tif not ok then return { ok = false, msg = "The mines (CraftWorld) are not installed." } end
\t\tW = world
\telseif not (what == "prop" and WM and WM.CFG.Props[id] and WM.ready(id)) then
\t\treturn { ok = false, msg = "That model is not in the place yet." }
\tend
\tlocal made = 0
\tfor i = 1, n do
\t\tlocal pos, look = spotFor(player, i, n, 14)
\t\tif not pos then return { ok = false, msg = "You have no character." } end
\t\tlocal at = CFrame.lookAt(pos, pos - look) -- its front to you
\t\tlocal model
\t\tif W then
\t\t\tif wall then at *= CFrame.new(0, 4, 0) end -- a seam hangs at breast height
\t\t\tmodel = W.makeVein("Admin", ore, "active", 1, at, rng, nil, wall and id or nil)
\t\t\tlocal vein = model:GetAttribute("VeinId")
\t\t\tmodel.Destroying:Once(function() W.veins[vein] = nil end)
\t\t\tif W.added then W.added(model) end
\t\telse
\t\t\tmodel = Instance.new("Model")
\t\t\tmodel.Name = id
\t\t\tWM.put(id, at * CFrame.new(0, WM.CFG.Hang[id] or 0, 0), model, { shadow = true, tint = id == "LootBag" and WM.CFG.Sack or nil })
\t\t\tmodel.Parent = workspace
\t\tend
\t\tmark(model, player)
\t\tmade += 1
\tend
\treturn { ok = true, msg = ("Spawned %d."):format(made) }
end

"""),
        before("\tif kind == \"horse\" then\n\t\treturn handlers.SpawnHorse(player, { count = n })\n", """\tif type(kind) == "string" and (string.sub(kind, 1, 5) == "vein:" or string.sub(kind, 1, 5) == "prop:") then return spawnWorkplace(player, kind, n) end -- [Workplaces]
"""),
    ],
    "ItemModels": [
        ("\tlocal name = (def.id and CFG.ById[def.id])\n", """\t-- [Workplaces] every ore, bar and stone has its own piece; until that mesh is in the place the older shapes serve
\tlocal sort, which = string.match(tostring(def.id or ""), "^(%a+)_(%w+)$")
\tlocal own = sort and CFG.Goods[sort] and (CFG.Goods[sort] .. which)
\tlocal name = (own and ItemModels.available(own) and own)
\t\tor (def.id and CFG.ById[def.id])
"""),
        before("\tById = { BagOfHolding", "\tGoods = { Ore = \"Lump\", Bar = \"Bar\", Gem = \"Cut\" }, -- [Workplaces] \"Ore_Copper\" is the model \"LumpCopper\"\n"),
    ],
    "ItemModelData": [after("local Data: { [string]: ModelData } = {\n", "".join(f'\t{n[9:]} = {{ meshes = {{ "{n}" }}, triangles = {SIZES[n]["triangles"]} }},\n' for n in GOODS))],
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

SCRIPT = r'''-- %TITLE% (generated by roblox/tools/build_install_workplaces.py; do not edit). Run in Edit mode. Safe to run again.
local SSS, STORE = game:GetService("ServerScriptService"), game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local PLACE = { ServerScriptService = SSS, ReplicatedStorage = RS, ["StarterPlayer.StarterPlayerScripts"] = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts") }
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
local carried = RS:FindFirstChild("ItemMeshes") -- lumps, bars and stones live with the other item meshes
local filed, off = 0, {}
if #trouble == 0 then
	if not store then
		store = Instance.new("Folder")
		store.Name, store.Parent = "WorkplaceMeshes", STORE
	end
	for _, pack in ipairs(workspace:GetChildren()) do
		if string.sub(pack.Name, 1, 15) == "pack_workplaces" then
			local pieces = pack:GetDescendants()
			table.insert(pieces, pack) -- a file with one mesh may come in as that mesh alone
			for _, d in ipairs(pieces) do
				if d == pack then d.Name = string.gsub(d.Name, "^pack_workplaces_", "") end
				local m = d:IsA("MeshPart") and SIZES[(string.gsub(d.Name, "%.%d+$", ""))]
				if m then
					local gap = d.Size - m.size -- 5 % or 0.06 studs: Studio gives a flat sheet a little thickness
					if math.abs(gap.X) > math.max(0.06, m.size.X * 0.05) or math.abs(gap.Y) > math.max(0.06, m.size.Y * 0.05) or math.abs(gap.Z) > math.max(0.06, m.size.Z * 0.05) then
						table.insert(off, d.Name .. " " .. tostring(d.Size))
					else
						d.Name = string.gsub(d.Name, "%.%d+$", "")
						local home = if string.sub(d.Name, 1, 9) == "OreGoods_" and carried then carried else store
						local old = home:FindFirstChild(d.Name)
						if old then old.Parent = nil end
						d.Size = m.size
						d:SetAttribute("Rel", CFrame.new(m.centre))
						d.Anchored, d.CanCollide, d.CanTouch = true, false, false
						pcall(function()
							d.CollisionFidelity = Enum.CollisionFidelity.Box -- looks only; the old plain parts stop you
							d.RenderFidelity = Enum.RenderFidelity.Automatic
						end)
						d.CFrame = CFrame.identity
						d.Parent = home
						filed += 1
					end
				end
			end
			if #off == 0 and pack.Parent == workspace then pack.Parent = nil end
		end
	end
end
-- the light that shines through an ore: one grey picture a vein, shared by its stone and its pieces
local PICTURES = {
%PICTURES%}
local CRACK_LIGHT = %CRACK_LIGHT% -- the grey picture of the light in the cracks, shared by all ores
for name in pairs(PICTURES) do PICTURES[name] = STORE:GetAttribute(name .. "_Light") or PICTURES[name] end -- ids noted in the place after the upload win
CRACK_LIGHT = STORE:GetAttribute("VeinCrack_Light") or CRACK_LIGHT
-- metals the lamps wash out to white: seen in the Lead Cave on Dec 31
local TINTS = { VeinLead = Color3.new(0.34, 0.36, 0.4), VeinColdIron = Color3.new(0.6, 0.6, 0.62), VeinSilver = Color3.new(0.75, 0.75, 0.77), VeinPlatinum = Color3.new(0.72, 0.73, 0.76) }
local dark = {}
if store and #trouble == 0 then
	for _, mesh in ipairs(store:GetChildren()) do
		local vein, piece = string.match(mesh.Name, "^(Vein%a+)_?(%a*)$")
		local crack = piece == "Crack" or piece == "Reach" or piece == "Loose"
		if crack then -- all cracks wear the one picture that came in with the plate "VeinCrack"
			local plate = store:FindFirstChild("VeinCrack")
			local shared = plate and plate:FindFirstChildOfClass("SurfaceAppearance")
			local old = mesh:FindFirstChildOfClass("SurfaceAppearance")
			if shared then
				if old then old:Destroy() end
				local own = shared:Clone()
				own.AlphaMode = Enum.AlphaMode.Transparency
				if CRACK_LIGHT > 0 then own.EmissiveMaskContent, own.EmissiveStrength = Content.fromAssetId(CRACK_LIGHT), 0 end
				own.Parent = mesh
			end
			mesh.Material = Enum.Material.SmoothPlastic
		end
		local skin = vein and piece ~= "Glow" and not crack and mesh:FindFirstChildOfClass("SurfaceAppearance")
		if skin and TINTS[vein] then skin.Color = TINTS[vein] end
		local picture = vein and PICTURES[vein]
		if skin and picture then
			if picture > 0 then
				skin.EmissiveMaskContent, skin.EmissiveStrength, skin.EmissiveTint = Content.fromAssetId(picture), 1, Color3.new(1, 1, 1)
			elseif piece == "" then
				table.insert(dark, vein)
			end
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
	local look = RS:FindFirstChild("VeinLook")
	if not look then
		look = Instance.new("ModuleScript")
		look.Name, look.Parent = "VeinLook", RS
	end
	look.Source = [======[
%LOOK%]======]
	for _, r in ipairs(ready) do r[1].Source = r[2] end
	local absent = {}
	for name in pairs(SIZES) do
		if not (store:FindFirstChild(name) or (carried and carried:FindFirstChild(name))) then table.insert(absent, name) end
	end
	print(("Workplaces: %d places changed, %d meshes filed, %d still missing (those keep the plain look) %s"):format(changed, filed, #absent, table.concat(absent, " ")))
	if #dark > 0 then print("Workplaces: light picture missing: " .. table.concat(dark, " ")) end
	if #off > 0 then print("Workplaces: wrong size, left alone: " .. table.concat(off, "; ")) end
end
'''
UNDO_BODY = r'''if #trouble > 0 then
	print("Workplaces: nothing changed. " .. table.concat(trouble, "; "))
else
	for _, r in ipairs(ready) do r[1].Source = r[2] end
	local module = SSS:FindFirstChild("WorkplaceModels")
	if module then module.Parent = nil end
	local look = RS:FindFirstChild("VeinLook")
	if look then look.Parent = nil end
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


def look() -> str:
    """VeinLook with the lines light runs along filled in, for the ores that hold light: lines apart by ";", points by blanks."""
    text = (ROOT / "src/shared/VeinLook.lua").read_text()
    lit = [n for n, heat in re.findall(r"(\w+) = \{ chip = .*?heat = ([\d.]+)", text) if float(heat) > 0]
    runs = json.loads((ROOT / "models/items/workplaces.runs.json").read_text())
    rows_ = "".join(f'\t{n} = "' + ";".join(" ".join(",".join(map(str, p)) for p in line) for blow in runs[n] for line in blow) + '",\n' for n in lit)
    empty = "VeinLook.Runs = {}"
    assert text.count(empty) == 1
    return text.replace(empty, "VeinLook.Runs = {\n" + rows_ + "}")


def main() -> None:
    size_rows = "".join(f'\t["{n}"] = {{ size = {vec(m["size"])}, centre = {vec(m["centre"])} }},\n' for n, m in sorted(SIZES.items()))
    module = (ROOT / "src/server/WorkplaceModels.lua").read_text()
    fire = re.search(r"Fire = \{(.*?)\} ::", module).group(1)
    pictures = "".join(f"\tVein{n} = {PICTURES.get('Vein' + n, 0)},\n" for n in re.findall(r"(\w+) = true", fire))
    body = INSTALL_BODY.replace("%PICTURES%", pictures).replace("%CRACK_LIGHT%", str(PICTURES.get("VeinCrack", 0))).replace("%SIZES%", size_rows).replace("%MODULE%", module).replace("%LOOK%", look())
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

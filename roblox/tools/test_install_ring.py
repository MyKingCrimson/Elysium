"""Runs install_ring.lua and undo_ring.lua offline on the place's own ArmorVisuals and prints where every part of the ring ends up.

Purpose: proves that the swap compiles, draws the ring on a bare hand and nothing under a glove, leaves other rings alone and can be undone to the letter.
Dependencies: the Luau command line, tools/animlab/shim.luau (CFrame, Vector3), tools/creatures/test_install.py (its stand-in instances).
Usage: python roblox/tools/test_install_ring.py LUAU SHIM ARMOR_VISUALS   (the last one: the script as it is in the place)
"""
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
luau, shim, live = sys.argv[1:4]
quote = lambda text: "[======[\n" + text + "]======]"  # noqa: E731
stand_ins = (ROOT / "tools/creatures/test_install.py").read_text().split("TEST = r'''", 1)[1].split("local COUNT = 0", 1)[0]
stand_ins = re.sub(r"local RS = .*", "", stand_ins, flags=re.S)
TEST = r'''
local kinds = setmetatable({}, { __index = function(t, k) local v = setmetatable({}, { __index = function(_, n) return k .. "." .. n end }) rawset(t, k, v) return v end })
Enum = kinds :: any
Color3.fromHex = function(h) return h end
Color3.fromRGB = function() return 0 end
local RS = dm:GetService("ReplicatedStorage")
local module = new("ModuleScript", "ArmorVisuals", RS)
module.Source = LIVE
local function run(text) assert(loadstring(text))() end
run(INSTALL)
assert(module.Source ~= LIVE, "nothing was put in")
local once = module.Source
run(INSTALL)
assert(module.Source == once, "a second run must change nothing")
local after = module.Source
run(UNDO)
assert(module.Source == LIVE, "undo is not exact")
run(UNDO)
assert(module.Source == LIVE)

local ring = { kind = "ring", locked = true, look = { color = "gilt", gem = "cream", glow = true } }
local other = { kind = "ring", look = { color = "brass", gem = "green" } }
local gloves = { kind = "armor" }
local EQ = { Slots = { { id = "Gloves", type = "Gloves" }, { id = "Ring1", type = "Ring" }, { id = "Ring2", type = "Ring" } }, itemAt = function(e, slot) return e[slot] end }
new("ModuleScript", "EquipmentData", RS)
local gems = new("Folder", "ItemMeshes", RS)
local gem = new("MeshPart", "CutGem_Tint", gems)
gem.Size = Vector3.new(.6, .44, .6)
new("SurfaceAppearance", nil, gem)
require = function(m) assert(m.Name == "EquipmentData", m.Name) return EQ end
script = module
local function draw(source, equipment)
	local AV = assert(loadstring(source))()
	local rig = new("Model", "Rig", world)
	for _, n in { "UpperTorso", "RightHand", "LeftHand", "RightLowerArm", "LeftLowerArm" } do
		local p = new("Part", n, rig)
		p.Size, p.CFrame = Vector3.new(1, .3, 1), CFrame.new(0, 0, 0)
	end
	return AV.apply(rig, equipment)
end
for _, case in { { "before", LIVE }, { "after", after } } do
	local model = draw(case[2], { Ring1 = ring, Ring2 = other })
	for _, d in model:GetDescendants() do
		if (d:IsA("BasePart") or d.ClassName == "PointLight") and string.find(d.Name .. d.Parent.Name, "Ring1") then
			local s, p = d.Size, d.CFrame
			print(case[1], d.Name, s and ("%.4f %.4f %.4f"):format(s.X, s.Y, s.Z) or "", p and ("%.4f %.4f %.4f"):format(p.X, p.Y, p.Z) or "", d.Material or "")
		end
	end
	assert(model:FindFirstChild("Ring1"):GetAttribute("Locked") and model:FindFirstChild("Ring2Gem"))
	local gloved = draw(case[2], { Ring1 = ring, Ring2 = other, Gloves = gloves })
	if case[1] == "after" then
		assert(not gloved:FindFirstChild("Ring1") and not gloved:FindFirstChild("Ring1Gem") and gloved:FindFirstChild("Ring2"))
		assert(not model.Ring1Gem:FindFirstChildOfClass("SurfaceAppearance") and not model.Ring1Gem:FindFirstChildOfClass("PointLight"))
	end
end
print("ok")
'''
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(re.sub(r"^--!strict", "", Path(shim).read_text()) + f"\nlocal LIVE = {quote(Path(live).read_text())}\nlocal INSTALL = {quote((ROOT / 'install/install_ring.lua').read_text())}\nlocal UNDO = {quote((ROOT / 'install/undo_ring.lua').read_text())}\n" + stand_ins + TEST)
sys.exit(subprocess.call([luau, f.name]))

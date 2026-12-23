"""Bundles the hair modules, RaceBodies and the NPC hair pools with Roblox stand-ins, to run under the Luau CLI.

Usage: python3 roblox/hair/offline-tests/bundle.py <out.luau>  then:  luau <out.luau>
"""
import os
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
# RACES=<folder>: take the race modules from there, to test against the races branch before it is merged
RACES = os.environ.get("RACES")


def source(rel: str) -> pathlib.Path:
    path = pathlib.Path(RACES or "", pathlib.Path(rel).name)
    return path if RACES and path.exists() else ROOT / rel


FILES = {"HairShapes": "hair/HairShapes.lua", "HairData": "hair/HairData.lua", "HairCaps": "hair/HairCaps.lua", "HairVisuals": "hair/HairVisuals.lua",
         "FaceItemShapes": "face/FaceItemShapes.lua", "FaceItems": "face/FaceItems.lua", "FaceItemVisuals": "face/FaceItemVisuals.lua",
         "HairSway": "hair/HairSway.lua", "RaceLookData": "src/shared/RaceLookData.lua", "RaceAssetIds": "src/shared/RaceAssetIds.lua",
         "RaceBodies": "src/shared/RaceBodies.lua", "NpcHair": "lore/NpcHair.lua", "NpcWorld": "lore/NpcWorld.lua"}
if RACES and pathlib.Path(RACES, "RaceTorsoData.lua").exists():
    FILES = {"RaceTorsoData": "src/shared/RaceTorsoData.lua", **FILES}
PRELUDE = r'''
local color = { Lerp = function(a, b, t) return a end }
Color3 = { fromHex = function(s) return setmetatable({ hex = s }, { __index = color }) end, new = function() return {} end, fromRGB = function() return {} end }
Vector3 = { new = function(x, y, z) return { x, y, z } end, zero = {}, one = {} }
Vector2 = Vector3
CFrame = { identity = {}, new = function() return {} end, Angles = function() return {} end }
Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, v) return k .. "." .. v end }) end })
local MODS, CACHE = {}, {}
local storage = { WaitForChild = function(_, name) return name end, FindFirstChild = function(_, name) return MODS[name] and name end }
game = { GetService = function() return storage end }
function require(name)
	if CACHE[name] == nil then CACHE[name] = MODS[name]() end
	return CACHE[name]
end
MODS.QualityService = function() return { GetLevel = function() return 3 end } end
'''
parts = [PRELUDE]
for name, rel in FILES.items():
    text = "\n".join(line[len("export "):] if line.startswith("export type ") else line for line in source(rel).read_text().splitlines())
    parts.append(f'MODS["{name}"] = function()\n{text}\nend')
parts.append((pathlib.Path(__file__).parent / "hair_test.luau").read_text())
pathlib.Path(sys.argv[1]).write_text("\n".join(parts))

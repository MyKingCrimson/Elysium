"""Bundles the lore modules into one plain-Luau file with a fake instance tree, so the pure parts
(LoreRegistry, LoreConditions, LoreCore and all data) run under the Luau CLI without Roblox.

Usage: python3 roblox/lore/offline-tests/bundle.py <test.luau> <out.luau>
Then:  luau <out.luau>
"""
import pathlib
import sys

if len(sys.argv) != 3 or sys.argv[2].endswith("_test.luau"):
    sys.exit(__doc__)  # one test at a time: a second test named here would be overwritten

LORE = pathlib.Path(__file__).resolve().parents[1]
TEST = pathlib.Path(sys.argv[1])
OUT = pathlib.Path(sys.argv[2])

PRELUDE = r'''
-- Roblox stand-ins (only what the data and pure modules touch)
Color3 = { new = function(r, g, b) return { r, g, b } end, fromHex = function(s) return { hex = s } end, fromRGB = function(r, g, b) return { r, g, b } end }
Enum = setmetatable({}, { __index = function(_, k)
	return setmetatable({}, { __index = function(_, v) return k .. "." .. v end })
end })
local Node = {}
Node.__index = function(t, k) return Node[k] or rawget(t, "_kids")[k] end
local function node(name, parent, file)
	local n = setmetatable({ Name = name, Parent = parent, _kids = {}, _file = file }, Node)
	if parent then parent._kids[name] = n end
	return n
end
function Node:WaitForChild(name) local c = self._kids[name]; assert(c, "missing child " .. name .. " of " .. self.Name); return c end
function Node:FindFirstChild(name) return self._kids[name] end
function Node:GetChildren() local t = {} for _, c in pairs(self._kids) do table.insert(t, c) end return t end
function Node:IsA(cls) if cls == "ModuleScript" then return self._file ~= nil end return cls == "Folder" and self._file == nil end
local MODS, CACHE = {}, {}
local realRequire = require
function require(x)
	if type(x) == "table" and x._file then
		if CACHE[x] == nil then CACHE[x] = { MODS[x._file](x) } end
		return CACHE[x][1]
	end
	return realRequire(x)
end
local ROOT = node("Lore", nil, nil)
'''


def strip(text: str) -> str:
    out = []
    for line in text.splitlines():
        if line.startswith("export type "):
            line = line[len("export "):]
        out.append(line)
    return "\n".join(out)


import re

ROBLOX = LORE.parent
ids = set()
for f in ["src/shared/ItemData.lua", "src/shared/EquipmentData.lua", "install/body_cloth_items.lua.txt",
          "install/cloth_items.lua.txt", "install/armour_items.lua.txt"]:
    ids.update(re.findall(r"^\t(\w+) = \{", (ROBLOX / f).read_text(), re.M))
known = "KNOWN_ITEMS = {" + ", ".join(f'{i} = true' for i in sorted(ids)) + "}"

stub = (ROBLOX / "creator" / "offline-tests" / "roblox_stub.luau").read_text()
FRAMES = "do\n" + stub[:stub.index("local C3\n")] + "end\n"  # Vector3, CFrame
parts = [FRAMES, PRELUDE, known]
folders = {"": "ROOT"}
for path in sorted(LORE.rglob("*.lua")):
    rel = path.relative_to(LORE)
    if rel.parts[0] in ("offline-tests", "server", "client"):
        continue
    parent = ""
    for p in (() if rel.parts[0] == "shared" else rel.parts[:-1]):
        key = parent + "/" + p
        if key not in folders:
            var = "F" + str(len(folders))
            parts.append(f'local {var} = node("{p}", {folders[parent]}, nil)')
            folders[key] = var
        parent = key
    name = path.stem
    parts.append(f'MODS["{rel}"] = function(script)\n{strip(path.read_text())}\nend')
    parts.append(f'node("{name}", {folders[parent]}, "{rel}")')
parts.append(TEST.read_text())
OUT.write_text("\n".join(parts))

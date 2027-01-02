"""Runs install_more_metals.lua offline on the place's own scripts: check, install, install again, undo; then asks the patched crafting data for every new weapon.

Usage: python roblox/tools/test_install_more_metals.py LUAU SCRIPTS_DIR   (the place's scripts as <path>.lua files)
"""
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
luau, live = sys.argv[1], Path(sys.argv[2])
FILES = {"ItemModelData": "ReplicatedStorage.ItemModelData", "ItemModels": "ReplicatedStorage.ItemModels", "CraftConfig": "ReplicatedStorage.Craft.CraftConfig",
         "Recipes": "ReplicatedStorage.Craft.Recipes", "ForgeClient": "StarterPlayer.StarterPlayerScripts.ForgeClient"}
q = lambda text: "[=======[\n" + text + "]=======]"  # noqa: E731
installer = (ROOT / "install/install_more_metals.lua").read_text()
data = (live / "ReplicatedStorage.Craft.CraftData.lua").read_text()
STUB = r'''
local M = {} M.__index = M
local function inst(class, name, parent) local o = setmetatable({ class = class, Name = name, kids = {}, att = {} }, M) if parent then table.insert(parent.kids, o) end return o end
function M.FindFirstChild(o, n) for _, k in o.kids do if k.Name == n and not k.Parent0 then return k end end return nil end
function M.FindFirstChildWhichIsA(o) for _, k in o.kids do if not k.Parent0 then return k end end return nil end
function M.GetChildren(o) return o.kids end
function M.GetDescendants(o) return o.kids end
function M.IsA(o, c) return o.class == c end
function M.SetAttribute(o, k, v) o.att[k] = v end
function M.GetPivot() return CFrame.identity end
M.__newindex = function(o, k, v) if k == "Parent" then rawset(o, "Parent0", v or true) if v then table.insert(v.kids, { Name = o.Name, class = o.class, kids = {}, att = o.att }) setmetatable(v.kids[#v.kids], M) end else rawset(o, k, v) end end
local cf = setmetatable({}, { __mul = function(a) return a end, __index = { ToObjectSpace = function(a) return a end } })
CFrame = { identity = cf, Angles = function() return cf end }
Enum = { CollisionFidelity = { Box = 1 } }
local RS, SP = inst("RS", "RS"), inst("SP", "SP")
local craft, client, folder = inst("Folder", "Craft", RS), inst("Folder", "StarterPlayerScripts", SP), inst("Folder", "ItemMeshes", RS)
workspace = inst("Workspace", "Workspace")
game = { GetService = function(_, n) return n == "StarterPlayer" and SP or RS end }
'''
parts = [STUB]
for name, file in FILES.items():
    where = "craft" if "Craft." in file else "client" if "Starter" in file else "RS"
    parts.append(f'inst("Script", "{name}", {where}).Source = {q((live / (file + ".lua")).read_text())}')
for w in ("rapier", "sabre", "longsword", "katana", "greatsword"):
    names = [n for n in re.findall(r'"(\w+)"', re.search(r"local NAMES = \{(.*?)\}", installer).group(1)) if n.lower().startswith(w)]
    parts.append(f'do local p = inst("Model", "pack_metals_{w}", workspace) ' + " ".join(f'inst("MeshPart", "{n}", p).CFrame = cf' for n in names) + " end")
run = lambda mode: "(function()\n" + installer.replace('local MODE = "check"', f'local MODE = "{mode}"') + "\nend)()"  # noqa: E731
parts.append('local function sources() local s = {} for _, p in { RS, craft, client } do for _, k in p.kids do if rawget(k, "Source") then s[k.Name] = k.Source end end end return s end\nlocal before = sources()')
parts.append(f'local r = {run("check")}\nassert(string.find(r, "everything fits"), r) for n, s in sources() do assert(s == before[n], n) end')
parts.append(f'r = {run("install")}\nassert(string.find(r, "install: done") and string.find(r, "filed: 55, missing: 0"), r) local after = sources() for n, s in after do assert(s ~= before[n], n .. " unchanged") end')
parts.append(f'r = {run("install")}\nassert(not string.find(r, "TIMES"), r) for n, s in sources() do assert(s == after[n], n .. " changed twice") end')
parts.append('print("@@CONFIG") print(after.CraftConfig) print("@@MODELS") print(after.ItemModelData) print("@@END")')
parts.append(f'r = {run("undo")}\nfor n, s in sources() do assert(s == before[n], n .. " not undone") end print("installer ok")')
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "t.luau"
    path.write_text("\n".join(parts))
    done = subprocess.run([luau, str(path)], capture_output=True, text=True)
    assert "installer ok" in done.stdout, done.stdout[-1500:] + done.stderr[-1500:]
    config = done.stdout.split("@@CONFIG\n")[1].split("@@MODELS")[0]
    rows = re.findall(r'^\t\t(\w+) = \{ name = "[^"]+", station = "Anvil".*?weapon = "(\w+)"', config, re.M)
    print("weapons in the config:", rows)
    Path(sys.argv[3] if len(sys.argv) > 3 else "/dev/null").write_text(config)
print("ok")

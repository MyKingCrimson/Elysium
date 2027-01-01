#!/usr/bin/env python3
"""lift_stop.lua without Studio: check, install, install again, undo, install.   python3 install_lift.py <luau>"""
import json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; src = here.parent; I = (src.parent / 'install/lift_stop.lua').read_text(); q = lambda s: '[======[\n' + s + ']======]'
F = {'ReplicatedStorage.Mines.MineConfig': 'MineConfig.lua', 'ServerScriptService.MineWorks': 'MineWorks.lua', 'ReplicatedStorage.Mines.Data.CoalCave': 'Data/CoalCave.lua'}
VEIN = '-7.761, -189.935, -1.979 }, face = { 0.94, 0.342 } }, { ore = "Coal", zone = 1, at = { '  # stood in the lift's shaft, taken out by hand in Studio (Jan 1)
git = lambda f: subprocess.run(['git', 'show', f'6f70d4e6:./{f}'], cwd=src, capture_output=True, text=True, check=True).stdout.replace(', Wait = 3', '').replace(VEIN, '')
s = (here / 'world.luau').read_text() + '''
local function add(path, source) local at = game local names = string.split(path, ".") for i, n in ipairs(names) do local k = i == 1 and game:GetService(n) or at:FindFirstChild(n) if not k then k = Instance.new(i == #names and "ModuleScript" or "Folder") k.Name = n k.Parent = at end at = k end if source then at.Source = source end return at end
OLD, NEW = {}, {}
''' + ''.join(f'OLD["{k}"] = {q(git(f))}\nNEW["{k}"] = {q((src / f).read_text())}\n' for k, f in F.items()) + '''
add("ReplicatedStorage.Mines.Data") for k, v in pairs(OLD) do add(k, v) end
local I = getmetatable(workspace)
I.UpdateSourceAsync = function(_, s, f) s.Source = f(s.Source) end I.IsRunning = function() return false end
I.CreateMeshPartAsync = function(_, _, o) return o end I.ApplyMesh = function(p, made) p.Fidelity = made.CollisionFidelity end
local SS = game:GetService("ServerStorage")
local function new(class, name, parent, size) local p = Instance.new(class) p.Name = name if size then p.Size, p.Material, p.Color, p.MaterialVariant, p.Reflectance, p.MeshContent = size, 1, 1, "", 0, 1 end p.Parent = parent return p end
local mine = new("Model", "CoalCave", new("Folder", "MineModels", SS)) new("MeshPart", "Timber_wood_01", mine, Vector3.new(1, 1, 1))
local pieces = new("Folder", "Pieces", mine) local cage = new("Model", "cage", pieces) new("MeshPart", "Move_cage_wood", cage, Vector3.new(1, 1, 1)) new("MeshPart", "Move_cage_iron", cage, Vector3.new(1, 1, 1))
local file = new("Model", "LiftStop", new("Folder", "MineImport", SS))
''' + ''.join(f'new("MeshPart", "{p["name"]}", file, Vector3.new({", ".join(str(x) for x in p["size"])}))\n' for p in json.loads((src / 'lift-stop.json').read_text())) + '''
local good, bad = 0, 0
local function check(ok, what) if ok then good += 1 else bad += 1 print("FAIL " .. what) end end
local function same(list, what) for k, v in pairs(list) do check(add(k).Source == v, what .. " " .. k) end end
local function inside(n, oldTimber) check(#pieces:GetChildren() == n, "moving pieces: " .. #pieces:GetChildren()) check((mine.Timber_wood_01.Size.X == 1) == oldTimber, "timber") check((pieces.cage.Move_cage_wood.Size.X == 1) == oldTimber, "cage") end
'''
for i, (mode, after) in enumerate([('check', 'same(OLD, "check") inside(1, true)'), ('install', 'same(NEW, "in") inside(4, false)'), ('install', 'same(NEW, "again") inside(4, false)'), ('undo', 'same(OLD, "undone") inside(1, true)'), ('install', 'same(NEW, "anew") inside(4, false)')]):
    s += f'do local function run_{i}()\n{I.replace("local MODE = " + chr(34) + "check" + chr(34), f"local MODE = {chr(34)}{mode}{chr(34)}", 1)}\nend\nlocal ok, why = pcall(run_{i}) check(ok, "{mode}: " .. tostring(why)) print(why) {after} end\n'
s += 'print(good + bad .. " checks, " .. bad .. " failed")\n'
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(s)
r = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True); out = r.stdout + r.stderr; print(out[-3000:]); sys.exit(0 if ' 0 failed' in out else 1)

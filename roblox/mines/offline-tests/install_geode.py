#!/usr/bin/env python3
"""amethyst_geode.lua without Studio: check, install, again, undo, install.   python3 install_geode.py <luau> <folder with mouth.json>"""
import json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; src = here.parent; I = (src.parent / 'install/amethyst_geode.lua').read_text(); q = lambda s: '[======[\n' + s + ']======]'
for k in ('crystal', 'light', 'rind'): I = I.replace(f'{k} = 0', f'{k} = 7', 1)
old = subprocess.run(['git', 'show', '2370fbe6:./MineConfig.lua'], cwd=src, capture_output=True, text=True, check=True).stdout; parts = json.loads((pathlib.Path(sys.argv[2]) / 'mouth.json').read_text())
s = (here / 'world.luau').read_text() + f'OLD = {q(old)}\nNEW = {q((src / "MineConfig.lua").read_text())}\nGLOW = {q((src.parent / "src/client/GeodeGlow.client.lua").read_text())}\n' + '''
local I = getmetatable(workspace)
I.UpdateSourceAsync = function(_, s, f) local ok, v = pcall(function() return s.Source end) s.Source = f(ok and v or "") end I.IsRunning = function() return false end
I.CreateMeshPartAsync = function(_, _, o) return o end I.ApplyMesh = function(p, made) p.Fidelity = made.CollisionFidelity end
I.AddTag = function(_, p, t) p["Tag" .. t] = true end
Content = { fromAssetId = function(n) return "id" .. n end }
pcall(function() game.Name = "Elysium Playtest" end)
local function new(class, name, parent, size) local p = Instance.new(class) p.Name = name if size then p.Size, p.MeshContent, p.Position = size, 1, Vector3.new(0, 0, 0) end p.Parent = parent return p end
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local cfg = new("ModuleScript", "MineConfig", new("Folder", "Mines", RS)) cfg.Source = OLD
local map = new("Folder", "ElysiumMap", workspace) local home = new("Model", "AmethystCave", new("Folder", "CaveEntrances", map))
for i = 1, 9 do new("Part", "Old" .. i, home, Vector3.new(1, 1, 1)) end
new("Folder", "NewLandGround", new("Folder", "Ground", map))
local starter = new("Folder", "StarterPlayerScripts", game:GetService("StarterPlayer"))
for _, n in { "WS_rock_pass_a", "Painted_earth", "Painted_meadow", "MineBark" } do new("MaterialVariant", n, game:GetService("MaterialService")).BaseMaterial = "Rock" end
local file = new("Model", "AmethystMouth", new("Folder", "MineImport", SS))
''' + ''.join(f'new("MeshPart", "{p["name"]}", file, Vector3.new({", ".join(str(x) for x in p["size"])}))\n' for p in parts) + f'local COUNT = {len(parts)}\n' + '''
local good, bad = 0, 0
local function check(ok, what) if ok then good += 1 else bad += 1 print("FAIL " .. what) end end
local function there(new_) check(cfg.Source == (new_ and NEW or OLD), "MineConfig") check((home:FindFirstChild("Geode") ~= nil) == new_, "geode") check(#home:GetChildren() == (new_ and 1 or 9), "old things") check((starter:FindFirstChild("GeodeGlow") ~= nil) == new_, "glow script")
	if new_ then check(starter.GeodeGlow.Source == GLOW, "glow text") check(#home.Geode:GetChildren() == COUNT + 3, "pieces") check(#SS.GeodeUndo:GetChildren() == 9, "kept") end end
'''
for i, (mode, a) in enumerate([('check', 'false'), ('install', 'true'), ('install', 'true'), ('undo', 'false'), ('install', 'true')]):
    s += f'do local function run_{i}()\n{I.replace("local MODE = " + chr(34) + "check" + chr(34), f"local MODE = {chr(34)}{mode}{chr(34)}", 1)}\nend\nlocal ok, why = pcall(run_{i}) check(ok, "{mode}: " .. tostring(why)) print(why) there({a}) end\n'
s += 'print(good + bad .. " checks, " .. bad .. " failed")\n'
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(s)
r = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True); out = r.stdout + r.stderr; print(out[-2600:]); sys.exit(0 if ' 0 failed' in out else 1)

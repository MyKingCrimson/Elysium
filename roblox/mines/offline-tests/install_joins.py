#!/usr/bin/env python3
"""The installer of the ways without Studio: check, install, install again, undo.   python3 install_joins.py <luau> <folder with the scripts as they stand in the playtest file>"""
import json, pathlib, re, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; src = here.parent; base = pathlib.Path(sys.argv[2]); T = lambda p: p.read_text(); I = T(src.parent / 'install/join_mines.lua')
def q(s):
    n = 6
    return f"[{'=' * n}[\n{s}]{'=' * n}]"
F = {'ReplicatedStorage.Mines.MineConfig': ('MineConfig.lua', 'MineConfig.lua'), 'ServerScriptService.MinePlace': ('MinePlace.lua',) * 2, 'ServerScriptService.MineJoins': ('MineJoins.lua',) * 2, 'ServerScriptService.MineWorks': ('MineWorks.lua',) * 2, 'StarterPlayer.StarterPlayerScripts.MineView': ('MineView.client.lua',) * 2, 'ReplicatedStorage.Diving.InnerWater': ('InnerWater.lua',) * 2}
old = {k: T(base / v[0]) for k, v in F.items()}; new = {k: T(src / v[1]) for k, v in F.items()}
for k, f in (('ReplicatedStorage.Mines.MineConfig', 'MineConfig.lua'), ('ServerScriptService.MineWorks', 'MineWorks.lua'), ('ReplicatedStorage.Diving.InnerWater', 'InnerWater.lua')): new[k] = subprocess.run(['git', 'show', f'5f657833:./{f}'], cwd=src, capture_output=True, text=True).stdout  # way_down.lua came after this installer
for s in ('LeadCave', 'EmeraldCave', 'HearthholmDelve'): new[f'ReplicatedStorage.Mines.Data.{s}'] = (T(src / f'Data/{s}.lua') if s != 'HearthholmDelve' else subprocess.run(['git', 'show', f'5f657833:./Data/{s}.lua'], cwd=src, capture_output=True, text=True).stdout); old[f'ReplicatedStorage.Mines.Data.{s}'] = subprocess.run(['git', 'show', f'452c737c:./Data/{s}.lua'], cwd=src, capture_output=True, text=True).stdout
s = T(here / 'world.luau') + '''
Instance_new = Instance.new
local function add(path, source) local at = game local names = string.split(path, ".") for i, n in ipairs(names) do local k = i == 1 and game:GetService(n) or at:FindFirstChild(n) if not k then k = Instance.new(i == #names and "ModuleScript" or "Folder") k.Name = n k.Parent = at end at = k end if source then at.Source = source end return at end
OLD, NEW = {}, {}
''' + ''.join(f'OLD["{k}"] = {q(v)}\nNEW["{k}"] = {q(new[k])}\n' for k, v in old.items()) + '''
for k, v in pairs(OLD) do add(k, v) end add("ServerScriptService.PassageService", "")
local I = getmetatable(workspace)
I.UpdateSourceAsync = function(_, s, f) s.Source = f(s.Source) end
I.IsRunning = function() return false end
I.GetAttributes = function(o) return rawget(o, "attrs") end
I.GetPartBoundsInBox = function() return {} end I.Raycast = function() return {} end
I.GetFullName = function(o) return o.Name end
local real = Instance.new
Instance.new = function(c) local o = real(c) if c == "MeshPart" then o.Color, o.Material, o.MaterialVariant, o.Reflectance, o.CastShadow, o.CanQuery, o.CanTouch = 1, 2, "", 0, true, true, false end return o end
local SS = game:GetService("ServerStorage") local models = Instance.new("Folder") models.Name = "MineModels" models.Parent = SS
local imp = Instance.new("Folder") imp.Name = "MineImport" imp.Parent = SS
add("Workspace.ElysiumMap")
function loadstring(s) return assert(LOAD[s], "no such text") end
LOAD = {}
'''
body = lambda mode: I.replace('local MODE = "check"', f'local MODE = "{mode}"', 1)
names = json.load(open('/mnt/project-files/mines/game/join_cuts/MineOpenings.json'))['parts']
s += 'local PARTS_ = {\n' + re.search(r'local PARTS = \{.*?\n(.*?\n)\}\nlocal OPENINGS', I, re.S)[1] + '}\n'
s += 'for site, list in pairs(PARTS_) do local m = Instance.new("Model") m.Name = site for _, q in ipairs(list) do local p = Instance.new("MeshPart") p.Name = q[1] p.Size = Vector3.new(q[6], q[7], q[8]) p.Parent = m end m.Parent = imp end\nlocal o = Instance.new("Model") o.Name = "MineOpenings" o.Parent = imp\n'
for p in names:
    site, piece = p['name'].split('__', 1); s += f'do local p = Instance.new("MeshPart") p.Name = "{p["name"]}" p.Size = Vector3.new({p["size"][0]}, {p["size"][1]}, {p["size"][2]}) p.Parent = o end\n'
    if 'Rock_way_' not in piece: s += f'do local m = models:FindFirstChild("{site}") if not m then m = Instance.new("Model") m.Name = "{site}" m.Parent = models end local p = Instance.new("MeshPart") p.Name = "{piece}" p.Color = "{piece}" p:SetAttribute("Was", true) p.Parent = m end\n'
s += f'LOAD[ {q(new["ReplicatedStorage.Mines.MineConfig"])}] = function() {new["ReplicatedStorage.Mines.MineConfig"]} end\n'
s += f'LOAD[ {q(old["ReplicatedStorage.Mines.MineConfig"])}] = function() {old["ReplicatedStorage.Mines.MineConfig"]} end\n'
for w in ('ShieldPool', 'RedCistern', 'RootWater', 'NeedleLake', 'BucketWell'): d = T(src / f'Data/{w}.lua'); s += f'LOAD[ {q(d)}] = function() {d} end\n'
s += '''
local good, bad = 0, 0
local function check(ok, what) if ok then good += 1 else bad += 1 print("FAIL " .. what) end end
local function same(list, what) for k, v in pairs(list) do check(add(k).Source == v, what .. " " .. k) end end
local function parts() local n = 0 for _, m in ipairs(models:GetChildren()) do for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then n += 1 end end end return n end
local before = parts()
'''
for i, (mode, after) in enumerate((('check', 'same(OLD, "check changes nothing") check(parts() == before, "check leaves the models")'), ('install', 'same(NEW, "installed") check(models:FindFirstChild("ShieldPool") and models.LeadCave:FindFirstChild("Rock_way_shield"), "ways and doorways in") check(models.LeadCave.Rock_13.Color == "Rock_13" and models.LeadCave.Rock_13:GetAttribute("Was") and SS.MineJoinUndo.LeadCave.Rock_13, "a doorway looks like its wall")'),
                                 ('undo', 'same(OLD, "undone") check(parts() == before and not SS:FindFirstChild("MineJoinUndo"), "models as before")'), ('install', 'same(NEW, "installed again")'))):
    s += f'do local function run_{i}()\n{body(mode)}\nend\nlocal ok, why = pcall(run_{i}) check(ok, "{mode}: " .. tostring(why)) {after} end\n'
s += 'print(good + bad .. " checks, " .. bad .. " failed")\n'
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(s.replace('--!strict', ''))
r = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True); out = r.stdout + r.stderr; print(out[-5000:]); sys.exit(0 if ' 0 failed' in out else 1)

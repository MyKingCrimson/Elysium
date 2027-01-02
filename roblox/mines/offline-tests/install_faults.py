#!/usr/bin/env python3
"""mine_faults.lua without Studio: check, install, install again, undo.   python3 install_faults.py <luau> <folder with the saved file's scripts> [FallRescue before,after  SeaRender.lua]"""
import pathlib, re, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; src = here.parent; base = pathlib.Path(sys.argv[2]); I = (src.parent / 'install/mine_faults.lua').read_text(); q = lambda s: '[======[\n' + s + ']======]'
F = {'ReplicatedStorage.Mines.MineConfig': 'MineConfig.lua', 'ServerScriptService.FallRescue': 'FallRescue.lua', 'StarterPlayer.StarterPlayerScripts.MineView': 'MineView.client.lua'}
S = 'StarterPlayer.StarterPlayerScripts.SeaRender'; old = {k: (base / f'{k}.lua').read_text() for k in [*F, S]}; new = {k: subprocess.run(['git', 'show', f'6f70d4e6:./{f}'], cwd=src, capture_output=True, text=True, check=True).stdout.replace(', Wait = 3', '') for k, f in F.items()}
if len(sys.argv) > 4: old['ServerScriptService.FallRescue'], new['ServerScriptService.FallRescue'] = [pathlib.Path(p).read_text() for p in sys.argv[3].split(',')]
if len(sys.argv) > 4: old[S] = pathlib.Path(sys.argv[4]).read_text()
new[S] = old[S].replace('if nearest > REST.Asleep then', 'if nearest > REST.Asleep or folder:GetAttribute("Unseen") then')
s = (here / 'world.luau').read_text() + '''
local function add(path, source) local at = game local names = string.split(path, ".") for i, n in ipairs(names) do local k = i == 1 and game:GetService(n) or at:FindFirstChild(n) if not k then k = Instance.new(i == #names and "ModuleScript" or "Folder") k.Name = n k.Parent = at end at = k end if source then at.Source = source end return at end
OLD, NEW = {}, {}
''' + ''.join(f'OLD["{k}"] = {q(old[k])}\nNEW["{k}"] = {q(new[k])}\n' for k in old) + '''
for k, v in pairs(OLD) do add(k, v) end
local I = getmetatable(workspace)
CFrame.fromMatrix = CFrame.fromMatrix or function(p, x, y, z) return CFrame.new(p.X, p.Y, p.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z) end
I.UpdateSourceAsync = function(_, s, f) s.Source = f(s.Source) end
I.IsRunning = function() return false end
TAGS = {}
I.AddTag = function(_, p, t) TAGS[p] = TAGS[p] or {} TAGS[p][t] = true end I.RemoveTag = function(_, p, t) if TAGS[p] then TAGS[p][t] = nil end end I.HasTag = function(_, p, t) return TAGS[p] ~= nil and TAGS[p][t] == true end
MADE = 0
I.CreateMeshPartAsync = function(_, _, o) MADE += 1 return o end I.ApplyMesh = function(p, made) p.Fidelity = made.CollisionFidelity end
local models = Instance.new("Folder") models.Name = "MineModels" models.Parent = game:GetService("ServerStorage")
'''
need = {}
for site, names in re.findall(r'(\w+) = \{ ((?:"MushStem|"LeadBar)[^}]*)\}', I): need.setdefault(site, set()).update(re.findall(r'"(\w+)"', names))
for site, body in re.findall(r'\n\t(\w+) = \{\n\t\tclimb = (.*?)\n\t\},', I, re.S): need.setdefault(site, set()).update(re.findall(r'"(\w+)"', body.split('\n')[0])); need[site].update(re.findall(r'\n\t\t\t(\w+) = \{', body))
for site, names in need.items():
    s += f'do local m = Instance.new("Model") m.Name = "{site}" m.WorldPivot = CFrame.new() m.Parent = models ' + ' '.join(f'do local p = Instance.new("MeshPart") p.Name = "{n}" p.Size = Vector3.new(1, 2, 3) p.CanCollide, p.CanQuery, p.Material, p.RenderFidelity, p.MeshContent = true, true, 1, 1, 1 p.Parent = m end' for n in names) + ' end\n'
s += '''
local good, bad = 0, 0
local function check(ok, what) if ok then good += 1 else bad += 1 print("FAIL " .. what) end end
local function same(list, what) for k, v in pairs(list) do check(add(k).Source == v, what .. " " .. k) end end
local function parts() local n, solid = 0, 0 for _, m in ipairs(models:GetChildren()) do for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") or p.ClassName == "WedgePart" then n += 1 if p.CanCollide ~= false then solid += 1 end end end end return n, solid end
local before, solid0 = parts() local full, solid1
local function tagged() local n = 0 for _, t in pairs(TAGS) do if t.Climbable then n += 1 end end return n end
'''
steps = [('check', 'same(OLD, "check") check(parts() == before, "check leaves the models")'),
         ('install', 'same(NEW, "installed") full, solid1 = parts() check(full > before + 2000, "lids and floors stand: " .. before .. " " .. full) check(solid1 == solid0 - 6 + full - before, "six floors are not solid any more") check(tagged() == 21, "to climb: " .. tagged()) check(MADE == 7, "seven shapes made")'),
         ('install', 'same(NEW, "again") check(parts() == full and MADE == 7, "nothing twice")'),
         ('undo', 'OLD["StarterPlayer.StarterPlayerScripts.SeaRender"] = NEW["StarterPlayer.StarterPlayerScripts.SeaRender"] same(OLD, "undone") local n, s = parts() check(n == before and s == solid0 and tagged() == 0 and MADE == 14, "models as before")'),
         ('install', 'same(NEW, "installed anew") check(parts() == full, "all back")')]
for i, (mode, after) in enumerate(steps):
    s += f'do local function run_{i}()\n{I.replace(chr(108) + "ocal MODE = " + chr(34) + "check" + chr(34), f"local MODE = {chr(34)}{mode}{chr(34)}", 1)}\nend\nlocal ok, why = pcall(run_{i}) check(ok, "{mode}: " .. tostring(why)) if {i} < 2 then print(why) end {after} end\n'
s += 'print(good + bad .. " checks, " .. bad .. " failed")\n'
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(s)
r = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True); out = r.stdout + r.stderr; print(out[-4000:]); sys.exit(0 if ' 0 failed' in out else 1)

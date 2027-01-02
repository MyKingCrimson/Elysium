#!/usr/bin/env python3
"""The Diamond Cave without Studio: check, install, again, undo, install; then the built mine is played: two players in the breath, the crust, the shortcut.   python3 install_diamond.py <luau> <folder with diamond.json>"""
import json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; src = here.parent; R = src.parent; I = (R / 'install/diamond_cave.lua').read_text().replace('gem = 0', 'gem = 7', 1).replace('light = 0', 'light = 7', 1); q = lambda s: '[======[\n' + s + ']======]'
old = lambda f: subprocess.run(['git', 'show', f'9e9e2098:roblox/{f}'], cwd=R, capture_output=True, text=True, check=True).stdout.replace('\r\n', '\n'); parts = json.loads((pathlib.Path(sys.argv[2]) / 'diamond.json').read_text())['parts']
FS = dict(MineConfig='mines/MineConfig.lua', MineRules='mines/MineRules.lua', MineWorks='mines/MineWorks.lua', AdminClient='src/client/AdminClient.client.lua')
s = (here / 'world.luau').read_text() + 'OLD, NEW, MODS = {}, {}, {}\n' + ''.join(f'OLD.{k} = {q(old(f))}\nNEW.{k} = {q((R / f).read_text())}\n' for k, f in FS.items())
for n in ('MineConfig', 'MineRules', 'MinePlace', 'MineWorks', 'MineBreath'): s += f'MODS.{n} = function()\n{(src / (n + ".lua")).read_text()}\nend\n'
s += f'MODS.BreathView = function()\n{(src / "BreathView.client.lua").read_text()}\nend\nMODS.DiamondCave = function()\n{(src / "Data/DiamondCave.lua").read_text()}\nend\n' + '''
local I = getmetatable(workspace)
I.UpdateSourceAsync = function(_, s, f) local ok, v = pcall(function() return s.Source end) s.Source = f(ok and v or "") end I.IsRunning = function() return false end
I.CreateMeshPartAsync = function(_, _, o) return o end I.ApplyMesh = function(p, made) p.Fidelity = made.CollisionFidelity end
local tags = {} I.AddTag = function(_, p, t) tags[t] = tags[t] or {} table.insert(tags[t], p) end I.GetTagged = function(_, t) return tags[t] or {} end
Content = { fromAssetId = function(n) return "id" .. n end }
pcall(function() game.Name = "Elysium Playtest" end)
local function new(class, name, parent, size) local p = Instance.new(class) p.Name = name if size then p.Size, p.MeshContent, p.Position = size, 1, Vector3.new(0, 0, 0) end p.Parent = parent return p end
local RS, SS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("ServerScriptService")
local mines = new("Folder", "Mines", RS) local data = new("Folder", "Data", mines)
local at = { MineConfig = new("ModuleScript", "MineConfig", mines), MineRules = new("ModuleScript", "MineRules", mines), MineWorks = new("ModuleScript", "MineWorks", SSS) }
new("ModuleScript", "MinePlace", SSS)
local map = new("Folder", "ElysiumMap", workspace) local home = new("Model", "DiamondCave", new("Folder", "CaveEntrances", map))
for i = 1, 9 do new("Part", "Old" .. i, home, Vector3.new(1, 1, 1)) end
local ground = new("Folder", "Ground", map) new("Folder", "NewLandGround", ground)
local starter = new("Folder", "StarterPlayerScripts", game:GetService("StarterPlayer")) at.AdminClient = new("LocalScript", "AdminClient", starter)
for k, s in pairs(at) do s.Source = OLD[k] end
for _, n in { "WS_rock_pass_a", "Painted_meadow" } do new("MaterialVariant", n, game:GetService("MaterialService")).BaseMaterial = "Rock" end
local models = new("Folder", "MineModels", SS)
local file = new("Model", "DiamondCave", new("Folder", "MineImport", SS))
''' + ''.join(f'new("MeshPart", "{p["name"]}", file, Vector3.new({", ".join(str(x) for x in p["size"])}))\n' for p in parts) + f'local COUNT = {len(parts)}\n' + '''
local good, bad = 0, 0
local function check(ok, what) if ok then good += 1 else bad += 1 print("FAIL " .. what) end end
local function there(new_) for k, s in pairs(at) do check(s.Source == (new_ and NEW or OLD)[k], k .. " text") end
	check((home:FindFirstChild("Cliff") ~= nil) == new_, "cliff") check(#home:GetChildren() == (new_ and 1 or 9), "old things") check((models:FindFirstChild("DiamondCave") ~= nil) == new_, "mine") check((ground:FindFirstChild("Mine_DiamondCave") ~= nil) == new_, "open ground")
	for _, q in { { SSS, "MineBreath" }, { starter, "BreathView" }, { data, "DiamondCave" } } do check((q[1]:FindFirstChild(q[2]) ~= nil) == new_, q[2]) end
	if new_ then local n = 0 for _, r in { home.Cliff, models.DiamondCave } do for _, d in ipairs(r:GetDescendants()) do if d:IsA("MeshPart") then n += 1 end end end check(n == COUNT, "pieces " .. n) check(#models.DiamondCave.Pieces:GetChildren() == 7, "crust pieces") end end
'''
for i, (mode, a) in enumerate([('check', 'false'), ('install', 'true'), ('install', 'true'), ('undo', 'false'), ('install', 'true')]):
    s += f'function RUN_{i}()\n{I.replace("local MODE = " + chr(34) + "check" + chr(34), f"local MODE = {chr(34)}{mode}{chr(34)}", 1)}\nend\ndo local ok, why = pcall(RUN_{i}) check(ok, "{mode}: " .. tostring(why)) print(why) there({a}) end\n'
s += '''
-- now the game: the mine stands under its mouth, two players walk in
local P = require(SSS.MinePlace) local G = require(mines.MineConfig) local R = require(mines.MineRules) local b = G.Mines.DiamondCave.breath
G.Mines = { DiamondCave = G.Mines.DiamondCave } G.Joins = {}
workspace.FallenPartsDestroyHeight = -9000
local veins = 0
local rec = P.build({ id = "DiamondCave" }, { activeShare = 0.5, makeVein = function(_, ore) veins += 1 check(ore == "Diamond", "ore") end }, nil, Random.new())
check(rec and rec.under and rec.origin.X == 3504 and rec.origin.Z == -10728, "stands where it should") check(veins >= 12, "ore places " .. veins)
local PS = {}
for i = 1, 2 do
	local p, c, r, h = Instance.new("Player"), Instance.new("Model"), Instance.new("Part"), Instance.new("Humanoid") p.Name = "P" .. i h.Health, h.MaxHealth = 100, 100 r.Parent, h.Parent = c, c c.PrimaryPart = r c.Parent = workspace p.Character = c
	PS[i] = { p = p, c = c, r = r, h = h }
end
I.Stop = function() end I.TakeDamage = function(h, n) h.Health -= n end
PLAYERS = { PS[1].p, PS[2].p }
local flags = {}
require(SSS.MineWorks).start({ data = function() return { book = { flags = flags } } end, level = function() return 99 end, notify = function() end, save = function() end, findPickaxe = function() return { pick = { tier = 6 } } end, add = function() return 0 end })
local O = rec.origin.p
local function floor(q) -- crust, ring ledge and gallery as the walk test found them
	local r = math.sqrt((q.X - 1) ^ 2 + (q.Z - 1) ^ 2) local w = Vector3.new(b.crown[1] - 1, 0, b.crown[3] - 1).Unit
	if q.Y > 31 and r > 25.6 and (q.X - 1) / r * w.X + (q.Z - 1) / r * w.Z > 0.8 then return 32 end
	return -76.6
end
workspace.Raycast = nil I.Raycast = function(_, from, dir) local q = from - O local f = floor(q) return q.Y + dir.Y <= f and {} or nil end
local function put(i, x, y, z) PS[i].r.CFrame = CFrame.new(O + Vector3.new(x, y, z)) end
local function where(i) return PS[i].r.CFrame.p - O end
local wrongWay, fastest = 0, 0
local function physics(seconds)
	for _ = 1, math.floor(seconds / 0.05) do
		RUN(0.05)
		for i = 1, 2 do
			local v, q = PS[i].r:FindFirstChild("Breath"), where(i)
			local s = v and v.VectorVelocity or Vector3.new(0, -40, 0)
			local n = q + s * 0.05 local f = floor(n) + 3
			if v then fastest = math.max(fastest, s.Magnitude) end
			put(i, n.X, math.max(n.Y, f), n.Z)
		end
	end
end
put(1, 12, -73.6, 1) put(2, -6, -73.6, -9) RUN(1)
check(PS[1].p:GetAttribute("InCave") == "DiamondCave", "inside: " .. tostring(PS[1].p:GetAttribute("InCave")))
local before = PS[1].h.Health physics(12) check(PS[1].h.Health < before, "the crust burns") print("health after 12 s on the crust", PS[1].h.Health)
physics(40) check(PS[1].h.Health >= 14.9, "the heat leaves a little: " .. PS[1].h.Health)
-- the breath itself
local up = false for _ = 1, 60 do physics(1) if PS[1].c:GetAttribute("Lifted") then up = true break end if where(1).Y > 30 then break end end
physics(12)
for i = 1, 2 do local q = where(i) check(q.Y > 34.5 and q.Y < 35.5, "player " .. i .. " stands in the Crown, y " .. q.Y) check(PS[i].r:FindFirstChild("Breath") == nil and not PS[i].c:GetAttribute("Lifted"), "let go") end
local apart = (where(1) - where(2)).Magnitude check(apart > 2.5, "side by side, " .. apart) print("both in the Crown, apart", apart, "fastest", fastest)
-- asked for from the menu; one stands at the edge of reach, one comes too late
put(1, 20, -73.6, 1) put(2, 1, -73.6, 40) local hook = SS:FindFirstChild("MineAdmin") check(hook.OnInvoke(PS[1].p, "breath", { site = "DiamondCave" }).ok, "menu")
physics(b.warn + b.blow - 1.5) check(where(1).Y > 34, "from the edge too") put(2, 5, -73.6, 1) physics(1.2) check(PS[2].c:GetAttribute("Lifted"), "lifted late") local h = where(2).Y physics(8)
check(h > -72 and where(2).Y < -73 and not PS[2].c:GetAttribute("Lifted"), "too late: set down softly") check(PS[2].h.Health > 0, "never to death")
-- he dies in the air
put(2, 5, -73.6, 1) PS[2].h.Health = 100 hook.OnInvoke(PS[1].p, "breath", { site = "DiamondCave" }) physics(b.warn + 1.5) check(PS[2].c:GetAttribute("Lifted"), "on the way") PS[2].h.Health = 0 physics(1) check(PS[2].r:FindFirstChild("Breath") == nil, "a dead one is let go") PS[2].h.Health = 100
-- the shortcut
local ask = {} for _, d in ipairs(rec.model:GetDescendants()) do if d.ClassName == "ProximityPrompt" then table.insert(ask, d) end end
check(#ask == 2, "two sides") local W = require(SSS.MineWorks)
local function press(a) PS[1].r.CFrame = a.Parent.CFrame RUN(0.8) a.Triggered:Fire(PS[1].p) RUN(0.1) end
press(ask[2]) check(not W.state("DiamondCave", "plug"), "closed from below") press(ask[1]) check(W.state("DiamondCave", "plug") and flags.mine_DiamondCave_plug, "opens from above, and stays yours")
-- what one sees
game:GetService("Players").LocalPlayer = PS[1].p PS[1].p:SetAttribute("NearMine", "DiamondCave") task.spawn(MODS.BreathView) RUN(16) put(1, 20, 3, 1) hook.OnInvoke(PS[1].p, "breath", { site = "DiamondCave" }) RUN(b.warn + 2)
local on, lit = 0, 0 for _, d in ipairs(workspace.CurrentCamera:GetDescendants()) do if d.ClassName == "ParticleEmitter" and d.Enabled then on += 1 end end for _, d in ipairs(rec.model:GetDescendants()) do if (d:GetAttribute("Boost") or 0) > 0.2 then lit += 1 end end
check(on == 2, "sparks and mist " .. on) RUN(20) for _, d in ipairs(workspace.CurrentCamera:GetDescendants()) do if d.ClassName == "ParticleEmitter" then check(not d.Enabled, "asleep again") end end
put(1, 0, 4000, 0) RUN(2) check(#workspace.CurrentCamera:GetChildren() == 0, "nothing left behind")
check(not FAILED, "no warnings")
print(good + bad .. " checks, " .. bad .. " failed")
'''
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(s.replace('--!strict', ''))
r = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True); out = r.stdout + r.stderr; print(out[-3600:]); sys.exit(0 if ' 0 failed' in out else 1)

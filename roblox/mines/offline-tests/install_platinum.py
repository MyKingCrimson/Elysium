#!/usr/bin/env python3
"""The Platinum Cave without Studio: check, install, again, undo, install; then the built mine is played: two players on the tipping stones, full sacks, the last stone.   python3 install_platinum.py <luau> <folder with platinum.json>"""
import json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; src = here.parent; R = src.parent; I = (R / 'install/platinum_cave.lua').read_text(); q = lambda s: '[======[\n' + s + ']======]'
old = lambda f: subprocess.run(['git', 'show', f'd0c2394a:roblox/{f}'], cwd=R, capture_output=True, text=True, check=True).stdout.replace('\r\n', '\n'); parts = json.loads((pathlib.Path(sys.argv[2]) / 'platinum.json').read_text())['parts']
FS = dict(MineConfig='mines/MineConfig.lua', MineRules='mines/MineRules.lua', MineWorks='mines/MineWorks.lua', AdminClient='src/client/AdminClient.client.lua')
s = (here / 'world.luau').read_text() + 'OLD, NEW, MODS = {}, {}, {}\n' + ''.join(f'OLD.{k} = {q(old(f))}\nNEW.{k} = {q((R / f).read_text())}\n' for k, f in FS.items())
for n in ('MineConfig', 'MineRules', 'MinePlace', 'MineWorks', 'MineScales'): s += f'MODS.{n} = function()\n{(src / (n + ".lua")).read_text()}\nend\n'
s += f'MODS.ScalesView = function()\n{(src / "ScalesView.client.lua").read_text()}\nend\nMODS.PlatinumGoldCave = function()\n{(src / "Data/PlatinumGoldCave.lua").read_text()}\nend\n' + '''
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
local map = new("Folder", "ElysiumMap", workspace) local home = new("Model", "PlatinumGoldCave", new("Folder", "CaveEntrances", map))
for i = 1, 9 do new("Part", "Old" .. i, home, Vector3.new(1, 1, 1)) end
local ground = new("Folder", "Ground", map) new("Folder", "NewLandGround", ground)
local starter = new("Folder", "StarterPlayerScripts", game:GetService("StarterPlayer")) at.AdminClient = new("LocalScript", "AdminClient", starter)
for k, s in pairs(at) do s.Source = OLD[k] end
for _, n in { "WS_rock_pass_a", "Painted_meadow", "Painted_earth" } do new("MaterialVariant", n, game:GetService("MaterialService")).BaseMaterial = "Rock" end
local models = new("Folder", "MineModels", SS)
local file = new("Model", "PlatinumCave", new("Folder", "MineImport", SS))
''' + ''.join(f'new("MeshPart", "{p["name"]}", file, Vector3.new({", ".join(str(x) for x in p["size"])}))\n' for p in parts) + f'local COUNT = {len(parts)}\n' + '''
BrickColor = { new = function(n) return n end } NumberRange = { new = function() return 1 end } CFrame.fromMatrix = function(p, x, y, z) z = z or x:Cross(y) return CFrame.new(p.X, p.Y, p.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z) end
local RAYS = 0 I.Raycast = function() RAYS += 1 return nil end
local idx = I.__index I.__index = function(o, k) if k == "ChildAdded" or k == "ChildRemoved" then local p = rawget(o, "props") p[k] = p[k] or { Connect = function() return { Disconnect = function() end } end } return p[k] end return idx(o, k) end
local good, bad = 0, 0
local function check(ok, what) if ok then good += 1 else bad += 1 print("FAIL " .. what) end end
local function there(new_) for k, s in pairs(at) do check(s.Source == (new_ and NEW or OLD)[k], k .. " text") end
	check((home:FindFirstChild("Cliff") ~= nil) == new_, "cliff") check(#home:GetChildren() == (new_ and 1 or 9), "old things") check((models:FindFirstChild("PlatinumGoldCave") ~= nil) == new_, "mine") check((ground:FindFirstChild("Mine_PlatinumGoldCave") ~= nil) == new_, "open ground")
	for _, q in { { SSS, "MineScales" }, { starter, "ScalesView" }, { data, "PlatinumGoldCave" } } do check((q[1]:FindFirstChild(q[2]) ~= nil) == new_, q[2]) end
	if new_ then local n = 0 for _, r in { home.Cliff, models.PlatinumGoldCave } do for _, d in ipairs(r:GetDescendants()) do if d:IsA("MeshPart") then n += 1 end end end check(n == COUNT, "pieces " .. n) check(#models.PlatinumGoldCave.Pieces:GetChildren() == 5, "stones") end end
'''
for i, (mode, a) in enumerate([('check', 'false'), ('install', 'true'), ('install', 'true'), ('undo', 'false'), ('install', 'true')]):
    s += f'function RUN_{i}()\n{I.replace("local MODE = " + chr(34) + "check" + chr(34), f"local MODE = {chr(34)}{mode}{chr(34)}", 1)}\nend\ndo local ok, why = pcall(RUN_{i}) check(ok, "{mode}: " .. tostring(why)) print((tostring(why):gsub("LOOK AT[^\\n]*\\n", ""))) there({a}) end\n'
s += '''
-- now the game: two players walk in
check(RAYS > 60, "feels its way") check(home.Cliff:FindFirstChild("Bed") and #home.Cliff.Bed:GetChildren() > 300 and #models.PlatinumGoldCave.Bed:GetChildren() > 300, "both beds")
local P = require(SSS.MinePlace) local G = require(mines.MineConfig) local R = require(mines.MineRules) local c = G.Mines.PlatinumGoldCave.scales
G.Mines = { PlatinumGoldCave = G.Mines.PlatinumGoldCave } G.Joins = {} workspace.FallenPartsDestroyHeight = -9000
local veins = 0
local rec = P.build({ id = "PlatinumGoldCave" }, { activeShare = 0.5, makeVein = function(_, ore) veins += 1 check(ore == "Gold" or ore == "Platinum", "ore") end }, nil, Random.new())
check(rec and rec.under and rec.origin.X == 1448 and rec.origin.Z == -6280, "stands where it should") check(veins == 16, "ore places " .. veins)
-- mouth and hall on the map: the half turn is right
local cl = nil for _, p in ipairs(rec.model:GetChildren()) do if p.Name == "RopeRing" then cl = p end end check((cl.Position - Vector3.new(1448 - 62.4, 349.7, -6300)).Magnitude < 0.1, "ring " .. cl.Position.X .. " " .. cl.Position.Z)
local PS = {}
for i = 1, 2 do
	local p, m, r, h = Instance.new("Player"), Instance.new("Model"), Instance.new("Part"), Instance.new("Humanoid") p.Name = "P" .. i h.Health, h.MaxHealth = 100, 100 r.Parent, h.Parent = m, m m.PrimaryPart = r m.Parent = workspace p.Character = m
	PS[i] = { p = p, c = m, r = r, bag = {}, flags = {}, said = {} }
end
PLAYERS = { PS[1].p, PS[2].p } local function of(p) return p == PS[1].p and PS[1] or PS[2] end
local RunS = game:GetService("RunService") EVERY = function(dt) RunS.PreSimulation:Fire(dt) end
require(SSS.MineWorks).start({ data = function(p) return { book = { flags = of(p).flags } } end, level = function() return 99 end, notify = function(p, t) table.insert(of(p).said, t) end, save = function() end, findPickaxe = function() return { pick = { tier = 6 } } end, add = function() return 0 end,
	count = function(p, id) return of(p).bag[id] or 0 end, remove = function(p, id, n) local b = of(p).bag if (b[id] or 0) < n then return false end b[id] -= n return true end })
I.Stop = function() end
local O, S = rec.origin, rec.data.scales
local function place(n, lean) return O * CFrame.new(R.tilt(S[n], lean)) end
local function lean(n) return rec.pieces[n]:GetAttribute("Lean") end
local function put(i, q) PS[i].r.CFrame = CFrame.new(q) end
local function away(i) put(i, O * Vector3.new(30, 3, 32.6)) end
-- somebody stays at one end and goes up and down with it
local function ride(seconds, who) for _ = 1, seconds * 4 do for i, w in pairs(who) do local now = rec.pieces[w[1]].WorldPivot put(i, now * Vector3.new(w[2] * S[w[1]].half, 3, 0)) end RUN(0.25) end end
away(1) away(2) RUN(2) check(PS[1].p:GetAttribute("InCave") == "PlatinumGoldCave", "inside")
game:GetService("Players").LocalPlayer = PS[1].p task.spawn(MODS.ScalesView) RUN(1)
for n, s in pairs(S) do check(lean(n) == s.rest, n .. " at rest: " .. lean(n)) end
for n, s in pairs(S) do
	local up = s.rest > 0 and 1 or -1
	ride(8, { [1] = { n, up * 0.95 } }) local l = lean(n) check(l * up > 0 and math.abs(l) < math.abs(s.rest), n .. " bears one player: " .. l)
	local seen = rec.pieces[n].WorldPivot:VectorToWorldSpace(Vector3.xAxis).Y check(math.abs(math.deg(math.asin(seen)) - l) < 0.5, n .. " is seen as it is: " .. math.deg(math.asin(seen)) .. " " .. l)
	ride(8, { [1] = { n, up * 0.95 }, [2] = { n, up * 0.8 } }) check(lean(n) * up < math.abs(l) - 2, n .. " gives way under two: " .. lean(n)) print(n, "rest", s.rest, "one player", l, "two", lean(n))
	PS[1].bag = { Ore_Platinum = 6, Ore_Gold = 4 } away(2) PS[1].said = {} ride(10, { [1] = { n, up * 0.95 } }) check(lean(n) * up < -0.2 * math.abs(s.rest), n .. " tips under a full sack: " .. lean(n)) check(#PS[1].said == (n == next(S) and 1 or #PS[1].said), "told")
	ride(10, { [1] = { n, up * 0.95 }, [2] = { n, -up * 0.95 } }) check(lean(n) * up > 0, n .. ": a friend holds the other end: " .. lean(n))
	PS[1].bag = {} away(1) away(2) RUN(8) check(lean(n) == s.rest, n .. " swings back")
end
check(#RunS.PreSimulation.list == 0, "nothing runs while the stones lie still")
-- one who stands under it or beside it counts for nothing
put(1, place("four", S.four.rest) * Vector3.new(15, -6, 0)) RUN(1) check(lean("four") == S.four.rest, "under it") put(1, place("four", S.four.rest) * Vector3.new(15, 3, 9)) RUN(1) check(lean("four") == S.four.rest, "beside it")
-- the admin's weight
local hook = SS:FindFirstChild("MineAdmin") check(hook.OnInvoke(PS[1].p, "heavy", { site = "PlatinumGoldCave", on = true }).ok, "menu") ride(8, { [1] = { "two", 0.95 } }) check(lean("two") < -5, "heavy by menu") hook.OnInvoke(PS[1].p, "heavy", { site = "PlatinumGoldCave" }) away(1) RUN(6)
-- the last stone
local ask = {} for _, d in ipairs(rec.model:GetDescendants()) do if d.ClassName == "ProximityPrompt" then table.insert(ask, d) end end check(#ask == 2 and ask[2].ActionText == "Pull the rope", "two sides") local W = require(SSS.MineWorks)
local function press(i, a) PS[i].r.CFrame = a.Parent.CFrame RUN(0.8) a.Triggered:Fire(PS[i].p) RUN(0.1) end
press(1, ask[2]) check(not W.state("PlatinumGoldCave", "last"), "not from below") PS[1].bag = { Ore_Platinum = 2 } press(1, ask[1]) check(not W.state("PlatinumGoldCave", "last") and PS[1].bag.Ore_Platinum == 2, "two are not enough") print(PS[1].said[#PS[1].said])
PS[1].bag = { Ore_Platinum = 5 } put(2, O * Vector3.new(71, 3, 18)) press(1, ask[1]) check(W.state("PlatinumGoldCave", "last") and PS[1].bag.Ore_Platinum == 2 and PS[1].flags.mine_PlatinumGoldCave_last, "three are laid down") RUN(5)
check((PS[2].r.CFrame.p - O * Vector3.new(56.1, 3.4, 10.4)).Magnitude < 0.1, "whoever stood under it is put aside") local f = rec.pieces.last.WorldPivot * Vector3.new(31.5, 0, 0) check(math.abs((O:PointToObjectSpace(f)).Y - 1.3) < 0.3, "it reaches the shelf: " .. O:PointToObjectSpace(f).Y)
for _, d in ipairs(rec.pieces.last:GetChildren()) do check(d.CanCollide, "one can walk down it") end
put(1, O * Vector3.new(0, 900, 0)) put(2, O * Vector3.new(0, 900, 0)) RUN(620) check(not W.state("PlatinumGoldCave", "last"), "hangs again when nobody is there") PS[1].bag = {} press(1, ask[2]) check(W.state("PlatinumGoldCave", "last"), "free from below for who paid once") RUN(5) put(1, O * Vector3.new(0, 900, 0)) RUN(620) press(2, ask[2]) check(not W.state("PlatinumGoldCave", "last"), "not for the other one")
-- water and way
for _, q in ipairs(rec.data.way) do check(R.inside(rec.data.air, q[1], q[2] + 3, q[3]), "way is inside at " .. q[1] .. " " .. q[3]) end check(R.inside(rec.data.water[1].boxes, 88, -55, 0) and not R.inside(rec.data.water[1].boxes, 88, -49, 0), "water")
put(1, O * Vector3.new(0, 900, 0)) put(2, O * Vector3.new(0, 900, 0)) RUN(3) check(#workspace.CurrentCamera:GetChildren() == 0, "nothing left behind") check(not FAILED, "no warnings")
print(good + bad .. " checks, " .. bad .. " failed")
'''
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(s.replace('--!strict', ''))
r = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True); out = r.stdout + r.stderr; print(out[-3600:]); sys.exit(0 if ' 0 failed' in out else 1)

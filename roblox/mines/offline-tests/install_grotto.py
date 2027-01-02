#!/usr/bin/env python3
"""The Sapphire Cave's new mouth without Studio: check, install, again, undo, install; then the mine is built with its new pool, filled, drained and filled again.   python3 install_grotto.py <luau> <folder with mouth.json>"""
import json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; src = here.parent; R = src.parent; I = (R / 'install/sapphire_mouth.lua').read_text().replace('sapphire = 0', 'sapphire = 7', 1).replace('light = 0', 'light = 7', 1); q = lambda s: '[======[\n' + s + ']======]'
old = lambda f: subprocess.run(['git', 'show', f'a7e0722c:roblox/{f}'], cwd=R, capture_output=True, text=True, check=True).stdout.replace('\r\n', '\n'); J = json.loads((pathlib.Path(sys.argv[2]) / 'mouth.json').read_text())
FS = dict(MineConfig='mines/MineConfig.lua', SapphireCave='mines/Data/SapphireCave.lua')
s = (here / 'world.luau').read_text() + 'OLD_, NEW, MODS = {}, {}, {}\n' + ''.join(f'OLD_.{k} = {q(old(f))}\nNEW.{k} = {q((R / f).read_text())}\n' for k, f in FS.items())
for n in ('MineConfig', 'MineRules', 'MinePlace', 'MineWorks'): s += f'MODS.{n} = function()\n{(src / (n + ".lua")).read_text()}\nend\n'
s += f'MODS.SapphireCave = function()\n{(src / "Data/SapphireCave.lua").read_text()}\nend\n' + '''
local I = getmetatable(workspace)
I.UpdateSourceAsync = function(_, s, f) local ok, v = pcall(function() return s.Source end) s.Source = f(ok and v or "") end I.IsRunning = function() return false end
I.CreateMeshPartAsync = function(_, _, o) return o end I.ApplyMesh = function(p, made) p.Fidelity = made.CollisionFidelity end
local tags = {} I.AddTag = function(_, p, t) tags[t] = tags[t] or {} table.insert(tags[t], p) end I.GetTags = function() return {} end I.GetAttributes = function() return {} end I.GetTagged = function(_, t) return tags[t] or {} end
CFrame.fromMatrix = function(p) return CFrame.new(p) end
Content = { fromAssetId = function(n) return "id" .. n end }
pcall(function() game.Name = "Elysium Playtest" end)
local RAYS = 0 I.Raycast = function() RAYS += 1 return nil end
local function new(class, name, parent, size, at) local p = Instance.new(class) p.Name = name if size then p.Size, p.MeshContent, p.Position = size, 1, at or Vector3.new(0, 0, 0) end p.Parent = parent return p end
local RS, SS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("ServerScriptService")
local mines = new("Folder", "Mines", RS) local data = new("Folder", "Data", mines)
local at = { MineConfig = new("ModuleScript", "MineConfig", mines), SapphireCave = new("ModuleScript", "SapphireCave", data) }
new("ModuleScript", "MineRules", mines) new("ModuleScript", "MinePlace", SSS) new("ModuleScript", "MineWorks", SSS)
for k, s in pairs(at) do s.Source = OLD_[k] end
local map = new("Folder", "ElysiumMap", workspace) local home = new("Model", "SapphireCave", new("Folder", "CaveEntrances", map)) for i = 1, 9 do new("Part", "Old" .. i, home, Vector3.new(1, 1, 1)) end
local ground = new("Folder", "Ground", map) new("Folder", "NewLandGround", ground) new("Folder", "Mine_SapphireCave", ground)
local starter = new("Folder", "StarterPlayerScripts", game:GetService("StarterPlayer"))
for _, n in { "WS_rock_pass_a", "Painted_meadow", "Painted_earth", "MineBark" } do new("MaterialVariant", n, game:GetService("MaterialService")).BaseMaterial = "Rock" end
local model = new("Model", "SapphireCave", new("Folder", "MineModels", SS))
local NAMES = { "Turf_01", "Turf_02", "Turf_03", "Turf_04", "Turf_93", "Land_01", "Land_91", "Bark_birch_01", "Foliage_leaf_01", "Stone_stone_01", "Floor_01", "Bronze_bronze_01", "Rock_01", "Floor_02", "Crystal_gem_01", "Crystal_gem_02", "OldStone_cut_01", "Rock_02" }
for _, n in NAMES do local p = new("MeshPart", n, model, Vector3.new(1, 1, 1)) p.Color, p.Material, p.Fidelity, p.MaterialVariant, p.Reflectance, p.DoubleSided, p.CastShadow = n, "M" .. n, false, "V", 0, true, true end
new("Folder", "Ridge", model) local lids = new("Folder", "Lids_unseen", model) new("Part", "A", lids, Vector3.new(1, 1, 1), Vector3.new(5, -4, 0)) new("Part", "B", lids, Vector3.new(1, 1, 1), Vector3.new(90, -40, 0))
local file = new("Model", "SapphireMouth", new("Folder", "MineImport", SS))
''' + ''.join(f'new("MeshPart", "{p["name"]}", file, Vector3.new({", ".join(str(max(x, .05)) for x in p["size"])}))\n' for p in J['parts']) + f'local COUNT, MINE = {sum(p["world"] for p in J["parts"])}, {len(J["parts"])}\n' + '''
local good, bad = 0, 0
local function check(ok, what) if ok then good += 1 else bad += 1 print("FAIL " .. what) end end
local function there(new_)
	for k, s in pairs(at) do check(s.Source == (new_ and NEW or OLD_)[k], k .. " text") end
	local g = home:FindFirstChild("Grotto") check((g ~= nil) == new_, "grotto") check(#home:GetChildren() == (new_ and 1 or 9), "old entrance")
	check((SS:FindFirstChild("SapphireUndo") ~= nil) == new_, "kept") check((model:FindFirstChild("Ridge") == nil) == new_, "ridge") check((model:FindFirstChild("Turf_93") == nil) == new_, "old turf")
	check(#lids:GetChildren() == (new_ and 1 or 2), "unseen plugs") check(lids:FindFirstChild("B") ~= nil, "the deep plug stays") check(model:FindFirstChild("OldStone_cut_01") ~= nil, "the old stair stays")
	local seen = {} for _, c in ipairs(model:GetChildren()) do check(not seen[c.Name], "twice " .. c.Name) seen[c.Name] = true end
	for _, n in { "Rock_01", "Floor_02", "Crystal_gem_01" } do local p = model:FindFirstChild(n) check(p and p.Color == n and (p.Fidelity ~= false) == new_, n .. " wears the old look") end
	if new_ then local n, w, c = 0, 0, 0 for _, d in ipairs(g:GetDescendants()) do if d:IsA("MeshPart") then n += 1 if d.Name:match("^Ground") then check(not d.CanCollide, "sheet") end elseif d.Name == "Bed" and d.ClassName == "WedgePart" then w += 1 elseif d.ClassName == "PointLight" then c += 1 end end check(n == COUNT, "pieces " .. n) check(w > 900 and w < 1300, "wedges " .. w) check(c == 2, "lights") end
end
'''
for i, (mode, a) in enumerate([('check', 'false'), ('install', 'true'), ('install', 'true'), ('undo', 'false'), ('install', 'true')]):
    s += f'function RUN_{i}()\n{I.replace("local MODE = " + chr(34) + "check" + chr(34), f"local MODE = {chr(34)}{mode}{chr(34)}", 1)}\nend\ndo local ok, why = pcall(RUN_{i}) check(ok, "{mode}: " .. tostring(why)) print((tostring(why):gsub("LOOK AT[^\\n]*\\n", ""))) there({a}) end\n'
s += '''
check(RAYS > 100, "feels its way")
-- the wedges lie under the ground one sees
local low, high = 1e9, -1e9 for _, w in ipairs(home.Grotto.Bed:GetChildren()) do local y = w.Position.Y - 48 low, high = math.min(low, y), math.max(high, y) end check(low > -18 and low < -12 and high < 30, "bed from " .. low .. " to " .. high)
-- the built mine: where is water, where is one inside
local G = require(mines.MineConfig) local R = require(mines.MineRules) local P = require(SSS.MinePlace) G.Mines = { SapphireCave = G.Mines.SapphireCave } G.Joins = {} workspace.FallenPartsDestroyHeight = -9000
local cells = {} -- world cells of 4 studs
I.FillBlock = function(_, cf, size, what) local v = cf:VectorToWorldSpace(size) local a, b = cf.p - Vector3.new(math.abs(v.X), v.Y, math.abs(v.Z)) / 2, cf.p + Vector3.new(math.abs(v.X), v.Y, math.abs(v.Z)) / 2
	for x = math.floor(a.X / 4 + 0.5), math.floor(b.X / 4 + 0.5) - 1 do for z = math.floor(a.Z / 4 + 0.5), math.floor(b.Z / 4 + 0.5) - 1 do for y = math.floor(a.Y + 0.5), math.floor(b.Y + 0.5) - 1 do cells[x .. "," .. y .. "," .. z] = what end end end end
local rec = P.build({ id = "SapphireCave" }, { activeShare = 0.5, makeVein = function() end }, nil, Random.new())
local function wet(m) local w = rec.origin * m return cells[math.floor(w.X / 4) .. "," .. math.floor(w.Y) .. "," .. math.floor(w.Z / 4)] == Enum.Material.Water end
check(rec and (rec.origin.p - Vector3.new(2480, 48, 2260)).Magnitude < 0.01, "where it stood")
local WAY = { ''' + ', '.join('{ %s, %s, %s }' % tuple(p) for p in J['probes']) + ''' }
local function pool(full, what) local n = 0 for _, q in WAY do if q[1] > -4 then n += 1 check(wet(Vector3.new(q[1], math.max(q[2], -49) + 0.6, q[3])) == (full or false), what .. " at " .. q[1]) end end check(n > 5, "places") end
pool(true, "water") for _, z in { -14, -9, 9, 13 } do check(wet(Vector3.new(9, -2.5, z)), "pool side " .. z) end check(not wet(Vector3.new(-18, -1.5, 2)), "no water under the path")
local id = P.siteAt(rec.origin * Vector3.new(-20, 4, 3)) check(id == nil, "open day on the path: " .. tostring(id)) for _, q in { { 0, -2, 0 }, { 9, -2, -14 }, { 14, -7, 8 }, { 17, -9, 0 }, { 30, -16, 0 } } do check(P.siteAt(rec.origin * Vector3.new(q[1], q[2], q[3])) == "SapphireCave", "inside at " .. q[1]) end
for _, b in ipairs(rec.data.water) do P.water(rec, b, b.dry or 1e5, b.level + 1, false) end pool(false, "dry") for _, b in ipairs(rec.data.water) do P.water(rec, b, -1e4, b.level, true) end pool(true, "full again")
check(R.inside(rec.data.air, rec.data.mouth[1], rec.data.mouth[2] + 3, rec.data.mouth[3]), "the mouth belongs to the mine") check(not FAILED, "no warnings")
print(good + bad .. " checks, " .. bad .. " failed")
'''
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(s.replace('--!strict', ''))
r = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True); out = r.stdout + r.stderr; print(out[-3600:]); sys.exit(0 if ' 0 failed' in out else 1)

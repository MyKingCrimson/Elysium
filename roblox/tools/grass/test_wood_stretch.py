"""Runs install-old-war-wood-stretch.lua and its undo on a stand-in map: python3 test_wood_stretch.py LUAU NEAR.json OUT_DIR"""
import json, os, re, subprocess, sys, tempfile
import wood_stretch as W
LUAU, NEAR, OUT = sys.argv[1:4]; HERE = os.path.dirname(os.path.abspath(__file__))
s = open(HERE + "/test_meadow.py").read(); s = s[s.index('STUBS = r"""') + 12:]; stubs = s[:s.index("local NumberRange")]
stubs = "local clock = 0\n" + stubs if "local clock" not in stubs else stubs
near = json.load(open(NEAR)); near = [q for q in near if abs(q[1] + 6905) < 420 and abs(q[3] + 2095) < 420]
meadow = open(HERE + "/../../src/shared/GrassMeadow.lua").read()
inst_ = open(OUT + "/install-old-war-wood-stretch.lua").read(); undo = open(OUT + "/undo-old-war-wood-stretch.lua").read()
pairs = re.findall(r'^\t\{ (".*?"), (".*?") \},$', inst_, re.M); old = meadow
for a, b in pairs: old = old.replace(json.loads(b), json.loads(a))
kinds = "".join('{ "%s", %s, %s, %s },\n' % (k, *W.SIZE[k]) for k in W.SIZE)
enum = s[s.index('local Enum = '):s.index('local Random = ')]
t = stubs + enum + r'''
Vector3.one = v3(1, 1, 1)
local function dot(a, b) return a:Dot(b) end
local fi = F.__index
F.__index = function(f, k)
	if k == "Rotation" then return cf(v3(), f.x, f.y, f.z) end
	if k == "Inverse" then return function(g) local r = cf(v3(), v3(g.x.X, g.y.X, g.z.X), v3(g.x.Y, g.y.Y, g.z.Y), v3(g.x.Z, g.y.Z, g.z.Z)) r.p = -turn(r, g.p) return r end end
	if k == "PointToObjectSpace" then return function(g, p) return g:Inverse() * p end end
	return fi(f, k)
end
CFrame.identity = CFrame.new(0, 0, 0)
CFrame.lookAt = function(a, b) local z = (a - b).Unit local x = v3(0, 1, 0):Cross(z).Unit return cf(a, x, z:Cross(x), z) end
local I, M, ALL = {}, {}, {}
local BASE = { Part = true, MeshPart = true }
local function inst(class, name, parent)
	local o = setmetatable({ _ = { ClassName = class, Name = name or class, kids = {}, attr = {}, tags = {} } }, I)
	if BASE[class] then o._.Size, o._.CFrame, o._.Color = v3(1, 1, 1), CFrame.new(0, 0, 0), c3(.7, .7, .7) end
	if parent then o.Parent = parent end
	return o
end
I.__index = function(o, k)
	if k == "Position" and BASE[o._.ClassName] then return o._.CFrame.p end
	if M[k] then return M[k] end
	local v = o._[k]
	if v == nil then for _, c in o._.kids do if c._.Name == k then return c end end end
	return v
end
I.__newindex = function(o, k, v)
	if k == "Parent" then
		if o._.Parent then local l = o._.Parent._.kids table.remove(l, table.find(l, o)) end
		if v then table.insert(v._.kids, o) end
	end
	o._[k] = v
end
function M.IsA(o, c) return o._.ClassName == c or c == "BasePart" and BASE[o._.ClassName] or false end
function M.FindFirstChild(o, n) for _, c in o._.kids do if c._.Name == n then return c end end return nil end
function M.FindFirstChildOfClass(o, n) for _, c in o._.kids do if c._.ClassName == n then return c end end return nil end
function M.GetChildren(o) return table.clone(o._.kids) end
function M.GetDescendants(o) local l = {} local function go(q) for _, c in q._.kids do table.insert(l, c) go(c) end end go(o) return l end
function M.Destroy(o) o.Parent = nil end
function M.SetAttribute(o, n, v) o._.attr[n] = v end
function M.GetAttribute(o, n) return o._.attr[n] end
function M.Clone(o) local c = inst(o._.ClassName, o._.Name) for k, v in o._ do if k ~= "kids" and k ~= "Parent" and k ~= "attr" then c._[k] = v end end for k, v in o._.attr do c._.attr[k] = v end for _, q in o._.kids do q:Clone().Parent = c end return c end
function M.GetScale(o) return o._.scale or 1 end
function M.GetPivot(o) return o:FindFirstChild("Trunk").CFrame * CFrame.new(1.5, -9, 2) end
function M.PivotTo(o, to) local by = to * o:GetPivot():Inverse() for _, p in o._.kids do p.CFrame = by * p.CFrame end end
function M.ScaleTo(o, k) local f, at = k / o:GetScale(), o:GetPivot().p for _, p in o._.kids do p.Size *= f p.CFrame = cf(at + (p.CFrame.p - at) * f, p.CFrame.x, p.CFrame.y, p.CFrame.z) end o._.scale = k end
local Instance = { new = function(c) return inst(c) end }
local RaycastParams = { new = function() return {} end }
local workspace, RS, SS, SP = inst("W"), inst("RS"), inst("SS"), inst("SP")
inst("Folder", "StarterPlayerScripts", SP)
local map = inst("Folder", "ElysiumMap", workspace)
inst("Folder", "Ground", map) inst("Folder", "WindingWays", map)
local function high(x, z) return 118 + (x + 6905) * 0.02 end
function M.Raycast(_, from) return { Position = v3(from.X, high(from.X, from.Z), from.Z), Normal = v3(-0.02, 1, 0).Unit } end
local owner = inst("Folder", "OldWarWood", map)
local store = inst("Folder", "ForestClumps2", SS)
for i, k in { ''' + kinds + r'''} do
	local turned = CFrame.new(100 * i, 50, 9000) * CFrame.Angles(0, i, 0)
	if string.match(k[1], "^Forest") then
		local m = inst("Model", k[1], store) local a, b = inst("MeshPart", "Leaves", m), inst("MeshPart", "Trunk", m)
		b.Size, b.CFrame, a.Size, a.CFrame = v3(k[2], k[3], k[4]) * 1.6, turned, v3(k[2], k[3], k[4]) * 2, turned * CFrame.new(0, 9, 0)
	else local p = inst("MeshPart", k[1], owner) p.Size, p.CFrame = v3(k[2], k[3], k[4]), turned end
end
do local b = inst("Part", "Sunbeam", owner) b.CFrame = CFrame.new(0, 80, 9000) inst("Beam", "Beam", b) end
local NEAR = {}
for _, q in { ''' + "".join('{ "%s", %.1f, %.1f, %.1f },\n' % (q[0], q[1], q[2], q[3]) for q in near if q[0] == "Trunk" or "Birch" in q[0] or q[0].startswith("WarTree")) + r'''} do local p = inst("MeshPart", q[1], owner) p.CFrame = CFrame.new(q[2], q[3], q[4]) table.insert(NEAR, p) end
local gm = inst("ModuleScript", "GrassMeadow", RS)
local OLD, NEW = [=======[
''' + old + "]=======], [=======[\n" + meadow + r''']=======]
gm.Source = OLD
local running = false
local game = { Name = "Elysium Remake", GetService = function(_, n) return if n == "RunService" then { IsRunning = function() return running end } elseif n == "ReplicatedStorage" then RS elseif n == "ServerStorage" then SS else SP end }
local function install()
''' + inst_ + "\nend\nlocal function undo()\n" + undo + r'''
end
local function out() return map:FindFirstChild("OldWarWoodStretch") end
print(install()) assert(not out()) game.Name = "Elysium Playtest"
running = true print(install()) assert(not out()) running = false
map.WindingWays.Parent = nil print(install()) assert(not out()) inst("Folder", "WindingWays", map)
gm.Source = "x" print(install()) assert(not out() and gm.Source == "x") gm.Source = OLD
local before = #workspace:GetDescendants()
print(install()) assert(gm.Source == NEW, "the grass lines") local first = #out():GetDescendants()
print(#(install())) assert(#out():GetDescendants() == first and SS.StretchBefore.Source == OLD, "a second run is the same")
-- where everything stands
local WAY = { ''' + ", ".join("{ %.1f, %.1f }" % p for p in W.WAY) + r''' }
local function away(p) local best = 1e9 for i = 1, #WAY - 1 do local a, b = v3(WAY[i][1], 0, WAY[i][2]), v3(WAY[i + 1][1], 0, WAY[i + 1][2]) local d, q = b - a, v3(p.X, 0, p.Z) local t = math.clamp((q - a):Dot(d) / d:Dot(d), 0, 1) best = math.min(best, (q - a - d * t).Magnitude) end return best end
local solid, trees, low, tilted = 1e9, 0, 1e9, 0
for _, w in out().Walk:GetChildren() do for _, e in { -1, 0, 1 } do solid = math.min(solid, away(w.CFrame * v3(e * w.Size.X / 2, 0, 0)) - w.Size.Z / 2) end end
for _, m in out().Wood:GetChildren() do
	trees += 1 local t = m:FindFirstChild("Trunk") local foot = t.CFrame * v3(0, -t.Size.Y / 2, 0)
	assert(math.abs(foot.Y - high(foot.X, 0) + 0.6) < 0.35, "a trunk stands in the ground: " .. foot.Y - high(foot.X, 0))
	low = math.min(low, away(foot)) if t.CFrame.UpVector.Y < 0.99 then tilted += 1 end

end
for _, p in out():GetDescendants() do if BASE[p._.ClassName] and p.Name ~= "Walk" then assert(p.Anchored and p.CanCollide == false and p.CanQuery == false, p.Name) end end
local bent for _, p in out().Look:GetChildren() do if p.Name == "Birch" and p.CFrame.UpVector.Y < 0.9 then bent = p end end
assert(bent and away(bent.CFrame * v3(0, bent.Size.Y / 10, 0)) < 4, "the bent birch reaches over the path: " .. (bent and away(bent.CFrame.p) or -1))
print(string.format("trees %d, %d of them leaning; nearest trunk %.1f studs from the middle, nearest solid thing %.1f", trees, tilted, low, solid))
assert(solid >= 5.9, "horses pass")
print(undo()) assert(not out() and gm.Source == OLD and not SP.StarterPlayerScripts:FindFirstChild("WoodLight") and #workspace:GetDescendants() == before and not SS:FindFirstChild("StretchBefore"))
print("all as expected")
'''
f = tempfile.mktemp(suffix=".lua"); open(f, "w").write(t); r = subprocess.run([LUAU, f], capture_output=True, text=True); print(r.stdout[-3500:] + r.stderr[:900]); sys.exit(r.returncode)

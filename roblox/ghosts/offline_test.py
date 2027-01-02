"""Runs DashGhosts against a small stand-in for Roblox: caps, reuse, order, fades and clean-up.
Usage: python3 roblox/ghosts/offline_test.py <path to luau>"""
import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'src', 'shared')
SHIM = r'''
local T, cloned, frameClones = 0, 0, 0
local os = { clock = function() return T end }
local V = {} V.__index = V
local function vec(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end
V.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, k) return vec(a.X * k, a.Y * k, a.Z * k) end
V.__div = function(a, k) return vec(a.X / k, a.Y / k, a.Z / k) end
V.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
function V.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(V.Dot(v, v)) end return rawget(V, k) end
local Vector3 = { new = vec }
local C = {} C.__index = C
local function cf(p) return setmetatable({ Position = p, XVector = vec(1,0,0), YVector = vec(0,1,0), ZVector = vec(0,0,1), LookVector = vec(0,0,-1) }, C) end
function C.ToObjectSpace(a, b) return cf(b.Position - a.Position) end
local function signal()
	local s = { fns = {} }
	function s:Connect(f) local c = {} s.fns[c] = f function c:Disconnect() s.fns[c] = nil end return c end
	function s:Fire(...) for _, f in table.clone(s.fns) do f(...) end end
	function s:count() local n = 0 for _ in s.fns do n += 1 end return n end
	return s
end
local BASE = { Part = true, MeshPart = true, UnionOperation = true }
local I = {}
local function new(class, props)
	local o = { ClassName = class, Name = class, kids = {}, p = {}, DescendantAdded = signal(), DescendantRemoving = signal(), AncestryChanged = signal() }
	setmetatable(o, { __index = function(t, k) if k == "Parent" then return t.p.parent elseif k == "Position" then return t.CFrame.Position end return I[k] end,
		__newindex = function(t, k, v)
			if k ~= "Parent" then assert(not t.p.dead, "write to a destroyed instance") rawset(t, k, v) return end
			local old = t.p.parent
			if old then table.remove(old.kids, table.find(old.kids, t)) local a = old while a do a.DescendantRemoving:Fire(t) a = a.Parent end end
			t.p.parent = v
			if v then assert(not t.p.dead, "destroyed instance reused") table.insert(v.kids, t) local a = v while a do a.DescendantAdded:Fire(t) a = a.Parent end end
			t.AncestryChanged:Fire()
		end })
	for k, v in props or {} do o[k] = v end
	return o
end
function I.IsA(o, c) return o.ClassName == c or (c == "BasePart" and BASE[o.ClassName] == true) or (c == "DataModelMesh" and o.ClassName == "SpecialMesh") end
function I.GetChildren(o) return table.clone(o.kids) end
function I.GetDescendants(o) local r = {} local function walk(x) for _, k in x.kids do table.insert(r, k) walk(k) end end walk(o) return r end
function I.FindFirstChild(o, n) for _, k in o.kids do if k.Name == n then return k end end return nil end
function I.FindFirstChildOfClass(o, n) for _, k in o.kids do if k.ClassName == n then return k end end return nil end
function I.IsDescendantOf(o, a) local x = o.Parent while x do if x == a then return true end x = x.Parent end return false end
function I.Destroy(o) o.Parent = nil o.p.dead = true end
function I.Clone(o)
	if BASE[o.ClassName] then cloned += 1 frameClones += 1 end
	local c = new(o.ClassName)
	for k, v in next, o do if k ~= "kids" and k ~= "p" and k ~= "DescendantAdded" and k ~= "DescendantRemoving" and k ~= "AncestryChanged" then c[k] = v end end
	for _, k in o.kids do k:Clone().Parent = c end
	return c
end
local Instance = { new = new }
local Enum = { Material = { Neon = "Neon", SmoothPlastic = "SmoothPlastic" } }
local workspace = new("Workspace")
workspace.CurrentCamera = { CFrame = cf(vec(0, 5, 20)) }
local beat = signal()
local level = 3
local Players = { LocalPlayer = {} }
local services = { Players = Players, RunService = { Heartbeat = beat },
	ReplicatedStorage = { WaitForChild = function(_, n) return n end } }
local game = { GetService = function(_, n) return services[n] end }
local MODS = {}
local function require(n) return MODS[n] end
MODS.QualityService = { GetLevel = function() return level end }
MODS.AnimConfig = { Hue = { fog = "fog", tide = "tide" } }
MODS.ObjectPool = (function()
'''
TEST = r'''
local worst = 0
local function run(seconds)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		T += 1 / 60 frameClones = 0
		beat:Fire()
		worst = math.max(worst, frameClones)
	end
end
-- a body: 9 limbs, a head, a face plate that sticks out, a rivet, a chest plate over an inner shirt, a weapon, a hidden part
local function body(x, z)
	local m = new("Model")
	local function p(name, size, at, id, extra)
		local q = new("MeshPart", { Name = name, Size = size, CFrame = cf(vec(x, 0, z) + at), MeshId = id, DoubleSided = false, Transparency = 0, TextureID = "t", CastShadow = true })
		for k, v in extra or {} do q[k] = v end
		new("Attachment").Parent = q new("Sound").Parent = q
		q.Parent = m
		return q
	end
	p("HumanoidRootPart", vec(2, 2, 1), vec(0, 3, 0), "root", { Transparency = 1 })
	for i = 1, 8 do p("Limb" .. i, vec(1, 1, 1), vec(i, 1, 0), "limb" .. i) end
	p("Head", vec(1, 1, 1), vec(0, 5, 0), "head")
	p("Hair", vec(1.2, 1.2, 1.2), vec(0, 5, 0), "hair")
	p("Torso", vec(2, 2, 1), vec(0, 3, 0), "torso")
	p("Plate", vec(2.2, 2.1, 1.2), vec(0, 3, 0), "plate")
	p("Cape", vec(3, 4, 2), vec(0, 3, 0), "cape")
	p("Rivet", vec(.1, .1, .1), vec(0, 4, 0), "rivet")
	p("Hidden", vec(2, 2, 2), vec(0, 3, 0), "hidden", { Transparency = 1 })
	p("Sword", vec(.3, 4, .1), vec(1, 3, 0), "sword")
	m.Parent = workspace
	return m
end
local function folderParts() return #workspace:FindFirstChild("DashGhosts").kids end
local G = DashGhosts
local EACH = 13 -- 8 limbs, head, hair, plate, cape, sword; not torso (covered), rivet, hidden, root

local me = body(0, 0)
Players.LocalPlayer.Character = me
G.dash(me, "roll") run(1 / 60)
assert(G.stats().live == 1 and folderParts() == EACH, folderParts())
for _, k in workspace:FindFirstChild("DashGhosts").kids do
	assert(k.Name == "Ghost" and #k.kids == 0 and k.Anchored and not k.CanQuery and not k.CastShadow and k.Transparency == .45 and k.Color == "fog")
end
run(.13) assert(G.stats().live == 3)
run(.5) assert(G.stats().live == 0 and folderParts() == 0 and beat:count() == 0, "clean-up")
local m0 = cloned
G.dash(me, "roll") run(1) assert(cloned == m0, "second dash reuses every copy")
-- the covering part goes: the torso comes back; the cover hidden does the same
me:FindFirstChild("Plate").Transparency = 1
G.dash(me, "roll") run(1 / 60) assert(folderParts() == EACH) run(1)
me:FindFirstChild("Plate"):Destroy()
G.dash(me, "roll") run(1 / 60) assert(folderParts() == EACH) run(1)
me:FindFirstChild("Sword"):Destroy()
G.dash(me, "roll") run(1 / 60) assert(folderParts() == EACH - 1) run(1)
-- blink: both ends, its own colour, at every level
for l = 0, 3 do
	level = l
	G.dash(me, "blink", .12) run(1 / 60)
	local k = workspace:FindFirstChild("DashGhosts").kids
	assert(G.stats().live == 1 and k[1].Color == "tide" and k[1].Material == "Neon" and k[1].Transparency == .3)
	run(.13) assert(G.stats().live == 2) run(1)
end
level = 0 G.dash(me, "roll") run(.15) assert(G.stats().live == 1 and folderParts() == 10) run(1)
level = 3
-- distance and view
local far, gone, behind = body(0, -60), body(0, -130), body(0, 60)
G.dash(far, "roll") run(.15) assert(G.stats().live == 1 and folderParts() == 10) run(1)
G.dash(gone, "roll") G.dash(behind, "roll") run(.15) assert(G.stats().live == 0) run(1)
-- 22 at the same instant
local crowd = { me }
for i = 2, 22 do table.insert(crowd, body(i % 6, -(i // 6) * 4)) end
for _, l in { 3, 2, 1, 0 } do
	level = l worst = 0
	local before, peak, shown = G.stats().made, 0, {}
	local busiest, last = 0, 0
	for _, m in crowd do G.dash(m, "roll") end
	for _ = 1, 60 do
		run(1 / 60)
		local s = G.stats()
		peak = math.max(peak, s.live) busiest = math.max(busiest, s.parts - last) last = s.parts
	end
	assert(peak <= ({ [0] = 6, 12, 18, 24 })[l] + 2, peak) assert(busiest <= 90 + 40)
	print(("level %d: %d bodies at most, %d parts placed in the busiest frame, %d made new, worst frame %d new"):format(l, peak, busiest, G.stats().made - before, worst))
	assert(folderParts() == 0 and beat:count() == 0)
end
level = 3 local again = cloned
for _, m in crowd do G.dash(m, "roll") end run(1)
print("made new when the 22 dash again: " .. cloned - again)
-- a body that leaves mid-dash
G.dash(far, "roll") far.Parent = nil run(1) assert(G.stats().live == 0 and beat:count() == 0)
assert(far.DescendantAdded:count() == 0, "links dropped")
print("all pass")
'''
def read(n): return open(os.path.join(SRC, n), encoding='utf-8').read().replace('--!strict', '')
s = SHIM + read('ObjectPool.lua') + '\nend)()\nlocal DashGhosts = (function()\n' + read('DashGhosts.lua') + '\nend)()\n' + TEST
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(s)
r = subprocess.run([sys.argv[1], f.name]); os.unlink(f.name); sys.exit(r.returncode)

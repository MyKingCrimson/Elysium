"""Runs the old and the new ForestLOD outside Roblox with 2,000 made-up trees and a camera that walks past and comes back.  python3 test.py <luau> old.lua new.lua"""
import subprocess, sys, tempfile, pathlib
MOCK = r'''
local V = {} V.__index = function(a, k) if k == "Magnitude" then return math.sqrt(a.X^2 + a.Y^2 + a.Z^2) end return V[k] end
local function v3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end
V.__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b) if type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end
V.__div = function(a, b) if type(b) == "number" then return v3(a.X / b, a.Y / b, a.Z / b) end return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z) end
function V:Min(b) return v3(math.min(self.X, b.X), math.min(self.Y, b.Y), math.min(self.Z, b.Z)) end
function V:Max(b) return v3(math.max(self.X, b.X), math.max(self.Y, b.Y), math.max(self.Z, b.Z)) end
local Vector3 = { new = v3, zero = v3() }
local C = {} C.__index = function(a, k) if k == "Position" then return a.p elseif k == "Rotation" then return a elseif k == "X" or k == "Y" or k == "Z" then return a.p[k] end end
C.__mul = function(a, b) return if getmetatable(b) == C then setmetatable({ p = a.p + b.p }, C) else a.p + b end
local CFrame = { new = function(x, y, z) return setmetatable({ p = if type(x) == "number" then v3(x, y, z) else x or v3() }, C) end }
local function signal() local f = {} return { Connect = function(_, g) table.insert(f, g) return { Disconnect = function() end } end, Fire = function(...) for _, g in f do g(...) end end } end
local alive = 0
local I = {} I.__index = I
local function inst(name, class) return setmetatable({ Name = name, class = class or "MeshPart", kids = {}, attrs = {}, ChildAdded = signal(), LocalTransparencyModifier = 0, Size = v3(40, 40, 40), Position = v3(0, 20, 0), CFrame = CFrame.new() }, I) end
function I:IsA(c) return c == self.class or c == "BasePart" and self.class == "MeshPart" end
function I:GetChildren() return table.clone(self.kids) end
I.GetDescendants = I.GetChildren
function I:FindFirstChild(n) for _, k in self.kids do if k.Name == n then return k end end return nil end
I.WaitForChild = I.FindFirstChild
function I:GetAttribute(n) return self.attrs[n] end
function I:GetAttributeChangedSignal() return signal() end
function I:IsDescendantOf() return not self.out end
function I:GetPivot() return self.pivot end
function I:GetScale() return 1 end
function I:Clone() local p = inst(self.Name) return p end
function I:Destroy() self.Parent = nil end
local function child(p, name, class) local k = inst(name, class) table.insert(p.kids, k) return k end
local RS = inst("RS", "Folder")
local shapes, far = child(RS, "TreeShapes", "Folder"), child(RS, "ForestFar", "Folder")
for _, l in { 0, 2, 3 } do for _, n in { "Oak1", "Oak2" } do local f = child(shapes, n .. "_L" .. l, "Folder") child(f, "Leaves") child(f, "Trunk") end end
local QS = child(RS, "QualityService", "ModuleScript")
local Lighting = inst("Lighting", "Lighting")
local cam = { CFrame = CFrame.new(0, 30, 0) }
local workspace = { CurrentCamera = cam }
local beat, gone, added = signal(), signal(), signal()
local holder
local Instance = { new = function(c) local f = inst(c, c) holder = f return f end }
local trees = {}
local CS = { GetTagged = function(_, t) return if t == "ForestClump" then trees else {} end, GetInstanceAddedSignal = function(_, t) return if t == "ForestClump" then added else signal() end, GetInstanceRemovedSignal = function(_, t) return if t == "ForestClump" then gone else signal() end }
local game = { GetService = function(_, n) return ({ CollectionService = CS, RunService = { Heartbeat = beat }, Lighting = Lighting, ReplicatedStorage = RS })[n] end }
local require = function() return { GetLevel = function() return 3 end } end
local made = {}
local function clone(self) local p = inst(self.Name) table.insert(made, p) return p end
I.Clone = clone
local r = 1
local function rnd(n) r = (r * 16807) % 2147483647 return r % n end
for i = 1, 2000 do
	local m = inst("Oak" .. (i % 2 + 1), "Model") m.pivot = CFrame.new(rnd(3000) - 1500, 0, rnd(3000) - 1500) child(m, "Leaves") child(m, "Trunk") table.insert(trees, m)
end
local task = { defer = function(f) f() end }
'''
TAIL = r'''
local function shown() local n = 0 for _, p in made do if p.Parent == holder and p.LocalTransparencyModifier < 1 then n += 1 end end
	for _, m in trees do if not m.out then for _, p in m.kids do if p.LocalTransparencyModifier < 1 then n += 1 end end end end return n end
local function wait(s) for _ = 1, s * 30 do beat.Fire(1 / 30) end end
local out = {}
for _, x in { 0, 1800, 3000, 4000, 5000, 7600, 5000, 4000, 1800, 0 } do
	cam.CFrame = CFrame.new(x, 30, 0)
	if x == 3000 and not trees[1].out then for _, m in trees do m.out = true gone.Fire(m) end end
	wait(6)
	table.insert(out, x .. "=" .. shown())
end
print(table.concat(out, " "))
'''
for f in sys.argv[2:]:
    t = tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False); t.write(MOCK + 'do\n' + pathlib.Path(f).read_text().replace('--!strict', '') + '\nend\n' + TAIL); t.close()
    r = subprocess.run([sys.argv[1], t.name], capture_output=True, text=True); print(pathlib.Path(f).name, r.stdout.strip(), r.stderr.strip()[:600])

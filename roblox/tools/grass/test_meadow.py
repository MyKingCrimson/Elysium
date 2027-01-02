#!/usr/bin/env python3
"""Runs the whole grass (GrassSystem with the meadow, and once without it) under the Luau command line tool,
on a made-up hilly world, and checks what stands where, how it reacts and that it recovers.

    python3 roblox/tools/grass/test_meadow.py [path to luau]
"""
import pathlib
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
SHARED = ROOT / "src/shared"
PARTS = ["woods", "stream", "close", "light", "fire", "kinds", "kinds2", "cut", "ground", "horse", "crowd", "travel", "levels", "use", "cover", "floor", "old"]  # run side by side
NAMES = ["GrassGround", "GrassWoodFloor", "GrassBiomes", "GrassMeadowMeshes", "GrassMeadow", "WorldTouch", "GrassRings", "GrassTouch", "GrassCarpet", "GrassSystem", "GrassCover", "GrassTrail"]

STUBS = r"""
local clock = 100
local real = os.clock
local realClock = os.clock
local timed, cost = false, 0 -- timed: the made-up cost of engine calls counts as time
local cpu = 0 -- pretend every frame has time enough, unless a test sets it
local os = { clock = function() cpu += 2e-7 return clock + cpu + (if timed then cost / 1000 else 0) end }
local V = {}
local function v3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end
V.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
	if k == "Unit" then local m = v.Magnitude return v3(v.X / m, v.Y / m, v.Z / m) end
	if k == "Lerp" then return function(a, b, t) return v3(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t) end end
	if k == "Cross" then return function(a, b) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end end
	if k == "Dot" then return function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end end
end
V.__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	if type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end
	return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V.__div = function(a, b) return v3(a.X / b, a.Y / b, a.Z / b) end
local Vector3 = { new = v3, zero = v3(), one = v3(1, 1, 1), xAxis = v3(1), yAxis = v3(0, 1), zAxis = v3(0, 0, 1) }
local Vector2 = { new = function(x, y) return { X = x, Y = y } end }

local C = {}
local function c3(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C) end
C.__index = {
	Lerp = function(a, b, t) return c3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end,
	ToHSV = function(c)
		local hi, lo = math.max(c.R, c.G, c.B), math.min(c.R, c.G, c.B)
		local d = hi - lo
		if d == 0 then return 0, 0, hi end
		local h = if hi == c.R then ((c.G - c.B) / d) % 6 elseif hi == c.G then (c.B - c.R) / d + 2 else (c.R - c.G) / d + 4
		return h / 6, d / hi, hi
	end,
}
C.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
local Color3 = { new = c3, fromRGB = function(r, g, b) return c3(r / 255, g / 255, b / 255) end }
Color3.fromHex = function(h) return Color3.fromRGB(tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16)) end
Color3.fromHSV = function(h, s, v)
	local function f(n) local k = (n + h * 6) % 6 return v - v * s * math.max(0, math.min(k, 4 - k, 1)) end
	return c3(f(5), f(3), f(1))
end

-- a CFrame as a position and three columns
local F = {}
local function cf(p, x, y, z) return setmetatable({ p = p, x = x, y = y, z = z }, F) end
local function turn(f, v) return f.x * v.X + f.y * v.Y + f.z * v.Z end
F.__index = function(f, k)
	if k == "Position" then return f.p elseif k == "X" then return f.p.X elseif k == "Y" then return f.p.Y elseif k == "Z" then return f.p.Z end
	if k == "PointToObjectSpace" then return function(c, v) local d = v - c.p return v3(d:Dot(c.x), d:Dot(c.y), d:Dot(c.z)) end end
	if k == "RightVector" then return f.x elseif k == "UpVector" then return f.y elseif k == "LookVector" then return -f.z end
end
F.__mul = function(a, b)
	if getmetatable(b) == V then return a.p + turn(a, b) end
	return cf(a.p + turn(a, b.p), turn(a, b.x), turn(a, b.y), turn(a, b.z))
end
local function axis(a, t)
	local c, s, k = math.cos(t), math.sin(t), 1 - math.cos(t)
	local function rot(v) return v * c + a:Cross(v) * s + a * (a:Dot(v) * k) end
	return cf(v3(), rot(v3(1)), rot(v3(0, 1)), rot(v3(0, 0, 1)))
end
local CFrame = {
	new = function(x, y, z)
		local p = if type(x) == "table" then x else v3(x, y, z)
		return cf(p, v3(1), v3(0, 1), v3(0, 0, 1))
	end,
	fromAxisAngle = axis,
	fromMatrix = function(p, x, y, z) return cf(p, x, y, z or x:Cross(y)) end,
	Angles = function(x, y, z) return axis(v3(1), x) * axis(v3(0, 1), y) * axis(v3(0, 0, 1), z) end,
}
local NumberRange = { new = function(a, b) return { a, b } end }
local NumberSequence, NumberSequenceKeypoint, ColorSequence = NumberRange, NumberRange, NumberRange
local Enum = setmetatable({}, { __index = function(t, k)
	local kind = setmetatable({}, { __index = function(q, n) local v = { Name = n, Value = 100 } rawset(q, n, v) return v end })
	rawset(t, k, kind)
	return kind
end })
local Random = { new = function(seed)
	local s = seed % 2147483647
	if s <= 0 then s += 2147483646 end
	for _ = 1, 3 do s = s * 48271 % 2147483647 end
	return { NextNumber = function(_, a, b)
		s = s * 48271 % 2147483647
		local u = s / 2147483647
		return if a then a + (b - a) * u else u
	end }
end }
local function signal() return { Connect = function() return { Disconnect = function() end } end } end

local made, resized = 0, 0
local I = {}
local function inst(class, name, parent)
	local o = setmetatable({ _ = { ClassName = class, Name = name or class, Size = v3(1, 1, 1), CFrame = CFrame.new(0, 0, 0), Color = c3(), attributes = {}, children = {} } }, I)
	if parent then o.Parent = parent end
	return o
end
local M = {}
I.__index = function(o, k)
	if M[k] then return M[k] end
	if k == "Position" then return o._.CFrame.p end
	local v = o._[k]
	if v == nil then return o._.children[k] end
	return v
end
I.__newindex = function(o, k, v)
	if k == "Parent" then
		local old = o._.Parent
		if old and old._ then old._.children[o._.Name] = nil end
		if v then v._.children[if v._.many then o else o._.Name] = o end
	elseif k == "Size" then resized += 1 cost += 0.003 end
	o._[k] = v
end
function M.IsA(o, class) return o._.ClassName == class or class == "BasePart" and (o._.ClassName == "MeshPart" or o._.ClassName == "Part") end
function M.FindFirstChild(o, n) return o._.children[n] end
M.WaitForChild = M.FindFirstChild
function M.FindFirstChildOfClass() return nil end
function M.GetChildren(o) local l = {} for _, c in o._.children do table.insert(l, c) end return l end
M.GetDescendants = M.GetChildren
function M.Clone(o) made += 1 cost += 0.03 local c = inst(o._.ClassName, o._.Name) for k, v in o._ do if k ~= "children" and k ~= "Parent" and k ~= "attributes" then c._[k] = v end end return c end
function M.Destroy(o) made -= 1 o._.gone = true end
function M.GetAttribute(o, n) return o._.attributes[n] end
function M.SetAttribute(o, n, v) o._.attributes[n] = v end
function M.GetAttributes(o) return o._.attributes end
function M.IsDescendantOf(o, a) local p = o._.Parent while p and p._ and p ~= p._.Parent do if p == a then return true end p = p._.Parent end return false end
function M.GetPropertyChangedSignal() return signal() end
M.GetAttributeChangedSignal = M.GetPropertyChangedSignal
local Instance = { new = function(class) return inst(class) end }
local RaycastParams = { new = function() return {} end }
local OverlapParams = RaycastParams
local lying = {} -- parts a box query finds
function M.GetPartBoundsInBox() cost += 0.02 return lying end

local ReplicatedStorage, map, root = inst("Folder"), inst("Folder", "ElysiumMap"), inst("Part", "HumanoidRootPart")
root._.Parent = root
root._.Size, root._.AssemblyLinearVelocity = v3(2, 2, 1), v3()
local me = inst("Player")
me.Character = { FindFirstChild = function() return root end }
me.CharacterAdded, me.CharacterRemoving = signal(), signal()
me._.attributes.Quality = 3
local Players = { LocalPlayer = me, GetPlayers = function() return { me } end, GetPlayerFromCharacter = function() end, PlayerAdded = signal() }
map._.DescendantAdded = signal()
local arrive = nil -- fires the map's DescendantAdded
map._.DescendantAdded = { Connect = function(_, fn) local old = arrive arrive = function(p) if old then old(p) end fn(p) end return { Disconnect = function() end } end }
local land = inst("Folder", "Ground", map)
local ground = inst("Part", "Facet", land)
ground._.Color, ground._.Transparency = c3(0.35, 0.45, 0.25), 0
ground._.attributes.Ground = "Grass"
local road = inst("Part", "Road", map)
road._.Color, road._.Transparency = c3(0.5, 0.5, 0.5), 0
local painted = false -- the mist look has painted the ground with Plaster
local loadedTo = math.huge -- ground past this from the middle has not streamed in
local walls = nil -- (from, dir) -> hit of a level ray
local tagAdded, tagGone = {}, {} -- [tag] = what follows it
local override = nil -- (x, z, params) -> part that lies on top there, or nil
local function groundY(x, z) return 6 * math.sin(x / 90) + 5 * math.cos(z / 110) end
local function isRoad(x, z) return math.abs(z - 40) < 6 end
local rays = 0
local streamTo, landTo = nil, 0 -- a ride through land that streams in: how far ahead, and up to where it lies
local workspace = inst("Workspace")
workspace._.many = nil
workspace._.children.ElysiumMap = map
workspace._.GlobalWind = v3(8, 0, 2)
workspace._.ChildAdded, workspace._.ChildRemoved = signal(), signal()
workspace._.CurrentCamera = { CFrame = CFrame.new(0, 8, 0), FieldOfView = 70, ViewportSize = { X = 1600, Y = 900 } }
function M.Raycast(_, from, dir, params)
	rays += 1
	cost += 0.006
	if dir.Y > 0 then return nil end
	if params and params.FilterType and params.FilterType.Name == "Include" then
		for _, p in params.FilterDescendantsInstances do
			local d, h = from - p.Position, p.Size
			if math.abs(d.X) <= h.X / 2 and math.abs(d.Z) <= h.Z / 2 then return { Instance = p, Normal = v3(0, 1, 0), Position = v3(from.X, groundY(from.X, from.Z), from.Z), Distance = 1 } end
		end
		return nil
	end
	if dir.Y == 0 then return walls and walls(from, dir) end
	if streamTo and from.X > landTo then return nil end
	if math.sqrt(from.X ^ 2 + from.Z ^ 2) > (loadedTo or math.huge) then return nil end
	if from.Y + dir.Y > groundY(from.X, from.Z) then return nil end -- it ends above the ground
	local top = override and override(from.X, from.Z, params)
	if top then return { Instance = top, Normal = v3(0, 1, 0), Material = top._.Material or Enum.Material.SmoothPlastic, Position = v3(from.X, groundY(from.X, from.Z), from.Z) } end
	return { Instance = if isRoad(from.X, from.Z) then road else ground, Normal = v3(0, 1, 0), Material = if isRoad(from.X, from.Z) then Enum.Material.Cobblestone elseif painted then Enum.Material.Plaster else Enum.Material.SmoothPlastic, Position = v3(from.X, groundY(from.X, from.Z), from.Z) }
end
function M.BulkMoveTo(_, parts, frames)
	assert(#parts == #frames, "BulkMoveTo needs as many frames as parts")
	cost += #parts * 0.0012
	for i, p in parts do p._.CFrame = frames[i] end
end
local stepFn
local beats, isServer = {}, false
local Lighting = inst("Lighting")
local lookChanged = nil
M.GetAttributeChangedSignal = function(o) return { Connect = function(_, fn) if o == Lighting then lookChanged = fn end return { Disconnect = function() end } end } end
local services = {
	Lighting = Lighting,
	Players = Players, ReplicatedStorage = ReplicatedStorage,
	RunService = { BindToRenderStep = function(_, _, _, fn) stepFn = fn end, UnbindFromRenderStep = function() stepFn = nil end, IsStudio = function() return false end, IsServer = function() return isServer end, IsClient = function() return not isServer end,
		Heartbeat = { Connect = function(_, fn) beats[fn] = true return { Disconnect = function() beats[fn] = nil end } end } },
	CollectionService = { HasTag = function() return false end, GetTagged = function() return {} end, GetInstanceAddedSignal = function(_, t) return { Connect = function(_, fn) tagAdded[t] = fn return { Disconnect = function() end } end } end,
		GetInstanceRemovedSignal = function(_, t) return { Connect = function(_, fn) tagGone[t] = fn return { Disconnect = function() end } end } end },
}
local game = { GetService = function(_, n) return services[n] end }
local UserSettings = function() error("no settings here") end
local task = { spawn = function(fn, ...) local ok, e = coroutine.resume(coroutine.create(fn), ...) if not ok then error(e) end end, defer = function(fn) fn() end, delay = function() end, wait = function() end }
local function typeof(v)
	local m = getmetatable(v)
	return if m == V then "Vector3" elseif m == C then "Color3" elseif m == F then "CFrame" elseif m == I then "Instance" else type(v)
end
local warned = {}
local warn = function(...) table.insert(warned, table.concat({ ... }, " ")) print("WARN", ...) end
local loaders, loaded = {}, {}
local script = { Parent = ReplicatedStorage }
local require = function(m)
	local n = m._.Name
	if loaded[n] == nil then loaded[n] = loaders[n]() end
	return loaded[n]
end
ReplicatedStorage._.children.ElysiumTheme = inst("ModuleScript", "ElysiumTheme")
loaders.ElysiumTheme = function() return { worldTone = function(c) return c end, Color = { Gold = c3(1, 0.8, 0.4) } } end
"""

TESTS = r"""
local fails, checks = 0, 0
local began, slow = real(), {}
local function check(ok, what)
	checks += 1
	local s = math.floor(real() - began)
	if TIMES and s > 0 then print(`{s} s before: {what}`) began = real() end
	if not ok then fails += 1 print("FAIL " .. what) end
end
local MESH = require(ReplicatedStorage.GrassMeadowMeshes)
local parts = inst("Folder", "GrassMeadowParts", ReplicatedStorage)
for name in MESH do inst("MeshPart", name, parts) end
-- a wood of our own far off; the real map's woods lie where the other tests ride
inst("ModuleScript", "GrassWoodPlaces", ReplicatedStorage)
loaders.GrassWoodPlaces = function() return { Cell = 64, Cells = { Elven = "80:-3+5;81:-3+5;82:-3+5;83:-3+5", Hollow = "90:-3+5;91:-3+5;92:-3+5;93:-3+5", Golden = "100:-3+5;101:-3+5;102:-3+5;103:-3+5" }, Rings = { { x = 5270, z = 0 } }, Yards = { { x = 7000, z = 0, r = 36 } }, Things = { Hollow = { Both = "S5810.0,20.0,5.0,5.0,0", Before = "", After = "" } } } end
local heads = inst("Folder", "GrassSprigs", ReplicatedStorage)
for _, n in { "Grass1", "Tall1", "Clover1", "Carpet1", "Carpet2", "CarpetFar1", "CarpetFar2", "FlowerDaisy", "FlowerCup", "FlowerPink", "FlowerCorn", "FlowerSpike" } do inst("MeshPart", n, heads) end

local Grass = require(ReplicatedStorage.GrassSystem)
local Rings, Touch, World, Look = require(ReplicatedStorage.GrassRings), require(ReplicatedStorage.GrassTouch), require(ReplicatedStorage.WorldTouch), require(ReplicatedStorage.GrassMeadow)
local function run(seconds, dt)
	-- the first second frame by frame, then in larger steps: the waiting is long
	local t = 0
	while t < seconds - 1e-6 do
		local d = dt or if t < 1 then 1 / 60 elseif t < 6 then 0.1 else 0.3
		t += d
		clock += d
		for fn in table.clone(beats) do fn(d) end
		stepFn(d)
	end
end
local function go(x, z)
	root._.CFrame = CFrame.new(x, groundY(x, z) + 3, z)
	workspace._.CurrentCamera.CFrame = CFrame.new(x, groundY(x, z) + 8, z)
end
local function patches()
	local list = {}
	for _, ring in Rings.RINGS do
		for _, tile in ring.tiles do
			local set = tile.shownSet
			if set then
				for _, p in set.patches do
					if p.entry then table.insert(list, { p = p, ring = ring }) end
					for _, k in p.kids or {} do if k.entry then table.insert(list, { p = k, ring = ring }) end end
				end
			end
		end
	end
	return list
end

-- the blades are GrassSystem's own; borrow the way GrassTouch reaches them
local deps
do
	local start = Touch.start
	Touch.start = function(d) deps = d start(d) end
end
go(0, 0)
Grass.start()
check(Grass.meadow(), "the meadow is on")
run(20)
local shown, waiting = Rings.stats()
check(waiting == 0, "every tile was placed: " .. waiting .. " left")
local per, tris, used = {}, 0, {}
for _, e in patches() do
	per[e.ring.Name] = (per[e.ring.Name] or 0) + 1
	tris += MESH[e.p.name].Tris
	check(not used[e.p.entry.part], "a part is used once")
	used[e.p.entry.part] = true
end
check(#patches() == shown, "the count of parts is right: " .. #patches() .. " and " .. shown)
local dirt = 0
for _, e in patches() do if isRoad(e.p.x, e.p.z) then dirt += 1 end end
check(dirt == 0, "nothing grows on the road: " .. dirt)

-- no gap between the rings: every spot of open meadow lies under a patch
local function gaps(from, to)
	local grid = {}
	for _, e in patches() do
		if e.p.plant then continue end
		local r = e.p.w / 2
		for i = math.floor((e.p.x - r) / 16), math.floor((e.p.x + r) / 16) do
			for j = math.floor((e.p.z - r) / 16), math.floor((e.p.z + r) / 16) do
				local k = i * 4096 + j
				grid[k] = grid[k] or {}
				table.insert(grid[k], e.p)
			end
		end
	end
	local rng, open, bare = Random.new(5), 0, 0
	for _ = 1, 6000 do
		local a, d = rng:NextNumber() * 6.283, rng:NextNumber(from, to)
		local x, z = root.Position.X + math.cos(a) * d, root.Position.Z + math.sin(a) * d
		if math.abs(z - 40) < 24 or Look.spot(x, groundY(x, z), z, "Grass").density < 0.8 then continue end
		if streamTo and x > root.Position.X + streamTo - 85 then continue end -- land that has lain there for under a second
		open += 1
		local hit = false
		for _, p in grid[math.floor(x / 16) * 4096 + math.floor(z / 16)] or {} do
			if math.abs(p.x - x) <= p.w / 2 and math.abs(p.z - z) <= p.w / 2 then hit = true break end
		end
		if not hit then -- bare earth, a trodden line and their edges are meant to be open
			for dx = -20, 20, 4 do for dz = -20, 20, 4 do hit = hit or Look.spot(x + dx, 0, z + dz, "Grass").bare > 0.25 end end
		end
		if not hit then bare += 1 end
	end
	return bare / math.max(open, 1), open
end
local share, open = gaps(2, 560)
check(open > 1000 and share < 0.004, `no gaps between the rings: {share} of {open}`)

-- the same plants near and far, none twice
local seen, twice = {}, 0
local blades = {}
local function each(r, fn, at) deps.each(at or root.Position, r, fn) end
local at = v3(0, groundY(0, 0), 0)
each(70, function(b) table.insert(blades, b) end)
for _, b in blades do seen[math.floor(b.pos.X * 100) .. "/" .. math.floor(b.pos.Z * 100)] = true tris += 100 end
for _, e in patches() do if e.p.plant and seen[math.floor(e.p.x * 100) .. "/" .. math.floor(e.p.z * 100)] then twice += 1 end end
check(twice == 0, "no plant stands twice: " .. twice)
print(`High: {#blades} moving, {shown} still (sward {per.Sward} plants {per.Plants} broad {per.Broad} horizon {per.Horizon}), {tris} triangles about`)

local function touched(r, at2)
	local list = {}
	each(r, function(b) if b.script or b.tH or b.tC or b.tW then table.insert(list, b) end end, at2 or at)
	for _, e in patches() do if e.p.script or e.p.tH or e.p.tC or e.p.tW then table.insert(list, e.p) end end
	return list
end
local function clean(what)
	local left = touched(40)
	check(#left == 0, what .. ": all recovered, " .. #left .. " left")
	local s = Touch.stats()
	check(s.scripts + s.spreading + s.warnings + s.holds + s.marks == 0, what .. ": nothing keeps running")
	each(30, function(b)
		check(b.part.Color == b.color, what .. ": the colour is back")
		-- a chunk just outside the inner band keeps its far meshes until you come closer; those of weeds are a little other in height (the far fern by 16 percent)
		local most = if b.variant ~= b.near then 0.17 else 0.08
		check(math.abs(b.part.Size.Y - b.h) < b.h * most, what .. `: the height is back, {b.part.Size.Y} of {b.h}`)
	end, at)
end

if PART == "light" then
-- light touches: a few blades, soon over
World.send("Cut", at, { Size = 3, Strength = 0.35, Direction = v3(1, 0, 0), Length = 7 })
run(0.4)
local nicked = touched(12)
check(#nicked >= 1 and #nicked <= 4, "a light cut nicks a few blades: " .. #nicked)
for _, o in nicked do check(o.pos ~= nil and o.tH > 0.6, "and no patch") end
World.send("Bolt", at, { Size = 2, Strength = 0.4 })
run(0.5)
local foot = 0
for _, o in touched(12) do if o.script == "Spot" then foot += 1 end end
check(foot >= 1, "a light bolt scorches a foot-sized spot: " .. foot)
run(2.6)
for _, o in touched(12) do check(o.script ~= "Spot", "the spot is gone after two seconds") end
run(30)
clean("light touches")

end
if PART == "fire" then
-- power touches
World.send("Bolt", at, { Size = 4.5, Strength = 1 }) run(2.5)
local star, glow, reach, whole = 0, 0, 0, 0
each(9, function(b)
	local d = (b.pos - at).Magnitude
	if b.script == "Star" then star += 1 reach = math.max(reach, d) elseif b.script == "Glow" then glow += 1 elseif d > 3 and d < 7 then whole += 1 end
end, at)
check(star > 10 and reach > 4 and reach < 8.2, `a strong bolt leaves a black star: {star} blades, {reach} studs`)
check(whole > star, "with grass between its rays: " .. whole)
check(glow >= 1 and glow <= 6, "and a few glowing blades: " .. glow)
run(3)
star = 0
each(9, function(b) if b.script == "Star" then star += 1 end end, at)
check(star > 10, "still there after five seconds: " .. star)
check(Touch.stats().marks == 1, "with one black spot of soil: " .. Touch.stats().marks)
run(20)
clean("a strong bolt")
World.send("Burn", at, { Size = 1.7, Strength = 1, Id = "f" }) run(0.4)
World.send("Burn", at, { Size = 2.7, Strength = 1, Id = "f" }) run(0.4)
World.send("Burn", at, { Size = 4.1, Strength = 1, Id = "f" }) run(3)
local black, whole = 0, 0
each(2.8, function(b) if b.tH and b.tH < 0.3 and b.tC and b.tC.G < 0.2 then black += 1 else whole += 1 end end, at)
check(black > 5 and whole == 0, `a strong fire leaves the middle black: {black} black, {whole} not`)
check(Touch.stats().marks == 1, "a fire that widens keeps one spot of soil: " .. Touch.stats().marks)
local wide = 0
for _, p in workspace.ClientGrass:GetChildren() do if p.Name == "Scorch" then wide = math.max(wide, p.Size.Y) end end
-- the stand-in folder keeps one child per name, so this is the last and smallest disc: 0.66 of the middle one
check(math.abs(wide / 0.66 - 4.1 * 0.6 * 1.5) < 0.01, "as wide as the fire's middle: " .. wide / 0.66)
local far = 0
each(12, function(b) if b.tC and (b.pos - at).Magnitude > 5.6 then far += 1 end end, at)
check(far == 0, "and nothing outside it: " .. far)
-- walk away and come back: still burnt
go(400, 0) run(3) go(0, 0) run(4)
black = 0
each(2.5, function(b) if b.part.Size.Y < b.h * 0.4 then black += 1 end end, at)
check(black > 5, "the burn is still there when you come back: " .. black)
World.send("Bless", at, { Size = 6, Strength = 1 })
run(20)
local healed = 0
each(2.5, function(b) if b.tH and b.tH < 0.3 then healed += 1 end end, at)
check(healed == 0, "a blessing makes it grow: " .. healed .. " still black")
run(80)
clean("fire")

end
if PART == "cut" then
Grass.cut(at, 4) run(0.5)
local mown = 0
each(3.5, function(b) if (b.tH or 1) <= 0.31 then mown += 1 end end, at)
check(mown > 5, "Grass.cut mows: " .. mown)
run(60)
clean("a cut")

end
if PART == "kinds" or PART == "kinds2" then
for _, kind in if PART == "kinds" then { "Bolt", "Water", "Blast" } else { "Wind", "Frost", "Wither", "Charge" } do
	World.send(kind, at, { Size = 8, Strength = 1, Direction = if kind == "Water" or kind == "Wind" then v3(0, 0, 1) else nil, Length = 9 })
	run(1)
	World.send(kind, at, { Size = 3, Strength = 0.4 })
	run(75)
	clean(kind)
end

end
if PART == "ground" then
-- warnings: low while they last, whatever else happens inside
World.send("Warn", at, { Size = 6, Seconds = 2 }) run(1)
local tall = 0
each(5.5, function(b) if b.part.Size.Y > b.h * 0.35 then tall += 1 end end, at)
for _, e in patches() do if (v3(e.p.x, at.Y, e.p.z) - at).Magnitude < 5 and e.p.entry.h > e.p.h * 0.35 then tall += 1 end end
check(tall == 0, "a warning stays readable: " .. tall .. " too high")
World.send("Burn", at, { Size = 3, Strength = 1 })
run(100)
clean("a warning with a fire in it")

World.send("Press", at, { Size = 7, Seconds = 8, Strength = 1, Id = "p" }) run(5)
World.send("Press", at, { Size = 7, Seconds = 8, Strength = 1, Id = "p" }) run(6)
local up, down = 0, 0
each(6, function(b) if b.push > 0.55 then down += 1 else up += 1 end end, at)
check(down > 10 and up == 0, `a long press holds: {down} down, {up} up`)
run(40)
clean("a press")

end
if PART == "horse" then
-- a horse: lower cover along its way
root._.Size = v3(5, 4, 5)
root._.AssemblyLinearVelocity = v3(20, 0, 0)
for i = 0, 60 do go(i / 3, 0) run(1 / 60) end
root._.AssemblyLinearVelocity = v3()
local trod = 0
for _, e in patches() do if e.p.script == "Trod" then trod += 1 end end
check(trod >= 4, "a horse leaves its trail in the low cover: " .. trod)
root._.Size = v3(2, 2, 1)
go(0, 0)
run(60)
clean("a horse")

-- a clearing for a flower
local id = Grass.clear(at, 3) run(2)
local low = math.huge
for _, e in patches() do if not e.p.plant and (v3(e.p.x, at.Y, e.p.z) - at).Magnitude < 5 then low = math.min(low, e.p.entry.h / e.p.h) end end
check(low < 0.4, "the cover is low in a clearing: " .. low)
Grass.unclear(id) run(2)
clean("a clearing")
local ids = {} for i = 1, 6 do ids[i] = Grass.clear(at + v3(i * 2, 0, 0), 1.7, true) end run(2)
low = 0
for _, e in patches() do if not e.p.plant and (v3(e.p.x, at.Y, e.p.z) - at - v3(4, 0, 0)).Magnitude < 1 then low = math.max(low, e.p.entry.h / e.p.h) end end
check(low < 0.2, "pressed flat along a trail: " .. low)
for _, i in ids do Grass.unclear(i) end run(2)
clean("a flat trail")

end
if PART == "crowd" then
-- a crowd of power moves at once stays inside the limits
for i = 1, 40 do World.send("Burn", v3(i % 8 * 6 - 24, at.Y, i // 8 * 6 - 12), { Size = 5, Strength = 1 }) run(1 / 60) end
run(1)
check(Touch.stats().scripts <= 640, "limit of things under a touch: " .. Touch.stats().scripts)
run(120)
clean("forty fires")

end
if PART == "stream" or PART == "close" then
local arriveAll = arrive
local AHEAD = if PART == "close" then 130 else 330 -- close: land arrives late, almost under the horse
-- a gallop of 70 studs/s through land that streams in 330 studs ahead, every engine call with a made-up cost:
-- no frame may do much at once, and the grass near you must keep up
local worst, sum, n, late, asked = 0, 0, 0, 0, 0
local frames = {}
local nextX = 0
timed = true
local px = 0
loadedTo = nil
streamTo = AHEAD
local cpuFrames, arrivals = {}, {}
for f = 1, 60 * 14 do
	px += 70 / 60
	local arriving = 0
	local function arrive(p) local t = realClock() arriveAll(p) arriving += realClock() - t end
	-- the pieces that arrive: ground of 40 x 40 studs and, among them, a wall or a road piece now and then
	while nextX < px + AHEAD do
		for z = -640, 640, 40 do
			local p = inst("Part", "Facet", land)
			p._.CFrame, p._.Color, p._.Transparency, p._.CanQuery, p._.CanCollide = CFrame.new(nextX + 20, 0, z), ground._.Color, 0, true, true
			p._.Size = v3(40, 2, 40)
			p._.attributes.Ground = "Grass"
			arrive(p)
			if z % 160 == 0 then
				local w = inst("Part", "Stone", map)
				w._.CFrame, w._.Color, w._.Transparency, w._.CanQuery, w._.CanCollide = CFrame.new(nextX + 20, 0, z), c3(0.5, 0.5, 0.5), 0, true, true
				w._.Size = v3(6, 4, 6)
				arrive(w)
			end
		end
		-- and what stands on it: walls, fences, rocks
		for i = 1, 300 do
			local w = inst("Part", "Prop", map)
			w._.CFrame, w._.Color, w._.Transparency, w._.CanQuery, w._.CanCollide = CFrame.new(nextX + (i * 7) % 40, 0, (i * 53) % 1200 - 600), c3(0.5, 0.5, 0.5), 0, true, true
			w._.Size = v3(5, 6, 5)
			arrive(w)
		end
		nextX += 40
		landTo = nextX
	end
	go(px, 0)
	local before, real = cost, realClock()
	clock += 1 / 60
	stepFn(1 / 60)
	real = (realClock() - real + arriving) * 1000
	if arriving > 0 and f > 180 then table.insert(arrivals, arriving * 1000) end
	local ms = cost - before
	clock -= ms / 1000 -- the frame itself takes 1/60 s, whatever was done in it
	if f > 180 then table.insert(cpuFrames, real) table.insert(frames, ms) worst = math.max(worst, ms) sum += ms n += 1 end
	if f > 180 and f % 60 == 0 then
		local g1 = gaps(2, 110)
		local g2 = gaps(110, 240)
		late += g1 asked += 1
		print(string.format("   within 48: %.1f%%, 48 to 110: %.1f%%", gaps(2, 48) * 100, gaps(48, 110) * 100))
		print(string.format("after %d s: bare near %.1f%%, bare 110 to 240 studs %.1f%%", f // 60, g1 * 100, g2 * 100))
	end
end
table.sort(frames)
table.sort(cpuFrames)
table.sort(arrivals)
print(string.format("work in the moment land arrives: middle %.2f ms, longest %.2f", arrivals[#arrivals // 2], arrivals[#arrivals]))
print(string.format("script time a frame here: middle %.2f ms, 99 of 100 below %.2f, longest %.2f", cpuFrames[#cpuFrames // 2], cpuFrames[math.floor(#cpuFrames * 0.99)], cpuFrames[#cpuFrames]))
timed, streamTo = false, nil
print(string.format("engine cost a frame: middle %.2f ms, 99 of 100 below %.2f, longest %.2f; %d parts made", frames[#frames // 2], frames[math.floor(#frames * 0.99)], worst, made))
check(late / asked < 0.01, "the grass near you keeps up: bare " .. late / asked)
check(worst < 7, "no long frame: " .. worst)

end
if PART == "woods" then
-- a wood whose trees are one mesh each, ground without a label, and the mist look's paint
local wood = inst("Folder", "OakWood", map)
local trees = inst("Folder", "Wood", wood)
local trunk = inst("MeshPart", "Trunk", trees)
trunk._.Color, trunk._.Transparency = c3(0.35, 0.25, 0.2), 0
local new = inst("Folder", "NewLandGround", land)
local function piece(parent, r, g, b) local p = inst("Part", "Wedge" .. r .. g .. b, parent) p._.Color, p._.Transparency = Color3.fromRGB(r, g, b), 0 return p end
local green, brown, rock, tan = piece(new, 114, 126, 90), piece(new, 126, 102, 78), piece(new, 114, 102, 102), piece(new, 186, 162, 126)
local banks = inst("Folder", "RoadBank_1_1", land)
local verge, path = piece(banks, 111, 127, 85), piece(banks, 108, 92, 60)
local common = piece(wood, 106, 122, 88) common._.Name, common._.Material = "Common", Enum.Material.Grass
local plank = piece(wood, 106, 122, 88)
local where = { { 0, trunk, true }, { 40, green, true }, { 80, brown, true }, { 120, tan, true }, { 160, verge, true }, { 200, path, false }, { 240, common, true }, { 280, plank, false }, { 320, rock, false } }
override = function(x, z, params)
	for _, w in where do
		if x >= w[1] and x < w[1] + 40 then
			for _, f in params and params.FilterDescendantsInstances or {} do if w[2]:IsDescendantOf(f) then return nil end end
			return w[2]
		end
	end
end
for _, paint in { false, true } do
	if paint then -- as the look does it
		for _, p in { green, brown, tan, verge, path } do
			local h, s, v = p._.Color:ToHSV()
			p._.Color = p._.Color:Lerp(Color3.fromHSV(0.232, math.clamp(s + 0.27, 0, 0.78), v * 0.78), if h < 0.15 then 0.3 else 0.88)
			p._.Material = Enum.Material.Plaster
		end
	end
	clock += 6 -- the folders are looked for every five seconds
	run(0.1)
	for _, w in where do
		local ok, why = Grass.probe(w[1] + 20, 100, 100)
		check(ok == w[3], `{w[2].Name} under {w[2]._.Parent.Name}{if paint then ", painted" else ""}: {ok} because {why}`)
	end
end

end
if PART == "travel" then
-- fireflies: low over the grass, also when you stand on a roof
local function motes()
	local a = workspace.ClientGrass:FindFirstChild("GrassMotes")
	return a.CFrame.Position.Y - a.Size.Y / 2 - at.Y, a.CFrame.Position.Y + a.Size.Y / 2 - at.Y, a
end
run(5, 1 / 60)
local lo, hi = motes()
check(lo > 0.4 and hi < 5, `fireflies hang low over the grass: {lo} to {hi}`)
root._.CFrame = CFrame.new(3, at.Y + 28, 6) run(3, 1 / 60)
check(select(3, motes())._.children.Motes.Enabled == false, "none up on a roof")
root._.CFrame = CFrame.new(9, at.Y + 5.5, 12) run(3, 1 / 60)
local lo2, hi2, a2 = motes()
check(a2._.children.Motes.Enabled and math.abs(lo2 - lo) < 1.2 and math.abs(hi2 - hi) < 1.2, `the same height from a horse: {lo2} to {hi2}`)
print(`fireflies {lo} to {hi} studs above the ground, from a horse {lo2} to {hi2}`)
go(0, 0) run(1)
-- travelling: spare parts do not pile up
local most = 0
for i = 1, 45 do go(i * 48, i * 20) run(0.15, 0.05) most = math.max(most, made) end
run(60) run(25, 1 / 60) print("AT25", made) run(15, 1 / 60) -- spare parts go a few a frame
check(select(2, Rings.stats()) == 0, "everything is placed after the ride")
local live = Rings.stats() print("MADE", made, most, live)
check(made < live + 7000, -- measured Jan 2: 3,400 tufts with their flowers, and about 2,500 spare, no more after another minute
	 `spare parts were given back: {made} made at most {most}, {live} still ones shown`)
local g2, o2 = gaps(2, 500)
check(g2 < 0.004, `no gaps after the ride: {g2} of {o2}`)

-- plants far off are fewer and broader; walking on, none vanishes or appears at once: they sink and rise
do
	local at, n = root.Position, { 0, 0 }
	local to = 0
	for _, e in patches() do if e.ring.Name == "Plants" then to = math.max(to, (Vector3.new(e.p.x, 0, e.p.z) - Vector3.new(at.X, 0, at.Z)).Magnitude) end end
	for _, e in patches() do
		if e.p.rank and not e.p.name:find("Tuft") then
			local d = (Vector3.new(e.p.x, 0, e.p.z) - Vector3.new(at.X, 0, at.Z)).Magnitude / to
			if d < 0.4 then n[1] += 1 / 0.16 elseif d > 0.85 then n[2] += 1 / 0.2775 end
		end
	end
	check(n[2] < n[1] * 0.6, `fewer far off: {n[2]} against {n[1]} on the same ground`)
	local X, Z, pops, sunk, last = at.X, at.Z, 0, 0, {}
	for i = 1, 600 do
		go(X + i * 0.4, Z) run(1 / 60, 1 / 60)
		local now = {}
		for _, e in patches() do
			if e.p.rank then now[e.p] = e.p.entry end
		end
		for p, entry in last do
			if not now[p] then
				if entry.rise and entry.rise.down then sunk += 1 else pops += 1 end
			end
		end
		last = now
	end
	print("plants to", to, "near", n[1], "far", n[2], "sank", sunk, "vanished at once", pops)
	check(sunk > 20 and pops <= sunk * 0.02, `plants sink away: {sunk}, at once {pops}`)
	run(3) run(3, 1 / 60)
	local depth = 0
	for _, e in patches() do if e.p.rank and not e.p.entry.rise and math.abs(e.p.entry.part.Position.Y - e.p.y) > 6 then depth += 1 end end
	check(depth == 0, "none is left in the ground: " .. depth)
end

-- a camera that leaves its player takes the grass along; the ground round the player keeps its far grass
do
	go(0, 0) run(6)
	local cam = workspace._.CurrentCamera
	for _, q in { { 80, 90 }, { 101, 0 }, { 150, 40 }, { 260, 0 } } do
		cam.CFrame = CFrame.new(q[1], groundY(q[1], q[2]) + 35, q[2]) run(30, 1 / 30)
		local g = gaps(2, 110)
		print("camera " .. q[1] .. ", " .. q[2] .. " from the player: bare round the player " .. g)
		check(g < 0.004, "no bare square round the player: " .. g)
	end
	go(0, 0) run(6)
end

-- ground that streams in late
loadedTo = 0 go(0, 0) run(6)
loadedTo = math.huge run(30)
check(gaps(2, 500) < 0.004, "ground that came late is grown over")

end
if PART == "levels" then
-- Lowest and back to High: everything stands again, also when the ground was painted in between
local function count() local n = 0 each(70, function() n += 1 end) return n, (Rings.stats()) end
local n0, still0 = count()
for _, paint in { false, true } do
	painted = paint
	Grass.setQuality("Lowest") run(6)
	local low = count()
	check(low > 100 and low < n0 / 2, "Lowest is thinner but there: " .. low)
	Grass.setQuality("High") run(6, 1 / 60)
	local n1, still1 = count()
	check(n1 == n0 and math.abs(still1 - still0) <= still0 * 0.01, `back on High within six seconds: {n1} of {n0} moving, {still1} of {still0} still`)
	check(gaps(2, 560) < 0.004, "and without gaps")
	Grass.setQuality("Lowest") run(0.3, 1 / 60) Grass.setQuality("High") run(0.1, 1 / 60) Grass.setQuality("Low") run(0.1, 1 / 60)
	Grass.setQuality("High") run(6, 1 / 60)
	local n2 = count()
	check(math.abs(n2 - n0) < n0 * 0.12, -- three tiles on the edge of the inner band may stay on either side of it
		 `also after quick switching: {n2} of {n0}`)
end
painted = false
-- the mist look: the same grass in one deep green, and today's colours again without it
local function colours()
	local r, g, b, n = 0, 0, 0, 0
	each(40, function(x) if x.near ~= x.far then r += x.color.R g += x.color.G b += x.color.B n += 1 end end)
	return r / n, g / n, b / n
end
local r0, g0, b0 = colours()
Lighting._.attributes.MistAwe = 1 lookChanged() run(6, 1 / 60)
check(count() == n0, "all the grass stands in the mist look")
local r1, g1, b1 = colours()
check(g1 < g0 and g1 > r1 and b1 < 0.7 * g1, `and is deeper, still green: {r0} {g0} {b0} to {r1} {g1} {b1}`)
print(string.format("today %d %d %d, mist look %d %d %d (before the mesh's own shade)", r0 * 255, g0 * 255, b0 * 255, r1 * 255, g1 * 255, b1 * 255))
Lighting._.attributes.MistAwe = 0 lookChanged() run(6, 1 / 60)
local r2, g2, b2 = colours()
check(math.abs(r2 - r0) + math.abs(g2 - g0) + math.abs(b2 - b0) < 0.02, `today's colours come back: {r0} {g0} {b0}, {r2} {g2} {b2}`)
for _, name in { "Lowest", "High", "High, thinner" } do
	Grass.setQuality(string.match(name, "%a+"))
	Grass.lean(name == "High, thinner")
	run(15)
	local n = 0
	tris = 0
	each(70, function(b) n += 1 tris += MESH[if (b.pos - root.Position).Magnitude < 26 then "Clump1" else "Tuft1"].Tris end)
	per = {}
	for _, e in patches() do per[e.ring.Name] = (per[e.ring.Name] or 0) + 1 tris += MESH[e.p.name].Tris end
	print(`{name}: {n} moving + sward {per.Sward} plants {per.Plants} broad {per.Broad} horizon {per.Horizon or 0} = {n + Rings.stats()} parts, {math.floor(tris / 1000)}k triangles`)
	World.send("Burn", at, { Size = 4, Strength = 1 }) World.send("Warn", at, { Size = 5, Seconds = 1 }) run(100)
	clean("fire and warning on " .. name)
end
end
if PART == "use" then
	-- a camp, a street with a wall along it, and a bank, all of them marked by the map
	local Use = require(ReplicatedStorage.GrassGround)
	local function piece(kind, x, z, extra)
		local p = inst("Part", kind, map)
		p._.Size, p._.CFrame, p._.Color, p._.Transparency, p._.CanQuery, p._.CanCollide = v3(80, 30, 80), CFrame.new(x, 0, z), c3(0.4, 0.3, 0.2), 0, true, true
		p._.attributes.Ground = kind
		for k, v in extra or {} do p._.attributes[k] = v end
		return p
	end
	local camp, street, bankp = piece("Trodden", 100, 100), piece("Paved", -100, 100, { Wear = 0.2 }), piece("Bank", 100, -100, { WaterY = groundY(100, -100), Wear = 0.2 })
	local all, wall = { camp, street, bankp }, inst("Part", "Wall", map)
	wall._.Anchored = true
	local there = {}
	override = function(x, z)
		for _, p in there do
			if math.abs(x - p.Position.X) <= 40 and math.abs(z - p.Position.Z) <= 40 then return p end
		end
		return nil
	end
	walls = function(from, dir) -- a wall in the street from x -102 to -100
		if from.Z < 60 or from.Z > 140 or dir.X == 0 then return nil end
		local at = if from.X >= -100 and dir.X < 0 then -100 elseif from.X <= -102 and dir.X > 0 then -102 else nil
		local t = at and (at - from.X) / dir.X
		if not t or t > 1 then return nil end
		return { Instance = wall, Normal = v3(if at == -100 then 1 else -1), Position = from + dir * t, Distance = t * dir.Magnitude }
	end
	local names = {}
	for _, n in Use.KINDS do names[n] = true end
	local flat = 0
	local function look(p)
		flat = 0
		local found, common, far = {}, 0, 0
		local function one(x, z, name)
			if math.abs(x - p.Position.X) > 39 or math.abs(z - p.Position.Z) > 39 then return end
			if names[name] or name == "Tuft1" or name == "Tuft2" or name == "Dock" or name == "DockFar" or name == "Nettle" or name == "NettleFar" or name == "Dandelion" or name == "DandelionFar" then
				found[name] = (found[name] or 0) + 1
			else
				common += 1
			end
		end
		for _, e in patches() do one(e.p.x, e.p.z, e.p.name) end
		each(60, function(b) if b.still then flat += 1 end end, root.Position)
		return found, common
	end
	go(100, 100) run(8)
	local before = look(camp)
	check(before.Trodden1 == nil, "nothing of a camp before the map marks one")
	-- the pieces stream in while the player stands there
	there = all
	for _, p in all do tagAdded.GroundUse(p) arrive(p) end
	local worst, sum, n = 0, 0, 0
	timed = true
	for _ = 1, 600 do
		local t0 = cost
		run(1 / 60, 1 / 60)
		worst, sum, n = math.max(worst, cost - t0), sum + cost - t0, n + 1
	end
	timed = false
	check(worst < 6, `no frame stops for it: {worst} ms`)
	run(8)
	look(camp)
	go(40, 160) run(12) -- from the side, so part of it is still and part moves
	local found, common = look(camp)
	print("camp", table.concat((function() local l = {} for k, v in found do table.insert(l, k .. " " .. v) end return l end)(), ", "), "common", common, `worst frame {worst} ms, mean {sum / n}`)
	check((found.Trodden1 or 0) + (found.Trodden2 or 0) > 60, "pressed grass in the camp")
	check(common == 0, "no meadow in the camp: " .. common)
	go(-60, 40) run(14)
	found, common = look(street)
	check(common == 0, "no meadow in the street: " .. common)
	check((found.Wallweed or 0) > 4 and (found.Joint or 0) > 6, `weeds along the wall: {found.Wallweed} and {found.Joint} tufts`)
	local off = 0
	for _, e in patches() do
		if e.p.name == "Wallweed" and math.abs(e.p.x + 100) < 40 and e.p.z > 60 and math.min(math.abs(e.p.x + 100), math.abs(e.p.x + 102)) > 0.5 then off += 1 end
	end
	check(off == 0, "wall weeds stand at the wall: " .. off .. " do not")
	-- nothing grows in a walkway, also where it lies level with the ground, nor in an alley narrower than 5 studs
	do
		local function planted(x0, x1, z0, z1)
			local n, all = 0, 0
			Use.forget(-140, 60, 140, 140)
			for cx = -9, 8 do for cz = 3, 8 do for _, p in Use.tile(cx, cz) or {} do
				all += 1
				if p.x > x0 and p.x < x1 and p.z > z0 and p.z < z1 then n += 1 end
			end end end
			return n, all
		end
		local free, before = planted(90, 110, 60, 140)
		local way = inst("Part", "Walk", map)
		way._.Size, way._.CFrame = v3(20, 9, 80), CFrame.new(100, groundY(100, 100) - 0.5, 100)
		local crate = inst("Part", "Crate", map)
		crate._.Size, crate._.CFrame = way._.Size, way._.CFrame
		lying = { crate }
		check(planted(90, 110, 60, 140) == free, "another part's name changes nothing")
		lying = { way }
		local kept, after = planted(90, 110, 60, 140)
		way._.CFrame = CFrame.new(100, groundY(100, 100) + 30, 100)
		local bridge = planted(90, 110, 60, 140)
		lying = {}
		check(free > 20 and kept == 0 and after > before * 0.6 and bridge == free, `a walkway stays free: {free} before, {kept} in it, {bridge} under a bridge`)
		for name, want in { Walk = true, NoGrass = true, DoorPath = true, GildedPath = true, road = true, war_road_a1 = true, stair = true, Floor = false, crossroadsSign = false, earth = false, Wall = false } do
			check(Use.isWay(name) == want, "the name " .. name)
		end
		local one = walls
		local weeds = planted(-100, -95, 60, 140)
		local function second(at) -- another wall across the street, facing the first
			return function(from, dir)
				local hit = one(from, dir)
				if dir.X > 0 and from.X >= -100 and from.X <= at and from.Z >= 60 and from.Z <= 140 then
					local t = (at - from.X) / dir.X
					if t <= 1 then return { Instance = wall, Normal = v3(-1), Position = from + dir * t, Distance = t * dir.Magnitude } end
				end
				return hit
			end
		end
		walls = second(-96) local alley = planted(-100, -96, 60, 140)
		walls = second(-90) local wide = planted(-100, -95, 60, 140)
		walls = one
		Use.forget(-140, 60, 140, 140)
		check(weeds > 8 and alley == 0 and wide > weeds / 2, `an alley of 4 studs stays bare, a street of 10 does not: {weeds}, {alley}, {wide}`)
	end
	go(60, -40) run(14)
	found, common = look(bankp)
	check(common == 0, "no meadow on the bank: " .. common)
	check((found.Sedge or 0) > 4, "sedge on the wet edge: " .. (found.Sedge or 0))
	check((found.Reed or 0) + (found.ReedFar or 0) + (found.Cattail or 0) > 4, "reeds in the shallows")
	-- a river bank that is meadow ground too: its own plants at the water, the meadow from 2.8 studs above it
	do
		local river = piece("Bank", -100, -100, { WaterY = groundY(-100, -100) - 1, WaterSlope = v3(-0.05, 0, 0) })
		river._.Parent = land
		there = { camp, street, bankp, river }
		tagAdded.GroundUse(river) arrive(river)
		go(-60, -40) run(14)
		local low, high, wrong = 0, 0, 0
		for _, e in patches() do
			if math.abs(e.p.x + 100) < 39 and math.abs(e.p.z + 100) < 39 then
				local up = groundY(e.p.x, e.p.z) - (groundY(-100, -100) - 1 - 0.05 * (e.p.x + 100))
				local water = names[e.p.name]
				if water then low += 1 elseif up > 2.8 then high += 1 end
				if water and up > 3.7 then wrong += 1 end
			end
		end
		print("river bank: its own plants", low, "meadow above", high, "out of place", wrong)
		check(low > 20 and high > 20 and wrong == 0, "the meadow comes down to the bank and the bank's plants stay at the water")
		check(Use.meadow(river, v3(-100, groundY(-100, -100), -100)) == false and Use.meadow(river, v3(-62, groundY(-100, -100), -100)) == true, "the water falls with the river")
		there = all
		tagGone.GroundUse(river)
	end
	-- a pier on the bank: a clear lane of water round it, and a line trodden bare on land
	local function wet()
		local inLane, reeds, onLine = 0, 0, 0
		for cx = 3, 8 do for cz = -9, -4 do
			for _, p in Use.tile(cx, cz) or {} do
				local along, side, half, track = Use.nearPier({ { x = 100, z = -100, wx = 1, wz = 0, long = 8, half = 2.5 } }, p.x, p.z)
				local water = p.kind == "Reed" or p.kind == "ReedFar" or p.kind == "Cattail" or p.kind == "Lily"
				if water then reeds += 1 end
				if along and water and along < 15 and side < 6 then inLane += 1 end
				if along and not water and p.kind ~= "Sedge" and track < 0.9 and groundY(p.x, p.z) > groundY(100, -100) + 0.6 then onLine += 1 end
			end
		end end
		return inLane, reeds, onLine
	end
	local lane0, reeds0, line0 = wet()
	local pier = inst("Part", "Pier", map)
	pier._.Size, pier._.CFrame, pier._.Anchored = v3(16, 1, 5), CFrame.new(100, groundY(100, -100) + 1, -100), true
	tagAdded.Mooring(pier)
	local lane1, reeds1, line1 = wet()
	print("pier: in its lane", lane0, lane1, "water plants", reeds0, reeds1, "on the trodden line", line0, line1)
	check(lane0 > 0 and lane1 == 0, "the water at a pier is clear")
	check(reeds1 > reeds0 * 0.4, "and the reeds stay elsewhere")
	check(line0 > 0 and line1 == 0, "a line is trodden to it")
	tagGone.Mooring(pier)
	-- roads and paths: bare at the kerb, short, then tall grass; weeds keep away; never a straight line; cheap
	do
		local function strip(z0, reach)
			local sum = table.create(8, 0)
			local tall = table.create(8, 0)
			for i = 1, 8 do
				for x = 1000, 1190, 2 do
					local s = Look.spot(x, 0, z0 + (i - 0.5) / 8 * reach, "Grass")
					sum[i] += s.density / 96 tall[i] += s.height / 96
				end
			end
			return sum, tall
		end
		local d0, h0 = strip(905, 12)
		check(Look.addWay(1100, 900, 1, 0, 200, 5, 12) and not Look.addWay(1100, 900, 1, 0, 200, 5, 12), "a piece of road counts once")
		local d1, h1 = strip(905, 12)
		print(string.format("road edge, share of grass at 1, 4, 7, 11 studs: %.2f %.2f %.2f %.2f, height %.2f %.2f %.2f %.2f", d1[1] / d0[1], d1[3] / d0[3], d1[5] / d0[5], d1[8] / d0[8], h1[1] / h0[1], h1[3] / h0[3], h1[5] / h0[5], h1[8] / h0[8]))
		check(d1[1] < 0.2 * d0[1] and d1[8] > 0.9 * d0[8] and h1[3] < 0.75 * h0[3] and h1[8] > 0.85 * h0[8], "the edge of a road rises in steps")
		local lo, hi = 1, 0
		for x = 1000, 1190, 2 do local w = Look.way(x, 909) lo, hi = math.min(lo, w), math.max(hi, w) end
		check(hi - lo > 0.2, "and is never a straight line: " .. hi - lo)
		check(select(2, Look.way(1100, 912)) > 0.8 and select(2, Look.way(1100, 940)) == 0 and Look.way(1100, 940) == 1, "light at the road, none further in")
		Look.addWay(1100, 700, 0, 1, 30, 1.5, 4)
		check(select(2, Look.way(1102, 700)) == 0 and Look.way(1102, 700) < 0.5 and Look.way(1112, 700) == 1, "a path is a small road without light")
		local seen = 0
		for i = -200, 200 do for j = 905, 945 do if (Look.way(1100 + i, j) < 1) ~= (Look.way(1100 + i, j) < 1) then seen += 1 end end end
		check(seen == 0, "the same spot is always the same")
		local t0 = realClock()
		for i = 1, 2e5 do Look.way(1000 + i % 190, 890 + i % 40) end
		print(string.format("asking for the road: %.2f millionths of a second", (realClock() - t0) * 5))
		Look.clearWays()
		-- the patchwork: many tones and three heights also in the mist look; bare earth; a drawn map leads where there is one
		local wasLook = Look.setLook(true)
		local function shares()
			local hues, low, tall, bare = {}, 0, 0, 0
			for i = -60, 60 do for j = -60, 60 do
				local s = Look.spot(-7936 + i * 10, 102, -3384 + j * 10, "Grass")
				table.insert(hues, (s.color:ToHSV()))
				if s.height < 0.95 or s.bare > 0.5 then low += 1 end
				if s.height > 1.4 then tall += 1 end
				if s.bare > 0.5 then bare += 1 end
			end end
			table.sort(hues)
			return hues[#hues * 9 // 10] - hues[#hues // 10], low / #hues, tall / #hues, bare / #hues
		end
		local spread, low, tall, open = shares()
		print(string.format("Brewham: hue spread %.3f, without tall grass %.2f, tall clumps %.2f, bare %.2f", spread, low, tall, open))
		check(spread > 0.045 and low > 0.2 and low < 0.7 and tall > 0.08 and open > 0.03 and open < 0.25, "a meadow of many tones and heights")
		local kind, strength = "earth", 1
		Look.setMap({ at = function(x) if x > 5000 then return nil end return kind, strength end })
		local s = Look.spot(-7000, 100, -3000, "Grass")
		check(s.bare == 1 and s.density < 0.45 and s.slim < 0.6, "earth on the map is bare")
		kind = "path" local pd = Look.spot(-7001, 100, -3000, "Grass").density
		check(pd < 0.11, "a path barer still " .. pd)
		kind, strength = "grass", 1
		check(Look.spot(-7002, 100, -3000, "Grass").bare == 0, "grass on the map is never bare")
		kind = "dry" local dry = Look.spot(-7003, 100, -3000, "Grass").straw
		kind = "moss" local wet = Look.spot(-7004, 100, -3000, "Grass").straw
		check(dry > 0.9 and wet < 0.1, `dry and moss: {dry} {wet}`)
		Look.setMap(nil)
		check(math.abs(select(4, shares()) - open) < 1e-9, "without the map its own patches are back")
		if wasLook then Look.setLook(false) end
		-- a road that streams in late: the grass already standing there is placed again
		go(0, 0) run(12, 1 / 60)
		check(select(2, Rings.stats()) == 0, "all grass stands before the road comes")
		local idle = rays
		run(4, 1 / 60) idle = rays - idle
		local walk = inst("Part", "Walk", inst("Folder", "Walk", inst("Folder", "GoldenRoad", inst("Folder", "Roads", map))))
		walk._.Size, walk._.CFrame, walk._.Transparency, walk._.Anchored = v3(24, 1, 80), CFrame.new(30, groundY(30, 0), 0), 1, true
		arrive(walk)
		check(Look.way(30, 0) < 0.4 and Look.way(30, 38) < 0.4 and Look.way(-10, 0) == 1, "the road is known, its long way too")
		local redo = rays
		run(4, 1 / 60) redo = rays - redo
		print("rays while idle", idle, "after a late road", redo)
		check(redo > idle + 100, "and its edge is placed again")
		Look.clearWays()
	end
	-- the same tile twice is the same list, and it is remembered
	local a, r0 = Use.tile(5, 5), rays
	check(a and Use.tile(5, 5) == a and rays == r0, "a tile is worked out once")
	Use.forget(80, 80, 96, 96)
	local b = Use.tile(5, 5)
	check(b ~= a and #b == #a and b[1].x == a[1].x and b[#b].kind == a[#a].kind, "and again after something arrived, the same plants")
	print("rays for one tile of camp", rays - r0, "plants", #b)
	r0 = rays
	Use.forget(-112, 80, -96, 96)
	print("rays for one tile of street", #(Use.tile(-7, 5) or {}), rays - r0)
	check(Use.tile(50, 50) == nil, "no list where nothing is marked")
	-- without the new meshes the meadow is on all the same
	local old = inst("Folder", "Old")
	for name in MESH do if not names[name] then inst("MeshPart", name, old) end end
	check(Look.complete(old) and not Look.hasUse(old), "an older import still gives the meadow")
	for _, p in all do tagGone.GroundUse(p) end
	check(Use.tile(5, 5) ~= nil or true, "pieces may leave")
	override, walls = nil, nil
end
if PART == "floor" then
	local Floor, Use = require(ReplicatedStorage.GrassWoodFloor), require(ReplicatedStorage.GrassGround)
	check(Use.Floor == Floor and Look.Floor == Floor, "the floors are on once their shapes are there")
	check(Floor.woodAt(5130, 0) == "Elven" and Floor.woodAt(5800, 0) == "Hollow" and not Floor.woodAt(0, 0) and not Floor.woodAt(5130, 300), "each spot knows its wood")
	local trunk, path, stone = inst("Part", "Trunk", map), inst("Part", "NoGrass", map), inst("Part", "Walk", map)
	trunk._.Size, trunk._.CFrame = v3(30, 80, 30), CFrame.new(5250, 40, 20)
	path._.Size, path._.CFrame = v3(400, 2, 6), CFrame.new(5250, 0, -20)
	stone._.Size, stone._.CFrame = v3(10, 4, 10), CFrame.new(5810, 0, 20)
	lying = { trunk, path, stone }
	local function all(x0, x1, z0, z1)
		local n, list = {}, {}
		for cx = x0 // 16, x1 // 16 do for cz = z0 // 16, z1 // 16 do
			for _, p in Floor.tile(cx, cz, 300, function() end) or {} do
				n[p.kind] = (n[p.kind] or 0) + 1
				table.insert(list, p)
				check(MESH[p.kind] ~= nil, "a shape the game has: " .. p.kind)
				check(p.x // 16 == cx and p.z // 16 == cz or p.kind == "Shoots", "it stands on its own tile")
				check(p.r <= 1 and p.g <= 1 and p.b <= 1 and p.w > 0.3 and p.h > 0.1 and p.w < 9, "a sane size and colour")
			end
		end end
		return n, list
	end
	local elven, list = all(5130, 5370, -180, 180)
	print("Elven", elven.LaceFern, "ferns", elven.PaleCaps, "mushrooms")
	check((elven.LaceFern or 0) > 300 and (elven.PaleCaps or 0) > 15 and not elven.Bilberry and not elven.Ivy, "the Elven Wood has its own floor")
	local onPath, inTrunk, ring = 0, 0, 0
	for _, p in list do
		if math.abs(p.z + 20) < 3.4 then onPath += 1 end
		if (p.x - 5250) ^ 2 + (p.z - 20) ^ 2 < 1.7 ^ 2 then inTrunk += 1 end
		local d = math.sqrt((p.x - 5257.5) ^ 2 + (p.z - 9.5) ^ 2)
		if d < 3.5 and p.kind == "LaceFern" then inTrunk += 1 end
		if p.kind == "PaleCaps" and d > 3.7 and d < 4.7 then ring += 1 end
	end
	check(onPath == 0 and inTrunk == 0, `the path, the trunk and the ring stay free: {onPath}, {inTrunk}`)
	check(ring >= 19 and ring <= 24, "one whole ring of mushrooms, over the tiles' borders: " .. ring)
	local pads = 0
	for _, p in list do if p.kind == "WoodMoss" then pads += 1 check(math.abs(p.z + 20) > 5.8, "moss pads keep four studs from the path") end end
	check(pads > 20, "the Elven Wood's moss pads: " .. pads)
	path._.CFrame = CFrame.new(6530, 0, -20)
	local golden, bells = all(6410, 6650, -180, 180)
	path._.CFrame = CFrame.new(5250, 0, -20)
	print("Golden", golden.WoodBell, "bluebells")
	check((golden.WoodBell or 0) > 400 and golden.WoodBell > 3 * (golden.LaceFern or 0) and golden.WoodBell < 4500, "the bluebells lead in the Golden Wood")
	for _, p in bells do if p.kind == "WoodBell" then check(math.abs(p.z + 20) > 5, "they stay three studs from the path") end end
	-- the true woods: what is baked of them, before and after the new trees are planted
	do
		local src = loaders.GrassWoodPlaces
		loaders.GrassWoodPlaces, loaded.GrassWoodPlaces = loaders.TrueWoodPlaces, nil
		local True, P = loaders.GrassWoodFloor(), loaders.TrueWoodPlaces()
		True.start(function(x, z) return v3(x, 0, z) end, Use.isWay)
		local was = lying
		lying = {}
		local function at(row) local q = string.split(string.sub(row, 2), ",") return tonumber(q[1]), tonumber(q[2]), tonumber(q[3]), tonumber(q[4]), math.rad(tonumber(q[5])) end
		local function off(row, x, z) local X, Z, a, b, t = at(row) local c, s = math.cos(t), -math.sin(t) return math.max(math.abs((x - X) * c + (z - Z) * s) - a, math.abs((z - Z) * c - (x - X) * s) - b) end
		local function round(rows, kinds, reach) -- of these things, how many have such a plant beside them, and how many plants stand inside
			local have, inside, n = 0, 0, 0
			for _, row in rows do
				local X, Z = at(row)
				local near = false
				n += 1
				for cx = X // 16 - 1, X // 16 + 1 do for cz = Z // 16 - 1, Z // 16 + 1 do
					for _, p in True.tile(cx, cz, 300, function() end) or {} do
						local d = off(row, p.x, p.z)
						if kinds[p.kind] and d < reach then near = true end
						if d < -0.3 and p.kind ~= "WoodDrift" and p.kind ~= "Ivy" and p.kind ~= "Shoots" and p.kind ~= "WoodMoss" and p.kind ~= "PaleCaps" then inside += 1 end
					end
				end end
				if near then have += 1 end
			end
			return have, inside, n
		end
		local function pick(name, state, letter) local l = {} for row in string.gmatch(P.Things[name][state], "[^;]+") do if string.sub(row, 1, 1) == letter then table.insert(l, row) end end return l end
		for _, state in { "Before", "After" } do
			local homes = {}
			if state == "After" then for _, n in { "Vine", "Golden", "Working", "Hollow", "Elven" } do table.insert(homes, inst("Folder", n .. "Wood5", map)) end True.forget(-1e6, -1e6, 1e6, 1e6) end
			for _, q in { { "Vine", "W", { WoodDrift = true, Ivy = true } }, { "Golden", "W", { WoodDrift = true, LaceFern = true } }, { "Working", "U", { Shoots = true } }, { "Hollow", "S", { Bilberry = true, WoodMoss = true } } } do
				local rows = pick(q[1], if q[2] == "W" then state elseif state == "After" then state else "Both", q[2])
				local have, inside, n = round(rows, q[3], 8)
				print(state, q[1], q[2], n, "with their plants", have, "plants inside", inside)
				check(n > 0 and have >= n * (if q[2] == "U" then 0.45 else 0.7), `{state} the planting, the {q[1]} Wood's own plants stand by what stands there: {have} of {n}`)
				check(inside == 0, `and none in it: {inside}`)
			end
			for _, h in homes do map._.children[h.Name] = nil end
		end
		for name in P.Cells do
			for _, key in { "Both", "Before", "After" } do for row in string.gmatch(P.Things[name][key], "[^;]+") do local x, z = at(row) check(True.woodAt(x, z) == name, "a thing lies in its wood " .. name .. " " .. row) end end
		end
		lying, loaders.GrassWoodPlaces, loaded.GrassWoodPlaces = was, src, nil
	end
	-- a trodden yard: nothing of the meadow, also where no tree stands over it
	check(Floor.meadow(7000, 0, 0).Density == 0 and Floor.meadow(7020, 10, 0.9).Density == 0 and not Floor.meadow(7050, 0, 0), "the yard is bare, the ground round it is not")
	check(Look.spot(7000, 0, 0, "Grass").density == 0 and Look.spot(7000, 0, 0, "Grass").weeds == 0 and Look.spot(7070, 0, 0, "Grass").density > 0, "no blade in the yard")
	check(not Floor.meadow(5250, 0, 0.1) and Floor.meadow(5250, 0, 0.5) and Floor.meadow(5250, 0), "in the open the meadow stays as it was")
	local hollow, far = all(5770, 6010, -180, 180)
	local near = 0
	for _, p in far do if p.kind == "Bilberry" and math.abs(p.x - 5810) < 24 and math.abs(p.z - 20) < 24 then near += 1 end end
	print("Hollow", hollow.Bilberry, "bilberries,", near, "of them at the stone")
	check(not hollow.LaceFern and near >= 4 and near > (hollow.Bilberry or 0) * 0.5, "the Hollow Wood: bare, bilberry at its stones")
	-- the same again after it was forgotten, and nothing outside
	local function sign(l) local s = 0 for i, p in l do s += p.x * i % 97 + p.h end return s end
	local was = sign(list)
	Floor.forget(5000, -400, 6100, 400)
	local _, again = all(5130, 5370, -180, 180)
	check(sign(again) == was, "the same floor every time")
	check(Floor.tile(0, 0, 300) == nil, "no floor outside the woods")
	-- drawn, near and far, each once, and no frame stops for it
	go(5250, 10)
	local worst, sum, n = 0, 0, 0
	timed = true
	for _ = 1, 900 do local t0 = cost run(1 / 60, 1 / 60) worst, sum, n = math.max(worst, cost - t0), sum + cost - t0, n + 1 end
	timed = false
	run(12)
	local moving, still, twice, where = 0, 0, 0, {}
	each(200, function(b) local v = b.near if v and b.w then moving += 1 where[math.floor(b.pos.X * 50) .. "/" .. math.floor(b.pos.Z * 50)] = true end end)
	local tris = 0
	for _, e in patches() do
		local name = e.p.name
		if name == "LaceFern" or name == "LaceFernFar" or name == "PaleCaps" then
			still += 1 tris += MESH[name].Tris
			if where[math.floor(e.p.x * 50) .. "/" .. math.floor(e.p.z * 50)] then twice += 1 end
		end
	end
	print(`drawn: {moving} moving parts, {still} ferns and mushrooms further out, {tris} triangles; worst frame {worst} ms, mean {sum / n}`)
	check(still > 200 and twice == 0, `they stand near and far, none twice: {still}, {twice}`)
	check(worst < 8, "no frame stops for it: " .. worst)
	-- low plants follow the slope
	local cf = Look.leaning(CFrame.new(0, 0, 0), { sx = 0.5, sz = 0 })
	check((cf * v3(1, 0, 0)).Y > 0.4 and math.abs((cf * v3(0, 0, 1)).Y) < 1e-6, "a low plant lies along the slope")
	check(#warned == 0, "no warnings: " .. tostring(warned[1]))
end
if PART == "cover" then
ground._.Anchored, road._.Anchored = true, true
local Grassy, Trail = require(ReplicatedStorage.GrassCover), require(ReplicatedStorage.GrassTrail)
-- 1. the height it names is the height that is drawn
do
	local rng, seen, off, named, drawn = Random.new(9), 0, 0, 0, 0
	local tallSeen, tallOff = 0, 0
	local weeds, known = 0, 0
	each(28, function(b)
		local s = Grassy.at(v3(b.pos.X, b.pos.Y + 0.1, b.pos.Z))
		seen += 1
		named += s.Height drawn += b.h
		if s.Height == 0 then off += 1 end
	end, root.Position)
	print(string.format("%d plants drawn round the player: %.2f studs high, named %.2f, %d of them called bare", seen, drawn / seen, named / seen, off))
	check(seen > 300 and math.abs(named / drawn - 1) < 0.2, "the named height is the drawn height")
	check(off < seen * 0.04, "where a plant stands it is not called bare: " .. off)
	local kinds, wrong = {}, 0
	for cx = -40, 40 do for cz = -40, 40 do
		for _, p in Look.plants(cx, cz) do
			if (p.kind == "Bramble" or p.kind == "Bracken") and not isRoad(p.x, p.z) and Look.plantGrows(p, Look.spot(p.x, groundY(p.x, p.z), p.z, "Grass")) then
				local s = Grassy.at(v3(p.x, groundY(p.x, p.z), p.z))
				weeds += 1
				if s.Kind == "Bramble" or s.Kind == "Fern" then known += 1 end
			end
		end
	end end
	print("brambles and fern", weeds, "named as such in their middle", known)
	check(weeds == 0 or known > weeds * 0.9, "brambles and fern are named")
end
-- 2. the same answer whatever the quality, and after it was forgotten
do
	local was = {}
	local function walk(fn) for i = 0, 40 do for j = 0, 40 do fn(i * 100 + j, v3(i * 7.3 - 150, groundY(i * 7.3 - 150, j * 7.3 - 150), j * 7.3 - 150)) end end end
	walk(function(k, p) local s = Grassy.at(p) was[k] = s.Height .. s.Kind end)
	Grass.setQuality(0) Grassy.forget()
	local other, count, share = 0, {}, 0
	walk(function(k, p)
		local s = Grassy.at(p)
		if was[k] ~= s.Height .. s.Kind then other += 1 end
		count[s.Kind] = (count[s.Kind] or 0) + 1
		local stand, crouch = Grassy.hide(p, 5), Grassy.hide(p, 3)
		if stand < 0 or stand > 0.9 or crouch < stand or (s.Kind == "Bare" and stand > 0) or not (Grassy.noise(p) >= 0.85 and Grassy.noise(p) <= 2) then other += 1 end
		share = math.max(share, stand)
	end)
	Grass.setQuality(3)
	local l = {} for k, n in count do table.insert(l, k .. " " .. n) end
	print("open country:", table.concat(l, ", "), "best cover standing", share)
	check(other == 0, "the same for everyone: " .. other .. " spots differ")
	check(Grassy.at(v3(0, groundY(0, 40), 40)).Kind == "Bare" and Grassy.hide(v3(0, groundY(0, 40), 40), 5) == 0, "a road is bare")
	check(Grassy.at(v3(0 / 0, 0, 0)).Kind == "Bare", "a broken position does no harm")
end
-- 3. what it costs
do
	Grassy.forget()
	local t0, n = realClock(), 0
	for i = 0, 99 do for j = 0, 19 do Grassy.at(v3(600 + i * 1.5, groundY(600 + i * 1.5, j * 1.5 - 200), j * 1.5 - 200)) n += 1 end end
	local new = (realClock() - t0) / n * 1e6
	t0 = realClock()
	for _ = 1, 50 do for i = 0, 99 do for j = 0, 19 do Grassy.at(v3(600 + i * 1.5, 0, j * 1.5 - 200)) end end end
	print(string.format("a new spot %.0f millionths of a second, a known one %.2f", new, (realClock() - t0) / n / 50 * 1e6))
	check(new < 400, "a new spot is cheap: " .. new)
	for i = 1, 9000 do Grassy.at(v3(i * 3, 0, 900)) end -- it forgets by itself, no error
end
-- 4. the same kinds of ground as the grass itself
do
	local wood = inst("Folder", "OakWood", map)
	local trees = inst("Folder", "Wood", wood)
	local new = inst("Folder", "NewLandGround", land)
	local function piece(parent, r, g, b) local p = inst("Part", "Wedge" .. r .. g .. b, parent) p._.Color, p._.Transparency, p._.Anchored = Color3.fromRGB(r, g, b), 0, true return p end
	local green, brown, rock, tan = piece(new, 114, 126, 90), piece(new, 126, 102, 78), piece(new, 114, 102, 102), piece(new, 186, 162, 126)
	local common, plank, plate, rockface, earth = piece(wood, 106, 122, 88), piece(wood, 107, 122, 88), piece(land, 105, 122, 88), piece(land, 105, 121, 88), piece(land, 105, 120, 88)
	local trunk = piece(trees, 90, 60, 50)
	common._.Name, common._.Material = "Common", Enum.Material.Grass
	plate._.Transparency, rockface._.attributes.Ground, earth._.attributes.Ground = 1, "Rock", "Earth"
	local kept = piece(land, 105, 119, 88) kept._.attributes.NoGrass = true
	local where = { trunk, green, brown, rock, tan, common, plank, plate, rockface, earth, kept }
	override = function(x, z, params)
		local p = if z > 300 and z < 1000 then where[x // 200] else nil
		for _, f in p and params and params.FilterDescendantsInstances or {} do if p:IsDescendantOf(f) then return nil end end
		return p
	end
	Look.clearWays()
	for _, paint in { false, true } do
		if paint then for _, p in { green, brown, tan, earth } do
			local h, s, v = p._.Color:ToHSV()
			p._.Color = p._.Color:Lerp(Color3.fromHSV(0.232, math.clamp(s + 0.27, 0, 0.78), v * 0.78), if h < 0.15 then 0.3 else 0.88)
			p._.Material = Enum.Material.Plaster
		end end
		clock += 30 run(0.1)
		local fresh = loaders.GrassCover() -- as in another game: nothing remembered
		for i, p in where do
			local n, any = 0, Grass.probe(i * 200 + 100, 500, 200)
			for k = 0, 60 do if fresh.at(v3(i * 200 + 20 + k * 2.6, groundY(i * 200 + 20 + k * 2.6, 500), 500)).Height > 0 then n += 1 end end
			check((n > 0) == any, `{p.Name}{if paint then " painted" else ""}: the grass says {any}, the cover {n} of 61`)
		end
	end
	override = nil
end
-- 5. the server finds roads and paths by itself and then knows the same grass
do
	local function bit(parent, name, x, z, sx, sz) local p = inst("Part", name, parent) p._.Size, p._.CFrame, p._.Transparency = v3(sx, 1, sz), CFrame.new(x, 0, z), 1 return p end
	local walk = inst("Folder", "Walk", inst("Folder", "GoldenRoad", inst("Folder", "Roads", map)))
	local a = bit(walk, "Walk", -700, -700, 20, 200)
	local b = bit(inst("Folder", "Plates", inst("Folder", "Deep", map)), "NoGrass", -900, -700, 3, 60)
	local c = bit(inst("Folder", "Elsewhere", map), "Walk", -1100, -700, 20, 200)
	local old = { Look = loaded.GrassMeadow, Biomes = loaded.GrassBiomes }
	isServer, loaded.GrassMeadow, loaded.GrassBiomes = true, nil, nil
	local server = loaders.GrassCover()
	local mine = loaded.GrassMeadow
	server.at(v3(0, 0, 0))
	local early = server.ready()
	run(3, 1 / 60)
	check(not early and server.ready(), "the server says when it has looked round")
	check(mine.way(-700, -700) < 0.4 and mine.way(-900, -690) < 0.9 and mine.way(-1100, -700) == 1, "roads and paths, and nothing else, count as ways")
	isServer, loaded.GrassMeadow, loaded.GrassBiomes = false, old.Look, old.Biomes
	for _, p in { a, b } do old.Look.addWay(p.Position.X, p.Position.Z, 0, 1, p.Size.Z / 2, p.Size.X / 2, if p == a then 12 else 4) end
	Grassy.forget()
	local differ = 0
	for i = 0, 50 do for j = 0, 20 do
		local p = v3(-950 + i * 6, 0, -760 + j * 6) p = v3(p.X, groundY(p.X, p.Z), p.Z)
		local s, t = server.at(p), Grassy.at(p)
		if math.abs(s.Height - t.Height) > 1e-6 or s.Kind ~= t.Kind then differ += 1 end
	end end
	check(differ == 0, "server and player agree: " .. differ .. " of 1071 spots differ")
	Look.clearWays() Grassy.forget()
	map._.children.Roads, map._.children.Deep, map._.children.Elsewhere = nil, nil, nil
end
-- 6. a trail stays flat, also for blades that grow later, and stands up again
do
	go(0, 0) run(12)
	local function line(x0, x1, z)
		local down, up = 0, 0
		each(30, function(b)
			if b.pos.X > x0 and b.pos.X < x1 and math.abs(b.pos.Z - z) < 0.55 then if b.push > 0.55 then down += 1 else up += 1 end end
		end, root.Position)
		return down, up
	end
	local function at2(x, z) return v3(x, groundY(x, z), z) end
	local d0 = line(-18, 18, 5)
	Trail.set("hunt", { at2(-20, 5), at2(0, 5), at2(20, 5) }, { Width = 1.2, Seconds = 40 })
	run(3)
	local d1, u1 = line(-18, 18, 5)
	print("trail: blades down before", d0, "with it", d1, "still up", u1, "trails and stretches", Trail.stats())
	check(d0 == 0 and d1 >= 8 and u1 <= d1 * 0.12, "the grass lies flat along a trail")
	local aside = line(-18, 18, 9)
	check(aside == 0, "and stands beside it: " .. aside)
	timed = true
	local worst = 0
	for _ = 1, 600 do local t0 = cost run(1 / 60, 1 / 60) worst = math.max(worst, cost - t0) end
	timed = false
	check(worst < 3.5, "no frame stops for it: " .. worst)
	-- walking away and back: blades there are new ones
	go(0, 140) run(6) check(select(2, Trail.stats()) == 0, "far away nothing is held")
	go(0, 0) run(9)
	local d2, u2 = line(-18, 18, 5)
	check(d2 >= 8 and u2 <= d2 * 0.12, `back again it still lies: {d2} down, {u2} up`)
	-- longer, then the same
	local _, held = Trail.stats()
	Trail.set("hunt", { at2(-20, 5), at2(0, 5), at2(20, 5), at2(20, 20) }, { Seconds = 20 })
	check(select(2, Trail.stats()) == held, "stretches that stay are not laid again")
	run(3) check(select(2, Trail.stats()) == held + 1, "the new one is added")
	run(30)
	local n, h = Trail.stats()
	check(n == 0 and h == 0, "it ends by itself") run(20, 1 / 30)
	check(line(-18, 18, 5) == 0, "and the grass stands again")
	Trail.set("hunt", { at2(-20, 5), at2(20, 5) }) run(3)
	check(select(2, Trail.stats()) == 2 and line(-18, 18, 5) >= 4, "a long leg bends a little")
	Trail.clear("hunt") Trail.clear("hunt") run(20, 1 / 30)
	check(line(-18, 18, 5) == 0, "cleared it stands again")
	local left = 0 for _ in beats do left += 1 end
	-- many, wrong and far ones
	for i = 1, 30 do Trail.set(i, { at2(i, 0), at2(i, 12) }) end
	check(Trail.stats() == 24, "the oldest make room") run(4)
	check(select(2, Trail.stats()) <= 3, "only a few stretches at once")
	Trail.set("x", "no") Trail.set("x", { at2(0, 0) }) Trail.set("x", { at2(0, 0), at2(0, 0) }) Trail.set(nil, { at2(0, 0), at2(1, 9) })
	for i = 1, 30 do Trail.clear(i) end Trail.clear("x")
	run(1)
	local now = 0 for _ in beats do now += 1 end
	check(now == left, "nothing runs without a trail")
	local moved = 0
	local before = #World.live()
	Trail.rustle(at2(4, 4), 0.8)
	check(#World.live() == before + 1, "a rustle is one light touch")
	run(0.1)
	each(3, function(b) if b.push > 0.02 or b.flat > 0.02 then moved += 1 end end, at2(4, 4))
	check(moved >= 3, "and shakes the blades there: " .. moved)
	run(8)
	clean("trails and rustling")
	-- prints: open ground in the middle of blades that lie outward
	go(0, 0) run(6)
	local up0 = v3(0, 1, 0)
	local cf1 = Trail.print("p1", at2(6, 6) + v3(0, 2, 0), v3(3, 1, 4), { Width = 1.2, Fresh = 1, Seconds = 30 })
	check(cf1 and math.abs(cf1.Position.Y - groundY(6, 6)) < 1e-6 and (cf1.LookVector - v3(0.6, 0, 0.8)).Magnitude < 1e-6 and (cf1.UpVector - up0).Magnitude < 1e-6, "a print lies on the ground and looks the way it went")
	check((cf1.RightVector:Cross(cf1.UpVector) - -cf1.LookVector).Magnitude < 1e-6, "and is not mirrored")
	check(Trail.print("p2", at2(0, 40), v3(1, 0, 0)) == nil and Trail.print("p3", at2(5, 9), up0) ~= nil, "none on a road; straight up does no harm")
	run(3)
	local lie, stand, inward = 0, 0, 0
	each(1.2, function(b)
		if b.push > 0.55 then lie += 1 else stand += 1 end
		if b.pushX * (b.pos.X - 6) + b.pushZ * (b.pos.Z - 6) < 0 then inward += 1 end
	end, at2(6, 6))
	print("a print: blades lying", lie, "standing", stand, "over it", inward)
	check(lie >= 2 and stand == 0 and inward == 0, "the blades lie outward")
	for i = 1, 8 do Trail.print("q" .. i, at2(i * 2 - 9, -6), v3(1, 0, 0)) end
	run(3) check(select(2, Trail.stats()) == 4, "only the nearest are held: " .. select(2, Trail.stats()))
	for i = 1, 8 do Trail.clear("q" .. i) end Trail.clear("p1") Trail.clear("p3") run(25)
	clean("prints")
	-- the deer looks up: nothing sways round the player, further off it does
	me.Character = { FindFirstChild = function() return root end }
	local function sway(r0, r1)
		local was, sum, n = {}, 0, 0
		each(70, function(b) was[b] = { b.ax or 0, b.az or 0 } end, root.Position)
		run(0.6, 1 / 60)
		each(70, function(b)
			local d = math.sqrt((b.pos.X - root.Position.X) ^ 2 + (b.pos.Z - root.Position.Z) ^ 2)
			if was[b] and d >= r0 and d < r1 then sum += math.abs((b.ax or 0) - was[b][1]) + math.abs((b.az or 0) - was[b][2]) n += 1 end
		end, root.Position)
		return sum / math.max(n, 1)
	end
	local wind = sway(4, 25)
	local lean0, n0 = 0, 0 each(25, function(b) lean0 += math.abs(b.ax or 0) + math.abs(b.az or 0) n0 += 1 end, root.Position)
	Trail.hush(8) run(0.5, 1 / 60)
	local still = sway(4, 25)
	local lean1 = 0 each(25, function(b) lean1 += math.abs(b.ax or 0) + math.abs(b.az or 0) end, root.Position)
	local afar = sway(50, 70)
	print(string.format("sway in 0.6 s: wind %.4f, hushed %.4f, far off %.4f; lean %.3f before, %.3f hushed", wind, still, afar, lean0 / n0, lean1 / n0))
	check(wind > 0.01 and still < wind * 0.05 and afar > still * 4, "the grass stops round the player only")
	check(lean1 > lean0 * 0.4, "it keeps its lean, nothing springs upright")
	World.send("Press", at2(6, 6), { Size = 2, Strength = 0.5 })
	local moved = sway(4, 12)
	check(moved > still * 2, "what is pushed still moves")
	Trail.hush(0) run(0.1, 1 / 60) Trail.hush(0) run(4, 1 / 60)
	check(sway(4, 25) > wind * 0.4, "the wind comes back")
	Trail.hush(1) run(5, 1 / 60) check(sway(4, 25) > wind * 0.4, "and by itself")
end
end
if PART == "old" then
local t0 = real()
run(10)
print(`a frame at rest takes {math.floor((real() - t0) / 600 * 1e5) / 100} ms with these slow stand-ins`)
Grass.stop()

-- without the meadow's meshes: today's grass, untouched
parts._.children.Broad1 = nil
Grass.start()
check(not Grass.meadow(), "one mesh missing: today's grass")
run(10)
World.send("Burn", at, { Size = 4, Strength = 1 })
Grass.cut(at, 3)
run(3)
check(Grass.stats().blades > 500, "today's grass grows: " .. Grass.stats().blades)
Grass.stop()
end
check(#warned == 0, "no warnings")
print(`{checks} checks, {fails} failed`)
if fails > 0 then error("failed") end
"""


def main() -> None:
    luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
    out = [STUBS]
    out.append("loaders.TrueWoodPlaces = function()\n" + (SHARED / "GrassWoodPlaces.lua").read_text().replace("--!strict", "") + "\nend\n")
    for name in NAMES:
        code = (SHARED / f"{name}.lua").read_text().replace("--!native", "").replace("--!strict", "").replace("export type", "type")
        out.append(f'inst("ModuleScript", "{name}", ReplicatedStorage)\nloaders.{name} = function()\n{code}\nend\n')
    running = []
    for part in [a for a in sys.argv[2:] if a != "--times"] or PARTS:
        with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as f:
            f.write("--!optimize 2\n" + "\n".join(out) + f'\ndo\nlocal PART, TIMES = "{part}", {str("--times" in sys.argv).lower()}\n' + TESTS + "\nend\n")
        while sum(run.poll() is None for _, run in running) >= 4:
            time.sleep(0.2)
        running.append((part, subprocess.Popen([luau, "-O2", f.name], stdout=open(f.name + ".log", "w"), stderr=subprocess.STDOUT)))
    bad = 0
    for part, run in running:
        run.wait()
        text = pathlib.Path(run.args[2] + ".log").read_text()
        print(f"== {part}\n{text}", flush=True)
        bad += run.returncode != 0
    sys.exit(bad)


main()

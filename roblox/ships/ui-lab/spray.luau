-- The renderer of the water a hull throws up, on stand-ins for the editable mesh and picture. Run: python3 ui-lab/run.py ui-lab/spray.luau <out> (no picture: it ends with "ok" lines).
local storage = game:GetService("ReplicatedStorage")
local ships = storage:FindFirstChild("Ships") or storage
local alive, images, writes, painted, wet = 0, 0, 0, 0, 0
local function mesh()
	local m, n, known = {}, 0, { verts = {}, colors = {}, uvs = {}, normals = {} }
	alive += 1
	local function add(kind) return function(_, v) assert(v ~= nil) n += 1 if known[kind] then known[kind][n] = true end return n end end
	m.AddNormal, m.AddVertex, m.AddColor, m.AddUV = add("normals"), add("verts"), add("colors"), add("uvs")
	m.AddTriangle = function(_, a, b, c) assert(known.verts[a] and known.verts[b] and known.verts[c] and a ~= b and b ~= c) return 0 end
	m.SetFaceNormals, m.SetFaceUVs = function() end, function(_, _, l) for _, i in l do assert(known.uvs[i]) end end
	m.SetFaceColors = function(_, _, l) for _, i in l do assert(known.colors[i]) end end
	m.BatchSetValues = function(_, ids, values)
		assert(#ids == #values, "ids and values differ") writes += 1
		for i, id in ids do
			assert(known.verts[id] or known.colors[id] or known.uvs[id] or known.normals[id])
			local v = values[i]
			if known.verts[id] then assert(v.X == v.X and v.Magnitude < 400, ("a corner flies away: %d of %d, %s"):format(i, #ids, tostring(v))) elseif known.colors[id] and type(v) == "number" then assert(v >= 0 and v <= 1) elseif known.uvs[id] then assert(v.X == v.X and math.abs(v.X) < 4 and math.abs(v.Y) < 4, "a corner off the picture") end
		end
	end
	m.Destroy = function() alive -= 1 end
	return m
end
local asset = game:GetService("AssetService")
rawset(asset, "CreateEditableMesh", mesh)
rawset(asset, "CreateEditableImage", function(_, o)
	images += 1
	assert(o.Size.X <= 1024 and o.Size.Y <= 1024, "a picture is too large")
	return { WritePixelsBuffer = function(_, at, size, b)
		assert(buffer.len(b) == size.X * size.Y * 4 and at.X + size.X <= o.Size.X and at.Y + size.Y <= o.Size.Y, "written past the edge") painted += 1
		for k = 3, buffer.len(b) - 1, 404 do if buffer.readu8(b, k) > 0 then wet += 1 end end
	end, Destroy = function() images -= 1 end }
end)
Content = { fromObject = function(o) return o end }
MODS.SeaMesh = function() return { finish = function(m) return m, Instance.new("MeshPart") end } end
local me = game:GetService("Players").LocalPlayer
local scripts = me:FindFirstChild("PlayerScripts") or Instance.new("Folder", me) scripts.Name = "PlayerScripts"
local module = Instance.new("ModuleScript", scripts) module.Name = "SeaMesh"
local lift, there = nil, true
local function wave(x, z) return 9 * math.sin(x / 60 + CLOCK * 1.3) end
MODS.SeaRender = function() return { at = function(x, z) if not there then return nil, 0, 0, 0, 0, 0 end return wave(x, z), x, z, 0.2, 0.4, 0.42 end, raise = function(f) lift = f end } end
local other = Instance.new("ModuleScript", scripts) other.Name = "SeaRender"
rawset(workspace, "GlobalWind", Vector3.new(8, 0, 3))
require(storage.ElysiumTheme).Sea = { foam = Color3.new(1, 1, 1), orchard = { mid = Color3.new(0.2, 0.4, 0.45) } } -- the sea installs its own colours
local Spray, Sim, Config, Pool = require(ships.ShipSpray), require(ships.ShipSim), require(ships.ShipConfig), require(storage.ObjectPool)
local sea = { height = function(x, z, t) return 9 * math.sin(x / 60 + t * 1.3) end, ground = function() return -900 end }
local list, all = {}, { "Skiff", "Coaster", "Cog", "Longship", "Jaeger", "Lifter" }
for i, id in all do
	local s = Sim.new(id, i * 60, 0, math.pi / 2, 0) s.u = 25
	list[i] = { hull = id, predict = { sim = s }, pose = s, wake = {} }
end
for level = 0, 3 do
	Spray.setQuality(level)
	for f = 1, 240 do
		for _, ship in list do ship.pose.y = 3 * math.sin(ship.pose.x / 60 + f / 60) - 2 + 5 * math.sin(f / 25) ship.pose.x += 0.3 end
		CLOCK += 1 / 60
		Spray.frame(CLOCK, 1 / 60, Vector3.new(100, 20, 0), list)
	end
	local on, pressed = 0, 0 for _, ship in list do if ship.wake.splash then on += 1 end if ship.wake.press then pressed += 1 end end
	assert(on == Config.Water.Ships[level] and pressed == on and alive == on * 3 and images == on * 2, ("level %d: %d ships, %d meshes, %d pictures"):format(level, on, alive, images))
	assert(lift and lift(1e6, 1e6) == 0, "far off nobody raises the sea")
	print(("ok    quality %d: %d hulls, %d writes, %d pictures painted"):format(level, on, writes, painted))
end
assert(wet > 200, "nothing was ever painted")
there = false -- outside the fine sea the strip goes, the wave stays
for _ = 1, 4 do CLOCK += 1 / 60 Spray.frame(CLOCK, 1 / 30, Vector3.new(100, 20, 0), list) end
for _, ship in list do assert(not ship.wake.press) end
there = true
Spray.frame(CLOCK, 1 / 60, Vector3.new(5000, 0, 0), list)
assert(alive == 0 and images == 0 and lift == nil and not list[1].wake.splash, "far away nothing is kept")
print("ok    meshes and pictures given back when nobody is near")

-- The renderer of the water a hull throws up, on stand-ins for the editable mesh and picture. Run: python3 ui-lab/run.py ui-lab/spray.luau <out> (no picture: it ends with "ok" lines).
local storage = game:GetService("ReplicatedStorage")
local ships = storage:FindFirstChild("Ships") or storage
local alive, writes, emitted, painted = 0, 0, 0, 0
local function mesh()
	local m, n, known = {}, 0, { verts = {}, colors = {}, uvs = {} }
	alive += 1
	local function add(kind) return function(_, v) assert(v ~= nil) n += 1 if known[kind] then known[kind][n] = true end return n end end
	m.AddNormal, m.AddVertex, m.AddColor, m.AddUV = add("normal"), add("verts"), add("colors"), add("uvs")
	m.AddTriangle = function(_, a, b, c) assert(known.verts[a] and known.verts[b] and known.verts[c] and a ~= b and b ~= c) return 0 end
	m.SetFaceNormals, m.SetFaceUVs = function() end, function(_, _, l) for _, i in l do assert(known.uvs[i]) end end
	m.SetFaceColors = function(_, _, l) for _, i in l do assert(known.colors[i]) end end
	m.BatchSetValues = function(_, ids, values)
		assert(#ids == #values, "ids and values differ") writes += 1
		for i, id in ids do
			assert(known.verts[id] or known.colors[id] or known.uvs[id])
			local v = values[i]
			if known.verts[id] then assert(v.X == v.X and v.Magnitude < 400, "a corner flies away") elseif known.colors[id] then assert(v >= 0 and v <= 1) end
		end
	end
	m.Destroy = function() alive -= 1 end
	return m
end
local asset = game:GetService("AssetService")
local new = Instance.new
Instance.new = function(class, parent) local i = new(class, parent) if class == "ParticleEmitter" then rawset(i, "Emit", function(_, n) assert(n > 0 and i.Speed and i.Transparency) emitted += 1 end) end return i end
rawset(asset, "CreateEditableMesh", mesh)
rawset(asset, "CreateEditableImage", function(_, o) return { WritePixelsBuffer = function(_, _, size, b) assert(buffer.len(b) == size.X * size.Y * 4) painted += 1 end } end)
Content = { fromObject = function(o) return o end }
MODS.SeaMesh = function() return { finish = function(m) return m, Instance.new("MeshPart") end } end
local me = game:GetService("Players").LocalPlayer
local scripts = me:FindFirstChild("PlayerScripts") or Instance.new("Folder", me) scripts.Name = "PlayerScripts"
local module = Instance.new("ModuleScript", scripts) module.Name = "SeaMesh"
rawset(workspace, "GlobalWind", Vector3.new(8, 0, 3))
require(storage.ElysiumTheme).Sea = { foam = Color3.new(1, 1, 1) } -- the sea installs its own colours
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
	local on = 0 for _, ship in list do if ship.wake.splash then on += 1 end end
	assert(on == Config.Splash.Ships[level] and alive == on, ("level %d: %d ships, %d meshes"):format(level, on, alive))
	print(("ok    quality %d: %d hulls, %d writes"):format(level, on, writes))
end
Spray.frame(CLOCK, 1 / 60, Vector3.new(5000, 0, 0), list)
assert(alive == 0 and not list[1].wake.splash, "far away nothing is kept")
assert(painted == 1 and writes > 500 and emitted > 5)
print("ok    one picture, meshes given back when nobody is near")

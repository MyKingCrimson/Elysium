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
			if known.normals[id] then assert(v.X == v.X) elseif known.verts[id] then assert(v.X == v.X and v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2 < 600 ^ 2, ("a corner flies away: %d of %d, %s"):format(i, #ids, tostring(v))) elseif known.colors[id] and type(v) == "number" then assert(v >= 0 and v <= 1, "a clearness of " .. v) elseif known.uvs[id] then assert(v.X == v.X and math.abs(v.X) < 30 and math.abs(v.Y) < 30, "a corner off the picture") end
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
MODS.SeaFixed = function() return { new = function() return game:GetService("AssetService"):CreateEditableMesh() end, finish = function(m) return m, Instance.new("MeshPart") end } end
local me = game:GetService("Players").LocalPlayer
local scripts = me:FindFirstChild("PlayerScripts") or Instance.new("Folder", me) scripts.Name = "PlayerScripts"
local module = Instance.new("ModuleScript", scripts) module.Name = "SeaFixed"
local there = true
local function wave(x, z) return 9 * math.sin(x / 60 + CLOCK * 1.3) end
MODS.SeaRender = function() return { at = function(x, z) if not there then return nil, 0, 0, 0, 0, 0 end return wave(x, z), x, z, 0.2, 0.4, 0.42 end } end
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
workspace.CurrentCamera = { CFrame = { LookVector = Vector3.new(1, 0, 0) } }
local eye = Vector3.new(-100, 20, 0)
local function frames(n, dt) -- the sea goes on, builds and paintings get their turn
	local took, steps = 0, 0
	for f = 1, n do
		for _, ship in list do ship.pose.y = 3 * math.sin(ship.pose.x / 60 + f / 60) - 2 + 5 * math.sin(f / 25) if ship.predict.sim.u > 2 then ship.pose.x += 0.3 end end
		CLOCK += dt
		if eye.X < 40000 then eye = Vector3.new(list[1].pose.x - 100, 20, 0) end
		local t = os.clock()
		Spray.frame(CLOCK, dt, eye, list)
		took += os.clock() - t steps += 1
	end
	return took / steps * 1000
end
local function drawnNow() local on, pressed = 0, 0 for _, ship in list do if ship.wake.splash then on += 1 end if ship.wake.press then pressed += 1 end end return on, pressed end
frames(900, 1 / 60) -- the pictures are painted
assert(images == 4, "four pictures for all, not " .. images)
for level = 0, 3 do
	Spray.setQuality(level)
	local ms = frames(300, 1 / 60)
	local on, pressed = drawnNow()
	assert(on == Config.Water.Ships[level] and pressed == on and images == 4, ("level %d: %d ships, %d pressed, %d meshes, %d pictures"):format(level, on, pressed, alive, images))
	assert(Spray.has(list[1]), "the nearest is drawn here")
	print(("ok    quality %d: %d hulls, %d meshes, %d writes, %.2f ms a frame with these slow stand-ins"):format(level, on, alive, writes, ms)) writes = 0
end
assert(wet > 200, "nothing was ever painted")
there = false -- outside the fine sea all of it goes
frames(40, 1 / 30)
for _, ship in list do assert(not ship.wake.press and not Spray.has(ship)) end
there = true
frames(40, 1 / 30)
assert(Spray.has(list[1]), "and comes back")
-- at rest in a flat sea hardly anything is written
for _, ship in list do ship.predict.sim.u = 0 ship.predict.sim.vy = 0 end
frames(900, 1 / 60) writes = 0 frames(120, 1 / 60)
print(("ok    a fleet at rest: %d writes in two seconds"):format(writes))
eye = Vector3.new(50000, 0, 0) writes = 0
frames(10, 1 / 60)
assert(alive == 0 and writes == 0 and not list[1].wake.splash, "far away nothing is kept")
print("ok    meshes given back when nobody is near")

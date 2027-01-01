"""Runs the game's real rain (RainMesh, RainAir, RainLands) outside Roblox over real ground or the real sea and checks it.

    SEA=<the sea's shared modules> python3 roblox/tools/skylab/smoke_rain.py                      # the checks
    SEA=... python3 roblox/tools/skylab/smoke_rain.py scene.json out/                             # where every piece of rain stands, frame by frame

scene.json: { "level": 0..3, "rain": 0..1 or [per frame], "wind": [x, z], "whirl": true for the storm over the whirlpool, "t0": sea clock,
  "sea": true, "cams": [[x, y, z, yaw, pitch], ...] at "fps" a second, "flash": [per frame],
  "parts": [{ "name", "size": [3], "at": [12 numbers: place, right, up, back], "moves": [[12 numbers] per frame] or none, "tags": [..], "shed": true if no ray hits it }] }
out/: pieces.bin (float32: frame, kind, place, right, up, back, size as a share of the mesh, alpha), shapes.json, picture.png, flecks.json
"""
import json
import os
import re
import sys

import numpy as np

import smoke_storm as storm
from luau_run import module

EXTRA = r"""
-- a whole CFrame
function CFrame.fromMatrix(at, r, u, b) return cf(at, r, u, b or r:Cross(u)) end
local inner = CF.__index
local cfMethods = {
	PointToWorldSpace = function(c, v) return c * v end,
	VectorToObjectSpace = function(c, v) return v3(c.r:Dot(v), c.u:Dot(v), c.b:Dot(v)) end,
	PointToObjectSpace = function(c, v) v -= c.Position return v3(c.r:Dot(v), c.u:Dot(v), c.b:Dot(v)) end,
	ToObjectSpace = function(c, o)
		local function t(v) return v3(c.r:Dot(v), c.u:Dot(v), c.b:Dot(v)) end
		return cf(t(o.Position - c.Position), t(o.r), t(o.u), t(o.b))
	end,
}
CF.__index = function(t, k) return cfMethods[k] or inner(t, k) end
local mulV = V3.__mul
V3.__mul = function(a, b) if type(a) == "table" and type(b) == "table" then return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end return mulV(a, b) end
Vector3.one = v3(1, 1, 1)
NumberSequence = { new = function(a, b) return { a, b } end }
NumberSequenceKeypoint = { new = function(...) return { ... } end }
ColorSequence = { new = function(c) return c end }
local materials = {}
Enum = setmetatable({ Material = setmetatable({}, { __index = function(_, k) materials[k] = materials[k] or { Name = k } return materials[k] end }) }, { __index = function() return Any end })
-- meshes and pictures
local editable = 0
services.AssetService.CreateEditableMesh = function()
	editable += 1
	local m, n = { verts = {}, colors = {} }, 0
	local function id() n += 1 return n end
	function m:AddNormal() return id() end
	function m:AddVertex(v) assert(v.Magnitude < 1000) table.insert(self.verts, v) return id() end
	function m:AddUV() return id() end
	function m:AddColor(_, a) assert(a >= 0 and a <= 1, "alpha of " .. a) return id() end
	function m:AddTriangle(a, b, c) assert(a and b and c) return id() end
	function m:SetFaceNormals() end
	function m:SetFaceUVs() end
	function m:SetFaceColors() end
	function m:Destroy() editable -= 1 end
	return m
end
services.AssetService.CreateEditableMeshAsync = function(_, c) editable += 1 return { verts = c.object.verts, Destroy = function() editable -= 1 end } end
services.AssetService.CreateMeshPartAsync = function(_, c)
	local lo, hi = v3(1e9, 1e9, 1e9), v3(-1e9, -1e9, -1e9)
	for _, v in c.object.verts do
		lo, hi = v3(math.min(lo.X, v.X), math.min(lo.Y, v.Y), math.min(lo.Z, v.Z)), v3(math.max(hi.X, v.X), math.max(hi.Y, v.Y), math.max(hi.Z, v.Z))
	end
	assert((lo + hi).Magnitude < 1e-3, "a mesh that is not centred")
	local p = Instance.new("MeshPart")
	p.Size, p.CFrame = hi - lo, CFrame.new(v3())
	return p
end
-- waiting threads go on in the next frame
local waiting = {}
task = {
	spawn = function(f, ...) local co = coroutine.create(f) local ok, e = coroutine.resume(co, ...) assert(ok, e) if coroutine.status(co) == "suspended" then table.insert(waiting, co) end end,
	wait = function() coroutine.yield() end, delay = function() end, defer = function() end,
}
local function resumeAll()
	local list = waiting
	waiting = {}
	for _, co in list do
		local ok, e = coroutine.resume(co) assert(ok, e)
		if coroutine.status(co) == "suspended" then table.insert(waiting, co) end
	end
end
-- solid things, and rays that find them
local solids, tagged = {}, {}
methods.IsA = function(s, class) return class == s.ClassName or class == "BasePart" and (s.ClassName == "Part" or s.ClassName == "MeshPart") end
services.CollectionService = { GetTagged = function(_, t) return tagged[t] or {} end }
services.Players.GetPlayers = function() return {} end
local function solid(name, size, at, material)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Position, p.Reflectance, p.Transparency, p.Material, p.Parent = name, size, at, at.Position, 0, 0, material or Enum.Material.Wood, workspace
	return p
end
local rayCount = 0
workspace.Raycast = function(_, from, way)
	rayCount += 1
	local best, hit = 1, nil
	for _, p in solids do
		local o, d, half = p.CFrame:PointToObjectSpace(from), p.CFrame:VectorToObjectSpace(way), p.Size / 2
		local t0, t1, face = 0, best, nil
		for _, k in { "X", "Y", "Z" } do
			if math.abs(d[k]) < 1e-9 then
				if math.abs(o[k]) > half[k] then t0 = 2 end
			else
				local a, b = (-half[k] - o[k]) / d[k], (half[k] - o[k]) / d[k]
				local s = -1
				if a > b then a, b, s = b, a, 1 end
				if a > t0 then t0, face = a, { k, s } end
				t1 = math.min(t1, b)
			end
		end
		if face and t0 < t1 and t0 < best then
			best = t0
			local n = if face[1] == "X" then p.CFrame.r elseif face[1] == "Y" then p.CFrame.u else p.CFrame.b
			hit = { Instance = p, Position = from + way * t0, Normal = n * face[2], Material = p.Material }
		end
	end
	return hit
end
local fogSaid = {}
FogService.setContribution = function(name, spec) fogSaid[name] = spec if spec then fogSaid.ever = true end end
"""

TAILS = {
    "RainMesh": "",
    "RainAir": "RainAir._parts = function() local o = {} for _, b in boxes do table.insert(o, b.part) end for _, c in curtains do table.insert(o, c.part) end for _, l in lights do table.insert(o, l.a) table.insert(o, l.b) table.insert(o, l.halo) end for _, q in sheets do table.insert(o, q.part) end return o end",
    "RainLands": "RainLands._parts = function() local o = {} for _, q in pools do for _, s in q do table.insert(o, s.part) end end for _, r in runs do table.insert(o, r.part) end return o end RainLands._wet = function() return wetOnes, wetCount end",
}

CHECKS = r"""
local ground = solid("Yard", v3(400, 2, 400), CFrame.new(v3(0, -1, 0)), Enum.Material.Cobblestone)
local roof = solid("Roof", v3(60, 1, 60), CFrame.new(v3(100, 20, 0)))
local slope = solid("Slope", v3(30, 1, 30), CFrame.new(v3(-60, 14, 0)) * CFrame.Angles(0, 0, 0.6))
solids = { ground, roof, slope }
local folder = Instance.new("Folder")
local report = {}
local function run(rain, seconds, dt, flash)
	local worst, sum, n = 0, 0, 0
	for _ = 1, math.floor(seconds / dt) do
		clockNow += dt
		WindField.update(32 * rain, 0.9, 20, 13, dt, camera.CFrame.Position.X, camera.CFrame.Position.Z)
		resumeAll()
		local before = alive
		local t = os.clock()
		RainAir.step(dt, camera.CFrame.Position, rain, flash or 0)
		RainLands.step(dt, camera.CFrame.Position)
		t = os.clock() - t
		worst, sum, n = math.max(worst, t), sum + t, n + 1
		assert(alive - before <= 0, "parts made while it rains")
	end
	return sum / n * 1000, worst * 1000
end
local function seen(kind, most)
	local n = 0
	for _, p in (if kind == "air" then RainAir._parts() else RainLands._parts()) do
		if p.Transparency < 1 then n += 1 end
		assert(p.Transparency >= 0.0199, "an opaque piece of rain: its empty corners would show")
	end
	return n
end
for q = 0, 3 do
	level = q
	camera.CFrame = CFrame.lookAt(v3(0, 6, 0), v3(30, 4, 0))
	local empty = alive
	RainAir.setRays({}) RainLands.setRays({})
	RainAir.start(folder) RainLands.start(folder)
	local steps = 0
	while #waiting > 0 do
		local was = alive
		resumeAll() steps += 1
		assert(alive - was <= 6 * 4 + 4, "too many parts in one frame: " .. alive - was)
	end
	local kept = alive - empty
	assert(kept <= ({ [0] = 90, 190, 330, 480 })[q], kept .. " instances at level " .. q)
	assert(RainAir.ready(), "no rain at level " .. q)
	run(0, 1, 1 / 60)
	assert(seen("air") == 0 and seen("land") == 0, "it rains from a clear sky")
	rayCount = 0
	local mean, worst = run(1, 20, 1 / 60)
	assert(seen("air") > 12 and seen("land") > 0, "no rain in a storm at level " .. q .. ": " .. seen("air") .. " " .. seen("land") .. " here " .. RainAir.here() .. " rays " .. rayCount)
	assert(rayCount / 1200 < 14, "too many rays: " .. rayCount / 1200)
	local rays = rayCount / 1200
	assert(fogSaid.ever, "the far land stays clear in a downpour")
	-- under the roof
	camera.CFrame = CFrame.lookAt(v3(100, 5, 0), v3(130, 5, 0))
	run(1, 4, 1 / 60)
	for _, p in RainAir._parts() do
		local at = p.CFrame.Position
		if p.Transparency < 1 and p.Size.X < 30 and at.Y > 1 and at.Y < 19 then
			assert(math.abs(at.X - 100) > 12 or math.abs(at.Z) > 12, p.Name .. " under a roof, level " .. q .. " at " .. tostring(at - v3(100, 0, 0)) .. " size " .. p.Size.X .. " alpha " .. 1 - p.Transparency .. " open " .. tostring(RainAir.open(at.X, at.Y, at.Z)) .. " flight " .. tostring(RainAir.fall()))
		end
	end
	camera.CFrame = CFrame.lookAt(v3(0, 6, 0), v3(30, 4, 0))
	run(1, 3, 1 / 60)
	local wet, count = RainLands._wet()
	assert(q == 0 or count >= 1 and ground.Reflectance > 0.05, "the ground stays dry")
	-- no jumps: a box may only change place while it is all but gone
	local last = {}
	for _ = 1, 600 do
		run(1, 1 / 59, 1 / 60)
		for _, p in RainAir._parts() do
			local l = last[p]
			if l and p.Name ~= "RainLamp" and l.a > 0.06 and p.Transparency < 0.94 then
				assert((p.CFrame.Position - l.at).Magnitude < 9, p.Name .. " jumps " .. (p.CFrame.Position - l.at).Magnitude)
			end
			last[p] = { at = p.CFrame.Position, a = 1 - p.Transparency }
		end
	end
	run(0, 25, 1 / 60)
	assert(seen("air") == 0 and seen("land") == 0 and not fogSaid.Rain, "the rain does not end")
	assert(math.abs(ground.Reflectance) < 1e-6 and select(2, RainLands._wet()) == 0, "the ground never dries")
	RainLands.stop() RainAir.stop() RainMesh.free()
	assert(alive == empty and editable == 0 and images == 0, (alive - empty) .. " parts, " .. editable .. " meshes, " .. images .. " pictures left behind")
	table.insert(report, string.format("level %d: %d instances, %.2f ms a frame (slowest %.1f), %.1f rays a frame", q, kept, mean, worst, rays))
end
print("ok\n" .. table.concat(report, "\n"))
"""

RECORD = r"""
clockNow, level = SCENE.t0, SCENE.level
local dt = 1 / SCENE.fps
local movers = {}
local function pose(a) return cf(v3(a[1], a[2], a[3]), v3(a[4], a[5], a[6]), v3(a[7], a[8], a[9]), v3(a[10], a[11], a[12])) end
for _, p in SCENE.parts do
	local s = solid(p.name, v3(table.unpack(p.size)), pose(p.at or p.moves[1]), Enum.Material[p.material or "Wood"])
	if p.moves then table.insert(movers, { s, p.moves }) end
	if not p.shed then table.insert(solids, s) end
	for _, t in p.tags or {} do tagged[t] = tagged[t] or {} table.insert(tagged[t], s) end
end
local folder = Instance.new("Folder")
if SCENE.sea then services.ReplicatedStorage.FindFirstChild = function(_, n) return ({ SeaConfig = SeaConfig, Sea = Sea, SeaClock = SeaClock })[n] end SeaConfig.SunlessOurs = true end
if SCENE.whirl then WhirlStorm.start(Sky, FX) end
RainAir.setRays({}) RainLands.setRays({})
RainAir.start(folder) RainLands.start(folder)
while #waiting > 0 do resumeAll() end
if not SCENE.whirl then WindField.setLocal(function() return SCENE.wind[1], SCENE.wind[2], 1 end) end
local base = {}
for _, k in RainMesh.KINDS do base["Rain" .. k] = RainMesh.shape(k).size end
local kinds = {}
for i, k in RainMesh.KINDS do kinds["Rain" .. k] = i - 1 end
local flecks = {}
local function step(f)
	local c = SCENE.cams[f]
	look(table.unpack(c))
	for _, m in movers do m[1].CFrame = pose(m[2][f]) m[1].Position = m[1].CFrame.Position end
	clockNow += dt
	if SCENE.whirl then frame(0) else WindField.update(10, 0.5, 20, 13, dt, c[1], c[3]) end
	local rain = if type(SCENE.rain) == "table" then SCENE.rain[f] else SCENE.rain
	RainAir.step(dt, camera.CFrame.Position, rain, SCENE.flash and SCENE.flash[f] or 0)
	RainLands.step(dt, camera.CFrame.Position)
	table.clear(bursts)
	for e, owed in emittersMade do
		if e.dead then emittersMade[e] = nil continue end
		if e.Enabled ~= false and e.Parent and (e.Parent.Name == "RainDrips" or e.Parent.Name == "RainMist") then
			owed += e.Rate * dt
			while owed >= 1 do
				owed -= 1
				local p = e.Parent
				local at = p.CFrame * v3(p.Size.X * (math.random() - 0.5), 0, p.Size.Z * (math.random() - 0.5))
				table.insert(flecks, string.format("[%d,%d,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f]", f, if p.Name == "RainMist" then 1 else 0, at.X, at.Y, at.Z, e.Acceleration.X, e.Acceleration.Y, e.Acceleration.Z))
			end
			emittersMade[e] = owed
		end
	end
end
for _ = 1, SCENE.warm or 90 do step(1) end
table.clear(flecks)
if SCENE.warm ~= 0 then for i = 1, 40 do step(1) end end
for i, s in flecks do flecks[i] = string.gsub(s, "^%[1,", "[" .. -math.floor((#flecks - i) / #flecks * 40) .. ",") end
clockNow = SCENE.t0
for f in SCENE.cams do
	step(f)
	for _, list in { RainAir._parts(), RainLands._parts() } do
		for _, p in list do
			local at = p.CFrame
			if p.Transparency < 1 and at.Position.Y > -5000 then
				local b = base[p.Name]
				print(string.format("%d %d %.3f %.3f %.3f %.4g %.4g %.4g %.4g %.4g %.4g %.4g %.4g %.4g %.4g %.4g %.4g %.3g", f - 1, kinds[p.Name], at.Position.X, at.Position.Y, at.Position.Z,
					at.r.X, at.r.Y, at.r.Z, at.u.X, at.u.Y, at.u.Z, at.b.X, at.b.Y, at.b.Z, p.Size.X / b.X, p.Size.Y / b.Y, p.Size.Z / b.Z, 1 - p.Transparency))
			end
		end
	end
end
print("FLECKS [" .. table.concat(flecks, ",") .. "]")
"""

SHAPES = r"""
local b, o = RainMesh.paint(), {}
for i = 3, buffer.len(b) - 1, 4 do o[#o + 1] = string.format("%02x", buffer.readu8(b, i)) end
print(table.concat(o))
for _, k in RainMesh.KINDS do
	local s, l = RainMesh.shape(k), {}
	for i, at in s.at do l[i] = string.format("[%.4f,%.4f,%.4f,%.5f,%.5f,%.3f]", at.X, at.Y, at.Z, s.uv[i].X, s.uv[i].Y, s.alpha[i]) end
	local t = {}
	for i, f in s.faces do t[i] = string.format("%d,%d,%d", f[1] - 1, f[2] - 1, f[3] - 1) end
	print('{"kind":"' .. k .. '","verts":[' .. table.concat(l, ",") .. '],"faces":[' .. table.concat(t, ",") .. "]}")
end
"""


def bundle(tail):
    code = storm.bundle("")
    names = "|".join(TAILS)
    out = []
    for n, t in TAILS.items():
        c = module(n, tail=t)
        c = re.sub(r'require\(ReplicatedStorage:WaitForChild\("(\w+)"\)\)', r"\1", c)
        out.append(c.replace("(require(config) :: any)", "config").replace("require(sea)", "sea").replace("require(now)", "now"))
    assert names
    # one big function holds too many locals for one register file: the rain lives in a block of its own
    return code + EXTRA + "do\n" + "".join(out) + tail + "\nend\n"


def lua(v):
    if isinstance(v, dict):
        return "{" + ",".join(f"{k}={lua(x)}" for k, x in v.items()) + "}"
    if isinstance(v, (list, tuple)):
        return "{" + ",".join(map(lua, v)) + "}"
    if isinstance(v, bool):
        return "true" if v else "false"
    return json.dumps(v)


if __name__ == "__main__":
    if len(sys.argv) < 3:
        print(storm.run(bundle(CHECKS)))
        sys.exit()
    from PIL import Image
    out = sys.argv[2]
    os.makedirs(out, exist_ok=True)
    scene = {"t0": 1000, "level": 3, "rain": 1, "wind": [20, 8], "fps": 24, "parts": [], **json.load(open(sys.argv[1]))}
    text = storm.run(bundle("local SCENE = " + lua(scene) + "\n" + RECORD)).split("FLECKS ")
    np.array([l.split() for l in text[0].splitlines()], np.float32).tofile(out + "/pieces.bin")
    open(out + "/flecks.json", "w").write(text[1])
    lines = storm.run(bundle(SHAPES)).splitlines()
    a = np.frombuffer(bytes.fromhex(lines[0]), np.uint8).reshape(256, 512)
    Image.fromarray(np.dstack([np.full_like(a, 255)] * 3 + [a])).save(out + "/picture.png")
    open(out + "/shapes.json", "w").write("[" + ",".join(lines[1:]) + "]")
    print(len(text[0].splitlines()) / len(scene["cams"]), "pieces a frame")

#!/usr/bin/env python3
"""Runs PlantLayer under the Luau command line tool in a made-up piece of the Elven Wood, with true shapes of that wood.

    python3 roblox/tools/grass/test_plant_layer.py [path to luau] [places.json: also write what stands round the middle]
"""
import json, pathlib, subprocess, sys, tempfile

HERE = pathlib.Path(__file__).resolve().parent
SHARED = HERE.parents[1] / "src/shared"
STUBS = (HERE / "test_meadow.py").read_text().split('STUBS = r"""', 1)[1].split('"""', 1)[0]

MORE = r"""
F.__sub = function(a, v) return cf(a.p - v, a.x, a.y, a.z) end
F.__add = function(a, v) return cf(a.p + v, a.x, a.y, a.z) end
do
	local old = Random.new
	Random = { new = function(seed)
		local r = old(seed)
		r.NextInteger = function(_, a, b) return a + math.floor(r.NextNumber() * (b - a + 1) * 0.999999) end
		return r
	end }
end
M.GetPivot = function(o) return o._.Pivot end
M.GetScale = function(o) return o._.Scale or 1 end
if not CFrame.identity then CFrame.identity = CFrame.new(0, 0, 0) end
os = { clock = real } -- the layer's own time for working things out counts here
local trees, grid = {}, {}
local descends = nil
workspace._.DescendantAdded = { Connect = function(_, fn) descends = fn return { Disconnect = function() descends = nil end } end }
"""

TESTS = r"""
local fails, checks = 0, 0
local function check(ok, what) checks += 1 if not ok then fails += 1 if fails < 25 then print("FAILED", what) end end end
local X, Z = -1100, 1700 -- replaced below by a spot deep in the Elven Wood
local Floor, Places = require(ReplicatedStorage.GrassWoodFloor), require(ReplicatedStorage.GrassWoodPlaces)
do -- the widest spot of the wood and the way out of it
	local best = 0
	for i = -40, 40 do for j = -10, 60 do
		local x, z = (i + 0.5) * 64, (j + 0.5) * 64
		local d = 0
		while d < 20 and Floor.woodAt(x + d * 64, z) == "Elven" and Floor.woodAt(x - d * 64, z) == "Elven" and Floor.woodAt(x, z + d * 64) == "Elven" and Floor.woodAt(x, z - d * 64) == "Elven" do d += 1 end
		if d > best then best, X, Z = d, x, z end
	end end
	print("middle", X, Z, "studs of wood round it", best * 64)
end
trees.path = inst("Part", "NoGrass", map)
trees.path._.Size, trees.path._.CFrame = v3(2000, 2, 8), CFrame.new(X, 0, Z + 20)
function M.GetPartBoundsInBox(_, at, size)
	local l = {}
	for i = (at.X - size.X / 2 - 30) // 64, (at.X + size.X / 2 + 30) // 64 do for j = (at.Z - size.Z / 2 - 30) // 64, (at.Z + size.Z / 2 + 30) // 64 do
		for _, p in grid[i * 4096 + j] or {} do
			local q = p.Position
			if p._.Parent and math.abs(q.X - at.X) <= (size.X + p.Size.X) / 2 and math.abs(q.Z - at.Z) <= (size.Z + p.Size.Z) / 2 then table.insert(l, p) end
		end
	end end
	if math.abs(at.Z - Z - 20) < size.Z / 2 + 4 then table.insert(l, trees.path) end
	return l
end
local rng = Random.new(5)
local function plantTree(x, z)
	local model = inst("Model", "ForestBirch2")
	model._.many = true
	local t = inst("Part", "Trunk", model)
	local h = 50 + 20 * rng:NextNumber()
	local turn = CFrame.Angles(0, rng:NextNumber() * 6.28, 0)
	t._.Size, t._.CFrame = v3(16, h, 16), CFrame.new(x, groundY(x, z) + h / 2, z) * turn
	model._.Pivot, model._.Scale = CFrame.new(x, groundY(x, z), z) * turn, h / 82
	local k = (x // 64) * 4096 + z // 64
	grid[k] = grid[k] or {}
	table.insert(grid[k], t)
	table.insert(trees, t)
	return t
end
for i = -22, 22 do for j = -22, 22 do
	local x, z = X + (i + rng:NextNumber() * 0.7) * 24, Z + (j + rng:NextNumber() * 0.7) * 24
	if math.abs(z - Z - 20) > 9 then plantTree(x, z) end
end end
local grounded = math.huge -- land to the east of this has not streamed in
local function ground(x, z) if x > grounded then return nil end return v3(x, groundY(x, z), z) end
Floor.start(ground, function(name) return name == "NoGrass" end)

-- the shapes as Studio has them
local source, rules, TRI = inst("Folder", "PlantShapes", ReplicatedStorage), inst("Folder", "PlantRecipes", ReplicatedStorage), {}
for _, s in SHAPES do
	local p = inst("MeshPart", s[1], source)
	p._.Size, p._.Transparency = v3(s[2], s[3], s[4]), 0
	p._.attributes.Middle = v3(s[5], s[6], s[7])
	TRI[s[1]] = s[8]
end
local RECIPE = {
	Wood = "Elven", Replaces = true, Edge = 90, Outside = 40,
	Shapes = { StarFlower1 = { Change = { 40, 85 }, Seen = 130 }, FlowerVineHang1 = { Change = { 60, 120 }, Seen = 200 }, FlowerVineHang2 = { Change = { 60, 120 }, Seen = 200 }, FlowerVineWrap1 = { Change = { 60, 120 }, Seen = 200 }, LanternFruit = { Change = { 60, 120 }, Seen = 200 } },
	Hosts = { ForestBirch2 = { { "bough", 0.3, 0.1, 0.2 }, { "bough", -0.3, 0.15, 0.25 }, { "bough", 0.1, 0.2, -0.35 }, { "bark", 0, -0.5, 0, 0 } } },
	Things = { Fallen = { { X + 30, Z - 30, 6, 1, 30 } } },
	Layers = {
		{ Kinds = { "StarFlower1", "StarFlower2" }, Cell = 5, Base = 0.45, Patch = 1.1, Scale = 24, Seed = 3, Path = 1.5, Room = 1.2, Clear = 0.5, Slope = true },
		{ Kinds = { "LilacFlower1", "LilacFlower2" }, Cell = 5, Base = 0.35, Patch = 1.1, Scale = 24, Seed = 8, Path = 1.5, Room = 1.2, Clear = 0.5, Slope = true },
		{ Kinds = { "PaleCap1", "PaleCap2" }, Cell = 4, Base = 0.08, Patch = 0.3, Scale = 12, Seed = 11, Path = 1, By = { Trunk = { 5, 0.5 } } },
		{ Kinds = { "PaleCap1" }, Cell = 2, Base = -1, By = { Fallen = { 4, 2 } }, Seen = 60 },
		{ Hook = "bough", Kinds = { "FlowerVineHang1", "FlowerVineHang2", "LanternFruit" }, Share = 0.5, Most = 2, Sway = 3 },
		{ Hook = "bark", Kinds = { "FlowerVineWrap1" }, Share = 0.5 },
	},
}
inst("ModuleScript", "Elven", rules)
loaders.Elven = function() return RECIPE end
inst("ModuleScript", "PlantLayer", ReplicatedStorage)
local Layer = require(ReplicatedStorage.PlantLayer)
check(Layer.start() == true, "it starts")
check(#Floor.plants("Elven", X // 16, Z // 16, {}) == 0, "the live floor leaves this wood to the recipe")

-- the rule by itself
local ask = nil
local function list(cx, cz)
	ask = Floor.world(cx, cz, 300, function() end)
	ask.deep = function(x, z) return Layer.depth(RECIPE, x, z) end
	return Layer.tile(RECIPE, cx, cz, ask, {})
end
local n, bad, why = 0, 0, { 0, 0, 0 }
for i = -6, 6 do for j = -6, 6 do
	local a, b = list(X // 16 + i, Z // 16 + j), list(X // 16 + i, Z // 16 + j)
	check(#a == #b, "the same every time")
	for k, q in a do
		n += 1
		local p = q.cf.Position
		if (p - b[k].cf.Position).Magnitude > 0 or q.shape ~= b[k].shape or q.scale ~= b[k].scale then bad += 1 end
		if math.abs(p.Z - Z - 20) < 4 then why[1] += 1 end
		if math.abs(p.Y - groundY(p.X, p.Z)) > 0.55 then why[2] += 1 end
		for _, t in trees do if (t.Position.X - p.X) ^ 2 + (t.Position.Z - p.Z) ^ 2 < 1 then why[3] += 1 end end
	end
end end
print("plants on 13 x 13 tiles", n, string.format("%.1f a tile", n / 169))
check(n > 800 and bad + why[1] + why[2] + why[3] == 0, `they stand on the ground, off the path and out of the trees: {bad}, {why[1]}, {why[2]}, {why[3]}`)
do -- the edge: how thick it grows, by studs inside (or outside) the outline
	local sum, count = {}, {}
	for _ = 1, 4000 do
		local x, z = X + 4600 * (rng:NextNumber() - 0.5), Z + 4600 * (rng:NextNumber() - 0.5)
		local here, best = Floor.woodAt(x, z) == "Elven", 1e9
		for i = x // 64 - 5, x // 64 + 5 do for j = z // 64 - 5, z // 64 + 5 do
			if (Floor.woodAt((i + 0.5) * 64, (j + 0.5) * 64) == "Elven") ~= here then
				local dx, dz = math.max(i * 64 - x, 0, x - i * 64 - 64), math.max(j * 64 - z, 0, z - j * 64 - 64)
				best = math.min(best, math.sqrt(dx * dx + dz * dz))
			end
		end end
		local d = math.clamp((if here then best else -best) // 20 * 20, -100, 140)
		sum[d], count[d] = (sum[d] or 0) + Layer.depth(RECIPE, x, z), (count[d] or 0) + 1
	end
	local text, last = {}, 0
	for d = -100, 140, 20 do
		local v = (sum[d] or 0) / (count[d] or 1)
		table.insert(text, string.format("%d: %.2f", d, v))
		check(v >= last - 0.02 and v - last < 0.3, "it grows thicker step by step at " .. d)
		last = v
	end
	print("share of the full density, by studs inside the edge ", table.concat(text, "  "))
	check(sum[-100] / count[-100] == 0 and last > 0.99, "nothing far outside, all of it deep inside")
end

-- living
local cam = workspace.CurrentCamera
local px, pz = X, Z
local times, was, worstJump, worstNew, lost, frame = {}, {}, 0, 0, 0, 0
local calm = true
local function tick(dt, vx, vz)
	px += (vx or 0) * dt pz += (vz or 0) * dt
	cam.CFrame = CFrame.new(px, groundY(px, pz) + 7, pz)
	clock += dt frame += 1
	local m0 = Layer.stats().made
	local t0 = real()
	for fn in beats do fn(dt) end
	table.insert(times, (real() - t0) * 1000)
	local m1 = Layer.stats().made
	if calm then worstNew = math.max(worstNew, m1 - m0) end
	local now = {}
	Layer.each(function(q)
		local part, spec = q.parts[1], q.specs[1]
		for i, p in q.parts do
			if p.Position.Y < -1000 or p._.gone then lost += 1 end
			if (p.Size - q.specs[i].size * q.scale).Magnitude > 0.001 then lost += 1 end
		end
		local top = (part.CFrame * (v3() - spec.middle * q.scale)).Y - q.cf.Position.Y -- the foot, over where it belongs
		local seen = if q.hook then 1 - part._.Transparency else nil
		now[q] = { top, seen, q.level }
		if calm then
			local o = was[q]
			if q.hook then
				local from = if o then o[2] else 0
				worstJump = math.max(worstJump, math.abs(seen - from) * 0.5)
			elseif o then
				if o[3] == q.level then worstJump = math.max(worstJump, math.abs(top - o[1]) / 3) end
			elseif top > -0.15 then lost += 1 print("stood at once", q.shape, top) end
		end
	end)
	if calm then
		for q, o in was do
			if not now[q] and (if q.hook then o[2] > 0.35 else o[1] > -0.3) then lost += 1 print("gone at once", q.shape, o[1], o[2]) end
		end
	end
	was = now
end
local function go(seconds, vx, vz, dt) for _ = 1, seconds / (dt or 1 / 60) do tick(dt or 1 / 60, vx, vz) end end
local function report(what)
	table.sort(times)
	local s, tri = Layer.stats(), 0
	local per, far, wrong, twice, at = { near = 0, mid = 0, far = 0 }, 0, 0, 0, {}
	Layer.each(function(q)
		per[q.level] += 1
		for _, spec in q.specs do tri += TRI[spec.part.Name] or 0 end
		local p = q.cf.Position
		local d = math.sqrt((p.X - px) ^ 2 + (p.Z - pz) ^ 2)
		far = math.max(far, d)
		if d < 30 and q.level ~= "near" or d > 140 and q.level == "near" then wrong += 1 end
		local k = q.shape .. math.round(p.X * 50) .. "/" .. math.round(p.Z * 50)
		if at[k] then twice += 1 end
		at[k] = true
	end)
	print(string.format("%s: %d plants (near %d, middle %d, far %d), %d parts of %d made, %dk triangles, farthest %d, factor %.2f, %d of %d tiles waiting; script middle %.2f ms, 99 of 100 below %.2f, longest %.2f",
		what, s.shown, per.near, per.mid, per.far, s.parts, s.made, tri // 1000, far, s.factor, s.waiting, s.tiles, times[#times // 2], times[math.floor(#times * 0.99)], times[#times]))
	check(wrong == 0, what .. ": each in the version of its distance: " .. wrong)
	check(twice == 0, what .. ": none twice: " .. twice)
	check(lost == 0, what .. ": no part missing, none coming or going at once: " .. lost)
	table.clear(times)
	lost = 0
	return s, per
end
calm = false
tick(1 / 60) go(6)
local s = report("arrived")
check(s.shown > 500 and s.waiting == 0, "the wood is full six seconds after arriving")
calm = true was = {} Layer.each(function(q) was[q] = { 0, 1, q.level } end)
go(4)
local a = Layer.stats() go(3) local b = Layer.stats()
report("standing still")
check(a.shown == b.shown and a.made == b.made, `nothing changes while standing still: {a.shown}, {b.shown}`)
go(8, 16, 0) report("walking, 16 studs a second")
go(8, 0, 30) report("running, 30")
go(6, -62, 0) report("riding, 62")
go(3, -62, 0, 1 / 24) report("riding with 24 frames a second")
local walked = Layer.stats()
go(6) s = report("stopped")
check(s.waiting == 0, "all worked out")
print(string.format("largest step of one frame %.2f of a studs' third, most new parts in a frame %d", worstJump, worstNew))
check(worstNew <= Layer.CFG.New + 3, "few new parts in a frame: " .. worstNew)
-- what lies there by the recipe
calm = false px, pz = X, Z go(3)
local beside = 0
Layer.each(function(q) local p = q.cf.Position if q.seen == 60 and (p.X - X - 30) ^ 2 + (p.Z - Z + 30) ^ 2 < 144 then beside += 1 end end)
check(beside >= 5, "it comes up along what has fallen: " .. beside)
-- what hangs
local vines, high = 0, 0
Layer.each(function(q) if q.hook then vines += 1 if q.sway and q.cf.Position.Y > groundY(q.cf.Position.X, q.cf.Position.Z) + 10 then high += 1 end end end)
print("hanging and wound", vines, "of them high up", high)
check(vines > 40 and high > 15, "the trees carry their vines and lanterns")
do -- exact places, an outline of its own, and wound shapes as wide as the trunk
	local r = { Wood = "Own", Cells = string.format("%d:%d+4;%d:%d+4", X // 64, Z // 64 - 2, X // 64 + 1, Z // 64 - 2), Edge = 1, Outside = 0, Hosts = { ForestOak1 = { { "bark", 0, -0.5, 0, 0 } } },
		Shapes = { FlowerVineWrap1 = { Wraps = 2 } },
		Layers = { { Kinds = { "StarFlower1" }, Places = { { X + 5, Z - 7, nil, 90 }, { X + 6, Z - 7, 44 } } }, { Hook = "bark", Kinds = { "FlowerVineWrap1" } } } }
	check(Layer.depth(r, X + 32, Z) > 0 and Layer.depth(r, X - 64 * 3, Z) == 0, "a wood with its own outline")
	local world = Floor.world(X // 16, (Z - 7) // 16, 300, function() end)
	world.deep = function() return 1 end
	world.tree = Floor.tree
	local h = { name = "ForestOak1", cf = CFrame.new(X + 8, 60, Z - 12), size = v3(34.2, 44.1, 50.3) * 1.5, foot = CFrame.new(X + 8, 30, Z - 12), k = 1.5 }
	local l = Layer.tile(r, X // 16, (Z - 7) // 16, world, { h })
	check(#l == 3, "two exact places and one wound shape: " .. #l)
	local one, two, wrap = l[1], l[2], l[3]
	if wrap then
		check(math.abs(one.cf.Position.Y - groundY(X + 5, Z - 7)) < 0.01 and two.cf.Position.Y == 44, "on the ground, or as high as it says")
		local foot = wrap.cf.Position
		check(foot.Y == 30 and math.abs(foot.X - (X + 8 + 0.367 * 1.5)) < 0.01 and math.abs(foot.Z - (Z - 12 + 0.189 * 1.5)) < 0.01, `it starts at the trunk's foot: {foot.X - X}, {foot.Y}`)
		check(wrap.scale > 1.6 and wrap.scale < 1.9, "as wide as the trunk: " .. wrap.scale)
	end
	-- the woods' additions: Foot, Grow, Long, HostSize, Rim, Keep, Sink, Along, Tint
	local cx, cz = X // 16, (Z - 7) // 16
	r.Hosts, r.Foot, r.Long = { ForestOak1 = { { "a", 0.1, 0.2, -0.1 }, { "b", 0, 0.1, 0 }, { "c", 0, 0.1, 0, 90 }, { "d", 0, 0.012, 0 } } }, true, { FlowerVineHang1 = 12, FlowerVineHang2 = 40 }
	r.Layers = { { Hook = "a", Kinds = { "FlowerVineHang2" }, Size = { 1, 1 } }, { Hook = "b", Kinds = { "FlowerVineHang2", "FlowerVineHang1" }, Size = { 1, 1 } }, { Hook = "c", Kinds = { "LanternFruit" }, Grow = true, Size = { 1, 1 } }, { Hook = "d", Kinds = { "FlowerVineHang1" }, Size = { 1, 1 } } }
	h.foot, h.k = CFrame.new(X + 8, groundY(X + 8, Z - 12), Z - 12), 2
	l = Layer.tile(r, cx, cz, world, { h })
	local function room(q) return q.cf.Position.Y - groundY(q.cf.Position.X, q.cf.Position.Z) end
	check(l[1] and l[1].shape == "FlowerVineHang2" and math.abs(l[1].cf.Position.X - (X + 8 + 20)) < 0.01 and math.abs(l[1].cf.Position.Z - (Z - 12 - 20)) < 0.01, "a point from the foot, in studs of its tree")
	check(l[1] and 40 * l[1].scale <= room(l[1]) - 1 and l[1].scale >= 0.55, "too long: a little smaller")
	check(l[2] and l[2].shape == "FlowerVineHang1" and l[2].scale == 1, "too long: the shorter kind")
	check(l[3] and l[3].shape == "LanternFruit" and l[3].scale == 2 and #l == 3, "it grows with its tree, and where nothing fits nothing hangs")
	h.foot, h.k = nil, nil
	r.Foot, r.Long, r.Hosts = nil, nil, { ForestOak1 = { { "v", 0, 0, 0 } } }
	r.Layers = { { Hook = "v", Kinds = { "FlowerVineWrap1" }, HostSize = 44.1, Size = { 1, 1 } } }
	l = Layer.tile(r, cx, cz, world, { h })
	check(l[1] and l[1].scale == 1.5 and l[1].cf.Position.Y == 60, "HostSize: the size of the part it was made for, points in its box")
	r.Layers = { { Hook = "v", Kinds = { "FlowerVineWrap1" }, Rim = { 0.5, 0.9 } } }
	world.deep = function() return 0.45 end
	check(#Layer.tile(r, cx, cz, world, { h }) == 0, "Rim: not yet this near the edge")
	world.deep = function() return 1 end
	check(#Layer.tile(r, cx, cz, world, { h }) == 1, "Rim: complete inside")
	local mid = { (cx + 0.5) * 16, (cz + 0.5) * 16 }
	world.things = function(tx, tz, g) return if g == "Circle" and tx == cx and tz == cz then { { x = mid[1], z = mid[2] } } else {} end
	world.path = function(x, z) return z - cz * 16 + 3 end -- a path along x
	r.Layers = { { Around = "Circle", Ring = true, Radius = 0, Count = 1, Keep = 6, Kinds = { "LanternFruit" }, Slope = true, Sink = 0.5, Size = { 1, 1 } }, { Kinds = { "StarFlower1" }, Cell = 1.5, Base = 2, Sink = 0.25, Along = "Path", Tint = { { 255, 0, 0 }, { 0, 0, 0 } } } }
	l = Layer.tile(r, cx, cz, world, {})
	local near, off, sunk = 99, 0, 0
	for i, q in l do
		local p = q.cf.Position
		if i == 1 then check(q.shape == "LanternFruit" and math.abs(p.Y - groundY(p.X, p.Z) + 0.5) < 0.01, "a ring in one piece, sunk in") continue end
		near = math.min(near, math.sqrt((p.X - mid[1]) ^ 2 + (p.Z - mid[2]) ^ 2))
		off = math.max(off, math.abs(q.cf.LookVector.X) + math.abs(q.cf.LookVector.Z) - 1, math.min(math.abs(q.cf.RightVector.X), math.abs(q.cf.RightVector.Z)))
		sunk = math.max(sunk, math.abs(p.Y - groundY(p.X, p.Z) + 0.25))
	end
	check(#l > 20 and near >= 6 and sunk < 0.01 and off < 0.15, `Keep, Sink, Along: {#l} plants, nearest {near}, {sunk}, {off}`)
end
-- something arrives: what stays the same stays standing
local stood = {} Layer.each(function(q) stood[q] = true end)
Layer.forget(px - 400, pz - 400, px + 400, pz + 400)
go(4)
local kept, all = 0, 0 for q in stood do all += 1 if q.level then kept += 1 end end
check(kept == all, `worked out again, nothing moved: {kept} of {all}`)
report("worked out again")
-- a tree streams in on top of flowers
local target = nil
Layer.each(function(q) if not q.hook and not target and string.find(q.shape, "Flower") and (q.cf.Position - v3(px, 0, pz)).Magnitude < 40 then target = q end end)
if target then
	local t = plantTree(target.cf.Position.X, target.cf.Position.Z)
	descends(t)
	go(3)
	check(not target.level, "the flower under a new tree is gone")
	report("a tree arrived")
end
-- limits
Layer.setQuality("Lowest") go(14)
s = report("Lowest") check(s.shown <= 420, "the limit on Lowest: " .. s.shown)
Layer.setQuality("High") go(4)
-- land that comes later
calm = false
px, pz = X - 320, Z - 200
grounded = px + 10
go(3) local before = Layer.stats().shown
grounded = math.huge
calm = true was = {} Layer.each(function(q) was[q] = { 0, 1, q.level } end)
go(14) s = report("land that came later")
check(s.shown > before * 1.3, `it fills as soon as the land is there: {before}, {s.shown}`)
-- out of the wood
calm = false
px = X + 4000 go(3)
check(Layer.stats().shown == 0 and Layer.stats().parts == 0, "nothing stands outside: " .. Layer.stats().shown)
px, pz = X, Z go(3)
if DRAW then
	local rows = {}
	Layer.each(function(q)
		local p, x, y = q.cf.Position, q.cf.x, q.cf.y
		table.insert(rows, string.format('["%s","%s",%.3f,%.3f,%.3f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f]', q.shape, q.level, p.X - X, p.Y, p.Z - Z, x.X, x.Y, x.Z, y.X, y.Y, y.Z, q.scale))
	end)
	print("ROWS[" .. table.concat(rows, ",") .. "]")
end
Layer.stop()
check(next(beats) == nil, "stopped")
Floor.Changed = nil
check(#warned == 0, "no warnings")
print(`{checks} checks, {fails} failed`)
if fails > 0 then error("failed") end
"""


def main() -> None:
    luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
    rows = json.loads((HERE / "plant_shapes_sample.json").read_text())
    shapes = "local SHAPES = {" + ",".join('{"%s",%s}' % (r[0], ",".join(str(v) for v in r[1:])) for r in rows) + "}\n"
    out = [STUBS, MORE, shapes]
    for name in ["GrassWoodPlaces", "GrassWoodFloor", "PlantLayer"]:
        code = (SHARED / f"{name}.lua").read_text().replace("--!native", "").replace("--!strict", "")
        made = "" if name == "PlantLayer" else f'inst("ModuleScript", "{name}", ReplicatedStorage)\n'
        out.append(f"{made}loaders.{name} = function()\n{code}\nend\n")
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as f:
        f.write("--!optimize 2\n" + "\n".join(out) + f"\ndo\nlocal DRAW = {str(len(sys.argv) > 2).lower()}\n" + TESTS + "\nend\n")
    run = subprocess.run([luau, "-O2", "--codegen", f.name], capture_output=True, text=True)
    text = run.stdout + run.stderr
    if len(sys.argv) > 2 and "ROWS" in text:
        pathlib.Path(sys.argv[2]).write_text(text.split("ROWS", 1)[1].split("\n", 1)[0])
    print("\n".join(l for l in text.splitlines() if not l.startswith("ROWS")))
    sys.exit(run.returncode)


main()

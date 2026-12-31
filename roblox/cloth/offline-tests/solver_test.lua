-- Offline checks for ClothSolver: run with `luau offline-tests/solver_test.lua` from roblox/cloth.
local Solver = require("../ClothSolver")
local cfg = { Gravity = 60, Damping = 1.2, Drag = 2.5, Iterations = 3, Stretch = 1, Bend = 0.4, Step = 1 / 60, MaxSteps = 3, Teleport = 12, MaxStretch = 1.08 }
local cols, rows = 5, 7
local function rest(origin)
	local r = {}
	for row = 1, rows do for col = 1, cols do
		r[(row - 1) * cols + col] = origin + vector.create((col - 3) * 0.45, -(row - 1) * 0.55, 0)
	end end
	return r
end
local function pinsAt(origin)
	local p = {}
	for col = 1, cols do p[col] = origin + vector.create((col - 3) * 0.45, 0, 0) end
	return p
end
local failed = 0
local function check(name, ok, detail)
	print((ok and "ok   " or "FAIL ") .. name .. (detail and ("  " .. detail) or ""))
	if not ok then failed += 1 end
end
local function longest(cloth)
	local worst = 0
	for row = 2, rows do for col = 1, cols do
		local i = (row - 1) * cols + col
		worst = math.max(worst, vector.magnitude(cloth.pos[i] - cloth.pos[i - cols]) / cloth.down[i])
	end end
	return worst
end
local calm = { wind = vector.create(0, 0, 0), capsules = {}, flutter = 0 }

-- 1. hanging still stays still and keeps its length
local o = vector.create(0, 10, 0)
local cloth = Solver.new(rest(o), cols, rows, cfg)
for _ = 1, 240 do Solver.step(cloth, pinsAt(o), 1 / 60, calm) end
local tip = cloth.pos[cols * rows - 2]
check("hangs straight down", math.abs(tip.X) < 0.05 and math.abs(tip.Z) < 0.05, tostring(tip))
check("links keep their length", longest(cloth) < 1.06, string.format("%.3f", longest(cloth)))

-- 2. running forward (-Z) at 16 studs/s streams the cloth behind (+Z)
for n = 1, 180 do Solver.step(cloth, pinsAt(o + vector.create(0, 0, -16 * n / 60)), 1 / 60, calm) end
local last = o + vector.create(0, 0, -16 * 3)
tip = cloth.pos[cols * rows - 2]
check("streams behind a runner", tip.Z - last.Z > 0.6, string.format("trail %.2f studs", tip.Z - last.Z))
check("no stretch while running", longest(cloth) < 1.12, string.format("%.3f", longest(cloth)))

-- 3. wind blows it downwind and it settles (no growing energy)
cloth = Solver.new(rest(o), cols, rows, cfg)
local windy = { wind = vector.create(14, 0, 0), capsules = {}, flutter = 0.25 }
local maxSpeed = 0
for n = 1, 600 do
	Solver.step(cloth, pinsAt(o), 1 / 60, windy)
	if n > 300 then
		for i = cols + 1, cols * rows do maxSpeed = math.max(maxSpeed, vector.magnitude(cloth.pos[i] - cloth.prev[i]) * 60) end
	end
end
tip = cloth.pos[cols * rows - 2]
check("leans downwind", tip.X > 0.5, string.format("%.2f", tip.X))
check("stays bounded in wind", maxSpeed < 14, string.format("peak %.1f studs/s", maxSpeed))

-- 4. a body behind it: no point ends inside the capsule
cloth = Solver.new(rest(o), cols, rows, cfg)
local body = { wind = vector.create(0, 0, -20), capsules = { { a = vector.create(0, 6, -0.7), b = vector.create(0, 10, -0.7), radius = 0.6 } }, flutter = 0 }
local inside = 0
for n = 1, 300 do
	Solver.step(cloth, pinsAt(o), 1 / 60, body)
end
for i = cols + 1, cols * rows do
	local p = cloth.pos[i]
	local y = math.clamp(p.Y, 6, 10)
	if vector.magnitude(p - vector.create(0, y, -0.7)) < 0.59 then inside += 1 end
end
check("pushed off the body", inside == 0, inside .. " points inside")

-- 5. teleport re-hangs instead of whipping
Solver.step(cloth, pinsAt(o + vector.create(500, 0, 0)), 1 / 60, calm)
check("teleport re-hangs", longest(cloth) < 1.01 and math.abs(cloth.pos[cols * rows].X - 500 - 0.9) < 0.01)

-- 6. a long frame does not explode
cloth = Solver.new(rest(o), cols, rows, cfg)
Solver.step(cloth, pinsAt(o + vector.create(0, 0, -3)), 0.5, calm)
check("long frame is safe", longest(cloth) < 1.09, string.format("%.3f", longest(cloth)))

-- 7. cost
-- a hard sidestep (the body moves along X) must not wrap a cape round to the chest (-Z of its pins)
do
	local c = Solver.new(rest(o), cols, rows, cfg)
	local back = {}
	for col = 1, cols do back[col] = vector.create(0, 0, 1) end
	local worst = 0
	for n = 1, 180 do
		local at = o + vector.create(14 * n / 60, 0, math.sin(n / 9) * 0.6)
		Solver.step(c, pinsAt(at), 1 / 60, { wind = vector.create(0, 0, -10), capsules = {}, flutter = 0.3, outward = back, inward = 0.08 })
		for i = cols + 1, cols * rows do worst = math.min(worst, c.pos[i].Z - at.Z) end
	end
	check("stays behind the back", worst > -0.12, string.format("deepest %.3f", worst))
end

-- a leg swinging back and forth behind the hips (a block) must never be inside the cloth
do
	local c = Solver.new(rest(o), cols, rows, cfg)
	local back = {}
	for col = 1, cols do back[col] = vector.create(0, 0, 1) end
	local inside, deepest = 0, 0
	for n = 1, 240 do
		local at = o + vector.create(0, 0, -3 * math.min(n, 120) / 60) -- a slow walk, then standing: the cape hangs on the legs
		local swing = math.sin(n / 6) * 0.9 -- radians of leg swing
		local hip = at + vector.create(0.5, -2, -0.6)
		local y = vector.create(0, math.cos(swing), math.sin(swing))
		local z = vector.create(0, -math.sin(swing), math.cos(swing))
		local box = { centre = hip - y * 1.0, x = vector.create(1, 0, 0), y = y, z = z, half = vector.create(0.57, 1.0, 0.57) }
		Solver.step(c, pinsAt(at), 1 / 60, { wind = vector.zero, capsules = {}, flutter = 0.3, outward = back, inward = 0.08, boxes = { box } })
		for i = cols + 1, cols * rows do
			local rel = c.pos[i] - box.centre
			local dx, dy, dz = math.abs(vector.dot(rel, box.x)), math.abs(vector.dot(rel, box.y)), math.abs(vector.dot(rel, box.z))
			local depth = math.min(0.57 - dx, 1.0 - dy, 0.57 - dz)
			if depth > 0.05 then inside += 1 deepest = math.max(deepest, depth) end
		end
	end
	check("never inside a swinging leg", inside == 0, string.format("%d point-frames inside, deepest %.3f", inside, deepest))
end

-- 8. a split (a column given twice at one place, as in the hunters' coat vents) opens when its two panels pull apart
do
	local xs = { -1, 0, 0, 1 }
	local r, n = {}, 4
	for row = 1, 4 do for col = 1, n do r[(row - 1) * n + col] = o + vector.create(xs[col], -(row - 1) * 0.5, 0) end end
	local c = Solver.new(r, n, 4, cfg)
	local spread = {}
	for col = 1, n do spread[col] = o + vector.create(xs[col] + (col <= 2 and -0.4 or 0.4), 0, 0) end
	for _ = 1, 240 do Solver.step(c, spread, 1 / 60, calm) end
	local gap = vector.magnitude(c.pos[3 * n + 3] - c.pos[3 * n + 2])
	check("a split opens", gap > 0.6, string.format("hem gap %.2f studs", gap))
end

-- 9. a cape rests over a tail: every point beside or behind it ends on its far side, standing still and running
do
	local back = {}
	for col = 1, cols do back[col] = vector.create(0, 0, 1) end
	for _, speed in ipairs({ 0, 20 }) do
		local c = Solver.new(rest(o), cols, rows, cfg)
		local pierced, longestLink = 0, 0
		for n = 1, 240 do
			local at = o + vector.create(0, 0, -speed * n / 60)
			local tail = Solver.tailBlocks(at + vector.create(0, -1.5, -0.1), vector.create(1, 0, 0), vector.create(0, 1, 0), vector.create(0, 0, 1),
				vector.create(-0.3, -1.6, 0), vector.create(0.6, 0.1, 1.0))
			Solver.step(c, pinsAt(at), 1 / 60, { wind = vector.zero, capsules = {}, flutter = 0.3, outward = back, inward = 0.08, boxes = tail })
			if n > 60 then
				for i = cols + 1, cols * rows do
					for _, box in ipairs(tail) do
						local rel = c.pos[i] - box.centre
						if math.abs(rel.x) < box.half.x - 0.02 and math.abs(rel.y) < box.half.y - 0.02 and rel.z < box.half.z - 0.02 then pierced += 1 end
					end
				end
				longestLink = math.max(longestLink, longest(c))
			end
		end
		check(string.format("rests over a tail at %d studs/s", speed), pierced == 0, string.format("%d points on the wrong side, longest link x%.2f", pierced, longestLink))
	end
end

-- 10. a cloak laid over a skirt: outside it everywhere, also between the points, pinned row untouched, and back again once the skirt has gone
do
	local right, down, out, gap = vector.create(1, 0, 0), vector.create(0, -1, 0), vector.create(0, 0, 1), 0.18
	local function sheet(c, r, wide, long, z)
		local list = {}
		for row = 0, r - 1 do for col = 0, c - 1 do table.insert(list, vector.create((col / (c - 1) - 0.5) * wide, -row / (r - 1) * long, z(col, row))) end end
		return list
	end
	local function ripple(col, row) return 0.3 * math.sin(col * 1.7 + row) end
	local skirt, lift = sheet(9, 6, 2.4, 3, ripple), {}
	for i, p in ipairs(skirt) do skirt[i] = p + down * 0.8 end -- it hangs from the belt, the cloak from the shoulders
	local cloak = sheet(cols, rows, 2, 4, function() return 0 end)
	local pinned = cloak[2]
	Solver.lay(cloak, cols, rows, skirt, 9, 6, right, down, out, gap, lift, 0)
	-- laid a second time it has nothing left to move: every place where they cover each other already keeps the gap
	local again, moved = table.clone(cloak), 0
	Solver.lay(again, cols, rows, skirt, 9, 6, right, down, out, gap, {}, 0)
	for i, p in ipairs(again) do moved = math.max(moved, vector.magnitude(p - cloak[i])) end
	check("a cloak lies over the skirt", moved < 0.02 and cloak[2] == pinned, string.format("%.3f studs short", moved))
	for _ = 1, 120 do
		cloak = sheet(cols, rows, 2, 4, function() return 0 end)
		Solver.lay(cloak, cols, rows, sheet(9, 6, 2.4, 3, function() return -2 end), 9, 6, right, down, out, gap, lift, 0.9)
	end
	local left = 0
	for i = cols + 1, cols * rows do left = math.max(left, cloak[i].z) end
	check("and sinks back without it", left < 0.02, string.format("%.3f studs left", left))
end

local t0 = os.clock()
for _ = 1, 6000 do Solver.step(cloth, pinsAt(o), 1 / 60, body) end
print(string.format("cost: %.1f microseconds per cloth per frame (5x7, 3 passes, 1 capsule)", (os.clock() - t0) / 6000 * 1e6))
if failed > 0 then error(failed .. " checks failed") end

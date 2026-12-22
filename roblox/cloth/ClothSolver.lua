--!strict
-- ClothSolver: the cloth mathematics, free of any instance: a grid of points hung from a pinned top row.
-- Dependencies: the Luau vector library only (so it also runs in the offline tests).
-- Public API: ClothSolver.new(rest, cols, rows, cfg) -> Cloth, ClothSolver.step(cloth, pins, dt, env), ClothSolver.hang(cloth, pins),
-- ClothSolver.tailBlocks(origin, x, y, z, lo, hi) -> { Box }

local ClothSolver = {}

export type Config = {
	Gravity: number, -- studs/s^2, downward
	Damping: number, -- share of its velocity against its own pin lost per second (its swing, not the body's walk)
	Drag: number, -- how hard the air drags the cloth along (per second)
	Iterations: number, -- constraint passes per substep
	Stretch: number, -- 0..1 how fully a link is pulled back to its length per pass
	Bend: number, -- 0..1 how strongly a point is kept from folding onto the one two rows up
	Fold: number?, -- 0..1 the length two links in a row keep at least, against folding (Bend)
	Step: number, -- about how long a substep is, seconds; every frame gets at least one
	MaxSteps: number, -- substeps per frame at most; the rest of the time is dropped
	Teleport: number, -- studs a pin may jump in one frame before the cloth is re-hung
	MaxStretch: number, -- a link is never left longer than this many times its length
}
export type Capsule = { a: vector, b: vector, radius: number }
-- outward: optional, one unit vector per column pointing away from the body; no point may go further than `inward` studs
-- to the body's side of its own pin. This is what stops a cape wrapping round to the chest in a hard sidestep.
-- boxes: optional solid blocks (limbs with their armour). A point whose outward line runs through a block is moved out
-- of its far face, so a sheet can never end up inside a leg or on the body's side of it. Needs `outward`.
-- late: capsules checked on the last pass only (many small ones, such as the points of a cloth worn underneath).
-- fall: optional, one vector per column: which way it falls and how hard (1 = Gravity), instead of straight down.
-- Blocks are also a last-pass check: they have the final word, the capsules shape the drape on the way there.
export type Box = { centre: vector, x: vector, y: vector, z: vector, half: vector }
export type Env = { wind: vector, capsules: { Capsule }, flutter: number, outward: { vector }?, inward: number?, boxes: { Box }?, late: { Capsule }?, fall: { vector }? }
export type Cloth = {
	cols: number,
	rows: number,
	pos: { vector },
	prev: { vector },
	down: { number }, -- rest length to the point above
	across: { number }, -- rest length to the point to the right
	offset: { vector }, -- rest position relative to its column's pin
	cfg: Config,
	last: number, -- how long the last substep was, seconds
	clock: number,
}

local UP = vector.create(0, 1, 0)

local function at(cloth: Cloth, col: number, row: number): number
	return (row - 1) * cloth.cols + col
end

-- rest: positions in any one frame, row by row (row 1 is the pinned edge).
function ClothSolver.new(rest: { vector }, cols: number, rows: number, cfg: Config): Cloth
	local cloth: Cloth = {
		cols = cols, rows = rows, pos = table.clone(rest), prev = table.clone(rest),
		down = {}, across = {}, offset = {}, cfg = cfg, last = cfg.Step, clock = 0,
	}
	for row = 1, rows do
		for col = 1, cols do
			local i = at(cloth, col, row)
			cloth.down[i] = row > 1 and vector.magnitude(rest[i] - rest[i - cols]) or 0
			-- a split (coat vent): two columns pinned at one point are never tied across, however far apart they hang
			local split = col < cols and vector.magnitude(rest[col + 1] - rest[col]) < 1e-4
			cloth.across[i] = (col < cols and not split) and vector.magnitude(rest[i + 1] - rest[i]) or 0
			cloth.offset[i] = rest[i] - rest[col]
		end
	end
	return cloth
end

-- Puts the cloth back in its rest shape under the pins, at rest (after a teleport or a respawn).
function ClothSolver.hang(cloth: Cloth, pins: { vector })
	for row = 1, cloth.rows do
		for col = 1, cloth.cols do
			local i = at(cloth, col, row)
			local p = pins[col] + cloth.offset[i]
			cloth.pos[i], cloth.prev[i] = p, p
		end
	end
end

local function link(pos: { vector }, i: number, j: number, length: number, share: number, iPinned: boolean)
	local delta = pos[j] - pos[i]
	local dist = vector.magnitude(delta)
	if dist < 1e-5 then return end
	local fix = delta * ((dist - length) / dist * share)
	if iPinned then
		pos[j] -= fix
	else
		pos[i] += fix * 0.5
		pos[j] -= fix * 0.5
	end
end

local function pushOut(p: vector, capsule: Capsule): vector
	local axis = capsule.b - capsule.a
	local len2 = vector.dot(axis, axis)
	local t = len2 > 0 and math.clamp(vector.dot(p - capsule.a, axis) / len2, 0, 1) or 0
	local nearest = capsule.a + axis * t
	local away = p - nearest
	local dist = vector.magnitude(away)
	if dist >= capsule.radius then return p end
	if dist < 1e-4 then return nearest + UP * capsule.radius end
	return nearest + away * (capsule.radius / dist)
end

-- How far along `dir` from `p` the far face of the box lies, or nil when the line misses the box or the box is wholly behind.
local function exitDistance(p: vector, dir: vector, box: Box): number?
	local rel = p - box.centre
	local beside = rel - dir * vector.dot(rel, dir)
	if vector.dot(beside, beside) > vector.dot(box.half, box.half) then return nil end -- the line passes well clear of it
	local near, far = -math.huge, math.huge
	local half = box.half
	for axis = 1, 3 do
		local unit = (axis == 1 and box.x) or (axis == 2 and box.y) or box.z
		local extent = (axis == 1 and half.x) or (axis == 2 and half.y) or half.z
		local offset, slope = vector.dot(rel, unit), vector.dot(dir, unit)
		if math.abs(slope) < 1e-5 then
			if math.abs(offset) > extent then return nil end
		else
			local t1, t2 = (-extent - offset) / slope, (extent - offset) / slope
			if t1 > t2 then t1, t2 = t2, t1 end
			near, far = math.max(near, t1), math.min(far, t2)
			if near > far then return nil end
		end
	end
	if far <= 0 or far == math.huge then return nil end
	return far
end

-- A tail as solid blocks, so cloth comes to rest over it instead of being pushed to whichever side is nearest.
-- lo, hi: its reach along x (right), y (up), z (away from the back) from `origin`. A tail leaves the hips at its top
-- and stands off within a hand's width, so a shallow block sits over the full one: the cloth slopes over it like a tent.
-- The sides get TAIL_SIDE studs extra, because only the points of the cloth are tested, not the cloth between them.
local TAIL_BLOCKS = { { height = 0.12, depth = 0.65 }, { height = 0.88, depth = 1 } }
local TAIL_SIDE, TAIL_BACK = 0.15, 0.08
function ClothSolver.tailBlocks(origin: vector, x: vector, y: vector, z: vector, lo: vector, hi: vector): { Box }
	local list: { Box } = {}
	local top = hi.y
	for _, share in ipairs(TAIL_BLOCKS) do
		local height, depth = (hi.y - lo.y) * share.height, (hi.z - lo.z) * share.depth + TAIL_BACK
		table.insert(list, {
			centre = origin + x * ((lo.x + hi.x) / 2) + y * (top - height / 2) + z * (lo.z + depth / 2),
			x = x, y = y, z = z, half = vector.create((hi.x - lo.x) / 2 + TAIL_SIDE, height / 2, depth / 2),
		})
		top -= height
	end
	return list
end

local function substep(cloth: Cloth, pins: { vector }, h: number, env: Env)
	local cfg, cols, rows, pos, prev = cloth.cfg, cloth.cols, cloth.rows, cloth.pos, cloth.prev
	local pace, calm = h / cloth.last, math.min(1, cfg.Damping * h)
	cloth.last = h
	local pull = cfg.Gravity * h * h
	local down, falls = vector.create(0, -pull, 0), env.fall
	cloth.clock += h
	local outward, slack = env.outward, env.inward or 0
	local boxes = env.boxes
	local with: { vector } = table.create(cols) -- how far each column's pin moves in this substep
	for col = 1, cols do
		with[col] = pins[col] - pos[col]
		pos[col], prev[col] = pins[col], pins[col]
	end
	for i = cols + 1, cols * rows do
		local p = pos[i]
		local velocity = (p - prev[i]) * pace
		velocity += (with[(i - 1) % cols + 1] - velocity) * calm
		-- the air: cloth is dragged toward the wind's own speed, a little unevenly so it ripples
		local ripple = 1 + env.flutter * math.sin(cloth.clock * 7.3 + i * 1.7)
		local air = (env.wind * ripple - velocity / h) * math.min(1, cfg.Drag * h)
		prev[i] = p
		pos[i] = p + velocity + (if falls then falls[(i - 1) % cols + 1] * pull else down) + air * h
	end
	local late = env.late
	for pass = 1, cfg.Iterations do
		local last = pass == cfg.Iterations
		for row = 2, rows do
			for col = 1, cols do
				local i = at(cloth, col, row)
				link(pos, i - cols, i, cloth.down[i], cfg.Stretch, row == 2)
				if col < cols and cloth.across[i] > 0 then link(pos, i, i + 1, cloth.across[i], cfg.Stretch, false) end -- 0 = a split (coat vents)
				if row > 2 and cfg.Bend > 0 then
					-- keep some distance to the point two rows up, so the cloth does not fold flat on itself
					local top = i - 2 * cols
					local delta = pos[i] - pos[top]
					local dist = vector.magnitude(delta)
					local least = (cloth.down[i] + cloth.down[i - cols]) * (cfg.Fold or 0.8)
					if dist > 1e-5 and dist < least then
						pos[i] += delta * ((least - dist) / dist * cfg.Bend)
					end
				end
			end
		end
		for i = cols + 1, cols * rows do
			local p = pos[i]
			for _, capsule in ipairs(env.capsules) do
				p = pushOut(p, capsule)
			end
			if outward then
				local col = (i - 1) % cols + 1
				local depth = vector.dot(p - pos[col], outward[col]) + slack
				if depth < 0 then p -= outward[col] * depth end
				if last and late then
					for _, capsule in ipairs(late) do
						p = pushOut(p, capsule)
					end
				end
				if last and boxes then
					for _, box in ipairs(boxes) do
						local out = exitDistance(p, outward[col], box)
						if out then p += outward[col] * out end
					end
				end
			end
			pos[i] = p
		end
		if last and boxes and outward then
			-- the sheet between the points: a knee or a boot smaller than a cell must not come through its middle either
			for row = 2, rows - 1 do
				for col = 1, cols - 1 do
					local i = at(cloth, col, row)
					if cloth.across[i] > 0 then
						local middle = (pos[i] + pos[i + 1] + pos[i + cols] + pos[i + cols + 1]) * 0.25
						local dir, most = vector.normalize(outward[col] + outward[col + 1]), 0
						for _, box in ipairs(boxes) do
							most = math.max(most, exitDistance(middle, dir, box) or 0)
						end
						if most > 0 then
							local out = dir * most
							pos[i] += out
							pos[i + 1] += out
							pos[i + cols] += out
							pos[i + cols + 1] += out
						end
					end
				end
			end
		end
	end
end

-- Advances the cloth by dt. pins: where the top row is now (one per column). Returns the substeps taken.
function ClothSolver.step(cloth: Cloth, pins: { vector }, dt: number, env: Env): number
	local cfg = cloth.cfg
	local jump = vector.magnitude(pins[1] - cloth.pos[1])
	if jump > cfg.Teleport then
		ClothSolver.hang(cloth, pins)
		return 0
	end
	if dt <= 0 then return 0 end
	-- a whole number of substeps in every frame: a frame without one leaves the sheet behind its own pinned edge, which
	-- shows as a tear and a tremble at 60 frames a second
	local from = table.clone(cloth.pos)
	local total = math.clamp(math.ceil(dt / cfg.Step - 0.25), 1, cfg.MaxSteps)
	local h = math.min(dt / total, cfg.Step * 1.25)
	for n = 1, total do
		-- pins glide from where they were to where they are, so a fast swing does not snap the top row
		local share = n / total
		local moving: { vector } = table.create(cloth.cols)
		for col = 1, cloth.cols do
			moving[col] = from[col] + (pins[col] - from[col]) * share
		end
		substep(cloth, moving, h, env)
	end
	-- last word, top down: no link may end a frame longer than it is, however hard the body moved
	local pos, cols = cloth.pos, cloth.cols
	for i = cols + 1, cols * cloth.rows do
		local delta = pos[i] - pos[i - cols]
		local dist, most = vector.magnitude(delta), cloth.down[i] * cfg.MaxStretch
		if dist > most then pos[i] = pos[i - cols] + delta * (most / dist) end
	end
	return total
end

return ClothSolver

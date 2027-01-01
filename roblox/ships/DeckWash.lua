--!strict
--!native
--!optimize 2
-- Purpose: green water on a ship's deck: a sea that comes over her rail runs along the planks, down a step, to the side she leans to, and out through the gaps in her bulwark. Plain numbers, no instances.
-- Dependencies: ShipConfig (Deck), ShipSim, ShipDeck (floors), BowWave (its picture is painted the same way, so whoever draws those waves draws this one too).
-- Public: DeckWash.new(hullId, level, rail) -> wash, or nil for a hull too small; :step(state, sea, dt) with sea(x, z, row) -> height; :pour(z, much) = thrown water lands there; :lay() and the fields of a BowWave to draw it; .full 0..1 = how much of her deck is awash.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")
local ShipDeck = require("./ShipDeck")
local BowWave = require("./BowWave")
local C = ShipConfig.Deck
local clamp, max, min, abs, sin, exp, noise, sqrt = math.clamp, math.max, math.min, math.abs, math.sin, math.exp, math.noise, math.sqrt

local DeckWash = { dots = BowWave.dots, paint = BowWave.paint }
DeckWash.__index = DeckWash

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

function DeckWash.new(id: string, level: number, rail: number): any
	local hull, line = ShipConfig.hull(id), ShipConfig.lines(id)
	if hull.length < C.Shortest or line.x > 0 then
		return nil
	end
	local floors = ShipDeck.floors(id)
	local fore, aft = math.huge, -math.huge
	for _, f in floors do
		fore = min(fore, f.z0)
		if f.z0 < 0 and f.x0 * f.x1 < 0 then -- the captain's deck stays dry: what gets that far runs under it
			aft = max(aft, f.z1)
		end
	end
	local rows, cols = C.Rows[level], C.Across[level]
	local gap = (aft - fore) / (rows - 1)
	local z, y, half = {}, {}, {}
	for r = 1, rows do
		z[r] = fore + gap * (r - 1)
		y[r], half[r] = -math.huge, 1
		for _, f in floors do
			if z[r] >= f.z0 - 0.01 and z[r] <= f.z1 + 0.01 and f.y > y[r] and f.z0 < 0 and f.x0 * f.x1 < 0 then -- not the walks along her walls
				y[r], half[r] = f.y, max(abs(f.x0), abs(f.x1))
			end
		end
		if y[r] == -math.huge then
			y[r], half[r] = y[r - 1], half[r - 1]
		end
	end
	local many = rows * cols
	local faces = {}
	for r = 0, rows - 2 do
		for i = 1, cols - 1 do
			local a = r * cols + i
			table.insert(faces, { a, a + 1, a + cols })
			table.insert(faces, { a + 1, a + cols + 1, a + cols })
		end
	end
	local function zeros(n: number): { number }
		return table.create(n, 0)
	end
	return setmetatable({
		-- as a BowWave counts them: a slice is a row across the deck
		slices = rows, points = cols - 7, corners = many, faces = faces, gap = gap, size = hull.length / 100, seed = 5.3, heavy = 0, live = rows,
		x = zeros(many), y = zeros(many), z = zeros(many), nx = zeros(many), ny = table.create(many, 1), nz = zeros(many),
		white = zeros(many), much = zeros(many), rim = table.create(many, 99), age = zeros(many), u = zeros(many), v = zeros(many),
		rows = rows, cols = cols, at = z, floor = y, half = half, rail = rail, deep = zeros(rows), way = zeros(rows), foam = zeros(rows), flux = zeros(rows + 1), damp = zeros(rows), thin = zeros(many), wet = 0, -- how wet each row still is, where a thin sheet lies, the wettest
		run = 0, time = 0, full = 0, shed = 1, s = nil :: any,
	}, DeckWash)
end

-- Thrown water comes down on her deck at a place along her.
function DeckWash.pour(self: any, z: number, much: number)
	local r = math.floor((z - self.at[1]) / self.gap + 0.5) + 1
	for q = max(r - 1, 1), min(r + 1, self.rows) do
		if self.deep[q] < C.Poured * self.size then
			self.deep[q] += much * C.Pours * self.size
			self.foam[q] = 1
		end
	end
end

function DeckWash.step(self: any, s: any, sea: (number, number, number) -> number, dt: number)
	self.s = s
	self.time += dt
	local rows, gap, H, V, F, Q = self.rows, self.gap, self.deep, self.way, self.foam, self.flux
	local tilt = sin(s.pitch or 0) -- bow up: she sheds it aft
	local lean = abs(sin(s.roll or 0))
	local most, sum = C.Most * self.size, 0
	local D, wet = self.damp, 0
	-- what comes over the rail: the sea stands higher than her bulwark there
	for r = 1, rows do
		local x, y, z = ShipSim.toWorld(s, 0, self.floor[r] + self.rail, self.at[r])
		local over = sea(x, z, r) - y
		if over > 0 then
			local fill = min(over + self.rail * 0.6, most) * self.shed -- a wave-board throws half of it back
			if H[r] < fill then
				H[r] += (fill - H[r]) * min(C.Fills * dt, 1)
				F[r] = 1
				V[r] += (C.Rush * sqrt(self.size) - V[r]) * min(dt * 3, 1) -- the ship runs into it, so it comes aft over her
			end
		end
	end
	-- it runs downhill: along the slope of the deck and off its own back
	for r = 1, rows do
		local a, b = max(r - 1, 1), min(r + 1, rows)
		local heap = (H[b] - H[a]) / ((b - a) * gap)
		V[r] = (V[r] + C.Fall * (tilt - heap * 0.6) * dt) * exp(-C.Rubs * dt)
		V[r] = H[r] < 0.02 and 0 or clamp(V[r], -C.Fastest, C.Fastest)
	end
	for q = 2, rows do -- between row q - 1 and row q
		local v = (V[q - 1] + V[q]) * 0.5
		local up = self.floor[q] - self.floor[q - 1]
		local from = v > 0 and q - 1 or q
		local step = v > 0 and up or -up
		local passes = step > 0.5 and max(H[from] - step, 0) or H[from] -- it falls down a step, but climbs none
		Q[q] = clamp(v * passes * dt / gap, -0.45 * H[q], 0.45 * H[q - 1])
	end
	Q[1], Q[rows + 1] = 0, 0
	for r = 1, rows do
		H[r] = max(H[r] + Q[r] - Q[r + 1], 0) * exp(-dt * (1 + C.Leans * lean) / C.Drains)
		if H[r] < 0.01 then
			H[r] = 0
		end
		local carried = V[r] > 0 and F[max(r - 1, 1)] or F[min(r + 1, rows)]
		F[r] = clamp(F[r] + (carried - F[r]) * min(abs(V[r]) * dt / gap, 0.6), 0, 1) * exp(-dt / C.Clears)
		sum += min(H[r] / C.Awash, 1)
		D[r] = H[r] > 0.05 and min(D[r] + dt * 3, 1) or max(D[r] - dt / C.Dries, 0)
		wet = max(wet, D[r])
	end
	self.run += (V[math.ceil(rows / 2)] or 0) * dt
	self.full, self.wet = sum / rows, wet
end

function DeckWash.lay(self: any)
	local s = self.s
	if not s then
		return
	end
	local rows, cols = self.rows, self.cols
	local X, Y, Z, NX, NY, NZ, W, M, U, V = self.x, self.y, self.z, self.nx, self.ny, self.nz, self.white, self.much, self.u, self.v
	local T = self.thin
	local lean = math.tan(clamp(s.roll or 0, -0.6, 0.6)) * C.Tips
	local x0, y0, z0 = ShipSim.toWorld(s, 0, 0, 0)
	local ux, uy, uz = ShipSim.toWorld(s, 0, 1, 0)
	local ax, ay, az = ShipSim.toWorld(s, 1, 0, 0)
	local bx, by, bz = ShipSim.toWorld(s, 0, 0, 1)
	ux, uy, uz, ax, ay, az, bx, by, bz = ux - x0, uy - y0, uz - z0, ax - x0, ay - y0, az - z0, bx - x0, by - y0, bz - z0
	for r = 1, rows do
		local h = self.deep[r]
		for i = 1, cols do
			local c = (r - 1) * cols + i
			local side = (i - 1) / (cols - 1) * 2 - 1
			local across = side * self.half[r]
			-- it lies level while she leans, heaps up against her low side, and is never smooth
			local deep = h > 0 and h - clamp(across * lean, -1.6 * h, 1.6 * h) or 0
			deep *= 1 + C.Rough * noise(self.at[r] * 0.16 - self.run * 0.16, across * 0.21, self.time * 0.9) * 2
			deep = max(deep - C.Camber * self.size * (1 - side * side) * min(h / (0.4 * self.size), 1), 0) -- her deck is higher in the middle: it bares first, and what is left runs along her sides to the scuppers
			local y, z = self.floor[r] + (deep > 0.03 and deep + 0.08 or self.damp[r] > 0 and 0.08 or -0.6), self.at[r]
			X[c], Y[c], Z[c] = x0 + ax * across + ux * y + bx * z, y0 + ay * across + uy * y + by * z, z0 + az * across + uz * y + bz * z
			NX[c], NY[c], NZ[c] = ux, uy, uz
			M[c] = smooth(deep / C.Awash)
			T[c] = min(deep / 0.3, 1)
			W[c] = clamp(self.foam[r] * (0.7 + 1.1 * noise(across * 0.13, self.at[r] * 0.1 - self.run * 0.1, 7.7)) + 0.35 * smooth(1 - deep / C.Awash) * self.foam[r], 0, 1)
			U[c], V[c] = self.at[r] - self.run, across * 1.4
		end
	end
end

return DeckWash

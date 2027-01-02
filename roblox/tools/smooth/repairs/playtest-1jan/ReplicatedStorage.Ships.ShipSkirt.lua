--!strict
--!native
--!optimize 2
-- Purpose: a strip of finer sea that follows a hull's planks and lies over the sea's own coarser cells: the water meets her in a clean line and a raised wave hides what is behind it. Pure maths, no instances.
-- Dependencies: ShipConfig (Lines, Skirt), ShipSim. The drawn sea is passed in as drawn(x, z) -> height, rest x, rest z, r, g, b (nil outside the fine sea), what a bow pushes up as rise(rest x, rest z) -> studs.
-- Public: new(hullId, level) -> skirt; :lay(pose, drawn, rise) -> boolean (false: no fine sea here) fills .x .y .z .nx .ny .nz .r .g .b .rx .rz .near (1 at the hull, 0 at the outer rim) of .faces (the first .solid of them are the water, all but the first .hung carry foam); :press(x, z, y) -> y puts the sea's own corners under it.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipSim = require(script.Parent:WaitForChild("ShipSim")) :: any
local C = ShipConfig.Skirt
local clamp, max, min, sin, cos, floor, sqrt, abs = math.clamp, math.max, math.min, math.sin, math.cos, math.floor, math.sqrt, math.abs

export type Drawn = (number, number) -> (number?, number, number, number, number, number)
export type Rise = (number, number) -> number

local ShipSkirt = {}
ShipSkirt.__index = ShipSkirt

local function at(list: { number }, k: number): number -- k: 0 at the bow, 1 at the stern
	local p = clamp(k, 0, 1) * (#list - 1) + 1
	local i = min(floor(p), #list - 1)
	return list[i] + (list[i + 1] - list[i]) * (p - i)
end

function ShipSkirt.new(id: string, level: number)
	local line, hull = ShipConfig.lines(id), ShipConfig.hull(id)
	local rows, along, fan = C.Rows[level], C.Along[level], C.Fan[level]
	local fore, aft = line.low[1] > C.Wall, line.low[#line.low] > C.Wall -- an end like a wall: the ring walks along it before it turns the corner
	fan *= (fore or aft) and 3 or 1
	-- once round the hull: down one side and back up the other, with a fan at the stem and at the stern
	local ring: { { k: number, side: number, share: number, ends: number, walk: number } } = {}
	for _, side in { 1, -1 } do
		for j = 0, along + 2 * fan do
			local i = side > 0 and j or along + 2 * fan - j
			local share = i < fan and i / fan or i > along + fan and (along + 2 * fan - i) / fan or 1
			local walk = 1
			if share < 1 and (i < fan and fore or i > fan and aft) then
				walk, share = min(share * 1.5, 1), max(share * 3 - 2, 0)
			end
			table.insert(ring, { k = 0.5 - 0.5 * cos(math.pi * clamp((i - fan) / along, 0, 1)), side = side, share = share, ends = i <= fan and -1 or 1, walk = walk })
		end
	end
	local m, middles = #ring, line.x > 0 and { line.x, -line.x } or { 0 }
	local corners = m * #rows * #middles
	local faces, shown, foamOnly = {}, {}, {} -- the first faces hang down inside the hull: water only, foam would be seen through clear water as a white wall
	for h = 0, #middles - 1 do
		for r = 0, #rows - 2 do
			for i = 0, m - 1 do
				local a, b = h * m * #rows + r * m + i + 1, h * m * #rows + r * m + (i + 1) % m + 1
				local into = if r == 0 then faces elseif rows[r + 2] <= C.Solid then shown else foamOnly
				table.insert(into, { a, b, a + m })
				table.insert(into, { b, b + m, a + m })
			end
		end
	end
	local hung = #faces
	table.move(shown, 1, #shown, hung + 1, faces)
	local solid = #faces
	table.move(foamOnly, 1, #foamOnly, solid + 1, faces)
	local function zeros(): { number }
		return table.create(corners, 0)
	end
	return setmetatable({
		line = line, long = line.stern - line.bow, rail = hull.deck, ring = ring, m = m, rows = rows, middles = middles, corners = corners, faces = faces, hung = hung, solid = solid,
		x = zeros(), y = zeros(), z = zeros(), nx = zeros(), ny = table.create(corners, 1), nz = zeros(), r = zeros(), g = zeros(), b = zeros(), rx = zeros(), rz = zeros(), near = zeros(),
		pose = nil :: any, up = table.create(m * #middles, 0), -- how high the sea stood at each place of the ring the last time, above her middle
	}, ShipSkirt)
end

local function breadth(line: any, k: number, up: number): number
	local low, high = at(line.low, k), at(line.high, k)
	return max(low + (high - low) * clamp((up - line.y) / line.up, -1, 1.6), 0.3)
end

function ShipSkirt.lay(self: any, pose: any, drawn: Drawn, rise: Rise): boolean
	local line, long, m, rows, ring = self.line, self.long, self.m, self.rows, self.ring
	local X, Y, Z, R, G, B, RX, RZ, near = self.x, self.y, self.z, self.r, self.g, self.b, self.rx, self.rz, self.near
	local widest = rows[#rows]
	local x0, y0, z0 = ShipSim.toWorld(pose, 0, 0, 0)
	if not drawn(x0, z0) then
		return false
	end
	local ax, ay, az = ShipSim.toWorld(pose, 1, 0, 0) -- her three directions, once
	local ux, uy, uz = ShipSim.toWorld(pose, 0, 1, 0)
	local bx, by, bz = ShipSim.toWorld(pose, 0, 0, 1)
	ax, ay, az, ux, uy, uz, bx, by, bz = ax - x0, ay - y0, az - z0, ux - x0, uy - y0, uz - z0, bx - x0, by - y0, bz - z0
	self.pose = pose
	for h, middle in self.middles do
		local first = (h - 1) * m * #rows
		for i = 1, m do
			local p = ring[i]
			local k, side = p.k, p.side
			local along = line.bow + long * k
			local up = self.up[(h - 1) * m + i]
			local px, pz, b = 0, 0, 1
			-- where the sea stands against this plank: the higher, the broader she is there. Last time's height is close already
			for _ = 1, C.Tries do
				b = breadth(line, k, up) * p.walk
				local off = middle + side * b
				px, pz = x0 + ax * off + ux * up + bx * along, z0 + az * off + uz * up + bz * along
				local y, qx, qz = drawn(px, pz)
				if not y then
					return false
				end
				up = clamp((y + rise(qx, qz) - y0 - ay * off - by * along) / max(uy, 0.3), -40, 40)
			end
			self.up[(h - 1) * m + i] = up
			-- outwards: square to her side, fanned round at the ends
			local grow = (breadth(line, k + 0.04, up) - breadth(line, k - 0.04, up)) / ((min(k + 0.04, 1) - max(k - 0.04, 0)) * long)
			local q = sqrt(1 + grow * grow)
			local oa, ob = side / q * p.share, -grow / q * p.share + (1 - p.share) * p.ends
			local dx, dz = ax * oa + bx * ob, az * oa + bz * ob
			q = max(sqrt(dx * dx + dz * dz), 1e-3)
			dx, dz = dx / q, dz / q
			local cap = y0 + ay * (middle + side * b) + by * along + (self.rail + C.Over) * uy
			for r, d in rows do
				local c = first + (r - 1) * m + i
				local x, z = px + dx * d, pz + dz * d
				local y, qx, qz, cr, cg, cb = drawn(x, z)
				if not y then
					return false
				end
				y += rise(qx, qz)
				if r == 1 then
					y = min(y, cap) - C.Under
				elseif d < 0 then
					y = min(y, cap)
				end
				X[c], Y[c], Z[c], RX[c], RZ[c], R[c], G[c], B[c] = x, y, z, qx, qz, cr, cg, cb
				near[c] = clamp((widest - d) / (widest * 0.4), 0, 1)
			end
		end
	end
	self:slope()
	return true
end

function ShipSkirt.slope(self: any)
	local X, Y, Z, NX, NY, NZ, m, rows = self.x, self.y, self.z, self.nx, self.ny, self.nz, self.m, #self.rows
	for h = 0, #self.middles - 1 do
		for r = 0, rows - 1 do
			local row = (h * rows + r) * m
			local inner, outer = r > 1 and row - m or row, r < rows - 1 and row + m or row -- the first row hangs down inside the hull and must not darken the second
			for i = 0, m - 1 do
				local c = row + i + 1
				local e, w = row + (i + 1) % m + 1, row + (i - 1) % m + 1
				local o, n = outer + i + 1, inner + i + 1
				local ax, ay, az, bx, by, bz = X[e] - X[w], Y[e] - Y[w], Z[e] - Z[w], X[o] - X[n], Y[o] - Y[n], Z[o] - Z[n]
				local x, y, z = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
				local q = sqrt(x * x + y * y + z * z)
				if q > 1e-4 then
					q = y < 0 and -q or q
					NX[c], NY[c], NZ[c] = x / q, y / q, z / q
				else
					NX[c], NY[c], NZ[c] = 0, 1, 0
				end
			end
		end
	end
end

-- Where a corner of the sea's own grid has to go so that it stays under the strip and out of the hull.
function ShipSkirt.press(self: any, x: number, z: number, y: number): number
	local pose, line = self.pose, self.line
	if not pose then
		return y
	end
	local lx, ly, lz = ShipSim.toShip(pose, x, y, z)
	local k = (lz - line.bow) / self.long
	for _, middle in self.middles do
		local out = max(abs(lx - middle) - breadth(line, k, ly), 0)
		local past = max(-k, k - 1, 0) * self.long
		if out * out + past * past < C.Press * C.Press then
			local inside = out == 0 and past == 0
			return min(y - C.Lower, inside and y - ly + self.rail - C.Lower or y)
		end
	end
	return y
end

return ShipSkirt

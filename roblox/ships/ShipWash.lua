--!strict
-- Purpose: the water round one hull as water: the sea's own surface piles up at her bow and runs off to the sides, a sheet leaves it there and falls back, and the foam it leaves drifts into her wake. Pure maths, no instances.
-- Dependencies: ShipConfig (Lines, Wash), ShipSim, ThrownSheet (what flies), WashWindow (what lies on the sea); the sea is passed in as sea(x, z) -> height, rest x, rest z (where that bit of water lies when no wave moves it).
-- Public: ShipWash.new(hullId, level) -> wash; wash:step(state, sea, dt); wash:dip(x, y, z, power) = a blade goes in; .sheet and .window to draw; .port .star 0..1 = water falling back on each side, .fore = how far forward of her middle she touches the sea, .deck 0..1 = water on deck; .sheet.windX .windZ.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")
local ThrownSheet = require("./ThrownSheet")
local WashWindow = require("./WashWindow")
local C = ShipConfig.Wash
local clamp, max, min, sin, cos, floor, sqrt, exp, noise, abs = math.clamp, math.max, math.min, math.sin, math.cos, math.floor, math.sqrt, math.exp, math.noise, math.abs

local ShipWash = {}
ShipWash.__index = ShipWash

export type SeaAt = (number, number) -> (number, number, number)

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function at(list: { number }, k: number): number -- k: 0 at the bow, 1 at the stern
	local p = clamp(k, 0, 1) * (#list - 1) + 1
	local i = min(floor(p), #list - 1)
	return list[i] + (list[i + 1] - list[i]) * (p - i)
end

function ShipWash.new(id: string, level: number)
	local n = C.Stations[level]
	local hull, line = ShipConfig.hull(id), ShipConfig.lines(id)
	local long = line.stern - line.bow
	local sides = {}
	for _, middle in line.x > 0 and { line.x, -line.x } or { 0 } do
		for turn = -1, 1, 2 do
			table.insert(sides, { turn = turn, middle = middle })
		end
	end
	-- what never changes: where water leaves her, how bluntly she parts it there, how her side leans out
	local z, share, wide, flare = {}, {}, {}, {}
	for i = 1, n do
		local k = C.Reach * ((i - 1) / (n - 1)) ^ C.Crowd
		share[i], z[i] = k, line.bow + long * k
		local grow = (at(line.low, k + 0.05) - at(line.low, k - 0.05)) / ((k + 0.05 - max(k - 0.05, 0)) * long)
		wide[i] = max(grow, 0) / sqrt(1 + grow * grow)
		flare[i] = clamp((at(line.high, k) - at(line.low, k)) / line.up, 0, 1)
	end
	local size = hull.length / 100
	local all = #sides * n
	return setmetatable({
		id = id, hull = hull, line = line, long = long, n = n, sides = sides, z = z, share = share, wide = wide, flare = flare, size = size, slow = sqrt(size),
		sheet = ThrownSheet.new({ strips = #sides + (level > 0 and 2 or 0), points = n, rows = C.Rows[level], fine = C.Fine[level], skins = C.Skins[level], drops = C.Drops[level], size = hull.length, gap = long * C.Reach / n, ends = 0.7 }),
		window = WashWindow.new(C.Cells[level], C.Foam[level], C.Window, hull.length),
		sunk = table.create(all, 0), into = table.create(all, 0), push = table.create(all, 0), -- how deep the plank lies at each place, how fast it goes down, how hard it throws
		deck = 0, port = 0, star = 0, fore = 0, first = true, time = 0, count = 0, s = nil :: any,
	}, ShipWash)
end

-- Half her breadth at a share of her length, `up` studs above the line of config.
local function breadth(self: any, k: number, up: number): number
	local line = self.line
	local low, high = at(line.low, k), at(line.high, k)
	return max(low + (high - low) * clamp(up / line.up, -1, 1.6), 0.3)
end

local function roll(n: number, q: number): number
	local a = sin(n * 12.98 + q * 78.2) * 43758.5
	return a - floor(a)
end

function ShipWash.dip(self: any, x: number, y: number, z: number, power: number)
	for _ = 1, power > 0.5 and 5 or 1 do
		self.count += 1
		local k = self.count
		self.sheet:drop(x + roll(k, 1) - 0.5, y, z + roll(k, 2) - 0.5, (roll(k, 3) - 0.5) * 7, (5 + 7 * roll(k, 4)) * power, (roll(k, 5) - 0.5) * 7, 0.06 + 0.1 * roll(k, 6))
	end
end

-- One step. s: a ShipSim state, or a pose with u.
function ShipWash.step(self: any, s: any, sea: SeaAt, dt: number)
	self.s = s
	self.time += dt
	local n, line, hull, sheet, window, slow = self.n, self.line, self.hull, self.sheet, self.window, self.slow
	local fx, fz, rx, rz = -sin(s.yaw), -cos(s.yaw), cos(s.yaw), -sin(s.yaw)
	local way = max(s.u, 0)
	local _, mx, mz = sea(s.x, s.z)
	window:move(mx - fx * C.Astern, mz - fz * C.Astern)
	local rail, t = hull.deck - line.y + C.Rail * hull.beam, self.time
	local fore, over = -math.huge, 0
	-- where the sea meets the hull, and how hard she pushes it aside there
	for q, side in self.sides do
		local ox, oz = rx * side.turn, rz * side.turn
		for i = 1, n do
			local c = (q - 1) * n + i
			local k = self.share[i]
			local kx, ky, kz = ShipSim.toWorld(s, side.middle + side.turn * at(line.low, k), line.y, self.z[i])
			local level, ax, az = sea(kx, kz)
			local up = window:rise(ax, az)
			local sunk = level - ky
			local into = self.first and 0 or clamp((sunk - self.sunk[c]) / dt, -60, 60)
			self.sunk[c] = sunk
			self.into[c] += (into - self.into[c]) * min(dt * C.Quick, 1)
			local high = clamp(sunk + max(up, 0), -line.up, rail)
			local x, y, z = ShipSim.toWorld(s, side.middle + side.turn * (breadth(self, k, high) + 0.5), line.y + high, self.z[i])
			over = max(over, sunk - rail)
			if sunk > -0.15 * hull.draft then
				fore = max(fore, -self.z[i])
			end
			local wet = smooth((sunk + 0.35 * hull.draft) / (0.5 * hull.draft)) * (1 - smooth((sunk - rail) / hull.draft))
			local uneven = 1 + 0.4 * noise(k * 11, t * 1.3, q * 7.3) + 0.25 * noise(k * 23, t * 2.6, q * 3.7)
			local p = (way * self.wide[i] * C.Cut + max(self.into[c], 0) * (C.Flat + C.Flare * self.flare[i]) * C.Drop) * (1 - 0.65 * smooth(k / C.Reach)) * wet
			p = min(p, C.Most * slow) * max(uneven, 0.15)
			p = self.push[c] + (p - self.push[c]) * min(dt * (p > self.push[c] and 30 or 9), 1)
			self.push[c] = p
			local lean = 1 + 0.55 * noise(k * 7, t * 2.1, q * 5.9) -- now flatter, now steeper: the sheet bends
			local out = p * C.Out * (0.5 + 0.35 * self.flare[i]) * lean * clamp(1 - side.turn * sin(s.roll or 0) * C.Leans, 0.5, 1.7) -- the side she lies down on throws it out flat
			local keep = way * C.Keep + p * 0.22 * (1 - smooth(k / 0.12)) -- at the very stem it is parted, and some goes ahead
			sheet:launch(q, i, x, y, z, ox * out + fx * keep, p * C.Up * (1.5 - 0.5 * lean), oz * out + fz * keep, p)
			-- the sea piles up at her side there (less where it stands at her rail already), foams and is shoved aside
			if p > C.Laps * slow then
				_, ax, az = sea(x, z) -- where it really touches her now, not where it does when she lies still
				local px, pz, wide = ax + ox * C.Off * self.size, az + oz * C.Off * self.size, C.Broad * self.size
				window:raise(px, pz, wide, min(p * p * C.Pile + 0.05 * p, C.PileMost * self.size) * (1 - 0.5 * smooth(sunk / rail)), min(dt * C.Rises, 1))
				window:froth(px, pz, wide, p * C.Froth * dt)
				window:shove(px, pz, wide * 0.8, ox * p * C.Drags, oz * p * C.Drags, min(dt * 6, 1))
			end
		end
	end
	self.fore = fore
	-- a flooded deck runs dry over her low side, through the gaps between the planks and the rail
	if sheet.strips > #self.sides then
		for turn = -1, 1, 2 do
			local q = #self.sides + (turn < 0 and 1 or 2)
			for i = 1, n do
				local k = C.Runs[1] + (C.Runs[2] - C.Runs[1]) * (i - 1) / (n - 1)
				local gap = max(cos(i * 6.283 / C.Runs[3]), 0) ^ 1.5
				local flow = clamp(self.deck * gap * (1 - turn * sin(s.roll or 0) * 2.5) * (1 + 0.6 * noise(i * 0.4, t * 0.9, turn)), 0, 1)
				local x, y, z = ShipSim.toWorld(s, turn * (line.x + at(line.high, k) + 0.4), hull.deck + 0.2, line.bow + self.long * k)
				local out = turn * (1.5 + 5 * flow) * slow
				sheet:launch(q, i, x, y, z, rx * out + fx * way * 0.9, 0, rz * out + fz * way * 0.9, flow > 0.08 and (4 + 9 * flow) * slow or 0)
			end
		end
	end
	local fell = { 0, 0 }
	sheet:step(dt, function(x: number, z: number): number
		local y, ax, az = sea(x, z)
		return y + (window:rise(ax, az))
	end, function(q: number, x: number, z: number, vx: number, vz: number, hit: number)
		local _, ax, az = sea(x, z)
		if q > #self.sides then
			window:froth(ax, az, C.Mark * self.size * 0.7, 0.05)
			return
		end
		local side = self.sides[q].turn > 0 and 2 or 1
		fell[side] += hit
		window:land(ax, az, C.Mark * self.size * (0.8 + 0.5 * hit), C.Lands * hit, vx * C.Slides, vz * C.Slides)
	end, function(_: any, q: number, o: number)
		-- she can't sail through it: the planks shove it along, and what comes in over them lands on deck
		local side = self.sides[q]
		if not side then
			return
		end
		local dx, dz = sheet.px[o] - s.x, sheet.pz[o] - s.z
		local ahead, off = dx * fx + dz * fz, dx * rx + dz * rz
		local k = (-ahead - line.bow) / self.long
		if k <= 0 or k >= 1 or abs(off) > hull.beam then
			return
		end
		local _, hy = ShipSim.toWorld(s, 0, line.y, -ahead)
		local high = sheet.py[o] - hy
		local b = breadth(self, k, high) + 0.6
		local gap = b - (off - side.middle) * side.turn
		if high < rail then
			if gap > 0 and gap < b then
				sheet.px[o] += rx * side.turn * gap
				sheet.pz[o] += rz * side.turn * gap
			end
		elseif gap > 0 and gap < 2 * b and sheet.vy[o] < 0 and high < rail + 0.6 then
			sheet.down[o] = 1
			self.deck = min(self.deck + sheet.force[o] / slow * C.Aboard, 1)
		end
	end)
	window:step(dt)
	self.port = max(self.port * exp(-dt / 0.9), clamp(fell[1] / n, 0, 1))
	self.star = max(self.star * exp(-dt / 0.9), clamp(fell[2] / n, 0, 1))
	self.deck = max(self.deck - dt / C.Drain, clamp(over / (hull.beam * 0.2) + max((s.dig or 0) - 0.5, 0), 0, 1))
	self.first = false
end

return ShipWash

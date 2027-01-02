--!strict
-- Purpose: the water round one hull as water: the sea's own surface piles up at her bow and runs off to the sides, it leans over and falls back, and the foam it leaves drifts into her wake. Pure maths, no instances.
-- Dependencies: ShipConfig (Lines, Wash), ShipSim, BowWave (the wave she throws aside), ThrownSheet (drops, and what runs off her deck), WashWindow (what lies on the sea), DeckWash (what comes aboard); the sea is passed in as sea(x, z) -> height, rest x, rest z (where that bit of water lies when no wave moves it).
-- Public: ShipWash.new(hullId, level) -> wash; wash:step(state, sea, dt); wash:dip(x, y, z, power) = a blade goes in; .waves (one a side, then the water on deck), .sheet and .window to draw; .port .star 0..1 = water falling back on each side, .fore = how far forward of her middle she touches the sea, .deck 0..1 = water on deck; .sheet.windX .windZ.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipSim = require(script.Parent:WaitForChild("ShipSim")) :: any
local BowWave = require(script.Parent:WaitForChild("BowWave")) :: any
local ThrownSheet = require(script.Parent:WaitForChild("ThrownSheet")) :: any
local WashWindow = require(script.Parent:WaitForChild("WashWindow")) :: any
local DeckWash = require(script.Parent:WaitForChild("DeckWash")) :: any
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
	local size = hull.length / 100
	local heavy = 1 + C.Great * smooth((size - C.GreatFrom) / (C.GreatFull - C.GreatFrom))
	-- what never changes: where water leaves her, how bluntly she parts it there, how her side leans out. What stands out over the sea before her stem counts from there (a share below 0)
	local reach = C.Reach * (1 + C.Longer * (heavy - 1))
	local z, share, wide, flare, y, half = {}, {}, {}, {}, {}, {}
	local nose = hull.nose
	local front = nose and min((nose.z - line.bow) / long, 0) or 0
	if front < 0 then
		n = math.ceil(n * (1 - 0.5 * front / reach))
	end
	local blunt = clamp((at(line.low, 0) / (0.5 * hull.beam) - C.Blunt[1]) / C.Blunt[2], 0, 1) -- a straight wall of a bow pushes the sea ahead of it over its whole width
	for i = 1, n do
		local k = front + (reach - front) * ((i - 1) / (n - 1)) ^ C.Crowd
		y[i] = k < 0 and line.y + (nose.y - line.y) * k / front or line.y
		half[i] = k < 0 and nose.x + (at(line.low, 0) - nose.x) * (1 - k / front) ^ 3 or at(line.low, k)
		share[i], z[i] = k, line.bow + long * k
		local grow = (at(line.low, k + 0.05) - at(line.low, k - 0.05)) / ((k + 0.05 - max(k - 0.05, 0)) * long)
		wide[i] = max(max(grow, 0) / sqrt(1 + grow * grow), k >= 0 and blunt * (1 - k / C.Blunt[3]) or 0)
		flare[i] = clamp((at(line.high, k) - at(line.low, k)) / line.up, 0, 1)
	end
	local all = #sides * n
	local waves, gap = {}, C.Gap[level] * size
	for q = 1, #sides do
		waves[q] = BowWave.new(math.ceil(long * (reach * C.After - front) / gap), C.Points[level], gap, size)
		waves[q].seed = q * 17.3 -- the two sides are never alike
		waves[q].heavy = heavy - 1
	end
	local green = DeckWash.new(id, level, C.Rail * hull.beam)
	if green then
		table.insert(waves, green) -- last, after one a side: whoever draws the waves draws the water on deck
	end
	return setmetatable({
		blunt = blunt, tame = 1 - C.Tame[1] * smooth((size - C.Tame[2]) / C.Tame[3]), grain = min(size, C.Tame[2]), -- the greatest hulls rub so much sea at once that it would all turn white; drops stay drops
		id = id, hull = hull, line = line, long = long, n = n, sides = sides, z = z, share = share, wide = wide, flare = flare, y = y, half = half, front = front, heavy = heavy, reach = reach, green = green, size = size, slow = sqrt(size),
		sheet = ThrownSheet.new({ strips = 2, points = C.Spills[level], rows = C.Rows[level], fine = C.Fine[level], skins = 1, drops = math.floor(C.Drops[level] * (1 + (C.CurtainDrops - 1) * (heavy - 1) / C.Great)), size = hull.length, gap = long * (C.Runs[2] - C.Runs[1]) / C.Spills[level], ends = 0.7 }),
		window = WashWindow.new(C.Cells[level], C.Foam[level], C.Window * max(1, math.ceil(hull.length / 200)), hull.length),
		sunk = table.create(all, 0), into = table.create(all, 0), push = table.create(all, 0), wet = table.create(all, false), px = table.create(all, 0), pz = table.create(all, 0), waves = waves, blow = table.create(#sides, 0), owed = table.create(#sides, 0), dug = table.create(#sides, 0), high = table.create(all, -1e9), level = level, low = table.create(#sides, 0), gap = gap, lastX = 0, lastZ = 0, -- how deep the plank lies at each place, how fast it goes down, how hard it throws
		deck = 0, port = 0, star = 0, fore = 0, first = true, time = 0, count = 0, s = nil :: any, sea = nil :: any,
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
	if self.sea then -- the blade leaves a tear of foam that stays behind
		local _, ax, az = self.sea(x, z)
		self.window:land(ax, az, C.Blade[1] * sqrt(self.size), C.Blade[2] * power, 0, 0)
	end
	for _ = 1, power > 0.5 and 5 or 1 do
		self.count += 1
		local k = self.count
		self.sheet:drop(x + roll(k, 1) - 0.5, y, z + roll(k, 2) - 0.5, (roll(k, 3) - 0.5) * 7, (5 + 7 * roll(k, 4)) * power, (roll(k, 5) - 0.5) * 7, 0.06 + 0.1 * roll(k, 6))
	end
end

-- One step. s: a ShipSim state, or a pose with u.
function ShipWash.step(self: any, s: any, sea: SeaAt, dt: number)
	self.s, self.sea = s, sea
	self.time += dt
	local n, line, hull, sheet, window, slow = self.n, self.line, self.hull, self.sheet, self.window, self.slow
	local reach = self.reach
	local fx, fz, rx, rz = -sin(s.yaw), -cos(s.yaw), cos(s.yaw), -sin(s.yaw)
	local way, heavy = max(s.u, 0), self.heavy
	local _, mx, mz = sea(s.x, s.z)
	window:move(mx - fx * C.Astern, mz - fz * C.Astern)
	local rail = hull.deck - line.y + C.Rail * hull.beam
	local fore, over = -math.huge, 0
	-- where the sea meets the hull, and how hard she pushes it aside there
	local third = math.ceil(n * 0.4)
	local tilt = #self.sides > 1 and clamp((self.sunk[third] - self.sunk[n + third]) / (C.Tilts * hull.beam), -1, 1) or 0
	if self.first then
		tilt = 0
	end
	local weight = (heavy - 1) / C.Great -- 0 for a boat, 1 for a great ship
	for q, side in self.sides do
		local ox, oz = rx * side.turn, rz * side.turn
		self.blow[q] *= exp(-dt / (C.BurstLasts * slow))
		local blow, fresh, digs = self.blow[q], 0, 0
		local low = side.turn < 0 and tilt or -tilt -- 1: she leans onto this side, which throws wider and heavier; the other throws less and later
		self.low[q] += (low - self.low[q]) * min(dt * 4, 1)
		for i = 1, n do
			local c = (q - 1) * n + i
			local k = self.share[i]
			local kx, ky, kz = ShipSim.toWorld(s, side.middle + side.turn * self.half[i], self.y[i], self.z[i])
			local level, ax, az = sea(kx, kz)
			local up = window:rise(ax, az)
			local sunk = level - ky
			local into = self.first and 0 or clamp((sunk - self.sunk[c]) / dt, -90, 90)
			self.sunk[c] = sunk
			self.into[c] += (into - self.into[c]) * min(dt * C.Quick, 1)
			local high = clamp(sunk + max(up, 0), -line.up, rail)
			local b = k < 0 and self.half[i] or breadth(self, k, high)
			local x, _, z = ShipSim.toWorld(s, side.middle + side.turn * b, self.y[i] + high, self.z[i])
			self.px[c], self.pz[c] = x, z
			over = k < 0 and over or max(over, sunk - rail)
			if sunk > -0.15 * hull.draft then
				fore = max(fore, -self.z[i])
			end
			local wet = smooth((sunk + 0.35 * hull.draft) / (0.5 * hull.draft))
			local p = (min(way * self.wide[i] * C.Cut, C.Parts * slow) + max(self.into[c], 0) * (C.Flat + C.Flare * self.flare[i]) * C.Drop * heavy ^ 1.7) * (1 - 0.4 * smooth(k / reach)) * (1 - smooth((k / reach - 0.55) / 0.45)) * wet
			if weight > 0 and k < C.BurstTo then -- a great bow that falls in bursts the sea from her foremost point aft, all at once
				fresh = max(fresh, smooth((self.into[c] / slow - C.BurstFrom) / (C.BurstFull - C.BurstFrom)) * wet)
				if k < C.Falls[3] then -- only where a bow that comes down itself meets the sea with its very front, not a crest that runs under it
					digs = max(digs, fresh * smooth(((self.high[c] - ky) / dt / slow + C.Falls[1]) / (C.Falls[1] + C.Falls[2])))
				end
				p = max(p, blow * weight * C.Burst * slow * (1 - 0.5 * smooth(k / C.BurstTo)) * wet)
			end
			p = min(p, C.Most * slow * heavy ^ 1.2, C.Farthest * (1 + C.Walls * self.blunt)) * (1 + C.Uneven * low)
			p = self.push[c] + (p - self.push[c]) * min(dt * (p > self.push[c] and 22 + 12 * low or 9), 1)
			if i > 1 and self.share[i - 1] >= 0 then
				p = min(p, self.push[c - 1] * 1.1 + 2 * slow) -- the stem cuts in first, the blow runs aft along her side
			end
			self.push[c], self.wet[c] = p, wet > 0.05
			self.high[c] = ky
			if self.green and k > 0 and p > C.Over * slow then
				self.green:pour(self.z[i], (p / slow - C.Over) * dt) -- the wind throws some of it over her rail
			end
			-- the sea about her piles up (less where it stands at her rail already), foams and is shoved aside
			if p > C.Laps * slow then
				_, ax, az = sea(x, z) -- where it really touches her now, not where it does when she lies still
				local px, pz, wide = ax + ox * C.Off * self.size, az + oz * C.Off * self.size, C.Broad * self.size
				window:raise(px, pz, wide, min(p * p * C.Pile + 0.05 * p, C.PileMost * self.size) * (1 - 0.3 * smooth(sunk / rail)), min(dt * C.Rises, 1))
				window:froth(px, pz, wide * 0.6 * heavy, p * C.Froth * self.tame * dt)
				window:shove(px, pz, wide * 0.8, ox * p * C.Drags, oz * p * C.Drags, min(dt * 6, 1))
			end
		end
		self.blow[q] = max(self.blow[q], fresh)
		-- and where she digs in, white water goes up over her rail; some of it falls back on her deck
		self.dug[q] = max(self.dug[q] * exp(-dt / (C.BurstLasts * slow)), digs)
		local hard = max(self.dug[q] - C.Plume[9], 0) / (1 - C.Plume[9]) * weight
		self.owed[q] = hard > 0 and self.owed[q] + C.Plume[1] * hard * C.Drops[self.level] / C.Drops[3] * dt or 0
		while self.owed[q] >= 1 do
			self.owed[q] -= 1
			self.count += 1
			local r1, r2, r3, r4 = roll(self.count, 21), roll(self.count, 22), roll(self.count, 23), roll(self.count, 24)
			local k = C.Plume[7] * r1 * r1
			local b = (side.middle + side.turn * breadth(self, k, 0)) * (r1 < 0.3 * self.blunt and r2 or 1)
			local x, _, z = ShipSim.toWorld(s, b, line.y, line.bow + self.long * k)
			local out = (r4 < C.Plume[8] and -0.8 or 0.4 + r2) * C.Plume[4] * slow
			sheet:drop(x + ox, (sea(x, z)), z + oz, ox * out + fx * way * 0.8, (C.Plume[2] + C.Plume[3] * r3 * hard) * slow, oz * out + fz * way * 0.8, (C.Plume[5] + C.Plume[6] * r4 * r4) * self.grain, false, true)
		end
	end
	if self.blunt > 0 then -- between her two corners a wall of a bow pushes one long swell ahead of it
		local first = 1
		while self.share[first] < 0 do
			first += 1
		end
		local wide, b = C.Broad * self.size, self.half[first]
		for j = -2, 2 do
			local p = (self.push[first] * (2 - j) + self.push[n + first] * (2 + j)) / 4 * self.blunt
			if p > C.Laps * slow then
				local x, _, z = ShipSim.toWorld(s, j / 2.5 * b, line.y, line.bow - C.Ahead * self.size)
				local _, ax, az = sea(x, z)
				window:raise(ax, az, wide, min(p * p * C.Pile + 0.05 * p, C.PileMost * self.size), min(dt * C.Rises, 1))
				window:froth(ax, az, wide * 0.6, p * C.Froth * self.tame * dt)
			end
		end
	end
	-- the wave itself: slices of sea stand still while she cuts through them
	local stemX, _, stemZ = ShipSim.toWorld(s, 0, line.y, line.bow + self.front * self.long)
	local gone = (stemX - self.lastX) * fx + (stemZ - self.lastZ) * fz
	if self.first then
		self.lastX, self.lastZ, gone = stemX - fx * self.gap, stemZ - fz * self.gap, self.gap -- one slice at once, or the skin has no place yet
	end
	local fell = { 0, 0 }
	for _ = 1, 4 do
		if gone < self.gap then
			break
		end
		gone -= self.gap
		self.lastX += fx * self.gap
		self.lastZ += fz * self.gap
		for q, side in self.sides do
			self.waves[q]:birth(self.lastX + rx * side.middle, self.lastZ + rz * side.middle, rx * side.turn, rz * side.turn)
		end
	end
	local function level(x: number, z: number): number
		local y, ax, az = sea(x, z)
		return y + (window:rise(ax, az))
	end
	for q, side in self.sides do
		local ox, oz = rx * side.turn, rz * side.turn
		self.waves[q].low = self.low[q]
		self.waves[q]:step(dt, level, function(x: number, z: number): (number?, number, number)
			local k = self.front - ((x - stemX) * fx + (z - stemZ) * fz) / self.long
			if k >= reach then
				return nil, 0, 1
			elseif k < self.front then
				return nil, 0, 0
			end
			-- between two of the places worked out above
			local p = ((k - self.front) / (reach - self.front)) ^ (1 / C.Crowd) * (n - 1) + 1
			local i = clamp(floor(p), 1, n - 1)
			local c, f = (q - 1) * n + i, p - i
			if not (self.wet[c] or self.wet[c + 1]) then
				return nil, 0, 0
			end
			local px, pz = self.px[c] + (self.px[c + 1] - self.px[c]) * f, self.pz[c] + (self.pz[c + 1] - self.pz[c]) * f
			return (px - x) * ox + (pz - z) * oz, self.push[c] + (self.push[c + 1] - self.push[c]) * f, 0
		end, function(x: number, z: number, vx: number, vz: number, blow: number)
			-- it strikes the sea: a low ring runs out, a second, small splash goes up, foam stays
			local top, ax, az = sea(x, z)
			local hit = min(blow / 22, 1.3 * heavy)
			fell[side.turn > 0 and 2 or 1] += hit
			window:raise(ax, az, C.Mark * self.size, C.Rings * hit * self.size, 0.3)
			window:land(ax, az, C.Mark * self.size * (0.8 + 0.5 * hit), C.Lands * hit * heavy, vx * C.Slides, vz * C.Slides)
			self.count += 1
			local n1 = roll(self.count, 1)
			for j = 1, n1 < C.Again * hit and C.Bits or 0 do
				local n2 = roll(self.count, 1 + j * 2)
				sheet:drop(x, top + 0.3, z, vx * 0.5 + (n2 - 0.5) * 6, (4 + 8 * n2) * slow, vz * 0.5 + (roll(self.count, 2 + j * 2) - 0.5) * 6, (0.1 + 0.25 * n2 * n2) * self.size, n2 > 0.8)
			end
		end, function(x: number, y: number, z: number, vx: number, vy: number, vz: number, white: number)
			-- the lip crumbles: a few drops go on by themselves
			self.count += 1
			local n1, n2 = roll(self.count, 5), roll(self.count, 6)
			if heavy > 1 and n2 < C.Veils[1] and n1 < C.Crumbs * white * heavy * dt then
				sheet:drop(x, y, z, vx, vy + 3 * slow, vz, (C.Veils[2] + C.Veils[3] * roll(self.count, 7)) * self.grain, true)
			elseif heavy > 1 and n1 < C.Curtain[1] * white * weight * dt then -- the white mass falls apart into a curtain of heavy drops
				local n3 = roll(self.count, 7)
				sheet:drop(x + (n3 - 0.5) * 3, y, z + (n2 - 0.5) * 3, vx * (0.8 + 0.5 * n2), vy + (4 * n3 - 1) * slow, vz * (0.8 + 0.5 * n2), (C.Curtain[2] + C.Curtain[3] * n3 * n3) * self.grain, false, true)
			elseif n1 < C.Crumbs * white * heavy * dt then
				sheet:drop(x, y, z, vx * (1 + 0.25 * n2), vy + (1 + 5 * n2) * slow, vz * (1 + 0.25 * n2), (0.07 + 0.42 * n2 ^ 4) * self.grain, n2 > 0.8)
			end
		end)
	end
	self.fore = fore
	-- a great hull drags foam along her whole waterline and leaves a road of it astern, on a quiet sea too
	for j = 1, weight > 0 and C.Rubs[1] or 0 do
		self.count += 1
		local k, turn = roll(self.count, 11) ^ 0.7 * 1.04, j % 2 * 2 - 1
		local out = breadth(self, k, 0) * (k > 1 and roll(self.count, 12) or 1) + C.Rubs[4] * roll(self.count, 13)
		local x, _, z = ShipSim.toWorld(s, turn * (line.x + out), line.y, line.bow + self.long * k)
		local _, ax, az = sea(x, z)
		window:froth(ax, az, C.Rubs[2] * self.size * (0.5 + roll(self.count, 14)), min(way * C.Rubs[3], 1.4) * weight * dt)
	end
	-- a flooded deck runs dry over her low side, through the gaps between the planks and the rail
	for turn = -1, 1, 2 do
		local q = turn < 0 and 1 or 2
		for i = 1, sheet.points do
			local k = C.Runs[1] + (C.Runs[2] - C.Runs[1]) * (i - 1) / (sheet.points - 1)
			local gap = max(cos(i * 6.283 / C.Runs[3]), 0) ^ 1.5
			local flow = clamp(self.deck * gap * (1 - turn * sin(s.roll or 0) * 2.5) * (1 + 0.6 * noise(i * 0.4, self.time * 0.9, turn)), 0, 1)
			local x, y, z = ShipSim.toWorld(s, turn * (line.x + at(line.high, k) + 0.4), hull.deck + 0.2, line.bow + self.long * k)
			local out = turn * (1.5 + 5 * flow) * slow
			sheet:launch(q, i, x, y, z, rx * out + fx * way * 0.9, 0, rz * out + fz * way * 0.9, flow > 0.08 and (4 + 9 * flow) * slow or 0)
		end
	end
	sheet:step(dt, level, function(_: number, x: number, z: number)
		local _, ax, az = sea(x, z)
		window:froth(ax, az, C.Mark * self.size * 0.7, 0.05)
	end)
	window:step(dt)
	if self.green then
		self.green:step(s, function(x: number, z: number): number
			return (sea(x, z))
		end, dt)
		self.deck = max(self.deck, self.green.full)
	end
	self.port = max(self.port * exp(-dt / 0.9), clamp(fell[1] / n, 0, 1))
	self.star = max(self.star * exp(-dt / 0.9), clamp(fell[2] / n, 0, 1))
	self.deck = max(self.deck - dt / C.Drain, clamp(over / (hull.beam * 0.2) + max((s.dig or 0) - 0.5, 0), 0, 1))
	self.first = false
end

return ShipWash

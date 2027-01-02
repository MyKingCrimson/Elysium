--!strict
--!native
--!optimize 2
-- Purpose: the water round one hull for the game, cheap enough for every frame: a strip of finer sea along her planks with the foam on it, the wave she throws aside (looked up in WaveShapes, where BowWave's water was recorded), green water on deck, what runs off it, and patches of spray. Pure maths, no instances.
-- Dependencies: ShipConfig (Lines, Wash, Skirt, Flow), ShipSim, WaveShapes, DeckWash. The drawn sea is passed in as drawn(x, z) -> height, rest x, rest z, r, g, b (nil outside the fine sea).
-- Public: new(hullId, level) -> water; :sea(pose with u and dig, drawn, dt) -> boolean (false: no fine sea here), then :fly(eye, dt); :dip(x, y, z, power) = a blade goes in; :press(x, z, y) -> y for the sea's own corners. To draw, all places counted from her own: .strip { at, normal, r, g, b, faces }, .foam { at, normal, u, v, a, b, faces } (a = closed foam, b = the web it opens into), .groups (each { at, u, v, a, b, w, s, faces, awake }: a = its foam, b = its water, w = how white that foam, s = how light that water), .drops { at, u, v, a, w, faces, awake }. .port .star .fore for the sea, .busy = she throws anything, .tone = the sea's mean colour round her.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")
local WaveShapes = require("./WaveShapes")
local DeckWash = require("./DeckWash")
local W, S, F = ShipConfig.Wash, ShipConfig.Skirt, ShipConfig.Flow
local clamp, max, min, sin, cos, floor, sqrt, abs, exp, noise, acos = math.clamp, math.max, math.min, math.sin, math.cos, math.floor, math.sqrt, math.abs, math.exp, math.noise, math.acos
local vec = vector.create

export type Drawn = (number, number) -> (number?, number, number, number, number, number)

local ACROSS, HELD, FREE, PUSH = WaveShapes.Across, WaveShapes.Held, WaveShapes.Free, WaveShapes.Push
local MOST = PUSH[#PUSH]
local FRAMES, LAST = HELD + FREE, HELD + FREE - 1 -- a slice's age is counted in pictures, 0 to LAST; HELD - 1 is the wave that stands while she pushes
local GRAVITY = 31

local HullWater = {}
HullWater.__index = HullWater

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function at(list: { number }, k: number): number -- k: 0 at the bow, 1 at the stern
	local p = clamp(k, 0, 1) * (#list - 1) + 1
	local i = min(floor(p), #list - 1)
	return list[i] + (list[i + 1] - list[i]) * (p - i)
end

local function roll(self: any): number
	self.count += 1
	local a = sin(self.count * 12.98) * 43758.5
	return a - floor(a)
end

local function zeros(n: number): { number }
	return table.create(n, 0)
end

local function grid(rows: number, cols: number): { { number } }
	local faces = {}
	for r = 0, rows - 2 do
		for i = 1, cols - 1 do
			local a = r * cols + i
			table.insert(faces, { a, a + 1, a + cols })
			table.insert(faces, { a + 1, a + cols + 1, a + cols })
		end
	end
	return faces
end

local function group(corners: number, faces: { { number } }): any
	return { at = table.create(corners, vec(0, 0, 0)), u = zeros(corners), v = zeros(corners), a = zeros(corners), b = zeros(corners), w = table.create(corners, 1), s = table.create(corners, 1), faces = faces, corners = corners, awake = false }
end

-- One ring round a hull (or one of two hulls): down one side and back up the other, with a fan at the stem and at the stern.
local function ringOf(line: any, level: number): any
	local along, fan = F.Along[level], F.Fan[level]
	local fore, aft = line.low[1] > S.Wall, line.low[#line.low] > S.Wall
	if fore or aft then
		fan *= 3
	end
	local m = 2 * (along + 2 * fan + 1)
	local long = line.stern - line.bow
	local ring: any = { m = m, fan = fan, half = m // 2 }
	for _, name in { "k", "side", "share", "ends", "walk", "z", "low", "more", "slant", "slantMore", "wide", "flare", "gap", "up", "sunk", "into", "push", "high", "pile", "foam", "px", "pz", "dx", "dz", "wave", "waveShare", "moved" } do
		ring[name] = zeros(m)
	end
	local blunt = clamp((at(line.low, 0) / (0.5 * line.beam) - W.Blunt[1]) / W.Blunt[2], 0, 1)
	for i = 1, m do
		local first = i <= m // 2
		local j = first and i - 1 or m - i -- counted from the stem
		local share = j < fan and j / fan or j > along + fan and (along + 2 * fan - j) / fan or 1
		local walk = 1
		if share < 1 and (j < fan and fore or j > fan and aft) then
			walk, share = min(share * 1.5, 1), max(share * 3 - 2, 0)
		end
		local k = 0.5 - 0.5 * cos(math.pi * clamp((j - fan) / along, 0, 1))
		local a, b = max(k - 0.04, 0), min(k + 0.04, 1)
		local low, high = at(line.low, k), at(line.high, k)
		ring.k[i], ring.side[i], ring.share[i], ring.ends[i], ring.walk[i], ring.z[i] = k, first and 1 or -1, share, j <= fan and -1 or 1, walk, line.bow + long * k
		ring.low[i], ring.more[i] = low, high - low
		ring.slant[i] = (at(line.low, b) - at(line.low, a)) / ((b - a) * long)
		ring.slantMore[i] = (at(line.high, b) - at(line.high, a)) / ((b - a) * long) - ring.slant[i]
		-- how bluntly she parts the sea there, how her side leans out
		local grow = max((at(line.low, k + 0.05) - at(line.low, k - 0.05)) / ((k + 0.05 - max(k - 0.05, 0)) * long), 0)
		ring.wide[i] = max(grow / sqrt(1 + grow * grow), blunt * (1 - k / W.Blunt[3]))
		ring.flare[i] = clamp((high - low) / line.up, 0, 1)
	end
	for i = 1, m do
		local before = i <= m // 2 and i - 1 or i + 1
		ring.gap[i] = before >= 1 and before <= m and max(abs(ring.z[i] - ring.z[before]), 3) or 3 -- studs the water runs from the place before it, towards the stern
	end
	return ring
end

function HullWater.new(id: string, level: number)
	local hull, lines = ShipConfig.hull(id), ShipConfig.lines(id)
	local line = table.clone(lines)
	line.beam = hull.beam
	local long = line.stern - line.bow
	local size = hull.length / 100
	local heavy = 1 + W.Great * smooth((size - W.GreatFrom) / (W.GreatFull - W.GreatFrom))
	local reach = W.Reach * (1 + W.Longer * (heavy - 1))
	local middles = line.x > 0 and { line.x, -line.x } or { 0 }
	local rows = F.Rows[level]
	local R, solid = #rows, 0
	for r, d in rows do
		if d <= S.Solid then
			solid = r
		end
	end
	local rings = {}
	for h in middles do
		rings[h] = ringOf(line, level)
		rings[h].foam = zeros(rings[h].m * R)
		rings[h].taken = { y = {}, x = {}, z = {}, dy = {}, dx = {}, dz = {} } -- the sea at the sampled rows, and how far each place differs from its two neighbours
	end
	local m = rings[1].m
	-- the strip: all rows that are water. The foam: all but the first, which hangs down inside the hull
	local water, foam = {}, {}
	for h = 0, #middles - 1 do
		for r = 0, R - 2 do
			for i = 0, m - 1 do
				local a, b = r * m + i + 1, r * m + (i + 1) % m + 1
				if r + 2 <= solid then
					local o = h * m * solid
					table.insert(water, { a + o, b + o, a + m + o })
					table.insert(water, { b + o, b + m + o, a + m + o })
				end
				if r >= 1 then
					local o = h * m * (R - 1) - m
					table.insert(foam, { a + o, b + o, a + m + o })
					table.insert(foam, { b + o, b + m + o, a + m + o })
				end
			end
		end
	end
	local many, over = #middles * m * solid, #middles * m * (R - 1)
	local up = vec(0, 1, 0)
	-- a wave for each side of each hull
	local n = F.Stations[level] // #middles
	local waves, groups = {}, {}
	local after = min(reach * F.After, 1.05)
	for h in middles do
		for turn = 1, 2 do
			local g: any = group(n * ACROSS, grid(n, ACROSS))
			g.ring, g.turn, g.seed = rings[h], turn == 1 and 1 or -1, (h * 2 + turn) * 17.3
			g.p, g.age, g.spot, g.along = zeros(n), table.create(n, LAST), zeros(n), zeros(n)
			g.gap, g.gone = after * long / (n - 1), 0 -- studs between two slices, and how far she has run since the last one was cut
			for j = 1, n do
				local k = after * (j - 1) / (n - 1)
				g.along[j] = k * long
				g.spot[j] = acos(1 - 2 * min(k, 1)) / math.pi * F.Along[level] + g.ring.fan -- between which places of the ring it stands, counted from the stem
			end
			table.insert(waves, g)
			table.insert(groups, g)
			-- and the other way about: which slice of the wave stands at a place of the ring
			for i = turn == 1 and 1 or m // 2 + 1, turn == 1 and m // 2 or m do
				local z = g.ring.k[i] * long
				local j = 1
				while j < n and g.along[j + 1] < z do
					j += 1
				end
				g.ring.wave[i], g.ring.waveShare[i] = j < n and j or 0, j < n and clamp((z - g.along[j]) / (g.along[j + 1] - g.along[j]), 0, 1) or 0
			end
		end
	end
	local green = DeckWash.new(id, F.Deck[level], W.Rail * hull.beam)
	local deck: any = nil
	if green then
		deck = group(green.corners, green.faces)
		deck.spot = {}
		for r = 1, green.rows do
			local j = acos(1 - 2 * clamp((green.at[r] - line.bow) / long, 0, 1)) / math.pi * F.Along[level] + rings[1].fan
			deck.spot[r] = floor(j + 0.5) + 1
		end
		table.insert(groups, deck)
	end
	-- the sea that breaks over a great bow
	local sheet: any = nil
	if heavy > 1.3 and level > 0 and line.x == 0 then
		local tall, wide = F.Sheets[level], 11
		sheet = group(tall * wide, grid(tall, wide))
		sheet.rows, sheet.wide, sheet.age, sheet.power, sheet.seed = tall, wide, math.huge, 0, 4.7
		sheet.roof = F.Roofs[id] or 0
		for c = 1, sheet.corners do
			sheet.s[c] = 0.72 -- whole water, darker than the thin stuff beside her
		end
		table.insert(groups, sheet)
	end
	-- what runs off a flooded deck: on each side a curtain that hangs from the rail
	local P = F.Spills[level]
	local spill: any = group(2 * P * 4, {})
	for side = 0, 1 do
		for _, f in grid(4, P) do
			table.insert(spill.faces, { f[1] + side * P * 4, f[2] + side * P * 4, f[3] + side * P * 4 })
		end
	end
	table.insert(groups, spill)
	local drops: any = group(F.Drops[level] * 4, {})
	for d = 0, F.Drops[level] - 1 do
		local a = d * 4 + 1
		table.insert(drops.faces, { a, a + 1, a + 2 })
		table.insert(drops.faces, { a + 1, a + 3, a + 2 })
	end
	for _, name in { "x", "y", "z", "vx", "vy", "vz", "born", "life", "size", "kind", "ground" } do
		drops[name] = zeros(F.Drops[level])
	end
	drops.many, drops.next, drops.last = F.Drops[level], 0, 0
	local mid: { number } = {}
	for r = 3, solid - 1 do
		mid[r] = (rows[r] - rows[2]) / (rows[solid] - rows[2])
	end
	return setmetatable({
		id = id, hull = hull, line = line, level = level, long = long, size = size, slow = sqrt(size), heavy = heavy, weight = (heavy - 1) / W.Great, set = heavy > 1.3 and 2 or 1, reach = reach,
		tame = 1 - W.Tame[1] * smooth((size - W.Tame[2]) / W.Tame[3]), grain = min(size, W.Tame[2]),
		middles = middles, rings = rings, rows = rows, R = R, solid = solid, mid = mid,
		strip = { at = table.create(many, up), normal = table.create(many, up), r = zeros(many), g = zeros(many), b = zeros(many), faces = water, corners = many },
		foam = { at = table.create(over, up), normal = table.create(over, up), u = zeros(over), v = zeros(over), a = zeros(over), b = zeros(over), faces = foam, corners = over },
		waves = waves, groups = groups, green = green, deck = deck, sheet = sheet, spill = spill, drops = drops,
		time = 0, run = 0, count = 0, turn = 0, first = true, busy = false, full = 0, over = 0, port = 0, star = 0, fore = 0, shed = 1, blow = zeros(#waves), dug = zeros(#waves), owed = zeros(#waves), lean = zeros(#waves), tone = { 0.2, 0.4, 0.4 },
		pose = nil :: any, windX = 0, windZ = 0,
	}, HullWater)
end

-- How hard she throws the sea aside at each place of her bow. Studs per second, as ShipWash has it.
local function pushes(self: any, h: number, dt: number)
	local ring, hull = self.rings[h], self.hull
	local slow, heavy, weight, reach, way = self.slow, self.heavy, self.weight, self.reach, self.way
	local K, sunk, into, push, high, wide, flare = ring.k, ring.sunk, ring.into, ring.push, ring.high, ring.wide, ring.flare
	local rail, draft, half = self.rail, hull.draft, ring.half
	local quick, calm = min(dt * W.Quick, 1), self.first
	local now, plank = ring.level, ring.plank
	local parts, most = W.Parts * slow, min(W.Most * slow * heavy ^ 1.2, W.Farthest * (1 + W.Walls * (ring.wide[1] > 0.5 and 1 or 0)))
	local drop = W.Drop * heavy ^ 1.7
	local idle = way < 4
	local third = ring.fan + F.Along[self.level] // 3
	local tilt = self.first and 0 or clamp((sunk[third] - sunk[ring.m + 1 - third]) / (W.Tilts * hull.beam), -1, 1)
	for turn = 1, 2 do
		local q = (h - 1) * 2 + turn
		local low = turn == 1 and tilt or -tilt -- 1: she leans onto this side, which throws wider and heavier
		self.lean[q] += (low - self.lean[q]) * min(dt * 4, 1)
		self.blow[q] *= exp(-dt / (W.BurstLasts * slow))
		local blow, fresh, digs, before = self.blow[q], 0, 0, math.huge
		for j = 1, half do
			local i = turn == 1 and j or ring.m + 1 - j
			local k = K[i]
			local s = now[i] - plank[i]
			local rate = calm and 0 or clamp((s - sunk[i]) / dt, -90, 90)
			local foot = plank[i]
			sunk[i] = s
			if s - rail > self.over then
				self.over = s - rail
			end
			if s > -0.15 * draft and -ring.z[i] > self.fore then
				self.fore = -ring.z[i]
			end
			if k >= reach then
				push[i] = 0
				high[i] = foot
				continue
			end
			into[i] += (rate - into[i]) * quick
			local wet = smooth((s + 0.35 * draft) / (0.5 * draft))
			local p = (min(way * wide[i] * W.Cut, parts) + max(into[i], 0) * (W.Flat + W.Flare * flare[i]) * drop) * (1 - 0.4 * smooth(k / reach)) * (1 - smooth((k / reach - 0.55) / 0.45)) * wet
			if weight > 0 and k < W.BurstTo then -- a great bow that falls in bursts the sea from her foremost point aft, all at once
				local hit = smooth((into[i] / slow - W.BurstFrom) / (W.BurstFull - W.BurstFrom)) * wet
				fresh = max(fresh, hit)
				if k < W.Falls[3] then
					digs = max(digs, hit * smooth(((high[i] - foot) / dt / slow + W.Falls[1]) / (W.Falls[1] + W.Falls[2])))
				end
				p = max(p, blow * weight * W.Burst * slow * (1 - 0.5 * smooth(k / W.BurstTo)) * wet)
			end
			high[i] = foot
			p = min(p, most) * (1 + W.Uneven * low)
			p = push[i] + (p - push[i]) * min(dt * (p > push[i] and 22 + 12 * low or 9), 1)
			p = min(p, before * 1.1 + 2 * slow) -- the stem cuts in first, the blow runs aft along her side
			push[i], before = p, p
			if idle then -- at anchor small waves only lap at her
				push[i] = p * clamp((p / slow - F.Laps[1]) / F.Laps[2], 0, 1)
			end
		end
		self.blow[q] = max(self.blow[q], fresh)
		self.dug[q] = max(self.dug[q] * exp(-dt / (W.BurstLasts * slow)), digs)
	end
end

-- The strip of finer sea and the foam on it. First of the two halves of a step.
function HullWater.sea(self: any, pose: any, drawn: Drawn, dt: number): boolean
	local x0, y0, z0 = pose.x, pose.y, pose.z
	if not drawn(x0, z0) then
		self.first = true
		return false
	end
	self.pose = pose
	self.time += dt
	local line, hull, size, slow = self.line, self.hull, self.size, self.slow
	local way = max(pose.u or 0, 0)
	self.way, self.run = way, self.run + way * dt
	self.rail = hull.deck - line.y + W.Rail * hull.beam
	self.over, self.fore = -1e9, -math.huge
	local a1, a2, a3 = ShipSim.toWorld(pose, 1, 0, 0) -- her three directions, once
	local b1, b2, b3 = ShipSim.toWorld(pose, 0, 1, 0)
	local c1, c2, c3 = ShipSim.toWorld(pose, 0, 0, 1)
	a1, a2, a3, b1, b2, b3, c1, c2, c3 = a1 - x0, a2 - y0, a3 - z0, b1 - x0, b2 - y0, b3 - z0, c1 - x0, c2 - y0, c3 - z0
	self.a1, self.a2, self.a3, self.b1, self.b2, self.b3, self.c1, self.c2, self.c3 = a1, a2, a3, b1, b2, b3, c1, c2, c3
	self.turn = 1 - self.turn
	local all, turn = self.first, self.turn
	local rows, R, solid, mid = self.rows, self.R, self.solid, self.mid
	local strip, foam = self.strip, self.foam
	local AT, NORMAL, CR, CG, CB = strip.at, strip.normal, strip.r, strip.g, strip.b
	local FAT, FN, FU, FV, FA, FB = foam.at, foam.normal, foam.u, foam.v, foam.a, foam.b
	local baseY, moreY, steep = line.y, line.up, max(b2, 0.3)
	local cover = (hull.deck + S.Over) * b2
	local studs, bows = F.Lace, self.reach
	-- its picture runs along her way and is drawn out by it; it stays in the water while she leaves it behind
	local stretched = studs * F.Drawn
	local ua, ub, va, vb, gone = a1 / studs, a3 / studs, c1 / stretched, c3 / stretched, self.run / stretched % 1
	local lift, foamLift = S.Lift, S.Lift + S.FoamLift
	local r0, g0, b0, tones = 0, 0, 0, 0
	for h, middle in self.middles do
		local ring = self.rings[h]
		local m = ring.m
		local K, SIDE, SHARE, ENDS, WALK, Z = ring.k, ring.side, ring.share, ring.ends, ring.walk, ring.z
		local LOW, MORE, SLANT, SLANTMORE, UP = ring.low, ring.more, ring.slant, ring.slantMore, ring.up
		local PX, PZ, DX, DZ = ring.px, ring.pz, ring.dx, ring.dz
		local taken = ring.taken
		ring.level, ring.plank = ring.level or zeros(m), ring.plank or zeros(m)
		ring.outer = ring.outer or zeros(m)
		local own = (h - 1) * m * solid
		for i = 1, m do
			local side, share, up = SIDE[i], SHARE[i], UP[i]
			local f = clamp((up - baseY) / moreY, -1, 1.6)
			local off = middle + side * max(LOW[i] + MORE[i] * f, 0.3) * WALK[i]
			local z = Z[i]
			PX[i], PZ[i] = a1 * off + b1 * up + c1 * z, a3 * off + b3 * up + c3 * z
			ring.plank[i] = y0 + a2 * off + b2 * baseY + c2 * z
			-- outwards: square to her side, fanned round at the ends
			local grow = SLANT[i] + SLANTMORE[i] * f
			local q = sqrt(1 + grow * grow)
			local oa, ob = side / q * share, -grow / q * share + (1 - share) * ENDS[i]
			local dx, dz = a1 * oa + c1 * ob, a3 * oa + c3 * ob
			q = max(sqrt(dx * dx + dz * dz), 1e-3)
			DX[i], DZ[i] = dx / q, dz / q
		end
		-- the sea is asked at a few rows, each time at every other place; the places between keep how far they differ from their neighbours
		local slot, MOVED = 0, ring.moved
		for r = 2, R do
			if r > 2 and r < solid then
				continue
			end
			slot += 1
			local d = rows[r]
			local o = (slot - 1) * m
			local Y, X, Q, EY, EX, EQ = taken.y, taken.x, taken.z, taken.dy, taken.dx, taken.dz
			local paints = r <= solid
			local row = own + (r - 1) * m
			-- farther out the sea is asked row by row in turn; meanwhile a row goes up and down with the one at the strip's edge. The last is always clear and needs no asking
			if r == R and r > solid or r > solid and not all and (r + turn) % 2 == 0 then
				local from = r == R and o - m or o
				for i = 1, m do
					Y[o + i], X[o + i], Q[o + i] = Y[from + i] + (r == R and 0 or MOVED[i]), X[from + i], Q[from + i]
				end
				continue
			end
			if slot == 2 and not all then
				for i = 1, m do
					MOVED[i] = -Y[o + i]
				end
			end
			for i = all and 1 or 1 + turn, m, all and 1 or 2 do
				local x, z = x0 + PX[i] + DX[i] * d, z0 + PZ[i] + DZ[i] * d
				local y, rx, rz, cr, cg, cb = drawn(x, z)
				if not y then
					self.first = true
					return false
				end
				Y[o + i], X[o + i], Q[o + i] = y, rx - x, rz - z
				if paints then
					CR[row + i], CG[row + i], CB[row + i] = cr, cg, cb
					if slot == 2 then
						r0, g0, b0, tones = r0 + cr, g0 + cg, b0 + cb, tones + 1
					end
				end
			end
			if not all then
				for i = 2 - turn, m, 2 do
					local a, b = o + (i - 2) % m + 1, o + i % m + 1
					if r == 2 and K[i] < bows then -- what she throws hangs on how fast the sea comes up here: no guessing
						local x, z = x0 + PX[i] + DX[i] * d, z0 + PZ[i] + DZ[i] * d
						local y, rx, rz = drawn(x, z)
						if not y then
							self.first = true
							return false
						end
						Y[o + i], X[o + i], Q[o + i] = y, rx - x, rz - z
						continue
					end
					Y[o + i], X[o + i], Q[o + i] = (Y[a] + Y[b]) * 0.5 + EY[o + i], (X[a] + X[b]) * 0.5 + EX[o + i], (Q[a] + Q[b]) * 0.5 + EQ[o + i]
				end
			end
			if slot == 2 and not all then
				for i = 1, m do
					MOVED[i] += Y[o + i]
				end
			end
			for i = all and 1 or 1 + turn, m, all and 1 or 2 do
				local a, b = o + (i - 2) % m + 1, o + i % m + 1
				EY[o + i], EX[o + i], EQ[o + i] = Y[o + i] - (Y[a] + Y[b]) * 0.5, X[o + i] - (X[a] + X[b]) * 0.5, Q[o + i] - (Q[a] + Q[b]) * 0.5
			end
			if paints and slot == 2 then
				for s = 3, solid - 1 do -- the rows between take a share of both
					local t, c, c0, c2_ = mid[s], own + (s - 1) * m, own + m, row
					for i = all and 1 or 1 + turn, m, all and 1 or 2 do
						CR[c + i], CG[c + i], CB[c + i] = CR[c0 + i] + (CR[c2_ + i] - CR[c0 + i]) * t, CG[c0 + i] + (CG[c2_ + i] - CG[c0 + i]) * t, CB[c0 + i] + (CB[c2_ + i] - CB[c0 + i]) * t
					end
				end
				for i = all and 1 or 1 + turn, m, all and 1 or 2 do
					CR[own + i], CG[own + i], CB[own + i] = CR[own + m + i], CG[own + m + i], CB[own + m + i]
				end
			end
		end
		local Y, X, Q = taken.y, taken.x, taken.z
		for i = 1, m do
			ring.level[i] = Y[i]
			ring.outer[i] = Y[min(slot - 1, 2) * m + i]
		end
		pushes(self, h, dt)
		-- where every corner stands now. The sea about her piles up where she rubs
		local PILE, PUSH_ = ring.pile, ring.push
		local rises, mostPile = min(dt * W.Rises * 0.5, 1), W.PileMost * size
		local ownF = (h - 1) * m * (R - 1)
		local laps = W.Laps * slow
		for i = 1, m do
			local p = PUSH_[i]
			PILE[i] += ((p > laps and min(p * p * W.Pile + 0.05 * p, mostPile) or 0) - PILE[i]) * rises
			local pile = PILE[i]
			local px, pz, dx, dz = PX[i], PZ[i], DX[i], DZ[i]
			local a, b = Y[i] - y0, Y[m + i] - y0
			local off = (ring.plank[i] - y0 - b2 * baseY)
			local cap = off + cover
			UP[i] = clamp((a + pile - off) / steep, -40, 40)
			local d = rows[1]
			local y = min(a + pile, cap)
			AT[own + i] = vec(px + dx * d, y - S.Under + lift, pz + dz * d)
			d = rows[2]
			AT[own + m + i] = vec(px + dx * d, y + lift, pz + dz * d)
			local rx, rz, rx2, rz2 = X[i], Q[i], X[m + i], Q[m + i]
			FAT[ownF + i] = vec(px + dx * d, y + foamLift, pz + dz * d)
			local ox, oz = px + dx * d + rx, pz + dz * d + rz
			FU[ownF + i], FV[ownF + i] = ox * ua + oz * ub, ox * va + oz * vb - gone
			for r = 3, solid - 1 do
				local t = mid[r]
				d = rows[r]
				y = a + (b - a) * t + pile * (1 - t * t)
				AT[own + (r - 1) * m + i] = vec(px + dx * d, y + lift, pz + dz * d)
				local c = ownF + (r - 2) * m + i
				FAT[c] = vec(px + dx * d, y + foamLift, pz + dz * d)
				ox, oz = px + dx * d + rx + (rx2 - rx) * t, pz + dz * d + rz + (rz2 - rz) * t
				FU[c], FV[c] = ox * ua + oz * ub, ox * va + oz * vb - gone
			end
			d = rows[solid]
			AT[own + (solid - 1) * m + i] = vec(px + dx * d, b + lift, pz + dz * d)
			local c = ownF + (solid - 2) * m + i
			FAT[c] = vec(px + dx * d, b + foamLift, pz + dz * d)
			ox, oz = px + dx * d + rx2, pz + dz * d + rz2
			FU[c], FV[c] = ox * ua + oz * ub, ox * va + oz * vb - gone
			for r = solid + 1, R do -- farther out only foam lies on the sea
				d = rows[r]
				c += m
				local o = (r - solid + 1) * m + i
				FAT[c] = vec(px + dx * d, Y[o] - y0 + foamLift * 2, pz + dz * d)
				ox, oz = px + dx * d + X[o], pz + dz * d + Q[o]
				FU[c], FV[c] = ox * ua + oz * ub, ox * va + oz * vb - gone
			end
		end
		-- which way each corner faces, for the light: half of them each time
		for r = 2, solid do
			local row = own + (r - 1) * m
			local o, n = r < solid and row + m or row, r > 2 and row - m or row
			for i = all and 1 or 1 + turn, m, all and 1 or 2 do
				local d = AT[row + i % m + 1] - AT[row + (i - 2) % m + 1]
				local e = AT[o + i] - AT[n + i]
				local v = vector.cross(d, e)
				local y = v.y
				local q = vector.magnitude(v)
				if q > 1e-4 then
					v = v / (y < 0 and -q or q)
					NORMAL[row + i] = v
					if r == 2 then
						NORMAL[own + i] = v
					end
					FN[ownF + (r - 2) * m + i] = v
					for out = r == solid and solid + 1 or R + 1, R do
						FN[ownF + (out - 2) * m + i] = v
					end
				end
			end
		end
		-- the foam: made where she rubs and where thrown water lands, carried aft along her, spread outwards, and gone after a while
		local FOAM, GAP, WAVE = ring.foam, ring.gap, ring.wave
		local fade, spread = exp(-dt / (F.Lasts * slow)), min(F.Spread * dt, 0.3)
		local froth, lands, rubs = F.Froth * self.tame * dt, F.Lands * dt, self.weight * min(way * F.Rubs, 0.8) * dt
		local first = (h - 1) * 2
		for way_ = 1, 2 do
			local g = self.waves[first + way_]
			local P, AGE, TIP = g.p, g.age, g.tip
			for j = ring.half, 1, -1 do
				local i = way_ == 1 and j or m + 1 - j
				local before = way_ == 1 and i - 1 or i + 1
				local carried = min(way * dt / GAP[i], 1)
				local p = PUSH_[i]
				local tip, hit = 0, 0
				local w = WAVE[i]
				if w > 0 and TIP and P[w] > 2 and AGE[w] > 3 and AGE[w] < LAST - 3 then
					tip, hit = TIP[w], lands * P[w]
				end
				local inner = 0
				for r = 2, R do
					local c = (r - 1) * m + i
					local f = FOAM[c]
					local from = j > 1 and FOAM[(r - 1) * m + before] or 0
					f += (from - f) * carried
					f += (inner - f) * spread
					if r <= 3 then
						f += p * froth + rubs
					end
					if hit > 0 then
						local near = 1 - abs(rows[r] - tip) / F.Mark
						if near > 0 then
							f += hit * near
						end
					end
					f = min(f * fade, 1.25)
					FOAM[c] = f
					local bare = j <= ring.fan + 6 and 1 / (1 + PILE[i] * PILE[i] * 0.6) or 1 -- the swell that stands before her stem is clear water
					inner = f
					local o = ownF + (r - 2) * m + i
					if r < R then
						if r > 2 and f > 0.06 then -- the farther from her the more it is torn, in patches that stay in the water
							f -= F.Torn * (r - 2) / (R - 2) * clamp(0.5 + 1.4 * noise(FV[o] * 11, FU[o] * 9, 4.4), 0, 1)
						end
						FA[o], FB[o] = clamp((f - 0.5) * 1.5, 0, 0.9) * bare, clamp((f - 0.06) * 1.7, 0, 0.95) * bare
					end -- its outer rim is always clear
				end
			end
		end
	end
	if tones > 0 then
		local t, k = self.tone, all and 1 or 0.1
		t[1] += (r0 / tones - t[1]) * k
		t[2] += (g0 / tones - t[2]) * k
		t[3] += (b0 / tones - t[3]) * k
	end
	self.first = false
	return true
end

-- Spray: a patch of it (kind 1) or a loose drop (2) leaves a place, counted in the world, and lands where the sea is now.
function HullWater.spray(self: any, x: number, y: number, z: number, vx: number, vy: number, vz: number, size: number, kind: number, ground: number)
	local d = self.drops
	if d.many == 0 then
		return
	end
	local i = d.next % d.many + 1
	d.next = i
	local life = (vy + sqrt(max(vy * vy + 2 * GRAVITY * max(y - ground, 0), 0))) / GRAVITY
	d.ground[i] = ground
	d.x[i], d.y[i], d.z[i], d.vx[i], d.vy[i], d.vz[i], d.born[i], d.life[i], d.size[i], d.kind[i] = x, y, z, vx, vy, vz, self.time, min(life + 0.1, 2.2 * self.slow), size, kind
	d.last = max(d.last, self.time + d.life[i])
end

function HullWater.dip(self: any, x: number, y: number, z: number, power: number)
	if power > 0.4 then
		for _ = 1, 2 do
			self:spray(x, y, z, (roll(self) - 0.5) * 6, (4 + 5 * roll(self)) * power, (roll(self) - 0.5) * 6, 0.5 + 0.5 * roll(self), 1, y)
		end
	end
end

-- Where the wave stands that she throws aside on one side.
local function wave(self: any, q: number, dt: number): number
	local g = self.waves[q]
	local ring, n = g.ring, #g.p
	local P, AGE, SPOT, ALONG, gap = g.p, g.age, g.spot, g.along, g.gap
	local TIP = g.tip or zeros(n)
	g.tip = TIP
		local PUSHED, slow, size, way = ring.push, self.slow, self.size, self.way
	local great = self.set == 2
	local fell, live = 0, false
	-- the slices stand still in the sea while she runs past them: at every gap a new one is cut at her stem and the last is let go
	g.gone += way * dt
	while g.gone >= gap do
		g.gone -= gap
		table.move(P, 1, n - 1, 2)
		table.move(AGE, 1, n - 1, 2)
		P[1], AGE[1] = 0, LAST
	end
	local part, farthest = g.gone / gap, ring.half - 1.001
	local head, step = g.turn == 1 and 1 or ring.m, g.turn
	for j = n, 1, -1 do
		local spot = min(SPOT[j] + (SPOT[min(j + 1, n)] - SPOT[j]) * part, farthest)
		local f = spot % 1
		local i = head + step * (spot - f)
		local p = (PUSHED[i] + (PUSHED[i + step] - PUSHED[i]) * f) / slow
		p = min(p * (F.Strong - F.Tamer * p), F.Most)
		local now, age = P[j], AGE[j]
		local free = max((age - HELD + 1) / FREE, 0) -- 0 while it is held, 1 when all of it is down
		local grows = (HELD - 1) / (WaveShapes.Hold(now) * slow * F.Rises) * dt
		if p > F.Least and p >= now * 0.97 * (1 - free) then
			if free > 0.3 or now < F.Least then
				P[j], AGE[j] = p, 0 -- what was there has nearly landed: fresh water goes up
			else
				P[j] = now + (p - now) * min(dt * (p > now and 25 or 2), 1)
				AGE[j] = free > 0 and age - (age - HELD + 1) * min(dt * 6, 1) or min(age + grows, HELD - 1)
			end
			live = true
		elseif now > F.Least and age < LAST then
			local later = min(age + (age < HELD - 1 and grows or FREE / (WaveShapes.Lasts(min(now, MOST), great) * slow * F.Falls) * dt), LAST)
			if age < F.Landed and later >= F.Landed then
				fell += min(now / 22, 1.3)
			end
			AGE[j] = later
			live = true
		else
			P[j], AGE[j] = 0, LAST
		end
	end
	if not live then
		g.awake = false
		return 0
	end
	g.awake = true
	local OUT, HIGH, STATE, MUCH = WaveShapes.out[self.set], WaveShapes.high[self.set], WaveShapes.state[self.set], WaveShapes.much[self.set]
	local AT, U, V, A, B, WHITE = g.at, g.u, g.v, g.a, g.b, g.w
	local heave = 1 + F.Heaves * self.dug[q] * self.weight -- a bow that plunges hard throws higher
	local y0, lace = self.pose.y, F.Lace * 0.5 * size ^ 0.5
	local turned = (self.run / lace) % 1
	local widest = self.rows[min(self.R, self.solid + 1)]
	local LEVEL, OUTER, PILE, PX, PZ, DX, DZ = ring.level, ring.outer, ring.pile, ring.px, ring.pz, ring.dx, ring.dz
	local low = self.lean[q]
	for j = 1, n do
		local spot = min(SPOT[j] + (SPOT[min(j + 1, n)] - SPOT[j]) * part, farthest)
		local f = spot % 1
		local i = head + step * (spot - f)
		local i2 = i + step
		local px, pz = PX[i] + (PX[i2] - PX[i]) * f, PZ[i] + (PZ[i2] - PZ[i]) * f
		local sea = LEVEL[i] + PILE[i] + (LEVEL[i2] + PILE[i2] - LEVEL[i] - PILE[i]) * f - y0
		local o = (j - 1) * ACROSS
		local p, age = P[j], AGE[j]
		if p < F.Least or age >= LAST - 0.5 then
			local hidden = vec(px, sea - 1.5 * size, pz)
			for c = o + 1, o + ACROSS do
				AT[c], A[c], B[c] = hidden, 0, 0
			end
			TIP[j] = 0
			continue
		end
		-- evened out against the slices beside it, so that her lip is a line and not a row of teeth
		local l1, l2 = max(j - 1, 1), min(j + 1, n)
		if P[l1] < F.Least then
			l1 = j
		end
		if P[l2] < F.Least then
			l2 = j
		end
		p, age = p * 0.5 + (P[l1] + P[l2]) * 0.25, age * 0.5 + (AGE[l1] + AGE[l2]) * 0.25
		local dx, dz = DX[i] + (DX[i2] - DX[i]) * f, DZ[i] + (DZ[i2] - DZ[i]) * f
		local slope = (OUTER[i] + (OUTER[i2] - OUTER[i]) * f - y0 - sea) / widest
		-- between which throws and which pictures of them it lies
		local l = 1
		while l < #PUSH - 1 and PUSH[l + 1] < p do
			l += 1
		end
		local fp = clamp((p - PUSH[l]) / (PUSH[l + 1] - PUSH[l]), 0, 1)
		local a0 = min(floor(age), LAST - 1)
		local fa = age - a0
		local w1, w2, w3, w4 = (1 - fp) * (1 - fa), (1 - fp) * fa, fp * (1 - fa), fp * fa
		local i1 = ((l - 1) * FRAMES + a0) * ACROSS
		local s2, s3 = i1 + ACROSS, i1 + FRAMES * ACROSS
		local s4 = s3 + ACROSS
		-- no wave is even: it goes in broad tongues, which stand still in the sea while she runs past
		local place = (ALONG[j] + g.gone - self.run) / size
		local wild = 1 + 0.5 * noise(place * 0.1, g.seed, 0.5) + 0.1 * low
		local tongue = F.Tongues * noise(place * 0.24, g.seed, 7.5)
		local fade = min((n - j + 1 - part) / 4, 1) * clamp((LAST - age) / 4, 0, 1) * ((l1 == j or l2 == j) and 0.1 or 1)
		local u = (ALONG[j] + g.gone) / lace - turned
		local pale, older = 1 / (F.Pales * p * size), max(age - HELD, 0) * 0.08
		local start, tip = (j - 0.8 + part) / 2.2, 0 -- its foremost end is ragged
		for c = 1, ACROSS do
			local q1, q2, q3, q4 = i1 + c, s2 + c, s3 + c, s4 + c
			local t = wild + tongue * c
			local e = (OUT[q1] * w1 + OUT[q2] * w2 + OUT[q3] * w3 + OUT[q4] * w4) * size * t
			local up = HIGH[q1] * w1 + HIGH[q2] * w2 + HIGH[q3] * w3 + HIGH[q4] * w4
			up *= up > 0 and heave or 1
			WHITE[o + c] = clamp(0.1 + up * size * pale + older, 0, 1) -- clear green at its foot, white at its lip, white all through once it comes down
			local state = STATE[q1] * w1 + STATE[q2] * w2 + STATE[q3] * w3 + STATE[q4] * w4
			local much = min(MUCH[q1] * w1 + MUCH[q2] * w2 + MUCH[q3] * w3 + MUCH[q4] * w4, 1) * fade
			if start < 1.5 then
				much *= clamp(start + 0.9 * noise(c * 0.45, start * 2.5, g.seed) * min(start * 4, 1), 0, 1)
			end
			local k = o + c
			AT[k] = vec(px + dx * e, sea + slope * (e < widest and e or widest) + (up > 0 and up * t or up) * size, pz + dz * e)
			U[k], V[k] = u, e / lace
			-- torn below 0.4: the water itself goes, its foam stays in webs and then goes too; from there to 1 it is whole and less and less white
			local lip = clamp((ACROSS - c) * 0.22 - older * 0.7 + 0.5 * noise(place * 0.8, c * 0.3, g.seed + 3), 0, 1) -- its rim is never a cut edge, and wears away while it falls
			local thin = clamp(0.5 + 1.3 * noise(place * 0.45, c * 0.4, g.seed), 0.1, 1) -- clear in some places, hardly there in others, never one pane
			B[k] = much * lip * thin * (state > 0.45 and 0.8 or state > 0.1 and (state - 0.1) * 2.28 or 0)
			A[k] = much * (0.04 + 0.96 * lip) * (0.3 + 0.7 * WHITE[k]) * (state < 0.25 and 0.4 + state * 2.4 or state < 0.38 and 1 or max(1 - (state - 0.38) * 2.8, 0))
			tip = e
		end
		TIP[j] = tip
		-- its lip crumbles into patches of spray
		if age > 2 and age < LAST - 5 and p > F.Crumbles and roll(self) < F.Crumbs * dt * p / 23 * (1 + 2 * self.weight) then
			local k = o + 5 + floor(roll(self) * 5)
			local v, r1 = AT[k], roll(self)
			self:spray(self.pose.x + v.x, y0 + v.y, self.pose.z + v.z, dx * p * slow * 0.45 * (0.6 + r1), (2 + 7 * r1) * slow * (age < HELD and 1.6 or 0.5), dz * p * slow * 0.45 * (0.6 + r1), (1.2 + 1.8 * r1) * self.grain * (1 + self.weight), 1, y0 + sea)
		end
	end
	return fell
end

-- Where a great bow digs in, white water goes up over her rail, on both sides of her stem.
local function plume(self: any, q: number, dt: number)
	local hard = max(self.dug[q] - W.Plume[9], 0) / (1 - W.Plume[9]) * self.weight
	self.owed[q] = hard > 0 and min(self.owed[q] + F.Plume * self.drops.many * hard * dt, 12) or 0
	local g, slow = self.waves[q], self.slow
	local ring = g.ring
	while self.owed[q] >= 1 do
		self.owed[q] -= 1
		local r1, r2, r3, r4 = roll(self), roll(self), roll(self), roll(self)
		local i = g.turn == 1 and ring.fan + 1 + floor(r1 * r1 * 6) or ring.m - ring.fan - floor(r1 * r1 * 6)
		local out = (r4 < W.Plume[8] and -0.5 or 0.4 + r2) * W.Plume[4] * slow
		local x, z, sea = self.pose.x + ring.px[i] + ring.dx[i], self.pose.z + ring.pz[i] + ring.dz[i], ring.level[i]
		self:spray(x, sea, z, ring.dx[i] * out - self.c1 * self.way * 0.8, (W.Plume[2] * (0.5 + 0.7 * r2) + W.Plume[3] * r3 * hard) * slow, ring.dz[i] * out - self.c3 * self.way * 0.8, (W.Plume[5] + W.Plume[6] * r4 * r4) * 1.5 * self.grain, 1, sea)
	end
end

-- A great bow that plunges hard goes through the sea: a sheet of it climbs over her stem from side to side, hangs there a moment and comes down on her deck.
local function breaks(self: any, dt: number)
	local g = self.sheet
	if not g then
		return
	end
	local hard = (max(self.dug[1], self.dug[2] or 0) - F.Breaks[1]) / (1 - F.Breaks[1])
	if hard > 0 and self.way > 4 then
		if g.age > F.Breaks[4] then
			g.age, g.power = 0, hard
		elseif g.age < F.Breaks[2] then
			g.power = max(g.power, hard)
		end
	end
	g.age += dt / self.slow
	g.awake = g.age < F.Breaks[4]
	if not g.awake then
		return
	end
	local hull, line, size, age = self.hull, self.line, self.size, g.age
	local rise, sinks = smooth(age / F.Breaks[2]), smooth((age - F.Breaks[3]) / (F.Breaks[4] - F.Breaks[3]))
	local high = F.Sheet[1] * size * (0.55 + 0.45 * g.power) * rise * (1 - 0.85 * sinks)
	local ahead = F.Sheet[3] * size
	local far = ahead + F.Sheet[2] * size * (0.35 + 0.65 * smooth(age / F.Breaks[3])) + sinks * 9 * size -- how far aft it reaches
	local a1, a2, a3, b1, b2, b3, c1, c2, c3 = self.a1, self.a2, self.a3, self.b1, self.b2, self.b3, self.c1, self.c2, self.c3
	local AT, U, V, A, B, WHITE, wide = g.at, g.u, g.v, g.a, g.b, g.w, g.wide
	local rail, deck, lace = line.y + self.rail, hull.deck + 0.4, F.Lace * 0.5
	local gone = self.run / lace % 1
	local there = rise * (1 - sinks * sinks)
	for r = 0, g.rows - 1 do
		local v = r / (g.rows - 1)
		local z = line.bow - ahead + far * v
		local half = at(line.high, (z - line.bow) / self.long)
		if z < line.bow then
			half *= max(1 - (line.bow - z) / (ahead * 1.6), 0.3)
		end
		local climbs = smooth(v / 0.3)
		local floor_ = line.y + (rail - line.y) * climbs + (deck - rail) * smooth((v - 0.45) / 0.55)
		local arch = sin(math.pi * v ^ 0.75)
		local covered = g.roof * smooth((v - 0.12) / 0.4)
		local torn = 0.5 + 0.9 * noise(v * 3, g.seed, self.time * 0.6)
		for i = 1, wide do
			local a = (i - 1) / (wide - 1) * 2 - 1
			local over = max(abs(a) - 0.7, 0) / 0.3 -- its outer edges hang over her rails into the wave beside her, so that nothing gapes there
			local x = a * (half + F.Sheet[4] * size * over)
			local lump = noise(a * 2.3 + g.seed, v * 2.6 - age * 0.8, 3.3)
			local y = floor_ + covered * (1 - 0.85 * a * a) + high * arch * (1 - 0.3 * a * a) * (1 + 1.1 * lump) - (floor_ - line.y) * 0.75 * over * over
			local c = r * wide + i
			AT[c] = vec(a1 * x + b1 * y + c1 * z, a2 * x + b2 * y + c2 * z, a3 * x + b3 * y + c3 * z)
			U[c], V[c] = x / lace, z / lace * 0.6 - gone
			local edge = (1 - (g.roof > 0 and 0.3 or 0.8) * over) * smooth(min((v - (g.roof > 0 and 0.04 or 0.16)) * 3, -- where it climbs steeply before her stem only spray shows
				 (1 - v) * 1.8, (1 - abs(a)) * 1.9, 0.9) + lump * 0.9 - 0.12) * (r > 0 and r < g.rows - 1 and i > 1 and i < wide and 1 or 0)
			local white = clamp(0.15 + arch * 0.9 + lump * 0.5 + sinks, 0, 1)
			WHITE[c] = white
			local shreds = noise(a * 4.5 + g.seed, v * 4 - age * 1.2, 8.1)
			B[c] = there * edge * clamp(0.6 + shreds * 1.6 - sinks * (0.5 + torn), 0, 1) * 0.55
			A[c] = there * edge * clamp(white * 1.25 - 0.1 + shreds * 1.3 - sinks * (0.3 + torn), 0, 1)
		end
	end
	if self.green and age > F.Breaks[2] and age < F.Breaks[4] then
		self.green:pour(line.bow - ahead + far * 0.85, F.Breaks[5] * g.power * dt * self.shed)
	end
end

-- Green water on her deck, and what runs off it over her low side. Nothing at all is done while she is dry.
local function aboard(self: any, dt: number)
	local green, deck, spill, pose = self.green, self.deck, self.spill, self.pose
	local hit = 0
	if green then -- thrown water that comes down on her own deck
		local ring = self.rings[1]
		for i = ring.fan + 1, ring.half do
			local p = max(ring.push[i], ring.push[ring.m + 1 - i]) / self.slow - W.Over
			if p > 0 and (pose.u or 0) > 2 then
				green:pour(ring.z[i], p * dt * F.Pours * self.shed)
				hit = p
			end
		end
	end
	if green and (self.over > 0 or green.full > 0 or hit > 0 or green.wet > 0) then
		local level, m = self.rings[1].level, self.rings[1].m
		local spot = deck.spot
		green.shed = self.shed
		green:step(pose, function(_: number, _: number, r: number): number
			local i = spot[r]
			return (level[i] + level[m + 1 - i]) * 0.5
		end, dt)
		self.full = max(self.full, green.full)
		deck.awake = green.full > 0.02 or green.wet > 0
		if deck.awake then
			green:lay()
			local AT, X, Y, Z, WHITE, MUCH, U, V, A, B, U0, V0 = deck.at, green.x, green.y, green.z, green.white, green.much, deck.u, deck.v, deck.a, deck.b, green.u, green.v
			local THIN, DAMP, SHADE, cols = green.thin, green.damp, deck.s, green.cols
			local x0, y0, z0, lace = pose.x, pose.y, pose.z, F.Lace * 0.5
			local turned, turnedAt = floor(U0[1] / lace), green.run / green.gap * 0.55 -- it runs along with the water
			for c = 1, deck.corners do
				AT[c] = vec(X[c] - x0, Y[c] - y0, Z[c] - z0)
				U[c], V[c] = V0[c] / lace, U0[c] / lace - turned
				-- a thin sheet hardly hides the boards; where it has run off they stay dark and shine until they are dry
				local row, col = (c - 1) // cols, (c - 1) % cols
				local much, thin, damp = MUCH[c], THIN[c], DAMP[row + 1]
				-- torn, and soft at all its ends: the boards' own edge is never the water's
				local ends = min(col, cols - 1 - col, row, 2) * 0.5
				local torn = clamp(ends * 1.1 + 1.3 * noise(row * 0.55 - turnedAt, col * 0.8, 2.7) - 0.15, 0, 1)
				B[c], A[c] = max(max(much * 0.88, thin * 0.5) * torn, damp * F.Damp * min(ends + 0.3, 1)), max(much, thin * 0.7) * WHITE[c] * torn * F.Milk
				SHADE[c] = F.Dark + (1 - F.Dark) * max(much, thin * 0.75)
			end
		end
	elseif deck then
		deck.awake = false
	end
	self.full = max(self.full - dt / W.Drain, clamp(self.over / (self.hull.beam * 0.2) + max((pose.dig or 0) - 0.5, 0), 0, 1))
	spill.awake = self.full > 0.06
	if not spill.awake then
		return
	end
	local AT, U, V, A = spill.at, spill.u, spill.v, spill.a
	local P, line, slow, ring = F.Spills[self.level], self.line, self.slow, self.rings[1]
	local a1, a2, a3, b1, b2, b3, c1, c2, c3 = self.a1, self.a2, self.a3, self.b1, self.b2, self.b3, self.c1, self.c2, self.c3
	local y, tilt = self.hull.deck + 0.2, sin(pose.roll or 0) * 2.5
	local fall = sqrt(2 * max(self.hull.deck - line.y, 1) / GRAVITY)
	for side = 0, 1 do
		local turn = side * 2 - 1
		local strong = self.full * max(1 - turn * tilt, 0)
		for i = 1, P do
			local k = W.Runs[1] + (W.Runs[2] - W.Runs[1]) * (i - 1) / (P - 1)
			local flow = clamp(strong * (0.35 + 0.65 * max(cos(i * 2.1), 0)) * (1 + 0.8 * noise(i * 0.7, self.time * 0.9, turn)), 0, 1)
			local x, z = turn * (line.x + at(line.high, k) + 0.4), line.bow + self.long * k
			local px, py, pz = a1 * x + b1 * y + c1 * z, a2 * x + b2 * y + c2 * z, a3 * x + b3 * y + c3 * z
			local out = turn * (1.5 + 5 * flow) * slow
			for r = 0, 3 do
				local t = fall * r / 3
				local c = (side * 4 + r) * P + i
				AT[c] = vec(px + a1 * out * t, py - GRAVITY / 2 * t * t, pz + a3 * out * t)
				U[c], V[c], A[c] = i * 0.13, r * 0.16 - self.time * 0.9 % 1, flow * (r == 3 and 0.5 or 1)
			end
		end
	end
	if ring and self.drops.many > 0 and roll(self) < self.full * 6 * dt then
		local c = P * 2 + 1 + floor(roll(self) * (P - 1)) + (roll(self) < 0.5 and 4 * P or 0)
		local v = AT[c]
		self:spray(pose.x + v.x, pose.y + v.y, pose.z + v.z, 0, 0, 0, 0.8 * self.grain, 1, pose.y)
	end
end

local function patches(self: any, eye: any)
	local d = self.drops
	d.awake = d.last > self.time
	if not d.awake then
		return
	end
	local AT, U, V, A, WHITE, GROUND = d.at, d.u, d.v, d.a, d.w, d.ground
	local clears = 1 / (F.Clears * self.slow)
	local X, Y, Z, VX, VY, VZ, BORN, LIFE, SIZE, KIND = d.x, d.y, d.z, d.vx, d.vy, d.vz, d.born, d.life, d.size, d.kind
	local now, x0, y0, z0 = self.time, self.pose.x, self.pose.y, self.pose.z
	local ex, ey, ez, windX, windZ = eye.X - x0, eye.Y - y0, eye.Z - z0, self.windX * 0.2, self.windZ * 0.2
	local nowhere = vec(0, 0, 0)
	for i = 1, d.many do
		local c = (i - 1) * 4
		local t = now - BORN[i]
		if t >= LIFE[i] then
			if A[c + 1] ~= 0 then
				AT[c + 1], AT[c + 2], AT[c + 3], AT[c + 4] = nowhere, nowhere, nowhere, nowhere
				A[c + 1], A[c + 2], A[c + 3], A[c + 4] = 0, 0, 0, 0
			end
			continue
		end
		local vx, vy, vz = VX[i], VY[i] - GRAVITY * t, VZ[i]
		local x, y, z = X[i] - x0 + (vx + windX * t) * t, Y[i] - y0 + (VY[i] - GRAVITY / 2 * t) * t, Z[i] - z0 + (vz + windZ * t) * t
		local old = t / LIFE[i]
		local size = SIZE[i] * (0.55 + 0.9 * old)
		-- turned to the eye, drawn out along its way
		local look = vec(ex - x, ey - y, ez - z)
		local far = vector.magnitude(look)
		local fast = vec(vx, vy, vz)
		local speed = vector.magnitude(fast) + 0.1
		local across = vector.cross(fast, look)
		local wide = across * (size / (vector.magnitude(across) + 1e-3))
		local along = fast * (size * (1.25 + speed * 0.006) / speed)
		local p = vec(x, y, z)
		local a = far < 14 and 0 or old > 0.45 and 1 - (old - 0.45) / 0.55 or 1
		AT[c + 1], AT[c + 2], AT[c + 3], AT[c + 4] = p - wide + along, p + wide + along, p - wide - along, p + wide - along
		if A[c + 1] == 0 or t < 0.1 then -- which of the four pictures it wears
			local u0, v0 = i % 2 * 0.5, KIND[i] == 1 and floor(i / 2) % 2 * 0.5 or 0
			U[c + 1], U[c + 2], U[c + 3], U[c + 4] = u0 + 0.01, u0 + 0.49, u0 + 0.01, u0 + 0.49
			V[c + 1], V[c + 2], V[c + 3], V[c + 4] = v0 + 0.01, v0 + 0.01, v0 + 0.49, v0 + 0.49
			d.fresh = true
		end
		a = max(a, 0.004)
		local foot = y0 + y - GROUND[i]
		for k = c + 1, c + 4 do
			local white = clamp(0.12 + (foot + (AT[k].y - y) * 0.8) * clears, 0, 1)
			WHITE[k], A[k] = white, a * (F.Foot + (1 - F.Foot) * white)
		end
	end
end

-- Everything that leaves the sea. Second half of a step, after :sea(), best in the frame after it.
function HullWater.fly(self: any, eye: any, dt: number)
	if not self.pose or self.first then
		return
	end
	local fell = { 0, 0 }
	local busy = false
	for q in self.waves do
		fell[(q - 1) % 2 + 1] += wave(self, q, dt)
		if self.weight > 0 then
			plume(self, q, dt)
		end
		busy = busy or self.waves[q].awake
	end
	breaks(self, dt)
	aboard(self, dt)
	patches(self, eye)
	local n = #self.waves[1].p
	-- turn 1 is her starboard side (+x)
	self.star = max(self.star * exp(-dt / 0.9), clamp(fell[1] * 3 / n, 0, 1))
	self.port = max(self.port * exp(-dt / 0.9), clamp(fell[2] * 3 / n, 0, 1))
	self.busy = busy or self.spill.awake or self.drops.awake or self.deck ~= nil and self.deck.awake or self.sheet ~= nil and self.sheet.awake
end

-- Where a corner of the sea's own grid has to go so that it stays under the strip and out of the hull.
function HullWater.press(self: any, x: number, z: number, y: number): number
	local pose, line = self.pose, self.line
	if not pose then
		return y
	end
	local lx, ly, lz = ShipSim.toShip(pose, x, y, z)
	local k = (lz - line.bow) / self.long
	local low, high = at(line.low, k), at(line.high, k)
	local half = max(low + (high - low) * clamp((ly - line.y) / line.up, -1, 1.6), 0.3)
	local past = max(-k, k - 1, 0) * self.long
	for _, middle in self.middles do
		local out = max(abs(lx - middle) - half, 0)
		if out * out + past * past < S.Press * S.Press then
			return min(y - S.Lower, out == 0 and past == 0 and y - ly + self.hull.deck - S.Lower or y)
		end
	end
	return y
end

return HullWater

--!strict
--!native
-- Purpose: the film of oil on the water as a net of corners: where each lies on the waves, and its colour while the oil is dark, catches, burns and goes out. Numbers only, like OilLook.
-- Dependencies: OilConfig, OilField, OilLook (the fires' light on the dark oil).
-- Public: new(level, tones) -> sheet; sheet:step(dt, now, rows, view, height, shine, sea); sheet.slots[i] with key, open, at, tone (one vector a corner); sheet.licks = the low flames born in this step; sheet.uvs, sheet.faces, the same for every slot.

local Config = require(script and script.Parent:WaitForChild("OilConfig") or "./OilConfig") :: any
local OilField = require(script and script.Parent:WaitForChild("OilField") or "./OilField") :: any
local OilLook = require(script and script.Parent:WaitForChild("OilLook") or "./OilLook") :: any
local LOOK, F, PATCH = Config.Look, Config.Sheet, Config.Patch
local sqrt, min, max, clamp, sin, cos, noise = math.sqrt, math.min, math.max, math.clamp, math.sin, math.cos, math.noise
local TAU = 2 * math.pi
local FIREEDGE = LOOK.SheetFire

-- r, g, b each: dark = oil no fire has reached; first = the blue lip of the front; young = just caught; hot = the pale rim and the fresh heart; oil = the burning film; low = the last of it.
export type Tones = { dark: vector, sheen: vector, lantern: vector, first: vector, young: vector, hot: vector, oil: vector, low: vector }
export type Slot = { key: number, on: number, want: boolean, open: boolean, fresh: boolean, row: any, place: any, sea: any, ready: number, last: number, gap: number, goal: number, done: number, wu: number, wv: number, far: number, at: { vector }, from: { vector }, to: { vector }, pend: { vector }, tone: { vector }, tone0: { vector }, tone1: { vector }, tone2: { vector }, uv: { vector }, uv2: { vector }, heat: { number }, heat2: { number } }

local OilSheet = {}
OilSheet.__index = OilSheet

local function rnd(a: number, b: number): number
	local v = sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - math.floor(v)
end

local function smooth(k: number): number
	k = clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function mix(a: vector, b: vector, k: number): vector
	return a + (b - a) * k
end

function OilSheet.new(level: number, tones: Tones): any
	local n = level + 1
	local spokes, rings = LOOK.Spokes[n], LOOK.Rings[n]
	local count = spokes * rings + 1
	local slots: { Slot } = {}
	for i = 1, LOOK.Sheets[n] do
		local function list(): any
			return table.create(count, vector.zero)
		end
		slots[i] = { key = 0, on = 0, want = false, open = false, fresh = true, row = nil, place = nil, sea = nil, ready = 0, last = -1, gap = 1, goal = 0, done = 0, wu = 0, wv = 0, far = 0, at = list(), from = list(), to = list(), pend = list(), tone = list(), tone0 = list(), tone1 = list(), tone2 = list(), uv = list(), uv2 = list(), heat = table.create(count, 0), heat2 = table.create(count, 0) }
	end
	-- corner 1 is the middle, then ring by ring
	local faces = {}
	for s = 0, spokes - 1 do
		local e = (s + 1) % spokes
		table.insert(faces, { 1, 2 + e, 2 + s })
		for r = 0, rings - 2 do
			local a, b = 2 + r * spokes, 2 + (r + 1) * spokes
			table.insert(faces, { a + s, a + e, b + e })
			table.insert(faces, { a + s, b + e, b + s })
		end
	end
	return setmetatable({ n = n, spokes = spokes, rings = rings, count = count, slots = slots, faces = faces, tones = tones, mend = LOOK.SheetMend[n], licks = {} :: { any }, owed = 0, seed = 0 }, OilSheet)
end

-- One corner: its place on the sea and its colour at the moment t.
local function corner(self: any, slot: Slot, i: number, row: any, u: number, v: number, t: number, ahead: number, size: number, view: any, height: any, shine: { number }, sea: any)
	local p, tones = row.patch, self.tones
	local moving = p.hx ~= 0 or p.hz ~= 0
	local hx, hz = if moving then p.hx else 1, p.hz
	local x, z = p.x + hx * u - hz * v, p.z + hz * u + hx * v
	if row.whirl then
		x, z = OilField.carry(row.whirl, x, z, t - p.born)
	end
	local film, whole = OilField.oil(p, u, v, t, size)
	film += (whole - film) * self.mend
	local strong = OilField.strength(p, t)
	local fire, since = OilField.fire(p, u, v, t)
	local far = sqrt((x - view.x) ^ 2 + (z - view.z) ^ 2)
	-- where there is no oil the net dives and the sea closes over it: that draws every bay, tongue and gap
	local lift = clamp((film - LOOK.SheetRim * smooth(since / F.Grow)) / FIREEDGE, -1, 1)
	local y
	if slot.place then
		-- it goes up, down and to and fro with the very water it lies on, as the drawn sea does
		local ox, oz
		y, ox, oz = slot.sea.ride(slot.place, x, z, t)
		x, z = x + ox, z + oz
	else
		y = height(x, z, ahead)
	end
	-- where two films lie over each other the burning one is on top, and no two are ever at one height
	local stack = 1 + fire * 3 + p.id % 5 * 0.6
	slot.pend[i] = vector.create(x, y + (if lift > 0 then lift * stack * (LOOK.SheetLift + far * LOOK.SheetRise) else lift * (LOOK.SheetSunk + far * LOOK.SheetRise * 3)), z)
	slot.uv2[i] = vector.create(u / LOOK.SheetTile + p.id * 0.37 % 1, v / LOOK.SheetTile + p.id * 0.61 % 1, 0)
	slot.heat2[i] = 0
	local lip = if fire > 0 or since > -0.6 then smooth((since + 0.35) / 0.3) * (1 - smooth(since / 0.3)) * 0.75 else 0
	if film <= 0 then
		-- open water: black, whatever burns or shines near it
		slot.tone2[i] = mix(tones.dark, tones.first, lip)
		return
	end
	local light = OilLook.shineAt(shine, x, y, z, 0, 1, 0)
	-- in the dark only a ship's lantern and the fires show it
	local near, hulls = 0, view.hulls
	if hulls then
		for h = 1, #hulls, 6 do
			near = max(near, 1 - sqrt((hulls[h] - x) ^ 2 + (hulls[h + 1] - z) ^ 2) / (LOOK.Lantern + hulls[h + 4]))
		end
	end
	local tone = tones.dark + tones.sheen * (light * smooth(film / 0.2)) + tones.lantern * (near * near * smooth(film / 0.1))
	if fire > 0 then
		-- it breathes, slowly: patches of the sheet burn up and sink again
		local breath = 0.7 + 0.5 * clamp(0.5 + noise(u / 40, v / 40, (t * 0.45) % 256), 0, 1)
		local heart = OilField.heart(p, u, v, size)
		local burn = mix(tones.oil, tones.hot, clamp(heart * 0.8 + smooth((breath - 1) / 0.2) * 0.35, 0, 1)) * breath
		burn = mix(tones.young, burn, smooth(since / F.Grow))
		burn = mix(tones.low, burn, smooth(strong * 1.6))
		slot.heat2[i] = fire * smooth(film / FIREEDGE) * smooth(strong * 1.6) * (1 - smooth(heart * 1.6)) -- none in the heart: the tall fire stands there
		tone = mix(tone, burn, fire * smooth(film / LOOK.SheetBright))
	end
	slot.tone2[i] = mix(tone, tones.first, lip)
end

-- Works out the next so many corners of a sheet for the moment `goal`, spoke by spoke from the middle. A whole net in one frame would be felt as a stutter.
local function fill(self: any, slot: Slot, upTo: number, now: number, view: any, height: any, shine: { number }, sea: any)
	local row, rings, spokes = slot.row, self.rings, self.spokes
	local p, t = row.patch, slot.goal
	local ahead, size = t - now, OilField.size(p, t)
	while slot.done < upTo do
		local k = slot.done
		slot.done += 1
		if k == 0 then
			corner(self, slot, 1, row, 0, 0, t, ahead, size, view, height, shine, sea)
			continue
		end
		local s, r = (k - 1) // rings, (k - 1) % rings + 1
		if r == 1 then
			local a = (s + (rnd(s, 1) - 0.5) * LOOK.SheetJag) / spokes * TAU
			-- spokes stand closer where the patch is long, so that its corners lie evenly
			local wu, wv = cos(a) * (if p.hx ~= 0 or p.hz ~= 0 then F.Long else 1), sin(a)
			local l = sqrt(wu * wu + wv * wv)
			slot.wu, slot.wv = wu / l, wv / l
			slot.far = OilField.reach(p, slot.wu, slot.wv, size)
		end
		-- the last ring dives beyond the edge, the one before it stands just inside: the fire shines right up to its edge
		local e = if r == rings then slot.far * 1.04 elseif r == rings - 1 then slot.far * (LOOK.SheetInner + (rnd(s, r + 2) - 0.5) * 0.08) else slot.far * LOOK.SheetInner * ((r + (rnd(s, r + 2) - 0.5) * LOOK.SheetJag) / (rings - 1)) ^ 0.8
		corner(self, slot, 2 + (r - 1) * spokes + s, row, slot.wu * e, slot.wv * e, t, ahead, size, view, height, shine, sea)
	end
end

-- Far off the water may be asked less often: there the eye cannot see the difference.
local function turnOf(row: any): number
	return LOOK.SheetTurn * (1 + smooth((row.dist - LOOK.SheetNear) / LOOK.SheetNear))
end

-- What the sea knows of this stretch of coast is asked once for a whole sheet. Near the shore it changes from corner to corner, so there each asks for itself.
local function begin(slot: Slot, sea: any)
	slot.done = 0
	slot.sea = sea -- a place belongs to the sea that made it, and the eye may change seas
	slot.place = if sea and sea.ride then sea.place(slot.row.x, slot.row.z) else nil
	local place = slot.place
	if place and (place.shore < LOOK.SheetOpen or (place.great > 0 and place.shore < LOOK.SheetGreat)) then
		slot.place = nil
	end
end

-- The sheet that is ready becomes the goal, the one that was reached becomes the start, and the next one is begun.
local function turn(self: any, slot: Slot, now: number, view: any, height: any, shine: { number }, sea: any)
	fill(self, slot, self.count, now, view, height, shine, sea)
	slot.from, slot.to, slot.pend = slot.to, slot.pend, slot.from
	slot.tone0, slot.tone1, slot.tone2 = slot.tone1, slot.tone2, slot.tone0
	slot.uv, slot.uv2, slot.heat, slot.heat2 = slot.uv2, slot.uv, slot.heat2, slot.heat
	slot.ready = min(slot.ready + 1, 2)
	slot.last += slot.gap
	slot.gap = slot.goal - slot.last
	if now >= slot.goal then
		-- the game hung for longer than a whole turn: on from where it is drawn
		slot.last, slot.gap = now, LOOK.SheetTurn
		for i = 1, self.count do
			slot.from[i], slot.tone0[i] = slot.at[i], slot.tone[i]
		end
	end
	slot.goal = slot.last + slot.gap + turnOf(slot.row)
	begin(slot, sea)
end

local function clear(hulls: { number }?, x: number, z: number): boolean
	for h = 1, #(hulls or {}), 6 do
		local l = hulls :: { number }
		local dx, dz, fx, fz = x - l[h], z - l[h + 1], l[h + 2], l[h + 3]
		if math.abs(dx * fx + dz * fz) < l[h + 4] + LOOK.LickRoom and math.abs(dx * fz - dz * fx) < l[h + 5] + LOOK.LickRoom then
			return false
		end
	end
	return true
end

-- Low flames: every one is born on some hot corner of a film, licks up and dies there while the water carries it. Here only the births of this step: place, the water's way in studs a second, half its size, how flat it is.
local function licks(self: any, dt: number, hulls: { number }?)
	local out, slots = self.licks, self.slots
	table.clear(out)
	self.owed = min(self.owed + dt * LOOK.Licks[self.n] / ((LOOK.LickLife[1] + LOOK.LickLife[2]) / 2), LOOK.LickWays)
	while self.owed >= 1 do
		self.owed -= 1
		for _ = 1, LOOK.LickTries do
			self.seed = (self.seed + 1) % 65536
			local q = self.seed
			local slot = slots[1 + math.floor(rnd(q, 1) * #slots)]
			-- even over the film's area: the outer rings hold more of it
			local ring, spoke = math.floor(self.rings * rnd(q, 2) ^ 0.6), math.floor(self.spokes * rnd(q, 3))
			local i = 2 + min(ring, self.rings - 2) * self.spokes + spoke
			local j = i + self.spokes + (if spoke == self.spokes - 1 then 0 else 1)
			local k = rnd(q, 4)
			local heat = slot.heat[i] + (slot.heat[j] - slot.heat[i]) * k
			if slot.open and heat * slot.on > LOOK.LickHeat then
				local at, way = slot.at[i] + (slot.at[j] - slot.at[i]) * k, (slot.to[i] - slot.from[i]) * (1 / slot.gap)
				if not clear(hulls, at.X, at.Z) then
					continue
				end
				local size = LOOK.LickSize[1] + (LOOK.LickSize[2] - LOOK.LickSize[1]) * rnd(q, 5) ^ 2
				table.insert(out, { x = at.X, y = at.Y, z = at.Z, vx = way.X, vy = way.Y, vz = way.Z, half = size * (0.4 + 0.6 * heat), flat = (rnd(q, 6) * 2 - 1) * LOOK.LickSquash })
				break
			end
		end
	end
end

-- With `sea` (the Sea module) the film rides on the water's own points, a third of the sums; without it `height` is asked for every corner.
function OilSheet.step(self: any, dt: number, now: number, rows: { any }, view: any, height: any, shine: { number }, sea: any?)
	-- which patches: the nearest in sight, and what is left over for those close behind the eye, so that a quick turn finds them drawn
	local wanted, left = {}, #self.slots
	for pass = 1, 2 do
		for _, row in rows do
			if left == 0 or row.dist > LOOK.SheetReach then
				break
			end
			local seen = OilLook.ahead(view, row.x, row.z, 0)
			if (pass == 1 and seen) or (pass == 2 and not seen and row.dist < PATCH.Radius * 2.5) then
				wanted[row.id] = row
				left -= 1
			end
		end
	end
	local taken = {}
	for _, slot in self.slots do
		slot.want = wanted[slot.key] ~= nil
		if slot.key ~= 0 then
			taken[slot.key] = true
			if not slot.want and slot.on <= 0 then
				slot.key = 0
			end
		end
	end
	for id in wanted do
		if not taken[id] then
			for _, slot in self.slots do
				if slot.key == 0 then
					slot.key, slot.want, slot.on, slot.fresh = id, true, if now - wanted[id].patch.born < 0.5 then 1 else 0, true
					break
				end
			end
		end
	end
	for _, row in rows do
		row.film = 0
	end
	for _, slot in self.slots do
		slot.open = false
		if slot.key == 0 then
			continue
		end
		slot.on = clamp(slot.on + (if slot.want then dt else -dt) / LOOK.Fade, 0, 1)
		slot.row = wanted[slot.key] or slot.row
		local row = slot.row
		if not row or row.n == 0 then
			slot.on = 0
			continue
		end
		if slot.fresh then
			-- its first two sheets are made unseen
			slot.fresh, slot.ready = false, 0
			begin(slot, sea)
			slot.last, slot.gap, slot.goal = now, LOOK.SheetTurn / 2, now + LOOK.SheetTurn
		elseif now >= slot.last + slot.gap then
			turn(self, slot, now, view, height, shine, sea)
		end
		fill(self, slot, math.ceil(self.count * clamp((now - slot.last + dt) / slot.gap, 0, 1)), now, view, height, shine, sea)
		if slot.ready < 2 then
			continue
		end
		local k = clamp((now - slot.last) / slot.gap, 0, 1.25)
		local down = vector.create(0, (smooth(slot.on) - 1) * 6, 0)
		local at, from, to, tone, tone0, tone1 = slot.at, slot.from, slot.to, slot.tone, slot.tone0, slot.tone1
		local shown = min(k, 1)
		for i = 1, self.count do
			at[i] = from[i] + (to[i] - from[i]) * k + down
			tone[i] = tone0[i] + (tone1[i] - tone0[i]) * shown
		end
		slot.open = slot.on > 0
		row.film = smooth(slot.on) -- OilLook: low flames may stand on it
	end
	licks(self, dt, view.hulls)
end

return OilSheet

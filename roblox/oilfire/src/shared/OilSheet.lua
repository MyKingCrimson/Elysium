--!strict
--!native
-- Purpose: the film of oil on the water as a net of corners: where each lies on the waves, and its colour while the oil is dark, catches, burns and goes out. Numbers only, like OilLook.
-- Dependencies: OilConfig, OilField, OilLook (the fires' light on the dark oil).
-- Public: new(level, tones) -> sheet; sheet:step(dt, now, rows, view, height, shine); sheet.slots[i] with key, open, at, tone (one vector a corner); sheet.uvs, sheet.faces, the same for every slot.

local Config = require(script and script.Parent:WaitForChild("OilConfig") or "./OilConfig") :: any
local OilField = require(script and script.Parent:WaitForChild("OilField") or "./OilField") :: any
local OilLook = require(script and script.Parent:WaitForChild("OilLook") or "./OilLook") :: any
local LOOK, F, PATCH = Config.Look, Config.Sheet, Config.Patch
local sqrt, min, max, clamp, sin, cos, noise = math.sqrt, math.min, math.max, math.clamp, math.sin, math.cos, math.noise
local TAU = 2 * math.pi

-- r, g, b each: dark = oil no fire has reached; first = the blue lip of the front; young = just caught; hot = the pale rim and the fresh heart; oil = the burning film; low = the last of it.
export type Tones = { dark: vector, sheen: vector, first: vector, young: vector, hot: vector, oil: vector, low: vector }
export type Slot = { key: number, on: number, want: boolean, open: boolean, turn: number, last: number, gap: number, at: { vector }, from: { vector }, to: { vector }, tone: { vector }, tone0: { vector }, tone1: { vector }, uv: { vector }, fresh: boolean }

local OilSheet = {}
OilSheet.__index = OilSheet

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
		slots[i] = { key = 0, on = 0, want = false, open = false, turn = i / LOOK.Sheets[n] * LOOK.SheetTurn, last = -1, gap = 1, at = list(), from = list(), to = list(), tone = list(), tone0 = list(), tone1 = list(), uv = table.create(count, vector.zero), fresh = true }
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
	return setmetatable({ n = n, spokes = spokes, rings = rings, count = count, slots = slots, faces = faces, tones = tones }, OilSheet)
end

-- One corner: its place on the sea and its colour at the moment t.
local function corner(self: any, slot: Slot, i: number, row: any, u: number, v: number, t: number, ahead: number, size: number, view: any, height: any, shine: { number })
	local p, tones = row.patch, self.tones
	local moving = p.hx ~= 0 or p.hz ~= 0
	local hx, hz = if moving then p.hx else 1, p.hz
	local x, z = p.x + hx * u - hz * v, p.z + hz * u + hx * v
	if row.whirl then
		x, z = OilField.carry(row.whirl, x, z, t - p.born)
	end
	local film, strong = OilField.oil(p, u, v, t, size), OilField.strength(p, t)
	local fire, since = OilField.fire(p, u, v, t)
	local far = sqrt((x - view.x) ^ 2 + (z - view.z) ^ 2)
	-- where there is no oil the net dives and the sea closes over it: that draws every bay, tongue and gap
	local lift = clamp(film / 0.06, -1, 1)
	local y = height(x, z, ahead)
	-- where two films lie over each other the burning one is on top, and no two are ever at one height
	local stack = 1 + fire * 3 + p.id % 5 * 0.6
	slot.to[i] = vector.create(x, y + (if lift > 0 then lift * stack * (LOOK.SheetLift + far * LOOK.SheetRise) else lift * (LOOK.SheetSunk + far * LOOK.SheetRise * 3)), z)
	local light = OilLook.shineAt(shine, x, y, z, 0, 1, 0)
	local tone = tones.dark + tones.sheen * (light * smooth(film / 0.2))
	if fire > 0 or since > -0.6 then
		-- it breathes, slowly: patches of the sheet burn up and sink again
		local breath = 0.7 + 0.5 * clamp(0.5 + noise(u / 40, v / 40, (t * 0.45) % 256), 0, 1)
		local rim = 1 - smooth((film - 0.03) / 0.16)
		local burn = mix(tones.oil, tones.hot, clamp(rim * 0.55 + smooth((breath - 0.9) / 0.25) * 0.5, 0, 1)) * breath
		burn = mix(tones.young, burn, smooth(since / F.Grow))
		burn = mix(tones.low, burn, smooth(strong * 1.6))
		local lip = smooth((since + 0.35) / 0.3) * (1 - smooth(since / 0.3))
		tone = mix(mix(tone, burn, fire * smooth(film / 0.05)), tones.first, lip * 0.75)
	end
	slot.tone1[i] = tone
	slot.uv[i] = vector.create(u / LOOK.SheetTile + p.id * 0.37 % 1, v / LOOK.SheetTile + p.id * 0.61 % 1, 0)
end

local function sum(self: any, slot: Slot, row: any, now: number, gap: number, view: any, height: any, shine: { number })
	local p, t = row.patch, now + gap
	local size = OilField.size(p, t)
	corner(self, slot, 1, row, 0, 0, t, gap, size, view, height, shine)
	for s = 0, self.spokes - 1 do
		local a = s / self.spokes * TAU
		-- spokes stand closer where the patch is long, so that its corners lie evenly
		local wu, wv = cos(a) * (if p.hx ~= 0 or p.hz ~= 0 then PATCH.Long else 1), sin(a)
		local l = sqrt(wu * wu + wv * wv)
		wu, wv = wu / l, wv / l
		local far = OilField.reach(p, wu, wv, size) * 1.04
		for r = 1, self.rings do
			local e = far * (r / self.rings) ^ 0.8
			corner(self, slot, 2 + (r - 1) * self.spokes + s, row, wu * e, wv * e, t, gap, size, view, height, shine)
		end
	end
end

function OilSheet.step(self: any, dt: number, now: number, rows: { any }, view: any, height: any, shine: { number })
	-- which patches: the nearest that the eye can see or nearly see
	local wanted, left = {}, #self.slots
	for _, row in rows do
		if left == 0 or row.dist > LOOK.SheetReach then
			break
		end
		if OilLook.ahead(view, row.x, row.z, 0) or row.dist < PATCH.Radius * 2.5 then
			wanted[row.id] = row
			left -= 1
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
	for _, slot in self.slots do
		slot.open = false
		if slot.key == 0 then
			continue
		end
		slot.on = clamp(slot.on + (if slot.want then dt else -dt) / LOOK.Fade, 0, 1)
		slot.row = wanted[slot.key] or slot.row
		slot.turn -= dt
		local row = slot.row
		if not row or row.n == 0 then
			slot.on = 0
			continue
		end
		if slot.fresh then
			sum(self, slot, row, now, 0, view, height, shine)
			slot.from, slot.to, slot.tone0, slot.tone1 = slot.to, slot.from, slot.tone1, slot.tone0
			sum(self, slot, row, now, LOOK.SheetTurn, view, height, shine)
			slot.fresh, slot.last, slot.gap = false, now, LOOK.SheetTurn
		elseif slot.turn <= 0 then
			-- from where it is drawn this moment to where it will lie when its turn comes again
			for i = 1, self.count do
				slot.from[i], slot.tone0[i] = slot.at[i], slot.tone[i]
			end
			slot.turn = LOOK.SheetTurn
			sum(self, slot, row, now, LOOK.SheetTurn, view, height, shine)
			slot.last, slot.gap = now, LOOK.SheetTurn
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
	end
end

return OilSheet

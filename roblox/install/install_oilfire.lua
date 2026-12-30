-- Elysium: OilFire installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[OilFireInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.OilFire', class = 'Folder', source = [=[
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.OilFire.OilConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number of burning whale oil: how it spreads, burns, drifts, hurts, and how much of it a screen may draw.
-- Dependencies: none (the whirlpool's own numbers come from SeaConfig.Whirls).
-- Public: tables Patch, Limits, Harm, Net, Look, Sheets, Lure. Lengths in studs, times in seconds.

local Config = {}

-- One cask on the water.
Config.Patch = {
	Radius = 75, Long = 1.85, -- half its width; from a moving ship it lies this much longer along her course
	Spread = 7, From = 0.15, -- seconds until it lies full, share of it at the first moment
	Burn = 180, Fade = 40, MostBurn = 360, -- how long one cask burns, the last part in which it shrinks and sinks, and the most that refuelling can give
	Grow = 0.3, MostSize = 1.45, -- n casks in one patch make it n ^ Grow wide, never wider than MostSize
	Blots = 7, BlotAt = 0.62, Blot = 0.52, Main = 1.3, -- pools it consists of: one in the middle, the rest at this share of the radius, each this share wide; the middle one, and the first and last of a wake, are Main times as wide
	Edge = 0.18, -- share of a pool's radius over which the fire's strength rises from nothing
	Gone = 70, -- this near to a whirlpool's middle the throat has swallowed a pool
	Flare = 1.6, FlareFor = 2.2, -- the first seconds after the cask bursts: flames this much taller
}

Config.Limits = {
	World = 48, Ship = 6, Near = 16, NearReach = 2400, -- patches alive in the world, of one ship, and in one part of the sea
	Merge = 45, -- a cask that bursts this near to a patch's middle feeds it instead of making a new one
	Every = 2, -- seconds between two casks of one ship
	Amount = 4, -- most casks in one spill
	Half = 64000, -- the sea is known this far out
}

-- What the server does to whoever is in it.
Config.Harm = {
	Tick = 0.5, Swimmer = 9, -- health a second in full fire
	Above = 14, Below = 10, -- studs over and under the water in which the flames burn a body
	Points = 5, -- places along a hull that are tested, stem to stern
	HullReach = 160, -- half the longest hull and some room: ships farther from the oil are not looked at
	Under = 4, -- studs a second from which a ship counts as under way, and lays her oil along her course
	Admin = 160, -- how far before the admin a test cask bursts
}

Config.Net = { Folder = "OilFires", Prefix = "p" }

-- What one screen draws, for quality 0 to 3.
Config.Look = {
	Flames = { 4, 8, 14, 24 }, -- full flames near the eye, beside the one pillar every patch has
	Each = { 2, 3, 5, 5 }, AheadFrom = 40, AheadWide = 1.4, AheadDeep = 0.55, AheadOff = 0.4, -- flames one fire gets before the next has its turn; what counts as in view: studs past the picture's edge, share of its width, depth as a share of the flame's width, how free of ships
	Pillars = { 8, 10, 12, 12 }, -- patches that get their pillar; the rest are flares
	Flares = 24, -- glows seen from afar
	Marks = { 80, 160, 280, 420 }, -- strokes of burning oil on the water: solid shapes in one mesh, no see-through layer
	Opens = { 2, 3, 5, 7 }, -- strokes laid anew in one frame at most
	Lamps = { 1, 1, 2, 3 },
	Area = { 0.55, 0.85, 1.3, 1.7 }, -- all flames and glows together, in full screens; the limits are 0.7, 1, 1.5 and 2, the rest is room for a fast turn of the camera
	Pillared = 0.8, OnePillar = 0.24, OneWall = 0.11, Halos = 0.3, Ease = 0.35, -- share of it the pillars may take together, most of it for a single flame, share for all glows together: one close to the eye is drawn smaller; seconds in which the common size follows
	FlameIn = 800, FlameOut = 950, -- a patch gets full flames inside the first, loses them outside the second
	MarkReach = 2600, MarkPatches = 10,
	Rank = 0.25, Fade = 0.45, -- seconds between two choices of what is shown, seconds a flame needs to come or go
	EyeNear = 0.25, EyeFull = 0.75, EyeLeast = 60, -- a flame less deep in the picture than this share of its width would fill the screen and is not drawn, from the second share on it is whole; reckoned with this width at least
	Bob = { 1, 4 }, -- every how many frames a flame near by and one far off takes its height from the water
	NearBob = 500,
	Line = 1.12, LineTall = { 2.0, 3.7 }, Wall = 2.9, Small = 1.6, Foot = 0.06, TiltMost = 0.6, Sink = 0.55, Sunk = 0.3, HullRoom = 0.45, HideReach = 900, HideLow = 0.3, HideSoft = 0.12, Toward = 0.3, TowardMost = 60, TowardShare = 0.4, -- Line and LineTall: the long wall over a whole patch, over its seen length and the radius; Wall, Small: widths as shares of the pool's radius; Tilt: steepest foot; Sink: seconds in which a flame sinks into its patch, Sunk: its size then; Hull and Hide: room round a hull, how far ships are kept in sight, how low a flame before one gets, how softly; how deep a flame stands in the water; how far it is moved to the eye, as a share of its width, at most so many studs and such a share of the way, so that no wave cuts its foot
	Glow = 5.5, GlowMin = 0.05, GlowClear = 0.62, GlowOut = 0.45, -- the flare: width as a share of the radius, least width as a share of the distance, its transparency by night, and how it thins close by
	-- what the sea paints into its own corners: how strongly a fire shines on the water, how far, how much of it comes from the slope that faces it; how much of it the dark water and the white foam take; Burn, BurnFoam = the burning oil itself, Torn = how ragged it is, TornLong, TornWide = its streaks along and across the stream, BurnDark = share of it left beside the camera, where a broad red floor would hide the water, all of it between BurnFrom and BurnTo studs; the light on the water is broken into glints: studs across one, how many round a whirlpool, studs along one elsewhere, light left between them, light in them, how sparse they are, how fast they change, Hold = how much of a pool stays black between them, HullFree = studs round a hull that has pushed the oil aside; Swap = studs over which the farthest of them fades for the next; Dark = share of it left beside the camera, growing to all of it between DarkFrom and DarkTo studs, so that the water round your own ship stays black
	Shine = { Fires = { 5, 7, 9, 12 }, Swap = 150, Power = 1.5, Wide = 1.1, Reach = 1500, Slope = 0.55, Full = 0.75, Water = 1.0, Foam = 2.6, Burn = 3.2, BurnFoam = 1.2, Torn = 3.4, TornLong = 120, TornWide = 13, Hold = 1.0, BurnDark = 0.55, BurnFrom = 60, BurnTo = 340, GlintWide = 15, GlintRound = 6, GlintLong = 130, GlintLow = 0.12, GlintHigh = 6, GlintHold = 0, GlintDrift = 0.25, HullFree = 30, Dark = 0.25, DarkFrom = 90, DarkTo = 750 },
	LampRange = 120, LampUp = 34, LampPower = 5, LampReach = 520, -- engine's longest light
	FillAt = 60, FillEye = 0.6, FillUp = 34, FillPower = 8, -- the lamp that stands between what the camera looks at (your ship) and the nearest fires, so that hull and sails are lit from the right side however far the fire; FillEye = how much of its way goes to the eye instead, so that the sides you see are the lit ones
	Flicker = 0.10, FlickerRate = 2.1,
	Mark = {
		Oil = 0.65, -- share of the strokes that are burning oil inside a pool; the rest draw its burning edge
		Life = { 0.6, 1.15 }, Lift = 0.4, Rise = 0.004, -- seconds; studs over the water, and more by this share of the distance, because the drawn sea is coarser far off
		OilLong = { 5, 20 }, OilWide = 0.13, RimLong = { 6, 15 }, RimWide = 0.12, Most = 0.07, Wide = 0.0034, -- a stroke is never longer than Most of its distance to the eye, never thinner than Wide of it
		Tries = 4, Seen = 0.62, EyeNear = 170, -- places tried to find one in view, cosine of half the view's width, no stroke nearer to the eye than this: close by they would read as sparks, and the flames show the edge there
	},
}

-- The pictures: columns and rows, width and height of one frame in pixels, frames, frames a second, height over width on the water. image 0 = not uploaded yet, a plain glow stands in.
Config.Sheets = {
	pillar = { image = 0, cols = 5, rows = 10, w = 204, h = 102, frames = 48, rate = 15, tall = 0.5 },
	wall = { image = 0, cols = 6, rows = 8, w = 170, h = 128, frames = 48, rate = 17, tall = 0.75 },
	glow = { image = 0 },
}

return Config
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.OilFire.OilField', class = 'ModuleScript', source = [=[
--!strict
--!native
-- Purpose: where burning oil lies and how hard it burns, worked out from time alone, the same on the server and on every screen.
-- Dependencies: OilConfig; the whirlpool's numbers are passed in (SeaConfig.Whirls), so the sums run anywhere.
-- Public: carry(whirl, x, z, seconds) -> x, z, r; left(p, t), size(p, t), strength(p, t); pools(p, t, whirl?, out) -> count; heatIn(pools, n, x, z); heat(p, x, z, t, whirl?); feed(p, casks, t); pack(p), read(id, text).

local Config = require(script and script.Parent:WaitForChild("OilConfig") or "./OilConfig") :: any
local P = Config.Patch
local sqrt, log, exp, cos, sin, atan2, min, max, clamp = math.sqrt, math.log, math.exp, math.cos, math.sin, math.atan2, math.min, math.max, math.clamp
local TAU = 2 * math.pi

local OilField = {}

-- x, z, born = where and when it burst; hx, hz = the ship's course (0, 0 when she lay still); fed, left0, was, goal = when it last got oil, seconds of oil and size at that moment, the size it grows to.
export type Patch = { id: number, owner: number, x: number, z: number, born: number, hx: number, hz: number, fed: number, left0: number, was: number, goal: number }
export type Whirl = { x: number, z: number, reach: number, fade: number, brim: number, stream: number, pull: number }

local function smooth(k: number): number
	k = clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- In the outer belt the stream fades in: the way is the same spiral, only walked more slowly.
local function belt(r: number, reach: number): number
	return -r - reach * log(max(reach - r, 1e-6))
end

-- Where the stream has taken a thing after so many seconds. Closed form: no steps, so nobody drifts apart.
function OilField.carry(w: Whirl, x: number, z: number, seconds: number): (number, number, number)
	local dx, dz = x - w.x, z - w.z
	local r0 = sqrt(dx * dx + dz * dz)
	if r0 >= w.reach - 0.01 or seconds <= 0 then
		return x, z, r0
	end
	local sink = w.pull * w.brim
	local inner = w.reach - w.fade
	local r = r0
	if r > inner then
		local from, rate = belt(r, w.reach), sink / w.fade
		local need = (from - belt(inner, w.reach)) / rate
		if seconds < need then
			local goal = from - rate * seconds
			local lo, hi = inner, r
			for _ = 1, 26 do
				local mid = (lo + hi) / 2
				if belt(mid, w.reach) > goal then
					hi = mid
				else
					lo = mid
				end
			end
			r, seconds = (lo + hi) / 2, 0
		else
			r, seconds = inner, seconds - need
		end
	end
	r = sqrt(max(r * r - 2 * sink * seconds, 1))
	local a = atan2(dz, dx) + w.stream / sink * log(max(r0, 1) / r)
	return w.x + cos(a) * r, w.z + sin(a) * r, r
end

function OilField.left(p: Patch, t: number): number
	return p.left0 - (t - p.fed)
end

function OilField.strength(p: Patch, t: number): number
	return smooth(OilField.left(p, t) / P.Fade)
end

function OilField.size(p: Patch, t: number): number
	local k = clamp((t - p.fed) / P.Spread, 0, 1)
	local full = p.was + (p.goal - p.was) * (1 - (1 - k) ^ 3)
	return full * (0.4 + 0.6 * OilField.strength(p, t))
end

-- How much taller the flames stand just after a cask has burst.
function OilField.flare(p: Patch, t: number): number
	local k = (t - p.fed) / P.FlareFor
	return if k < 0 or k > 1 then 1 else 1 + (P.Flare - 1) * sin(math.pi * sqrt(k))
end

-- The pools of a patch, four numbers each: x, z, radius, strength. A pool the throat has swallowed is left out. Returns how many.
function OilField.pools(p: Patch, t: number, whirl: Whirl?, out: { number }): number
	local size, strong = OilField.size(p, t), OilField.strength(p, t)
	if strong <= 0 or t < p.born then
		return 0
	end
	local radius = P.Radius * size
	local moving = p.hx ~= 0 or p.hz ~= 0
	local hx, hz = if moving then p.hx else 1, p.hz
	local long = if moving then P.Long else 1
	local turn = if moving then 0 else (p.id * 0.618034 % 1) * TAU -- a wake's outermost pools lie on its course, so that the next cask closes up
	local n = 0
	for i = 0, P.Blots - 1 do
		local x, z = p.x, p.z
		if i > 0 then
			local a = turn + (i - 1) / (P.Blots - 1) * TAU
			local far = radius * P.BlotAt * (if moving and i % 3 == 1 then 1.12 else 0.88 + 0.24 * ((p.id * 7 + i * 3) % 5) / 4)
			local along, aside = cos(a) * far * long, sin(a) * far
			x, z = x + hx * along - hz * aside, z + hz * along + hx * aside
		end
		local own = strong
		if whirl then
			local r
			x, z, r = OilField.carry(whirl, x, z, t - p.born)
			own *= smooth((r - P.Gone) / P.Gone)
		end
		if own > 0.01 then
			out[n * 4 + 1], out[n * 4 + 2], out[n * 4 + 3], out[n * 4 + 4] = x, z, radius * P.Blot * (if i == 0 or (moving and i % 3 == 1) then P.Main else 1), own
			n += 1
		end
	end
	return n
end

function OilField.heatIn(pools: { number }, n: number, x: number, z: number): number
	local most = 0
	for i = 0, n - 1 do
		local dx, dz, r = x - pools[i * 4 + 1], z - pools[i * 4 + 2], pools[i * 4 + 3]
		local d2 = dx * dx + dz * dz
		if d2 < r * r then
			most = max(most, smooth((1 - sqrt(d2) / r) / P.Edge) * pools[i * 4 + 4])
		end
	end
	return most
end

local scratch: { number } = {}
function OilField.heat(p: Patch, x: number, z: number, t: number, whirl: Whirl?): number
	return OilField.heatIn(scratch, OilField.pools(p, t, whirl, scratch), x, z)
end

-- More oil into a burning patch: its place and drift stay, it burns longer and grows from the size it has. Oil is never lost below MostBurn.
function OilField.feed(p: Patch, casks: number, t: number)
	local size = OilField.size(p, t)
	local left = min(max(OilField.left(p, t), 0) + P.Burn * casks, P.MostBurn)
	p.was, p.left0, p.fed = size, left, t
	p.goal = clamp((left / P.Burn) ^ P.Grow, max(size, 1), P.MostSize)
end

function OilField.new(id: number, owner: number, x: number, z: number, hx: number, hz: number, casks: number, t: number): Patch
	return {
		id = id, owner = owner, x = x, z = z, born = t, hx = hx, hz = hz,
		fed = t, left0 = min(P.Burn * casks, P.MostBurn), was = P.From, goal = clamp(casks ^ P.Grow, 1, P.MostSize),
	}
end

-- One short text per patch goes to the screens, once when it bursts and once whenever it is fed.
function OilField.pack(p: Patch): string
	return string.format("%d,%.1f,%.1f,%.2f,%.2f,%.2f,%.2f,%.1f,%.2f,%.2f", p.owner, p.x, p.z, p.born, p.hx, p.hz, p.fed - p.born, p.left0, p.was, p.goal)
end

function OilField.read(id: number, text: string): Patch?
	local v = {}
	for s in string.gmatch(text, "[^,]+") do
		local n = tonumber(s)
		if not n or n ~= n then
			return nil
		end
		table.insert(v, n)
	end
	if #v ~= 10 then
		return nil
	end
	return { id = id, owner = v[1], x = v[2], z = v[3], born = v[4], hx = v[5], hz = v[6], fed = v[4] + v[7], left0 = v[8], was = v[9], goal = v[10] }
end

return OilField
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.OilFire.OilStore', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the server's list of burning patches: takes a spill, feeds, merges, keeps every limit, forgets what has burnt out. No engine calls, so it is tested offline.
-- Dependencies: OilConfig, OilField.
-- Public: new(whirlAt, changed) -> store; store:spill(x, z, casks, owner, hx, hz, t) -> id?, why; store:heat(x, z, t), store:hull(points, t) -> share, x, z; store:sweep(t), store.list, store.count.

local Config = require(script and script.Parent:WaitForChild("OilConfig") or "./OilConfig") :: any
local OilField = require(script and script.Parent:WaitForChild("OilField") or "./OilField") :: any
local LIMITS, PATCH = Config.Limits, Config.Patch

type Patch = any
type WhirlAt = (x: number, z: number) -> any

local OilStore = {}
OilStore.__index = OilStore

-- changed(id, patch?) is called for every patch that is new, fed, or gone (nil).
function OilStore.new(whirlAt: WhirlAt, changed: (number, Patch?) -> ()): any
	return setmetatable({ list = {} :: { [number]: Patch }, count = 0, nextId = 0, last = {} :: { [number]: number }, whirlAt = whirlAt, changed = changed, cache = {} :: { [number]: any } }, OilStore)
end

local function finite(n: any): boolean
	return type(n) == "number" and n == n and math.abs(n) <= LIMITS.Half
end

function OilStore.whirl(self: any, p: Patch): any
	return self.whirlAt(p.x, p.z)
end

-- The pools as they lie at t; worked out once per moment, however many ask.
function OilStore.pools(self: any, p: Patch, t: number): any
	local c = self.cache[p.id]
	if not c then
		c = { at = -1, n = 0, pools = {}, x = p.x, z = p.z, far = 0 }
		self.cache[p.id] = c
	end
	if c.at ~= t then
		c.at, c.n = t, OilField.pools(p, t, self:whirl(p), c.pools)
		local x, z = 0, 0
		for i = 0, c.n - 1 do
			x, z = x + c.pools[i * 4 + 1], z + c.pools[i * 4 + 2]
		end
		if c.n > 0 then
			x, z = x / c.n, z / c.n
		end
		local far = 0
		for i = 0, c.n - 1 do
			local dx, dz = c.pools[i * 4 + 1] - x, c.pools[i * 4 + 2] - z
			far = math.max(far, math.sqrt(dx * dx + dz * dz) + c.pools[i * 4 + 3])
		end
		c.x, c.z, c.far = x, z, far
	end
	return c
end

local function drop(self: any, id: number)
	if self.list[id] then
		self.list[id], self.cache[id] = nil, nil
		self.count -= 1
		self.changed(id, nil)
	end
end

local function feed(self: any, p: Patch, casks: number, t: number)
	OilField.feed(p, casks, t)
	local c = self.cache[p.id]
	if c then
		c.at = -1
	end
	self.changed(p.id, p)
end

-- Two patches become one: the one with more oil keeps its place and gets the other's oil. Nothing is put out early.
local function join(self: any, a: Patch, b: Patch, t: number)
	if OilField.left(b, t) > OilField.left(a, t) then
		a, b = b, a
	end
	feed(self, a, math.max(OilField.left(b, t), 0) / PATCH.Burn, t)
	drop(self, b.id)
end

-- Makes room among the patches that pass the test: the two that lie nearest to each other become one.
local function closeUp(self: any, t: number, test: (Patch) -> boolean)
	local some = {}
	for _, p in self.list do
		if test(p) then
			table.insert(some, p)
		end
	end
	local best, a, b = math.huge, nil, nil
	for i, p in some do
		local cp = self:pools(p, t)
		for j = i + 1, #some do
			local cq = self:pools(some[j], t)
			local d = (cp.x - cq.x) ^ 2 + (cp.z - cq.z) ^ 2
			if OilField.left(p, t) + OilField.left(some[j], t) > PATCH.MostBurn then
				d += LIMITS.Half ^ 2 -- together they would hold more than one patch may: only when no other pair is left
			end
			if d < best then
				best, a, b = d, p, some[j]
			end
		end
	end
	if a and b then
		join(self, a, b, t)
	end
end

function OilStore.sweep(self: any, t: number)
	for id, p in self.list do
		-- callers round their time down: a patch born after t has no pools yet, but it is not gone
		if OilField.left(p, t) <= 0 or (t >= p.born and self:pools(p, t).n == 0) then
			drop(self, id)
		end
	end
	for owner, at in self.last do
		if t - at > LIMITS.Every then
			self.last[owner] = nil
		end
	end
end

function OilStore.spill(self: any, x: number, z: number, casks: number, owner: number, hx: number, hz: number, t: number): (number?, string?)
	if not (finite(x) and finite(z) and finite(casks) and finite(hx) and finite(hz)) or casks <= 0 then
		return nil, "bad place or amount"
	end
	casks = math.min(casks, LIMITS.Amount)
	if owner ~= 0 then
		if self.last[owner] and t - self.last[owner] < LIMITS.Every then
			return nil, "too soon"
		end
		self.last[owner] = t
	end
	self:sweep(t)
	for _, p in self.list do
		local c = self:pools(p, t)
		if (c.x - x) ^ 2 + (c.z - z) ^ 2 < LIMITS.Merge ^ 2 then
			feed(self, p, casks, t)
			return p.id
		end
	end
	local mine, near = 0, 0
	for _, p in self.list do
		local c = self:pools(p, t)
		if owner ~= 0 and p.owner == owner then
			mine += 1
		end
		if (c.x - x) ^ 2 + (c.z - z) ^ 2 < LIMITS.NearReach ^ 2 then
			near += 1
		end
	end
	if mine >= LIMITS.Ship then
		closeUp(self, t, function(p)
			return p.owner == owner
		end)
	elseif near >= LIMITS.Near then
		closeUp(self, t, function(p)
			local c = self:pools(p, t)
			return (c.x - x) ^ 2 + (c.z - z) ^ 2 < LIMITS.NearReach ^ 2
		end)
	elseif self.count >= LIMITS.World then
		closeUp(self, t, function()
			return true
		end)
	end
	local m = math.sqrt(hx * hx + hz * hz)
	if m > 0.01 then
		hx, hz = hx / m, hz / m
	else
		hx, hz = 0, 0
	end
	self.nextId += 1
	local p = OilField.new(self.nextId, owner, x, z, hx, hz, casks, t)
	self.list[p.id] = p
	self.count += 1
	self.changed(p.id, p)
	return p.id
end

-- 0 to 1: how hard it burns at a place.
function OilStore.heat(self: any, x: number, z: number, t: number): number
	local most = 0
	for _, p in self.list do
		local c = self:pools(p, t)
		if (c.x - x) ^ 2 + (c.z - z) ^ 2 < c.far * c.far then
			most = math.max(most, OilField.heatIn(c.pools, c.n, x, z))
		end
	end
	return most
end

-- How much of a hull stands in fire: points = x1, z1, x2, z2, ... Returns the mean heat and the place where it burns most.
function OilStore.hull(self: any, points: { number }, t: number): (number, number, number)
	local sum, most, mx, mz = 0, 0, points[1], points[2]
	for i = 1, #points, 2 do
		local h = self:heat(points[i], points[i + 1], t)
		sum += h
		if h > most then
			most, mx, mz = h, points[i], points[i + 1]
		end
	end
	return sum / (#points / 2), mx, mz
end

return OilStore
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.OilFire.OilLook', class = 'ModuleScript', source = [=[
--!strict
--!native
-- Purpose: decides what one screen shows of all the burning oil: which flames, how big, how bright, the flares far off, the strokes on the water, the lamps. Numbers only, so tests and films use the very same sums as the game.
-- Dependencies: OilConfig, OilField.
-- Public: new(level) -> look; look:step(dt, now, patches, view, height, whirlAt); then look.cards, look.flares, look.marks, look.lamps, look.shine; look.stats; shineAt(shine, x, y, z, nx, ny, nz) -> 0..1, the fires' light on a place of the water.

local Config = require(script and script.Parent:WaitForChild("OilConfig") or "./OilConfig") :: any
local OilField = require(script and script.Parent:WaitForChild("OilField") or "./OilField") :: any
local LOOK, PATCH, MARK, SHEETS = Config.Look, Config.Patch, Config.Look.Mark, Config.Sheets
-- math.noise repeats every 256 and rounds large numbers off, so the server clock is always folded to 256 before it goes in.
local sqrt, min, max, clamp, sin, cos, floor, noise, abs = math.sqrt, math.min, math.max, math.clamp, math.sin, math.cos, math.floor, math.noise, math.abs
local TAU = 2 * math.pi
local SEATS = 40 -- numbers kept apart for the flames of one patch

-- x, y, z = the eye; fx, fy, fz = what the camera looks at; lx, lz = the level way it looks, one long; tan = tangent of half the field of view, wide = width over height of the screen.
export type View = { x: number, y: number, z: number, fx: number, fy: number, fz: number, lx: number, lz: number, ly: number, lh: number, tan: number, wide: number, hulls: { number }? }
-- One standing flame: its foot in the water at x, y, z; w, h in studs; clear 0..1 how much of it is there; frame counted from 0.
export type Card = { key: number, want: boolean, on: number, x: number, y: number, z: number, w: number, h: number, clear: number, frame: number, flip: boolean, pillar: boolean, dist: number, pull: number, turn: number, tilt: number, slope: number, sunk: number, cx: number, cy: number, cz: number }
export type Flare = { key: number, on: number, want: boolean, x: number, y: number, z: number, w: number, clear: number, pull: number }
-- A stroke on the water: middle, half its length as a vector, half its thickness as a vector.
export type Mark = { kind: number, born: number, life: number, x: number, y: number, z: number, ax: number, ay: number, az: number, bx: number, bz: number, up: number, open: number }
export type Lamp = { key: number, on: number, want: boolean, x: number, y: number, z: number, power: number }

local OilLook = {}
OilLook.__index = OilLook

local function smooth(k: number): number
	k = clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function rnd(a: number, b: number): number
	local v = sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - floor(v)
end

function OilLook.new(level: number): any
	local n = level + 1
	local cards, flares, marks, lamps = {}, {}, {}, {}
	for i = 1, LOOK.Flames[n] + LOOK.Pillars[n] do
		cards[i] = { key = 0, want = false, on = 0, x = 0, y = 0, z = 0, w = 0, h = 0, clear = 0, frame = 0, flip = false, pillar = false, dist = 0, pull = 0, turn = i, tilt = 0, slope = 0, sunk = 0, cx = 0, cy = 0, cz = 0 }
	end
	for i = 1, LOOK.Flares do
		flares[i] = { key = 0, on = 0, want = false, x = 0, y = 0, z = 0, w = 0, clear = 0, pull = 0 }
	end
	for i = 1, LOOK.Marks[n] do
		-- the kinds are strewn through the list, so that every slice of it holds some of each
		local k = (i * 0.618034) % 1
		marks[i] = { kind = if k < MARK.Oil then 1 else 2, born = -1e9, life = 1, x = 0, y = 0, z = 0, ax = 0, ay = 0, az = 0, bx = 0, bz = 0, up = 0, open = 0 }
	end
	for i = 1, LOOK.Lamps[n] do
		lamps[i] = { key = 0, on = 0, want = false, x = 0, y = 0, z = 0, power = 0 }
	end
	return setmetatable({
		n = n, cards = cards, flares = flares, marks = marks, lamps = lamps, due = 0, fit = 1, fitBig = 1, fitGlow = 1, tick = 0, turn = 0, seed = 0,
		shine = table.create(LOOK.Shine.Fires[n] * 5, 0) :: { number }, fires = LOOK.Shine.Fires[n], rows = {} :: { any }, burns = {} :: { any }, byId = {} :: { [number]: any }, stats = { flames = 0, area = 0 },
	}, OilLook)
end

-- What is known of one patch for this screen: its pools, its middle, its distance.
local function read(self: any, p: any, now: number, view: View, whirlAt: any): any
	local row = self.byId[p.id]
	if not row then
		row = { pools = {}, n = 0, x = 0, z = 0, near = false, id = p.id, dist = 0, far = 0 }
		self.byId[p.id] = row
	end
	row.patch, row.seen = p, now
	row.whirl = whirlAt(p.x, p.z)
	local pools = row.pools
	row.n = OilField.pools(p, now, row.whirl, pools)
	row.size, row.strong, row.flare = OilField.size(p, now), OilField.strength(p, now), OilField.flare(p, now)
	if row.n > 0 then
		local x, z = 0, 0
		for i = 0, row.n - 1 do
			x, z = x + pools[i * 4 + 1], z + pools[i * 4 + 2]
		end
		row.x, row.z = x / row.n, z / row.n
		row.dist = sqrt((row.x - view.x) ^ 2 + (row.z - view.z) ^ 2)
	end
	return row
end

-- Gives every wanted key a place in a fixed list. One that is no longer wanted fades first; its place is free only then.
local function seat(list: { any }, wanted: { [number]: any }, fill: (any, any) -> ())
	for _, c in list do
		local w = if c.key ~= 0 then wanted[c.key] else nil
		c.want = w ~= nil
		if w then
			fill(c, w)
			wanted[c.key] = nil
		elseif c.on <= 0 then
			c.key = 0
		end
	end
	local i = 1
	for key, w in wanted do
		while list[i] and list[i].key ~= 0 do
			i += 1
		end
		local c = list[i]
		if not c then
			return -- no place yet: asked again at the next choice
		end
		c.key, c.want, c.on = key, true, 0
		fill(c, w)
	end
end

-- Seat 0: one long burning wall over the whole patch, as long as the patch looks from the eye, so that patches in a line close up into one wall.
local function line(row: any, view: View): (number, number, number, number)
	local pools, ex, ez = row.pools, row.x - view.x, row.z - view.z
	local e = max(sqrt(ex * ex + ez * ez), 1)
	local px, pz, lo, hi, k = -ez / e, ex / e, math.huge, -math.huge, 0
	for i = 0, row.n - 1 do
		local at, r = (pools[i * 4 + 1] - row.x) * px + (pools[i * 4 + 2] - row.z) * pz, pools[i * 4 + 3]
		lo, hi, k = min(lo, at - r), max(hi, at + r), max(k, pools[i * 4 + 4])
	end
	local mid = (lo + hi) / 2
	return row.x + px * mid, row.z + pz * mid, (hi - lo) * LOOK.Line, k
end

-- Where the flame of one seat stands and how big it is: 1 to 6 stand on the pools round the patch, the rest are low ones between them.
local function place(row: any, s: number): (number, number, number, number)
	local pools, n = row.pools, row.n
	local i = if s <= 6 then s else (s - 6) % 7
	if i >= n then
		return 0, 0, 0, 0
	end
	local x, z, r, k = pools[i * 4 + 1], pools[i * 4 + 2], pools[i * 4 + 3], pools[i * 4 + 4]
	if s <= 6 then
		return x, z, r * LOOK.Wall * (0.8 + 0.4 * rnd(row.id, s + 20)), k
	end
	local a = rnd(row.id, s + 40) * TAU
	return x + cos(a) * r * 0.7, z + sin(a) * r * 0.7, r * LOOK.Small * (0.7 + 0.6 * rnd(row.id, s + 60)), k
end

-- 0 to 1: may a flame stand there as far as the ships go? Not on a hull (it pushes the oil aside), and low when it would hide a ship behind it.
local function off(view: View, dx: number, dz: number, w: number): number
	local hulls, least = view.hulls, 1
	if not hulls then
		return 1
	end
	local deep, side = dx * view.lx + dz * view.lz, dz * view.lx - dx * view.lz
	for i = 1, #hulls, 6 do
		local hx, hz, fx, fz, half, wide = hulls[i] - view.x, hulls[i + 1] - view.z, hulls[i + 2], hulls[i + 3], hulls[i + 4], hulls[i + 5]
		local ax, az = dx - hx, dz - hz
		local away = max(abs(ax * fx + az * fz) - half, abs(ax * fz - az * fx) - wide)
		least = min(least, smooth(away / (w * LOOK.HullRoom)))
		local far = hx * view.lx + hz * view.lz
		if deep > 1 and far > deep and far < LOOK.HideReach then
			-- both as they stand in the picture, in shares of the distance
			local gap = abs(side / deep - (hz * view.lx - hx * view.lz) / far) - w * 0.45 / deep - half * 0.5 / far
			least = min(least, LOOK.HideLow + (1 - LOOK.HideLow) * smooth(gap / LOOK.HideSoft))
		end
	end
	return least
end

-- Can a flame there be seen, or soon? A wide view, so that a turn of the camera finds most of them standing. Not one so close, or so near a ship, that it would lie sunk.
local function ahead(view: View, x: number, z: number, w: number): boolean
	local dx, dz = x - view.x, z - view.z
	local deep, side = dx * view.lx + dz * view.lz, abs(dz * view.lx - dx * view.lz)
	return deep > max(w, LOOK.EyeLeast) * LOOK.AheadDeep and side < deep * view.tan * view.wide * LOOK.AheadWide + LOOK.AheadFrom and off(view, dx, dz, w) > LOOK.AheadOff
end

local function choose(self: any, view: View)
	local rows = self.rows
	table.sort(rows, function(a, b)
		if a.dist == b.dist then
			return a.id < b.id
		end
		return a.dist < b.dist
	end)
	local n = self.n
	local flames, seats = LOOK.Flames[n], {}
	for i = 1, min(#rows, LOOK.Pillars[n]) do
		local row = rows[i]
		seats[row.id * SEATS] = { row = row, seat = 0 }
	end
	for i, row in rows do
		row.near = row.dist < (if row.near then LOOK.FlameOut else LOOK.FlameIn)
	end
	-- those that can be seen first, round by round, so that every fire near by gets some before one gets all; what is left stands ready behind the eye
	for pass = 1, 2 do
		for round = 1, 3 do
			for _, row in rows do
				if not row.near or flames <= 0 then
					break
				end
				local most = min(LOOK.Each[n], flames)
				for s = 1, 13 do
					local key = row.id * SEATS + s
					if most > 0 and not seats[key] then
						local x, z, w = place(row, s)
						if w > 0 and (pass == 2 or ahead(view, x, z, w)) then
							flames -= 1
							most -= 1
							seats[key] = { row = row, seat = s }
						end
					end
				end
			end
		end
	end
	seat(self.cards, seats, function(c: Card, w)
		c.pillar = w.seat == 0
		c.flip = rnd(w.row.id, w.seat) < 0.5
	end)
	local far = {}
	for i = 1, min(#rows, LOOK.Flares) do
		far[rows[i].id] = rows[i]
	end
	seat(self.flares, far, function() end)
	local lit = { [1] = true } -- key 1: the lamp between the eye and the fires; the others carry the id of their patch
	for i = 1, min(#rows, LOOK.Lamps[n] - 1) do
		if rows[i].dist < LOOK.LampReach then
			lit[rows[i].id + 1] = true
		end
	end
	if #rows == 0 then
		lit[1] = nil
	end
	seat(self.lamps, lit, function() end)
end

-- How much of an upright picture is there, from how deep in the view it is drawn (it is moved to the eye by the second number, see Toward):
-- it must be gone before the camera passes through it, or it would vanish in one frame.
local function depth(view: View, dx: number, dz: number, rise: number, w: number): (number, number)
	local whole = sqrt(dx * dx + dz * dz + rise * rise)
	local pull = min(w * LOOK.Toward, LOOK.TowardMost, whole * LOOK.TowardShare)
	local deep = ((dx * view.lx + dz * view.lz) * view.lh + rise * view.ly) * (1 - pull / max(whole, 1))
	return smooth((deep / max(w, LOOK.EyeLeast) - LOOK.EyeNear) / (LOOK.EyeFull - LOOK.EyeNear)), pull
end

local function flames(self: any, dt: number, now: number, view: View, height: any)
	local area, tick = 0, self.tick
	local screen = 4 * view.tan * view.tan * view.wide
	local most = LOOK.Area[self.n] * (1 - LOOK.Halos)
	local shown, big, small = 0, 0, 0
	for _, c in self.cards do
		c.clear = 0
		if c.key == 0 then
			continue
		end
		local id, s = c.key // SEATS, c.key % SEATS
		local row = self.byId[id]
		c.on = clamp(c.on + (if c.want and row then dt else -dt) / LOOK.Fade, 0, 1)
		if not row or row.n == 0 or c.on <= 0 then
			continue
		end
		local x, z, w, k
		if s == 0 then
			x, z, w, k = line(row, view)
		else
			x, z, w, k = place(row, s)
		end
		if w <= 0 or k <= 0 then
			continue
		end
		local dx, dz = x - view.x, z - view.z
		local dist = sqrt(dx * dx + dz * dz)
		if c.dist == 0 or (tick + c.turn) % (if dist < LOOK.NearBob then LOOK.Bob[1] else LOOK.Bob[2]) == 0 or c.x == 0 then
			c.y = height(x, z)
			-- its foot lies along the slope of the water: no wave may cut it off in a straight line
			local e = max(dist, 1)
			local ox, oz = -dz / e * w * 0.35, dx / e * w * 0.35
			c.slope = clamp((height(x + ox, z + oz) - height(x - ox, z - oz)) / (w * 0.7), -LOOK.TiltMost, LOOK.TiltMost)
		end
		local sheet = if c.pillar then SHEETS.pillar else SHEETS.wall
		-- flames breathe a little; never fast, never by much
		local breath = 1 + 0.12 * noise(now * 0.7 % 256, id * 3.7 + s, 0.5)
		local tall = if c.pillar
			then PATCH.Radius * row.size * (LOOK.LineTall[1] + (LOOK.LineTall[2] - LOOK.LineTall[1]) * rnd(id, 80)) * row.flare * breath
			else sheet.tall * w * row.flare * breath * (0.75 + 0.5 * rnd(id, s + 80))
		c.x, c.z, c.w, c.h, c.dist = x, z, w, tall, dist
		local there
		there, c.pull = depth(view, dx, dz, c.y + tall * 0.43 - view.y, w)
		-- a dying fire gets smaller, not glassy
		w, tall = w * sqrt(k), tall * sqrt(k)
		-- near the camera, on a hull, or before a ship it sinks into its burning patch instead of turning to glass
		there = min(there, off(view, dx, dz, w))
		c.sunk += clamp(there - c.sunk, -dt / LOOK.Sink, dt / LOOK.Sink)
		there = min(c.sunk, there)
		w, tall = w * (LOOK.Sunk + (1 - LOOK.Sunk) * there), tall * (LOOK.Sunk * 0.6 + (1 - LOOK.Sunk * 0.6) * there)
		local clear = c.on * smooth(k * 4) * smooth(there * 1.15)
		-- the whole of the oil may cover only so much of the screen: a flame right before the eye is drawn smaller, then all the lesser ones together
		if clear > 0.02 then
			local one = 0.62 * w * tall / max(screen * dist * dist, 1)
			local cap = most * (if c.pillar then LOOK.OnePillar else LOOK.OneWall)
			local fit = if one > cap then sqrt(cap / one) else 1
			if c.pillar then
				big += min(one, cap)
				fit *= self.fitBig
			else
				small += min(one, cap)
				fit *= self.fit
			end
			c.w, c.h = w * fit, tall * fit
			area += one * fit * fit
			-- the slope as the eye sees it, and the middle of the picture above its foot
			local e = max(dist, 1)
			local level = max(1 - c.pull / e, 0.1)
			c.tilt = math.atan2(c.slope * view.lh, 1) * smooth(level * 2)
			local half = c.h * (0.5 - LOOK.Foot)
			c.cx, c.cy, c.cz = x + dz / e * sin(c.tilt) * half, c.y + cos(c.tilt) * half, z - dx / e * sin(c.tilt) * half
		end
		c.clear = if clear > 0.02 then clear else 0
		c.frame = floor(now * sheet.rate * (0.92 + 0.16 * rnd(id, s + 5)) + rnd(id, s + 6) * sheet.frames) % sheet.frames
		if c.clear > 0 then
			shown += 1
		end
	end
	local tall = if big > 0 then min(most * LOOK.Pillared / big, 1) else 1
	local fit = if small > 0 then clamp((most - big * tall) / small, 0.04, 1) else 1
	self.fitBig += (sqrt(tall) - self.fitBig) * min(dt / LOOK.Ease, 1)
	self.fit += (sqrt(fit) - self.fit) * min(dt / LOOK.Ease, 1)
	self.stats.flames, self.stats.area = shown, area
end

local function flares(self: any, dt: number, view: View, height: any)
	local all, screen, most = 0, 4 * view.tan * view.tan * view.wide, LOOK.Area[self.n] * LOOK.Halos
	for i, f in self.flares do
		f.clear = 0
		if f.key == 0 then
			continue
		end
		local row = self.byId[f.key]
		f.on = clamp(f.on + (if f.want and row then dt else -dt) / LOOK.Fade, 0, 1)
		if not row or row.n == 0 or f.on <= 0 then
			continue
		end
		if (self.tick + i) % LOOK.Bob[2] == 0 or f.x == 0 then
			f.y = height(row.x, row.z)
			row.y = f.y
		end
		f.x, f.z = row.x, row.z
		f.w = max(PATCH.Radius * row.size * LOOK.Glow * (0.9 + 0.1 * row.flare), row.dist * LOOK.GlowMin) * row.strong
		-- from close by the flames are bright enough by themselves
		f.clear = f.on * row.strong * LOOK.GlowClear * (1 - LOOK.GlowOut * (1 - smooth(row.dist / LOOK.FlameOut)))
		local there
		there, f.pull = depth(view, row.x - view.x, row.z - view.z, f.y + f.w * 0.12 - view.y, f.w)
		f.clear *= there
		all += min(f.w * f.w * 0.5 / max(screen * row.dist * row.dist, 1), 1)
		f.w *= self.fitGlow
	end
	self.fitGlow += (sqrt(if all > most then most / all else 1) - self.fitGlow) * min(dt / LOOK.Ease, 1)
	self.stats.area += min(all, most)
end

-- Lays one stroke anew.
local function lay(self: any, m: Mark, now: number, view: View, height: any, near: { any })
	local q, row, px, pz, r, k, i, a, x, z, ax, az, half, wide
	-- a place that can be seen: nothing is spent on strokes behind the eye
	for try = 1, MARK.Tries do
		self.seed += 1
		q = self.seed
		row = near[1 + floor(#near * rnd(q, 1) ^ 1.4)]
		if not row or row.n == 0 then
			return
		end
		local pools = row.pools
		i = floor(rnd(q, 2) * row.n)
		px, pz, r, k = pools[i * 4 + 1], pools[i * 4 + 2], pools[i * 4 + 3], pools[i * 4 + 4]
		a = rnd(q, 3) * TAU
		x, z = px, pz
		local ex, ez = x - view.x, z - view.z
		local e = sqrt(ex * ex + ez * ez)
		if e > MARK.EyeNear and ex * view.lx + ez * view.lz > e * MARK.Seen then
			break
		elseif try == MARK.Tries then
			return
		end
	end
	local pools = row.pools
	if m.kind == 1 then -- burning oil, drawn out along the stream or the ship's course
		local far = r * sqrt(rnd(q, 4)) * 0.95
		x, z = px + cos(a) * far, pz + sin(a) * far
		local w = row.whirl
		if w then
			ax, az = -(z - w.z), x - w.x
		else
			ax, az = row.patch.hx, row.patch.hz
			if ax == 0 and az == 0 then
				ax = 1
			end
		end
		half = MARK.OilLong[1] + (MARK.OilLong[2] - MARK.OilLong[1]) * rnd(q, 5) ^ 2
	elseif m.kind == 2 then -- the burning edge: laid along the outline, only where no other pool goes on
		x, z = px + cos(a) * r, pz + sin(a) * r
		for j = 0, row.n - 1 do
			if j ~= i and (x - pools[j * 4 + 1]) ^ 2 + (z - pools[j * 4 + 2]) ^ 2 < (pools[j * 4 + 3] * 0.92) ^ 2 then
				return
			end
		end
		local bend = (rnd(q, 6) - 0.5) * 0.7
		ax, az = -sin(a + bend), cos(a + bend)
		half = MARK.RimLong[1] + (MARK.RimLong[2] - MARK.RimLong[1]) * rnd(q, 5)
	end
	if k < 0.99 then
		if rnd(q, 9) > k then
			return -- a dying patch loses its light bit by bit
		end
	end
	local e = sqrt((x - view.x) ^ 2 + (z - view.z) ^ 2)
	half = min(half, e * MARK.Most)
	wide = max(half * (if m.kind == 1 then MARK.OilWide else MARK.RimWide), e * MARK.Wide) -- seen from far a stroke stays wide enough not to glitter
	local l = sqrt(ax * ax + az * az)
	ax, az = ax / l * half, az / l * half
	m.life = MARK.Life[1] + (MARK.Life[2] - MARK.Life[1]) * rnd(q, 10)
	m.born = now
	local ya, yb = height(x - ax, z - az), height(x + ax, z + az)
	local lift = MARK.Lift + e * MARK.Rise
	m.x, m.y, m.z = x, (ya + yb) / 2 + lift, z
	m.ax, m.ay, m.az = ax, (yb - ya) / 2, az
	m.bx, m.bz = -az / half * wide, ax / half * wide
	m.row = row.id
	m.vx, m.vz = 0, 0
	local w = row.whirl
	if w then
		local x2, z2 = OilField.carry(w, x, z, 0.5)
		m.vx, m.vz = (x2 - x) * 2, (z2 - z) * 2
	end
	m.up = (height(x + m.vx * m.life, z + m.vz * m.life, m.life) + lift - m.y) / m.life
end

local function marks(self: any, now: number, view: View, height: any)
	local near = {}
	for i, row in self.rows do
		if i > LOOK.MarkPatches or row.dist > LOOK.MarkReach then
			break
		end
		table.insert(near, row)
	end
	local list, opens = self.marks, LOOK.Opens[self.n]
	local count = #list
	-- only strokes that have closed are laid anew, a few each frame, in turn
	local looked = 0
	while #near > 0 and opens > 0 and looked < count do
		looked += 1
		self.turn = self.turn % count + 1
		local m = list[self.turn]
		if now >= m.born + m.life then
			opens -= 1
			lay(self, m, now, view, height, near)
		end
	end
	for _, m in list do
		local k = (now - m.born) / m.life
		m.open = if k > 0 and k < 1 then 4 * k * (1 - k) else 0
	end
end

local function lamps(self: any, dt: number, now: number, view: View, height: any)
	local sum, dx, dz = 0, 0, 0
	for i, row in self.rows do
		if i > LOOK.MarkPatches then
			break
		end
		if row.n > 0 then
			local e = row.strong * row.size * row.flare * PATCH.Radius ^ 2 / (row.dist ^ 2 * 0.12 + PATCH.Radius ^ 2)
			sum += e
			if row.dist > 1 then
				dx, dz = dx + (row.x - view.fx) / row.dist * e, dz + (row.z - view.fz) / row.dist * e
			end
		end
	end
	for i, l in self.lamps do
		l.power = 0
		if l.key == 0 then
			continue
		end
		local row = if l.key == 1 then nil else self.byId[l.key - 1]
		l.on = clamp(l.on + (if l.want and (l.key == 1 or row) then dt else -dt) / LOOK.Fade, 0, 1)
		local shake = 1 + LOOK.Flicker * noise(now * LOOK.FlickerRate % 256, l.key * 5.3, 0.5) * 2
		if l.key == 1 then
			local d = sqrt(dx * dx + dz * dz)
			if d > 0.0001 then
				local at = LOOK.FillAt
				-- the lamp glides to its new side instead of jumping
				local ex, ez = view.x - view.fx, view.z - view.fz
				local e = max(sqrt(ex * ex + ez * ez), 1)
				local gx, gz, k = view.fx + (dx / d * (1 - LOOK.FillEye) + ex / e * LOOK.FillEye) * at, view.fz + (dz / d * (1 - LOOK.FillEye) + ez / e * LOOK.FillEye) * at, if l.on <= dt / LOOK.Fade then 1 else min(dt * 3, 1)
				l.dx, l.dz = (l.dx or gx - view.fx) + (gx - view.fx - (l.dx or gx - view.fx)) * k, (l.dz or gz - view.fz) + (gz - view.fz - (l.dz or gz - view.fz)) * k
				l.x, l.y, l.z = view.fx + l.dx, view.fy + LOOK.FillUp, view.fz + l.dz
				l.power = l.on * shake * LOOK.FillPower * sum / (0.45 + sum)
			end
		elseif row and row.n > 0 then
			if (self.tick + i) % 2 == 0 or l.x == 0 then
				l.y = height(row.x, row.z) + LOOK.LampUp
			end
			l.x, l.z = row.x, row.z
			l.power = l.on * shake * LOOK.LampPower * row.strong * smooth((LOOK.LampReach - row.dist) / 160)
		end
	end
end

-- The nearest fires as the sea needs them, five numbers each: x, y, z, radius, power.
local function shine(self: any)
	local out, n, most = self.shine, 0, self.fires
	-- the last of them fades as the next one comes as near, so that they can change places unseen
	local nextOne = self.rows[most + 1]
	local cut = if nextOne then min(nextOne.dist, LOOK.MarkReach) else LOOK.MarkReach
	for _, c in self.rows do
		if n == most or c.dist > LOOK.MarkReach then
			break
		end
		local i = n * 5
		out[i + 1], out[i + 2], out[i + 3], out[i + 4], out[i + 5] = c.x, c.y or 0, c.z, PATCH.Radius * c.size, c.strong * c.flare * smooth((cut - c.dist) / LOOK.Shine.Swap)
		n += 1
	end
	for i = n * 5 + 1, #out do
		out[i] = 0
	end
	self.whirl = if self.rows[1] then self.rows[1].whirl else nil
	local burns = self.burns
	table.clear(burns)
	for i = 1, min(#self.rows, most) do
		local c, far = self.rows[i], 0
		if c.dist > LOOK.MarkReach then
			break
		end
		for j = 0, c.n - 1 do
			far = max(far, sqrt((c.pools[j * 4 + 1] - c.x) ^ 2 + (c.pools[j * 4 + 2] - c.z) ^ 2) + c.pools[j * 4 + 3])
		end
		c.reach2 = far * far
		local spots = c.spots
		if not spots then
			spots = {}
			c.spots = spots
		end
		for j = 0, c.n - 1 do
			local o, heat, r = j * 4, c.pools[j * 4 + 4], c.pools[j * 4 + 3]
			spots[o + 1], spots[o + 2], spots[o + 3], spots[o + 4] = c.pools[o + 1] - c.x, c.pools[o + 2] - c.z, heat / (r * r), heat
		end
		for j = #spots, c.n * 4 + 1, -1 do
			spots[j] = nil
		end
		local w, p = c.whirl, c.patch
		local sx, sz = if w then w.z - c.z else p.hx, if w then c.x - w.x else p.hz
		local long = sqrt(sx * sx + sz * sz)
		c.sx, c.sz = if long > 0 then sx / long else 1, if long > 0 then sz / long else 0
		burns[i] = c
	end
end

-- Asked by the sea hundreds of times a frame, so everything that is the same for every corner is worked out once, here.
local S = LOOK.Shine
local ALONG, ACROSS = 1 / LOOK.Shine.TornLong, 1 / LOOK.Shine.TornWide
local REACH, WIDE, DIFFUSE, FACING, FULL = 1 / (S.Reach * S.Reach), S.Wide * S.Wide, S.Power * (1 - S.Slope), S.Power * S.Slope * 3, S.Full
function OilLook.shineAt(list: { number }, x: number, y: number, z: number, nx: number, ny: number, nz: number): number
	local sum = 0
	for i = 1, #list, 5 do
		local power = list[i + 4]
		if power <= 0 then
			break
		end
		local dx, dz = list[i] - x, list[i + 2] - z
		local flat = dx * dx + dz * dz
		if flat * REACH < 1 then
			local r = list[i + 3]
			local dy = list[i + 1] + r * 0.7 - y
			local d2, rr = flat + dy * dy, r * r * WIDE
			local face = dx * nx + dy * ny + dz * nz
			local share = if face > 0 then DIFFUSE + FACING * face / (sqrt(d2) + 1) else DIFFUSE
			sum += power * share * rr / (rr + d2) * max(1 - d2 * REACH, 0)
		end
	end
	return sum / (1 + FULL * sum)
end

-- Rough water breaks a fire's light into glints: thin ones round a whirlpool, along its stream, and across the waves anywhere else.
function OilLook.glintAt(x: number, z: number, whirl: any, now: number): number
	local v
	if whirl then
		local dx, dz = x - whirl.x, z - whirl.z
		local r = max(sqrt(dx * dx + dz * dz), 1)
		v = noise(r / S.GlintWide + now * S.GlintDrift % 256, dx / r * S.GlintRound, dz / r * S.GlintRound)
	else
		v = noise(x / S.GlintLong, z / S.GlintWide, now * S.GlintDrift % 256)
	end
	return S.GlintLow + S.GlintHigh * smooth(v * 2.2 + S.GlintHold)
end

-- 0 to 1: how much of the water there is burning oil itself, torn at its edge. The sea paints it into its own corners, so it lies on every wave.
function OilLook.burnAt(burns: { any }, x: number, z: number, hulls: { number }?): number
	local most = 0
	for _, c in burns do
		local ox, oz = x - c.x, z - c.z
		if ox * ox + oz * oz < c.reach2 then
			-- four numbers a pool, from the patch's middle: place, share of the heat lost per square stud, heat
			local spots, heat = c.spots, most
			for i = 1, #spots, 4 do
				local dx, dz = ox - spots[i], oz - spots[i + 1]
				local h = spots[i + 3] - (dx * dx + dz * dz) * spots[i + 2]
				if h > heat then
					heat = h
				end
			end
			if heat > most then
				-- the streaks belong to the patch and travel with it
				local k = heat * 1.6 - S.Hold + S.Torn * noise((ox * c.sx + oz * c.sz) * ALONG, (ox * c.sz - oz * c.sx) * ACROSS, c.id * 0.37)
				if k > 0 then
					most = max(most, if k < 1 then heat * k * k * (3 - 2 * k) else heat)
				end
			end
		end
	end
	if most > 0.01 and hulls then
		for i = 1, #hulls, 6 do
			local ax, az, fx, fz = x - hulls[i], z - hulls[i + 1], hulls[i + 2], hulls[i + 3]
			most *= smooth(max(abs(ax * fx + az * fz) - hulls[i + 4], abs(ax * fz - az * fx) - hulls[i + 5]) / S.HullFree)
		end
	end
	return most
end

-- Shares of the light on the water, and of the burning oil in it, that show at this place: little beside the eye, all of it far off.
function OilLook.held(x: number, z: number, ex: number, ez: number): (number, number)
	local d = sqrt((x - ex) * (x - ex) + (z - ez) * (z - ez))
	return S.Dark + (1 - S.Dark) * smooth((d - S.DarkFrom) / (S.DarkTo - S.DarkFrom)), S.BurnDark + (1 - S.BurnDark) * smooth((d - S.BurnFrom) / (S.BurnTo - S.BurnFrom))
end

-- patches = by id; view = the eye; height(x, z, ahead?) = the water there now, or so many seconds from now; whirlAt(x, z) = the whirlpool that carries oil born there, or nil.
function OilLook.step(self: any, dt: number, now: number, patches: { [number]: any }, view: View, height: (number, number, number?) -> number, whirlAt: (number, number) -> any)
	self.tick += 1
	local rows = self.rows
	table.clear(rows)
	for _, p in patches do
		local row = read(self, p, now, view, whirlAt)
		if row.n > 0 then
			table.insert(rows, row)
		end
	end
	for id, row in self.byId do
		if row.seen ~= now then
			-- gone from the list (merged): it fades with its last pools, then it is forgotten
			row.gone = (row.gone or 0) + dt
			if row.gone > LOOK.Fade * 2 then
				self.byId[id] = nil
			end
		else
			row.gone = nil
		end
	end
	self.due -= dt
	if self.due <= 0 then
		self.due = LOOK.Rank
		choose(self, view)
	else
		table.sort(rows, function(a, b)
			return a.dist < b.dist
		end)
	end
	flames(self, dt, now, view, height)
	flares(self, dt, view, height)
	marks(self, now, view, height)
	lamps(self, dt, now, view, height)
	shine(self)
end

return OilLook
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.OilFire.OilView', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: draws what OilLook has chosen: upright flame pictures, far glows, one mesh of burning strokes, a few lamps. Makes everything once, then only moves it.
-- Dependencies: OilConfig, OilField, OilLook, QualityService, ElysiumTheme, Sea, SeaRender and SeaMesh (each used when there). Client only.
-- Public: start(), stop(), stats().

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local here = script.Parent :: any
local Config = require(here:WaitForChild("OilConfig")) :: any
local OilField = require(here:WaitForChild("OilField")) :: any
local OilLook = require(here:WaitForChild("OilLook")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local LOOK, SHEETS, NET = Config.Look, Config.Sheets, Config.Net
local TONES = Theme.OilFire
local AWAY = Vector3.new(0, -250, 0)
local BOX = 1020 -- half the stroke mesh's box: the engine's parts end at 2048 studs
local PLAIN = "rbxasset://textures/particles/sparkles_main.dds" -- stands in until the flame pictures are uploaded

local OilView = {}

type Flame = { at: Attachment, gui: BillboardGui, image: ImageLabel, sheet: any, frame: number, flip: boolean, clear: number }

local patches: { [number]: any } = {}
local folder: Folder? = nil
local look: any, flames: { Flame }, flares: { Flame }, lamps: { { at: Attachment, light: PointLight } } = nil, {}, {}, {}
local mesh: EditableMesh?, meshPart: MeshPart?, verts, spots = nil, nil, {} :: { number }, {} :: { Vector3 }
local Sea: any, SeaRender: any, Ships: any = nil, nil, nil
local whirls: { any } = {}
local links: { RBXScriptConnection } = {}
local beat: RBXScriptConnection? = nil
local clock = 0
local hulls: { number } = {}
local eyeX, eyeZ = 0, 0

local function whirlAt(x: number, z: number): any
	for _, w in whirls do
		if (x - w.x) ^ 2 + (z - w.z) ^ 2 < w.reach ^ 2 then
			return w
		end
	end
	return nil
end

-- The drawn water where it is drawn finely, else the sum behind it.
local function height(x: number, z: number, ahead: number?): number
	if not ahead and SeaRender then
		local y = SeaRender.at(x, z)
		if y then
			return y
		end
	end
	return if Sea then Sea.height(x, z, clock + (ahead or 0)) else 0
end

local function holder(parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = "OilHolder"
	p.Size, p.Transparency = Vector3.one, 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.CFrame = CFrame.identity
	p.Parent = parent
	return p
end

local function picture(parent: Part, z: number): Flame
	local at = Instance.new("Attachment")
	local gui = Instance.new("BillboardGui")
	gui.LightInfluence, gui.Enabled, gui.ZIndexBehavior = 0, false, Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = false
	gui.StudsOffset = Vector3.new(0, 0, z)
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Parent = gui
	gui.Parent = at
	at.Parent = parent
	return { at = at, gui = gui, image = image, sheet = nil, frame = -1, flip = false, clear = -1 }
end

local function asset(id: number): string
	return if id == 0 then PLAIN else "rbxassetid://" .. id
end

local function strokes(parent: Instance, count: number)
	local m = AssetService:CreateEditableMesh()
	if not m then
		return -- the device has no memory left for editable meshes: flames, glows and lamps still show the fire
	end
	local normal = m:AddNormal(Vector3.yAxis)
	local tones = {}
	for k, two in { TONES.oil, TONES.rim } do
		tones[k] = { m:AddColor(two[1], 1), m:AddColor(two[2], 1) }
	end
	local ids: { number } = {}
	for i = 1, count do
		local v = {}
		for c = 1, 4 do
			v[c] = m:AddVertex(AWAY)
			table.insert(ids, v[c])
		end
		local tone = tones[look.marks[i].kind][i % 2 + 1]
		for _, t in { { v[1], v[2], v[3] }, { v[1], v[4], v[2] } } do
			local f = m:AddTriangle(t[1], t[2], t[3])
			m:SetFaceNormals(f, { normal, normal, normal })
			m:SetFaceColors(f, { tone, tone, tone })
		end
	end
	-- two specks far apart hold the mesh's box, so that its middle stays the part's middle
	for _, side in { -1, 1 } do
		local v = {}
		for k = 0, 2 do
			v[k + 1] = m:AddVertex(Vector3.new(side * BOX, side * BOX / 4, side * BOX) + Vector3.new(k % 2, 0, k // 2) * 0.01)
		end
		m:AddTriangle(v[1], v[2], v[3])
	end
	local list = { verts = ids }
	local part: MeshPart?
	local finisher = Players.LocalPlayer:FindFirstChild("PlayerScripts") and Players.LocalPlayer.PlayerScripts:FindFirstChild("SeaMesh", true)
	if finisher then
		m, part = (require(finisher) :: any).finish(m, list)
	else
		part = AssetService:CreateMeshPartAsync(Content.fromObject(m :: any))
	end
	if not m or not part then
		return
	end
	part.Name = "OilStrokes"
	part.Material = Enum.Material.Neon -- light, not something that is lit
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Parent = parent
	mesh, meshPart, verts, spots = m, part, list.verts, table.create(count * 4, AWAY)
end

local function clean()
	if folder then
		folder:Destroy()
		folder = nil
	end
	if mesh then
		mesh:Destroy()
	end
	mesh, meshPart = nil, nil
	table.clear(flames)
	table.clear(flares)
	table.clear(lamps)
end

local function build()
	clean()
	look = OilLook.new(Quality.GetLevel())
	local f = Instance.new("Folder")
	f.Name = "OilView"
	folder = f
	local part = holder(f)
	for i in look.cards do
		flames[i] = picture(part, 0)
	end
	for i in look.flares do
		local g = picture(part, 0)
		g.image.Image = asset(SHEETS.glow.image)
		flares[i] = g
	end
	for i in look.lamps do
		local at = Instance.new("Attachment")
		local light = Instance.new("PointLight")
		light.Range, light.Shadows, light.Enabled, light.Color = LOOK.LampRange, false, false, TONES.lamp
		light.Parent = at
		at.Parent = part
		lamps[i] = { at = at, light = light }
	end
	strokes(f, #look.marks)
	f.Parent = workspace
end

local function hide(g: Flame)
	if g.gui.Enabled then
		g.gui.Enabled = false
	end
end

local function fade(g: Flame, clear: number)
	if math.abs(clear - g.clear) > 0.004 then
		g.clear = clear
		g.image.ImageTransparency = 1 - clear
	end
	if not g.gui.Enabled then
		g.gui.Enabled = true
	end
end

local function drawFlames()
	for i, c in look.cards do
		local g = flames[i]
		if c.clear <= 0 then
			hide(g)
			continue
		end
		local sheet = if c.pillar then SHEETS.pillar else SHEETS.wall
		if g.sheet ~= sheet then
			g.sheet, g.frame = sheet, -1
			g.image.Image = asset(sheet.image)
		end
		if sheet.image ~= 0 and (g.frame ~= c.frame or g.flip ~= c.flip) then
			g.frame, g.flip = c.frame, c.flip
			local x, y = c.frame % sheet.cols * sheet.w, c.frame // sheet.cols * sheet.h
			g.image.ImageRectOffset = Vector2.new(if c.flip then x + sheet.w else x, y)
			g.image.ImageRectSize = Vector2.new(if c.flip then -sheet.w else sheet.w, sheet.h)
		end
		g.at.Position = Vector3.new(c.cx, c.cy, c.cz)
		g.image.Rotation = -math.deg(c.tilt)
		g.gui.Size = UDim2.fromScale(c.w, c.h)
		-- nearer to the eye by a little, or the next wave would cut its feet
		g.gui.StudsOffset = Vector3.new(0, 0, c.pull)
		fade(g, c.clear)
	end
	for i, c in look.flares do
		local g = flares[i]
		if c.clear <= 0 then
			hide(g)
			continue
		end
		g.at.Position = Vector3.new(c.x, c.y + c.w * 0.12, c.z)
		g.gui.Size = UDim2.fromScale(c.w, c.w)
		g.gui.StudsOffset = Vector3.new(0, 0, c.pull)
		fade(g, c.clear)
	end
end

local function drawStrokes(eye: Vector3)
	local m, part = mesh, meshPart
	if not m or not part then
		return
	end
	local home = Vector3.new(eye.X, 0, eye.Z)
	for i, s in look.marks do
		local n = i * 4 - 3
		if s.open > 0 then
			local age = clock - s.born
			local mid = Vector3.new(s.x + s.vx * age, s.y + s.up * age, s.z + s.vz * age) - home
			if math.max(math.abs(mid.X), math.abs(mid.Z)) < BOX - 30 then
				local full = math.sqrt(s.open)
				local a, b = Vector3.new(s.ax, s.ay, s.az) * full, Vector3.new(s.bx, 0, s.bz) * s.open
				spots[n], spots[n + 1], spots[n + 2], spots[n + 3] = mid - a, mid + a, mid + b, mid - b
				continue
			end
		end
		spots[n], spots[n + 1], spots[n + 2], spots[n + 3] = AWAY, AWAY, AWAY, AWAY
	end
	part.CFrame = CFrame.new(home)
	m:BatchSetValues(verts, spots)
end

local function drawLamps()
	for i, l in look.lamps do
		local g = lamps[i]
		local on = l.power > 0.02
		if on then
			g.at.Position = Vector3.new(l.x, l.y, l.z)
			g.light.Brightness = l.power
		end
		if g.light.Enabled ~= on then
			g.light.Enabled = on
		end
	end
end

-- For the sea's own shading pass: how red a corner of the water is, and the foam on it.
local function shine(x: number, y: number, z: number, nx: number, ny: number, nz: number): (number, number)
	local held, open = OilLook.held(x, z, eyeX, eyeZ)
	local e = OilLook.shineAt(look.shine, x, y, z, nx, ny, nz) * held
	if e > 0.01 then -- too dark to see is not worth breaking up
		e *= OilLook.glintAt(x, z, look.whirl, clock)
	end
	local burn = OilLook.burnAt(look.burns, x, z, hulls) * open
	return e * LOOK.Shine.Water + burn * LOOK.Shine.Burn, e * LOOK.Shine.Foam + burn * LOOK.Shine.BurnFoam
end

local function sleep()
	if beat then
		beat:Disconnect()
		beat = nil
	end
	if SeaRender and SeaRender.shine then
		SeaRender.shine(nil)
	end
	clean()
end

-- Where the ships are, six numbers each, from the list the sea already reads.
local function hullsNow(): { number }
	table.clear(hulls)
	for _, w in (Ships and Ships.Wakes) or {} do
		for _, v in { w.x, w.z, -math.sin(w.yaw), -math.cos(w.yaw), w.length / 2, w.beam / 2 } do
			table.insert(hulls, v)
		end
	end
	return hulls
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	clock = workspace:GetServerTimeNow()
	local cf, focus, screen = camera.CFrame, camera.Focus.Position, camera.ViewportSize
	local at, way = cf.Position, Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	way = if way.Magnitude > 0.01 then way.Unit else Vector3.zAxis
	local alive = false
	for id, p in patches do
		if OilField.left(p, clock) > 0 then
			alive = true
		else
			patches[id] = nil
		end
	end
	look:step(math.min(dt, 0.1), clock, patches, {
		x = at.X, y = at.Y, z = at.Z, fx = focus.X, fy = focus.Y, fz = focus.Z, lx = way.X, lz = way.Z, ly = cf.LookVector.Y, lh = math.sqrt(math.max(1 - cf.LookVector.Y ^ 2, 0)),
		tan = math.tan(math.rad(camera.FieldOfView / 2)), wide = screen.X / math.max(screen.Y, 1), hulls = hullsNow(),
	}, height, whirlAt)
	eyeX, eyeZ = at.X, at.Z
	drawFlames()
	drawStrokes(at)
	drawLamps()
	if not alive then
		sleep()
	end
end

-- Nothing exists and nothing runs until the first cask burns.
local function wake()
	if beat then
		return
	end
	build()
	if SeaRender and SeaRender.shine then
		SeaRender.shine(shine)
	end
	beat = RunService.RenderStepped:Connect(step)
end

local function take(net: Instance, name: string)
	local id = tonumber(string.match(name, "^" .. NET.Prefix .. "(%d+)$"))
	if not id then
		return
	end
	local text = net:GetAttribute(name)
	patches[id] = if type(text) == "string" then OilField.read(id, text) else nil
	if patches[id] then
		wake()
	end
end

function OilView.start()
	if #links > 0 then
		return
	end
	local config = ReplicatedStorage:FindFirstChild("SeaConfig")
	if config then
		for _, w in (require(config) :: any).Whirls or {} do
			table.insert(whirls, w)
		end
	end
	local sea = ReplicatedStorage:FindFirstChild("Sea")
	Sea = sea and require(sea) :: any
	local render = Players.LocalPlayer:WaitForChild("PlayerScripts"):FindFirstChild("SeaRender", true)
	SeaRender = render and require(render) :: any
	local ships = ReplicatedStorage:FindFirstChild("Ships")
	local client = ships and ships:FindFirstChild("ShipClient")
	Ships = client and require(client) :: any
	local net = ReplicatedStorage:WaitForChild(NET.Folder)
	table.insert(links, net.AttributeChanged:Connect(function(name)
		take(net, name)
	end))
	table.insert(links, Quality.OnChanged(function()
		if beat then
			build()
		end
	end))
	for name in net:GetAttributes() do
		take(net, name)
	end
end

function OilView.stop()
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
	table.clear(patches)
	sleep()
end

function OilView.stats(): { [string]: number }
	local n = 0
	for _ in patches do
		n += 1
	end
	return { patches = n, flames = if look then look.stats.flames else 0, screens = if look then look.stats.area else 0 }
end

return OilView
]=] })
table.insert(NEW, { path = 'ServerScriptService.OilService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: burning oil on the server: takes the casks ships drop, tells every screen once, burns swimmers and tells the ships which hull stands in fire.
-- Dependencies: OilStore, OilField, OilConfig, Sea + SeaConfig (whirlpool, water height), ShipService (required late, only for the hulls).
-- Public: start(), spill(x, z, casks, shipId?, dirX?, dirZ?) -> id?, why; heat(x, z) -> 0..1; count(); clear(); events Touched(shipId, share, x, z) twice a second, Spilled(x, z, seconds).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local modules = ReplicatedStorage:WaitForChild("OilFire") :: any
local Config = require(modules:WaitForChild("OilConfig")) :: any
local OilField = require(modules:WaitForChild("OilField")) :: any
local OilStore = require(modules:WaitForChild("OilStore")) :: any
local HARM, NET = Config.Harm, Config.Net

local OilService = {}
local touched, spilled = Instance.new("BindableEvent"), Instance.new("BindableEvent")
OilService.Touched = touched.Event
OilService.Spilled = spilled.Event

local folder: Folder
local store: any
local Sea: any, whirls: { any } = nil, {}
local Ships: any = nil
local started = false

local function now(): number
	return workspace:GetServerTimeNow()
end

-- The whirlpool that carries oil which burst here; nil on open water.
local function whirlAt(x: number, z: number): any
	for _, w in whirls do
		if (x - w.x) ^ 2 + (z - w.z) ^ 2 < w.reach ^ 2 then
			return w
		end
	end
	return nil
end

-- One attribute per patch: the engine sends only what changed, and gives the whole list to whoever joins later.
local function changed(id: number, p: any)
	folder:SetAttribute(NET.Prefix .. id, if p then OilField.pack(p) else nil)
end

function OilService.spill(x: number, z: number, casks: number, shipId: number?, dirX: number?, dirZ: number?): (number?, string?)
	if not started then
		return nil, "not started"
	end
	local t = now()
	local id, why = store:spill(x, z, casks, shipId or 0, dirX or 0, dirZ or 0, t)
	if id then
		spilled:Fire(x, z, OilField.left(store.list[id], t))
	end
	return id, why
end

function OilService.heat(x: number, z: number): number
	return if started and store.count > 0 then store:heat(x, z, math.floor(now() / HARM.Tick) * HARM.Tick) else 0
end

function OilService.count(): number
	return if started then store.count else 0
end

function OilService.clear()
	if started then
		store:sweep(math.huge)
	end
end

local function burnSwimmers(t: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		local human = character and character:FindFirstChildOfClass("Humanoid")
		if not (root and human and human.Health > 0) then
			continue
		end
		local at = root.Position
		local heat = store:heat(at.X, at.Z, t)
		if heat <= 0 then
			continue
		end
		-- whoever stands on a deck is above the flames' feet; the hull takes the fire for him
		local y = if Sea then Sea.height(at.X, at.Z, now()) else at.Y
		if at.Y < y + HARM.Above and at.Y > y - HARM.Below then
			human:TakeDamage(HARM.Swimmer * HARM.Tick * heat)
		end
	end
end

local lengths: { [string]: number } = {}
local function hullLength(hull: string): number
	local long = lengths[hull]
	if not long then
		long = (require(ReplicatedStorage.Ships.ShipConfig) :: any).hull(hull).length
		lengths[hull] = long
	end
	return long
end

local points: { number } = {}
local function burnHulls(t: number)
	local seen: { [number]: boolean } = {}
	for _, p in store.list do
		local c = store:pools(p, t)
		for _, ship in Ships.near(c.x, c.z, c.far + HARM.HullReach) do
			if seen[ship.id] then
				continue
			end
			seen[ship.id] = true
			local x, _, z, yaw = Ships.pose(ship.id)
			if not x then
				continue
			end
			local half = hullLength(ship.hull) / 2
			local fx, fz = -math.sin(yaw), -math.cos(yaw)
			table.clear(points)
			for i = 1, HARM.Points do
				local along = (i - 1) / (HARM.Points - 1) * 2 - 1
				table.insert(points, x + fx * half * along)
				table.insert(points, z + fz * half * along)
			end
			local share, hx, hz = store:hull(points, t)
			if share > 0 then
				touched:Fire(ship.id, share, hx, hz)
			end
		end
	end
end

-- Runs only while something burns: the first cask starts it, the last one to go out ends it.
local running = false
local function watch()
	if running then
		return
	end
	running = true
	while store.count > 0 do
		local t = math.floor(now() / HARM.Tick) * HARM.Tick
		store:sweep(t)
		if store.count > 0 then
			burnSwimmers(t)
			if Ships then
				burnHulls(t)
			end
		end
		task.wait(HARM.Tick)
	end
	running = false
end

-- Late and safe: neither the sea nor the ships need to be there for the fire to work.
local function meet()
	local config = ReplicatedStorage:FindFirstChild("SeaConfig")
	if config then
		for _, w in (require(config) :: any).Whirls or {} do
			table.insert(whirls, w)
		end
	end
	local sea = ReplicatedStorage:FindFirstChild("Sea")
	Sea = sea and require(sea) :: any
	local ships = ServerScriptService:WaitForChild("ShipService", 30)
	if not ships then
		return
	end
	Ships = require(ships) :: any
	Ships.OilDropped:Connect(function(x: number, z: number, _depth: number, _seconds: number, shipId: number)
		local ship = Ships.get(shipId)
		local dx, dz = 0, 0
		if ship and math.abs(ship.state.u or 0) > HARM.Under then
			dx, dz = -math.sin(ship.state.yaw), -math.cos(ship.state.yaw)
		end
		OilService.spill(x, z, 1, shipId, dx, dz)
	end)
end

-- For the admin menu: a cask bursts in front of whoever asks, or all fires go out.
local function admin(player: Player, what: string): (boolean, string)
	if what == "clear" then
		OilService.clear()
		return true, "All burning oil is out"
	end
	local root = player.Character and player.Character.PrimaryPart
	if not root then
		return false, "No character"
	end
	local look = root.CFrame.LookVector
	local at = root.Position + Vector3.new(look.X, 0, look.Z) * HARM.Admin
	local id, why = OilService.spill(at.X, at.Z, 1, nil, look.X, look.Z)
	return id ~= nil, if id then "A cask of whale oil burns before you" else why or "refused"
end

function OilService.start()
	if started then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = NET.Folder
	store = OilStore.new(whirlAt, function(id, p)
		changed(id, p)
		if p then
			task.defer(watch)
		end
	end)
	started = true
	folder.Parent = ReplicatedStorage
	local hook = Instance.new("BindableFunction")
	hook.Name = "OilAdmin"
	hook.OnInvoke = admin
	hook.Parent = ServerStorage
	task.spawn(meet)
end

return OilService
]=] })
table.insert(NEW, { path = 'ServerScriptService.OilServer', class = 'Script', source = [=[
--!strict
-- Purpose: starts the burning oil on the server.  Dependencies: OilService.  Public: none.
require(game:GetService("ServerScriptService"):WaitForChild("OilService") :: any).start()
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.OilClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: starts the burning oil on this screen.  Dependencies: OilView.  Public: none.
require(game:GetService("ReplicatedStorage"):WaitForChild("OilFire"):WaitForChild("OilView") :: any).start()
]=] })
table.insert(PATCHES, { path = 'ReplicatedStorage.ElysiumTheme', hunks = { { [=[
-- Text drawn straight on the world with no plate (a nameplate, a sign, a
]=], [=[
-- [ElysiumOilFire] burning dwarf whale oil: strokes of oil and its burning edge (two tones each), the light it throws, and what the water takes of it
UI.OilFire = {
	oil = { hex("#FF4D0D"), hex("#E62908") },
	rim = { hex("#FF6218"), hex("#F2400F") },
	lamp = hex("#FF4A1C"),
	water = Color3.new(1, 0.13, 0.035),
}

-- Text drawn straight on the world with no plate (a nameplate, a sign, a
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
-- [ElysiumMagic] for testing healing: breaks every limb region of your character
]=], [=[
-- [ElysiumOilFire] a cask of burning whale oil before you, or all of it out
handlers.OilFire = function(player, what)
	local hook = ServerStorage:FindFirstChild("OilAdmin")
	if not hook then return { ok = false, msg = "Burning oil is not installed." } end
	local ok, msg = hook:Invoke(player, tostring(what))
	return { ok = ok, msg = msg }
end

-- [ElysiumMagic] for testing healing: breaks every limb region of your character
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
		row(tl, "Break my limbs", nil,]=], [=[
		-- [ElysiumOilFire]
		row(tl, "Burning whale oil", nil, "A CASK BURSTS ON THE WATER BEFORE YOU", {
			{ text = "Drop", variant = "primary", onClick = function() call("OilFire", "drop") end },
			{ text = "Put out", width = 90, onClick = function() call("OilFire", "clear") end },
		}, 29)
		row(tl, "Break my limbs", nil,]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("OilFireInstallBackup") or Instance.new("Folder")
backup.Name = "OilFireInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	if s:IsA("LuaSourceContainer") then s.Source = n.source end
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("OilFireInstallReport") or Instance.new("StringValue")
rv.Name = "OilFireInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[OilFireInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


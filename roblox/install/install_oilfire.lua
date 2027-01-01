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
	Spread = 5, From = 0.15, -- seconds until it lies full, share of it at the first moment
	Burn = 180, Fade = 40, MostBurn = 360, -- how long one cask burns, the last part in which it shrinks and sinks, and the most that refuelling can give
	Grow = 0.3, MostSize = 1.45, -- n casks in one patch make it n ^ Grow wide, never wider than MostSize
	Blots = 7, BlotAt = 0.62, Blot = 0.52, Main = 1.3, -- pools it consists of: one in the middle, the rest at this share of the radius, each this share wide; the middle one, and the first and last of a wake, are Main times as wide
	Edge = 0.18, -- share of a pool's radius over which the fire's strength rises from nothing
	Gone = 70, -- this near to a whirlpool's middle the throat has swallowed a pool
	Flare = 1.6, FlareFor = 2.8, -- the first seconds after the oil has caught: flames this much taller
}

-- The sheet of oil itself, the same for the eye and for the harm: a dark film first, then the fire runs over it from the cask outwards, tears it into islands, and it goes out from its edges.
Config.Sheet = {
	Full = 2.05, Long = 1.45, -- how far the film reaches, in the patch's radius; how much farther along the ship's course
	Bay = { 150, 46 }, Bays = 0.46, Tongue = { 74, 13 }, Tongues = 0.34, -- its ragged edge, drawn out along her course: length and breadth of the bays and tongues in studs, and how deep they cut, as shares of its reach
	Edge = 0.08, Safe = 0.1, -- share of its reach over which the harm rises from the edge; so near to an edge the fire is seen but does not hurt yet
	Heart = 0.34, HeartEdge = 0.22, Thin = 0.35, -- the tall fire stands inside this share of the reach; outside it the film burns low, and hurts by this share
	Ignite = 1.4, Front = 125, FrontWide = 24, FrontRagged = 60, -- seconds until the cask's fire takes the oil; studs a second the front runs; studs over which the fire rises behind it; how uneven it runs, in studs
	Grow = 2.4, Low = 0.3, LightGrow = 0.9, -- seconds a flame needs to stand up after the front has passed, its size at the front; seconds in which its light sweeps up
	TearFrom = 3, TearFor = 26, Tear = { 92, 24 }, TearFirst = 0.35, Tears = 1, TearWide = 4.5, -- it tears open: from when, how long that takes, how long and broad the pieces are, how far it is torn from the start and in the end, how thin the gaps are (more is thinner)
	Reach = 2.6, -- nothing of it lies farther from the middle than this share of the pools' own reach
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
	Each = { 2, 4, 7, 11 }, AheadFrom = 40, AheadWide = 1.4, AheadDeep = 0.55, AheadOff = 0.4, -- flames one fire gets before the next has its turn; what counts as in view: studs past the picture's edge, share of its width, depth as a share of the flame's width, how free of ships
	Pillars = { 8, 10, 12, 12 }, -- patches that get their pillar; the rest are flares
	Flares = 24, -- glows seen from afar
	Marks = { 90, 270, 400, 520 }, -- streaks of burning oil on the water: solid shapes in one mesh, no see-through layer
	Opens = { 4, 6, 10, 14 }, -- streaks for which the sea is asked in one frame
	Lamps = { 1, 1, 2, 3 },
	Area = { 0.55, 0.85, 1.3, 1.7 }, -- all flames and glows together, in full screens; the limits are 0.7, 1, 1.5 and 2, the rest is room for a fast turn of the camera
	Pillared = 0.8, OnePillar = 0.24, OneWall = 0.11, Halos = 0.3, Ease = 0.35, -- share of it the pillars may take together, most of it for a single flame, share for all glows together: one close to the eye is drawn smaller; seconds in which the common size follows
	FlameIn = 800, FlameOut = 950, -- a patch gets full flames inside the first, loses them outside the second
	FarRead = 600, FarTurn = 4, -- farther off than this a patch is worked out anew only every so many frames and drifts in between
	MarkReach = 2600, MarkPatches = 10,
	Rank = 0.25, Fade = 0.45, -- seconds between two choices of what is shown, seconds a flame needs to come or go
	EyeNear = 0.25, EyeFull = 0.75, EyeLeast = 60, -- a flame less deep in the picture than this share of its width would fill the screen and is not drawn, from the second share on it is whole; reckoned with this width at least
	Bob = { 1, 4 }, -- every how many frames a flame near by and one far off takes its height from the water
	NearBob = 500,
	Sheets = { 3, 3, 4, 5 }, Spokes = { 22, 32, 46, 60 }, Rings = { 5, 7, 9, 12 }, SheetTurn = 0.25, SheetNear = 200, SheetOpen = 1500, SheetGreat = 5000, SheetReach = 1100, -- patches near the eye whose film of oil is drawn, corners round it and from the middle out; seconds between two sums of one sheet, spread evenly over the frames, between them it glides; farther off than this the pause grows to twice as long; farther than this from the shore the whole sheet shares what the sea knows of the place (Great: on a coast where the great wave comes in); how far off it is still drawn
	SheetLift = 0.22, SheetRise = 0.0012, SheetSunk = 1.6, SheetFire = 0.16, SheetBright = 0.05, SheetInner = 0.9, SheetMend = { 1, 0.9, 0.8, 0.7 }, SheetRim = 0.045, SheetJag = 0.45, SheetTile = 105, -- studs over the water, more by this share of the distance; where the oil has torn it dives this deep and the sea closes over it; how far in from its torn edge the drawn fire is whole, so that it dies into black oil and not on a straight line; Bright: so far in it already shines in full, so that all that hurts is seen; Inner: where the last ring of corners but one stands, as a share of the film's reach; Mend: how far the torn places are closed for the eye, because between the corners of a coarse net a narrow tear would put out fire that hurts; Rim: this much of the thinnest oil is burnt away once the fire has passed; Jag: how far a corner may stand from its even place, as a share of the way to the next, so that no edge is straight; studs one picture covers
	Licks = { 16, 44, 100, 180 }, LickLife = { 0.6, 1.1 }, LickSize = { 12, 34 }, LickHeat = 0.25, LickTries = 5, LickWays = 4, LickRoom = 16, LickSquash = 0.5, -- low flames alive on all the films together (particles), seconds each lives, half its picture's size in studs, how hot the film must be under it, corners tried for one, emitters they take turns on, studs a hull keeps free of them, how much wider or narrower than its picture one may be
	Lantern = 85, -- how far a ship's own lantern shows the dark oil beside her
	Embers = { 1, 2, 3, 4 }, EmberRate = { 8, 12, 14, 20 }, EmberLife = { 1.6, 3.6 }, EmberUp = 34, EmberWind = 26, EmberReach = 700, -- fires that throw sparks, sparks a second each, seconds they live, studs a second up and with the wind
	Tall = 1.5, Line = 1.12, LineTall = { 2.0, 3.7 }, Steep = 0.72, Great = 3, Wall = 3.3, Small = 1.7, LowTall = 0.17, Foot = 0.06, TiltMost = 0.6, Sink = 0.55, Sunk = 0.3, HullRoom = 0.45, HideReach = 900, HideLow = 0.3, HideSoft = 0.12, Toward = 0.3, TowardMost = 60, TowardShare = 0.4, -- Tall: a flame near by against its picture; Line and LineTall: the long wall over a whole patch, over its seen length and the radius; Steep: a flame is never taller than this share of its width; Great: seats that hold a big flame; Wall, Small: widths of a big one in the heart and a low one on the thin film as shares of the patch's radius, LowTall: height of a low one as a share of its width; Tilt: steepest foot; Sink: seconds in which a flame sinks into its patch, Sunk: its size then; Hull and Hide: room round a hull, how far ships are kept in sight, how low a flame before one gets, how softly; how deep a flame stands in the water; how far it is moved to the eye, as a share of its width, at most so many studs and such a share of the way, so that no wave cuts its foot
	Glow = 5.5, GlowMin = 0.05, GlowClear = 0.62, GlowOut = 0.45, -- the flare: width as a share of the radius, least width as a share of the distance, its transparency by night, and how it thins close by
	-- what the sea paints into its own corners: how strongly a fire shines on the water, how far, how much of it comes from the slope that faces it; how much of it the dark water and the white foam take; Burn, BurnFoam = the glow of water with burning oil on it, BurnPath = the broken path of light from the nearest PathFires fires to the eye, half as strong after PathFade studs; Dark = share of it left beside the camera, all of it between BurnFrom and BurnTo studs, HullFree = studs round a hull that has pushed the oil aside; Swap = studs over which the farthest of them fades for the next; Path = the broken path of light from the nearest PathFires fires to the eye, half as strong after PathFade studs; Dark = share of it left beside the camera, growing to all of it between DarkFrom and DarkTo studs, so that the water round your own ship stays black
	Shine = { Fires = { 5, 7, 9, 12 }, Swap = 150, Power = 1.5, Wide = 1.1, Reach = 1500, Slope = 0.55, Full = 0.75, Water = 1.5, Path = 0.75, PathFires = 3, PathFade = 700, Foam = 2.6, Burn = 0.8, BurnFoam = 1.6, BurnDark = 0.55, BurnFrom = 60, BurnTo = 340, HullFree = 30, Dark = 0.24, DarkFrom = 120, DarkTo = 1000 },
	LampRange = 120, LampUp = 40, LampPower = 24, LampEye = 35, LampReach = 520, -- engine's longest light; LampEye: studs it stands nearer to the eye than the fire, so that the side of a hull you see is lit
	FillAt = 60, FillEye = 0.4, FillUp = 40, FillPower = 34, -- the lamp that stands between what the camera looks at (your ship) and the nearest fires, so that hull and sails are lit from the right side however far the fire; FillEye = how much of its way goes to the eye instead, so that the sides you see are the lit ones
	Flicker = 0.10, FlickerRate = 2.1,
	Mark = { -- the burning oil itself: solid slivers with black water between them
		Each = 14, Slots = 32, Hot = 0.12, Oil = 0.28, -- streaks one patch gets, room for them in a key, share of the pale ones, of the red ones; the rest are glints of its light on the black water
		HotOut = 0.5, OilOut = 0.98, -- how far from a pool's middle they lie, in its radius
		GlintFrom = 110, GlintTo = 800, GlintSide = 1.15, GlintLife = { 1.2, 2.6 }, GlintLeast = 0.03, GlintFull = 0.1, -- a glint opens somewhere before the eye, between these distances and this share of the picture's width; seconds it lasts; light the water must get there, light at which it is whole
		OilLong = { 16, 62 }, OilWide = 0.075, GlintLong = { 5, 24 }, GlintWide = 0.06, Most = 0.15, PathWide = 1.5, PathElse = 0.05, PathShare = 0.85, PathNear = 0.6, Wide = 0.0045, Slim = 0.22, Twin = 2.6, Bend = 1.7, EdgeFrom = 0.94, EdgeTo = 1.2, EdgeStep = 0.02, -- half length in studs, half width as a share of it; never longer than Most of the distance to the eye, PathWide: width of the path of light before a fire in its radius, PathElse: glints outside of it, PathShare: share of them that are looked for in it, PathNear: how wide it still is at the eye, so that they do not bunch there; never thinner than Wide of it, and Slim of that when it points at the eye; every streak is a pair, Twin of its widths apart, bent aside by Bend of its widths; EdgeFrom, EdgeTo: the red ones are threads torn off the film's edge and lie between these shares of its reach; EdgeStep: the reach is asked again when the patch has grown by this share
		Lift = 0.4, Layers = 12, Apart = 0.07, Rise = 0.004, -- studs over the water, heights they are spread over so that none fight for one place, and more by this share of the distance, because the drawn sea is coarser far off
		EyeNear = 45, HullFree = 6, GapMost = 1.2, Past = 1.25, -- gone this near to the eye, whole at twice that; studs a hull keeps free; seconds at most between two questions to the sea, how far one answer may be drawn on
	},
}

-- The pictures: columns and rows, width and height of one frame in pixels, frames, frames a second, height over width on the water. soft = from this quality on one picture melts into the next (two layers); image2, image3 = the frames that follow on the first sheet's; film = the burning oil on the water, a tile. image 0 = not uploaded yet, a plain glow stands in.
Config.Sheets = {
	great = { image = 0, image2 = 0, image3 = 0, cols = 2, rows = 4, w = 512, h = 256, frames = 24, rate = 9, tall = 0.5, soft = 2 },
	film = { image = 0 },
	lick = { image = 0, image2 = 0, up = 0.80, pull = 8 }, -- sixteen moments of a low flame, 4 x 4, played by the particles themselves; image2: the same with other flames, the emitters take them in turn; up: how far their middle stands over the water, in half their size; pull: studs nearer to the eye, so that no wave cuts their feet
	glow = { image = 0 },
}

return Config
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.OilFire.OilField', class = 'ModuleScript', source = [=[
--!strict
--!native
-- Purpose: where burning oil lies and how hard it burns, worked out from time alone, the same on the server and on every screen.
-- Dependencies: OilConfig; the whirlpool's numbers are passed in (SeaConfig.Whirls), so the sums run anywhere.
-- Public: carry(whirl, x, z, seconds) -> x, z, r; back(whirl, x, z, seconds) -> x, z; left(p, t), size(p, t), strength(p, t), lit(p, t); pools(p, t, whirl?, out) -> count; oil(p, along, aside, t, size) -> film; fire(p, along, aside, t) -> 0..1, seconds; heart(p, along, aside, size) -> 0..1; reach(p, way x, way z, t, size) -> studs; heat(p, x, z, t, whirl?); feed(p, casks, t); pack(p), read(id, text).

local Config = require(script and script.Parent:WaitForChild("OilConfig") or "./OilConfig") :: any
local P, F = Config.Patch, Config.Sheet
local noise, abs = math.noise, math.abs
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

-- The same way for one short step, a few multiplications: true enough for some frames, then ask carry() again.
function OilField.drift(w: Whirl, x: number, z: number, dt: number): (number, number)
	local dx, dz = x - w.x, z - w.z
	local r2 = max(dx * dx + dz * dz, 1)
	local r = sqrt(r2)
	local share = clamp((w.reach - r) / w.fade, 0, 1) * dt / r2
	local sink, turn = w.pull * w.brim * share, w.stream * share
	return x - dx * sink - dz * turn, z - dz * sink + dx * turn
end

-- The way back: where the thing that lies here now was so many seconds ago.
function OilField.back(w: Whirl, x: number, z: number, seconds: number): (number, number)
	local dx, dz = x - w.x, z - w.z
	local r = sqrt(dx * dx + dz * dz)
	if r >= w.reach - 0.01 or seconds <= 0 then
		return x, z
	end
	r = max(r, 1)
	local sink, inner, r0 = w.pull * w.brim, w.reach - w.fade, r
	if r < inner then
		local need = (inner * inner - r * r) / (2 * sink)
		r0 = if seconds < need then sqrt(r * r + 2 * sink * seconds) else inner
		seconds -= need
	end
	if seconds > 0 and r0 >= inner then
		local goal = belt(r0, w.reach) + sink / w.fade * seconds
		local lo, hi = r0, w.reach
		for _ = 1, 26 do
			local mid = (lo + hi) / 2
			if belt(mid, w.reach) < goal then
				lo = mid
			else
				hi = mid
			end
		end
		r0 = (lo + hi) / 2
	end
	local a = atan2(dz, dx) - w.stream / sink * log(r0 / r)
	return w.x + cos(a) * r0, w.z + sin(a) * r0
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
	local k = (t - max(p.fed, p.born + F.Ignite)) / P.FlareFor
	return if k < 0 or k > 1 then 1 else 1 + (P.Flare - 1) * sin(math.pi * sqrt(k))
end

-- 0 to 1: how far the whole patch has caught.
function OilField.lit(p: Patch, t: number): number
	return smooth((t - p.born - F.Ignite) / F.LightGrow)
end

local function along(p: Patch): number
	return if p.hx ~= 0 or p.hz ~= 0 then F.Long else 1
end

local function ragged(p: Patch, u: number, v: number): number
	local s = p.id * 7.31 % 97
	return noise(u / F.Bay[1], v / F.Bay[2], s) * F.Bays + noise(u / F.Tongue[1], v / F.Tongue[2], s + 11.7) * F.Tongues
end

-- The film of oil at a place of the patch as it lay when the cask burst (along her course, aside of it): above 0 there is oil, below 0 open water; 0.1 is a tenth of its reach from the edge. Second: the same before it tore open.
function OilField.oil(p: Patch, u: number, v: number, t: number, size: number): (number, number)
	local far = sqrt((u / along(p)) ^ 2 + v * v) / (P.Radius * F.Full * max(size, 0.01))
	local film = 1 - far + ragged(p, u, v)
	local whole = film
	local tear = F.TearFirst + (F.Tears - F.TearFirst) * smooth((t - p.born - F.TearFrom) / F.TearFor)
	if tear > 0 and film > 0 then
		film -= tear * max(1 - abs(noise(u / F.Tear[1], v / F.Tear[2], p.id * 3.17 % 89 + 40.5)) * F.TearWide, 0)
	end
	return film, whole
end

-- How far the oil reaches from the middle on this way (one long, in the patch's own measure).
function OilField.reach(p: Patch, wu: number, wv: number, size: number): number
	local whole = P.Radius * F.Full * size / sqrt((wu / along(p)) ^ 2 + wv * wv)
	local e = whole
	for _ = 1, 5 do
		e = (e + whole * max(1 + ragged(p, wu * e, wv * e), 0.1)) / 2
	end
	return e
end

-- 0 to 1: is this the heart, where the tall fire stands, or the thin film round it that only burns low?
function OilField.heart(p: Patch, u: number, v: number, size: number): number
	local far = sqrt((u / along(p)) ^ 2 + v * v) / (P.Radius * F.Full * max(size, 0.01))
	return 1 - smooth((far - F.Heart) / F.HeartEdge)
end

-- The fire on it: 0 before the front has come, 1 behind it; and how many seconds ago the front passed (less than 0: it is still to come).
function OilField.fire(p: Patch, u: number, v: number, t: number): (number, number)
	local lead = (t - p.born - F.Ignite) * F.Front - sqrt(u * u + v * v) - noise(u / F.Bay[1], v / F.Bay[2], p.id * 5.9 % 83 + 20.5) * F.FrontRagged
	return smooth(lead / F.FrontWide), lead / F.Front
end

-- The pools of a patch, four numbers each: x, z, radius, strength. A pool the throat has swallowed is left out. Returns how many.
function OilField.pools(p: Patch, t: number, whirl: Whirl?, out: { number }): number
	local size, strong = OilField.size(p, t), OilField.strength(p, t)
	if strong <= 0 or t < p.born then
		return 0
	end
	local radius, lit = P.Radius * size, OilField.lit(p, t)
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
		if own > 0.01 then -- not yet caught is not gone: it stays in the list with no heat
			own *= lit
			out[n * 4 + 1], out[n * 4 + 2], out[n * 4 + 3], out[n * 4 + 4] = x, z, radius * P.Blot * (if i == 0 or (moving and i % 3 == 1) then P.Main else 1), own
			n += 1
		end
	end
	return n
end

-- How hard the oil burns at a place of the sea: the very film that is drawn, seen from the other side. It spares the last stretch to every edge: nobody is hurt by water that looks black.
function OilField.heat(p: Patch, x: number, z: number, t: number, whirl: Whirl?): number
	local strong = OilField.strength(p, t)
	if strong <= 0 or t < p.born + F.Ignite then
		return 0
	end
	if whirl then
		strong *= smooth((sqrt((x - whirl.x) ^ 2 + (z - whirl.z) ^ 2) - P.Gone) / P.Gone)
		x, z = OilField.back(whirl, x, z, t - p.born)
	end
	local dx, dz = x - p.x, z - p.z
	local moving = p.hx ~= 0 or p.hz ~= 0
	local hx, hz = if moving then p.hx else 1, p.hz
	local u, v = dx * hx + dz * hz, dz * hx - dx * hz
	local size = OilField.size(p, t)
	local film = OilField.oil(p, u, v, t, size) - F.Safe
	return if film > 0 then smooth(film / F.Edge) * OilField.fire(p, u, v, t) * strong * (F.Thin + (1 - F.Thin) * OilField.heart(p, u, v, size)) else 0
end

-- More oil into a burning patch: its place and drift stay, it burns longer and grows from the size it has. Oil is never lost below MostBurn.
function OilField.feed(p: Patch, casks: number, t: number)
	local size = OilField.size(p, t)
	local left = min(max(OilField.left(p, t), 0) + P.Burn * casks, P.MostBurn)
	p.was, p.left0, p.fed = size, left, t
	p.goal = clamp((left / P.Burn) ^ P.Grow, max(size, 1), P.MostSize)
end

function OilField.new(id: number, owner: number, x: number, z: number, hx: number, hz: number, casks: number, t: number, water: number?): Patch
	return {
		water = water or 1, id = id, owner = owner, x = x, z = z, born = t, hx = hx, hz = hz,
		fed = t, left0 = min(P.Burn * casks, P.MostBurn), was = P.From, goal = clamp(casks ^ P.Grow, 1, P.MostSize),
	}
end

-- One short text per patch goes to the screens, once when it bursts and once whenever it is fed.
function OilField.pack(p: Patch): string
	return string.format("%d,%.1f,%.1f,%.2f,%.2f,%.2f,%.2f,%.1f,%.2f,%.2f,%d", p.owner, p.x, p.z, p.born, p.hx, p.hz, p.fed - p.born, p.left0, p.was, p.goal, p.water)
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
	if #v ~= 11 then
		return nil
	end
	return { id = id, owner = v[1], x = v[2], z = v[3], born = v[4], hx = v[5], hz = v[6], fed = v[4] + v[7], left0 = v[8], was = v[9], goal = v[10], water = v[11] }
end

return OilField
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.OilFire.OilStore', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the server's list of burning patches: takes a spill, feeds, merges, keeps every limit, forgets what has burnt out. No engine calls, so it is tested offline.
-- Dependencies: OilConfig, OilField.
-- Public: new(whirlAt, changed) -> store; store:spill(x, z, casks, owner, hx, hz, t, water?) -> id?, why; store:heat(x, z, t, water?), store:hull(points, t, water?) -> share, x, z; store:sweep(t), store.list, store.count.

local Config = require(script and script.Parent:WaitForChild("OilConfig") or "./OilConfig") :: any
local OilField = require(script and script.Parent:WaitForChild("OilField") or "./OilField") :: any
local LIMITS, PATCH = Config.Limits, Config.Patch

type Patch = any
type WhirlAt = (x: number, z: number, water: number) -> any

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
	return self.whirlAt(p.x, p.z, p.water)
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
		c.x, c.z, c.far = x, z, far * Config.Sheet.Reach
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
			if p.water ~= some[j].water then
				continue
			end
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

function OilStore.spill(self: any, x: number, z: number, casks: number, owner: number, hx: number, hz: number, t: number, water: number?): (number?, string?)
	local on = water or 1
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
		if p.water == on and (c.x - x) ^ 2 + (c.z - z) ^ 2 < LIMITS.Merge ^ 2 then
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
		if p.water == on and (c.x - x) ^ 2 + (c.z - z) ^ 2 < LIMITS.NearReach ^ 2 then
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
			return p.water == on and (c.x - x) ^ 2 + (c.z - z) ^ 2 < LIMITS.NearReach ^ 2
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
	local p = OilField.new(self.nextId, owner, x, z, hx, hz, casks, t, on)
	self.list[p.id] = p
	self.count += 1
	self.changed(p.id, p)
	return p.id
end

-- 0 to 1: how hard it burns at a place.
function OilStore.heat(self: any, x: number, z: number, t: number, water: number?): number
	local most, on = 0, water or 1
	for _, p in self.list do
		if p.water ~= on then
			continue
		end
		local c = self:pools(p, t)
		if (c.x - x) ^ 2 + (c.z - z) ^ 2 < c.far * c.far then
			most = math.max(most, OilField.heat(p, x, z, t, self:whirl(p)))
		end
	end
	return most
end

-- How much of a hull stands in fire: points = x1, z1, x2, z2, ... Returns the mean heat and the place where it burns most.
function OilStore.hull(self: any, points: { number }, t: number, water: number?): (number, number, number)
	local sum, most, mx, mz = 0, 0, points[1], points[2]
	for i = 1, #points, 2 do
		local h = self:heat(points[i], points[i + 1], t, water)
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
-- Public: new(level) -> look; look:step(dt, now, patches, view, height, whirlAt); then look.cards, look.flares, look.marks, look.lamps, look.embers, look.shine; look.stats; shineAt(shine, x, y, z, nx, ny, nz, eyeX?, eyeY?, eyeZ?) -> 0..1, 0..1, the fires' light on a place of the water, and their mirrored path to the eye; ahead(view, x, z, wide) -> may be seen.

local Config = require(script and script.Parent:WaitForChild("OilConfig") or "./OilConfig") :: any
local OilField = require(script and script.Parent:WaitForChild("OilField") or "./OilField") :: any
local LOOK, PATCH, MARK, SHEETS, FILM = Config.Look, Config.Patch, Config.Look.Mark, Config.Sheets, Config.Sheet
-- math.noise repeats every 256 and rounds large numbers off, so the server clock is always folded to 256 before it goes in.
local sqrt, min, max, clamp, sin, cos, floor, noise, abs = math.sqrt, math.min, math.max, math.clamp, math.sin, math.cos, math.floor, math.noise, math.abs
local TAU = 2 * math.pi
local SEATS = 40 -- numbers kept apart for the flames of one patch

-- x, y, z = the eye; fx, fy, fz = what the camera looks at; lx, lz = the level way it looks, one long; tan = tangent of half the field of view, wide = width over height of the screen.
export type View = { x: number, y: number, z: number, fx: number, fy: number, fz: number, lx: number, lz: number, ly: number, lh: number, tan: number, wide: number, hulls: { number }? }
-- One standing flame: its foot in the water at x, y, z; w, h in studs; clear 0..1 how much of it is there; frame counted from 0, mix = how far the next one has come (0 where they do not melt).
export type Card = { key: number, want: boolean, on: number, x: number, y: number, z: number, w: number, h: number, clear: number, frame: number, mix: number, flip: boolean, pillar: boolean, dist: number, pull: number, turn: number, tilt: number, slope: number, sunk: number, cx: number, cy: number, cz: number }
export type Flare = { key: number, on: number, want: boolean, x: number, y: number, z: number, w: number, clear: number, pull: number }
-- A streak on the water: middle, half its length as a vector, half its thickness as a vector; skew = how crooked it is; y0, y1 and r0, r1 = height and rise of its end when last asked of the sea and a gap later.
export type Mark = { key: number, want: boolean, on: number, kind: number, skew: number, lift: number, x: number, z: number, y0: number, y1: number, r0: number, r1: number, last: number, gap: number, y: number, ax: number, ay: number, az: number, bx: number, bz: number, open: number, born: number, life: number, light: number, of: number, size: number, reach: number, px: number, pz: number, lit: number, long: number }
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
		cards[i] = { key = 0, want = false, on = 0, x = 0, y = 0, z = 0, w = 0, h = 0, clear = 0, frame = 0, mix = 0, flip = false, pillar = false, dist = 0, pull = 0, turn = i, tilt = 0, slope = 0, sunk = 0, cx = 0, cy = 0, cz = 0 }
	end
	for i = 1, LOOK.Flares do
		flares[i] = { key = 0, on = 0, want = false, x = 0, y = 0, z = 0, w = 0, clear = 0, pull = 0 }
	end
	local oil = {}
	for i = 1, LOOK.Marks[n] do
		-- the kinds are strewn through the list, so that every patch gets some of each
		local k = (i * 0.618034) % 1
		marks[i] = {
			key = 0, want = false, on = 0, kind = if k < MARK.Hot then 1 elseif k < MARK.Hot + MARK.Oil then 2 else 3, skew = 0.15 + 0.4 * rnd(i, 1), lift = MARK.Lift + i % MARK.Layers * MARK.Apart,
			x = 0, z = 0, y0 = 0, y1 = 0, r0 = 0, r1 = 0, last = -1, gap = 1, y = 0, ax = 0, ay = 0, az = 0, bx = 0, bz = 0, open = 0, born = -1e9, life = 0, light = 0, of = 0, size = 1, reach = 1, px = 0, pz = 0, lit = 0, long = 0,
		}
		if marks[i].kind ~= 3 then
			table.insert(oil, marks[i])
		end
	end
	for i = 1, LOOK.Lamps[n] do
		lamps[i] = { key = 0, on = 0, want = false, x = 0, y = 0, z = 0, power = 0 }
	end
	return setmetatable({
		n = n, cards = cards, flares = flares, marks = marks, oil = oil, lamps = lamps, embers = {} :: { any }, due = 0, fit = 1, fitBig = 1, fitGlow = 1, tick = 0, turn = 0, seed = 0,
		shine = table.create(LOOK.Shine.Fires[n] * 5, 0) :: { number }, fires = LOOK.Shine.Fires[n], rows = {} :: { any }, burns = {} :: { any }, byId = {} :: { [number]: any }, stats = { flames = 0, area = 0 },
	}, OilLook)
end

-- What is known of one patch for this screen: its pools, its middle, its distance.
local function read(self: any, p: any, now: number, view: View, whirlAt: any): any
	local row = self.byId[p.id]
	if not row then
		row = { pools = {}, n = 0, x = 0, z = 0, near = false, id = p.id, dist = 0, far = 0, now = now }
		self.byId[p.id] = row
	end
	row.patch, row.seen = p, now
	row.whirl = whirlAt(p.x, p.z)
	local pools = row.pools
	if row.dist > LOOK.FarRead and row.n > 0 and (self.tick + p.id) % LOOK.FarTurn ~= 0 and now - row.now < 0.1 then
		-- far off its pools only drift for some frames, in turn with the others
		if row.whirl then
			for i = 1, row.n * 4, 4 do
				pools[i], pools[i + 1] = OilField.drift(row.whirl, pools[i], pools[i + 1], now - row.now)
			end
		end
	else
		row.n = OilField.pools(p, now, row.whirl, pools)
	end
	row.now, row.size, row.strong, row.flare = now, OilField.size(p, now), OilField.strength(p, now) * OilField.lit(p, now), OilField.flare(p, now)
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

-- Where the flame of one seat stands, how wide it is and how hard it burns. It stands on the film of oil: it runs outward with the fire's front, low at first, grows up behind it, and dies where the oil tears or ends.
local function place(row: any, s: number): (number, number, number, number)
	local p, now = row.patch, row.now
	local size, moving = OilField.size(p, now), p.hx ~= 0 or p.hz ~= 0
	local a = (s * 0.618034 + p.id * 0.27) * TAU
	local big = s <= LOOK.Great
	local under = if big then 1 else row.film or 0
	if under <= 0 then
		return 0, 0, 0, 0 -- no low flame on black water: they stand only where the burning film under them is drawn
	end
	-- the big ones close together in the heart, the low ones strewn over the thin film
	local share = if big then 0.13 + 0.07 * rnd(p.id, s + 40) else 0.32 + 0.6 * sqrt(rnd(p.id, s + 40))
	local wu, wv = cos(a) * (if moving then FILM.Long else 1), sin(a)
	local home = PATCH.Radius * FILM.Full * share
	local u, v = wu * home, wv * home
	-- the front has not come this far yet: the flame walks with it
	local far = sqrt(u * u + v * v)
	local run = max((now - p.born - FILM.Ignite) * FILM.Front - FILM.FrontWide, 0)
	local at = min(run / far, size / max(p.goal, 1), 1)
	u, v = u * at, v * at
	local film = OilField.oil(p, u, v, now, size)
	local k = under * OilField.strength(p, now) * smooth((film + 0.02) / 0.1) * smooth((now - p.born - FILM.Ignite) * 2)
	local hx, hz = if moving then p.hx else 1, p.hz
	local x, z = p.x + hx * u - hz * v, p.z + hz * u + hx * v
	if row.whirl then
		x, z = OilField.carry(row.whirl, x, z, now - p.born)
	end
	local grown = FILM.Low + (1 - FILM.Low) * smooth((run - far) / FILM.Front / FILM.Grow + 0.15)
	return x, z, PATCH.Radius * (if big then LOOK.Wall else LOOK.Small) * (0.75 + 0.5 * rnd(row.id, s + 20)) * grown, k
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

OilLook.ahead = ahead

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
	-- long walls first for the fires that can be seen, then for those behind the eye
	local walls = LOOK.Pillars[n]
	for pass = 1, 2 do
		for _, row in rows do
			if walls > 0 and not seats[row.id * SEATS] and (pass == 2 or ahead(view, row.x, row.z, 0)) then
				walls -= 1
				seats[row.id * SEATS] = { row = row, seat = 0 }
			end
		end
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
						local x, z, w, k = place(row, s)
						if w > 0 and k > 0.05 and (pass == 2 or ahead(view, x, z, w)) then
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
	local left, laid = floor(#self.oil / MARK.Each), {}
	for _, row in rows do
		if left == 0 or row.dist > LOOK.MarkReach then
			break
		end
		if ahead(view, row.x, row.z, 0) or row.dist < PATCH.Radius * 2 then
			left -= 1
			for s = 1, MARK.Each do
				laid[row.id * MARK.Slots + s] = row
			end
		end
	end
	seat(self.oil, laid, function(m)
		if m.on == 0 then
			m.last = -1
		end
	end)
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
			-- its foot lies along the slope of the water: no wave may cut it off in a straight line
			local e = max(dist, 1)
			local ox, oz = -dz / e * w * 0.35, dx / e * w * 0.35
			local ya, yb = height(x - ox, z - oz), height(x + ox, z + oz)
			c.y, c.slope = (ya + yb) / 2, clamp((yb - ya) / (w * 0.7), -LOOK.TiltMost, LOOK.TiltMost)
		end
		local sheet = SHEETS.great
		-- flames breathe a little; never fast, never by much
		local breath = 1 + 0.12 * noise(now * 0.7 % 256, id * 3.7 + s, 0.5)
		local tall = if c.pillar
			then PATCH.Radius * row.size * (LOOK.LineTall[1] + (LOOK.LineTall[2] - LOOK.LineTall[1]) * rnd(id, 80)) * row.flare * breath
			elseif s <= LOOK.Great then sheet.tall * w * LOOK.Tall * row.flare * breath * (0.75 + 0.5 * rnd(id, s + 80))
			else w * LOOK.LowTall * breath * (0.7 + 0.6 * rnd(id, s + 80))
		tall = min(tall, w * LOOK.Steep) -- drawn narrower than that it would be a pillar with straight sides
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
		local at = now * sheet.rate * (0.92 + 0.16 * rnd(id, s + 5)) + rnd(id, s + 6) * sheet.frames
		c.frame = floor(at) % sheet.frames
		c.mix = if sheet.soft and self.n > sheet.soft then at % 1 else 0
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

-- Asked by the sea hundreds of times a frame, so everything that is the same for every corner is worked out once, here.
local S = LOOK.Shine
local PATHS = S.PathFires * 5
local REACH, WIDE, DIFFUSE, FACING, FULL = 1 / (S.Reach * S.Reach), S.Wide * S.Wide, S.Power * (1 - S.Slope), S.Power * S.Slope * 3, S.Full
-- The second number, when the eye is given: the broken path of light from the nearest fires to the eye, where the water tilts just so that it mirrors them.
function OilLook.shineAt(list: { number }, x: number, y: number, z: number, nx: number, ny: number, nz: number, ex: number?, ey: number?, ez: number?): (number, number)
	local sum, path = 0, 0
	local vx, vy, vz = 0, 0, 0
	if ex and ey and ez then
		vx, vy, vz = ex - x, ey - y, ez - z
		local e = sqrt(vx * vx + vy * vy + vz * vz) + 1
		vx, vy, vz = vx / e, vy / e, vz / e
	end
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
			if ex and i <= PATHS then
				local d = sqrt(d2) + 1
				local hx, hy, hz = dx / d + vx, dy / d + vy, dz / d + vz
				local m = (nx * hx + ny * hy + nz * hz) / sqrt(hx * hx + hy * hy + hz * hz + 0.0001)
				if m > 0.6 then
					m *= m
					m *= m
					m *= m
					m *= m
					path += power * m * m * S.PathFade / (S.PathFade + d)
				end
			end
		end
	end
	return sum / (1 + FULL * sum), path / (1 + FULL * path)
end

-- 0 to 1: how much of a streak so close to the eye, or to a hull, shows.
local function open(view: View, x: number, z: number, e: number, half: number): number
	local k, hulls = smooth((e - MARK.EyeNear) / MARK.EyeNear), view.hulls
	if hulls and k > 0 then
		for h = 1, #hulls, 6 do
			local hx, hz, fx, fz = x - hulls[h], z - hulls[h + 1], hulls[h + 2], hulls[h + 3]
			k *= smooth((max(abs(hx * fx + hz * fz) - hulls[h + 4], abs(hx * fz - hz * fx) - hulls[h + 5]) - MARK.HullFree) / half)
		end
	end
	return k
end

-- Lays a streak at x, z along the stream, or along ax, az where there is none.
local function lie(m: Mark, view: View, x: number, z: number, w: any, ax: number, az: number, long: number, thick: number)
	if w then
		ax, az = -(z - w.z), x - w.x
	elseif ax == 0 and az == 0 then
		ax = 1
	end
	local dx, dz = x - view.x, z - view.z
	local e = sqrt(dx * dx + dz * dz)
	local half = min(long, e * MARK.Most)
	local l = max(sqrt(ax * ax + az * az), 1e-3)
	-- one that points at the eye looks short: it must be thin too, or it reads as a lozenge
	local across = abs(ax * dz - az * dx) / (l * max(e, 1))
	local wide = max(half * thick, e * MARK.Wide) * (MARK.Slim + (1 - MARK.Slim) * across) / half
	m.x, m.z, m.ax, m.az = x, z, ax / l * half, az / l * half
	m.bx, m.bz = -m.az * wide, m.ax * wide
	m.open = open(view, x, z, e, half)
	m.y = e * MARK.Rise + m.lift
end

-- Burning oil: it belongs to its patch and goes with it. False when there is nothing left to show.
local function oilStreak(m: Mark, row: any, view: View, now: number, dt: number, mine: boolean): boolean
	if not row or row.n == 0 then
		m.on = 0
		return false
	end
	if not mine and m.of == m.key and m.kind == 2 and now - row.patch.fed > PATCH.Spread then
		-- grown patches only drift: worked out anew in its turn, a few multiplications in between
		if row.whirl then
			m.px, m.pz = OilField.drift(row.whirl, m.px, m.pz, dt)
		end
		lie(m, view, m.px, m.pz, row.whirl, row.patch.hx, row.patch.hz, MARK.OilLong[1] + (MARK.OilLong[2] - MARK.OilLong[1]) * m.long, MARK.OilWide)
		m.open *= smooth(m.on) * m.lit
		return true
	end
	local slot, id, pools, p = m.key % MARK.Slots, row.id, row.pools, row.patch
	local i, a = slot % row.n, rnd(id, slot) * TAU
	local x, z, lit = 0, 0, 0
	if m.kind == 1 then
		-- the pale ones where the flames stand
		local far = pools[i * 4 + 3] * MARK.HotOut * sqrt(rnd(id, slot + 0.3))
		x, z, lit = pools[i * 4 + 1] + cos(a) * far, pools[i * 4 + 2] + sin(a) * far, pools[i * 4 + 4] * 3
	else
		-- the red ones are threads torn off the film's edge
		local moving = p.hx ~= 0 or p.hz ~= 0
		local wu, wv = cos(a) * (if moving then FILM.Long else 1), sin(a)
		local l = sqrt(wu * wu + wv * wv)
		wu, wv = wu / l, wv / l
		-- how far the oil reaches this way is dear to ask and changes only as the patch grows
		local size = OilField.size(p, now)
		if m.of ~= m.key or abs(size - m.size) > MARK.EdgeStep * size then
			m.of, m.size, m.reach = m.key, size, OilField.reach(p, wu, wv, size) / size
		end
		local far = m.reach * size * (MARK.EdgeFrom + (MARK.EdgeTo - MARK.EdgeFrom) * rnd(id, slot + 0.3))
		local u, v, hx, hz = wu * far, wv * far, if moving then p.hx else 1, p.hz
		x, z, lit = p.x + hx * u - hz * v, p.z + hz * u + hx * v, OilField.fire(p, u, v, now) * OilField.strength(p, now) * 2
		if row.whirl then
			x, z = OilField.carry(row.whirl, x, z, now - p.born)
		end
	end
	m.px, m.pz, m.lit, m.long = x, z, smooth(lit), rnd(id, slot + 0.8) ^ 2
	lie(m, view, x, z, row.whirl, p.hx, p.hz, MARK.OilLong[1] + (MARK.OilLong[2] - MARK.OilLong[1]) * m.long, MARK.OilWide)
	m.open *= smooth(m.on) * m.lit
	return true
end

-- 0 to 1: does a place on the water lie before a fire, as the eye sees it? That is where still water would mirror it: the broken path of light runs from the fire to the eye.
local function mirrored(list: { number }, view: View, x: number, z: number): number
	local most, dx, dz = 0, x - view.x, z - view.z
	local e = max(sqrt(dx * dx + dz * dz), 1)
	for i = 1, #list, 5 do
		if list[i + 4] <= 0 then
			break
		end
		local fx, fz = list[i] - view.x, list[i + 2] - view.z
		local far = max(sqrt(fx * fx + fz * fz), 1)
		if far > e * 0.9 and fx * dx + fz * dz > 0 then
			local aside = abs(fx * dz - fz * dx) / (far * e)
			most = max(most, smooth(1.6 - aside * far / (list[i + 3] * MARK.PathWide)) * min(list[i + 4], 1))
		end
	end
	return MARK.PathElse + (1 - MARK.PathElse) * most
end

-- A glint: firelight broken by the water, anywhere before the eye where enough of it falls. It drifts with the stream, opens and closes.
local function glint(self: any, m: Mark, now: number, dt: number, view: View, height: any): boolean
	if now >= m.born + m.life then
		self.seed += 1
		local q = self.seed % 8192
		local deep = MARK.GlintFrom + (MARK.GlintTo - MARK.GlintFrom) * rnd(q, 1) ^ 2
		local side = (rnd(q, 2) * 2 - 1) * deep * view.tan * view.wide * MARK.GlintSide
		m.x, m.z = view.x + view.lx * deep - view.lz * side, view.z + view.lz * deep + view.lx * side
		local f = floor(rnd(q, 5) ^ 2 * self.fires) * 5
		if rnd(q, 6) < MARK.PathShare and self.shine[f + 5] > 0 and ahead(view, self.shine[f + 1], self.shine[f + 3], 0) then
			-- on the way from a fire to the eye
			local fx, fz = self.shine[f + 1] - view.x, self.shine[f + 3] - view.z
			local far = max(sqrt(fx * fx + fz * fz), 1)
			local at, off = 0.12 + 0.8 * rnd(q, 1), (rnd(q, 2) * 2 - 1) * self.shine[f + 4] * MARK.PathWide * 0.6
			m.x, m.z = view.x + fx * at - fz / far * off * (at + MARK.PathNear), view.z + fz * at + fx / far * off * (at + MARK.PathNear)
		end
		m.light = smooth(((OilLook.shineAt(self.shine, m.x, height(m.x, m.z), m.z, 0, 1, 0)) * mirrored(self.shine, view, m.x, m.z) - MARK.GlintLeast) / MARK.GlintFull)
		m.born, m.last = now, -1
		m.life = if m.light > 0 then MARK.GlintLife[1] + (MARK.GlintLife[2] - MARK.GlintLife[1]) * rnd(q, 3) else 0
		m.key = q
	end
	if m.light <= 0 then
		return false
	end
	local row = self.rows[1]
	local w, x, z = row and row.whirl, m.x, m.z
	if w then
		x, z = OilField.drift(w, x, z, dt)
	end
	lie(m, view, x, z, w, 1, 0, MARK.GlintLong[1] + (MARK.GlintLong[2] - MARK.GlintLong[1]) * rnd(m.key, 4) ^ 2, MARK.GlintWide)
	local k = (now - m.born) / m.life
	m.open *= clamp(4 * k * (1 - k), 0, 1) * m.light
	return true
end

local function marks(self: any, dt: number, now: number, view: View, height: any)
	local list, asks = self.marks, LOOK.Opens[self.n]
	local count = #list
	-- the sea is asked for a few streaks a frame, in turn, how high it will stand when their turn comes again; between the two they ride in a straight line
	local turn = self.turn
	self.turn = (turn + asks) % count
	for i, m in list do
		m.open = 0
		local mine = (i - 1 - turn) % count < asks
		if m.kind == 3 then
			-- a new one opens only in its turn, so that no frame pays for many
			if (now >= m.born + m.life and not mine) or not glint(self, m, now, dt, view, height) then
				continue
			end
		elseif m.key == 0 or not oilStreak(m, self.byId[m.key // MARK.Slots], view, now, dt, (self.tick + i) % LOOK.FarTurn == 0) then
			continue
		end
		local x, z, ax, az = m.x, m.z, m.ax, m.az
		if mine then
			local gap = if m.last < 0 then count / asks * dt else clamp(now - m.last, 0.02, MARK.GapMost)
			local row, nx, nz = self.rows[1], x, z
			if row and row.whirl then
				nx, nz = OilField.carry(row.whirl, x, z, gap)
			end
			if m.last < 0 then
				local ya, yb = height(x - ax, z - az), height(x + ax, z + az)
				m.y1, m.r1 = (ya + yb) / 2, (yb - ya) / 2
				m.y0, m.r0 = m.y1, m.r1
			else
				local past = clamp((now - m.last) / m.gap, 0, MARK.Past)
				m.y0, m.r0 = m.y0 + (m.y1 - m.y0) * past, m.r0 + (m.r1 - m.r0) * past
			end
			local ya, yb = height(nx - ax, nz - az, gap), height(nx + ax, nz + az, gap)
			m.y1, m.r1, m.last, m.gap = (ya + yb) / 2, (yb - ya) / 2, now, gap
		elseif m.last < 0 then
			m.open = 0
			continue
		end
		if m.kind ~= 3 then
			m.on = clamp(m.on + (if m.want then dt else -dt) / LOOK.Fade, 0, 1)
		end
		local at = clamp((now - m.last) / m.gap, 0, MARK.Past)
		m.y += m.y0 + (m.y1 - m.y0) * at
		m.ay = m.r0 + (m.r1 - m.r0) * at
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
			local ex, ez = view.x - row.x, view.z - row.z
			local e = max(sqrt(ex * ex + ez * ez), LOOK.LampEye * 2)
			l.x, l.z = row.x + ex / e * LOOK.LampEye, row.z + ez / e * LOOK.LampEye
			l.power = l.on * shake * LOOK.LampPower * row.strong * smooth((LOOK.LampReach - row.dist) / 160)
		end
	end
end

-- The fires that throw sparks: the nearest that have caught. key, x, y, z, half their width, power 0 to 1.
local function embers(self: any, view: View)
	local out, most = self.embers, LOOK.Embers[self.n]
	table.clear(out)
	for _, row in self.rows do
		if #out == most or row.dist > LOOK.EmberReach then
			break
		end
		if row.n > 0 and row.strong > 0.05 and ahead(view, row.x, row.z, 0) then
			table.insert(out, { key = row.id, x = row.x, y = row.y or 0, z = row.z, half = PATCH.Radius * row.size, power = row.strong * smooth((LOOK.EmberReach - row.dist) / 150) })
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
		if c.strong <= 0 then
			continue -- oil that has not caught gives no light, and must not end the list for the others
		end
		local i = n * 5
		out[i + 1], out[i + 2], out[i + 3], out[i + 4], out[i + 5] = c.x, c.y or 0, c.z, PATCH.Radius * c.size, c.strong * c.flare * smooth((cut - c.dist) / LOOK.Shine.Swap)
		n += 1
	end
	for i = n * 5 + 1, #out do
		out[i] = 0
	end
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
		burns[i] = c
	end
end

-- 0 to 1: how much the water there glows from the oil that burns on it. The sea's corners lie too far apart to draw the oil itself: the streaks do that.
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
				most = heat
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
	marks(self, dt, now, view, height)
	lamps(self, dt, now, view, height)
	embers(self, view)
	shine(self)
end

return OilLook
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.OilFire.OilSheet', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.OilFire.OilWater', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: which sea a patch of oil lies on: the upper one, or one of those under the continent, and which whirlpool carries it there.
-- Dependencies: none of its own; it is handed the Sea module and, for a sea that knows no others, SeaConfig.
-- Public: new(Sea?, SeaConfig?) -> waters; waters:index(y?) -> 1 (upper), 2, 3; waters:of(index) -> sea?; waters:whirl(index, x, z) -> whirl?

local OilWater = {}
OilWater.__index = OilWater

function OilWater.new(sea: any, config: any): any
	local list, old = { sea }, nil
	if sea and sea.at then
		-- the order is the number a patch carries over the network
		for _, below in { sea.under or false, sea.core or false } do
			if below then
				table.insert(list, below)
			end
		end
	elseif config and config.SunlessOurs and config.Whirls then
		old = config.Whirls.upper -- a whirlpool that is not in the sea carries nothing
	end
	return setmetatable({ list = list, many = #list > 1, old = old }, OilWater)
end

function OilWater.index(self: any, y: number?): number
	return if y and self.many then table.find(self.list, self.list[1].at(y)) or 1 else 1
end

function OilWater.of(self: any, index: number): any
	return self.list[index] or self.list[1]
end

function OilWater.whirl(self: any, index: number, x: number, z: number): any
	local w = if self.many then self:of(index).whirlpool else self.old
	return if w and (x - w.x) ^ 2 + (z - w.z) ^ 2 < w.reach ^ 2 then w else nil
end

return OilWater
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.OilFire.OilView', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: draws what OilLook and OilSheet have chosen: the film of oil on the water, upright flame pictures, far glows, one mesh of burning strokes, sparks, low flames on the film, a few lamps. Makes everything once, then only moves it.
-- Dependencies: OilConfig, OilField, OilLook, OilSheet, OilWater, QualityService, ElysiumTheme, Sea, SeaRender and SeaMesh (each used when there). Client only.
-- Public: start(), stop(), stats().

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local here = script.Parent :: any
local Config = require(here:WaitForChild("OilConfig")) :: any
local OilField = require(here:WaitForChild("OilField")) :: any
local OilLook = require(here:WaitForChild("OilLook")) :: any
local OilSheet = require(here:WaitForChild("OilSheet")) :: any
local OilWater = require(here:WaitForChild("OilWater")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local LOOK, SHEETS, NET = Config.Look, Config.Sheets, Config.Net
local TWIN, MARKBEND = Config.Look.Mark.Twin, Config.Look.Mark.Bend
local TONES = Theme.OilFire
local AWAY = Vector3.new(0, -250, 0)
local BOX = 1020 -- half the stroke mesh's box: the engine's parts end at 2048 studs
local PLAIN = "rbxasset://textures/particles/sparkles_main.dds" -- stands in until the flame pictures are uploaded

local OilView = {}

type Flame = { at: Attachment, gui: BillboardGui, image: ImageLabel, next: ImageLabel?, mix: number, sheet: any, frame: number, flip: boolean, clear: number }

local patches: { [number]: any } = {}
local folder: Folder? = nil
-- one patch's film of oil: its own mesh, with a corner and a colour for every number OilSheet gives
type Film = { mesh: EditableMesh, part: MeshPart, verts: { number }, colors: { number }, uvs: { number }, spots: { Vector3 }, tones: { Color3 }, tiles: { Vector2 }, key: number, last: number }
local sheet: any, films: { Film } = nil, {}
local licks: { { at: Attachment, throw: ParticleEmitter } } = {}
local embers: { { at: Attachment, throw: ParticleEmitter, key: number, half: number } } = {}
local look: any, flames: { Flame }, flares: { Flame }, lamps: { { at: Attachment, light: PointLight } } = nil, {}, {}, {}
local mesh: EditableMesh?, meshPart: MeshPart?, verts, spots = nil, nil, {} :: { number }, {} :: { Vector3 }
local Sea: any, SeaRender: any, Ships: any = nil, nil, nil
-- the seas, the one the eye is at (its number), and the oil that lies on it: fires on another sea are neither seen nor worked out
local waters: any, on, mine: { [number]: any } = OilWater.new(nil, nil), 1, {}
local links: { RBXScriptConnection } = {}
local beat: RBXScriptConnection? = nil
local clock = 0
local waking = false
local hulls: { number } = {}
local eyeX, eyeY, eyeZ = 0, 0, 0

local function whirlAt(x: number, z: number): any
	return waters:whirl(on, x, z)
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

local function label(gui: BillboardGui): ImageLabel
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Parent = gui
	return image
end

local function picture(parent: Part, z: number, melts: boolean): Flame
	local at = Instance.new("Attachment")
	local gui = Instance.new("BillboardGui")
	gui.LightInfluence, gui.Enabled, gui.ZIndexBehavior = 0, false, Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = false
	gui.StudsOffset = Vector3.new(0, 0, z)
	local image = label(gui)
	local over = if melts then label(gui) else nil
	if over then
		over.ZIndex = 2
	end
	gui.Parent = at
	at.Parent = parent
	return { at = at, gui = gui, image = image, next = over, mix = 0, sheet = nil, frame = -1, flip = false, clear = -1 }
end

local function asset(id: number): string
	return if id == 0 then PLAIN else "rbxassetid://" .. id
end

-- The mesh as a part, or nil when the device has no memory left for it: then it is thrown away and the rest still shows the fire.
local function partOf(m: any): MeshPart?
	local done, part = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromObject(m))
	end)
	if not done then
		m:Destroy()
		return nil
	end
	return part
end

local function strokes(parent: Instance, count: number)
	local m = AssetService:CreateEditableMesh()
	if not m then
		return -- the device has no memory left for editable meshes: flames, glows and lamps still show the fire
	end
	local normal = m:AddNormal(Vector3.yAxis)
	local tones = {}
	for k, two in { TONES.hot, TONES.oil, TONES.glint } do
		tones[k] = { m:AddColor(two[1], 1), m:AddColor(two[2], 1) }
	end
	local ids: { number } = {}
	for i = 1, count do
		local v = {}
		for c = 1, 8 do
			v[c] = m:AddVertex(AWAY)
			table.insert(ids, v[c])
		end
		local tone = tones[look.marks[i].kind][i % 2 + 1]
		for _, t in { { v[1], v[2], v[3] }, { v[1], v[4], v[2] }, { v[5], v[6], v[7] }, { v[5], v[8], v[6] } } do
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
		part = partOf(m)
	end
	if not m or not part then
		return
	end
	part.Name = "OilStrokes"
	part.Material = Enum.Material.Neon -- light, not something that is lit
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Parent = parent
	mesh, meshPart, verts, spots = m, part, list.verts, table.create(count * 8, AWAY)
end

-- The films of oil: each a net of corners that OilSheet moves. Without room for them the streaks still show where the oil lies.
local function filmFor(parent: Instance): Film?
	local m = AssetService:CreateEditableMesh()
	if not m then
		return nil
	end
	local normal = m:AddNormal(Vector3.yAxis)
	local list, colors, uvs = {}, {}, {}
	for i = 1, sheet.count do
		list[i], colors[i], uvs[i] = m:AddVertex(AWAY), m:AddColor(Color3.new(), 1), m:AddUV(Vector2.zero)
	end
	for _, t in sheet.faces do
		local f = m:AddTriangle(list[t[1]], list[t[2]], list[t[3]])
		m:SetFaceNormals(f, { normal, normal, normal })
		m:SetFaceColors(f, { colors[t[1]], colors[t[2]], colors[t[3]] })
		m:SetFaceUVs(f, { uvs[t[1]], uvs[t[2]], uvs[t[3]] })
	end
	for _, side in { -1, 1 } do
		local v = {}
		for k = 0, 2 do
			v[k + 1] = m:AddVertex(Vector3.new(side * BOX, side * BOX / 4, side * BOX) + Vector3.new(k % 2, 0, k // 2) * 0.01)
		end
		m:AddTriangle(v[1], v[2], v[3])
	end
	local part = partOf(m)
	if not part then
		return nil
	end
	part.Name, part.Material = "OilFilm", Enum.Material.Neon
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	if SHEETS.film.image ~= 0 then
		part.TextureID = asset(SHEETS.film.image)
	end
	part.Parent = parent
	return { mesh = m, part = part, verts = list, colors = colors, uvs = uvs, spots = table.create(sheet.count, AWAY), tones = table.create(sheet.count, Color3.new()), tiles = table.create(sheet.count, Vector2.zero), key = 0, last = -1 }
end

local function sparks(parent: Part)
	local n = Quality.GetLevel() + 1
	for i = 1, LOOK.Embers[n] do
		local at = Instance.new("Attachment")
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Enabled, e.Rate = PLAIN, false, LOOK.EmberRate[n]
		e.Lifetime = NumberRange.new(LOOK.EmberLife[1], LOOK.EmberLife[2])
		e.Speed, e.SpreadAngle = NumberRange.new(LOOK.EmberUp * 0.6, LOOK.EmberUp * 1.5), Vector2.new(38, 38)
		e.Acceleration = Vector3.new(LOOK.EmberWind * 0.6, 0, LOOK.EmberWind * 0.8)
		e.Orientation, e.LightInfluence, e.LightEmission = Enum.ParticleOrientation.VelocityParallel, 0, 1
		e.Size, e.Squash = NumberSequence.new(0.6, 0.2), NumberSequence.new(2)
		e.Color = ColorSequence.new(TONES.hot[1], TONES.oil[2])
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1) })
		e.Parent = at
		at.Parent = parent
		embers[i] = { at = at, throw = e, key = 0, half = 0 }
	end
end

-- The low flames: sixteen moments in one picture that the particles play once from birth to death. They are thrown by hand, one where and when OilSheet says.
local function lowFlames(parent: Part)
	for i = 1, LOOK.LickWays do
		local at = Instance.new("Attachment")
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Enabled = asset(if i % 2 == 0 then SHEETS.lick.image2 else SHEETS.lick.image), false
		if SHEETS.lick.image ~= 0 then
			e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
		end
		e.Lifetime = NumberRange.new(LOOK.LickLife[1], LOOK.LickLife[2])
		e.EmissionDirection, e.SpreadAngle = Enum.NormalId.Top, Vector2.zero
		e.LightInfluence, e.LightEmission, e.ZOffset, e.Transparency = 0, 0, SHEETS.lick.pull, NumberSequence.new(0)
		e.Parent = at
		at.Parent = parent
		licks[i] = { at = at, throw = e }
	end
end

local function clean()
	for _, f in films do
		f.part:Destroy() -- hidden ones have no parent to go with
		f.mesh:Destroy()
	end
	table.clear(films)
	if folder then
		folder:Destroy()
		folder = nil
	end
	if mesh then
		mesh:Destroy()
	end
	mesh, meshPart = nil, nil
	table.clear(embers)
	table.clear(licks)
	table.clear(flames)
	table.clear(flares)
	table.clear(lamps)
end

local function build()
	clean()
	look = OilLook.new(Quality.GetLevel())
	local tones = {}
	for name, c in TONES.film do
		tones[name] = Vector3.new(c.R, c.G, c.B)
	end
	sheet = OilSheet.new(Quality.GetLevel(), tones)
	local f = Instance.new("Folder")
	f.Name = "OilView"
	folder = f
	local part = holder(f)
	for i in look.cards do
		flames[i] = picture(part, 0, Quality.GetLevel() >= SHEETS.great.soft)
	end
	for i in look.flares do
		local g = picture(part, 0, false)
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
	for _ in sheet.slots do
		local film = filmFor(f)
		if not film then
			break
		end
		table.insert(films, film)
	end
	sparks(part)
	lowFlames(part)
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

-- One picture of the great fire; its frames run on over three sheets.
local function show(image: ImageLabel, frame: number, flip: boolean)
	local s = SHEETS.great
	local each = s.cols * s.rows
	local page = asset(if frame < each then s.image elseif frame < each * 2 then s.image2 else s.image3)
	if image.Image ~= page then
		image.Image = page
	end
	if s.image ~= 0 then
		local at = frame % each
		local x, y = at % s.cols * s.w, at // s.cols * s.h
		image.ImageRectOffset = Vector2.new(if flip then x + s.w else x, y)
		image.ImageRectSize = Vector2.new(if flip then -s.w else s.w, s.h)
	end
end

local function drawFlames()
	for i, c in look.cards do
		local g = flames[i]
		if c.clear <= 0 then
			hide(g)
			continue
		end
		if g.frame ~= c.frame or g.flip ~= c.flip then
			g.frame, g.flip = c.frame, c.flip
			show(g.image, c.frame, c.flip)
			if g.next then
				show(g.next, (c.frame + 1) % SHEETS.great.frames, c.flip)
			end
		end
		g.at.Position = Vector3.new(c.cx, c.cy, c.cz)
		g.image.Rotation = -math.deg(c.tilt)
		g.gui.Size = UDim2.fromScale(c.w, c.h)
		-- nearer to the eye by a little, or the next wave would cut its feet
		g.gui.StudsOffset = Vector3.new(0, 0, c.pull)
		if g.next then
			-- the next picture comes over the old one, then the old one goes: the fire never thins on the way
			g.next.ImageTransparency = 1 - c.clear * math.min(c.mix * 2, 1)
			g.next.Rotation = g.image.Rotation
			fade(g, c.clear * math.min(2 - c.mix * 2, 1))
		else
			fade(g, c.clear)
		end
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
	local home = Vector3.new(eye.X, if on == 1 then 0 else height(eye.X, eye.Z), eye.Z) -- the seas below lie thousands of studs under nought
	for i, s in look.marks do
		local n = i * 8 - 7
		if s.open > 0 then
			local mid = Vector3.new(s.x, s.y, s.z) - home
			if math.max(math.abs(mid.X), math.abs(mid.Z)) < BOX - 60 then
				-- its two broad corners stand apart along it: a torn sliver, not a lozenge
				local a, b = Vector3.new(s.ax, s.ay, s.az) * math.sqrt(s.open), Vector3.new(s.bx, 0, s.bz) * s.open
				local askew = a * s.skew
				-- both broad corners lie to one side: it bends with the wave
				local bend = b * (if i % 2 == 0 then MARKBEND else -MARKBEND)
				spots[n], spots[n + 1], spots[n + 2], spots[n + 3] = mid - a, mid + a, mid + b + askew + bend, mid - b - askew + bend
				-- its twin: shorter, thinner, a little ahead
				local by = mid + b * TWIN + a * s.skew
				a, b, askew = a * 0.6, b * 0.6, askew * -0.6
				bend *= -0.6
				spots[n + 4], spots[n + 5], spots[n + 6], spots[n + 7] = by - a, by + a, by + b + askew + bend, by - b - askew + bend
				continue
			end
		end
		if spots[n] ~= AWAY then
			for k = n, n + 7 do
				spots[k] = AWAY
			end
		end
	end
	part.CFrame = CFrame.new(home)
	m:BatchSetValues(verts, spots)
end

local function drawFilms()
	for i, f in films do
		local slot = sheet.slots[i]
		if not slot.open then
			if f.key ~= 0 then
				f.key = 0
				f.part.Parent = nil
			end
			continue
		end
		if f.key ~= slot.key then
			f.key, f.last = slot.key, -1
			f.part.Parent = folder
		end
		local mid = slot.at[1]
		local home = Vector3.new(mid.X, if on == 1 then 0 else mid.Y, mid.Z)
		for k = 1, sheet.count do
			f.spots[k] = slot.at[k] - home
			local c = slot.tone[k]
			f.tones[k] = Color3.new(math.min(c.X, 1), math.min(c.Y, 1), math.min(c.Z, 1))
		end
		f.part.CFrame = CFrame.new(home)
		f.mesh:BatchSetValues(f.verts, f.spots)
		f.mesh:BatchSetValues(f.colors, f.tones)
		if f.last ~= slot.last then
			f.last = slot.last
			for k = 1, sheet.count do
				f.tiles[k] = Vector2.new(slot.uv[k].X, slot.uv[k].Y)
			end
			f.mesh:BatchSetValues(f.uvs, f.tiles)
		end
	end
end

local function drawSparks()
	for i, g in embers do
		local e = look.embers[i]
		if e then
			-- they rise from all over the fire: the emitter wanders within it
			local a = clock * 7.3 % (2 * math.pi)
			g.at.Position = Vector3.new(e.x + math.cos(a) * e.half * 0.7, e.y + 12, e.z + math.sin(a * 1.7) * e.half * 0.7)
			g.throw.Rate = LOOK.EmberRate[Quality.GetLevel() + 1] * e.power
		end
		if g.throw.Enabled ~= (e ~= nil) then
			g.throw.Enabled = e ~= nil
		end
	end
end

local function drawLicks()
	for i, born in sheet.licks do
		local g = licks[i]
		if not g then
			break
		end
		-- it goes with the water: thrown along the stream, as fast as the stream
		local way = Vector3.new(born.vx, born.vy, born.vz)
		local fast = way.Magnitude
		g.at.CFrame = CFrame.new(born.x, born.y + born.half * SHEETS.lick.up, born.z) * (if fast > 0.1 then CFrame.fromRotationBetweenVectors(Vector3.yAxis, way.Unit) else CFrame.identity)
		g.throw.Speed = NumberRange.new(fast)
		g.throw.Size = NumberSequence.new(born.half)
		g.throw.Squash = NumberSequence.new(-born.flat)
		g.throw:Emit(1)
	end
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
	local e, path = OilLook.shineAt(look.shine, x, y, z, nx, ny, nz, eyeX, eyeY, eyeZ)
	e = e * held + path * LOOK.Shine.Path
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
	on = waters:index(at.Y)
	Sea = waters:of(on)
	table.clear(mine)
	local alive = false
	for id, p in patches do
		if OilField.left(p, clock) > 0 then
			alive = true
			if p.water == on then
				mine[id] = p
			end
		else
			patches[id] = nil
		end
	end
	local view = {
		x = at.X, y = at.Y, z = at.Z, fx = focus.X, fy = focus.Y, fz = focus.Z, lx = way.X, lz = way.Z, ly = cf.LookVector.Y, lh = math.sqrt(math.max(1 - cf.LookVector.Y ^ 2, 0)),
		tan = math.tan(math.rad(camera.FieldOfView / 2)), wide = screen.X / math.max(screen.Y, 1), hulls = hullsNow(),
	}
	look:step(math.min(dt, 0.1), clock, mine, view, height, whirlAt)
	sheet:step(math.min(dt, 0.1), clock, look.rows, view, height, look.shine, Sea)
	eyeX, eyeY, eyeZ = at.X, at.Y, at.Z
	drawFilms()
	drawFlames()
	drawSparks()
	drawLicks()
	drawStrokes(at)
	drawLamps()
	if not alive then
		sleep()
	end
end

-- Nothing exists and nothing runs until the first cask burns.
local function wake()
	if beat or waking then
		return
	end
	-- the engine takes a moment to make the meshes: a second cask in that moment must not build all of it again
	waking = true
	build()
	waking = false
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
	local sea = ReplicatedStorage:FindFirstChild("Sea")
	waters = OilWater.new(sea and require(sea), config and require(config))
	Sea = waters:of(1)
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
-- Dependencies: OilStore, OilField, OilWater, OilConfig, Sea + SeaConfig (whirlpool, water height), ShipService (required late, only for the hulls).
-- Public: start(), spill(x, z, casks, shipId?, dirX?, dirZ?, y?) -> id?, why; heat(x, z, y?) -> 0..1 (y tells which of the seas, without it the upper one); count(); clear(); events Touched(shipId, share, x, z) twice a second, Spilled(x, z, seconds).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local modules = ReplicatedStorage:WaitForChild("OilFire") :: any
local Config = require(modules:WaitForChild("OilConfig")) :: any
local OilField = require(modules:WaitForChild("OilField")) :: any
local OilStore = require(modules:WaitForChild("OilStore")) :: any
local OilWater = require(modules:WaitForChild("OilWater")) :: any
local HARM, NET = Config.Harm, Config.Net

local OilService = {}
local touched, spilled = Instance.new("BindableEvent"), Instance.new("BindableEvent")
OilService.Touched = touched.Event
OilService.Spilled = spilled.Event

local folder: Folder
local store: any
local waters: any = OilWater.new(nil, nil)
local Ships: any = nil
local started = false

local function now(): number
	return workspace:GetServerTimeNow()
end

-- The whirlpool that carries oil which burst here; nil on open water.
local function whirlAt(x: number, z: number, water: number): any
	return waters:whirl(water, x, z)
end

-- One attribute per patch: the engine sends only what changed, and gives the whole list to whoever joins later.
local function changed(id: number, p: any)
	folder:SetAttribute(NET.Prefix .. id, if p then OilField.pack(p) else nil)
end

function OilService.spill(x: number, z: number, casks: number, shipId: number?, dirX: number?, dirZ: number?, y: number?): (number?, string?)
	if not started then
		return nil, "not started"
	end
	local t = now()
	local id, why = store:spill(x, z, casks, shipId or 0, dirX or 0, dirZ or 0, t, waters:index(y))
	if id then
		spilled:Fire(x, z, OilField.left(store.list[id], t))
	end
	return id, why
end

function OilService.heat(x: number, z: number, y: number?): number
	return if started and store.count > 0 then store:heat(x, z, math.floor(now() / HARM.Tick) * HARM.Tick, waters:index(y)) else 0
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
		local on = waters:index(at.Y)
		local heat = store:heat(at.X, at.Z, t, on)
		if heat <= 0 then
			continue
		end
		-- whoever stands on a deck is above the flames' feet; the hull takes the fire for him
		local sea = waters:of(on)
		local y = if sea then sea.height(at.X, at.Z, now()) else at.Y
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
			local x, y, z, yaw = Ships.pose(ship.id)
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
			local share, hx, hz = store:hull(points, t, waters:index(y))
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
	local sea = ReplicatedStorage:FindFirstChild("Sea")
	waters = OilWater.new(sea and require(sea), config and require(config))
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
		local _, y = Ships.pose(shipId)
		OilService.spill(x, z, 1, shipId, dx, dz, y)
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
	local id, why = OilService.spill(at.X, at.Z, 1, nil, look.X, look.Z, at.Y)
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
-- [ElysiumOilFire] burning dwarf whale oil: slivers of burning oil, pale where the flames stand, red round them, dark red glints outside (two tones each), the light it throws, and what the water takes of it
UI.OilFire = {
	oil = { hex("#FF4D0D"), hex("#E62908") },
	hot = { hex("#FF9A45"), hex("#FF6A20") },
	glint = { hex("#8E2209"), hex("#D24A14") },
	lamp = hex("#FF4A1C"),
	-- the film of oil on the water: before the fire, firelight and lantern light on it, the blue lip of the front, just caught, its pale rim, burning, its last glow
	film = { dark = Color3.new(0.012, 0.007, 0.008), sheen = Color3.new(1, 0.23, 0.07), lantern = Color3.new(0.17, 0.1, 0.045), first = Color3.new(0.03, 0.03, 0.10), young = Color3.new(1, 0.4, 0.07), hot = Color3.new(1, 0.5, 0.12), oil = Color3.new(0.95, 0.2, 0.025), low = Color3.new(0.3, 0.03, 0.006) },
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


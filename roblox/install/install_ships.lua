-- Elysium: Ships installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[ShipsInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.Ships', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the ships' folder in ReplicatedStorage; its children are the modules (ShipConfig, ShipSim, ShipGunnery, ShipDamage, ShipWorld, ShipCaptain, ShipDeck, ShipPredict, ShipView, ShipClient).
-- Dependencies: none.
-- Public: nothing of its own; require the child you need.
return {}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number and every fact about ships: hulls, weapons, upgrades, sail stages. No logic.
-- Dependencies: none (plain numbers, so the offline tests run the same file).
-- Public: ShipConfig.Hulls, .Weapons, .Upgrades, .Sails, .Sim, .Combat, .Net, .hull(id), .weapon(id).
--
-- Lore: the sourcebook has no gunpowder, so nothing here burns powder. Ship weapons
-- are sprung with leviathan sinew over bone, and fire is dwarf whale oil, which burns
-- dark red, also under water, until the oil is gone (Siren's End, Book IX).

export type Vec = { x: number, y: number, z: number }
export type Box = { id: string, min: Vec, max: Vec }
export type Hull = {
	name: string, lore: string, tier: number,
	length: number, beam: number, draft: number, deck: number,
	mass: number, crew: { min: number, max: number },
	speed: number, accel: number, drag: number, sway: number,
	turn: number, turnLag: number, rudderLag: number,
	hullHealth: number, sailHealth: number,
	mast: { z: number, foot: number, top: number },
	batteries: { [string]: { weapon: string, count: number, from: number, to: number, y: number } },
	weakPoints: { Vec }, sections: { Box }, beachable: boolean, oars: number, craftable: boolean,
}
export type Weapon = {
	name: string, kind: string, arc: number, reload: number, stagger: number,
	speed: number, gravity: number, damage: number, sailDamage: number, spread: number,
	pitch: { min: number, max: number }, radius: number?, burn: number?, hold: number?,
}

local function v(x: number, y: number, z: number): Vec
	return { x = x, y = y, z = z }
end

local ShipConfig = {}

-- Ship space: X to starboard, Y up from the waterline at rest, Z aft (the bow looks along -Z), like a Roblox part.

ShipConfig.Sim = {
	Step = 1 / 30, -- fixed step in seconds; every machine runs the same steps
	MaxSteps = 6, -- steps caught up in one frame before the ship jumps to the server's state
	Gravity = 62, -- studs/s2 for ships: lighter than the world's 196, so 100 studs of hull move like a ship and not a toy
	Buoyancy = 1.0, -- 1 = the hull carries exactly its own weight
	Sit = 0.43, -- how far below its drawn waterline a hull rides, as a share of its draft: the stern must never hang over the foam
	HeaveDamping = 1.5, -- 1/s against the water's own rise and fall
	PitchDamping = 1.9,
	RollDamping = 1.25,
	Stations = 4, -- pairs of buoyancy points along the hull
	SlopePull = 1.05, -- how hard a wave face drags the ship down it: labouring up a great wave, surfing down its back
	AirDrag = 0.25, -- drag left while most of the hull is out of the water
	SlamSpeed = 15, -- studs/s at which the bow meeting water counts as a slam
	SlamLoss = 0.10, -- share of speed a full slam costs
	HeelTurn = 0.055, -- lean out of a turn, per stud/s of speed times rad/s of turn
	HeelWind = 0.075, -- lean away from the wind under full sail
	Capsize = 1.15, -- roll in radians the hull never passes
	GroundGrip = 3.2, -- 1/s of speed lost per stud of keel in the sand
}

-- Sail stages. Turn falls as speed rises: a ship under full sail is fast and wide, under battle sail slow and tight.
ShipConfig.Sails = {
	[0] = { name = "Furled", speed = 0, turn = 0.55, set = 0, cameraBack = 0 },
	[1] = { name = "Battle sail", speed = 0.36, turn = 1.0, set = 0.34, cameraBack = 0 },
	[2] = { name = "Half sail", speed = 0.66, turn = 0.82, set = 0.67, cameraBack = 6 },
	[3] = { name = "Full sail", speed = 1.0, turn = 0.58, set = 1.0, cameraBack = 16 },
}
ShipConfig.SailLag = 1.3 -- seconds for the crew to work one stage

-- How much of the wind each heading gets: { degrees off dead upwind, share }. Kind on purpose: never a standstill.
ShipConfig.WindShare = { { 0, 0.58 }, { 40, 0.74 }, { 90, 0.98 }, { 130, 1.08 }, { 180, 1.0 } }

ShipConfig.Weapons = {
	RibBow = { -- the broadside
		name = "Rib bows", kind = "volley", arc = 38, reload = 5.5, stagger = 0.07,
		speed = 235, gravity = 62, damage = 34, sailDamage = 8, spread = 1.4, pitch = { min = -6, max = 16 },
	},
	OilBolt = { -- broadside again, heavier: close range, sets the hull alight
		name = "Oil bolts", kind = "volley", arc = 30, reload = 9, stagger = 0.08,
		speed = 175, gravity = 62, damage = 46, sailDamage = 22, spread = 2.2, pitch = { min = -4, max = 12 }, burn = 6,
	},
	KeelHarpoon = { -- bow: a line that holds and drags
		name = "Keel harpoon", kind = "tether", arc = 32, reload = 12, stagger = 0.25,
		speed = 210, gravity = 48, damage = 14, sailDamage = 0, spread = 0.5, pitch = { min = -10, max = 14 }, hold = 9,
	},
	RailBow = { -- swivel: one crew member, aimed by hand, for open weak points
		name = "Rail bow", kind = "swivel", arc = 75, reload = 1.6, stagger = 0,
		speed = 320, gravity = 40, damage = 70, sailDamage = 0, spread = 0, pitch = { min = -30, max = 35 },
	},
	OilThrower = { -- lobbed from the waist over long range
		name = "Oil thrower", kind = "lob", arc = 180, reload = 14, stagger = 0.35,
		speed = 150, gravity = 62, damage = 60, sailDamage = 30, spread = 5, pitch = { min = 38, max = 62 }, radius = 14, burn = 8,
	},
	OilCask = { -- dropped astern: burns on the water and under it; leviathans turn to it (the book's decoy)
		name = "Oil casks", kind = "drop", arc = 40, reload = 4, stagger = 0,
		speed = 0, gravity = 62, damage = 80, sailDamage = 0, spread = 0, pitch = { min = 0, max = 0 }, radius = 16, burn = 10,
	},
} :: { [string]: Weapon }

ShipConfig.Hulls = {
	Coaster = {
		name = "Coaster", lore = "A fishing boat of the Orchard harbours. It pays its prayer-toll and keeps to the shelf.",
		tier = 1, length = 26, beam = 8.5, draft = 1.6, deck = 1.8, mass = 1, crew = { min = 1, max = 3 },
		speed = 38, accel = 0.62, drag = 0.55, sway = 2.4, turn = 0.62, turnLag = 0.45, rudderLag = 0.25,
		hullHealth = 260, sailHealth = 90, batteries = {
			swivel = { weapon = "RailBow", count = 1, from = -9, to = -9, y = 3.2 },
		},
		mast = { z = -1, foot = 5, top = 24 }, -- where the main mast breaks, and its top
		weakPoints = {}, sections = {
			{ id = "bow", min = v(-4.2, -1.6, -13), max = v(4.2, 2.6, -3) },
			{ id = "stern", min = v(-4.2, -1.6, -3), max = v(4.2, 2.6, 13) },
		}, beachable = true, oars = 2, craftable = true,
	},
	Longship = {
		name = "Dalbry longship", lore = "Built on the fjords of Dalbry: shallow, quick, rowed when the wind dies, run up any beach.",
		tier = 2, length = 68, beam = 14, draft = 2.2, deck = 2.6, mass = 3, crew = { min = 1, max = 8 },
		speed = 52, accel = 0.42, drag = 0.4, sway = 2.0, turn = 0.40, turnLag = 0.7, rudderLag = 0.35,
		hullHealth = 620, sailHealth = 180, batteries = {
			swivel = { weapon = "RailBow", count = 4, from = -20, to = 20, y = 4.4 },
			fore = { weapon = "KeelHarpoon", count = 1, from = -29, to = -29, y = 5 },
		},
		mast = { z = 0, foot = 7, top = 44 }, -- where the main mast breaks, and its top
		weakPoints = { v(0, 2, -12), v(0, 2, 14) }, sections = {
			{ id = "bow", min = v(-6, -2.2, -34), max = v(6, 4, -12) },
			{ id = "waist", min = v(-7, -2.2, -12), max = v(7, 4, 12) },
			{ id = "stern", min = v(-6, -2.2, 12), max = v(6, 4, 34) },
		}, beachable = true, oars = 16, craftable = true,
	},
	WhiteOak = {
		name = "Onsrun white-oak", lore = "White oak so dense that the rough water off the volcanoes cannot break it.",
		tier = 3, length = 82, beam = 22, draft = 5, deck = 6.4, mass = 7, crew = { min = 1, max = 10 },
		speed = 46, accel = 0.3, drag = 0.34, sway = 1.7, turn = 0.31, turnLag = 0.95, rudderLag = 0.45,
		hullHealth = 1250, sailHealth = 300, batteries = {
			port = { weapon = "RibBow", count = 4, from = -14, to = 16, y = 5.2 },
			starboard = { weapon = "RibBow", count = 4, from = -14, to = 16, y = 5.2 },
			swivel = { weapon = "RailBow", count = 4, from = -24, to = 26, y = 10 },
			fore = { weapon = "KeelHarpoon", count = 1, from = -36, to = -36, y = 9 },
		},
		mast = { z = 3.4, foot = 13.9, top = 67 }, -- where the main mast breaks, and its top
		weakPoints = { v(10.5, 3, -16), v(10.5, 3, 18), v(-10.5, 3, -16), v(-10.5, 3, 18) }, sections = {
			{ id = "bow", min = v(-8, -5, -41), max = v(8, 10, -18) },
			{ id = "waist", min = v(-11, -5, -18), max = v(11, 9.5, 16) },
			{ id = "stern", min = v(-9.5, -5, 16), max = v(9.5, 16, 41) },
		}, beachable = false, oars = 0, craftable = true,
	},
	Jaeger = {
		name = "Jaeger", lore = "The working fleet of Siren's End: a dark hull carried in the ribs of a dwarf whale, built by the bone-shipwrights.",
		tier = 4, length = 100, beam = 25, draft = 6, deck = 8, mass = 10, crew = { min = 1, max = 12 },
		speed = 56, accel = 0.27, drag = 0.3, sway = 1.55, turn = 0.30, turnLag = 1.05, rudderLag = 0.5,
		hullHealth = 1800, sailHealth = 420, batteries = {
			port = { weapon = "RibBow", count = 6, from = -20, to = 20, y = 5.6 },
			starboard = { weapon = "RibBow", count = 6, from = -20, to = 20, y = 5.6 },
			swivel = { weapon = "RailBow", count = 6, from = -30, to = 34, y = 12 },
			fore = { weapon = "KeelHarpoon", count = 2, from = -41, to = -41, y = 13 },
			waist = { weapon = "OilThrower", count = 1, from = 4, to = 4, y = 10 },
			aft = { weapon = "OilCask", count = 1, from = 49, to = 49, y = 8 },
		},
		mast = { z = 4.4, foot = 16.5, top = 80 }, -- where the main mast breaks, and its top
		weakPoints = { v(12, 3.5, -22), v(12.3, 3.5, 0), v(12, 3.5, 22), v(-12, 3.5, -22), v(-12.3, 3.5, 0), v(-12, 3.5, 22) },
		sections = {
			{ id = "bow", min = v(-9, -6, -50), max = v(9, 14, -20) },
			{ id = "waist", min = v(-12.5, -6, -20), max = v(12.5, 11.5, 20) },
			{ id = "stern", min = v(-10.5, -6, 20), max = v(10.5, 21, 50) },
		}, beachable = false, oars = 0, craftable = true,
	},
} :: { [string]: Hull }
-- Not here on purpose: Titans (six survive, one per house, none may be built without a
-- leviathan rite) and ghostwood (eleven hulls exist). They are the houses' ships, met at sea.

ShipConfig.HullOrder = { "Coaster", "Longship", "WhiteOak", "Jaeger" }

-- Upgrades: each level multiplies one field. Parts are item ids: ordinary ones exist in CraftData, leviathan parts come from salvage.
ShipConfig.Upgrades = {
	Hull = { field = "hullHealth", per = 0.18, levels = 5, parts = { "Timber", "Iron" }, last = "LeviathanRib" },
	Sails = { field = "speed", per = 0.03, levels = 4, parts = { "Canvas", "Hide" }, last = "LeviathanFin" },
	Rudder = { field = "turn", per = 0.05, levels = 4, parts = { "Timber", "Bronze" }, last = "LeviathanVertebra" },
	Bows = { field = "damage", per = 0.10, levels = 5, parts = { "Bone", "Sinew" }, last = "LeviathanSinew" },
	Ram = { field = "ram", per = 0.25, levels = 3, parts = { "Iron", "Bone" }, last = "LeviathanTusk" },
}

-- Fittings: one part per slot, each { slot, stats = { [stat] = multiplier } }. Leviathan salvage and boons use the same stats.
ShipConfig.Slots = { "ram", "keel", "figurehead", "sails", "plating", "lantern", "bows", "rudder" }
ShipConfig.Stats = { "speed", "accel", "turn", "hullHealth", "sailHealth", "damage", "reload", "ram", "brace", "waveDamage", "flood", "noise", "oil", "slopePull" }

ShipConfig.Combat = {
	BraceCut = 0.7, -- share of damage a braced crew keeps off
	BraceSpeed = 0.8, -- bracing costs a little way
	BraceFrom = 0.2, -- seconds before a brace counts
	Crippled = 0.22, -- share of hull health at which a ship stops fighting and can be boarded
	-- Damage a captain can see, in three steps: torn sails, then the main mast, then dead in the water.
	MastSails = 0.35, -- the main mast breaks when this share of the sails is left
	MastHealth = 0.45, -- or this share of the hull
	MastCreak = 1.2, -- seconds it groans and sways first when fire or water brings it down; a blow snaps it at once
	MastFall = 2.3, -- seconds from the crack until it lies over the rail
	MastSpeed = 0.62, MastTurn = 0.8, -- what is left of her way and her rudder without it
	MastWreck = 14, -- seconds it hangs alongside until the crew has cut it loose
	WreckSpeed = 0.55, WreckList = 0.08, -- and what it costs while it hangs there (share, radians)
	CrippledSpeed = 0.12, -- share of speed left when she is dead in the water
	CrippledList = 0.17, -- radians she lies over
	BoardRange = 26, -- studs between hulls to throw the lines
	BoardSpeed = 14, -- and the most the two may differ in speed
	WeakPointOpen = 5, -- seconds a weak point stays open after a full broadside lands
	WeakPointFactor = 2.4,
	RamFactor = 2.1, -- damage per stud/s of closing speed, over RamFrom
	RamFrom = 16,
	RamSelf = 0.25, -- share the rammer takes back
	PushRoll = 0.052, PushRollMost = 1.15, -- how far a leviathan's blow lays a hull over: radians a second for each stud/s of push
	WaveFrom = 0.62, -- slope of a breaking wave on the beam that hurts an unbraced ship
	WaveDamage = 90,
	Flood = 7, -- hull health lost per second for each open leak
	LeakFrom = 0.45, -- a section under this share of its health leaks
	SinkTime = 38, -- seconds from the last blow until the masts are under
	CombatHold = 45, -- seconds after a hit in which the ship stays in the world if its owner leaves
	LineLength = 90, -- studs of harpoon line before it draws taut
	LineBreak = 110, -- and how far past that it parts
	LinePull = 26, -- studs/s2 on a ship at the end of a fully taut line
	SideHide = 150, -- widest distance at which a volley line is still drawn, in studs of travel (see ShipGunnery.preview)
}

ShipConfig.Net = {
	InputHz = 15, StateHz = 10, -- helm inputs up, ship states down
	SnapStuds = 24, -- a prediction further off than this jumps instead of easing
	EaseSeconds = 0.35,
	Interest = 2600, -- studs within which a client hears about a ship
	FireTolerance = 0.25, -- seconds of lag forgiven on a volley's reload
	AimTolerance = 6, -- degrees
	DeckReach = 1.5, -- studs outside the deck boxes at which a sailor still rides the ship
}

function ShipConfig.hull(id: string): Hull
	return assert(ShipConfig.Hulls[id], "no such hull: " .. id)
end

function ShipConfig.weapon(id: string): Weapon
	return assert(ShipConfig.Weapons[id], "no such ship weapon: " .. id)
end

return ShipConfig
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipSim', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a ship moves: sails, wind, rudder, and a hull that floats on the shared wave function. Pure maths, no instances.
-- Dependencies: ShipConfig; a sea (the wave function's module, or the offline stand-in) and a wind, both passed in.
-- Public: ShipSim.new(hullId, x, z, yaw, t), .step(state, input, sea, wind, dt), .copy, .toWorld, .toShip, .forward, .pack, .unpack.
--
-- The server and the helm run this same file with the same fixed step and the same
-- inputs, so the wheel answers at once and only inputs cross the network. A client
-- never sends where its ship is, so there is no position to lie about.

local ShipConfig = require("./ShipConfig")
local C = ShipConfig.Sim

local sin, cos, exp, clamp, sqrt, abs, max, min = math.sin, math.cos, math.exp, math.clamp, math.sqrt, math.abs, math.max, math.min

export type Sea = {
	-- height of the surface at a world place, its slope there, and the ground below
	height: (x: number, z: number, t: number) -> number,
	ground: (x: number, z: number) -> number,
	current: ((x: number, z: number, t: number) -> (number, number))?,
}
export type Wind = { x: number, z: number, strength: number } -- direction it blows TO, strength 0..1.5
export type Input = { sail: number, rudder: number, brace: boolean }
export type Mods = { speed: number?, turn: number?, sails: number?, drag: number?, flood: number?, list: number? }
export type State = {
	hull: string, t: number, x: number, y: number, z: number,
	yaw: number, pitch: number, roll: number,
	u: number, w: number, vy: number, r: number, vp: number, vr: number, -- surge, sway, heave, and the three turn rates
	sail: number, rudder: number, brace: number,
	wet: number, slam: number, aground: boolean, mods: Mods,
}

local ShipSim = {}

function ShipSim.new(hullId: string, x: number, z: number, yaw: number, t: number): State
	return {
		hull = hullId, t = t, x = x, y = 0, z = z, yaw = yaw, pitch = 0, roll = 0,
		u = 0, w = 0, vy = 0, r = 0, vp = 0, vr = 0,
		sail = 0, rudder = 0, brace = 0, wet = 1, slam = 0, aground = false, mods = {},
	}
end

function ShipSim.copy(s: State): State
	return table.clone(s)
end

function ShipSim.forward(yaw: number): (number, number)
	return -sin(yaw), -cos(yaw)
end

-- Ship space to world space. Order of turns: yaw, then pitch (bow up positive), then roll (port side up positive when looking forward).
function ShipSim.toWorld(s: State, px: number, py: number, pz: number): (number, number, number)
	local cr, sr = cos(s.roll), sin(s.roll)
	local x1, y1 = px * cr - py * sr, px * sr + py * cr
	local cp, sp = cos(s.pitch), sin(s.pitch)
	local y2, z2 = y1 * cp - pz * sp, y1 * sp + pz * cp
	local cy, sy = cos(s.yaw), sin(s.yaw)
	return s.x + x1 * cy + z2 * sy, s.y + y2, s.z - x1 * sy + z2 * cy
end

function ShipSim.toShip(s: State, wx: number, wy: number, wz: number): (number, number, number)
	local dx, dy, dz = wx - s.x, wy - s.y, wz - s.z
	local cy, sy = cos(s.yaw), sin(s.yaw)
	local x1, z2 = dx * cy - dz * sy, dx * sy + dz * cy
	local cp, sp = cos(s.pitch), sin(s.pitch)
	local y1, z1 = dy * cp + z2 * sp, -dy * sp + z2 * cp
	local cr, sr = cos(s.roll), sin(s.roll)
	return x1 * cr + y1 * sr, -x1 * sr + y1 * cr, z1
end

local function windShare(offBow: number): number
	local deg = math.deg(offBow)
	local list = ShipConfig.WindShare
	for i = 2, #list do
		local a, b = list[i - 1], list[i]
		if deg <= b[1] then
			local k = (deg - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * k
		end
	end
	return list[#list][2]
end

-- the value a sail stage has when the crew is between two stages
local function stage(sail: number, key: string): number
	local lo = clamp(math.floor(sail), 0, 3)
	local hi = min(lo + 1, 3)
	local a, b = (ShipConfig.Sails[lo] :: any)[key], (ShipConfig.Sails[hi] :: any)[key]
	return a + (b - a) * (sail - lo)
end
ShipSim.stage = stage

local function towards(from: number, to: number, most: number): number
	return from + clamp(to - from, -most, most)
end

-- One fixed step. Changes s in place; makes no tables.
function ShipSim.step(s: State, input: Input, sea: Sea, wind: Wind, dt: number)
	local hull = ShipConfig.Hulls[s.hull]
	local mods = s.mods
	local g = C.Gravity
	s.t += dt
	local t = s.t

	-- crew: sails and rudder take time, that is where the weight comes from
	local wanted = clamp(input.sail, 0, 3)
	s.sail = towards(s.sail, wanted, dt / ShipConfig.SailLag)
	s.rudder += (clamp(input.rudder, -1, 1) - s.rudder) * (1 - exp(-dt / hull.rudderLag))
	s.brace = towards(s.brace, input.brace and 1 or 0, dt / ShipConfig.Combat.BraceFrom)

	-- the hull on the water: four pairs of points, each pushed up by how deep it sits
	local halfL, halfB = hull.length * 0.42, hull.beam * 0.36
	local n = C.Stations
	local lift, pitchPush, rollPush, wet, bowSlam = 0, 0, 0, 0, 0
	local rest = hull.draft
	local foot = -rest * (1 - C.Sit)
	local lowest = math.huge
	for i = 1, n do
		local along = -1 + 2 * (i - 1) / (n - 1) -- -1 at the bow
		local pz = along * halfL
		for side = -1, 1, 2 do
			local px = side * halfB
			local wx, wy, wz = ShipSim.toWorld(s, px, foot, pz)
			local depth = sea.height(wx, wz, t) - wy
			local push = clamp(depth / rest, 0, 2.6)
			local v = s.vy - s.vp * along * halfL + s.vr * side * halfB
			if push > 0 then
				wet += 1
				if i == 1 and v < 0 and depth < rest * 1.4 then
					bowSlam = max(bowSlam, -v)
				end
			end
			lift += push
			pitchPush -= push * along
			rollPush += push * side
			local floor = sea.ground(wx, wz)
			lowest = min(lowest, wy - floor)
		end
	end
	local points = 2 * n
	wet /= points
	s.wet = wet

	-- damping works against the water, not against the world, so a ship rides a swell instead of dragging behind it
	local h0 = sea.height(s.x, s.z, t)
	local rise = (h0 - sea.height(s.x, s.z, t - dt)) / dt
	local fx, fz = ShipSim.forward(s.yaw)
	local rx, rz = -fz, fx
	local ahead = sea.height(s.x + fx * halfL * 0.5, s.z + fz * halfL * 0.5, t)
	local astern = sea.height(s.x - fx * halfL * 0.5, s.z - fz * halfL * 0.5, t)
	local slopeF = (ahead - astern) / halfL
	rise += slopeF * s.u -- the ship runs into the slope
	s.vy += (g * (lift / points * C.Buoyancy - 1) - (s.vy - rise) * C.HeaveDamping * wet * 2) * dt
	local inertia = 0.34 -- radius of gyration squared over half length squared
	s.vp += (g * pitchPush / points / (halfL * inertia * 2.2) - s.vp * C.PitchDamping * (0.35 + wet)) * dt
	local windLean = 0
	local offBow = math.acos(clamp(-(wind.x * fx + wind.z * fz), -1, 1))
	local set = stage(s.sail, "set") * (mods.sails or 1)
	windLean = (wind.x * rx + wind.z * rz) * C.HeelWind * set * wind.strength
	local lean = -windLean + clamp(s.u * s.r * C.HeelTurn, -0.2, 0.2) * -1
	-- roll is softer than pitch: the points give the wave's slope, the lean moves the rest position
	local list = (mods.list or 0) * (g / (rest * 2.4) + 0.77) -- the push that holds a flooded hull at that angle
	s.vr += (g * rollPush / points / (halfB * 2.4) + list + (lean - s.roll * 0.35) * 2.2 - s.vr * C.RollDamping * (0.35 + wet)) * dt

	-- slam: the bow falls into the next wave
	s.slam = max(0, s.slam - dt * 2.5)
	if bowSlam > C.SlamSpeed then
		local hit = clamp((bowSlam - C.SlamSpeed) / C.SlamSpeed, 0, 1)
		if hit > s.slam + 0.15 then
			s.u *= 1 - C.SlamLoss * hit
			s.slam = hit
		end
	end

	-- way: the wind's push against drag, plus the pull of the wave face
	local power = hull.speed * stage(s.sail, "speed") * windShare(offBow) * (0.75 + 0.25 * min(wind.strength, 1.5))
	power *= (mods.speed or 1) * (mods.sails or 1)
	power *= 1 - (1 - ShipConfig.Combat.BraceSpeed) * s.brace
	local grip = wet > 0.4 and 1 or C.AirDrag
	local rate = power > s.u and hull.accel or hull.drag * (1 + (mods.drag or 0))
	s.u += (power - s.u) * rate * grip * dt
	-- a climb slows her to a crawl but never throws her back
	local pull = slopeF > 0 and clamp(s.u / (hull.speed * 0.4), 0, 1) or 1
	s.u -= slopeF * g * C.SlopePull * grip * pull * dt * 0.35
	s.u -= abs(s.r) * s.u * 0.22 * dt -- turning scrubs speed

	-- rudder: needs way to bite; heavy to start, heavy to stop
	local bite = clamp(s.u / (hull.speed * 0.22), -0.4, 1)
	local turn = -s.rudder * hull.turn * stage(s.sail, "turn") * max(bite, 0.18) * (mods.turn or 1)
	s.r += (turn - s.r) * (1 - exp(-dt / hull.turnLag))
	-- a wave on the quarter pushes the head round a little
	local cross = (sea.height(s.x + rx * halfB, s.z + rz * halfB, t) - sea.height(s.x - rx * halfB, s.z - rz * halfB, t)) / (2 * halfB)
	s.r += cross * 0.05 * dt * wet

	-- in a turn the hull keeps some of its old way and slides
	s.w += (s.u * s.r * 0.9 - cross * g * 0.10 - s.w * hull.sway) * dt

	-- sand: the keel drags; on a falling tide the ship is simply left there
	s.aground = false
	if lowest < 0 then
		s.aground = true
		local dig = min(-lowest, 3)
		local keep = exp(-C.GroundGrip * dig * dt)
		s.u *= keep
		s.w *= keep
		s.r *= keep
		s.vy += g * dig * 1.6 * dt
		s.vy *= exp(-6 * dt)
		s.vp *= exp(-3 * dt)
		s.vr *= exp(-3 * dt)
	end

	local cx, cz = 0, 0
	if sea.current then
		cx, cz = (sea.current :: any)(s.x, s.z, t)
		cx *= s.aground and 0 or 1
		cz *= s.aground and 0 or 1
	end
	s.x += (fx * s.u + rx * s.w + cx) * dt
	s.z += (fz * s.u + rz * s.w + cz) * dt
	s.y += s.vy * dt
	s.yaw += s.r * dt
	s.pitch = clamp(s.pitch + s.vp * dt, -1, 1)
	s.roll = clamp(s.roll + s.vr * dt, -C.Capsize, C.Capsize)
end

-- What the server sends ten times a second: 15 numbers. mods travel only when they change.
function ShipSim.pack(s: State): { number }
	return { s.t, s.x, s.y, s.z, s.yaw, s.pitch, s.roll, s.u, s.w, s.vy, s.r, s.vp, s.vr, s.sail, s.rudder }
end

function ShipSim.unpack(s: State, p: { number })
	s.t, s.x, s.y, s.z, s.yaw, s.pitch, s.roll = p[1], p[2], p[3], p[4], p[5], p[6], p[7]
	s.u, s.w, s.vy, s.r, s.vp, s.vr, s.sail, s.rudder = p[8], p[9], p[10], p[11], p[12], p[13], p[14], p[15]
end

function ShipSim.speed(s: State): number
	return sqrt(s.u * s.u + s.w * s.w)
end

return ShipSim
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipGunnery', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: aiming, volleys, bolt flight and what a bolt meets. Pure maths, no instances.
-- Dependencies: ShipConfig, ShipSim.
-- Public: .mounts(hull, battery), .aim(state, battery, yaw, pitch), .volley(state, battery, yaw, pitch, seed, weapon?),
--         .at(shot, t), .preview(...), .hitShip(shot, t0, t1, state), .allowed(state, battery, yaw, pitch).
--
-- Bolts are not parts. A shot is a start, a velocity and a time; the server walks
-- it against the ships' hull boxes, and every client draws the same path by itself.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")

local sin, cos, rad, clamp, abs, min, max = math.sin, math.cos, math.rad, math.clamp, math.abs, math.min, math.max

export type Shot = {
	x: number, y: number, z: number, vx: number, vy: number, vz: number,
	g: number, born: number, weapon: string, mount: number,
}

local ShipGunnery = {}

-- where a battery looks, in ship yaw: 0 is the bow, positive to port (like Roblox yaw)
ShipGunnery.Facing = { port = math.pi / 2, starboard = -math.pi / 2, fore = 0, aft = math.pi, swivel = 0, waist = 0 } :: { [string]: number }

-- the mount places of a battery in ship space, bow first
function ShipGunnery.mounts(hullId: string, battery: string): { { x: number, y: number, z: number } }
	local hull = ShipConfig.hull(hullId)
	local b = hull.batteries[battery]
	local list: { { x: number, y: number, z: number } } = {}
	if not b then
		return list
	end
	for i = 1, b.count do
		local k = b.count > 1 and (i - 1) / (b.count - 1) or 0.5
		local z = b.from + (b.to - b.from) * k
		local x = 0
		if battery == "port" then
			x = -hull.beam * 0.5
		elseif battery == "starboard" then
			x = hull.beam * 0.5
		elseif battery == "swivel" and b.count > 1 then
			x = (i % 2 == 0 and 1 or -1) * hull.beam * 0.42
		elseif battery == "fore" and b.count > 1 then
			x = (i == 1 and -1 or 1) * 2.4
		end
		list[i] = { x = x, y = b.y, z = z }
	end
	return list
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- Clamp an aim to what the battery can reach. yaw and pitch are in the ship's own space.
function ShipGunnery.aim(hullId: string, battery: string, yaw: number, pitch: number): (number, number)
	local b = ShipConfig.hull(hullId).batteries[battery]
	local w = ShipConfig.weapon(b.weapon)
	local face = ShipGunnery.Facing[battery]
	local off = clamp(wrap(yaw - face), -rad(w.arc), rad(w.arc))
	return face + off, clamp(pitch, rad(w.pitch.min), rad(w.pitch.max))
end

-- Server side check of a client's aim: inside the arc, with a little room for lag.
function ShipGunnery.allowed(hullId: string, battery: string, yaw: number, pitch: number): boolean
	if yaw ~= yaw or pitch ~= pitch or abs(yaw) > 10 or abs(pitch) > 2 then
		return false
	end
	local y, p = ShipGunnery.aim(hullId, battery, yaw, pitch)
	local slack = rad(ShipConfig.Net.AimTolerance)
	return abs(wrap(yaw - y)) <= slack and abs(pitch - p) <= slack
end

-- one shot from one mount: ship-space aim carried through the ship's pose at that moment, plus the ship's own way
local function shot(s: ShipSim.State, w: ShipConfig.Weapon, id: string, m, yaw: number, pitch: number, born: number, i: number): Shot
	local x, y, z = ShipSim.toWorld(s, m.x, m.y, m.z)
	local dx, dy, dz = -sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)
	-- the crew levels the bows: half of the roll is taken out, so a broadside is timed on the wave but not thrown at the sky
	local half = ShipSim.copy(s)
	half.roll *= 0.5
	half.pitch *= 0.5
	local tx, ty, tz = ShipSim.toWorld(half, dx, dy, dz)
	local fx, fz = ShipSim.forward(s.yaw)
	local v = w.speed
	return {
		x = x, y = y, z = z,
		vx = (tx - s.x) * v + fx * s.u, vy = (ty - s.y) * v, vz = (tz - s.z) * v + fz * s.u,
		g = w.gravity, born = born, weapon = id, mount = i,
	}
end

-- A whole volley, rolling from bow to stern. Same seed, same spread, on every machine.
-- `weapon` loads something else on the same mounts (oil bolts in the rib bows).
function ShipGunnery.volley(s: ShipSim.State, battery: string, yaw: number, pitch: number, seed: number, weapon: string?): { Shot }
	local id = weapon or ShipConfig.hull(s.hull).batteries[battery].weapon
	local w = ShipConfig.weapon(id)
	local yy, pp = ShipGunnery.aim(s.hull, battery, yaw, pitch)
	local list = {}
	for i, m in ShipGunnery.mounts(s.hull, battery) do
		-- small own generator: math.random differs between machines
		local a = (sin((seed + i) * 127.1) * 43758.5453) % 1
		local c = (sin((seed + i) * 311.7) * 43758.5453) % 1
		local sp = rad(w.spread)
		list[i] = shot(s, w, id, m, yy + (a - 0.5) * sp, pp + (c - 0.5) * sp, s.t + (i - 1) * w.stagger, i)
	end
	return list
end

function ShipGunnery.at(p: Shot, t: number): (number, number, number)
	local k = max(0, t - p.born)
	return p.x + p.vx * k, p.y + p.vy * k - 0.5 * p.g * k * k, p.z + p.vz * k
end

-- The aim (ship space) that carries a bolt from `s` to a moving ship: for NPC gunners. `rise` is the height on her hull.
function ShipGunnery.lay(s: ShipSim.State, target: ShipSim.State, weapon: string, rise: number): (number, number, number)
	local w = ShipConfig.weapon(weapon)
	local fx, fz = ShipSim.forward(target.yaw)
	local mx, mz = ShipSim.forward(s.yaw)
	local dx, dz, gap, time = 0, 0, 1, 0
	for _ = 1, 3 do -- three rounds are enough: the ships are slow against a bolt
		dx = target.x + (fx * target.u - mx * s.u) * time - s.x
		dz = target.z + (fz * target.u - mz * s.u) * time - s.z
		gap = max(1, math.sqrt(dx * dx + dz * dz))
		time = gap / w.speed
	end
	return wrap(math.atan2(-dx, -dz) - s.yaw), math.atan((0.5 * w.gravity * time * time + target.y + rise - s.y - 5.6) / gap), gap
end

-- The aiming arc: where the middle of the volley will come down on the water. Fills `out` with points, returns how many.
function ShipGunnery.preview(s: ShipSim.State, battery: string, yaw: number, pitch: number, height: (number, number, number) -> number, out: { any }, make: (number, number, number) -> any): number
	local b = ShipConfig.hull(s.hull).batteries[battery]
	local w = ShipConfig.weapon(b.weapon)
	local yy, pp = ShipGunnery.aim(s.hull, battery, yaw, pitch)
	local mounts = ShipGunnery.mounts(s.hull, battery)
	local p = shot(s, w, b.weapon, mounts[math.ceil(#mounts / 2)], yy, pp, s.t, 0)
	local n = 0
	for i = 0, 60 do
		local t = s.t + i * 0.06
		local x, y, z = ShipGunnery.at(p, t)
		n += 1
		out[n] = make(x, y, z)
		if y < height(x, z, t) then
			break
		end
	end
	return n
end

-- First hull box crossed between two moments, in the target's ship space (its pose is taken as still for one short step).
-- Returns section id, the place in ship space, the time share of the step, or nil.
function ShipGunnery.hitShip(p: Shot, t0: number, t1: number, target: ShipSim.State): (string?, number, number, number, number)
	local ax, ay, az = ShipSim.toShip(target, ShipGunnery.at(p, t0))
	local bx, by, bz = ShipSim.toShip(target, ShipGunnery.at(p, t1))
	local best, bestK = nil, 2
	for _, box in ShipConfig.hull(target.hull).sections do
		local lo, hi = 0, 1
		local ok = true
		local a: { number }, d: { number } = { ax, ay, az }, { bx - ax, by - ay, bz - az }
		local mn, mx = { box.min.x, box.min.y, box.min.z }, { box.max.x, box.max.y, box.max.z }
		for axis = 1, 3 do
			if abs(d[axis]) < 1e-6 then
				if a[axis] < mn[axis] or a[axis] > mx[axis] then
					ok = false
					break
				end
			else
				local k0, k1 = (mn[axis] - a[axis]) / d[axis], (mx[axis] - a[axis]) / d[axis]
				if k0 > k1 then
					k0, k1 = k1, k0
				end
				lo, hi = max(lo, k0), min(hi, k1)
				if lo > hi then
					ok = false
					break
				end
			end
		end
		if ok and lo < bestK then
			best, bestK = box.id, lo
		end
	end
	if not best then
		return nil, 0, 0, 0, 0
	end
	local k = bestK
	return best, ax + (bx - ax) * k, ay + (by - ay) * k, az + (bz - az) * k, k
end

return ShipGunnery
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipDamage', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what hits do to a ship: sections, leaks, fire, sails, weak points, crippled, sinking. Pure rules, no instances.
-- Dependencies: ShipConfig.
-- Public: ShipDamage.new(hullId, stats?), .hit(d, hit, t), .weakPoint(d, index, amount, t), .wave(d, slope, bearing, t), .tick(d, dt, t), .mend(d), .repair(d, share), .flags(d), .mods(d, out).

local ShipConfig = require("./ShipConfig")
local C = ShipConfig.Combat

local clamp, max, min = math.clamp, math.max, math.min

export type Hit = {
	amount: number, kind: string, -- bolt, fire, harpoon, ram, grip, tail, jaw, wave
	section: string?, brace: number?, sail: number?, burn: number?,
	side: number?, -- 1 = struck on starboard, -1 on port
}
export type Damage = {
	hull: string, health: number, maxHealth: number, sails: number, maxSails: number,
	sections: { [string]: number }, share: number, leaks: number, burning: number,
	openUntil: number, volley: number, volleyAt: number, lastHit: number,
	side: number, crippled: boolean,
	mast: boolean, wreck: number, -- the main mast stands; seconds a broken one still hangs alongside
	mastSide: number, creak: number?, -- when the groaning mast gives way
	sinkingAt: number?, stats: { [string]: number },
}

-- how much a brace takes off, as a share of BraceCut
local BRACED: { [string]: number } = { bolt = 1, fire = 0.5, harpoon = 0, ram = 0.8, grip = 0, tail = 1, jaw = 0.4, wave = 1.2 }

local ShipDamage = {}

function ShipDamage.new(hullId: string, stats: { [string]: number }?): Damage
	local hull = ShipConfig.hull(hullId)
	local st: { [string]: number } = stats or {}
	local health = hull.hullHealth * (st.hullHealth or 1)
	local sails = hull.sailHealth * (st.sailHealth or 1)
	local sections = {}
	for _, box in hull.sections do
		sections[box.id] = 1
	end
	return {
		hull = hullId, health = health, maxHealth = health, sails = sails, maxSails = sails,
		sections = sections, share = 1.6 / #hull.sections, leaks = 0, burning = 0,
		openUntil = 0, volley = 0, volleyAt = -10, lastHit = -1000,
		side = 1, crippled = false, mast = true, wreck = 0, mastSide = 1, sinkingAt = nil, stats = st,
	}
end

local function countLeaks(d: Damage)
	d.leaks = 0
	for _, share in d.sections do
		if share < C.LeakFrom then
			d.leaks += 1
		end
	end
end

local function breakMast(d: Damage)
	-- it falls to the side the blows came from
	d.mast, d.creak, d.wreck, d.mastSide = false, nil, C.MastWreck, d.side
end

-- slowly: eaten away by fire or leaks, not struck.
local function lose(d: Damage, amount: number, t: number, slowly: boolean?)
	d.health = max(0, d.health - amount)
	if not d.crippled and d.health <= d.maxHealth * C.Crippled then
		d.crippled = true
	end
	if d.mast and (d.health <= d.maxHealth * C.MastHealth or d.sails <= d.maxSails * C.MastSails) then
		if slowly then
			d.creak = d.creak or t + C.MastCreak -- so that nobody wonders why it falls
		else
			breakMast(d)
		end
	end
	if d.health <= 0 and not d.sinkingAt then
		d.sinkingAt = t
	end
end

-- Returns the damage really taken.
function ShipDamage.hit(d: Damage, hit: Hit, t: number): number
	if d.sinkingAt then
		return 0
	end
	local cut = clamp(C.BraceCut * (BRACED[hit.kind] or 1) * (hit.brace or 0) * (d.stats.brace or 1), 0, 0.92)
	local taken = max(0, hit.amount) * (1 - cut)
	local section = hit.section
	if section and d.sections[section] then
		d.sections[section] = max(0, d.sections[section] - taken / (d.maxHealth * d.share))
		countLeaks(d)
	end
	d.sails = max(0, d.sails - (hit.sail or 0) * (1 - cut))
	d.burning = max(d.burning, hit.burn or 0)
	d.lastHit = t
	if hit.side and hit.side ~= 0 then
		d.side = hit.side
	end
	if hit.kind == "bolt" then
		-- several bolts of one volley together tear the planking open: a weak point shows
		if t - d.volleyAt > 1.2 then
			d.volley = 0
		end
		d.volleyAt = t
		d.volley += taken
		if d.volley > d.maxHealth * 0.06 then
			d.openUntil = t + C.WeakPointOpen
		end
	end
	lose(d, taken, t)
	return taken
end

function ShipDamage.weakPoint(d: Damage, amount: number, t: number): number
	if d.sinkingAt or t > d.openUntil then
		return 0
	end
	local taken = amount * C.WeakPointFactor
	lose(d, taken, t)
	d.lastHit = t
	return taken
end

-- A breaking wave. bearing: 0 = on the bow or stern, 1 = square on the side. Taken bow on, it only soaks the crew.
function ShipDamage.wave(d: Damage, slope: number, bearing: number, brace: number, t: number): number
	local over = slope * bearing - C.WaveFrom
	if over <= 0 then
		return 0
	end
	return ShipDamage.hit(d, { amount = C.WaveDamage * min(over / 0.3, 1.5) * (d.stats.waveDamage or 1), kind = "wave", brace = brace }, t)
end

-- closing: studs/s along the line between the ships. Returns damage to the target, damage to the rammer.
function ShipDamage.ram(closing: number, ramStat: number): (number, number)
	local over = max(0, closing - C.RamFrom)
	local dealt = over * C.RamFactor * 4 * ramStat
	return dealt, dealt * C.RamSelf / ramStat
end

function ShipDamage.tick(d: Damage, dt: number, t: number)
	if d.sinkingAt then
		return
	end
	if d.creak and t >= d.creak then
		breakMast(d)
	end
	if not d.crippled then
		d.wreck = max(0, d.wreck - dt) -- a crippled crew has other things to do than cut it loose
	end
	if d.burning > 0 then
		d.burning = max(0, d.burning - dt)
		d.sails = max(0, d.sails - 4 * dt)
		lose(d, 12 * dt, t, true)
	end
	if d.leaks > 0 then
		-- leaks alone cripple a ship but never sink it: the crew can always still fight for it
		local floor = d.maxHealth * C.Crippled * 0.5
		local loss = d.leaks * C.Flood * (d.stats.flood or 1) * dt
		if d.health > floor then
			lose(d, min(loss, d.health - floor), t, true)
		end
	end
end

-- Closes the leaks without healing the hull.
function ShipDamage.mend(d: Damage)
	for id, share in d.sections do
		d.sections[id] = max(share, C.LeakFrom)
	end
	countLeaks(d)
end

function ShipDamage.repair(d: Damage, share: number)
	if d.sinkingAt then
		return
	end
	d.health = min(d.maxHealth, d.health + d.maxHealth * share)
	d.sails = min(d.maxSails, d.sails + d.maxSails * share)
	for id, v in d.sections do
		d.sections[id] = min(1, v + share)
	end
	countLeaks(d)
	d.burning = 0
	d.crippled = d.health <= d.maxHealth * C.Crippled
	if d.health > d.maxHealth * C.MastHealth and d.sails > d.maxSails * C.MastSails then
		d.mast, d.creak, d.wreck = true, nil, 0
	end
end

-- What everyone can see of it, as one number for the wire: 1 burning, 2 mast gone, 4 the wreck hangs alongside, 8 dead in the water, 16 it fell to port, 32 it groans and will fall.
function ShipDamage.flags(d: Damage): number
	return (d.burning > 0 and 1 or 0) + (d.mast and 0 or 2) + (d.wreck > 0 and 4 or 0) + (d.crippled and 8 or 0) + (d.mastSide < 0 and 16 or 0) + (d.creak and 32 or 0)
end

-- What the damage does to the sailing, for ShipSim's mods.
function ShipDamage.mods(d: Damage, out: { [string]: number })
	out.sails = 0.45 + 0.55 * d.sails / d.maxSails
	local way, list = 1, 0
	if d.crippled then
		way, list = C.CrippledSpeed, C.CrippledList -- she lies over and is as good as dead in the water
	elseif d.wreck > 0 then
		way, list = C.WreckSpeed, C.WreckList -- the broken mast hangs alongside and drags
	elseif not d.mast then
		way = C.MastSpeed
	end
	out.speed = (d.stats.speed or 1) * way
	out.list = -list * (d.mast and d.side or d.mastSide) -- towards the fallen mast
	out.turn = (d.stats.turn or 1) * (0.6 + 0.4 * (d.sections.stern or 1)) * (d.mast and 1 or C.MastTurn)
	out.drag = d.leaks * 0.25
end

return ShipDamage
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipWorld', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every ship on the sea and what they do to each other: helm, volleys, hits, rams, waves, boarding, sinking. The rules, no instances.
-- Dependencies: ShipConfig, ShipSim, ShipGunnery, ShipDamage; a sea, a wind and an event sink are passed in.
-- Public: ShipWorld.new(sea, wind, emit) with :spawn, :remove, :setHelm, :input, :fire, :step, :near, :damage, :push, :hold, :release, :repair, :tether, :untether, :lash, :claim, :unlash, :ownerLeft, :ownerBack.
--
-- ShipService (server) is a thin shell round this file. It has no Roblox calls, so
-- the offline tests play whole fights on the same code the server runs.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")
local ShipGunnery = require("./ShipGunnery")
local ShipDamage = require("./ShipDamage")

local Combat, Net, Sim = ShipConfig.Combat, ShipConfig.Net, ShipConfig.Sim
local clamp, abs, sqrt, min, max = math.clamp, math.abs, math.sqrt, math.min, math.max

export type Who = any -- a Player on the server, a plain name offline
export type Ship = {
	id: number, hull: string, state: ShipSim.State, damage: ShipDamage.Damage,
	owner: Who?, helm: Who?, crew: { [Who]: boolean }, captain: ((Ship, number) -> ())?,
	input: ShipSim.Input, ready: { [string]: number }, holds: { [any]: { slow: number, till: number } },
	still: boolean, lashed: number?, base: { [string]: number }, line: { to: any, pull: () -> number, where: () -> (number?, number?), till: number }?, ramAt: number, waveAt: number, left: number?, stats: { [string]: number },
}
export type Flying = { shot: ShipGunnery.Shot, from: number }
export type World = any

local ShipWorld = {}
ShipWorld.__index = ShipWorld

local LONGEST = 5 -- seconds a bolt lives if it meets nothing

function ShipWorld.new(sea: ShipSim.Sea, wind: () -> ShipSim.Wind, emit: (name: string, ...any) -> ()): World
	return setmetatable({ sea = sea, wind = wind, emit = emit, ships = {}, shots = {}, nextId = 1, t = nil,
		meets = nil, -- optional (shot, t0, t1, fromId) -> boolean: something that is no ship, such as a leviathan, stopped the bolt
	}, ShipWorld)
end

function ShipWorld.spawn(self: World, hullId: string, x: number, z: number, yaw: number, t: number, opts: any?): Ship
	local o = opts or {}
	local state = ShipSim.new(hullId, x, z, yaw, self.t or t)
	state.y = self.sea.height(x, z, state.t)
	local ship: Ship = {
		id = self.nextId, hull = hullId, state = state, damage = ShipDamage.new(hullId, o.stats),
		owner = o.owner, helm = nil, crew = {}, captain = o.captain,
		input = { sail = 0, rudder = 0, brace = false }, ready = {}, holds = {},
		base = table.clone(o.stats or {}), still = false, lashed = nil, line = nil, ramAt = -10, waveAt = -10, left = nil, stats = o.stats or {},
	}
	self.nextId += 1
	self.ships[ship.id] = ship
	self.emit("spawned", ship)
	return ship
end

-- The captain's boons on top of the ship's own fittings: { [stat] = multiplier }, or nil for none.
function ShipWorld.setBoons(self: World, id: number, boons: { [string]: number }?)
	local ship = self.ships[id]
	if not ship then
		return
	end
	local stats: { [string]: number } = table.clone(ship.base)
	for stat, by in boons or {} do
		stats[stat] = (stats[stat] or 1) * by
	end
	local d, hull = ship.damage, ShipConfig.hull(ship.hull)
	local health, sails = hull.hullHealth * (stats.hullHealth or 1), hull.sailHealth * (stats.sailHealth or 1)
	-- the share of damage stays, so a boon neither heals nor hurts
	d.health, d.maxHealth = d.health / d.maxHealth * health, health
	d.sails, d.maxSails = d.sails / d.maxSails * sails, sails
	ship.stats, d.stats = stats, stats
end

-- Skills of the sea goddess that work on a ship. "gust": full sails at once. "mend": the leaks close.
function ShipWorld.skill(self: World, id: number, key: string): boolean
	local ship = self.ships[id]
	if not ship or ship.damage.sinkingAt or ship.damage.crippled then
		return false
	end
	if key == "gust" then
		ship.input.sail, ship.state.sail = 3, 3
		return true
	elseif key == "mend" then
		ShipDamage.mend(ship.damage)
		return true
	end
	return false
end

function ShipWorld.remove(self: World, id: number, why: string)
	local ship = self.ships[id]
	if not ship then
		return
	end
	self:unlash(id)
	self.ships[id] = nil
	self.emit("removed", ship, why)
end

---------------------------------------------------------------------- the helm

-- who = nil frees the wheel. Only the owner's crew takes it, and a captured or sinking ship has no helm.
function ShipWorld.setHelm(self: World, id: number, who: Who?): (boolean, string?)
	local ship = self.ships[id]
	if not ship then
		return false, "gone"
	end
	if who == nil then
		ship.helm = nil
		ship.input.rudder, ship.input.brace = 0, false -- the sails stay as they are; the wheel comes back to the middle
		return true, nil
	end
	if ship.damage.sinkingAt then
		return false, "sinking"
	end
	if ship.helm and ship.helm ~= who then
		return false, "taken"
	end
	if ship.owner ~= who and not ship.crew[who] then
		return false, "not crew"
	end
	ship.helm = who
	return true, nil
end

local function number(v: any): boolean
	return type(v) == "number" and v == v and abs(v) < 1e6
end

-- Everything a client may say about how the ship moves. Anything odd is dropped.
function ShipWorld.input(self: World, id: number, who: Who, sail: any, rudder: any, brace: any): boolean
	local ship = self.ships[id]
	if not ship or ship.helm ~= who or not number(sail) or not number(rudder) then
		return false
	end
	ship.input.sail = clamp(math.round(sail), 0, 3)
	ship.input.rudder = clamp(rudder, -1, 1)
	ship.input.brace = brace == true
	return true
end

---------------------------------------------------------------------- weapons

-- battery: a key of the hull's batteries. yaw and pitch: the aim in the ship's own space. Returns the volley or nil and why not.
function ShipWorld.fire(self: World, id: number, who: Who?, battery: any, yaw: any, pitch: any, weapon: string?): (any, string?)
	local ship = self.ships[id]
	if not ship or type(battery) ~= "string" or not number(yaw) or not number(pitch) then
		return nil, "bad request"
	end
	local b = ShipConfig.hull(ship.hull).batteries[battery]
	if not b then
		return nil, "no such battery"
	end
	if who and ship.helm ~= who then
		return nil, "not at the wheel"
	end
	if ship.damage.sinkingAt or ship.lashed or ship.damage.crippled and not ship.owner then
		return nil, "out of the fight"
	end
	if ship.input.brace then
		return nil, "bracing"
	end
	local t = ship.state.t
	if t < (ship.ready[battery] or 0) - Net.FireTolerance then
		return nil, "loading"
	end
	if not ShipGunnery.allowed(ship.hull, battery, yaw, pitch) then
		return nil, "outside the arc"
	end
	local kind = weapon == "OilBolt" and (battery == "port" or battery == "starboard") and "OilBolt" or b.weapon
	local w = ShipConfig.weapon(kind)
	ship.ready[battery] = t + w.reload * (ship.stats.reload or 1)
	local seed = math.floor(t * 30) % 100000 + ship.id
	local shots = ShipGunnery.volley(ship.state, battery, yaw, pitch, seed, kind)
	for _, shot in shots do
		table.insert(self.shots, { shot = shot, from = ship.id })
	end
	self.emit("fired", ship, battery, yaw, pitch, seed, kind, shots)
	return shots
end

-- Tells everyone when a ship loses her mast, is crippled or starts to sink, whatever did it: a bolt, a leak, the fire or a wave.
local function tellFate(self: World, ship: Ship, wasMast: boolean, wasCrippled: boolean, wasSinking: number?, by: number?)
	local d = ship.damage
	if wasMast and not d.mast then
		self.emit("mast", ship, d.mastSide, ship.state.t)
	end
	if d.crippled and not wasCrippled then
		self.emit("crippled", ship, by)
	end
	if d.sinkingAt and not wasSinking then
		self:setHelm(ship.id, nil)
		self:unlash(ship.id)
		self.emit("sinking", ship, by)
	end
end

local function hurt(self: World, ship: Ship, hit: ShipDamage.Hit, by: number?): number
	local d = ship.damage
	local wasMast, wasCrippled, wasSinking = d.mast, d.crippled, d.sinkingAt
	hit.brace = ship.state.brace
	local taken = ShipDamage.hit(d, hit, ship.state.t)
	tellFate(self, ship, wasMast, wasCrippled, wasSinking, by)
	return taken
end

local function flyShots(self: World, t0: number, t1: number)
	local shots = self.shots
	for i = #shots, 1, -1 do
		local f = shots[i]
		local p = f.shot
		local over = t1 - p.born > LONGEST
		if not over and t1 > p.born then
			local x, y, z = ShipGunnery.at(p, t1)
			for id, ship in self.ships do
				local reach = ShipConfig.hull(ship.hull).length * 0.5 + 14
				if id ~= f.from and abs(ship.state.x - x) < reach and abs(ship.state.z - z) < reach then
					local section, sx, sy, sz, k = ShipGunnery.hitShip(p, max(t0, p.born), t1, ship.state)
					if section then
						local w = ShipConfig.weapon(p.weapon)
						local from = self.ships[f.from]
						local taken = hurt(self, ship, {
							amount = w.damage * (from and from.stats.damage or 1), side = math.sign(sx), kind = w.kind == "tether" and "harpoon" or w.burn and "fire" or "bolt",
							section = section, sail = w.sailDamage, burn = w.burn,
						}, f.from)
						self.emit("hit", ship, section, sx, sy, sz, taken, p, t0 + (t1 - t0) * k, f.from)
						if w.hold and from and not ship.damage.sinkingAt then
							self:tether(f.from, id, function()
								return 0.5
							end, function()
								local prey = self.ships[id]
								if not prey then
									return nil, nil
								end
								return prey.state.x, prey.state.z
							end)
						end
						over = true
						break
					end
				end
			end
			if not over and self.meets and self.meets(p, max(t0, p.born), t1, f.from) then
				over = true
			end
			if not over and y < self.sea.height(x, z, t1) then
				self.emit("splash", x, z, p, t1)
				over = true
			end
		end
		if over then
			shots[i] = shots[#shots]
			shots[#shots] = nil
		end
	end
end

---------------------------------------------------------------------- hull against hull

-- Ships are three circles along the keel: cheap, and right enough for a shove or a ram.
local function circles(s: ShipSim.State, hull: ShipConfig.Hull, i: number): (number, number, number)
	local fx, fz = ShipSim.forward(s.yaw)
	local along = (i - 2) * hull.length * 0.33
	return s.x + fx * along, s.z + fz * along, hull.beam * 0.52
end

local function touch(self: World, a: Ship, b: Ship)
	local ha, hb = ShipConfig.hull(a.hull), ShipConfig.hull(b.hull)
	local dx, dz = b.state.x - a.state.x, b.state.z - a.state.z
	local far = (ha.length + hb.length) * 0.5
	if dx * dx + dz * dz > far * far then
		return
	end
	local deepest, nx, nz, at = 0, 0, 0, 0
	for i = 1, 3 do
		local ax, az, ar = circles(a.state, ha, i)
		for k = 1, 3 do
			local bx, bz, br = circles(b.state, hb, k)
			local ox, oz = bx - ax, bz - az
			local d = sqrt(ox * ox + oz * oz)
			local over = ar + br - d
			if over > deepest and d > 0.01 then
				deepest, nx, nz, at = over, ox / d, oz / d, k
			end
		end
	end
	if deepest <= 0 then
		return
	end
	local ma, mb = ha.mass, hb.mass
	local share = mb / (ma + mb)
	a.state.x -= nx * deepest * share
	a.state.z -= nz * deepest * share
	b.state.x += nx * deepest * (1 - share)
	b.state.z += nz * deepest * (1 - share)
	local fax, faz = ShipSim.forward(a.state.yaw)
	local fbx, fbz = ShipSim.forward(b.state.yaw)
	local va, vb = (fax * nx + faz * nz) * a.state.u, (fbx * nx + fbz * nz) * b.state.u
	local closing = va - vb
	if closing <= 0 then
		return
	end
	-- the one that points at the other and brings the speed is the rammer
	local rammer, target, sign = a, b, 1
	if -(fbx * nx + fbz * nz) * b.state.u > va then
		rammer, target, sign = b, a, -1
	end
	local t = a.state.t
	if t - rammer.ramAt > 1.5 and closing > Combat.RamFrom and not a.lashed and not b.lashed then
		rammer.ramAt = t
		local dealt, back = ShipDamage.ram(closing, rammer.stats.ram or 1)
		local section = at == 1 and "stern" or at == 3 and "bow" or "waist"
		hurt(self, target, { amount = dealt, kind = "ram", section = section }, rammer.id)
		hurt(self, rammer, { amount = back, kind = "ram", section = "bow" }, target.id)
		self.emit("rammed", rammer, target, closing)
		target.state.vr += sign * clamp(closing * 0.012, 0, 0.5)
	end
	a.state.u -= (fax * nx + faz * nz) * closing * share * 0.9
	b.state.u += (fbx * nx + fbz * nz) * closing * (1 - share) * 0.9
end

---------------------------------------------------------------------- one step of the whole sea

local mods: { [string]: number } = {}

-- The harpoon's line. Slack does nothing; taut, it draws the lighter end to the heavier and drags the bow round.
local function tow(self: World, ship: Ship, dt: number)
	local line, s = ship.line :: any, ship.state
	local x, z = line.where()
	if not x or s.t > line.till or ship.damage.sinkingAt then
		self:untether(ship.id, false)
		return
	end
	local dx, dz = x - s.x, z - s.z
	local gap = sqrt(dx * dx + dz * dz)
	local over = gap - Combat.LineLength
	if over <= 0 then
		return
	end
	if over > Combat.LineBreak then
		self:untether(ship.id, false)
		return
	end
	local force = clamp(over / Combat.LineBreak, 0, 1) * line.pull() * Combat.LinePull * dt
	local prey = type(line.to) == "number" and self.ships[line.to] or nil
	local own = ShipConfig.hull(ship.hull).mass
	local share = prey and ShipConfig.hull(prey.hull).mass / (own + ShipConfig.hull(prey.hull).mass) or 1
	local nx, nz = dx / gap, dz / gap
	local fx, fz = ShipSim.forward(s.yaw)
	s.u += (nx * fx + nz * fz) * force * share
	s.w += (nx * -fz + nz * fx) * force * share
	s.r += (nx * -fz + nz * fx) * -0.012 * force * share
	if prey then
		local p = prey.state
		local gx, gz = ShipSim.forward(p.yaw)
		p.u -= (nx * gx + nz * gz) * force * (1 - share)
		p.w -= (nx * -gz + nz * gx) * force * (1 - share)
	end
end

local function stepShip(self: World, ship: Ship, wind: ShipSim.Wind, dt: number)
	local s, d = ship.state, ship.damage
	if ship.captain and not d.sinkingAt and not d.crippled then
		ship.captain(ship, s.t)
	end
	ShipDamage.mods(d, mods)
	local slow = 0
	for holder, h in ship.holds do
		if h.till < s.t then
			ship.holds[holder] = nil
		else
			slow = max(slow, h.slow)
		end
	end
	local m = s.mods
	m.sails, m.drag, m.list = mods.sails, mods.drag, mods.list
	m.speed, m.turn = mods.speed * (1 - slow), mods.turn * (1 - slow)
	if ship.line then
		tow(self, ship, dt)
	end
	if d.sinkingAt then
		-- she settles by the stern, no longer steered and no longer lifted
		local k = clamp((s.t - d.sinkingAt) / Combat.SinkTime, 0, 1)
		ship.input.sail, ship.input.rudder, ship.input.brace = 0, 0, false
		ShipSim.step(s, ship.input, self.sea, wind, dt)
		local down = ShipWorld.sunk(ship.hull, k)
		s.y = self.sea.height(s.x, s.z, s.t) - down
		s.pitch += (0.32 * k - s.pitch) * dt * 0.6
		s.vy = 0
		return
	end
	if ship.lashed then
		ship.input.sail, ship.input.rudder, ship.input.brace = 0, 0, false
	end
	if ship.still then
		s.t += dt
		return
	end
	ShipSim.step(s, ship.input, self.sea, wind, dt)
	local wasMast, wasCrippled, wasSinking = d.mast, d.crippled, d.sinkingAt
	ShipDamage.tick(d, dt, s.t)

	-- a breaking wave square on the side
	if s.t - ship.waveAt > 3 then
		local hull = ShipConfig.hull(ship.hull)
		local fx, fz = ShipSim.forward(s.yaw)
		local r = hull.beam
		local gx = (self.sea.height(s.x + r, s.z, s.t) - self.sea.height(s.x - r, s.z, s.t)) / (2 * r)
		local gz = (self.sea.height(s.x, s.z + r, s.t) - self.sea.height(s.x, s.z - r, s.t)) / (2 * r)
		local slope = sqrt(gx * gx + gz * gz)
		if slope > Combat.WaveFrom then
			ship.waveAt = s.t
			local bearing = abs(gx * -fz + gz * fx) / slope
			local taken = ShipDamage.wave(d, slope, bearing, s.brace, s.t)
			if taken > 0 then
				self.emit("wave", ship, taken, bearing)
			end
		end
	end
	tellFate(self, ship, wasMast, wasCrippled, wasSinking)
end

-- studs a sinking hull has gone down, by the share of the sinking that is over: slow, then quick
function ShipWorld.sunk(hullId: string, k: number): number
	local hull = ShipConfig.hull(hullId)
	return (hull.deck + hull.length * 0.75) * k * k
end

-- Brings the world up to `now` in fixed steps. Returns the number of steps done.
function ShipWorld.step(self: World, now: number): number
	local dt = Sim.Step
	if not self.t then
		self.t = math.floor(now / dt) * dt
		for _, ship in self.ships do
			ship.state.t = self.t
		end
	end
	local steps = min(math.floor((now - self.t) / dt), Sim.MaxSteps * 5)
	for _ = 1, steps do
		local wind = self.wind()
		for _, ship in self.ships do
			stepShip(self, ship, wind, dt)
		end
		flyShots(self, self.t, self.t + dt)
		for id, a in self.ships do
			for id2, b in self.ships do
				if id2 > id and not a.damage.sinkingAt and not b.damage.sinkingAt then
					touch(self, a, b)
				end
			end
		end
		self.t += dt
		for id, ship in self.ships do
			local d = ship.damage
			if d.sinkingAt and self.t - d.sinkingAt > Combat.SinkTime then
				self:remove(id, "sunk")
			elseif ship.left and self.t - max(ship.left, d.lastHit) > Combat.CombatHold and not ship.helm then
				self:remove(id, "harbour")
			end
		end
	end
	if now - self.t > 1 then -- the server stood still: do not try to catch up
		self.t = math.floor(now / dt) * dt
		for _, ship in self.ships do
			ship.state.t = self.t
		end
	end
	return steps
end

---------------------------------------------------------------------- for the sea and the leviathans

function ShipWorld.near(self: World, x: number, z: number, radius: number): { any }
	local list = {}
	for id, ship in self.ships do
		local s = ship.state
		local dx, dz = s.x - x, s.z - z
		if dx * dx + dz * dz <= radius * radius then
			local hull = ShipConfig.hull(ship.hull)
			table.insert(list, {
				id = id, hull = ship.hull, x = s.x, z = s.z, yaw = s.yaw, speed = s.u, length = hull.length, beam = hull.beam,
				crew = ship.crew, owner = ship.owner, helm = ship.helm,
				noise = clamp((0.15 + 0.25 * s.sail + (s.t - ship.damage.lastHit < 10 and 0.3 or 0)) * (ship.stats.noise or 1), 0, 1),
			})
		end
	end
	return list
end

-- A beast, a wave or a rock strikes a ship at a world place.
function ShipWorld.strike(self: World, id: number, hit: { amount: number, kind: string, sail: number?, x: number?, y: number?, z: number? }): any
	local ship = self.ships[id]
	if not ship then
		return nil
	end
	local section, side = "waist", nil :: number?
	if hit.x and hit.z then
		local px, _, pz = ShipSim.toShip(ship.state, hit.x, hit.y or ship.state.y, hit.z)
		side = math.sign(px)
		for _, box in ShipConfig.hull(ship.hull).sections do
			if pz >= box.min.z and pz <= box.max.z then
				section = box.id
			end
		end
	end
	local taken = hurt(self, ship, { amount = hit.amount, kind = hit.kind, sail = hit.sail, section = section, side = side }, nil)
	return { section = section, taken = taken, crippled = ship.damage.crippled, sunk = ship.damage.sinkingAt ~= nil }
end

-- A knock in studs/s for a ship of mass 10; lighter ships fly further.
function ShipWorld.push(self: World, id: number, ix: number, iy: number, iz: number, x: number?, z: number?)
	local ship = self.ships[id]
	if not ship then
		return
	end
	local s = ship.state
	local k = min(10 / ShipConfig.hull(ship.hull).mass, 4)
	local fx, fz = ShipSim.forward(s.yaw)
	s.u += (ix * fx + iz * fz) * k
	s.w += (ix * -fz + iz * fx) * k
	s.vy += iy * k
	if x and z then
		local ox, oz = x - s.x, z - s.z
		s.r += clamp((oz * ix - ox * iz) * k * 0.0004, -0.6, 0.6)
	end
	s.vr += clamp((ix * -fz + iz * fx) * k * -Combat.PushRoll, -Combat.PushRollMost, Combat.PushRollMost)
	s.vp += clamp((ix * fx + iz * fz) * k * Combat.PushRoll * 0.25, -0.35, 0.35) -- struck on the bow or the stern she nods instead
end

function ShipWorld.hold(self: World, id: number, holder: any, slow: number, seconds: number)
	local ship = self.ships[id]
	if ship then
		ship.holds[holder] = { slow = clamp(slow, 0, 1), till = ship.state.t + seconds }
	end
end

function ShipWorld.release(self: World, id: number, holder: any)
	local ship = self.ships[id]
	if ship then
		ship.holds[holder] = nil
	end
end

-- A line from the keel harpoon. pull() says how hard the other end fights, 0..1; where() gives its place, or nil when it is gone.
function ShipWorld.tether(self: World, id: number, target: any, pull: () -> number, where: () -> (number?, number?))
	local ship = self.ships[id]
	if ship then
		ship.line = { to = target, pull = pull, where = where, till = ship.state.t + (ShipConfig.weapon("KeelHarpoon").hold or 0) }
		self.emit("tethered", ship, target)
	end
end

-- cut: the crew took an axe to it; otherwise it ran out or broke
function ShipWorld.untether(self: World, id: number, cut: boolean)
	local ship = self.ships[id]
	if ship and ship.line then
		local target = ship.line.to
		ship.line = nil
		self.emit("untethered", ship, target, cut)
	end
end

---------------------------------------------------------------------- boarding

-- Lines over the rail. The target must be crippled, close, and at nearly the same speed.
function ShipWorld.lash(self: World, id: number, targetId: number, who: Who): (boolean, string?)
	local a, b = self.ships[id], self.ships[targetId]
	if not a or not b or a == b then
		return false, "gone"
	end
	if a.helm ~= who then
		return false, "not at the wheel"
	end
	if a.lashed or b.lashed or a.damage.sinkingAt or b.damage.sinkingAt then
		return false, "busy"
	end
	if not b.damage.crippled then
		return false, "still fighting"
	end
	local sa, sb = a.state, b.state
	-- from hull to hull: the target's middle in our space, less both half beams; alongside, not bow to bow
	local px, _, pz = ShipSim.toShip(sa, sb.x, sa.y, sb.z)
	local ha, hb = ShipConfig.hull(a.hull), ShipConfig.hull(b.hull)
	if abs(px) - (ha.beam + hb.beam) * 0.5 > Combat.BoardRange or abs(pz) > (ha.length + hb.length) * 0.35 then
		return false, "too far"
	end
	if abs(sa.u - sb.u) > Combat.BoardSpeed then
		return false, "too fast"
	end
	a.lashed, b.lashed = targetId, id
	self.emit("lashed", a, b)
	return true, nil
end

function ShipWorld.unlash(self: World, id: number)
	local a = self.ships[id]
	local other = a and a.lashed and self.ships[a.lashed]
	if a and a.lashed then
		a.lashed, a.still = nil, false
		if other then
			other.lashed, other.still = nil, false
		end
		self.emit("unlashed", a, other)
	end
end

-- Gives back a share of the hull and the sails; with enough of both the mast is stepped again.
function ShipWorld.repair(self: World, id: number, share: number)
	local ship = self.ships[id]
	if ship then
		ShipDamage.repair(ship.damage, share)
		self.emit("mended", ship)
	end
end

-- After the fight on deck is won. choice: "salvage" (her hold, and she sinks), "mend" (her timbers for ours, and she sinks), "spare" (lose nothing, gain a name).
function ShipWorld.claim(self: World, id: number, who: Who, choice: string): (boolean, string?)
	local a = self.ships[id]
	local b = a and a.lashed and self.ships[a.lashed]
	if not a or not b or a.helm ~= who and a.owner ~= who then
		return false, "nothing to claim"
	end
	if choice ~= "salvage" and choice ~= "mend" and choice ~= "spare" then
		return false, "bad request"
	end
	self:unlash(id)
	if choice == "mend" then
		self:repair(id, 0.4)
	elseif choice == "spare" then
		self:repair(b.id, 0.15)
	end
	self.emit("claimed", a, b, choice)
	if choice ~= "spare" then
		b.damage.health = 0
		b.damage.sinkingAt = b.state.t
		self.emit("sinking", b, id)
	end
	return true, nil
end

---------------------------------------------------------------------- people coming and going

-- The owner's machine is gone. The ship stays CombatHold seconds after its last blow, so nobody saves a ship by pulling the plug.
function ShipWorld.ownerLeft(self: World, who: Who)
	for _, ship in self.ships do
		ship.crew[who] = nil
		if ship.helm == who then
			self:setHelm(ship.id, nil)
		end
		if ship.owner == who then
			ship.left = ship.state.t - Combat.CombatHold -- out of a fight she goes home at once
		end
	end
end

function ShipWorld.ownerBack(self: World, who: Who, same: (Who?) -> boolean): Ship?
	for _, ship in self.ships do
		if ship.left and same(ship.owner) then
			ship.left, ship.owner = nil, who
			return ship
		end
	end
	return nil
end

return ShipWorld
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipCaptain', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how an NPC ship sails and fights: comes alongside, holds the range, times the volley on the roll, braces, breaks off.
-- Dependencies: ShipConfig, ShipGunnery.
-- Public: ShipCaptain.new(world, opts) -> captain(ship, t) for ShipWorld.spawn's `captain`.

local ShipConfig = require("./ShipConfig")
local ShipGunnery = require("./ShipGunnery")

local clamp, abs, pi, sqrt = math.clamp, math.abs, math.pi, math.sqrt

export type Opts = {
	sight: number?, range: number?, -- studs: when she turns on a ship, and how far off she likes to lie
	think: number?, -- seconds between decisions
	brace: number?, -- chance to brace against a volley in time
	home: { x: number, z: number, radius: number }?, hostile: ((any) -> boolean)?,
}

local ShipCaptain = {}

local function wrap(a: number): number
	return (a + pi) % (2 * pi) - pi
end

function ShipCaptain.new(world: any, opts: Opts?): (any, number) -> ()
	local o: Opts = opts or {}
	local sight, range = o.sight or 900, o.range or 130
	local think = o.think or 0.2
	local hostile = o.hostile or function(_: any): boolean
		return true
	end
	local nextThink, braceTill, side = 0, 0, 1
	local prey: number? = nil

	local function steer(ship: any, want: number)
		local s = ship.state
		ship.input.rudder = clamp(-(wrap(want - s.yaw) * 2.4 - s.r * 2.2), -1, 1)
	end

	local function pick(ship: any): any
		local best, bestGap = nil, sight
		for id, other in world.ships do
			if id ~= ship.id and not other.captain and not other.damage.sinkingAt and not other.lashed and hostile(other) then
				local dx, dz = other.state.x - ship.state.x, other.state.z - ship.state.z
				local gap = sqrt(dx * dx + dz * dz)
				if gap < bestGap then
					best, bestGap = other, gap
				end
			end
		end
		return best
	end

	return function(ship: any, t: number)
		ship.input.brace = t < braceTill
		if t < nextThink then
			return
		end
		nextThink = t + think
		local s = ship.state
		local foe = prey and world.ships[prey] or nil
		if not foe or foe.damage.sinkingAt or foe.lashed then
			foe = pick(ship)
			prey = foe and foe.id or nil
		end
		if not foe then
			-- a slow round of her home water
			local h = o.home
			ship.input.sail = 1
			if h then
				local dx, dz = s.x - h.x, s.z - h.z
				local out = sqrt(dx * dx + dz * dz)
				local round = math.atan2(dx, dz) + pi / 2
				steer(ship, round + pi + clamp((h.radius - out) / h.radius, -1, 1) * 0.9)
			else
				ship.input.rudder = 0
			end
			return
		end
		local f = foe.state
		local yaw, _, gap = ShipGunnery.lay(s, f, "RibBow", 4)
		if gap > range * 2.2 then
			ship.input.sail = 3
			steer(ship, wrap(s.yaw + yaw))
			return
		end
		-- alongside: the same course as the prey, edged in or out to keep the range
		side = yaw > 0 and 1 or -1
		local along = abs(wrap(f.yaw - s.yaw)) < pi / 2 and f.yaw or f.yaw + pi
		steer(ship, wrap(along + side * clamp((gap - range) / range, -0.6, 0.6)))
		-- more sail when the prey draws ahead, less when it falls behind
		local ahead = math.cos(yaw) * gap
		ship.input.sail = ahead > 90 and 3 or ahead > 25 and 2 or ahead < -60 and 0 or 1
		local battery = side > 0 and "port" or "starboard"
		local b = ShipConfig.hull(ship.hull).batteries[battery]
		if b and t >= (ship.ready[battery] or 0) and gap < range * 1.8 and t > braceTill then
			local ay, ap = ShipGunnery.lay(s, f, b.weapon, 4)
			-- wait for the deck to come level: a volley on the wrong roll goes into the sky or the sea
			if abs(s.roll) < 0.1 and ShipGunnery.allowed(ship.hull, battery, ay, ap) then
				world:fire(ship.id, nil, battery, ay, ap)
			end
		end
		-- sees the prey's bows drawn (loaded, broadside on): half the time she takes cover
		local seen = math.max(foe.ready.port or 0, foe.ready.starboard or 0) - t
		if seen > 5.2 and math.random() < (o.brace or 0.5) then
			braceTill = t + 1.6
		end
	end
end

return ShipCaptain
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipDeck', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: standing on a moving ship: where the decks are, who is aboard, and how a sailor is carried. Pure maths, no instances.
-- Dependencies: ShipConfig, ShipSim.
-- Public: ShipDeck.floors(hullId), .aboard(hullId, x, y, z), .carry(old, new, x, y, z, yaw) -> x, y, z, yaw, .wheel(hullId), .believable(hullId, x, y, z, lastX, lastY, lastZ, dt).
--
-- Each client carries its own character: whatever the ship did since the last frame,
-- the character did too. Its place is sent in ship space, so everybody sees a sailor
-- on the plank where the sailor stands, however late the ship itself arrives.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")

local REACH = ShipConfig.Net.DeckReach
local HIGH = 70 -- masts are climbed: a sailor aloft still rides the ship
local FASTEST = 60 -- studs/s in ship space: a dash, a rope or a fall, not a teleport

export type Floor = { x0: number, x1: number, z0: number, z1: number, y: number }

local ShipDeck = {}

-- Flat pieces to stand on, in ship space. The Jaeger's match the drawn deck, forecastle and poop.
local FLOORS: { [string]: { Floor } } = {
	Jaeger = {
		{ x0 = -11, x1 = 11, z0 = -27, z1 = 21, y = 8.1 },
		{ x0 = -7.5, x1 = 7.5, z0 = -44, z1 = -27, y = 11.7 },
		{ x0 = -9.5, x1 = 9.5, z0 = 21, z1 = 46, y = 15.4 },
	},
}

local WHEEL: { [string]: { x: number, y: number, z: number } } = { Jaeger = { x = 0, y = 15.4, z = 30.9 } }

function ShipDeck.floors(hullId: string): { Floor }
	local list = FLOORS[hullId]
	if not list then
		local h = ShipConfig.hull(hullId)
		list = { { x0 = -h.beam * 0.42, x1 = h.beam * 0.42, z0 = -h.length * 0.42, z1 = h.length * 0.42, y = h.deck } }
		FLOORS[hullId] = list
	end
	return list
end

function ShipDeck.wheel(hullId: string): { x: number, y: number, z: number }
	local w = WHEEL[hullId]
	if not w then
		local h = ShipConfig.hull(hullId)
		w = { x = 0, y = h.deck, z = h.length * 0.36 }
		WHEEL[hullId] = w
	end
	return w
end

-- A place in ship space: does somebody there move with the ship?
function ShipDeck.aboard(hullId: string, x: number, y: number, z: number): boolean
	for _, f in ShipDeck.floors(hullId) do
		if x >= f.x0 - REACH and x <= f.x1 + REACH and z >= f.z0 - REACH and z <= f.z1 + REACH and y >= f.y - 1 and y <= f.y + HIGH then
			return true
		end
	end
	return false
end

-- The same plank, one frame later. Only the turn round the mast goes into the body; nobody leans with the deck.
function ShipDeck.carry(old: ShipSim.State, new: ShipSim.State, x: number, y: number, z: number, yaw: number): (number, number, number, number)
	local px, py, pz = ShipSim.toShip(old, x, y, z)
	local wx, wy, wz = ShipSim.toWorld(new, px, py, pz)
	return wx, wy, wz, yaw + (new.yaw - old.yaw)
end

-- Server side: is the place a client sends for its character possible?
function ShipDeck.believable(hullId: string, x: number, y: number, z: number, lastX: number, lastY: number, lastZ: number, dt: number): boolean
	if x ~= x or y ~= y or z ~= z or not ShipDeck.aboard(hullId, x, y, z) then
		return false
	end
	local dx, dy, dz = x - lastX, y - lastY, z - lastZ
	return math.sqrt(dx * dx + dy * dy + dz * dz) <= FASTEST * math.max(dt, 0.05) + 3
end

return ShipDeck
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipPredict', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the helm's own copy of the ship: moves at once, takes the server's word, never jumps for the eye.
-- Dependencies: ShipConfig, ShipSim.
-- Public: ShipPredict.new(state, sea, wind), :steer(input), :frame(now, dt) -> pose, :server(packed, mods, inputLag).
--
-- The server's state is older than ours by half a round trip. We start again from
-- it, replay our own inputs up to now (5 to 10 steps of about 8 microseconds), and
-- let the small difference fade over EaseSeconds.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")

local exp, abs, min, sqrt = math.exp, math.abs, math.min, math.sqrt
local DT = ShipConfig.Sim.Step
local Net = ShipConfig.Net
local KEEP = 60 -- inputs remembered: two seconds

export type Pose = { x: number, y: number, z: number, yaw: number, pitch: number, roll: number }
export type Predict = any

local ShipPredict = {}
ShipPredict.__index = ShipPredict

local FIELDS = { "x", "y", "z", "yaw", "pitch", "roll" }

function ShipPredict.new(state: ShipSim.State, sea: ShipSim.Sea, wind: () -> ShipSim.Wind): Predict
	local last = {}
	for _, k in FIELDS do
		last[k] = (state :: any)[k]
	end
	return setmetatable({
		sim = state, sea = sea, wind = wind, input = { sail = 0, rudder = 0, brace = false }, log = {},
		off = { x = 0, y = 0, z = 0, yaw = 0, pitch = 0, roll = 0 }, before = last, pose = table.clone(last), jumps = 0,
	}, ShipPredict)
end

function ShipPredict.steer(self: Predict, sail: number, rudder: number, brace: boolean)
	local i = self.input
	i.sail, i.rudder, i.brace = sail, rudder, brace
end

local function stepOnce(self: Predict, input: any)
	local s = self.sim
	local b = self.before
	b.x, b.y, b.z, b.yaw, b.pitch, b.roll = s.x, s.y, s.z, s.yaw, s.pitch, s.roll
	ShipSim.step(s, input, self.sea, self.wind(), DT)
end

local function key(t: number): number
	return math.round(t / DT)
end

-- Once per drawn frame. The pose lies between two steps, so 144 Hz screens see smooth motion from a 30 Hz sim.
function ShipPredict.frame(self: Predict, now: number, dt: number): Pose
	local s = self.sim
	local n = 0
	while s.t < now and n < ShipConfig.Sim.MaxSteps do
		local k = key(s.t)
		self.log[k % KEEP] = { k = k, sail = self.input.sail, rudder = self.input.rudder, brace = self.input.brace }
		stepOnce(self, self.input)
		n += 1
	end
	local a = math.clamp(1 - (s.t - now) / DT, 0, 1)
	local fade = exp(-dt * 3 / Net.EaseSeconds)
	local pose, off, before = self.pose, self.off, self.before
	for _, f in FIELDS do
		off[f] *= fade
		pose[f] = before[f] + (s[f] - before[f]) * a + off[f]
	end
	return pose
end

-- The server's word. `lag`: seconds its input was behind ours when it wrote this state.
function ShipPredict.server(self: Predict, packed: { number }, mods: any?, lag: number?)
	local s = self.sim
	local now = s.t
	if mods then
		s.mods = mods
	end
	local old = { x = s.x, y = s.y, z = s.z, yaw = s.yaw, pitch = s.pitch, roll = s.roll }
	ShipSim.unpack(s, packed)
	local late = math.round((lag or 0) / DT)
	local steps = min(math.round((now - s.t) / DT), KEEP - 1)
	for _ = 1, steps do
		local k = key(s.t) - late
		local i = self.log[k % KEEP]
		stepOnce(self, i and i.k == k and i or self.input)
	end
	local dx, dz = old.x - s.x, old.z - s.z
	local off = self.off
	if sqrt(dx * dx + dz * dz) > Net.SnapStuds then
		self.jumps += 1
		for _, f in FIELDS do
			off[f] = 0
		end
		return
	end
	for _, f in FIELDS do
		local d = old[f] - (s :: any)[f]
		off[f] += d
	end
	-- `before` belongs to the new run already; only the offset carries the old picture over
	self.worst = math.max(self.worst or 0, abs(dx) + abs(dz))
end

return ShipPredict
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipView', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: draws one ship: the hull's meshes or a plain stand-in, sails that fill, tear and furl, the mast that breaks, bolts in the air, the aiming line, spray.
-- Dependencies: ReplicatedStorage.ShipMeshes (one Model per hull, see roblox/ships/README.md), ShipConfig, ShipSim, ShipGunnery, ShipDeck, ObjectPool, ElysiumTheme.
-- Public: ShipView.new(id, hullId) -> view; view:pose(pose, sim, now), view:creak(at?), view:mastDown(side, at), view:mastUp(), view:cutLoose(at), view:tear(share), view:destroy(); ShipView.volley(shots), .frame(now), .aim(points, n), .hideAim(), .burst(kind, position), .setQuality(level).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships.ShipConfig) :: any
local ShipSim = require(Ships.ShipSim) :: any
local ShipGunnery = require(Ships.ShipGunnery) :: any
local ShipDeck = require(Ships.ShipDeck) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any

local CFG = {
	BoltRange = 1500, -- studs from the camera within which bolts are drawn
	BoltLife = 5, -- seconds
	AimDots = { [0] = 8, 12, 18, 24 }, -- by quality; level 0 still shows where the volley falls
	Burst = { [0] = 4, 10, 18, 28 }, -- particles per splash or hit
	SailSwing = 0.09, -- how much a full sail breathes
	MastFlat = 1.86, -- radians the broken mast has turned when its top lies in the water
	MastGone = 5, -- seconds a mast that was cut loose is still seen going down
	MastDrop = 1.6, -- studs/s2 it sinks with
}

local ShipView = {}
ShipView.__index = ShipView

local folder = Instance.new("Folder")
folder.Name = "ClientShips"
local quality = 2
local flying: { { shot: any, part: BasePart } } = {}
local dots: { BasePart } = {}

local function plain(size: Vector3, color: Color3, name: string): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = name, size, color
	p.Anchored, p.CanTouch, p.CanQuery, p.CanCollide, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p
end

local boltPool = ObjectPool.new(function(): Instance
	local p = plain(Vector3.new(0.35, 0.35, 7), Theme.Color.Ink, "Bolt")
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.25, 2.5), Vector3.new(0, -0.25, 2.5)
	a0.Parent, a1.Parent = p, p
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.LightInfluence = a0, a1, 0.3, 1
	trail.Transparency = NumberSequence.new(0.5, 1)
	trail.Parent = p
	return p
end, 48)

local burstPool = ObjectPool.new(function(): Instance
	local p = plain(Vector3.one, Theme.Color.Ink, "Burst")
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Enabled, e.Drag, e.LightInfluence = false, 1.2, 1
	e.Acceleration = Vector3.new(0, -46, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = p
	return p
end, 12)

-- What stands in for a hull whose meshes are not in the place: decks and sides one can really stand on.
local function standIn(hullId: string): Model
	local hull = ShipConfig.hull(hullId)
	local m = Instance.new("Model")
	for _, f in ShipDeck.floors(hullId) do
		local p = plain(Vector3.new(f.x1 - f.x0, 0.8, f.z1 - f.z0), Theme.Color.Surface2, "Deck")
		p.CFrame = CFrame.new((f.x0 + f.x1) / 2, f.y - 0.4, (f.z0 + f.z1) / 2)
		p.CanCollide, p.CanQuery = true, true
		p.Parent = m
	end
	for _, s in hull.sections do
		local a, b = s.min, s.max
		for side = -1, 1, 2 do
			local p = plain(Vector3.new(0.8, b.y - a.y, b.z - a.z), Theme.Color.Surface, "Side")
			p.CFrame = CFrame.new(side * b.x, (a.y + b.y) / 2, (a.z + b.z) / 2)
			p.CanCollide = true
			p.Parent = m
		end
	end
	-- the main mast with one plain sail, so that the breaking is seen on it too
	local at = hull.mast
	local mast = plain(Vector3.new(1.4, at.top - at.foot, 1.4), Theme.Color.Surface2, "Mast")
	mast.CFrame = CFrame.new(0, (at.foot + at.top) / 2, at.z)
	mast:SetAttribute("Falls", true)
	mast.Parent = m
	local stump = plain(Vector3.new(1.6, at.foot - hull.deck, 1.6), Theme.Color.Surface2, "Stump")
	stump.CFrame = CFrame.new(0, (at.foot + hull.deck) / 2, at.z)
	stump.Parent = m
	local sail = plain(Vector3.new(hull.beam * 1.15, (at.top - at.foot) * 0.7, 0.3), Theme.Color.InkSoft, "SailMain")
	sail.CFrame = CFrame.new(0, at.top - (at.top - at.foot) * 0.4, at.z - 1.6)
	sail:SetAttribute("OpensFrom", 0)
	sail:SetAttribute("OpensTo", 1)
	sail:SetAttribute("Falls", true)
	sail.Parent = m
	return m
end

-- How far a mast has turned `age` seconds after the crack: it hangs, tips, then comes down in a rush.
local function fallen(age: number): number
	return math.min(CFG.MastFlat, 0.05 * (math.exp(1.62 * math.max(age, 0)) - 1))
end

function ShipView.new(id: number, hullId: string): any
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local source = meshes and meshes:FindFirstChild(hullId)
	local model = source and (source :: Model):Clone() or standIn(hullId)
	model.Name = "Ship" .. id
	local parts, rel, sails, spars = {}, {}, {}, {}
	-- the mesh model is stored in ship space: a part's CFrame is its place on the ship
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			local opens = p:GetAttribute("OpensFrom")
			if opens then
				table.insert(sails, { part = p, falls = p:GetAttribute("Falls") == true, torn = false, rel = p.CFrame, size = p.Size, from = opens, to = p:GetAttribute("OpensTo") or 1, furled = model:FindFirstChild("Furled" .. string.sub(p.Name, 5), true) })
			else
				table.insert(parts, p)
				table.insert(rel, p.CFrame)
				if p:GetAttribute("Falls") then
					p.CanCollide = false -- nobody is pushed about by a falling mast
					table.insert(spars, { index = #parts, part = p, clear = p.Transparency })
				end
			end
		end
	end
	-- which sail is shot away first: the high ones, and those of the main mast last, because they go with it
	table.sort(sails, function(a, b)
		if a.falls ~= b.falls then
			return b.falls
		end
		return (a.rel :: CFrame).Y > (b.rel :: CFrame).Y
	end)
	local loose = 0
	for _, s in sails do
		loose += s.falls and 0 or 1
	end
	folder.Parent = workspace
	model.Parent = folder
	return setmetatable({
		id = id, hull = hullId, model = model, parts = parts, rel = rel, frames = table.create(#parts), sails = sails, sprayAt = 0,
		spars = spars, loose = loose, mast = nil :: any,
	}, ShipView)
end

local function showSpars(self: any, shown: boolean)
	for _, s in self.spars do
		s.part.Transparency = shown and s.clear or 1
	end
end

-- The mast groans and sways before it gives way (at = nil: it held after all).
function ShipView.creak(self: any, at: number?)
	self.creakAt = at
end

-- side: 1 starboard, -1 port. at: when it cracked, on the server's clock; long ago for somebody who comes by later.
function ShipView.mastDown(self: any, side: number, at: number)
	if not self.mast then
		self.mast = { side = side, at = at, landed = workspace:GetServerTimeNow() - at > ShipConfig.Combat.MastFall + 1, cutAt = nil, gone = false }
	end
end

function ShipView.mastUp(self: any)
	if self.mast then
		self.mast = nil
		showSpars(self, true)
	end
end

function ShipView.cutLoose(self: any, at: number)
	if self.mast and not self.mast.cutAt then
		self.mast.cutAt = at
	end
end

-- share: what is left of her sails. They go one by one; the main mast's stay until it breaks.
function ShipView.tear(self: any, share: number)
	local last = ShipConfig.Combat.MastSails
	local gone = math.floor((1 - math.clamp((share - last) / (1 - last), 0, 1)) * (self.loose + 0.99))
	for i, s in self.sails do
		s.torn = not s.falls and i <= gone
	end
end

-- The frame that carries everything on the broken mast, or nil while it stands.
local function mastFrame(self: any, cf: CFrame, now: number): CFrame?
	local m = self.mast
	local at = ShipConfig.hull(self.hull).mast
	if not m then
		if not self.creakAt then
			return nil
		end
		local grow = math.clamp((now - self.creakAt) / ShipConfig.Combat.MastCreak, 0, 1)
		local sway = 0.045 * grow * math.sin((now - self.creakAt) * 9)
		return cf * CFrame.new(0, at.foot, at.z) * CFrame.Angles(0, 0, sway) * CFrame.new(0, -at.foot, -at.z)
	end
	local turn = fallen(now - m.at)
	if turn >= CFG.MastFlat then
		turn += 0.03 * math.sin(now * 1.3) -- the water lifts its top
	end
	local down = CFrame.new(0, at.foot, at.z) * CFrame.Angles(0, 0, -m.side * turn)
	if not m.landed and turn >= CFG.MastFlat then
		m.landed = true
		for _, k in { 0.45, 0.72, 1 } do
			ShipView.burst("splash", cf * down * Vector3.new(0, (at.top - at.foot) * k, 0))
		end
	elseif not m.cracked and now - m.at < 1 then
		m.cracked = true
		ShipView.burst("wood", cf * Vector3.new(0, at.foot, at.z))
	end
	if m.cutAt then
		local since = now - m.cutAt
		if since > CFG.MastGone and not m.gone then
			m.gone = true
			showSpars(self, false)
		end
		down = CFrame.new(m.side * since * 1.5, -CFG.MastDrop * since * since, since * since * 3) * down
	end
	return cf * down * CFrame.new(0, -at.foot, -at.z)
end

function ShipView.cframe(p: any): CFrame
	return CFrame.new(p.x, p.y, p.z) * CFrame.fromEulerAnglesYXZ(p.pitch, p.yaw, p.roll)
end

-- Every part of a ship moves in one BulkMoveTo call; sails also change size.
function ShipView.pose(self: any, pose: any, sim: any, now: number): CFrame
	local cf = ShipView.cframe(pose)
	local frames = self.frames
	for i, r in self.rel do
		frames[i] = cf * r
	end
	local broken = mastFrame(self, cf, now)
	if broken then
		for _, s in self.spars do
			frames[s.index] = broken * self.rel[s.index]
		end
	end
	workspace:BulkMoveTo(self.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	local set = ShipSim.stage(sim.sail, "set")
	for _, s in self.sails do
		local k = math.clamp((set - s.from) / (s.to - s.from), 0, 1)
		k = k * k * (3 - 2 * k)
		local over = s.falls and self.mast ~= nil
		if s.torn or over then
			-- shot away; on the broken mast it hangs in a heap until the sea has it
			k = s.torn and 0 or self.mast.gone and 0 or math.max(k * 0.4, 0.15)
		end
		local base = s.falls and broken or cf
		local shown = k > 0.03
		s.part.Transparency = shown and 0 or 1
		if shown then
			local breath = 1 + CFG.SailSwing * math.sin(now * 2.3 + s.rel.Z)
			s.part.Size = Vector3.new(s.size.X * (0.97 + 0.03 * k), s.size.Y * k, s.size.Z * k * breath)
			-- it hangs from its yard: the top edge stays, the foot rises
			s.part.CFrame = base * s.rel * CFrame.new(0, s.size.Y * (1 - k) / 2, 0)
		end
		if s.furled then
			s.furled.Transparency = (k < 0.35 and not s.torn and not over) and 0 or 1
		end
	end
	if sim.slam > 0.3 and now > self.sprayAt then
		self.sprayAt = now + 0.8
		local hull = ShipConfig.hull(self.hull)
		for side = -1, 1, 2 do
			ShipView.burst("spray", cf * Vector3.new(side * hull.beam * 0.25, 1, -hull.length * 0.42))
		end
	end
	return cf
end

function ShipView.destroy(self: any)
	self.model:Destroy()
end

function ShipView.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
end

function ShipView.volley(shots: { any })
	local cam = workspace.CurrentCamera
	for _, shot in shots do
		if cam and (cam.CFrame.Position - Vector3.new(shot.x, shot.y, shot.z)).Magnitude < CFG.BoltRange then
			local part = boltPool:take() :: BasePart
			local oil = ShipConfig.weapon(shot.weapon).burn ~= nil
			part.Color = oil and Theme.Color.Alarm or Theme.Color.Ink
			local trail = part:FindFirstChildOfClass("Trail") :: Trail
			trail.Color = ColorSequence.new(part.Color)
			trail:Clear()
			table.insert(flying, { shot = shot, part = part })
		end
	end
end

-- A bolt the server says has struck: it stops being drawn.
function ShipView.stopBolt(born: number)
	for i, f in flying do
		if math.abs(f.shot.born - born) < 1e-3 then
			boltPool:give(f.part)
			table.remove(flying, i)
			return
		end
	end
end

function ShipView.frame(now: number)
	for i = #flying, 1, -1 do
		local f = flying[i]
		local s = f.shot
		if now >= s.born then
			local x, y, z = ShipGunnery.at(s, now)
			local at = Vector3.new(x, y, z)
			if y < Sea.height(x, z, now) or now - s.born > CFG.BoltLife then
				if now - s.born <= CFG.BoltLife then
					ShipView.burst("splash", at)
				end
				boltPool:give(f.part)
				table.remove(flying, i)
			else
				local k = now - s.born
				f.part.CFrame = CFrame.lookAlong(at, Vector3.new(s.vx, s.vy - s.g * k, s.vz))
				if not f.part.Parent then
					f.part.Parent = folder
				end
			end
		end
	end
end

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local LOOK: { [string]: { color: string, picture: string?, size: number, speed: number, life: number } } = {
	splash = { color = "Ink", picture = SMOKE, size = 5, speed = 46, life = 1.5 },
	spray = { color = "Ink", picture = SMOKE, size = 7, speed = 34, life = 1.7 },
	wood = { color = "Surface2", size = 1.6, speed = 30, life = 1.2 },
	oil = { color = "Alarm", size = 5, speed = 18, life = 1.0 },
}
function ShipView.burst(kind: string, at: Vector3)
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - at).Magnitude > CFG.BoltRange then
		return
	end
	local look = LOOK[kind] or LOOK.splash
	local part = burstPool:take() :: BasePart
	part.Position = at
	part.Parent = folder
	local e = part:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
	e.Color = ColorSequence.new(Theme.Color[look.color])
	e.Texture = look.picture or "rbxasset://textures/particles/sparkles_main.dds"
	e.Size = NumberSequence.new(look.size * 0.4, look.size)
	e.Transparency = NumberSequence.new(0.35, 1)
	e.Speed = NumberRange.new(look.speed * 0.4, look.speed)
	e.SpreadAngle = Vector2.new(35, 35)
	e.Lifetime = NumberRange.new(look.life * 0.6, look.life)
	e:Emit(CFG.Burst[quality])
	task.delay(look.life + 0.1, function()
		burstPool:give(part)
	end)
end

-- The line the volley will take: dots that lie on its path, brighter towards where it falls.
function ShipView.aim(points: { Vector3 }, n: number, ready: boolean)
	local count = CFG.AimDots[quality]
	for i = 1, count do
		local dot = dots[i]
		if not dot then
			dot = plain(Vector3.new(0.6, 0.6, 0.6), Theme.Color.Ink, "Aim")
			dot.Shape = Enum.PartType.Ball
			dots[i] = dot
		end
		local k = math.max(1, math.round(n * i / count))
		dot.Position = points[k]
		dot.Size = Vector3.one * (0.5 + 1.1 * i / count)
		dot.Color = ready and Theme.Color.Ink or Theme.Color.InkSoft
		dot.Transparency = ready and 0.75 - 0.55 * i / count or 0.85
		dot.Parent = folder
	end
end

function ShipView.hideAim()
	for _, dot in dots do
		dot.Parent = nil
	end
end

return ShipView
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipClient', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: a player's side of the ships: predicts and draws them, carries the player on deck, the wheel, the camera, aiming and firing.
-- Dependencies: ReplicatedStorage.Ships (all of it), ReplicatedStorage.Sea, ShipRemotes, ElysiumUI, ControlsData for key names.
-- Public: ShipClient.start(), .stop(), .Wakes (array of { x, z, yaw, speed, length, beam, slam } for the sea), .aboard() -> ship id?, .atHelm() -> boolean.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Ships = script.Parent :: any
local ShipConfig = require(Ships.ShipConfig) :: any
local ShipSim = require(Ships.ShipSim) :: any
local ShipGunnery = require(Ships.ShipGunnery) :: any
local ShipPredict = require(Ships.ShipPredict) :: any
local ShipDeck = require(Ships.ShipDeck) :: any
local ShipView = require(Ships.ShipView) :: any
local ShipCamera = require(Ships.ShipCamera) :: any
local ShipFire = require(Ships.ShipFire) :: any
local ShipCrew = require(Ships.ShipCrew) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local player = Players.LocalPlayer
local Net = ShipConfig.Net
local K = Enum.KeyCode

local CFG = {
	Mouse = 0.0032, Pad = 2.4, -- radians per pixel, radians per second
	RiderHz = 15,
	Bind = "ElysiumShipHelm",
	FarStep = 900, -- studs beyond which a ship is drawn at a third of the frames
}

local ShipClient = {}
local Wakes: { any } = {}
ShipClient.Wakes = Wakes

local sea = { height = Sea.height, ground = Sea.bed, current = Sea.current }
local windNow = { x = 0, z = -1, strength = 1 }
local ships: { [number]: any } = {}
local riders: { [number]: any } = {} -- user id -> their place on a deck
local remotes: any
local cons: { any } = {}
local mine: number? = nil -- the ship under my feet
local helm = false
local want = { sail = 0, rudder = 0, brace = false }
local look = { yaw = 0, pitch = -0.12 } -- the camera, against the ship's own heading
local aiming = false
local ready: { [string]: number } = {}
local sendAt, riderAt, frameNo = 0, 0, 0
local cam = ShipCamera.new(0, 0)
local points = table.create(64, Vector3.zero)
local hud: any

local function wind(): any
	local a = math.rad(ReplicatedStorage:GetAttribute("W_WindAngle") or 20)
	windNow.x, windNow.z = math.cos(a), math.sin(a)
	return windNow
end

local function root(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

---------------------------------------------------------------------- the ships

-- What can be seen of the damage (ShipDamage.flags). The events bring the exact moment; this puts right whoever missed them.
local function setFlags(ship: any, flags: number, at: number, new: boolean?)
	if flags == ship.flags or at < (ship.flagsFrom or 0) then
		return
	end
	local now = workspace:GetServerTimeNow()
	local down, wreck = bit32.btest(flags, 2), bit32.btest(flags, 4)
	if down then
		-- a state may overtake the event that says so
		ship.view:mastDown(bit32.btest(flags, 16) and -1 or 1, (new or not wreck) and now - 60 or at)
		if not wreck then
			-- seen to be cut loose just now, or gone before we came by
			ship.view:cutLoose(bit32.btest(ship.flags, 4) and now or now - 60)
		end
	else
		ship.view:mastUp()
	end
	local creaks = bit32.btest(flags, 32)
	if creaks ~= bit32.btest(ship.flags, 32) then
		ship.view:creak(creaks and now or nil)
		if creaks then
			local mast = ShipConfig.hull(ship.hull).mast
			ShipFire.seat(ship.id, 0, mast.foot, mast.z) -- if she burns, it is seen to burn at the mast
			if ship.id == mine then
				UI.toast("shipMast", "The main mast is giving way", "Stand clear.", "warn", 2)
			end
		end
	end
	ship.flags = flags
	ship.burning, ship.crippled = bit32.btest(flags, 1), bit32.btest(flags, 8)
end

local function add(d: any)
	if ships[d.id] then
		return
	end
	local s = ShipSim.new(d.hull, 0, 0, 0, 0)
	ShipSim.unpack(s, d.state)
	local view = ShipView.new(d.id, d.hull)
	ships[d.id] = {
		crew = ShipCrew.new(d.hull, view.model), flags = 0,
		id = d.id, hull = d.hull, owner = d.owner, helm = d.helm, npc = d.npc, health = d.health, maxHealth = d.maxHealth,
		sinkingAt = d.sinkingAt, predict = ShipPredict.new(s, sea, wind), view = view,
		wake = { x = 0, z = 0, yaw = 0, speed = 0, length = ShipConfig.hull(d.hull).length, beam = ShipConfig.hull(d.hull).beam, slam = 0 },
	}
	setFlags(ships[d.id], d.flags or 0, d.state[1], true)
end

local function drop(id: number)
	local ship = ships[id]
	if not ship then
		return
	end
	ship.crew:destroy()
	ShipFire.drop(id)
	ship.view:destroy()
	ships[id] = nil
	if mine == id then
		ShipClient.leaveHelm()
		mine = nil
	end
end

local function onState(id: number, packed: { number }, lag: number, health: number, sails: number, openUntil: number, mSails: number, mSpeed: number, mTurn: number, mDrag: number, mList: number, sail: number, rudder: number, brace: boolean, flags: number)
	local ship = ships[id]
	if not ship then
		return
	end
	local p = ship.predict
	if packed[1] < (ship.last or 0) then
		return -- unreliable messages may overtake each other
	end
	ship.last = packed[1]
	ship.health, ship.openUntil = health, openUntil
	setFlags(ship, flags, packed[1])
	if sails ~= ship.sails then
		ship.sails = sails
		ship.view:tear(sails)
	end
	if not (helm and mine == id) then
		-- somebody else steers: the same inputs give the same ship here
		p:steer(sail, rudder, brace)
	end
	p:server(packed, { sails = mSails, speed = mSpeed, turn = mTurn, drag = mDrag, list = mList }, helm and mine == id and lag or 0)
end

local function sinkOffset(ship: any, now: number): number
	if not ship.sinkingAt then
		return 0
	end
	local k = math.clamp((now - ship.sinkingAt) / ShipConfig.Combat.SinkTime, 0, 1)
	local hull = ShipConfig.hull(ship.hull)
	return (hull.deck + hull.length * 0.75) * k * k
end

---------------------------------------------------------------------- the deck under my feet

local before = {} -- the pose my ship had in the last frame
local function carry(now: number)
	local r = root()
	if not r then
		mine = nil
		return
	end
	local at = r.Position
	local ship = mine and ships[mine]
	if ship then
		local pose = ship.predict.pose
		local _, ry = r.CFrame:ToOrientation()
		local x, y, z, yaw = ShipDeck.carry(before, pose, at.X, at.Y, at.Z, ry)
		r.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
		local px, py, pz = ShipSim.toShip(pose, x, y, z)
		if not ShipDeck.aboard(ship.hull, px, py - 3, pz) then
			mine = nil
			ShipClient.leaveHelm()
			remotes.Rider:FireServer(nil)
			return
		end
		for k in before do
			before[k] = pose[k]
		end
		if now > riderAt then
			riderAt = now + 1 / CFG.RiderHz
			remotes.Rider:FireServer(ship.id, px, py, pz, yaw - pose.yaw)
		end
		return
	end
	for id, s in ships do
		local pose = s.predict.pose
		local px, py, pz = ShipSim.toShip(pose, at.X, at.Y, at.Z)
		if ShipDeck.aboard(s.hull, px, py - 3, pz) then
			mine = id
			before = table.clone(pose)
			return
		end
	end
end

-- Others on a deck: drawn on their plank of the ship as I see it, whatever their body's own late position says.
local function placeRiders(now: number)
	for userId, a in riders do
		local other = Players:GetPlayerByUserId(userId)
		local ship = ships[a.ship]
		local char = other and other.Character
		local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r or not ship or now - a.at > 1 then
			riders[userId] = nil
		else
			local k = 1 - math.exp(-14 * (now - (a.drawn or now)))
			a.drawn = now
			a.sx += (a.x - a.sx) * k
			a.sy += (a.y - a.sy) * k
			a.sz += (a.z - a.sz) * k
			local pose = ship.predict.pose
			local x, y, z = ShipSim.toWorld(pose, a.sx, a.sy, a.sz)
			r.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, pose.yaw + a.yaw, 0)
		end
	end
end

---------------------------------------------------------------------- the wheel

local function battery(): string?
	-- which weapon the camera looks along, in ship yaw
	local y = (look.yaw + math.pi) % (2 * math.pi) - math.pi
	local side = math.abs(y) < math.rad(32) and "fore" or math.abs(y) > math.rad(148) and "aft" or y > 0 and "port" or "starboard"
	local ship = mine and ships[mine]
	return ship and ShipConfig.hull(ship.hull).batteries[side] and side or nil
end

local function aimPitch(): number
	return look.pitch + 0.17 -- the camera looks down on the sea; level sight is a shot at middle range
end

local function fire(weapon: string?)
	local b = battery()
	if helm and b then
		local yaw, pitch = ShipGunnery.aim(ships[mine :: number].hull, b, look.yaw, aimPitch())
		remotes.Ask:FireServer("fire", b, yaw, pitch, weapon)
	end
end

local function nearestCrippled(): number?
	local me = mine and ships[mine]
	if not me then
		return nil
	end
	for id, s in ships do
		if id ~= mine and s.crippled and not s.sinkingAt then
			local a, b = me.predict.pose, s.predict.pose
			if (Vector3.new(a.x, 0, a.z) - Vector3.new(b.x, 0, b.z)).Magnitude < ShipConfig.hull(me.hull).length then
				return id
			end
		end
	end
	return nil
end

local PASS, SINK = Enum.ContextActionResult.Pass, Enum.ContextActionResult.Sink
local held = { left = false, right = false }
local function action(name: string, state: Enum.UserInputState): Enum.ContextActionResult
	if not helm then
		return PASS
	end
	local down = state == Enum.UserInputState.Begin
	if name == "ShipLeft" then
		held.left = down
	elseif name == "ShipRight" then
		held.right = down
	elseif name == "ShipBrace" then
		want.brace = down
	elseif name == "ShipAim" then
		aiming = down
	elseif down and name == "ShipSailUp" then
		want.sail = math.min(3, want.sail + 1)
	elseif down and name == "ShipSailDown" then
		want.sail = math.max(0, want.sail - 1)
	elseif down and name == "ShipFire" then
		fire(nil)
	elseif down and name == "ShipOil" then
		fire("OilBolt")
	elseif down and name == "ShipLeave" then
		ShipClient.leaveHelm()
	elseif down and name == "ShipLash" then
		local id = nearestCrippled()
		if id then
			remotes.Ask:FireServer("lash", id)
		end
	end
	return SINK
end

local ACTIONS: { { any } } = {
	{ "ShipSailUp", "Sail +", K.W, K.DPadUp }, { "ShipSailDown", "Sail -", K.S, K.DPadDown },
	{ "ShipLeft", "Port", K.A }, { "ShipRight", "Starb.", K.D },
	{ "ShipBrace", "Brace", K.F, K.ButtonL1 }, { "ShipLeave", "Leave", K.X, K.ButtonB },
	{ "ShipFire", "Fire", Enum.UserInputType.MouseButton1, K.ButtonR2 }, { "ShipAim", "Aim", Enum.UserInputType.MouseButton2, K.ButtonL2 },
	{ "ShipOil", "Oil", K.R, K.ButtonR1 }, { "ShipLash", "Board", K.E, K.ButtonX },
}
local PRIORITY = 3000 -- over walking and fighting: at the wheel these keys belong to the ship

local function buildHud()
	local C = UI.Color
	local gui = UI.screen("ShipHud", 6)
	local plate = UI.new("Frame", { Name = "Ship", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Size = UDim2.fromOffset(320, 64), Parent = gui })
	local title = UI.text("HudValue", "", { Size = UDim2.new(1, 0, 0, 18), Parent = plate })
	local back = UI.bar(C.Ink, 6, { Position = UDim2.fromOffset(0, 24), Parent = plate })
	local note = UI.text("HudLabel", "", { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 36), Parent = plate })
	hud = { gui = gui, title = title, bar = back, note = note, shown = "" }
	gui.Enabled = false
end

-- texts change on events, not every frame: only when what they say changes
local function drawHud(now: number)
	local ship = mine and ships[mine]
	hud.gui.Enabled = helm
	if not helm or not ship then
		return
	end
	local b = battery()
	local left = b and math.max(0, (ready[b] or 0) - now) or 0
	local set = ShipConfig.Sails[want.sail].name
	local state = not b and "Look to port or starboard to aim" or left > 0 and string.format("Loading %.0f", math.ceil(left)) or "Ready"
	local key = set .. state .. math.round(ship.health)
	if key == hud.shown then
		return
	end
	hud.shown = key
	hud.title.Text = ShipConfig.hull(ship.hull).name .. "  ·  " .. set
	hud.note.Text = state
	local fill = hud.bar:FindFirstChildWhichIsA("Frame")
	if fill then
		UI.tweenLinear(fill, 0.2, { Size = UDim2.fromScale(math.clamp(ship.health / ship.maxHealth, 0, 1), 1) })
	end
end

local cameraWas: Enum.CameraType? = nil
local seen: any = { look = look, sea = nil }
local foeAt = { x = 0, z = 0 }
local function camera(now: number, dt: number)
	local ship = mine and ships[mine]
	local lens = workspace.CurrentCamera
	if not helm or not ship or not lens then
		return
	end
	local foeId = ShipCamera.foe(cam, now)
	local foe = foeId and ships[foeId]
	if foe then
		foeAt.x, foeAt.z = foe.predict.pose.x, foe.predict.pose.z
	end
	seen.pose, seen.hull, seen.sail, seen.aiming = ship.predict.pose, ship.hull, ship.predict.sim.sail, aiming
	seen.foe = foe and foeAt or nil
	seen.aspect = lens.ViewportSize.X / math.max(lens.ViewportSize.Y, 1)
	seen.sea = seen.sea or function(x: number, z: number): number
		return Sea.height(x, z, workspace:GetServerTimeNow())
	end
	local x, y, z, yaw, pitch, roll, fov = ShipCamera.frame(cam, now, dt, seen)
	lens.CameraType = Enum.CameraType.Scriptable
	lens.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll)
	lens.FieldOfView = fov
end

local function steer(now: number, dt: number)
	local ship = mine and ships[mine]
	if not helm or not ship then
		return
	end
	local x, lx, ly = 0, 0, 0
	for _, pad in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if pad.KeyCode == K.Thumbstick1 then
			x = math.abs(pad.Position.X) > 0.15 and pad.Position.X or 0
		elseif pad.KeyCode == K.Thumbstick2 and pad.Position.Magnitude > 0.15 then
			lx, ly = pad.Position.X, pad.Position.Y
		end
	end
	local delta = UserInputService:GetMouseDelta()
	if delta.Magnitude > 0.5 or lx ~= 0 or ly ~= 0 then
		ShipCamera.touched(cam, now)
	end
	look.yaw -= delta.X * CFG.Mouse + lx * CFG.Pad * dt
	look.pitch = math.clamp(look.pitch - delta.Y * CFG.Mouse + ly * CFG.Pad * 0.6 * dt, -0.7, 0.35)
	want.rudder = math.clamp(x + (held.right and 1 or 0) - (held.left and 1 or 0), -1, 1)
	ship.predict:steer(want.sail, want.rudder, want.brace)
	if now > sendAt then
		sendAt = now + 1 / Net.InputHz
		remotes.Input:FireServer(want.sail, want.rudder, want.brace, now)
	end
	local b = battery()
	local w = b and ShipConfig.weapon(ShipConfig.hull(ship.hull).batteries[b].weapon)
	if b and w and w.kind ~= "drop" and not want.brace then
		local n = ShipGunnery.preview(ship.predict.sim, b, look.yaw, aimPitch(), Sea.height, points, Vector3.new)
		ShipView.aim(points, n, now >= (ready[b] or 0))
	else
		ShipView.hideAim()
	end
end

function ShipClient.takeHelm()
	if mine then
		remotes.Ask:FireServer("helm", mine)
	end
end

local function helmTaken(id: number)
	if helm or mine ~= id then
		return
	end
	helm = true
	local s = ships[id].predict
	want.sail, want.rudder, want.brace = math.round(s.sim.sail), 0, false
	look.yaw, look.pitch = 0, -0.12
	cam = ShipCamera.new(s.pose.yaw, s.pose.y)
	local eye = workspace.CurrentCamera
	cameraWas = eye and eye.CameraType or nil
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	for _, a in ACTIONS do
		ContextActionService:BindActionAtPriority(a[1], action, UI.isTouch(), PRIORITY, table.unpack(a, 3))
		if UI.isTouch() then
			ContextActionService:SetTitle(a[1], a[2])
		end
	end
end

function ShipClient.leaveHelm()
	if not helm then
		return
	end
	helm, aiming = false, false
	held.left, held.right = false, false
	for _, a in ACTIONS do
		ContextActionService:UnbindAction(a[1])
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	local eye = workspace.CurrentCamera
	if eye then
		eye.CameraType = cameraWas or Enum.CameraType.Custom
	end
	ShipView.hideAim()
	remotes.Ask:FireServer("leave")
end

---------------------------------------------------------------------- what the server tells

local on: { [string]: any } = {
	spawned = add,
	removed = drop,
}
function on.helm(id: number, userId: number)
	local ship = ships[id]
	if ship then
		ship.helm = userId
		if userId == player.UserId then
			helmTaken(id)
		elseif mine == id then
			ShipClient.leaveHelm()
		end
	end
end
function on.fired(id: number, b: string, yaw: number, pitch: number, seed: number, weapon: string, packed: { number })
	local ship = ships[id]
	if not ship then
		return
	end
	local s = ShipSim.new(ship.hull, 0, 0, 0, 0)
	ShipSim.unpack(s, packed)
	ShipView.volley(ShipGunnery.volley(s, b, yaw, pitch, seed, weapon))
	if id == mine then
		ready[b] = s.t + ShipConfig.weapon(weapon).reload
	end
end
function on.hit(id: number, _section: string, x: number, y: number, z: number, taken: number, weapon: string, born: number, from: number?)
	local ship = ships[id]
	if ship then
		ShipView.stopBolt(born)
		local wx, wy, wz = ShipSim.toWorld(ship.predict.pose, x, y, z)
		local oil = ShipConfig.weapon(weapon).burn ~= nil
		ShipView.burst(oil and "oil" or "wood", Vector3.new(wx, wy, wz))
		if oil then
			ShipFire.seat(id, x, y, z)
		end
		local now = workspace:GetServerTimeNow()
		if id == mine and from then
			ShipCamera.fight(cam, now, from)
			ShipCamera.struck(cam, now, x, taken / 60)
		elseif from == mine then
			ShipCamera.fight(cam, now, id)
		end
	end
end
function on.boons(id: number, maxHealth: number)
	local ship = ships[id]
	if ship then
		ship.maxHealth = maxHealth
	end
end
-- the sea and the great beasts strike without a bolt: the same short kick, and the picture stays put
function on.wave(id: number, taken: number)
	local ship = ships[id]
	if ship and id == mine then
		ShipCamera.struck(cam, workspace:GetServerTimeNow(), -ship.predict.pose.roll, taken / 90)
	end
end
function on.rammed(a: number, b: number, closing: number)
	local other = a == mine and ships[b] or b == mine and ships[a]
	if other and mine then
		local now = workspace:GetServerTimeNow()
		local p = other.predict.pose
		ShipCamera.fight(cam, now, other.id)
		ShipCamera.struck(cam, now, (ShipSim.toShip(ships[mine].predict.pose, p.x, p.y, p.z)), closing / 40)
	end
end
function on.mast(id: number, side: number, at: number)
	local ship = ships[id]
	if ship then
		ship.view:mastDown(side, at)
		ship.flags, ship.flagsFrom = bit32.bor(ship.flags, 2 + 4 + (side < 0 and 16 or 0)), at
		if id == mine then
			UI.toast("shipMast", "The main mast is gone", "It drags alongside until the crew has cut it loose.", "warn", 5)
		end
	end
end
function on.mended(id: number, flags: number, at: number)
	local ship = ships[id]
	if ship then
		ship.flagsFrom = at
		setFlags(ship, flags, at)
	end
end
function on.crippled(id: number)
	local ship = ships[id]
	if ship then
		ship.crippled = true
		if id ~= mine then
			UI.toast("ship" .. id, "She is crippled", "Come alongside at the same speed and throw the lines.", nil, 5)
		end
	end
end
function on.sinking(id: number, at: number)
	local ship = ships[id]
	if ship then
		ship.sinkingAt = at
		if id == mine then
			ShipClient.leaveHelm()
			UI.toast("shipSinks", "She is going down", "Get clear before the masts go under.", "warn", 6)
		end
	end
end
function on.lashed(a: number, b: number)
	if a == mine or b == mine then
		UI.toast("shipLashed", "The lines hold", "Her crew still stands. Take the deck.", nil, 5)
	end
end
function on.refused(what: string, why: string)
	if what == "helm" and why == "taken" then
		UI.toast("shipHelm", "The wheel is taken", "One captain at a time.", "warn", 3)
	elseif what == "lash" and why ~= "gone" then
		UI.toast("shipLash", "The lines fall short", why == "too fast" and "Match her speed." or "Come closer, side to side.", "warn", 3)
	end
end

local function onRider(userId: number, id: number, x: number, y: number, z: number, yaw: number)
	local a = riders[userId]
	local now = workspace:GetServerTimeNow()
	if not a or a.ship ~= id then
		riders[userId] = { ship = id, x = x, y = y, z = z, yaw = yaw, sx = x, sy = y, sz = z, at = now }
		return
	end
	a.x, a.y, a.z, a.yaw, a.at = x, y, z, yaw, now
end

---------------------------------------------------------------------- one frame

local function frame(dt: number)
	local now = workspace:GetServerTimeNow()
	frameNo += 1
	local lens = workspace.CurrentCamera
	local eye = lens and lens.CFrame.Position or Vector3.zero
	steer(now, dt)
	table.clear(Wakes)
	for id, ship in ships do
		local s = ship.predict.sim
		local far = (Vector3.new(s.x, 0, s.z) - eye * Vector3.new(1, 0, 1)).Magnitude
		if far < Net.Interest and (far < CFG.FarStep or (frameNo + id) % 3 == 0) then
			local pose = ship.predict:frame(now, dt)
			if ship.sinkingAt then
				pose.y = Sea.height(pose.x, pose.z, now) - sinkOffset(ship, now)
			end
			local cf = ship.view:pose(pose, s, now)
			ShipFire.show(id, ship.hull, cf, ship.burning, ship.crippled, wind(), far)
			local brace = ship.predict.input.brace
			ship.crew:pose(cf, brace and not ship.sinkingAt, now, ship.sinkingAt and math.huge or far, pose.roll)
			if brace and not ship.called and id == mine then
				ship.crew:shout()
			end
			ship.called = brace
			local w = ship.wake
			w.x, w.z, w.yaw, w.speed, w.slam = pose.x, pose.z, pose.yaw, s.u, s.slam
		end
		if far < Net.Interest and not ship.sinkingAt then
			table.insert(Wakes, ship.wake)
		end
	end
	carry(now)
	placeRiders(now)
	camera(now, dt)
	ShipView.frame(now)
	ShipFire.frame(now)
	drawHud(now)
end

function ShipClient.aboard(): number?
	return mine
end

function ShipClient.atHelm(): boolean
	return helm
end

-- E at the wheel; the combat and riding scripts keep their own E, so this one only answers beside a free wheel
local function wheelKey(input: InputObject, taken: boolean)
	local ship = mine and ships[mine]
	local r = root()
	if taken or helm or not ship or not r or (input.KeyCode ~= K.E and input.KeyCode ~= K.ButtonX) then
		return
	end
	local w = ShipDeck.wheel(ship.hull)
	local x, _, z = ShipSim.toShip(ship.predict.pose, r.Position.X, r.Position.Y, r.Position.Z)
	if (Vector2.new(x, z) - Vector2.new(w.x, w.z)).Magnitude < 7 then
		ShipClient.takeHelm()
	end
end

function ShipClient.start()
	if remotes then
		return
	end
	remotes = ReplicatedStorage:WaitForChild("ShipRemotes")
	buildHud()
	local function quality()
		local level = player:GetAttribute("Quality") or 2
		ShipView.setQuality(level)
		ShipFire.setQuality(level)
		ShipCrew.setQuality(level)
	end
	quality()
	table.insert(cons, player:GetAttributeChangedSignal("Quality"):Connect(quality))
	table.insert(cons, remotes.State.OnClientEvent:Connect(onState))
	table.insert(cons, remotes.Rider.OnClientEvent:Connect(onRider))
	table.insert(cons, remotes.Event.OnClientEvent:Connect(function(name, ...)
		local fn = on[name]
		if fn then
			fn(...)
		end
	end))
	table.insert(cons, UserInputService.InputBegan:Connect(wheelKey))
	-- before the camera scripts and the body's own step, so the deck and the feet move in the same frame
	RunService:BindToRenderStep(CFG.Bind, Enum.RenderPriority.Camera.Value + 1, frame)
	remotes.Ask:FireServer("list")
end

function ShipClient.stop()
	ShipClient.leaveHelm()
	RunService:UnbindFromRenderStep(CFG.Bind)
	for _, c in cons do
		c:Disconnect()
	end
	table.clear(cons)
	for id in table.clone(ships) do
		drop(id)
	end
	remotes = nil
end

return ShipClient
]=] })
table.insert(NEW, { path = 'ServerScriptService.ShipService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: owns every ship on the server: runs ShipWorld on the clock, checks what clients ask, tells those in range.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipWorld, ShipCaptain, ShipDeck), ReplicatedStorage.Sea; hooks GiveItem; optional LeviathanService, SeaFavourService.
-- Public: ShipService.start(), .spawn(hullId, position, yaw, opts), .near, .pose, .toShip, .toWorld, .damage, .push, .hold, .release, .untether, .takeHelm, .riderAt(player), signals .OilDropped, .Sunk.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Ships = ReplicatedStorage:WaitForChild("Ships")
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipWorld = require(Ships:WaitForChild("ShipWorld")) :: any
local ShipCaptain = require(Ships:WaitForChild("ShipCaptain")) :: any
local ShipDamage = require(Ships:WaitForChild("ShipDamage")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any

local Net = ShipConfig.Net
local HELM_REACH = 9 -- studs in ship space from the wheel
local ASKS = 8 -- requests a second, per player, besides the input stream
local NORTH_EDGE = 20000 -- the sea's southern edge for ships (SEA-CONTRACT)

local ShipService = {}
local oil = Instance.new("BindableEvent")
local sunk = Instance.new("BindableEvent")
ShipService.OilDropped = oil.Event -- (x, z, depth, seconds, shipId)
ShipService.Sunk = sunk.Event -- (shipId, hullId, x, z, byShipId?)

local sea = { height = Sea.height, ground = Sea.bed, current = Sea.current }
local windNow = { x = 0, z = -1, strength = 1 }
local world: any
local remotes: { [string]: any } = {}
local aboard: { [Player]: { ship: number, x: number, y: number, z: number, at: number } } = {}
local budget: { [Player]: { left: number, at: number } } = {}
local stamp: { [number]: number } = {} -- ship id -> how old the helm's last input was on arrival
local lastHitBy: { [number]: number } = {}

-- The prevailing wind is the same number on every machine (attributes set by WeatherService); gusts are only for the eye.
local function wind(): any
	local a = math.rad(ReplicatedStorage:GetAttribute("W_WindAngle") or 20)
	windNow.x, windNow.z = math.cos(a), math.sin(a)
	return windNow
end

local function remote(class: string, name: string, folder: Instance): any
	local r = Instance.new(class)
	r.Name = name
	r.Parent = folder
	remotes[name] = r
	return r
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function eachNear(ship: any, fn: (Player) -> ())
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			local dx, dz = root.Position.X - ship.state.x, root.Position.Z - ship.state.z
			if dx * dx + dz * dz < Net.Interest * Net.Interest then
				fn(player)
			end
		end
	end
end

local function tell(ship: any, name: string, ...)
	local args = table.pack(...)
	eachNear(ship, function(player)
		remotes.Event:FireClient(player, name, table.unpack(args, 1, args.n))
	end)
end

local function describe(ship: any): { [string]: any }
	local d = ship.damage
	return {
		id = ship.id, hull = ship.hull, owner = ship.owner and ship.owner.UserId or 0, helm = ship.helm and ship.helm.UserId or 0,
		npc = ship.captain ~= nil, health = d.health, maxHealth = d.maxHealth, sinkingAt = d.sinkingAt, flags = ShipDamage.flags(d), state = ShipSim.pack(ship.state),
	}
end

---------------------------------------------------------------------- what the world tells us

local function give(player: Player, id: string, n: number)
	local hook = ServerStorage:FindFirstChild("GiveItem") :: BindableFunction?
	if hook then
		local ok, why = pcall(function()
			return hook:Invoke(player, id, n)
		end)
		if not ok then
			warn("ShipService: salvage not given:", why)
		end
	end
end

local on: { [string]: (...any) -> () } = {}
function on.spawned(ship)
	remotes.Event:FireAllClients("spawned", describe(ship))
end
function on.removed(ship, why)
	stamp[ship.id], lastHitBy[ship.id] = nil, nil
	for player, a in aboard do
		if a.ship == ship.id then
			aboard[player] = nil
		end
	end
	remotes.Event:FireAllClients("removed", ship.id, why)
end
-- a volley is one message: every client works out the same bolts from the ship's pose and the seed
function on.fired(ship, battery, yaw, pitch, seed, weapon)
	tell(ship, "fired", ship.id, battery, yaw, pitch, seed, weapon, ShipSim.pack(ship.state))
	if weapon == "OilCask" then
		local s = ship.state
		oil:Fire(s.x, s.z, math.max(0, Sea.depth(s.x, s.z, s.t)), ShipConfig.weapon(weapon).burn, ship.id)
	end
end
function on.hit(ship, section, x, y, z, taken, shot, t, from)
	lastHitBy[ship.id] = from
	tell(ship, "hit", ship.id, section, x, y, z, math.round(taken), shot.weapon, shot.born, from)
end
function on.splash(_x, _z, _shot) end -- each client sees its own splash
function on.rammed(a, b, closing)
	tell(a, "rammed", a.id, b.id, math.round(closing))
end
function on.wave(ship, taken)
	tell(ship, "wave", ship.id, math.round(taken))
end
function on.mast(ship, side, t)
	tell(ship, "mast", ship.id, side, t)
end
function on.mended(ship)
	tell(ship, "mended", ship.id, ShipDamage.flags(ship.damage), ship.state.t)
end
function on.crippled(ship)
	tell(ship, "crippled", ship.id)
end
function on.sinking(ship, by)
	tell(ship, "sinking", ship.id, ship.damage.sinkingAt)
	sunk:Fire(ship.id, ship.hull, ship.state.x, ship.state.z, by or lastHitBy[ship.id])
end
function on.tethered(ship, target)
	tell(ship, "tethered", ship.id, target)
end
function on.untethered(ship, target, cut)
	tell(ship, "untethered", ship.id, target, cut)
end
function on.lashed(a, b)
	tell(a, "lashed", a.id, b.id)
end
function on.unlashed(a, b)
	tell(a, "unlashed", a.id, b and b.id)
end
function on.claimed(a, b, choice)
	tell(a, "claimed", a.id, b.id, choice)
	if choice == "salvage" and a.owner then
		local tier = ShipConfig.hull(b.hull).tier
		give(a.owner, "WhaleOil", 1 + tier)
		give(a.owner, "Iron", 3 * tier)
		give(a.owner, "ClothWrap", 2 * tier)
	end
end

---------------------------------------------------------------------- leviathans

-- Bolts also meet parts tagged LeviathanZone (attributes LeviathanId and Zone). The beast decides what the hit does.
local zones = RaycastParams.new()
zones.FilterType = Enum.RaycastFilterType.Include
local KIND = { tether = "harpoon", volley = "bolt", swivel = "bolt", lob = "fire", drop = "fire" }

local function leviathans(): any
	local m = game:GetService("ServerScriptService"):FindFirstChild("LeviathanService")
	return m and require(m) or nil
end

local function meets(p: any, t0: number, t1: number, from: number): boolean
	local ship = world.ships[from]
	if #zones.FilterDescendantsInstances == 0 or not ship then
		return false
	end
	local a, b = Vector3.new(ShipGunnery.at(p, t0)), Vector3.new(ShipGunnery.at(p, t1))
	local hit = workspace:Raycast(a, b - a, zones)
	local service = hit and leviathans()
	if not hit or not service then
		return false
	end
	local w = ShipConfig.weapon(p.weapon)
	local part = hit.Instance
	local id, zone = part:GetAttribute("LeviathanId"), part:GetAttribute("Zone")
	service.hit(id, zone, w.damage * (ship.stats.damage or 1), w.burn and "fire" or KIND[w.kind], from, ship.helm)
	if w.hold then
		world:tether(from, id, function()
			return service.pull(id)
		end, function()
			if not part.Parent then
				return nil, nil
			end
			return part.Position.X, part.Position.Z
		end)
	end
	return true
end

local function watchZones()
	local function refresh()
		zones.FilterDescendantsInstances = CollectionService:GetTagged("LeviathanZone")
	end
	CollectionService:GetInstanceAddedSignal("LeviathanZone"):Connect(refresh)
	CollectionService:GetInstanceRemovedSignal("LeviathanZone"):Connect(refresh)
	refresh()
end

---------------------------------------------------------------------- what clients ask

local function allowed(player: Player): boolean
	local b = budget[player]
	local now = os.clock()
	if not b then
		b = { left = ASKS, at = now }
		budget[player] = b
	end
	b.left = math.min(ASKS, b.left + (now - b.at) * ASKS)
	b.at = now
	if b.left < 1 then
		return false
	end
	b.left -= 1
	return true
end

local function shipOf(player: Player): any
	local a = aboard[player]
	return a and world.ships[a.ship] or nil
end

-- The sea goddess's favour: only the captain's counts, that is the owner, or whoever steers a ship without one.
local function seaFavour(): any
	local m = game:GetService("ServerScriptService"):FindFirstChild("SeaFavourService")
	return m and require(m) or nil
end
local function refreshBoons(ship: any)
	local captain, favour = ship.owner or ship.helm, seaFavour()
	if captain and favour then
		world:setBoons(ship.id, favour.get(captain))
		tell(ship, "boons", ship.id, ship.damage.maxHealth)
	end
end
local function watchFavour()
	local favour = seaFavour()
	if not favour then
		return
	end
	favour.Changed:Connect(function(player)
		for _, ship in world.ships do
			if (ship.owner or ship.helm) == player then
				refreshBoons(ship)
			end
		end
	end)
	favour.Skill:Connect(function(player, key, shipId)
		local ship = world.ships[shipId]
		if ship and (ship.owner or ship.helm) == player then
			world:skill(shipId, key)
		end
	end)
end

function ShipService.takeHelm(player: Player, id: number): (boolean, string?)
	local ship = world.ships[id]
	local a = aboard[player]
	if not ship or not a or a.ship ~= id then
		return false, "not aboard"
	end
	local w = ShipDeck.wheel(ship.hull)
	if (Vector3.new(a.x, a.y, a.z) - Vector3.new(w.x, a.y, w.z)).Magnitude > HELM_REACH then
		return false, "too far from the wheel"
	end
	local ok, why = world:setHelm(id, player)
	if ok then
		refreshBoons(ship)
		tell(ship, "helm", id, player.UserId)
	end
	return ok, why
end

local ask: { [string]: (Player, ...any) -> (boolean, string?) } = {}
function ask.helm(player, id)
	return ShipService.takeHelm(player, id)
end
function ask.leave(player)
	local ship = shipOf(player)
	if ship and ship.helm == player then
		world:setHelm(ship.id, nil)
		tell(ship, "helm", ship.id, 0)
	end
	return true, nil
end
function ask.fire(player, battery, yaw, pitch, weapon)
	local ship = shipOf(player)
	if not ship then
		return false, "not aboard"
	end
	local shots, why = world:fire(ship.id, player, battery, yaw, pitch, weapon)
	return shots ~= nil, why
end
function ask.cut(player)
	local ship = shipOf(player)
	if ship and ship.line then
		world:untether(ship.id, true)
	end
	return true, nil
end
function ask.lash(player, targetId)
	local ship = shipOf(player)
	if not ship or type(targetId) ~= "number" then
		return false, "not aboard"
	end
	return world:lash(ship.id, targetId, player)
end
function ask.claim(player, choice)
	local ship = shipOf(player)
	if not ship or type(choice) ~= "string" then
		return false, "not aboard"
	end
	return world:claim(ship.id, player, choice)
end
function ask.list(player)
	for _, ship in world.ships do
		remotes.Event:FireClient(player, "spawned", describe(ship))
	end
	return true, nil
end

local function onAsk(player: Player, what: any, ...)
	local fn = type(what) == "string" and ask[what]
	if not fn or not allowed(player) then
		return
	end
	local ok, why = fn(player, ...)
	if not ok then
		remotes.Event:FireClient(player, "refused", what, why)
	end
end

local function onInput(player: Player, sail: any, rudder: any, brace: any, at: any)
	local ship = shipOf(player)
	if ship and world:input(ship.id, player, sail, rudder, brace) and type(at) == "number" and at == at then
		stamp[ship.id] = math.clamp(workspace:GetServerTimeNow() - at, 0, 1)
	end
end

-- A sailor's place on the deck, in ship space. The client carries its own body; here it is only checked and passed on.
local function onRider(player: Player, id: any, x: any, y: any, z: any, yaw: any)
	if id == nil then
		aboard[player] = nil
		return
	end
	local ship = type(id) == "number" and world.ships[id]
	if not ship or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" or type(yaw) ~= "number" or yaw ~= yaw then
		return
	end
	local now = os.clock()
	local a = aboard[player]
	if a and a.ship == id then
		if not ShipDeck.believable(ship.hull, x, y, z, a.x, a.y, a.z, now - a.at) then
			return
		end
	elseif not ShipDeck.aboard(ship.hull, x, y, z) then
		return
	else
		-- coming aboard: the body must really be there, within what lag can explain
		local root = rootOf(player)
		local px, _, pz = ShipSim.toWorld(ship.state, x, y, z)
		if not root or (Vector3.new(px, 0, pz) - root.Position * Vector3.new(1, 0, 1)).Magnitude > 40 then
			return
		end
	end
	aboard[player] = { ship = id, x = x, y = y, z = z, at = now }
	eachNear(ship, function(other)
		if other ~= player then
			remotes.Rider:FireClient(other, player.UserId, id, x, y, z, yaw)
		end
	end)
end

---------------------------------------------------------------------- the clock

local sinceState = 0
local function beat(dt: number)
	world:step(workspace:GetServerTimeNow())
	sinceState += dt
	if sinceState < 1 / Net.StateHz then
		return
	end
	sinceState = 0
	for id, ship in world.ships do
		if ship.state.z > NORTH_EDGE then
			ship.state.z = NORTH_EDGE
			ship.state.u *= 0.5
		end
		local d, m, i = ship.damage, ship.state.mods, ship.input
		local packed, flags = ShipSim.pack(ship.state), ShipDamage.flags(d)
		eachNear(ship, function(player)
			remotes.State:FireClient(player, id, packed, stamp[id] or 0, d.health, d.sails / d.maxSails, d.openUntil, m.sails, m.speed, m.turn, m.drag, m.list, i.sail, i.rudder, i.brace, flags)
		end)
	end
end

---------------------------------------------------------------------- for other systems

export type SpawnOpts = { owner: Player?, npc: boolean?, stats: { [string]: number }?, home: any? }
function ShipService.spawn(hullId: string, position: Vector3, yaw: number, opts: SpawnOpts?): any
	local o: any = opts or {}
	local captain = o.npc and ShipCaptain.new(world, { home = o.home }) or nil
	return world:spawn(hullId, position.X, position.Z, yaw, workspace:GetServerTimeNow(), { owner = o.owner, captain = captain, stats = o.stats })
end

function ShipService.near(x: number, z: number, radius: number): { any }
	return world:near(x, z, radius)
end

function ShipService.pose(id: number): (number?, number?, number?, number?, number?, number?)
	local ship = world.ships[id]
	if not ship then
		return nil, nil, nil, nil, nil, nil
	end
	local s = ship.state
	return s.x, s.y, s.z, s.yaw, s.pitch, s.roll
end

function ShipService.toShip(id: number, x: number, y: number, z: number): (number, number, number)
	return ShipSim.toShip(world.ships[id].state, x, y, z)
end

function ShipService.toWorld(id: number, x: number, y: number, z: number): (number, number, number)
	return ShipSim.toWorld(world.ships[id].state, x, y, z)
end

function ShipService.damage(id: number, hit: any): any
	return world:strike(id, hit)
end

function ShipService.push(id: number, ix: number, iy: number, iz: number, x: number?, _y: number?, z: number?)
	world:push(id, ix, iy, iz, x, z)
end

function ShipService.hold(id: number, holder: any, slow: number, seconds: number)
	world:hold(id, holder, slow, seconds)
end

function ShipService.release(id: number, holder: any)
	world:release(id, holder)
end

function ShipService.untether(id: number, cut: boolean?)
	world:untether(id, cut == true)
end

-- Which ship a player stands on and where, for hit checks between two sailors on one deck.
function ShipService.riderAt(player: Player): (number?, Vector3?)
	local a = aboard[player]
	if not a then
		return nil, nil
	end
	return a.ship, Vector3.new(a.x, a.y, a.z)
end

-- F2 menu: ServerStorage.ShipAdmin:Invoke("catalog" | "spawn" | "hit" | "mend" | "clear", player, args) -> { ok, msg } or the list
local function admin(op: string, player: Player, args: any): any
	if op == "catalog" then
		local list = {}
		for _, id in ShipConfig.HullOrder do
			local h = ShipConfig.hull(id)
			table.insert(list, { id = id, name = h.name, length = h.length, tier = h.tier })
		end
		return list
	end
	local root = rootOf(player)
	if not root then
		return { ok = false, msg = "You have no character." }
	end
	local p = root.Position
	if op == "spawn" then
		local id = type(args) == "table" and args.id
		if not ShipConfig.Hulls[id] then
			return { ok = false, msg = "No such ship." }
		end
		local look = root.CFrame.LookVector
		local yaw = math.atan2(-look.X, -look.Z)
		local hull = ShipConfig.hull(id)
		local t = workspace:GetServerTimeNow()
		-- the first place ahead with water under the keel
		for gap = hull.length * 0.7, 700, 20 do
			local at = p + Vector3.new(look.X, 0, look.Z).Unit * (gap + (args.foe and 200 or 0))
			if Sea.depth(at.X, at.Z, t) > hull.draft + 4 then
				ShipService.spawn(id, at, yaw + math.pi / 2, { owner = not args.foe and player or nil, npc = args.foe, home = args.foe and { x = at.X, z = at.Z, radius = 400 } or nil })
				return { ok = true, msg = hull.name .. (args.foe and " (foe)" or "") .. " lies ahead of you." }
			end
		end
		return { ok = false, msg = "No deep water ahead. Stand on a pier or beach and face the sea." }
	end
	local ship = shipOf(player)
	if op == "clear" then
		local n = 0
		for id in table.clone(world.ships) do
			world:remove(id, "admin")
			n += 1
		end
		return { ok = true, msg = ("Removed %d ships."):format(n) }
	elseif not ship then
		return { ok = false, msg = "Stand on a ship first." }
	elseif op == "hit" then
		world:strike(ship.id, { amount = ship.damage.maxHealth * 0.25, kind = "tail", x = p.X, y = p.Y, z = p.Z })
		return { ok = true, msg = "A quarter of her hull is gone." }
	elseif op == "mast" then
		-- tear her sails down to where the mast gives way
		local d = ship.damage
		world:strike(ship.id, { amount = 1, sail = d.sails, kind = "tail", x = p.X, y = p.Y, z = p.Z })
		return { ok = true, msg = d.crippled and "She is already dead in the water." or "Her main mast comes down." }
	elseif op == "mend" then
		world:repair(ship.id, 1)
		return { ok = true, msg = "She is whole again." }
	end
	return { ok = false, msg = "Unknown ship tool." }
end

function ShipService.start()
	if world then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "ShipRemotes"
	remote("RemoteEvent", "Ask", folder)
	remote("RemoteEvent", "Event", folder)
	remote("UnreliableRemoteEvent", "Input", folder)
	remote("UnreliableRemoteEvent", "State", folder)
	remote("UnreliableRemoteEvent", "Rider", folder)
	world = ShipWorld.new(sea, wind, function(name, ...)
		local fn = on[name]
		if fn then
			fn(...)
		end
	end)
	world.meets = meets
	watchZones()
	watchFavour()
	remotes.Ask.OnServerEvent:Connect(onAsk)
	remotes.Input.OnServerEvent:Connect(onInput)
	remotes.Rider.OnServerEvent:Connect(onRider)
	folder.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(function(player)
		world:ownerLeft(player)
		aboard[player], budget[player] = nil, nil
	end)
	Players.PlayerAdded:Connect(function(player)
		world:ownerBack(player, function(old)
			return old ~= nil and old.UserId == player.UserId
		end)
	end)
	local hook = Instance.new("BindableFunction")
	hook.Name = "ShipAdmin"
	hook.OnInvoke = admin
	hook.Parent = ServerStorage
	RunService.Heartbeat:Connect(beat)
end

return ShipService
]=] })
table.insert(NEW, { path = 'ServerScriptService.ShipServer', class = 'Script', source = [=[
--!strict
-- Purpose: starts the ships on the server.
-- Dependencies: ServerScriptService.ShipService.
-- Public: none.
require(game:GetService("ServerScriptService"):WaitForChild("ShipService")).start()
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.ShipBoot', class = 'LocalScript', source = [=[
--!strict
-- Purpose: starts the ships on the client.
-- Dependencies: ReplicatedStorage.Ships.ShipClient.
-- Public: none.
require(game:GetService("ReplicatedStorage"):WaitForChild("Ships"):WaitForChild("ShipClient")).start()
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
local lastCall = {}
local function invoke(]=], [=[
-- [ElysiumShips] ships from ShipConfig: spawn yours or a foe, wound her, mend her, clear the sea
handlers.Ship = function(player, op, args)
	local hook = ServerStorage:FindFirstChild("ShipAdmin")
	if not hook then return { ok = false, msg = "Ships are not installed." } end
	if type(op) ~= "string" or op == "catalog" then return { ok = false, msg = "Unknown ship tool." } end
	return hook:Invoke(op, player, args)
end

local lastCall = {}
local function invoke(]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
{ { text = "Spawn", onClick = function() call("LootBag") end } }, 33)
]=], [=[
{ { text = "Spawn", onClick = function() call("LootBag") end } }, 33)
	-- [ElysiumShips] every hull in ShipConfig is listed here by itself
	local okShips, shipConfig = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("Ships").ShipConfig) end)
	if okShips and type(shipConfig) == "table" then
		for i, id in ipairs(shipConfig.HullOrder) do
			row(tl, "Ship: " .. shipConfig.Hulls[id].name, nil, "FACE THE SEA; SHE LIES IN THE FIRST DEEP WATER AHEAD", {
				{ text = "Mine", variant = "primary", width = 80, onClick = function() call("Ship", "spawn", { id = id }) end },
				{ text = "Foe", width = 80, onClick = function() call("Ship", "spawn", { id = id, foe = true }) end },
			}, 40 + i)
		end
		row(tl, "Ship under my feet", nil, "TAKE A QUARTER OF HER HULL, BREAK HER MAST, OR MAKE HER WHOLE", {
			{ text = "Hit", width = 80, onClick = function() call("Ship", "hit") end },
			{ text = "Mast", width = 80, onClick = function() call("Ship", "mast") end },
			{ text = "Mend", width = 80, onClick = function() call("Ship", "mend") end },
			{ text = "Clear all", width = 100, onClick = function() call("Ship", "clear") end },
		}, 49)
	end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
	{
		name = "World",]=], [=[
	{ -- [ElysiumShips]
		name = "At the wheel",
		{ text = "More sail, less sail", kb = { K.W, K.S }, pad = { K.DPadUp, K.DPadDown } },
		{ text = "Turn the wheel", kb = { K.A, K.D }, pad = { "Left stick" } },
		{ text = "Look: the side you look at is the side that fires", kb = { "Mouse" }, pad = { "Right stick" } },
		{ text = "Aim closer; fire", kb = { "RMB", "LMB" }, pad = { K.ButtonL2, K.ButtonR2 } },
		{ text = "Fire oil bolts", kb = { K.R }, pad = { K.ButtonR1 } },
		{ text = "Brace the crew against bolts and waves", kb = { K.F }, pad = { K.ButtonL1 } },
		{ text = "Throw the lines at a crippled ship", kb = { K.E }, pad = { K.ButtonX } },
		{ text = "Leave the wheel", kb = { K.X }, pad = { K.ButtonB } },
	},
	{
		name = "World",]=] } } })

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
local backup = ServerStorage:FindFirstChild("ShipsInstallBackup") or Instance.new("Folder")
backup.Name = "ShipsInstallBackup"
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
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("ShipsInstallReport") or Instance.new("StringValue")
rv.Name = "ShipsInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[ShipsInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


-- Elysium: ShipCrews installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[ShipCrewsInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number and every fact about ships: hulls, weapons, upgrades, sail stages. No logic.
-- Dependencies: none (plain numbers, so the offline tests run the same file).
-- Public: ShipConfig.Hulls, .Weapons, .Upgrades, .Sails, .Sim, .Combat, .Net, .hull(id), .weapon(id), .stageName(hullId, stage), .helmName(hullId).
--
-- Lore: the sourcebook has no gunpowder, so nothing here burns powder. Ship weapons
-- are sprung with leviathan sinew over bone, and fire is dwarf whale oil, which burns
-- dark red, also under water, until the oil is gone (Siren's End, Book IX).

export type Vec = { x: number, y: number, z: number }
export type Box = { id: string, min: Vec, max: Vec }
-- How a set of oars swings, in the terms of ShipConfig.Oars. A bank: one oar of a side is drawn, the others stand at `locks` (starboard; port is the mirror); Seat: how far before the lock its rower sits.
export type Swing = { Ahead: number, Astern: number, Rest: number, Back: number, Pull: number, Inboard: number, Blade: number }
export type Bank = Swing & { Seat: number, drawn: number, locks: { Vec } }
export type Hull = {
	name: string, lore: string, tier: number,
	length: number, beam: number, draft: number, deck: number,
	mass: number, crew: { min: number, max: number },
	speed: number, accel: number, drag: number, sway: number,
	turn: number, turnLag: number, rudderLag: number,
	hullHealth: number, sailHealth: number,
	mast: { x: number?, z: number, foot: number, top: number }, -- x: where the one that breaks does not stand in the middle
	batteries: { [string]: { weapon: string, count: number, from: number, to: number, y: number, spots: { { number } }? } }, -- spots: { z, y } of each, where they do not stand in one row
	eye: { back: number, up: number, side: number }?, -- the captain's camera where her stern stands too high to look over: studs behind her middle, above her, and out to the side
	weakPoints: { Vec }, sections: { Box }, beachable: boolean, oars: number, craftable: boolean,
	net: { Vec }?, -- the two ends of the boom a net swings from
	ram: number?, -- how hard she rams against other hulls of her weight and way
	rowed: boolean?, -- oars instead of sails: no wind, no mast to lose, no cloth to tear
	sit: number?, -- how deep she rides, where Sim.Sit would put a small boat's boards under water
	nose: Vec?, -- the foremost of her that stands out over the sea (x: half as wide as it is there): it strikes the water before her stem does
	prow: Vec?, -- the middle of what stands out ahead of her planks and floats too (a skull): she cannot bury it for long
	falls: number?, -- instead of Sim.AirWeight: a great hull drops off a crest and lies in the sea again at once
	bank: Bank?, -- a sailing ship's oars
	oarlock: Vec?, tiller: Vec?, -- the place the oars turn on (starboard; port is its mirror), and the place of the tiller's post
}
export type Weapon = {
	name: string, kind: string, arc: number, reload: number, stagger: number,
	speed: number, gravity: number, damage: number, sailDamage: number, spread: number,
	pitch: { min: number, max: number }, radius: number?, burn: number?, hold: number?,
	lasts: number?, falls: number?, out: number?, rail: number?, -- a cask: seconds its oil burns on the water, seconds in the air, studs/s away from the hull, studs from the deck to the rail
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
	AirWeight = 0.5, -- how much heavier she falls with her whole hull out of the water: she leaps off a crest, but never hangs above it
	Catch = 660, -- the hardest the sea catches a falling hull (studs/s2), or nobody could stand on her
	Deep = 8, DeepFrom = 1.25, -- extra damping against sinking further once her points sit this many drafts deep: decks take spray, never a sea
	Buoyancy = 1.0, -- 1 = the hull carries exactly its own weight
	Sit = 0.43, -- how far below its drawn waterline a hull rides, as a share of its draft: the stern must never hang over the foam
	HeaveDamping = 1.5, -- 1/s against the water's own rise and fall
	PitchDamping = 1.9,
	RollDamping = 1.25,
	Prow = 1.5, Reserve = 0.9, ReserveFrom = 1.1, ReserveDraft = 5, Most = 4, -- how hard what stands out ahead of her lifts; lift beyond her draft (whole from a draft of 5 studs): from so many drafts, how fast it grows, the most of it
	Glance = 0.12, Bed = 0.75, -- seconds before and after between which she feels the water move, and the share of her half length she feels it over
	Carry = 0.85, CarryPitch = 0.7, -- share of the sea's own heave and tipping that takes her along; the rest she comes late for
	Late = 0.85, LateFrom = 50, LateFull = 150, -- share of the tipping a long hull does not follow, and the lengths (studs) where that begins and is whole
	Level = 0.34, -- how much a long hull, lying on more than one wave, is held level against the slope under her
	SlamStop = 5, Shudder = 1.6, Shakes = 17, -- 1/s a blow stops the fall of a long hull's bow; how hard and how quickly she shudders after it
	Stations = 4, -- pairs of buoyancy points along the hull
	SlopePull = 1.05, -- how hard a wave face drags the ship down it: labouring up a great wave, surfing down its back
	AirDrag = 0.25, -- drag left while most of the hull is out of the water
	SlamSpeed = 15, -- studs/s at which the bow meeting water counts as a slam
	SlamLoss = 0.16, SlamHold = 0.45, SlamDip = 5, -- share of speed a full slam costs at once; 1/s it goes on costing, and holding the bow down, while the blow lasts
	Surf = 1.5, -- how much harder the back of a wave pulls her down than its face holds her: the run after the climb
	DigFrom = 2.1, DigFull = 3.4, -- the bow is under when it sits this many drafts deep, and wholly under
	DigDrag = 0.3, -- 1/s of speed lost with the bow wholly under
	LoadDeep = 0.12, -- a full hold sits her deeper by this share of her draft
	HeelTurn = 0.062, HeelMost = 0.26, -- lean out of a turn, per stud/s of speed times rad/s of turn
	HeelWind = 0.075, -- lean away from the wind under full sail
	Looms = { Ahead = 1.2, Looks = 4, From = 0, Full = 1.2 }, -- seconds a sailor looks ahead, looks in it; drafts above (or, From, below) her deck at which a sea frightens and at which it is sure to come aboard
	Capsize = 1.15, HeelRoom = 0.6, -- roll in radians the hull never passes
	GroundGrip = 3.2, -- 1/s of speed lost per stud of keel in the sand
}

-- Sail stages. Turn falls as speed rises: a ship under full sail is fast and wide, under battle sail slow and tight.
ShipConfig.Sails = {
	[0] = { name = "Furled", speed = 0, turn = 0.55, set = 0, cameraBack = 0 },
	[1] = { name = "Battle sail", speed = 0.36, turn = 1.0, set = 0.34, cameraBack = 0 },
	[2] = { name = "Half sail", speed = 0.66, turn = 0.82, set = 0.67, cameraBack = 6 },
	[3] = { name = "Full sail", speed = 1.0, turn = 0.58, set = 1.0, cameraBack = 16 },
	[4] = { name = "Every sail", speed = 1.38, turn = 0.34, set = 1.12, cameraBack = 34 }, -- for the long way: nobody fights like this
}
ShipConfig.Strokes = { [0] = "Oars in", "Slow stroke", "Steady stroke", "Hard stroke", "Every breath" } -- the same stages on a boat that is rowed
-- A stroke: seconds, how far the blade swings ahead and astern of its lock, how far it dips when it rests, comes back and pulls (radians), how far inboard of the lock
-- the hands are and outboard the blade is; then how much of her power comes and goes with it, and how hard it lifts and drops her bow (rad/s2).
ShipConfig.Oars = { Round = 3.2, Ahead = 0.55, Astern = 0.44, Rest = 0.17, Back = 0.10, Pull = 0.38, Inboard = 2.95, Blade = 7.7, Surge = 0.45, Nod = 0.22 }
ShipConfig.SailLag = 1.3 -- seconds for the crew to work one stage
ShipConfig.MostSail = 4
ShipConfig.EverySail = { Quiet = 20, Set = 2.9 } -- seconds since the last blow or volley, and the stage she must have reached, before every sail goes up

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
		name = "Rail bow", kind = "swivel", arc = 75, reload = 2.6, stagger = 0,
		speed = 320, gravity = 40, damage = 48, sailDamage = 0, spread = 0, pitch = { min = -30, max = 35 },
	},
	OilThrower = { -- lobbed from the waist over long range
		name = "Oil thrower", kind = "lob", arc = 180, reload = 14, stagger = 0.35,
		speed = 150, gravity = 62, damage = 60, sailDamage = 30, spread = 5, pitch = { min = 38, max = 62 }, radius = 14, burn = 8,
	},
	OilCask = { -- lit and rolled over a rail: bursts and burns on the water and under it; leviathans turn to it (the book's decoy). What the burning sea does to a hull is Combat.Oil
		name = "Oil casks", kind = "drop", arc = 100, reload = 6, stagger = 0,
		speed = 0, gravity = 62, damage = 30, sailDamage = 10, spread = 0, pitch = { min = -90, max = 90 }, radius = 75, burn = 8,
		lasts = 180, falls = 1, out = 11, rail = 3.6,
	},
} :: { [string]: Weapon }

ShipConfig.Hulls = {
	Skiff = {
		name = "Harbour skiff", lore = "Two oars, a rope and three lobster pots. Every captain began in one, and most would rather not say so.",
		tier = 1, length = 27, beam = 7.8, draft = 0.75, deck = 1.02, mass = 0.5, crew = { min = 1, max = 2 },
		speed = 24, accel = 0.8, drag = 0.7, sway = 2.8, turn = 0.8, turnLag = 0.3, rudderLag = 0.2,
		hullHealth = 120, sailHealth = 40, batteries = {},
		mast = { z = 0, foot = 1.5, top = 4 }, -- she has none: this is where she burns
		weakPoints = {}, sections = {
			{ id = "bow", min = v(-3.9, -0.8, -13.5), max = v(3.9, 3, -2) },
			{ id = "stern", min = v(-3.9, -0.8, -2), max = v(3.9, 3, 13.5) },
		}, beachable = true, oars = 2, craftable = true, rowed = true, sit = 0.3, oarlock = v(3.6, 2.94, 0.74),
	},
	Coaster = {
		name = "Orchard coaster", lore = "A fishing boat of the Orchard harbours. It pays its prayer-toll and keeps to the shelf.",
		tier = 1, length = 45, beam = 14.4, draft = 2.3, deck = 1.9, mass = 1.6, crew = { min = 1, max = 3 },
		speed = 40, accel = 0.55, drag = 0.5, sway = 2.3, turn = 0.54, turnLag = 0.5, rudderLag = 0.28,
		hullHealth = 320, sailHealth = 110, batteries = {
			swivel = { weapon = "RailBow", count = 1, from = -17.4, to = -17.4, y = 8.4 },
			aft = { weapon = "OilCask", count = 1, from = 22.5, to = 22.5, y = 5.9 },
		},
		mast = { z = -4.7, foot = 6.75, top = 38.3 }, -- where the main mast breaks, and its top
		weakPoints = {}, sections = {
			{ id = "bow", min = v(-6, -2.3, -22.5), max = v(6, 5.2, -5) },
			{ id = "stern", min = v(-7.2, -2.3, -5), max = v(7.2, 4.6, 22.5) },
		}, beachable = true, oars = 0, craftable = true, sit = 0.3, tiller = v(0, 6.2, 22.3), net = { v(5.67, 15.4, -0.27), v(12.69, 19.44, 4.32) },
	},
	BellTender = {
		name = "Bell tender", lore = "A squat hull with a diving bell over the stern. She goes slowly to where the others will not go at all.",
		tier = 1, length = 51, beam = 20.4, draft = 2.6, deck = 2.2, mass = 2.6, crew = { min = 1, max = 4 },
		speed = 30, accel = 0.42, drag = 0.5, sway = 2.4, turn = 0.42, turnLag = 0.65, rudderLag = 0.32,
		hullHealth = 460, sailHealth = 90, batteries = {
			swivel = { weapon = "RailBow", count = 1, from = -20, to = -20, y = 7.2 },
			aft = { weapon = "OilCask", count = 1, from = 25.5, to = 25.5, y = 6.2 },
		},
		mast = { z = -12.3, foot = 7, top = 30.5 },
		weakPoints = {}, sections = {
			{ id = "bow", min = v(-9, -2.6, -25.5), max = v(9, 5, -8) },
			{ id = "stern", min = v(-10.2, -2.6, -8), max = v(10.2, 4.5, 25.5) },
		}, beachable = false, oars = 0, craftable = true, sit = 0.3, tiller = v(0, 5, 23.6),
	},
	StormCutter = {
		name = "Storm cutter", lore = "StormWall's pilots go out in her when every other sail is coming in. The copper on her mast is not there to be pretty.",
		tier = 2, length = 78, beam = 18, draft = 4.8, deck = 3.51, mass = 4, crew = { min = 1, max = 4 },
		speed = 58, accel = 0.45, drag = 0.38, sway = 1.7, turn = 0.38, turnLag = 0.7, rudderLag = 0.35,
		hullHealth = 640, sailHealth = 240, batteries = {
			swivel = { weapon = "RailBow", count = 1, from = -20.3, to = -20.3, y = 9.2 },
			aft = { weapon = "OilCask", count = 1, from = 41.0, to = 41.0, y = 7.5 },
		},
		mast = { z = -6.5, foot = 9.45, top = 84.5 },
		weakPoints = {}, sections = {
			{ id = "bow", min = v(-6.6, -4.8, -36), max = v(6.6, 7.6, -14) },
			{ id = "waist", min = v(-9, -4.8, -14), max = v(9, 5.8, 14) },
			{ id = "stern", min = v(-8.4, -4.8, 14), max = v(8.4, 7, 41) },
		}, beachable = false, oars = 0, craftable = true, nose = v(1, 9, -50), sit = 0,
	},
	Lifter = {
		name = "Breaker's lifter", lore = "Two old hulls and a gantry between them. What she has pulled up is nailed to her, so that buyers may look before they ask.",
		tier = 2, length = 89, beam = 45, draft = 3.8, deck = 5.67, mass = 7, crew = { min = 1, max = 5 },
		speed = 32, accel = 0.26, drag = 0.42, sway = 2.6, turn = 0.24, turnLag = 1.0, rudderLag = 0.5,
		hullHealth = 980, sailHealth = 200, batteries = {
			swivel = { weapon = "RailBow", count = 1, from = -30.2, to = -30.2, y = 14.3 },
			aft = { weapon = "OilCask", count = 1, from = 43.0, to = 43.0, y = 9.7 },
		},
		mast = { x = 18.9, z = -26.1, foot = 11.6, top = 64.8 }, -- the starboard one; the other stands until the sea has her
		weakPoints = {}, sections = {
			{ id = "bow", min = v(-22, -3.8, -42), max = v(22, 11, -17) },
			{ id = "waist", min = v(-22.6, -3.8, -17), max = v(22.6, 8, 17) },
			{ id = "stern", min = v(-22, -3.8, 17), max = v(22, 12, 43) },
		}, beachable = false, oars = 0, craftable = true, sit = 0.3,
	},
	Cog = {
		name = "Orchard cog", lore = "Round as a barrel and built by people who make barrels. She carries a village's winter and arrives when she arrives.",
		tier = 2, length = 97, beam = 35, draft = 7.3, deck = 8.64, mass = 9, crew = { min = 1, max = 6 },
		speed = 36, accel = 0.24, drag = 0.4, sway = 2.2, turn = 0.25, turnLag = 1.1, rudderLag = 0.5,
		hullHealth = 1100, sailHealth = 260, batteries = {
			swivel = { weapon = "RailBow", count = 1, from = -45.4, to = -45.4, y = 29.4 },
			aft = { weapon = "OilCask", count = 1, from = 46.0, to = 46.0, y = 12.6 },
		},
		mast = { z = -1.3, foot = 16.7, top = 84.2 },
		weakPoints = {}, sections = {
			{ id = "bow", min = v(-13, -7.3, -50), max = v(13, 24, -29) },
			{ id = "waist", min = v(-17, -7.3, -29), max = v(17, 13, 19) },
			{ id = "stern", min = v(-14.5, -7.3, 19), max = v(14.5, 26, 46) },
		}, beachable = false, oars = 0, craftable = true, nose = v(6, 24, -60), sit = 0.3,
	},
	Longship = {
		name = "Dalbry longship", lore = "Built on the fjords of Dalbry: shallow, quick, rowed when the wind dies, run up any beach.",
		tier = 2, length = 105, beam = 22, draft = 2.6, deck = 2.16, mass = 5, crew = { min = 1, max = 8 },
		speed = 52, accel = 0.42, drag = 0.4, sway = 2.0, turn = 0.34, turnLag = 0.8, rudderLag = 0.4,
		hullHealth = 760, sailHealth = 220, batteries = {
			swivel = { weapon = "RailBow", count = 1, from = -41, to = -41, y = 10.3 },
			fore = { weapon = "KeelHarpoon", count = 1, from = -44, to = -44, y = 8 },
			aft = { weapon = "OilCask", count = 1, from = 52.0, to = 52.0, y = 6.2 },
		},
		mast = { z = 1.4, foot = 7.6, top = 62.9 },
		weakPoints = { v(0, 2, -18), v(0, 2, 21) }, sections = {
			{ id = "bow", min = v(-8, -2.6, -52), max = v(8, 7.5, -18) },
			{ id = "waist", min = v(-11, -2.6, -18), max = v(11, 6, 18) },
			{ id = "stern", min = v(-8, -2.6, 18), max = v(8, 7.5, 52) },
		}, beachable = true, oars = 20, craftable = true, nose = v(1, 20, -62), sit = -0.25, tiller = v(4.86, 5.94, 41.04),
		bank = { Ahead = 0.26, Astern = 0.26, Rest = 0.168, Back = 0.13, Pull = 0.33, Inboard = 6.3, Blade = 15.5, Seat = 1.55, drawn = 7, locks = {
			v(7.52, 3.92, -33.08), v(8.58, 3.92, -27.68), v(9.4, 3.92, -22.28), v(10, 3.92, -16.88), v(10.42, 3.92, -11.48), v(10.64, 3.92, -6.08), v(10.71, 3.92, -0.68), v(10.67, 3.92, 4.73), v(10.49, 3.92, 10.12), v(10.12, 3.92, 15.53),
		} },
	},
	WhiteOak = {
		name = "Onsrun white-oak", lore = "White oak so dense that the rough water off the volcanoes cannot break it. Her longboat lands where she can't.",
		tier = 3, length = 130, beam = 40.3, draft = 9.88, deck = 11.7, mass = 14, crew = { min = 1, max = 10 },
		speed = 46, accel = 0.26, drag = 0.32, sway = 1.7, turn = 0.27, turnLag = 1.15, rudderLag = 0.5,
		hullHealth = 1650, sailHealth = 360, batteries = {
			port = { weapon = "RibBow", count = 4, from = -22.75, to = 18.2, y = 16.1 },
			starboard = { weapon = "RibBow", count = 4, from = -22.75, to = 18.2, y = 16.1 },
			swivel = { weapon = "RailBow", count = 2, from = 27.3, to = 27.3, y = 17.7 },
			fore = { weapon = "KeelHarpoon", count = 1, from = -53.6, to = -53.6, y = 25.6 },
			aft = { weapon = "OilCask", count = 1, from = 66.0, to = 66.0, y = 15.7 },
		},
		mast = { z = -16.8, foot = 22.1, top = 118.3 }, -- where the mast breaks, and its top
		weakPoints = { v(19.4, 5, -26), v(19.4, 5, 24), v(-19.4, 5, -26), v(-19.4, 5, 24) }, sections = {
			{ id = "bow", min = v(-16, -9.9, -66), max = v(16, 26, -31) },
			{ id = "waist", min = v(-20.2, -9.9, -31), max = v(20.2, 18, 34) },
			{ id = "stern", min = v(-16, -9.9, 34), max = v(16, 36, 66) },
		}, beachable = false, oars = 0, craftable = true, nose = v(2, 25, -76), sit = 0.28, falls = 2,
	},
	Ironside = {
		name = "Ashen ironside", lore = "Hardwood under iron tempered in the volcano. A roof of plates keeps the ash off her crew, and everything else.",
		tier = 3, length = 146, beam = 43.9, draft = 10.9, deck = 9.88, mass = 24, crew = { min = 1, max = 12 },
		speed = 44, accel = 0.16, drag = 0.26, sway = 1.6, turn = 0.21, turnLag = 1.45, rudderLag = 0.6, ram = 1.7,
		hullHealth = 2600, sailHealth = 340, batteries = {
			port = { weapon = "RibBow", count = 6, from = -45.5, to = 29.9, y = 16.8 },
			starboard = { weapon = "RibBow", count = 6, from = -45.5, to = 29.9, y = 16.8 },
			swivel = { weapon = "RailBow", count = 1, from = -66.3, to = -66.3, y = 18.7 },
			aft = { weapon = "OilCask", count = 1, from = 76, to = 76, y = 14 },
		},
		mast = { z = 10, foot = 30.7, top = 127.4 },
		weakPoints = { v(20.2, 3.5, -30), v(20.2, 3.5, 30), v(-20.2, 3.5, -30), v(-20.2, 3.5, 30) }, sections = {
			{ id = "bow", min = v(-13, -10.9, -73), max = v(13, 20, -48) },
			{ id = "waist", min = v(-22, -10.9, -48), max = v(22, 26, 39) },
			{ id = "stern", min = v(-17, -10.9, 39), max = v(17, 38, 73) },
		}, beachable = false, oars = 0, craftable = true, nose = v(3, 2, -108), prow = v(0, 7, -78), sit = 0.28, falls = 2,
	},
	Jaeger = {
		name = "Jaeger", lore = "The working fleet of Siren's End: a dark hull carried in the ribs of a dwarf whale, built by the bone-shipwrights.",
		tier = 4, length = 156, beam = 42.5, draft = 11.2, deck = 13.5, mass = 20, crew = { min = 1, max = 12 },
		speed = 56, accel = 0.24, drag = 0.28, sway = 1.55, turn = 0.26, turnLag = 1.25, rudderLag = 0.55,
		hullHealth = 2300, sailHealth = 460, batteries = {
			port = { weapon = "RibBow", count = 7, from = -33.8, to = 31.2, y = 17.4 },
			starboard = { weapon = "RibBow", count = 7, from = -33.8, to = 31.2, y = 17.4 },
			swivel = { weapon = "RailBow", count = 2, from = 44.2, to = 44.2, y = 30.4 },
			fore = { weapon = "KeelHarpoon", count = 1, from = -65, to = -65, y = 25.5 },
			waist = { weapon = "OilThrower", count = 1, from = 16.9, to = 16.9, y = 18 },
			aft = { weapon = "OilCask", count = 1, from = 84, to = 84, y = 14 },
		},
		mast = { z = 8.4, foot = 26.5, top = 153.9 },
		weakPoints = { v(20.6, 6, -34), v(21.2, 6, 0), v(20.6, 6, 34), v(-20.6, 6, -34), v(-21.2, 6, 0), v(-20.6, 6, 34) },
		sections = {
			{ id = "bow", min = v(-16, -11.2, -80), max = v(16, 28, -46) },
			{ id = "waist", min = v(-21.2, -11.2, -46), max = v(21.2, 21, 39) },
			{ id = "stern", min = v(-18, -11.2, 39), max = v(18, 38, 83) },
		}, beachable = false, oars = 0, craftable = true, nose = v(5, 21, -128), prow = v(0, 8, -104), sit = 0.28, falls = 2,
	},
	Bulwark = {
		name = "Sovereign's bulwark", lore = "A piece of StormWall that was asked to leave the harbour. Wall, towers, keep and all, and the rods to take the lightning.",
		tier = 5, length = 273, beam = 84, draft = 21.7, deck = 31.2, mass = 84, crew = { min = 1, max = 12 },
		speed = 40, accel = 0.11, drag = 0.2, sway = 1.35, turn = 0.135, turnLag = 2.3, rudderLag = 0.9,
		hullHealth = 5200, sailHealth = 640, batteries = {
			port = { weapon = "RibBow", count = 12, from = -96.1, to = 38.8, y = 50, spots = { { -96.1, 61.8 }, { -78.4, 50.1 }, { -69.8, 36.6 }, { -65.4, 50.1 }, { -43.4, 61.8 }, { -26.4, 50.1 }, { -17.1, 36.6 }, { -13.3, 50.1 }, { 9.3, 61.8 }, { 25.7, 50.1 }, { 32.6, 36.6 }, { 38.8, 50.1 } } },
			starboard = { weapon = "RibBow", count = 12, from = -96.1, to = 38.8, y = 50, spots = { { -96.1, 61.8 }, { -78.4, 50.1 }, { -69.8, 36.6 }, { -65.4, 50.1 }, { -43.4, 61.8 }, { -26.4, 50.1 }, { -17.1, 36.6 }, { -13.3, 50.1 }, { 9.3, 61.8 }, { 25.7, 50.1 }, { 32.6, 36.6 }, { 38.8, 50.1 } } },
			swivel = { weapon = "RailBow", count = 2, from = -114, to = -114, y = 59.6 },
			aft = { weapon = "OilCask", count = 1, from = 142, to = 142, y = 44 },
		},
		mast = { z = 3.1, foot = 57.4, top = 223.2 },
		weakPoints = { v(42, 12, -70), v(42, 12, 0), v(42, 12, 70), v(-42, 12, -70), v(-42, 12, 0), v(-42, 12, 70) }, sections = {
			{ id = "bow", min = v(-38, -21.7, -140), max = v(38, 92, -102) },
			{ id = "waist", min = v(-42, -21.7, -102), max = v(42, 57, 59) },
			{ id = "stern", min = v(-40, -21.7, 59), max = v(40, 170, 141) },
		}, beachable = false, oars = 0, craftable = true, nose = v(12, 30, -148), sit = 0.42, falls = 2, eye = { back = 69, up = 114, side = 190 },
	},
	Deepmaw = {
		name = "Deepmaw", lore = "The great hunter of Siren's End. The beast whose hide she wears chased ships for ninety years, and nobody has managed to break it of the habit.",
		tier = 5, length = 255, beam = 57.2, draft = 16.9, deck = 19.5, mass = 46, crew = { min = 1, max = 12 },
		speed = 62, accel = 0.18, drag = 0.22, sway = 1.4, turn = 0.175, turnLag = 1.8, rudderLag = 0.7,
		hullHealth = 3700, sailHealth = 520, batteries = {
			port = { weapon = "RibBow", count = 8, from = -65, to = 44.2, y = 23.9, spots = { { -65, 23.9 }, { -51.4, 23.9 }, { -37.7, 23.9 }, { -24.1, 23.9 }, { -10.4, 23.9 }, { 16.9, 23.9 }, { 30.6, 23.9 }, { 44.2, 23.9 } } },
			starboard = { weapon = "RibBow", count = 8, from = -65, to = 44.2, y = 23.9, spots = { { -65, 23.9 }, { -51.4, 23.9 }, { -37.7, 23.9 }, { -24.1, 23.9 }, { -10.4, 23.9 }, { 16.9, 23.9 }, { 30.6, 23.9 }, { 44.2, 23.9 } } },
			swivel = { weapon = "RailBow", count = 2, from = 67.6, to = 67.6, y = 49.9 },
			fore = { weapon = "KeelHarpoon", count = 1, from = -94.9, to = -94.9, y = 39.3 },
			aft = { weapon = "OilCask", count = 1, from = 136, to = 136, y = 24 },
		},
		mast = { z = -59.5, foot = 36.4, top = 178.1 },
		weakPoints = { v(28, 8, -52), v(28.4, 8, 6), v(27, 8, 56), v(-28, 8, -52), v(-28.4, 8, 6), v(-27, 8, 56) }, sections = {
			{ id = "bow", min = v(-22, -16.9, -150), max = v(22, 64, -78) },
			{ id = "waist", min = v(-28.6, -16.9, -78), max = v(28.6, 32, 52) },
			{ id = "stern", min = v(-25, -16.9, 52), max = v(25, 62, 140) },
		}, beachable = false, oars = 0, craftable = true, nose = v(17, 34, -216), prow = v(0, 14, -146), sit = 0.38, falls = 2, eye = { back = 122, up = 84, side = 185 },
	},
} :: { [string]: Hull }
-- Not here on purpose: Titans (six survive, one per house, none may be built without a
-- leviathan rite) and ghostwood (eleven hulls exist). They are the houses' ships, met at sea.

ShipConfig.HullOrder = { "Skiff", "Coaster", "BellTender", "StormCutter", "Lifter", "Cog", "Longship", "WhiteOak", "Ironside", "Jaeger" }

-- Where her lanterns throw their light from: over the stern, and at the prow when a deep-water lantern is fitted.
ShipConfig.Lamps = {
	Jaeger = { stern = v(0, 41.1, 104), prow = v(0, 44.6, -100.1) }, WhiteOak = { stern = v(-8.3, 33, 67.6), prow = v(16.2, 37.1, -62.5) }, Ironside = { stern = v(-9.6, 35.9, 78.7), prow = v(0, 30.6, -74.4) },
	Bulwark = { stern = v(0, 206.2, 103.9), prow = v(0, 73.8, -150.1) }, Deepmaw = { stern = v(0, 115.7, 197.6), prow = v(21.6, 59.4, -118.9) },
	StormCutter = { stern = v(0, 13.2, 39.2), prow = v(0, 14.4, -38.4) }, Lifter = { stern = v(16.2, 16.7, 35.1), prow = v(16.2, 13.3, -47.1) },
	Cog = { stern = v(3, 34.8, 46.2), prow = v(0, 28.5, -57.4) }, Longship = { stern = v(0, 20.3, 51.6), prow = v(0, 17.9, -60.7) },
	Skiff = { stern = v(0, 5, 11.2), prow = v(0, 6.2, -14.9) }, Coaster = { stern = v(2.6, 8.9, 20), prow = v(0, 12.2, -23.8) }, BellTender = { stern = v(7.8, 9.3, 18.9), prow = v(0, 12, -27.7) },
} :: { [string]: { stern: Vec, prow: Vec } }

-- [ElysiumThieves] What her stern lantern hangs from on the plain stand-in hulls, { aft, up } seen from the lantern: the lamp thieves climb and wind round it.
ShipConfig.LampPosts = {
	Jaeger = { { 6, -29 }, { 7, -18 }, { 8, -9 }, { 8, -3 }, { 6, 3 }, { 2.5, 5 }, { 0, 3 } }, WhiteOak = { { 0, -17 }, { 0, -0.9 } },
	Longship = { { 6, -22 }, { 7, -14 }, { 8, -6 }, { 8.5, -1 }, { 7, 3 }, { 3, 5 }, { 0, 3 } }, Coaster = { { 0, -4.6 }, { 0, -0.9 } },
} :: { [string]: { { number } } }

-- Where new planks go on when the hull is mended at sea, one place per repair: starboard is +x, turn follows the bend of the side.
-- Measured on the models (between the ribs, above the bows). Hulls without an entry show no planks.
ShipConfig.LampCast = "#FF8F45" -- what a lantern of red whale oil throws on wood, cloth and water: amber, or the wine sails turn bright red
ShipConfig.NewWood = "#7D5A3A"
ShipConfig.Nails = "#1E1A1A"
-- The three boards of a repair, nailed on in a hurry: { height, along the side, length, tilt in degrees, how far it stands off }.
ShipConfig.Boards = {
	{ { -1.15, -0.5, 6.4, 3.5, 0.02 }, { 0.05, 0.7, 5.2, -2.5, 0.18 }, { 1.2, -0.2, 7.0, 1.5, 0 } },
	{ { -1.2, 0.6, 5.4, -4, 0 }, { -0.05, -0.6, 7.2, 2, 0.16 }, { 1.1, 0.4, 4.8, 5.5, 0.05 } },
}
-- The first is where the plank for the menders hangs (ShipDeck.stage).
ShipConfig.Planks = {
	Skiff = { { x = -3.91, y = 1.76, z = -2, turn = -0.07 }, { x = 3.94, y = 1.76, z = 2.4, turn = -0.03 }, { x = -3.77, y = 1.76, z = 5.2, turn = 0.09 }, { x = 3.43, y = 1.76, z = -5.4, turn = 0.21 } },
	Coaster = { { x = -6.87, y = 2.7, z = -2.4, turn = -0.04 }, { x = 6.91, y = 2.7, z = 2.2, turn = -0.01 }, { x = -6.67, y = 2.7, z = 8, turn = 0.07 }, { x = 6.19, y = 2.7, z = -8.6, turn = 0.19 }, { x = -6.14, y = 2.7, z = 13.5, turn = 0.12 }, { x = 5.18, y = 2.7, z = -12.6, turn = 0.31 } },
	BellTender = { { x = -9.56, y = 2.7, z = -2.6, turn = -0.01 }, { x = 9.55, y = 2.7, z = 2.6, turn = -0.01 }, { x = -9.35, y = 2.7, z = 9.5, turn = 0.05 }, { x = 9.21, y = 2.7, z = -9, turn = 0.12 }, { x = -8.83, y = 2.7, z = 16.5, turn = 0.09 }, { x = 8.04, y = 2.7, z = -14.5, turn = 0.32 } },
	StormCutter = { { x = -8.80, y = 2.56, z = -3.4, turn = -0.06 }, { x = 8.90, y = 2.56, z = 3.0, turn = -0.01 }, { x = -8.65, y = 2.72, z = 11.3, turn = 0.05 }, { x = 7.68, y = 2.78, z = -12.2, turn = 0.19 }, { x = -8.15, y = 2.97, z = 18.3, turn = 0.09 }, { x = 6.61, y = 3.05, z = -17.0, turn = 0.25 } },
	Lifter = { { x = -22.43, y = 4.03, z = -4.2, turn = -0.01 }, { x = 22.44, y = 4.03, z = 3.8, turn = -0.01 }, { x = -22.22, y = 4.15, z = 13.9, turn = 0.05 }, { x = 22.10, y = 4.21, z = -15.2, turn = 0.06 }, { x = -21.66, y = 4.34, z = 22.0, turn = 0.10 }, { x = 21.64, y = 4.42, z = -21.2, turn = 0.09 } },
	Cog = { { x = -16.26, y = 8.55, z = -3.9, turn = -0.02 }, { x = 16.27, y = 8.56, z = 3.5, turn = -0.01 }, { x = -15.82, y = 9.00, z = 13.1, turn = 0.10 }, { x = 15.58, y = 9.00, z = -14.6, turn = 0.12 }, { x = -14.60, y = 9.70, z = 21.0, turn = 0.22 }, { x = 14.57, y = 9.54, z = -20.8, turn = 0.19 } },
	Longship = { { x = -10.95, y = 3.08, z = -5.3, turn = -0.02 }, { x = 10.96, y = 3.08, z = 4.7, turn = -0.02 }, { x = -10.20, y = 3.16, z = 17.5, turn = 0.11 }, { x = 10.02, y = 3.19, z = -19.1, turn = 0.11 }, { x = -8.70, y = 3.44, z = 27.8, turn = 0.19 }, { x = 8.90, y = 3.43, z = -26.7, turn = 0.17 } },
	WhiteOak = { { x = -19.35, y = 12.6, z = -5.2, turn = -0.02 }, { x = 19.37, y = 12.6, z = 4.6, turn = -0.01 }, { x = -18.76, y = 12.6, z = 20.8, turn = 0.08 }, { x = 18.62, y = 12.6, z = -19.5, turn = 0.09 }, { x = 17.55, y = 12.6, z = 31.2, turn = -0.16 }, { x = -17.23, y = 12.6, z = -29.9, turn = -0.17 } },
	Ironside = { { x = -20.05, y = 7.02, z = -5.8, turn = -0.01 }, { x = 20.05, y = 7.02, z = 5.1, turn = -0.01 }, { x = -19.38, y = 7.02, z = 23.3, turn = 0.06 }, { x = 19.53, y = 7.02, z = -21.8, turn = 0.07 }, { x = 18.37, y = 7.02, z = 34.9, turn = -0.1 }, { x = -18.33, y = 7.02, z = -33.5, turn = -0.14 } },
	Jaeger = { { x = -21.02, y = 10.66, z = -6.2, turn = -0.02 }, { x = 21.05, y = 10.66, z = 5.5, turn = -0.01 }, { x = -20.69, y = 10.66, z = 25, turn = 0.03 }, { x = 20.16, y = 10.66, z = -23.4, turn = 0.09 }, { x = 20.12, y = 10.66, z = 37.4, turn = -0.06 }, { x = -18.53, y = 10.66, z = -35.9, turn = -0.17 } },
	Bulwark = { { x = -42.07, y = 16.66, z = -17.0, turn = -0.00 }, { x = 42.07, y = 16.66, z = -17.0, turn = 0.00 }, { x = -41.19, y = 16.80, z = 71.7, turn = 0.03 }, { x = 41.33, y = 16.77, z = -69.7, turn = 0.05 }, { x = 40.40, y = 17.05, z = 93.8, turn = -0.04 }, { x = -41.33, y = 16.77, z = -69.7, turn = -0.05 } },
	Deepmaw = { { x = -28.41, y = 7.27, z = -16.9, turn = -0.04 }, { x = 28.56, y = 7.40, z = 19.5, turn = -0.02 }, { x = -27.50, y = 8.45, z = 50.0, turn = 0.06 }, { x = 24.87, y = 8.43, z = -55.7, turn = 0.14 }, { x = 27.01, y = 8.88, z = 58.1, turn = -0.07 }, { x = -24.01, y = 8.75, z = -61.2, turn = -0.16 } },
} :: { [string]: { { x: number, y: number, z: number, turn: number } } }

-- How large the boards of a repair are on her: a skiff is not mended with a Jaeger's planking.
ShipConfig.BoardSize = { Skiff = 0.34, Coaster = 0.52, BellTender = 0.52, StormCutter = 0.6, Lifter = 0.6, Cog = 0.95, Longship = 0.62, WhiteOak = 1.2, Ironside = 1.2, Jaeger = 1.25, Bulwark = 1.7, Deepmaw = 1.45 } :: { [string]: number }

-- The colour of the sails, all of one colour. Their picture is undyed cloth (ShipMeshes.Pale); "own" = they keep the picture of their mesh (a drake's hide); a fitted set of sails brings its own.
ShipConfig.Cloth = "#551523"
ShipConfig.Cloths = { Coaster = "#EBE0C9", BellTender = "#C6CAC8", StormCutter = "#DECFAB", Lifter = "#A89685", Cog = "#808C69", Longship = "#6B8599", WhiteOak = "#F2EBDC", Ironside = "#9C7258", Bulwark = "#CCDBE0", Deepmaw = "own" } :: { [string]: string } -- plain cloth, no sign on any sail

-- What a fitted part does to how she looks, besides its own mesh Fit_<id> (ShipMeshes.<hull>Fits): cloth and bow colours, and the light.
ShipConfig.Looks = {
	WaxedSails = { sails = "#D9CDB4" }, StormCanvas = { sails = "#5F6B73" }, HushHideSails = { sails = "#C9CED2" },
	AshBowArms = { bows = "#A07C50" }, StormLimbBows = { bows = "#86A0AA" },
	RedLantern = { light = "Health" }, SeamLantern = { light = "Tide" }, DrownedLantern = { light = "Ink" },
} :: { [string]: { sails: string?, bows: string?, light: string? } }

-- Upgrades: each level multiplies one field. Parts are item ids (CompanyData.Items, CraftData); the last level wants a piece of a leviathan.
ShipConfig.UpgradeOrder = { "Hull", "Sails", "Rudder", "Bows", "Ram" }
ShipConfig.Upgrades = {
	Hull = { name = "Hull", field = "hullHealth", per = 0.18, levels = 5, parts = { "ShipTimber", "Bar_Iron" }, last = "LeviathanRib" },
	Sails = { name = "Rig", field = "speed", per = 0.03, levels = 4, parts = { "SailCanvas", "ShipTimber" }, last = "LeviathanFin" },
	Rudder = { name = "Steering", field = "turn", per = 0.05, levels = 4, parts = { "ShipTimber", "Bar_Iron" }, last = "LeviathanVertebra" },
	Bows = { name = "Bows", field = "damage", per = 0.10, levels = 5, parts = { "WhaleBone", "WhaleSinew" }, last = "LeviathanSinew" },
	Ram = { name = "Stem", field = "ram", per = 0.25, levels = 3, parts = { "Bar_Iron", "ShipTimber" }, last = "LeviathanTusk" },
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
	-- burning oil on the water, for the share of her that lies in it (0 to 1)
	Oil = {
		Every = 0.5, -- seconds between two reports of the fire
		Hull = 0.035, Sails = 0.05, -- share of a whole hull and of whole sails lost a second when she lies in it from stem to stern
		Burns = { 3, 9 }, -- seconds she burns on after a touch, and after lying in it whole
		Most = 0.02, -- but no longer than this many seconds for each point of hull: a skiff is soon burnt through
		Wet = 0.5, Brace = 0.4, -- how much of it a wet deck keeps off, and how much sooner braced hands have it out
		Dries = 14, Soaks = 0.35, -- seconds a deck stays wet once the bow has been this far under
		Quiet = 5, -- seconds out of the fire before the crew calls it out again
		Blame = 200, Keeps = 32, -- studs round a cask in which what burns is its owner's work, casks remembered
	},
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
	JerkMost = 24, LineJerk = 0.5, LineDip = 0.03, -- studs/s of parting that count when the slack runs out, the share of them the line takes away, radians/s of dip for each stud/s
	SideHide = 150, -- widest distance at which a volley line is still drawn, in studs of travel (see ShipGunnery.preview)
}

-- A great whirlpool, as a ship feels it (ShipWhirl). Its water, stream and foam are the sea's numbers.
ShipConfig.Whirl = {
	Edge = 2400, Fade = 500, Throat = 190, -- the same as the sea's (SeaConfig.Whirls)
	Free = 0.5, -- share of outward course up to which the stream slips along the hull
	Grab = 54, GrabCalm = 0.55, GrabFoam = 0.9, GrabNear = 620, -- studs/s a ship across the stream is dragged inward, on dark and on white water, at full strength inside GrabNear
	GrabLoad = 0.35, -- and how much harder with a full hold
	Carried = 0.85, Heavy = 0.8, WallFull = 700, -- on the spinning wall: share of its slope that only holds her in the turn, how much later she answers the wheel, and studs from the middle where both are whole
	Bite = 0.6, BiteWay = 28, BiteFrom = 260, BiteFull = 420, -- share of the pull a hull lying along the wall sheds, the way she needs for it (studs/s), and studs from the middle where her keel begins to bite and where it holds whole
	Round = 0.65, -- share of the way round the hole that turns her head by itself; Shear does the rest
	Shear = 0.35, -- share of the water's own twist that turns her head
	SlantDark = 0.56, SlantFoam = 0.35, -- outward share of the best course
	StrainFrom = 520, Strain = 0.014, BraceCut = 0.7, -- share of the hull a second at the brim; what a braced crew saves
	SailsFrom = 950, SailStrain = 0.006, -- every sail set in there tears a little each second
	Rings = { { within = 2400 }, { within = 950 }, { within = 500 }, { within = 190 } },
	Wrecks = { Count = 7, Life = 280, From = 1500, To = 200, Turn = 19000, Radius = 9, Every = 4, Damage = 5.5, From0 = 8 }, -- damage per stud/s of way over From0, on a ship's own way through the water
	Holds = 0.35, FallKeeps = 0.6, -- share of the hull with which she survives the Falls, and what she keeps of it
	Shun = 1500, -- studs from the middle at which a captain who is no player turns back
	CallEvery = 14, -- seconds between two calls of dark water
	Fall = { In = 30, Turn = 1, Slows = 0.9, Tips = 2.4, Steep = 1.15, Hangs = 1.3, Sag = 5, Heel = 0.35, Drop = 24, Rush = 2.4 }, -- studs/s inward, radians her bow is drawn round, 1/s, seconds until she stands on her head, radians, seconds she hangs on the edge, studs she sinks meanwhile, radians she rolls over, studs/s2 / 2, seconds until she falls no faster
	Toss = { From = 1500, Calm = 0.3, Beat = 1.5, Heave = 24, Pitch = 2.2, Arm = 3, Roll = 1.1, Heel = 0.55, Bank = 0.5 }, -- studs from the middle where the race takes hold of the hull; its share on dark water; radians/s of its beat for a hull of 100 studs; studs/s2, then radians/s2
	PerilFrom = 900, PerilFull = 450, -- studs from the middle at which the first of the crew takes hold of something, and the last
	Swallow = 7, -- seconds from the brim until she is out of sight
}

ShipConfig.Net = {
	InputHz = 15, StateHz = 10, -- helm inputs up, ship states down
	SnapStuds = 24, -- a prediction further off than this jumps instead of easing
	EaseSeconds = 0.35,
	Interest = 2600, -- studs within which a client hears about a ship
	FireTolerance = 0.25, -- seconds of lag forgiven on a volley's reload
	AimTolerance = 6, -- degrees
	ClimbReach = 14, -- studs from the side at which a swimmer may climb aboard
	ClimbSpeed = 12, -- studs/s above which nobody gets a hold
	DeckReach = 1.5, -- studs outside the deck boxes at which a sailor still rides the ship
}

-- Where each hull cuts the water: half breadths from bow to stern at her waterline (y) and `up` studs above it, x = how far each of two hulls
-- lies from the middle. Measured on the models by model/waterline.py. A hull without an entry gets a plain ship's lines from her length and beam.
ShipConfig.Lines = {
	Skiff = { x = 0, y = 0.22, up = 0.94, bow = -11.9, stern = 12.6, low = { 1.0, 2.3, 3.3, 3.6, 3.7, 3.6, 3.2, 2.7, 1.5 }, high = { 1.4, 2.7, 3.6, 3.9, 4.0, 4.0, 3.6, 3.4, 2.6 } },
	Coaster = { x = 0, y = 0.69, up = 1.73, bow = -20.0, stern = 21.5, low = { 2.2, 5.1, 6.4, 7.0, 7.0, 7.0, 6.6, 5.9, 4.2 }, high = { 2.4, 5.3, 6.3, 7.0, 7.1, 7.1, 6.7, 5.9, 5.3 } },
	BellTender = { x = 0, y = 0.78, up = 2.45, bow = -23.3, stern = 24.3, low = { 5.3, 8.2, 9.5, 9.9, 9.9, 9.9, 9.8, 9.5, 9.3 }, high = { 4.6, 7.9, 9.1, 9.3, 9.4, 9.3, 9.1, 8.5, 7.7 } },
	StormCutter = { x = 0, y = -0.24, up = 2.16, bow = -32.6, stern = 35.3, low = { 2.0, 5.7, 7.7, 8.8, 8.9, 8.9, 8.3, 7.4, 4.6 }, high = { 2.7, 6.0, 7.9, 8.8, 9.0, 8.9, 8.3, 7.8, 6.9 } },
	Lifter = { x = 16.2, y = 1.14, up = 5.40, bow = -42.7, stern = 42.5, low = { 2.0, 3.9, 5.6, 6.2, 6.2, 6.2, 5.7, 4.9, 2.2 }, high = { 2.2, 4.5, 5.3, 5.7, 5.7, 5.7, 5.4, 4.0, 1.6 } },
	Cog = { x = 0, y = 2.19, up = 4.32, bow = -42.5, stern = 40.6, low = { 7.1, 11.8, 15.6, 16.4, 16.6, 16.5, 15.9, 13.3, 7.2 }, high = { 8.6, 14.2, 15.6, 16.4, 16.6, 16.5, 15.9, 14.9, 9.1 } },
	Longship = { x = 0, y = -0.65, up = 2.64, bow = -51.4, stern = 51.4, low = { 1.0, 4.0, 5.9, 6.9, 7.0, 6.9, 6.0, 4.1, 1.0 }, high = { 3.0, 7.1, 9.3, 10.5, 10.5, 10.5, 9.6, 7.2, 3.0 } },
	WhiteOak = { x = 0, y = 2.77, up = 5.85, bow = -65.4, stern = 66.4, low = { 7.5, 14.4, 17.9, 19.9, 20.0, 19.7, 18.2, 14.6, 7.9 }, high = { 9.6, 15.5, 18.9, 20.1, 20.2, 20.1, 19.3, 15.7, 11.1 } },
	Ironside = { x = 0, y = 3.05, up = 5.27, bow = -81.6, stern = 76.1, low = { 9.8, 16.2, 20.1, 21.5, 21.7, 21.6, 20.9, 19.1, 17.5 }, high = { 4.8, 13.8, 17.4, 19.1, 19.3, 19.2, 18.2, 16.0, 13.9 } },
	Jaeger = { x = 0, y = 3.14, up = 6.75, bow = -77.1, stern = 81.7, low = { 8.6, 14.5, 19.3, 21.0, 21.1, 21.0, 20.1, 18.8, 13.8 }, high = { 10.4, 16.8, 19.6, 20.8, 20.9, 20.9, 20.5, 20.0, 17.4 } },
	Bulwark = { x = 0, y = 9.11, up = 15.60, bow = -132.6, stern = 139.3, low = { 29.5, 40.3, 42.0, 42.1, 42.1, 42.0, 41.6, 40.6, 38.3 }, high = { 30.7, 40.3, 42.4, 42.5, 42.5, 42.5, 42.1, 41.1, 39.1 } },
	Deepmaw = { x = 0, y = 6.42, up = 9.75, bow = -128.8, stern = 132.7, low = { 10.7, 20.3, 25.0, 28.7, 28.9, 28.8, 26.9, 24.1, 16.2 }, high = { 12.3, 20.1, 24.8, 28.1, 28.2, 28.1, 26.7, 24.8, 20.4 } },
} :: { [string]: { x: number, y: number, up: number, bow: number, stern: number, low: { number }, high: { number } } }

-- The water round a hull (ShipWash). Studs, seconds, studs/s; sizes are for a hull of 100 studs.
ShipConfig.Wash = {
	-- by quality: places along the bow where water leaves her, rows of it in the air, picture dots between two, skins, loose drops, cells across the window, dots of the foam's picture
	Stations = { [0] = 8, 12, 20, 26 }, Rows = { [0] = 10, 16, 24, 32 }, Fine = { [0] = 3, 4, 5, 5 }, Skins = { [0] = 1, 1, 1, 2 }, Drops = { [0] = 0, 60, 200, 420 }, Cells = { [0] = 32, 64, 64, 128 }, Foam = { [0] = 64, 128, 256, 512 },
	Window = 256, Astern = 46, -- width of the water that is worked out, and how far behind her middle its own middle lies
	Reach = 0.42, Crowd = 1.25, -- share of her length along which she throws, places crowd towards the stem
	Quick = 14, -- how soon a blow is felt
	Parts = 13, -- parting a flat sea never throws harder than this: she has to fall into it
	Cut = 1.5, Drop = 1.35, Flat = 0.5, Flare = 0.6, Most = 34, -- how hard parting the sea and falling into it push, a flat side, a flared one, the hardest throw
	Great = 0.65, GreatFrom = 1.05, GreatFull = 1.35, Longer = 0.4, Veils = { 0.12, 1.2, 2.2 }, Burst = 62, BurstFrom = 3, BurstFull = 10, BurstLasts = 0.55, BurstTo = 0.3, Curtain = { 3.6, 1, 2.6 }, CurtainDrops = 2.2, -- a hull longer than so many hundred studs falls into the sea with so much more weight, whole from the second length, and strikes it with more of her side; of what her lip loses, the share that hangs as fine spray, its size, at least and more
	Plume = { 420, 26, 36, 15, 2, 3.2, 0.2, 0.4, 0.65 }, -- white water that bursts up where a great bow digs in: patches a second, how fast up at least and more, how fast out, their size at least and more, the share of her length it comes from, how many of them fall back over her deck, from how hard a blow on
	Falls = { 3, 3, 0.1 }, -- her bow counts as falling: not yet when it rises so fast, whole when it falls so fast; the share of her length that is her bow
	Gap = { [0] = 5, 3.4, 2.2, 1.5 }, Points = { [0] = 8, 12, 18, 24 }, After = 1.9, Spills = { [0] = 8, 12, 20, 26 }, -- the wave she throws aside: studs between two slices, bits in one, how many times the stretch she throws along it lasts; places where a deck runs off
	Tilts = 0.3, Uneven = 0.28, -- so much deeper on one side (in beams) counts as leaning hard; how much more that side throws
	Over = 24, -- thrown harder than this, some of it comes down on her own deck
	Laps = 0.8, Pile = 0.012, PileMost = 6, Broad = 10, Off = 3, Rises = 16, -- slower than this nothing moves; the sea piling up at her side: how much for the square of a throw, most, breadth, how far out, how fast
	Farthest = 62, Walls = 0.35, Tame = { 0.85, 1.6, 0.6 }, -- no throw is harder, whatever her size, but that of a wall of a bow by so much; from so many hundred studs on, over so many more, the rubbing foams that much less
	Ahead = 2.5, -- how far before a wall of a bow the swell stands
	Blunt = { 0.5, 0.3, 0.08 }, -- a stem wider than this share of her half beam is a wall, how much wider makes a full one, the share of her length it works on
	Rubs = { 8, 2, 0.012, 7 }, -- foam a great hull drags along: patches a step, their breadth, how much for each stud a second, how far out
	Froth = 0.05, Drags = 0.55, -- how much rubbing at the planks foams, how it is shoved aside
	Rings = 1.1, Again = 0.35, Bits = 3, Crumbs = 1.3, -- a bit that strikes the sea: the ring it raises, how often it splashes once more
	Blade = { 2.6, 0.7 }, -- an oar's blade: how wide it foams, how much
	Lands = 0.42, Mark = 4, Slides = 0.45, -- a bit of water coming down: its foam, how wide, share of its way it goes on
	Rail = 0.04, Aboard = 0.005, Drain = 3.6, Runs = { 0.28, 0.8, 3.5 }, -- bulwark over the deck in beams, water a bit brings on deck, seconds until a flooded deck is dry, where along her it runs off and every how many places there is a gap
}

-- Green water on deck (DeckWash). Studs, seconds.
ShipConfig.Deck = {
	Shortest = 70, -- a smaller hull shakes it off before anyone sees it run
	Rows = { [0] = 10, 14, 22, 32 }, Across = { [0] = 8, 8, 9, 11 }, -- by quality: places along her deck and across it (8 at least)
	Fills = 7, Most = 3.2, Rush = 24, -- how soon it stands as high as the sea outside, the deepest it stands (for 100 studs of hull), how fast it comes aft
	Fall = 40, Rubs = 0.5, Fastest = 55, -- studs/s2 down the slope of her deck, 1/s it is held by planks and gear, studs/s
	Drains = 1.7, Leans = 5, Clears = 5, -- seconds until most has run out, how much sooner when she leans, until its foam is gone
	Pours = 0.16, Poured = 1.6, -- how much of what is thrown over the rail stays, and the deepest that alone makes it
	Tips = 0.8, Rough = 0.8, Awash = 2.4, Camber = 0.7, -- share of her lean at which it heaps up, how uneven it runs, depth from which it hides the planks, how much higher her deck is in the middle (100 studs of hull)
}

-- The strip of finer sea round a hull (ShipSkirt). Studs from the planks outwards (inside them below zero), by quality.
ShipConfig.Skirt = {
	Rows = { [0] = { -3, -0.4, 3, 11 }, { -3, -0.4, 1.5, 4.5, 11, 20 }, { -3, -0.4, 0.8, 2.6, 5.2, 11, 22, 38 }, { -3, -0.4, 0.5, 1.4, 2.6, 4.2, 6.6, 11, 17, 26, 38 } },
	Along = { [0] = 10, 16, 28, 40 }, Fan = { [0] = 1, 2, 3, 4 }, -- places along a side, steps round the stem and the stern
	Wall = 20, -- an end broader than twice this is a wall
	Solid = 11, -- so far out it is water; beyond that it only carries foam
	Tries = 2, Under = 5, Over = 1, -- how often it looks for the plank the sea stands at, how far its inner edge hangs down, how high over her deck the water beside her may reach inside
	Press = 8.5, Lower = 3, -- the sea's own corners closer than this go down by so much
	Lift = 0.06, FoamLift = 0.14, -- over the sea, and the foam over that
}

-- What draws both in the game (ShipSpray).
ShipConfig.Water = {
	Ships = { [0] = 1, 1, 2, 3 }, Range = 620, Others = 1, -- how many hulls by quality, from how near; every hull but the nearest gets at most this quality
	Every = 1 / 30, Slices = 4, Wave = { [0] = 2, 2, 3, 4 }, -- how often the water is worked out; the foam's picture is painted in so many parts, one a frame; dots of the wave's picture between two corners
	Dot = 16, Spray = 48, -- dots across a drop's picture, and a patch of spray's
	Tone = 0.86, Lighter = 1.35, -- the sea's bare colour under its painted strokes; thrown water lets light through
}

-- Her shape at the waterline, from the model or, without one, from length and beam.
function ShipConfig.lines(id: string): any
	local mine = ShipConfig.Lines[id]
	if mine then
		return mine
	end
	local h = ShipConfig.hull(id)
	local low, high = {}, {}
	for i, share in { 0.08, 0.5, 0.8, 0.95, 1, 1, 0.95, 0.85, 0.6 } do
		low[i], high[i] = h.beam * 0.46 * share, h.beam * 0.5 * (share + (1 - share) * 0.35)
	end
	return { x = 0, y = (h.sit or ShipConfig.Sim.Sit) * h.draft, up = h.beam * 0.15, bow = -h.length * 0.46, stern = h.length * 0.46, low = low, high = high }
end

-- What the captain calls the stage she is under.
function ShipConfig.stageName(id: string, sail: number): string
	return ShipConfig.hull(id).rowed and ShipConfig.Strokes[sail] or ShipConfig.Sails[sail].name
end

-- What she is steered with.
function ShipConfig.helmName(id: string): string
	local h = ShipConfig.hull(id)
	return h.rowed and "The oars" or h.tiller and "The tiller" or "The wheel"
end

function ShipConfig.hull(id: string): Hull
	return assert(ShipConfig.Hulls[id], "no such hull: " .. id)
end

function ShipConfig.weapon(id: string): Weapon
	return assert(ShipConfig.Weapons[id], "no such ship weapon: " .. id)
end

return ShipConfig
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipDeck', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: standing on a moving ship: where the decks are, who is aboard, and how a sailor is carried. Pure maths, no instances.
-- Dependencies: ShipConfig, ShipSim.
-- Public: ShipDeck.floors(hullId), .aboard(hullId, x, y, z), .carry(old, new, x, y, z, yaw) -> x, y, z, yaw, .wheel(hullId), .side(hullId, side, z) -> x, y, z, .stage(hullId) -> { x, y, z, side, length }?, .felt, .believable(hullId, x, y, z, lastX, lastY, lastZ, dt), .stroke(t, sail, rudder, side, set?) -> sweep, dip, .bankPull(sail), .handles(hullId, t, sail, rudder) -> the two ends a rower holds, .grip(hullId, at, tall, wide, t, sail, rudder) -> { left, right }?, .TillerTurn.
--
-- Each client carries its own character: whatever the ship did since the last frame,
-- the character did too. Its place is sent in ship space, so everybody sees a sailor
-- on the plank where the sailor stands, however late the ship itself arrives.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipSim = require(script.Parent:WaitForChild("ShipSim")) :: any

local REACH = ShipConfig.Net.DeckReach
local HIGH = 100 -- masts are climbed: a sailor aloft still rides the ship
local FASTEST = 60 -- studs/s in ship space: a dash, a rope or a fall, not a teleport

export type Floor = { x0: number, x1: number, z0: number, z1: number, y: number }
export type Wheel = { x: number, y: number, z: number, yaw: number? }
export type Stage = { x: number, y: number, z: number, side: number, length: number }

local ShipDeck = {}

-- Flat pieces to stand on, in ship space. Measured on the models.
local FLOORS: { [string]: { Floor } } = {
	WhiteOak = { { x0 = -16.5, x1 = 16.5, z0 = -31, z1 = 34, y = 11.8 }, { x0 = -9.5, x1 = 9.5, z0 = -56, z1 = -31, y = 20.1 }, { x0 = -12, x1 = 12, z0 = 34, z1 = 59, y = 22.2 } },
	-- under the roof the whole length, a step at the stem to look over it, the captain's deck aft
	Ironside = { { x0 = -15, x1 = 15, z0 = -46, z1 = 39, y = 9.95 }, { x0 = -9, x1 = 9, z0 = -58, z1 = -46, y = 9.95 }, { x0 = -3.5, x1 = 3.5, z0 = -65.4, z1 = -58, y = 13.5 }, { x0 = -8.5, x1 = 8.5, z0 = 39, z1 = 76, y = 26.1 } },
	Jaeger = { { x0 = -17.5, x1 = 17.5, z0 = -46.8, z1 = 39, y = 13.6 }, { x0 = -9.5, x1 = 9.5, z0 = -70, z1 = -46.8, y = 20.9 }, { x0 = -14, x1 = 14, z0 = 39, z1 = 82, y = 26.1 } },
	-- her yard behind the walls, the foredeck over the gate, the deck the keep stands on, the walk inside each wall and the captain's gallery on the keep
	Bulwark = {
		{ x0 = -27.2, x1 = 27.2, z0 = -102, z1 = 59, y = 31.5 }, { x0 = -31, x1 = 31, z0 = -120, z1 = -102, y = 47 }, { x0 = -36, x1 = 36, z0 = 59, z1 = 139, y = 50.2 },
		{ x0 = 27.2, x1 = 38.8, z0 = -93, z1 = 58, y = 44 }, { x0 = -38.8, x1 = -27.2, z0 = -93, z1 = 58, y = 44 }, { x0 = -23, x1 = 23, z0 = 45.5, z1 = 74.4, y = 87.9 },
	},
	Deepmaw = { { x0 = -24, x1 = 24, z0 = -78, z1 = 52, y = 19.9 }, { x0 = -13, x1 = 13, z0 = -110, z1 = -78, y = 32.8 }, { x0 = -21, x1 = 21, z0 = 52, z1 = 134, y = 36.8 } },
	Skiff = { { x0 = -2.6, x1 = 2.6, z0 = -8.5, z1 = 10, y = 1.02 } },
	Coaster = { { x0 = -5.6, x1 = 5.6, z0 = -12.7, z1 = 18, y = 1.9 }, { x0 = -2.4, x1 = 2.4, z0 = -17.2, z1 = -12.7, y = 3.95 } },
	BellTender = { { x0 = -8.2, x1 = 8.2, z0 = -16, z1 = 21.5, y = 2.2 }, { x0 = -5, x1 = 5, z0 = -20, z1 = -16, y = 2.2 } },
	StormCutter = { { x0 = -6, x1 = 6, z0 = -19, z1 = 35, y = 3.51 }, { x0 = -2.6, x1 = 2.6, z0 = -27, z1 = -19, y = 3.51 } },
	-- two hulls and the two platforms that join them; between those lies open water
	Lifter = {
		{ x0 = 11.6, x1 = 20.6, z0 = -17.4, z1 = 16.6, y = 5.67 }, { x0 = -20.6, x1 = -11.6, z0 = -17.4, z1 = 16.6, y = 5.67 },
		{ x0 = -18, x1 = 18, z0 = -31, z1 = -17.4, y = 9.65 }, { x0 = -18, x1 = 18, z0 = 16.6, z1 = 36.2, y = 9.65 },
	},
	Cog = { { x0 = -13, x1 = 13, z0 = -29.5, z1 = 19, y = 8.64 }, { x0 = -5, x1 = 5, z0 = -47, z1 = -29.5, y = 23.4 }, { x0 = -11, x1 = 11, z0 = 19, z1 = 44.4, y = 25.3 } },
	Longship = { { x0 = -7.4, x1 = 7.4, z0 = -31, z1 = 27, y = 2.16 }, { x0 = -3.4, x1 = 3.4, z0 = -43, z1 = -31, y = 2.16 }, { x0 = -5, x1 = 5, z0 = 27, z1 = 40, y = 2.16 } },
}

local WHEEL: { [string]: Wheel } = {
	Bulwark = { x = 0, y = 87.9, z = 55.9 }, Deepmaw = { x = 0, y = 36.8, z = 63.9 },
	WhiteOak = { x = 0, y = 22.2, z = 41.2 }, Ironside = { x = 0, y = 26.1, z = 49.1 }, Jaeger = { x = 0, y = 26.1, z = 49.3 }, Skiff = { x = 0, y = 1.02, z = -0.8, yaw = math.pi }, Coaster = { x = 0, y = 1.9, z = 16 }, BellTender = { x = -1.8, y = 2.2, z = 18.6 },
	StormCutter = { x = 0, y = 3.51, z = 29.3 }, Lifter = { x = 0, y = 9.65, z = 33.8 }, Cog = { x = 0, y = 25.3, z = 42.2 }, Longship = { x = 2.7, y = 2.16, z = 36 },
}

local OARS = ShipConfig.Oars
ShipDeck.TillerTurn = -0.45 -- radians the tiller swings at full rudder, against the way she turns
local TILLER = 5 -- studs from its post to the hand on it

function ShipDeck.floors(hullId: string): { Floor }
	local list = FLOORS[hullId]
	if not list then
		local h = ShipConfig.hull(hullId)
		list = { { x0 = -h.beam * 0.42, x1 = h.beam * 0.42, z0 = -h.length * 0.42, z1 = h.length * 0.42, y = h.deck } }
		FLOORS[hullId] = list
	end
	return list
end

function ShipDeck.wheel(hullId: string): Wheel
	local w = WHEEL[hullId]
	if not w then
		local h = ShipConfig.hull(hullId)
		local made: Wheel = { x = 0, y = h.deck, z = h.length * 0.36 }
		WHEEL[hullId] = made
		return made
	end
	return w
end

-- The plank slung over the side while they mend her: x, y, z = the middle of its top, where two people stand. It stays at one place, or a player there would be
-- carried from side to side with every new board.
function ShipDeck.stage(hullId: string): Stage?
	local spot = (ShipConfig.Planks[hullId] or {})[1]
	if not spot or ShipConfig.hull(hullId).deck < 6 then -- low in the water: they reach the boards from the rail
		return nil
	end
	local side = spot.x < 0 and -1 or 1
	return { x = spot.x + side * 2.5, y = spot.y - 4.9, z = spot.z, side = side, length = 12.5 }
end

-- The strip along the hull where stages hang.
local function overside(hullId: string, x: number, y: number, z: number): boolean
	local h, plank = ShipConfig.hull(hullId), ShipDeck.stage(hullId)
	-- a high hull's plank hangs far below her deck: whoever stands on it rides too
	if plank and math.abs(x - plank.x) <= 3 and math.abs(z - plank.z) <= plank.length / 2 + 1 and y >= plank.y and y <= h.deck then
		return true
	end
	return plank ~= nil and math.abs(x) <= h.beam / 2 + 4.5 and math.abs(z) <= h.length * 0.42 and y >= h.deck - 3 and y <= h.deck + HIGH
end

-- A place in ship space: does somebody there move with the ship?
function ShipDeck.aboard(hullId: string, x: number, y: number, z: number): boolean
	for _, f in ShipDeck.floors(hullId) do
		if x >= f.x0 - REACH and x <= f.x1 + REACH and z >= f.z0 - REACH and z <= f.z1 + REACH and y >= f.y - 1 and y <= f.y + HIGH then
			return true
		end
	end
	return overside(hullId, x, y, z)
end

-- Where somebody who climbs over the side at z comes to stand: just inside the rail of the nearest deck.
function ShipDeck.side(hullId: string, side: number, z: number): (number, number, number)
	local best, far = ShipDeck.floors(hullId)[1], math.huge
	for _, f in ShipDeck.floors(hullId) do
		local d = math.max(f.z0 - z, z - f.z1, 0)
		if d < far then
			best, far = f, d
		end
	end
	local x = side < 0 and best.x0 + 2.5 or best.x1 - 2.5
	return x, best.y, math.clamp(z, best.z0 + 2.5, best.z1 - 2.5)
end

-- The same plank, one frame later. Only the turn round the mast goes into the body; nobody leans with the deck.
function ShipDeck.carry(old: ShipSim.State, new: ShipSim.State, x: number, y: number, z: number, yaw: number): (number, number, number, number)
	local px, py, pz = ShipSim.toShip(old, x, y, z)
	local wx, wy, wz = ShipSim.toWorld(new, px, py, pz)
	return wx, wy, wz, yaw + (new.yaw - old.yaw)
end

-- The lean the feet feel across the deck, in radians, starboard down = positive: on the wall of a whirlpool the pull stands square to the deck,
-- so there the water's own bank does not count. sea: as ShipSim.step takes it.
function ShipDeck.felt(hullId: string, s: ShipSim.State, sea: any): number
	local bank = 0
	if sea.drag then
		local half = ShipConfig.hull(hullId).length * 0.42
		local fx, fz = ShipSim.forward(s.yaw)
		local _, _, _, _, _, _, _, _, hold = sea.drag(s.x, s.z, s.t, fx, fz, 0, half, s.u)
		if hold > 0 then
			bank = hold * math.atan((sea.height(s.x - fz * 8, s.z + fx * 8, s.t) - sea.height(s.x + fz * 8, s.z - fx * 8, s.t)) / 16)
		end
	end
	return bank - s.roll
end

-- One oar at time t. side: 1 starboard, -1 port; the oar on the outside of a turn does the work. sweep: radians the blade stands ahead of its lock, dip: below level.
function ShipDeck.stroke(t: number, sail: number, rudder: number, side: number, set: ShipConfig.Swing?): (number, number)
	local o = set or OARS
	local u = t / OARS.Round % 1
	local a = u < 0.5 and u * 2 or 2 - u * 2 -- 0 at the catch, 1 at the finish
	a = a * a * (3 - 2 * a)
	local wet = math.clamp(u / 0.06, 0, 1) * math.clamp((0.5 - u) / 0.06, 0, 1)
	local pull = math.clamp(sail, 0, 1) * math.clamp(0.7 + 0.1 * sail - 0.7 * rudder * side, 0, 1)
	if sail < 0.5 and math.abs(rudder) > 0.1 then -- no way on: she is turned on the spot by one oar
		pull = math.max(pull, math.clamp(-rudder * side, 0, 1) * 0.7)
	end
	return (o.Ahead - (o.Ahead + o.Astern) * a) * pull, o.Rest + (o.Back + (o.Pull - o.Back) * wet - o.Rest) * pull
end

-- How hard a sailing ship's bank of oars pulls at this sail: under battle sail and close to a quay; with more cloth up they rest above the water.
function ShipDeck.bankPull(sail: number): number
	return 3 * math.clamp((sail - 0.2) / 0.4, 0, 1) * math.clamp((1.7 - sail) / 0.4, 0, 1)
end

-- Where the ends of both oars are, in ship space: starboard x, y, z, then port x, y, z.
function ShipDeck.handles(hullId: string, t: number, sail: number, rudder: number): (number, number, number, number, number, number)
	local lock = ShipConfig.hull(hullId).oarlock :: ShipConfig.Vec
	local function handle(side: number): (number, number, number)
		local sweep, dip = ShipDeck.stroke(t, sail, rudder, side)
		local flat = OARS.Inboard * math.cos(dip)
		return side * (lock.x - flat * math.cos(sweep)), lock.y + OARS.Inboard * math.sin(dip), lock.z + flat * math.sin(sweep)
	end
	local ax, ay, az = handle(1)
	return ax, ay, az, handle(-1)
end

-- The hands of whoever steers, as SailorPose wants them: { left, right } in the space of a figure standing at `at`, in its own heights and widths. Nil at a wheel.
function ShipDeck.grip(hullId: string, at: { x: number, y: number, z: number, yaw: number, oar: number? }, tall: number, wide: number, t: number, sail: number, rudder: number): { { number } }?
	local h = ShipConfig.hull(hullId)
	local cy, sy = math.cos(at.yaw), math.sin(at.yaw)
	local function own(x: number, y: number, z: number): { number }
		x, y, z = x - at.x, y - at.y, z - at.z
		return { (x * cy - z * sy) / wide, y / tall, (x * sy + z * cy) / tall }
	end
	if at.oar and h.bank then -- one of a bank: both hands on one loom
		local bank, side = h.bank, at.x < 0 and -1 or 1
		local lock = bank.locks[at.oar]
		local sweep, dip = ShipDeck.stroke(t, ShipDeck.bankPull(sail), rudder, side, bank)
		local function hand(far: number): { number }
			local flat = far * math.cos(dip)
			return own(side * (lock.x - flat * math.cos(sweep)), lock.y + far * math.sin(dip), lock.z + flat * math.sin(sweep))
		end
		local inner, outer = hand(bank.Inboard), hand(bank.Inboard - 1.1)
		return if side > 0 then { outer, inner } else { inner, outer }
	elseif h.rowed then
		local ax, ay, az, bx, by, bz = ShipDeck.handles(hullId, t, sail, rudder)
		return { own(ax, ay, az), own(bx, by, bz) } -- the rower looks astern: the left hand has the starboard oar
	elseif h.tiller then
		local post, a = h.tiller, ShipDeck.TillerTurn * rudder
		return { { -1.5, 2.9, 0 }, own(post.x + math.sin(a) * TILLER, post.y + 0.4, post.z - math.cos(a) * TILLER) }
	end
	return nil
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
table.insert(NEW, { path = 'ReplicatedStorage.Ships.DeckWash', class = 'ModuleScript', source = [=[
--!strict
--!native
--!optimize 2
-- Purpose: green water on a ship's deck: a sea that comes over her rail runs along the planks, down a step, to the side she leans to, and out through the gaps in her bulwark. Plain numbers, no instances.
-- Dependencies: ShipConfig (Deck), ShipSim, ShipDeck (floors), BowWave (its picture is painted the same way, so whoever draws those waves draws this one too).
-- Public: DeckWash.new(hullId, level, rail) -> wash, or nil for a hull too small; :step(state, sea, dt) with sea(x, z) -> height; :pour(z, much) = thrown water lands there; :lay() and the fields of a BowWave to draw it; .full 0..1 = how much of her deck is awash.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipSim = require(script.Parent:WaitForChild("ShipSim")) :: any
local ShipDeck = require(script.Parent:WaitForChild("ShipDeck")) :: any
local BowWave = require(script.Parent:WaitForChild("BowWave")) :: any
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
		rows = rows, cols = cols, at = z, floor = y, half = half, rail = rail, deep = zeros(rows), way = zeros(rows), foam = zeros(rows), flux = zeros(rows + 1), run = 0, time = 0, full = 0, s = nil :: any,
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

function DeckWash.step(self: any, s: any, sea: (number, number) -> number, dt: number)
	self.s = s
	self.time += dt
	local rows, gap, H, V, F, Q = self.rows, self.gap, self.deep, self.way, self.foam, self.flux
	local tilt = sin(s.pitch or 0) -- bow up: she sheds it aft
	local lean = abs(sin(s.roll or 0))
	local most, sum = C.Most * self.size, 0
	-- what comes over the rail: the sea stands higher than her bulwark there
	for r = 1, rows do
		local x, y, z = ShipSim.toWorld(s, 0, self.floor[r] + self.rail, self.at[r])
		local over = sea(x, z) - y
		if over > 0 then
			local fill = min(over + self.rail * 0.6, most)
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
	end
	self.run += (V[math.ceil(rows / 2)] or 0) * dt
	self.full = sum / rows
end

function DeckWash.lay(self: any)
	local s = self.s
	if not s then
		return
	end
	local rows, cols = self.rows, self.cols
	local X, Y, Z, NX, NY, NZ, W, M, U, V = self.x, self.y, self.z, self.nx, self.ny, self.nz, self.white, self.much, self.u, self.v
	local lean = math.tan(clamp(s.roll or 0, -0.6, 0.6)) * C.Tips
	local x0, y0, z0 = ShipSim.toWorld(s, 0, 0, 0)
	local ux, uy, uz = ShipSim.toWorld(s, 0, 1, 0)
	ux, uy, uz = ux - x0, uy - y0, uz - z0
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
			X[c], Y[c], Z[c] = ShipSim.toWorld(s, across, self.floor[r] + (deep > 0.03 and deep + 0.08 or -0.6), self.at[r])
			NX[c], NY[c], NZ[c] = ux, uy, uz
			M[c] = smooth(deep / C.Awash)
			W[c] = clamp(self.foam[r] * (0.7 + 1.1 * noise(across * 0.13, self.at[r] * 0.1 - self.run * 0.1, 7.7)) + 0.35 * smooth(1 - deep / C.Awash) * self.foam[r], 0, 1)
			U[c], V[c] = self.at[r] - self.run, across * 1.4
		end
	end
end

return DeckWash
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.SailorData', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how tall and how wide each of the hired hands is, and where the pieces of a plain stand-in of that size sit.
-- Dependencies: none.
-- Public: SailorData[who] = { h, w, parts = { [piece] = { x, y, z } } }: h and w as SailorPose measures a body, middle of each piece with the feet at 0, front -Z. Who wears what: ShipSailors (server).

local TALL = 0.82 -- a player-sized body of the game against the figure SailorPose is written for (shoulders at 3.76 studs, not 4.35; hips at 2, not 2.6)
-- middle of each piece of the game's blocky body at scale 1: studs
local BODY: { [string]: { number } } = {
	LowerTorso = { 0, 2.2 }, UpperTorso = { 0, 3.2 }, Head = { 0, 4.6 }, UpperArm = { 1.5, 3.37 }, LowerArm = { 1.5, 2.64 },
	UpperLeg = { 0.5, 1.58 }, LowerLeg = { 0.5, 0.86 }, Foot = { 0.5, 0.15 },
}

export type Body = { h: number, w: number, parts: { [string]: { number } } }

-- The scales are those of the people they belong to (RaceLookData).
local function body(height: number, width: number): Body
	local parts: { [string]: { number } } = {}
	for name, at in BODY do
		if at[1] == 0 then
			parts[name] = { 0, at[2] * height, 0 }
		else
			parts[name .. "L"], parts[name .. "R"] = { -at[1] * width, at[2] * height, 0 }, { at[1] * width, at[2] * height, 0 }
		end
	end
	return { h = TALL * height, w = width, parts = parts }
end

return {
	SeWright = body(0.8, 1.25), -- Dwarf
	SeCaller = body(1, 1), -- Human
	SeMender = body(1, 1), -- Human
	BoatAesir = body(1.06, 1.05), -- Aesir
	BoatWoman = body(1, 1), -- Human
	BoatCaptain = body(1, 1), -- Human
	BayMender = body(1, 1), -- Human
	Fisher = body(1, 1), -- Human
	DeckOrc = body(1.08, 1.2), -- Orc
	DeckTiefling = body(1, 0.98), -- Tiefling
} :: { [string]: Body }
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipFigures', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the bodies of the hired hands on a client: a copy of the dressed figure ShipSailors laid out, or plain pieces until it is there, all as parts that ride the joints of SailorPose.
-- Dependencies: SailorData, SailorPose, ElysiumTheme; ReplicatedStorage.ShipSailors (figures), ReplicatedStorage.LifePropModels (mallet, brush). Client only.
-- Public: ShipFigures.dressed(who) -> is the real figure there, .make(who, name, tool?) -> Figure { model, trim, parts, joints, rests, trims, trimJoints, trimRests, plain, tool? }, .Tools.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local SailorData = require(Ships:WaitForChild("SailorData")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

export type Figure = {
	model: Model, trim: Folder, plain: boolean,
	parts: { BasePart }, joints: { string }, rests: { CFrame }, -- always drawn: limbs, head, hair
	trims: { BasePart }, trimJoints: { string }, trimRests: { CFrame }, -- belts, shoes, eyes, tools: near the camera only
	tool: { part: BasePart, both: boolean, at: CFrame }?,
}

local ShipFigures = {}
-- The world's own tools. Both are modelled with the grip at 0 and the head at -Y; at = the middle of the mesh in SailorPose.tool's space.
ShipFigures.Tools = {
	mallet = { model = "PropMallet", both = false, at = CFrame.new(0, 0.36, 0) * CFrame.Angles(math.pi, 0, 0) },
	brush = { model = "PropScrubBrush", both = true, at = CFrame.new(0, -0.78, 0) },
} :: { [string]: { model: string, both: boolean, at: CFrame } }

-- The stand-in for somebody whose figure is not there: { size, colour }.
local PLAIN: { [string]: { any } } = {
	LowerTorso = { Vector3.new(2, 0.4, 1), "Fog" }, UpperTorso = { Vector3.new(2, 1.6, 1), "InkSoft" }, Head = { Vector3.new(1.2, 1.2, 1.2), "Ink" },
	UpperArm = { Vector3.new(1, 1.2, 1), "InkSoft" }, LowerArm = { Vector3.new(0.95, 1.35, 0.95), "Ink" }, UpperLeg = { Vector3.new(1, 1.3, 1), "Fog" }, LowerLeg = { Vector3.new(0.95, 1.25, 0.95), "Fog" }, Foot = { Vector3.new(1, 0.3, 1.05), "Ink" },
}

local SMALL = 0.75 -- studs: a piece thinner than this both ways is drawn near by only
local ARRIVE = 5 -- seconds a figure whose parts are all there may still wait for its clothes, meshes and pictures

local whole: { [string]: Model } = {}
local began: { [string]: number } = {} -- when all the parts of somebody had arrived
local function template(who: string): Model?
	if whole[who] and whole[who].Parent then
		return whole[who]
	end
	local folder = ReplicatedStorage:FindFirstChild("ShipSailors")
	local model = folder and folder:FindFirstChild(who) :: Model?
	if not model then
		return nil
	end
	local all, n = model:GetDescendants(), 0
	for _, d in all do
		n += d:IsA("BasePart") and d:GetAttribute("Rest") and 1 or 0
	end
	if n < (model:GetAttribute("Parts") or math.huge) then
		return nil -- still arriving
	end
	began[who] = began[who] or workspace:GetServerTimeNow()
	if #all < (model:GetAttribute("All") or 0) and workspace:GetServerTimeNow() - began[who] < ARRIVE then
		return nil -- the parts are there, what they wear is not
	end
	whole[who] = model
	return model
end

function ShipFigures.dressed(who: string): boolean
	return template(who) ~= nil
end

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
end

local function plain(who: string, f: Figure)
	local d = SailorData[who]
	for _, name in SailorPose.Pieces do
		local look = PLAIN[name] or PLAIN[string.sub(name, 1, -2)]
		local p = Instance.new("Part")
		p.Size, p.Color = Vector3.new(look[1].X * d.w, look[1].Y * d.h / 0.82, look[1].Z), Theme.Color[look[2]]
		p.Material, p.TopSurface, p.BottomSurface = Enum.Material.Fabric, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		still(p)
		p.Parent = f.model
		local joint, at = SailorPose.hang(who, name)
		local m = d.parts[name]
		table.insert(f.parts, p)
		table.insert(f.joints, joint)
		table.insert(f.rests, CFrame.new(m[1] - at.X, m[2] - at.Y, m[3]))
	end
end

-- Eyes, lips, hair ties: nothing of them is left to see where belts and shoes are put away, so they go with them. Hands stay: an arm would end in a stump.
local function small(p: BasePart): boolean
	local s = p.Size
	local middle = s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) - math.min(s.X, s.Y, s.Z)
	return not p.CastShadow and middle < SMALL and string.find(p.Name, "Hand$") == nil
end

function ShipFigures.make(who: string, name: string, tool: string?): Figure
	local trim = Instance.new("Folder")
	trim.Name = "Trim"
	local source = template(who)
	local f: Figure = {
		model = source and source:Clone() or Instance.new("Model"), trim = trim, plain = source == nil,
		parts = {}, joints = {}, rests = {}, trims = {}, trimJoints = {}, trimRests = {}, tool = nil,
	}
	f.model.Name = name
	if source then
		-- each copy is read by what its parts say of themselves. Never by their place in a list: what arrives late moves every place behind it
		for _, d in f.model:GetDescendants() do
			if not d:IsA("BasePart") then
				continue
			end
			local joint, rest = d:GetAttribute("Joint"), d:GetAttribute("Rest")
			if type(joint) ~= "string" or typeof(rest) ~= "CFrame" then
				d.Transparency = 1 -- belongs to nobody's body: it would stay behind in the middle of the world
			elseif d:GetAttribute("Trim") == true or small(d) then
				table.insert(f.trims, d)
				table.insert(f.trimJoints, joint)
				table.insert(f.trimRests, rest)
				d.Parent = trim
			else
				table.insert(f.parts, d)
				table.insert(f.joints, joint)
				table.insert(f.rests, rest)
			end
		end
	else
		plain(who, f)
	end
	local held = tool and ShipFigures.Tools[tool]
	local props = held and ReplicatedStorage:FindFirstChild("LifePropModels")
	local mesh = props and held and props:FindFirstChild(held.model)
	if mesh and held and mesh:IsA("BasePart") then
		local p = mesh:Clone()
		still(p)
		p.CastShadow = false
		p.Parent = trim
		f.tool = { part = p, both = held.both, at = held.at }
	end
	return f
end

return ShipFigures
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.SailorPose', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a hand on deck moves at each kind of work, and where the thirteen pieces of the figure go for it.
-- Dependencies: SailorData.
-- Public: SailorPose.Pieces, .hang(who, piece) -> joint, rest place (what a dressed figure's part hangs on), .tool(joints, h, both) -> CFrame of what the hand holds, .joints(pose, h, w, side?, fore?) -> the joints of any figure (ShipHands moves players with them), .at(job, t, phase, grip?) -> pose (grip = { left, right }: where the hands of a rower or of whoever steers by a tiller are, figure space), .mix(a, b, k) -> pose, .place(who, pose, feet: CFrame, out, n, side?, fore?) -> n (writes one CFrame for each piece; side, fore = how far
--   the deck leans under the figure, radians), .sea(pose, k, swayX, swayZ), .heed(pose, k, bow, calls) -> the same work in rough water, or with an eye on a wave, .come(t), .Round, .Off, .Wait, .hauling(t, come, work) (a line of haulers: its beat, how far before them their rope runs, where their fists are on it), .rope(who) -> x, z of the rope a hauler pulls on, .run(t, phase) -> how much of it has come down, .fist(who, side) -> the fist in the forearm's own space.
--
-- Hands and feet are given as places and stay there; hips, trunk and head move above them, and elbows and knees follow (that is what keeps a figure from looking like a puppet).
-- Lengths are in body heights of the model (x in widths): hips at 3, shoulders at 4.35, reach 2. Front is -Z.
-- hip = { x, drop, z, turn }, UT = trunk { bow, lean, turn }, HD = head { nod, tilt, turn } in degrees (turn + = to the left), FL, FR = foot { x, lift, z, turn },
-- L, R = hand { x, y, z, free }: free 0 = held to that place on the ship, 1 = carried along by the trunk. EL, ER = elbow, 0 down to 1 out.

local SailorData = require(script.Parent:WaitForChild("SailorData")) :: any

export type Pose = { [string]: any }

local SailorPose = {}
SailorPose.Pieces = { "LowerTorso", "UpperTorso", "Head", "UpperArmL", "LowerArmL", "UpperArmR", "LowerArmR", "UpperLegL", "LowerLegL", "FootL", "UpperLegR", "LowerLegR", "FootR" }

local REST: Pose = {
	hip = { 0, 0.03, 0, 0 }, UT = { 2, 0, 0 }, HD = { 0, 0, 0 }, FL = { -0.62, 0, 0 }, FR = { 0.62, 0, 0 },
	L = { -1.62, 2.42, -0.12, 1 }, R = { 1.62, 2.42, -0.12, 1 }, EL = 0.35, ER = 0.35,
}
local ROPE = { 0.62, -1.25 } -- the rope a hauler pulls on, x and z: beside the face, not in front of it
local UPPER, LOWER, THIGH, SHIN, ANKLE = 0.85, 1.15, 1.1, 1.08, 0.42 -- ANKLE = how high it is above the sole
local FLEX, TOE = math.rad(38), 0.5 -- an ankle bends so far, then the boot tips on its edge; how far that edge is from the ankle
local sin, cos, floor, clamp = math.sin, math.cos, math.floor, math.clamp

---------------------------------------------------------------------- time

local function mix(a: any, b: any, k: number): any
	if type(a) == "table" then
		local out = table.create(#a)
		for i, v in #a >= #b and a or b do
			out[i] = (a[i] or 0) + ((b[i] or 0) - (a[i] or 0)) * k
		end
		return out
	end
	return a + (b - a) * k
end

local function ease(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function chance(n: number): number
	return sin(n * 127.1 + 3.7) * 43758.5453 % 1
end

-- A slow drift between -1 and 1 that never repeats itself in step with anything else.
local function drift(t: number, seed: number): number
	local i = floor(t)
	local a, b = chance(i + seed * 57), chance(i + 1 + seed * 57)
	return (a + (b - a) * ease(t - i)) * 2 - 1
end

-- Eyes jump and rest: a new place every `every` seconds or so, reached in a quarter of a second.
local function glance(t: number, seed: number, every: number): number
	local u = t / every
	local i = floor(u)
	local start = 0.55 * chance(i + seed * 31 + 0.5)
	local a, b = chance(i - 1 + seed * 91), chance(i + seed * 91)
	return (a + (b - a) * ease(((u - i) - start) * every / 0.28)) * 2 - 1
end

-- keys: { time, value, time, value ... }, eased from one to the next; the last meets the first of the next round.
local function keys(t: number, list: { any }): any
	for i = 1, #list - 3, 2 do
		if t < list[i + 2] then
			return mix(list[i + 1], list[i + 3], ease((t - list[i]) / (list[i + 2] - list[i])))
		end
	end
	return list[#list]
end

---------------------------------------------------------------------- the work

export type Grip = { { number } }
local JOBS: { [string]: (number, number, Grip?) -> Pose } = {}

-- One halyard, one beat: they reach up one hand after the other, then all throw their weight on it together.
function JOBS.haul(t, ph)
	local round = 2.3
	local c = (t + ph * 0.32) / round
	local i = floor(c)
	local u = (c - i) * round
	local deep = 0.8 + 0.4 * chance(i + ph * 7) -- no two pulls alike
	local x, z = ROPE[1], ROPE[2]
	local up, low = 5.35, 2.9
	local pull = keys(u, { 0, 0, 0.12, -0.12, 0.62, 1, 0.95, 1.04, 1.15, 0.9, 1.75, 0.1, 2.3, 0 }) :: number
	local right = keys(u, { 0, up, 0.1, up + 0.03, 0.62, low + 0.35, 1.0, low + 0.3, 1.45, up + 0.02, 2.3, up }) :: number
	local left = keys(u, { 0, up - 0.42, 0.1, up - 0.4, 0.62, low - 0.07, 1.4, low - 0.02, 1.9, up - 0.42, 2.3, up - 0.42 }) :: number
	-- the hand that lets go swings out round the rope
	local offR, offL = sin(math.pi * clamp((u - 1.0) / 0.45, 0, 1)), sin(math.pi * clamp((u - 1.4) / 0.5, 0, 1))
	return {
		R = { x + 0.12 + 0.35 * offR, right, z + 0.3 * offR, 0 }, L = { x - 0.12 - 0.35 * offL, left, z + 0.3 * offL, 0 }, ER = 0.7 - 0.3 * pull, EL = 0.7 - 0.3 * pull,
		hip = { 0.1 * (offL - offR), 0.05 + 0.4 * pull * deep, 0.02 + 0.42 * pull * deep, 8 * (offR - offL) },
		UT = { 6 + 10 * pull - 12 * sin(math.pi * clamp(u / 0.75, 0, 1)), 0, -20 + 14 * (offR - offL) }, HD = { -20 + 32 * pull, 4 * (offR - offL), 6 - 6 * (offR - offL) },
		FL = { -0.62, 0, -0.55 }, FR = { 1.12, 0, 0.7 },
	}
end

-- Three or four blows, then a look at the work, a new nail from the pouch, and on.
function JOBS.mend(t, ph)
	local round = 6.4
	local c = t / round + ph
	local i = floor(c)
	local u = (c - i) * round
	local blows, beat = 4 + floor(chance(i + ph) * 1.99), 0.66
	local hit, swing = blows * beat, 0
	local jolt = 0
	if u < hit then
		local b = u % beat / beat
		swing = b < 0.6 and ease(b / 0.6) or 1 - ((b - 0.6) / 0.22) ^ 2
		swing = b > 0.82 and 0.1 * (b - 0.82) / 0.18 or swing
		jolt = b > 0.82 and math.exp(-(b - 0.82) * 16) or 0
	end
	local rest = ease((u - hit) / 0.45) * (1 - ease((u - round + 0.55) / 0.55)) -- 1 while they look and fetch the nail
	local fetch = sin(math.pi * clamp((u - hit - 0.75) / 1.5, 0, 1)) ^ 0.7
	local first = u < 0.5 and 1 - ease(u / 0.5) or 0
	swing = math.max(swing - first * 0.4, 0)
	local R = mix({ 1.2, 3.1, -1.12, 0 }, { 1.62, 5.2, -0.25, 0 }, swing) -- the hammer stands square to the forearm
	local L = { -0.72, 3.8, -1.62, 0 }
	return {
		R = mix(R, { 1.5, 2.75, -0.75, 0 }, rest), ER = 0.75, EL = 0.4,
		L = mix(L, { -1.05, 2.75, -0.35, 0 }, fetch),
		hip = { 0.12 - 0.2 * swing + 0.1 * rest, 0.12 + 0.05 * jolt, -0.14 + 0.16 * swing + 0.24 * rest, -10 * swing },
		UT = { 15 - 11 * swing + 5 * jolt - 9 * rest + 4 * fetch, 3 * swing, 12 - 32 * swing + 10 * fetch },
		HD = { 6 + 5 * swing - 3 * jolt + 12 * fetch, 9 * rest * (1 - fetch) - 3, -8 + 24 * swing - 8 * fetch }, -- the eyes stay on the nail
		FL = { -0.6, 0, -0.45 }, FR = { 0.72, 0, 0.42 },
	}
end

-- No hammer of their own: both hands flat on the board, face turned away from the blows.
function JOBS.hold(t, ph)
	local push = drift(t * 0.8, ph + 1)
	return {
		R = { 1.05, 4.0, -1.62, 0 }, L = { -1.05, 3.35, -1.62, 0 }, ER = 0.6, EL = 0.3,
		hip = { 0.1 * push, 0.16 + 0.04 * push, 0.12, 0 }, UT = { 15 + 2 * push, 0, 5 * push }, HD = { 4, 5, 24 + 16 * glance(t, ph + 2, 2.4) },
		FL = { -0.6, 0, -0.35 }, FR = { 0.75, 0, 0.75 },
	}
end

-- One foot up, a hand over the eyes; now and then an arm goes out to what they have seen, and they call it over the shoulder.
function JOBS.look(t, ph)
	local round = 11
	local u = (t + ph * 9) % round
	local seen = ease((u - 6.2) / 0.35) * (1 - ease((u - 9.4) / 0.6))
	local call = ease((u - 7.3) / 0.3) * (1 - ease((u - 8.9) / 0.4))
	local scan = 26 * drift(t * 0.35, ph + 1) + 8 * glance(t, ph + 3, 1.9)
	local breath = sin(t * 1.5 + ph)
	return {
		R = mix({ 0.55, 5.3, -0.95, 1 }, { 1.15, 4.75, -2.1, 1 }, seen), ER = 0.9 - 0.5 * seen,
		L = mix({ -0.6, 2.95, -1.05, 0 }, { -0.5, 4.95, -0.95, 1 }, call), EL = 0.5,
		hip = { 0.16 + 0.06 * drift(t * 0.5, ph), 0.1, -0.12 - 0.1 * seen, 6 }, UT = { 9 + 1.2 * breath + 4 * seen, 0, scan * 0.35 * (1 - seen) + 30 * call }, HD = { -3 - 3 * call, 0, scan * 0.65 * (1 - seen) + 50 * call },
		FL = { -0.62, 0.62, -0.85 }, FR = { 0.62, 0, 0.3 },
	}
end

-- The lantern goes up, is looked at, wiped, and comes down again.
function JOBS.lamp(t, ph)
	local round = 8
	local u = (t + ph * 8) % round
	local up = ease(u / 0.9) * (1 - ease((u - 5.6) / 0.9))
	local wipe = ease((u - 1.4) / 0.4) * (1 - ease((u - 4.8) / 0.4))
	local a, sway = t * 6.2, drift(t * 0.7, ph)
	return {
		R = mix({ 1.55, 3.1, -0.75, 1 }, { 1.35, 5.75, -1.0, 1 }, up), ER = 0.5, EL = 0.55,
		L = mix({ -1.5, 2.6, -0.4, 1 }, { 0.55 + 0.14 * cos(a), 4.3 + 0.16 * sin(a), -1.45, 1 }, wipe),
		hip = { 0.12 * sway + 0.08 * up, 0.05, 0, -5 * up }, UT = { 3 - 6 * up, 3 * sway, -8 * up }, HD = { 8 - 24 * up, 6 * wipe, -8 * up + 12 * glance(t, ph + 4, 3) * (1 - up) },
		FL = { -0.6, 0, -0.2 }, FR = { 0.66, 0, 0.3 },
	}
end

-- Hands on the rail; the weight goes from one leg to the other, they lean out to look down the side and push themselves back.
-- grip = { ?, where the right fist lies on the wood: x, y, z } (the same for hang and duck)
local WOOD = { 1.15, 3.12, -1.5 }
function JOBS.rail(t, ph, grip)
	local g = grip and grip[2] or WOOD
	local side = drift(t * 0.33, ph + 2)
	local lean = ease((drift(t * 0.24, ph + 5) - 0.1) * 2.2)
	local look = glance(t, ph + 1, 2.6)
	return {
		R = { g[1], g[2], g[3], 0 }, L = { -g[1], g[2], g[3], 0 }, ER = 0.5 + 0.2 * side, EL = 0.5 - 0.2 * side,
		hip = { 0.24 * side, 0.05 + 0.05 * math.abs(side) + 0.08 * lean, 0.16 - 0.3 * lean, 6 * side }, UT = { 9 + 20 * lean, -4 * side, -6 * side + 6 * look },
		HD = { -4 + 18 * lean, 3 * side, 32 * look }, FL = { -0.66, 0.1 * math.max(side, 0), 0.1 + 0.22 * math.max(side, 0) }, FR = { 0.66, 0.1 * math.max(-side, 0), 0.1 + 0.22 * math.max(-side, 0) },
	}
end

-- Walks two paces and back beside the wheel, stops, sends an arm out over the deck.
function JOBS.officer(t, ph)
	local round = 13
	local u = (t + ph * 5) % round
	local point = ease((u - 0.5) / 0.35) * (1 - ease((u - 2.7) / 0.5))
	local beat = point * sin(t * 7) * 0.06
	local along = keys(u, { 0, 0, 3.6, 0, 6.0, 1, 9.4, 1, 11.8, 0, 13, 0 }) :: number
	local away = (u > 3.6 and u < 6.0 or u > 9.4 and u < 11.8) and sin(math.pi * (u < 6.1 and (u - 3.6) or (u - 9.4)) / 2.4) or 0
	local x = 1.5 * along
	local step = away * 0.34 * sin((u - 3.6) * 2 * math.pi / 0.8)
	local look = glance(t, ph + 6, 2.2)
	return {
		R = mix({ 1.62, 2.45, -0.1 - 0.5 * step, 1 }, { 1.35, 4.65 + beat, -2.0, 1 }, point), ER = 0.35, L = { -1.0, 2.95, -0.45, 1 }, EL = 0.95,
		hip = { x, 0.03 + 0.05 * away * math.abs(cos((u - 3.6) * 2 * math.pi / 0.8)), 0, 0 }, UT = { 1 + 4 * point, 0, -10 * point + 5 * drift(t * 0.4, ph) }, HD = { 2 - 5 * point, 0, (1 - point) * 34 * look },
		FL = { x - 0.62 + step, math.max(step, 0) * 0.5, 0.12 }, FR = { x + 0.62 - step, math.max(-step, 0) * 0.5, -0.12 },
	}
end

-- Both hands on the spokes; the wheel is worked in small pushes from the hips.
function JOBS.helm(t, ph)
	local turn = 0.3 * drift(t * 0.55, ph + 1) + 0.12 * drift(t * 1.3, ph + 2)
	local function rim(a: number): { number }
		return { 1.12 * cos(a), 3.55 + 1.0 * sin(a), -1.5, 0 }
	end
	return {
		R = rim(0.35 + turn), L = rim(math.pi - 0.35 + turn), ER = 0.6, EL = 0.6, hip = { -0.5 * turn, 0.08 + 0.1 * math.abs(turn), 0.04, 16 * turn },
		UT = { 7, -10 * turn, 18 * turn }, HD = { -4, 0, -10 * turn + 13 * glance(t, ph + 3, 3.1) }, FL = { -0.78, 0, -0.25 }, FR = { 0.78, 0, 0.3 },
	}
end

-- On the thwart with the face to the stern: legs braced, the back swings with the oars, the arms only finish the stroke.
function JOBS.row(t, ph, grip)
	local l, r = grip and grip[1] or { -0.6, 2.5, -1.4 }, grip and grip[2] or { 0.6, 2.5, -1.4 }
	local reach = clamp((-(l[3] + r[3]) / 2 - 0.35) / 2.7, 0, 1) -- 1 at the catch, 0 at the finish
	local breath = sin(t * 1.5 + ph)
	return {
		L = { l[1], l[2], l[3], 0 }, R = { r[1], r[2], r[3], 0 }, EL = 0.3, ER = 0.3,
		hip = { 0, 1.55, 0.05, 0 }, UT = { -20 + 58 * reach + breath, 0, 0 }, HD = { 10 - 26 * reach, 0, 24 * glance(t, ph + 2, 4.2) },
		FL = { -0.55, 0.12, -2.15 }, FR = { 0.55, 0.12, -2.15 },
	}
end

-- One hand behind the back on the tiller, the other on the hip or the rail, eyes ahead.
function JOBS.tiller(t, ph, grip)
	local h = grip and grip[2] or { 0.75, 2.9, 0.5 }
	local side, look = drift(t * 0.3, ph + 1), glance(t, ph + 3, 2.9)
	return {
		R = { h[1], h[2], h[3], 0 }, L = { -1.5, 2.95, -0.25, 1 }, ER = 0.55, EL = 0.95,
		hip = { 0.12 * side + 0.12 * (h[1] - 0.75), 0.06, 0, -10 }, UT = { 3 + side, -2 * side, -10 }, HD = { -2, 0, 18 + 20 * look }, FL = { -0.72, 0, -0.35 }, FR = { 0.72, 0, 0.35 },
	}
end

-- Behind a mounted bow: cheek to the stock, the front hand under it, the weight ready for the throw of it.
function JOBS.aim(t, ph)
	local a, b = drift(t * 0.5, ph + 1), sin(t * 1.5 + ph)
	return {
		R = { 0.5, 3.75 + 0.03 * b, -1.15, 0 }, L = { 0.1, 3.95 + 0.03 * b, -2.0, 0 }, ER = 0.95, EL = 0.35,
		hip = { 0.06 * a, 0.16, -0.05, -14 }, UT = { 12 + b, -3, -10 + 3 * a }, HD = { 2, 8, 20 }, FL = { -0.55, 0, -0.75 }, FR = { 0.75, 0, 0.6 },
	}
end

-- What the stock does to them when it looses.
function JOBS.kick(_t, _ph)
	return {
		R = { 0.6, 4.05, -0.75, 0 }, L = { 0.1, 4.45, -1.6, 0 }, ER = 1, EL = 0.4,
		hip = { 0.05, 0.12, 0.3, -20 }, UT = { -12, 0, -22 }, HD = { -6, 4, 20 }, FL = { -0.55, 0, -0.75 }, FR = { 0.75, 0, 0.6 },
	}
end

-- At the stern with one hand on the cask beside the rail, eyes on what follows.
function JOBS.cask(t, ph)
	local side, look = drift(t * 0.3, ph + 2), glance(t, ph + 1, 2.8)
	return {
		R = { 1.35, 2.75, -1.25, 0 }, L = { -1.15, 3.12, -1.45, 0 }, ER = 0.55, EL = 0.5,
		hip = { 0.18 + 0.1 * side, 0.2, 0.05, -6 }, UT = { 20 + 3 * side, 4, -8 }, HD = { -14, 0, 8 + 26 * look }, FL = { -0.66, 0, -0.3 }, FR = { 0.7, 0, 0.35 },
	}
end

-- Nothing to do: they breathe, shift their feet, look about, roll a stiff shoulder.
function JOBS.stand(t, ph)
	local side, breath = drift(t * 0.28, ph + 1), sin(t * 1.4 + ph * 6)
	local roll = sin(math.pi * clamp(((t + ph * 11) % 9 - 6) / 1.2, 0, 1))
	return {
		R = { 1.62 + 0.05 * side, 2.44 + 0.12 * roll, -0.12 + 0.2 * roll, 1 }, L = { -1.62, 2.44 + 0.02 * breath, -0.14, 1 }, ER = 0.35 + 0.4 * roll, EL = 0.35, hip = { 0.22 * side, 0.05, 0, 5 * side },
		UT = { 2 + 1.3 * breath, -4 * side - 4 * roll, -4 * side }, HD = { -1 + 5 * roll, 5 * roll, 28 * glance(t, ph + 7, 2.7) }, FL = { -0.6, 0, -0.1 }, FR = { 0.66, 0, 0.16 },
	}
end

-- "Brace": down on one knee, both hands on the planks, head in.
function JOBS.brace(t, ph)
	local shake = 0.02 * sin(t * 19 + ph * 9) + 0.015 * sin(t * 31 + ph)
	return {
		R = { 1.0, 0.85, -1.3, 0 }, L = { -0.7, 2.0, -1.05, 0 }, ER = 0.6, EL = 0.8, hip = { 0, 1.32 + shake, 0.25, 0 }, UT = { 44 + 40 * shake, 0, 8 }, HD = { 14, 0, 0 },
		FL = { -0.66, 0, -0.75 }, FR = { 0.66, 0.1, 1.05 },
	}
end

-- In the race of a great whirlpool: low, legs wide, one fist closed on shroud or rail, the other arm out for balance; the eyes go back and back to the hole.
-- grip = { { where the hole lies, radians to the left of the way they face } }
function JOBS.cling(t, ph, grip)
	local hole = grip and grip[1][1] or 0
	hole = math.deg((hole + math.pi) % (2 * math.pi) - math.pi)
	local s = hole < 0 and 1 or -1 -- the free arm is on the side of the hole
	local round = 4.6
	local c = t / round + ph
	local u = (c - floor(c)) * round
	local seek = ease(u / 0.35) * (1 - ease((u - 2.9) / 0.5)) -- they stare, then look to the hand that holds them
	local slip = sin(math.pi * clamp((u - 3.3) / 0.7, 0, 1)) -- a foot goes from under them, and they haul themselves up again
	local sway, shake = drift(t * 0.9, ph + 1), 0.03 * sin(t * 17 + ph * 9)
	local low = 0.42 + 0.1 * sway + 0.5 * slip
	local free = { s * (1.9 + 0.3 * slip), 3.3 + 0.5 * sway + 0.7 * slip, -0.7 + 0.35 * sway, 0 }
	local hold = { -s * 1.25, 3.75 + shake, -1.25, 0 }
	return {
		R = s > 0 and free or hold, L = s > 0 and hold or free, ER = 0.6, EL = 0.6,
		hip = { -s * (0.28 + 0.12 * sway), low, 0.1, clamp(hole, -60, 60) * 0.3 * seek }, UT = { 17 + 6 * sway + 10 * slip, -s * (6 + 5 * sway), clamp(hole, -90, 90) * 0.22 * seek },
		HD = { -10 * seek + 8 * (1 - seek), 0, clamp(hole, -115, 115) * 0.5 * seek - (1 - seek) * s * -25 },
		FL = { -0.95 - (s < 0 and 0.25 * slip or 0), 0, -0.35 }, FR = { 0.95 + (s > 0 and 0.25 * slip or 0), 0, 0.4 },
	}
end

-- Three or four hands in a line on one rope along the deck, all in one beat: take it, throw the weight back, stand on it, walk the hands ahead again one after the other.
-- They stand side-on, the rope before the chest: that is how a line of people pulls, and nobody has the rope through the body.
-- t = seconds since the order; grip = { { where the pull comes from (1 = their right), height of the rope (body heights), how far it comes each time (widths), 0 to 1: waiting or pulling } }.
local ROUND, OFF = 2.9, 1.55
local AHEAD, NEAR, WAIT = 1.15, 0.3, 0.75 -- where the fists take the rope, towards the pull; where the one is that waits

-- Along the rope, towards the pull: where the far and the near fist are, widths; how tight it is, 0 to 1; and how far each fist has let go of it.
function SailorPose.hauling(t: number, come: number, work: number): (number, number, number, number, number)
	local u = t % ROUND
	-- the rope moves only while they throw themselves back: the fists that hold it go with it to the hair, then come ahead one after the other
	local ran = SailorPose.come(t)
	local far = u < 1.5 and ran or 1 - ease((u - 1.5) / 0.5)
	local near = u < 2.0 and ran or 1 - ease((u - 2.0) / 0.5)
	local tight = keys(u, { 0, 0.2, 0.3, 0.12, 0.42, 1, 1.12, 1, 1.6, 0.4, 2.2, 0.12, ROUND, 0.2 }) :: number
	return WAIT + (AHEAD - come * far - WAIT) * work, WAIT + (NEAR - come * near - WAIT) * work, tight * work,
		sin(math.pi * clamp((u - 1.5) / 0.5, 0, 1)), sin(math.pi * clamp((u - 2.0) / 0.5, 0, 1))
end

function JOBS.heave(t, ph, grip)
	local g = grip and grip[1] or { 1, 2.9, 1.1, 1 }
	local s, high, come, work = g[1], g[2], g[3], g[4]
	local u = t % ROUND
	local pull = keys(u, { 0, 0, 0.28, 0, 0.4, -0.08, 1.05, 1, 1.5, 0.96, 2.75, 0, ROUND, 0 }) :: number
	local far, near, _, swingF, swingN = SailorPose.hauling(t, come, 1)
	local strain = sin(math.pi * clamp((u - 0.4) / 1.1, 0, 1))
	local shake = 0.012 * strain * sin(t * 37 + ph * 9)
	-- a hand that lets go comes back towards the chest and over the other
	local ahead = { s * far, high + 0.2 * swingF, -OFF + 0.28 * swingF, 0 }
	local back = { s * near, high + 0.12 * swingN, -OFF + 0.28 * swingN, 0 }
	local front, rear = { s * 1.15, 0, -0.35, -s * 38 }, { -s * 1.02, 0, 0.15, s * 8 }
	-- the whole body goes back over the rear leg, the arms are only the end of the rope
	local pulling: Pose = {
		L = s > 0 and back or ahead, R = s > 0 and ahead or back, EL = 0.05, ER = 0.05,
		hip = { s * (0.4 - 1.12 * pull), 0.34 + 0.42 * pull + 0.05 * strain + shake, 0.12, -s * 10 * pull },
		UT = { 9 - 3 * pull, s * (10 - 41 * pull - 3 * strain), -s * (8 + 16 * pull + 5 * (swingF - swingN)) },
		HD = { -4 + 9 * strain, s * 16 * pull, -s * (40 - 16 * pull) },
		FL = s > 0 and rear or front, FR = s > 0 and front or rear,
	}
	if work >= 1 then
		return pulling
	end
	-- waiting: one fist stays on the rope, the other rests, they look aloft and at each other
	local look, sway = glance(t, ph + 3, 2.7), drift(t * 0.3, ph + 1)
	local hold, idle = { s * WAIT, high, -OFF, 0 }, { -s * 1.5, 2.5, -0.2, 1 }
	return SailorPose.mix({
		L = s > 0 and idle or hold, R = s > 0 and hold or idle, EL = 0.45, ER = 0.45,
		hip = { 0.14 * sway, 0.07, 0.05, -s * 10 }, UT = { 6 + 1.2 * sin(t * 1.4 + ph * 6), -3 * sway, -s * 6 }, HD = { -6 - 6 * sway, 0, -s * 14 + 26 * look },
		FL = { -0.72, 0, 0.05 }, FR = { 0.72, 0, 0.05 },
	}, pulling, work)
end

SailorPose.Off, SailorPose.Wait = OFF, WAIT -- how far before them the rope runs, body heights
SailorPose.Round = ROUND
-- How much of one round's rope has come in, 0 to 1.
function SailorPose.come(t: number): number
	return ease((t % ROUND - 0.4) / 0.65)
end

-- Rough water at the rail: one fist closed on it, feet wide, hips low, the other arm out. The deck goes, the body comes after and hangs from that fist.
-- grip = { { sway to the right, sway to the front (CrewWatch), which fist holds: -1 left, 1 right } }
function JOBS.hang(t, ph, grip)
	local g = grip and grip[1] or { 0, 0, -1 }
	local s = g[3]
	local x, z = clamp(g[1], -0.75, 0.75), clamp(g[2], -0.6, 0.6)
	local away = clamp(-x * s, -0.75, 0.75) -- thrown away from the fist that holds, the arm goes long; thrown towards it, it folds
	local much = math.abs(x) + math.abs(z) * 0.7
	local look = glance(t, ph + 1, 2.2)
	local wood = grip and grip[2] or WOOD
	local hold = { s * wood[1] * 0.87, wood[2], wood[3], 0 }
	local free = { -s * (1.85 + 0.35 * much), 3.15 + 0.9 * math.max(away, 0) + 0.25 * much + 0.12 * drift(t * 1.1, ph), -0.55 - 0.5 * z, 0.35 }
	return {
		L = s < 0 and hold or free, R = s < 0 and free or hold, EL = 0.55, ER = 0.55,
		hip = { x * 1.05, 0.24 + 0.36 * much, 0.28 - 0.55 * z, -s * 12 }, UT = { 13 + 24 * z, 20 * x, -s * (8 + 14 * away) },
		HD = { -6, -12 * x, -s * 6 + 20 * look }, FL = { -1.0, 0, -0.3 - 0.12 * much }, FR = { 1.0, 0, 0.24 + 0.12 * much },
	}
end

-- What rough water does to somebody who has work in their hands: wide feet, low hips, a body that comes after the deck, and whatever arm is free goes out for balance.
function SailorPose.sea(pose: Pose, k: number, swayX: number, swayZ: number): Pose
	if k <= 0 then
		return pose
	end
	local x, z = clamp(swayX, -0.6, 0.6) * k, clamp(swayZ, -0.5, 0.5) * k
	local out: Pose = {}
	for key, rest in REST do
		local v = pose[key] or rest
		out[key] = type(v) == "table" and table.clone(v) or v
	end
	out.hip[1] += x * 0.5
	if out.L[2] < 4.6 and out.R[2] < 4.6 then -- nobody bends the knees while they reach up
		out.hip[2] += 0.22 * k + 0.25 * (math.abs(x) + math.abs(z))
	end
	out.hip[3] -= z * 0.4
	out.UT[1] += 6 * k + 16 * z
	out.UT[2] += 16 * x
	out.HD[2] -= 9 * x
	for _, side in { "L", "R" } do
		local s = side == "L" and -1 or 1
		local foot, hand = out["F" .. side], out[side]
		if math.abs(foot[1]) < 1.02 then
			foot[1] += (s * 0.98 - foot[1]) * k * 0.75
		end
		local free = hand[4] * k * clamp(0.25 + 1.2 * math.abs(x) + math.max(-s * x, 0), 0, 0.85)
		out[side] = mix(hand, { s * 2.05, 3.35 + math.max(-s * x, 0), -0.6, hand[4] }, free)
	end
	return out
end

-- A wave stands over the bow: every head goes to it, one arm goes out and somebody calls. grip = { { where the bow lies, radians to the left of the way they face, 1 = the one who calls } }
function SailorPose.heed(pose: Pose, k: number, bow: number, calls: boolean): Pose
	if k <= 0.01 then
		return pose
	end
	bow = (bow + math.pi) % (2 * math.pi) - math.pi
	local turn = clamp(math.deg(bow), -125, 125)
	local out = SailorPose.mix(pose, pose, 0)
	out.UT[3] += (turn * 0.32 - out.UT[3]) * k
	out.HD[1] += (-9 - out.HD[1]) * k -- up at it
	out.HD[3] += (turn * 0.62 - out.HD[3]) * k
	if calls then
		local side = bow > 0 and "L" or "R"
		out[side] = mix(out[side], { -sin(bow) * 2.0 + (side == "L" and -0.6 or 0.6), 4.7, -cos(bow) * 1.8, 0 }, k)
		out["E" .. side] = 0.3
	end
	return out
end

-- Nobody to shoot at: a hand on the stock of the bow beside them, the weight on one leg, eyes on the water; now and then they bend and run a thumb along the string.
function JOBS.tend(t, ph)
	local round = 12
	local u = (t + ph * 7) % round
	local check = ease((u - 7.5) / 0.7) * (1 - ease((u - 10.6) / 0.7))
	local side, breath = drift(t * 0.26, ph + 2), sin(t * 1.4 + ph * 5)
	return {
		R = { 0.5, 3.75, -1.2, 0 }, ER = 0.6, EL = 0.9 - 0.5 * check,
		L = mix({ -1.3, 2.95, -0.3, 1 }, { -0.1 + 0.25 * sin(u * 2.6), 3.8, -1.75, 0 }, check),
		hip = { 0.2 + 0.1 * side - 0.1 * check, 0.07 + 0.05 * check, 0.02, -8 }, UT = { 5 + 9 * check + breath, 3 * side, -6 },
		HD = { -2 + 16 * check, 0, (1 - check) * (10 + 30 * glance(t, ph + 4, 3.3)) }, FL = { -0.7, 0, -0.3 }, FR = { 0.66, 0, 0.3 },
	}
end

-- Seams want driving before they leak: on one knee, the iron in the left hand, short blows with the mallet, then a shuffle along and a look at the next one.
function JOBS.caulk(t, ph)
	local round = 7.5
	local u = (t + ph * 5) % round
	local work = ease((u - 0.3) / 0.4) * (1 - ease((u - 5) / 0.4))
	local b = u % 0.58 / 0.58
	local swing = b < 0.6 and ease(b / 0.6) or b < 0.8 and 1 - ((b - 0.6) / 0.2) ^ 2 or 0
	swing *= work
	local along = 0.12 * sin(u * 1.7)
	return {
		R = mix({ 0.75, 1.9, -1.15, 0 }, { 0.5, 1.15 + 1.15 * swing, -1.5 + 0.5 * swing, 0 }, work), L = { -0.35 + along, 0.75, -1.55, 0 }, ER = 0.75, EL = 0.55,
		hip = { 0, 1.35, 0.3, 0 }, UT = { 40 - 9 * swing - 10 * (1 - work), 0, 8 - 14 * swing }, HD = { 8 - 18 * (1 - work), 0, (1 - work) * 26 * glance(t, ph + 1, 1.6) },
		FL = { -0.68, 0, -0.75 }, FR = { 0.66, 0.1, 1.05 },
	}
end

-- The long brush: both fists on the handle, the whole back goes into each stroke; every few strokes they straighten and ease it.
function JOBS.scrub(t, ph)
	local round = 9
	local u = (t + ph * 6) % round
	local rest = ease((u - 6.6) / 0.6) * (1 - ease((u - 8.4) / 0.6))
	local push = (0.5 - 0.5 * cos(t * 2 * math.pi / 1.25 + ph)) * (1 - rest)
	local slant = 0.25 * sin(t * 0.7 + ph * 3)
	return {
		R = { 0.62, 2.55 + 0.25 * rest, -0.75 - 0.75 * push, 0 }, L = { -0.25 + slant * 0.5, 3.35 + 0.35 * rest, -0.45 - 0.55 * push, 0 }, ER = 0.55, EL = 0.7,
		hip = { 0.1 * slant, 0.2 - 0.12 * rest + 0.1 * push, 0.18 - 0.3 * push, -10 }, UT = { 20 + 12 * push - 20 * rest, 0, -12 + 8 * slant }, HD = { 8 - 14 * rest, 0, rest * 24 * glance(t, ph + 2, 1.5) },
		FL = { -0.6, 0, -0.6 }, FR = { 0.72, 0, 0.5 },
	}
end

-- Down behind the rail with the head between the shoulders, one fist on the wood, the other arm over the head. Not on a knee: this is quicker than the captain's "Brace".
-- grip = { { which fist holds, is there a rail before them 0 or 1, water on them 0 to 1 } }
function JOBS.duck(t, ph, grip)
	local g = grip and grip[1] or { -1, 1, 0 }
	local s, rail, water = g[1], g[2], g[3]
	local shake = (0.015 + 0.035 * water) * sin(t * 23 + ph * 9)
	local wood = grip and grip[2] or WOOD
	local hold = rail > 0 and { s * wood[1] * 0.75, wood[2] - 0.4, wood[3], 0 } or { s * 0.95, 0.75, -1.25, 0 }
	local over = { -s * 0.15, 5.6, -0.8 + shake, 1 } -- goes with the head, whatever the ship does
	return {
		L = s < 0 and hold or over, R = s < 0 and over or hold, EL = s < 0 and 0.4 or 1, ER = s < 0 and 1 or 0.4,
		hip = { 0.1 * s, 1.18 + 0.16 * water + shake, 0.42 + 0.33 * rail, -s * 14 * (1 - rail) }, UT = { 44 - 14 * rail + 9 * water, s * 5, -s * 12 }, HD = { 26, 0, s * 14 },
		FL = { -0.78, 0, -0.6 + 0.35 * rail }, FR = { 0.78, 0, 0.62 + 0.25 * rail },
	}
end

-- The same with a rope before them: straight down behind it, so that neither head nor back goes through it. grip = { { which fist stays on it, the place of that fist x, y, z, water on them 0 to 1 } }
function JOBS.low(t, ph, grip)
	local g = grip and grip[1] or { 1, 0.7, 2.9, -OFF, 0 }
	local s, water = g[1], g[5]
	local shake = (0.015 + 0.035 * water) * sin(t * 23 + ph * 9)
	local hold, over = { g[2], g[3], g[4], 0 }, { -s * 0.2, 5.65, -0.75 + shake, 1 }
	return {
		L = s < 0 and hold or over, R = s < 0 and over or hold, EL = s < 0 and 0.2 or 1, ER = s < 0 and 1 or 0.2,
		hip = { 0.05 * s, 1.12 + 0.12 * water + shake, 0.55, 0 }, UT = { 6 + 4 * water, s * 5, 0 }, HD = { 24, 0, -s * 16 },
		FL = { -1.0, 0, 0.1 }, FR = { 1.0, 0, 0.45 },
	}
end

-- Wet through: up again, the head flung from side to side, a hand down the face. t = seconds since they got up.
function JOBS.soaked(t, ph)
	local fling = math.exp(-math.max(t - 1.05, 0) * 3.2) * clamp((t - 0.7) / 0.25, 0, 1)
	local wag = sin((t + ph * 0.13) * 19) * fling
	local wipe = ease((t - 1.5) / 0.35) * (1 - ease((t - 2.2) / 0.4))
	return {
		L = { -1.65, 2.3, -0.55 + 0.1 * wag, 0.8 }, R = mix({ 1.65, 2.3, -0.55 - 0.1 * wag, 0.8 }, { 0.22, 4.55 - 0.5 * wipe, -0.98, 1 }, wipe), EL = 0.6, ER = 0.75,
		hip = { 0.06 * wag, 0.3, 0.05, 0 }, UT = { 19 - 6 * wipe, 5 * wag, 9 * wag }, HD = { 16 - 14 * wipe, 8 * wag, 30 * wag }, FL = { -0.85, 0, -0.3 }, FR = { 0.85, 0, 0.35 },
	}
end

-- One fist stays on the wood while the other hand goes slowly down the face, twice; the eyes come up last. grip as for the rail.
function JOBS.wipe(t, ph, grip)
	local wood = grip and grip[2]
	local at = ease((t - 0.35) / 0.4) * (1 - ease((t - 2.1) / 0.5))
	local down = keys(clamp(t, 0, 2.4), { 0, 0, 0.75, 0, 1.25, 1, 1.5, 0.15, 2.1, 1, 2.4, 1 }) :: number
	return {
		L = wood and { -wood[1], wood[2], wood[3], 0 } or { -1.55, 2.4, -0.4, 0.8 }, R = mix({ 1.5, 2.7, -0.7, 0.9 }, { 0.2, 4.95 - 0.75 * down, -0.95, 1 }, at), EL = 0.45, ER = 0.85,
		hip = { -0.1, 0.42 - 0.2 * ease((t - 0.8) / 1.5), 0.12, 6 }, UT = { 22 - 10 * ease((t - 1.4) / 0.8), -3, 4 }, HD = { 20 - 24 * ease((t - 1.7) / 0.7), 4 * sin(t * 5 + ph), 0 },
		FL = { -0.85, 0, -0.3 }, FR = { 0.85, 0, 0.35 },
	}
end

-- Not letting go yet: both fists on the wood, head down between the arms, the water runs off; then one look up.
function JOBS.grasp(t, ph, grip)
	local wood = grip and grip[2] or WOOD
	local up, breath = ease((t - 1.2) / 1.2), sin(t * 4.5 + ph)
	return {
		R = { wood[1], wood[2], wood[3], 0 }, L = { -wood[1], wood[2], wood[3], 0 }, ER = 0.55, EL = 0.55,
		hip = { 0, 0.62 - 0.35 * up + 0.03 * breath, 0.35 - 0.2 * up, 0 }, UT = { 32 - 18 * up + 2 * breath, 0, 0 }, HD = { 26 - 36 * up, 0, 10 * up }, FL = { -0.95, 0, -0.15 }, FR = { 0.95, 0, 0.4 },
	}
end

-- A foot goes from under one of the haulers: they hang from the rope by one fist, the other hand goes out to the next, who has them.
-- grip = { { which side the next one is on: -1 left, 1 right, how far they are gone or held, 0 to 1 }, the place of the fist on the rope, the place where the hands meet }
function JOBS.slide(t, ph, grip)
	local m = grip and grip[1][1] or 1
	local rope, meet = grip and grip[2] or { -m * WAIT, 2.6, -OFF }, grip and grip[3] or { m * 1.2, 3, -OFF }
	local fist, out = { rope[1], rope[2], rope[3], 0 }, { meet[1], meet[2], meet[3], 0 }
	local kick = sin(t * 9 + ph)
	local near, far = { m * 0.35, 0, -0.55, -m * 20 }, { -m * 1.75, 0.22 + 0.06 * kick, 0.35, m * 30 }
	return {
		L = m > 0 and fist or out, R = m > 0 and out or fist, EL = 0.3, ER = 0.3,
		hip = { -m * 0.15, 1.28 + 0.03 * kick, 0.1, -m * 14 }, UT = { 10, m * 16, -m * 12 }, HD = { -20, 0, -m * 26 },
		FL = m > 0 and far or near, FR = m > 0 and near or far,
	}
end

-- The one who holds them: low over the near leg, one fist on the rope, the other closed round their arm.
function JOBS.catch(t, ph, grip)
	local m = grip and grip[1][1] or 1
	local rope, meet = grip and grip[2] or { -m * WAIT, 2.9, -OFF }, grip and grip[3] or { m * 1.2, 3, -OFF }
	local fist, out = { rope[1], rope[2], rope[3], 0 }, { meet[1], meet[2], meet[3], 0 }
	local strain = 0.02 * sin(t * 26 + ph)
	return {
		L = m > 0 and fist or out, R = m > 0 and out or fist, EL = 0.3, ER = 0.3,
		hip = { m * 0.3, 0.72 + strain, 0.05, -m * 12 }, UT = { 14, m * 12, -m * 14 }, HD = { 8, 0, -m * 30 },
		FL = { m > 0 and -1.15 or -0.95, 0, m > 0 and 0.45 or -0.35, 12 }, FR = { m > 0 and 0.95 or 1.15, 0, m > 0 and -0.35 or 0.45, -12 },
	}
end

function SailorPose.at(job: string, t: number, phase: number, grip: Grip?): Pose
	return (JOBS[job] or JOBS.stand)(t, phase, grip)
end

function SailorPose.mix(a: Pose, b: Pose, k: number): Pose
	local out: Pose = {}
	for key, rest in REST do
		out[key] = mix(a[key] or rest, b[key] or rest, k)
	end
	return out
end

---------------------------------------------------------------------- the pieces

local AHEAD_OF = Vector3.new(0, 0, -1)

local rad = math.rad

-- A limb of two pieces from `from` towards `to`: the frames of both joints, -Y along the piece. bow = the way the middle joint gives; back = a knee, not an elbow.
local function reach(from: Vector3, to: Vector3, a: number, b: number, bow: Vector3, back: boolean): (CFrame, CFrame)
	local way = to - from
	local far = clamp(way.Magnitude, math.abs(a - b) + 0.05, (a + b) * 0.995)
	local d = way.Unit
	local axis = (back and d:Cross(bow) or bow:Cross(d)).Unit
	local out = back and axis:Cross(d) or d:Cross(axis) -- square to d, on the side of bow
	local along = (a * a - b * b + far * far) / (2 * far)
	local mid = from + d * along + out * math.sqrt(math.max(a * a - along * along, 0))
	local u, l = (from - mid).Unit, (mid - (from + d * far)).Unit
	return CFrame.fromMatrix(from, axis, u, axis:Cross(u)), CFrame.fromMatrix(mid, axis, l, axis:Cross(l))
end

-- How much rope a hauler has brought down so far, in body heights; it runs only while both fists pull.
function SailorPose.run(t: number, phase: number): number
	local c = (t + phase * 0.32) / 2.3
	local i = floor(c)
	return (i + ease(((c - i) * 2.3 - 0.1) / 0.52)) * 2.1
end

-- The place of a hauler's fist while they crouch behind their rope: SailorPose.at("low").
SailorPose.Halyard = { 1, ROPE[1] + 0.12, 3.3, ROPE[2] }

function SailorPose.rope(who: string): (number, number)
	local d = SailorData[who]
	return ROPE[1] * d.w, ROPE[2] * d.h
end

-- side: -1 left, 1 right. Seen from the middle of the forearm's mesh.
function SailorPose.fist(who: string, side: number): Vector3
	local d = SailorData[who]
	local m = d.parts[side < 0 and "LowerArmL" or "LowerArmR"]
	return Vector3.new(side * 1.5 * d.w - m[1], (3.5 - LOWER) * d.h - m[2], -m[3])
end

-- The frame of every joint above the soles, -Y down the limb; the body unscaled is 3 to the hips. Fits any figure of that build, a player's too.
function SailorPose.joints(pose: Pose, h: number, w: number, side: number?, fore: number?): { [string]: CFrame }
	local function get(key: string): any
		return pose[key] or REST[key]
	end
	local out: { [string]: CFrame } = {}
	-- the feet stay flat on the leaning deck, the body above them stays upright: hips first, then trunk, then head
	local sx, sz = side or 0, fore or 0
	local p, UT, HD = get("hip"), get("UT"), get("HD")
	local hip = CFrame.new(p[1] * w + sx * 1.5 * h, (3 - p[2]) * h - (math.abs(sx) + math.abs(sz)) * 0.35 * h, p[3] * h + sz * 1.2 * h) * CFrame.Angles(0, rad(p[4]), 0)
	local back = hip * CFrame.Angles(-rad(UT[1]) + sz * 0.5, 0, -rad(UT[2]) - sx * 0.5) * CFrame.Angles(0, rad(UT[3]), 0)
	-- a fist that is closed on rope or rail does not let go because the deck leans: the body goes after it
	for _ = 1, 2 do
		for _, k in { "L", "R" } do
			local hand = get(k)
			local loose = hand[4] -- a hand on its way to or from the wood pulls less and less
			if loose >= 1 then
				continue
			end
			local way = Vector3.new(hand[1] * w, hand[2] * h, hand[3] * h) - back * Vector3.new((k == "L" and -1.45 or 1.45) * w, 1.35 * h, 0)
			local over = way.Magnitude - (UPPER + LOWER) * 0.99 * h
			if over > 0 then
				hip += way.Unit * (over * (1 - loose))
				back += way.Unit * (over * (1 - loose))
			end
		end
	end
	-- the hips lean a part of the way with the trunk, or the belt would gape
	out.hip, out.back = hip * CFrame.Angles(-rad(UT[1]) * 0.35, 0, -rad(UT[2]) * 0.45), back
	-- the head keeps level: half of what the trunk does is taken back
	out.head = back * CFrame.new(0, 1.75 * h, 0) * CFrame.Angles(rad(UT[1]) * 0.5 - rad(HD[1]) + sz * 0.3, rad(HD[3]), rad(UT[2]) * 0.5 - rad(HD[2]) - sx * 0.3)
	local worn = back * CFrame.new(0, -3 * h, 0) -- figure space as the trunk carries it
	for _, k in { "L", "R" } do
		local s = k == "L" and -1 or 1
		local hand, elbow = get(k), get("E" .. k)
		local spot = Vector3.new(hand[1] * w, hand[2] * h, hand[3] * h)
		local shoulder = back * Vector3.new(s * 1.45 * w, 1.35 * h, 0)
		local to = spot:Lerp(worn * spot, hand[4])
		-- the elbow's side is carried round with the arm from one lying straight ahead: it could only flip for an arm that points backwards and up, and none does
		local d = back:VectorToObjectSpace(to - shoulder).Unit
		local bow = Vector3.new(s * (0.15 + elbow), -0.8 + 0.5 * elbow, 0)
		bow -= (d + AHEAD_OF) * (d:Dot(bow) / math.max(1 + d:Dot(AHEAD_OF), 0.02))
		out["UpperArm" .. k], out["LowerArm" .. k] = reach(shoulder, to, UPPER * h, LOWER * h, back:VectorToWorldSpace(bow), false)
	end
	for _, k in { "L", "R" } do
		local s = k == "L" and -1 or 1
		local foot = get("F" .. k)
		local root, sole, knee = hip * Vector3.new(s * 0.5 * w, -0.4 * h, 0), Vector3.new(foot[1] * w, foot[2] * h, foot[3] * h), hip:VectorToWorldSpace(Vector3.new(s * 0.18, 0.1, -1))
		local boot = CFrame.Angles(0, rad(foot[4] or -s * 6), 0)
		local thigh, shin = reach(root, sole + Vector3.new(0, ANKLE * h, 0), THIGH * h, SHIN * h, knee, true)
		-- the whole sole lies on the planks; where the shin slants too far for an ankle, the boot stands on its edge
		local tip = math.acos(clamp(shin.UpVector.Y, -1, 1)) - FLEX
		if tip > 0 then
			boot = CFrame.fromAxisAngle(Vector3.yAxis:Cross(shin.UpVector).Unit, tip) * boot
			thigh, shin = reach(root, sole + Vector3.new(0, (ANKLE * cos(tip) + TOE * sin(tip)) * h, 0), THIGH * h, SHIN * h, knee, true)
		end
		local ankle = shin * Vector3.new(0, -SHIN * h, 0)
		out["Foot" .. k] = CFrame.new(ankle) * boot
		out["UpperLeg" .. k], out["LowerLeg" .. k] = thigh, shin
	end
	return out
end

-- where each piece's joint sits on the figure at rest, x in widths, y in heights
local HANGS: { [string]: { any } } = {
	LowerTorso = { "hip", 0, 3 }, UpperTorso = { "back", 0, 3 }, Head = { "head", 0, 4.75 },
	UpperArmL = { "UpperArmL", -1.45, 4.35 }, LowerArmL = { "LowerArmL", -1.5, 3.5 }, UpperArmR = { "UpperArmR", 1.45, 4.35 }, LowerArmR = { "LowerArmR", 1.5, 3.5 },
	UpperLegL = { "UpperLegL", -0.5, 2.6 }, LowerLegL = { "LowerLegL", -0.5, 1.5 }, FootL = { "FootL", -0.5, ANKLE }, UpperLegR = { "UpperLegR", 0.5, 2.6 }, LowerLegR = { "LowerLegR", 0.5, 1.5 }, FootR = { "FootR", 0.5, ANKLE },
}

-- The joint a piece of a figure hangs on, and where that joint is while the figure stands at rest: what was measured at rest keeps its place against it. Hands belong to the forearms.
function SailorPose.hang(who: string, piece: string): (string, Vector3)
	local side = string.match(piece, "^Hand([LR])$")
	local hang, d = HANGS[side and "LowerArm" .. side or piece], SailorData[who]
	return hang[1], Vector3.new(hang[2] * d.w, hang[3] * d.h, 0)
end

-- What a hand holds: in the right fist, square to the forearm with its head (+Y) before them, or in both fists, its head far below the right one.
function SailorPose.tool(joints: { [string]: CFrame }, h: number, both: boolean): CFrame
	local right = joints.LowerArmR * CFrame.new(0, -LOWER * h, 0)
	if not both then
		return right * CFrame.Angles(-math.pi / 2, 0, 0)
	end
	local low, high = right.Position, joints.LowerArmL * Vector3.new(0, -LOWER * h, 0)
	return CFrame.lookAt(low, high) * CFrame.Angles(-math.pi / 2, 0, 0) -- +Y up the handle, 0 at the lower fist
end

function SailorPose.place(who: string, pose: Pose, feet: CFrame, out: { CFrame }, n: number, side: number?, fore: number?): number
	local d = SailorData[who]
	local joints = SailorPose.joints(pose, d.h, d.w, side, fore)
	for i, piece in SailorPose.Pieces do
		-- a piece rides its joint: joint now * (middle of the mesh - joint at rest)
		local hang, m = HANGS[piece], d.parts[piece]
		out[n + i] = feet * joints[hang[1]] * CFrame.new(m[1] - hang[2] * d.w, m[2] - hang[3] * d.h, m[3])
	end
	return n + #SailorPose.Pieces
end

return SailorPose
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipCrew', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the hired hands of a ship at their work: on the halyards, at the bows, at the lookout, on a plank over the side while they mend her, all down together at "Brace".
-- Dependencies: ShipConfig, ShipDeck, ShipGunnery, Muster, SailorData, SailorPose, ShipFigures (their bodies), CrewWatch, ElysiumTheme, ElysiumUI. Client only; decoration, never part of the rules.
-- Public: ShipCrew.places(hullId) -> { { x, y, z, yaw, post, job, who } }, .new(hullId, parent) -> crew; crew:pose(cf, brace, now, distance, mending, stage?), crew:held({ post = userId }) (the hand there steps aside), crew:shout(), crew:fired(battery, now), crew:alarm(now) (everybody at a bow stands to it), crew:destroy(); ShipCrew.setQuality(level), .Apart, .phase(hullId, post), .steering(hullId) -> job; crew.sail, crew.rudder: what a hired rower goes by; crew.looms, crew.wet (0 to 1): a wave over the bow (ShipSim.looms), and water on deck.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local SailorData = require(Ships:WaitForChild("SailorData")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local ShipFigures = require(Ships:WaitForChild("ShipFigures")) :: any
local CrewWatch = require(Ships:WaitForChild("CrewWatch")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local CFG = {
	Range = 420, -- studs from the camera within which hands are drawn
	-- What a hand costs follows how far that one hand is from the camera, not the ship: on a long deck some are near and some far. By quality.
	Near = { [0] = 60, 75, 95, 110 }, -- studs within which belts, shoes, eyes and tools are drawn
	Shade = { [0] = 0, 75, 100, 120 }, -- studs within which a hand throws a shadow
	Look = 6, -- frames between two looks at how far one hand is
	Edge = 1.15, -- put away only beyond this much more, so that nothing flickers at the edge
	Lively = { { 90, 2 }, { 160, 3 }, { 230, 5 }, { math.huge, 7 } }, -- studs, and every how many frames the limbs move; in between they ride the ship, and nobody stands off the deck
	Behind = 12, -- studs behind the camera from which a hand moves as seldom as the farthest
	Ropes = { 150, 4 }, -- studs from the nearest hand beyond which the hauled ropes are bent anew only every so many frames
	Few = { { 320, 0.5 }, { 220, 0.75 } }, -- studs from the nearest hand beyond which only this share of them is drawn
	Dress = 0.5, -- seconds between two looks whether somebody's real figure has arrived
	Alarm = 25, -- seconds the hands stay at the bows after the last shot
	Kick = 0.45, -- seconds a stock throws whoever stands behind it
	Hands = { [0] = 5, 8, 11, 16 }, -- at most, by quality
	Down = 0.2, -- the last of them is down this many seconds after the call
	Shout = 0.9, -- seconds the call is read
	Rope = Vector3.new(0.13, 0.13, 1), -- the ropes of the plank over the side
	RopeUp = 8.2, -- studs from the plank to the rail
	Halyard = { Thick = 0.16, Aloft = 0.62, Grip = 4.2, Low = 2.6 }, -- the rope a hauler pulls on, how far up the mast it leads, at what height the fists hold it, and below what height it hangs loose
	Fall = { High = 2.95, Travel = 1.1, Up = 0.75, Coil = 3.2, Dip = 0.4 }, -- the deck rope a line of hands hauls on: studs above the planks, how far it comes each time, how far up the mast it leads, where it lies down behind the last, how far it gives when one hangs from it
	Slack = { Sag = 0.17, Pieces = { [0] = 8, 12, 18, 20 }, Tail = 9, Hum = 0.07 }, -- a rope nobody pulls on: how deep it hangs (share of the way between two fists), pieces along the deck by quality, pieces from the last fist to the planks, how far it quivers when it snaps tight
	Coil = { Rings = { [0] = 1, 2, 4, 5 }, Sides = 8, Wide = 0.95, Turn = 1.7, Stow = 14 }, -- where the rope goes: rings by quality, pieces of each, studs, rope to a ring, seconds after which somebody clears it away
	Order = 4, Trim = 2, Every = 47, -- rounds they haul when the captain wants another sail, rounds now and then to keep her trimmed, seconds between those
	Sail = 0.12, -- so much more or less sail is an order
	Marks = 4, Mark = Vector3.new(0.24, 0.24, 0.5), -- dark whippings on it: they are what shows that it runs
}

local ShipCrew = {}
ShipCrew.__index = ShipCrew
ShipCrew.Apart = 2.7 -- how far from the middle of the plank each of the two stands
local quality = 2
local PHASE = 0.37 -- no two hands move alike

-- Who does which work. The rest of the crew is dealt out in turn.
local AT_POST = { sails = { "BoatAesir", "haul" }, mend = { "SeWright", "caulk" }, watch = { "SeCaller", "look" }, oil = { "BayMender", "lamp" }, fore = { "Fisher", "rail" }, helm = { "Fisher", "row" } }
local OTHERS = { "DeckOrc", "BoatWoman", "SeMender", "DeckTiefling", "Fisher", "BoatAesir", "BayMender" }
local TOOLS: { [string]: string } = { caulk = "mallet", scrub = "brush" } -- what a kind of work has in its hands (ShipFigures.Tools)
-- Decks too full for the general rule: where the other hands stand, { x, z, yaw, where their fists lie on her side: how far apart from the middle, up from the planks, out from the chest (studs) }.
local SPOTS: { [string]: { { number } } } = {
	Bulwark = { { 33.4, 32.2, -math.pi / 2 }, { -33.4, 32.2, math.pi / 2 }, { -33.4, -72.4, math.pi / 2 }, { 33.4, -72.4, -math.pi / 2 }, { -7.8, -107.4, 0 }, { 22.6, -10.4, -math.pi / 2 }, { 5, -52, 0.5 }, { -20, 92, math.pi / 2 }, { -9.5, 29.5, 0.4 }, { 24, -96, -0.4 } },
	Deepmaw = { { -23.7, -59.5, math.pi / 2 }, { 21.7, -44.6, -0.9 }, { 23.2, -17, -math.pi / 2 }, { -23.2, 37.4, math.pi / 2 }, { -11.7, -88.4, 0 }, { 5, 14, math.pi }, { -12.5, -45, 0.9 }, { -15, 76, math.pi / 2 }, { 9.6, 62, 0.2 } },
	StormCutter = { { -4.9, 15, math.pi / 2 }, { 4.6, 24, -math.pi / 2 }, { -4.6, -7, math.pi / 2 } },
	Lifter = { { 18.4, 5, -math.pi / 2 }, { 8, 30, -0.4 }, { -18.2, -10, math.pi / 2 }, { -5, -24, 0.3 } },
	Cog = { { 12.1, -8.9, -math.pi / 2, 1.1, 3.9, 1.7 }, { -11.7, -15.1, math.pi / 2, 1.1, 3.9, 1.65 }, { -7.3, 34.4, math.pi / 2, 0.9, 3.6, 1.9 } },
}
-- Posts of the muster whose rail is not where a rail is on most hulls: one step nearer to it, then the fists as above, then a step to the right.
local HOLDS: { [string]: { [string]: { number } } } = {
	WhiteOak = { fore = { -1.5 } }, -- behind her bitts
	Jaeger = { oil = { 0, nil, nil, nil, 3 } :: any }, BellTender = { mend = { 0, nil, nil, nil, -1 } :: any },
	Cog = { fore = { -0.5, 0.5, 3.1, 2.2 }, mend = { 0.3, 1.1, 3, 1.7, -1 } }, -- both hands on her stem; her clamp under the rail
}
-- Mounted bows with timber, logs or a frame behind them: how far from the keel their hand stands, and how much further aft than the bow, from the foremost bow to the last (model/clear_places.py finds them).
local BEHIND: { [string]: { [number]: { number } } } = {
	WhiteOak = { { 12.6, 0 }, { 10.4, 0 }, { 10.1, 0 }, { 12.6, 0 } },
	Ironside = { { 9.2, 1.5 }, { 11.4, 0 }, { 12.9, 0 }, { 13.3, 0 }, { 12.8, 0 }, { 11.8, -3.5 } },
	Jaeger = { [6] = { 14.45, 1 }, [7] = { 15, -1.5 } },
}
-- Decks with room for a line of hands on one rope: x of the rope, z of each, nearest to the mast first. They stand on either side of it in turn with their faces to the rope, so that it runs clear before every chest.
local GANGS: { [string]: { rope: number, z: { number } } } = {
	Cog = { rope = -1.6, z = { -8, -11.4, -14.8 } }, -- between the two beams across her deck; the hatch lies aft of the mast
}
-- Planks that are laid in a curve and stand higher than the flat floor people walk on: the floor it is for, how high amidships, how much lower towards the sides (times x * x).
local CURVED: { [string]: { floor: number, high: number, falls: number } } = { Cog = { floor = 8.64, high = 8.98, falls = 0.0017 } }
local GANG = { "SeMender", "BoatWoman", "Fisher" }

local function planks(hullId: string, list: { any }): { any }
	local c = CURVED[hullId]
	for _, p in c and list or {} do
		if math.abs(p.y - c.floor) < 0.1 then
			p.y = c.high - c.falls * p.x * p.x
		end
	end
	return list
end

local AWAY = CFrame.new(0, -5000, 0) -- below the world: cheaper than making and destroying a figure at every change of posts

-- Where they stand: one at every post but the wheel, then one behind each bow. Facing outboard.
function ShipCrew.places(hullId: string): { { x: number, y: number, z: number, yaw: number, post: string?, job: string, who: string } }
	local list: { any } = {}
	local rowed = ShipConfig.hull(hullId).rowed
	for _, p in Muster.list(hullId) do
		if rowed then -- one pair of oars, one hand: whoever comes to row sends them ashore
			if p.id == "helm" then
				table.insert(list, { x = p.x, y = p.y, z = p.z, yaw = p.yaw, post = "helm", who = AT_POST.helm[1], job = "row" })
			end
			continue
		end
		if p.id ~= "helm" and p.id ~= "port" and p.id ~= "starboard" then
			local h = HOLDS[hullId] and HOLDS[hullId][p.id]
			local near, aside = h and h[1] or 0, h and h[5] or 0
			table.insert(list, { x = p.x - math.sin(p.yaw) * near + math.cos(p.yaw) * aside, y = p.y, z = p.z - math.cos(p.yaw) * near - math.sin(p.yaw) * aside, yaw = p.yaw, post = p.id, who = AT_POST[p.id][1], job = AT_POST[p.id][2], hold = h and h[2] and { h[2], h[3], h[4] } or nil })
		end
	end
	local function floor(x: number, z: number): number?
		for _, f in ShipDeck.floors(hullId) do
			if x >= f.x0 and x <= f.x1 and z >= f.z0 and z <= f.z1 then
				return f.y
			end
		end
		return nil
	end
	local function add(x: number, z: number, yaw: number, hold: { number }?, job: string?)
		local y = floor(x, z)
		if y then
			table.insert(list, { x = x, y = y, z = z, yaw = yaw, post = x < 0 and "port" or "starboard", who = OTHERS[#list % #OTHERS + 1], job = job or "rail", hold = hold })
		end
	end
	if rowed then
		return planks(hullId, list)
	end
	local hull = ShipConfig.hull(hullId)
	if hull.bank then -- the rest sit to the oars, from amidships outward, a pair at a time
		for i = 0, #hull.bank.locks * 2 - 1 do
			local n = math.floor(i / 2)
			local oar = math.ceil(#hull.bank.locks / 2) + (n % 2 == 0 and -1 or 1) * math.ceil(n / 2)
			local lock, side = hull.bank.locks[oar], i % 2 == 0 and 1 or -1
			if lock then
				table.insert(list, { x = side * (lock.x - hull.bank.Inboard + 0.6), y = hull.deck, z = lock.z - hull.bank.Seat, yaw = math.pi, oar = oar, post = side < 0 and "port" or "starboard", who = OTHERS[i % #OTHERS + 1], job = "row" })
			end
		end
		return planks(hullId, list)
	elseif SPOTS[hullId] then
		for _, p in SPOTS[hullId] do
			-- who stands square to her has a side before them; who stands at an angle has only the deck, and that wants scrubbing
			local square = math.abs(p[3] / (math.pi / 2) - math.round(p[3] / (math.pi / 2))) < 0.01
			add(p[1], p[2], p[3], p[4] and { p[4], p[5], p[6] }, square and "rail" or "scrub")
		end
		local gang = GANGS[hullId]
		for i, z in gang and gang.z or {} do
			local who, side, aft = GANG[(i - 1) % #GANG + 1], i % 2 == 1 and 1 or -1, z > hull.mast.z and 1 or -1
			local x = gang.rope + aft * side * SailorPose.Off * SailorData[who].h
			local y = floor(x, z)
			if y then
				table.insert(list, { x = x, y = y, z = z, yaw = aft * side * math.pi / 2, who = who, job = "heave", side = side, rope = gang.rope })
			end
		end
		return planks(hullId, list)
	end
	local wheel, mast = ShipDeck.wheel(hullId), hull.mast
	if hull.crew.max >= 10 then -- a second pair of arms on the halyards, and an officer beside the wheel
		local y = floor(-hull.beam * 0.22, mast.z - 2)
		if y then
			table.insert(list, { x = -hull.beam * 0.22, y = y, z = mast.z - 2, yaw = 0.5, who = "SeMender", job = "haul" })
		end
		table.insert(list, { x = wheel.x - math.min(hull.beam * 0.22, 7.2), y = wheel.y, z = wheel.z - 3, yaw = 0.2, who = "BoatCaptain", job = "officer" })
	end
	local port, starboard = ShipGunnery.mounts(hullId, "port"), ShipGunnery.mounts(hullId, "starboard")
	for i = 1, #port do
		-- port and starboard in turn, so a small crew still stands on both sides
		local s, p = starboard[i], port[#port + 1 - i]
		local a, b = BEHIND[hullId] and BEHIND[hullId][i], BEHIND[hullId] and BEHIND[hullId][#port + 1 - i]
		add(a and a[1] or s.x * 0.68, s.z + (a and a[2] or 0), -math.pi / 2, nil, "bow")
		add(b and -b[1] or p.x * 0.68, p.z + (b and b[2] or 0), math.pi / 2, nil, "bow")
	end
	if #port == 0 then
		for i = 1, math.min(hull.crew.max, 6) do
			local side = i % 2 == 0 and 1 or -1
			add(side * hull.beam * 0.26, hull.length * (-0.26 + 0.085 * i), -side * math.pi / 2)
		end
	end
	return planks(hullId, list)
end

-- The beat somebody at a post works to, hired or not: the rope runs to the same one.
function ShipCrew.phase(hullId: string, post: string): number
	for i, p in ShipCrew.places(hullId) do
		if p.post == post then
			return i * PHASE
		end
	end
	return 0
end

-- How far somebody has let the work go and holds on instead, 0 to 1. Not all at once: the steady ones stay longest, and whoever steers never does.
function ShipCrew.fear(peril: number, phase: number, job: string): number
	if peril <= 0 or job == "helm" or job == "tiller" or job == "row" then
		return 0
	end
	local k = math.clamp((peril * 1.3 - phase * 0.618 % 1) / 0.3, 0, 1)
	return k * k * (3 - 2 * k)
end

-- How somebody stands at what she is steered with: SailorPose's job.
function ShipCrew.steering(hullId: string): string
	local h = ShipConfig.hull(hullId)
	return h.rowed and "row" or h.tiller and "tiller" or "helm"
end

function ShipCrew.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
end

-- Where the right fist of somebody at the rail lies, as SailorPose measures it.
function ShipCrew.wood(at: any): any
	local d = SailorData[at.who]
	return at.hold and { at.hold[1] / d.w, at.hold[2] / d.h, -at.hold[3] / d.h } or nil
end

-- Down under a wave: behind the rail, behind the rope they hold, or flat on the planks.
function ShipCrew.down(self: any, i: number, job: string, now: number, phase: number, fist: number): any
	local at = self.places[i]
	if job == "haul" then
		local h = SailorPose.Halyard
		return SailorPose.at("low", now, phase, { { h[1], h[2], h[3], h[4], self.wet } })
	elseif job == "heave" then
		return SailorPose.at("low", now, phase, { { at.side, at.side * 0.75, CFG.Fall.High / SailorData[at.who].h, -SailorPose.Off, self.wet } })
	end
	return SailorPose.at("duck", now, phase, { { fist, job == "rail" and 1 or 0, self.wet }, ShipCrew.wood(at) })
end

-- Water on deck takes a foot from under the second of a line, and the next one has their arm before they are gone.
function ShipCrew.stumble(self: any, i: number, pose: any, now: number, phase: number): any
	local watch, gang = self.watch, self.gang
	local k = i == gang[2] and watch.slip or i == gang[3] and watch.catch or 0
	if k <= 0 or gang[3] > self.hands or self.away[gang[2]] or self.away[gang[3]] then
		return pose
	end
	local at, one, two = self.places[i], self.places[gang[2]], self.places[gang[3]]
	local d, falls = SailorData[at.who], i == gang[2]
	local me = CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, at.yaw, 0)
	local towards = me:PointToObjectSpace(Vector3.new(one.rope, 0, falls and two.z or one.z)).X > 0 and 1 or -1
	local meet = me:PointToObjectSpace(Vector3.new(one.rope, at.y + CFG.Fall.High + (falls and 0.35 or 0.15), one.z + (two.z - one.z) * (falls and 0.5 or 0.36)))
	local rope = { -towards * SailorPose.Wait, (CFG.Fall.High - (falls and CFG.Fall.Dip or 0)) / d.h, -SailorPose.Off }
	return SailorPose.mix(pose, SailorPose.at(falls and "slide" or "catch", now, phase, { { towards }, rope, { meet.X / d.w, meet.Y / d.h, meet.Z / d.h } }), k)
end

-- At a mounted bow: a hand on the stock while it is quiet, the cheek on it while there is somebody to shoot at, and the throw of it when it looses.
function ShipCrew.atBow(self: any, battery: string?, now: number, phase: number, ready: number): any
	local pose = SailorPose.at("tend", now, phase)
	if ready <= 0 then
		return pose
	end
	local aim = SailorPose.at("aim", now, phase)
	local since = now - (self.shots[battery or ""] or -10) - phase * 0.618 % 1 * 0.12
	if since > 0 and since < CFG.Kick then
		aim = SailorPose.mix(aim, SailorPose.at("kick", now, phase), since < 0.06 and since / 0.06 or 1 - (since - 0.06) / (CFG.Kick - 0.06))
	end
	return ready >= 1 and aim or SailorPose.mix(pose, aim, ready)
end

-- The same work in rough water and under a breaking sea: wide feet or a fist on the rail, a look at the wave, down, and the water shaken off.
function ShipCrew.weather(self: any, i: number, pose: any, job: string, yaw: number, now: number, phase: number): any
	local watch = self.watch
	local hand = watch.hands[i]
	local co, si = math.cos(yaw), math.sin(yaw)
	local x, z = watch.swayX * co - watch.swayZ * si, watch.swayX * si + watch.swayZ * co
	local fist = i % 2 == 0 and 1 or -1
	local rail = job == "rail"
	if rail then
		-- the first take hold early, the last when nobody can stand any more
		local k = math.clamp((watch.rough * 1.25 - phase * 0.618 % 1 * 0.6) / 0.35, 0, 1)
		if k > 0 then
			pose = SailorPose.mix(pose, SailorPose.at("hang", now, phase, { { x, -z, fist }, ShipCrew.wood(self.places[i]) }), k * k * (3 - 2 * k))
		end
	elseif job ~= "heave" then
		pose = SailorPose.sea(pose, watch.rough, x, -z)
	end
	pose = SailorPose.heed(pose, hand.heed * (1 - hand.duck), -yaw, i == watch.caller and job ~= "heave")
	if hand.soaked > 0 and job ~= "heave" then -- whoever has a rope in hand goes straight back to it
		local after = rail and hand.role == "cling" and "grasp" or hand.role == "wipe" and "wipe" or "soaked"
		pose = SailorPose.mix(pose, SailorPose.at(after, hand.since, phase, rail and { {}, ShipCrew.wood(self.places[i]) } or nil), hand.soaked)
	end
	if hand.duck > 0.005 then
		pose = SailorPose.mix(pose, ShipCrew.down(self, i, job, now, phase, fist), hand.duck)
		-- the arm that goes over the head goes round before the face, not through the shoulder
		local held = job == "haul" and 1 or job == "heave" and self.places[i].side or fist
		local over = pose[held < 0 and "R" or "L"]
		over[3] -= 3.6 * hand.duck * (1 - hand.duck)
	end
	return ShipCrew.stumble(self, i, pose, now, phase)
end

function ShipCrew.new(hullId: string, parent: Instance): any
	local places = ShipCrew.places(hullId)
	local self = setmetatable({
		hull = hullId, places = places, parent = parent, parts = {}, frames = {}, figures = {} :: { any }, nearest = 0, share = 1, hands = 0, brace = false, called = -10, folder = Instance.new("Folder"), away = {}, holds = {},
		rig = {}, rigged = false, lines = {} :: { any }, ropes = {}, ropeFrames = {}, frame = 0, was = nil :: CFrame?, sail = 0, rudder = 0, peril = 0, hole = 0,
		looms = 0, wet = 0, watch = CrewWatch.new(#places), order = nil :: number?, rounds = 0, ran = 0, pull = 0, coil = 0, hauled = -99, gang = {} :: { number }, beatAt = 0, set = nil :: number?, fall = nil :: any,
		alarmed = -1e9, ready = 0, shots = {} :: { [string]: number }, dressAt = 0,
	}, ShipCrew)
	self.folder.Name = "Crew"
	for i, at in places do
		if at.job == "heave" then
			table.insert(self.gang, i)
		end
	end
	return self
end

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
end

local function grow(self: any, cf: CFrame)
	local i = self.hands + 1
	local at = self.places[i]
	local f = ShipFigures.make(at.who, "Hand" .. i, TOOLS[at.job])
	f.first, f.limbs, f.small = #self.parts, #f.parts, #f.trims -- small: what is drawn near by only, the tool last
	f.near, f.shade, f.shades, f.trimFrames = false, true, {}, {}
	for _, p in f.parts do
		if p.CastShadow then
			table.insert(f.shades, p)
		end
	end
	table.move(f.parts, 1, #f.parts, #self.parts + 1, self.parts)
	if f.tool then
		table.insert(f.trims, f.tool.part)
	end
	for n = f.first + 1, #self.parts do
		self.frames[n] = AWAY
	end
	for n in f.trims do
		f.trimFrames[n] = AWAY
	end
	-- at their post from the first moment, before anybody can see them: a copy comes from where it was dressed, far from the ship
	local feet = cf * CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, at.yaw, 0)
	for _, list in { f.parts, f.trims } do
		for _, p in list do
			p.CFrame = feet * p.CFrame
		end
	end
	f.model.Parent = self.folder
	self.figures[i] = f
	self.hands = i
end

local function shrink(self: any, hands: number)
	for i = self.hands, hands + 1, -1 do
		local f = self.figures[i]
		f.model:Destroy()
		f.trim:Destroy()
		for n = #self.parts, f.first + 1, -1 do
			self.parts[n], self.frames[n] = nil, nil
		end
		self.figures[i] = nil
	end
	self.hands = math.min(self.hands, hands)
end

-- One more figure a frame at most, so that a ship coming into sight costs no stutter; and a plain one makes room as soon as the real one has arrived.
local function muster(self: any, now: number, cf: CFrame): boolean
	local hands = math.min(#self.places, CFG.Hands[quality])
	local share = 1
	for _, few in CFG.Few do
		if share == 1 and self.nearest > few[1] * (self.share <= few[2] and 1 or CFG.Edge) then
			share = few[2]
		end
	end
	self.share = share
	hands = math.ceil(hands * share)
	if self.hands > hands then
		shrink(self, hands)
	elseif self.hands < hands then
		grow(self, cf)
		return true
	elseif now > self.dressAt then
		self.dressAt = now + CFG.Dress
		for i, f in self.figures do
			if f.plain and ShipFigures.dressed(self.places[i].who) then
				shrink(self, i - 1)
				grow(self, cf)
				return true
			end
		end
	end
	return false
end

-- Where a figure's parts are, its joints being where they are.
local function put(self: any, f: any, feet: CFrame, joints: { [string]: CFrame }, h: number, still: boolean)
	local frames, trims = self.frames, f.trimFrames
	for n, joint in f.joints do
		frames[f.first + n] = feet * joints[joint] * f.rests[n]
	end
	if not f.near then
		return
	end
	for n, joint in f.trimJoints do
		trims[n] = feet * joints[joint] * f.trimRests[n]
	end
	if f.tool then
		trims[f.small + 1] = still and AWAY or feet * SailorPose.tool(joints, h, f.tool.both) * f.tool.at
	end
end

local function carry(self: any, f: any, by: CFrame?)
	for n = f.first + 1, f.first + f.limbs do
		self.frames[n] = by and by * self.frames[n] or AWAY
	end
	if f.near then
		for n, at in f.trimFrames do
			f.trimFrames[n] = by and by * at or AWAY
		end
	end
end

local function move(self: any)
	if #self.parts > 0 then
		workspace:BulkMoveTo(self.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for _, f in self.figures do
		if f.near and #f.trims > 0 then
			workspace:BulkMoveTo(f.trims, f.trimFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

-- What this hand shows at its distance, and how often it moves. off: the way to it from the camera; look: where the camera looks. True when something has just come back that has to be found its place.
local function detail(self: any, f: any, off: Vector3, look: Vector3): boolean
	local far = off.Magnitude
	f.far, f.every = far, CFG.Lively[#CFG.Lively][2]
	if off:Dot(look) > -CFG.Behind then
		for _, l in CFG.Lively do
			if far < l[1] then
				f.every = l[2]
				break
			end
		end
	end
	local near = far < CFG.Near[quality] * (f.near and CFG.Edge or 1)
	local shade = far < CFG.Shade[quality] * (f.shade and CFG.Edge or 1)
	if shade ~= f.shade then
		f.shade = shade
		for _, p in f.shades do
			p.CastShadow = shade
		end
	end
	if near == f.near then
		return false
	end
	f.near = near
	f.trim.Parent = near and self.folder or nil
	return near
end

-- Ropes that were bent in an earlier frame ride along with the ship.
local function ride(parts: { BasePart }, frames: { CFrame }, by: CFrame)
	for n, at in frames do
		frames[n] = by * at
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Somebody shoots, or is shot at: whoever has a bow stands to it.
function ShipCrew.alarm(self: any, now: number)
	self.alarmed = now
end

function ShipCrew.fired(self: any, battery: string, now: number)
	self.alarmed, self.shots[battery] = now, now
end

-- The plank they stand on to nail boards over a hole, two ropes at each end and a lantern on one of them.
local function rig(self: any, cf: CFrame, stage: any)
	if not self.rigged then
		self.rigged = true
		local function add(size: Vector3, color: Color3, material: Enum.Material)
			local p = Instance.new("Part")
			p.Name, p.Size, p.Color, p.Material = "Stage", size, color, material
			still(p)
			p.Parent = self.folder
			table.insert(self.rig, p)
		end
		add(Vector3.new(2.7, 0.35, stage.length), Color3.fromHex(ShipConfig.NewWood), Enum.Material.Wood)
		for _ = 1, 4 do
			add(CFG.Rope, Theme.Color.InkFaint, Enum.Material.Fabric)
		end
		add(Vector3.new(0.7, 1, 0.7), Theme.Color.Alarm, Enum.Material.Neon)
		if quality >= 2 then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromHex(ShipConfig.LampCast), 22, 1.2, false
			light.Parent = self.rig[6]
		end
	end
	local at = cf * CFrame.new(stage.x, stage.y, stage.z)
	self.rig[1].CFrame = at * CFrame.new(0, -0.18, 0)
	for i = 0, 3 do
		local out, z = (i % 2 == 0 and 0.8 or -0.8) * stage.side, (i < 2 and -1 or 1) * (stage.length / 2 - 0.7)
		local a, b = at * Vector3.new(out, 0, z), at * Vector3.new(-stage.side * 1.7, CFG.RopeUp, z)
		local p = self.rig[2 + i]
		p.Size = Vector3.new(CFG.Rope.X, CFG.Rope.Y, (b - a).Magnitude)
		p.CFrame = CFrame.lookAt((a + b) / 2, b)
	end
	self.rig[6].CFrame = at * CFrame.new(stage.side * 0.4, 3.6, 0.7 - stage.length / 2)
end

-- A piece of rope from a on towards b. Its length is made once, so it may reach a little past b.
local function strand(a: Vector3, b: Vector3, long: number): CFrame
	local way = (b - a).Unit
	return CFrame.lookAt(a + way * (long / 2), a + way * long)
end

-- u from 0 to 1 along a loose end that leaves the fist at a, hangs, and lies down at b.
local function loose(a: Vector3, b: Vector3, u: number): Vector3
	local mid = Vector3.new(a.X + (b.X - a.X) * 0.35, b.Y, a.Z + (b.Z - a.Z) * 0.35)
	return a:Lerp(mid, u):Lerp(mid:Lerp(b, u), u)
end

-- Ring `n` of a coil round `middle`: no ring lies quite on the one below.
local function ring(middle: Vector3, n: number, side: number): Vector3
	local C = CFG.Coil
	local a, wide = side / C.Sides * 2 * math.pi + n * 0.4, C.Wide * (1 - 0.07 * (n * 1.7 % 3))
	return middle + Vector3.new(wide * math.cos(a) + 0.09 * math.sin(n * 2.3), (n - 0.5) * CFG.Halyard.Thick * 0.85, wide * math.sin(a) + 0.09 * math.cos(n * 3.1))
end

local function cord(name: string, long: number, color: Color3, parent: { BasePart }): BasePart
	local p = Instance.new("Part")
	p.Name, p.Color, p.Material, p.Size = name, color, Enum.Material.Fabric, Vector3.new(CFG.Halyard.Thick, CFG.Halyard.Thick, long)
	still(p)
	table.insert(parent, p)
	return p
end

local function coil(name: string, rings: number, parent: { BasePart })
	for _ = 1, rings * CFG.Coil.Sides do
		cord(name, 2 * CFG.Coil.Wide * math.sin(math.pi / CFG.Coil.Sides) * 1.12, Theme.Color.InkFaint, parent)
	end
end

-- One rope for everybody who hauls, from the mast to their fists, and loose from there to a coil on the planks. It is part of the ship, so it only rides along.
local LOOSE = 4 -- pieces of the loose end
local function halyards(self: any, cf: CFrame, now: number)
	local mast = ShipConfig.hull(self.hull).mast
	local ropes, frames, count = self.ropes, self.ropeFrames, 0
	for i, at in self.places do
		local line = self.lines[i]
		if at.job ~= "haul" then
			continue
		elseif i > self.hands or self.away[i] and not self.holds[at.post] or self.brace then
			if line then
				for _, p in line.all do
					p.Parent = nil
				end
			end
			continue
		elseif not line then
			local x, z = SailorPose.rope(at.who)
			local grip = CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, at.yaw, 0) * Vector3.new(x, CFG.Halyard.Grip * SailorData[at.who].h, z)
			local top = Vector3.new(mast.x and mast.x * 0.98 or at.x, mast.foot + (mast.top - mast.foot) * CFG.Halyard.Aloft, mast.z)
			local way = (top - grip).Unit
			local foot = grip - way * ((grip.Y - at.y - CFG.Halyard.Low * SailorData[at.who].h) / way.Y) -- straight through the fists to just below the lower one
			local all, aside = {}, CFrame.Angles(0, at.yaw, 0) * Vector3.new(1.5, 0, -0.5)
			local part = cord("Halyard", (top - foot).Magnitude, Theme.Color.InkFaint, all)
			line = { part = part, at = CFrame.lookAt((foot + top) / 2, top), foot = CFrame.lookAt(foot, top), marks = {}, all = all, who = at.who, tail = {}, ring = {}, from = foot, middle = Vector3.new(foot.X, at.y, foot.Z) + aside }
			for _ = 1, CFG.Marks do
				local m = cord("Whipping", CFG.Mark.Z, Theme.Color.Ink, all)
				m.Size = CFG.Mark
				table.insert(line.marks, m)
			end
			line.lies = ring(line.middle, 1, CFG.Coil.Sides / 2)
			for n = 1, LOOSE do
				table.insert(line.tail, cord("Halyard", (loose(foot, line.lies, n / LOOSE) - loose(foot, line.lies, (n - 1) / LOOSE)).Magnitude * 1.06, Theme.Color.InkFaint, all))
			end
			coil("Halyard", 1, line.ring)
			for n, p in line.ring do
				table.insert(all, p)
				line.ring[n] = { p, strand(ring(line.middle, 1, n), ring(line.middle, 1, n + 1), p.Size.Z) }
			end
			self.lines[i] = line
		end
		count += 1
		ropes[count], frames[count] = line.part, cf * line.at
		-- every pull brings rope down: the whippings come from aloft and vanish in the coil
		local apart = 3.2
		local ran = SailorPose.run(now, i * PHASE) * SailorData[line.who].h
		for n, m in line.marks do
			count += 1
			ropes[count], frames[count] = m, cf * line.foot * CFrame.new(0, 0, -(((n * apart - ran) % (CFG.Marks * apart))))
		end
		local swing = Vector3.new(0.16 * math.sin(now * 2.7), 0, 0.16 * math.cos(now * 2.1))
		for n, p in line.tail do
			local a, b = (n - 1) / LOOSE, n / LOOSE
			count += 1
			ropes[count], frames[count] = p, cf * strand(loose(line.from, line.lies, a) + swing * (4 * a * (1 - a)), loose(line.from, line.lies, b) + swing * (4 * b * (1 - b)), p.Size.Z)
		end
		for _, r in line.ring do
			count += 1
			ropes[count], frames[count] = r[1], cf * r[2]
		end
		if line.part.Parent ~= self.folder then
			for _, p in line.all do
				p.Parent = self.folder
			end
		end
	end
	for i = #ropes, count + 1, -1 do
		ropes[i], frames[i] = nil, nil
	end
	if count > 0 then
		workspace:BulkMoveTo(ropes, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- When the line of hands pulls: at once when the captain wants another sail, and now and then to trim. A wave over the bow stops them.
local function beat(self: any, now: number, dt: number)
	if not self.set then
		self.set = self.sail
	elseif math.abs(self.sail - self.set) > CFG.Sail then
		self.set = self.sail
		if self.order and now < self.order + self.rounds * SailorPose.Round then
			self.rounds = math.max(self.rounds, math.ceil((now - self.order) / SailorPose.Round) + 1) -- still coming: one more
		else
			self.order, self.rounds = now + 0.25, CFG.Order
		end
	end
	local turn = now % CFG.Every
	if not self.order and self.sail > 0 and turn < 0.5 then
		self.order, self.rounds = now - turn + 0.5, CFG.Trim
	end
	if self.order and (now > self.order + self.rounds * SailorPose.Round or self.looms > 0.55 or self.brace or self.peril > 0) then
		self.order = nil
	end
	local since = self.order and now - self.order or -1
	local to = since >= -0.25 and self.order and 1 or 0
	self.pull += math.clamp(to - self.pull, -dt / 0.35, dt / 0.25)
	self.beatAt = self.order and math.max(since, 0) or 0
	local come = self.order and since > 0 and math.floor(since / SailorPose.Round) + SailorPose.come(since) or 0
	if come > 0 then
		local more = math.max(come - (self.come or 0), 0) * CFG.Fall.Travel
		self.ran += more
		self.coil = math.min(self.coil + more / CFG.Coil.Turn, CFG.Coil.Rings[quality] + 0.99)
		self.hauled = now
	elseif now - self.hauled > CFG.Coil.Stow then
		self.coil = math.max(self.coil - dt * 0.8, 0)
	end
	self.come = come
end

-- How far the rope hangs below the fists at z: tight between them while they pull, in a bow when nobody does. held = every place where a fist has it, { z, how far it is pulled down there }.
local function sag(held: { { number } }, z: number, tight: number, hum: number): number
	for i = 2, #held do
		local a, b = held[i - 1], held[i]
		if (z - a[1]) * (z - b[1]) <= 0 then
			local gap = math.max(math.abs(b[1] - a[1]), 0.01)
			local u = math.abs(z - a[1]) / gap
			return a[2] + (b[2] - a[2]) * u + 4 * u * (1 - u) * (CFG.Slack.Sag * gap * (1 - tight) + hum * math.min(gap / 3, 1))
		end
	end
	return held[#held][2]
end

-- The rope they pull: down the mast, round a block, along the deck through every fist, and in a loose bow to the coil behind the last.
local function fall(self: any, cf: CFrame)
	local first, last = self.places[self.gang[1] or 0], nil :: any
	for _, i in self.gang do
		if i <= self.hands then
			last = self.places[i]
		end
	end
	local rope = self.fall
	if not last then
		if rope then
			for _, p in rope.parts do
				p.Parent = nil
			end
		end
		return
	end
	local F, S, C, mast = CFG.Fall, CFG.Slack, CFG.Coil, ShipConfig.hull(self.hull).mast
	local aft = first.z > mast.z and 1 or -1
	local block = Vector3.new(first.rope, first.y + F.High, mast.z + aft * 1.2)
	if rope and rope.rings ~= C.Rings[quality] then
		for _, p in rope.parts do
			p:Destroy()
		end
		rope = nil
	end
	if not rope then
		local top = Vector3.new(mast.x or 0, mast.foot + (mast.top - mast.foot) * F.Up, mast.z)
		rope = { parts = {}, frames = {}, aloft = CFrame.lookAt((top + block) / 2, block), along = S.Pieces[quality], rings = C.Rings[quality], middle = Vector3.new(last.rope + 0.5, last.y, last.z + aft * F.Coil) }
		local ink = Theme.Color.InkFaint
		cord("Fall", (block - top).Magnitude + 0.1, ink, rope.parts)
		for _ = 1, rope.along do
			cord("Fall", (math.abs(last.z - block.Z) + 0.2) / rope.along * 1.08, ink, rope.parts)
		end
		for _ = 1, S.Tail do
			cord("Fall", 3.6 / S.Tail, ink, rope.parts)
		end
		coil("Fall", rope.rings, rope.parts)
		for _ = 1, CFG.Marks do
			cord("Whipping", CFG.Mark.Z, Theme.Color.Ink, rope.parts).Size = CFG.Mark
		end
		self.fall = rope
	end
	-- where the fists are
	local held, tight, watch = { { block.Z, 0 } }, 0, self.watch
	for n, i in self.gang do
		if i > self.hands then
			break
		end
		local at, hand = self.places[i], watch.hands[i]
		local w = SailorData[at.who].w
		local far, near, pulls = SailorPose.hauling(self.beatAt, F.Travel / w, self.pull)
		far, near, tight = far + (SailorPose.Wait - far) * hand.duck, near + (SailorPose.Wait - near) * hand.duck, math.max(pulls, n == 2 and watch.slip * 0.8 or 0)
		local down = n == 2 and F.Dip * watch.slip or 0
		table.insert(held, { at.z - aft * far * w, down })
		table.insert(held, { at.z - aft * near * w, down })
	end
	local since = self.beatAt % SailorPose.Round - 0.42
	local hum = since > 0 and self.pull > 0 and S.Hum * self.pull * math.sin(since * 70) * math.exp(-since * 7) or 0
	local finish = held[#held][1]
	local function on(u: number): Vector3
		local z = block.Z + (finish - block.Z) * u
		return Vector3.new(block.X, block.Y - sag(held, z, tight, hum), z)
	end
	local parts, frames = rope.parts, rope.frames
	frames[1] = cf * rope.aloft
	local n, a = 1, on(0)
	for k = 1, rope.along do
		n += 1
		local b = on(k / rope.along)
		frames[n] = cf * strand(a, b, parts[n].Size.Z)
		a = b
	end
	local lies = ring(rope.middle, math.floor(self.coil) + 1, C.Sides * 0.6)
	local from = a
	for k = 1, S.Tail do
		n += 1
		local b = loose(from, lies, k / S.Tail)
		frames[n] = cf * strand(a, b, parts[n].Size.Z)
		a = b
	end
	for k = 1, rope.rings do
		for side = 1, C.Sides do
			n += 1
			frames[n] = (k == 1 or k + (side - 1) / C.Sides <= self.coil + 1) and cf * strand(ring(rope.middle, k, side), ring(rope.middle, k, side + 1), parts[n].Size.Z) or AWAY
		end
	end
	for k = 1, CFG.Marks do -- the whippings come out of the block and vanish in the coil
		n += 1
		local u = (k / CFG.Marks + self.ran / math.abs(finish - block.Z)) % 1
		frames[n] = cf * strand(on(u), on(u + 0.01), CFG.Mark.Z)
	end
	if parts[1].Parent ~= self.folder then
		for _, p in parts do
			p.Parent = self.folder
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function strike(self: any)
	if self.rigged then
		for _, p in self.rig do
			p:Destroy()
		end
		table.clear(self.rig)
		self.rigged = false
	end
end

-- mending: the carpenter and a second hand are at the planks, over the side when there is a stage (ShipDeck.stage). A call to brace comes first.
-- brace: does the captain hold it? The movement is one for all of them, with a hair's breadth between the first and the last.
function ShipCrew.pose(self: any, cf: CFrame, brace: boolean, now: number, distance: number, mending: boolean?, stage: any)
	if distance > CFG.Range then
		self.folder.Parent = nil
		return
	end
	self.frame += 1
	local by = self.was and cf * self.was:Inverse() -- how the ship moved since the last frame
	self.was = cf
	if self.folder.Parent ~= self.parent then
		by = nil
	end
	local lens = workspace.CurrentCamera
	local eye = lens and cf:PointToObjectSpace(lens.CFrame.Position) or Vector3.new(0, 0, distance) -- the camera, as the ship sees it
	local look = lens and cf:VectorToObjectSpace(lens.CFrame.LookVector) or Vector3.zero
	local new = muster(self, now, cf) and self.hands or 0 -- whoever has just come has no place from the last frame
	local hands = self.hands
	if self.folder.Parent ~= self.parent then
		self.folder.Parent = self.parent
	end
	if brace ~= self.brace then
		self.brace, self.called = brace, now
	end
	if stage then
		rig(self, cf, stage)
	else
		strike(self)
	end
	local up = cf:VectorToObjectSpace(Vector3.yAxis)
	local watch, before = self.watch, self.seen or now
	self.seen = now
	watch:step(now, self.looms, self.wet, up.X, up.Z)
	beat(self, now, math.clamp(now - before, 0, 0.1))
	if by and self.nearest > CFG.Ropes[1] and self.frame % CFG.Ropes[2] ~= 0 then
		ride(self.ropes, self.ropeFrames, by)
		if self.fall then
			ride(self.fall.parts, self.fall.frames, by)
		end
	else
		halyards(self, cf, now)
		fall(self, cf)
	end
	local since = now - self.called
	self.ready = math.clamp(self.ready + (now - self.alarmed < CFG.Alarm and 2 or -0.7) * math.clamp(now - before, 0, 0.1), 0, 1)
	local ready = self.ready * self.ready * (3 - 2 * self.ready)
	-- two at the planks: the carpenter's hand (or a player) and the first of those who only wait at a bow
	local free, nearest = nil :: number?, math.huge
	for i = 1, hands do
		local at = self.places[i]
		local figure = self.figures[i]
		local fresh = i == new or figure.gone
		if fresh or not by or (self.frame + i) % CFG.Look == 0 then
			fresh = detail(self, figure, Vector3.new(at.x, at.y + 3, at.z) - eye, look) or fresh
		end
		nearest = math.min(nearest, figure.far)
		if self.away[i] then
			carry(self, figure, nil)
			figure.gone = true
			continue
		end
		local second = mending and not free and (at.post == "port" or at.post == "starboard")
		if second then
			free = i
		end
		-- near by half of them move their limbs each frame and the other half ride along: thirty poses a second, the deck at full rate. Farther off fewer do.
		if by and not fresh and (self.frame + i) % figure.every ~= 0 then
			carry(self, figure, by)
			continue
		end
		local late = (i * 0.618 % 1) * CFG.Down * 0.4
		local k = math.clamp((since - late) / (brace and CFG.Down * 0.6 or 0.5), 0, 1)
		k = k * k * (3 - 2 * k)
		if not brace then
			k = 1 - k
		end
		local phase, job = i * PHASE, at.job
		local x, y, z, yaw = at.x, at.y, at.z, at.yaw
		if mending and (at.post == "mend" or second) then
			job = (at.post == "mend" or self.holds.mend) and "mend" or "hold" -- one hammers, the other holds the board
			if stage then
				-- a player at the planks has the after end
				local fore = at.post == "mend" or self.holds.mend ~= nil
				x, y, z, yaw = stage.x, stage.y, stage.z + (fore and -1 or 1) * ShipCrew.Apart, stage.side * math.pi / 2
				k = 0
			end
		end
		local d = SailorData[at.who]
		local grip = nil :: any
		if job == "row" or job == "tiller" then
			grip = ShipDeck.grip(self.hull, at, d.h, d.w, now, self.sail, self.rudder)
		elseif job == "heave" then
			grip = { { at.side, CFG.Fall.High / d.h, CFG.Fall.Travel / d.w, self.pull } }
		end
		if job == "rail" and at.hold then
			grip = { {}, ShipCrew.wood(at) }
		end
		local pose = job == "bow" and ShipCrew.atBow(self, at.post, now, phase, ready) or SailorPose.at(job, job == "heave" and self.pull > 0 and self.beatAt or now, phase, grip)
		if job ~= "row" and job ~= "tiller" and job ~= "helm" and not (mending and (at.post == "mend" or second)) then
			pose = ShipCrew.weather(self, i, pose, job, yaw, now, phase)
		end
		local afraid = ShipCrew.fear(self.peril, phase, job)
		if afraid > 0 then
			pose = SailorPose.mix(pose, SailorPose.at("cling", now, phase, { { self.hole - yaw } }), afraid)
		end
		if k > 0 then
			pose = SailorPose.mix(pose, job == "heave" and ShipCrew.down(self, i, job, now, phase, 1) or SailorPose.at("brace", now, phase), k)
		end
		-- the soles stay on the planks, the body above them stays upright against the lean of the deck
		local feet = cf * CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
		local lean = feet:VectorToObjectSpace(Vector3.yAxis) * (1 - 0.7 * k)
		-- a brush wants two hands: whoever needs one of them for something else has laid it down
		local busy = figure.tool and figure.tool.both and (k > 0.05 or afraid > 0.05 or watch.rough > 0.5 or watch.hands[i].duck > 0.05 or watch.hands[i].soaked > 0.05)
		figure.gone = false
		put(self, figure, feet, SailorPose.joints(pose, d.h, d.w, lean.X, lean.Z), d.h, busy)
	end
	self.nearest = if hands > 0 then nearest else distance
	move(self)
end

-- Posts that players hold. One hired figure makes room at each: the nearest to the post.
function ShipCrew.held(self: any, at: { [string]: number })
	table.clear(self.away)
	self.holds = at
	for id in at do
		local post = Muster.post(self.hull, id)
		local best, far = nil :: number?, math.huge
		for i, p in post and self.places or {} do
			local d = (p.x - post.x) ^ 2 + (p.z - post.z) ^ 2
			if p.post == id and d < far then
				best, far = i, d
			end
		end
		if best then
			self.away[best] = true
		end
	end
end

-- The mate's call, written over the deck so it is read without sound.
function ShipCrew.shout(self: any)
	local on = nil
	for i = 1, self.hands do
		if not self.away[i] then
			on = self.parts[self.figures[i].first + 1]
			break
		end
	end
	if not on then
		return
	end
	if not self.call then
		local board = Instance.new("BillboardGui")
		board.Name, board.Size, board.StudsOffset, board.AlwaysOnTop = "Call", UDim2.fromOffset(160, 32), Vector3.new(0, 5, 0), true
		local label = UI.text("HudValue", "Brace!", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = board })
		UI.halo(label)
		self.call = board
	end
	self.call.Adornee = on
	self.call.Parent = self.folder
	self.callAt = (self.callAt or 0) + 1
	local mine = self.callAt
	task.delay(CFG.Shout, function()
		if self.callAt == mine and self.call then
			self.call.Parent = nil
		end
	end)
end

function ShipCrew.destroy(self: any)
	self.callAt = nil
	if self.call then
		self.call:Destroy()
		self.call = nil
	end
	for _, line in self.lines do
		for _, p in line.all do
			p:Destroy() -- one put aside has no parent
		end
	end
	table.clear(self.lines)
	for _, f in self.figures do
		f.trim:Destroy() -- put aside, it has no parent
	end
	table.clear(self.figures)
	for _, p in self.fall and self.fall.parts or {} do
		p:Destroy()
	end
	self.fall = nil
	self.folder:Destroy()
end

return ShipCrew
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipView', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: draws one ship: the hull's meshes or a plain stand-in, sails that fill, tear and furl, the mast that breaks, bolts in the air, the aiming line, spray.
-- Dependencies: ReplicatedStorage.ShipMeshes (one Model per hull, <hull>Fits with the parts one can fit, <hull>Far for a distance, <hull>Wreck in two halves, a SurfaceAppearance "Pale" for dyed cloth; see roblox/ships/README.md), ShipConfig, ShipSim, ShipGunnery, ShipDeck, ObjectPool, ElysiumTheme.
-- Public: ShipView.new(id, hullId) -> view; view:pose(pose, sim, now, distance?), view:creak(at?), view:mastDown(side, at), view:mastUp(), view:cutLoose(at), view:tear(share), view:fit(ids), view:lantern(lit), view:planks(planks, holes), view:clear(eye?, dt), view:destroy(); ShipView.volley(shots), .frame(now), .aim(points, n), .hideAim(), .burst(kind, position), .wrecks(whirl?, now), .setQuality(level).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any

local CFG = {
	BoltRange = 1500, -- studs from the camera within which bolts are drawn
	BoltLife = 5, -- seconds
	AimDots = { [0] = 8, 12, 18, 24 }, -- by quality; level 0 still shows where the volley falls
	CaskFlame = { [0] = 12, 22, 36, 50 }, -- flames a second on a cask in the air
	CaskTurn = 5.2, -- radians a second it tumbles
	Burst = { [0] = 4, 10, 18, 28 }, -- particles per splash or hit
	Lamp = { [0] = 0, 1.2, 1.8, 2.4 }, -- brightness of the lantern's light by quality; level 0 keeps only the glowing glass
	LampRange = 60,
	NetPull = 5, NetDrag = 0.7, NetMost = 0.6, -- how a net swings: pull to the plumb line (1/s2), drag (1/s), radians at most
	DigSpray = 0.35, -- how deep the bow must be under (0 to 1) before it throws spray
	Far = { [0] = 350, 460, 580, 700 }, FarBack = 0.88, -- studs from the camera at which the light version takes over, by quality, and the share of them at which she is drawn whole again
	Shade = 200, ShadeBack = 180, Slight = 1.2, -- studs from the camera beyond which ropes and pieces thinner than Slight both ways throw no shadow, and within which they do again
	SailStep = 0.012, BreathStep = 0.03, -- the smallest change of a sail that is drawn
	SailSwing = 0.09, -- how much a full sail breathes
	MastFlat = 1.86, MastDips = 0.8, -- radians the broken mast has turned when its top lies in the water; a mast that stands high over the sea turns on until this share of it reaches down
	MastGone = 5, -- seconds a mast that was cut loose is still seen going down
	MastDrop = 1.6, -- studs/s2 it sinks with
	ClearSail = 0.78, ClearMast = 0.6, ClearArm = 0.72, ClearEase = 6, ClearStep = 0.02, ClearRoom = 5, -- how see-through what hides the bow or the horizon from the wheel becomes, how fast (1/s), the smallest change drawn, studs of free sight above the horizon
}

local ShipView = {}
ShipView.__index = ShipView

local folder = Instance.new("Folder")
folder.Name = "ClientShips"
local quality = 2
local flying: { { shot: any, part: BasePart?, cask: Model? } } = {}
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

-- A cask in the air: staves, a belly, two hoops, and the oil burning out of its head. It tumbles as it goes.
local caskPool = ObjectPool.new(function(): Instance
	local m = Instance.new("Model")
	m.Name = "Cask"
	local function drum(long: number, wide: number, at: number, color: Color3, name: string): Part
		local p = plain(Vector3.new(long, wide, wide), color, name)
		p.Shape, p.CFrame = Enum.PartType.Cylinder, CFrame.new(at, 0, 0)
		p.Parent = m
		return p
	end
	local body = drum(2.8, 1.75, 0, Theme.Color.Surface2, "Staves")
	body.Material = Enum.Material.Wood
	drum(1.5, 2.1, 0, Theme.Color.Surface2, "Belly").Material = Enum.Material.Wood
	for side = -1, 1, 2 do
		drum(0.22, 2.02, side * 0.9, Theme.Color.Abyss, "Hoop").Material = Enum.Material.Metal
	end
	local head = Instance.new("Attachment")
	head.Position = Vector3.new(1.4, 0, 0)
	head.Parent = body
	local flame = Instance.new("ParticleEmitter")
	flame.Texture = "rbxasset://textures/particles/fire_main.dds"
	flame.Color = ColorSequence.new(Theme.Color.Alarm, Theme.Color.WineSoft)
	flame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(0.25, 2.4), NumberSequenceKeypoint.new(1, 0.3) })
	flame.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.2, 0.1), NumberSequenceKeypoint.new(1, 1) })
	flame.Lifetime, flame.Speed, flame.SpreadAngle = NumberRange.new(0.3, 0.55), NumberRange.new(2, 5), Vector2.new(25, 25)
	flame.LightEmission, flame.LightInfluence, flame.Rotation = 0.5, 0, NumberRange.new(-20, 20)
	flame.Parent = head
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = Theme.Color.Alarm, 26, 2, false
	light.Parent = head
	m.PrimaryPart = body
	return m
end, 6)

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

local STAND = { RampRun = 1.3, RampWide = 4, Rail = 3 } -- the stand-in hull, in studs (the run: per stud of rise)

-- What stands in for a hull whose meshes are not in the place: decks and sides one can really stand on.
local function standIn(hullId: string): Model
	local hull = ShipConfig.hull(hullId)
	local m = Instance.new("Model")
	local wood = Color3.fromHex(ShipConfig.NewWood)
	local dark = wood:Lerp(Theme.Color.Surface, 0.55)
	local function board(name: string, color: Color3, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, walk: boolean)
		local p = plain(Vector3.new(x1 - x0, y1 - y0, z1 - z0), color, name)
		p.Material = Enum.Material.WoodPlanks
		p.CFrame = CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		p.CanCollide, p.CanQuery = true, walk
		p.Parent = m
	end
	local floors = ShipDeck.floors(hullId)
	local first, last = floors[1], floors[1] -- the decks nearest the bow and the stern
	for _, f in floors do
		board("Deck", wood, f.x0, f.x1, f.y - 0.8, f.y, f.z0, f.z1, true)
		first, last = f.z0 < first.z0 and f or first, f.z1 > last.z1 and f or last
		-- a ramp up to the next deck, on the port side, so that nobody is stuck on the lower one
		for _, up in floors do
			local rise = up.y - f.y
			local aft = up.z0 == f.z1
			if rise > 0 and (aft or up.z1 == f.z0) then
				local run = rise * STAND.RampRun
				local ramp = Instance.new("WedgePart")
				ramp.Name, ramp.Anchored, ramp.Material, ramp.Color = "Ramp", true, Enum.Material.WoodPlanks, dark
				ramp.CanTouch, ramp.Size = false, Vector3.new(STAND.RampWide, rise, run)
				-- a wedge is high at its +Z end
				ramp.CFrame = CFrame.new(up.x0 + STAND.RampWide / 2 + 0.5, f.y + rise / 2, aft and f.z1 - run / 2 or f.z0 + run / 2) * CFrame.Angles(0, aft and 0 or math.pi, 0)
				ramp.Parent = m
			end
		end
	end
	local nose, tail = hull.sections[1], hull.sections[#hull.sections]
	for i, s in hull.sections do
		local a, b, nextOne = s.min, s.max, hull.sections[i + 1]
		for side = -1, 1, 2 do
			board("Side", dark, side * b.x - 0.4, side * b.x + 0.4, a.y, b.y, a.z, b.z, false)
			-- close the step where the next length of hull is wider or narrower
			if nextOne and nextOne.max.x ~= b.x then
				local inner, outer = math.min(b.x, nextOne.max.x), math.max(b.x, nextOne.max.x)
				board("Step", dark, side < 0 and -outer or inner, side < 0 and -inner or outer, a.y, math.min(b.y, nextOne.max.y), b.z - 0.4, b.z + 0.4, false)
			end
		end
	end
	board("Stem", dark, -nose.max.x, nose.max.x, nose.min.y, nose.max.y, nose.min.z, nose.min.z + 0.8, false)
	board("Transom", dark, -tail.max.x, tail.max.x, tail.min.y, tail.max.y, tail.max.z - 0.8, tail.max.z, false)
	-- rails where the walking decks end, and planks beyond them out to the hull's ends
	board("Rail", dark, first.x0, first.x1, first.y, first.y + STAND.Rail, first.z0 - 0.6, first.z0, false)
	board("Rail", dark, last.x0, last.x1, last.y, last.y + STAND.Rail, last.z1, last.z1 + 0.6, false)
	board("Foredeck", wood, first.x0, first.x1, first.y - 0.8, first.y, nose.min.z, first.z0, false)
	board("Afterdeck", wood, last.x0, last.x1, last.y - 0.8, last.y, last.z1, tail.max.z, false)
	-- [ElysiumThieves] the post of her stern lantern, and the lantern
	local lamp, post = ShipConfig.Lamps[hullId].stern, ShipConfig.LampPosts[hullId] or { { 0, -4.6 }, { 0, -0.9 } }
	for i = 2, #post do
		local a, b = Vector3.new(lamp.x, lamp.y + post[i - 1][2], lamp.z + post[i - 1][1]), Vector3.new(lamp.x, lamp.y + post[i][2], lamp.z + post[i][1])
		local beam = plain(Vector3.new(0.8, 0.8, (b - a).Magnitude + 0.5), dark, "LampPost")
		beam.Material, beam.CFrame, beam.Parent = Enum.Material.Wood, CFrame.lookAt((a + b) / 2, b, Vector3.xAxis), m
	end
	local iron, hook = Color3.fromHex(ShipConfig.Nails), post[#post][2]
	board("LampHook", iron, lamp.x - 0.1, lamp.x + 0.1, math.min(lamp.y + 0.9, lamp.y + hook), math.max(lamp.y + 0.9, lamp.y + hook), lamp.z - 0.1, lamp.z + 0.1, false)
	board("LampCap", iron, lamp.x - 0.8, lamp.x + 0.8, lamp.y + 0.8, lamp.y + 1.1, lamp.z - 0.8, lamp.z + 0.8, false)
	board("LampFoot", iron, lamp.x - 0.7, lamp.x + 0.7, lamp.y - 1.1, lamp.y - 0.8, lamp.z - 0.7, lamp.z + 0.7, false)
	board("Lamp", Color3.fromHex(ShipConfig.LampCast), lamp.x - 0.55, lamp.x + 0.55, lamp.y - 0.8, lamp.y + 0.8, lamp.z - 0.55, lamp.z + 0.55, false)
	-- the wheel, if that is what she has, and a block where each great bow of the broadside stands
	local w = ShipDeck.wheel(hullId)
	if not hull.oarlock and not hull.tiller then
		board("WheelPost", dark, w.x - 0.3, w.x + 0.3, w.y, w.y + 3, w.z - 1, w.z - 0.4, false)
		board("Wheel", wood, w.x - 1.5, w.x + 1.5, w.y + 1.6, w.y + 4.6, w.z - 0.4, w.z - 0.1, false)
	end
	for side, key in { [-1] = "port", [1] = "starboard" } do
		local battery = hull.batteries[key]
		for i = 1, battery and battery.count or 0 do
			local z = battery.from + (battery.to - battery.from) * (battery.count > 1 and (i - 1) / (battery.count - 1) or 0)
			local y = battery.y
			if battery.spots then
				z, y = battery.spots[i][1], battery.spots[i][2]
			end
			board("BowBlock", wood, side * hull.beam / 2 - 1, side * hull.beam / 2 + 1, y - 0.6, y + 0.6, z - 1.8, z + 1.8, false)
		end
	end
	-- oars where she is rowed, a tiller where she has one
	if hull.oarlock then
		local o = hull.oarlock
		for side, name in { [-1] = "OarPort", [1] = "OarStarboard" } do
			local oar = plain(Vector3.new(12, 0.25, 0.25), wood, name)
			oar.CFrame, oar.Parent = CFrame.new(side * (o.x + 3), o.y, o.z), m
		end
		return m
	end
	if hull.bank then
		local o = hull.bank.locks[hull.bank.drawn]
		for side, name in { [-1] = "OarPort", [1] = "OarStarboard" } do
			local oar = plain(Vector3.new(hull.bank.Blade + hull.bank.Inboard, 0.25, 0.25), wood, name)
			oar.CFrame, oar.Parent = CFrame.new(side * (o.x + (hull.bank.Blade - hull.bank.Inboard) / 2), o.y, o.z), m
		end
	end
	if hull.tiller then
		local bar = plain(Vector3.new(0.4, 0.4, 5.5), wood, "Tiller")
		bar.CFrame, bar.Parent = CFrame.new(hull.tiller.x, hull.tiller.y + 0.3, hull.tiller.z - 2.7), m
	end
	-- the main mast with one plain sail, so that the breaking is seen on it too
	local at, off = hull.mast, hull.mast.x or 0
	local mast = plain(Vector3.new(1.4, at.top - at.foot, 1.4), dark, "Mast")
	mast.CFrame = CFrame.new(off, (at.foot + at.top) / 2, at.z)
	mast:SetAttribute("Falls", true)
	mast.Parent = m
	local stump = plain(Vector3.new(1.6, at.foot - hull.deck, 1.6), dark, "Stump")
	stump.CFrame = CFrame.new(off, (at.foot + hull.deck) / 2, at.z)
	stump.Parent = m
	local sail = plain(Vector3.new(hull.beam * 1.15, (at.top - at.foot) * 0.7, 0.3), Theme.Color.InkSoft, "SailMain")
	sail.CFrame = CFrame.new(off, at.top - (at.top - at.foot) * 0.4, at.z - 1.6)
	sail:SetAttribute("OpensFrom", 0)
	sail:SetAttribute("OpensTo", 1)
	sail:SetAttribute("Falls", true)
	sail.Parent = m
	return m
end

-- How far a mast has turned `age` seconds after the crack: it hangs, tips, then comes down in a rush.
local function flat(hullId: string): number
	local m = ShipConfig.hull(hullId).mast
	return math.max(CFG.MastFlat, math.pi / 2 + math.asin(math.clamp((m.foot - ShipConfig.lines(hullId).y) / ((m.top - m.foot) * CFG.MastDips), 0, 0.6)))
end

local function fallen(age: number, most: number): number
	return math.min(most, 0.05 * (math.exp(1.62 * math.max(age, 0)) - 1))
end

function ShipView.new(id: number, hullId: string): any
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local source = meshes and meshes:FindFirstChild(hullId)
	local model = source and (source :: Model):Clone() or standIn(hullId)
	model.Name = "Ship" .. id
	local parts, rel, sails, spars = {}, {}, {}, {}
	-- the mesh model is stored in ship space: a part's CFrame is its place on the ship
	local cloth = {}
	local hiding = {} -- cloth and masts that can stand between the captain and the bow
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			local mast = string.find(p.Name, "^Mast") ~= nil or string.find(p.Name, "^Bell") ~= nil or p:GetAttribute("Falls") == true
			if string.find(p.Name, "^Sail") then
				table.insert(hiding, { part = p, rel = p.CFrame, size = p.Size, most = CFG.ClearSail, now = 0, drawn = 0 })
			elseif string.find(p.Name, "^NearArm") then
				table.insert(hiding, { part = p, rel = p.CFrame, size = p.Size, most = CFG.ClearArm, now = 0, drawn = 0 })
			elseif mast then
				table.insert(hiding, { part = p, rel = p.CFrame, size = p.Size, most = CFG.ClearMast, now = 0, drawn = 0 })
			end
			if string.find(p.Name, "^Sail") or string.find(p.Name, "^Furled") or p.Name == "Pennant" then
				table.insert(cloth, p)
			end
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
	-- what turns on its own: oars and tiller; and the stays, which part when the mast goes
	local turning, stays, nets = {}, {}, {}
	local hull = ShipConfig.hull(hullId)
	local locks: { [any]: any }, splashes: { [any]: boolean } = {}, {}
	if hull.bank then
		-- one oar of each side is drawn; the others of the bank are the same one, further along
		local bank = hull.bank
		local first = bank.locks[bank.drawn]
		for i = 1, #parts do
			local p = parts[i]
			if string.find(p.Name, "^Oar") then
				local side = p.Name == "OarPort" and -1 or 1
				for n, lock in bank.locks do
					local oar = n == bank.drawn and p or p:Clone()
					if oar ~= p then
						oar.CFrame = p.CFrame + Vector3.new(side * (lock.x - first.x), 0, lock.z - first.z)
						oar.Parent = p.Parent
						table.insert(parts, oar)
						table.insert(rel, oar.CFrame)
					end
					locks[oar], splashes[oar] = lock, n % 3 == 1
				end
			end
		end
	end
	for i, p in parts do
		if string.find(p.Name, "^Oar") then
			table.insert(turning, { index = i, side = p.Name == "OarPort" and -1 or 1, lock = locks[p] or hull.oarlock, splash = not locks[p] or splashes[p] })
		elseif p.Name == "Tiller" then
			table.insert(turning, { index = i, side = 0 })
		elseif p.Name == "RopeNet" or p.Name == "RopeFloats" then
			table.insert(nets, i)
		elseif p.Name == "RopeStay" then
			table.insert(stays, p)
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
		id = id, hull = hullId, model = model, parts = parts, rel = rel, frames = table.create(#parts), sails = sails, sprayAt = 0, dips = {} :: { Vector3 },
		spars = spars, loose = loose, mast = nil :: any, bare = #parts, glass = {}, lit = false, dyed = {}, cloth = cloth, hiding = hiding, cleared = false, planked = 0, holed = 0, turning = turning, stays = stays, nets = nets, swing = { angle = 0, speed = 0, at = 0 }, distant = nil :: any, isFar = false,
	}, ShipView)
end

-- Dyed cloth or other bow wood: the pale picture in the wanted colour over the part's own.
local function dye(self: any, part: BasePart, color: string)
	if color == "own" then -- hide, not cloth: it keeps the picture it came with
		return
	end
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local pale = meshes and meshes:FindFirstChild("Pale")
	if pale then
		local coat = pale:Clone() :: SurfaceAppearance
		coat.Color = Color3.fromHex(color)
		coat.Parent = part
		table.insert(self.dyed, coat)
	else
		part.Color = Color3.fromHex(color)
	end
end

-- The parts her owner has had fitted: meshes of their own that travel with the hull, dyed sails, another lantern.
function ShipView.fit(self: any, ids: { string })
	local planked, holed = self.planked, self.holed
	self.planked, self.holed = 0, 0
	for i = #self.parts, self.bare + 1, -1 do
		self.parts[i]:Destroy()
		self.parts[i], self.rel[i], self.frames[i] = nil, nil, nil
	end
	for _, coat in self.dyed do
		coat:Destroy()
	end
	table.clear(self.dyed)
	table.clear(self.glass)
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local source = meshes and meshes:FindFirstChild(self.hull .. "Fits")
	local color, at = "Alarm", "stern"
	local wear = ShipConfig.Cloths[self.hull] or ShipConfig.Cloth
	for _, id in ids do
		for _, tail in { "", "Dark", "Light", "Edge" } do
			local mesh = source and source:FindFirstChild("Fit_" .. id .. tail) :: BasePart?
			if mesh then
				local p = mesh:Clone()
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
				table.insert(self.parts, p)
				table.insert(self.rel, p.CFrame)
				if tail == "Light" then
					table.insert(self.glass, p)
				end
				p.Parent = self.model
			end
		end
		local look = ShipConfig.Looks[id]
		if look then
			if look.light then
				color, at = look.light, "prow"
			end
			wear = look.sails or wear
			for i = 1, self.bare do
				if look.bows and self.parts[i].Name == "RibBow" then
					dye(self, self.parts[i], look.bows)
				end
			end
		end
	end
	for _, p in self.cloth do
		dye(self, p, p.Name == "Pennant" and ShipConfig.Cloth or wear)
	end
	self.wear = wear
	if self.distant then
		self.distant.model:Destroy()
		self.distant = nil
	end
	local hull = self.model:FindFirstChild("Lamp", true) or self.parts[1]
	if self.lamp then
		self.lamp.Parent:Destroy()
		self.lamp = nil
	end
	if hull then
		local spot = ShipConfig.Lamps[self.hull][at]
		local holder = Instance.new("Attachment")
		holder.Name = "Lantern"
		holder.Position = self.rel[table.find(self.parts, hull) or 1]:PointToObjectSpace(Vector3.new(spot.x, spot.y, spot.z))
		local light = Instance.new("PointLight")
		light.Shadows, light.Range, light.Color = false, CFG.LampRange, color == "Alarm" and Color3.fromHex(ShipConfig.LampCast) or Theme.Color[color]
		light.Parent, holder.Parent = holder, hull
		self.lamp = light
		if hull.Name == "Lamp" then
			table.insert(self.glass, hull)
		end
	end
	ShipView.planks(self, planked, holed)
	ShipView.lantern(self, self.lit)
end

local NEW, NAIL = Color3.fromHex(ShipConfig.NewWood), Color3.fromHex(ShipConfig.Nails)
local function sideBoard(self: any, size: Vector3, color: Color3, at: CFrame)
	local p = plain(size, color, "SideBoard")
	p.Material = Enum.Material.Wood
	table.insert(self.parts, p)
	table.insert(self.rel, at)
	p.Parent = self.model
end

-- Her sides, at the places in ShipConfig.Planks: first the new planks from repairs at sea (three thick boards each, nailed on crooked), then holes where
-- three boards are stove in. They ride with her other parts.
function ShipView.planks(self: any, planks: number, holes: number)
	local spots = ShipConfig.Planks[self.hull] or {}
	planks = math.min(planks, #spots)
	holes = math.min(holes, #spots - planks)
	if planks == self.planked and holes == self.holed then
		return
	end
	for i = #self.parts, self.bare + 1, -1 do
		if self.parts[i].Name == "SideBoard" then
			self.parts[i]:Destroy()
			table.remove(self.parts, i)
			table.remove(self.rel, i)
			self.frames[#self.parts + 1] = nil
		end
	end
	self.planked, self.holed = planks, holes
	local size = ShipConfig.BoardSize[self.hull] or 1
	for i = 1, planks + holes do
		local s, new = spots[i], i <= planks
		local at, side = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.turn, 0), math.sign(s.x)
		for row, b in ShipConfig.Boards[i % 2 + 1] do
			if new then
				local board = at * CFrame.new(side * (0.1 + b[5]) * size, b[1] * size, b[2] * size) * CFrame.Angles(math.rad(b[4]), 0, 0)
				sideBoard(self, Vector3.new(0.62, 1.15, b[3]) * size, NEW, board)
				if quality > 0 then -- an iron nail head near each end
					sideBoard(self, Vector3.new(0.74, 0.26, 0.26) * size, NAIL, board * CFrame.new(0, 0.2 * size, (b[3] / 2 - 0.55) * size))
					sideBoard(self, Vector3.new(0.74, 0.26, 0.26) * size, NAIL, board * CFrame.new(0, -0.15 * size, (0.6 - b[3] / 2) * size))
				end
			else
				sideBoard(self, Vector3.new(0.2, 1.05, 2.2 + (row + i) % 2 * 1.9) * size, Theme.Color.Bg, at * CFrame.new(0, b[1] * size, b[2] * size))
			end
		end
	end
end

function ShipView.lantern(self: any, lit: boolean)
	self.lit = lit
	if self.lamp then
		self.lamp.Enabled = lit and quality > 0
		self.lamp.Brightness = CFG.Lamp[quality]
	end
	for _, p in self.glass do
		p.Material = lit and Enum.Material.Neon or Enum.Material.SmoothPlastic
	end
	if self.distant and self.distant.FarLamp then
		self.distant.FarLamp.Material = lit and Enum.Material.Neon or Enum.Material.SmoothPlastic
	end
end

local function showSpars(self: any, shown: boolean)
	for _, p in self.stays do
		p.Transparency = shown and 0 or 1
	end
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
		for _, p in self.stays do
			p.Transparency = 1
		end
	end
end

function ShipView.mastUp(self: any)
	if self.mast then
		self.mast = nil
		showSpars(self, true)
	end
end

-- What stands between the eye at the wheel and the bow or the horizon ahead turns see-through, for this player only. eye: in ship space, nil when nobody here steers or looks ahead.
function ShipView.clear(self: any, eye: Vector3?, dt: number)
	if not eye and not self.cleared then
		return
	end
	local hull = ShipConfig.hull(self.hull)
	local bow = -hull.length / 2
	self.cleared = eye ~= nil
	for _, h in self.hiding do
		local goal = 0
		if eye then
			local at: Vector3 = h.rel.Position
			local k = math.clamp((eye.Z - at.Z) / math.max(eye.Z - bow, 1), 0, 1)
			local low = eye.Y + (hull.deck - eye.Y) * k -- the line of sight down to the bow
			if at.Z < eye.Z and at.Y - h.size.Y / 2 < eye.Y + CFG.ClearRoom and at.Y + h.size.Y / 2 > low then
				goal = h.most
			end
		end
		h.now += (goal - h.now) * (1 - math.exp(-dt * CFG.ClearEase))
		if math.abs(h.now - goal) < CFG.ClearStep then
			h.now = goal
		end
		if math.abs(h.now - h.drawn) >= CFG.ClearStep or (h.now == goal and h.drawn ~= goal) then
			h.drawn = h.now
			h.part.LocalTransparencyModifier = h.now
		end
		self.cleared = self.cleared or h.drawn > 0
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
	local off = at.x or 0
	if not m then
		if not self.creakAt then
			return nil
		end
		local grow = math.clamp((now - self.creakAt) / ShipConfig.Combat.MastCreak, 0, 1)
		local sway = 0.045 * grow * math.sin((now - self.creakAt) * 9)
		return cf * CFrame.new(off, at.foot, at.z) * CFrame.Angles(0, 0, sway) * CFrame.new(-off, -at.foot, -at.z)
	end
	local most = flat(self.hull)
	local turn = fallen(now - m.at, most)
	if turn >= most then
		turn += 0.03 * math.sin(now * 1.3) -- the water lifts its top
	end
	local down = CFrame.new(off, at.foot, at.z) * CFrame.Angles(0, 0, -m.side * turn)
	if not m.landed and turn >= most then
		m.landed = true
		for _, k in { 0.45, 0.72, 1 } do
			ShipView.burst("splash", cf * down * Vector3.new(0, (at.top - at.foot) * k, 0))
		end
	elseif not m.cracked and now - m.at < 1 then
		m.cracked = true
		ShipView.burst("wood", cf * Vector3.new(off, at.foot, at.z))
	end
	if m.cutAt then
		local since = now - m.cutAt
		if since > CFG.MastGone and not m.gone then
			m.gone = true
			showSpars(self, false)
		end
		down = CFrame.new(m.side * since * 1.5, -CFG.MastDrop * since * since, since * since * 3) * down
	end
	return cf * down * CFrame.new(-off, -at.foot, -at.z)
end

function ShipView.cframe(p: any): CFrame
	return CFrame.new(p.x, p.y, p.z) * CFrame.fromEulerAnglesYXZ(p.pitch, p.yaw, p.roll)
end

-- Far off she is a few plain meshes (<hull>Far: FarHull, FarWood, FarMast, FarSail, FarLamp). True while they stand in for her.
local function fromAfar(self: any, cf: CFrame, sim: any, distance: number): boolean
	local far = distance > CFG.Far[quality] * (self.isFar and CFG.FarBack or 1)
	if far and not self.distant then
		local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
		local source = meshes and meshes:FindFirstChild(self.hull .. "Far")
		if not source then
			return false
		end
		local d: any = { model = source:Clone(), parts = {}, rel = {}, frames = {} }
		for _, p in d.model:GetChildren() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				d[p.Name] = p
				table.insert(d.parts, p)
				table.insert(d.rel, p.CFrame)
			end
		end
		self.distant = d
		if d.FarSail then
			dye(self, d.FarSail, self.wear or ShipConfig.Cloth)
		end
		ShipView.lantern(self, self.lit)
	end
	if far ~= self.isFar then
		self.isFar = far
		self.model.Parent = if far then nil else folder
		self.distant.model.Parent = if far then folder else nil
	end
	if far then
		local d = self.distant
		for i, r in d.rel do
			d.frames[i] = cf * r
		end
		workspace:BulkMoveTo(d.parts, d.frames, Enum.BulkMoveMode.FireCFrameChanged)
		if d.FarMast then
			d.FarMast.Transparency = self.mast and 1 or 0
		end
		if d.FarSail then
			d.FarSail.Transparency = (self.mast or sim.sail < 0.5) and 1 or 0
		end
	end
	return far
end

-- Ropes, rails and lamps throw a shadow only where somebody could see it; hull, decks, masts and sails always do.
local function shade(self: any, distance: number)
	local off = distance > (self.unshaded and CFG.ShadeBack or CFG.Shade)
	if off == (self.unshaded ~= nil) then
		return
	elseif not off then
		for _, p in self.unshaded do
			p.CastShadow = true
		end
		self.unshaded = nil
		return
	end
	self.unshaded = {}
	for _, p in self.parts do
		local s = p.Size
		local middle = s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) - math.min(s.X, s.Y, s.Z)
		if p.CastShadow and (string.find(p.Name, "^Rope") or middle < CFG.Slight) then
			p.CastShadow = false
			table.insert(self.unshaded, p)
		end
	end
end

-- A net under its boom hangs plumb, but late: she rolls first, the wet net follows and swings through.
local function swingNet(self: any, cf: CFrame, now: number)
	local boom = ShipConfig.hull(self.hull).net
	if not boom or #self.nets == 0 then
		return
	end
	local a, b, n = boom[1], boom[2], self.swing
	local dt = math.clamp(now - n.at, 0, 0.1)
	n.at = now
	local axis = Vector3.new(b.x - a.x, b.y - a.y, b.z - a.z).Unit
	local plumb = cf:VectorToObjectSpace(Vector3.new(0, -1, 0))
	n.speed += ((axis.Z * plumb.X - axis.X * plumb.Z - n.angle) * CFG.NetPull - n.speed * CFG.NetDrag) * dt
	n.angle = math.clamp(n.angle + n.speed * dt, -CFG.NetMost, CFG.NetMost)
	local at = CFrame.new(a.x, a.y, a.z)
	local turn = at * CFrame.fromAxisAngle(axis, n.angle) * at:Inverse()
	for _, i in self.nets do
		self.frames[i] = cf * turn * self.rel[i]
	end
end

-- Every part of a ship moves in one BulkMoveTo call; sails also change size.
function ShipView.pose(self: any, pose: any, sim: any, now: number, distance: number?): CFrame
	local cf = ShipView.cframe(pose)
	if fromAfar(self, cf, sim, distance or 0) then
		return cf
	end
	shade(self, distance or 0)
	local frames = self.frames
	for i, r in self.rel do
		frames[i] = cf * r
	end
	for _, k in self.turning do
		local hull = ShipConfig.hull(self.hull)
		if k.side == 0 then
			local at = CFrame.new(hull.tiller.x, hull.tiller.y, hull.tiller.z)
			frames[k.index] = cf * at * CFrame.Angles(0, ShipDeck.TillerTurn * sim.rudder, 0) * at:Inverse() * self.rel[k.index]
		else
			local set = hull.bank or ShipConfig.Oars
			local pull = hull.bank and ShipDeck.bankPull(sim.sail) or sim.sail
			local sweep, dip = ShipDeck.stroke(now, pull, sim.rudder, k.side, set)
			local beat = now / ShipConfig.Oars.Round + 0.97 -- the splash goes up as the blade is in
			local stroke = math.floor(beat)
			if stroke ~= k.beat then
				k.beat = stroke
				if k.splash and beat - stroke < 0.2 and ShipDeck.stroke((stroke - 0.88) * ShipConfig.Oars.Round, pull, sim.rudder, k.side, set) > 0.1 then
					local far = k.lock.x + set.Blade
					local blade = cf * Vector3.new(k.side * far, 0.3, k.lock.z - math.sin(sweep) * set.Blade)
					if self.sheets then
						table.insert(self.dips, blade) -- ShipSpray throws its drops
					else
						ShipView.burst("blade", blade)
					end
				end
			end
			local at = CFrame.new(k.side * k.lock.x, k.lock.y, k.lock.z)
			frames[k.index] = cf * at * CFrame.Angles(0, k.side * sweep, 0) * CFrame.Angles(0, 0, -k.side * (dip - (hull.bank and set.Rest or 0))) * at:Inverse() * self.rel[k.index]
		end
	end
	swingNet(self, cf, now)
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
			k = s.torn and 0 or self.mast.gone and 0 or math.max(k * 0.8, 0.3)
		end
		local base = s.falls and broken or cf
		local shown = k > 0.03
		s.part.Transparency = shown and 0 or 1
		if shown then
			local breath = 1 + CFG.SailSwing * math.sin(now * 2.3 + s.rel.Z)
			-- a new size is dear for the engine (it rebuilds the part): only when the eye could see the difference
			if math.abs(k - (s.setAt or -1)) > CFG.SailStep or math.abs(breath - (s.breathAt or 0)) > CFG.BreathStep or (k == 1 and s.setAt ~= 1) then
				s.setAt, s.breathAt = k, breath
				s.part.Size = Vector3.new(s.size.X * (0.97 + 0.03 * k), s.size.Y * k, s.size.Z * k * breath)
			end
			-- it hangs from its yard: the top edge stays, the foot rises
			s.part.CFrame = base * s.rel * CFrame.new(0, s.size.Y * (1 - k) / 2, 0)
		end
		if s.furled then
			s.furled.Transparency = (k < 0.35 and not s.torn and not over) and 0 or 1
		end
	end
	if (sim.slam > 0.3 or sim.dig > CFG.DigSpray and sim.u > 8) and now > self.sprayAt and not self.sheets then -- sheets: ShipSpray draws her water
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
	if self.distant then
		self.distant.model:Destroy()
	end
end

function ShipView.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
end

function ShipView.volley(shots: { any })
	local cam = workspace.CurrentCamera
	for _, shot in shots do
		if cam and (cam.CFrame.Position - Vector3.new(shot.x, shot.y, shot.z)).Magnitude < CFG.BoltRange then
			local w = ShipConfig.weapon(shot.weapon)
			if w.kind == "drop" then
				local m = caskPool:take() :: Model
				local flame = m:FindFirstChildWhichIsA("ParticleEmitter", true) :: ParticleEmitter
				flame.Rate = CFG.CaskFlame[quality]
				table.insert(flying, { shot = shot, cask = m })
				continue
			end
			local part = boltPool:take() :: BasePart
			local oil = w.burn ~= nil
			part.Color = oil and Theme.Color.Alarm or Theme.Color.Ink
			local trail = part:FindFirstChildOfClass("Trail") :: Trail
			trail.Color = ColorSequence.new(part.Color)
			trail:Clear()
			table.insert(flying, { shot = shot, part = part })
		end
	end
end

local function land(i: number)
	local f = flying[i]
	if f.cask then
		caskPool:give(f.cask)
	elseif f.part then
		boltPool:give(f.part)
	end
	table.remove(flying, i)
end

-- A bolt the server says has struck: it stops being drawn.
function ShipView.stopBolt(born: number)
	for i, f in flying do
		if math.abs(f.shot.born - born) < 1e-3 then
			land(i)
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
					if f.cask then
						ShipView.burst("wood", at)
						ShipView.burst("oil", at)
					end
				end
				land(i)
			else
				local k = now - s.born
				local m: any = f.cask or f.part
				if f.cask then
					-- it lies along the rail and rolls away from it
					f.cask:PivotTo(CFrame.lookAlong(at, Vector3.new(s.vx, 0, s.vz + 1e-3)) * CFrame.Angles(-CFG.CaskTurn * k, 0, 0.25 * k))
				elseif f.part then
					f.part.CFrame = CFrame.lookAlong(at, Vector3.new(s.vx, s.vy - s.g * k, s.vz))
				end
				if not m.Parent then
					m.Parent = folder
				end
			end
		end
	end
end

-- The wrecks that circle in a great whirlpool: broken hulls, half under, turning slowly. One part list per wreck, reused.
local wrecks: { Model } = {}
local WRECKED = { "Coaster", "BellTender" } -- small enough for the race to carry
local function brokenHull(i: number): Model
	local m = Instance.new("Model")
	m.Name = "Wreck"
	local dark = Color3.fromHex(ShipConfig.NewWood):Lerp(Theme.Color.Surface, 0.7)
	local function beam(size: Vector3, at: CFrame)
		local p = plain(size, dark, "Timber")
		p.Material, p.CFrame, p.Parent = Enum.Material.WoodPlanks, at, m
	end
	local keel = Instance.new("Part")
	keel.Name, keel.Transparency, keel.Anchored, keel.CanCollide, keel.CanQuery, keel.CanTouch, keel.Size, keel.CFrame, keel.Parent = "Middle", 1, true, false, false, false, Vector3.one, CFrame.identity, m
	m.PrimaryPart = keel
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local source = meshes and meshes:FindFirstChild(WRECKED[i % #WRECKED + 1] .. "Wreck")
	if source then -- one half of a real one: bow or stern in turn
		for _, p in source:GetChildren() do
			if p:IsA("BasePart") and string.find(p.Name, i % 2 == 0 and "Fore$" or "Aft$") then
				local q = p:Clone()
				q.Anchored, q.CanCollide, q.CanTouch, q.CanQuery = true, false, false, false
				q.CFrame, q.Parent = p.CFrame * CFrame.new(0, -3, 0), m
			end
		end
		return m
	end
	beam(Vector3.new(1.4, 1.6, 26), CFrame.new(0, -2, 0))
	for k = 1, 5 + i % 3 do -- ribs, the far ones broken short
		for side = -1, 1, 2 do
			local long = 9 - (k * 7 + i * 3 + side) % 5
			beam(Vector3.new(0.9, long, 1.1), CFrame.new(side * 4.4, long * 0.38 - 2, k * 3.6 - 12) * CFrame.Angles(0, 0, -side * 0.45))
		end
	end
	beam(Vector3.new(0.5, 5.5, 15), CFrame.new(-5, 0.6, -3) * CFrame.Angles(0, 0, 0.45))
	beam(Vector3.new(1.1, 1.1, 24), CFrame.new(3, 2.6, 4) * CFrame.Angles(0.35, 0.5, 0))
	return m
end
function ShipView.wrecks(w: any, now: number)
	local cam = workspace.CurrentCamera
	local n = w and ShipConfig.Whirl.Wrecks.Count or 0
	for i = 1, math.max(n, #wrecks) do
		local x, z, k, no = 0, 0, 0, 0
		if i <= n then
			x, z, k, no = ShipWhirl.wreck(w, i, now)
		end
		local seenAt = i <= n and cam and (Vector2.new(cam.CFrame.Position.X, cam.CFrame.Position.Z) - Vector2.new(x, z)).Magnitude < CFG.BoltRange
		local m = wrecks[i]
		if seenAt then
			if not m then
				m = brokenHull(i)
				wrecks[i] = m
			end
			local sink = 20 * (math.clamp(1 - k * 30, 0, 1) + math.clamp(k * 30 - 29, 0, 1)) -- comes up out of the race, goes down at the brim
			local y = Sea.height(x, z, now)
			local gx, gz = Sea.height(x + 9, z, now) - y, Sea.height(x, z + 9, now) - y
			m:PivotTo(CFrame.new(x, y - sink, z) * CFrame.Angles(gz / 9, 0, -gx / 9) * CFrame.Angles(0, now * 0.11 + no, 0) * CFrame.Angles(0.12, 0, 0.3 * math.sin(no)))
			if not m.Parent then
				m.Parent = folder
			end
		elseif m and m.Parent then
			m.Parent = nil
		end
	end
end

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local LOOK: { [string]: { color: string, picture: string?, size: number, speed: number, life: number } } = {
	splash = { color = "Ink", picture = SMOKE, size = 5, speed = 46, life = 1.5 },
	spray = { color = "Ink", picture = SMOKE, size = 7, speed = 34, life = 1.7 },
	blade = { color = "Ink", picture = SMOKE, size = 2.6, speed = 14, life = 0.8 },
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
-- Public: ShipClient.start(), .stop(), .Wakes (array of { x, z, yaw, speed, length, beam, slam, dig, leanX, leanZ } for the sea), .aboard() -> ship id?, .atHelm() -> boolean; for ShipStation: .ship(), .byId(id), .send(what, ...), .readyAt(battery), .takeHelm(), .lookDelta(), .reading(), .book(), .stage(ship), .hold(x?, y, z, yaw).

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipPredict = require(Ships:WaitForChild("ShipPredict")) :: any
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipCamera = require(Ships:WaitForChild("ShipCamera")) :: any
local ShipFire = require(Ships:WaitForChild("ShipFire")) :: any
local ShipSpray = require(Ships:WaitForChild("ShipSpray")) :: any
local ShipLine = require(Ships:WaitForChild("ShipLine")) :: any
local ShipCrew = require(Ships:WaitForChild("ShipCrew")) :: any
local ShipHands = require(Ships:WaitForChild("ShipHands")) :: any
local ShipStation = require(Ships:WaitForChild("ShipStation")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
local SeaConfig = require(ReplicatedStorage:WaitForChild("SeaConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local player = Players.LocalPlayer
local Net = ShipConfig.Net
local K = Enum.KeyCode

local CFG = {
	Mouse = 0.0032, Pad = 2.4, -- radians per pixel, radians per second
	RiderHz = 15,
	Rail = 4.5, -- studs above her deck at which feet clear the rail
	Climb = 11, -- studs a second over the rail to the plank and back
	Bind = "ElysiumShipHelm",
	Ahead = 0.5, -- cosine of how far aside one may look and still have the sails see-through
	FarStep = 900, -- studs beyond which a ship is drawn at a third of the frames
	CrewSees = 200, -- studs within which her hands watch for a sea coming aboard
}

local ShipClient = {}
local Wakes: { any } = {}
ShipClient.Wakes = Wakes
ShipClient.company = nil :: any -- CompanyClient, set by ShipBoot
ShipClient.signing = nil :: any -- MusterClient.signing and .changed, set by ShipBoot
ShipClient.changed = nil :: any

local sea = ShipWhirl.over({ height = Sea.height, ground = Sea.bed, current = Sea.current, keep = Sea.keep }, Sea.whirl)
local windNow = { x = 0, z = -1, strength = 1 }
local ships: { [number]: any } = {}
local pin: { x: number, y: number, z: number, yaw: number, over: boolean?, release: boolean? }? = nil -- where my work holds me, in ship space (feet)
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
			ShipFire.seat(ship.id, mast.x or 0, mast.foot, mast.z) -- if she burns, it is seen to burn at the mast
			if ship.id == mine then
				UI.toast("Ship", "The main mast is giving way", "Stand clear.", "warn", 2)
			end
		end
	end
	if ship.lit ~= bit32.btest(flags, 64) then
		ship.lit = bit32.btest(flags, 64)
		ship.view:lantern(ship.lit)
	end
	ship.mending = bit32.btest(flags, 128)
	ship.flags = flags
	ship.burning, ship.crippled = bit32.btest(flags, 1), bit32.btest(flags, 8)
end

-- what her sides show: the new planks (from bit 8 of the flags) and a hole for every sixth or so of her hull that is gone
local function sides(ship: any)
	ship.view:planks(bit32.extract(ship.flags, 8, 3), math.max(0, math.ceil((0.9 - ship.health / ship.maxHealth) / 0.15)))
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
		wake = { x = 0, z = 0, yaw = 0, speed = 0, length = ShipConfig.hull(d.hull).length, beam = ShipConfig.hull(d.hull).beam, slam = 0, dig = 0, leanX = 0, leanZ = 0 },
	}
	view:fit(d.fit or {})
	setFlags(ships[d.id], d.flags or 0, d.state[1], true)
	sides(ships[d.id])
end

local function drop(id: number)
	local ship = ships[id]
	if not ship then
		return
	end
	ship.crew:destroy()
	ShipFire.drop(id)
	ShipLine.drop(id)
	ShipSpray.drop(ship)
	ship.view:destroy()
	ships[id] = nil
	if mine == id then
		ShipClient.leaveHelm()
		mine = nil
	end
end

local function onState(id: number, packed: { number }, lag: number, health: number, sails: number, openUntil: number, mSails: number, mSpeed: number, mTurn: number, mDrag: number, mList: number, mAccel: number, mSlope: number, mLoad: number, sail: number, rudder: number, brace: boolean, flags: number)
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
	sides(ship)
	if sails ~= ship.sails then
		ship.sails = sails
		ship.view:tear(sails)
	end
	if not (helm and mine == id) then
		-- somebody else steers: the same inputs give the same ship here
		p:steer(sail, rudder, brace)
	end
	p:server(packed, { sails = mSails, speed = mSpeed, turn = mTurn, drag = mDrag, list = mList, accel = mAccel, slope = mSlope, load = mLoad }, helm and mine == id and lag or 0)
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

-- DeckStand comes with the movement installer; without it nobody slides. It is asked for in a thread of its own, so a frame never waits.
local standing: any = nil
local function deckStand(): any
	if standing == nil then
		local m = ReplicatedStorage:FindFirstChild("DeckStand")
		if m then
			standing = false
			task.spawn(function()
				local ok, got = pcall(require :: any, m)
				standing = ok and got.slip and got or false
			end)
		end
	end
	return standing or nil
end

local before = {} -- the pose my ship had in the last frame
local function carry(now: number, dt: number)
	local r = root()
	if not r then
		mine = nil
		return
	end
	local at = r.Position
	local ship = mine and ships[mine]
	local swims = (r.Parent :: Instance):GetAttribute("SeaSwim") == true
	if swims then -- overboard, or still on the way up the side: the deck has let go
		pin = nil
		if mine then
			mine = nil
			ShipClient.leaveHelm()
			remotes.Rider:FireServer(nil)
		end
		return
	end
	if ship then
		local pose = ship.predict.pose
		local _, ry = r.CFrame:ToOrientation()
		local x, y, z, yaw = ShipDeck.carry(before, pose, at.X, at.Y, at.Z, ry)
		r.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
		local px, py, pz = ShipSim.toShip(pose, x, y, z)
		if pin then -- at work over the side: the plank holds me, my feet have no say
			local dx, dy, dz = pin.x - px, pin.y + 3 - py, pin.z - pz
			if pin.over and math.abs(dx) > 1.5 then -- over the rail, not through it
				dy = ShipConfig.hull(ship.hull).deck + CFG.Rail + 3 - py
				if dy > 0.5 and math.abs(px) > ShipConfig.hull(ship.hull).beam / 2 - 1.5 then
					dx, dz = 0, 0
				end
			end
			local far = math.sqrt(dx * dx + dy * dy + dz * dz)
			local step = math.min(1, CFG.Climb * dt / math.max(far, 0.01))
			px, py, pz = px + dx * step, py + dy * step, pz + dz * step
			x, y, z = ShipSim.toWorld(pose, px, py, pz)
			yaw = pose.yaw + pin.yaw
			r.CFrame, r.AssemblyLinearVelocity = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0), Vector3.zero
			if pin.release and math.abs(pin.x - px) + math.abs(pin.y + 3 - py) + math.abs(pin.z - pz) < 0.6 then
				pin = nil
			end
		end
		local stand = not pin and deckStand()
		if stand then -- too steep to stand: I slide to the rail (the movement thread's rule)
			local dx, dz = stand.slip(r.Parent :: Model, not helm and ShipStation.post() == nil, ShipDeck.floors(ship.hull), dt)
			if dx ~= 0 or dz ~= 0 then
				px, pz = px + dx, pz + dz
				r.CFrame = CFrame.new(ShipSim.toWorld(pose, px, py, pz)) * r.CFrame.Rotation
			end
		end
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
	local side = math.abs(y) < math.rad(32) and "fore" or math.abs(y) > math.rad(128) and "aft" or y > 0 and "port" or "starboard"
	local ship = mine and ships[mine]
	local all = ship and ShipConfig.hull(ship.hull).batteries or {}
	if all[side] then
		return side
	end
	-- a small hull has one rail bow forward instead of broadsides
	return all.swivel and not all.port and math.abs(y) <= math.rad(ShipConfig.weapon(all.swivel.weapon).arc) and "swivel" or nil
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
local function reading(): boolean
	return ShipClient.company ~= nil and ShipClient.company.isOpen()
end
ShipClient.reading = reading
function ShipClient.book()
	if not ShipClient.company then
		return
	elseif reading() then
		ShipClient.company.close()
	else
		ShipClient.company.open("ship")
	end
end

-- How far the view was turned since the last frame: the mouse, or a finger on the free part of the screen.
local swipe = Vector2.zero
function ShipClient.lookDelta(): Vector2
	local d = UserInputService:GetMouseDelta() + swipe
	swipe = Vector2.zero
	return d
end
local function action(name: string, state: Enum.UserInputState, input: InputObject?): Enum.ContextActionResult
	if not helm then
		return PASS
	end
	-- with the ship's book open the keys still steer, but the mouse and the gamepad belong to the book
	if reading() and input and input.UserInputType ~= Enum.UserInputType.Keyboard then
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
		want.sail = math.min(ShipConfig.MostSail, want.sail + 1)
	elseif down and name == "ShipSailDown" then
		want.sail = math.max(0, want.sail - 1)
	elseif down and name == "ShipFire" then
		fire(nil)
	elseif down and name == "ShipOil" then
		fire("OilBolt")
	elseif down and name == "ShipLeave" then
		ShipClient.leaveHelm()
	elseif down and name == "ShipMend" then
		ShipClient.company.act("mend")
	elseif down and name == "ShipLamp" then
		ShipClient.company.act("lamp", {})
	elseif down and name == "ShipBook" then
		ShipClient.book()
	elseif down and name == "ShipLash" then
		local id = nearestCrippled()
		if id then
			remotes.Ask:FireServer("lash", id)
		end
	end
	return SINK
end

-- the last three need a company (CompanyClient); the first two of them are in its book too, so touch has only the book
local ACTIONS: { { any } } = {
	{ "ShipSailUp", "Sail +", K.W, K.DPadUp }, { "ShipSailDown", "Sail -", K.S, K.DPadDown },
	{ "ShipLeft", "Port", K.A }, { "ShipRight", "Starb.", K.D },
	{ "ShipBrace", "Brace", K.F, K.ButtonL1 }, { "ShipLeave", "Leave", K.X, K.ButtonB },
	{ "ShipFire", "Fire", Enum.UserInputType.MouseButton1, K.ButtonR2 }, { "ShipAim", "Aim", Enum.UserInputType.MouseButton2, K.ButtonL2 },
	{ "ShipOil", "Oil", K.R, K.ButtonR1 }, { "ShipLash", "Board", K.E, K.ButtonX },
	{ "ShipBook", "Crew", K.C, K.ButtonY }, { "ShipMend", "", K.T, K.DPadLeft }, { "ShipLamp", "", K.L, K.DPadRight },
}
local PRIORITY = 3000 -- over walking and fighting: at the wheel these keys belong to the ship

local PLATE = { Whirl = 2, WhirlTouch = 1.3, Beside = 210, Up = -90, Arrow = 72, Turn = 6 } -- in a whirlpool: how much larger the plate is, points beside the middle of the screen and above its foot, the arrow and how quickly it turns (1/s)

local function buildPlate(name: string, k: number, props: any): any
	local at = UI.isTouch() and UDim2.new(0, 16, 0, 64) or props.Position
	local plate = UI.panel({ Name = name, Size = UDim2.fromOffset(props.Width, 80 * k), Position = props.whirl and at or props.Position, AnchorPoint = props.whirl and UI.isTouch() and Vector2.zero or props.AnchorPoint, Parent = props.Parent }, { plate = true })
	UI.padding(plate, 10 * k, 14 * k)
	local left = props.whirl and (PLATE.Arrow + 14) or 0
	local function line(kind: string, x: number, wide: number, y: number, more: any?): any
		local label = UI.text(kind, "", { Size = UDim2.new(wide, -left * wide, 0, 18 * k), Position = UDim2.new(x, left * (1 - x), 0, y * k), Parent = plate })
		label.TextSize *= k
		for key, value in more or {} do
			label[key] = value
		end
		return label
	end
	return {
		frame = plate, title = line("HudValue", 0, 1, 0),
		bar = UI.bar(UI.Color.Ink, 6 * k, { Size = UDim2.new(1, -left, 0, 6 * k), Position = UDim2.fromOffset(left, 24 * k), Parent = plate }),
		note = line("HudLabel", 0, 0.6, 38), blow = line("HudLabel", 0.6, 0.4, 38, { TextXAlignment = Enum.TextXAlignment.Right }),
	}
end

-- an arrow of three strokes; it turns as one
local function buildArrow(parent: Instance): any
	local arrow = UI.new("Frame", { Name = "WayOut", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(PLATE.Arrow, PLATE.Arrow), Parent = parent })
	for _, stroke in { { 0, 0, 60, 0 }, { -11, -18, 32, 40 }, { 11, -18, 32, -40 } } do
		UI.new("Frame", { BorderSizePixel = 0, BackgroundColor3 = UI.Color.Alarm, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, stroke[1], 0.5, stroke[2]), Size = UDim2.fromOffset(6, stroke[3]), Rotation = stroke[4], Parent = arrow })
	end
	return arrow
end

local function buildHud()
	local screen, gui = UI.screen("ShipHud", 6)
	local k = UI.isTouch() and PLATE.WhirlTouch or PLATE.Whirl
	local calm = buildPlate("Ship", 1, { Width = 348, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Parent = screen })
	local race = buildPlate("Whirlpool", k, { whirl = true, Width = 300 * k, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -PLATE.Beside, 1, PLATE.Up), Parent = screen })
	race.arrow, race.turned, race.frame.Visible = buildArrow(race.frame), 0, false
	hud = { gui = gui, calm = calm, race = race, shown = "" }
	gui.Enabled = false
end

-- texts change on events, not every frame: only when what they say changes
local function drawHud(now: number, dt: number)
	local ship = mine and ships[mine]
	hud.gui.Enabled = helm
	if not helm or not ship then
		return
	end
	local b = battery()
	local left = b and math.max(0, (ready[b] or 0) - now) or 0
	local set = ShipConfig.stageName(ship.hull, want.sail)
	local every = want.sail == ShipConfig.MostSail
	if every and ship.predict.sim.sail < ShipConfig.MostSail - 1 + 0.05 then
		set = ShipConfig.stageName(ship.hull, ShipConfig.MostSail - 1) -- she only carries it out of a fight, with enough hands
	end
	local state = not next(ShipConfig.hull(ship.hull).batteries) and "No bows aboard" or not b and (ShipConfig.hull(ship.hull).batteries.port and "Look to a side or astern to aim" or "Look ahead or astern to aim") or left > 0 and string.format("Loading %.0f", math.ceil(left)) or "Ready"
	local p, w = ship.predict.pose, wind()
	local along = -(w.x * math.sin(p.yaw) + w.z * math.cos(p.yaw)) -- 1: it blows where she goes
	local blow = ShipConfig.hull(ship.hull).rowed and "Two oars" or along > 0.6 and "Wind behind" or along > -0.35 and "Wind on the beam" or "Into the wind"
	local r, foam, sx, sz = nil, 0, 0, 0
	if sea.whirl then
		r, foam, sx, sz = sea.whirl(p.x, p.z, now)
	end
	local plate, tone, lost = hud.calm, UI.Color.InkSoft, false
	if r then
		-- in a whirlpool the captain needs three things: is she winning, what lies under her, and which way is out
		plate = hud.race
		local w0 = hud.whirl
		if not w0 or now - w0.at > 3 then
			w0 = { at = now, r = r, gain = 0 }
			hud.whirl = w0
		elseif now - w0.at > 0.5 then
			w0.gain += ((r - w0.r) / (now - w0.at) - w0.gain) * 0.4
			w0.at, w0.r = now, r
		end
		if left <= 0 and not aiming then
			state = w0.gain > 1.5 and "Winning clear" or w0.gain > -1.5 and "Holding her own" or "Losing ground"
		end
		lost = w0.gain <= -1.5
		blow = foam > 0.5 and "White water" or "Dark water"
		if lost then
			local turn = -math.deg(ShipWhirl.near(ShipWhirl.course(sx, sz, foam), cam.yaw + look.yaw)) -- up: straight ahead in the picture
			hud.race.turned += ((turn - hud.race.turned + 180) % 360 - 180) * (1 - math.exp(-PLATE.Turn * dt))
			hud.race.arrow.Rotation = math.round(hud.race.turned)
		end
	end
	if state == "Losing ground" then
		tone = UI.Color.Alarm
	end
	local key = set .. state .. blow .. math.round(ship.health) .. (r and "w" or "") .. (lost and "l" or "")
	if key == hud.shown then
		return
	end
	hud.shown = key
	hud.calm.frame.Visible, hud.race.frame.Visible, hud.race.arrow.Visible = not r, r ~= nil, lost
	plate.title.Text = ShipConfig.hull(ship.hull).name .. "  ·  " .. set
	plate.note.Text, plate.note.TextColor3 = state, tone
	plate.blow.Text = blow
	plate.bar.set(ship.health / ship.maxHealth)
end

local cameraWas: Enum.CameraType? = nil
local seen: any = { look = look, sea = nil }
local foeAt = { x = 0, z = 0 }
local sightFrom: Vector3? = nil -- the captain's eye in ship space while looking ahead
local function camera(now: number, dt: number)
	sightFrom = nil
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
	seen.whirl = Sea.whirl and Sea.whirl(seen.pose.x, seen.pose.z, now) or nil
	seen.sea = seen.sea or function(x: number, z: number): number
		return Sea.height(x, z, workspace:GetServerTimeNow())
	end
	local x, y, z, yaw, pitch, roll, fov = ShipCamera.frame(cam, now, dt, seen)
	lens.CameraType = Enum.CameraType.Scriptable
	lens.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll)
	lens.FieldOfView = fov
	if not aiming and math.cos(look.yaw) > CFG.Ahead then
		sightFrom = Vector3.new(ShipSim.toShip(seen.pose, x, y, z))
	end
end

local bookOpen = false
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
	local busy = reading()
	bookOpen = busy
	-- a menu lets go of the mouse; afterwards it looks round again
	local free = busy or Players.LocalPlayer:GetAttribute("MenuOpen") == true
	local mouse = if free then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
	if UserInputService.MouseBehavior ~= mouse then
		UserInputService.MouseBehavior = mouse
	end
	local delta = busy and Vector2.zero or ShipClient.lookDelta()
	if busy then
		x, lx, ly = 0, 0, 0
	end
	if delta.Magnitude > 0.5 or lx ~= 0 or ly ~= 0 then
		ShipCamera.touched(cam, now)
	end
	look.yaw -= delta.X * CFG.Mouse + lx * CFG.Pad * dt
	look.pitch = math.clamp(look.pitch - delta.Y * CFG.Mouse + ly * CFG.Pad * 0.6 * dt, -1.1, 1.2)
	want.rudder = math.clamp(x + (held.right and 1 or 0) - (held.left and 1 or 0), -1, 1)
	ship.predict:steer(want.sail, want.rudder, want.brace)
	if now > sendAt then
		sendAt = now + 1 / Net.InputHz
		remotes.Input:FireServer(want.sail, want.rudder, want.brace, now)
	end
	local b = battery()
	local w = b and ShipConfig.weapon(ShipConfig.hull(ship.hull).batteries[b].weapon)
	if b and w and not want.brace then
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
	helm, bookOpen = true, false
	local wheel = ShipDeck.wheel(ships[id].hull)
	ShipClient.hold(wheel.x, wheel.y, wheel.z, wheel.yaw or 0)
	local s = ships[id].predict
	want.sail, want.rudder, want.brace = math.round(s.sim.sail), 0, false
	look.yaw, look.pitch = 0, -0.2
	cam = ShipCamera.new(s.pose.yaw, s.pose.y)
	local eye = workspace.CurrentCamera
	cameraWas = eye and eye.CameraType or nil
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	for _, a in ACTIONS do
		local button = UI.isTouch() and a[2] ~= ""
		ContextActionService:BindActionAtPriority(a[1], action, button, PRIORITY, table.unpack(a, 3))
		if button then
			ContextActionService:SetTitle(a[1], a[2])
		end
	end
end

function ShipClient.leaveHelm()
	if not helm then
		return
	end
	helm, aiming = false, false
	ShipClient.hold(nil)
	if reading() then
		ShipClient.company.close()
	end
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
function on.fired(id: number, b: string, yaw: number, pitch: number, seed: number, weapon: string, packed: { number }, reload: number?)
	local ship = ships[id]
	if not ship then
		return
	end
	local s = ShipSim.new(ship.hull, 0, 0, 0, 0)
	ShipSim.unpack(s, packed)
	ShipView.volley(ShipGunnery.volley(s, b, yaw, pitch, seed, weapon))
	ShipHands.fired(id, b, workspace:GetServerTimeNow())
	ship.crew:fired(b, workspace:GetServerTimeNow())
	if id == mine then
		ready[b] = s.t + (reload or ShipConfig.weapon(weapon).reload) -- her crew and her parts set the pace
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
		ship.crew:alarm(now)
		if id == mine and from then
			ShipCamera.fight(cam, now, from)
			ShipCamera.struck(cam, now, x, taken / 60)
		elseif from == mine then
			ShipCamera.fight(cam, now, id)
		end
	end
end
function on.fitted(id: number, ids: { string })
	local ship = ships[id]
	if ship then
		ship.view:fit(ids)
	end
end
-- the server has let me climb aboard (ShipService.board)
function on.board(id: number, x: number, y: number, z: number)
	local ship, r = ships[id], root()
	if ship and r then
		local pose = ship.predict.pose
		local wx, wy, wz = ShipSim.toWorld(pose, x, y + 3, z)
		r.CFrame = CFrame.new(wx, wy, wz) * CFrame.Angles(0, pose.yaw, 0)
		r.AssemblyLinearVelocity = Vector3.zero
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
-- the burning sea has reached her: the flames sit where it is hottest
function on.scorched(id: number, x: number, z: number)
	local ship = ships[id]
	if not ship then
		return
	end
	local px, _, pz = ShipSim.toShip(ship.predict.pose, x, ship.predict.pose.y, z)
	local hull = ShipConfig.hull(ship.hull)
	ShipFire.seat(id, math.clamp(px, -hull.beam / 2, hull.beam / 2), hull.deck, math.clamp(pz, -hull.length * 0.45, hull.length * 0.45))
	if id == mine then
		UI.toast("Ship", "The sea burns under her", "Steer out of the oil. Brace, and the hands put her out sooner.", "warn", 5)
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
			UI.toast("Ship", "The main mast is gone", "It drags alongside until the crew has cut it loose.", "warn", 5)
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
-- The harpoon holds: from the bow to the nearest rail of the other ship, or to the part of the beast it struck.
function on.tethered(id: number, target: any, isShip: boolean?)
	local ship = ships[id]
	local fore = ship and ShipConfig.hull(ship.hull).batteries.fore
	if not fore then
		return
	end
	local function world(s: any, x: number, y: number, z: number): Vector3
		return Vector3.new(ShipSim.toWorld(s.predict.pose, x, y, z))
	end
	local function own(): Vector3
		return world(ship, 0, fore.y, fore.from)
	end
	local prey = isShip and ships[target]
	if prey then
		local h = ShipConfig.hull(prey.hull)
		local at = own()
		local x, _, z = ShipSim.toShip(prey.predict.pose, at.X, at.Y, at.Z)
		x, z = math.clamp(x, -h.beam * 0.4, h.beam * 0.4), math.clamp(z, -h.length * 0.42, h.length * 0.42)
		ShipLine.tie(id, own, function(): Vector3?
			return ships[target] and world(prey, x, h.deck + 0.6, z) or nil
		end)
		return
	end
	local best, far = nil :: BasePart?, math.huge
	for _, p in CollectionService:GetTagged("LeviathanZone") do
		local d = p:GetAttribute("LeviathanId") == target and (p.Position - own()).Magnitude or math.huge
		if d < far then
			best, far = p, d
		end
	end
	if best then
		ShipLine.tie(id, own, function(): Vector3?
			return best.Parent and best.Position or nil
		end)
	end
end
function on.untethered(id: number)
	ShipLine.drop(id)
end
-- over the brim of the great whirlpool
function on.taken(id: number, at: number)
	local ship = ships[id]
	if ship then
		ship.predict:fall(at)
		if id == mine then
			ShipClient.leaveHelm()
			UI.toast("Ship", "The brim takes her", "Hold on to anything.", "warn", 6)
		end
	end
end
function on.wreck(id: number, x: number, z: number)
	if id == mine then
		ShipCamera.struck(cam, workspace:GetServerTimeNow(), (ShipSim.toShip(ships[id].predict.pose, x, 0, z)), 0.5)
	end
end
function on.crippled(id: number)
	local ship = ships[id]
	if ship then
		ship.crippled = true
		if id ~= mine then
			UI.toast("Ship", "She is crippled", "Come alongside at the same speed and throw the lines.", nil, 5)
		end
	end
end
function on.sinking(id: number, at: number)
	local ship = ships[id]
	if ship then
		ship.sinkingAt = at
		if id == mine then
			ShipClient.leaveHelm()
			UI.toast("Ship", "She is going down", "Get clear before the masts go under.", "warn", 6)
		end
	end
end
function on.lashed(a: number, b: number)
	if a == mine or b == mine then
		UI.toast("Ship", "The lines hold", "Her crew still stands. Take the deck.", nil, 5)
	end
end
function on.refused(what: string, why: string)
	if what == "helm" and why == "taken" then
		UI.toast("Ship", (mine and ShipConfig.helmName(ships[mine].hull) or "The wheel") .. (mine and ShipConfig.hull(ships[mine].hull).rowed and " are taken" or " is taken"), "One captain at a time.", "warn", 3)
	elseif what == "fire" and why == "no oil" then
		UI.toast("Ship", "No oil in the hold", "Bone and iron still fly.", "warn", 3)
	elseif what == "lash" and why ~= "gone" then
		UI.toast("Ship", "The lines fall short", why == "too fast" and "Match her speed." or "Come closer, side to side.", "warn", 3)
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
			local cf = ship.view:pose(pose, s, now, far)
			ship.pose, ship.view.sheets = pose, ShipSpray.has(ship)
			ship.view:clear(id == mine and sightFrom or nil, dt)
			ShipFire.show(id, ship.hull, cf, ship.burning, ship.crippled, wind(), far)
			local brace = ship.predict.input.brace
			local r, _, sx, sz = nil, 0, 0, 0
			if sea.whirl then
				r, _, sx, sz = sea.whirl(pose.x, pose.z, now)
			end
			ship.crew.peril = ship.predict.gone and 1 or ShipWhirl.peril(r)
			ship.crew.hole = r and math.atan2(sz, -sx) - pose.yaw or 0 -- the way to the middle, as somebody aboard turns to it
			ship.crew.sail, ship.crew.rudder = s.sail, s.rudder -- a rower pulls as hard as she is told to go
			if far < CFG.CrewSees and now >= (ship.looked or 0) then
				ship.looked = now + 0.1
				ship.crew.looms = ShipSim.looms(s, sea) -- the hands see the wave before it is aboard
			elseif far >= CFG.CrewSees then
				ship.crew.looms = 0
			end
			ship.crew.wet = math.clamp(math.max(s.dig, s.slam * 0.8), 0, 1)
			ship.crew:pose(cf, brace and not ship.sinkingAt, now, ship.sinkingAt and math.huge or far, ship.mending, ShipClient.stage(ship))
			if brace and not ship.called and id == mine then
				ship.crew:shout()
			end
			ship.called = brace
			local w = ship.wake
			w.x, w.z, w.yaw, w.speed, w.slam, w.dig = pose.x, pose.z, pose.yaw, s.u, s.slam, s.dig
			local top = cf.UpVector -- how the deck slopes, so that the sea stays under its low side
			w.leanX, w.leanZ = -top.X / math.max(top.Y, 0.2), -top.Z / math.max(top.Y, 0.2)
		end
		if far < Net.Interest and not ship.sinkingAt then
			table.insert(Wakes, ship.wake)
		end
	end
	carry(now, dt)
	placeRiders(now)
	camera(now, dt)
	ShipStation.frame(now, dt, mine and ships[mine], helm)
	ShipHands.frame(now, dt, ships)
	ShipView.frame(now)
	ShipView.wrecks(ShipWhirl.at(SeaConfig, eye.X, eye.Z), now)
	ShipFire.frame(now)
	ShipSpray.frame(now, dt, eye, ships)
	ShipLine.frame(now, function(x: number, z: number): number
		return Sea.height(x, z, now)
	end)
	drawHud(now, dt)
end

function ShipClient.aboard(): number?
	return mine
end

function ShipClient.atHelm(): boolean
	return helm
end

-- For whoever moves a body on a deck: the ship it stands on. slope is the lean the feet feel, in radians, starboard down = positive (ShipDeck.felt).
function ShipClient.deck(char: Model): { hull: string, pose: ShipSim.State, brace: boolean, wet: number, slope: number }?
	local id = mine
	if char ~= player.Character then
		local who = Players:GetPlayerFromCharacter(char)
		local a = who and riders[who.UserId]
		id = a and a.ship
	end
	local ship = id and ships[id]
	if not ship then
		return nil
	end
	local pose = ship.predict.pose
	return { hull = ship.hull, pose = pose, brace = ship.predict.input.brace, wet = pose.wet or 1, slope = ShipDeck.felt(ship.hull, pose, sea) }
end

-- For the posts (ShipStation): the ship under my feet, any ship, a word to the server, when a battery is loaded.
function ShipClient.ship(): any
	return mine and ships[mine] or nil
end
function ShipClient.byId(id: number): any
	return ships[id]
end
function ShipClient.send(what: string, ...)
	remotes.Ask:FireServer(what, ...)
end
function ShipClient.readyAt(b: string): number
	return ready[b] or 0
end

-- The plank over the side, while they mend her to nail boards on.
function ShipClient.stage(ship: any): any
	return ship.mending and ShipDeck.stage(ship.hull) or nil
end

-- Holds my character at a place on the ship (feet, ship space); nil lets go: back over the rail if I hang outside it.
function ShipClient.hold(x: number?, y: number?, z: number?, yaw: number?, over: boolean?)
	local ship = mine and ships[mine]
	if x then
		pin = { x = x, y = y :: number, z = z :: number, yaw = yaw or 0, over = over }
	elseif pin and not pin.over then
		pin = nil
	elseif pin and not pin.release and ship then
		local bx, by, bz = ShipDeck.side(ship.hull, pin.x, pin.z)
		pin = { x = bx, y = by, z = bz, yaw = pin.yaw, over = true, release = true }
	elseif not ship then
		pin = nil
	end
end

function ShipClient.start()
	if remotes then
		return
	end
	remotes = ReplicatedStorage:WaitForChild("ShipRemotes")
	ShipStation.init(ShipClient)
	buildHud()
	local function quality()
		local level = player:GetAttribute("Quality") or 2
		ShipView.setQuality(level)
		ShipFire.setQuality(level)
		ShipLine.setQuality(level)
		ShipSpray.setQuality(level)
		ShipCrew.setQuality(level)
	end
	quality()
	table.insert(cons, player:GetAttributeChangedSignal("Quality"):Connect(quality))
	table.insert(cons, remotes.State.OnClientEvent:Connect(onState))
	table.insert(cons, remotes.Rider.OnClientEvent:Connect(onRider))
	table.insert(cons, remotes.Event.OnClientEvent:Connect(function(name, ...)
		local fn = on[name] or ShipStation.on[name]
		if fn then
			fn(...)
		end
	end))
	ShipStation.start()
	table.insert(cons, UserInputService.InputChanged:Connect(function(input, taken)
		if not taken and input.UserInputType == Enum.UserInputType.Touch then
			swipe += Vector2.new(input.Delta.X, input.Delta.Y)
		end
	end))
	-- before the camera scripts and the body's own step, so the deck and the feet move in the same frame
	RunService:BindToRenderStep(CFG.Bind, Enum.RenderPriority.Camera.Value + 1, frame)
	remotes.Ask:FireServer("list")
end

function ShipClient.stop()
	ShipClient.leaveHelm()
	ShipHands.clear()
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
table.insert(NEW, { path = 'ReplicatedStorage.Ships.Muster', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: people as a ship's crew: which posts a deck has, who may hold them, who is signed on, what an empty or a held post does, and how spoils are shared. Pure rules, no instances.
-- Dependencies: ShipConfig, ShipDeck.
-- Public: .Posts, .Order, .Rules, .list(hullId), .post(hullId, id), .name(hullId, id), .new(captain), .mayTake, .take, .leave, .postOf, .ask, .answer, .rank, .dismiss, .effects, .serve, .split, .bearing.
--
-- One rule runs through all of it: a post held by a player does exactly what it does with hired hands on it.
-- The hands step aside when a player comes and step back in when the player goes, falls overboard or loses the connection.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipDeck = require(script.Parent:WaitForChild("ShipDeck")) :: any

local clamp, floor, abs, max = math.clamp, math.floor, math.abs, math.max

export type Who = any -- a player's user id
export type Post = { name: string, hired: string, does: string, batteries: { string }?, mate: boolean? }
export type Place = { id: string, x: number, y: number, z: number, yaw: number }
export type Sailor = { rank: string, name: string, served: number, seen: number }
export type Muster = {
	captain: Who?, roll: { [Who]: Sailor }, at: { [string]: Who }, asks: { [Who]: { name: string, at: number } }, refused: { [Who]: number },
	deaf: { [string]: { n: number, at: number } }, owed: { [string]: { [Who]: number } },
}

local Muster = {}

Muster.Rules = {
	Reach = 7, -- studs from a post's place within which it is taken
	Leash = 13, -- and how far its holder may step away before the hands take over again
	AskEvery = 60, -- seconds after a refusal before the same player may ask again
	AskLives = 45, -- a question nobody answers goes away
	Serve = 30, -- seconds aboard before somebody has a share
	Grace = 90, -- and how long after going over the side the share still stands
	CaptainShares = 2, -- the captain pays the hands, the stores and the yard
	Deaf = 2, DeafEvery = 4, -- orders to loose, this many seconds apart, that a gunner may let pass before the hands take the bows back
	Orphan = 300, OrphanWarn = 60, -- a ship whose captain lost the connection sails on this long with the crew aboard
	Haul = { 24, 44 }, HaulTime = 9, HaulLoss = 0.9, -- the wind shifts every so often; time to answer it; what a flogging sail leaves of her way
	Stroke = 2.6, -- seconds one blow of the hammer keeps the repairs going
	Sight = 1500, SightDark = 900, -- studs a lookout sees, by day and by night
	SightEvery = 6, -- seconds the hired lookout needs to be sure
	SightLate = 18, -- and what it takes them behind a player who does not call out
	MarkLives = 25, Aim = math.rad(9), -- a mark stays this long; how closely a player has to look at the thing
	Overboard = 1200, -- studs astern at which the deck stops looking for somebody
	MostAboard = 12,
}

Muster.Order = { "helm", "sails", "port", "starboard", "fore", "oil", "mend", "watch" }
Muster.Posts = {
	helm = { name = "The wheel", hired = "Nobody", does = "Steers, sets sail, calls the brace.", mate = true },
	sails = { name = "Sails", hired = "The hands aloft", does = "Hauls when the wind shifts, so she keeps her way." },
	port = { name = "Port bows", hired = "The port gunners", does = "Aims and looses the bows to port.", batteries = { "port" } },
	starboard = { name = "Starboard bows", hired = "The starboard gunners", does = "Aims and looses the bows to starboard.", batteries = { "starboard" } },
	fore = { name = "The bow", hired = "The harpooner", does = "Throws the harpoon or looses the rail bow, and cuts the line.", batteries = { "fore", "swivel" } },
	oil = { name = "Oil casks", hired = "The oil hand", does = "Lights the casks and rolls them over the stern or either rail.", batteries = { "aft" } },
	mend = { name = "Repairs", hired = "The carpenter's hands", does = "Mends hull, sails and mast with what is in the hold." },
	watch = { name = "Lookout", hired = "The lookout", does = "Calls out ships, beasts and harbours, and marks them for everyone aboard." },
} :: { [string]: Post }

-- Every rank may hold any post; the wheel, the lantern and the orders to mend belong to captain and mate.
Muster.Ranks = { captain = "Captain", mate = "Mate", hand = "Crew" } :: { [string]: string }

---------------------------------------------------------------------- places on deck

local lists: { [string]: { Place } } = {}

-- Every place by hand, clear of what stands on her deck; a hull without an entry goes by the general rule below. A rower sits with the face to the stern.
local PLACES: { [string]: { { any } } } = {
	Skiff = { { "helm", 0, -0.8, math.pi }, { "mend", 0, 4.4, 0 } },
	Coaster = { { "helm", 0, 16, 0 }, { "sails", 1.6, -2.2, 0 }, { "fore", 0, -15.2, 0 }, { "mend", -4.6, 1.4, math.pi / 2 }, { "watch", 4.4, -5.6, -0.6 } },
	BellTender = { { "helm", -1.8, 18.6, 0 }, { "sails", 1.8, -10.4, 0 }, { "fore", 0, -17.4, 0 }, { "mend", -6.6, 3.2, math.pi / 2 }, { "watch", 6.2, -11, -0.6 } },
	StormCutter = { { "helm", 0, 29.3, 0 }, { "sails", 1.9, -3, 0 }, { "fore", 0, -17.6, 0 }, { "mend", -4.7, 5, math.pi / 2 }, { "watch", 4.2, -12.5, -0.6 } },
	Lifter = { { "helm", 0, 33.8, 0 }, { "sails", 15.6, -20.6, 0 }, { "fore", 0, -27.6, 0 }, { "mend", -17.6, 2, math.pi / 2 }, { "watch", 9.5, -28.6, -0.4 } },
	Cog = { { "helm", 0, 42.2, 0 }, { "sails", 2.8, 3, 0 }, { "fore", 0, -42.4, 0 }, { "mend", -11.4, 10.4, math.pi / 2 }, { "watch", 3.4, -35.5, -0.6 } },
	Longship = { { "helm", 2.7, 36, 0 }, { "sails", 1.8, 4.6, 0 }, { "fore", 0, -38, 0 }, { "mend", -0.6, -9, math.pi / 2 }, { "watch", 1.4, -32.6, -0.6 } },
	WhiteOak = { { "helm", 0, 41.2, 0 }, { "sails", 3.6, -12.6, 0 }, { "port", -14.2, 14, math.pi / 2 }, { "starboard", 14.2, 14, -math.pi / 2 }, { "fore", 0, -48.4, 0 }, { "mend", -7.8, 2, math.pi / 2 }, { "watch", 5.4, -38, -0.6 } },
	Ironside = { { "helm", 0, 49.1, 0 }, { "sails", 4, 14.6, 0 }, { "port", -13.6, -7.8, math.pi / 2 }, { "starboard", 13.6, -7.8, -math.pi / 2 }, { "fore", 0, -61, 0 }, { "oil", 3.4, 72.6, math.pi }, { "mend", -8.6, 24, math.pi / 2 }, { "watch", -6.6, 42.4, 0.3 } },
	Jaeger = { { "helm", 0, 49.3, 0 }, { "sails", 4.4, 5.4, 0 }, { "port", -16, 3.4, math.pi / 2 }, { "starboard", 16, 14.6, -math.pi / 2 }, { "fore", 0, -59, 0 }, { "oil", 12.8, 70, math.pi }, { "mend", -9.4, 20, math.pi / 2 }, { "watch", 6, -52, -0.5 } },
	Bulwark = { { "helm", 0, 55.9, 0 }, { "sails", 7.6, 13.4, 0 }, { "port", -33.5, -19.8, math.pi / 2 }, { "starboard", 33.5, -19.8, -math.pi / 2 }, { "fore", 7.8, -107.4, 0 }, { "oil", 33.4, 128, math.pi }, { "mend", -21, -7, math.pi / 2 }, { "watch", 33.4, -50, -0.6 } },
	Deepmaw = { { "helm", 0, 63.9, 0 }, { "sails", 5.6, -52.6, 0 }, { "port", -23.2, -17, math.pi / 2 }, { "starboard", 23.2, 37.4, -math.pi / 2 }, { "fore", 11.7, -88.4, 0 }, { "oil", 10, 130, math.pi }, { "mend", -15.4, -11.6, math.pi / 2 }, { "watch", -10, -83.6, 0.5 } },
}

local function floorAt(hullId: string, x: number, z: number): number
	for _, f in ShipDeck.floors(hullId) do
		if x >= f.x0 and x <= f.x1 and z >= f.z0 and z <= f.z1 then
			return f.y
		end
	end
	return ShipConfig.hull(hullId).deck
end

-- The posts of a hull and where one stands to hold them. yaw is where the holder faces, like ship yaw: 0 is the bow.
function Muster.list(hullId: string): { Place }
	local list = lists[hullId]
	if list then
		return list
	end
	list = {}
	local hull = ShipConfig.hull(hullId)
	local floors = ShipDeck.floors(hullId)
	local bow, stern, half = floors[1].z0, floors[1].z1, floors[1].x1
	for _, f in floors do
		bow, stern = math.min(bow, f.z0), max(stern, f.z1)
	end
	local function add(id: string, x: number, z: number, yaw: number)
		table.insert(list, { id = id, x = x, y = floorAt(hullId, x, z), z = z, yaw = yaw })
	end
	if PLACES[hullId] then
		for _, p in PLACES[hullId] do
			add(p[1], p[2], p[3], p[4])
		end
		lists[hullId] = list
		return list
	end
	local wheel = ShipDeck.wheel(hullId)
	table.insert(list, { id = "helm", x = wheel.x, y = wheel.y, z = wheel.z, yaw = 0 })
	add("sails", hull.beam * 0.14, hull.mast.z + hull.length * 0.05, 0)
	if hull.batteries.port then
		add("port", -half * 0.74, 0, math.pi / 2)
		add("starboard", half * 0.74, 0, -math.pi / 2)
	end
	if hull.batteries.fore or hull.batteries.swivel then
		add("fore", 0, bow + hull.length * 0.05, 0)
	end
	if hull.batteries.aft then
		add("oil", 0, stern - 3, math.pi)
	end
	add("mend", -half * 0.6, hull.mast.z + hull.length * 0.11, math.pi / 2)
	if hull.length > 40 then
		add("watch", half * 0.4, bow + hull.length * 0.16, 0)
	end
	lists[hullId] = list
	return list
end

-- What a post is called on this ship.
function Muster.name(hullId: string, id: string): string
	return id == "helm" and ShipConfig.helmName(hullId) or Muster.Posts[id].name
end

function Muster.post(hullId: string, id: string): Place?
	for _, p in Muster.list(hullId) do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- the post somebody at x, z on deck could take
function Muster.nearest(hullId: string, x: number, z: number, reach: number): Place?
	local best, far = nil :: Place?, reach
	for _, p in Muster.list(hullId) do
		local d = math.sqrt((p.x - x) ^ 2 + (p.z - z) ^ 2)
		if d <= far then
			best, far = p, d
		end
	end
	return best
end

---------------------------------------------------------------------- the roll

function Muster.new(captain: Who?, name: string?): Muster
	local m: Muster = { captain = captain, roll = {}, at = {}, asks = {}, refused = {}, deaf = {}, owed = {} }
	if captain then
		m.roll[captain] = { rank = "captain", name = name or "", served = 0, seen = 0 }
	end
	return m
end

function Muster.postOf(m: Muster, who: Who): string?
	for id, holder in m.at do
		if holder == who then
			return id
		end
	end
	return nil
end

-- Who gives the orders: captain or mate.
function Muster.commands(m: Muster, who: Who): boolean
	local s = m.roll[who]
	return s ~= nil and s.rank ~= "hand"
end

function Muster.mayTake(m: Muster, hullId: string, id: any, who: Who, x: number, z: number): (boolean, string?)
	local place = type(id) == "string" and Muster.post(hullId, id) or nil
	if not place then
		return false, "no such post"
	elseif not m.roll[who] then
		return false, "not crew"
	elseif Muster.Posts[id].mate and not Muster.commands(m, who) then
		return false, "mate only"
	elseif (place.x - x) ^ 2 + (place.z - z) ^ 2 > Muster.Rules.Reach ^ 2 then
		return false, "too far"
	end
	local holder = m.at[id]
	-- nobody takes a post out of another's hands, except the captain the wheel
	if holder and holder ~= who and not (id == "helm" and who == m.captain) then
		return false, "taken"
	end
	return true, nil
end

-- Returns the post left behind and whoever had to make room.
function Muster.take(m: Muster, id: string, who: Who): (string?, Who?)
	local before, out = Muster.postOf(m, who), m.at[id]
	if before then
		m.at[before] = nil
	end
	m.at[id] = who
	m.deaf[id] = nil
	return before ~= id and before or nil, out ~= who and out or nil
end

function Muster.leave(m: Muster, who: Who): string?
	local id = Muster.postOf(m, who)
	if id then
		m.at[id], m.deaf[id] = nil, nil
	end
	return id
end

-- Somebody aboard wants to sign on.
function Muster.ask(m: Muster, who: Who, name: string, now: number): (boolean, string?)
	local R = Muster.Rules
	local n = 0
	for _ in m.roll do
		n += 1
	end
	if m.roll[who] then
		return false, "already crew"
	elseif not m.captain then
		return false, "no captain"
	elseif m.asks[who] and now - m.asks[who].at < R.AskLives then
		return false, "asked"
	elseif m.refused[who] and now - m.refused[who] < R.AskEvery then
		return false, "refused"
	elseif n >= R.MostAboard then
		return false, "full"
	end
	m.asks[who] = { name = name, at = now }
	return true, nil
end

function Muster.answer(m: Muster, by: Who, who: Who, yes: boolean, now: number): boolean
	local a = m.asks[who]
	if not a or not Muster.commands(m, by) then
		return false
	end
	m.asks[who] = nil
	if yes then
		m.roll[who] = { rank = "hand", name = a.name, served = 0, seen = now }
	else
		m.refused[who] = now
	end
	return true
end

function Muster.rank(m: Muster, by: Who, who: Who, rank: any): boolean
	local s = m.roll[who]
	if by ~= m.captain or by == who or not s or rank ~= "mate" and rank ~= "hand" then
		return false
	end
	s.rank = rank
	if rank == "hand" and m.at.helm == who then
		m.at.helm = nil
	end
	return true
end

-- Struck off: by the captain, or by themselves. What they have earned so far is lost with the name only if the captain is not the one who does it.
function Muster.dismiss(m: Muster, by: Who, who: Who): boolean
	if who == m.captain or not m.roll[who] or by ~= who and by ~= m.captain then
		return false
	end
	Muster.leave(m, who)
	m.roll[who] = nil
	for _, owed in m.owed do
		owed[who] = nil
	end
	return true
end

-- The captain's connection is gone: a mate has the ship, or else whoever has served longest.
function Muster.acting(m: Muster, aboard: (Who) -> boolean): Who?
	local best, most = nil :: Who?, -1
	for who, s in m.roll do
		if who ~= m.captain and aboard(who) then
			local worth = s.served + (s.rank == "mate" and 1e6 or 0)
			if worth > most then
				best, most = who, worth
			end
		end
	end
	if best then
		m.roll[best].rank = "mate"
	end
	return best
end

---------------------------------------------------------------------- what a post does

-- hands: ship.hands as Company.crew filled it. short: 0 with half her hands or more, 1 with nobody. trim: 1, or less while a sail flogs.
-- A player at a post is worth all the hands who would stand there; fear still runs through the whole ship.
function Muster.effects(m: Muster, hands: { [string]: number }, trim: number)
	if m.at.sails then
		hands.speed = (hands.speed or 1) / (hands.short or 1) * trim
		hands.accel = (hands.accel or 1) / (hands.short or 1) * trim
	end
	local band = hands.reloadBand or 1
	for id, post in Muster.Posts do
		for _, battery in post.batteries or {} do
			hands["reload_" .. battery] = m.at[id] and band or nil
		end
	end
end

-- An order to loose that nobody follows. True: the hands take the post back.
function Muster.unheard(m: Muster, id: string, now: number): boolean
	local R = Muster.Rules
	local d = m.deaf[id]
	if not d then
		m.deaf[id] = { n = 1, at = now }
		return false
	elseif now - d.at < R.DeafEvery then
		return false
	end
	d.n, d.at = d.n + 1, now
	return d.n > R.Deaf
end

---------------------------------------------------------------------- shares

-- Once a beat: who is aboard earns their share.
function Muster.serve(m: Muster, aboard: (Who) -> boolean, now: number, dt: number)
	for who, s in m.roll do
		if aboard(who) then
			s.served += dt
			s.seen = now
		end
	end
	for who, a in m.asks do
		if now - a.at > Muster.Rules.AskLives or not aboard(who) then
			m.asks[who] = nil
		end
	end
end

-- { who = shares }: everyone signed on who has served, aboard or gone over the side only just now. The captain counts wherever they stand; nobody counts without a connection (present).
function Muster.shares(m: Muster, now: number, present: ((Who) -> boolean)?): ({ [Who]: number }, number)
	local R = Muster.Rules
	local out, total = {}, 0
	for who, s in m.roll do
		local n = who == m.captain and R.CaptainShares or s.served >= R.Serve and now - s.seen <= R.Grace and 1 or 0
		if n > 0 and (not present or present(who)) then
			out[who] = n
			total += n
		end
	end
	return out, total
end

-- Splits { item = count } to the last piece. What a share is short of today it is owed the next time, so nobody is passed over for ever.
function Muster.split(m: Muster, items: { [string]: number }, now: number, present: ((Who) -> boolean)?): { [Who]: { [string]: number } }
	local shares, total = Muster.shares(m, now, present)
	local out: { [Who]: { [string]: number } } = {}
	if total == 0 then
		return out
	end
	local who = {}
	for w in shares do
		table.insert(who, w)
	end
	table.sort(who, function(a, b)
		return m.roll[a].served == m.roll[b].served and tostring(a) < tostring(b) or m.roll[a].served > m.roll[b].served
	end)
	for id, n in items do
		local owed = m.owed[id] or {}
		m.owed[id] = owed
		for _, w in who do
			owed[w] = (owed[w] or 0) + n * shares[w] / total
		end
		for _ = 1, floor(n) do
			local best = who[1]
			for _, w in who do
				if owed[w] > owed[best] + 1e-9 then
					best = w
				end
			end
			owed[best] -= 1
			out[best] = out[best] or {}
			out[best][id] = (out[best][id] or 0) + 1
		end
	end
	return out
end

---------------------------------------------------------------------- words

-- Where something lies, as a lookout says it. yaw: the ship's; dx, dz: from the ship to the thing.
function Muster.bearing(yaw: number, dx: number, dz: number): string
	local a = (math.atan2(-dx, -dz) - yaw + math.pi) % (2 * math.pi) - math.pi -- 0 ahead, positive to port
	local side = a > 0 and "port" or "starboard"
	local off = abs(math.deg(a))
	if off < 12 then
		return "dead ahead"
	elseif off < 60 then
		return "off the " .. side .. " bow"
	elseif off < 120 then
		return "to " .. side
	elseif off < 168 then
		return "off the " .. side .. " quarter"
	end
	return "astern"
end

-- How long until the wind shifts again.
function Muster.nextHaul(k: number): number
	local h = Muster.Rules.Haul
	return h[1] + (h[2] - h[1]) * clamp(k, 0, 1)
end

return Muster
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.CompanyData', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number and every word about a ship's company: harbours, posts, officers and their stories, stores, ship parts, dread. No logic.
-- Dependencies: none (plain numbers, so the offline tests run the same file).
-- Public: .Harbours, .HarbourOrder, .Posts, .PostOrder, .Officers, .OfficerOrder, .Goods, .Parts, .Items, .Ships, .Rules, .Bands, .Mood, .Whispers, .Voices.
--
-- Lore: from the sourcebook's chapters on Siren's End, AshenFell, StormWall, Onsrun and the Sunless Sea.
-- The officers are our own people. Nothing here may hint at the story's secrets.

export type Stats = { [string]: number }
export type Cost = { gold: number?, items: { [string]: number }? }
export type Need = { soundings: number?, harbour: string?, deep: boolean?, gold: number?, items: { [string]: number }? }
export type Chapter = { title: string, need: Need, asks: string, text: string }
export type Path = { label: string, text: string, stats: Stats, leaves: boolean?, keeps: Stats? }
export type Officer = {
	name: string, post: string, from: string, harbour: string, fee: number, look: string,
	hello: string, stats: Stats, note: string, chapters: { Chapter }, paths: { a: Path, b: Path },
}
export type Part = { name: string, slot: string, stats: Stats, note: string, desc: string, cost: Cost?, yard: string?, color: string, icon: string, rarity: string }
export type Harbour = {
	name: string, line: string, at: string, x: number, z: number, -- the map marker, and where to look when it is not there yet
	hulls: { string }, levels: number, repair: number, bone: boolean, funeral: boolean,
	prices: { [string]: number }, hand: number,
}

local Data = {}

-- What a captain may change on a ship, on top of ShipConfig.Stats. All are multipliers, 1 = unchanged.
-- dread: how fast fear grows. stores: how fast food and water go. lamp: oil burnt by the lantern. losses: hands lost to a blow. timber: used in repairs. calm: what a petition takes away.
Data.CompanyStats = { "dread", "stores", "lamp", "losses", "timber", "calm" }

Data.Rules = {
	Shelf = 700, -- studs from the shore within which land is in sight and fear falls
	Coast = -5, -- dread a minute with land in sight
	Harbour = -30, -- and at a pier
	Deep = 4, -- in her open ocean, times Sea.deepness
	Night = 3.5, -- in the dark, out of sight of land
	Lit = 0.42, -- a burning lantern leaves this share of both
	Hungry = 9, Short = 2, -- without stores; with fewer than half her hands
	Beast = 12, BeastRange = 700, -- one of the goddess's own beside the ship
	Lost = 1.6, -- dread for each hand lost
	Killed = -45, -- a leviathan brought down
	Break = 100, AfterBreak = 60, -- they turn the ship; what is left afterwards
	BreakHands = 0.25, BreakSeconds = 9, -- the share that takes the boat, and how long nobody obeys the wheel
	Steady = 25, -- a loyal mate talks them down once a voyage, to Break minus this
	NoiseLit = 0.25, -- a lantern is seen from below, too
	StoresPerHand = 1 / 84, -- barrels a minute
	Lamp = 1 / 2.5, -- flasks of oil a minute
	Spend = { OilBolt = 2, OilThrower = 1, OilCask = 6 }, -- flasks for each volley
	Losses = 0.5, -- share of the hands lost while the whole hull is lost: half of every crew
	HalfCrew = 0.5, HalfSpeed = 0.55, HalfReload = 0.6, -- under half her hands: speed and loading suffer
	Wage = 1, OfficerWage = 6, -- gold at every harbour, for the voyage behind them
	StoryLoyalty = 1,
	PetitionEvery = 480, PetitionDread = -20, PetitionSea = 0.75, -- the Sailor's Petition: seconds between two, what it takes away, how fear grows until the next harbour
	FuneralGold = 4, FuneralDread = 0.75, -- a loud funeral: gold for each name read; how fear grows on the next voyage
	MendShare = 0.05, MendSeconds = 3, MendTimber = 1, MendMost = 0.7, MendQuiet = 12, -- repairs at sea: each step, up to this share of the hull, so many seconds after the last blow
	MastTimber = 4, MastCanvas = 3, -- stepping a new mast at sea
	YardGold = 0.34, -- gold for one point of hull health at a yard
	Raise = 0.35, -- share of her price to raise a sunken ship
	SunkHands = 0.5,
	LoadDeep = 0.12, -- a full hold sits her deeper by this share of her draft
	LoadSlow = 0.06, -- and costs this share of her speed
	UpgradeGold = 45, UpgradeParts = 2, -- times tier and level
	Reach = 650, -- studs of water round a harbour that count as "at the pier"
	Desk = 14, -- studs from the harbour master's post within which the book opens
	MoorSpeed = 10, -- studs/s: slower than this she can be tied up
	Voyage = 240, -- seconds at sea that make a voyage: it goes into the log, and the hands want their wages
	TickHz = 1,
	Whisper = 45, -- seconds between two things the hands say
}

-- What the crew looks like at each step of dread. Words for the screen and what it costs.
Data.Bands = {
	{ from = 0, name = "Steady", reload = 1, brace = 1, turn = 1 },
	{ from = 25, name = "Uneasy", reload = 1, brace = 1, turn = 1 },
	{ from = 50, name = "Afraid", reload = 1.08, brace = 0.95, turn = 1 },
	{ from = 75, name = "Haunted", reload = 1.2, brace = 0.85, turn = 0.95 },
}

-- What fear does to the air at night, for those aboard only: it closes in from Uneasy on, and a burning lantern keeps most of it off.
-- Added to the fog's own thickness (FogService); never so much that a sail within bow range is hidden.
Data.Mood = { From = 12, Full = 60, Dusk = { 18.2, 20 }, Dawn = { 4.5, 6 }, Dark = { Density = 0.2, Haze = 1.2, Tint = 0.65 }, Lit = { Density = 0.09, Haze = 0.7, Tint = 0.45 } }

-- Said on deck when a step is reached. The book: every account of the deep agrees on one thing, something looked back.
Data.Whispers = {
	[2] = { "The hands have stopped singing.", "They count the lamps. Then they count them again." },
	[3] = { "A lookout swears the horizon moved.", "Nobody goes below alone any more." },
	[4] = { "Something looked back.", "They speak to the water now, and wait for it to answer." },
}

-- What an officer aboard says instead, when the deck gets uneasy (2) or afraid (3). One voice is worth more than a rumour.
Data.Voices = {
	Sigrun = { [2] = "“Keep her head to it. The dark only feels wide.”", [3] = "“I have turned back from less. Say the word.”" },
	Corrin = { [2] = "“The water leans tonight.”", [3] = "“One loses the lantern first, then the memory. Keep the lantern.”" },
	Ashka = { [2] = "“They have stopped singing. Then I will sing, and you will all be sorry.”", [3] = "“If it wants us, let it come within reach of the bows.”" },
	Perrin = { [2] = "“That noise is the timbers. I would tell you if it were not.”", [3] = "“I have looked at the planking twice. It is not the planking.”" },
	Maelis = { [2] = "“She creaks in the key she was built in. Worry when she stops.”", [3] = "“The ribs have gone quiet. They do that when they listen.”" },
	Wick = { [2] = "“Let me light it early tonight.”", [3] = "“Do not look past the light. That is all I ask.”" },
	Anselm = { [2] = "“Two came to me with nothing wrong. I gave them something for it.”", [3] = "“Sleep is the only stitch I have for this, and nobody will take it.”" },
	Nerise = { [2] = "“She hears us. That is not the same as listening.”", [3] = "“Say her name now, or say nothing.”" },
	Bram = { [2] = "“Hot broth, all of you. Nobody is afraid with a burnt tongue.”", [3] = "“Somebody laid one place too many. It was not me.”" },
} :: { [string]: { [number]: string } }

Data.Goods = {
	stores = { name = "Stores", unit = "barrel", note = "Water, hard bread, salt fish", item = nil },
	oil = { name = "Lamp oil", unit = "flask", note = "For the lantern, and for the oil bows", item = "WhaleOil", per = 4 },
	timber = { name = "Ship's timber", unit = "baulk", note = "To mend her at sea", item = "ShipTimber", per = 1 },
	canvas = { name = "Sailcloth", unit = "bolt", note = "To patch sails and step a mast", item = "SailCanvas", per = 1 },
} :: { [string]: any }
Data.GoodsOrder = { "stores", "oil", "timber", "canvas" }

-- Hired hands and room in the hold for each hull, and what a yard asks for one.
Data.Ships = {
	Skiff = { hands = 1, hold = 4, posts = 0, gold = 30, items = {} },
	Coaster = { hands = 4, hold = 14, posts = 2, gold = 120, items = {} },
	BellTender = { hands = 6, hold = 24, posts = 2, gold = 340, items = { ShipTimber = 8, Bar_Copper = 6 } },
	StormCutter = { hands = 8, hold = 20, posts = 3, gold = 620, items = { ShipTimber = 12, SailCanvas = 8, Bar_Copper = 6 } },
	Lifter = { hands = 10, hold = 48, posts = 3, gold = 780, items = { ShipTimber = 20, Bar_Iron = 10 } },
	Cog = { hands = 12, hold = 72, posts = 4, gold = 860, items = { ShipTimber = 26, SailCanvas = 6 } },
	Longship = { hands = 20, hold = 30, posts = 4, gold = 900, items = { ShipTimber = 18, SailCanvas = 6 } },
	WhiteOak = { hands = 20, hold = 64, posts = 6, gold = 1600, items = { ShipTimber = 30, SailCanvas = 8, Bar_Iron = 6 } },
	Ironside = { hands = 24, hold = 52, posts = 6, gold = 2400, items = { ShipTimber = 28, SailCanvas = 8, Bar_Iron = 30 } },
	Jaeger = { hands = 28, hold = 80, posts = 7, gold = 3200, items = { ShipTimber = 24, SailCanvas = 12, WhaleBone = 20, WhaleSinew = 8 } },
	Bulwark = { hands = 44, hold = 150, posts = 7, gold = 5600, items = { ShipTimber = 64, SailCanvas = 18, Bar_Copper = 40, Bar_Iron = 30 } },
	Deepmaw = { hands = 40, hold = 110, posts = 7, gold = 6400, items = { ShipTimber = 44, SailCanvas = 24, WhaleBone = 45, WhaleSinew = 20 } },
} :: { [string]: any }

Data.HarbourOrder = { "hearthholm", "dalbry", "ashenfell", "stormwall", "sirens_end" }
Data.Harbours = {
	hearthholm = {
		name = "Hearthholm wharf", line = "A plain wharf. They will sell you a skiff, a coaster or a cog, and wish you a dull life.", at = "hearthholm.wharf", x = -6700, z = 5250,
		hulls = { "Skiff", "Coaster", "Cog" }, levels = 1, repair = 1.1, bone = false, funeral = false, hand = 5,
		prices = { stores = 3, oil = 11, timber = 5, canvas = 5 },
	},
	dalbry = {
		name = "Dalbry", line = "Boats drawn up under the longhouses. Onsrun crews put in here to trade.", at = "dalbry.harbour", x = -13173, z = -6282,
		hulls = { "Skiff", "Coaster", "Longship", "WhiteOak" }, levels = 3, repair = 0.85, bone = false, funeral = false, hand = 6,
		prices = { stores = 3, oil = 12, timber = 3, canvas = 5 },
	},
	ashenfell = {
		name = "AshenFell", line = "Quiet people, seasoned hardwood, iron tempered in the volcano.", at = "ashenfell.harbour", x = 2870, z = -10263,
		hulls = { "Skiff", "Coaster", "Lifter", "Ironside" }, levels = 4, repair = 0.8, bone = false, funeral = false, hand = 8,
		prices = { stores = 5, oil = 10, timber = 4, canvas = 6 },
	},
	stormwall = {
		name = "StormWall", line = "Granite, green copper and weather. They read the sky for a fee and never look up to do it.", at = "stormwall.harbour", x = -17223, z = -4866,
		hulls = { "Skiff", "Coaster", "BellTender", "StormCutter" }, levels = 3, repair = 1, bone = false, funeral = false, hand = 7,
		prices = { stores = 4, oil = 11, timber = 6, canvas = 3 },
	},
	sirens_end = {
		name = "Siren's End", line = "Piers on the thigh-bones of leviathans. Loud at every hour, loudest for the dead.", at = "sirens_end.quay", x = 5060, z = -3400,
		hulls = { "Skiff", "Coaster", "BellTender", "Jaeger" }, levels = 5, repair = 0.9, bone = true, funeral = true, hand = 9,
		prices = { stores = 5, oil = 6, timber = 6, canvas = 5 },
	},
} :: { [string]: Harbour }

Data.PostOrder = { "mate", "bows", "wright", "lamp", "surgeon", "petition", "cook" }
Data.Posts = {
	mate = { name = "Mate", note = "Keeps the hands at their work, and in their right mind." },
	bows = { name = "Bow-warden", note = "Answers for every bow and every shaft." },
	wright = { name = "Shipwright", note = "Keeps the sea on the outside." },
	lamp = { name = "Lampkeeper", note = "Tends the light and watches the weather." },
	surgeon = { name = "Surgeon", note = "Fewer names for the wall." },
	petition = { name = "Petitioner", note = "Speaks to the water for all of you." },
	cook = { name = "Cook", note = "Makes a barrel last." },
} :: { [string]: { name: string, note: string } }

-- Officers. Each brings a bonus at once, tells three chapters, and ends with a choice that changes the bonus for good.
Data.OfficerOrder = { "Sigrun", "Corrin", "Ashka", "Perrin", "Maelis", "Wick", "Anselm", "Nerise", "Bram" }
Data.Officers = {
	Sigrun = {
		name = "Sigrun Halld", post = "mate", from = "Onsrun", harbour = "dalbry", fee = 90, look = "Tall, wind-burnt, one glove.",
		hello = "“The Sea is a room, not a road. Tell me you know where the door is.”",
		stats = { accel = 1.08, dread = 0.92 }, note = "Gathers way 8% faster. Dread grows 8% slower.",
		chapters = {
			{ title = "The other glove", need = { soundings = 2 }, asks = "Two new entries in the log",
				text = "She wears one glove. The other is on her father's hand, aboard a white-oak hull that rounded the eastern volcanoes nine winters ago and did not come back along the coast." },
			{ title = "What he wrote", need = { soundings = 2, harbour = "ashenfell" }, asks = "Two more entries, then AshenFell",
				text = "The harbour clerk still has the entry. Fair wind, full crew, cargo of iron. Under it, in her father's hand: turned out from the land at dusk to look at a light." },
			{ title = "The place", need = { deep = true }, asks = "Take her out over deep water, out of sight of land",
				text = "She stands at the rail for an hour. There is no light. There is only the sort of dark that makes a man want one. “So that was all,” she says. “He was curious.”" },
		},
		paths = {
			a = { label = "“Then we keep the coast.”", text = "She throws the glove in. After that she never lets the land out of her reckoning, and the hands sleep better for it.", stats = { accel = 1.08, dread = 0.78 } },
			b = { label = "“Then we go and look.”", text = "She keeps the glove. She sets more sail than you asked for, and does not explain.", stats = { accel = 1.15, speed = 1.05, dread = 1 } },
		},
	},
	Corrin = {
		name = "Corrin Vael", post = "mate", from = "the broken villages of the east", harbour = "hearthholm", fee = 60, look = "Grey, patient, listens with the head on one side.",
		hello = "“I had a village. It is still there. You would need to hold your breath.”",
		stats = { turn = 1.05, dread = 0.95 }, note = "Turns 5% better. Dread grows 5% slower.",
		chapters = {
			{ title = "By lantern, by memory", need = { soundings = 1 }, asks = "One new entry in the log",
				text = "Corrin steers by lantern, by memory, and by a third thing. “The water leans,” Corrin says, “before it does anything.” Asked how one learns that: “One loses the first two.”" },
			{ title = "The bell", need = { soundings = 2, items = { SailCanvas = 2 } }, asks = "Two more entries, and two bolts of sailcloth",
				text = "The sailcloth is for a parcel. In the parcel is the clapper of a bell. The bell itself hangs forty feet under, where the village was, and rings when the tide turns. Corrin took the clapper out so that it would stop." },
			{ title = "The third thing", need = { harbour = "stormwall" }, asks = "Put in at StormWall",
				text = "A weather-reader holds the clapper and hands it back quickly. “It is not finished,” the reader says. “It is only waiting for someone to be sorry.”" },
		},
		paths = {
			a = { label = "“Hang it on our mast.”", text = "It rings a moment before every bad sea. Nobody aboard has touched it.", stats = { turn = 1.05, waveDamage = 0.85, dread = 0.95 } },
			b = { label = "“Give it back to the water.”", text = "It goes down without a splash. Corrin laughs, once, and steers like someone twenty years younger.", stats = { turn = 1.12, dread = 0.9 } },
		},
	},
	Ashka = {
		name = "Ashka Drune", post = "bows", from = "Siren's End", harbour = "sirens_end", fee = 140, look = "Scarred forearms, laughs before the volley.",
		hello = "“Loud, or not at all. That goes for bows, too.”",
		stats = { damage = 1.08 }, note = "Bolts strike 8% harder.",
		chapters = {
			{ title = "The sums of the hunt", need = { soundings = 2 }, asks = "Two new entries in the log",
				text = "Every child of Siren's End learns the sums of the hunt. So many boats, so many lines, so many who come home. Ashka's mother taught them at a table laid for six. By the end it was laid for two." },
			{ title = "An aspirant house", need = { items = { WhaleBone = 6 } }, asks = "Bring six lengths of dwarf whale bone",
				text = "Her family wants a name in the Rolls of the Cradle. A Jaeger first, then the rite. They are nine bones short of a Jaeger, and short of everything else for the rite. She takes yours without a word and carves nothing on them." },
			{ title = "The empty line", need = { harbour = "sirens_end", soundings = 2 }, asks = "Two more entries, then Siren's End",
				text = "The clerk of the Rolls shows her the line kept free for her house. It has been free for sixty years. The paper there has gone a different colour." },
		},
		paths = {
			a = { label = "“Write it. We will earn it after.”", text = "She writes it, small. From then on she shoots as if someone were reading over her shoulder.", stats = { damage = 1.16 } },
			b = { label = "“Leave it empty. Come home instead.”", text = "The table is laid for three that night, and you are the third. Her crews load like a family at a meal.", stats = { damage = 1.08, reload = 0.9 } },
		},
	},
	Perrin = {
		name = "Perrin Oake", post = "wright", from = "AshenFell", harbour = "ashenfell", fee = 110, look = "Forty and looks sixty. Breathes with care.",
		hello = "“I work the wood my mother worked. I thought I should see some of it float.”",
		stats = { timber = 0.7, flood = 0.9 }, note = "Repairs at sea need 30% less timber. Leaks run 10% slower.",
		chapters = {
			{ title = "Measured shipments", need = { soundings = 2 }, asks = "Two new entries in the log",
				text = "Every shipwright of AshenFell takes the medicine. It arrives in measured shipments and it is never for sale. Perrin walked out of the yard with forty doses in a tool bag. There is a row of scratches over the bunk. You count thirty-one." },
			{ title = "The shift creed", need = { items = { ShipTimber = 6 } }, asks = "Bring six baulks of ship's timber",
				text = "Perrin wants the timber for no purpose anyone can see, and planes it by lantern light. “I do not expect to see the ship sail,” goes the creed. Perrin says it, looks up at your sails, and stops halfway." },
			{ title = "Two walls", need = { harbour = "ashenfell" }, asks = "Put in at AshenFell",
				text = "The temple has a long wall for shipwrights who died of the work. It has a smaller one for those who refused the medicine and died when nature meant them to. Perrin has two doses left, and is reading the smaller wall." },
		},
		paths = {
			a = { label = "“Go in and sign for more.”", text = "Perrin signs. The next shipment is three days early, as if it had been waiting. Nothing is said about the tool bag, and your hull has never been tighter.", stats = { timber = 0.45, flood = 0.7, hullHealth = 1.05 } },
			b = { label = "“Finish your plank.”", text = "It takes eleven days. The plank goes in under the wheel, where you will stand on it. The name goes up on the smaller wall. Nobody has found a leak in that part of the ship since, or looked for one.", stats = {}, leaves = true, keeps = { hullHealth = 1.12, flood = 0.85 } },
		},
	},
	Maelis = {
		name = "Maelis Orrin", post = "wright", from = "the bone-shipwrights of Siren's End", harbour = "sirens_end", fee = 160, look = "Resin-stained hands, listens to hulls.",
		hello = "“Your ship is dead. That is no insult. Most are.”",
		stats = { hullHealth = 1.06, flood = 0.9 }, note = "Hull 6% stronger. Leaks run 10% slower.",
		chapters = {
			{ title = "Part anatomy", need = { soundings = 2 }, asks = "Two new entries in the log",
				text = "The guild is older than the houses it serves. Its craft is part carpentry, part anatomy and part priesthood. Maelis was put out for asking which part the masters refuse to discuss." },
			{ title = "The resin", need = { items = { WhaleSinew = 4, WhaleOil = 2 } }, asks = "Bring four coils of whale sinew and two flasks of oil",
				text = "It cooks for three nights and smells of low tide. On the third the seams of the hull draw together with a sound like someone settling into a chair." },
			{ title = "The pulse", need = { deep = true }, asks = "Take her out over deep water, out of sight of land",
				text = "Maelis lies down with an ear to the keelson and stays there through a watch. “Very faint,” Maelis says. “It might be the sea. It is never the sea twice in the same place.”" },
		},
		paths = {
			a = { label = "“Feed it.”", text = "The hull drinks what it is given. She heals a little, in the nights. The hands have agreed not to mention it.", stats = { hullHealth = 1.12, flood = 0.6, dread = 1.08 } },
			b = { label = "“Let it sleep.”", text = "Maelis packs the resin away and does honest carpentry. It is very good honest carpentry.", stats = { hullHealth = 1.12, timber = 0.7 } },
		},
	},
	Wick = {
		name = "Wick", post = "lamp", from = "StormWall", harbour = "stormwall", fee = 80, look = "Small, quick, has not slept.",
		hello = "“Is it always this quiet out here? How do you bear it?”",
		stats = { lamp = 0.75, waveDamage = 0.92 }, note = "The lantern burns 25% less oil. Waves hurt the hull 8% less.",
		chapters = {
			{ title = "The silence", need = { soundings = 1 }, asks = "One new entry in the log",
				text = "Those born in StormWall hear the storm the way others hear wind. They cannot sleep without it. Wick has taken to lying under the pump." },
			{ title = "A rod for the mast", need = { items = { Bar_Copper = 3 } }, asks = "Bring three copper bars",
				text = "The smiths who keep the city's lightning rods pass the method from parent to child and have refused every offer for it. Wick makes one in an afternoon, humming. “My mother talked in her sleep,” says Wick." },
			{ title = "Weather coming", need = { harbour = "stormwall", soundings = 2 }, asks = "Two more entries, then StormWall",
				text = "The guild knows about the rod. They are waiting on the pier, very polite, with a hammer. They would like it back, or they would like Wick back." },
		},
		paths = {
			a = { label = "“The rod stays. So does Wick.”", text = "They leave. The rod sings in bad weather, and Wick sleeps under it like a child.", stats = { lamp = 0.75, waveDamage = 0.78 } },
			b = { label = "“Give them the rod.”", text = "They break it on the pier, and one of them presses a flask into Wick's hand: oil, the city's own. There is a recipe on the label.", stats = { lamp = 0.45, waveDamage = 0.92, dread = 0.92 } },
		},
	},
	Anselm = {
		name = "Brother Anselm", post = "surgeon", from = "the Viatics", harbour = "hearthholm", fee = 100, look = "Road-mender's back, small neat stitches.",
		hello = "“I kept a road for twenty years. People still found ways to leave it.”",
		stats = { losses = 0.7 }, note = "A blow costs 30% fewer hands.",
		chapters = {
			{ title = "The book of names", need = { soundings = 2 }, asks = "Two new entries in the log",
				text = "He writes down everyone the ship loses: name, town, what they were carrying. He asks you for the ones before his time. You are ashamed of how short your answer is." },
			{ title = "A clean table", need = { gold = 60, items = { Bandage = 5 } }, asks = "Bring five bandages and sixty gold",
				text = "He scrubs the mess table white and forbids anyone to eat at it. The hands object until the first of them is carried to it and walks away again." },
			{ title = "The names read out", need = { harbour = "sirens_end" }, asks = "Put in at Siren's End",
				text = "In Siren's End grief is done at the top of one's voice. Brother Anselm stands on the pier with his book, and has never raised his in his life." },
		},
		paths = {
			a = { label = "“Read them. Loudly.”", text = "He reads until dark. By the end the whole pier is answering. The hands would follow him over the side, and he has asked them not to.", stats = { losses = 0.7, dread = 0.85 } },
			b = { label = "“Read them to the water.”", text = "He kneels and reads them so low that you hear only the sea. His hands are steadier after it than any you have seen.", stats = { losses = 0.45 } },
		},
	},
	Nerise = {
		name = "Nerise of the Cradle", post = "petition", from = "the deep-water clergy", harbour = "sirens_end", fee = 120, look = "Salt-white robe, wet at the hem on dry days.",
		hello = "“I will not ask her for anything. That is why she lets me ask.”",
		stats = { calm = 1.35 }, note = "The Sailor's Petition calms the hands 35% more.",
		chapters = {
			{ title = "Coin, fish and name", need = { soundings = 2 }, asks = "Two new entries in the log",
				text = "The coin is for the crossing and the fish is for courtesy. The name is the part that costs. Nerise has given hers so often that she looks up a moment late when it is called." },
			{ title = "No answer", need = { deep = true }, asks = "Take her out over deep water, out of sight of land",
				text = "She lowers an empty bowl on a line and draws it up full. That is all. “Did she answer?” asks a deckhand. “She did not refuse,” says Nerise, and she is weeping, and very happy." },
			{ title = "What the clergy cannot work out", need = { soundings = 3, items = { PathCoin = 3 } }, asks = "Three more entries, and three Path Coins",
				text = "Centuries of clergy have tried to learn by what rule ships are judged. Nerise has a theory. It fits on one side of a coin. She will show it to you, or she will sink it." },
		},
		paths = {
			a = { label = "“Show me.”", text = "You read it. You wish it were longer. The hands see your face and grow calm, which was perhaps the theory.", stats = { calm = 1.35, dread = 0.82 } },
			b = { label = "“Sink it.”", text = "She lets it go, and the water closes without a ring. Your petitions carry further than they used to.", stats = { calm = 1.8 } },
		},
	},
	Bram = {
		name = "Bram Hollis", post = "cook", from = "Brewham", harbour = "hearthholm", fee = 50, look = "Wide, red, permanently offended.",
		hello = "“I have cooked for worse people. Not many.”",
		stats = { stores = 0.78 }, note = "Stores last 22% longer.",
		chapters = {
			{ title = "Principle", need = { soundings = 1 }, asks = "One new entry in the log",
				text = "Bram mistrusts strangers on principle, and the ship is full of them. He serves them last, he serves them cold, and he knows by the third day who cannot eat onions." },
			{ title = "The small beer", need = { items = { Ration = 4 }, gold = 20 }, asks = "Bring four rations and twenty gold",
				text = "There is a cask behind the flour that is not in your books. By the smell it will be ready on Thursday. By his face you have not seen it." },
			{ title = "Neighbours", need = { harbour = "dalbry", soundings = 1 }, asks = "One more entry, then Dalbry",
				text = "Somebody on the pier calls your crew something. You do not catch the word. Bram does. It takes four people to get the ladle back, and one of them is you." },
		},
		paths = {
			a = { label = "“Open the cask.”", text = "It is the best thing any of you has drunk. There is singing. There is singing the next night as well.", stats = { stores = 0.78, dread = 0.86 } },
			b = { label = "“Double the soup.”", text = "He grumbles for a week and never serves a cold plate again.", stats = { stores = 0.55 } },
		},
	},
} :: { [string]: Officer }

-- Parts for the eight slots any yard can fit. The great parts cut from leviathans (LeviathanItems.Fittings) join them at Siren's End.
Data.PartOrder = { "IronBeak", "DeepKeel", "PaintedEyes", "DrakeSkull", "WaxedSails", "StormCanvas", "IronStrakes", "HidePlating", "RedLantern", "SeamLantern", "AshBowArms", "ShodRudder", "BogOakKeel", "CopperSheath", "WreckBell" }
Data.Parts = {
	IronBeak = { name = "Iron Beak", slot = "ram", stats = { ram = 1.15, speed = 0.99 }, note = "Ramming +15%, speed -1%", yard = "ashenfell", color = "#77706A", icon = "charm", rarity = "uncommon",
		cost = { gold = 110, items = { Bar_Iron = 6 } }, desc = "Volcano-tempered iron over the stem. AshenFell makes them plain and makes them once." },
	DeepKeel = { name = "Deep Keel", slot = "keel", stats = { slopePull = 0.92, accel = 0.98 }, note = "Climbs waves 8% better, gathers way 2% slower", yard = "dalbry", color = "#6B5236", icon = "charm", rarity = "uncommon",
		cost = { gold = 90, items = { ShipTimber = 8, Bar_Lead = 3 } }, desc = "A hand's breadth more oak and a seam of lead. She goes up a sea like something with an opinion." },
	PaintedEyes = { name = "Painted Eyes", slot = "figurehead", stats = { dread = 0.94 }, note = "Dread grows 6% slower", yard = "dalbry", color = "#E9E3D9", icon = "charm", rarity = "common",
		cost = { gold = 35, items = { ShipTimber = 2 } }, desc = "Two eyes on the bow, so that the ship sees the water before the water sees the ship." },
	DrakeSkull = { name = "Salt-drake Skull", slot = "figurehead", stats = { dread = 0.88, ram = 1.05 }, note = "Dread grows 12% slower, ramming +5%", yard = "sirens_end", color = "#B6AE97", icon = "charm", rarity = "rare",
		cost = { gold = 240, items = { WhaleBone = 6, WhaleSinew = 2 } }, desc = "Hunted in the Cradle, boiled in seawater, lashed under the bowsprit. It has seen worse than you will." },
	WaxedSails = { name = "Waxed Sails", slot = "sails", stats = { sailHealth = 1.25 }, note = "Sails 25% tougher", yard = "dalbry", color = "#D9CDB4", icon = "roll", rarity = "uncommon",
		cost = { gold = 80, items = { SailCanvas = 8 } }, desc = "Wool and wax, sewn in long bands. Bolts go through them and leave only holes." },
	StormCanvas = { name = "Storm Canvas", slot = "sails", stats = { speed = 1.04, sailHealth = 1.1 }, note = "Speed +4%, sails 10% tougher", yard = "stormwall", color = "#5F6B73", icon = "roll", rarity = "rare",
		cost = { gold = 220, items = { SailCanvas = 12, Bar_Copper = 2 } }, desc = "Cut by people who have never had a calm day, and see no reason to plan for one." },
	IronStrakes = { name = "Iron Strakes", slot = "plating", stats = { hullHealth = 1.12, speed = 0.97 }, note = "Hull +12%, speed -3%", yard = "ashenfell", color = "#77706A", icon = "charm", rarity = "uncommon",
		cost = { gold = 180, items = { Bar_Iron = 10, ShipTimber = 4 } }, desc = "Bands of iron along the waterline, riveted hot and quenched in the harbour." },
	HidePlating = { name = "Leviathan-hide Skin", slot = "plating", stats = { hullHealth = 1.1, flood = 0.75 }, note = "Hull +10%, leaks run 25% slower", yard = "sirens_end", color = "#39422F", icon = "roll", rarity = "legendary",
		cost = { gold = 260, items = { LeviathanHide = 6, WhaleSinew = 4 } }, desc = "Olive black, stretched wet over the planking. Holes in it close halfway, out of habit." },
	RedLantern = { name = "Red Lantern", slot = "lantern", stats = { dread = 0.88 }, note = "Dread grows 12% slower", yard = "sirens_end", color = "#8F3C3C", icon = "flask", rarity = "uncommon",
		cost = { gold = 95, items = { Bar_Iron = 2, WhaleOil = 3 } }, desc = "A deep-water lantern of Siren's End. The flame is dark red and does not mind being under water." },
	SeamLantern = { name = "Seam-plate Lantern", slot = "lantern", stats = { lamp = 0.5, noise = 0.9, dread = 0.94 }, note = "Burns half the oil, heard 10% less, dread 6% slower", yard = "sirens_end", color = "#A9D6DE", icon = "flask", rarity = "legendary",
		cost = { gold = 280, items = { SeamPlate = 4, Bar_Silver = 2 } }, desc = "Panes cut from her side-plates. Cold light, pale and thin, and it goes on when the oil has not." },
	AshBowArms = { name = "Ash Bow-arms", slot = "bows", stats = { reload = 0.93 }, note = "Loads 7% faster", yard = "dalbry", color = "#A07C50", icon = "roll", rarity = "uncommon",
		cost = { gold = 120, items = { ShipTimber = 6, WhaleSinew = 3 } }, desc = "Limbs of mountain ash over the bone. Lighter to draw, quicker to forgive." },
	ShodRudder = { name = "Iron-shod Rudder", slot = "rudder", stats = { turn = 1.07 }, note = "Turns 7% better", yard = "ashenfell", color = "#5A3B2E", icon = "charm", rarity = "uncommon",
		cost = { gold = 100, items = { Bar_Iron = 4, ShipTimber = 3 } }, desc = "Longer in the blade and shod at the heel. It answers before you have finished asking." },
	-- made from what divers bring up (roblox/diving)
	BogOakKeel = { name = "Bog-oak Keel", slot = "keel", stats = { slopePull = 0.9, waveDamage = 0.92 }, note = "Climbs waves 10% better, 8% less hurt by them", yard = "dalbry", color = "#2E2823", icon = "charm", rarity = "rare",
		cost = { gold = 180, items = { BogOak = 6, Bar_Lead = 3 } }, desc = "Oak that lay in the dark until it turned black and heavy as iron. It has already been sunk, and is done with it." },
	CopperSheath = { name = "Copper Sheathing", slot = "plating", stats = { speed = 1.04, flood = 0.9 }, note = "Speed +4%, leaks run 10% slower", yard = "stormwall", color = "#A8693F", icon = "charm", rarity = "rare",
		cost = { gold = 210, items = { CopperSheathing = 8, Bar_Copper = 2 } }, desc = "Old sheets off old hulls, beaten flat again. Weed finds nothing to hold on to." },
	WreckBell = { name = "Wreck Bell", slot = "figurehead", stats = { dread = 0.84, noise = 1.08 }, note = "Dread grows 16% slower, heard 8% further", yard = "sirens_end", color = "#5F7F72", icon = "charm", rarity = "rare",
		cost = { gold = 260, items = { ShipsBell = 1, WhaleSinew = 2 } }, desc = "Rung for one crew already. Yours would rather hear it than the quiet." },
} :: { [string]: Part }

-- Building stuff for ships, in ItemData's shape. The parts above join them (ShipItems does it).
Data.Items = {
	ShipTimber = { name = "Ship's Timber", kind = "material", rarity = "common", stack = 20, icon = "charm", weight = 4, color = "#6B5236", caption = "Ship material",
		desc = "Seasoned oak, squared and marked with a yard's brand." },
	SailCanvas = { name = "Sailcloth", kind = "material", rarity = "common", stack = 20, icon = "roll", weight = 2, color = "#D9CDB4", caption = "Ship material",
		desc = "Heavy cloth, sold by the bolt. It smells of rain before it has ever been in any." },
	WhaleBone = { name = "Dwarf Whale Bone", kind = "material", rarity = "uncommon", stack = 20, icon = "charm", weight = 5, color = "#B6AE97", caption = "Ship material",
		desc = "Hunted in the Cradle. Siren's End builds its working fleet of it." },
	WhaleSinew = { name = "Whale Sinew", kind = "material", rarity = "uncommon", stack = 20, icon = "roll", weight = 1, color = "#7D7053", caption = "Ship material",
		desc = "Dried, split and twisted. It wants to be short again, which is the whole secret of a rib bow." },
} :: { [string]: any }

return Data
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipStation', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: a player's side of a post that is not the wheel: the prompt beside it, the keys, the view along the bows, the work the post asks for, marks on the sea.
-- Dependencies: ShipClient (through .init), ReplicatedStorage.Ships (Muster, ShipConfig, ShipCrew, ShipGunnery, ShipSim, ShipView), Sea, ElysiumUI.
-- Public: ShipStation.init(client), .start(), .frame(now, dt, ship?, helm), .post() -> id?, .muster() -> the roll?, .on (events from MusterService and ShipService), .leave().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Ships = script.Parent :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipView = require(Ships:WaitForChild("ShipView")) :: any
local ShipCrew = require(Ships:WaitForChild("ShipCrew")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
local Items = (require(ReplicatedStorage:WaitForChild("ItemData")) :: any).Items
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local player = Players.LocalPlayer
local K, C = Enum.KeyCode, UI.Color
local PASS, SINK = Enum.ContextActionResult.Pass, Enum.ContextActionResult.Sink

local CFG = {
	Priority = 2900, -- over walking and fighting, under the wheel
	RopesFirst = 1, -- studs by which the shrouds win from a post that is as near
	Mouse = 0.0032, Pad = 2.4, -- radians per pixel, radians per second: the same as at the wheel
	Level = 0.17, -- level sight is a shot at middle range, as at the wheel
	Behind = 8.5, Above = 8.5, -- where a gunner's eye is, from the post: straight behind, over the head
	Turn = math.rad(58), -- how far a gunner may look to each side of the bows
	TurnCask = math.rad(100), -- and round to either rail with a cask
	Knock = 0.75, -- seconds between two blows of the hammer
	Marks = 8,
	Settle = 0.6, -- seconds without a step after which I am back at the work
}

-- What the keys do at each post: { main, second }. Words of the plate; nil: that key does nothing there.
local WORK: { [string]: { main: string, second: string?, quiet: string } } = {
	sails = { main = "Haul", quiet = "The sails stand well" },
	port = { main = "Loose", second = "Oil bolts", quiet = "Ready" },
	starboard = { main = "Loose", second = "Oil bolts", quiet = "Ready" },
	fore = { main = "Throw", second = "Cut the line", quiet = "Ready" },
	oil = { main = "Roll a cask over", quiet = "Ready" },
	mend = { main = "Strike", quiet = "Hammer, nails and planks lie here" },
	watch = { main = "Call it out", quiet = "Look at a thing on the water and call it out" },
}

local ShipStation = {}
local client: any
local post: string? = nil
local roll: any = nil -- the server's last word on the crew of the ship under my feet
local near: any = nil -- the post I could take
local look = { yaw = 0, pitch = -0.1 }
local haulUntil, orderUntil, knockAt = 0, 0, 0
local order = ""
local plate: any
local steppedAt, overside = -10, false
local settle: (ship: any) -> ()
local cameraWas: Enum.CameraType? = nil
local points = table.create(64, Vector3.zero)
local marks: { any } = {} -- { gui, label, key, x, z, till, ship?, userId? }

local function me(): number
	return player.UserId
end

local function battery(ship: any): string?
	for _, b in post and Muster.Posts[post].batteries or {} do
		if ShipConfig.hull(ship.hull).batteries[b] then
			return b
		end
	end
	return nil
end

---------------------------------------------------------------------- the plate over the action bar

local function buildPlate()
	local screen, gui = UI.screen("ShipPost", 6)
	local box = UI.panel({ Name = "Post", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -140), Size = UDim2.fromOffset(340, 84), Parent = screen }, { plate = true })
	UI.padding(box, 10, 14)
	local title = UI.text("HudValue", "", { Size = UDim2.new(1, 0, 0, 18), Parent = box })
	local line = UI.text("Small", "", { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 20), Parent = box })
	local keys = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 44), Parent = box })
	UI.list(keys, 6, Enum.FillDirection.Horizontal, nil, Enum.VerticalAlignment.Center)
	plate = { gui = gui, box = box, title = title, line = line, keys = keys, shown = "", hints = "" }
	gui.Enabled = false
end

local PAD = { E = "X", LMB = "RT", R = "RB", X = "B" }
local function hints(list: { { string } })
	local gamepad = UI.isGamepad()
	local key = (gamepad and "pad" or "kb")
	for _, h in list do
		key ..= h[1] .. h[2]
	end
	if key == plate.hints then
		return
	end
	plate.hints = key
	for _, child in plate.keys:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for i, h in list do
		if not UI.isTouch() then -- on a phone the buttons carry their names themselves
			UI.keycap(gamepad and PAD[h[1]] or h[1], { LayoutOrder = i * 2, Parent = plate.keys })
		end
		UI.text("HudLabel", h[2], { LayoutOrder = i * 2 + 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), Parent = plate.keys })
	end
end

-- texts change when what they say changes, not every frame
local function show(title: string?, line: string, keys: { { string } }, warn: boolean?)
	plate.gui.Enabled = title ~= nil
	if not title then
		return
	end
	local key = title .. line .. tostring(warn)
	if key ~= plate.shown then
		plate.shown = key
		plate.title.Text, plate.line.Text = title, line
		plate.line.TextColor3 = warn and C.Ink or C.InkSoft
	end
	hints(keys)
end

local function nameOf(userId: number): string
	for _, s in roll and roll.roll or {} do
		if s.id == userId then
			return s.name
		end
	end
	return "Somebody"
end

local function rankOf(): string?
	for _, s in roll and roll.roll or {} do
		if s.id == me() then
			return s.rank
		end
	end
	return nil
end
ShipStation.rank = rankOf

---------------------------------------------------------------------- the work

local function fire(weapon: string?)
	local ship = client.ship()
	local b = ship and battery(ship)
	if b then
		local yaw, pitch = ShipGunnery.aim(ship.hull, b, look.yaw, look.pitch + CFG.Level)
		client.send("fire", b, yaw, pitch, weapon)
	end
end

local function main()
	local now = os.clock()
	if post == "sails" then
		if haulUntil > 0 then
			client.send("haul")
		end
	elseif post == "mend" then
		if now >= knockAt then
			knockAt = now + CFG.Knock
			client.send("stroke")
		end
	elseif post == "watch" then
		local lens = workspace.CurrentCamera
		if lens then
			local v = lens.CFrame.LookVector
			client.send("sight", math.atan2(-v.X, -v.Z))
		end
	else
		fire(nil)
	end
end

local function action(name: string, state: Enum.UserInputState, input: InputObject?): Enum.ContextActionResult
	if not post then
		return PASS
	elseif client.reading() then -- mouse and gamepad belong to the book; the key that opened it shuts it, as at the wheel
		if name ~= "PostBook" or not input or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return PASS
		elseif state == Enum.UserInputState.Begin then
			client.book()
		end
		return SINK
	elseif state == Enum.UserInputState.Begin then
		if name == "PostMain" then
			main()
		elseif name == "PostSecond" then
			if post == "fore" then
				client.send("cut")
			elseif post == "port" or post == "starboard" then
				fire("OilBolt")
			end
		elseif name == "PostLeave" then
			client.send("unpost")
		elseif name == "PostBook" then
			client.book()
		end
	end
	return SINK
end

local ACTIONS: { { any } } = {
	{ "PostMain", "Work", Enum.UserInputType.MouseButton1, K.ButtonR2 }, { "PostSecond", "Second", K.R, K.ButtonR1 },
	{ "PostLeave", "Leave", K.X, K.ButtonB }, { "PostBook", "Crew", K.C, K.ButtonY },
}

local function letGo()
	if not post then
		return
	end
	post, haulUntil, orderUntil = nil, 0, 0
	client.hold(nil)
	for _, a in ACTIONS do
		ContextActionService:UnbindAction(a[1])
	end
	ShipView.hideAim()
	local lens = workspace.CurrentCamera
	if lens and cameraWas then
		lens.CameraType, cameraWas = cameraWas, nil
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

local function take(id: string, ship: any)
	letGo()
	post, steppedAt = id, -10
	local work = WORK[id]
	for _, a in ACTIONS do
		if a[1] ~= "PostSecond" or work.second then
			local touch = UI.isTouch()
			ContextActionService:BindActionAtPriority(a[1], action, touch, CFG.Priority, table.unpack(a, 3))
			if touch then
				ContextActionService:SetTitle(a[1], a[1] == "PostMain" and work.main or a[1] == "PostSecond" and work.second or a[2])
			end
		end
	end
	local b = battery(ship)
	if b then
		look.yaw, look.pitch = ShipGunnery.Facing[b], -0.1
		local lens = workspace.CurrentCamera
		cameraWas = lens and lens.CameraType or Enum.CameraType.Custom
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
end

function ShipStation.leave()
	if post then
		client.send("unpost")
	end
	letGo()
end

function ShipStation.post(): string?
	return post
end

function ShipStation.muster(): any
	return roll
end

-- E beside a post. Whoever is not on the roll asks to be.
local function use(input: InputObject, taken: boolean)
	if taken or post or not near or input.KeyCode ~= K.E and input.KeyCode ~= K.ButtonX then
		return
	end
	if roll and not rankOf() then
		client.send("sign")
	elseif near.id == "helm" then
		client.takeHelm()
	elseif not near.holder then
		client.send("post", near.id)
	end
end

---------------------------------------------------------------------- marks on the sea

local function mark(key: string, text: string, x: number, z: number, seconds: number, shipId: number?, userId: number?)
	local m = nil
	for _, other in marks do
		if other.key == key then
			m = other
		end
	end
	if not m then
		if #marks >= CFG.Marks then
			m = table.remove(marks, 1) -- the oldest makes room
		else
			local anchor = Instance.new("Attachment")
			local gui = Instance.new("BillboardGui")
			gui.Name, gui.Size, gui.AlwaysOnTop, gui.LightInfluence = "ShipMark", UDim2.fromOffset(260, 40), true, 0
			gui.Adornee, gui.ResetOnSpawn = anchor, false
			local label = UI.text("HudValue", "", { Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Center, Parent = gui })
			local far = UI.text("HudLabel", "", {
				Size = UDim2.fromOffset(74, 16), Position = UDim2.new(0.5, -37, 0, 20), TextXAlignment = Enum.TextXAlignment.Center,
				BackgroundColor3 = UI.Color.HudPlate, BackgroundTransparency = 0.35, Parent = gui, -- readable on bright foam
			})
			UI.halo(label)
			anchor.Parent = workspace.Terrain
			gui.Parent = player:WaitForChild("PlayerGui")
			m = { anchor = anchor, gui = gui, label = label, far = far }
		end
		table.insert(marks, m)
	end
	m.key, m.x, m.z, m.ship, m.userId = key, x, z, shipId, userId
	m.till = workspace:GetServerTimeNow() + seconds
	m.label.Text, m.gui.Enabled, m.told = text, true, nil
end

local function drop(m: any)
	m.gui:Destroy()
	m.anchor:Destroy()
end

local function drawMarks(now: number)
	local lens = workspace.CurrentCamera
	for i = #marks, 1, -1 do
		local m = marks[i]
		local ship = m.ship and client.byId(m.ship)
		local other = m.userId and Players:GetPlayerByUserId(m.userId)
		local root = other and other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if now > m.till or m.userId and not root then
			drop(m)
			table.remove(marks, i)
		else
			if ship then
				m.x, m.z = ship.predict.pose.x, ship.predict.pose.z
			elseif root then
				m.x, m.z = root.Position.X, root.Position.Z
			end
			-- over somebody in the water it follows the body, also when they dive
			local at = root and root.Position + Vector3.new(0, 5, 0) or Vector3.new(m.x, Sea.height(m.x, m.z, now) + 34, m.z)
			m.anchor.WorldPosition = at
			local far = lens and math.round((at - lens.CFrame.Position).Magnitude / 10) * 10 or 0
			if far ~= m.told then
				m.told = far
				m.far.Text = far .. " studs"
			end
		end
	end
end

---------------------------------------------------------------------- what the server says

local on: { [string]: (...any) -> () } = {}
ShipStation.on = on

function on.muster(now: any)
	roll = now
	local ship = client.ship()
	if ship and now then
		ship.crew:held(now.at) -- also for somebody who came aboard after the posts were dealt out
	end
	local mine: string? = nil
	for id, userId in now and now.at or {} do
		if userId == me() and id ~= "helm" then
			mine = id
		end
	end
	if mine ~= post then
		if mine and ship then
			take(mine, ship)
		else
			letGo()
		end
	end
	if client.changed then
		client.changed()
	end
end

function on.posts(shipId: number, at: { [string]: number })
	local ship = client.byId(shipId)
	if ship then
		ship.crew:held(at)
	end
end

function on.word(title: string, text: string, warn: boolean)
	UI.toast("On deck", title, text, warn and "warn" or nil, 5)
end

function on.order(kind: string, what: any)
	local now = workspace:GetServerTimeNow()
	if kind == "haul" then
		haulUntil = now + what
	elseif kind == "hauled" then
		haulUntil = 0
		if what == "late" then
			order, orderUntil = "The hands hauled for you", now + 3
		end
	elseif kind == "loose" then
		order, orderUntil = "The captain calls for a volley", now + 3
	elseif kind == "sail" then
		order, orderUntil = "The captain calls: " .. string.lower(what), now + 4
	elseif kind == "mend" then
		order, orderUntil = "The captain wants her mended", now + 6
	elseif kind == "post" then
		UI.toast("Orders", "The captain sends you", Muster.Posts[what].name .. ". " .. Muster.Posts[what].does, nil, 6)
	end
end

function on.sighted(key: string, name: string, x: number, z: number, where: string, by: string?, warn: boolean, shipId: number?)
	mark(key, name, x, z, Muster.Rules.MarkLives, shipId, nil)
	UI.toast("Lookout", name .. ", " .. where, (by or "The lookout") .. " calls it out.", warn and "warn" or nil, 5)
end

-- dive: they went on purpose (the attribute SeaDive of the diving code)
function on.overboard(userId: number, name: string, where: string, dive: boolean?)
	mark("p" .. userId, name, 0, 0, 180, nil, userId)
	if dive then
		UI.toast("Overboard", name .. " goes down", "The mark shows where. Lie still for them.", nil, 5)
		return
	end
	UI.toast("Overboard", name .. " is overboard", "They are " .. where .. ". Take the way off her and let them climb.", "warn", 7)
end

function on.share(items: { [string]: number })
	local out = {}
	for id, n in items do
		table.insert(out, n .. " " .. (Items[id] and Items[id].name or id))
	end
	table.sort(out)
	UI.toast("Prize", "Your share", table.concat(out, ", "), nil, 7)
end

function on.signing(userId: number, name: string)
	if client.signing then
		client.signing(userId, name)
	end
end

---------------------------------------------------------------------- one frame

local function aimCamera(ship: any, dt: number)
	local lens = workspace.CurrentCamera
	local b = battery(ship)
	if not lens or not b then
		return
	end
	local busy = client.reading()
	local free = busy or Players.LocalPlayer:GetAttribute("MenuOpen") == true
	UserInputService.MouseBehavior = free and Enum.MouseBehavior.Default or Enum.MouseBehavior.LockCenter
	if not busy then
		local d = client.lookDelta()
		local lx, ly = 0, 0
		for _, pad in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if pad.KeyCode == K.Thumbstick2 and pad.Position.Magnitude > 0.15 then
				lx, ly = pad.Position.X, pad.Position.Y
			end
		end
		look.yaw -= d.X * CFG.Mouse + lx * CFG.Pad * dt
		look.pitch = math.clamp(look.pitch - d.Y * CFG.Mouse + ly * CFG.Pad * 0.6 * dt, -0.6, 0.35)
	end
	local w = ShipConfig.weapon(ShipConfig.hull(ship.hull).batteries[b].weapon)
	local face, turn = ShipGunnery.Facing[b], w.kind == "drop" and CFG.TurnCask or CFG.Turn
	look.yaw = math.clamp(look.yaw, face - turn, face + turn)
	local place, pose = Muster.post(ship.hull, post), ship.predict.pose
	-- the eye goes with the deck, the sight stays level: the ship rolls under the gunner
	local sin, cos = math.sin(look.yaw), math.cos(look.yaw)
	local x, y, z = ShipSim.toWorld(pose, place.x + sin * CFG.Behind, place.y + CFG.Above, place.z + cos * CFG.Behind)
	lens.CameraType = Enum.CameraType.Scriptable
	lens.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, pose.yaw + look.yaw, 0) * CFrame.Angles(look.pitch, 0, pose.roll * 0.15)
	local n = ShipGunnery.preview(ship.predict.sim, b, look.yaw, look.pitch + CFG.Level, Sea.height, points, Vector3.new)
	ShipView.aim(points, n, workspace:GetServerTimeNow() >= client.readyAt(b))
end

local function plateOf(ship: any, now: number)
	local work = WORK[post :: string]
	local line, warn = work.quiet, false
	local b = battery(ship)
	if post == "sails" and haulUntil > 0 then
		line, warn = "The wind shifts. Haul", true
	elseif post == "mend" and ship.health >= ship.maxHealth * 0.7 then
		line = "Sound enough. The rest needs a yard"
	elseif b then
		local left = client.readyAt(b) - now
		if left > 0 then
			line = ("Loading %d"):format(math.ceil(left))
		end
	end
	if now < orderUntil then
		line, warn = order, true
	end
	local keys = { { "LMB", work.main } }
	if work.second then
		table.insert(keys, { "R", work.second })
	end
	table.insert(keys, { "X", "Leave" })
	show(Muster.Posts[post :: string].name, line, keys, warn)
end

-- One key does one thing: where shrouds (Rigging's prompt) and a post are both in reach, the nearer one answers. How far the offered ropes are, or nil.
local function ropes(at: Vector3): (number?, ProximityPrompt?)
	local foot = workspace:FindFirstChild("ShroudFoot")
	local climb = foot and foot:IsA("BasePart") and foot:FindFirstChildOfClass("ProximityPrompt")
	return if climb then (((foot :: BasePart).Position - at) * Vector3.new(1, 0, 1)).Magnitude - CFG.RopesFirst else nil, climb or nil
end

local function promptOf(ship: any)
	near = nil
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then
		return show(nil, "", {})
	end
	local x, _, z = ShipSim.toShip(ship.predict.pose, r.Position.X, r.Position.Y, r.Position.Z)
	local place = Muster.nearest(ship.hull, x, z, Muster.Rules.Reach)
	local far, climb = ropes(r.Position)
	if (char :: Model):GetAttribute("Traverse") or far and place and far < math.sqrt((place.x - x) ^ 2 + (place.z - z) ^ 2) then
		place = nil
	end
	if climb then
		climb.Enabled = place == nil
	end
	if not place then
		return show(nil, "", {})
	end
	local title = Muster.name(ship.hull, place.id)
	local def, holder = Muster.Posts[place.id], roll and roll.at[place.id]
	near = { id = place.id, holder = holder } :: any
	if not roll then
		near.id = "helm" -- a ship without a roll has only her wheel
		if place.id ~= "helm" then
			near = nil
			return show(nil, "", {})
		end
		return show(title, "", { { "E", "Take it" } })
	elseif not rankOf() then
		return show(title, "You are not one of this crew.", { { "E", "Ask to sign on" } })
	elseif holder and not (place.id == "helm" and roll.captain == me()) then
		return show(title, nameOf(holder) .. " stands here.", {})
	elseif def.mate and rankOf() == "hand" then
		near = nil
		return show(title, "For the captain and the mate.", {})
	end
	return show(title, def.does, { { "E", holder and "Take it back" or "Take the post" } })
end

-- To work is to stand at the post: whoever takes one walks the last steps by themselves, and any step of their own lets them go again.
-- A gunner sees along the bow and has no steps to take.
function settle(ship: any)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local place = Muster.post(ship.hull, post :: string)
	if not r or not place then
		return
	end
	if not battery(ship) and hum and hum.MoveDirection.Magnitude > 0.2 then
		client.hold(nil)
		steppedAt = workspace:GetServerTimeNow()
	elseif workspace:GetServerTimeNow() - steppedAt > CFG.Settle then
		local x, _, z = ShipSim.toShip(ship.predict.pose, r.Position.X, r.Position.Y, r.Position.Z)
		if (x - place.x) ^ 2 + (z - place.z) ^ 2 < Muster.Rules.Reach ^ 2 then
			client.hold(place.x, place.y, place.z, place.yaw)
		end
	end
end

-- ship: the one under my feet, or nil. helm: I am at the wheel, which has its own plate.
function ShipStation.frame(now: number, dt: number, ship: any, helm: boolean)
	drawMarks(now)
	if ship and post == "mend" then
		local stage = client.stage(ship)
		if stage then -- over the side, beside the hired hand
			client.hold(stage.x, stage.y, stage.z + ShipCrew.Apart, stage.side * math.pi / 2, true)
			overside = true
		else
			if overside then
				client.hold(nil)
			end
			overside = false
			settle(ship)
		end
	elseif ship and post then
		settle(ship)
	end
	if not ship then
		if post then
			letGo()
		end
		near = nil
		show(nil, "", {})
	elseif helm or client.reading() then
		near = nil
		show(nil, "", {})
		if post then
			aimCamera(ship, dt)
		end
	elseif post then
		if haulUntil > 0 and now > haulUntil + 12 then
			haulUntil = 0
		end
		plateOf(ship, now)
		aimCamera(ship, dt)
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local _, climb = ropes(if r then r.Position else Vector3.zero)
		if climb then
			climb.Enabled = false -- who holds a post leaves it first
		end
	else
		promptOf(ship)
	end
end

function ShipStation.init(api: any)
	client = api
end

function ShipStation.start()
	buildPlate()
	UserInputService.InputBegan:Connect(use)
end

return ShipStation
]=] })
table.insert(NEW, { path = 'ServerScriptService.ShipSailors', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: who the hired hands are and what they wear: ten people in the game's own bodies, hair and clothes, built once on the server like every other person of the world and laid out for all clients to copy.
-- Dependencies: NpcService.figure (bodies, clothes, hair), SailorData, SailorPose (who hangs on which joint). No uploads: every sheet and mesh named here is in the place already; one that is not is left off.
-- Public: ShipSailors.start() (yields; once), .People -> { [who] = { race, look, outfit, own } }. Result: ReplicatedStorage.ShipSailors[who], a Model whose parts carry Joint, Rest and Trim (ShipFigures reads them).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Ships = ReplicatedStorage:WaitForChild("Ships")
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any

local CFG = {
	Folder = "ShipSailors",
	After = 12, -- seconds after the start: the towns are built first
	Apart = 0.5, -- seconds between two of them
	Tries = 20, -- times NpcService is asked whether it is ready, five seconds apart
	Outfit = "wayfarer", -- shirt and trousers without belt or boots: the drawn clothes below take their place
}

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local SHOES = { { model = "NpcShoe", part = "LeftFoot" }, { model = "NpcShoe", part = "RightFoot" } }
local function with(...: any): { any }
	local all = table.clone(SHOES)
	for _, piece in { ... } do
		table.insert(all, piece)
	end
	return all
end

local ShipSailors = {}

-- Each has one thing you know them by across a deck; nobody wears the sign of a town's family or of a person with a name.
ShipSailors.People = {
	SeWright = { race = "Dwarf", look = { face = "Keen", skin = 3, brow = 2, hair = "SlickBack", hairDye = 10, beard = "OnePlait", beardDye = 10 }, -- the carpenter
		own = { drawn = { shirt = "ShipwrightRig", legs = "LeatherBreeches", legsDye = hex("a08c74") }, gear = with({ model = "NpcPaverBelt", part = "LowerTorso" }) } },
	SeCaller = { race = "Human", look = { face = "Weary", skin = 3, brow = 5, hair = "SidePart", hairDye = 10, beard = "Full", beardDye = 10 }, -- the lookout, in an oilskin of the Stormwall
		own = { drawn = { shirt = "StormwallOilskin", legs = "ClothTrousers", legsDye = hex("5a5348") }, gear = with({ model = "NpcAuSweepCap", part = "Head" }) } },
	SeMender = { race = "Human", look = { face = "Gentle", skin = 5, brow = 5, hair = "Balding", hairDye = 12, beard = "Boxed", beardDye = 12 },
		own = { drawn = { shirt = "TownLinenShirt", shirtDye = hex("c9b993"), legs = "DeckSlops" }, gear = with() } },
	BoatAesir = { race = "Aesir", look = { face = "Steady", skin = 1, brow = 2, hair = "LowTied", hairDye = 8, beard = "Full", beardDye = 8 }, -- the one on the halyards
		own = { drawn = { shirt = "DeckhandStripes", legs = "ClothTrousers", legsDye = hex("5a5348") }, gear = with({ model = "NpcFisherCap", part = "Head" }) } },
	BoatWoman = { race = "Human", look = { body = "Female", face = "Bright", skin = 6, brow = 1, hair = "SlickBack", hairDye = 2 },
		own = { drawn = { shirt = "TownWoolShirt", shirtDye = hex("4e6a78"), legs = "ClothTrousers", legsDye = hex("6e6252") }, gear = with({ model = "NpcFisherBelt", part = "LowerTorso", apron = true }) } },
	BoatCaptain = { race = "Human", look = { body = "Female", face = "Stern", skin = 2, brow = 3, hair = "LowTied", hairDye = 3 }, -- the mate beside the wheel
		own = { drawn = { shirt = "CaptainsCoat", legs = "LeatherBreeches", legsDye = hex("6a5848") }, gear = with() } },
	BayMender = { race = "Human", look = { body = "Female", face = "Keen", skin = 4, brow = 3, hair = "LowBun", hairDye = 3 }, -- the one with the lamp
		own = { drawn = { shirt = "TownLinenShirt", shirtDye = hex("9fb0a8"), legs = "DeckSlops" }, gear = with({ model = "NpcSefaScarf", part = "Head" }) } },
	Fisher = { race = "Human", look = { face = "Steady", skin = 5, brow = 1, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 },
		own = { drawn = { shirt = "JumperShirt", legs = "JumperLegs" }, gear = with({ model = "NpcFisherBelt", part = "LowerTorso", apron = true }) } },
	DeckOrc = { race = "Orc", look = { face = "Proud", skin = 2, brow = 1, hair = "NapeTail", hairDye = 2 },
		own = { drawn = { shirt = "LinenShirt", shirtDye = hex("c8b48c"), legs = "SmockLegs", legsDye = hex("d8ccb4") }, gear = with({ model = "NpcPaverBelt", part = "LowerTorso" }) } },
	DeckTiefling = { race = "Tiefling", look = { body = "Female", face = "Sly", skin = 3, brow = 2, hair = "Pixie", hairDye = 5 },
		own = { drawn = { shirt = "NoNameWaistcoat", legs = "DeckSlops", legsDye = hex("a89a84") }, gear = with() } },
} :: { [string]: any }

-- Which piece of SailorPose a limb of the game's body is.
local LIMBS: { [string]: string } = { LowerTorso = "LowerTorso", UpperTorso = "UpperTorso", Head = "Head" }
for side, k in { Left = "L", Right = "R" } do
	for _, limb in { "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" } do
		LIMBS[side .. limb] = limb .. k
	end
end

-- From a part that is fastened to the body, the limb that carries it.
local function carriers(rig: Model): { [BasePart]: string }
	local next: { [BasePart]: { BasePart } } = {}
	local function join(a: Instance?, b: Instance?)
		if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
			next[a], next[b] = next[a] or {}, next[b] or {}
			table.insert(next[a], b)
			table.insert(next[b], a)
		end
	end
	local carried: { [BasePart]: string } = {}
	local open: { BasePart } = {}
	for _, d in rig:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") then
			join((d :: any).Part0, (d :: any).Part1)
		elseif d:IsA("RigidConstraint") or d:IsA("AnimationConstraint") then
			local a, b = (d :: any).Attachment0, (d :: any).Attachment1
			join(a and a.Parent, b and b.Parent)
		elseif d:IsA("BasePart") and d.Parent == rig and LIMBS[d.Name] then
			carried[d] = LIMBS[d.Name]
			table.insert(open, d)
		end
	end
	while #open > 0 do
		local part = table.remove(open, 1) :: BasePart
		for _, other in next[part] or {} do
			if not carried[other] and other.Name ~= "HumanoidRootPart" then
				carried[other] = carried[part]
				table.insert(open, other)
			end
		end
	end
	return carried
end

local function under(part: Instance, rig: Model, name: string): boolean
	local at = part.Parent
	while at and at ~= rig do
		if at.Name == name then
			return true
		end
		at = at.Parent
	end
	return false
end

-- A living figure turned into pieces that lie still until a client moves them: no joints, no scripts, nothing for physics, sway or cloth to find.
function ShipSailors.lay(rig: Model, who: string): Model
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	local sole = math.huge
	local carried = carriers(rig)
	for part, piece in carried do
		if string.find(piece, "Foot", 1, true) and part.Parent == rig then
			sole = math.min(sole, root.CFrame:PointToObjectSpace(part.Position).Y - part.Size.Y / 2)
		end
	end
	local feet = root.CFrame * CFrame.new(0, sole, 0)
	local lie: { { any } } = {}
	for part, piece in carried do
		table.insert(lie, { part, piece, feet:ToObjectSpace(part.CFrame) })
	end
	for _, d in rig:GetDescendants() do
		for _, tag in CollectionService:GetTags(d) do
			CollectionService:RemoveTag(d, tag)
		end
		if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") or d:IsA("LuaSourceContainer") or d:IsA("Attachment") or d:IsA("Animator") or d:IsA("Sound") or d:IsA("ParticleEmitter") then
			d:Destroy()
		elseif d:IsA("BasePart") and not carried[d] then
			d:Destroy()
		end
	end
	for _, l in lie do
		local part, piece, rest = l[1] :: BasePart, l[2] :: string, l[3] :: CFrame
		local joint, at = SailorPose.hang(who, piece)
		local limb = part.Parent == rig and LIMBS[part.Name] ~= nil
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = true, false, false, false, true
		part.CastShadow = limb and part.Name ~= "LeftHand" and part.Name ~= "RightHand"
		part.CFrame = rest
		part:SetAttribute("Joint", joint)
		part:SetAttribute("Rest", CFrame.new(-at) * rest)
		part:SetAttribute("Trim", not limb and piece ~= "Head") -- belts, shoes, aprons: seen from near only
	end
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then -- it stays for the drawn clothes, and does nothing else
		hum.RequiresNeck, hum.BreakJointsOnDeath, hum.EvaluateStateMachine = false, false, false
		hum.DisplayDistanceType, hum.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.PlatformStand = true
	end
	rig.PrimaryPart = nil
	rig:SetAttribute("Parts", #lie) -- a client waits until all of them have arrived,
	rig:SetAttribute("All", #rig:GetDescendants()) -- and a while for everything they wear
	rig.Name = who
	return rig
end

local started = false
function ShipSailors.start()
	if started then
		return
	end
	started = true
	local npc = ServerScriptService:FindFirstChild("NpcService")
	if not npc then
		warn("ShipSailors: no NpcService in this place, the hired hands stay plain")
		return
	end
	local NpcService = require(npc) :: any
	local folder = Instance.new("Folder")
	folder.Name = CFG.Folder
	folder.Parent = ReplicatedStorage
	task.wait(CFG.After)
	local tries = 0
	while not (NpcService.figure and NpcService.ready()) do
		tries += 1
		if not NpcService.figure or tries > CFG.Tries then
			warn("ShipSailors: NpcService cannot build figures here, the hired hands stay plain")
			return
		end
		task.wait(5)
	end
	for who, p in ShipSailors.People do
		local ok, rig = pcall(NpcService.figure, "ship_" .. who, p.race, p.look, CFG.Outfit, p.own)
		if ok and rig then
			ShipSailors.lay(rig, who).Parent = folder
		else
			warn("ShipSailors: " .. who .. " stays plain: " .. tostring(rig))
		end
		task.wait(CFG.Apart)
	end
end

return ShipSailors
]=] })
table.insert(NEW, { path = 'ServerScriptService.ShipServer', class = 'Script', source = [=[
--!strict
-- Purpose: starts the ships and their companies on the server.
-- Dependencies: ServerScriptService (ShipService, MusterService, CompanyService, ShipSailors).
-- Public: none.
local ServerScriptService = game:GetService("ServerScriptService")
require(ServerScriptService:WaitForChild("ShipService")).start()
require(ServerScriptService:WaitForChild("MusterService")).start()
require(ServerScriptService:WaitForChild("CompanyService")).start()
task.spawn(require(ServerScriptService:WaitForChild("ShipSailors")).start) -- the hired hands' bodies: they take their time, nothing waits for them
]=] })
local BASE = { ['ReplicatedStorage.Ships.DeckWash'] = 6993, ['ReplicatedStorage.Ships.ShipConfig'] = 50694, ['ReplicatedStorage.Ships.ShipDeck'] = 12461, ['ReplicatedStorage.Ships.SailorData'] = 4884, ['ReplicatedStorage.Ships.SailorPose'] = 36258, ['ReplicatedStorage.Ships.ShipCrew'] = 36532, ['ReplicatedStorage.Ships.ShipView'] = 40526, ['ReplicatedStorage.Ships.ShipClient'] = 40148, ['ReplicatedStorage.Ships.Muster'] = 17337, ['ReplicatedStorage.Ships.CompanyData'] = 34771, ['ReplicatedStorage.Ships.ShipStation'] = 20476, ['ServerScriptService.ShipServer'] = 441 }
for _, n in ipairs(NEW) do local s = find(n.path) local src = s and s.Source:gsub("\r\n", "\n") assert(not src or src == n.source or #src == BASE[n.path], n.path .. " has changed since this installer was made, nothing was changed") end
table.insert(PATCHES, { path = 'ServerScriptService.NpcService', hunks = { { [=[
function N.start()
	reg = Quests.registry()
]=], [=[
-- [ElysiumShips] A dressed body for whoever shows people of their own (ShipSailors). Yields; nil on failure.
-- own = { drawn = as in NpcOutfits.drawn, gear = as in NpcOutfits.gear }. Not before ready().
function N.ready(): boolean
	return reg ~= nil
end

function N.figure(id: string, race: string, look: any, outfit: string, own: any): Model?
	reg.drawn[id], reg.gear[id] = own.drawn, own.gear
	return buildRig(id, race, look, outfit)
end

function N.start()
	reg = Quests.registry()
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
require(game:GetService("ServerScriptService"):WaitForChild("SeaFavourService")).init({ current = current, notify = notify }) -- [ElysiumLeviathans]
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
require(game:GetService("ServerScriptService"):WaitForChild("CompanyService")).init({ current = current, notify = notify }) -- [ElysiumShips]
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
require(game:GetService("ServerScriptService"):WaitForChild("CompanyService")).init({ current = current, notify = notify }) -- [ElysiumShips]
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
]=], [=[
require(game:GetService("ServerScriptService"):WaitForChild("SeaFavourService")).init({ current = current, notify = notify }) -- [ElysiumLeviathans]
require(game:GetService("ServerScriptService"):WaitForChild("CompanyService")).init({ current = current, notify = notify }) -- [ElysiumShips]
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ItemData', hunks = { { [=[
 do Items[id] = def end
		end
	end
end

-- [ElysiumDiving] what the seabed gives and what a diver wears (ReplicatedStorage.Diving.DiveItems)
do
	local set = script.Parent:WaitForChild("Diving", 5)
	local m = set and set:FindFirstChild("DiveItems")
	if m then
		local ok, D = pcall(require, m)
		if ok and type(D) == "table" then
			for id, def in pairs(D.Items) do Items[id] = def end
		end
	end
end -- [ElysiumDiving] end

-- [ElysiumShips] ship materials and ship parts (ReplicatedStorage.Ships.ShipItems)
local ships = script.Parent:FindFirstChild("Ships")
local shipItems = ships and ships:FindFirstChild("ShipItems")
if shipItems then
	for id, def in require(shipItems).Items do
		Items[id] = def
	end
end
-- [ElysiumShips] end

-- [ElysiumDiving] what the seabed gives and what a diver wears (ReplicatedStorage.Diving.DiveItems)
do
	local set = script.Parent:WaitForChild("Diving", 5)
	local m = set and set:FindFirstChild("DiveItems")
	if m then
		local ok, D = pcall(require, m)
		if ok and type(D) == "table" then
			for id, def in pairs(D.Items) do Items[id] = def end
		end
	end
end -- [ElysiumDiving] end

-- [ElysiumShips] ship materials and ship parts (ReplicatedStorage.Ships.ShipItems)
local ships = script.Parent:FindFirstChild("Ships")
local shipItems = ships and ships:FindFirstChild("ShipItems")
if shipItems then
	for id, def in require(shipItems).Items do
		Items[id] = def
	end
end
-- [ElysiumShips] end

-- [ElysiumDiving] what the seabed gives and what a diver wears (ReplicatedStorage.Diving.DiveItems)
do
	local set = script.Parent:WaitForChild("Diving", 5)
	local m = set and set:FindFirstChild("DiveItems")
	if m then
		local ok, D = pcall(require, m)
		if ok and type(D) == "table" then
			for id, def in pairs(D.Items) do Items[id] = def end
		end
	end
end -- [ElysiumDiving] end

]=], [=[
 do Items[id] = def end
		end
	end
end

-- [ElysiumShips] ship materials and ship parts (ReplicatedStorage.Ships.ShipItems)
local ships = script.Parent:FindFirstChild("Ships")
local shipItems = ships and ships:FindFirstChild("ShipItems")
if shipItems then
	for id, def in require(shipItems).Items do
		Items[id] = def
	end
end
-- [ElysiumShips] end

-- [ElysiumDiving] what the seabed gives and what a diver wears (ReplicatedStorage.Diving.DiveItems)
do
	local set = script.Parent:WaitForChild("Diving", 5)
	local m = set and set:FindFirstChild("DiveItems")
	if m then
		local ok, D = pcall(require, m)
		if ok and type(D) == "table" then
			for id, def in pairs(D.Items) do Items[id] = def end
		end
	end
end -- [ElysiumDiving] end

]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
ll while riding)", kb = { K.X }, pad = { K.ButtonB } },
	},
	{ -- [ElysiumDiving]
		name = "Swimming and diving",
		{ text = "Swim where you look", kb = { K.W, K.A, K.S, K.D }, pad = { "Left stick" } },
		{ text = "Up; out of the water at a ledge or a ship's side", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Down: a duck dive from the surface", kb = { K.C }, pad = { K.ButtonB } },
		{ text = "Strong strokes, which use breath", kb = { K.LeftControl }, pad = { K.ButtonL3 } },
		{ text = "Kick: one burst of speed", kb = { K.Q }, pad = { K.ButtonX } },
	}, -- [ElysiumDiving] end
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
		{ text = "The ship's book: crew, hold, parts, log", kb = { K.C }, pad = { K.ButtonY } },
		{ text = "Hands to repairs, or back", kb = { K.T }, pad = { K.DPadLeft } },
		{ text = "Light the lantern, or put it out", kb = { K.L }, pad = { K.DPadRight } },
	},
	{ -- [ElysiumShips]
		name = "At a post on a ship",
		{ text = "Take the post you stand at, or ask to sign on", kb = { K.E }, pad = { K.ButtonX } },
		{ text = "The work: loose, haul, strike, throw, call it out", kb = { "LMB" }, pad = { K.ButtonR2 } },
		{ text = "Oil bolts at the bows; cut the harpoon's line", kb = { K.R }, pad = { K.ButtonR1 } },
		{ text = "Look along the bows", kb = { "Mouse" }, pad = { "Right stick" } },
		{ text = "Leave the post", kb = { K.X }, pad = { K.ButtonB } },
		{ text = "Captain: take somebody on, or not", kb = { K.Y, K.N }, pad = { "In the ship's book" } },
	},
	{ -- [ElysiumDiving]
		name = "Swimming and diving",
		{ text = "Swim where you look", kb = { K.W, K.A, K.S, K.D }, pad = { "Left stick" } },
		{ text = "Up; out of the water at a ledge or a ship's side", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Down: a duck dive from the surface", kb = { K.C }, pad = { K.ButtonB } },
		{ text = "Strong strokes, which use breath", kb = { K.LeftControl }, pad = { K.ButtonL3 } },
		{ text = "Kick: one burst of speed", kb = { K.Q }, pad = { K.ButtonX } },
	}, -- [ElysiumDiving] end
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
		{ text = "The ship's book: crew, hold, parts, log", kb = { K.C }, pad = { K.ButtonY } },
		{ text = "Hands to repairs, or back", kb = { K.T }, pad = { K.DPadLeft } },
		{ text = "Light the lantern, or put it out", kb = { K.L }, pad = { K.DPadRight } },
	},
	{ -- [ElysiumShips]
		name = "At a post on a ship",
		{ text = "Take the post you stand at, or ask to sign on", kb = { K.E }, pad = { K.ButtonX } },
		{ text = "The work: loose, haul, strike, throw, call it out", kb = { "LMB" }, pad = { K.ButtonR2 } },
		{ text = "Oil bolts at the bows; cut the harpoon's line", kb = { K.R }, pad = { K.ButtonR1 } },
		{ text = "Look along the bows", kb = { "Mouse" }, pad = { "Right stick" } },
		{ text = "Leave the post", kb = { K.X }, pad = { K.ButtonB } },
		{ text = "Captain: take somebody on, or not", kb = { K.Y, K.N }, pad = { "In the ship's book" } },
	},
	{ -- [ElysiumDiving]
		name = "Swimming and diving",
		{ text = "Swim where you look", kb = { K.W, K.A, K.S, K.D }, pad = { "Left stick" } },
		{ text = "Up; out of the water at a ledge or a ship's side", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Down: a duck dive from the surface", kb = { K.C }, pad = { K.ButtonB } },
		{ text = "Strong strokes, which use breath", kb = { K.LeftControl }, pad = { K.ButtonL3 } },
		{ text = "Kick: one burst of speed", kb = { K.Q }, pad = { K.ButtonX } },
	}, -- [ElysiumDiving] end
]=], [=[
ll while riding)", kb = { K.X }, pad = { K.ButtonB } },
	},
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
		{ text = "The ship's book: crew, hold, parts, log", kb = { K.C }, pad = { K.ButtonY } },
		{ text = "Hands to repairs, or back", kb = { K.T }, pad = { K.DPadLeft } },
		{ text = "Light the lantern, or put it out", kb = { K.L }, pad = { K.DPadRight } },
	},
	{ -- [ElysiumShips]
		name = "At a post on a ship",
		{ text = "Take the post you stand at, or ask to sign on", kb = { K.E }, pad = { K.ButtonX } },
		{ text = "The work: loose, haul, strike, throw, call it out", kb = { "LMB" }, pad = { K.ButtonR2 } },
		{ text = "Oil bolts at the bows; cut the harpoon's line", kb = { K.R }, pad = { K.ButtonR1 } },
		{ text = "Look along the bows", kb = { "Mouse" }, pad = { "Right stick" } },
		{ text = "Leave the post", kb = { K.X }, pad = { K.ButtonB } },
		{ text = "Captain: take somebody on, or not", kb = { K.Y, K.N }, pad = { "In the ship's book" } },
	},
	{ -- [ElysiumDiving]
		name = "Swimming and diving",
		{ text = "Swim where you look", kb = { K.W, K.A, K.S, K.D }, pad = { "Left stick" } },
		{ text = "Up; out of the water at a ledge or a ship's side", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Down: a duck dive from the surface", kb = { K.C }, pad = { K.ButtonB } },
		{ text = "Strong strokes, which use breath", kb = { K.LeftControl }, pad = { K.ButtonL3 } },
		{ text = "Kick: one burst of speed", kb = { K.Q }, pad = { K.ButtonX } },
	}, -- [ElysiumDiving] end
]=] } } })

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
local backup = ServerStorage:FindFirstChild("ShipCrewsInstallBackup") or Instance.new("Folder")
backup.Name = "ShipCrewsInstallBackup"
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
	if s and s.Source ~= n.source and not backup:FindFirstChild(n.path) then -- what stood there goes into the backup too
		local copy = s:Clone()
		copy.Name = n.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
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
local rv = ServerStorage:FindFirstChild("ShipCrewsInstallReport") or Instance.new("StringValue")
rv.Name = "ShipCrewsInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[ShipCrewsInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


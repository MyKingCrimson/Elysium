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
	batteries: { [string]: { weapon: string, count: number, from: number, to: number, y: number } },
	weakPoints: { Vec }, sections: { Box }, beachable: boolean, oars: number, craftable: boolean,
	net: { Vec }?, -- the two ends of the boom a net swings from
	rowed: boolean?, -- oars instead of sails: no wind, no mast to lose, no cloth to tear
	sit: number?, -- how deep she rides, where Sim.Sit would put a small boat's boards under water
	bank: Bank?, -- a sailing ship's oars
	oarlock: Vec?, tiller: Vec?, -- the place the oars turn on (starboard; port is its mirror), and the place of the tiller's post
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
	AirWeight = 0.5, -- how much heavier she falls with her whole hull out of the water: she leaps off a crest, but never hangs above it
	Deep = 8, DeepFrom = 1.25, -- extra damping against sinking further once her points sit this many drafts deep: decks take spray, never a sea
	Buoyancy = 1.0, -- 1 = the hull carries exactly its own weight
	Sit = 0.43, -- how far below its drawn waterline a hull rides, as a share of its draft: the stern must never hang over the foam
	HeaveDamping = 1.5, -- 1/s against the water's own rise and fall
	PitchDamping = 1.9,
	RollDamping = 1.25,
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
	OilCask = { -- dropped astern: burns on the water and under it; leviathans turn to it (the book's decoy)
		name = "Oil casks", kind = "drop", arc = 40, reload = 4, stagger = 0,
		speed = 0, gravity = 62, damage = 80, sailDamage = 0, spread = 0, pitch = { min = 0, max = 0 }, radius = 16, burn = 10,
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
		},
		mast = { z = -6.5, foot = 9.45, top = 84.5 },
		weakPoints = {}, sections = {
			{ id = "bow", min = v(-6.6, -4.8, -36), max = v(6.6, 7.6, -14) },
			{ id = "waist", min = v(-9, -4.8, -14), max = v(9, 5.8, 14) },
			{ id = "stern", min = v(-8.4, -4.8, 14), max = v(8.4, 7, 41) },
		}, beachable = false, oars = 0, craftable = true, sit = 0,
	},
	Lifter = {
		name = "Breaker's lifter", lore = "Two old hulls and a gantry between them. What she has pulled up is nailed to her, so that buyers may look before they ask.",
		tier = 2, length = 89, beam = 45, draft = 3.8, deck = 5.67, mass = 7, crew = { min = 1, max = 5 },
		speed = 32, accel = 0.26, drag = 0.42, sway = 2.6, turn = 0.24, turnLag = 1.0, rudderLag = 0.5,
		hullHealth = 980, sailHealth = 200, batteries = {
			swivel = { weapon = "RailBow", count = 1, from = -30.2, to = -30.2, y = 14.3 },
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
		},
		mast = { z = -1.3, foot = 16.7, top = 84.2 },
		weakPoints = {}, sections = {
			{ id = "bow", min = v(-13, -7.3, -50), max = v(13, 24, -29) },
			{ id = "waist", min = v(-17, -7.3, -29), max = v(17, 13, 19) },
			{ id = "stern", min = v(-14.5, -7.3, 19), max = v(14.5, 26, 46) },
		}, beachable = false, oars = 0, craftable = true, sit = 0.3,
	},
	Longship = {
		name = "Dalbry longship", lore = "Built on the fjords of Dalbry: shallow, quick, rowed when the wind dies, run up any beach.",
		tier = 2, length = 105, beam = 22, draft = 2.6, deck = 2.16, mass = 5, crew = { min = 1, max = 8 },
		speed = 52, accel = 0.42, drag = 0.4, sway = 2.0, turn = 0.34, turnLag = 0.8, rudderLag = 0.4,
		hullHealth = 760, sailHealth = 220, batteries = {
			swivel = { weapon = "RailBow", count = 1, from = -41, to = -41, y = 10.3 },
			fore = { weapon = "KeelHarpoon", count = 1, from = -44, to = -44, y = 8 },
		},
		mast = { z = 1.4, foot = 7.6, top = 62.9 },
		weakPoints = { v(0, 2, -18), v(0, 2, 21) }, sections = {
			{ id = "bow", min = v(-8, -2.6, -52), max = v(8, 7.5, -18) },
			{ id = "waist", min = v(-11, -2.6, -18), max = v(11, 6, 18) },
			{ id = "stern", min = v(-8, -2.6, 18), max = v(8, 7.5, 52) },
		}, beachable = true, oars = 20, craftable = true, sit = -0.25, tiller = v(4.86, 5.94, 41.04),
		bank = { Ahead = 0.26, Astern = 0.26, Rest = 0.168, Back = 0.13, Pull = 0.33, Inboard = 6.3, Blade = 15.5, Seat = 1.55, drawn = 7, locks = {
			v(7.52, 3.92, -33.08), v(8.58, 3.92, -27.68), v(9.4, 3.92, -22.28), v(10, 3.92, -16.88), v(10.42, 3.92, -11.48), v(10.64, 3.92, -6.08), v(10.71, 3.92, -0.68), v(10.67, 3.92, 4.73), v(10.49, 3.92, 10.12), v(10.12, 3.92, 15.53),
		} },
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

ShipConfig.HullOrder = { "Skiff", "Coaster", "BellTender", "StormCutter", "Lifter", "Cog", "Longship", "WhiteOak", "Jaeger" }

-- Where her lanterns throw their light from: over the stern, and at the prow when a deep-water lantern is fitted.
ShipConfig.Lamps = {
	Jaeger = { stern = v(0, 27, 48), prow = v(0, 19.5, -74) }, WhiteOak = { stern = v(0, 22.7, 40), prow = v(0, 16.4, -62) },
	StormCutter = { stern = v(0, 13.2, 39.2), prow = v(0, 14.4, -38.4) }, Lifter = { stern = v(16.2, 16.7, 35.1), prow = v(16.2, 13.3, -47.1) },
	Cog = { stern = v(3, 34.8, 46.2), prow = v(0, 28.5, -57.4) }, Longship = { stern = v(0, 20.3, 51.6), prow = v(0, 17.9, -60.7) },
	Skiff = { stern = v(0, 5, 11.2), prow = v(0, 6.2, -14.9) }, Coaster = { stern = v(2.6, 8.9, 20), prow = v(0, 12.2, -23.8) }, BellTender = { stern = v(7.8, 9.3, 18.9), prow = v(0, 12, -27.7) },
} :: { [string]: { stern: Vec, prow: Vec } }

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
	Jaeger = { { x = -11.7, y = 11.5, z = -4.3, turn = 0 }, { x = 11.7, y = 11.5, z = 4.3, turn = 0 }, { x = -10.8, y = 11.5, z = 20.2, turn = -0.06 }, { x = 11.2, y = 11.5, z = -12.4, turn = 0.08 }, { x = 10, y = 11.5, z = 28.6, turn = -0.09 }, { x = -8.6, y = 11.5, z = -28.4, turn = -0.24 } },
	WhiteOak = { { x = -9.8, y = 9.7, z = -3.6, turn = 0 }, { x = 9.8, y = 9.7, z = 3.6, turn = 0 }, { x = -9.1, y = 9.7, z = 17, turn = -0.06 }, { x = 9.4, y = 9.7, z = -10.4, turn = 0.08 }, { x = 8.4, y = 9.7, z = 24, turn = -0.09 }, { x = -7.2, y = 9.7, z = -23.9, turn = -0.24 } },
} :: { [string]: { { x: number, y: number, z: number, turn: number } } }

-- How large the boards of a repair are on her: a skiff is not mended with a Jaeger's planking.
ShipConfig.BoardSize = { Skiff = 0.34, Coaster = 0.52, BellTender = 0.52, StormCutter = 0.6, Lifter = 0.6, Cog = 0.95, Longship = 0.62 } :: { [string]: number }

-- The colour of the sails, all of one colour. Their picture is undyed cloth (ShipMeshes.Pale); a fitted set of sails brings its own.
ShipConfig.Cloth = "#551523"
ShipConfig.Cloths = { Coaster = "#EBE0C9", BellTender = "#C6CAC8", StormCutter = "#DECFAB", Lifter = "#A89685", Cog = "#808C69", Longship = "#6B8599" } :: { [string]: string } -- plain cloth, no sign on any sail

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
} :: { [string]: { x: number, y: number, up: number, bow: number, stern: number, low: { number }, high: { number } } }

-- The water a hull throws up (ShipSplash). Speeds in studs/s, times in seconds.
ShipConfig.Splash = {
	-- By quality: hulls at once, how finely their sheets are cut, clusters of drops and veils of mist per hull. The lowest keeps the burst at the bow and one plain sheet: they carry the weight.
	Ships = { [0] = 1, 1, 2, 4 }, Columns = { [0] = 9, 12, 17, 24 }, Rows = { [0] = 3, 3, 4, 5 }, Layers = { [0] = 1, 1, 2, 2 }, Clusters = { [0] = 0, 10, 24, 44 }, Veils = { [0] = 0, 1, 2, 2 },
	Range = 620, Every = 1 / 30, -- studs from the eye, seconds between two steps
	Fall = 46, Hang = 0.9, -- studs/s2 with which thrown water comes down; on a hull of 100 studs or more that much slower, so it hangs about half a second longer
	Small = 0.35, -- a small hull is all bow: hulls under 100 studs throw harder for their size, by this power
	Cut = 0.66, Drop = 0.85, Flare = 0.55, -- how hard the bow parting the sea, and the side falling into it, push water up; the share a side without flare still pushes
	From = 2.4, -- less than this only laps at the planks of a hull of 100 studs
	Most = { 9, 0.33 }, -- fastest throw: so much, and so much more for each stud of her length
	Run = 0.6, Thin = 0.35, -- share of her way with which the sheets run off aft, and the share of their length over which they fade out there
	Out = 0.42, Lean = 0.7, -- how far a sheet stands off the hull as it rises
	Tile = 0.62, -- length of the torn picture in lengths of the ship
	-- the burst at the bow: the share of her length that counts as bow, how hard it pushes, against the fastest throw at most, from which speed, seconds until the next, share of her way it keeps, how far it opens, its length, hulls longer than Over take water over the bow
	Crown = { Bow = 0.16, Push = 0.85, Most = 0.95, From = 11, Again = 1.1, Carry = 0.95, Out = 0.7, Wide = 0.2, Over = 90, Tile = 0.55, Columns = { [0] = 5, 6, 9, 12 }, Rows = { [0] = 3, 3, 4, 5 }, Leaves = { [0] = 1, 1, 2, 2 } },
	Burst = 9, Mist = 13, Again = 0.45, -- a throw as hard as this tears into drops, into mist; seconds until the next from the same side
	Drain = 3.6, Scuppers = { -0.3, -0.12, 0.08, 0.27 }, Stream = 1.5, -- seconds a flooded deck runs dry, where along the hull, and how wide each stream is for a hull of 100 studs
	Drips = { 0.03, 0.1, 0.18, 0.28 }, Drip = 1.8, Fringe = 0.06, -- where a lifted bow streams (shares of her length from the stem), for how many seconds, how far down before it is torn to drops
	Picture = { 512, 256 },
	Along = { 0, 0.1, 0.2 }, Wide = 0.8, Patch = 7, Carry = 0.85, -- where along the hull a strike tears (shares of her length aft of it), how far outwards against upwards, how wide the place is on 100 studs, share of her way the water keeps
	Tear = 0.2, -- share of the clusters one hard tear takes
	Drops = { Size = 1.7, Life = 1.5, Fall = 46 }, Blade = 0.8, -- clusters: half their width on a hull of 100 studs, seconds, studs/s2; how large at an oar's blade
	Haze = { Long = 20, Tall = 17, Life = 2.4, Clear = 0.5, Shear = 0.35 }, -- the veil: half its length and its height on a hull of 100 studs, seconds, how dense at most, how much faster its top blows away
}

-- The water round a hull (ShipWash). Studs, seconds, studs/s; sizes are for a hull of 100 studs.
ShipConfig.Wash = {
	-- by quality: places along the bow where water leaves her, rows of it in the air, picture dots between two, skins, loose drops, cells across the window, dots of the foam's picture
	Stations = { [0] = 8, 12, 20, 26 }, Rows = { [0] = 10, 16, 24, 32 }, Fine = { [0] = 3, 4, 5, 5 }, Skins = { [0] = 1, 1, 1, 2 }, Drops = { [0] = 0, 60, 200, 420 }, Cells = { [0] = 32, 64, 64, 128 }, Foam = { [0] = 64, 128, 256, 512 },
	Window = 256, Astern = 46, -- width of the water that is worked out, and how far behind her middle its own middle lies
	Reach = 0.42, Crowd = 1.25, -- share of her length along which she throws, places crowd towards the stem
	Quick = 14, -- how soon a blow is felt
	Cut = 1.5, Drop = 1.35, Flat = 0.5, Flare = 0.6, Most = 34, -- how hard parting the sea and falling into it push, a flat side, a flared one, the hardest throw
	Gap = { [0] = 5, 3.4, 2.2, 1.5 }, Points = { [0] = 8, 12, 18, 24 }, After = 1.9, Spills = { [0] = 8, 12, 20, 26 }, -- the wave she throws aside: studs between two slices, bits in one, how many times the stretch she throws along it lasts; places where a deck runs off
	Tilts = 0.3, Uneven = 0.28, -- so much deeper on one side (in beams) counts as leaning hard; how much more that side throws
	Laps = 0.8, Pile = 0.012, PileMost = 6, Broad = 10, Off = 3, Rises = 16, -- slower than this nothing moves; the sea piling up at her side: how much for the square of a throw, most, breadth, how far out, how fast
	Froth = 0.05, Drags = 0.55, -- how much rubbing at the planks foams, how it is shoved aside
	Rings = 1.1, Again = 0.35, Bits = 3, Crumbs = 1.3, -- a bit that strikes the sea: the ring it raises, how often it splashes once more
	Lands = 0.42, Mark = 4, Slides = 0.45, -- a bit of water coming down: its foam, how wide, share of its way it goes on
	Rail = 0.04, Aboard = 0.005, Drain = 3.6, Runs = { 0.28, 0.8, 3.5 }, -- bulwark over the deck in beams, water a bit brings on deck, seconds until a flooded deck is dry, where along her it runs off and every how many places there is a gap
}

-- The strip of finer sea round a hull (ShipSkirt). Studs from the planks outwards (inside them below zero), by quality.
ShipConfig.Skirt = {
	Rows = { [0] = { -3, -0.4, 3, 11 }, { -3, -0.4, 1.5, 4.5, 11, 20 }, { -3, -0.4, 0.8, 2.6, 5.2, 11, 18, 28 }, { -3, -0.4, 0.5, 1.4, 2.6, 4.2, 6.6, 11, 17, 28 } },
	Along = { [0] = 10, 16, 28, 40 }, Fan = { [0] = 1, 2, 3, 4 }, -- places along a side, steps round the stem and the stern
	Solid = 11, -- so far out it is water; beyond that it only carries foam
	Tries = 2, Under = 5, Over = 1, -- how often it looks for the plank the sea stands at, how far its inner edge hangs down, how high over her deck the water beside her may reach inside
	Press = 8.5, Lower = 3, -- the sea's own corners closer than this go down by so much
	Lift = 0.06, FoamLift = 0.14, -- over the sea, and the foam over that
}

-- What draws both in the game (ShipSpray).
ShipConfig.Water = {
	Ships = { [0] = 1, 1, 2, 3 }, Range = 620, Others = 1, -- how many hulls by quality, from how near; every hull but the nearest gets at most this quality
	Every = 1 / 30, Slices = 4, -- how often the water is worked out; the foam's picture is painted in so many parts, one a frame
	Dot = 16, Glass = 0.6, Milk = 0.97, -- dots across a drop's picture; how much a clear and a white sheet hide
	Flick = 0.05, -- it glides in and out over this share when a hull is taken up or left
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

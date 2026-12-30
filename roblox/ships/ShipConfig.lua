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
	net: { Vec }?, -- the two ends of the boom a net swings from
	rowed: boolean?, -- oars instead of sails: no wind, no mast to lose, no cloth to tear
	sit: number?, -- how deep she rides, where Sim.Sit would put a small boat's boards under water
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
	Surf = 1.5, -- how much harder the back of a wave pulls her down than its face holds her: the run after the climb
	DigFrom = 2.1, DigFull = 3.4, -- the bow is under when it sits this many drafts deep, and wholly under
	DigDrag = 0.3, -- 1/s of speed lost with the bow wholly under
	LoadDeep = 0.12, -- a full hold sits her deeper by this share of her draft
	HeelTurn = 0.062, HeelMost = 0.26, -- lean out of a turn, per stud/s of speed times rad/s of turn
	HeelWind = 0.075, -- lean away from the wind under full sail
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

ShipConfig.HullOrder = { "Skiff", "Coaster", "BellTender", "Longship", "WhiteOak", "Jaeger" }

-- Where her lanterns throw their light from: over the stern, and at the prow when a deep-water lantern is fitted.
ShipConfig.Lamps = {
	Jaeger = { stern = v(0, 27, 48), prow = v(0, 19.5, -74) }, WhiteOak = { stern = v(0, 22.7, 40), prow = v(0, 16.4, -62) },
	Longship = { stern = v(0, 9, 30), prow = v(0, 9, -33) }, 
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
	Jaeger = { { x = -11.7, y = 11.5, z = -4.3, turn = 0 }, { x = 11.7, y = 11.5, z = 4.3, turn = 0 }, { x = -10.8, y = 11.5, z = 20.2, turn = -0.06 }, { x = 11.2, y = 11.5, z = -12.4, turn = 0.08 }, { x = 10, y = 11.5, z = 28.6, turn = -0.09 }, { x = -8.6, y = 11.5, z = -28.4, turn = -0.24 } },
	WhiteOak = { { x = -9.8, y = 9.7, z = -3.6, turn = 0 }, { x = 9.8, y = 9.7, z = 3.6, turn = 0 }, { x = -9.1, y = 9.7, z = 17, turn = -0.06 }, { x = 9.4, y = 9.7, z = -10.4, turn = 0.08 }, { x = 8.4, y = 9.7, z = 24, turn = -0.09 }, { x = -7.2, y = 9.7, z = -23.9, turn = -0.24 } },
} :: { [string]: { { x: number, y: number, z: number, turn: number } } }

-- How large the boards of a repair are on her: a skiff is not mended with a Jaeger's planking.
ShipConfig.BoardSize = { Skiff = 0.34, Coaster = 0.52, BellTender = 0.52 } :: { [string]: number }

-- The colour of the sails. Their picture is undyed cloth (ShipMeshes.Pale); a fitted set of sails brings its own.
ShipConfig.Cloth = "#551523"
ShipConfig.Cloths = { Coaster = "own", BellTender = "#C6CAC8" } :: { [string]: string } -- "own": painted by hand, the picture on the mesh itself; the tender's is bleached by salt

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
	Grab = 44, GrabCalm = 0.55, GrabFoam = 0.9, GrabNear = 620, -- studs/s a ship across the stream is dragged inward, on dark and on white water, at full strength inside GrabNear
	GrabLoad = 0.35, -- and how much harder with a full hold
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
	Toss = { From = 1500, Calm = 0.3, Beat = 1.5, Heave = 24, Pitch = 2.2, Arm = 3, Roll = 2.2, Heel = 0.55 }, -- studs from the middle where the race takes hold of the hull; its share on dark water; radians/s of its beat for a hull of 100 studs; studs/s2, then radians/s2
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

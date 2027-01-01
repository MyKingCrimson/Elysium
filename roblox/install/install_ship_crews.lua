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
	Fills = 7, Most = 5, Rush = 20, -- how soon it stands as high as the sea outside, the deepest it stands (for 100 studs of hull), how fast it comes aft
	Fall = 40, Rubs = 0.5, Fastest = 55, -- studs/s2 down the slope of her deck, 1/s it is held by planks and gear, studs/s
	Drains = 2.6, Leans = 5, Clears = 5, -- seconds until most has run out, how much sooner when she leans, until its foam is gone
	Pours = 0.16, Poured = 1.6, -- how much of what is thrown over the rail stays, and the deepest that alone makes it
	Tips = 0.5, Rough = 0.45, Awash = 1.2, -- share of her lean at which it heaps up, how uneven it runs, depth from which it hides the planks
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
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipSim', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a ship moves: sails, wind, rudder, and a hull that floats on the shared wave function. Pure maths, no instances.
-- Dependencies: ShipConfig; a sea (the wave function's module, or the offline stand-in) and a wind, both passed in.
-- Public: ShipSim.new(hullId, x, z, yaw, t), .step(state, input, sea, wind, dt), .copy, .toWorld, .toShip, .forward, .pack, .unpack.
--
-- The server and the helm run this same file with the same fixed step and the same
-- inputs, so the wheel answers at once and only inputs cross the network. A client
-- never sends where its ship is, so there is no position to lie about.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local C = ShipConfig.Sim

local sin, cos, exp, clamp, sqrt, abs, max, min = math.sin, math.cos, math.exp, math.clamp, math.sqrt, math.abs, math.max, math.min

export type Sea = {
	-- height of the surface at a world place, its slope there, and the ground below
	height: (x: number, z: number, t: number) -> number,
	ground: (x: number, z: number) -> number,
	current: ((x: number, z: number, t: number) -> (number, number))?,
	keep: ((s: any, length: number, beam: number) -> ())?, -- walled water holds the hull after each step
	-- a whirlpool's grip on this hull (ShipWhirl.over): studs/s, radians/s her head is turned, pushes on heave, pitch and roll, how much of the slope carries her, how much later she answers, how far the wind runs round with the water
	drag: ((x: number, z: number, t: number, fx: number, fz: number, load: number, half: number, u: number) -> (number, number, number, number, number, number, number, number, number))?,
}
export type Wind = { x: number, z: number, strength: number } -- direction it blows TO, strength 0..1.5
export type Input = { sail: number, rudder: number, brace: boolean }
export type Mods = { speed: number?, turn: number?, sails: number?, drag: number?, flood: number?, list: number?, accel: number?, slope: number?, load: number? }
export type State = {
	hull: string, t: number, x: number, y: number, z: number,
	yaw: number, pitch: number, roll: number,
	u: number, w: number, vy: number, r: number, vp: number, vr: number, -- surge, sway, heave, and the three turn rates
	sail: number, rudder: number, brace: number,
	wet: number, slam: number, dig: number, -- how far the bow is under, 0 to 1
	aground: boolean, mods: Mods,
}

local ShipSim = {}

function ShipSim.new(hullId: string, x: number, z: number, yaw: number, t: number): State
	return {
		hull = hullId, t = t, x = x, y = 0, z = z, yaw = yaw, pitch = 0, roll = 0,
		u = 0, w = 0, vy = 0, r = 0, vp = 0, vr = 0,
		sail = 0, rudder = 0, brace = 0, wet = 1, slam = 0, dig = 0, aground = false, mods = {},
	}
end

function ShipSim.copy(s: State): State
	return table.clone(s)
end

function ShipSim.forward(yaw: number): (number, number)
	return -sin(yaw), -cos(yaw)
end

-- Ship space to world space. Order of turns: yaw, then pitch (bow up positive), then roll (starboard side up positive).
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

-- How surely a sea comes over her bow in the next second or so, 0 to 1: what a sailor sees coming and ducks for.
function ShipSim.looms(s: State, sea: any): number
	local hull = ShipConfig.hull(s.hull)
	local L, most = C.Looms, -math.huge
	local half = hull.length * 0.42
	local fx, fz = ShipSim.forward(s.yaw)
	for i = 1, L.Looks do
		local dt = L.Ahead * i / L.Looks
		local far = half + s.u * dt
		-- her bow carries on as it moves now for a moment, then the water under her middle has her
		local own = s.y + s.vy * dt * 0.5 + half * sin(clamp(s.pitch + s.vp * dt, -0.6, 0.6))
		most = max(most, sea.height(s.x + fx * far, s.z + fz * far, s.t + dt) - own - hull.deck)
	end
	return clamp((most + hull.draft * L.From) / (hull.draft * L.Full), 0, 1)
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
	local most = ShipConfig.MostSail
	local lo = clamp(math.floor(sail), 0, most)
	local hi = min(lo + 1, most)
	local a, b = (ShipConfig.Sails[lo] :: any)[key], (ShipConfig.Sails[hi] :: any)[key]
	return a + (b - a) * (sail - lo)
end
ShipSim.stage = stage

local function towards(from: number, to: number, most: number): number
	return from + clamp(to - from, -most, most)
end

-- The sea under her whole length, not under one point: the height it carries her at and how it tips her. A long hull bridges what a skiff climbs.
local function bed(sea: Sea, x: number, z: number, dx: number, dz: number, t: number): (number, number)
	local a, b, c = sea.height(x + dx, z + dz, t), sea.height(x, z, t), sea.height(x - dx, z - dz, t)
	return (a + b + c) / 3, a - c
end

-- One fixed step. Changes s in place; makes no tables.
function ShipSim.step(s: State, input: Input, sea: Sea, wind: Wind, dt: number)
	local hull = ShipConfig.Hulls[s.hull]
	local mods = s.mods
	local g = C.Gravity
	s.t += dt
	local t = s.t

	-- crew: sails and rudder take time, that is where the weight comes from
	local wanted = clamp(input.sail, 0, ShipConfig.MostSail)
	s.sail = towards(s.sail, wanted, dt / ShipConfig.SailLag)
	s.rudder += (clamp(input.rudder, -1, 1) - s.rudder) * (1 - exp(-dt / hull.rudderLag))
	s.brace = towards(s.brace, input.brace and 1 or 0, dt / ShipConfig.Combat.BraceFrom)

	-- a whirlpool's hold on her, asked for once and used below
	local gx, gz, twist, heave, tip, heel, carried, heavy, hold = 0, 0, 0, 0, 0, 0, 0, 0, 0
	if sea.drag and not s.aground then
		local ax, az = ShipSim.forward(s.yaw)
		gx, gz, twist, heave, tip, heel, carried, heavy, hold = (sea.drag :: any)(s.x, s.z, t, ax, az, mods.load or 0, hull.length * 0.42, s.u)
	end
	local h0 = sea.height(s.x, s.z, t)
	local sinks = 0 -- studs/s the water under her goes down the wall: she goes with it instead of dropping after it
	if carried > 0 and sea.current then
		local dx, dz = (sea.current :: any)(s.x, s.z, t)
		sinks = (sea.height(s.x + (dx + gx) * 0.2, s.z + (dz + gz) * 0.2, t) - h0) * 5
	end
	local slide = 1 - carried -- on a wall of water that spins, most of the slope only holds her in the turn

	-- the hull on the water: four pairs of points, each pushed up by how deep it sits
	local halfL, halfB = hull.length * 0.42, hull.beam * 0.36
	local n = C.Stations
	local lift, pitchPush, rollPush, wet, bowSlam, bowDeep = 0, 0, 0, 0, 0, 0
	local rest = hull.draft
	local reserve = C.Reserve * min(rest / C.ReserveDraft, 1) -- a skiff is no deeper than a bucket: she has none
	local foot = -rest * (1 - (hull.sit or C.Sit) - C.LoadDeep * (mods.load or 0))
	local lowest = math.huge
	for i = 1, n do
		local along = -1 + 2 * (i - 1) / (n - 1) -- -1 at the bow
		local pz = along * halfL
		for side = -1, 1, 2 do
			local px = side * halfB
			local wx, wy, wz = ShipSim.toWorld(s, px, foot, pz)
			local depth = sea.height(wx, wz, t) - wy
			local push = max(depth / rest, 0)
			push = min(push + reserve * max(push - C.ReserveFrom, 0) ^ 2, C.Most) -- her side widens upwards: the deeper she is pressed, the harder the sea lifts
			if i == 1 then
				bowDeep = max(bowDeep, depth / rest)
			end
			local v = s.vy - s.vp * along * halfL + s.vr * side * halfB
			if push > 0 then
				wet += 1
				if i == 1 and v < sinks and depth < rest * 1.4 then
					bowSlam = max(bowSlam, sinks - v)
				end
			end
			lift += push
			pitchPush -= push * along
			rollPush += push * side
			local floor = sea.ground(wx, wz)
			lowest = min(lowest, wy - floor)
		end
	end
	local prow = hull.prow
	if prow then -- what stands out ahead of her planks goes under last and is lifted like the rest
		local wx, wy, wz = ShipSim.toWorld(s, 0, prow.y, prow.z)
		local push = clamp((sea.height(wx, wz, t) - wy) / rest, 0, C.Most) * C.Prow
		lift += push
		pitchPush -= push * prow.z / halfL
	end
	local points = 2 * n
	wet /= points
	s.wet = wet

	-- The water moves, and she is part of it: it carries her up, over and down the far side, and only what is left over
	-- works on her springs and her damping. Without that a heavy hull lags behind each wave and runs under it.
	local fx, fz = ShipSim.forward(s.yaw)
	local rx, rz = -fz, fx
	local q, reach = C.Glance, halfL * C.Bed
	local ox, oz = (fx * s.u + rx * s.w) * q, (fz * s.u + rz * s.w) * q
	local m0, p0 = bed(sea, s.x - ox, s.z - oz, fx * reach, fz * reach, t - q)
	local m1, p1 = bed(sea, s.x, s.z, fx * reach, fz * reach, t)
	local m2, p2 = bed(sea, s.x + ox, s.z + oz, fx * reach, fz * reach, t + q)
	local rise = (m2 - m0) / (2 * q) + sinks
	local slopeF = p1 / (2 * reach)
	local tips = (p2 - p0) / (2 * q) / (2 * reach) / (1 + slopeF * slopeF) -- radians/s the sea under her turns
	local late = clamp((hull.length - C.LateFrom) / (C.LateFull - C.LateFrom), 0, 1) -- a long hull is slow to tip: her bow hangs over the far side of a crest, then drives into the next
	local small = min(hull.length / C.LateFrom, 1) ^ 2 -- a skiff is quick enough by herself
	local led = small * (1 - late * C.Late) -- how much of the sea's tipping takes her along
	local deep = s.vy < rise and max(lift / points - C.DeepFrom, 0) * C.Deep or 0
	s.vy += (m2 - 2 * m1 + m0) / (q * q) * C.Carry * small * wet * dt
	s.vp += (p2 - 2 * p1 + p0) / (q * q) / (2 * reach) * C.CarryPitch * led * wet * dt
	-- a light boat that flew off a great wave is caught over several steps, never in one
	s.vy += min(g * (lift / points * C.Buoyancy - 1 - (hull.falls or C.AirWeight) * (1 - wet)) - (s.vy - rise) * C.HeaveDamping * (wet * 2 + deep), C.Catch) * dt
	local inertia = 0.34 -- radius of gyration squared over half length squared
	s.vp += (g * pitchPush / points / (halfL * inertia * 2.2) - (s.vp - tips * led * min(wet * 1.4, 1)) * C.PitchDamping * (0.35 + wet) - g * 0.74 / rest * late * C.Level * s.pitch) * dt
	local windLean = 0
	local offBow = math.acos(clamp(-(wind.x * fx + wind.z * fz), -1, 1))
	local set = stage(s.sail, "set") * (mods.sails or 1)
	windLean = (wind.x * rx + wind.z * rz) * C.HeelWind * set * wind.strength * (hull.rowed and 0 or 1)
	local lean = -windLean + clamp(s.u * s.r * C.HeelTurn, -C.HeelMost, C.HeelMost) * -1
	-- roll is softer than pitch: the points give the wave's slope, the lean moves the rest position
	local list = (mods.list or 0) * (g / (rest * 2.4) + 0.77) -- the push that holds a flooded hull at that angle
	s.vr += (g * rollPush / points / (halfB * 2.4) + list + (lean - s.roll * 0.35) * 2.2 - s.vr * C.RollDamping * (0.35 + wet)) * dt

	-- slam: the bow falls into the next wave
	s.slam = max(0, s.slam - dt * 2.5 / hull.length ^ 0.5 * 10) -- a long hull takes longer to shake it off
	s.u -= s.u * s.slam * C.SlamHold * dt -- she stands for a moment,
	if s.vp > 0 then
		s.vp *= exp(-s.slam * C.SlamDip * dt) -- and her bow stays down before it lifts
	else
		s.vp *= exp(-s.slam * late * C.SlamStop * dt) -- a great hull is stopped short by the sea she falls on,
	end
	s.vp += s.slam * late * C.Shudder * math.sin(t * C.Shakes) * dt -- and shudders from end to end
	if bowSlam > C.SlamSpeed then
		local hit = clamp((bowSlam - C.SlamSpeed) / C.SlamSpeed, 0, 1)
		if hit > s.slam + 0.15 then
			s.u *= 1 - C.SlamLoss * hit
			s.slam = hit
		end
	end

	-- the bow goes under at the foot of a wave, shoulders the water and comes up again
	local under = clamp((bowDeep - C.DigFrom) / (C.DigFull - C.DigFrom), 0, 1) * clamp(s.u / (hull.speed * 0.35), 0, 1)
	s.dig += (under - s.dig) * (1 - exp(-dt * (under > s.dig and 9 or 2.2)))
	s.u -= s.u * s.dig * C.DigDrag * dt

	-- way: the wind's push against drag, plus the pull of the wave face
	local power = hull.speed * stage(s.sail, "speed") * (hull.rowed and 1 or (windShare(offBow) * (1 - hold) + hold) * (0.75 + 0.25 * min(wind.strength, 1.5)))
	if hull.rowed then -- she runs on in the pull and sinks back while the blades return; her bow lifts and drops with it
		local beat = math.sin(t / ShipConfig.Oars.Round * 2 * math.pi) * min(s.sail, 1) * (1 - s.brace)
		power *= 1 + ShipConfig.Oars.Surge * beat
		s.vp += ShipConfig.Oars.Nod * beat * wet * dt
	end
	power *= (mods.speed or 1) * (mods.sails or 1)
	power *= 1 - (1 - ShipConfig.Combat.BraceSpeed) * s.brace
	local grip = wet > 0.4 and 1 or C.AirDrag
	local rate = power > s.u and hull.accel * (mods.accel or 1) or hull.drag * (1 + (mods.drag or 0))
	s.u += (power - s.u) * rate * grip * dt
	-- a climb slows her to a crawl but never throws her back
	local pull = slopeF > 0 and clamp(s.u / (hull.speed * 0.4), 0, 1) or 1
	local along = slopeF > 0 and (mods.slope or 1) or C.Surf -- a good keel climbs easier; every hull runs
	s.u -= slopeF * g * C.SlopePull * slide * along * grip * pull * dt * 0.35
	s.u -= abs(s.r) * s.u * 0.22 * dt -- turning scrubs speed

	-- rudder: needs way to bite; heavy to start, heavy to stop
	local bite = clamp(s.u / (hull.speed * 0.22), -0.4, 1)
	local turn = -s.rudder * hull.turn * stage(s.sail, "turn") * max(bite, 0.18) * (mods.turn or 1)
	s.r += (turn - s.r) * (1 - exp(-dt / (hull.turnLag * (1 + heavy))))
	-- a wave on the quarter pushes the head round a little
	local cross = (sea.height(s.x + rx * halfB, s.z + rz * halfB, t) - sea.height(s.x - rx * halfB, s.z - rz * halfB, t)) / (2 * halfB)
	s.r += cross * slide * 0.05 * dt * wet

	-- in a turn the hull keeps some of its old way and slides
	s.w += (s.u * s.r * 0.9 - cross * slide * g * 0.10 - s.w * hull.sway) * dt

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
	if sea.drag and not s.aground then
		cx, cz = cx + gx, cz + gz
		s.yaw += twist * dt
		s.vy += heave * dt
		s.vp += tip * dt
		s.vr += heel * max(0, 1 - abs(s.roll) / C.HeelRoom) * dt -- the further over she lies, the less the race can add
	end
	s.x += (fx * s.u + rx * s.w + cx) * dt
	s.z += (fz * s.u + rz * s.w + cz) * dt
	s.y += s.vy * dt
	s.yaw += s.r * dt
	s.pitch = clamp(s.pitch + s.vp * dt, -1, 1)
	s.roll = clamp(s.roll + s.vr * dt, -C.Capsize, C.Capsize)
	if sea.keep then -- walled water (a harbour): no part of her stays in the quay
		(sea.keep :: any)(s, hull.length, hull.beam)
	end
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

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipSim = require(script.Parent:WaitForChild("ShipSim")) :: any

local sin, cos, rad, clamp, abs, min, max = math.sin, math.cos, math.rad, math.clamp, math.abs, math.min, math.max

export type Shot = {
	x: number, y: number, z: number, vx: number, vy: number, vz: number,
	g: number, born: number, weapon: string, mount: number,
}

local ASTERN = rad(25) -- looking this near to straight astern, a cask goes over the stern and not over a rail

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
		local spot = b.spots and b.spots[i]
		list[i] = { x = x, y = spot and spot[2] or b.y, z = spot and spot[1] or z }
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

-- A cask goes over the stern, or over the rail of the quarter one looks to: lit, up over the rail and down, about `falls` seconds in the air.
local function cask(s: ShipSim.State, w: ShipConfig.Weapon, id: string, m, yaw: number, born: number): Shot
	local hull = ShipConfig.hull(s.hull)
	local off = wrap(yaw - ShipGunnery.Facing.aft)
	local x, y, z, ox, oz = m.x, m.y, m.z, 0, w.out or 0
	if abs(off) > ASTERN then
		local side = off > 0 and 1 or -1 -- starboard is +X
		x, y, z, ox, oz = side * (hull.beam * 0.5 + 0.8), hull.deck + (w.rail or 0), m.z * 0.6, side * (w.out or 0), 0
	end
	local wx, wy, wz = ShipSim.toWorld(s, x, y, z)
	local fx, fz = ShipSim.forward(s.yaw)
	local T = w.falls or 1
	local high = wy - (s.y + (hull.sit or ShipConfig.Sim.Sit) * hull.draft) -- over the mean sea beside her
	return {
		x = wx, y = wy, z = wz,
		vx = fx * (s.u - oz) - fz * ox, vy = clamp(w.gravity * T * 0.5 - high / T, -6, 26), vz = fz * (s.u - oz) + fx * ox,
		g = w.gravity, born = born, weapon = id, mount = 1,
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
		if i > 1 and w.kind == "swivel" then
			break -- one gunner, one rail bow: the foremost
		end
		if w.kind == "drop" then
			list[i] = cask(s, w, id, m, yy, s.t)
			continue
		end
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
	local middle = mounts[math.ceil(#mounts / 2)]
	local p = w.kind == "drop" and cask(s, w, b.weapon, middle, yy, s.t) or shot(s, w, b.weapon, middle, yy, pp, s.t, 0)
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
-- Public: ShipDamage.new(hullId, stats?), .hit(d, hit, t), .weakPoint(d, index, amount, t), .wave(d, slope, bearing, t), .tick(d, dt, t), .strain(d, hull, sails, t), .mend(d), .repair(d, share), .patch(d, hull, sails, mast), .set(d, hull, sails), .flags(d), .mods(d, out).

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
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
	if d.mast and not ShipConfig.hull(d.hull).rowed and (d.health <= d.maxHealth * C.MastHealth or d.sails <= d.maxSails * C.MastSails) then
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

-- A boat that is rowed has no cloth to lose.
local function tear(d: Damage, amount: number)
	if not ShipConfig.hull(d.hull).rowed then
		d.sails = max(0, d.sails - amount)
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
	tear(d, (hit.sail or 0) * (1 - cut))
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
		tear(d, 4 * dt)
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

-- Shares of hull and sails lost to working timbers and overdriven canvas. No blow: it neither ends "out of a fight" nor frightens anyone.
function ShipDamage.strain(d: Damage, hull: number, sails: number, t: number)
	if not d.sinkingAt then
		tear(d, d.maxSails * sails)
		lose(d, d.maxHealth * hull, t, true)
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

-- One step of repairs at sea: a little hull, a little sail, or the new mast. The worst section first, and a fire is put out.
function ShipDamage.patch(d: Damage, hull: number, sails: number, mast: boolean)
	if d.sinkingAt then
		return
	end
	d.health = min(d.maxHealth, d.health + d.maxHealth * hull)
	d.sails = min(d.maxSails, d.sails + d.maxSails * sails)
	if hull > 0 then
		local worst, least = nil :: string?, 1
		for id, v in d.sections do
			if v < least then
				worst, least = id, v
			end
		end
		if worst then
			d.sections[worst] = min(1, least + hull / d.share * 1.6)
		end
		countLeaks(d)
		d.burning = 0
	end
	d.crippled = d.health <= d.maxHealth * C.Crippled
	if mast then
		d.mast, d.creak, d.wreck = true, nil, 0
	end
end

-- How she lies in harbour is how she puts to sea.
function ShipDamage.set(d: Damage, hull: number, sails: number)
	d.health, d.sails = d.maxHealth * clamp(hull, 0.05, 1), d.maxSails * clamp(sails, 0, 1)
	for id in d.sections do
		d.sections[id] = max(clamp(hull, 0, 1), C.LeakFrom)
	end
	countLeaks(d)
	d.crippled = d.health <= d.maxHealth * C.Crippled
	d.mast = ShipConfig.hull(d.hull).rowed or d.health > d.maxHealth * C.MastHealth and d.sails > d.maxSails * C.MastSails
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
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipWhirl', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what a great whirlpool does to a ship: it drags a broad side harder, turns her head, strains the hull, floats wrecks at her and swallows her. Pure rules, no instances.
-- Dependencies: ShipConfig; the water itself (shape, stream, foam) belongs to the sea and comes in as `whirl`.
-- Public: ShipWhirl.over(sea, whirl) -> sea for ShipSim, .drag, .toss, .shudder, .peril, .plunge, .falling, .at(seaConfig, x, z), .ring(r), .strain(ship state, r, f, ...), .course(sx, sz, yaw, foam), .wreck(w, i, t), .fate(share, mast).
--
-- whirl(x, z, t) -> r, foam, sx, sz, ease? (Sea.whirl); r nil outside every whirlpool. r: studs from the
-- middle. foam: 0 on smooth dark water (weak pull) to 1 on white. sx, sz: the way the stream
-- runs, a unit vector; the middle lies on its left hand seen from above with z down the page.
-- ease: the strength of it, 0 at the rim to 1 inside, less while the pull rests; left out, the rim of ShipConfig.Whirl counts.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local W = ShipConfig.Whirl
local clamp, abs, min, max, exp, log, sqrt, sin, cos, pi = math.clamp, math.abs, math.min, math.max, math.exp, math.log, math.sqrt, math.sin, math.cos, math.pi

export type Whirl = (x: number, z: number, t: number) -> (number?, number, number, number, number?)

local ShipWhirl = {}

-- Studs a second the hull is dragged inward over and above the stream that carries everything,
-- and radians a second her head is turned. fx, fz: her bow. load: 0 to 1, how full the hold is.
function ShipWhirl.drag(r: number, foam: number, sx: number, sz: number, ease: number, fx: number, fz: number, load: number): (number, number, number)
	local ox, oz = sz, -sx -- outward
	-- a hull along the radius lies square across the stream: the whole length of her is caught
	local broad = clamp((abs(fx * ox + fz * oz) - W.Free) / (1 - W.Free), 0, 1)
	local pull = W.Grab * broad * (2 - broad) * (W.GrabCalm + W.GrabFoam * foam) * min(1, W.GrabNear / r) * ease * (1 + W.GrabLoad * load)
	return -ox * pull, -oz * pull, 0
end

-- What the race does to the hull itself: pushes on heave (studs/s2), pitch and roll (radians/s2), for ShipSim to work into her weight.
-- The stream leans her over when it takes her from the side, a white arm lifts her bow as it comes, and the water in there boils without a beat.
local function beat(a: number): number
	return 0.5 * sin(a) + 0.35 * sin(a * 1.63 + 1.1) + 0.4 * sin(a * 0.43 + 2.7)
end
function ShipWhirl.toss(r: number, foam: number, atBow: number, sx: number, sz: number, ease: number, fx: number, fz: number, t: number, half: number): (number, number, number)
	local d = W.Toss
	local deep = clamp((d.From - r) / (d.From - W.Throat), 0, 1) * ease
	if deep <= 0 then
		return 0, 0, 0
	end
	local k = deep * (d.Calm + (1 - d.Calm) * foam)
	local quick = d.Beat * sqrt(45 / half) -- a long hull answers slowly
	local across = sx * -fz + sz * fx -- the stream against her side, from port when positive
	return d.Heave * k * beat(t * quick), d.Pitch * k * beat(t * quick * 0.8 + 5) + d.Arm * deep * (atBow - foam), d.Roll * k * beat(t * quick * 0.7 + 9) + d.Heel * k * across - d.Bank * deep * (fx * sx + fz * sz) -- her masts lean in over the hole
end

-- How hard her timbers shake, 0 to 1: a broad side, white water and the deep each add to it.
function ShipWhirl.shudder(r: number, foam: number, sx: number, sz: number, fx: number, fz: number): number
	local deep = clamp((W.Toss.From - r) / (W.Toss.From - W.Throat), 0, 1)
	return deep * deep * (0.35 + 0.65 * foam) * (0.45 + 0.55 * abs(sz * fx - sx * fz))
end

-- How frightened a crew has reason to be, 0 to 1.
function ShipWhirl.peril(r: number?): number
	return r and clamp((W.PerilFrom - r) / (W.PerilFrom - W.PerilFull), 0, 1) or 0
end

-- The sea as a hull feels it. Without a whirlpool in it the sea is handed back as it is.
function ShipWhirl.over(sea: any, whirl: Whirl?): any
	if not whirl then
		return sea
	end
	local current = sea.current
	return {
		height = sea.height, current = current, whirl = whirl, keep = sea.keep,
		-- its slope lies far below the sea bed round it, and there is no floor to strike in there
		ground = function(x: number, z: number): number
			return whirl(x, z, 0) and -1e5 or sea.ground(x, z)
		end,
		drag = function(x: number, z: number, t: number, fx: number, fz: number, load: number, half: number, u: number): (number, number, number, number, number, number, number, number, number)
			local r, foam, sx, sz, ease = whirl(x, z, t)
			if not r then
				return 0, 0, 0, 0, 0, 0, 0, 0, 0
			end
			ease = ease or clamp((W.Edge - r) / W.Fade, 0, 1)
			local dx, dz = ShipWhirl.drag(r, foam, sx, sz, ease, fx, fz, load)
			local _, atBow = whirl(x + fx * half, z + fz * half, t)
			local lift, pitch, roll = ShipWhirl.toss(r, foam, atBow, sx, sz, ease, fx, fz, t, half)
			local hold = clamp((W.Toss.From - r) / (W.Toss.From - W.WallFull), 0, 1) * ease
			-- the wall takes her head round with it, so a still wheel keeps her at one height and the helm steers her up or down
			local mx, mz = current(x, z, t)
			local with = fx * sx + fz * sz
			local along = with * with -- all this helps a hull that lies along the wall; pointed up it she has the whole hill before her
			local round = (mx * sx + mz * sz + u * with) / max(r, W.Throat)
			-- lying along the wall with way on, her keel bites and most of the pull runs away under her; too near the hole nothing holds
			local bite = W.Bite * (with > 0 and along or 0) * clamp(u / W.BiteWay, 0, 1) * clamp((r - W.BiteFrom) / (W.BiteFull - W.BiteFrom), 0, 1) * hold * max(mz * sx - mx * sz, 0)
			dx, dz = dx + sz * bite, dz - sx * bite
			-- the stream runs faster at the end nearer the middle, and that turns her
			local ax, az = current(x + fx * half, z + fz * half, t)
			local bx, bz = current(x - fx * half, z - fz * half, t)
			return dx, dz, -((ax - bx) * -fz + (az - bz) * fx) / (2 * half) * W.Shear - round * W.Round * hold, lift, pitch, roll, W.Carried * hold * along, W.Heavy * hold, hold * along
		end,
	}
end

-- The whirlpool of this sea that a place lies in, or nil. seaConfig: SeaConfig, whose Whirls are { x, z, reach, ... }.
-- `more`: studs beyond the rim that still count.
function ShipWhirl.at(seaConfig: any, x: number, z: number, more: number?): any
	local w = seaConfig.SunlessOurs and seaConfig.Whirls and seaConfig.Whirls.upper
	return w and (x - w.x) ^ 2 + (z - w.z) ^ 2 < (w.reach + (more or 0)) ^ 2 and w or nil
end

-- 0 outside, then one more for each ring further in. The last is the throat.
function ShipWhirl.ring(r: number?): number
	if not r then
		return 0
	end
	local n = 0
	for _, ring in W.Rings do
		if r < ring.within then
			n += 1
		end
	end
	return n
end

-- Shares of the hull and of the sails lost in one second. sail: the stage set, brace: 0 to 1.
function ShipWhirl.strain(r: number, foam: number, broad: number, sail: number, brace: number): (number, number)
	local deep = clamp((W.StrainFrom - r) / (W.StrainFrom - W.Throat), 0, 1)
	local hull = W.Strain * deep * (0.4 + 0.8 * foam) * (0.5 + broad) * (1 - W.BraceCut * brace)
	local sails = r < W.SailsFrom and max(0, sail - 3) * W.SailStrain or 0
	return hull, sails
end

-- The course that gains most: out, but slanting with the stream; more so on white water.
function ShipWhirl.course(sx: number, sz: number, foam: number): number
	local out = foam > 0.5 and W.SlantFoam or W.SlantDark
	local with = sqrt(1 - out * out)
	return math.atan2(-(sz * out + sx * with), -(-sx * out + sz * with))
end

-- Where wreck i drifts at time t: in from the race to the throat along the stream. One formula, so nobody has to send it.
-- Returns x, z, how old it is (0 to 1), and its number, which changes when a new one comes.
function ShipWhirl.wreck(w: { x: number, z: number }, i: number, t: number): (number, number, number, number)
	local d = W.Wrecks
	local at = t / d.Life + (i - 1) / d.Count
	local no = math.floor(at)
	local k = at - no
	local shrink = log(d.From / d.To) / d.Life
	local r = d.From * exp(-shrink * k * d.Life)
	local start = (no * d.Count + i) * 2.399 -- the golden angle: never two on one line
	local a = start + d.Turn / (2 * shrink) * (1 / (r * r) - 1 / (d.From * d.From))
	return w.x + r * cos(a), w.z + r * sin(a), k, no * d.Count + i
end

-- Over the edge: does ship and crew arrive together, and how does she look?
function ShipWhirl.fate(share: number): (boolean, number)
	return share > W.Holds, share * W.FallKeeps
end

-- Over the brim: her bow is drawn in and tips first, the stern rises, then all of her goes. The server and every client
-- work it out from the same moment: plunge() keeps how she came to the edge, falling() says where she is k seconds later.
function ShipWhirl.plunge(sea: any, s: any): any
	local fx, fz = -sin(s.yaw), -cos(s.yaw)
	local cx, cz = sea.current(s.x, s.z, s.t)
	local r, _, sx, sz = sea.whirl(s.x, s.z, s.t)
	local d = W.Fall
	local ix, iz = r and -sz or 0, r and sx or 0 -- towards the middle
	return {
		x = s.x, y = s.y, z = s.z, yaw = s.yaw, pitch = s.pitch, roll = s.roll or 0, over = r and clamp((sx * -fz + sz * fx) * 1.4, -1, 1) or 0, vx = fx * s.u + cx + ix * d.In, vz = fz * s.u + cz + iz * d.In,
		turn = r and clamp(ShipWhirl.near(math.atan2(-ix, -iz), s.yaw), -d.Turn, d.Turn) or 0,
	}
end
-- She hangs on the edge first, her stern coming up and all her weight on the brim, and only then goes, faster than she tipped.
function ShipWhirl.falling(p: any, k: number): (number, number, number, number, number, number)
	local d = W.Fall
	local way = (1 - exp(-k * d.Slows)) / d.Slows
	local tip = clamp(k / d.Tips, 0, 1)
	tip = tip * tip * tip * (4 - 3 * tip) -- slow to start, then it runs away with her
	local hang = min(k, d.Hangs)
	local free = max(k - d.Hangs, 0)
	local drop = d.Sag * (1 - cos(pi * hang / d.Hangs)) / 2 + (free < d.Rush and d.Drop * free * free or d.Drop * d.Rush * (2 * free - d.Rush))
	local shake = exp(-((k - d.Hangs) / 0.5) ^ 2) -- the keel grinds over
	local heel = p.over * d.Heel * tip
	return p.x + p.vx * way, p.y - drop + 0.35 * shake * sin(k * 47), p.z + p.vz * way, p.yaw + p.turn * tip, p.pitch + (-d.Steep - p.pitch) * tip + 0.012 * shake * sin(k * 39), p.roll + (heel - p.roll) * tip + 0.015 * shake * sin(k * 53)
end

function ShipWhirl.near(a: number, b: number): number
	return (a - b + pi) % (2 * pi) - pi
end

return ShipWhirl
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipWorld', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every ship on the sea and what they do to each other: helm, volleys, hits, rams, waves, boarding, sinking. The rules, no instances.
-- Dependencies: ShipConfig, ShipSim, ShipGunnery, ShipDamage, ShipWhirl; a sea, a wind and an event sink are passed in.
-- Public: ShipWorld.new(sea, wind, emit) with :spawn, :remove, :setHelm, :input, :fire, :step, :near, :damage, :scorch, :push, :hold, :release, :repair, :patch, :refit, :tether, :untether, :lash, :claim, :unlash, :ownerLeft, :ownerBack.
--
-- ShipService (server) is a thin shell round this file. It has no Roblox calls, so
-- the offline tests play whole fights on the same code the server runs.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipSim = require(script.Parent:WaitForChild("ShipSim")) :: any
local ShipGunnery = require(script.Parent:WaitForChild("ShipGunnery")) :: any
local ShipDamage = require(script.Parent:WaitForChild("ShipDamage")) :: any
local ShipWhirl = require(script.Parent:WaitForChild("ShipWhirl")) :: any

local Combat, Net, Sim, Maelstrom = ShipConfig.Combat, ShipConfig.Net, ShipConfig.Sim, ShipConfig.Whirl
local clamp, abs, sqrt, min, max = math.clamp, math.abs, math.sqrt, math.min, math.max

export type Who = any -- a Player on the server, a plain name offline
export type Ship = {
	id: number, hull: string, state: ShipSim.State, damage: ShipDamage.Damage,
	owner: Who?, helm: Who?, crew: { [Who]: boolean }, captain: ((Ship, number) -> ())?,
	input: ShipSim.Input, ready: { [string]: number }, holds: { [any]: { slow: number, till: number } },
	still: boolean, lashed: number?, base: { [string]: number }, line: { to: any, pull: () -> number, where: () -> (number?, number?), till: number }?, firedAt: number, ramAt: number, waveAt: number, left: number?, stats: { [string]: number },
	boons: { [string]: number }?, lit: number?, -- noise a burning lantern adds
	ring: number?, calledAt: number?, foamy: boolean?, wreckAt: number?, -- in a whirlpool: how far in, the last call of dark water, white water under her, the last wreck she met
	gone: number?, -- over the brim since then
	plunge: any?, -- and how she came to it (ShipWhirl.plunge)
	fit: { string }, -- fitted parts, for those who draw her
	hands: { [string]: number }, -- what the state of the crew does just now (Company.crew)
	posts: { [string]: Who }?, -- batteries a player holds: only that player looses them
	keep: number?, -- her captain has lost the connection, but a crew sails her until then
	soakedAt: number?, scorchedAt: number?, burntBy: number?, -- green water last came over her bow; fire on the water last touched her, and whose it was
	spend: ((weapon: string) -> boolean)?, -- takes the oil for a volley out of the hold; nil: a ship without a company never runs dry
}
export type Flying = { shot: ShipGunnery.Shot, from: number }
export type World = any

local ShipWorld = {}
ShipWorld.__index = ShipWorld

local LONGEST = 5 -- seconds a bolt lives if it meets nothing

function ShipWorld.new(sea: ShipSim.Sea, wind: () -> ShipSim.Wind, emit: (name: string, ...any) -> ()): World
	return setmetatable({ sea = sea, wind = wind, emit = emit, ships = {}, shots = {}, nextId = 1, t = nil,
		whirls = nil :: any, -- optional (x, z) -> { x, z }: the middle of the whirlpool a place lies in, for its wrecks
		heat = nil :: any, -- optional (x, z) -> 0..1: how hot the sea burns at a place, for captains
		rain = 0, -- 0..1: how wet the weather keeps every deck
		casks = {}, -- the last ones that burst: { x, z, from, till }, so that a burnt ship is somebody's work
		meets = nil :: any, -- optional (shot, t0, t1, fromId) -> boolean: something that is no ship, such as a leviathan, stopped the bolt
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
		base = table.clone(o.stats or {}), still = false, lashed = nil, line = nil, firedAt = -1000, ramAt = -10, waveAt = -10, left = nil, stats = o.stats or {}, boons = nil, hands = {}, fit = o.fit or {}, spend = o.spend,
	}
	if o.hp or o.sl then
		ShipDamage.set(ship.damage, o.hp or 1, o.sl or 1)
	end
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
	ship.boons = boons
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

-- New parts or another officer while she is afloat: a new base under the same boons.
function ShipWorld.refit(self: World, id: number, stats: { [string]: number }, fit: { string }?)
	local ship = self.ships[id]
	if ship then
		ship.base, ship.fit = table.clone(stats), fit or ship.fit
		self:setBoons(id, ship.boons)
		self.emit("refit", ship)
	end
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
	if ship.damage.sinkingAt or ship.gone then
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

-- Every sail: only under way, out of a fight, with enough hands to work it.
local function mayRun(ship: Ship): boolean
	local s, every = ship.state, ShipConfig.EverySail
	return s.sail >= every.Set and s.t - ship.damage.lastHit > every.Quiet and s.t - ship.firedAt > every.Quiet and ship.damage.mast and (ship.hands.accel or 1) >= 1
end

-- Everything a client may say about how the ship moves. Anything odd is dropped.
function ShipWorld.input(self: World, id: number, who: Who, sail: any, rudder: any, brace: any): boolean
	local ship = self.ships[id]
	if not ship or ship.helm ~= who or not number(sail) or not number(rudder) then
		return false
	end
	local set = clamp(math.round(sail), 0, ShipConfig.MostSail)
	if set > 3 and not mayRun(ship) then
		set = 3
	end
	ship.input.sail = set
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
	local gunner = ship.posts and ship.posts[battery]
	if who and gunner and gunner ~= who then
		return nil, ship.helm == who and "held" or "not your post"
	elseif who and not gunner and ship.helm ~= who then
		return nil, "not at the wheel"
	end
	if ship.damage.sinkingAt or ship.gone or ship.lashed or ship.damage.crippled and not ship.owner then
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
	local spend = ship.spend
	if spend and not spend(kind) then
		return nil, "no oil"
	end
	ship.firedAt = t
	ship.input.sail = min(ship.input.sail, 3)
	ship.ready[battery] = t + w.reload * (ship.stats.reload or 1) * (ship.hands["reload_" .. battery] or ship.hands.reload or 1)
	local seed = math.floor(t * 30) % 100000 + ship.id
	local shots = ShipGunnery.volley(ship.state, battery, yaw, pitch, seed, kind)
	for _, shot in shots do
		(shot :: any).by = who
		table.insert(self.shots, { shot = shot, from = ship.id })
	end
	self.emit("fired", ship, battery, yaw, pitch, seed, kind, shots, ship.ready[battery] - t)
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
	hit.brace = ship.state.brace * (ship.hands.brace or 1)
	local taken = ShipDamage.hit(d, hit, ship.state.t)
	ship.input.sail = min(ship.input.sail, 3)
	if taken > 0 then
		self.emit("struck", ship, taken / d.maxHealth)
	end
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
							end, true)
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
				local lasts = ShipConfig.weapon(p.weapon).lasts
				if lasts then
					if #self.casks >= Combat.Oil.Keeps then
						table.remove(self.casks, 1)
					end
					table.insert(self.casks, { x = x, z = z, from = f.from, till = t1 + lasts })
				end
				self.emit("splash", x, z, p, t1, f.from)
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
		local dealt, back = ShipDamage.ram(closing, (rammer.stats.ram or 1) * (ShipConfig.hull(rammer.hull).ram or 1))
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
	local apart = line.was and (gap - line.was) / dt or 0 -- studs/s they part with
	line.was = gap
	if over <= 0 then
		line.taut = false
		return
	end
	if over > Combat.LineBreak then
		self:untether(ship.id, false)
		return
	end
	local force = clamp(over / Combat.LineBreak, 0, 1) * line.pull() * Combat.LinePull * dt
	if not line.taut then -- the slack is out: it fetches up with a jerk that both of them feel
		line.taut = true
		force += clamp(apart, 0, Combat.JerkMost) * Combat.LineJerk
	end
	local prey = line.ship and self.ships[line.to] or nil
	local own = ShipConfig.hull(ship.hull).mass
	local share = prey and ShipConfig.hull(prey.hull).mass / (own + ShipConfig.hull(prey.hull).mass) or 1
	local nx, nz = dx / gap, dz / gap
	local fx, fz = ShipSim.forward(s.yaw)
	s.u += (nx * fx + nz * fz) * force * share
	s.w += (nx * -fz + nz * fx) * force * share
	s.r += (nx * -fz + nz * fx) * -0.012 * force * share
	s.vp -= force * share * Combat.LineDip -- the line runs over her bow and pulls it down
	if prey then
		local p = prey.state
		local gx, gz = ShipSim.forward(p.yaw)
		p.u -= (nx * gx + nz * gz) * force * (1 - share)
		p.w -= (nx * -gz + nz * gx) * force * (1 - share)
		p.vr += (nx * -gz + nz * gx) * force * (1 - share) * Combat.LineDip -- and heels the other towards it
	end
end

-- A great whirlpool: rings and dark water to call out, a hull that works itself loose, wrecks in the stream, and the brim.
local function inWhirl(self: World, ship: Ship, dt: number)
	local s = ship.state
	local r, foam, sx, sz = self.sea.whirl(s.x, s.z, s.t)
	local ring, was = ShipWhirl.ring(r), ship.ring or 0
	if ring ~= was then
		ship.ring = ring
		self.emit("ring", ship, ring, was)
	end
	if ring == 0 then
		return
	end
	if ring == #Maelstrom.Rings then
		ship.gone, ship.plunge = s.t, ShipWhirl.plunge(self.sea, s)
		self:setHelm(ship.id, nil)
		self:unlash(ship.id)
		self:untether(ship.id, false)
		self.emit("taken", ship, ShipWhirl.fate(ship.damage.health / ship.damage.maxHealth))
		return
	end
	local white = foam > 0.5
	if ship.foamy and not white and ring > 1 and s.t - (ship.calledAt or -100) > Maelstrom.CallEvery then
		ship.calledAt = s.t
		self.emit("lull", ship)
	end
	ship.foamy = white
	local fx, fz = ShipSim.forward(s.yaw)
	local hull, sails = ShipWhirl.strain(r :: number, foam, abs(fx * sz - fz * sx), s.sail, s.brace * (ship.hands.brace or 1))
	if hull > 0 or sails > 0 then
		ShipDamage.strain(ship.damage, hull * dt, sails * dt, s.t)
	end
	local w = self.whirls and self.whirls(s.x, s.z)
	local d = Maelstrom.Wrecks
	if w and s.t - (ship.wreckAt or -100) > d.Every then
		local body = ShipConfig.hull(ship.hull)
		for i = 1, d.Count do
			local x, z = ShipWhirl.wreck(w, i, s.t)
			for c = 1, 3 do
				local along = (c - 2) * body.length * 0.33
				local ox, oz = x - s.x - fx * along, z - s.z - fz * along
				local reach = d.Radius + body.beam * 0.52
				if ox * ox + oz * oz < reach * reach then
					ship.wreckAt = s.t
					local way = sqrt(s.u * s.u + s.w * s.w)
					local taken = hurt(self, ship, { amount = max(4, way - d.From0) * d.Damage, kind = "ram", side = math.sign(ox * -fz + oz * fx), section = c == 1 and "stern" or c == 3 and "bow" or nil }, nil)
					s.u *= 0.55
					self.emit("wreck", ship, taken, x, z)
					return
				end
			end
		end
	end
end

local function stepShip(self: World, ship: Ship, wind: ShipSim.Wind, dt: number)
	local s, d = ship.state, ship.damage
	if ship.gone then
		s.t += dt -- down the wall of water: nobody steers and nothing floats
		s.u *= 1 - dt
		s.x, s.y, s.z, s.yaw, s.pitch, s.roll = ShipWhirl.falling(ship.plunge, s.t - ship.gone)
		return
	end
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
	local hands = ship.hands
	m.speed, m.turn = mods.speed * (1 - slow) * (hands.speed or 1), mods.turn * (1 - slow) * (hands.turn or 1)
	m.accel, m.slope, m.load = (ship.stats.accel or 1) * (hands.accel or 1), ship.stats.slopePull or 1, hands.load or 0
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
	if s.dig > Combat.Oil.Soaks then
		ship.soakedAt = s.t
	end
	if self.sea.whirl then
		inWhirl(self, ship, dt)
		if ship.gone then
			return
		end
	end

	-- a breaking wave square on the side; in the race it is the strain that counts, or the wall of water itself would pass for a wave
	if s.t - ship.waveAt > 3 and (ship.ring or 0) < 2 then
		local hull = ShipConfig.hull(ship.hull)
		local fx, fz = ShipSim.forward(s.yaw)
		local r = hull.beam
		local gx = (self.sea.height(s.x + r, s.z, s.t) - self.sea.height(s.x - r, s.z, s.t)) / (2 * r)
		local gz = (self.sea.height(s.x, s.z + r, s.t) - self.sea.height(s.x, s.z - r, s.t)) / (2 * r)
		local slope = sqrt(gx * gx + gz * gz)
		if slope > Combat.WaveFrom then
			ship.waveAt = s.t
			local bearing = abs(gx * -fz + gz * fx) / slope
			local taken = ShipDamage.wave(d, slope, bearing, s.brace * (hands.brace or 1), s.t)
			if taken > 0 then
				self.emit("wave", ship, taken, bearing)
				self.emit("struck", ship, taken / d.maxHealth)
			end
		end
	end
	tellFate(self, ship, wasMast, wasCrippled, wasSinking, d.burning > 0 and ship.burntBy or nil)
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
				if id2 > id and not a.damage.sinkingAt and not b.damage.sinkingAt and not a.gone and not b.gone then
					touch(self, a, b)
				end
			end
		end
		self.t += dt
		for id, ship in self.ships do
			local d = ship.damage
			if ship.gone and self.t - ship.gone > Maelstrom.Swallow then
				self:remove(id, "swallowed")
			elseif d.sinkingAt and self.t - d.sinkingAt > Combat.SinkTime then
				self:remove(id, "sunk")
			elseif ship.left and self.t - max(ship.left, d.lastHit) > Combat.CombatHold and (if ship.keep then self.t > ship.keep else not ship.helm) then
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
				lit = ship.lit,
				noise = clamp(((ship.lit or 0) + 0.15 + 0.25 * s.sail + (s.t - ship.damage.lastHit < 10 and 0.3 or 0)) * (ship.stats.noise or 1), 0, 1),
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

-- The sea burns round her. share: how much of her lies in the fire; x, z: where it is hottest on her. Call it every Combat.Oil.Every seconds.
function ShipWorld.scorch(self: World, id: number, share: number, x: number, z: number): number
	local ship = self.ships[id]
	if not ship or ship.gone or ship.damage.sinkingAt or not (share > 0) then
		return 0
	end
	local O, d, t = Combat.Oil, ship.damage, ship.state.t
	share = min(share, 1)
	local wet = clamp(max(self.rain, 1 - (t - (ship.soakedAt or -1000)) / O.Dries), 0, 1)
	local dry = 1 - O.Wet * wet
	local owner, near = nil :: number?, O.Blame * O.Blame
	for _, c in self.casks do
		local gap = (c.x - x) ^ 2 + (c.z - z) ^ 2
		if c.till > t and gap < near then
			owner, near = c.from, gap
		end
	end
	if owner == id then
		owner = nil
	end
	local px = ShipSim.toShip(ship.state, x, ship.state.y, z)
	local burns = min(O.Burns[1] + (O.Burns[2] - O.Burns[1]) * share, d.maxHealth * O.Most) * dry * (1 - O.Brace * ship.state.brace)
	if t - (ship.scorchedAt or -1000) > O.Quiet then
		self.emit("scorched", ship, x, z)
	end
	ship.scorchedAt, ship.burntBy = t, owner
	return hurt(self, ship, {
		amount = d.maxHealth * O.Hull * O.Every * share * dry, sail = d.maxSails * O.Sails * O.Every * share * dry,
		kind = "fire", burn = burns, side = math.sign(px),
	}, owner)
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
	local lean = max(k, math.sqrt(k)) -- a leviathan strikes a great hull high on her side: she leans more than she is shoved
	s.vr += clamp((ix * -fz + iz * fx) * lean * -Combat.PushRoll, -Combat.PushRollMost, Combat.PushRollMost)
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
function ShipWorld.tether(self: World, id: number, target: any, pull: () -> number, where: () -> (number?, number?), isShip: boolean?)
	local ship = self.ships[id]
	if ship then
		ship.line = { to = target, pull = pull, where = where, ship = isShip == true, taut = false, was = nil, till = ship.state.t + (ShipConfig.weapon("KeelHarpoon").hold or 0) }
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

-- One step of repairs at sea (Company.mendCost says what it takes).
function ShipWorld.patch(self: World, id: number, hull: number, sails: number, mast: boolean)
	local ship = self.ships[id]
	if ship then
		ShipDamage.patch(ship.damage, hull, sails, mast)
		if hull > 0 then
			ship.planks = math.min(7, (ship.planks or 0) + 1) -- seen on her side until a yard takes her
		end
		self.emit("mended", ship, hull > 0 or sails > 0)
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
-- Purpose: how an NPC ship sails and fights: comes alongside, holds the range, times the volley on the roll, braces, breaks off, keeps clear of burning oil and uses it.
-- Dependencies: ShipConfig, ShipGunnery, ShipWhirl.
-- Public: ShipCaptain.new(world, opts) -> captain(ship, t) for ShipWorld.spawn's `captain`.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipGunnery = require(script.Parent:WaitForChild("ShipGunnery")) :: any
local ShipWhirl = require(script.Parent:WaitForChild("ShipWhirl")) :: any

local clamp, abs, pi, sqrt = math.clamp, math.abs, math.pi, math.sqrt

export type Opts = {
	sight: number?, range: number?, -- studs: when she turns on a ship, and how far off she likes to lie
	think: number?, -- seconds between decisions
	brace: number?, -- chance to brace against a volley in time
	casks: number?, -- oil casks she carries
	home: { x: number, z: number, radius: number }?, hostile: ((any) -> boolean)?,
}

local FIRE = 0.06 -- hotter than this and no captain steers there
local STRIDE, SEES, BERTH = 16, 8, 28 -- studs between two looks at the water, seconds of way she looks ahead, studs she keeps between hull and fire
local TURNS = 0.6 -- share of her best turning she counts on
local ROLLS = { 0, 0.8, -0.8 } -- astern, over the starboard rail, over the port rail
local CROWD = 0.55 -- share of her usual distance when there is fire on the prey's other side
local SOON = 7 -- seconds in which the prey must reach the oil
local LEAVES = 20 -- studs a second she must make herself: slower, and the oil spreads under her own keel
local LOOKS = { 0.3, -0.3, 0.6, -0.6, 1, -1, 1.5, -1.5, 2.2, -2.2 } -- radians off the wanted course, the nearest first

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
	local casks, veer = o.casks or 4, 0

	-- How hot the sea is on the way she would really take to a course, turning as slowly as she does: a look every few studs,
	-- by turns ahead of her port side, her keel and her starboard side.
	local function heatOn(s: any, yaw: number, reach: number, half: number, bend: number): number
		local n = math.ceil(reach / STRIDE)
		local x, z, head, worst = s.x, s.z, s.yaw, 0
		for i = 1, n do
			head += clamp(wrap(yaw - head), -bend, bend)
			local fx, fz = -math.sin(head), -math.cos(head)
			x += fx * STRIDE
			z += fz * STRIDE
			local out = (i % 3 - 1) * half
			worst = math.max(worst, world.heat(x - fz * out, z + fx * out) * (1.2 - 0.6 * i / n))
		end
		return worst
	end

	-- The wanted course, or the nearest one that leads clear of burning oil. All of them hot: the coolest.
	-- Once she has chosen a side she keeps to it while the fire lies in her way.
	local function clear(ship: any, want: number): number
		local s, hull = ship.state, ShipConfig.hull(ship.hull)
		local way = math.max(math.abs(s.u), hull.speed * 0.6)
		local reach, half = hull.length * 0.6 + 40 + way * SEES, hull.beam * 0.5 + BERTH
		local bend = STRIDE / way * hull.turn * TURNS
		local best, cool = want, heatOn(s, want, reach, half, bend)
		if cool < FIRE then
			veer = 0
			return want
		end
		for turn = 1, veer == 0 and 1 or 2 do
			local from = veer
			for _, off in LOOKS do
				if from == 0 or off * from * (turn == 1 and 1 or -1) > 0 then
					local hot = heatOn(s, want + off, reach, half, bend)
					if hot < FIRE then
						veer = off < 0 and -1 or 1
						return want + off
					elseif hot < cool then
						best, cool = want + off, hot
					end
				end
			end
		end
		return best
	end

	local function steer(ship: any, want: number)
		local s = ship.state
		if world.heat then
			want = clear(ship, want)
		end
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

	-- A cask over the rail where the prey is about to sail: right behind when it follows her, off the quarter when it cuts past.
	local function roll(ship: any, foe: any, t: number)
		local b = ShipConfig.hull(ship.hull).batteries.aft
		if casks < 1 or not b or ship.state.u < LEAVES or t < (ship.ready.aft or 0) then
			return
		end
		local s, f = ship.state, foe.state
		local fx, fz = -math.sin(f.yaw), -math.cos(f.yaw)
		local w, hull = ShipConfig.weapon(b.weapon), ShipConfig.hull(foe.hull)
		for _, off in ROLLS do
			local yaw = ShipGunnery.Facing.aft + off
			local shot = ShipGunnery.volley(s, "aft", yaw, 0, 0)[1]
			local x, _, z = ShipGunnery.at(shot, t + (w.falls or 1))
			local dx, dz = x - f.x, z - f.z
			local ahead, beside = dx * fx + dz * fz - hull.length * 0.5, abs(dx * fz - dz * fx)
			if ahead > 12 and ahead < math.max(f.u, 0) * SOON and beside < hull.beam * 0.5 + (w.radius or 0) and world:fire(ship.id, nil, "aft", yaw, 0) then
				casks -= 1
				return
			end
		end
	end

	return function(ship: any, t: number)
		ship.input.brace = t < braceTill
		if t < nextThink then
			return
		end
		nextThink = t + think
		local s = ship.state
		if world.sea.whirl then
			local r, foam, sx, sz = world.sea.whirl(s.x, s.z, s.t)
			if r and r < ShipConfig.Whirl.Shun then
				-- no prize is worth that: she turns and runs for it
				ship.input.sail, ship.input.brace = 3, false
				steer(ship, ShipWhirl.course(sx, sz, foam))
				return
			end
		end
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
		if gap < range * 2.2 then
			roll(ship, foe, t)
		end
		if gap > range * 2.2 then
			ship.input.sail = 3
			steer(ship, wrap(s.yaw + yaw))
			return
		end
		-- right behind her or bow to bow: a wise captain falls off and slackens sail, or the two lie locked for good
		if math.cos(yaw) > 0.75 and gap < (ShipConfig.hull(ship.hull).length + ShipConfig.hull(foe.hull).length) * 0.62 then
			ship.input.sail = 1
			steer(ship, wrap(s.yaw + yaw - (yaw > 0 and 1 or -1) * 1.1))
			return
		end
		-- alongside: the same course as the prey, edged in or out to keep the range
		side = yaw > 0 and 1 or -1
		local along = abs(wrap(f.yaw - s.yaw)) < pi / 2 and f.yaw or f.yaw + pi
		local lie = range
		if world.heat then
			-- fire beyond the prey: she closes in and leaves it no water but that
			local ux, uz = (f.x - s.x) / gap, (f.z - s.z) / gap
			local far = ShipConfig.hull(foe.hull).beam + 45
			if world.heat(f.x + ux * far, f.z + uz * far) > FIRE then
				lie = range * CROWD
			end
		end
		steer(ship, wrap(along + side * clamp((gap - lie) / range, -0.6, 0.6)))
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
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipPredict', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the helm's own copy of the ship: moves at once, takes the server's word, never jumps for the eye.
-- Dependencies: ShipConfig, ShipSim, ShipWhirl.
-- Public: ShipPredict.new(state, sea, wind), :steer(input), :frame(now, dt) -> pose, :server(packed, mods, inputLag), :fall(at).
--
-- The server's state is older than ours by half a round trip. We start again from
-- it, replay our own inputs up to now (5 to 10 steps of about 8 microseconds), and
-- let the small difference fade over EaseSeconds.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipSim = require(script.Parent:WaitForChild("ShipSim")) :: any
local ShipWhirl = require(script.Parent:WaitForChild("ShipWhirl")) :: any

local exp, abs, min, sqrt, sin = math.exp, math.abs, math.min, math.sqrt, math.sin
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
	if self.gone then -- over the brim of a whirlpool: she falls, nothing carries her
		local k = math.max(now - self.gone, 0)
		local p = self.pose
		p.x, p.y, p.z, p.yaw, p.pitch, p.roll = ShipWhirl.falling(self.plunge, k)
		return p
	end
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
	if self.sea.whirl then
		local r, foam, sx, sz = self.sea.whirl(pose.x, pose.z, now)
		if r then -- her timbers shake; for the eye alone
			local k = ShipWhirl.shudder(r, foam, sx, sz, ShipSim.forward(pose.yaw))
			pose.y += 0.16 * k * sin(now * 41) * (0.6 + 0.4 * sin(now * 5.3))
			pose.pitch += 0.0035 * k * sin(now * 37 + 1)
			pose.roll += 0.007 * k * sin(now * 46 + 2)
		end
	end
	return pose
end

function ShipPredict.fall(self: Predict, at: number)
	local p, s = self.pose, self.sim
	-- as she is seen now, so that nothing jumps
	self.gone, self.plunge = at, ShipWhirl.plunge(self.sea, { x = p.x, y = p.y, z = p.z, yaw = p.yaw, pitch = p.pitch, roll = p.roll, u = s.u, t = s.t })
end

-- The server's word. `lag`: seconds its input was behind ours when it wrote this state.
function ShipPredict.server(self: Predict, packed: { number }, mods: any?, lag: number?)
	if self.gone then
		return
	end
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
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipCamera', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: where the camera at the wheel stands: calm behind a heaving hull, one short kick when struck, and the foe never lost from the picture after a hit. Pure maths, no instances.
-- Dependencies: ShipConfig, ShipSim.
-- Public: ShipCamera.new(yaw, y) -> cam, .struck(cam, now, side, weight), .fight(cam, now, foeId), .foe(cam, now) -> id?, .touched(cam, now), .frame(cam, now, dt, view) -> x, y, z, yaw, pitch, roll, fov.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipSim = require(script.Parent:WaitForChild("ShipSim")) :: any

local exp, clamp, abs, sin, cos, rad, pi = math.exp, math.clamp, math.abs, math.sin, math.cos, math.rad, math.pi

local CFG = {
	SmallShip = 65, -- studs: behind anything shorter the camera comes nearer, or a skiff is a speck
	Up = 36, Back = 30, SideUp = 32, Fov = 70, Ease = 3.5, RollShare = 0.22, AboveSea = 7, AimZoom = 0.8,
	FightSeconds = 9, -- how long a foe counts as "the foe" after the last hit given or taken
	HoldSeconds = 3, -- and how long after a hit taken the camera keeps it in the picture
	Rest = 0.35, -- seconds the hand must be still before the camera helps
	Margin = rad(13), -- how far inside the edge of the picture the foe is kept
	Reach = rad(115), -- a foe further round than this is left alone: no half turns nobody asked for
	Follow = 5, -- how quickly it is brought back (1/s)
	Wider = 0.14, -- how much further back she stands meanwhile
	Ahead = 1.4, WaveFrom = 5, WaveFull = 18, -- a wave that stands this much higher, this many ship lengths ahead, is one the captain must see past the sails
	PeekUp = 0.2, PeekMax = 26, PeekOut = 1.3, PeekBack = 0.45, -- ship lengths up, studs at most, and how quickly there and back (1/s). Never to the side: the captain stays in the middle
	SteepFrom = 1500, SteepFull = 1000, SteepEase = 1.6, SteepLift = 0.1, SteepMost = 0.35, -- on a whirlpool's slope (studs from its middle) the camera leans with the ship and a little higher, so deck, crew and the course over the stern stay in the picture (1/s, then parts of its distance, radians)
	Kick = 1.3, KickRoll = 0.022, KickEase = 11, -- studs, radians, 1/s: one push, no shaking
}

export type Look = { yaw: number, pitch: number }
export type View = {
	pose: { x: number, y: number, z: number, yaw: number, roll: number, pitch: number? }, hull: string, sail: number, look: Look, aiming: boolean,
	foe: { x: number, z: number }?, aspect: number, sea: (number, number) -> number,
	whirl: number?, -- studs from the middle of a whirlpool she is in
}
export type Cam = {
	yaw: number, y: number, hold: number, wide: number, kick: number, side: number, peek: number, steep: number, tilt: number,
	foeId: number?, foeTill: number, touchedAt: number,
}

local ShipCamera = { CFG = CFG }

local function wrap(a: number): number
	return (a + pi) % (2 * pi) - pi
end

function ShipCamera.new(yaw: number, y: number): Cam
	return { yaw = yaw, y = y, hold = -1, wide = 0, kick = 0, side = 1, peek = 0, steep = 0, tilt = 0, foeId = nil, foeTill = -1, touchedAt = -1 }
end

-- weight 0 to 1. Blows that arrive together make one kick, not a rattle.
function ShipCamera.struck(c: Cam, now: number, side: number, weight: number)
	c.hold = now + CFG.HoldSeconds
	if c.kick < 0.15 then
		c.kick, c.side = clamp(weight, 0.3, 1), side < 0 and -1 or 1
	end
end

function ShipCamera.fight(c: Cam, now: number, foeId: number)
	c.foeId, c.foeTill = foeId, now + CFG.FightSeconds
end

function ShipCamera.foe(c: Cam, now: number): number?
	return now < c.foeTill and c.foeId or nil
end

-- The player moved the camera: for a moment it is theirs alone.
function ShipCamera.touched(c: Cam, now: number)
	c.touchedAt = now
end

function ShipCamera.frame(c: Cam, now: number, dt: number, v: View): (number, number, number, number, number, number, number)
	local pose, look, hull = v.pose, v.look, ShipConfig.hull(v.hull)
	-- it follows the ship's course and height softly, so the hull heaves and leans inside a calm picture
	c.yaw += wrap(pose.yaw - c.yaw) * (1 - exp(-dt * CFG.Ease * 0.5))
	c.y += (pose.y - c.y) * (1 - exp(-dt * CFG.Ease))
	local fov = CFG.Fov + (v.sail > 2 and 4 * (v.sail - 2) or 0) - (v.aiming and 8 or 0)
	local holding = v.foe ~= nil and now < c.hold
	c.wide += ((holding and 1 or 0) - c.wide) * (1 - exp(-dt * 2.5))
	c.kick *= exp(-dt * CFG.KickEase)

	-- a sea is coming up over the bow and the sails hide it: rise above it, then come down slowly
	local ahead = hull.length * CFG.Ahead
	local wave = v.sea(pose.x - sin(pose.yaw) * ahead, pose.z - cos(pose.yaw) * ahead) - v.sea(pose.x, pose.z)
	local peek = cos(look.yaw) > 0.7 and not v.aiming and clamp((wave - CFG.WaveFrom) / (CFG.WaveFull - CFG.WaveFrom), 0, 1) or 0
	c.peek += (peek - c.peek) * (1 - exp(-dt * (peek > c.peek and CFG.PeekOut or CFG.PeekBack)))

	local r = v.whirl
	local steep = r and not v.aiming and clamp((CFG.SteepFrom - r) / (CFG.SteepFrom - CFG.SteepFull), 0, 1) or 0
	local slow = 1 - exp(-dt * CFG.SteepEase)
	c.steep += (steep - c.steep) * slow
	c.tilt += (clamp(pose.pitch or 0, -CFG.SteepMost, CFG.SteepMost) - c.tilt) * slow
	local lean = (c.tilt - CFG.SteepLift) * c.steep * math.max(cos(look.yaw), 0)

	local function stand(): (number, number, number)
		local yaw = c.yaw + look.yaw
		local broad = abs(sin(look.yaw))
		local eye = hull.eye
		if eye then -- what stands behind her wheel is too high to look over: from just in front of it, and out past her side when one looks round
			local k = clamp((broad - 0.35) / 0.65, 0, 1)
			k = k * k * (3 - 2 * k)
			local away = (eye.back + (eye.side - eye.back) * k) * (1 + CFG.Wider * c.wide * k)
			local over = eye.up + (hull.length * CFG.SideUp / 100 - eye.up) * k
			-- it goes with her as she pitches, or what stands behind it would tip through it; only the horizon stays level
			local tip = clamp(pose.pitch or 0, -0.5, 0.5) * (1 - k)
			away = away * cos(tip) + eye.up * sin(tip)
			return pose.x + sin(yaw) * away, c.y + over - eye.back * sin(tip) * 0.6 + math.min(hull.length * CFG.PeekUp, CFG.PeekMax) * c.peek - away * math.tan(lean), pose.z + cos(yaw) * away
		end
		local back = (hull.length * 0.62 + CFG.Back * clamp(hull.length / CFG.SmallShip, 0.4, 1) + ShipSim.stage(v.sail, "cameraBack")) * (1 - 0.35 * broad) * (v.aiming and CFG.AimZoom or 1) * (1 + CFG.Wider * c.wide)
		local up = (CFG.Up + (CFG.SideUp - CFG.Up) * broad) * math.max(hull.length / 100, 0.3)
		return pose.x + sin(yaw) * back, c.y + up + math.min(hull.length * CFG.PeekUp, CFG.PeekMax) * c.peek - back * math.tan(lean), pose.z + cos(yaw) * back
	end

	local x, y, z = stand()
	if holding and v.foe and now - c.touchedAt > CFG.Rest then
		-- the foe slides towards the edge as we roll and turn: bring it back inside, never past the edge it came from
		local half = math.atan(math.tan(rad(fov) / 2) * v.aspect)
		local foe = v.foe :: { x: number, z: number }
		local off = wrap(math.atan2(-(foe.x - x), -(foe.z - z)) - (c.yaw + look.yaw))
		local over = abs(off) - (half - CFG.Margin)
		if over > 0 and abs(off) < CFG.Reach then
			look.yaw += (off > 0 and 1 or -1) * over * (1 - exp(-dt * CFG.Follow))
			x, y, z = stand()
		end
	end
	local yaw = c.yaw + look.yaw
	-- pushed away from the side the blow came from
	local shove = -c.side * c.kick * CFG.Kick
	x += cos(pose.yaw) * shove
	z -= sin(pose.yaw) * shove
	y = math.max(y, v.sea(x, z) + CFG.AboveSea)
	return x, y, z, yaw, look.pitch + lean, pose.roll * CFG.RollShare * cos(look.yaw) + c.side * c.kick * CFG.KickRoll, fov
end

return ShipCamera
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipFire', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: a burning or broken ship seen from afar: low dark flames and smoke that leans and thins away with the wind.
-- Dependencies: ObjectPool, ElysiumTheme, ShipConfig. Client only.
-- Public: ShipFire.show(id, hullId, cf, burning, wounded, wind, distance), .seat(id, x, y, z), .drop(id), .frame(now), .setQuality(level).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local C = Theme.Color

local CFG = {
	Range = 1400, -- studs from the camera
	Most = 6, -- ships that smoke at once
	Life = { Smoke = 6.5, Flame = 0.9 }, -- seconds
	SmokeRate = { [0] = 4, 7, 11, 16 }, -- by quality; at 0 a thin plume still says "she burns"
	FlameRate = { [0] = 6, 10, 16, 24 },
	Wounded = 0.45, -- share of the smoke when nothing burns any more
	Wind = 15, -- studs/s2 on the smoke at wind strength 1; drag turns it into a steady lean
	Size = 0.4, -- widest puff as a share of the hull's length
}

local ShipFire = {}
local quality = 2
local folder = Instance.new("Folder")
folder.Name = "ShipFire"
local seats: { [number]: any } = {}
local places: { [number]: Vector3 } = {} -- where the last burning bolt struck, in ship space
local fading: { { part: Instance, till: number } } = {}
local count = 0

local function key(t: number, v: number): NumberSequenceKeypoint
	return NumberSequenceKeypoint.new(t, v)
end

local pool = ObjectPool.new(function(): Instance
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = "Fire", Vector3.new(7, 1, 9), 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name, smoke.Texture, smoke.Enabled = "Smoke", "rbxasset://textures/particles/smoke_main.dds", false
	-- dark and close over the deck, wide, pale and nearly gone at the top
	smoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C.Abyss), ColorSequenceKeypoint.new(0.25, C.Bg),
		ColorSequenceKeypoint.new(0.6, C.Fog), ColorSequenceKeypoint.new(1, C.InkFaint),
	})
	smoke.Transparency = NumberSequence.new({ key(0, 0.55), key(0.08, 0.22), key(0.35, 0.5), key(0.7, 0.84), key(1, 1) })
	smoke.Lifetime = NumberRange.new(CFG.Life.Smoke * 0.7, CFG.Life.Smoke)
	smoke.Speed, smoke.SpreadAngle = NumberRange.new(13, 18), Vector2.new(9, 9)
	smoke.Rotation, smoke.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-14, 14)
	smoke.Drag, smoke.LightInfluence, smoke.EmissionDirection = 0.9, 1, Enum.NormalId.Top
	smoke.Parent = p
	local flame = Instance.new("ParticleEmitter")
	flame.Name, flame.Texture, flame.Enabled = "Flame", "rbxasset://textures/particles/fire_main.dds", false
	-- whale oil burns dark red (the book), not yellow
	flame.Color = ColorSequence.new(C.Alarm, C.WineSoft)
	flame.Transparency = NumberSequence.new({ key(0, 0.6), key(0.2, 0.15), key(1, 1) })
	flame.Lifetime = NumberRange.new(CFG.Life.Flame * 0.6, CFG.Life.Flame)
	flame.Speed, flame.SpreadAngle = NumberRange.new(6, 11), Vector2.new(12, 12)
	flame.Rotation = NumberRange.new(-20, 20)
	flame.LightEmission, flame.LightInfluence, flame.ZOffset, flame.EmissionDirection = 0.5, 0, 1, Enum.NormalId.Top
	flame.Parent = p
	return p
end, CFG.Most)

local function build(hullId: string): any
	local part = pool:take() :: BasePart
	local smoke, flame = part:FindFirstChild("Smoke") :: ParticleEmitter, part:FindFirstChild("Flame") :: ParticleEmitter
	local wide = ShipConfig.hull(hullId).length * CFG.Size
	smoke.Size = NumberSequence.new({ key(0, wide * 0.2), key(0.3, wide * 0.55), key(1, wide) })
	flame.Size = NumberSequence.new({ key(0, wide * 0.1), key(0.3, wide * 0.15), key(1, wide * 0.03) })
	folder.Parent = workspace
	part.Parent = folder
	return { part = part, smoke = smoke, flame = flame, shown = "" }
end

function ShipFire.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
	for _, s in seats do
		s.shown = ""
	end
end

-- A burning bolt struck here (ship space): that is where she burns.
function ShipFire.seat(id: number, x: number, y: number, z: number)
	places[id] = Vector3.new(x * 0.6, y, z) -- a little inboard
end

local function put(id: number)
	local s = seats[id]
	if not s then
		return
	end
	seats[id] = nil
	count -= 1
	s.smoke.Enabled, s.flame.Enabled = false, false
	-- what is in the air already drifts off before the emitter goes back
	table.insert(fading, { part = s.part, till = workspace:GetServerTimeNow() + CFG.Life.Smoke })
end

-- Call for a drawn ship when it moves. wind: { x, z, strength }.
function ShipFire.show(id: number, hullId: string, cf: CFrame, burning: boolean, wounded: boolean, wind: any, distance: number)
	if not (burning or wounded) or distance > CFG.Range then
		put(id)
		return
	end
	local s = seats[id]
	if not s then
		if count >= CFG.Most then
			return
		end
		s = build(hullId)
		seats[id] = s
		count += 1
	end
	local hull = ShipConfig.hull(hullId)
	local at = places[id] or Vector3.new(0, 0, hull.length * 0.1)
	-- upright however the deck leans: smoke rises from the sea's up, not the ship's
	s.part.CFrame = CFrame.new(cf * Vector3.new(at.X, hull.deck + 0.5, at.Z))
	local state = (burning and "b" or "w") .. quality
	if s.shown ~= state then
		s.shown = state
		s.smoke.Rate = CFG.SmokeRate[quality] * (burning and 1 or CFG.Wounded)
		s.flame.Rate = CFG.FlameRate[quality]
		s.smoke.Enabled, s.flame.Enabled = true, burning
	end
	local push = CFG.Wind * wind.strength
	if s.windX ~= wind.x or s.windZ ~= wind.z or s.push ~= push then
		s.windX, s.windZ, s.push = wind.x, wind.z, push
		s.smoke.Acceleration = Vector3.new(wind.x * push, 1.5, wind.z * push)
		s.flame.Acceleration = Vector3.new(wind.x * push * 0.7, 6, wind.z * push * 0.7)
	end
end

function ShipFire.drop(id: number)
	put(id)
	places[id] = nil
end

function ShipFire.frame(now: number)
	for i = #fading, 1, -1 do
		if now > fading[i].till then
			pool:give(fading[i].part)
			table.remove(fading, i)
		end
	end
end

return ShipFire
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ThrownSheet', class = 'ModuleScript', source = [=[
--!strict
--!native
--!optimize 2
-- Purpose: water thrown out of the sea as one connected sheet: it leaves along a line, rises, thins, bends over, tears into webs, strands and beads and falls back. Plain numbers, no instances; knows nothing of what threw it (bows, leviathans).
-- Dependencies: none. Colour and light are the caller's: the picture says how white, how thick and how much water there is.
-- Public: new(shape) -> sheet; :launch(strip, i, x, y, z, vx, vy, vz, force) for every point of the line before each :step(dt, surface, landed, hold?); :drop(x, y, z, vx, vy, vz, size, mist?); :lay(ex, ey, ez) fills .x .y .z .nx .ny .nz .u .v .a (clearness, 1 but for mist) of .faces (u < 0: a loose drop, u + 2 and v run -1..1 across it); :paint(out) fills the picture, .width by .height, repeats downwards; .flying = anything in the air; .windX .windZ.

local clamp, max, min, sin, floor, sqrt, noise, abs = math.clamp, math.max, math.min, math.sin, math.floor, math.sqrt, math.noise, math.abs
local readu8, writeu8, writeu32 = buffer.readu8, buffer.writeu8, buffer.writeu32

-- For water thrown by something of 100 studs. Lengths grow with size, times and speeds with its square root.
local C = {
	Every = 0.075, -- seconds between two rows of water
	Fall = 31, Air = 0.35, -- studs/s2; drag of the air
	Leaves = 3.2, Firm = 5, -- thrown slower than this it is no sheet; from there on to a whole one
	Whole = 0.16, Holds = 1.05, -- a sheet thrown at 20 studs/s stays whole so long, then tears for so long
	Ragged = 0.6, Bursts = 9, -- how torn the crest of a blow is, and how much harder than the row before it a throw must be to count as one
	Stray = 0.3, -- no two bits fly quite the same way: strands wander
	Pulls = 3.3, -- how many times its width a bit may be pulled before it tears
	Apart = 1.5, -- how far the two skins part each second
	Beads = 7, Sheds = 2.6, Bead = { 0.05, 0.2 }, -- from which throw it sheds loose drops, how many a second, their size in studs
	Mist = 0.4, Puff = { 1.6, 3.4 }, Hangs = 1.1, Spray = 1.5, Veil = 0.2, -- which share of them is a soft puff of fine spray, its size in studs, how long it hangs, how long a patch of heavy spray lives, how thick it is
	Milk = 0.5, Edge = 7, -- how white whole water is; how sharp its edges
	Foot = 0.8, -- how torn it is where it goes into the sea
	Haze = 0.3, -- how much fine spray hangs where a sheet has just torn
	Thin = 0.5, -- a body of water (shape.body) stays whole until it is this thin, in studs; then its lip breaks
	Sinks = 5, -- studs/s with which it goes under where it has landed
}

-- strips: separate lines (port and starboard); points along each; rows of water in the air; fine: picture dots between two points; skins 1 or 2; drops; size in studs of what throws it; gap: studs between two points; ends: how torn the two ends of the line are (none on a ring); body: how thick the water leaves, in studs for 100 of size: a solid swell with a thin lip (needs 2 skins) and not a film
export type Shape = { strips: number, points: number, rows: number, fine: number, skins: number, drops: number, size: number, gap: number, ends: number?, body: number? }
export type Surface = (number, number) -> number
export type Landed = (number, number, number, number, number, number) -> () -- strip, x, z, vx, vz, how much water (about 0..1.3)
export type Hold = (any, number, number) -> () -- sheet, strip, which bit: the caller may push it out of its own body or set .down

local ThrownSheet = {}
ThrownSheet.__index = ThrownSheet

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Noise that repeats after `wrap` steps both ways.
local function hash(x: number, y: number, q: number): number
	local a = sin(x * 127.1 + y * 311.7 + q * 74.7) * 43758.5453
	return a - floor(a)
end
local function grain(x: number, y: number, wx: number, wy: number, q: number): number
	local X, Y = floor(x), floor(y)
	local f, e = x - X, y - Y
	local u, v = f * f * (3 - 2 * f), e * e * (3 - 2 * e)
	local a, b = hash(X % wx, Y % wy, q), hash((X + 1) % wx, Y % wy, q)
	local c, d = hash(X % wx, (Y + 1) % wy, q), hash((X + 1) % wx, (Y + 1) % wy, q)
	return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v
end

-- Turns a field into shares: 0.3 then means that three tenths of the picture lie lower. So `torn by 0.3` tears three tenths away.
local function even(field: { number }): buffer
	local n = #field
	local order = table.create(n, 0)
	for i = 1, n do
		order[i] = i
	end
	table.sort(order, function(a, b)
		return field[a] < field[b]
	end)
	local out = buffer.create(n)
	for rank, i in order do
		writeu8(out, i - 1, floor((rank - 1) / n * 255.99))
	end
	return out
end

-- How a sheet tears: webs between strands first, then the strands into drops. Sideways along the hull, down the way it flies.
local function tearing(w: number, h: number): buffer
	local field = table.create(w * h, 0)
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local u, v = x / w, y / h
			local bend = 0.06 * (grain(u * 9, v * 14, 9, 14, 1) - 0.5) + 0.03 * (grain(u * 24, v * 34, 24, 34, 2) - 0.5)
			local p = u + bend
			local strand = grain(p * 26, v * 17, 26, 17, 3) * 0.5 + grain(p * 70, v * 48, 70, 48, 4) * 0.5
			local web = grain(p * 38, v * 40, 38, 40, 5)
			local bead = grain(p * 95, v * 118, 95, 118, 6)
			field[y * w + x + 1] = 0.42 * strand + 0.28 * web + 0.3 * bead
		end
	end
	return even(field)
end

local torn: { [number]: buffer } = {}

function ThrownSheet.new(shape: Shape)
	local n, rows, strips, skins, fine = shape.points, shape.rows, shape.strips, shape.skins, shape.fine
	local cells = strips * skins * (rows + 1) * n
	local faces = {}
	for q = 0, strips * skins - 1 do
		for r = 0, rows - 1 do
			for i = 1, n - 1 do
				local a = q * (rows + 1) * n + r * n + i
				table.insert(faces, { a, a + 1, a + n })
				table.insert(faces, { a + 1, a + n + 1, a + n })
			end
		end
	end
	for d = 0, shape.drops - 1 do
		local a = cells + d * 4 + 1
		table.insert(faces, { a, a + 1, a + 2 })
		table.insert(faces, { a + 1, a + 3, a + 2 })
	end
	local corners = cells + shape.drops * 4
	local function zeros(many: number): { number }
		return table.create(many, 0)
	end
	local w, h = (n - 1) * fine, rows * fine
	if not torn[w * 4096 + h] then
		torn[w * 4096 + h] = tearing(w, h)
	end
	local many, lip = strips * rows * n, strips * n
	local size = shape.size / 100
	return setmetatable({
		strips = strips, points = n, rows = rows, skins = skins, fine = fine, faces = faces, corners = corners, cells = cells,
		size = size, slow = sqrt(size), gap = shape.gap, ends = shape.ends or 0, body = shape.body and shape.body * size, thick = zeros(many), front = zeros(many), width = w * strips * skins, height = h, one = w, torn = torn[w * 4096 + h],
		x = zeros(corners), y = zeros(corners), z = zeros(corners), nx = zeros(corners), ny = table.create(corners, 1), nz = zeros(corners), u = zeros(corners), v = zeros(corners), a = table.create(corners, 1),
		-- the line it leaves from, now
		lx = zeros(lip), ly = zeros(lip), lz = zeros(lip), lvx = zeros(lip), lvy = zeros(lip), lvz = zeros(lip), lforce = zeros(lip),
		-- bits of water, row by row
		px = zeros(many), py = zeros(many), pz = zeros(many), vx = zeros(many), vy = zeros(many), vz = zeros(many), force = zeros(many), age = table.create(many, 99), down = table.create(many, 1), tear = table.create(many, 1), area = table.create(many, 1), ragged = zeros(many), reach = zeros(many),
		row = 0, due = 0, born = 0, flying = false, placed = false,
		drops = shape.drops, dx = zeros(shape.drops), dy = zeros(shape.drops), dz = zeros(shape.drops), dvx = zeros(shape.drops), dvy = zeros(shape.drops), dvz = zeros(shape.drops), dsize = zeros(shape.drops), dage = table.create(shape.drops, 99), dspray = table.create(shape.drops, false), dmist = table.create(shape.drops, false), nextDrop = 0, count = 0,
		windX = 0, windZ = 0,
	}, ThrownSheet)
end

-- Where point i of a strip's line is now, how fast water leaves it there and with what force (studs/s; under C.Leaves nothing flies).
function ThrownSheet.launch(self: any, strip: number, i: number, x: number, y: number, z: number, vx: number, vy: number, vz: number, force: number)
	local c = (strip - 1) * self.points + i
	self.lx[c], self.ly[c], self.lz[c], self.lvx[c], self.lvy[c], self.lvz[c], self.lforce[c] = x, y, z, vx, vy, vz, force
end

function ThrownSheet.drop(self: any, x: number, y: number, z: number, vx: number, vy: number, vz: number, size: number, mist: boolean?, spray: boolean?)
	if self.drops == 0 then
		return
	end
	local i = self.nextDrop % self.drops + 1
	self.nextDrop = i
	self.dx[i], self.dy[i], self.dz[i], self.dvx[i], self.dvy[i], self.dvz[i], self.dsize[i], self.dage[i], self.dmist[i], self.dspray[i] = x, y, z, vx, vy, vz, size, 0, mist == true, spray == true
end

function ThrownSheet.step(self: any, dt: number, surface: Surface, landed: Landed?, hold: Hold?)
	local n, rows, slow = self.points, self.rows, self.slow
	local every, holds, fall, leaves = C.Every * slow, C.Holds * slow, C.Fall, C.Leaves * slow
	-- every so often a new row leaves; between two rows the youngest is still on its way
	if not self.placed then -- water not yet thrown waits at its line, or the skin is drawn out to the world's middle
		self.placed = true
		for o = 1, self.strips * rows * n do
			local c = (o - 1) // (rows * n) * n + (o - 1) % n + 1
			self.px[o], self.py[o], self.pz[o] = self.lx[c], self.ly[c] - 2 * self.size, self.lz[c]
		end
	end
	self.due += dt
	if self.due >= every then
		self.due -= every
		self.row = (self.row + 1) % rows
		self.born += 1
		local fine = self.body and 0.31 or 0.83 -- a body of water bends in long curves
		for q = 1, self.strips do
			for i = 1, n do
				local c, o = (q - 1) * n + i, ((q - 1) * rows + self.row) * n + i
				local stray = self.lforce[c] * (self.body and C.Stray * 0.35 or C.Stray)
				self.px[o], self.py[o], self.pz[o] = self.lx[c], self.ly[c], self.lz[c]
				self.vx[o] = self.lvx[c] + noise(i * fine, self.born * 0.61, q * 5.3) * stray
				self.vy[o] = self.lvy[c] + noise(i * fine * 0.86, self.born * 0.53, q * 7.9) * stray * 0.7
				self.vz[o] = self.lvz[c] + noise(i * fine, self.born * 0.61, q * 9.7) * stray
				local before = ((q - 1) * rows + (self.row - 1) % rows) * n + i
				self.ragged[o] = max(clamp((self.lforce[c] - self.force[before]) / (C.Bursts * slow), 0, 1), self.ragged[before] * 0.62) * C.Ragged -- the first water of a blow is its crest: it goes in fingers from the start
				self.front[o] = max(clamp((self.lforce[c] - self.force[before]) / (C.Bursts * 0.5 * slow), 0, 1), self.front[before] * 0.66) -- how near the lip of its blow it is
				self.force[o], self.age[o], self.tear[o] = self.lforce[c], 0, 0
				self.down[o] = self.lforce[c] > leaves and 0 or 1
			end
		end
	end
	local windX, windZ = self.windX, self.windZ
	local px, py, pz, vx, vy, vz, down, age, force, tear = self.px, self.py, self.pz, self.vx, self.vy, self.vz, self.down, self.age, self.force, self.tear
	local life = every * rows + 0.2 * slow
	local flying, body = false, self.body
	for q = 1, self.strips do
		for o = (q - 1) * rows * n + 1, q * rows * n do
			local old = age[o] + dt
			age[o] = old
			if old > life then
				continue
			end
			if down[o] == 1 then
				-- it is sea again and sinks into it, so what still flies stays joined to the water
				local y = surface(px[o], pz[o])
				px[o] += vx[o] * 0.4 * dt
				pz[o] += vz[o] * 0.4 * dt
				if not body then
					tear[o] = min(tear[o] + dt * 6 / slow, 1.1)
				end
				py[o] = max(min(py[o], y - 0.3) - C.Sinks * slow * dt, y - 3.5 * self.size)
				continue
			end
			flying = true
			local loose = smooth(old / holds)
			local drag = C.Air / slow * (0.25 + loose) * dt
			vx[o] += (windX - vx[o]) * drag
			vz[o] += (windZ - vz[o]) * drag
			vy[o] -= fall * dt + vy[o] * drag * 0.6
			px[o] += vx[o] * dt
			py[o] += vy[o] * dt
			pz[o] += vz[o] * dt
			if hold then
				hold(self, q, o)
				if down[o] == 1 then
					continue
				end
			end
			-- how far this bit has torn: with time, and sooner if it was thrown lightly
			local hard = force[o] / slow
			local whole = clamp((old - C.Whole * slow * hard / 20) / (holds * (0.45 + hard / 28)), 0, 1)
			if not body then
				tear[o] = whole + self.ragged[o] * (1 - whole) * min(old / (0.12 * slow), 1)
			end
			if vy[o] < 0 and py[o] < surface(px[o], pz[o]) - 0.25 then
				down[o], tear[o] = 1, body and tear[o] or max(tear[o], C.Foot)
				if landed then
					landed(q, px[o], pz[o], vx[o], vz[o], min(hard / 24, 1.3))
				end
			elseif self.drops > 0 and tear[o] > 0.2 and hard > C.Beads then
				self.count += 1
				local g = self.count
				if hash(g, 1, 3) < dt / slow * C.Sheds * self.drops / 200 then
					local s = slow * 6
					local mist = hash(g, 6, 3) < C.Mist
					self:drop(px[o], py[o], pz[o], vx[o] + (hash(g, 2, 3) - 0.5) * s, vy[o] + (hash(g, 3, 3) - 0.4) * s, vz[o] + (hash(g, 4, 3) - 0.5) * s, (mist and C.Puff[1] + C.Puff[2] * hash(g, 5, 3) or C.Bead[1] + C.Bead[2] * hash(g, 5, 3) ^ 3) * self.size * (mist and self.size > 1.5 and 0.5 or 1), mist and self.size <= 1.5, mist and self.size > 1.5) -- at a great side fine spray would hang there like smoke
				end
			end
		end
	end
	for i = 1, self.drops do
		if self.dage[i] < (self.dmist[i] and C.Hangs or self.dspray[i] and C.Spray or 4) * slow then
			flying = true
			self.dage[i] += dt
			local mist = self.dmist[i]
			local drag = C.Air / slow * dt * (mist and 6 or self.dspray[i] and 3 or 1) -- fine spray is soon carried by the air alone
			self.dvx[i] += (windX - self.dvx[i]) * drag
			self.dvz[i] += (windZ - self.dvz[i]) * drag
			self.dvy[i] -= fall * dt * (mist and 0.35 or 1) + self.dvy[i] * drag * 0.6
			self.dx[i] += self.dvx[i] * dt
			self.dy[i] += self.dvy[i] * dt
			self.dz[i] += self.dvz[i] * dt
			if self.dvy[i] < 0 and self.dy[i] < surface(self.dx[i], self.dz[i]) then
				self.dage[i] = 99
			end
		end
	end
	self.flying = flying
end

-- Where every corner stands now, in the caller's world. Call before :paint().
function ThrownSheet.lay(self: any, ex: number, ey: number, ez: number)
	local n, rows, strips = self.points, self.rows, self.strips
	local X, Y, Z, NX, NY, NZ, U, V = self.x, self.y, self.z, self.nx, self.ny, self.nz, self.u, self.v
	local px, py, pz, area = self.px, self.py, self.pz, self.area
	local every, all = C.Every * self.slow, strips * self.skins
	-- how far each bit has been pulled apart from its neighbours: it can't stay whole for ever
	local gap, tall = self.gap, every * 30 * self.slow
	for q = 0, strips - 1 do
		for r = 0, rows - 1 do
			for i = 1, n - 1 do
				local a, b = (q * rows + r) * n + i, (q * rows + (r + 1) % rows) * n + i
				local x, y, z = px[a + 1] - px[a], py[a + 1] - py[a], pz[a + 1] - pz[a]
				local d = sqrt(x * x + y * y + z * z) / gap
				if r ~= self.row then
					x, y, z = px[b] - px[a], py[b] - py[a], pz[b] - pz[a]
					d = max(d, sqrt(x * x + y * y + z * z) / tall)
				end
				self.reach[a] = d
			end
		end
	end
	-- and where one is gone, what touches it goes too, or its rim would be drawn out across the gap as a line
	local wide, far = self.reach, C.Pulls * 2
	for q = 0, strips - 1 do
		for r = 0, rows - 1 do
			local a, b, c = (q * rows + r) * n, (q * rows + (r + 1) % rows) * n, (q * rows + (r - 1) % rows) * n
			for i = 1, n - 1 do
				local d = wide[a + i]
				if d < far and (wide[b + i] >= far or wide[c + i] >= far or i > 1 and wide[a + i - 1] >= far or i < n - 1 and wide[a + i + 1] >= far) then
					d = far
				end
				area[a + i] = d
			end
		end
	end
	if self.body then
		self:swell()
	end
	for q = 1, strips do
		local base = (q - 1) * (rows + 1) * n
		for r = 0, rows do
			for i = 1, n do
				local c = base + r * n + i
				U[c] = ((q - 1) + (i - 1) / (n - 1) * 0.98 + 0.01) / all
				if r == 0 then
					local o = (q - 1) * n + i
					X[c], Y[c], Z[c] = self.lx[o], self.ly[o] - 0.5 * self.size, self.lz[o]
					V[c] = (self.born % rows + self.due / every) / rows
				else
					local o = ((q - 1) * rows + (self.row - r + 1) % rows) * n + i
					X[c], Y[c], Z[c] = px[o], py[o], pz[o]
					V[c] = (self.born % rows - r + 1) / rows
				end
			end
		end
		for r = 0, rows do
			for i = 1, n do
				local c = base + r * n + i
				local e, w = i < n and c + 1 or c, i > 1 and c - 1 or c
				local d, u = r < rows and c + n or c, r > 0 and c - n or c
				local ax, ay, az, bx, by, bz = X[e] - X[w], Y[e] - Y[w], Z[e] - Z[w], X[d] - X[u], Y[d] - Y[u], Z[d] - Z[u]
				local mx, my, mz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
				local m = sqrt(mx * mx + my * my + mz * mz)
				if m > 1e-4 then
					m = my < 0 and -m or m
					NX[c], NY[c], NZ[c] = mx / m, my / m, mz / m
				end
			end
		end
	end
	-- the second skin: the same water a little apart, torn in its own way, so that it has depth
	if self.skins > 1 then
		local many = strips * (rows + 1) * n
		local part, late = C.Apart * self.slow, 1.4 * self.slow
		for q = 1, strips do
			for r = 0, rows do
				for i = 1, n do
					local c = (q - 1) * (rows + 1) * n + r * n + i
					local d = c + many
					if self.body then
						local t = r == 0 and self.thick[((q - 1) * rows + self.row) * n + i] or self.thick[((q - 1) * rows + (self.row - r + 1) % rows) * n + i]
						local hx, hy, hz = NX[c] * t * 0.5, NY[c] * t * 0.5, NZ[c] * t * 0.5
						X[d], Y[d], Z[d], X[c], Y[c], Z[c] = X[c] - hx, Y[c] - hy, Z[c] - hz, X[c] + hx, Y[c] + hy, Z[c] + hz
						NX[d], NY[d], NZ[d], U[d], V[d] = -NX[c], -NY[c], -NZ[c], U[c] + strips / all, V[c]
						continue
					end
					local off = r == 0 and 0 or min(self.age[((q - 1) * rows + (self.row - r + 1) % rows) * n + i], late) * part * (0.75 + noise(i * 0.31, (self.born - r) * 0.13, q * 3.3))
					X[d], Y[d], Z[d] = X[c] + NX[c] * off, Y[c] + NY[c] * off, Z[c] + NZ[c] * off
					NX[d], NY[d], NZ[d], U[d], V[d] = NX[c], NY[c], NZ[c], U[c] + strips / all, V[c]
				end
			end
		end
	end
	for i = 1, self.drops do
		local c = self.cells + (i - 1) * 4
		local x, y, z = self.dx[i], self.dy[i], self.dz[i]
		local lx, ly, lz = ex - x, ey - y, ez - z
		local far = sqrt(lx * lx + ly * ly + lz * lz)
		local mist = self.dmist[i]
		local spray = self.dspray[i]
		local old = self.dage[i] / ((mist and C.Hangs or spray and C.Spray or 4) * self.slow)
		local live = old < 1 and far > 14
		if not live then
			x, y, z = self.lx[1], self.ly[1] - 2 * self.size, self.lz[1]
		end
		local vx, vy, vz = self.dvx[i], self.dvy[i], self.dvz[i]
		local sp = max(sqrt(vx * vx + vy * vy + vz * vz), 0.1)
		local tx, ty, tz = vx / sp, vy / sp, vz / sp
		local ax, ay, az = ty * lz - tz * ly, tz * lx - tx * lz, tx * ly - ty * lx
		local m = max(sqrt(ax * ax + ay * ay + az * az), 1e-3)
		local size = not live and 0 or mist and self.dsize[i] * (0.5 + old) or spray and self.dsize[i] * (0.55 + 0.9 * old) or min(self.dsize[i], far * 0.007)
		local veil = mist and C.Veil * min(old * 6, 1) * (1 - old) or spray and 1 - max(old - 0.45, 0) / 0.55 or 1
		local wide = live and max(size, far * 0.0006) / m or 0
		local long = spray and size * 1.7 or mist and size * 1.15 or size * (1.2 + sp * 0.08)
		for j = 0, 3 do
			local e, d = j % 2 * 2 - 1, j < 2 and 1 or -1
			local k = c + j + 1
			X[k], Y[k], Z[k] = x + ax * wide * e + tx * long * d, y + ay * wide * e + ty * long * d, z + az * wide * e + tz * long * d
			U[k], V[k], self.a[k] = spray and -6 + (i % 2 == 0 and e or -e) or -2 + e, spray and i % 4 < 2 and -d or d, veil -- a patch of spray is turned four ways
		end
	end
end

-- A body of water: thick where it leaves, thin towards its lip and its ends, thinner the further it is drawn out; where it is too thin it breaks.
function ThrownSheet.swell(self: any)
	local n, rows, strips, slow = self.points, self.rows, self.strips, self.slow
	local force, age, front, thick, tear, area, life = self.force, self.age, self.front, self.thick, self.tear, self.area, C.Every * self.slow * self.rows
	local least = C.Leaves * slow
	for q = 0, strips - 1 do
		for r = 0, rows - 1 do
			local a = (q * rows + r) * n
			local b, c = (q * rows + (r + 1) % rows) * n, (q * rows + (r - 1) % rows) * n
			local newest = r == self.row
			for i = 1, n do
				local o = a + i
				local t = 0
				if force[o] > least and age[o] < life then
					-- how strongly its neighbours were thrown: at the rim of a blow the body closes
					local side = min(i > 1 and force[o - 1] or force[o] * 0.4, i < n and force[o + 1] or 0)
					local line = min(newest and force[o] or force[b + i], force[c + i])
					local full = clamp((min(side, line) - least) / (6 * slow), 0, 1)
					t = self.body * clamp(force[o] / (22 * slow), 0.3, 1.25) * (1 - 0.92 * front[o]) * full / max(area[o] * 0.7, 1)
				end
				thick[o] = t
				tear[o] = clamp(1 - t / (C.Thin * self.size), 0, 1) * min(age[o] / (0.25 * slow), 1)
			end
		end
	end
end

-- r = how white, g = how thick, a = how much water there is (nothing where it is torn).
function ThrownSheet.paint(self: any, out: buffer, tone: { number }?)
	local n, rows, fine, w, h, strips = self.points, self.rows, self.fine, self.one, self.height, self.strips
	local pattern, stride, newest = self.torn, self.width, self.row
	local tear, force, area, slow, ends = self.tear, self.force, self.area, self.slow, self.ends
	local FROM, SOFT, PULLS = C.Leaves * slow, C.Firm * slow, C.Pulls
	for p = 0, strips * self.skins - 1 do
		local q = p % strips
		local hazy = p < strips and 0 or C.Haze
		local more = p < strips and 0 or 0.12 -- the outer skin is the thinner one
		local turn = p * 37 -- no two are twins
		for y = 0, h - 1 do
			-- this line of the picture lies between two rows of water
			local r = floor(y / fine)
			local f = (y + 0.5) / fine - r
			local a = (q * rows + r) * n
			local b = r == newest and a or (q * rows + (r + 1) % rows) * n -- the next one has not left yet
			for i = 1, n - 1 do
				local p00, p10, p01, p11 = force[a + i], force[a + i + 1], force[b + i], force[b + i + 1]
				local most = max(p00, p10, p01, p11)
				local o = (y * stride + p * w + (i - 1) * fine) * 4
				local pulled = clamp((area[a + i] - 1.6) / (PULLS * 2 - 1.6), 0, 1)
				if most < FROM or pulled >= 1 then
					for x = 0, fine - 1 do
						writeu32(out, o + x * 4, 0xFFFFFF) -- white though there is nothing, or the edges beside it would turn grey
					end
					continue
				end
				pulled += more
				-- too light a throw is no sheet at all
				local t00, t10 = max(tear[a + i], 1 - (p00 - FROM) / SOFT), max(tear[a + i + 1], 1 - (p10 - FROM) / SOFT)
				local t01, t11 = max(tear[b + i], 1 - (p01 - FROM) / SOFT), max(tear[b + i + 1], 1 - (p11 - FROM) / SOFT)
				local last = most > FROM + SOFT and pulled < 0.35 and max(tear[a + i], tear[a + i + 1], tear[b + i], tear[b + i + 1]) <= 1 and 0.93 or 1.1 -- the last beads fall all the way
				for x = 0, fine - 1 do
					local e = (x + 0.5) / fine
					local t = min((t00 * (1 - e) + t10 * e) * (1 - f) + (t01 * (1 - e) + t11 * e) * f + pulled + ends * max(1 - (i - 1 + e) / 3.5, 1 - (n - i - e) / 5, 0), last)
					local kept = readu8(pattern, ((y + turn) % h) * w + (i - 1) * fine + x) / 255
					local there = kept - t * 1.12 + 0.06
					local spray = clamp(1 - abs(t - 0.62) * 2.7, 0, 1) * hazy * (0.4 + kept)
					local solid = max(clamp(there * C.Edge, 0, 1), spray)
					local rim = 1 - clamp(there * 5, 0, 1) -- the edge of a hole is a thick bright bead
					local white = clamp(C.Milk + t * 0.9 + rim * 0.3 + 1.1 * (max(kept, spray * 4) - 0.62), 0, 1)
					local bright = clamp(kept * 1.25 - t * 0.3, 0, 1)
					if tone then -- finished colours, for who can't mix them while drawing
						local glass, foam = (1.05 - 0.35 * bright) * (1 - white), (0.7 + 0.3 * bright) * white
						writeu32(out, o + x * 4, floor(255 * min(tone[1] * glass + foam, 1)) + floor(255 * min(tone[2] * glass + foam, 1)) * 256 + floor(255 * min(tone[3] * glass + foam, 1)) * 65536 + floor(255 * solid * (0.6 + 0.37 * white)) * 0x1000000)
					else
						writeu32(out, o + x * 4, floor(white * 255) + floor(255 * bright) * 256 + floor(255 * solid) * 0x1000000)
					end
				end
			end
		end
	end
end

return ThrownSheet
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.WashWindow', class = 'ModuleScript', source = [=[
--!strict
--!native
--!optimize 2
-- Purpose: a window of the sea round something that moves in it, finer than the sea itself: water raised there runs off as waves, foam drifts, spreads and opens into lace. Its cells stand still in the world, the window moves over them. Plain numbers, no instances.
-- Dependencies: none. Every place is a REST place (where that bit of water lies when no wave moves it), so the foam rides the swell.
-- Public: new(cells, dots, studs, size) -> window; :move(x, z); :raise(x, z, radius, height, share), :shove(x, z, radius, vx, vz, share), :land(x, z, radius, strength, vx, vz), :froth(x, z, radius, much); :step(dt); :rise(x, z) -> studs higher, foam 0..1; :paint(out, tone) fills the foam's picture (dots by dots, laid over `studs`, corner at 0, 0, repeating).

local clamp, max, min, sin, floor, sqrt, exp, abs = math.clamp, math.max, math.min, math.sin, math.floor, math.sqrt, math.exp, math.abs
local readf32, writef32, readu8, writeu8, writeu32 = buffer.readf32, buffer.writef32, buffer.readu8, buffer.writeu8, buffer.writeu32

-- For something of 100 studs. Lengths grow with size, times and speeds with its square root.
local C = {
	Speed = 19, Calm = 0.75, Cap = 6, -- raised water runs off this fast, calms down, stands this high at most
	Breaks = 0.42, White = 1.6, -- where it is steeper than this it breaks and turns white, how fast
	Lasts = 9, Spread = 1.1, Thick = 1.25, Still = 0.8, -- foam: seconds, how it spreads, how thick at most, how soon its drift ends
	Blow = 0.3, -- how hard water that comes down dents the sea
	Airy = 0.55, -- how much air shows in the water between the foam
	Tile = 256, LaceStuds = 96, -- the lace: dots, and studs it covers before it repeats
}

local WashWindow = {}
WashWindow.__index = WashWindow

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Noise that repeats after `wrap` steps both ways.
local function hash(x: number, y: number, q: number): number
	local a = sin(x * 127.1 + y * 311.7 + q * 74.7) * 43758.5453
	return a - floor(a)
end
local function grain(x: number, y: number, wx: number, wy: number, q: number): number
	local X, Y = floor(x), floor(y)
	local f, e = x - X, y - Y
	local u, v = f * f * (3 - 2 * f), e * e * (3 - 2 * e)
	local a, b = hash(X % wx, Y % wy, q), hash((X + 1) % wx, Y % wy, q)
	local c, d = hash(X % wx, (Y + 1) % wy, q), hash((X + 1) % wx, (Y + 1) % wy, q)
	return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v
end

-- Turns a field into shares: 0.3 then means that three tenths of the picture lie lower. So `torn by 0.3` tears three tenths away.
local function even(field: { number }): buffer
	local n = #field
	local order = table.create(n, 0)
	for i = 1, n do
		order[i] = i
	end
	table.sort(order, function(a, b)
		return field[a] < field[b]
	end)
	local out = buffer.create(n)
	for rank, i in order do
		writeu8(out, i - 1, floor((rank - 1) / n * 255.99))
	end
	return out
end

-- How foam opens: closed when thick, then round holes, at last a lace of thin lines.
local function lacing(size: number): (buffer, buffer)
	local field, up = table.create(size * size, 0), table.create(size * size, 0)
	local function cells(u: number, v: number, many: number, q: number): number -- 1 on the border between two bubbles, 0 in the middle of one
		local x, y = u * many, v * many
		local X, Y = floor(x), floor(y)
		local one, two = 9, 9
		for j = -1, 1 do
			for i = -1, 1 do
				local a, b = (X + i) % many, (Y + j) % many
				local dx, dy = X + i + 0.15 + 0.7 * hash(a, b, q) - x, Y + j + 0.15 + 0.7 * hash(a, b, q + 1) - y
				local d = sqrt(dx * dx + dy * dy)
				if d < one then
					one, two = d, one
				elseif d < two then
					two = d
				end
			end
		end
		return 1 - clamp((two - one) * 1.6, 0, 1)
	end
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = x / size, y / size
			local bu = u + 0.020 * (grain(u * 12, v * 12, 12, 12, 11) - 0.5) + 0.008 * (grain(u * 40, v * 40, 40, 40, 12) - 0.5)
			local bv = v + 0.020 * (grain(u * 12, v * 12, 12, 12, 13) - 0.5) + 0.008 * (grain(u * 40, v * 40, 40, 40, 14) - 0.5)
			local patch = grain(bu * 7, bv * 7, 7, 7, 15) * 0.6 + grain(bu * 17, bv * 17, 17, 17, 16) * 0.4
			local big, small = cells(bu, bv, 15, 17), cells(bu, bv, 41, 19)
			field[y * size + x + 1] = 0.62 * patch + 0.34 * big + 0.24 * small + 0.10 * grain(bu * 96, bv * 96, 96, 96, 21)
			up[y * size + x + 1] = 0.5 * grain(bu * 22, bv * 22, 22, 22, 23) + 0.32 * grain(bu * 56, bv * 56, 56, 56, 24) + 0.22 * grain(bu * 128, bv * 128, 128, 128, 25)
		end
	end
	-- lit from one side, so thick foam shows its lumps
	local light = buffer.create(size * size)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local a, b = up[y * size + (x + 1) % size + 1], up[y * size + (x - 1) % size + 1]
			local c, d = up[(y + 1) % size * size + x + 1], up[(y - 1) % size * size + x + 1]
			writeu8(light, y * size + x, floor(255 * clamp(0.62 + 2.1 * ((a - b) * 0.8 + (c - d) * 0.6) + 0.5 * (up[y * size + x + 1] - 0.52), 0, 1)))
		end
	end
	return even(field), light
end

local lace: buffer?, lumps: buffer?
local TILE = C.Tile

function WashWindow.new(cells: number, dots: number, studs: number, size: number)
	if not lace then
		lace, lumps = lacing(TILE)
	end
	local function field(): buffer
		return buffer.create(cells * cells * 4)
	end
	return setmetatable({
		N = cells, D = studs / cells, S = dots, studs = studs, size = size / 100, slow = sqrt(size / 100), ix = nil :: number?, iz = 0,
		H = field(), V = field(), F = field(), U = field(), W = field(), T = field(), -- height, its speed, foam, its drift, and a spare
	}, WashWindow)
end

-- Studs the sea stands higher at a rest place, and its foam (0..1+).
function WashWindow.rise(self: any, x: number, z: number): (number, number)
	local N, D = self.N, self.D
	if not self.ix then
		return 0, 0
	end
	local a, b = x / D - 0.5, z / D - 0.5
	local X, Z = floor(a), floor(b)
	local half = N / 2
	if X < self.ix - half + 1 or X > self.ix + half - 3 or Z < self.iz - half + 1 or Z > self.iz + half - 3 then
		return 0, 0
	end
	local u, v = a - X, b - Z
	local x0, x1, z0, z1 = X % N, (X + 1) % N, Z % N * N, (Z + 1) % N * N
	local i, j, k, l = (z0 + x0) * 4, (z0 + x1) * 4, (z1 + x0) * 4, (z1 + x1) * 4
	local H, F = self.H, self.F
	local p, q, r, s = (1 - u) * (1 - v), u * (1 - v), (1 - u) * v, u * v
	local foam = readf32(F, i) * p + readf32(F, j) * q + readf32(F, k) * r + readf32(F, l) * s
	-- the height is rounded over nine cells: a crest that kinks at every cell would show as teeth against the sea behind it
	local mx, mz = floor(a + 0.5), floor(b + 0.5)
	local e, f = a - mx, b - mz
	local w0, w1, w2 = 0.5 * (0.5 - e) ^ 2, 0.75 - e * e, 0.5 * (0.5 + e) ^ 2
	local c0, c1, c2 = (mx - 1) % N, mx % N, (mx + 1) % N
	local function line(o: number): number
		local at = o % N * N
		return readf32(H, (at + c0) * 4) * w0 + readf32(H, (at + c1) * 4) * w1 + readf32(H, (at + c2) * 4) * w2
	end
	return line(mz - 1) * 0.5 * (0.5 - f) ^ 2 + line(mz) * (0.75 - f * f) + line(mz + 1) * 0.5 * (0.5 + f) ^ 2, foam
end

-- Puts the window's middle over a rest place; what comes in at its edge is calm sea.
function WashWindow.move(self: any, x: number, z: number)
	local N, D = self.N, self.D
	local X, Z = floor(x / D), floor(z / D)
	local all = { self.H, self.V, self.F, self.U, self.W }
	if not self.ix or abs(X - self.ix) >= N / 2 or abs(Z - self.iz) >= N / 2 then
		for _, b in all do
			buffer.fill(b, 0, 0)
		end
	else
		local half = N / 2
		for new = min(self.ix, X) + half, max(self.ix, X) + half - 1 do
			for j = 0, N - 1 do
				for _, b in all do
					writef32(b, (j * N + new % N) * 4, 0)
				end
			end
		end
		for new = min(self.iz, Z) + half, max(self.iz, Z) + half - 1 do
			for _, b in all do
				buffer.fill(b, new % N * N * 4, 0, N * 4)
			end
		end
	end
	self.ix, self.iz = X, Z
end

-- Calls f(offset, weight 0..1) for the cells within r studs of a rest place.
local function round(self: any, x: number, z: number, r: number, f: (number, number) -> ())
	local N, D = self.N, self.D
	local half = N / 2 - 2
	for Z = max(floor((z - r) / D), self.iz - half), min(floor((z + r) / D), self.iz + half) do
		for X = max(floor((x - r) / D), self.ix - half), min(floor((x + r) / D), self.ix + half) do
			local dx, dz = ((X + 0.5) * D - x) / r, ((Z + 0.5) * D - z) / r
			local d = 1 - dx * dx - dz * dz
			if d > 0 then
				f((Z % N * N + X % N) * 4, d * d)
			end
		end
	end
end

-- The sea is pushed up: towards `height` in the middle, `share` (0..1) of the way now.
function WashWindow.raise(self: any, x: number, z: number, r: number, height: number, share: number)
	local H, V = self.H, self.V
	round(self, x, z, r, function(o, w)
		local h = readf32(H, o)
		if h < height * w then
			writef32(H, o, h + (height * w - h) * share)
			writef32(V, o, readf32(V, o) * 0.9)
		end
	end)
end

-- Foam there is carried off that way.
function WashWindow.shove(self: any, x: number, z: number, r: number, vx: number, vz: number, share: number)
	local U, W = self.U, self.W
	round(self, x, z, r, function(o, w)
		local a, b = readf32(U, o), readf32(W, o)
		writef32(U, o, a + (vx - a) * w * share)
		writef32(W, o, b + (vz - b) * w * share)
	end)
end

function WashWindow.froth(self: any, x: number, z: number, r: number, much: number)
	local F = self.F
	round(self, x, z, r, function(o, w)
		writef32(F, o, min(readf32(F, o) + w * much, C.Thick))
	end)
end

-- Water comes down: it dents the sea, leaves foam and drags it along.
function WashWindow.land(self: any, x: number, z: number, r: number, strength: number, vx: number, vz: number)
	local V, blow = self.V, strength * C.Blow * self.slow
	self:froth(x, z, r, strength)
	self:shove(x, z, r, vx, vz, 0.25)
	round(self, x, z, r, function(o, w)
		writef32(V, o, readf32(V, o) - w * blow)
	end)
end

-- Raised water runs off as waves, foam drifts, spreads and thins.
function WashWindow.step(self: any, dt: number)
	local N, D = self.N, self.D
	local H, V, F, U, W, T = self.H, self.V, self.F, self.U, self.W, self.T
	local mask = N - 1
	local slow = self.slow
	local pull, calm, still = C.Speed * C.Speed * self.size / (D * D) * dt, exp(-C.Calm * dt / slow), exp(-C.Still * dt / slow)
	local fade, spread = dt / (C.Lasts * slow), C.Spread * slow * self.size * dt / (D * D)
	local breaks, tall = C.Breaks * D * 2, C.Cap * self.size
	for j = 0, N - 1 do
		local r, up, dn = j * N, bit32.band(j - 1, mask) * N, bit32.band(j + 1, mask) * N
		for i = 0, N - 1 do
			local c = (r + i) * 4
			local e, w = (r + bit32.band(i + 1, mask)) * 4, (r + bit32.band(i - 1, mask)) * 4
			local n, s = (up + i) * 4, (dn + i) * 4
			local h = readf32(H, c)
			local he, hw, hn, hs = readf32(H, e), readf32(H, w), readf32(H, n), readf32(H, s)
			writef32(V, c, (readf32(V, c) + (he + hw + hn + hs - 4 * h) * pull) * calm)
			-- foam: carried along with the water that was thrown sideways
			local ux, uz = readf32(U, c), readf32(W, c)
			local f = readf32(F, c)
			local fe, fw, fn, fs = readf32(F, e), readf32(F, w), readf32(F, n), readf32(F, s)
			if ux ~= 0 or uz ~= 0 or f > 0 or fe + fw + fn + fs > 0 then
				local g = f + (fe + fw + fn + fs - 4 * f) * spread
				g -= dt / D * ((ux > 0 and ux * (f - fw) or ux * (fe - f)) + (uz > 0 and uz * (f - fn) or uz * (fs - f)))
				-- a steep raised edge breaks and turns white
				local steep = max(abs(he - hw), abs(hs - hn))
				if steep > breaks then
					g += min((steep - breaks) * C.White, 5) * dt
				end
				g -= fade * (0.35 + 0.65 * min(g, 1))
				writef32(T, c, g > 0 and min(g, C.Thick) or 0)
				writef32(U, c, abs(ux) > 0.05 and ux * still or 0)
				writef32(W, c, abs(uz) > 0.05 and uz * still or 0)
			else
				writef32(T, c, 0)
			end
		end
	end
	for c = 0, N * N * 4 - 4, 4 do
		writef32(H, c, clamp(readf32(H, c) + readf32(V, c) * dt, -tall * 0.25, tall))
	end
	self.F, self.T = T, F
end

-- The foam on the sea: white lumps, and between them water still full of air in the tone given (r, g, b in 0..1). S by S, laid over the window, its corner at rest place 0, 0 and repeating.
function WashWindow.paint(self: any, out: buffer, tone: { number }, part: number?, parts: number?)
	local S, N = self.S, self.N
	local F = self.F
	local k = S / N -- texels per cell
	local holes, light = lace :: buffer, lumps :: buffer
	local clear = floor(255 * tone[1]) + floor(255 * tone[2]) * 256 + floor(255 * tone[3]) * 65536 -- nothing there, but in the water's colour, or the foam would get grey edges
	local step = floor(self.studs / S * TILE / C.LaceStuds + 0.5)
	local many = N / (parts or 1) -- one part of it at a time, if asked
	for j = ((part or 1) - 1) * many, (part or 1) * many - 1 do
		local r0, r1 = j * N, (j + 1) % N * N
		for i = 0, N - 1 do
			local i1 = (i + 1) % N
			local a, b, c, d = readf32(F, (r0 + i) * 4), readf32(F, (r0 + i1) * 4), readf32(F, (r1 + i) * 4), readf32(F, (r1 + i1) * 4)
			local none = max(a, b, c, d) < 0.02
			for y = 0, k - 1 do
				-- cell middles carry the numbers: the picture is laid half a cell on
				local Y = (j * k + y + k // 2) % S
				local v = (y + 0.5) / k
				local l, m = a + (c - a) * v, b + (d - b) * v
				local row = (Y * step) % TILE * TILE
				for x = 0, k - 1 do
					local X = (i * k + x + k // 2) % S
					local o = (Y * S + X) * 4
					if none then
						writeu32(out, o, clear)
					else
						local f = l + (m - l) * (x + 0.5) / k
						local p = row + (X * step) % TILE
						local open = readu8(holes, p) / 255
						local solid = clamp((open - 1 + f * 0.92) * (4 + 5 * f), 0, 1) * clamp(f * 3.2, 0, 1)
						local lit = readu8(light, p) / 255
						local bright = 1 - (1 - lit) * (0.25 + 0.35 * clamp(f, 0, 1))
						local air = smooth(f * 1.15) * C.Airy * (0.7 + 0.5 * open)
						local a = solid + (1 - solid) * air
						local k1 = solid / max(a, 0.01)
						local k2 = 1 - k1
						writeu32(out, o, floor(255 * (bright * k1 + tone[1] * k2)) + floor(255 * (bright * k1 + tone[2] * k2)) * 256 + floor(255 * (bright * k1 + tone[3] * k2)) * 65536 + floor(255 * min(a, 1)) * 0x1000000)
					end
				end
			end
		end
	end
end

return WashWindow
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
			deep = max(deep, 0)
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
table.insert(NEW, { path = 'ReplicatedStorage.Ships.BowWave', class = 'ModuleScript', source = [=[
--!strict
--!native
--!optimize 2
-- Purpose: the wave a hull throws aside, as one unbroken skin of water. The sea ahead of her is cut into upright slices that stand still in the world; her planks push the water of every slice up and outwards, it rises as a smooth swell, leans over, thins at its lip, falls on its own arc and strikes the sea. Plain numbers, no instances.
-- Dependencies: none. Lengths grow with size (1 = something of 100 studs), times and speeds with its square root.
-- Public: new(slices, points, gap, size) -> wave (one side of a hull); :birth(x, z, outX, outZ); :step(dt, sea, touch, struck) with sea(x, z) -> height, touch(x, z, slice) -> how far out the plank stands (nil: she is past or out of the water), push in studs/s, struck(x, z, vx, vz, blow) and fly(x, y, z, vx, vy, vz, white) for bits of a breaking lip; :lay() fills .x .y .z .nx .ny .nz .white (0 clear, 1 broken) .much (0 on the sea, 1 high over it) .u .v .rim (studs from its outer edge, for a hull of 100) .age (0 whole, 1 torn, more: the last of it goes) of .faces; .live slices are in use; :dots(k) and :paint(out, k, tone) make its picture for the game.

local clamp, max, min, floor, sqrt, exp, noise = math.clamp, math.max, math.min, math.floor, math.sqrt, math.exp, math.noise

local C = {
	Fall = 31, -- studs/s2
	Near = 0.55, Grows = 1.1, More = 6, -- studs between the first two bits of a slice, each next one so many times farther; corners more than bits
	Reach = 3.4, Quick = 22, -- how far into the water her push is felt; how soon the water follows it
	Up = 0.95, Out = 0.62, Lets = 10, Hard = { 18, 12 }, Wide = 0.5, Tall = 0.35, Beaten = 0.55, Heavier = { 0.8, 1.2 }, -- the way it is thrown; so high over the sea it is free of her; a push harder than the first throws it as much higher for every so many studs/s more, wider and taller, and beats it white; how much sooner a heavy hull's water falls and tears
	Clings = 3, Sides = 7, -- how strongly water keeps up with the water next to it, across and along
	Drag = 0.12, Rest = 2.6, -- of the air; how soon water that lies on the sea again loses its way
	Hits = 5, Back = 0.2, Keeps = 0.45, -- falling faster than this it splashes; the share it bounces, the share of its way it keeps
	Thin = { 2.2, 4.6 }, -- drawn out so many times its length it begins to whiten, and is torn
	Feeds = 1, -- so far from the planks the last bit may be before fresh water comes in behind it
	Under = 0.35, -- where it lies flat it is drawn so far under the sea, which has it back
	Breaks = 3, Churned = 0.42, Lasts = 1.3, -- how fast a lip turns white, how white water leaves the planks, seconds until it has cleared again
	Rim = 4.5, -- studs of its outer edge
	Whole = 0.1, Torn = 0.9, Goes = 0.7, -- seconds it stays whole once it stands, seconds until it is torn through, how fast what is left of a broad one goes after that
	Body = 0.86, -- how much whole water hides
	Evens = 3, EvensHeavy = 5, -- times the slices are evened out against each other, and so many more for a heavy hull
	Leans = 0.22, -- a side she leans onto throws lower and wider
	Tongues = 0.45, -- the outermost water of neighbouring slices flies so differently
	Ripples = 0.26, -- no wave is even
	Green = { 2, 5 }, -- studs over the sea where a heavy hull's throw begins to be white, and how many more until it is
	Front = { 7, 1.5 }, -- so many slices at the front of a great sheet are torn, and how far
	Holes = 0.4, -- share of a great sheet that stays whole
	Bays = 16, -- how deep it is torn in from its edge
	Fans = 1.6, -- a great throw goes out as one broad fan, not in spikes
}

local BowWave = {}
BowWave.__index = BowWave

export type Sea = (number, number) -> number
export type Touch = (number, number, number) -> (number?, number, number)
export type Struck = (number, number, number, number, number) -> ()

export type Fly = (number, number, number, number, number, number, number) -> ()

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

function BowWave.new(slices: number, points: number, gap: number, size: number)
	local wide = points + 1 + C.More
	local faces, corners = {}, slices * wide
	for r = 0, slices - 2 do
		for i = 1, wide - 1 do
			local a = r * wide + i
			table.insert(faces, { a, a + 1, a + wide })
			table.insert(faces, { a + 1, a + wide + 1, a + wide })
		end
	end
	local first, len = table.create(points, 0), table.create(points, 0)
	local e = C.Near * size * 0.5
	for i = 1, points do
		first[i] = e
		len[i] = C.Near * size * C.Grows ^ (i - 1)
		e += len[i]
	end
	local many = slices * points
	local function zeros(n: number): { number }
		return table.create(n, 0)
	end
	return setmetatable({
		slices = slices, points = points, gap = gap, size = size, slow = sqrt(size), first = first, last = len, len = zeros(many), vv = zeros(many), pe = {}, ph = {}, pb = {}, pv = {}, pw = {}, fo = zeros(many), run = {}, faces = faces, corners = corners,
		x = zeros(corners), y = zeros(corners), z = zeros(corners), nx = zeros(corners), ny = table.create(corners, 1), nz = zeros(corners), white = zeros(corners), much = zeros(corners), rim = zeros(corners), age = zeros(corners), u = zeros(corners), v = zeros(corners),
		-- every slice: where it stands, which way is out, where the plank is; every bit in it: how far out, how high over the sea, its speeds
		ox = zeros(slices), oz = zeros(slices), dx = zeros(slices), dz = zeros(slices), at = zeros(slices), hold = table.create(slices, false), base = zeros(many),
		e = zeros(many), h = zeros(many), ve = zeros(many), vh = zeros(many), high = zeros(slices),
		seed = 0, low = 0, heavy = 0, -- heavy: over 0 for a hull whose blows count for more
		 newest = 0, born = 0, live = 0,
	}, BowWave)
end

-- Fresh water at the planks: every bit moves one place outwards, the one that is needed least makes room.
local function feed(self: any, row: number, plank: number)
	local n = self.points
	local E, H, VE, VH, B, L, V, F = self.e, self.h, self.ve, self.vh, self.base, self.len, self.vv, self.fo
	local least, spare = math.huge, 2
	for i = 2, n - 1 do
		local o = row + i
		local a, b, c, d = E[o] - E[o - 1], H[o] - H[o - 1], E[o + 1] - E[o], H[o + 1] - H[o]
		local worth = sqrt(a * a + b * b) + sqrt(c * c + d * d)
		if H[o] <= 0 and H[o - 1] <= 0 and H[o + 1] <= 0 then
			worth *= 0.3 -- flat sea needs few
		end
		if worth < least then
			least, spare = worth, i
		end
	end
	local q = row + spare
	L[q - 1] += L[q]
	for o = q, row + 2, -1 do
		E[o], H[o], VE[o], VH[o], B[o], L[o], V[o], F[o] = E[o - 1], H[o - 1], VE[o - 1], VH[o - 1], B[o - 1], L[o - 1], V[o - 1], F[o - 1]
	end
	local o = row + 1
	local gap = max(E[o] - plank, 0.1)
	E[o], H[o], VE[o], VH[o], L[o], V[o], F[o] = plank, 0, 0, 0, gap, V[o] - gap, C.Churned
end

-- A new slice where her stem cuts in now.
function BowWave.birth(self: any, x: number, z: number, outX: number, outZ: number)
	self.newest = self.newest % self.slices + 1
	self.born += 1
	self.live = min(self.live + 1, self.slices)
	local s, n = self.newest, self.points
	self.ox[s], self.oz[s], self.dx[s], self.dz[s], self.at[s], self.high[s], self.hold[s] = x, z, outX, outZ, 0, 0, true
	for i = 1, n do
		local o = (s - 1) * n + i
		self.e[o], self.h[o], self.ve[o], self.vh[o], self.base[o], self.len[o], self.vv[o], self.fo[o] = self.first[i], 0, 0, 0, 0, self.last[i], self.first[i], 0
	end
end

-- What the two slices beside it do at the same water: the bit there that left the planks when this one did.
local function beside(A: { number }, V: { number }, row: number, n: number, v: number, i: number): number
	while i > 1 and V[row + i] > v do
		i -= 1
	end
	while i < n - 1 and V[row + i + 1] < v do
		i += 1
	end
	i = min(i, n - 1)
	local a, b = V[row + i], V[row + i + 1]
	return A[row + i] + (A[row + i + 1] - A[row + i]) * clamp((v - a) / max(b - a, 1e-3), 0, 1)
end

local function across(A: { number }, V: { number }, prev: number, next_: number, n: number, v: number, i: number): number
	return (beside(A, V, prev, n, v, i) + beside(A, V, next_, n, v, i)) * 0.5
end

function BowWave.step(self: any, dt: number, sea: Sea, touch: Touch, struck: Struck?, fly: Fly?)
	local n, slow, size = self.points, self.slow, self.size
	local E, H, VE, VH, VV, F, L = self.e, self.h, self.ve, self.vh, self.vv, self.fo, self.len
	local fade = exp(-dt / (C.Lasts * slow))
	local reach, lets = C.Reach * size, C.Lets * size
	local low, dense = self.low, min(self.heavy * 1.6, 1)
	local fall, tears = C.Fall * (1 + C.Heavier[1] * self.heavy), 1 + C.Heavier[2] * self.heavy
	local cling, sides = min(C.Clings / slow * dt, 0.4), min(C.Sides / slow * dt, 0.4)
	local air, rest = exp(-C.Drag / slow * dt), exp(-C.Rest / slow * dt)
	for back = 0, self.live - 1 do
		local s = (self.newest - 1 - back) % self.slices + 1
		local row = (s - 1) * n
		local ox, oz, dx, dz = self.ox[s], self.oz[s], self.dx[s], self.dz[s]
		local plank, push, way = nil, 0, 0
		if self.hold[s] then
			plank, push, way = touch(ox, oz, s)
			if way >= 1 then
				self.hold[s] = false -- she has gone by
			end
		end
		local moved, top = 0, 0
		if plank and E[row + 1] - max(plank, self.at[s]) > C.Feeds * size then
			feed(self, row, max(plank, self.at[s]))
		end
		if plank then
			moved = clamp((plank - self.at[s]) / dt, 0, 30 * slow)
			self.at[s] = plank
		end
		-- the slice next to it, one born before and one after
		local prev = back < self.live - 1 and ((s - 2) % self.slices) * n or row
		local next_ = back > 0 and (s % self.slices) * n or row
		local hard = max(push / slow - C.Hard[1], 0) / C.Hard[2] * self.heavy
		local whole = 1 / (1 + C.Fans * min(hard, 1.5))
		local wild = 1 + whole * C.Ripples * (noise((self.born - back) * self.gap / size * 0.12, 3.7, 0) * 2 + noise((self.born - back) * self.gap / size * 0.31, 9.1, 0))
		push *= wild
		local lets, wide = lets * (1 + hard), C.Out + C.Wide * min(hard, 1.5)
		local tall, beaten = C.Up + C.Tall * min(hard, 1.5), C.Beaten * min(hard, 1.5)
		local tongue = noise((self.born - back) * self.gap / size * 0.21, 41.3, self.seed) * 1.6 + noise((self.born - back) * self.gap / size * 0.55, 77.1, self.seed) * 0.9
		for i = 1, n do
			local o = row + i
			local e, h, ve, vh = E[o], H[o], VE[o], VH[o]
			-- water keeps up with the water beside it, or it would fly as dust and not as a wave
			local l, r = i > 1 and o - 1 or o, i < n and o + 1 or o
			if h > 0.05 or VH[l] > 1 or VH[prev + i] > 1 or VH[next_ + i] > 1 then
				ve += ((VE[l] + VE[r]) * 0.5 - ve) * cling + (across(VE, VV, prev, next_, n, VV[o], i) - ve) * sides
				vh += ((VH[l] + VH[r]) * 0.5 - vh) * cling + (across(VH, VV, prev, next_, n, VV[o], i) - vh) * sides
			end
			if plank then
				local d = e - plank
				if d < 0 then
					e, d = plank, 0
					ve = max(ve, moved)
				end
				if push > 0 and h < lets then
					local felt = exp(-d / reach) * (1 - h / lets)
					local k = min(C.Quick / slow * dt, 1)
					local up, out = push * tall * (1 - C.Leans * low) * felt, max(push * wide * (1 + 1.6 * C.Leans * low), moved) * felt
					-- the first water out, which becomes the lip, goes in tongues
					local t = 1 + whole * C.Tongues * tongue * smooth((VV[o] + 2 * size) / (3 * size))
					up, out = up * t, out * t
					if beaten > 0 and felt > 0.2 then
						F[o] = max(F[o], min(beaten * wild * (0.6 + 0.8 * t * felt), 0.95))
					end
					if vh < up then
						vh += (up - vh) * k
					end
					if ve < out then
						ve += (out - ve) * k
					end
				end
			end
			if h > 0 or vh > 0 then
				vh = vh * air - fall * dt
				h += vh * dt
				ve *= air
				if h <= 0 then
					if vh < -C.Hits * slow and struck then
						local out = e
						struck(ox + dx * out, oz + dz * out, dx * ve, dz * ve, -vh / slow)
						F[o] = max(F[o], 0.8)
					end
					h, vh, ve = 0, vh < -2 * slow and -vh * C.Back or 0, ve * C.Keeps
				end
			else
				ve *= rest
			end
			e += ve * dt
			-- it breaks where it leans over and where it is drawn thin, and stays white a while wherever it goes
			local f = F[o] * fade
			if h > 0.6 * size and i < n then
				local de, dh = E[o + 1] - e, H[o + 1] - h
				local over = smooth((0.35 * L[o] - de) / L[o]) * smooth(h / (3 * size))
				local thin = smooth((sqrt(de * de + dh * dh) / L[o] - C.Thin[1]) / (C.Thin[2] - C.Thin[1]))
				f = min(f + max(over, thin * 0.7) * C.Breaks / slow * dt, 1)
				if fly and dense > 0 then -- a heavy throw frays all along its outer edge, from the moment it rises
					local edge = i / n
					if h > 4 * size and edge > 0.4 then
						fly(ox + dx * e, self.base[o] + h, oz + dz * e, dx * ve, vh, dz * ve, edge * edge * dense)
					end
				elseif fly and f > 0.55 and vh < 3 * slow then
					fly(ox + dx * e, self.base[o] + h, oz + dz * e, dx * ve, vh, dz * ve, f)
				end
			end
			F[o] = f
			E[o], H[o], VE[o], VH[o] = e, h, ve, vh
			top = max(top, h)
		end
		-- the water under it: the sea at three places, a curve between
		local far = E[row + n]
		local a, b, c = sea(ox, oz), sea(ox + dx * far * 0.5, oz + dz * far * 0.5), sea(ox + dx * far, oz + dz * far)
		for i = 1, n do
			local t = E[row + i] / far
			self.base[row + i] = a * (1 - t) * (1 - 2 * t) + 4 * b * t * (1 - t) + c * t * (2 * t - 1)
		end
		if top > 1.6 * size or self.high[s] > 0 then
			self.high[s] += dt * tears -- since it stood up; the longer in the air, the more it is torn
		end
	end
end

function BowWave.lay(self: any)
	local n, w, slices = self.points, self.points + 1 + C.More, self.slices
	local X, Y, Z, NX, NY, NZ, W, M, U, V = self.x, self.y, self.z, self.nx, self.ny, self.nz, self.white, self.much, self.u, self.v
	local RIM, AGE = self.rim, self.age
	local dense = min(self.heavy * 1.6, 1)
	local E, H, base = self.e, self.h, self.base
	local VV, size = self.vv, self.size
	local PE, PH, PB, PV, PW, run = self.pe, self.ph, self.pb, self.pv, self.pw, self.run
	for r = 0, slices - 1 do
		local back = min(r, max(self.live - 1, 0))
		local s = (self.newest - 1 - back) % slices + 1
		local row = (s - 1) * n
		local ox, oz, dx, dz = self.ox[s], self.oz[s], self.dx[s], self.dz[s]
		local old = smooth((self.live - 1 - back) / 4) -- the last ones melt into the sea
		-- the slice's line from the plank outwards; corners are dealt out along it evenly, more where it stands high
		PE[1], PH[1], PB[1], PV[1], PW[1], run[1] = min(self.at[s] - 0.4, E[row + 1]), 0, base[row + 1], VV[row + 1] - 0.5, 0, 0
		for i = 1, n do
			local o = row + i
			local h = H[o] * old
			PE[i + 1], PH[i + 1], PB[i + 1], PV[i + 1] = E[o], h, base[o], VV[o]
			local de, dh = E[o] - PE[i], h - PH[i]
			local long = sqrt(de * de + dh * dh)
			PW[i + 1] = self.fo[o] * old
			run[i + 1] = run[i] + long * (0.25 + 0.75 * smooth((h + PH[i]) / size)) + 1e-4
		end
		-- how far it leans out over its own foot: there is the rim, which goes white and tears first
		local most, foot = 0, nil
		for i = 2, n + 1 do
			if PH[i] > 0.8 * size then
				most, foot = max(most, PE[i]), nil
			elseif not foot then
				foot = PE[i]
			end
		end
		local stood = (self.high[s] / self.slow - C.Whole) / C.Torn
		local age = smooth(stood) + max(stood - 1, 0) * C.Torn * C.Goes
		if dense > 0 and r < C.Front[1] then -- its foremost edge is torn from the first moment, or a tall sheet would stand there like a wall
			local top = 0
			for i = 2, n + 1 do
				top = max(top, PH[i])
			end
			age = max(age, C.Front[2] * dense * (1 - r / C.Front[1]) * smooth((top / size - 5) / 8))
		end
		local lip = foot and smooth((most - foot - size) / (C.Rim * size)) or 0
		local k, all = 1, run[n + 1]
		for i = 1, w do
			local c = r * w + i
			local want = all * (i - 1) / (w - 1)
			while k < n and run[k + 1] < want do
				k += 1
			end
			local t = clamp((want - run[k]) / (run[k + 1] - run[k]), 0, 1)
			local e, h = PE[k] + (PE[k + 1] - PE[k]) * t, PH[k] + (PH[k + 1] - PH[k]) * t
			X[c], Y[c], Z[c] = ox + dx * e, PB[k] + (PB[k + 1] - PB[k]) * t + h - C.Under * size * (1 - smooth(h / (0.6 * size))), oz + dz * e
			U[c], V[c] = (self.born - back) * self.gap, PV[k] + (PV[k + 1] - PV[k]) * t
			W[c] = max((PW[k] + (PW[k + 1] - PW[k]) * t) * (0.45 + 0.55 * smooth(h / (1.5 * size))), -- where it lies down again the foam on the sea takes over
				 lip * smooth(1 - (most - e) / (C.Rim * size)) * smooth(h / size),
				 dense * smooth((h / size - C.Green[1]) / C.Green[2])) -- a great throw is white all through, green only low at her side
			M[c] = smooth(h / (4 * size))
			RIM[c], AGE[c] = max(most - e, 0) / size, age
		end
	end
	-- evened out along the hull, so that her lip is a line and not a row of teeth
	local evens = C.Evens + (self.heavy > 0 and C.EvensHeavy or 0)
	for _, A in { X, Y, Z, W, RIM, AGE } do
		for _ = 1, evens do
			for i = 1, w do
				local before = A[i]
				for c = i + w, i + (slices - 2) * w, w do
					local now = A[c]
					A[c] = before * 0.25 + now * 0.5 + A[c + w] * 0.25
					before = now
				end
			end
		end
	end
	for r = 0, slices - 1 do
		for i = 1, w do
			local c = r * w + i
			local e, q = i < w and c + 1 or c, i > 1 and c - 1 or c
			local d, u = r < slices - 1 and c + w or c, r > 0 and c - w or c
			local ax, ay, az, bx, by, bz = X[e] - X[q], Y[e] - Y[q], Z[e] - Z[q], X[d] - X[u], Y[d] - Y[u], Z[d] - Z[u]
			local mx, my, mz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
			local m = sqrt(mx * mx + my * my + mz * mz)
			if m > 1e-4 then
				NX[c], NY[c], NZ[c] = mx / m, my / m, mz / m
			else
				NX[c], NY[c], NZ[c] = 0, 1, 0
			end
		end
	end
end

-- A quiet pattern that joins up with itself, made once: 8 dots to 1.
local TILE = 256
local pattern: buffer? = nil
local function speckle(): buffer
	if pattern then
		return pattern
	end
	local out = buffer.create(TILE * TILE)
	local CELLS = TILE / 8
	local function hash(x: number, y: number): number
		local a = math.sin((x % CELLS) * 127.1 + (y % CELLS) * 311.7) * 43758.5453
		return a - floor(a)
	end
	for y = 0, TILE - 1 do
		local v = y / 8
		local j = floor(v)
		local fy = smooth(v - j)
		for x = 0, TILE - 1 do
			local u = x / 8
			local i = floor(u)
			local fx = smooth(u - i)
			local a, b = hash(i, j), hash(i, j + 1)
			a += (hash(i + 1, j) - a) * fx
			b += (hash(i + 1, j + 1) - b) * fx
			buffer.writeu8(out, y * TILE + x, floor((a + (b - a) * fy) * 255))
		end
	end
	pattern = out
	return out
end

-- Dots of its picture: across (slices) and down (from the planks outwards), with k dots from corner to corner.
function BowWave.dots(self: any, k: number): (number, number)
	return (self.slices - 1) * k, (self.points + C.More) * k
end

-- Paints what the skin looks like into out (its picture alone, 4 bytes a dot), after :lay(): the sea's colour where it is whole, white where it breaks, nothing where it is torn. Corner r, i lies k dots further across and down than the one before.
function BowWave.paint(self: any, out: buffer, k: number, tone: { number })
	local tile = speckle()
	local readu8, writeu32 = buffer.readu8, buffer.writeu32
	local w, wide = self.points + 1 + C.More, (self.slices - 1) * k
	local W, M, RIM, AGE, U, V = self.white, self.much, self.rim, self.age, self.u, self.v
	local tr, tg, tb = tone[1] * 0.75, tone[2] * 1.12, tone[3] * 1.06
	local none = floor(255 * tone[1]) + floor(255 * tone[2]) * 256 + floor(255 * tone[3]) * 65536 -- the edges beside nothing keep the water's colour
	local function n2(x: number, y: number): number
		return readu8(tile, floor(y * 8) % TILE * TILE + floor(x * 8) % TILE) / 255
	end
	local SEED = self.seed * 7
	local big = min(self.heavy * 1.6, 1) -- a great sheet tears in broad, shallow bays with a frayed edge; narrow deep ones would leave spikes
	local often, deep, frays = 1 - 0.45 * big, C.Bays * (1 - 0.6 * big), 1 + 1.4 * big
	for r = 0, self.slices - 2 do
		for i = 1, w - 1 do
			local a = r * w + i
			local b, c, d = a + w, a + 1, a + w + 1 -- b: the slice behind, c: further out, d: both
			local gone = max(M[a], M[b], M[c], M[d]) < 0.01
			for y = 0, k - 1 do
				local f = (y + 0.5) / k
				local o = (((i - 1) * k + y) * wide + r * k) * 4
				for x = 0, k - 1 do
					if gone then
						writeu32(out, o + x * 4, none)
						continue
					end
					local e = (x + 0.5) / k
					local p1, p2, p3, p4 = (1 - e) * (1 - f), e * (1 - f), (1 - e) * f, e * f
					local rim, age = RIM[a] * p1 + RIM[b] * p2 + RIM[c] * p3 + RIM[d] * p4, AGE[a] * p1 + AGE[b] * p2 + AGE[c] * p3 + AGE[d] * p4
					local along = (U[a] + (U[b] - U[a]) * e) / self.size + SEED
					-- gaps are cut into it from its outer edge, deeper the longer it flies: at 0 it is gone, up to 1 it thins
					local cut = smooth((n2(along * 0.3 * often, 3 + rim * 0.06) * 0.72 + n2(along * 0.8 * often, 8 + rim * 0.2) * 0.28 - 0.3) / 0.36)
					local rag = (n2(rim * 0.5, along * 0.7) - 0.5) * 3.2 + (n2(rim * 1.5 + 5, along * 1.7) - 0.5) * 1.8
					local left = (rim - age * (1 + deep * cut * (0.4 + 0.6 * age)) + rag * frays * max(age, 0.6 * big)) / 3.5 + 1 - age
					local v = V[a] * p1 + V[b] * p2 + V[c] * p3 + V[d] * p4
					if big > 0 then -- and holes open all over it
						left -= big * min(age * 1.3, 1) * max(n2(v * 0.3 + 20, along * 0.45 + 20) - C.Holes, 0) * 10
					end
					if left <= 0 then
						writeu32(out, o + x * 4, none)
						continue
					end
					local high, white = M[a] * p1 + M[b] * p2 + M[c] * p3 + M[d] * p4, W[a] * p1 + W[b] * p2 + W[c] * p3 + W[d] * p4
					local px, py = v * 0.22 + rim * 0.55 + n2(v * 0.3, along * 0.3) * 3, along * 0.8
					local a1, a2 = n2(px * 0.7, py * 0.45), n2(px * 1.9 + 7, py * 1.3 + 7)
					local from = 0.98 - white * 0.8
					local milk = smooth((a1 * 0.62 + a2 * 0.38 + 0.05 - from) / (0.2 + white * 0.1))
					if left < 0.9 and age > 0.25 then
						milk = max(milk, (1 - smooth((left - 0.1) / 0.8)) * smooth((age - 0.25) / 0.35) * smooth((a2 - 0.42) / 0.2))
					end
					local solid = max(milk * 0.95, C.Body * smooth(high * 4) * (0.6 + 0.4 * smooth(left - 0.3))) * smooth(left / 0.75)
					local glass, foam = (0.72 + 0.45 * a1) * (1 - milk), (0.74 + 0.26 * a2) * milk
					writeu32(out, o + x * 4, floor(255 * min(tr * glass + foam * 0.95, 1)) + floor(255 * min(tg * glass + foam, 1)) * 256 + floor(255 * min(tb * glass + foam, 1)) * 65536 + floor(255 * solid) * 0x1000000)
				end
			end
		end
	end
end

return BowWave
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipWash', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipSkirt', class = 'ModuleScript', source = [=[
--!strict
--!native
--!optimize 2
-- Purpose: a strip of finer sea that follows a hull's planks and lies over the sea's own coarser cells: the water meets her in a clean line and a raised wave hides what is behind it. Pure maths, no instances.
-- Dependencies: ShipConfig (Lines, Skirt), ShipSim. The drawn sea is passed in as drawn(x, z) -> height, rest x, rest z, r, g, b (nil outside the fine sea), what a bow pushes up as rise(rest x, rest z) -> studs.
-- Public: new(hullId, level) -> skirt; :lay(pose, drawn, rise) -> boolean (false: no fine sea here) fills .x .y .z .nx .ny .nz .r .g .b .rx .rz .near (1 at the hull, 0 at the outer rim) of .faces (the first .solid of them are the water, all but the first .hung carry foam); :press(x, z, y) -> y puts the sea's own corners under it.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipSim = require(script.Parent:WaitForChild("ShipSim")) :: any
local C = ShipConfig.Skirt
local clamp, max, min, sin, cos, floor, sqrt, abs = math.clamp, math.max, math.min, math.sin, math.cos, math.floor, math.sqrt, math.abs

export type Drawn = (number, number) -> (number?, number, number, number, number, number)
export type Rise = (number, number) -> number

local ShipSkirt = {}
ShipSkirt.__index = ShipSkirt

local function at(list: { number }, k: number): number -- k: 0 at the bow, 1 at the stern
	local p = clamp(k, 0, 1) * (#list - 1) + 1
	local i = min(floor(p), #list - 1)
	return list[i] + (list[i + 1] - list[i]) * (p - i)
end

function ShipSkirt.new(id: string, level: number)
	local line, hull = ShipConfig.lines(id), ShipConfig.hull(id)
	local rows, along, fan = C.Rows[level], C.Along[level], C.Fan[level]
	local fore, aft = line.low[1] > C.Wall, line.low[#line.low] > C.Wall -- an end like a wall: the ring walks along it before it turns the corner
	fan *= (fore or aft) and 3 or 1
	-- once round the hull: down one side and back up the other, with a fan at the stem and at the stern
	local ring: { { k: number, side: number, share: number, ends: number, walk: number } } = {}
	for _, side in { 1, -1 } do
		for j = 0, along + 2 * fan do
			local i = side > 0 and j or along + 2 * fan - j
			local share = i < fan and i / fan or i > along + fan and (along + 2 * fan - i) / fan or 1
			local walk = 1
			if share < 1 and (i < fan and fore or i > fan and aft) then
				walk, share = min(share * 1.5, 1), max(share * 3 - 2, 0)
			end
			table.insert(ring, { k = 0.5 - 0.5 * cos(math.pi * clamp((i - fan) / along, 0, 1)), side = side, share = share, ends = i <= fan and -1 or 1, walk = walk })
		end
	end
	local m, middles = #ring, line.x > 0 and { line.x, -line.x } or { 0 }
	local corners = m * #rows * #middles
	local faces, shown, foamOnly = {}, {}, {} -- the first faces hang down inside the hull: water only, foam would be seen through clear water as a white wall
	for h = 0, #middles - 1 do
		for r = 0, #rows - 2 do
			for i = 0, m - 1 do
				local a, b = h * m * #rows + r * m + i + 1, h * m * #rows + r * m + (i + 1) % m + 1
				local into = if r == 0 then faces elseif rows[r + 2] <= C.Solid then shown else foamOnly
				table.insert(into, { a, b, a + m })
				table.insert(into, { b, b + m, a + m })
			end
		end
	end
	local hung = #faces
	table.move(shown, 1, #shown, hung + 1, faces)
	local solid = #faces
	table.move(foamOnly, 1, #foamOnly, solid + 1, faces)
	local function zeros(): { number }
		return table.create(corners, 0)
	end
	return setmetatable({
		line = line, long = line.stern - line.bow, rail = hull.deck, ring = ring, m = m, rows = rows, middles = middles, corners = corners, faces = faces, hung = hung, solid = solid,
		x = zeros(), y = zeros(), z = zeros(), nx = zeros(), ny = table.create(corners, 1), nz = zeros(), r = zeros(), g = zeros(), b = zeros(), rx = zeros(), rz = zeros(), near = zeros(),
		pose = nil :: any, up = table.create(m * #middles, 0), -- how high the sea stood at each place of the ring the last time, above her middle
	}, ShipSkirt)
end

local function breadth(line: any, k: number, up: number): number
	local low, high = at(line.low, k), at(line.high, k)
	return max(low + (high - low) * clamp((up - line.y) / line.up, -1, 1.6), 0.3)
end

function ShipSkirt.lay(self: any, pose: any, drawn: Drawn, rise: Rise): boolean
	local line, long, m, rows, ring = self.line, self.long, self.m, self.rows, self.ring
	local X, Y, Z, R, G, B, RX, RZ, near = self.x, self.y, self.z, self.r, self.g, self.b, self.rx, self.rz, self.near
	local widest = rows[#rows]
	local x0, y0, z0 = ShipSim.toWorld(pose, 0, 0, 0)
	if not drawn(x0, z0) then
		return false
	end
	local ax, ay, az = ShipSim.toWorld(pose, 1, 0, 0) -- her three directions, once
	local ux, uy, uz = ShipSim.toWorld(pose, 0, 1, 0)
	local bx, by, bz = ShipSim.toWorld(pose, 0, 0, 1)
	ax, ay, az, ux, uy, uz, bx, by, bz = ax - x0, ay - y0, az - z0, ux - x0, uy - y0, uz - z0, bx - x0, by - y0, bz - z0
	self.pose = pose
	for h, middle in self.middles do
		local first = (h - 1) * m * #rows
		for i = 1, m do
			local p = ring[i]
			local k, side = p.k, p.side
			local along = line.bow + long * k
			local up = self.up[(h - 1) * m + i]
			local px, pz, b = 0, 0, 1
			-- where the sea stands against this plank: the higher, the broader she is there. Last time's height is close already
			for _ = 1, C.Tries do
				b = breadth(line, k, up) * p.walk
				local off = middle + side * b
				px, pz = x0 + ax * off + ux * up + bx * along, z0 + az * off + uz * up + bz * along
				local y, qx, qz = drawn(px, pz)
				if not y then
					return false
				end
				up = clamp((y + rise(qx, qz) - y0 - ay * off - by * along) / max(uy, 0.3), -40, 40)
			end
			self.up[(h - 1) * m + i] = up
			-- outwards: square to her side, fanned round at the ends
			local grow = (breadth(line, k + 0.04, up) - breadth(line, k - 0.04, up)) / ((min(k + 0.04, 1) - max(k - 0.04, 0)) * long)
			local q = sqrt(1 + grow * grow)
			local oa, ob = side / q * p.share, -grow / q * p.share + (1 - p.share) * p.ends
			local dx, dz = ax * oa + bx * ob, az * oa + bz * ob
			q = max(sqrt(dx * dx + dz * dz), 1e-3)
			dx, dz = dx / q, dz / q
			local cap = y0 + ay * (middle + side * b) + by * along + (self.rail + C.Over) * uy
			for r, d in rows do
				local c = first + (r - 1) * m + i
				local x, z = px + dx * d, pz + dz * d
				local y, qx, qz, cr, cg, cb = drawn(x, z)
				if not y then
					return false
				end
				y += rise(qx, qz)
				if r == 1 then
					y = min(y, cap) - C.Under
				elseif d < 0 then
					y = min(y, cap)
				end
				X[c], Y[c], Z[c], RX[c], RZ[c], R[c], G[c], B[c] = x, y, z, qx, qz, cr, cg, cb
				near[c] = clamp((widest - d) / (widest * 0.4), 0, 1)
			end
		end
	end
	self:slope()
	return true
end

function ShipSkirt.slope(self: any)
	local X, Y, Z, NX, NY, NZ, m, rows = self.x, self.y, self.z, self.nx, self.ny, self.nz, self.m, #self.rows
	for h = 0, #self.middles - 1 do
		for r = 0, rows - 1 do
			local row = (h * rows + r) * m
			local inner, outer = r > 1 and row - m or row, r < rows - 1 and row + m or row -- the first row hangs down inside the hull and must not darken the second
			for i = 0, m - 1 do
				local c = row + i + 1
				local e, w = row + (i + 1) % m + 1, row + (i - 1) % m + 1
				local o, n = outer + i + 1, inner + i + 1
				local ax, ay, az, bx, by, bz = X[e] - X[w], Y[e] - Y[w], Z[e] - Z[w], X[o] - X[n], Y[o] - Y[n], Z[o] - Z[n]
				local x, y, z = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
				local q = sqrt(x * x + y * y + z * z)
				if q > 1e-4 then
					q = y < 0 and -q or q
					NX[c], NY[c], NZ[c] = x / q, y / q, z / q
				else
					NX[c], NY[c], NZ[c] = 0, 1, 0
				end
			end
		end
	end
end

-- Where a corner of the sea's own grid has to go so that it stays under the strip and out of the hull.
function ShipSkirt.press(self: any, x: number, z: number, y: number): number
	local pose, line = self.pose, self.line
	if not pose then
		return y
	end
	local lx, ly, lz = ShipSim.toShip(pose, x, y, z)
	local k = (lz - line.bow) / self.long
	for _, middle in self.middles do
		local out = max(abs(lx - middle) - breadth(line, k, ly), 0)
		local past = max(-k, k - 1, 0) * self.long
		if out * out + past * past < C.Press * C.Press then
			local inside = out == 0 and past == 0
			return min(y - C.Lower, inside and y - ly + self.rail - C.Lower or y)
		end
	end
	return y
end

return ShipSkirt
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipSpray', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: draws the water round the nearest hulls (ShipWash, ShipSkirt): a strip of finer sea along her planks, the foam on it, and one mesh for the wave she throws aside, the water running off her deck and the drops.
-- Dependencies: ShipConfig.Water/Wash/Skirt, ShipWash, ShipSkirt, the sea's SeaMesh and SeaRender (PlayerScripts), Sea, ElysiumTheme.Sea, workspace.GlobalWind. Client only.
-- Public: ShipSpray.frame(now, dt, eye, ships), .drop(ship), .has(ship), .setQuality(level), .stop(). ships: the client's list; each near one gets wake.port, wake.star, wake.fore, wake.splash and wake.press for the sea; ship.view.dips = where blades went in since the last frame.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipWash = require(Ships:WaitForChild("ShipWash")) :: any
local ShipSkirt = require(Ships:WaitForChild("ShipSkirt")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
local C, SKIRT = ShipConfig.Water, ShipConfig.Skirt
local clamp, max, min = math.clamp, math.max, math.min

-- A mesh of ours: what is written each step, corner by corner. normals, colors and alphas only where they change.
type Skin = { mesh: EditableMesh, part: MeshPart, ids: any, at: { Vector3 }, normal: { Vector3 }?, color: { Color3 }?, alpha: { number }?, spot: { Vector2 }? }
type Atlas = { image: EditableImage, wide: number, high: number, sheet: buffer, waves: { { x: number, y: number, w: number, h: number, dots: buffer } }, dropX: number, dropY: number, patchX: number, patchY: number }
type Drawn = { wash: any, skirt: any, level: number, thrown: Skin?, strip: Skin?, foam: Skin?, atlas: Atlas?, lace: EditableImage?, dots: buffer?, dead: boolean, busy: boolean, wait: number, paints: boolean, part: number, tone: { number }, laid: boolean }

local ShipSpray = {}
local quality = 2
local drawn: { [any]: Drawn } = {}
local folder: Folder?
local askAt = 0 -- when to look again for what is missing
local finish: any -- the sea's SeaMesh.finish; without it (an old sea) nothing is drawn here and ShipView's plain burst stays
local render: any -- the sea's SeaRender, if it can say how the water is drawn (SeaRender.at)
local clock, raised = 0, false

local function ready(): boolean
	if finish then
		return true
	elseif os.clock() < askAt then
		return false
	end
	askAt = os.clock() + 5
	local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("SeaMesh", true)
	if not module or not Theme.Sea then
		return false
	end
	local other = (scripts :: any):FindFirstChild("SeaRender", true)
	local drawnSea = other and require(other) :: any
	render = drawnSea and drawnSea.at and drawnSea or nil
	finish = (require(module) :: any).finish
	return true
end

local function build(corners: number, faces: { { number } }, reach: number, asks: { normals: boolean?, colors: boolean?, spots: boolean? }): (EditableMesh?, any)
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil, nil -- the device's memory for editable meshes is spent
	end
	local ids: any = { verts = table.create(corners), colors = table.create(corners), uvs = table.create(corners), normals = asks.normals and table.create(corners) or { mesh:AddNormal(Vector3.yAxis) } }
	for i = 1, corners do
		-- apart from each other for now, or the engine takes them for one corner
		ids.verts[i], ids.uvs[i] = mesh:AddVertex(Vector3.new(i % 24, i % 7, i / 24)), mesh:AddUV(Vector2.new(i / corners, 0))
		ids.colors[i] = mesh:AddColor(Color3.new(1, 1, 1), 1)
		if asks.normals then
			ids.normals[i] = mesh:AddNormal(Vector3.yAxis)
		end
	end
	for _, f in faces do
		local id = mesh:AddTriangle(ids.verts[f[1]], ids.verts[f[2]], ids.verts[f[3]])
		mesh:SetFaceColors(id, { ids.colors[f[1]], ids.colors[f[2]], ids.colors[f[3]] })
		mesh:SetFaceUVs(id, { ids.uvs[f[1]], ids.uvs[f[2]], ids.uvs[f[3]] })
		mesh:SetFaceNormals(id, asks.normals and { ids.normals[f[1]], ids.normals[f[2]], ids.normals[f[3]] } or { ids.normals[1], ids.normals[1], ids.normals[1] })
	end
	for _, d in { -reach, reach } do -- specks that keep the box centred on the ship while the water moves inside it
		mesh:AddTriangle(mesh:AddVertex(Vector3.new(d, d, d)), mesh:AddVertex(Vector3.new(d + 0.01, d, d)), mesh:AddVertex(Vector3.new(d, d, d + 0.01)))
	end
	return mesh, ids
end

local function skin(name: string, corners: number, faces: { { number } }, reach: number, asks: any, image: EditableImage?): Skin?
	local mesh, ids = build(corners, faces, reach, asks)
	if not mesh then
		return nil
	end
	local fixed, part = finish(mesh, ids)
	if not fixed or not part then
		return nil
	end
	part.Name, part.DoubleSided, part.Material = name, true, Enum.Material.SmoothPlastic
	if image then
		part.TextureContent = Content.fromObject(image)
	end
	return {
		mesh = fixed, part = part, ids = ids, at = table.create(corners, Vector3.zero), normal = asks.normals and table.create(corners, Vector3.yAxis) or nil,
		color = asks.colors and table.create(corners, Color3.new(1, 1, 1)) or nil, alpha = asks.alphas and table.create(corners, 0) or nil, spot = asks.spots and table.create(corners, Vector2.zero) or nil,
	}
end

local function picture(w: number, h: number): EditableImage?
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
	end)
	return ok and image or nil -- nil: no memory for it on this device
end

-- One picture for all that flies: the deck's run-off, a drop and a puff beside it, the waves of her sides below.
local function atlasOf(wash: any, level: number): Atlas?
	local sheet, dot = wash.sheet, C.Dot
	local patch = C.Spray
	local waves, y, wide = {}, max(sheet.height, 2 * dot + patch), sheet.width + patch + 2
	for _, wave in wash.waves do
		local w, h = wave:dots(C.Wave[level])
		table.insert(waves, { x = 0, y = y, w = w, h = h, dots = buffer.create(w * h * 4) })
		wide, y = max(wide, w), y + h
	end
	local image = picture(wide, y)
	if not image then
		return nil
	end
	local atlas = { image = image, wide = wide, high = y, sheet = buffer.create(sheet.width * sheet.height * 4), waves = waves, dropX = sheet.width + 2 + dot / 2, dropY = dot / 2, patchX = sheet.width + 2 + patch / 2, patchY = 2 * dot + patch / 2 }
	local drops = buffer.create(dot * dot * 2 * 4)
	for j = 0, 2 * dot - 1 do
		for i = 0, dot - 1 do
			local a, b = (i + 0.5) / dot * 2 - 1, (j % dot + 0.5) / dot * 2 - 1
			local r = math.sqrt(a * a + b * b)
			local solid = clamp((1 - r) / (j < dot and 0.45 or 1), 0, 1) -- a drop has an edge, a puff has none
			buffer.writeu32(drops, (j * dot + i) * 4, 0xFFFFFF + math.floor(255 * solid * solid * (3 - 2 * solid)) * 0x1000000)
		end
	end
	image:WritePixelsBuffer(Vector2.new(sheet.width + 2, 0), Vector2.new(dot, 2 * dot), drops)
	local spray = buffer.create(patch * patch * 4)
	for j = 0, patch - 1 do
		for i = 0, patch - 1 do -- a ragged white patch that ends in single drops
			local a, b = (i + 0.5) / patch * 2 - 1, (j + 0.5) / patch * 2 - 1
			local r = math.sqrt(a * a + b * b)
			local broad, fine = 0.5 + math.noise(a * 3.4, b * 1.8, 9.3), 0.5 + math.noise(a * 13, b * 8, 3.7)
			local thick = clamp((broad * 0.5 + fine * 0.75 - 0.12 - r * 0.62) / 0.3, 0, 1) * clamp((1 - r) / 0.2, 0, 1) * 0.92
			local white = math.floor(255 * clamp(0.84 + 0.3 * fine * broad, 0, 1))
			buffer.writeu32(spray, (j * patch + i) * 4, white * 0x010101 + math.floor(255 * thick) * 0x1000000)
		end
	end
	image:WritePixelsBuffer(Vector2.new(sheet.width + 2, 2 * dot), Vector2.new(patch, patch), spray)
	return atlas
end

local function throw(d: Drawn, id: string)
	local wash, reach = d.wash, ShipConfig.hull(id).length * 1.1
	local sheet = wash.sheet
	local corners, faces = sheet.corners, table.clone(sheet.faces)
	for _, wave in wash.waves do
		for _, f in wave.faces do
			table.insert(faces, { f[1] + corners, f[2] + corners, f[3] + corners })
		end
		corners += wave.corners
	end
	local atlas = atlasOf(wash, d.level)
	if not atlas then
		return
	end
	d.atlas = atlas
	local thrown = skin("Thrown", corners, faces, reach, { alphas = true, spots = true }, atlas.image)
	if not thrown then
		return
	end
	-- where each corner of a wave lies in the picture never changes
	local spot, o, k = thrown.spot :: { Vector2 }, sheet.corners, C.Wave[d.level]
	for q, wave in wash.waves do
		local w = wave.corners / wave.slices
		for i = 1, wave.corners do
			local place = atlas.waves[q]
			local x, y = math.floor((i - 1) / w) * k, (i - 1) % w * k
			spot[o + i] = Vector2.new((place.x + clamp(x, 0.5, place.w - 0.5)) / atlas.wide, (place.y + clamp(y, 0.5, place.h - 0.5)) / atlas.high)
			;(thrown.alpha :: { number })[o + i] = 1
		end
		o += wave.corners
	end
	if render and not d.dead then
		local skirt, S = d.skirt, wash.window.S
		local solid = table.move(skirt.faces, 1, skirt.solid, 1, {})
		local lace = picture(S, S)
		if lace then
			d.lace, d.dots = lace, buffer.create(S * S * 4)
			d.strip = skin("Skirt", skirt.corners, solid, reach, { normals = true, colors = true })
			d.foam = d.strip and skin("Foam", skirt.corners, table.move(skirt.faces, skirt.hung + 1, #skirt.faces, 1, {}), reach, { normals = true, alphas = true, spots = true }, lace) or nil
		end
	end
	d.thrown = thrown -- last: from now on she is drawn
end

local function free(d: Drawn)
	for _, s in { d.thrown or false, d.strip or false, d.foam or false } :: { any } do
		if s then
			s.part:Destroy()
			s.mesh:Destroy()
		end
	end
	for _, image in { d.atlas and d.atlas.image or false, d.lace or false } :: { any } do
		if image then
			image:Destroy()
		end
	end
end

local function away(ship: any)
	local d = drawn[ship]
	if d then
		drawn[ship], d.dead = nil, true
		if not d.busy then
			free(d)
		end
	end
	local wake = ship.wake
	wake.splash, wake.port, wake.star, wake.fore, wake.press = nil, nil, nil, nil, nil
end
ShipSpray.drop = away

-- What the bows push up, for the sea's own corners. Few windows are open at once.
local function rise(x: number, z: number): number
	local most = 0
	for _, d in drawn do
		most = max(most, (d.wash.window:rise(x, z)))
	end
	return most
end

local function seaAt(x: number, z: number): (number, number, number)
	if render then
		local y, rx, rz = render.at(x, z)
		if y then
			return y, rx, rz
		end
	end
	return (Sea.height(x, z, clock)), x, z
end

local function move(d: Drawn, pose: any, eye: Vector3)
	local x0, y0, z0 = pose.x, pose.y, pose.z
	local thrown, atlas, wash = d.thrown :: Skin, d.atlas :: Atlas, d.wash
	local s = wash.sheet
	s:lay(eye.X, eye.Y, eye.Z)
	local at, alpha, spot = thrown.at, thrown.alpha :: { number }, thrown.spot :: { Vector2 }
	local dot = C.Dot
	for i = 1, s.corners do
		at[i] = Vector3.new(s.x[i] - x0, s.y[i] - y0, s.z[i] - z0)
		alpha[i] = clamp(s.a[i], 0, 1)
		local u, v = s.u[i], s.v[i]
		if u < -4 then -- a patch of heavy spray
			spot[i] = Vector2.new((atlas.patchX + (u + 6) * (C.Spray / 2 - 0.5)) / atlas.wide, (atlas.patchY + v * (C.Spray / 2 - 0.5)) / atlas.high)
		elseif u < 0 then -- a loose drop, or a puff
			spot[i] = Vector2.new((atlas.dropX + (u + 2) * (dot / 2 - 0.5)) / atlas.wide, (atlas.dropY + (s.a[i] < 0.95 and dot or 0) + v * (dot / 2 - 0.5)) / atlas.high)
		else
			spot[i] = Vector2.new(u * s.width / atlas.wide, v % 1 * s.height / atlas.high)
		end
	end
	local o = s.corners
	for _, wave in wash.waves do
		wave:lay()
		for i = 1, wave.corners do
			at[o + i] = Vector3.new(wave.x[i] - x0, wave.y[i] - y0, wave.z[i] - z0)
		end
		o += wave.corners
	end
	thrown.mesh:BatchSetValues(thrown.ids.verts, at)
	thrown.mesh:BatchSetValues(thrown.ids.colors, alpha)
	thrown.mesh:BatchSetValues(thrown.ids.uvs, spot)
end

local function wrap(d: Drawn, ship: any, pose: any)
	local strip, foam, skirt = d.strip, d.foam, d.skirt
	if not (render and strip and foam) then
		return
	end
	d.laid = skirt:lay(pose, render.at, function(x: number, z: number): number
		return (d.wash.window:rise(x, z))
	end)
	if not d.laid then
		ship.wake.press = nil
		return
	end
	ship.wake.press = ship.wake.press or function(x: number, z: number, y: number): number
		return skirt:press(x, z, y)
	end
	local x0, y0, z0 = pose.x, pose.y, pose.z
	local at, over, normal, color, spot, alpha = strip.at, foam.at, strip.normal :: { Vector3 }, strip.color :: { Color3 }, foam.spot :: { Vector2 }, foam.alpha :: { number }
	local tone, studs, r, g, b = C.Tone, d.wash.window.studs, 0, 0, 0
	-- the picture repeats itself: count from a whole number of windows near her, or single precision tears it far out at sea
	local whole = Vector2.new(math.floor(x0 / studs), math.floor(z0 / studs))
	for i = 1, skirt.corners do
		at[i] = Vector3.new(skirt.x[i] - x0, skirt.y[i] - y0 + SKIRT.Lift, skirt.z[i] - z0)
		over[i] = at[i] + Vector3.new(0, SKIRT.FoamLift, 0)
		normal[i] = Vector3.new(skirt.nx[i], skirt.ny[i], skirt.nz[i])
		color[i] = Color3.new(clamp(skirt.r[i] * tone, 0, 1), clamp(skirt.g[i] * tone, 0, 1), clamp(skirt.b[i] * tone, 0, 1))
		spot[i] = Vector2.new(skirt.rx[i] / studs, skirt.rz[i] / studs) - whole
		alpha[i] = skirt.near[i]
		r, g, b = r + color[i].R, g + color[i].G, b + color[i].B
	end
	-- the thrown water has the sea's own colour round her
	for q, sum in { r, g, b } do
		local mean = sum / skirt.corners
		d.tone[q] += (mean - d.tone[q]) * 0.2
	end
	strip.mesh:BatchSetValues(strip.ids.verts, at)
	strip.mesh:BatchSetValues(strip.ids.normals, normal)
	strip.mesh:BatchSetValues(strip.ids.colors, color)
	foam.mesh:BatchSetValues(foam.ids.verts, over)
	foam.mesh:BatchSetValues(foam.ids.normals, normal)
	foam.mesh:BatchSetValues(foam.ids.uvs, spot)
	foam.mesh:BatchSetValues(foam.ids.colors, alpha)
end

local function paint(d: Drawn)
	local wash, atlas = d.wash, d.atlas :: Atlas
	local light = C.Lighter
	local tone = { min(d.tone[1] * light, 1), min(d.tone[2] * light, 1), min(d.tone[3] * light, 1) }
	for q, wave in wash.waves do
		local place = atlas.waves[q]
		wave:paint(place.dots, C.Wave[d.level], tone)
		atlas.image:WritePixelsBuffer(Vector2.new(place.x, place.y), Vector2.new(place.w, place.h), place.dots)
	end
	if wash.sheet.flying then
		wash.sheet:paint(atlas.sheet, tone)
		atlas.image:WritePixelsBuffer(Vector2.zero, Vector2.new(wash.sheet.width, wash.sheet.height), atlas.sheet)
	end
	local lace, dots = d.lace, d.dots
	if lace and dots then
		d.part = d.part % C.Slices + 1
		wash.window:paint(dots, tone, d.part, C.Slices)
		if d.part == C.Slices then
			lace:WritePixelsBuffer(Vector2.zero, Vector2.new(wash.window.S, wash.window.S), dots)
		end
	end
end

local function begin(ship: any, level: number): Drawn
	local first = Theme.Sea.orchard and Theme.Sea.orchard.mid or Theme.Sea.foam -- until the sea round her is known
	local d: Drawn = {
		wash = ShipWash.new(ship.hull, level), skirt = ShipSkirt.new(ship.hull, level), level = level, dead = false, busy = true, wait = C.Every, paints = false, part = 0, laid = false,
		tone = { first.R, first.G, first.B },
	}
	task.spawn(function()
		local ok, why = pcall(throw, d, ship.hull)
		d.busy = false
		if not ok then
			warn("ShipSpray: no water round " .. ship.hull .. ":", why)
		end
		if d.dead or not ok then
			free(d)
			d.thrown, d.strip, d.foam, d.atlas, d.lace = nil, nil, nil, nil, nil
		end
	end)
	return d
end

local function step(d: Drawn, ship: any, eye: Vector3, dt: number)
	local wash, pose, sim = d.wash, ship.pose, ship.predict.sim
	pose.u, pose.dig = sim.u, sim.dig
	local wind, dips = workspace.GlobalWind, ship.view and ship.view.dips
	wash.sheet.windX, wash.sheet.windZ = wind.X, wind.Z
	if dips then
		for _, p in dips do
			wash:dip(p.X, p.Y, p.Z, 1)
		end
		table.clear(dips)
	end
	wash:step(pose, seaAt, dt)
	local wake = ship.wake
	wake.splash, wake.port, wake.star, wake.fore = true, wash.port, wash.star, wash.fore
	if d.thrown then
		wrap(d, ship, pose)
		move(d, pose, eye)
	end
end

-- ships: { predict, wake, pose = where she is drawn, sinkingAt? } by id
function ShipSpray.frame(now: number, dt: number, eye: Vector3, ships: { [number]: any })
	if not ready() then
		return
	end
	clock = now
	if not folder then
		local f = Instance.new("Folder")
		f.Name, f.Parent = "ShipSpray", workspace
		folder = f
	end
	local near: { { ship: any, d: number } } = {}
	for _, ship in ships do
		if ship.pose and not ship.sinkingAt then
			local d = (Vector3.new(ship.pose.x, ship.pose.y, ship.pose.z) - eye).Magnitude
			if d < C.Range then
				table.insert(near, { ship = ship, d = drawn[ship] and d * 0.85 or d }) -- who is drawn already keeps her place
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local kept = {}
	for i = 1, min(#near, C.Ships[quality]) do
		local ship = near[i].ship
		kept[ship] = true
		local level = i == 1 and quality or min(quality, C.Others)
		local d = drawn[ship]
		if d and i == 1 and d.level < level and not d.busy then -- she has become the nearest: cut anew, finer
			away(ship)
			d = nil :: any
		end
		if not d then
			d = begin(ship, level)
			drawn[ship] = d
		end
		d.wait += dt
		if d.wait >= C.Every then
			local passed = min(d.wait, 0.1)
			d.wait = 0
			step(d, ship, eye, passed)
			d.paints = true
		elseif d.paints and d.thrown then
			d.paints = false
			paint(d) -- in the frame after, so that no frame bears both
		end
		if d.paints and d.thrown and dt >= C.Every then
			d.paints = false
			paint(d)
		end
		-- between two steps the water stays with the hull that throws it
		local place = Vector3.new(ship.pose.x, ship.pose.y, ship.pose.z)
		for s, on in { [d.thrown or false] = true, [d.strip or false] = d.laid, [d.foam or false] = d.laid } :: { [any]: boolean } do
			if s and d.thrown then
				s.part.Position = place
				s.part.Parent = on and folder or nil
			end
		end
	end
	for ship in drawn :: any do
		if not kept[ship] then
			away(ship)
		end
	end
	local any = next(drawn) ~= nil
	if render and render.raise and any ~= raised then
		raised = any
		render.raise(any and rise or nil)
	end
end

-- Is the bow's water of this hull drawn here? Then ShipView leaves its plain burst away.
function ShipSpray.has(ship: any): boolean
	local d = drawn[ship]
	return d ~= nil and d.thrown ~= nil
end

function ShipSpray.setQuality(level: number)
	local new = clamp(level, 0, 3)
	if new ~= quality then
		quality = new
		ShipSpray.stop() -- finer or coarser water is cut anew
	end
end

function ShipSpray.stop()
	local all = {}
	for ship in drawn do
		table.insert(all, ship)
	end
	for _, ship in all do
		away(ship)
	end
	if raised and render then
		raised = false
		render.raise(nil)
	end
end

return ShipSpray
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipLine', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the harpoon's line between two ships, or a ship and a beast: it hangs in a bow while slack, comes up with a jerk when it draws taut, and hums.
-- Dependencies: ShipConfig, ElysiumTheme. Client only; ShipLine.hang is pure maths.
-- Public: ShipLine.tie(id, own, far), .drop(id), .frame(now, sea), .hang(state, gap, now, dt) -> sag, side, jerked, .setQuality(level).

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local Theme = require(game:GetService("ReplicatedStorage"):WaitForChild("ElysiumTheme")) :: any
local Combat = ShipConfig.Combat

local CFG = {
	Wide = 0.38, Segments = 26, -- studs, pieces of the bow it hangs in
	Taut = 0.012, -- share of its length a line under strain still hangs
	Up = 9, Down = 2.6, -- how fast the bow comes out of it and goes back in (1/s)
	Hum = 23, Dies = 2.4, Most = 2.4, PerStud = 0.12, -- radians/s of the hum after a jerk, 1/s it dies with, studs at most, studs for each stud/s the bow came up with
	JerkFrom = 7, -- studs/s
	Range = 900, -- studs from the camera
	Drops = { [0] = 0, 6, 12, 20 }, -- water flung off by a jerk, by quality
}

export type State = { sag: number, hum: number, at: number }

local ShipLine = {}
local quality = 2
local lines: { [number]: any } = {}

-- How deep it hangs in the middle, how far it swings aside, and whether it has just come taut. gap: studs between its two ends.
function ShipLine.hang(s: State, gap: number, now: number, dt: number): (number, number, boolean)
	local length = Combat.LineLength
	-- a rope of this length between ends this far apart hangs about so deep
	local rest = gap < length and math.sqrt(0.375 * length * (length - gap)) or 0
	rest = math.max(rest, gap * CFG.Taut)
	local was = s.sag
	s.sag += (rest - s.sag) * (1 - math.exp(-dt * (rest < s.sag and CFG.Up or CFG.Down)))
	local rise = dt > 0 and (was - s.sag) / dt or 0
	local jerked = false
	if gap > length * 0.985 and rise > CFG.JerkFrom and now - s.at > 0.8 then
		s.hum, s.at, jerked = math.min(rise * CFG.PerStud, CFG.Most), now, true
	end
	local since = now - s.at
	return s.sag, s.hum * math.exp(-CFG.Dies * since) * math.sin(CFG.Hum * since), jerked
end

local function ending(): (BasePart, Attachment)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = "LineEnd", Vector3.new(0.2, 0.2, 0.2), 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	local a = Instance.new("Attachment")
	a.Parent = p
	return p, a
end

-- own, far: give the world places of its two ends; far gives nil when there is nothing there to draw to.
function ShipLine.tie(id: number, own: () -> Vector3, far: () -> Vector3?)
	ShipLine.drop(id)
	local folder = Instance.new("Folder")
	folder.Name = "HarpoonLine"
	local p0, a0 = ending()
	local p1, a1 = ending()
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Width0, beam.Width1, beam.Segments, beam.FaceCamera = CFG.Wide, CFG.Wide, CFG.Segments, true
	beam.Color, beam.LightInfluence = ColorSequence.new(Theme.Color.InkFaint), 1
	beam.Transparency = NumberSequence.new(0)
	local drops = Instance.new("ParticleEmitter")
	drops.Enabled, drops.Texture = false, "rbxasset://textures/particles/sparkles_main.dds"
	drops.Color, drops.LightInfluence = ColorSequence.new(Theme.Color.Ink), 1
	drops.Size, drops.Transparency = NumberSequence.new(0.5, 0.15), NumberSequence.new(0.35, 1)
	drops.Lifetime, drops.Speed, drops.SpreadAngle, drops.Acceleration = NumberRange.new(0.5, 1.1), NumberRange.new(3, 12), Vector2.new(180, 180), Vector3.new(0, -40, 0)
	local middle = ending()
	drops.Parent, beam.Parent = middle, p0
	p0.Parent, p1.Parent, middle.Parent = folder, folder, folder
	folder.Parent = workspace
	lines[id] = { folder = folder, p0 = p0, p1 = p1, a0 = a0, a1 = a1, middle = middle, beam = beam, drops = drops, own = own, far = far, state = { sag = 0, hum = 0, at = -10 }, last = nil }
end

function ShipLine.drop(id: number)
	local l = lines[id]
	if l then
		l.folder:Destroy()
		lines[id] = nil
	end
end

function ShipLine.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
end

local function towards(from: Vector3, to: Vector3): CFrame
	-- a Beam leaves its attachment along the attachment's X axis
	return CFrame.lookAt(from, to) * CFrame.Angles(0, math.pi / 2, 0)
end

-- After the ships are drawn. sea(x, z): the height of the water, on which a slack line lies.
function ShipLine.frame(now: number, sea: (number, number) -> number)
	local lens = workspace.CurrentCamera
	local eye = lens and lens.CFrame.Position or Vector3.zero
	for _, l in lines do
		local a, b = l.own(), l.far()
		local shown = b ~= nil and (a - eye).Magnitude < CFG.Range
		l.beam.Enabled = shown
		if not shown or not b then
			l.last = nil
			continue
		end
		local gap = (b - a).Magnitude
		if gap < 1 then
			continue
		end
		local dt = l.last and math.clamp(now - l.last, 0, 0.1) or 0
		if not l.last then
			l.state.sag = math.sqrt(0.375 * Combat.LineLength * math.max(Combat.LineLength - gap, 0))
		end
		l.last = now
		local sag, side, jerked = ShipLine.hang(l.state, gap, now, dt)
		local mid = (a + b) / 2
		sag = math.min(sag, math.max(mid.Y - sea(mid.X, mid.Z) + 0.4, gap * CFG.Taut))
		local across = (b - a):Cross(Vector3.yAxis)
		local off = Vector3.new(0, -sag * 4 / 3, 0) + (across.Magnitude > 0.1 and across.Unit * side or Vector3.zero)
		local c0, c1 = a:Lerp(b, 1 / 3) + off, a:Lerp(b, 2 / 3) + off
		l.p0.CFrame, l.p1.CFrame = towards(a, c0), towards(b, b + (b - c1))
		l.beam.CurveSize0, l.beam.CurveSize1 = (c0 - a).Magnitude, (b - c1).Magnitude
		if jerked and quality > 0 then
			l.middle.Size, l.middle.CFrame = Vector3.new(0.4, 0.4, gap * 0.6), CFrame.lookAt(mid + Vector3.new(0, -sag, 0), b + Vector3.new(0, -sag, 0))
			l.drops:Emit(CFG.Drops[quality])
		end
	end
end

return ShipLine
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
	parts: { BasePart }, joints: { string }, rests: { CFrame }, -- always drawn: limbs, hair, face
	trims: { BasePart }, trimJoints: { string }, trimRests: { CFrame }, -- belts, shoes, tools: near the camera only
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

-- The plan of a figure: what each of its descendants is, read once. Copies keep the order.
type Plan = { [number]: { joint: string, rest: CFrame, trim: boolean } }
local plans: { [string]: Plan } = {}

local whole: { [string]: Model } = {}
local function template(who: string): Model?
	if whole[who] and whole[who].Parent then
		return whole[who]
	end
	local folder = ReplicatedStorage:FindFirstChild("ShipSailors")
	local model = folder and folder:FindFirstChild(who) :: Model?
	if not model then
		return nil
	end
	local n = 0
	for _, d in model:GetDescendants() do
		n += d:IsA("BasePart") and d:GetAttribute("Rest") and 1 or 0
	end
	if n < (model:GetAttribute("Parts") or math.huge) then
		return nil -- still arriving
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
		local plan = plans[who]
		if not plan then
			plan = {}
			for i, d in source:GetDescendants() do
				if d:IsA("BasePart") then
					plan[i] = { joint = d:GetAttribute("Joint") :: string, rest = d:GetAttribute("Rest") :: CFrame, trim = d:GetAttribute("Trim") == true }
				end
			end
			plans[who] = plan
		end
		local all = f.model:GetDescendants()
		for i, is in plan do
			local p = all[i] :: BasePart
			table.insert(is.trim and f.trims or f.parts, p)
			table.insert(is.trim and f.trimJoints or f.joints, is.joint)
			table.insert(is.trim and f.trimRests or f.rests, is.rest)
			if is.trim then
				p.Parent = trim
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
table.insert(NEW, { path = 'ReplicatedStorage.Ships.CrewWatch', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what the hands on deck notice of the sea: who sees the wave coming, who ducks and how late, what each does when the water has gone over, how the deck throws them about.
-- Dependencies: none. Pure sums, client only, decoration: nothing here is a rule of the game.
-- Public: CrewWatch.new(count) -> watch; watch:step(now, looms, wet, leanX, leanZ) (once a frame; lean = the world's up as the ship feels it); watch.hands[i] = { heed, duck, soaked, since, role }, watch.caller, watch.slip, watch.catch (0 to 1: one of a line of haulers loses a foot, the next holds on to them), watch.rough, .swayX, .swayZ (ship space).

local CFG = {
	See = 0.35, -- how certain the wave is (ShipSim.looms, 0 to 1) when the first heads turn
	Duck = 0.6, Clear = 0.3, -- when they go down, and when it is past
	Quick = 0.06, Slow = 0.5, -- seconds after which the first and the last of them react
	Bold = 0.24, -- the share that only turns the shoulder to it, another share every time
	Rest = 6, -- seconds before the same hand ducks again, unless the water really comes
	Wet = 0.4, Hold = 1.5, Late = 1.2, Long = 1.3, Drip = 3.2, -- so much water over the bow comes aboard; seconds until it has run off; the last gets up so much after the first, whoever clings so much after that; seconds of shaking it off
	Slip = 0.5, Fall = 0.3, Catch = 0.6, Stand = 2.1, Rise = 1.3, New = 4, -- seconds after the water: a foot goes, is gone, a hand has them, they are pulled up; how long that takes; dry seconds before water counts as another wave
	Down = 10, Up = 3.4, Turn = 5, -- 1/s: how fast they go down, come up (both start and end softly), turn the head
	Swing = 4.2, Damp = 0.4, Give = 1.9, -- radians/s and damping of a body hanging from one hand; how much of the deck's lean it shows
	RoughFrom = 0.07, RoughFull = 0.24, Forget = 5, -- lean of the deck at which feet go wide and at which everybody holds on; seconds the legs remember it
}

export type Hand = { heed: number, duck: number, soaked: number, since: number, at: number, last: number, bold: boolean, down: boolean, wet: boolean, role: string, go: number }

local ROLES = { "wipe", "cling", "shake" } -- what they do about the water: a hand down the face, both fists on the rail a while longer, the head flung about

local CrewWatch = {}
CrewWatch.__index = CrewWatch

local function chance(n: number): number
	return math.sin(n * 127.1 + 3.7) * 43758.5453 % 1
end

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

function CrewWatch.new(count: number): any
	local hands: { Hand } = {}
	for i = 1, count do
		hands[i] = { heed = 0, duck = 0, soaked = 0, since = 99, at = math.huge, last = -99, bold = false, down = false, wet = false, role = ROLES[i % 3 + 1], go = 0 }
	end
	return setmetatable({ hands = hands, caller = 1, rough = 0, swayX = 0, swayZ = 0, goX = 0, goZ = 0, wave = 0, coming = false, wetAt = -99, hit = -99, slip = 0, catch = 0, now = nil :: number? }, CrewWatch)
end

function CrewWatch.step(self: any, now: number, looms: number, wet: number, leanX: number, leanZ: number)
	local dt = math.clamp(now - (self.now or now), 0, 0.1)
	self.now = now

	-- the deck goes first and the body comes after, a little too far: a weight on a spring, pulled to the low side
	local k, c = CFG.Swing * CFG.Swing * dt, 2 * CFG.Damp * CFG.Swing * dt
	self.goX += (-leanX * CFG.Give - self.swayX) * k - self.goX * c
	self.goZ += (-leanZ * CFG.Give - self.swayZ) * k - self.goZ * c
	self.swayX += self.goX * dt
	self.swayZ += self.goZ * dt
	local lean = math.sqrt(leanX * leanX + leanZ * leanZ)
	local now01 = math.clamp((lean - CFG.RoughFrom) / (CFG.RoughFull - CFG.RoughFrom), 0, 1)
	self.rough = math.max(now01 > self.rough and self.rough + (now01 - self.rough) * (1 - math.exp(-dt * 2.5)) or self.rough - dt / CFG.Forget, 0)

	if looms > CFG.See and not self.coming then
		self.coming = true
		self.wave += 1
		self.caller = 1 + math.floor(chance(self.wave * 3.3) * #self.hands)
	elseif looms < CFG.Clear * 0.7 then
		self.coming = false
	end
	if wet > CFG.Wet then
		if now - self.wetAt > CFG.New then
			self.hit = now
		end
		self.wetAt = now
	end
	local water = now - self.wetAt < CFG.Hold
	local fell = now - self.hit
	local up = 1 - ease((fell - CFG.Stand) / CFG.Rise)
	self.slip = ease((fell - CFG.Slip) / CFG.Fall) * up
	self.catch = ease((fell - CFG.Slip - CFG.Fall * 0.5) / (CFG.Catch - CFG.Fall * 0.5)) * up

	for i, h in self.hands do
		local late = CFG.Quick + (CFG.Slow - CFG.Quick) * chance(i * 5.1 + self.wave * 1.7)
		-- going down: once for a wave, never the whole deck, and again within a few seconds only for real water
		if h.at == math.huge and not h.down and self.coming and (looms > CFG.Duck or water) and (water or now - h.last > CFG.Rest) then
			h.at = now + late
			h.bold = not water and chance(i * 2.3 + self.wave * 9.7) < CFG.Bold
			h.last = now
			h.role = ROLES[(i + self.wave) % 3 + 1]
		end
		if now >= h.at then
			h.at, h.down = math.huge, true
		end
		if water and h.duck > 0.3 then
			h.wet = true
		end
		local stay = h.wet and CFG.Hold + CFG.Late * chance(i * 3.7 + self.wave * 5.3) + (h.role == "cling" and CFG.Long or 0) or 0
		if h.down and looms < CFG.Clear and now - self.wetAt > stay and now - h.last > late + 0.35 then
			h.down = false -- the water has run off, or it broke short: up again, one after the other
		end
		if h.wet and h.down then
			h.since = 0
		elseif h.since > CFG.Drip then
			h.wet = false
		end
		local to = h.down and (h.bold and 0.32 or 1) or 0
		local fast = h.down and CFG.Down or CFG.Up
		h.go += ((to - h.duck) * fast * fast - 2 * fast * h.go) * dt
		h.duck = math.clamp(h.duck + h.go * dt, 0, 1)
		h.since = math.min(h.since + dt, 99)
		h.soaked = (1 - ease((h.since - CFG.Drip + 0.7) / 0.7)) * (1 - math.clamp(h.duck * 1.6, 0, 1))
		local sees = self.coming and looms > CFG.See and now - h.last > -1 and 1 or 0
		h.heed += (sees - h.heed) * (1 - math.exp(-dt * CFG.Turn * (0.5 + chance(i * 7.9))))
	end
end

return CrewWatch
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
	Near = 130, Far = 150, -- belts, shoes and tools are drawn within the first, and put away beyond the second
	Dress = 0.5, -- seconds between two looks whether somebody's real figure has arrived
	Alarm = 25, -- seconds the hands stay at the bows after the last shot
	Kick = 0.45, -- seconds a stock throws whoever stands behind it
	Slow = 160, -- beyond this they move every third frame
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
		hull = hullId, places = places, parent = parent, parts = {}, frames = {}, trims = {}, trimFrames = {}, figures = {} :: { any }, near = false, hands = 0, brace = false, called = -10, folder = Instance.new("Folder"), away = {}, holds = {},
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

local function grow(self: any)
	local i = self.hands + 1
	local at = self.places[i]
	local f = ShipFigures.make(at.who, "Hand" .. i, TOOLS[at.job])
	f.first, f.firstTrim = #self.parts, #self.trims
	f.limbs, f.extras = #f.parts, #f.trims + (f.tool and 1 or 0)
	table.move(f.parts, 1, #f.parts, #self.parts + 1, self.parts)
	table.move(f.trims, 1, #f.trims, #self.trims + 1, self.trims)
	if f.tool then
		table.insert(self.trims, f.tool.part)
	end
	for n = f.first + 1, #self.parts do
		self.frames[n] = AWAY
	end
	for n = f.firstTrim + 1, #self.trims do
		self.trimFrames[n] = AWAY
	end
	f.model.Parent = self.folder
	f.trim.Parent = self.near and self.folder or nil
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
		for n = #self.trims, f.firstTrim + 1, -1 do
			self.trims[n], self.trimFrames[n] = nil, nil
		end
		self.figures[i] = nil
	end
	self.hands = math.min(self.hands, hands)
end

-- One more figure a frame at most, so that a ship coming into sight costs no stutter; and a plain one makes room as soon as the real one has arrived.
local function muster(self: any, now: number): boolean
	local hands = math.min(#self.places, CFG.Hands[quality])
	if self.hands > hands then
		shrink(self, hands)
	elseif self.hands < hands then
		grow(self)
		return true
	elseif now > self.dressAt then
		self.dressAt = now + CFG.Dress
		for i, f in self.figures do
			if f.plain and ShipFigures.dressed(self.places[i].who) then
				shrink(self, i - 1)
				grow(self)
				return true
			end
		end
	end
	return false
end

-- Where a figure's parts are, its joints being where they are.
local function put(self: any, f: any, feet: CFrame, joints: { [string]: CFrame }, h: number, still: boolean)
	local frames, trims = self.frames, self.trimFrames
	for n, joint in f.joints do
		frames[f.first + n] = feet * joints[joint] * f.rests[n]
	end
	if not self.near then
		return
	end
	for n, joint in f.trimJoints do
		trims[f.firstTrim + n] = feet * joints[joint] * f.trimRests[n]
	end
	if f.tool then
		trims[f.firstTrim + f.extras] = still and AWAY or feet * SailorPose.tool(joints, h, f.tool.both) * f.tool.at
	end
end

local function carry(self: any, f: any, by: CFrame?)
	for n = f.first + 1, f.first + f.limbs do
		self.frames[n] = by and by * self.frames[n] or AWAY
	end
	for n = f.firstTrim + 1, self.near and f.firstTrim + f.extras or 0 do
		self.trimFrames[n] = by and by * self.trimFrames[n] or AWAY
	end
end

local function move(self: any)
	if #self.parts > 0 then
		workspace:BulkMoveTo(self.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if self.near and #self.trims > 0 then
		workspace:BulkMoveTo(self.trims, self.trimFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Belts, shoes and tools come and go together, at two distances so that they never flicker at the edge.
local function trim(self: any, distance: number)
	local near = distance < (self.near and CFG.Far or CFG.Near)
	if near ~= self.near then
		self.near = near
		for _, f in self.figures do
			f.trim.Parent = near and self.folder or nil
		end
	end
	return near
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
		rope = { parts = {}, aloft = CFrame.lookAt((top + block) / 2, block), along = S.Pieces[quality], rings = C.Rings[quality], middle = Vector3.new(last.rope + 0.5, last.y, last.z + aft * F.Coil) }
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
	local parts, frames = rope.parts, table.create(#rope.parts)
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
	if distance > CFG.Slow and self.frame % 3 ~= 0 and self.folder.Parent == self.parent and self.was and self.hands > 0 then
		-- too far to see a hand move: they keep their attitude and only ride the ship
		local by = cf * self.was:Inverse()
		for i, f in self.frames do
			self.frames[i] = by * f
		end
		self.was = cf
		move(self)
		if stage and self.rigged then
			rig(self, cf, stage)
		end
		halyards(self, cf, now)
		fall(self, cf)
		return
	end
	local by = self.was and cf * self.was:Inverse() -- how the ship moved since the last frame
	self.was = cf
	local wasNear = self.near
	if trim(self, distance) ~= wasNear then
		by = nil -- what was put away has to be found its place again
	end
	local new = muster(self, now) and self.hands or 0 -- whoever has just come has no place from the last frame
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
	halyards(self, cf, now)
	fall(self, cf)
	local since = now - self.called
	self.ready = math.clamp(self.ready + (now - self.alarmed < CFG.Alarm and 2 or -0.7) * math.clamp(now - before, 0, 0.1), 0, 1)
	local ready = self.ready * self.ready * (3 - 2 * self.ready)
	-- two at the planks: the carpenter's hand (or a player) and the first of those who only wait at a bow
	local free = nil :: number?
	for i = 1, hands do
		local at = self.places[i]
		local figure = self.figures[i]
		if self.away[i] then
			carry(self, figure, nil)
			figure.gone = true
			continue
		end
		local second = mending and not free and (at.post == "port" or at.post == "starboard")
		if second then
			free = i
		end
		-- half of them move their limbs each frame, the other half ride along: thirty poses a second, the deck at full rate
		if by and i ~= new and not figure.gone and (self.frame + i) % 2 == 0 then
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
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipHands', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: a player who holds a post works there with their own body, moved exactly like the hired hand who stood there before: wheel, halyard, bows, planks, lookout.
-- Dependencies: Muster, ShipDeck, ShipSim, ShipCrew, SailorPose; ReplicatedStorage.CharacterLayers (the line [ElysiumShips] in it lays the work over walking and fighting). Client only; looks, never rules.
-- Public: ShipHands.frame(now, dt, ships), .fired(ship, battery), .JOBS, .clear().
--
-- Every client does this for every player it sees at a post, so nothing about it crosses the network: who holds which post is known to all (ShipCrew.held).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipCrew = require(Ships:WaitForChild("ShipCrew")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local Layers = require(ReplicatedStorage:WaitForChild("CharacterLayers")) :: any

local CFG = {
	Near = 1.6, -- studs from the place at which the work begins; further off they simply walk about
	Still = 3, -- studs a second along the deck above which it stops
	In = 0.35, Out = 0.22, -- seconds to settle into the work, and out of it
	Range = 220, -- studs from the camera
	Kick = 0.45, -- seconds a bow's stock throws its gunner back
	Tall = 3, -- studs from the soles to the middle of a figure of ordinary height
}

local ShipHands = {}
-- what each post looks like. sails, mend and watch are the hired hands' own movements
ShipHands.JOBS = { helm = "helm", sails = "haul", port = "aim", starboard = "aim", fore = "aim", oil = "cask", mend = "mend", watch = "look" } :: { [string]: string }

type Hand = { char: Model, weight: number, down: number, x: number, z: number, work: any, seen: number }
local hands: { [number]: Hand } = {}
local kicks: { [string]: number } = {}
local frameNo = 0

local function place(ship: any, post: string): (any, any)
	if post == "mend" and ship.mending then
		local stage = ShipDeck.stage(ship.hull)
		if stage then
			return { x = stage.x, y = stage.y, z = stage.z + ShipCrew.Apart, yaw = stage.side * math.pi / 2 }, stage
		end
	end
	return Muster.post(ship.hull, post), nil
end

local function let(userId: number, hand: Hand)
	hands[userId] = nil
	local state = Layers.peek(hand.char)
	if state and state.work == hand.work then
		state.work = nil
	end
end

-- The joints of a pose as turns against the part they hang on, which is what CharacterLayers lays over a character.
local function turn(work: any, joints: any, deck: CFrame, tall: number)
	local function at(name: string): CFrame
		return (deck * joints[name]).Rotation
	end
	local hip, back = at("hip"), at("back")
	local t = work.turn
	t.R, t.W, t.N = hip, hip:Inverse() * back, back:Inverse() * at("head")
	work.shift = (deck * joints.hip).Position - Vector3.new(0, 3 * tall, 0)
	for _, s in { "R", "L" } do
		local upper, lower, thigh, shin = at("UpperArm" .. s), at("LowerArm" .. s), at("UpperLeg" .. s), at("LowerLeg" .. s)
		t[s .. "S"], t[s .. "E"], t[s .. "W"] = back:Inverse() * upper, upper:Inverse() * lower, CFrame.identity
		t[s .. "H"], t[s .. "K"], t[s .. "A"] = hip:Inverse() * thigh, thigh:Inverse() * shin, shin:Inverse() * at("Foot" .. s)
	end
end

local function one(ship: any, id: number, post: string, userId: number, now: number, dt: number, eye: Vector3): boolean
	local other = Players:GetPlayerByUserId(userId)
	local char = other and other.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local p, stage = place(ship, post)
	if not char or not root or not p or (root.Position - eye).Magnitude > CFG.Range or char:GetAttribute("SeaSwim") then
		return false
	end
	local hand = hands[userId]
	if hand and hand.char ~= char then
		let(userId, hand)
		hand = nil :: any
	end
	local pose = ship.predict.pose
	local at = root.Position
	local x, _, z = ShipSim.toShip(pose, at.X, at.Y, at.Z)
	if not hand then
		hand = { char = char, weight = 0, down = 0, x = x, z = z, work = { turn = {}, shift = Vector3.zero, weight = 0 }, seen = 0 }
		hands[userId] = hand
	end
	local speed = math.sqrt((x - hand.x) ^ 2 + (z - hand.z) ^ 2) / math.max(dt, 1 / 240)
	hand.x, hand.z, hand.seen = x, z, frameNo
	local on = (x - p.x) ^ 2 + (z - p.z) ^ 2 < CFG.Near ^ 2 and speed < CFG.Still and not ship.sinkingAt
	hand.weight = math.clamp(hand.weight + (on and dt / CFG.In or -dt / CFG.Out), 0, 1)
	local state = Layers.get(char)
	if hand.weight <= 0 then
		if state.work == hand.work then
			state.work = nil
		end
		return true
	end
	local job = ShipHands.JOBS[post]
	local hum = char:FindFirstChildOfClass("Humanoid")
	if post == "mend" and not ship.mending then
		job = "stand"
	end
	local phase = ShipCrew.phase(ship.hull, post)
	local grip = nil
	if post == "helm" then
		job = ShipCrew.steering(ship.hull)
		local tall = (hum and hum.HipHeight > 0 and root.Size.Y / 2 + hum.HipHeight or CFG.Tall) / 3
		grip = ShipDeck.grip(ship.hull, p, tall, tall, now, ship.predict.sim.sail, ship.predict.sim.rudder)
	end
	local what = SailorPose.at(job, now, phase, grip)
	if job == "aim" then
		local since = now - (kicks[id .. post] or -10)
		if since < CFG.Kick then
			local k = since < 0.06 and since / 0.06 or 1 - (since - 0.06) / (CFG.Kick - 0.06)
			what = SailorPose.mix(what, SailorPose.at("kick", now, phase), k)
		end
	end
	local afraid = ShipCrew.fear(ship.crew.peril, phase, job)
	if afraid > 0 then
		what = SailorPose.mix(what, SailorPose.at("cling", now, phase, { { ship.crew.hole - p.yaw } }), afraid)
	end
	if ship.predict.input.brace and post ~= "helm" and not stage then
		hand.down = math.min(hand.down + dt / 0.16, 1)
	else
		hand.down = math.max(hand.down - dt / 0.5, 0)
	end
	if hand.down > 0 then
		local k = hand.down
		what = SailorPose.mix(what, SailorPose.at("brace", now, phase), k * k * (3 - 2 * k))
	end
	-- the body stands upright on its own two feet; the work is where the leaning deck is
	local tall = CFG.Tall
	if hum and hum.HipHeight > 0 then
		tall = root.Size.Y / 2 + hum.HipHeight
	end
	tall /= 3
	local wx, wy, wz = ShipSim.toWorld(pose, p.x, p.y, p.z)
	local ship0 = CFrame.new(wx, wy, wz) * CFrame.Angles(0, pose.yaw, 0) * CFrame.Angles(pose.pitch, 0, 0) * CFrame.Angles(0, 0, pose.roll)
	local spot = ship0 * CFrame.Angles(0, p.yaw, 0)
	local up = spot:VectorToObjectSpace(Vector3.yAxis)
	local deck = (root.CFrame * CFrame.new(0, -3 * tall, 0)):Inverse() * spot
	turn(hand.work, SailorPose.joints(what, tall, tall, up.X, up.Z), deck, tall)
	hand.work.weight = hand.weight * hand.weight * (3 - 2 * hand.weight)
	state.work = hand.work
	return true
end

-- ships: every ship this client draws, by id. After the riders are on their planks and before the bodies are drawn.
function ShipHands.frame(now: number, dt: number, ships: { [number]: any })
	frameNo += 1
	local lens = workspace.CurrentCamera
	local eye = lens and lens.CFrame.Position or Vector3.zero
	for id, ship in ships do
		for post, userId in ship.crew.holds do
			if post ~= "helm" then
				one(ship, id, post, userId, now, dt, eye)
			end
		end
		local steering = ship.helm and hands[ship.helm]
		if ship.helm and ship.helm ~= 0 and not (steering and steering.seen == frameNo) then -- the wheel's news may lag behind the posts': one body, one post
			one(ship, id, "helm", ship.helm, now, dt, eye)
		end
	end
	for userId, hand in hands do
		if hand.seen ~= frameNo then -- gave up the post, went over the side or left
			hand.weight -= dt / CFG.Out
			hand.work.weight = math.max(hand.weight, 0)
			if hand.weight <= 0 or not hand.char.Parent then
				let(userId, hand)
			end
		end
	end
end

function ShipHands.fired(id: number, battery: string, now: number)
	kicks[id .. (battery == "swivel" and "fore" or battery)] = now
end

function ShipHands.clear()
	for userId, hand in hands do
		let(userId, hand)
	end
	table.clear(kicks)
end

return ShipHands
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
	Far = 700, FarBack = 620, -- studs from the camera at which the light version takes over, and at which she is drawn whole again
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
	local far = distance > (self.isFar and CFG.FarBack or CFG.Far)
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
	local held = if free then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
	if UserInputService.MouseBehavior ~= held then
		UserInputService.MouseBehavior = held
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
table.insert(NEW, { path = 'ReplicatedStorage.Ships.Company', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the rules of a ship's company: hands, officers and their stories, stores, dread, repairs, upgrades and parts. Pure, no instances.
-- Dependencies: CompanyData, ShipConfig.
-- Public: Company.clean(saved), .stats(c), .crew(c), .band(c), .quote(c, what, args, harbour) -> cost?, why, .apply(c, what, args, harbour), .tick(c, place, dt), .struck(c, share), .spend(c, weapon),
--   .dock(c, harbour), .see(c, place), .petition(c, now), .mendCost(c, share, sails, mast), .chapter(c, id, place), .sunk(c), .learn(fittings, items), .part(id), .load(c), .upgradeCost(c, key).
--
-- One table per character, saved as it is: numbers and short ids only. Money and items never change in here:
-- `quote` says what a thing costs, CompanyService takes it from the player, then `apply` does it. No step can half happen.

local Data = require(script.Parent:WaitForChild("CompanyData")) :: any
local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any

local R = Data.Rules
local clamp, max, min, floor, ceil = math.clamp, math.max, math.min, math.floor, math.ceil

export type Stats = { [string]: number }
export type Cost = { gold: number, items: { [string]: number } }
export type Hulk = { lv: { [string]: number }, fit: { [string]: string }, hp: number, sl: number, down: boolean, gift: Stats }
export type Officer = { ch: number, path: string?, since: number }
export type Place = { deep: number, shore: number, night: boolean, harbour: string?, beast: boolean }
export type C = {
	v: number, ship: string?, ships: { [string]: Hulk }, hands: number, offs: { [string]: Officer }, gone: { [string]: boolean }, past: { [string]: Officer },
	hold: { [string]: number }, dread: number, lamp: boolean, lost: number, sound: number, seen: { [string]: boolean },
	eat: number, burn: number, hurt: number, prayed: number, soft: number, steady: boolean, away: number,
}

local Company = {}
local VERSION = 1

---------------------------------------------------------------------- saved state

local function num(v: any, lo: number, hi: number, d: number): number
	return type(v) == "number" and v == v and clamp(v, lo, hi) or d
end

function Company.new(): C
	return {
		v = VERSION, ship = nil, ships = {}, hands = 0, offs = {}, gone = {}, past = {}, hold = { stores = 0, oil = 0, timber = 0, canvas = 0 },
		dread = 0, lamp = false, lost = 0, sound = 0, seen = {}, eat = 0, burn = 0, hurt = 0, prayed = 0, soft = 1, steady = true, away = 0,
	}
end

-- Whatever a save brings back becomes a whole, valid company. Unknown ids are dropped, never an error.
function Company.clean(raw: any): C
	local c = Company.new()
	if type(raw) ~= "table" then
		return c
	end
	for id, s in type(raw.ships) == "table" and raw.ships or {} do
		if ShipConfig.Hulls[id] and type(s) == "table" then
			local h: Hulk = { lv = {}, fit = {}, hp = num(s.hp, 0, 1, 1), sl = num(s.sl, 0, 1, 1), down = s.down == true, gift = {} }
			for key, up in ShipConfig.Upgrades :: any do
				h.lv[key] = floor(num(type(s.lv) == "table" and s.lv[key], 0, up.levels, 0))
			end
			for slot, part in type(s.fit) == "table" and s.fit or {} do
				if type(part) == "string" and table.find(ShipConfig.Slots, slot) then
					h.fit[slot] = part -- parts of other systems may not be loaded yet, so the id is kept as it is
				end
			end
			for stat, by in type(s.gift) == "table" and s.gift or {} do
				if type(by) == "number" then
					h.gift[stat] = clamp(by, 0.5, 1.5)
				end
			end
			c.ships[id] = h
		end
	end
	c.ship = type(raw.ship) == "string" and c.ships[raw.ship] and raw.ship or next(c.ships)
	for _, field in { "offs", "past" } do
		for id, o in type(raw[field]) == "table" and raw[field] or {} do
			if Data.Officers[id] and type(o) == "table" then
				(c :: any)[field][id] = { ch = floor(num(o.ch, 0, #Data.Officers[id].chapters, 0)), path = (o.path == "a" or o.path == "b") and o.path or nil, since = num(o.since, 0, 1e6, 0) }
			end
		end
	end
	for id in type(raw.gone) == "table" and raw.gone or {} do
		if Data.Officers[id] then
			c.gone[id] = true
		end
	end
	for id in c.hold do
		c.hold[id] = floor(num(type(raw.hold) == "table" and raw.hold[id], 0, 999, 0))
	end
	for name, on in type(raw.seen) == "table" and raw.seen or {} do
		if type(name) == "string" and #name < 40 and on then
			c.seen[name] = true
		end
	end
	c.dread, c.lamp = num(raw.dread, 0, 100, 0), raw.lamp == true
	c.lost, c.sound = floor(num(raw.lost, 0, 999, 0)), floor(num(raw.sound, 0, 1e6, 0))
	c.eat, c.burn, c.hurt = num(raw.eat, 0, 1, 0), num(raw.burn, 0, 1, 0), num(raw.hurt, 0, 1, 0)
	c.prayed, c.soft, c.steady, c.away = num(raw.prayed, 0, 1e12, 0), num(raw.soft, 0.3, 1, 1), raw.steady ~= false, num(raw.away, 0, 1e6, 0)
	c.hands = floor(num(raw.hands, 0, Company.quarters(c), 0))
	return c
end

function Company.hulk(c: C): Hulk?
	return c.ship and c.ships[c.ship] or nil
end

function Company.quarters(c: C): number
	return c.ship and Data.Ships[c.ship].hands or 0
end

function Company.room(c: C): number
	return c.ship and Data.Ships[c.ship].hold or 0
end

function Company.load(c: C): number
	local n = 0
	for _, k in c.hold do
		n += k
	end
	return n
end

---------------------------------------------------------------------- parts and officers

local foreign: { [string]: any } = {}

-- The great parts of the leviathans: { [itemId] = { slot, stats, from } } and their names from ItemData.
function Company.learn(fittings: any, items: any)
	for id, f in fittings or {} do
		local def = items and items[id] or {}
		foreign[id] = { name = def.name or id, slot = f.slot, stats = f.stats, note = f.note, desc = def.desc or "", great = true, from = f.from, yard = "sirens_end" }
	end
end

function Company.part(id: string?): any
	return id and ((Data.Parts :: any)[id] or foreign[id]) or nil
end

function Company.greatParts(): { [string]: any }
	return foreign
end

function Company.officerAt(c: C, post: string): string?
	for id in c.offs do
		if Data.Officers[id].post == post then
			return id
		end
	end
	return nil
end

local function officerStats(c: C, id: string): Stats
	local def, o = Data.Officers[id], c.offs[id]
	return o.path and (def.paths :: any)[o.path].stats or def.stats
end
Company.officerStats = officerStats

local function fold(into: Stats, by: Stats?)
	for stat, k in by or {} do
		into[stat] = (into[stat] or 1) * k
	end
end

-- Everything that is bolted on, built in or signed on, as multipliers: ShipConfig.Stats and CompanyData.CompanyStats together.
-- The ids of the parts on the ship, for those who draw it.
function Company.fitted(c: C): { string }
	local out = {}
	local h = Company.hulk(c)
	for _, slot in ShipConfig.Slots do
		if h and h.fit[slot] then
			table.insert(out, h.fit[slot])
		end
	end
	return out
end

function Company.stats(c: C): Stats
	local out: Stats = {}
	local h = Company.hulk(c)
	if h then
		for key, up in ShipConfig.Upgrades :: any do
			local lv = h.lv[key] or 0
			if lv > 0 then
				out[up.field] = (out[up.field] or 1) * (1 + up.per * lv)
			end
		end
		for _, id in h.fit do
			local p = Company.part(id)
			fold(out, p and p.stats)
		end
		fold(out, h.gift)
	end
	for id in c.offs do
		fold(out, officerStats(c, id))
	end
	return out
end

-- What the state of the crew does to the ship just now. Changes at sea, so it stands apart from stats().
function Company.crew(c: C, out: Stats?): Stats
	local o: Stats = out or {}
	local quarters = max(1, Company.quarters(c))
	local short = clamp(1 - c.hands / quarters / R.HalfCrew, 0, 1) -- 0 with half her hands or more, 1 with nobody
	local band = Data.Bands[Company.band(c)]
	local full = Company.room(c) > 0 and Company.load(c) / Company.room(c) or 0
	local slow = (1 - (1 - R.HalfSpeed) * short)
	o.speed = slow * (1 - R.LoadSlow * full)
	o.accel = slow
	o.short, o.reloadBand = slow, band.reload -- the parts of it that a player at a post makes good (Muster.effects)
	o.turn = band.turn
	o.reload = (1 + R.HalfReload * short) * band.reload
	o.brace = band.brace
	o.load = full -- not a multiplier: 0 to 1, how full the hold is
	return o
end

function Company.band(c: C): number
	local at = 1
	for i, b in Data.Bands do
		if c.dread >= b.from then
			at = i
		end
	end
	return at
end

---------------------------------------------------------------------- what things cost

local function cost(gold: number, items: { [string]: number }?): Cost
	return { gold = max(0, ceil(gold)), items = items and table.clone(items) or {} }
end

function Company.upgradeCost(c: C, key: string): (Cost?, string?)
	local h, up = Company.hulk(c), (ShipConfig.Upgrades :: any)[key]
	if not h or not up then
		return nil, "You have no ship."
	end
	local lv = (h.lv[key] or 0) + 1
	if lv > up.levels then
		return nil, "There is nothing left to improve."
	end
	local tier = ShipConfig.hull(c.ship :: string).tier
	local items = {}
	for _, id in up.parts do
		items[id] = R.UpgradeParts * lv
	end
	if lv == up.levels then
		items[up.last] = 1
	end
	return cost(R.UpgradeGold * tier * lv, items), nil
end

function Company.yardRepair(c: C, harbour: string): number
	local h = Company.hulk(c)
	if not h then
		return 0
	end
	local hull = ShipConfig.hull(c.ship :: string)
	return ceil(((1 - h.hp) * hull.hullHealth + (1 - h.sl) * hull.sailHealth * 0.5) * R.YardGold * Data.Harbours[harbour].repair)
end

-- Is the next chapter of an officer's story open here? Returns whether, what is missing, and the chapter.
function Company.chapter(c: C, id: string, place: Place?): (boolean, string?, any)
	local def, o = Data.Officers[id], c.offs[id]
	if not def or not o then
		return false, "Not aboard.", nil
	end
	local ch = def.chapters[o.ch + 1]
	if not ch then
		return false, nil, nil
	end
	local n = ch.need
	if n.soundings and c.sound - o.since < n.soundings then
		return false, ch.asks, ch
	elseif n.harbour and (not place or place.harbour ~= n.harbour) then
		return false, ch.asks, ch
	elseif n.deep and (not place or place.deep < 0.5) then
		return false, ch.asks, ch
	end
	return true, nil, ch
end

type Deal = { quote: (C, any, string?, Place?) -> (Cost?, string?), apply: (C, any, string?) -> string? }
local Deals: { [string]: Deal } = {}

local function harbourOf(id: string?): any
	return id and Data.Harbours[id] or nil
end

Deals.buyShip = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h = harbourOf(at)
		if not h or not table.find(h.hulls, a.id) then
			return nil, "She is not built here."
		elseif c.ships[a.id] then
			return nil, "You own one already."
		end
		local s = Data.Ships[a.id]
		return cost(s.gold, s.items), nil
	end,
	apply = function(c: C, a: any): string?
		local lv = {}
		for key in ShipConfig.Upgrades :: any do
			lv[key] = 0
		end
		c.ships[a.id] = { lv = lv, fit = {}, hp = 1, sl = 1, down = false, gift = {} }
		c.ship = c.ship or a.id
		return ShipConfig.hull(a.id).name .. " is yours."
	end,
}

Deals.pickShip = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		if not harbourOf(at) or not c.ships[a.id] or c.ship == a.id then
			return nil, "Not that one."
		elseif Company.load(c) > Data.Ships[a.id].hold then
			return nil, "Her hold is too small for what you carry."
		end
		return cost(0), nil
	end,
	apply = function(c: C, a: any): string?
		c.ship = a.id
		c.hands = min(c.hands, Company.quarters(c)) -- the rest stay ashore, paid
		return nil
	end,
}

Deals.raise = {
	quote = function(c: C, _a: any, at: string?, _place: Place?): (Cost?, string?)
		local h = Company.hulk(c)
		if not harbourOf(at) or not h or not h.down then
			return nil, "She is afloat."
		end
		return cost(Data.Ships[c.ship :: string].gold * R.Raise), nil
	end,
	apply = function(c: C, _a: any): string?
		local h = Company.hulk(c) :: Hulk
		h.down, h.hp, h.sl = false, 0.6, 0.6
		return "She is afloat again, and she remembers it."
	end,
}

Deals.repair = {
	quote = function(c: C, _a: any, at: string?, _place: Place?): (Cost?, string?)
		local h = Company.hulk(c)
		if not harbourOf(at) or not h then
			return nil, "No yard here."
		elseif h.down then
			return nil, "She lies on the bottom. Raise her first."
		elseif h.hp >= 1 and h.sl >= 1 then
			return nil, "She is whole."
		end
		return cost(Company.yardRepair(c, at :: string)), nil
	end,
	apply = function(c: C, _a: any): string?
		local h = Company.hulk(c) :: Hulk
		h.hp, h.sl = 1, 1
		return "She is whole again."
	end,
}

Deals.upgrade = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h, up = harbourOf(at), (ShipConfig.Upgrades :: any)[a.key]
		local price, why = Company.upgradeCost(c, a.key)
		if not price or not h or not up then
			return nil, why or "No yard here."
		end
		local lv = (Company.hulk(c) :: Hulk).lv[a.key] + 1
		if lv == up.levels and not h.bone then
			return nil, "Only the bone-shipwrights of Siren's End work leviathan bone."
		elseif lv > h.levels then
			return nil, "Beyond this yard. Try a bigger one."
		end
		return price, nil
	end,
	apply = function(c: C, a: any): string?
		local h = Company.hulk(c) :: Hulk
		h.lv[a.key] += 1
		return nil
	end,
}

-- a.id: an item the player carries. The old part goes back into the pack (the service does that from what quote returned).
Deals.fit = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h, p = Company.hulk(c), Company.part(a.id)
		if not harbourOf(at) or not h or not p then
			return nil, "No yard here."
		elseif p.great and not Data.Harbours[at :: string].bone then
			return nil, "Only the bone-shipwrights of Siren's End fit such a part."
		elseif h.fit[p.slot] == a.id then
			return nil, "She carries it already."
		end
		return cost(0, { [a.id] = 1 }), nil
	end,
	apply = function(c: C, a: any): string?
		local h, p = Company.hulk(c) :: Hulk, Company.part(a.id)
		local old = h.fit[p.slot]
		h.fit[p.slot] = a.id
		return old and "give:" .. old or nil
	end,
}

Deals.unfit = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h = Company.hulk(c)
		if not harbourOf(at) or not h or not h.fit[a.slot] then
			return nil, "Nothing is fitted there."
		end
		return cost(0), nil
	end,
	apply = function(c: C, a: any): string?
		local h = Company.hulk(c) :: Hulk
		local old = h.fit[a.slot]
		h.fit[a.slot] = nil
		return "give:" .. old
	end,
}

Deals.buyPart = {
	quote = function(_c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local p = (Data.Parts :: any)[a.id]
		if not p or not harbourOf(at) or p.yard ~= at then
			return nil, "Not made here."
		end
		return cost(p.cost.gold, p.cost.items), nil
	end,
	apply = function(_c: C, a: any): string?
		return "give:" .. a.id
	end,
}

local function count(n: any): number?
	return type(n) == "number" and n == floor(n) and n >= 1 and n <= 99 and n or nil
end

Deals.buy = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h, n = harbourOf(at), count(a.n)
		if not h or not n or not Data.Goods[a.id] or not c.ship then
			return nil, "Not sold here."
		elseif Company.load(c) + n > Company.room(c) then
			return nil, "The hold is full."
		end
		return cost(h.prices[a.id] * n), nil
	end,
	apply = function(c: C, a: any): string?
		c.hold[a.id] += a.n
		return nil
	end,
}

-- from the pack into the hold: whale oil fills several flasks
Deals.stow = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local g = Data.Goods[a.id]
		if not harbourOf(at) or not g or not g.item or not c.ship then
			return nil, "That does not go into the hold."
		elseif Company.load(c) + g.per > Company.room(c) then
			return nil, "The hold is full."
		end
		return cost(0, { [g.item] = 1 }), nil
	end,
	apply = function(c: C, a: any): string?
		c.hold[a.id] += Data.Goods[a.id].per
		return nil
	end,
}

-- over the side, to make room; works at sea as well
Deals.drop = {
	quote = function(c: C, a: any, _at: string?, _place: Place?): (Cost?, string?)
		if not Data.Goods[a.id] or c.hold[a.id] < (count(a.n) or 1e9) then
			return nil, "You have none."
		end
		return cost(0), nil
	end,
	apply = function(c: C, a: any): string?
		c.hold[a.id] -= a.n
		return nil
	end,
}

Deals.hands = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h, n = harbourOf(at), count(a.n)
		if not h or not n or not c.ship then
			return nil, "Nobody signs on here."
		elseif c.hands + n > Company.quarters(c) then
			return nil, "There are no more berths."
		end
		return cost(h.hand * n), nil
	end,
	apply = function(c: C, a: any): string?
		c.hands += a.n
		return nil
	end,
}

Deals.hire = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local def = Data.Officers[a.id]
		if not def or def.harbour ~= at then
			return nil, "Not here."
		elseif c.gone[a.id] or c.offs[a.id] then
			return nil, "Already spoken for."
		elseif not c.ship then
			return nil, "\"Officer of what?\""
		elseif Company.officerAt(c, def.post) then
			return nil, "That post is taken."
		end
		local n = 0
		for _ in c.offs do
			n += 1
		end
		if n >= Data.Ships[c.ship].posts then
			return nil, "No cabin left on this ship."
		end
		return cost(def.fee), nil
	end,
	apply = function(c: C, a: any): string?
		c.offs[a.id] = c.past[a.id] or { ch = 0, path = nil, since = c.sound }
		c.past[a.id] = nil
		return Data.Officers[a.id].name .. " comes aboard."
	end,
}

-- An officer put ashore waits where you met. The story keeps its place; only the fee is asked again.
Deals.dismiss = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		if not harbourOf(at) or not c.offs[a.id] then
			return nil, "Not here."
		end
		return cost(0), nil
	end,
	apply = function(c: C, a: any): string?
		c.past[a.id] = c.offs[a.id]
		c.offs[a.id] = nil
		return nil
	end,
}

Deals.story = {
	quote = function(c: C, a: any, _at: string?, place: Place?): (Cost?, string?)
		local open, why, ch = Company.chapter(c, a.id, place)
		if not open then
			return nil, why or "Nothing more to tell."
		end
		return cost(ch.need.gold or 0, ch.need.items), nil
	end,
	apply = function(c: C, a: any): string?
		local o = c.offs[a.id]
		o.ch += 1
		o.since = c.sound
		return nil
	end,
}

Deals.choose = {
	quote = function(c: C, a: any, _at: string?, _place: Place?): (Cost?, string?)
		local o = c.offs[a.id]
		if not o or o.path or o.ch < #Data.Officers[a.id].chapters or (a.path ~= "a" and a.path ~= "b") then
			return nil, "Not yet."
		end
		return cost(0), nil
	end,
	apply = function(c: C, a: any): string?
		local path = (Data.Officers[a.id].paths :: any)[a.path]
		c.offs[a.id].path = a.path
		if path.leaves then
			c.offs[a.id] = nil
			c.gone[a.id] = true
			local h = Company.hulk(c)
			if h then
				fold(h.gift, path.keeps)
			end
		end
		return nil
	end,
}

Deals.funeral = {
	quote = function(c: C, _a: any, at: string?, _place: Place?): (Cost?, string?)
		local h = harbourOf(at)
		if not h or not h.funeral then
			return nil, "Nobody here would raise their voice."
		elseif c.lost < 1 then
			return nil, "Nobody to mourn."
		end
		return cost(R.FuneralGold * c.lost), nil
	end,
	apply = function(c: C, _a: any): string?
		c.lost, c.dread, c.soft = 0, 0, min(c.soft, R.FuneralDread)
		return "Their names are read until dark. The whole pier answers."
	end,
}

Deals.lamp = {
	quote = function(c: C, _a: any, _at: string?, _place: Place?): (Cost?, string?)
		if not c.lamp and c.hold.oil < 1 then
			return nil, "There is no oil for it."
		end
		return cost(0), nil
	end,
	apply = function(c: C, _a: any): string?
		c.lamp = not c.lamp
		return nil
	end,
}

-- harbour: the id of the pier the captain stands at, or nil at sea. Only story, choose, lamp and drop work out there.
function Company.quote(c: C, what: string, args: any, harbour: string?, place: Place?): (Cost?, string?)
	local d = Deals[what]
	if not d or type(args) ~= "table" then
		return nil, "Not possible."
	end
	return d.quote(c, args, harbour, place)
end

-- Only after quote said yes and the price was paid. Returns a line to show, or "give:<itemId>".
function Company.apply(c: C, what: string, args: any, harbour: string?): string?
	return Deals[what].apply(c, args, harbour)
end

---------------------------------------------------------------------- at sea

-- How fast dread moves here, per minute, and why (for the screen: the one strongest reason).
function Company.dreadRate(c: C, at: Place, stats: Stats): (number, string)
	if at.harbour then
		return R.Harbour, "In harbour"
	end
	local up, why = 0, ""
	if at.shore < R.Shelf and not at.beast then
		up = R.Coast
		why = "Land in sight"
	else
		local dark = R.Deep * at.deep + (at.night and R.Night or 0)
		local lit = c.lamp and c.hold.oil > 0
		up = dark * (lit and R.Lit or 1)
		why = at.night and (lit and "Night, by lantern" or "Night, and no light") or at.deep > 0.3 and "Deep water" or "Open sea"
	end
	if at.beast then
		up += R.Beast
		why = "Something is beside the ship"
	end
	if c.hold.stores < 1 and c.hands > 0 then
		up = max(up, 0) + R.Hungry
		why = at.beast and why or "The stores are gone"
	end
	if c.hands < Company.quarters(c) * R.HalfCrew and up > 0 then
		up += R.Short
	end
	return up > 0 and up * (stats.dread or 1) * c.soft or up, why
end

-- Moves dread and says what follows from it: { kind, ... } records in `out`.
function Company.addDread(c: C, by: number, out: { any })
	local was = Company.band(c)
	c.dread = clamp(c.dread + by, 0, R.Break)
	local now = Company.band(c)
	if now > was then
		table.insert(out, { kind = "band", band = now })
	elseif now < was then
		table.insert(out, { kind = "calmer", band = now })
	end
	if c.dread < R.Break then
		return
	end
	local mate = Company.officerAt(c, "mate")
	local o = mate and c.offs[mate]
	if c.steady and o and (o.path or o.ch >= 2) then
		-- a mate who has told you most of the story stands between you and them, once a voyage
		c.steady, c.dread = false, R.Break - R.Steady
		table.insert(out, { kind = "steadied", officer = mate })
		return
	end
	local left = ceil(c.hands * R.BreakHands)
	c.hands -= left
	c.dread = R.AfterBreak
	table.insert(out, { kind = "break", hands = left, seconds = R.BreakSeconds })
end

-- One beat of the clock (about once a second) while the ship is out. Returns what the crew has to say about it.
function Company.tick(c: C, at: Place, dt: number, stats: Stats): { any }
	local out: { any } = {}
	local m = dt / 60
	if not at.harbour then
		c.away += dt
		if c.hands > 0 and c.hold.stores > 0 then
			c.eat += c.hands * R.StoresPerHand * (stats.stores or 1) * m
			while c.eat >= 1 and c.hold.stores > 0 do
				c.eat -= 1
				c.hold.stores -= 1
				if c.hold.stores == 0 then
					table.insert(out, { kind = "hungry" })
				elseif c.hold.stores == 3 then
					table.insert(out, { kind = "low", good = "stores" })
				end
			end
		end
		if c.lamp then
			c.burn += R.Lamp * (stats.lamp or 1) * m
			while c.burn >= 1 and c.hold.oil > 0 do
				c.burn -= 1
				c.hold.oil -= 1
			end
			if c.hold.oil <= 0 then
				c.lamp, c.burn = false, 0
				table.insert(out, { kind = "dark" })
			end
		end
	end
	Company.addDread(c, (Company.dreadRate(c, at, stats)) * m, out)
	return out
end

-- A blow took `share` of the whole hull (after bracing). Some of the hands go with it. Returns how many.
function Company.struck(c: C, share: number, stats: Stats, out: { any }): number
	c.hurt += Company.quarters(c) * R.Losses * min(share, 1) * (stats.losses or 1)
	local n = min(floor(c.hurt), c.hands)
	c.hurt -= floor(c.hurt)
	if n > 0 then
		c.hands -= n
		c.lost += n
		table.insert(out, { kind = "lost", hands = n })
		Company.addDread(c, n * R.Lost * (stats.dread or 1), out)
	end
	return n
end

-- Oil for one volley. false: there is not enough.
function Company.spend(c: C, weapon: string, stats: Stats): boolean
	local need = (R.Spend :: any)[weapon]
	if not need then
		return true
	end
	local n = max(1, math.round(need * (stats.oil or 1)))
	if c.hold.oil < n then
		return false
	end
	c.hold.oil -= n
	return true
end

-- The Sailor's Petition: coin, fish and name. The coin comes from the pack (the service takes it), the fish from the stores.
function Company.petition(c: C, now: number): (boolean, string?)
	if now - c.prayed < R.PetitionEvery then
		return false, ("She has your name already. Wait %d minutes."):format(ceil((R.PetitionEvery - (now - c.prayed)) / 60))
	elseif c.hold.stores < 1 then
		return false, "There is no fish left to give."
	end
	return true, nil
end

function Company.petitioned(c: C, now: number, stats: Stats, out: { any })
	c.prayed = now
	c.hold.stores -= 1
	c.soft = min(c.soft, R.PetitionSea)
	Company.addDread(c, R.PetitionDread * (stats.calm or 1), out)
end

-- One step of repairs at sea. hull, sails: shares left; mast: does it stand. Returns what it takes, or nil and why.
function Company.mendCost(c: C, hull: number, sails: number, mast: boolean, stats: Stats, manned: boolean?): ({ timber: number, canvas: number, hull: number, sails: number, mast: boolean }?, string?)
	if c.hands < 1 and not manned then
		return nil, "There is nobody to do it."
	end
	local ready = hull >= ShipConfig.Combat.MastHealth + 0.02 and sails >= ShipConfig.Combat.MastSails + 0.02
	local t = max(1, math.round(R.MastTimber * (stats.timber or 1)))
	if not mast and ready and c.hold.timber >= t and c.hold.canvas >= R.MastCanvas then
		return { timber = t, canvas = R.MastCanvas, hull = 0, sails = 0, mast = true }, nil
	end
	if hull < R.MendMost and c.hold.timber > 0 then
		return { timber = R.MendTimber * (stats.timber or 1), canvas = 0, hull = min(R.MendShare, R.MendMost - hull), sails = 0, mast = false }, nil
	elseif sails < R.MendMost and c.hold.canvas > 0 then
		return { timber = 0, canvas = 1, hull = 0, sails = min(R.MendShare * 2, R.MendMost - sails), mast = false }, nil
	elseif not mast and ready then
		return nil, ("A new mast takes %d timber and %d sailcloth."):format(t, R.MastCanvas)
	elseif hull >= R.MendMost and sails >= R.MendMost then
		return nil, "The rest needs a yard."
	end
	return nil, hull < R.MendMost and "There is no timber left." or "There is no sailcloth left."
end

-- Hands work faster when there are more of them.
-- manned: a player stands at the repairs, which is worth all the hands who would
function Company.mendSeconds(c: C, manned: boolean?): number
	return manned and R.MendSeconds or R.MendSeconds / clamp(c.hands / max(1, Company.quarters(c)), 0.35, 1)
end

---------------------------------------------------------------------- coming home

-- A place on the chart or a harbour seen for the first time. Officers count these.
function Company.see(c: C, place: string): boolean
	if c.seen[place] then
		return false
	end
	c.seen[place] = true
	c.sound += 1
	return true
end

function Company.wages(c: C): number
	local n = c.hands * R.Wage
	for _ in c.offs do
		n += R.OfficerWage
	end
	return n
end

-- Tied up after a voyage. paid: could the captain pay. Unpaid, half the hands walk down the pier.
function Company.dock(c: C, paid: boolean): number
	c.steady, c.away = true, 0
	c.soft = min(1, c.soft < 1 and c.dread < 25 and 1 or c.soft)
	if paid then
		return 0
	end
	local left = ceil(c.hands / 2)
	c.hands -= left
	return left
end

-- She went down. The hold is lost, half the hands, never an officer: they are hard to drown. Hull upgrades and parts stay with the wreck and come up with it.
function Company.sunk(c: C)
	local h = Company.hulk(c)
	if not h then
		return
	end
	local gone = floor(c.hands * R.SunkHands)
	c.hands -= gone
	c.lost += gone
	for id in c.hold do
		c.hold[id] = 0
	end
	h.down, h.hp, h.sl, c.lamp = true, 0, 0, false
	c.dread = max(c.dread, 50)
end

-- The air as frightened people see it: what to add to the fog at this hour, or nil. lit: the lantern burns and has oil.
function Company.mood(dread: number, lit: boolean, clock: number): { Density: number, Haze: number, Tint: number }?
	local M = Data.Mood
	local dark = max(clamp((clock - M.Dusk[1]) / (M.Dusk[2] - M.Dusk[1]), 0, 1), clock < 12 and 1 - clamp((clock - M.Dawn[1]) / (M.Dawn[2] - M.Dawn[1]), 0, 1) or 0)
	local k = dark * clamp((dread - M.From) / (M.Full - M.From), 0, 1)
	if k < 0.02 then
		return nil
	end
	local most = lit and M.Lit or M.Dark
	return { Density = most.Density * k, Haze = most.Haze * k, Tint = most.Tint * k }
end

return Company
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.ShipItems', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: ship materials and ship parts in ItemData's shape, so the pack, the F2 menu and GiveItem know them.
-- Dependencies: CompanyData. ItemData merges .Items (patch marker [ElysiumShips]).
-- Public: .Items { [itemId] = def }.

local Data = require(script.Parent:WaitForChild("CompanyData")) :: any

local M = { Items = {} :: { [string]: any } }

for id, d in Data.Items do
	local def = table.clone(d)
	def.iconColor, def.color = Color3.fromHex(d.color), nil
	M.Items[id] = def
end
for id, p in Data.Parts :: any do
	M.Items[id] = {
		name = p.name, kind = "material", rarity = p.rarity, stack = 1, weight = 20, icon = p.icon, iconColor = Color3.fromHex(p.color),
		caption = "Ship part", desc = p.desc .. " " .. p.note .. ".",
	}
end

return M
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

local function action(name: string, state: Enum.UserInputState, _input: InputObject?): Enum.ContextActionResult
	if not post then
		return PASS
	elseif client.reading() then
		return PASS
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

local function promptOf(ship: any)
	near = nil
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then
		return show(nil, "", {})
	end
	local x, _, z = ShipSim.toShip(ship.predict.pose, r.Position.X, r.Position.Y, r.Position.Z)
	local place = Muster.nearest(ship.hull, x, z, Muster.Rules.Reach)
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
table.insert(NEW, { path = 'ReplicatedStorage.Ships.MusterClient', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the crew of players in the ship's book (who stands where, ranks, sending somebody to a post) and the card of whoever asks to sign on.
-- Dependencies: ReplicatedStorage.Ships (Muster, ShipClient, ShipStation), ElysiumUI.
-- Public: MusterClient.start(), .page(body, kit), .any() -> boolean (is there a roll to show).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ships = script.Parent :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local ShipClient = require(Ships:WaitForChild("ShipClient")) :: any
local ShipStation = require(Ships:WaitForChild("ShipStation")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local C = UI.Color
local U, off, V2 = UDim2.new, UDim2.fromOffset, Vector2.new
local ROW, RIGHT = Enum.FillDirection.Horizontal, Enum.TextXAlignment.Right
local WAIT = 40 -- seconds the card stands: a little less than the question lives on the server

local MusterClient = {}
local picked: number? = nil -- the sailor being sent to a post
local card: any
local asking: { { id: number, name: string, till: number } } = {}

function MusterClient.any(): boolean
	return ShipStation.muster() ~= nil
end

local function who(userId: number): string
	for _, s in ShipStation.muster().roll do
		if s.id == userId then
			return s.id == Players.LocalPlayer.UserId and "You" or s.name
		end
	end
	return "Somebody"
end

---------------------------------------------------------------------- the page

-- kit: { column, scroller, wrap, render } of CompanyClient, so both write the same book.
function MusterClient.page(body: any, kit: any)
	local m = ShipStation.muster()
	local ship = ShipClient.ship()
	if not m or not ship then
		kit.wrap("Lede", "Posts are filled at sea. Go aboard with your people first.", kit.column(body, off(0, 20), U(1, 0, 0, 0), 8), 1)
		return
	end
	local rank = ShipStation.rank()
	local captain, commands = rank == "captain", rank == "captain" or rank == "mate"
	local left = kit.column(body, off(0, 0), off(392, 640), 6)
	UI.text("Eyebrow", picked and who(picked) .. " goes to" or "Posts", { LayoutOrder = 0, Parent = left })
	for i, id in Muster.Order do
		local def = Muster.Posts[id]
		if Muster.post(ship.hull, id) then
			local holder = m.at[id]
			local row = UI.panel({ Size = U(1, 0, 0, 56), LayoutOrder = i, Parent = left }, { raised = holder ~= nil })
			UI.text("CardTitle", def.name, { Position = off(12, 8), Size = off(150, 20), Parent = row })
			UI.text("Small", holder and who(holder) or def.hired, { Position = off(12, 30), Size = off(230, 18), TextColor3 = holder and C.Ink or C.InkFaint, Parent = row })
			if picked and id ~= "helm" and not holder then
				UI.button("Send", function()
					ShipClient.send("call", picked, id)
					picked = nil
					kit.render()
				end, { Position = U(1, -92, 0, 11), Size = off(80, 34), Parent = row })
			elseif holder then
				UI.text("Flag", holder == Players.LocalPlayer.UserId and "Your post" or "Held", { Position = U(1, -112, 0, 0), Size = off(100, 56), TextXAlignment = RIGHT, TextColor3 = C.InkSoft, Parent = row })
			end
		end
	end
	local right = kit.scroller(body, off(412, 0), U(1, -412, 1, 0), 8)
	UI.text("Eyebrow", "On the roll", { LayoutOrder = 0, Parent = right })
	for i, s in m.roll do
		local mine = s.id == Players.LocalPlayer.UserId
		local tools = captain and not mine or mine and not captain
		local row = UI.panel({ Size = U(1, -8, 0, commands and not mine and 96 or tools and 96 or 52), LayoutOrder = i, Parent = right }, { raised = true })
		UI.text("CardTitle", s.name, { Position = off(12, 8), Size = U(1, -110, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		UI.text("Flag", Muster.Ranks[s.rank], { Position = U(1, -102, 0, 8), Size = off(90, 20), TextXAlignment = RIGHT, TextColor3 = C.InkSoft, Parent = row })
		UI.text("Small", s.rank == "captain" and "Two shares, and pays for the ship" or "One share of what she takes", { Position = off(12, 28), Size = U(1, -24, 0, 18), Parent = row })
		local buttons = UI.new("Frame", { BackgroundTransparency = 1, Position = off(12, 54), Size = U(1, -24, 0, 32), Parent = row })
		UI.list(buttons, 6, ROW)
		if commands and not mine then
			UI.button(picked == s.id and "Never mind" or "Send", function()
				picked = picked ~= s.id and s.id or nil
				kit.render()
			end, { Size = off(picked == s.id and 104 or 64, 32), Parent = buttons })
		end
		if captain and not mine then
			UI.button(s.rank == "mate" and "Crew" or "Mate", function()
				ShipClient.send("rank", s.id, s.rank == "mate" and "hand" or "mate")
			end, { Size = off(68, 32), Parent = buttons })
		end
		if tools then
			UI.button(mine and "Leave the crew" or "Strike off", function()
				ShipClient.send("dismiss", s.id)
			end, { Size = off(mine and 136 or 96, 32), Parent = buttons })
		end
	end
	for i, a in commands and m.asks or {} do
		local row = UI.panel({ Size = U(1, -8, 0, 88), LayoutOrder = 100 + i, Parent = right }, { raised = true })
		UI.text("CardTitle", a.name .. " asks to sign on", { Position = off(12, 8), Size = U(1, -24, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		local buttons = UI.new("Frame", { BackgroundTransparency = 1, Position = off(12, 42), Size = U(1, -24, 0, 34), Parent = row })
		UI.list(buttons, 6, ROW)
		UI.button("Take them on", function()
			ShipClient.send("answer", a.id, true)
		end, { Size = off(128, 34), Parent = buttons }, "primary")
		UI.button("Not today", function()
			ShipClient.send("answer", a.id, false)
		end, { Size = off(104, 34), Parent = buttons })
	end
	if #m.roll == 1 and #m.asks == 0 and captain then
		kit.wrap("Small", "Friends who come aboard can sign on at any post. The hands there step aside for them, and step back in when they go.", right, 90)
	end
end

---------------------------------------------------------------------- the card at the edge of the screen

local function showCard()
	local a = asking[1]
	card.gui.Enabled = a ~= nil
	if a then
		card.title.Text = a.name .. " asks to sign on"
	end
end

local function answer(yes: boolean)
	local a = table.remove(asking, 1)
	if a then
		ShipClient.send("answer", a.id, yes)
	end
	showCard()
end

local function buildCard()
	local screen, gui = UI.screen("ShipSigning", 7)
	local box = UI.panel({ Name = "Signing", AnchorPoint = V2(1, 0.5), Position = U(1, -UI.Size.HudMargin, 0.5, 0), Size = off(300, 116), Parent = screen }, { plate = true })
	UI.padding(box, 14, 16)
	local title = UI.text("CardTitle", "", { Size = U(1, 0, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = box })
	UI.text("Small", "They take a post and one share.", { Position = off(0, 22), Size = U(1, 0, 0, 18), Parent = box })
	UI.button("Take them on", function()
		answer(true)
	end, { Position = off(0, 52), Size = off(140, 36), Parent = box }, "primary")
	UI.button("Not today", function()
		answer(false)
	end, { Position = off(150, 52), Size = off(118, 36), Parent = box })
	if not UI.isTouch() then
		-- at the wheel the mouse steers, so two keys answer as well; a gamepad answers in the ship's book
		UI.keycap("Y", { AnchorPoint = V2(1, 0), Position = off(140, 44), Parent = box })
		UI.keycap("N", { AnchorPoint = V2(1, 0), Position = off(268, 44), Parent = box })
	end
	card = { gui = gui, title = title }
	gui.Enabled = false
end

function MusterClient.signing(userId: number, name: string)
	for _, a in asking do
		if a.id == userId then
			return
		end
	end
	table.insert(asking, { id = userId, name = name, till = os.clock() + WAIT })
	showCard()
	task.delay(WAIT, function()
		for i, a in asking do
			if a.id == userId then
				table.remove(asking, i)
				break
			end
		end
		showCard()
	end)
end

-- Somebody else may have answered in the book.
function MusterClient.changed()
	local m = ShipStation.muster()
	for i = #asking, 1, -1 do
		local still = false
		for _, a in m and m.asks or {} do
			still = still or a.id == asking[i].id
		end
		if not still then
			table.remove(asking, i)
		end
	end
	if picked and not m then
		picked = nil
	end
	showCard()
end

function MusterClient.start()
	buildCard()
	UserInputService.InputBegan:Connect(function(input, taken)
		if #asking > 0 and not taken and (input.KeyCode == Enum.KeyCode.Y or input.KeyCode == Enum.KeyCode.N) then
			answer(input.KeyCode == Enum.KeyCode.Y)
		end
	end)
end

return MusterClient
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Ships.CompanyClient', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the ship's book (ship, crew, hold, yard, log) at a harbour or at the wheel, and the crew's plate on the HUD at sea.
-- Dependencies: ReplicatedStorage.Ships (Company, CompanyData, ShipConfig), CompanyRemotes, ElysiumUI, ItemData; optional Leviathans.LeviathanItems, ShipMeshes, FogService, WorldTime.
-- Public: CompanyClient.start(), .open(tab?), .close(), .act(what, args?), .isOpen(), .refresh().

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ships = script.Parent :: any
local Company = require(Ships:WaitForChild("Company")) :: any
local Data = require(Ships:WaitForChild("CompanyData")) :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local Items = (require(ReplicatedStorage:WaitForChild("ItemData")) :: any).Items

local C, R = UI.Color, Data.Rules
local V2, U, off = Vector2.new, UDim2.new, UDim2.fromOffset
local RIGHT, TOP = Enum.TextXAlignment.Right, Enum.TextYAlignment.Top
local ROW, H_ALIGN = Enum.FillDirection.Horizontal, Enum.HorizontalAlignment

local CFG = {
	Width = 780, Height = 800, Left = 424, -- the book, and its left page
	TABS = { { "Ship", "ship" }, { "Posts", "posts" }, { "Crew", "crew" }, { "Hold", "hold" }, { "Yard", "yard" }, { "Log", "log" } },
	-- where the eight slots sit above and below the drawing of the ship, in pixels of the left page
	SLOTS = ({
		figurehead = { 0, 0 }, lantern = { 123, 0 }, sails = { 245, 0 }, bows = { 368, 0 }, ram = { 0, 376 }, plating = { 123, 376 }, keel = { 245, 376 }, rudder = { 368, 376 },
	} :: any) :: { [string]: { number } },
	SlotNames = { ram = "Ram", keel = "Keel", figurehead = "Figurehead", sails = "Sails", plating = "Plating", lantern = "Lantern", bows = "Bows", rudder = "Rudder" },
	-- stat lines on the ship page: { name, key, lower is better }
	STATS = {
		{ "Hull", "hullHealth" }, { "Speed", "speed" }, { "Turning", "turn" }, { "Gathers way", "accel" }, { "Bolt damage", "damage" }, { "Loading", "reload", true },
		{ "Ramming", "ram" }, { "Hurt by waves", "waveDamage", true }, { "Leaks", "flood", true }, { "Heard from afar", "noise", true }, { "Dread grows", "dread", true },
		{ "Stores used", "stores", true }, { "Hands lost", "losses", true },
	},
	Regions = ({
		orchard = "The Orchard's Sea", storm = "The Western Waters", north = "The Beleth Sea", reefs = "The Eastern Reefs", south = "The Southern Deep", cradle = "The Cradle", bay = "The Fishing Bay", sunless = "The Sunless Sea",
	} :: any) :: { [string]: string },
}

local CompanyClient = {}
local remotes: any
local view: any = nil -- the server's last word (CompanyService.view)
local gui: any, book: any, dock: any, hud: any
local tab = "ship"
local slot: string? = nil -- picked on the ship page
local officer: string? = nil -- picked on the crew page
local tale: any = nil -- a chapter or an ending being read: { title, text, id }
local isOpen, busy = false, false
local render: () -> ()

---------------------------------------------------------------------- small pieces

local function frame(parent: any, pos: UDim2, size: UDim2, props: any?): any
	local f = UI.new("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, Position = pos, Size = size, Parent = parent })
	for k, v in props or {} do
		f[k] = v
	end
	return f
end

local function wrap(kind: string, text: string, parent: any, order: number?, props: any?): any
	local t = UI.text(kind, text, { TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = U(1, 0, 0, 0), TextYAlignment = TOP, LayoutOrder = order or 0, Parent = parent })
	for k, v in props or {} do
		t[k] = v
	end
	return t
end

local function column(parent: any, pos: UDim2, size: UDim2, gap: number): any
	local f = frame(parent, pos, size)
	UI.list(f, gap)
	return f
end

local function scroller(parent: any, pos: UDim2, size: UDim2, gap: number): any
	local s = UI.new("ScrollingFrame", {
		Position = pos, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.WineSoft,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = U(), ScrollingDirection = Enum.ScrollingDirection.Y, Parent = parent,
	})
	UI.list(s, gap)
	return s
end

local function itemName(id: string): string
	local def = Items[id] or Company.part(id)
	return def and def.name or id
end

local function percent(k: number): string
	local n = math.round((k - 1) * 100)
	return n == 0 and "as built" or (n > 0 and "+" or "\u{2212}") .. math.abs(n) .. "%"
end

-- What a thing costs, line by line; what is missing stands in alarm. Returns whether it can be paid.
local function costLines(cost: any): (string, boolean)
	local out, ok = {}, true
	local function part(text: string, has: boolean)
		ok = ok and has
		table.insert(out, has and text or ('<font color="#%s">%s</font>'):format(C.Alarm:ToHex(), text))
	end
	if cost.gold > 0 then
		part(cost.gold .. " g", view.gold >= cost.gold)
	end
	local ids = {}
	for id in cost.items do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local have, need = view.have[id] or view.parts[id] or 0, cost.items[id]
		part(("%s %d / %d"):format(itemName(id), have, need), have >= need)
	end
	return #out == 0 and "Free" or table.concat(out, "  ·  "), ok
end

local function quote(what: string, args: any): (any, string?)
	return Company.quote(view.c, what, args, view.place.harbour, view.place)
end

local function run(what: string, args: any?)
	CompanyClient.act(what, args)
end

-- What a mate may order from the captain's book; the captain may order everything.
local function mates(what: string): boolean
	local ship = require(Ships:WaitForChild("ShipStation")) :: any
	return ship.rank() == "mate" and (what == "lamp" or what == "mend")
end

-- A button that asks the server for `what`; greyed, with the reason beside it, when the rules say no.
local function deal(parent: any, label: string, what: string, args: any, props: any, variant: string?): (any, string?, boolean)
	local cost, why = quote(what, args)
	if view.crew and not mates(what) then
		cost, why = nil, nil
	end
	local ok = cost ~= nil
	if cost then
		local _, pays = costLines(cost)
		ok = pays
	end
	local b = UI.button(label, function()
		if ok then
			run(what, args)
		end
	end, props, variant)
	b.Active = ok
	b.Visible = ok or not view.crew -- on somebody else's ship the captain's business is not on offer
	b.Parent = parent
	return b, why, ok
end

local function bar(parent: any, label: string, value: string, share: number, color: Color3, order: number?): any
	local f = UI.new("Frame", { BackgroundTransparency = 1, Size = U(1, 0, 0, 32), LayoutOrder = order or 0, Parent = parent })
	UI.text("HudLabel", label, { Size = U(0.6, 0, 0, 16), Parent = f })
	UI.text("HudValue", value, { Size = U(0.4, 0, 0, 16), Position = U(0.6, 0, 0, 0), TextXAlignment = RIGHT, Parent = f })
	local back = UI.new("Frame", { BackgroundColor3 = C.Surface2, BorderSizePixel = 0, Size = U(1, 0, 0, 8), Position = off(0, 20), Parent = f })
	UI.new("Frame", { Name = "Fill", BackgroundColor3 = color, BorderSizePixel = 0, Size = UDim2.fromScale(math.clamp(share, 0, 1), 1), Parent = back })
	return f
end

local function tile(parent: any, props: any, selected: boolean, onClick: () -> ()): any
	local b = UI.new("TextButton", { AutoButtonColor = false, Text = "", BorderSizePixel = 0, BackgroundColor3 = selected and C.Wine or C.Surface2, BackgroundTransparency = selected and UI.Alpha.Wash or 0 })
	UI.corner(b, UI.RadiusXS)
	UI.stroke(b, selected and C.WineSoft or C.Rule)
	UI.selectable(b)
	b.Activated:Connect(onClick)
	for k, v in props do
		b[k] = v
	end
	b.Parent = parent
	return b
end

local function hulk(): any
	return Company.hulk(view.c)
end

---------------------------------------------------------------------- the ship page

local function drawing(parent: any, hullId: string)
	-- the real ship, from the side: one viewport, only while this page is open
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local model = meshes and meshes:FindFirstChild(hullId)
	if not model then
		return
	end
	local vp = UI.new("ViewportFrame", {
		Name = "Drawing", BackgroundTransparency = 1, Position = off(0, 86), Size = off(CFG.Left, 278), Ambient = C.InkSoft, LightColor = C.Ink, LightDirection = Vector3.new(1, -1, -1), Parent = parent,
	})
	vp:SetAttribute("Hull", hullId)
	local shown = model:Clone()
	local fits = (meshes :: Instance):FindFirstChild(hullId .. "Fits")
	for _, slotId in ShipConfig.Slots do
		local id = hulk().fit[slotId]
		for _, tail in id and fits and { "", "Dark", "Light" } or {} do
			local mesh = (fits :: Instance):FindFirstChild("Fit_" .. id .. tail)
			if mesh then
				mesh:Clone().Parent = shown
			end
		end
	end
	shown.Parent = vp
	local hull, cam = ShipConfig.hull(hullId), Instance.new("Camera")
	cam.FieldOfView = 14
	local mid = Vector3.new(0, hull.mast.top * 0.42, 0)
	cam.CFrame = CFrame.lookAt(mid + Vector3.new(-hull.length * 4.2, hull.length * 0.5, -hull.length * 1.5), mid)
	cam.Parent = vp
	vp.CurrentCamera = cam
end

local function partCard(parent: any, id: string, order: number)
	local p = Company.part(id)
	local card = UI.panel({ Size = U(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = parent }, { raised = true })
	UI.padding(card, 10, 12)
	UI.list(card, 4)
	wrap("CardTitle", p.name, card, 1)
	local note = p.note
	if not note then
		-- a leviathan's part brings its own words; the numbers are read from its stats
		local out = {}
		for stat, k in p.stats do
			table.insert(out, ("%s %s"):format(stat, percent(k)))
		end
		note = table.concat(out, ", ")
	end
	wrap("Small", p.great and p.desc or note, card, 2)
	if not p.great then
		wrap("Document", p.desc, card, 3, { TextSize = 15, TextColor3 = C.InkSoft })
	end
	return card
end

local function slotPage(right: any, at: string)
	local list = scroller(right, off(0, 0), U(1, 0, 1, 0), 8)
	UI.text("Eyebrow", CFG.SlotNames[at], { LayoutOrder = 1, Parent = list })
	local h = hulk()
	local on = h.fit[at]
	if on then
		local card = partCard(list, on, 2)
		deal(card, "Take it off", "unfit", { slot = at }, { Size = U(1, 0, 0, 32), LayoutOrder = 9 })
	else
		wrap("Small", "Nothing is fitted here.", list, 2)
	end
	local order = 10
	local function offer(id: string)
		local p = Company.part(id)
		if p.slot ~= at or id == on then
			return
		end
		local have, sold = (view.parts[id] or 0) > 0, p.yard == view.place.harbour and not p.great
		if not have and not sold then
			return
		end
		order += 1
		local card = partCard(list, id, order)
		if have then
			local _, why = deal(card, "Fit it", "fit", { id = id }, { Size = U(1, 0, 0, 32), LayoutOrder = 9 }, "primary")
			if why then
				wrap("Small", why, card, 10, { TextColor3 = C.Alarm })
			end
		else
			local cost = quote("buyPart", { id = id })
			wrap("Small", (costLines(cost)), card, 8)
			deal(card, "Have it made", "buyPart", { id = id }, { Size = U(1, 0, 0, 32), LayoutOrder = 9 })
		end
	end
	for _, id in Data.PartOrder do
		offer(id)
	end
	for id in Company.greatParts() do
		offer(id)
	end
	if order == 10 then
		local yards = {}
		for _, id in Data.PartOrder do
			local p = Data.Parts[id]
			if p.slot == at and id ~= on then
				table.insert(yards, p.name .. ": " .. Data.Harbours[p.yard].name)
			end
		end
		wrap("Small", #yards > 0 and "Made elsewhere:\n" .. table.concat(yards, "\n") or "You carry nothing that fits.", list, 11)
	end
	UI.button("Back to the ship", function()
		slot = nil
		render()
	end, { Size = U(1, 0, 0, 32), LayoutOrder = 999, Parent = list })
end

local function shipPage(body: any)
	local h = hulk()
	if not h then
		local list = column(body, off(0, 20), U(1, 0, 0, 0), 10)
		wrap("Lede", "You own no ship yet.", list, 1)
		wrap("Prose", view.place.harbour and "The yard here will sell you one." or "Any harbour with a yard will sell you one.", list, 2)
		if view.place.harbour then
			UI.button("To the yard", function()
				tab = "yard"
				render()
			end, { LayoutOrder = 3, Size = off(200, 36), Parent = list }, "primary")
		end
		return
	end
	local left = frame(body, off(0, 0), off(CFG.Left, 490))
	drawing(left, view.c.ship)
	for _, id in ShipConfig.Slots do
		local at = CFG.SLOTS[id]
		local on = h.fit[id]
		local b = tile(left, { Name = "Slot_" .. id, Position = off(at[1], at[2]), Size = off(56, 56) }, slot == id, function()
			slot = slot ~= id and id or nil
			render()
		end)
		if on then
			UI.itemIcon(Items[on] or {}, b)
		end
		UI.text("HudLabel", CFG.SlotNames[id], { Position = off(-20, 58), Size = off(96, 14), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = on and C.Ink or C.InkFaint, Parent = b })
	end
	local right = frame(body, off(CFG.Left + 20, 0), U(1, -(CFG.Left + 20), 1, 0))
	if slot then
		slotPage(right, slot :: string)
	else
		local list = column(right, off(0, 0), U(1, 0, 1, 0), 5)
		local hp, sl = view.out and view.out.hp or h.hp, view.out and view.out.sl or h.sl
		bar(list, "Hull", math.round(hp * 100) .. "%", hp, C.Health, 1)
		bar(list, "Sails", math.round(sl * 100) .. "%", sl, C.InkSoft, 2)
		UI.divider({ LayoutOrder = 3, Parent = list })
		local stats = Company.stats(view.c)
		for i, s in CFG.STATS do
			local k = stats[s[2]] or 1
			local row = UI.new("Frame", { BackgroundTransparency = 1, Size = U(1, 0, 0, 22), LayoutOrder = 10 + i, Parent = list })
			UI.text("Table", s[1], { Size = U(0.6, 0, 1, 0), TextColor3 = C.InkSoft, Parent = row })
			UI.text("Table", percent(k), { Size = U(0.4, 0, 1, 0), Position = U(0.6, 0, 0, 0), TextXAlignment = RIGHT, TextColor3 = math.abs(k - 1) < 0.005 and C.InkFaint or C.Ink, Parent = row })
		end
	end
	-- what can be done with her, along the foot of the page
	local foot = frame(body, U(0, 0, 1, -44), U(0, CFG.Left, 0, 44))
	UI.list(foot, 8, ROW)
	if view.crew then
		if mates("mend") then
			UI.button(view.mending and "Stop the repairs" or "Hands to repairs", function()
				run("mend")
			end, { Size = off(180, 40), Parent = foot })
		else
			UI.text("Small", "You sail on this ship. What she carries is the captain's to spend.", { Size = U(1, 0, 0, 40), Parent = foot })
		end
	elseif view.out then
		local yours = UI.button("Tie her up", function()
			run("moor")
		end, { Size = off(150, 40), Parent = foot }, "primary")
		yours.Active = view.place.harbour ~= nil
		UI.button(view.mending and "Stop the repairs" or "Hands to repairs", function()
			run("mend")
		end, { Size = off(180, 40), Parent = foot })
	elseif h.down then
		local cost = quote("raise", {})
		deal(foot, cost and ("Raise her  ·  %d g"):format(cost.gold) or "She lies on the bottom", "raise", {}, { Size = off(240, 40) }, "primary")
	else
		local b = UI.button("Put to sea", function()
			run("launch")
		end, { Size = off(180, 40), Parent = foot }, "primary")
		b.Active = view.place.harbour ~= nil
	end
end

---------------------------------------------------------------------- the crew page

local function read(story: any)
	tale = story
	render()
end

-- One officer: who they are, what they bring, and how far their story has come.
local function officerPage(right: any, id: string)
	local def, o = Data.Officers[id], view.c.offs[id]
	local list = scroller(right, off(0, 0), U(1, 0, 1, 0), 8)
	UI.text("Eyebrow", Data.Posts[def.post].name .. " · " .. def.from, { LayoutOrder = 1, Parent = list })
	wrap("Heading", def.name, list, 2)
	wrap("Small", def.look, list, 3)
	wrap("Document", def.hello, list, 4, { TextSize = 17 })
	UI.divider({ LayoutOrder = 5, Parent = list })
	local out = {}
	local names: { [string]: string } = {}
	for _, s in CFG.STATS do
		names[s[2]] = s[1]
	end
	names.lamp, names.timber, names.calm = "Lantern oil used", "Timber for repairs", "Calmed by petition"
	if o and o.path then
		for stat, k in def.paths[o.path].stats do
			if math.abs(k - 1) > 0.004 then
				table.insert(out, (names[stat] or stat) .. " " .. percent(k))
			end
		end
	end
	wrap("Small", #out > 0 and table.concat(out, "\n") or def.note, list, 6, { TextColor3 = C.Ink })
	if not o then
		local cost, why = quote("hire", { id = id })
		deal(list, ("Sign on  ·  %d g"):format(def.fee), "hire", { id = id }, { Size = U(1, 0, 0, 38), LayoutOrder = 8 }, "primary")
		if not cost and why then
			wrap("Small", why, list, 9, { TextColor3 = C.Alarm })
		elseif cost and view.gold < def.fee then
			wrap("Small", "You are short of gold.", list, 9, { TextColor3 = C.Alarm })
		end
		return
	end
	local row = UI.new("Frame", { BackgroundTransparency = 1, Size = U(1, 0, 0, 20), LayoutOrder = 10, Parent = list })
	UI.text("HudLabel", "Their story", { Size = U(0.5, 0, 1, 0), Parent = row })
	local pips = UI.pips(3, C.Rule, row, 10)
	pips.AnchorPoint, pips.Position = V2(1, 0.5), UDim2.fromScale(1, 0.5)
	for i = 1, 3 do
		local pip = pips:FindFirstChild("Pip" .. i)
		if pip and i <= o.ch then
			if pip:IsA("ImageLabel") then
				pip.ImageColor3 = C.Wine
			else
				pip.BackgroundColor3 = C.Wine
			end
		end
	end
	if o.path then
		wrap("Small", "It is told.", list, 11)
	elseif o.ch >= #def.chapters then
		wrap("Small", def.name .. " waits for your answer.", list, 11)
		local b = UI.button("Answer", function()
			read({ id = id, title = def.chapters[3].title, text = def.chapters[3].text, choose = true })
		end, { Size = U(1, 0, 0, 38), LayoutOrder = 12, Parent = list }, "primary")
		b.Visible = not view.crew
	else
		local open, _, ch = Company.chapter(view.c, id, view.place)
		wrap("CardTitle", ch.title, list, 11)
		wrap("Small", ch.asks, list, 12, { TextColor3 = open and C.InkSoft or C.Alarm })
		local b = UI.button("Listen", function()
			local ok = CompanyClient.act("story", { id = id })
			if ok then
				read({ id = id, title = ch.title, text = ch.text, choose = o.ch + 1 >= #def.chapters })
			end
		end, { Size = U(1, 0, 0, 38), LayoutOrder = 13, Parent = list }, "primary")
		local cost = open and quote("story", { id = id })
		b.Active, b.Visible = cost ~= nil and cost ~= false and select(2, costLines(cost)) == true, not view.crew
	end
	if view.place.harbour then
		deal(list, "Put ashore", "dismiss", { id = id }, { Size = U(1, 0, 0, 32), LayoutOrder = 20 })
	end
end

local function crewPage(body: any)
	local c = view.c
	local left = column(body, off(0, 0), off(CFG.Left, 600), 6)
	local waiting: { [string]: { string } } = {}
	if view.place.harbour then
		for _, id in view.crew and {} or Data.OfficerOrder do
			local def = Data.Officers[id]
			if def.harbour == view.place.harbour and not c.offs[id] and not c.gone[id] then
				waiting[def.post] = waiting[def.post] or {}
				table.insert(waiting[def.post], id)
			end
		end
	end
	local order = 0
	local function line(post: string, id: string?, ashore: boolean)
		order += 1
		local def = id and Data.Officers[id]
		local b = tile(left, { Size = U(1, 0, 0, 44), LayoutOrder = order }, id ~= nil and officer == id, function()
			officer = id
			render()
		end)
		b.BackgroundTransparency = id and b.BackgroundTransparency or 1
		UI.text("HudLabel", Data.Posts[post].name, { Position = off(12, 0), Size = off(104, 44), Parent = b })
		UI.text(def and "CardTitle" or "Small", def and def.name or "Nobody yet", { Position = off(116, 0), Size = off(190, 44), TextColor3 = def and C.Ink or C.InkFaint, Parent = b })
		if ashore then
			UI.text("Flag", "On the pier", { Position = U(1, -112, 0, 0), Size = off(100, 44), TextXAlignment = RIGHT, TextColor3 = C.InkSoft, Parent = b })
		elseif def then
			local open = Company.chapter(c, id, view.place)
			local o = c.offs[id :: string]
			local word = open and "Wants a word" or not o.path and o.ch >= 3 and "Waits" or ""
			UI.text("Flag", word, { Position = U(1, -112, 0, 0), Size = off(100, 44), TextXAlignment = RIGHT, TextColor3 = C.Ink, Parent = b })
			if word ~= "" then
				local wedge = UI.pips(1, C.Wine, b, 9)
				wedge.AnchorPoint, wedge.Position = V2(1, 0.5), U(1, -110, 0.5, 0)
			end
		end
	end
	for _, post in Data.PostOrder do
		local on = Company.officerAt(c, post)
		if on then
			line(post, on, false)
		end
		for _, id in waiting[post] or {} do
			line(post, id, true)
		end
		if not on and not waiting[post] then
			line(post, nil, false)
		end
	end
	-- the hands
	local quarters = Company.quarters(c)
	local foot = frame(body, U(0, 0, 1, -112), off(CFG.Left, 112))
	local short = c.hands < quarters * R.HalfCrew
	bar(foot, "Hands", ("%d / %d"):format(c.hands, quarters), quarters > 0 and c.hands / quarters or 0, short and C.Alarm or C.InkSoft)
	UI.text("Small", short and quarters > 0 and "Too few to work her well." or ("Wages at the next pier: %d g"):format(view.wages), { Position = off(0, 36), Size = U(1, 0, 0, 20), TextColor3 = short and quarters > 0 and C.Alarm or C.InkSoft, Parent = foot })
	if view.place.harbour then
		local row = frame(foot, off(0, 68), off(CFG.Left, 40))
		UI.list(row, 8, ROW)
		local each = Data.Harbours[view.place.harbour].hand
		deal(row, ("Hire one  ·  %d g"):format(each), "hands", { n = 1 }, { Size = off(128, 38) })
		local all = math.min(quarters - c.hands, 99)
		if all > 1 then
			deal(row, ("Hire %d  ·  %d g"):format(all, all * each), "hands", { n = all }, { Size = off(140, 38) })
		end
		if c.lost > 0 and Data.Harbours[view.place.harbour].funeral then
			deal(row, ("Loud funeral  ·  %d g"):format(c.lost * R.FuneralGold), "funeral", {}, { Size = off(168, 38) })
		end
	end
	local right = frame(body, off(CFG.Left + 20, 0), U(1, -(CFG.Left + 20), 1, 0))
	if officer and (c.offs[officer] or waiting[Data.Officers[officer].post] and table.find(waiting[Data.Officers[officer].post], officer)) then
		officerPage(right, officer :: string)
	else
		local list = column(right, off(0, 0), U(1, 0, 1, 0), 8)
		local band = Data.Bands[Company.band(c)]
		bar(list, "Dread", band.name, c.dread / 100, c.dread >= 50 and C.Alarm or C.InkSoft, 1)
		wrap("Small", view.why ~= "" and view.why or "Quiet", list, 2)
		if c.lost > 0 then
			wrap("Small", ("%d names are still to be read out loud."):format(c.lost), list, 3)
		end
		UI.divider({ LayoutOrder = 4, Parent = list })
		wrap("Lede", "Pick a post to see who holds it.", list, 5)
	end
end

---------------------------------------------------------------------- the hold

local function holdPage(body: any)
	local c = view.c
	local room, load = Company.room(c), Company.load(c)
	local list = column(body, off(0, 0), U(1, 0, 0, 470), 10)
	bar(list, "Hold", ("%d / %d"):format(load, room), room > 0 and load / room or 0, C.InkSoft, 0)
	for i, id in Data.GoodsOrder do
		local g, n = Data.Goods[id], c.hold[id]
		local row = UI.panel({ Size = U(1, 0, 0, 84), LayoutOrder = i, Parent = list }, { raised = true })
		UI.text("Heading", tostring(n), { Position = off(14, 0), Size = off(54, 84), Parent = row })
		UI.text("CardTitle", g.name, { Position = off(74, 16), Size = off(250, 24), Parent = row })
		local note = g.note
		if id == "stores" and c.hands > 0 then
			note = ("About %d minutes for %d hands"):format(math.floor(n / (c.hands * R.StoresPerHand * (Company.stats(c).stores or 1))), c.hands)
		elseif id == "oil" then
			note = ("%d minutes of light, or %d volleys of oil bolts"):format(math.floor(n / (R.Lamp * (Company.stats(c).lamp or 1))), math.floor(n / R.Spend.OilBolt))
		end
		UI.text("Small", note, { Position = off(74, 42), Size = off(340, 20), Parent = row })
		local buttons = frame(row, U(1, -330, 0, 23), off(318, 38))
		UI.list(buttons, 6, ROW, H_ALIGN.Right)
		if view.place.harbour then
			local price = Data.Harbours[view.place.harbour].prices[id]
			if g.item and (view.have[g.item] or 0) > 0 then
				deal(buttons, "From pack", "stow", { id = id }, { Size = off(100, 38) })
			end
			deal(buttons, ("1  ·  %d g"):format(price), "buy", { id = id, n = 1 }, { Size = off(84, 38) })
			deal(buttons, ("10  ·  %d g"):format(price * 10), "buy", { id = id, n = 10 }, { Size = off(100, 38) })
		else
			deal(buttons, "Overboard", "drop", { id = id, n = 1 }, { Size = off(120, 38) })
		end
	end
	local foot = frame(body, U(0, 0, 1, -44), U(1, 0, 0, 44))
	UI.list(foot, 8, ROW)
	deal(foot, c.lamp and "Put the lantern out" or "Light the lantern", "lamp", {}, { Size = off(210, 40) })
	if view.out and not view.place.harbour and not view.crew then
		local wait = view.prayed
		local b = UI.button(wait > 0 and ("Sailor's Petition  ·  %d min"):format(math.ceil(wait / 60)) or "Sailor's Petition", function()
			run("petition")
		end, { Size = off(250, 40), Parent = foot })
		b.Active = wait <= 0
		UI.text("Small", "Coin, fish and name. It calms them.", { Size = off(240, 40), Parent = foot })
	end
end

---------------------------------------------------------------------- the yard

local function yardPage(body: any)
	local c, at = view.c, view.place.harbour
	local list = scroller(body, off(0, 0), U(1, 0, 1, 0), 8)
	if not at then
		wrap("Lede", "No yard out here. Hands, timber and sailcloth can keep her afloat until the next one.", list, 1)
		return
	end
	local h = hulk()
	if h and view.out then
		wrap("Lede", "She has to be tied up before the yard can touch her.", list, 1)
	end
	if h and not h.down then
		local row = UI.panel({ Size = U(1, -8, 0, 64), LayoutOrder = 2, Parent = list }, { raised = true })
		UI.text("CardTitle", "Repairs", { Position = off(14, 10), Size = off(200, 22), Parent = row })
		UI.text("Small", ("Hull %d%%, sails %d%%"):format(math.round(h.hp * 100), math.round(h.sl * 100)), { Position = off(14, 33), Size = off(300, 20), Parent = row })
		local price = Company.yardRepair(c, at)
		local b = deal(row, price > 0 and ("Make her whole  ·  %d g"):format(price) or "She is whole", "repair", {}, { Position = U(1, -234, 0, 13), Size = off(220, 38) }, price > 0 and not view.out and "primary" or nil)
		b.Active = b.Active and not view.out
	end
	if h then
		for i, key in ShipConfig.UpgradeOrder do
			local up, lv = ShipConfig.Upgrades[key], h.lv[key] or 0
			local row = UI.panel({ Size = U(1, -8, 0, 64), LayoutOrder = 10 + i, Parent = list }, { raised = true })
			UI.text("CardTitle", up.name, { Position = off(14, 10), Size = off(110, 22), Parent = row })
			local pips = UI.pips(up.levels, C.Rule, row, 10)
			pips.Position = off(132, 16)
			for n = 1, lv do
				local pip = pips:FindFirstChild("Pip" .. n)
				if pip then
					if pip:IsA("ImageLabel") then
						pip.ImageColor3 = C.Ink
					else
						pip.BackgroundColor3 = C.Ink
					end
				end
			end
			UI.text("Flag", percent(1 + up.per * lv), { Position = off(212, 10), Size = off(80, 22), TextColor3 = C.InkSoft, Parent = row })
			local cost, why = quote("upgrade", { key = key })
			local words = cost and (costLines(cost)) or why or ""
			if why and lv < up.levels then
				local price = Company.upgradeCost(c, key)
				words = why
				if price and price.items[up.last] then
					words = why .. "  ·  " .. itemName(up.last)
				end
			end
			UI.text("Small", words, { Position = off(14, 34), Size = off(520, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
			local b = deal(row, "Improve", "upgrade", { key = key }, { Position = U(1, -134, 0, 13), Size = off(120, 38) })
			b.Active = b.Active and not view.out
		end
	end
	if h then
		UI.divider({ LayoutOrder = 20, Size = U(1, -8, 0, 9), Parent = list })
	end
	for i, id in ShipConfig.HullOrder do
		local own, sold = c.ships[id], table.find(Data.Harbours[at].hulls, id)
		if own or sold then
			local hull, ship = ShipConfig.hull(id), Data.Ships[id]
			local row = UI.panel({ Size = U(1, -8, 0, 84), LayoutOrder = 20 + i, Parent = list }, { raised = true })
			UI.text("CardTitle", hull.name, { Position = off(14, 10), Size = off(300, 22), Parent = row })
			UI.text("Flag", ("%d hands  ·  %d cabins  ·  hold %d"):format(ship.hands, ship.posts, ship.hold), { Position = off(270, 10), Size = off(260, 22), Parent = row })
			if own then
				UI.text("Small", id == c.ship and "Your ship" or "Laid up here for you", { Position = off(14, 40), Size = off(420, 20), Parent = row })
				if id ~= c.ship then
					deal(row, "Take her", "pickShip", { id = id }, { Position = U(1, -134, 0, 23), Size = off(120, 38) })
				end
			else
				local cost = quote("buyShip", { id = id })
				UI.text("Small", cost and (costLines(cost)) or "", { Position = off(14, 36), Size = off(560, 38), TextWrapped = true, TextYAlignment = TOP, Parent = row })
				deal(row, "Buy her", "buyShip", { id = id }, { Position = U(1, -134, 0, 23), Size = off(120, 38) }, not c.ship and "primary" or nil)
			end
		end
	end
end

---------------------------------------------------------------------- the log

local function logPage(body: any)
	local c = view.c
	local list = scroller(body, off(0, 0), U(1, 0, 1, 0), 6)
	bar(list, "Entries in the log", tostring(c.sound), 0, C.InkSoft, 1)
	wrap("Small", "Every new water, every new harbour and every voyage brought home makes one. Officers remember them, too.", list, 2)
	UI.divider({ LayoutOrder = 3, Parent = list })
	local order = 10
	for _, id in Data.HarbourOrder do
		order += 1
		local seen = c.seen[id] == true
		wrap(seen and "Prose" or "Small", seen and Data.Harbours[id].name .. ".  " .. Data.Harbours[id].line or "? ? ?", list, order, { TextColor3 = seen and C.Ink or C.InkFaint })
	end
	UI.divider({ LayoutOrder = 30, Parent = list })
	order = 30
	for id, name in CFG.Regions do
		if c.seen["region:" .. id] then
			order += 1
			wrap("Prose", name, list, order)
		end
	end
	if order == 30 then
		wrap("Small", "No waters yet.", list, 31)
	end
end

---------------------------------------------------------------------- a chapter, read on paper

local function talePage(body: any)
	local P = UI.Vellum
	local sheet = UI.new("Frame", { BackgroundColor3 = P.Bg or P.Surface, BorderSizePixel = 0, AnchorPoint = V2(0.5, 0), Position = U(0.5, 0, 0, 8), Size = off(560, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = body })
	UI.padding(sheet, 34, 40)
	UI.list(sheet, 14)
	local def = Data.Officers[tale.id]
	wrap("Eyebrow", def.name, sheet, 1, { TextColor3 = P.InkFaint })
	wrap("Heading", tale.title, sheet, 2, { TextColor3 = P.Ink })
	wrap("Document", tale.text, sheet, 3, { TextColor3 = P.Ink, TextSize = 21, LineHeight = 1.25 })
	local function answer(text: string, order: number, onClick: () -> ())
		local b = UI.new("TextButton", {
			AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0, FontFace = UI.Font.HandItalic, TextSize = 20, TextColor3 = P.Wine, Text = text, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, Size = U(1, 0, 0, 44), LayoutOrder = order, Parent = sheet,
		})
		UI.selectable(b)
		b.Activated:Connect(onClick)
		UI.select(b)
	end
	if tale.choose then
		for i, key in { "a", "b" } do
			answer(def.paths[key].label, 10 + i, function()
				if CompanyClient.act("choose", { id = tale.id, path = key }) then
					if def.paths[key].leaves then
						officer = nil
					end
					read({ id = tale.id, title = tale.title, text = def.paths[key].text })
				end
			end)
		end
	else
		answer("Close the page", 20, function()
			read(nil)
		end)
	end
end

---------------------------------------------------------------------- the posts

local function postsPage(body: any)
	local page = require(Ships:WaitForChild("MusterClient")) :: any
	page.page(body, { column = column, scroller = scroller, wrap = wrap, render = render })
end

---------------------------------------------------------------------- the book

local PAGES: { [string]: (any) -> () } = { ship = shipPage, posts = postsPage, crew = crewPage, hold = holdPage, yard = yardPage, log = logPage }

render = function()
	if not isOpen or not view then
		return
	end
	local old = book:FindFirstChild("Page")
	if old then
		old:Destroy()
	end
	local c, at = view.c, view.place.harbour
	local harbour = at and Data.Harbours[at]
	local page = frame(book, off(0, 0), UDim2.fromScale(1, 1), { Name = "Page" })
	UI.padding(page, 22, 26)
	UI.text("Eyebrow", view.crew and "Captain " .. view.crew or harbour and harbour.name or view.out and "At sea" or "Ashore", { Size = U(1, -260, 0, 16), Parent = page })
	UI.text("WindowTitle", c.ship and ShipConfig.hull(c.ship).name or "Your ship", { Position = off(0, 20), Size = U(1, -260, 0, 30), Parent = page })
	UI.text("Number", view.crew and "" or view.gold .. " g", { Position = U(1, -250, 0, 8), Size = off(190, 24), TextXAlignment = RIGHT, Parent = page })
	UI.button("X", CompanyClient.close, { Position = U(1, -44, 0, 0), Size = off(44, 38), Parent = page })
	if harbour then
		UI.text("Lede", harbour.line, { Position = off(0, 50), Size = U(1, 0, 0, 24), TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd, Parent = page })
	end
	local tabs = frame(page, off(0, 84), U(1, 0, 0, 32))
	UI.list(tabs, 6, ROW)
	for i, t in CFG.TABS do
		if view.crew and t[2] == "yard" then
			continue
		end
		local b, set = UI.tabButton(t[1], tabs)
		b.LayoutOrder, b.Size = i, off(108, 32)
		set(tab == t[2] and not tale)
		b.Activated:Connect(function()
			tab, tale, slot = t[2], nil, nil
			render()
		end)
	end
	UI.divider({ Position = off(0, 122), Parent = page })
	local body = frame(page, off(0, 140), U(1, 0, 1, -140))
	if tale then
		talePage(body)
	else
		PAGES[tab](body)
	end
	if UI.isGamepad() then
		UI.select(tabs:FindFirstChildWhichIsA("TextButton"))
	end
end

function CompanyClient.act(what: string, args: any?): boolean
	if busy or not remotes then
		return false
	end
	busy = true
	local ok, done, line, now = pcall(function()
		return remotes.Ask:InvokeServer(what, args)
	end)
	busy = false
	if not ok then
		UI.toast("Ship", "No answer", nil, "warn")
		return false
	end
	view = now or view
	if line then
		UI.toast("Ship", line, nil, not done and "warn" or nil)
	end
	if done and what == "launch" then
		CompanyClient.close()
	else
		render()
	end
	return done == true
end

-- Something the book shows has changed from another side: the posts.
function CompanyClient.refresh()
	if isOpen and tab == "posts" then
		render()
	end
end

function CompanyClient.isOpen(): boolean
	return isOpen
end

function CompanyClient.open(which: string?)
	if isOpen or not remotes then
		return
	end
	local ok, _, _, now = pcall(function()
		return remotes.Ask:InvokeServer("open")
	end)
	if not ok or not now then
		return
	end
	view, tab, tale, slot = now, which or tab, nil, nil
	if view.crew and tab == "yard" then
		tab = "ship"
	end
	isOpen = true
	gui.Enabled = true
	UI.setOverlay("ShipBook", true)
	dock.show()
	render()
end

function CompanyClient.close()
	if not isOpen then
		return
	end
	isOpen, tale = false, nil
	UI.setOverlay("ShipBook", false)
	UI.clearSelection()
	dock.hide()
	task.delay(UI.dur(UI.Motion.Panel), function()
		if not isOpen then
			gui.Enabled = false
			local old = book:FindFirstChild("Page")
			if old then
				old:Destroy()
			end
		end
	end)
end

---------------------------------------------------------------------- the plate at sea

-- Above the vitals, bottom left: how afraid they are and why, and what is left. Changes once a second at most.
local function buildHud()
	local root, screen = UI.screen("ShipCompany", 6)
	local plate = UI.panel({ Name = "Crew", AnchorPoint = V2(0, 1), Position = U(0, UI.Size.HudMargin, 1, -178), Size = off(286, 104), Parent = root }, { plate = true })
	UI.padding(plate, 12, 14)
	local word = UI.text("HudValue", "", { Size = U(0.5, 0, 0, 14), Position = U(0.5, 0, 0, 0), TextXAlignment = RIGHT, Parent = plate })
	UI.text("HudLabel", "Dread", { Size = U(0.5, 0, 0, 14), Parent = plate })
	local fear = UI.bar(C.InkSoft, 6, { Position = off(0, 19), Parent = plate })
	local why = UI.text("Small", "", { Size = U(1, 0, 0, 18), Position = off(0, 30), TextSize = 13, Parent = plate })
	local cells = {}
	for i, name in { "Hands", "Stores", "Oil", "Timber" } do
		local x = (i - 1) / 4
		UI.text("HudLabel", name, { Position = U(x, 0, 0, 54), Size = U(0.25, 0, 0, 12), Parent = plate })
		cells[i] = UI.text("Number", "", { Position = U(x, 0, 0, 66), Size = U(0.25, 0, 0, 16), Parent = plate })
	end
	screen.Enabled = false
	hud = { gui = screen, word = word, bar = fear, why = why, cells = cells }
end

-- Fear in the air, after dark: thicker mist for those aboard, held off by the lantern. It eases in and out by itself.
local function mood(dread: number?, lit: boolean)
	local fog, time = ReplicatedStorage:FindFirstChild("FogService"), ReplicatedStorage:FindFirstChild("WorldTime")
	if not fog or not time then
		return
	end
	local air = dread and Company.mood(dread, lit, (require(time) :: any).clock()) or nil
	if air then
		air.Color, air.Weight = UI.Sky and UI.Sky.Fog.Night or C.Fog, 1
	end
	(require(fog) :: any).setContribution("ShipDread", air)
end

local function onTick(dread: number, rate: number, why: string, hands: number, stores: number, oil: number, timber: number, canvas: number, lamp: boolean, mending: boolean, harbour: string?, most: number?)
	if view then
		local c = view.c
		c.dread, c.hands, c.lamp = dread, hands, lamp
		c.hold.stores, c.hold.oil, c.hold.timber, c.hold.canvas = stores, oil, timber, canvas
		view.mending, view.rate, view.why, view.place.harbour = mending, rate, why, harbour
	end
	hud.gui.Enabled = not isOpen
	mood(dread, lamp and oil > 0)
	local afraid = dread >= 50
	local band = 1
	for i, b in Data.Bands do
		if dread >= b.from then
			band = i
		end
	end
	hud.word.Text = Data.Bands[band].name .. (rate > 0.05 and "  \u{25B2}" or rate < -0.05 and dread > 0 and "  \u{25BC}" or "")
	hud.word.TextColor3 = afraid and C.Alarm or C.Ink
	hud.bar.fill.BackgroundColor3 = afraid and C.Alarm or C.InkSoft
	hud.bar.set(dread / 100)
	hud.why.Text = mending and "The hands are at repairs" or why
	local quarters = most or view and Company.quarters(view.c) or hands
	for i, n in { hands, stores, oil, timber } do
		hud.cells[i].Text = i == 1 and ("%d / %d"):format(hands, quarters) or tostring(n)
		hud.cells[i].TextColor3 = (i == 1 and hands < quarters / 2 or i == 2 and stores <= 3 or i == 3 and lamp and oil <= 2) and C.Alarm or C.Ink
	end
end

local on: { [string]: (...any) -> () } = {}
function on.State(now)
	view = now
	if now.crew and tab == "yard" then
		tab = "ship"
	end
	if not now.out then
		hud.gui.Enabled = false
		mood(nil, false)
	end
	render()
end
on.Tick = onTick
function on.Open()
	CompanyClient.open("ship")
end
function on.Say(title, text, warn)
	UI.toast("Ship", title, text, warn and "warn" or nil, 5)
end

function CompanyClient.start()
	if remotes then
		return
	end
	remotes = ReplicatedStorage:WaitForChild("CompanyRemotes")
	local beasts = ReplicatedStorage:FindFirstChild("Leviathans")
	local items = beasts and beasts:FindFirstChild("LeviathanItems")
	if items then
		local I = require(items) :: any
		Company.learn(I.Fittings, I.Items)
	end
	local root, screen = UI.screen("ShipBook", 14)
	gui = screen
	screen.Enabled = false
	book = UI.panel({ Name = "Book", Visible = false, Parent = root }, { frieze = false })
	dock = UI.dock(book, "left", CFG.Width, CFG.Height)
	buildHud()
	remotes.Tell.OnClientEvent:Connect(function(name, ...)
		local fn = on[name]
		if fn then
			fn(...)
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if isOpen and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
			CompanyClient.close()
		end
	end)
end

return CompanyClient
]=] })
table.insert(NEW, { path = 'ServerScriptService.ShipService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: owns every ship on the server: runs ShipWorld on the clock, checks what clients ask, tells those in range.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipWorld, ShipCaptain, ShipDeck), ReplicatedStorage.Sea; hooks GiveItem; optional LeviathanService, SeaFavourService.
-- Public: ShipService.start(), .spawn(hullId, position, yaw, opts), .near, .pose, .toShip, .toWorld, .damage, .push, .hold, .release, .untether, .takeHelm, .board(player, shipId, side) -> ok, why, .handsOn(id), .riderAt(player), .get(id), .remove(id, why), .world(), .company (hooks of CompanyService), .muster (hooks of MusterService), .whirl (hook of the sea below: taken(ship, players, whole, keeps) -> true when it receives them), .ask (what clients may ask), .send(player, event, ...), .tell(ship, event, ...), .freeHelm(ship), signals .OilDropped, .Sunk.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Ships = ReplicatedStorage:WaitForChild("Ships")
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipWorld = require(Ships:WaitForChild("ShipWorld")) :: any
local ShipCaptain = require(Ships:WaitForChild("ShipCaptain")) :: any
local ShipDamage = require(Ships:WaitForChild("ShipDamage")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
local SeaConfig = require(ReplicatedStorage:WaitForChild("SeaConfig")) :: any

local Net = ShipConfig.Net
local HELM_REACH = 9 -- studs in ship space from the wheel
local ASKS = 8 -- requests a second, per player, besides the input stream
local NORTH_EDGE = 20000 -- the sea's southern edge for ships (SEA-CONTRACT)

local ShipService = {}
local oil = Instance.new("BindableEvent")
local sunk = Instance.new("BindableEvent")
ShipService.OilDropped = oil.Event -- (x, z, depth, seconds, shipId), when a cask bursts on the water
ShipService.Sunk = sunk.Event -- (shipId, hullId, x, z, byShipId?)
-- CompanyService puts its functions in here: struck(ship, share), sunk(ship), removed(ship, why), claimed(ship, prey, choice). Empty: ships without a company.
ShipService.company = {} :: { [string]: (...any) -> any }
-- MusterService does the same for a crew of players: spawned, removed, mayHelm, helm, rider, left, back, loose, fired, orders.
ShipService.muster = {} :: { [string]: (...any) -> ...any }

-- The place a whirlpool leads to puts `taken` in here. While it is empty the ship is lost and the sea gives the crew back.
ShipService.whirl = {} :: { [string]: (...any) -> any }

local sea = ShipWhirl.over({ height = Sea.height, ground = Sea.bed, current = Sea.current, keep = Sea.keep }, Sea.whirl)
local windNow = { x = 0, z = -1, strength = 1 }
local world: any
local remotes: { [string]: any } = {}
local aboard: { [Player]: { ship: number, x: number, y: number, z: number, at: number } } = {}
local budget: { [Player]: { left: number, at: number } } = {}
local stamp: { [number]: number } = {} -- ship id -> how old the helm's last input was on arrival
local lastHitBy: { [number]: number } = {}
local whirlAt: (number, number) -> any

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

-- all that can be seen of her, in one number: the damage, 64 lantern lit, 128 hands at repairs, from 256 on the new planks (0..7)
local function seen(ship: any): number
	return ShipDamage.flags(ship.damage) + ((ship.lit or ship.captain) and 64 or 0) + (ship.mending and 128 or 0) + 256 * (ship.planks or 0)
end

local function describe(ship: any): { [string]: any }
	local d = ship.damage
	return {
		id = ship.id, hull = ship.hull, owner = ship.owner and ship.owner.UserId or 0, helm = ship.helm and ship.helm.UserId or 0,
		npc = ship.captain ~= nil, health = d.health, maxHealth = d.maxHealth, sinkingAt = d.sinkingAt, flags = seen(ship), state = ShipSim.pack(ship.state), fit = ship.fit,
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

local function company(name: string, ...)
	local fn = ShipService.company[name]
	if fn then
		fn(...)
	end
end

local function muster(name: string, ...): ...any
	local fn = ShipService.muster[name]
	if fn then
		return fn(...)
	end
	return nil
end

-- one player only
function ShipService.send(player: Player?, name: string, ...)
	if player then
		remotes.Event:FireClient(player, name, ...)
	end
end
ShipService.tell = tell -- everyone in sight of the ship

local on: { [string]: (...any) -> () } = {}
function on.struck(ship, share)
	company("struck", ship, share)
end
function on.spawned(ship)
	remotes.Event:FireAllClients("spawned", describe(ship))
	muster("spawned", ship)
end
local giveBack: (any) -> () -- below, with the whirlpool
function on.removed(ship, why)
	giveBack(ship)
	muster("removed", ship, why)
	company("removed", ship, why)
	stamp[ship.id], lastHitBy[ship.id] = nil, nil
	for player, a in aboard do
		if a.ship == ship.id then
			aboard[player] = nil
		end
	end
	remotes.Event:FireAllClients("removed", ship.id, why)
end
function on.refit(ship)
	remotes.Event:FireAllClients("fitted", ship.id, ship.fit)
end
-- a volley is one message: every client works out the same bolts from the ship's pose and the seed
function on.fired(ship, battery, yaw, pitch, seed, weapon, _shots, reload)
	muster("fired", ship, battery)
	tell(ship, "fired", ship.id, battery, yaw, pitch, seed, weapon, ShipSim.pack(ship.state), reload)
end
function on.hit(ship, section, x, y, z, taken, shot, t, from)
	lastHitBy[ship.id] = from
	tell(ship, "hit", ship.id, section, x, y, z, math.round(taken), shot.weapon, shot.born, from)
end
-- each client sees its own splash; a cask bursts here, on the water, and its oil starts to burn
function on.splash(x, z, shot, t, from)
	local lasts = ShipConfig.weapon(shot.weapon).lasts
	if lasts then
		oil:Fire(x, z, math.max(0, Sea.depth(x, z, t)), lasts, from)
	end
end
function on.scorched(ship, x, z)
	tell(ship, "scorched", ship.id, x, z)
end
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
	tell(ship, "mended", ship.id, seen(ship), ship.state.t)
end
function on.crippled(ship)
	tell(ship, "crippled", ship.id)
end
function on.sinking(ship, by)
	tell(ship, "sinking", ship.id, ship.damage.sinkingAt)
	company("sunk", ship)
	sunk:Fire(ship.id, ship.hull, ship.state.x, ship.state.z, by or lastHitBy[ship.id])
end
function on.tethered(ship, target)
	tell(ship, "tethered", ship.id, target, ship.line ~= nil and ship.line.ship == true)
end
function on.untethered(ship, target, cut)
	tell(ship, "untethered", ship.id, target, cut)
end
-- what the lookout and the hands call out in a great whirlpool: { title, text }, by how far in she is
local CALLS = {
	{ "The water runs one way", "Birds, foam and driftwood, all to the same side. Something ahead is drinking the sea." },
	{ "She's in the race", "Never show the stream her side. Slant out along it, with every sail that holds." },
	{ "Black water", "Her timbers are working. Brace on the white, gain on the dark." },
}
local function call(ship, title: string, text: string, warn: boolean?)
	if ShipService.muster.say then
		ShipService.muster.say(ship, title, text, warn)
	end
end
function on.ring(ship, ring, was)
	if ring > was and CALLS[ring] then
		call(ship, CALLS[ring][1], CALLS[ring][2], ring > 1)
	elseif ring == 0 then
		call(ship, "Clear of it", "The stream lets go of her. Look to her seams.")
	end
end
function on.lull(ship)
	if ShipService.muster.lookout and ShipService.muster.lookout(ship) then
		call(ship, "Dark water", "The pull slackens. Gain what you can.")
	end
end
function on.wreck(ship, _taken, x, z)
	tell(ship, "wreck", ship.id, x, z)
end
local lostCrew: { [number]: { Player } } = {}
function on.taken(ship, whole, keeps)
	local players = {}
	for player, a in aboard do
		if a.ship == ship.id then
			table.insert(players, player)
		end
	end
	tell(ship, "taken", ship.id, ship.gone)
	if ShipService.whirl.taken and ShipService.whirl.taken(ship, players, whole, keeps) then
		return
	end
	lostCrew[ship.id] = players
	company("sunk", ship)
	sunk:Fire(ship.id, ship.hull, ship.state.x, ship.state.z, lastHitBy[ship.id])
end
-- Nobody drowns by the brim alone: the crew comes up outside the stream, in open water, with what they carry.
function giveBack(ship)
	local players = lostCrew[ship.id]
	lostCrew[ship.id] = nil
	local w = players and world.whirls(ship.state.x, ship.state.z)
	if not players or not w then
		return
	end
	local a = math.atan2(ship.state.z - w.z, ship.state.x - w.x)
	local far = w.reach + 80
	for i, player in players do
		if player.Parent and player.Character and rootOf(player) then
			local b = a + i * 0.005
			local x, z = w.x + far * math.cos(b), w.z + far * math.sin(b)
			player.Character:PivotTo(CFrame.new(x, Sea.height(x, z, ship.state.t) + 2, z))
		end
	end
end
function on.lashed(a, b)
	tell(a, "lashed", a.id, b.id)
end
function on.unlashed(a, b)
	tell(a, "unlashed", a.id, b and b.id)
end
function on.claimed(a, b, choice)
	tell(a, "claimed", a.id, b.id, choice)
	company("claimed", a, b, choice)
	if choice == "salvage" and a.owner then
		local tier = ShipConfig.hull(b.hull).tier
		local spoils = { WhaleOil = 1 + tier, Bar_Iron = 2 * tier, SailCanvas = 2 * tier, ShipTimber = 3 * tier }
		if ShipService.muster.share then
			ShipService.muster.share(a, spoils) -- everyone on the roll has a part in it
		else
			for id, n in spoils do
				give(a.owner, id, n)
			end
		end
	end
end

---------------------------------------------------------------------- leviathans

-- Bolts also meet parts tagged LeviathanZone (attributes LeviathanId and Zone). The beast decides what the hit does.
local zones = RaycastParams.new()
zones.FilterType = Enum.RaycastFilterType.Include
local KIND = { tether = "harpoon", volley = "bolt", swivel = "bolt", lob = "fire", drop = "fire" }

local function leviathans(): any
	local m = ServerScriptService:FindFirstChild("LeviathanService")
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
	service.hit(id, zone, w.damage * (ship.stats.damage or 1), w.burn and "fire" or KIND[w.kind], from, p.by or ship.helm or ship.owner)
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
	local m = ServerScriptService:FindFirstChild("SeaFavourService")
	return m and require(m) or nil
end
local function refreshBoons(ship: any)
	local captain, favour = ship.owner or ship.helm, seaFavour()
	if captain and favour then
		world:setBoons(ship.id, favour.get(captain))
		tell(ship, "boons", ship.id, ship.damage.maxHealth)
	end
end
function ShipService.boons(id: number)
	local ship = world.ships[id]
	if ship then
		refreshBoons(ship)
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
	if ShipService.muster.mayHelm then
		local may, whyNot = ShipService.muster.mayHelm(player, ship, a)
		if not may then
			return false, whyNot
		end
	end
	local ok, why = world:setHelm(id, player)
	if ok then
		refreshBoons(ship)
		tell(ship, "helm", id, player.UserId)
		muster("helm", ship, player)
	end
	return ok, why
end

function ShipService.freeHelm(ship: any)
	if ship.helm then
		world:setHelm(ship.id, nil)
		tell(ship, "helm", ship.id, 0)
		muster("helm", ship, nil)
	end
end

local ask: { [string]: (Player, ...any) -> (boolean, string?) } = {}
ShipService.ask = ask
function ask.helm(player, id)
	return ShipService.takeHelm(player, id)
end
function ask.leave(player)
	local ship = shipOf(player)
	if ship and ship.helm == player then
		ShipService.freeHelm(ship)
	end
	return true, nil
end
function ask.fire(player, battery, yaw, pitch, weapon)
	local ship = shipOf(player)
	if not ship then
		return false, "not aboard"
	end
	local shots, why = world:fire(ship.id, player, battery, yaw, pitch, weapon)
	if why == "held" then
		muster("loose", ship, battery)
		return true, nil
	end
	return shots ~= nil, why
end
function ask.cut(player)
	local ship = shipOf(player)
	if ship and ship.line and (ship.helm == player or ship.owner == player or ship.posts and ship.posts.fore == player) then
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
	if not ok and why then
		remotes.Event:FireClient(player, "refused", what, why)
	end
end

local function onInput(player: Player, sail: any, rudder: any, brace: any, at: any)
	local ship = shipOf(player)
	local before = ship and ship.input.sail
	if ship and world:input(ship.id, player, sail, rudder, brace) and type(at) == "number" and at == at then
		stamp[ship.id] = math.clamp(workspace:GetServerTimeNow() - at, 0, 1)
		if ship.input.sail ~= before then
			muster("orders", ship, ship.input.sail, before)
		end
	end
end

-- A sailor's place on the deck, in ship space. The client carries its own body; here it is only checked and passed on.
local function onRider(player: Player, id: any, x: any, y: any, z: any, yaw: any)
	if id == nil then
		local was = aboard[player]
		aboard[player] = nil
		if was then
			muster("rider", player, nil, was.ship)
		end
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
	if not a or a.ship ~= id then
		muster("rider", player, id, a and a.ship)
	end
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
	world.rain = ReplicatedStorage:GetAttribute("W_Wet") or 0
	for id, ship in world.ships do
		if ship.state.z > NORTH_EDGE then
			ship.state.z = NORTH_EDGE
			ship.state.u *= 0.5
		end
		local d, m, i = ship.damage, ship.state.mods, ship.input
		local packed, flags = ShipSim.pack(ship.state), seen(ship)
		eachNear(ship, function(player)
			remotes.State:FireClient(player, id, packed, stamp[id] or 0, d.health, d.sails / d.maxSails, d.openUntil, m.sails, m.speed, m.turn, m.drag, m.list, m.accel or 1, m.slope or 1, m.load or 0, i.sail, i.rudder, i.brace, flags)
		end)
	end
end

---------------------------------------------------------------------- for other systems

export type SpawnOpts = { owner: Player?, npc: boolean?, stats: { [string]: number }?, home: any?, hp: number?, sl: number?, spend: ((string) -> boolean)?, fit: { string }? }
function ShipService.spawn(hullId: string, position: Vector3, yaw: number, opts: SpawnOpts?): any
	local o: any = opts or {}
	local captain = o.npc and ShipCaptain.new(world, { home = o.home }) or nil
	return world:spawn(hullId, position.X, position.Z, yaw, workspace:GetServerTimeNow(), { owner = o.owner, captain = captain, stats = o.stats, hp = o.hp, sl = o.sl, spend = o.spend, fit = o.fit })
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

function ShipService.get(id: number): any
	return world and world.ships[id] or nil
end

function ShipService.remove(id: number, why: string)
	world:remove(id, why)
end

function ShipService.world(): any
	return world
end

-- How many hands work this ship; nil for one without a company of its own.
function ShipService.handsOn(id: number): number?
	local ship = world and world.ships[id]
	return ship and ship.hands.count or nil
end

-- Out of the water over the side (the diving thread plays the climb): checks, then the climber's own client sets them on the deck.
function ShipService.board(player: Player, id: number, side: number): (boolean, string?)
	local ship, root = world and world.ships[id], rootOf(player)
	if not ship or not root or ship.damage.sinkingAt then
		return false, "no ship"
	end
	local at = root.Position
	local x, _, z = ShipSim.toShip(ship.state, at.X, at.Y, at.Z)
	local hull = ShipConfig.hull(ship.hull)
	if math.abs(x) > hull.beam / 2 + ShipConfig.Net.ClimbReach or math.abs(z) > hull.length / 2 + ShipConfig.Net.ClimbReach then
		return false, "too far"
	elseif ShipSim.speed(ship.state) > ShipConfig.Net.ClimbSpeed then
		return false, "too fast"
	end
	local px, py, pz = ShipDeck.side(ship.hull, side, z)
	remotes.Event:FireClient(player, "board", id, px, py, pz)
	return true, nil
end

-- Which ship a player stands on and where, for hit checks between two sailors on one deck.
function ShipService.riderAt(player: Player): (number?, Vector3?)
	local a = aboard[player]
	if not a then
		return nil, nil
	end
	return a.ship, Vector3.new(a.x, a.y, a.z)
end

-- F2 "Sail": open water with a long clear run and the wind on the quarter, near the player or else off SAIL.Home.
local SAIL = {
	Home = { x = -9700, z = -1500 }, -- the water off Wine Sands
	Rings = { 0, 120, 200, 320, 500, 700, 1000, 1400 }, -- studs from the start
	OffWind = 115, -- degrees between the bow and the wind's eye: about the best point of sailing
	Clear = 6, Run = 900, Enough = 600, -- studs: water under the keel, how far ahead is looked, how much is enough
	Tries = 8, Every = 0.5, -- until the player's own machine says they stand on deck
}
local function openWater(cx: number, cz: number, hull: any, t: number): (number?, number, number, number)
	local w = wind()
	local bestRun, bestX, bestZ, bestYaw = nil :: number?, 0, 0, 0
	local function deep(x: number, z: number): boolean
		return z < NORTH_EDGE and Sea.covers(x, z) and Sea.depth(x, z, t) > hull.draft + SAIL.Clear
	end
	for _, r in SAIL.Rings do
		for i = 0, r == 0 and 0 or 11 do
			local x, z = cx + r * math.cos(i * math.pi / 6), cz + r * math.sin(i * math.pi / 6)
			-- she must float over her whole length and lie clear of other ships
			if deep(x, z) and #world:near(x, z, hull.length * 1.5) == 0 then
				for side = -1, 1, 2 do
					local a = math.atan2(-w.z, -w.x) + side * math.rad(SAIL.OffWind)
					local fx, fz = math.cos(a), math.sin(a)
					local run = 0
					if deep(x - fx * hull.length * 0.6, z - fz * hull.length * 0.6) then
						while run < SAIL.Run and deep(x + fx * (run + 50), z + fz * (run + 50)) do
							run += 50
						end
					end
					if run > (bestRun or hull.length) then
						bestRun, bestX, bestZ, bestYaw = run, x, z, math.atan2(-fx, -fz)
					end
				end
			end
		end
		if bestRun and bestRun >= SAIL.Enough then
			break
		end
	end
	return bestRun, bestX, bestZ, bestYaw
end

-- The whirlpool a place lies in, from the sea's own table.
function whirlAt(x: number, z: number): any
	return ShipWhirl.at(SeaConfig, x, z)
end

local function setSail(player: Player, root: BasePart, id: string): any
	local hull, t = ShipConfig.hull(id), workspace:GetServerTimeNow()
	local run, x, z, yaw = nil :: number?, 0, 0, 0
	if Sea.inside and Sea.inside(root.Position.X, root.Position.Z) and root.Position.Y > 60 then
		-- in Vessina's harbour: the first free berth there
		for _, b in Sea.berths do
			local bx, bz = Sea.Data.ox + b[1], Sea.Data.oz + b[2]
			if #world:near(bx, bz, hull.length * 0.75) == 0 then
				run, x, z, yaw = 1, bx, bz, b[3]
				break
			end
		end
	end
	if not run then
		run, x, z, yaw = openWater(root.Position.X, root.Position.Z, hull, t)
	end
	if not run then
		run, x, z, yaw = openWater(SAIL.Home.x, SAIL.Home.z, hull, t)
	end
	if not run then
		return { ok = false, msg = "No open water found, not even off Wine Sands." }
	end
	local ship = ShipService.spawn(id, Vector3.new(x, 0, z), yaw, { owner = player })
	local w = ShipDeck.wheel(id)
	local px, py, pz = w.x, w.y, w.z + 1.4
	task.spawn(function()
		for _ = 1, SAIL.Tries do
			local a, body, char = aboard[player], rootOf(player), player.Character
			if a and a.ship == ship.id or not body or not char or not world.ships[ship.id] then
				return
			end
			local wx, wy, wz = ShipSim.toWorld(ship.state, px, py + 4, pz)
			char:PivotTo(CFrame.new(wx, wy, wz) * CFrame.Angles(0, yaw, 0))
			remotes.Event:FireClient(player, "board", ship.id, px, py, pz)
			task.wait(SAIL.Every)
		end
	end)
	return { ok = true, msg = ("%s: you are aboard. Press E at %s, then %s."):format(hull.name, string.lower(ShipConfig.helmName(id)), hull.rowed and "row" or "make sail") }
end

-- F2 menu: ServerStorage.ShipAdmin:Invoke("catalog" | "spawn" | "sail" | "whirl" | "hit" | "mend" | "clear", player, args) -> { ok, msg } or the list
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
	if op == "sail" then
		local id = type(args) == "table" and args.id
		if not ShipConfig.Hulls[id] then
			return { ok = false, msg = "No such ship." }
		end
		return setSail(player, root, id)
	elseif op == "spawn" then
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
	elseif op == "whirl" then
		-- on the stream, 1,100 studs from the middle, with way on her
		local w = SeaConfig.SunlessOurs and SeaConfig.Whirls and SeaConfig.Whirls.upper
		if not w then
			return { ok = false, msg = "There is no whirlpool in this sea yet." }
		end
		local s = ship.state
		s.x, s.z = w.x + 1100, w.z
		s.yaw, s.pitch, s.roll, s.r, s.w = math.pi, 0, 0, 0, 0
		s.y, s.u, s.vy = Sea.height(s.x, s.z, s.t), 25, 0
		return { ok = true, msg = "She lies in the great whirlpool. Good luck." }
	elseif op == "mend" then
		world:repair(ship.id, 1)
		return { ok = true, msg = "She is whole again." }
	end
	return { ok = false, msg = "Unknown ship tool." }
end

-- The burning sea (OilService) says which hull lies in the fire; what that costs her is decided here. Without it nothing on the water burns.
local function watchFire()
	local module = ServerScriptService:WaitForChild("OilService", 30)
	if not module then
		return
	end
	local fire = require(module) :: any
	world.heat = fire.heat
	fire.Touched:Connect(function(id: number, share: number, x: number, z: number)
		world:scorch(id, share, x, z)
	end)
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
	world.whirls = whirlAt
	watchZones()
	watchFavour()
	remotes.Ask.OnServerEvent:Connect(onAsk)
	remotes.Input.OnServerEvent:Connect(onInput)
	remotes.Rider.OnServerEvent:Connect(onRider)
	folder.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(function(player)
		for _, ship in world.ships do
			if ship.helm == player then
				ShipService.freeHelm(ship)
			end
		end
		world:ownerLeft(player)
		muster("left", player)
		aboard[player], budget[player] = nil, nil
	end)
	Players.PlayerAdded:Connect(function(player)
		local ship = world:ownerBack(player, function(old)
			return old ~= nil and old.UserId == player.UserId
		end)
		if ship then
			muster("back", player, ship)
		end
	end)
	local hook = Instance.new("BindableFunction")
	hook.Name = "ShipAdmin"
	hook.OnInvoke = admin
	hook.Parent = ServerStorage
	task.spawn(watchFire)
	RunService.Heartbeat:Connect(beat)
end

return ShipService
]=] })
table.insert(NEW, { path = 'ServerScriptService.MusterService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: several people on one ship: signing on, posts, the captain's orders, the lookout, the wind on the sails, somebody overboard, a captain who loses the connection, shares.
-- Dependencies: ShipService (its tables .ask, .muster, .company), ReplicatedStorage.Ships (Muster, ShipConfig, CompanyData), Sea; optional LeviathanService; hooks GiveItem, SpawnLootBag.
-- Public: MusterService.start(), .of(shipId) -> muster?, .serving(player) -> ship?, sailor?, .crew(ship) -> { Player } aboard, .effects(ship), .refresh(ship), .share(ship, items), .say(ship, title, text, warn), .stand(player, post) and .over(player) for F2.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Ships = ReplicatedStorage:WaitForChild("Ships")
local Muster = require(Ships:WaitForChild("Muster")) :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local Data = require(Ships:WaitForChild("CompanyData")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
local ShipService = require(ServerScriptService:WaitForChild("ShipService")) :: any

local R = Muster.Rules
local BEAT = 0.5 -- seconds between two looks at every crewed ship

type Crewed = { m: any, trim: number, haulAt: number, haulBy: number?, seen: { [string]: number }, called: { [string]: number }, water: { [number]: number }, acting: number?, warned: boolean? }

local Service = {}
local crewed: { [number]: Crewed } = {}
local ask, on = ShipService.ask, ShipService.muster

---------------------------------------------------------------------- who is where

local function byId(userId: number): Player?
	return Players:GetPlayerByUserId(userId)
end

local function isAboard(shipId: number): (number) -> boolean
	return function(userId: number): boolean
		local p = byId(userId)
		return p ~= nil and (ShipService.riderAt(p)) == shipId
	end
end

function Service.of(shipId: number): any
	local c = crewed[shipId]
	return c and c.m or nil
end

-- The ship somebody stands on, if they are on her roll.
function Service.serving(player: Player): (any, any)
	local id = ShipService.riderAt(player)
	local c = id and crewed[id]
	local sailor = c and c.m.roll[player.UserId]
	return sailor and ShipService.get(id) or nil, sailor
end

function Service.crew(ship: any): { Player }
	local out = {}
	local c = crewed[ship.id]
	local aboard = isAboard(ship.id)
	for userId in c and c.m.roll or {} do
		if aboard(userId) then
			table.insert(out, byId(userId) :: Player)
		end
	end
	return out
end

function Service.say(ship: any, title: string, text: string, warn: boolean?)
	for _, p in Service.crew(ship) do
		ShipService.send(p, "word", title, text, warn == true)
	end
end

-- The whole roll, for those aboard. Sent when it changes and to whoever comes aboard.
local function describe(shipId: number): any
	local c = crewed[shipId]
	local roll, asks = {}, {}
	for userId, s in c.m.roll do
		table.insert(roll, { id = userId, name = s.name, rank = s.rank })
	end
	table.sort(roll, function(a, b)
		return a.rank == "captain" and b.rank ~= "captain" or a.rank == b.rank and a.id < b.id or a.rank == "mate" and b.rank == "hand"
	end)
	for userId, a in c.m.asks do
		table.insert(asks, { id = userId, name = a.name })
	end
	local at = {}
	for id, userId in c.m.at do
		at[id] = userId
	end
	return { ship = shipId, captain = c.m.captain, roll = roll, asks = asks, at = at }
end

local function publish(ship: any)
	local c = crewed[ship.id]
	if not c then
		return
	end
	local d = describe(ship.id)
	for _, p in Players:GetPlayers() do
		if (ShipService.riderAt(p)) == ship.id then
			ShipService.send(p, "muster", d)
		end
	end
	ShipService.tell(ship, "posts", ship.id, d.at) -- so that everyone in sight sees the hands step aside
end

---------------------------------------------------------------------- what posts do to the ship

function Service.effects(ship: any)
	local c = crewed[ship.id]
	if c then
		Muster.effects(c.m, ship.hands, c.trim)
	end
end

function Service.refresh(ship: any)
	local refresh = ShipService.company.refresh
	if not refresh or not refresh(ship) then
		-- a ship without a company: every post is worked, only the trim counts
		ship.hands.speed, ship.hands.accel = nil, nil
		Service.effects(ship)
	end
end

-- After any change of posts: the world's weapons, the crew's effect, everybody's picture.
local function changed(ship: any)
	local c = crewed[ship.id]
	if not c then
		return
	end
	local posts = {}
	for id, userId in c.m.at do
		for _, battery in Muster.Posts[id].batteries or {} do
			posts[battery] = byId(userId)
		end
	end
	ship.posts = posts
	if not c.m.at.sails then
		c.trim, c.haulBy = 1, nil
	end
	Service.refresh(ship)
	publish(ship)
end

local function syncCrew(ship: any, c: Crewed)
	table.clear(ship.crew)
	for userId in c.m.roll do
		local p = byId(userId)
		if p then
			ship.crew[p] = true
		end
	end
end

-- A player at the repairs has the hammer in hand: the same attributes the forge uses.
local function tools(player: Player?, on_: boolean)
	local char = player and player.Character
	if char then
		char:SetAttribute("CraftPhase", on_ and "hammer" or nil)
		char:SetAttribute("CraftTool", on_ and "Hammer" or nil)
		char:SetAttribute("CraftAction", on_ and "Forge" or nil)
	end
end

local function leavePost(ship: any, userId: number): string?
	local c = crewed[ship.id]
	local id = c and Muster.leave(c.m, userId)
	if not id then
		return nil
	end
	local p = byId(userId)
	if id == "mend" then
		tools(p, false)
	end
	if id == "helm" and p and ship.helm == p then
		ShipService.freeHelm(ship)
	end
	changed(ship)
	return id
end

---------------------------------------------------------------------- hooks of ShipService

function on.spawned(ship)
	if ship.owner then
		local now = ship.state.t
		crewed[ship.id] = { m = Muster.new(ship.owner.UserId, ship.owner.DisplayName), trim = 1, haulAt = now + R.Haul[1], seen = {}, called = {}, water = {} }
		ship.crew[ship.owner] = true
	end
end

on.say = Service.say
-- Is anybody up there to call out what the water does?
function on.lookout(ship): boolean
	local c = crewed[ship.id]
	return c ~= nil and (c.m.at.watch ~= nil or (ship.hands.count or 0) > 0)
end

-- Nobody is dropped into the sea because she is tied up or goes home: whoever is aboard stands on the pier.
function on.removed(ship, why: string)
	if crewed[ship.id] and (why == "moored" or why == "harbour") then
		local pier = ShipService.company.pier
		local at: Vector3? = pier and pier(ship.state.x, ship.state.z) or nil
		if at then
			local n = 0
			for _, p in Players:GetPlayers() do
				if (ShipService.riderAt(p)) == ship.id and p.Character then
					n += 1
					p.Character:PivotTo(CFrame.new(at + Vector3.new(3 * math.cos(n), 4, 3 * math.sin(n))))
				end
			end
		end
	end
	crewed[ship.id] = nil
end

-- May this player take the wheel? A captain always may, also out of a mate's hands.
function on.mayHelm(player: Player, ship, at: any): (boolean, string?)
	local c = crewed[ship.id]
	if not c then
		return true, nil
	end
	local ok, why = Muster.mayTake(c.m, ship.hull, "helm", player.UserId, at.x, at.z)
	if ok and ship.helm and ship.helm ~= player then
		ShipService.freeHelm(ship)
	end
	return ok, why
end

function on.helm(ship, player: Player?)
	local c = crewed[ship.id]
	if not c then
		return
	end
	if player then
		Muster.take(c.m, "helm", player.UserId)
	else
		c.m.at.helm = nil
	end
	changed(ship)
end

-- Somebody came aboard (ship) or is off the deck (nil).
function on.rider(player: Player, shipId: number?, before: number?)
	if before and before ~= shipId and crewed[before] then
		local ship, c = ShipService.get(before), crewed[before]
		if ship then
			leavePost(ship, player.UserId)
			if c.m.roll[player.UserId] then
				c.water[player.UserId] = ship.state.t -- perhaps only a step onto the pier: the next beat looks
			end
		end
		ShipService.send(player, "muster", nil)
		if ShipService.company.ashore then
			ShipService.company.ashore(player)
		end
	end
	if shipId and crewed[shipId] then
		local c = crewed[shipId]
		if c.water[player.UserId] == -1 then
			Service.say(ShipService.get(shipId), player.DisplayName .. " is back aboard", "Wet through and in one piece.")
		end
		c.water[player.UserId] = nil
		ShipService.send(player, "muster", describe(shipId))
		if c.m.roll[player.UserId] and ShipService.company.aboard then
			ShipService.company.aboard(player)
		end
	end
end

-- The connection is gone. A captain's ship stays under whoever is left aboard, for a while.
function on.left(player: Player)
	for shipId, c in crewed do
		local ship = ShipService.get(shipId)
		if ship and c.m.roll[player.UserId] then
			c.water[player.UserId], ship.crew[player] = nil, nil
			leavePost(ship, player.UserId)
			if c.m.captain == player.UserId then
				local aboard = isAboard(shipId)
				local who = Muster.acting(c.m, function(userId)
					return userId ~= player.UserId and aboard(userId)
				end)
				if who then
					c.acting, c.warned = who, false
					ship.keep = ship.state.t + R.Orphan
					Service.say(ship, "The captain is gone", c.m.roll[who].name .. " has the ship until they are back.", true)
					publish(ship)
				end
			end
		end
	end
end

function on.back(player: Player, ship)
	local c = crewed[ship.id]
	if c then
		c.acting, ship.keep = nil, nil
		ship.crew[player] = true
		Service.say(ship, "The captain is back", "She is " .. player.DisplayName .. "'s again.")
		publish(ship)
	end
end

-- The captain wants a volley from bows a player holds: the order goes to the gunner. After a few in vain the hands take over again.
function on.loose(ship, battery: string)
	local c = crewed[ship.id]
	local holder = ship.posts and ship.posts[battery]
	if not c or not holder then
		return
	end
	local id = Muster.postOf(c.m, holder.UserId)
	if id and Muster.unheard(c.m, id, ship.state.t) then
		leavePost(ship, holder.UserId)
		ShipService.send(holder, "word", "The hands take over", "The captain called and nobody loosed.", true)
	else
		ShipService.send(holder, "order", "loose")
	end
end

function on.fired(ship, battery: string)
	local c = crewed[ship.id]
	for id, post in c and Muster.Posts or {} do
		if table.find(post.batteries or {}, battery) then
			c.m.deaf[id] = nil
		end
	end
end

-- The captain sets the sails or calls the brace: whoever works them hears it.
function on.orders(ship, sail: number, sailBefore: number)
	local c = crewed[ship.id]
	local p = c and c.m.at.sails and byId(c.m.at.sails)
	if p and sail ~= sailBefore then
		ShipService.send(p, "order", "sail", ShipConfig.stageName(ship.hull, sail))
	end
end

---------------------------------------------------------------------- what clients ask

local function here(player: Player): (any, Crewed?, Vector3?)
	local id, at = ShipService.riderAt(player)
	if not id or not crewed[id] then
		return nil, nil, nil
	end
	return ShipService.get(id), crewed[id], at
end

function ask.post(player: Player, id: any)
	local ship, c, at = here(player)
	if not ship or not c or not at then
		return false, "not aboard"
	elseif id == "helm" then
		return ShipService.takeHelm(player, ship.id)
	elseif ship.damage.sinkingAt then
		return false, "sinking"
	end
	local ok, why = Muster.mayTake(c.m, ship.hull, id, player.UserId, at.X, at.Z)
	if not ok then
		return false, why
	end
	if ship.helm == player then
		ShipService.freeHelm(ship)
	end
	leavePost(ship, player.UserId)
	Muster.take(c.m, id, player.UserId)
	if id == "mend" then
		tools(player, true)
	end
	c.haulAt = ship.state.t + Muster.nextHaul(math.random())
	changed(ship)
	return true, nil
end

function ask.unpost(player: Player)
	local ship = here(player)
	if ship then
		leavePost(ship, player.UserId)
	end
	return true, nil
end

function ask.sign(player: Player)
	local ship, c = here(player)
	if not ship or not c then
		return false, "not aboard"
	end
	local ok, why = Muster.ask(c.m, player.UserId, player.DisplayName, ship.state.t)
	if ok then
		publish(ship)
		for _, p in Service.crew(ship) do
			if Muster.commands(c.m, p.UserId) then
				ShipService.send(p, "signing", player.UserId, player.DisplayName)
			end
		end
	end
	return ok, why
end

function ask.answer(player: Player, userId: any, yes: any)
	local ship, c = here(player)
	if not ship or not c or not Muster.answer(c.m, player.UserId, userId, yes == true, ship.state.t) then
		return false, "nothing to answer"
	end
	syncCrew(ship, c)
	publish(ship)
	local p = byId(userId)
	if p then
		if yes == true then
			Service.say(ship, p.DisplayName .. " signs on", "One more name on the roll.")
			if ShipService.company.aboard then
				ShipService.company.aboard(p)
			end
		else
			ShipService.send(p, "word", "Not on this ship", "The captain has all the hands they want.", true)
		end
	end
	return true, nil
end

function ask.rank(player: Player, userId: any, rank: any)
	local ship, c = here(player)
	if not ship or not c or not Muster.rank(c.m, player.UserId, userId, rank) then
		return false, "the captain's to say"
	end
	local p = byId(userId)
	if p and ship.helm == p and rank == "hand" then
		ShipService.freeHelm(ship)
	end
	changed(ship)
	if p then
		ShipService.send(p, "word", rank == "mate" and "You are mate" or "You are one of the crew", rank == "mate" and "The wheel and the lantern are yours, too." or "The wheel is the captain's.")
	end
	return true, nil
end

function ask.dismiss(player: Player, userId: any)
	local ship, c = here(player)
	local p = type(userId) == "number" and byId(userId) or nil
	if ship and p and ship.helm == p and c and c.m.captain == player.UserId then
		ShipService.freeHelm(ship)
	end
	if not ship or not c or not Muster.dismiss(c.m, player.UserId, userId) then
		return false, "the captain's to say"
	end
	syncCrew(ship, c)
	changed(ship)
	if p then
		ShipService.send(p, "word", "You are off the roll", "Whatever you earn aboard is no longer shared with you.", true)
		if ShipService.company.ashore then
			ShipService.company.ashore(p)
		end
	end
	return true, nil
end

-- The captain sends somebody to a post. They answer by going there.
function ask.call(player: Player, userId: any, post: any)
	local ship, c = here(player)
	local p = type(userId) == "number" and byId(userId) or nil
	if not ship or not c or not p or not Muster.commands(c.m, player.UserId) or not c.m.roll[userId] or type(post) ~= "string" or not Muster.post(ship.hull, post) then
		return false, "the captain's to say"
	end
	ShipService.send(p, "order", "post", post)
	return true, nil
end

function ask.haul(player: Player)
	local ship, c = here(player)
	if not ship or not c or c.m.at.sails ~= player.UserId or not c.haulBy then
		return false, nil
	end
	c.haulBy, c.trim = nil, 1
	c.haulAt = ship.state.t + Muster.nextHaul(math.random())
	Service.refresh(ship)
	ShipService.send(player, "order", "hauled")
	return true, nil
end

function ask.stroke(player: Player)
	local ship, c = here(player)
	local stroke = ShipService.company.stroke
	if not ship or not c or c.m.at.mend ~= player.UserId or not stroke then
		return false, nil
	end
	local ok, why = stroke(ship)
	local char = player.Character
	if ok and char then
		-- the smith's hammer stroke, seen by everyone (CraftAnim plays it from these attributes)
		char:SetAttribute("CraftSwing", (char:GetAttribute("CraftSwing") or 0) + 1)
	end
	if not ok and why then
		ShipService.send(player, "word", "Nothing to mend now", why)
	end
	return true, nil
end

---------------------------------------------------------------------- the lookout

local function optional(name: string): any
	local m = ServerScriptService:FindFirstChild(name)
	return m and require(m) or nil
end

-- Everything there is to call out, whoever holds the post.
local function sights(ship: any): { any }
	local h = Lighting.ClockTime
	local far = (h < 5.6 or h > 19) and R.SightDark or R.Sight
	local x, z, list = ship.state.x, ship.state.z, {}
	for _, s in ShipService.near(x, z, far) do
		if s.id ~= ship.id then
			table.insert(list, { key = "s" .. s.id, name = ShipConfig.hull(s.hull).name, x = s.x, z = s.z, ship = s.id })
		end
	end
	local beasts = optional("LeviathanService")
	for _, b in beasts and beasts.near and beasts.near(x, z, far) or {} do
		if b.x and b.z then
			table.insert(list, { key = "b" .. tostring(b.id), name = b.up and "Something great above the water" or "A shadow under the water", x = b.x, z = b.z, warn = true })
		end
	end
	for id, p in Data.Harbours do
		if (p.x - x) ^ 2 + (p.z - z) ^ 2 < far * far then
			table.insert(list, { key = "h" .. id, name = p.name, x = p.x, z = p.z })
		end
	end
	return list
end

local function callOut(ship: any, c: Crewed, s: any, by: string?)
	c.called[s.key] = ship.state.t
	local where = Muster.bearing(ship.state.yaw, s.x - ship.state.x, s.z - ship.state.z)
	for _, p in Service.crew(ship) do
		ShipService.send(p, "sighted", s.key, s.name, s.x, s.z, where, by, s.warn == true, s.ship)
	end
end

function ask.sight(player: Player, yaw: any)
	local ship, c = here(player)
	if not ship or not c or c.m.at.watch ~= player.UserId or type(yaw) ~= "number" or yaw ~= yaw then
		return false, nil
	end
	local best, close = nil, R.Aim
	for _, s in sights(ship) do
		local a = math.atan2(-(s.x - ship.state.x), -(s.z - ship.state.z)) - yaw
		local off = math.abs((a + math.pi) % (2 * math.pi) - math.pi)
		if off < close then
			best, close = s, off
		end
	end
	if not best then
		return false, "nothing there"
	end
	callOut(ship, c, best, player.DisplayName)
	return true, nil
end

-- The hired lookout, or the next pair of eyes when a player at the post says nothing.
local function watch(ship: any, c: Crewed)
	if (ship.hands.count or 1) <= 0 or #Service.crew(ship) == 0 then
		return
	end
	local need, now = c.m.at.watch and R.SightLate or R.SightEvery, ship.state.t
	local there = {}
	for _, s in sights(ship) do
		there[s.key] = true
		c.seen[s.key] = c.seen[s.key] or now
		if now - c.seen[s.key] >= need and not c.called[s.key] then
			callOut(ship, c, s, nil)
		end
	end
	for key in c.seen do
		if not there[key] then
			c.seen[key], c.called[key] = nil, nil
		end
	end
end

---------------------------------------------------------------------- the beat

local function wind(ship: any, c: Crewed)
	local now = ship.state.t
	local userId = c.m.at.sails
	if not userId then
		return
	end
	if c.haulBy then
		if now > c.haulBy and c.trim == 1 then
			if (ship.hands.count or 0) > 0 then
				-- there are hands enough to do it for them, a little late
				c.haulBy, c.haulAt = nil, now + Muster.nextHaul(math.random())
				ShipService.send(byId(userId), "order", "hauled", "late")
			else
				c.trim = R.HaulLoss
				Service.refresh(ship)
			end
		end
	elseif now > c.haulAt and ship.state.sail > 0.6 then
		c.haulBy = now + R.HaulTime
		ShipService.send(byId(userId), "order", "haul", R.HaulTime)
	end
end

local function overboard(ship: any, c: Crewed)
	for userId, since in c.water do
		local p = byId(userId)
		local root = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not p or not root then
			c.water[userId] = nil
			continue
		end
		local at = root.Position
		local gone = (at.X - ship.state.x) ^ 2 + (at.Z - ship.state.z) ^ 2 > R.Overboard ^ 2
		if gone then
			c.water[userId] = nil
		elseif since ~= -1 and ship.state.t - since > 1 then
			if Sea.depth(at.X, at.Z, ship.state.t) > 5 and at.Y < Sea.height(at.X, at.Z, ship.state.t) + 3 then
				c.water[userId] = -1 -- in the water, and told
				local where = Muster.bearing(ship.state.yaw, at.X - ship.state.x, at.Z - ship.state.z)
				for _, mate in Service.crew(ship) do
					ShipService.send(mate, "overboard", userId, p.DisplayName, where, (root.Parent :: Instance):GetAttribute("SeaDive") == true)
				end
			else
				c.water[userId] = nil -- on a pier or another deck
			end
		end
	end
end

local function orphan(ship: any, c: Crewed)
	if not ship.keep then
		return
	end
	local left = ship.keep - ship.state.t
	if #Service.crew(ship) == 0 then
		ship.keep = 0
	elseif left < R.OrphanWarn and not c.warned then
		c.warned = true
		Service.say(ship, "She makes for harbour", "The captain has not come back. In a minute she is taken in.", true)
	end
end

local function beat(dt: number)
	for shipId, c in crewed do
		local ship = ShipService.get(shipId)
		if ship and not ship.damage.sinkingAt then
			local aboard = isAboard(shipId)
			local asked = next(c.m.asks) ~= nil
			Muster.serve(c.m, aboard, ship.state.t, dt)
			if asked and next(c.m.asks) == nil then
				publish(ship)
			end
			for id, userId in table.clone(c.m.at) do
				local p = byId(userId)
				local on_, at = nil, nil
				if p then
					on_, at = ShipService.riderAt(p)
				end
				local place = Muster.post(ship.hull, id)
				local stage = id == "mend" and ShipDeck.stage(ship.hull) or nil
				local over = stage and at and math.abs(at.X - stage.x) < 4 and math.abs(at.Z - stage.z) < stage.length -- at work on the plank over the side
				if on_ ~= shipId or not at or not over and (at.X - place.x) ^ 2 + (at.Z - place.z) ^ 2 > R.Leash ^ 2 then
					leavePost(ship, userId)
				end
			end
			wind(ship, c)
			watch(ship, c)
			overboard(ship, c)
			orphan(ship, c)
		end
	end
end

---------------------------------------------------------------------- shares

local function hook(name: string, ...: any): any
	local b = ServerStorage:FindFirstChild(name)
	if not b or not b:IsA("BindableFunction") then
		return nil
	end
	local r = table.pack(pcall(b.Invoke, b, ...))
	if not r[1] then
		warn("MusterService: " .. name .. " failed:", r[2])
		return nil
	end
	return r[2]
end

-- Spoils for everyone who earned them. What does not fit into a pack lies at that player's feet.
function Service.share(ship: any, items: { [string]: number })
	local c = crewed[ship.id]
	local parts = c and Muster.split(c.m, items, ship.state.t, function(userId)
		return byId(userId) ~= nil
	end) or {}
	for userId, mine in parts do
		local p = byId(userId) :: Player
		local over = {}
		for id, n in mine do
			local left = hook("GiveItem", p, id, n) or 0
			if left > 0 then
				table.insert(over, { id = id, count = left })
			end
		end
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if #over > 0 and root then
			hook("SpawnLootBag", root.Position, over)
		end
		ShipService.send(p, "share", mine)
	end
end
on.share = Service.share

---------------------------------------------------------------------- F2 and start

-- F2: puts the player at a post, wherever they stand on deck.
function Service.stand(player: Player, id: string): string
	local ship, c = here(player)
	if not ship or not c then
		return "Stand on your own ship first."
	end
	local place = Muster.post(ship.hull, id)
	if not place then
		return "She has no such post."
	end
	ShipService.send(player, "board", ship.id, place.x, place.y, place.z)
	c.m.roll[player.UserId] = c.m.roll[player.UserId] or { rank = "hand", name = player.DisplayName, served = 0, seen = ship.state.t }
	return Muster.Posts[id].name .. ": press E there."
end

-- F2: over the side with this player.
function Service.over(player: Player): string
	local ship, _, at = here(player)
	local char = player.Character
	if not ship or not at or not char then
		return "Stand on a ship first."
	end
	local side = at.X < 0 and -1 or 1
	local x, y, z = ShipService.toWorld(ship.id, side * (ShipConfig.hull(ship.hull).beam / 2 + 14), at.Y + 6, at.Z)
	char:PivotTo(CFrame.new(x, y, z))
	return "Over the side. Climb back aboard."
end

function Service.start()
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= BEAT then
			beat(since)
			since = 0
		end
	end)
end

return Service
]=] })
table.insert(NEW, { path = 'ServerScriptService.CompanyService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: owns each character's ship's company on the server: saving (field `ship` of the character), harbours, putting to sea, mooring, the clock at sea, paying.
-- Dependencies: ReplicatedStorage.Ships (Company, CompanyData, ShipConfig, ShipSim), ShipService, CraftService (gold), hooks GiveItem / TakeItem / CountItem, ReplicatedStorage.Sea; optional LeviathanService, Leviathans.LeviathanItems, SeaFavourService.
-- Public: CompanyService.init({ current, notify }), .start(), .state(player) -> Company.C?, .place(player) -> Place, .push(player), .dread(player, by); hook ServerStorage.CompanyAdmin.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Ships = ReplicatedStorage:WaitForChild("Ships")
local Company = require(Ships:WaitForChild("Company")) :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local Data = require(Ships:WaitForChild("CompanyData")) :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipService = require(ServerScriptService:WaitForChild("ShipService")) :: any
local MusterService = require(ServerScriptService:WaitForChild("MusterService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any

local R = Data.Rules
local ASKS = 6 -- requests a second, per player
local HAVE = { "ShipTimber", "SailCanvas", "WhaleBone", "WhaleSinew", "WhaleOil", "Bar_Iron", "Bar_Copper", "Bar_Lead", "Bar_Silver", "Bandage", "Ration", "PathCoin",
	"LeviathanRib", "LeviathanFin", "LeviathanVertebra", "LeviathanSinew", "LeviathanTusk", "LeviathanHide", "SeamPlate", "BogOak", "CopperSheathing", "ShipsBell" }

local Service = {}
local host: any = nil
local ask: RemoteFunction
local tell: RemoteEvent
local cleaned: { [Player]: any } = {}
local afloat: { [Player]: number } = {} -- the ship each captain has at sea
local captains: { [number]: Player } = {}
local mending: { [Player]: { done: number, paid: number } } = {}
local lostAway: { [number]: string } = {} -- user id -> the hull that went down while its captain had no connection
local budget: { [Player]: { left: number, at: number } } = {}
local IDLE = 8 -- seconds without a blow of the hammer until a player's repairs count as laid down
local whisperAt: { [Player]: number } = {}

---------------------------------------------------------------------- state

function Service.init(h: any)
	host = h
end

function Service.state(player: Player): any
	local c = host and host.current(player)
	if not c then
		return nil
	end
	if cleaned[player] ~= c then
		c.ship = Company.clean(c.ship)
		cleaned[player] = c
	end
	return c.ship
end

local function hook(name: string, ...: any): any
	local b = ServerStorage:FindFirstChild(name)
	return b and b:IsA("BindableFunction") and b:Invoke(...) or nil
end

local function craft(): any
	local m = ServerScriptService:FindFirstChild("CraftService")
	return m and require(m) or nil
end

local function optional(name: string): any
	local m = ServerScriptService:FindFirstChild(name)
	return m and require(m) or nil
end

-- Parts, officers and the sea goddess's favour. The boons on ShipConfig.Stats reach the hull through ShipService; here they count for the crew.
local function statsOf(player: Player, c: any): { [string]: number }
	local stats = Company.stats(c)
	local favour = optional("SeaFavourService")
	local boons = favour and favour.get(player) or {}
	for _, stat in Data.CompanyStats do
		if boons[stat] then
			stats[stat] = (stats[stat] or 1) * boons[stat]
		end
	end
	stats.oil = (stats.oil or 1) * (boons.oil or 1)
	return stats
end

---------------------------------------------------------------------- where a captain is

local function marker(name: string): Vector3?
	local map = workspace:FindFirstChild("ElysiumMap")
	local all = map and map:FindFirstChild("Locations")
	local m = all and all:FindFirstChild(name)
	return m and m:IsA("PVInstance") and m:GetPivot().Position or nil
end

local function harbourAt(x: number, z: number): string?
	for id, h in Data.Harbours do
		local at = marker(h.at)
		local hx, hz = at and at.X or h.x, at and at.Z or h.z
		if (x - hx) ^ 2 + (z - hz) ^ 2 < R.Reach * R.Reach then
			return id
		end
	end
	return nil
end

local function isNight(): boolean
	local h = Lighting.ClockTime
	return h < 5.6 or h > 19
end

local function shipOf(player: Player): any
	local id = afloat[player]
	return id and ShipService.get(id) or nil
end

local function placeAt(x: number, z: number): any
	local beasts = optional("LeviathanService")
	local near: { any } = beasts and beasts.near and beasts.near(x, z, R.BeastRange) or {}
	return {
		deep = Sea.deepness(x, z), shore = (Sea.shore(x, z)), night = isNight(), harbour = harbourAt(x, z), beast = #near > 0,
	}
end

-- The ship counts when she is out and the captain is aboard; otherwise the captain's own two feet.
function Service.place(player: Player): any
	local ship = shipOf(player)
	if ship and ShipService.riderAt(player) == ship.id then
		return placeAt(ship.state.x, ship.state.z)
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and placeAt(root.Position.X, root.Position.Z) or { deep = 0, shore = 0, night = false, harbour = nil, beast = false }
end

---------------------------------------------------------------------- what the client sees

local function view(player: Player, crewed: boolean?): any
	local c = Service.state(player)
	if not c then
		return nil
	end
	local place, stats, ship = Service.place(player), statsOf(player, c), shipOf(player)
	local rate, why = Company.dreadRate(c, place, stats)
	if crewed then
		-- one of the crew reads the captain's book, without the captain's purse and pack
		return {
			c = c, place = place, rate = rate, why = why, gold = 0, have = {}, parts = {}, crew = player.DisplayName,
			out = ship and { id = ship.id, hp = ship.damage.health / ship.damage.maxHealth, sl = ship.damage.sails / ship.damage.maxSails, mast = ship.damage.mast } or nil,
			mending = mending[player] ~= nil, wages = Company.wages(c), prayed = 0,
		}
	end
	local have = {}
	for _, id in HAVE do
		have[id] = hook("CountItem", player, id) or 0
	end
	local parts = {}
	for id in Data.Parts do
		parts[id] = hook("CountItem", player, id) or 0
	end
	for id in Company.greatParts() do
		parts[id] = hook("CountItem", player, id) or 0
	end
	local gold = craft()
	return {
		c = c, place = place, rate = rate, why = why, gold = gold and gold.gold(player) or 0, have = have, parts = parts,
		out = ship and { id = ship.id, hp = ship.damage.health / ship.damage.maxHealth, sl = ship.damage.sails / ship.damage.maxSails, mast = ship.damage.mast } or nil,
		mending = mending[player] ~= nil, wages = Company.wages(c), prayed = math.max(0, R.PetitionEvery - (os.time() - c.prayed)),
	}
end

-- Whose company somebody serves in just now, if it is not their own: the captain, and whether they are mate there.
local function captainOf(player: Player): (Player?, boolean)
	local ship, sailor = MusterService.serving(player)
	local captain = ship and captains[ship.id]
	if captain and captain ~= player then
		return captain, sailor.rank == "mate"
	end
	return nil, false
end

function Service.push(player: Player)
	local captain = captainOf(player)
	local v = captain and view(captain, true) or not captain and view(player)
	if v then
		tell:FireClient(player, "State", v)
	end
end

local function say(player: Player, title: string, text: string, warn: boolean?)
	tell:FireClient(player, "Say", title, text, warn == true)
end

-- What happens to the ship is everybody's business who sails on her.
local function sayAll(player: Player, title: string, text: string, warn: boolean?)
	say(player, title, text, warn)
	local ship = shipOf(player)
	for _, p in ship and MusterService.crew(ship) or {} do
		if p ~= player then
			say(p, title, text, warn)
		end
	end
end

-- What follows from one beat of the clock, a blow or a prayer.
local function report(player: Player, c: any, out: { any })
	local ship = shipOf(player)
	for _, e in out do
		if e.kind == "band" or e.kind == "calmer" then
			local lines = e.kind == "band" and Data.Whispers[e.band]
			local now = os.clock()
			if lines and now - (whisperAt[player] or -1000) > R.Whisper then
				whisperAt[player] = now
				local voices = {}
				for id in c.offs do
					if Data.Voices[id] and Data.Voices[id][e.band] then
						table.insert(voices, id)
					end
				end
				if #voices > 0 then
					local id = voices[math.random(#voices)]
					sayAll(player, Data.Officers[id].name, Data.Voices[id][e.band], e.band >= 3)
				else
					sayAll(player, Data.Bands[e.band].name, lines[math.random(#lines)], e.band >= 3)
				end
			end
			tell:FireClient(player, "Band", e.band)
		elseif e.kind == "hungry" then
			sayAll(player, "The stores are gone", "They look at the empty barrels, and then at you.", true)
		elseif e.kind == "low" then
			sayAll(player, "Three barrels left", "Bread and water for a little while yet.")
		elseif e.kind == "dark" then
			sayAll(player, "The lantern is out", "There is no oil left to feed it.", true)
		elseif e.kind == "lost" then
			sayAll(player, e.hands == 1 and "A hand is lost" or e.hands .. " hands are lost", c.hands .. " still stand.", true)
		elseif e.kind == "steadied" then
			sayAll(player, Data.Officers[e.officer].name .. " stands between you", "It was close. It will not work twice on this voyage.", true)
		elseif e.kind == "break" then
			sayAll(player, "They will not go on", e.hands .. " take the boat. For a while nobody answers the wheel.", true)
			if ship then
				local who = ship.helm
				local world = ShipService.world()
				ShipService.freeHelm(ship)
				ship.input.sail, ship.input.rudder = 0, 0
				world:hold(ship.id, "crew", 0.85, e.seconds)
				tell:FireClient(who or player, "Break", e.seconds)
			end
		end
	end
end

local function trim(player: Player, c: any)
	local ship = shipOf(player)
	if ship then
		Company.crew(c, ship.hands).count = c.hands
		MusterService.effects(ship)
		ship.lit = c.lamp and R.NoiseLit or nil
	end
end

---------------------------------------------------------------------- paying: all or nothing, without a yield between look and take

local function pay(player: Player, cost: any): (boolean, string?)
	local bank = craft()
	if cost.gold > 0 and (not bank or bank.gold(player) < cost.gold) then
		return false, "You are short of gold."
	end
	for id, n in cost.items do
		if (hook("CountItem", player, id) or 0) < n then
			return false, "You lack what it takes."
		end
	end
	if cost.gold > 0 and not bank.spendGold(player, cost.gold) then
		return false, "You are short of gold."
	end
	for id, n in cost.items do
		hook("TakeItem", player, id, n)
	end
	return true, nil
end

-- "give:<item>" lines hand a part over. A full pack leaves it on the ground beside the player, never nowhere.
local function deliver(player: Player, line: string?): string?
	local id = line and line:match("^give:(.+)$")
	if not id then
		return line
	end
	local over = hook("GiveItem", player, id, 1) or 0
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if over > 0 and root then
		hook("SpawnLootBag", root.Position, { { id = id, count = 1 } })
		return "Your pack is full. It lies at your feet."
	end
	return nil
end

---------------------------------------------------------------------- putting to sea and coming home

local do_: { [string]: (Player, any, any, any, Player?) -> (boolean, string?) } = {}

-- The nearest water deep enough for her, straight out from where the captain stands.
local function berth(player: Player, hullId: string): (Vector3?, number)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil, 0
	end
	local hull, p, t = ShipConfig.hull(hullId), root.Position, workspace:GetServerTimeNow()
	local _, ox, oz = Sea.shore(p.X, p.Z)
	for gap = hull.length * 0.55, R.Reach, 14 do
		local x, z = p.X + ox * gap, p.Z + oz * gap
		if Sea.depth(x, z, t) > hull.draft + 4 and #ShipService.near(x, z, hull.length) == 0 then
			return Vector3.new(x, 0, z), math.atan2(-ox, -oz)
		end
	end
	return nil, 0
end

local function spender(player: Player, c: any): (string) -> boolean
	return function(weapon: string): boolean
		local ok = Company.spend(c, weapon, statsOf(player, c))
		if not ok then
			say(player, "No oil", "The hold has none left for that.", true)
		end
		return ok
	end
end

-- Back within a minute after the connection was lost: the ship still lies there and is theirs again (ShipWorld.ownerBack).
local function adopt(player: Player, c: any)
	for id, ship in ShipService.world().ships do
		if ship.owner == player and ship.hull == c.ship and not captains[id] and not ship.damage.sinkingAt then
			afloat[player], captains[id] = id, player
			ship.spend = spender(player, c)
			local was = ship.book
			if was and was ~= c then
				-- the crew sailed on without them: what they used is used
				c.hold.oil, c.hands = math.min(c.hold.oil, was.hold.oil), math.min(c.hands, was.hands)
			end
			ship.book = c
		end
	end
end

function do_.launch(player, c, _, place)
	local h = Company.hulk(c)
	adopt(player, c)
	if not place.harbour or not h then
		return false, "You have no ship here."
	elseif shipOf(player) then
		return false, "She is at sea already."
	elseif h.down then
		return false, "She lies on the bottom. Raise her first."
	elseif h.hp <= ShipConfig.Combat.Crippled then
		return false, "She would not reach the harbour mouth. Have her repaired."
	end
	local at, yaw = berth(player, c.ship)
	if not at then
		return false, "There is no free water deep enough for her here."
	end
	local ship = ShipService.spawn(c.ship, at, yaw, {
		owner = player, stats = Company.stats(c), hp = h.hp, sl = h.sl,
		spend = spender(player, c), fit = Company.fitted(c),
	})
	afloat[player], captains[ship.id], ship.book = ship.id, player, c
	c.away = 0
	ShipService.boons(ship.id)
	trim(player, c)
	return true, "She lies off the pier. Go aboard."
end

-- Tied up: what she is worth now is what she will be worth next time, and the crew is paid.
local function settle(player: Player, c: any, ship: any)
	local h, d = Company.hulk(c), ship.damage
	if h then
		h.hp, h.sl = d.health / d.maxHealth, d.sails / d.maxSails
	end
	if c.away < R.Voyage then
		return
	end
	c.sound += 1 -- a voyage worth a page
	local wages, bank = Company.wages(c), craft()
	local paid = wages == 0 or bank ~= nil and bank.spendGold(player, wages)
	local left = Company.dock(c, paid)
	if paid then
		say(player, "The hands are paid", wages .. " gold. The voyage goes into the log.")
	else
		say(player, "You cannot pay them", left .. " hands walk down the pier and do not look back.", true)
	end
end

function do_.moor(player, c, _, place)
	local ship = shipOf(player)
	if not ship then
		return false, "She is not at sea."
	elseif not place.harbour or harbourAt(ship.state.x, ship.state.z) ~= place.harbour then
		return false, "Bring her to the pier first."
	elseif math.abs(ship.state.u) > R.MoorSpeed then
		return false, "Take the way off her first."
	elseif ship.state.t - ship.damage.lastHit < ShipConfig.Combat.CombatHold then
		return false, "Not in the middle of a fight."
	end
	settle(player, c, ship)
	ShipService.remove(ship.id, "moored")
	return true, "She is tied up."
end

---------------------------------------------------------------------- repairs and prayers at sea

-- by: the mate, when the order is theirs
function do_.mend(player, c, _, _, by)
	local ship = shipOf(player)
	if not ship or ShipService.riderAt(by or player) ~= ship.id then
		return false, "Not from here."
	elseif mending[player] then
		mending[player] = nil
		return true, nil
	elseif ship.state.t - ship.damage.lastHit < R.MendQuiet then
		return false, "Not while they are shooting at you."
	end
	local d = ship.damage
	local m = MusterService.of(ship.id)
	local job, why = Company.mendCost(c, d.health / d.maxHealth, d.sails / d.maxSails, d.mast, statsOf(player, c), m ~= nil and m.at.mend ~= nil)
	if not job then
		return false, why
	end
	mending[player] = { done = 0, paid = 0, stroke = os.clock() }
	local holder = m and m.at.mend and Players:GetPlayerByUserId(m.at.mend)
	if holder and holder ~= (by or player) then
		ShipService.send(holder, "order", "mend")
	end
	return true, holder and "The word goes to the repairs. Keep her slow." or "Hands to repairs. Keep her slow."
end

-- A player's hammer at the repairs. It starts the work by itself; the hold and the rules are the same as for the hands.
local function stroke(ship: any): (boolean, string?)
	local player = captains[ship.id]
	local c = player and Service.state(player)
	if not c then
		return false, nil
	end
	local m = mending[player]
	if not m then
		if ship.state.t - ship.damage.lastHit < R.MendQuiet then
			return false, "Not while they are shooting at you."
		end
		local d = ship.damage
		local job, why = Company.mendCost(c, d.health / d.maxHealth, d.sails / d.maxSails, d.mast, statsOf(player, c), true)
		if not job then
			return false, why
		end
		m = { done = 0, paid = 0, own = true }
		mending[player] = m
	end
	m.stroke = os.clock()
	return true, nil
end

local function mendBeat(player: Player, c: any, ship: any, dt: number)
	local m = mending[player]
	if not m then
		return
	end
	local d = ship.damage
	if ship.state.t - d.lastHit < R.MendQuiet or d.sinkingAt then
		mending[player] = nil
		sayAll(player, "The repairs stop", "All hands to their posts.", true)
		return
	end
	local crew = MusterService.of(ship.id)
	local manned = crew ~= nil and crew.at.mend ~= nil
	local idle = os.clock() - (m.stroke or 0)
	if manned and idle > IDLE or not manned and m.own then
		mending[player] = nil -- the hammer was laid down; the captain's order would keep the hands at it
		return
	elseif manned and idle > Muster.Rules.Stroke then
		return
	end
	m.done += ship.input.sail > 1 and dt * 0.4 or dt -- under more than battle sail the hands are busy aloft
	if m.done < Company.mendSeconds(c, manned) then
		return
	end
	m.done = 0
	local stats = statsOf(player, c)
	local job, why = Company.mendCost(c, d.health / d.maxHealth, d.sails / d.maxSails, d.mast, stats, manned)
	if not job then
		mending[player] = nil
		sayAll(player, "The repairs are done", why or "")
		return
	end
	m.paid += job.timber -- a good shipwright gets more than one step out of a baulk
	while m.paid >= 1 and c.hold.timber > 0 do
		m.paid -= 1
		c.hold.timber -= 1
	end
	c.hold.canvas -= job.canvas
	ShipService.world():patch(ship.id, job.hull, job.sails, job.mast)
	if job.mast then
		sayAll(player, "A new mast stands", "It is shorter than the old one, and nobody says so.")
	end
end

function do_.petition(player, c, _, place)
	local ship = shipOf(player)
	if not ship or place.harbour then
		return false, "She listens out there, and nowhere else."
	end
	local ok, why = Company.petition(c, os.time())
	if not ok then
		return false, why
	elseif (hook("CountItem", player, "PathCoin") or 0) < 1 then
		return false, "It takes a Path Coin, a fish and your name. You have no coin."
	end
	hook("TakeItem", player, "PathCoin", 1)
	local out = {}
	Company.petitioned(c, os.time(), statsOf(player, c), out)
	report(player, c, out)
	return true, "Coin, fish and name. The water closes over all three."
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

-- These change what a ship at sea is made of: only with her tied up.
local ASHORE = { pickShip = true, raise = true, repair = true, upgrade = true, fit = true, unfit = true }

local MATE = { lamp = true, mend = true } -- what a mate may order on the captain's ship

local function act(from: Player, what: any, args: any): (boolean, string?)
	if type(what) ~= "string" or not allowed(from) then
		return false, "Not now."
	end
	-- aboard somebody else's ship the book is the captain's
	local captain, mate = captainOf(from)
	local player = captain or from
	if captain and not (mate and MATE[what]) then
		return false, mate and "That is the captain's to say." or "The captain or the mate says that."
	end
	local c = Service.state(player)
	if not c then
		return false, "Not now."
	end
	args = type(args) == "table" and args or {}
	local place = Service.place(player)
	local own = do_[what]
	if own then
		return own(player, c, args, place, from)
	end
	if ASHORE[what] and shipOf(player) then
		return false, "Tie her up first."
	end
	local cost, why = Company.quote(c, what, args, place.harbour, place)
	if not cost then
		return false, why
	end
	local paid, short = pay(player, cost)
	if not paid then
		return false, short
	end
	local line = deliver(player, Company.apply(c, what, args, place.harbour))
	local ship = shipOf(player)
	if ship and (what == "hire" or what == "dismiss" or what == "story" or what == "choose") then
		ShipService.world():refit(ship.id, Company.stats(c), Company.fitted(c))
	end
	trim(player, c)
	return true, line
end

local function onAsk(player: Player, what: any, args: any): (boolean, string?, any)
	local function book(): any
		local captain = captainOf(player)
		return captain and view(captain, true) or not captain and view(player) or nil
	end
	if what == "open" then
		return true, nil, allowed(player) and book() or nil
	end
	local ok, line = act(player, what, args)
	return ok, line, book()
end

---------------------------------------------------------------------- the clock at sea

local REGION = "region:"
-- Captains whose connection came back while a crew kept the ship, and those whose ship did not wait for them.
local function returns()
	for id, ship in ShipService.world().ships do
		if ship.owner and not ship.left and not captains[id] and ship.owner.Parent then
			local c = Service.state(ship.owner)
			if c then
				adopt(ship.owner, c)
				trim(ship.owner, c)
				Service.push(ship.owner)
			end
		end
	end
	if next(lostAway) == nil then
		return
	end
	for _, player in Players:GetPlayers() do
		local c = lostAway[player.UserId] and Service.state(player)
		if c then
			if c.ship == lostAway[player.UserId] then
				Company.sunk(c)
				say(player, "She is gone", "She went down while you were away.", true)
			end
			lostAway[player.UserId] = nil
		end
	end
end

local function beat(dt: number)
	returns()
	for player, id in afloat do
		local c, ship = Service.state(player), ShipService.get(id)
		if c and ship and not ship.damage.sinkingAt then
			local place, stats = placeAt(ship.state.x, ship.state.z), statsOf(player, c)
			local out = Company.tick(c, place, dt, stats)
			local h, d = Company.hulk(c), ship.damage
			if h then
				h.hp, h.sl = d.health / d.maxHealth, d.sails / d.maxSails -- so that every save, also a sudden one, knows how she is
			end
			mendBeat(player, c, ship, dt)
			ship.mending = mending[player] ~= nil
			local region = (Sea.region(ship.state.x, ship.state.z))
			if region and Company.see(c, REGION .. region) then
				table.insert(out, { kind = "log" })
				say(player, "A new page in the log", "You have not sailed these waters before.")
			end
			if place.harbour and Company.see(c, place.harbour) then
				say(player, Data.Harbours[place.harbour].name, "A new page in the log.")
			end
			report(player, c, out)
			trim(player, c)
			local rate, why = Company.dreadRate(c, place, stats)
			local function tick(to: Player)
				tell:FireClient(to, "Tick", c.dread, rate, why, c.hands, c.hold.stores, c.hold.oil, c.hold.timber, c.hold.canvas, c.lamp, mending[player] ~= nil, place.harbour, Company.quarters(c))
			end
			tick(player)
			for _, p in MusterService.crew(ship) do
				if p ~= player then
					tick(p)
				end
			end
		end
	end
end

function Service.dread(player: Player, by: number)
	local c = Service.state(player)
	if c then
		local out = {}
		Company.addDread(c, by, out)
		report(player, c, out)
	end
end

local function watchShips()
	local h = ShipService.company
	h.stroke = stroke
	h.aboard, h.ashore = Service.push, Service.push -- the book in their hands: the captain's, or their own again
	function h.refresh(ship): boolean
		local player = captains[ship.id]
		local c = player and Service.state(player)
		if c then
			trim(player, c)
		end
		return c ~= nil
	end
	-- the nearest pier that stands on the map
	function h.pier(x: number, z: number): Vector3?
		local best, far = nil :: Vector3?, math.huge
		for _, p in Data.Harbours do
			local at = marker(p.at)
			local d = at and (at.X - x) ^ 2 + (at.Z - z) ^ 2
			if d and d < far then
				best, far = at, d
			end
		end
		return best
	end
	function h.struck(ship, share)
		local player = captains[ship.id]
		local c = player and Service.state(player)
		if c then
			local out = {}
			Company.struck(c, share, statsOf(player, c), out)
			report(player, c, out)
		end
	end
	function h.sunk(ship)
		local player = captains[ship.id]
		local c = player and Service.state(player)
		if c then
			Company.sunk(c)
			afloat[player], captains[ship.id], mending[player] = nil, nil, nil
			say(player, "She is gone", "The hold and half the hands with her. Any harbour can raise the hull.", true)
			Service.push(player)
		elseif not player and ship.owner and ship.book then
			lostAway[ship.owner.UserId] = ship.hull
		end
	end
	function h.removed(ship)
		local player = captains[ship.id]
		if player then
			afloat[player], captains[ship.id], mending[player] = nil, nil, nil
			if player.Parent then
				Service.push(player)
			end
		end
	end
end

local function watchBeasts()
	local beasts = optional("LeviathanService")
	if not beasts then
		return
	end
	if beasts.Stage then
		beasts.Stage:Connect(function(_, stage, player)
			if stage == "mark" and player and afloat[player] then
				Service.dread(player, 12)
			end
		end)
	end
	if beasts.Ended then
		beasts.Ended:Connect(function(_, how, player)
			if player and how == "letgo" then
				Service.dread(player, -15)
			elseif player and how == "slain" then
				Service.dread(player, R.Killed)
			end
		end)
	end
end

---------------------------------------------------------------------- the harbour master's post

local function posts()
	local folder = Instance.new("Folder")
	folder.Name = "ShipHarbours"
	for id, h in Data.Harbours do
		local at = marker(h.at)
		if at then
			local p = Instance.new("Part")
			p.Name = id
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Transparency = true, false, false, false, 1
			p.Size, p.Position = Vector3.new(2, 4, 2), at + Vector3.new(0, 2, 0)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name, prompt.ActionText, prompt.ObjectText = "HarbourPrompt", "Your ship", h.name
			prompt.MaxActivationDistance, prompt.RequiresLineOfSight = R.Desk, false
			prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
			prompt.Triggered:Connect(function(player)
				tell:FireClient(player, "Open")
			end)
			prompt.Parent = p
			p.Parent = folder
		end
	end
	folder.Parent = workspace
end

---------------------------------------------------------------------- F2: ServerStorage.CompanyAdmin:Invoke(op, player, args) -> { ok, msg } or the catalog

local admin: { [string]: (Player, any, any) -> string } = {}
function admin.ship(_, c, args)
	if not c.ships[args.id] then
		Company.apply(c, "buyShip", { id = args.id }, nil)
	end
	c.ship = args.id
	return ShipConfig.hull(args.id).name .. " is yours."
end
function admin.officer(_, c, args)
	local def = Data.Officers[args.id]
	local there = Company.officerAt(c, def.post)
	if there and there ~= args.id then
		c.past[there], c.offs[there] = c.offs[there], nil
	end
	c.gone[args.id] = nil
	c.offs[args.id] = c.offs[args.id] or { ch = 0, path = nil, since = c.sound }
	return def.name .. " is aboard."
end
function admin.chapter(_, c, args)
	local o = c.offs[args.id]
	if not o then
		return "Not aboard."
	end
	o.path = nil
	o.ch = (o.ch + 1) % (#Data.Officers[args.id].chapters + 1)
	return ("Chapter %d."):format(o.ch)
end
function admin.fill(_, c)
	c.hands = Company.quarters(c)
	local each = math.floor(Company.room(c) / 4)
	for id in c.hold do
		c.hold[id] = each
	end
	return "Hold and berths are full."
end
function admin.level(_, c)
	local h = Company.hulk(c)
	for key, up in ShipConfig.Upgrades do
		h.lv[key] = (h.lv[key] or 0) >= up.levels and 0 or up.levels
	end
	return h.lv.Hull > 0 and "Every upgrade is done." or "Every upgrade is gone."
end
function admin.dread(player, c, args)
	Service.dread(player, args.by or 25)
	return ("Dread %d."):format(c.dread)
end
function admin.log(_, c)
	c.sound += 5
	return "Five more pages in the log."
end
function admin.launch(player, c, _)
	local ok, why = do_.launch(player, c, {}, { harbour = "sirens_end" })
	return ok and "She lies ahead." or why or "Not possible."
end
function admin.nohands(_, c)
	c.hands = 0
	return "Not a hired hand aboard. Players at the posts make up for them."
end
function admin.post(player, _, args)
	return MusterService.stand(player, args.id)
end
function admin.over(player, _)
	return MusterService.over(player)
end
function admin.prize(player, _)
	local ship = MusterService.serving(player)
	if not ship then
		return "Stand on a ship as one of her crew first."
	end
	MusterService.share(ship, { ShipTimber = 6, SailCanvas = 4, WhaleOil = 3 })
	return "Six timber, four sailcloth, three oil: shared out."
end
function admin.reset(player, _)
	if shipOf(player) then
		ShipService.remove(afloat[player], "admin")
	end
	host.current(player).ship = Company.new()
	cleaned[player] = nil
	return "No ship, no crew, no debts."
end

local CREW = { post = true, over = true, prize = true } -- these also work on somebody else's ship
local function onAdmin(op: string, player: Player, args: any): any
	if op == "catalog" then
		local officers = {}
		for _, id in Data.OfficerOrder do
			local o = Data.Officers[id]
			table.insert(officers, { id = id, name = o.name, post = Data.Posts[o.post].name })
		end
		return { officers = officers, hulls = ShipConfig.HullOrder }
	end
	local c, fn = Service.state(player), admin[op]
	args = type(args) == "table" and args or {}
	if not c or not fn then
		return { ok = false, msg = "Play a character first." }
	elseif op == "ship" and not Data.Ships[args.id] or (op == "officer" or op == "chapter") and not Data.Officers[args.id] then
		return { ok = false, msg = "No such thing." }
	elseif not CREW[op] and op ~= "ship" and op ~= "reset" and not c.ship then
		return { ok = false, msg = "Take a ship first." }
	end
	local msg = fn(player, c, args)
	local ship = shipOf(player)
	if ship then
		ShipService.world():refit(ship.id, Company.stats(c), Company.fitted(c))
	end
	trim(player, c)
	Service.push(player)
	return { ok = true, msg = msg }
end

function Service.start()
	if tell then
		return
	end
	local beasts = ReplicatedStorage:FindFirstChild("Leviathans")
	local items = beasts and beasts:FindFirstChild("LeviathanItems")
	if items then
		local I = require(items) :: any
		Company.learn(I.Fittings, I.Items)
	end
	local folder = Instance.new("Folder")
	folder.Name = "CompanyRemotes"
	ask = Instance.new("RemoteFunction")
	ask.Name = "Ask"
	ask.OnServerInvoke = onAsk
	ask.Parent = folder
	tell = Instance.new("RemoteEvent")
	tell.Name = "Tell"
	tell.Parent = folder
	folder.Parent = ReplicatedStorage
	watchShips()
	watchBeasts()
	posts()
	local bind = Instance.new("BindableFunction")
	bind.Name = "CompanyAdmin"
	bind.OnInvoke = onAdmin
	bind.Parent = ServerStorage
	Players.PlayerRemoving:Connect(function(player)
		local id = afloat[player]
		if id then
			captains[id] = nil
		end
		afloat[player], mending[player], budget[player], cleaned[player], whisperAt[player] = nil, nil, nil, nil, nil
	end)
	local since: number = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= 1 / R.TickHz then
			beat(since)
			since = 0
		end
	end)
end

return Service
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
	rig:SetAttribute("Parts", #lie) -- a client waits until all of them have arrived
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
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.ShipBoot', class = 'LocalScript', source = [=[
--!strict
-- Purpose: starts the ships and their crews' book on the client.
-- Dependencies: ReplicatedStorage.Ships (ShipClient, CompanyClient, MusterClient).
-- Public: none.
local Ships = game:GetService("ReplicatedStorage"):WaitForChild("Ships")
-- Every module must have arrived before the first require: a require that fails once stays failed for the whole visit.
for _, name in { "ShipConfig", "ShipSim", "ShipGunnery", "ShipDamage", "ShipWorld", "ShipCaptain", "ShipDeck", "ShipPredict", "ShipCamera", "ShipFire", "ShipLine", "SailorData", "SailorPose", "CrewWatch", "ShipCrew", "ShipHands", "ShipView", "ShipClient", "Muster", "CompanyData", "Company", "ShipItems", "ShipStation", "MusterClient", "CompanyClient" } do
	Ships:WaitForChild(name)
end
local ShipClient = require(Ships:WaitForChild("ShipClient")) :: any
local CompanyClient = require(Ships:WaitForChild("CompanyClient")) :: any
local MusterClient = require(Ships:WaitForChild("MusterClient")) :: any
ShipClient.company = CompanyClient
ShipClient.signing = MusterClient.signing
function ShipClient.changed()
	MusterClient.changed()
	CompanyClient.refresh() -- the page of posts, if it is open
end
ShipClient.start()
CompanyClient.start()
MusterClient.start()
]=] })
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


-- Elysium: Ringbearers — riding styles (shared)
-- Every Ringbearer rides in a style, rolled at the Stablemaster's like a horse.
-- A style reshapes the rider's seat in every gait (stand, walk, canter, gallop),
-- the transitions between them, and adds its own motion on top (posting,
-- pumping arms, loose legs, a bow drawn at the gallop...). RidingAnim reads it
-- from the rider's "RideStyle" attribute.
--
-- Pose values use the WeaponAnims convention (degrees, parent space):
--   R root (negative X leans forward)   W waist (Y twists)   N neck (positive X lifts the head, Y looks aside)
--   RS/LS shoulders (X raises the arm forward, Z swings it out: + for right, - for left)
--   RE/LE elbows (positive bends)   RH/LH hips (positive brings the thigh forward)
--   RK/LK knees (negative bends)    RA/LA ankles
-- A gait table only lists the joints it changes; the rest come from the
-- Hearthholm seat. `drop` lowers (+) or raises (-) the rider in studs.

local S = {}

S.RollCost = 40
S.Pity = 50 -- a legendary or iconic style is certain within this many rolls
S.Default = "hearthholm"

S.Rarity = {
	common = { odds = 55 },
	uncommon = { odds = 28 },
	rare = { odds = 12.5 },
	legendary = { odds = 4 },
	unique = { odds = 0.5 },
}
S.RarityOrder = { "common", "uncommon", "rare", "legendary", "unique" }

-- The base seat every style starts from: a light racing seat.
S.Base = {
	Idle = {
		R = { 0, 0, 0 }, W = { 3, 0, 0 }, N = { 0, 0, 0 },
		RH = { 76, 0, -24 }, LH = { 76, 0, 24 }, RK = { -70, 0, 0 }, LK = { -70, 0, 0 }, RA = { 12, 0, 0 }, LA = { 12, 0, 0 },
		LS = { 14, 0, -10 }, LE = { 45, 0, 0 }, RS = { 4, 0, 10 }, RE = { 20, 0, 0 },
	},
	Walk = {
		R = { -2, 0, 0 }, W = { 2, 0, 0 }, N = { 0, 0, 0 },
		RH = { 78, 0, -24 }, LH = { 78, 0, 24 }, RK = { -72, 0, 0 }, LK = { -72, 0, 0 }, RA = { 15, 0, 0 }, LA = { 15, 0, 0 },
		LS = { 18, 0, -12 }, LE = { 50, 0, 0 }, RS = { 8, 0, 12 }, RE = { 30, 0, 0 },
	},
	Canter = {
		R = { -12, 0, 0 }, W = { -4, 0, 0 }, N = { 10, 0, 0 },
		RH = { 85, 0, -24 }, LH = { 85, 0, 24 }, RK = { -82, 0, 0 }, LK = { -82, 0, 0 }, RA = { 20, 0, 0 }, LA = { 20, 0, 0 },
		LS = { 22, 0, -20 }, LE = { 40, 0, 0 }, RS = { 22, 0, 20 }, RE = { 40, 0, 0 },
	},
	Gallop = {
		R = { -42, 0, 0 }, W = { -10, 0, 0 }, N = { 38, 0, 0 },
		RH = { 112, 0, -26 }, LH = { 112, 0, 26 }, RK = { -118, 0, 0 }, LK = { -118, 0, 0 }, RA = { 30, 0, 0 }, LA = { 30, 0, 0 },
		LS = { 14, 0, -32 }, LE = { 35, 0, 0 }, RS = { 14, 0, 32 }, RE = { 35, 0, 0 },
	},
}

S.BaseTrans = {
	Start = { R = { -12, 0, 0 }, W = { -4, 0, 0 }, RS = { 14, 0, 0 }, LS = { 14, 0, 0 }, RE = { -12, 0, 0 }, LE = { -12, 0, 0 },
		RK = { -22, 0, 0 }, LK = { -22, 0, 0 }, drop = 0.06 },
	Stop = { R = { 16, 0, 0 }, W = { 6, 0, 0 }, N = { -6, 0, 0 }, RS = { -14, 0, 0 }, LS = { -14, 0, 0 }, RE = { 38, 0, 0 }, LE = { 38, 0, 0 },
		RH = { -14, 0, 0 }, LH = { -14, 0, 0 }, RK = { 18, 0, 0 }, LK = { 18, 0, 0 }, drop = 0.14 },
	Up = { R = { -10, 0, 0 }, N = { 8, 0, 0 }, RS = { 12, 0, 0 }, LS = { 12, 0, 0 }, drop = -0.12 },
	Down = { R = { 9, 0, 0 }, W = { 3, 0, 0 }, RS = { -6, 0, 0 }, LS = { -6, 0, 0 }, RE = { 14, 0, 0 }, LE = { 14, 0, 0 }, drop = 0.12 },
}

-- amp: how strongly the shared rhythms play. roll = walk hip roll,
-- rock = canter rock, pump = gallop knee pump, give = elbows following the
-- horse's head, look = idle glances, bob = head nod at the gallop.
local AMP = { roll = 1, rock = 1, pump = 1, give = 1, look = 1, bob = 1 }

S.Styles = {
	---------------------------------------------------------------- common
	hearthholm = {
		name = "Hearthholm Seat", rarity = "common",
		inspired = "Village riding schools",
		desc = "The seat every stable hand teaches: light, balanced, up off the saddle when the horse runs.",
	},
	drover = {
		name = "Drover's Slouch", rarity = "common",
		inspired = "Old West ranch hands",
		desc = "Long legs, deep seat, reins high in one hand and the other on the thigh. Never in a hurry, even at a gallop.",
		amp = { roll = 1.5, rock = 1.3, pump = 0.3, give = 0.6 },
		gaits = {
			Idle = { R = { 5, 0, 0 }, W = { 6, 0, 0 }, RH = { 58, 0, -20 }, LH = { 58, 0, 20 }, RK = { -32, 0, 0 }, LK = { -32, 0, 0 }, RA = { 4, 0, 0 }, LA = { 4, 0, 0 },
				LS = { 30, 0, -8 }, LE = { 62, 0, 0 }, RS = { -6, 0, 14 }, RE = { 26, 0, 0 } },
			Walk = { R = { 4, 0, 0 }, W = { 4, 0, 0 }, RH = { 60, 0, -20 }, LH = { 60, 0, 20 }, RK = { -34, 0, 0 }, LK = { -34, 0, 0 }, RA = { 4, 0, 0 }, LA = { 4, 0, 0 },
				LS = { 32, 0, -8 }, LE = { 60, 0, 0 }, RS = { -4, 0, 14 }, RE = { 28, 0, 0 } },
			Canter = { R = { -4, 0, 0 }, W = { 0, 0, 0 }, N = { 4, 0, 0 }, RH = { 66, 0, -22 }, LH = { 66, 0, 22 }, RK = { -44, 0, 0 }, LK = { -44, 0, 0 },
				LS = { 38, 0, -10 }, LE = { 56, 0, 0 }, RS = { -2, 0, 18 }, RE = { 30, 0, 0 } },
			Gallop = { R = { -20, 0, 0 }, W = { -6, 0, 0 }, N = { 18, 0, 0 }, RH = { 76, 0, -22 }, LH = { 76, 0, 22 }, RK = { -58, 0, 0 }, LK = { -58, 0, 0 },
				LS = { 42, 0, -12 }, LE = { 52, 0, 0 }, RS = { 26, 0, 34 }, RE = { 40, 0, 0 }, drop = 0.36 },
		},
		trans = {
			Stop = { R = { 22, 0, 0 }, W = { 8, 0, 0 }, LS = { 28, 0, 0 }, LE = { 30, 0, 0 }, RH = { -10, 0, 0 }, LH = { -10, 0, 0 }, drop = 0.1 },
		},
	},
	school = {
		name = "School Post", rarity = "common",
		inspired = "English hunt-seat riders",
		desc = "Upright and tidy, hands quiet and together, rising and sitting in time with every stride.",
		amp = { roll = 0.6, rock = 0.5, give = 0.8 },
		fx = { post = 1 },
		gaits = {
			Idle = { R = { 2, 0, 0 }, W = { 5, 0, 0 }, N = { 2, 0, 0 }, LS = { 12, 0, -6 }, LE = { 52, 0, 0 }, RS = { 12, 0, 6 }, RE = { 52, 0, 0 } },
			Walk = { R = { 0, 0, 0 }, W = { 4, 0, 0 }, LS = { 14, 0, -6 }, LE = { 54, 0, 0 }, RS = { 14, 0, 6 }, RE = { 54, 0, 0 } },
			Canter = { R = { -10, 0, 0 }, W = { 0, 0, 0 }, N = { 6, 0, 0 }, RH = { 82, 0, -22 }, LH = { 82, 0, 22 }, RK = { -86, 0, 0 }, LK = { -86, 0, 0 },
				LS = { 18, 0, -8 }, LE = { 56, 0, 0 }, RS = { 18, 0, 8 }, RE = { 56, 0, 0 } },
			Gallop = { R = { -32, 0, 0 }, W = { -8, 0, 0 }, N = { 28, 0, 0 }, RH = { 100, 0, -24 }, LH = { 100, 0, 24 }, RK = { -106, 0, 0 }, LK = { -106, 0, 0 },
				LS = { 30, 0, -14 }, LE = { 32, 0, 0 }, RS = { 30, 0, 14 }, RE = { 32, 0, 0 }, drop = 0.12 },
		},
	},
	---------------------------------------------------------------- uncommon
	jockey = {
		name = "Turf Crouch", rarity = "uncommon",
		inspired = "Flat-racing jockeys",
		desc = "Stirrups jacked short, folded over the withers from the first stride, hands pushing along the neck at full stretch.",
		amp = { pump = 1.3, look = 0.6, bob = 0.5 },
		fx = { armPump = 1 },
		gaits = {
			Idle = { R = { -4, 0, 0 }, RH = { 102, 0, -24 }, LH = { 102, 0, 24 }, RK = { -112, 0, 0 }, LK = { -112, 0, 0 }, RA = { 26, 0, 0 }, LA = { 26, 0, 0 },
				LS = { 20, 0, -12 }, LE = { 58, 0, 0 }, RS = { 20, 0, 12 }, RE = { 58, 0, 0 } },
			Walk = { R = { -8, 0, 0 }, RH = { 104, 0, -24 }, LH = { 104, 0, 24 }, RK = { -114, 0, 0 }, LK = { -114, 0, 0 }, RA = { 26, 0, 0 }, LA = { 26, 0, 0 },
				LS = { 22, 0, -12 }, LE = { 56, 0, 0 }, RS = { 22, 0, 12 }, RE = { 56, 0, 0 } },
			Canter = { R = { -36, 0, 0 }, W = { -10, 0, 0 }, N = { 32, 0, 0 }, RH = { 116, 0, -26 }, LH = { 116, 0, 26 }, RK = { -124, 0, 0 }, LK = { -124, 0, 0 },
				RA = { 30, 0, 0 }, LA = { 30, 0, 0 }, LS = { 30, 0, -16 }, LE = { 40, 0, 0 }, RS = { 30, 0, 16 }, RE = { 40, 0, 0 }, drop = -0.25 },
			Gallop = { R = { -58, 0, 0 }, W = { -14, 0, 0 }, N = { 50, 0, 0 }, RH = { 124, 0, -26 }, LH = { 124, 0, 26 }, RK = { -132, 0, 0 }, LK = { -132, 0, 0 },
				RA = { 34, 0, 0 }, LA = { 34, 0, 0 }, LS = { 38, 0, -14 }, LE = { 30, 0, 0 }, RS = { 38, 0, 14 }, RE = { 30, 0, 0 }, drop = -0.15 },
		},
	},
	cossack = {
		name = "Steppe Stand", rarity = "uncommon",
		inspired = "Cossack trick riders",
		desc = "Up on the stirrups and swaying like a mast, a free arm thrown wide. At the gallop the arm goes up.",
		amp = { pump = 0.4, rock = 0.6 },
		fx = { sway = 0.9, wave = 1 },
		gaits = {
			Canter = { R = { -6, 0, 0 }, W = { 0, 0, 0 }, N = { 6, 0, 0 }, RH = { 46, 0, -22 }, LH = { 46, 0, 22 }, RK = { -40, 0, 0 }, LK = { -40, 0, 0 },
				LS = { 30, 0, -10 }, LE = { 50, 0, 0 }, RS = { 30, 0, 70 }, RE = { 18, 0, 0 }, drop = -0.75 },
			Gallop = { R = { -12, 0, 0 }, W = { -2, 0, 0 }, N = { 10, 0, 0 }, RH = { 42, 0, -22 }, LH = { 42, 0, 22 }, RK = { -36, 0, 0 }, LK = { -36, 0, 0 },
				RA = { 14, 0, 0 }, LA = { 14, 0, 0 }, LS = { 34, 0, -12 }, LE = { 46, 0, 0 }, RS = { 150, 0, 30 }, RE = { 14, 0, 0 }, drop = -0.4 },
		},
	},
	---------------------------------------------------------------- rare
	archer = {
		name = "Horse Archer", rarity = "rare",
		inspired = "Steppe horse archers",
		desc = "Legs do the steering. The body floats dead still above the running horse, turned to the side, drawing and loosing at the gallop.",
		amp = { roll = 0.3, rock = 0.2, pump = 0.5, give = 0.1, bob = 0.2 },
		fx = { bow = 1 },
		gaits = {
			Idle = { W = { 4, 0, 0 }, LS = { 6, 0, -8 }, LE = { 70, 0, 0 }, RS = { 6, 0, 8 }, RE = { 70, 0, 0 } },
			Canter = { R = { -4, 0, 0 }, W = { 0, 22, 0 }, N = { 4, -18, 0 }, RH = { 60, 0, -24 }, LH = { 60, 0, 24 }, RK = { -56, 0, 0 }, LK = { -56, 0, 0 },
				LS = { 70, 0, -30 }, LE = { 8, 0, 0 }, RS = { 70, 0, 30 }, RE = { 120, 0, 0 }, drop = -0.45 },
			Gallop = { R = { -10, 0, 0 }, W = { 0, 30, 0 }, N = { 8, -26, 0 }, RH = { 62, 0, -24 }, LH = { 62, 0, 24 }, RK = { -58, 0, 0 }, LK = { -58, 0, 0 },
				RA = { 16, 0, 0 }, LA = { 16, 0, 0 }, LS = { 88, 0, -34 }, LE = { 4, 0, 0 }, RS = { 86, 0, 30 }, RE = { 128, 0, 0 }, drop = -0.1 },
		},
	},
	lancer = {
		name = "Charging Lancer", rarity = "rare",
		inspired = "Napoleonic heavy cavalry",
		desc = "Chest out and chin high on parade. In the charge the sword arm comes level and points the way.",
		amp = { pump = 0.7, give = 0.6 },
		fx = { sway = 0.3 },
		gaits = {
			Idle = { R = { 4, 0, 0 }, W = { 8, 0, 0 }, N = { 8, 0, 0 }, RH = { 66, 0, -22 }, LH = { 66, 0, 22 }, RK = { -48, 0, 0 }, LK = { -48, 0, 0 },
				LS = { 18, 0, -8 }, LE = { 64, 0, 0 }, RS = { -12, 0, 38 }, RE = { 96, 0, 0 } },
			Walk = { R = { 2, 0, 0 }, W = { 7, 0, 0 }, N = { 6, 0, 0 }, RH = { 68, 0, -22 }, LH = { 68, 0, 22 }, RK = { -50, 0, 0 }, LK = { -50, 0, 0 },
				LS = { 20, 0, -8 }, LE = { 62, 0, 0 }, RS = { -10, 0, 36 }, RE = { 94, 0, 0 } },
			Canter = { R = { -10, 0, 0 }, W = { 2, 0, 0 }, N = { 10, 0, 0 }, LS = { 24, 0, -12 }, LE = { 48, 0, 0 }, RS = { 60, 0, 18 }, RE = { 50, 0, 0 } },
			Gallop = { R = { -34, 0, 0 }, W = { -6, 0, 0 }, N = { 32, 0, 0 }, LS = { 22, 0, -20 }, LE = { 40, 0, 0 }, RS = { 112, 0, 6 }, RE = { 4, 0, 0 } },
		},
		trans = {
			Start = { RS = { 40, 0, 0 }, RE = { -30, 0, 0 }, N = { 6, 0, 0 } },
		},
	},
	---------------------------------------------------------------- legendary
	pendulum = {
		name = "Pendulum Seat", rarity = "legendary",
		inspired = "Gyro Zeppeli (Steel Ball Run)",
		desc = "Loose as a hinge. Leans back easy with a hand twirling at rest, then drops into a rolling crouch that swings with the horse like a weight on a string.",
		amp = { roll = 1.6, rock = 1.4, give = 1.4, look = 1.4 },
		fx = { twirl = 1, sway = 1.6, headBob = 1 },
		gaits = {
			Idle = { R = { 8, 0, -4 }, W = { 8, 0, 3 }, N = { 4, 0, 0 }, LS = { -14, 0, -42 }, LE = { 100, 0, 0 }, RS = { 40, 0, 16 }, RE = { 64, 0, 0 } },
			Walk = { R = { 4, 0, 0 }, W = { 6, 0, 0 }, LS = { 16, 0, -14 }, LE = { 54, 0, 0 }, RS = { 36, 0, 16 }, RE = { 62, 0, 0 } },
			Canter = { R = { -22, 0, 0 }, W = { -6, 0, 0 }, N = { 20, 0, 0 }, RH = { 96, 0, -26 }, LH = { 96, 0, 26 }, RK = { -100, 0, 0 }, LK = { -100, 0, 0 },
				LS = { 24, 0, -26 }, LE = { 44, 0, 0 }, RS = { 24, 0, 26 }, RE = { 44, 0, 0 } },
			Gallop = { R = { -48, 0, 0 }, W = { -12, 0, 0 }, N = { 42, 0, 0 }, LS = { 18, 0, -38 }, LE = { 40, 0, 0 }, RS = { 18, 0, 38 }, RE = { 40, 0, 0 } },
		},
	},
	hollowlegs = {
		name = "Hollow Legs", rarity = "legendary",
		inspired = "Johnny Joestar (Steel Ball Run)",
		desc = "The legs hang loose and swing with every stride; the arms and back do the riding. Low on the neck, fists in the mane, and a finger that points at whatever it means to hit.",
		amp = { pump = 0, give = 1.2 },
		fx = { dangle = 1, point = 1 },
		gaits = {
			Idle = { R = { -6, 0, 0 }, W = { 0, 0, 0 }, RH = { 62, 0, -14 }, LH = { 62, 0, 14 }, RK = { -24, 0, 0 }, LK = { -24, 0, 0 }, RA = { -10, 0, 0 }, LA = { -10, 0, 0 },
				LS = { 30, 0, -8 }, LE = { 58, 0, 0 }, RS = { 22, 0, 12 }, RE = { 40, 0, 0 } },
			Walk = { R = { -8, 0, 0 }, RH = { 62, 0, -14 }, LH = { 62, 0, 14 }, RK = { -26, 0, 0 }, LK = { -26, 0, 0 }, RA = { -10, 0, 0 }, LA = { -10, 0, 0 },
				LS = { 32, 0, -8 }, LE = { 56, 0, 0 }, RS = { 30, 0, 8 }, RE = { 50, 0, 0 } },
			Canter = { R = { -30, 0, 0 }, W = { -8, 0, 0 }, N = { 26, 0, 0 }, RH = { 66, 0, -14 }, LH = { 66, 0, 14 }, RK = { -30, 0, 0 }, LK = { -30, 0, 0 },
				RA = { -8, 0, 0 }, LA = { -8, 0, 0 }, LS = { 54, 0, -6 }, LE = { 56, 0, 0 }, RS = { 54, 0, 6 }, RE = { 56, 0, 0 }, drop = 0.05 },
			Gallop = { R = { -52, 0, 0 }, W = { -14, 0, 0 }, N = { 46, 0, 0 }, RH = { 70, 0, -14 }, LH = { 70, 0, 14 }, RK = { -34, 0, 0 }, LK = { -34, 0, 0 },
				RA = { -6, 0, 0 }, LA = { -6, 0, 0 }, LS = { 70, 0, -4 }, LE = { 64, 0, 0 }, RS = { 70, 0, 4 }, RE = { 64, 0, 0 }, drop = 0.4 },
		},
	},
	lowline = {
		name = "Lowline Aristocrat", rarity = "legendary",
		inspired = "Diego Brando (Steel Ball Run)",
		desc = "At rest: chin up, chest out, a hand on the hip, looking down at everyone. At the gallop: the flattest, stillest crouch in the land, head fixed like a hawk's.",
		amp = { look = 0.4, bob = 0.1, rock = 0.6, give = 0.6, pump = 1.2 },
		fx = { armPump = 1.2, stillHead = 1 },
		gaits = {
			Idle = { R = { 6, 0, 0 }, W = { 10, 0, 0 }, N = { 12, 0, 0 }, LS = { 18, 0, -10 }, LE = { 58, 0, 0 }, RS = { -14, 0, 44 }, RE = { 104, 0, 0 } },
			Walk = { R = { 4, 0, 0 }, W = { 9, 0, 0 }, N = { 10, 0, 0 }, LS = { 20, 0, -10 }, LE = { 56, 0, 0 }, RS = { -12, 0, 42 }, RE = { 100, 0, 0 } },
			Canter = { R = { -40, 0, 0 }, W = { -12, 0, 0 }, N = { 38, 0, 0 }, RH = { 114, 0, -26 }, LH = { 114, 0, 26 }, RK = { -122, 0, 0 }, LK = { -122, 0, 0 },
				LS = { 32, 0, -14 }, LE = { 38, 0, 0 }, RS = { 32, 0, 14 }, RE = { 38, 0, 0 }, drop = -0.2 },
			Gallop = { R = { -64, 0, 0 }, W = { -16, 0, 0 }, N = { 56, 0, 0 }, RH = { 126, 0, -26 }, LH = { 126, 0, 26 }, RK = { -134, 0, 0 }, LK = { -134, 0, 0 },
				RA = { 34, 0, 0 }, LA = { 34, 0, 0 }, LS = { 40, 0, -12 }, LE = { 26, 0, 0 }, RS = { 40, 0, 12 }, RE = { 26, 0, 0 }, drop = -0.1 },
		},
		trans = {
			Start = { R = { -20, 0, 0 }, N = { 14, 0, 0 }, RS = { 40, 0, -30 }, RE = { -60, 0, 0 } },
		},
	},
	---------------------------------------------------------------- iconic
	valkyr = {
		name = "Valkyr's Flight", rarity = "unique",
		inspired = "The choosers of the slain, riding the storm",
		desc = "Stands tall as the horse opens up, head thrown back and both arms spread like wings, as if the horse were about to leave the ground.",
		amp = { pump = 0.4, rock = 0.8, bob = 0.3 },
		fx = { wings = 1, sway = 0.5 },
		gaits = {
			Idle = { R = { 4, 0, 0 }, W = { 8, 0, 0 }, N = { 10, 0, 0 } },
			Canter = { R = { -6, 0, 0 }, W = { 4, 0, 0 }, N = { 6, 0, 0 }, RH = { 52, 0, -22 }, LH = { 52, 0, 22 }, RK = { -46, 0, 0 }, LK = { -46, 0, 0 },
				LS = { 40, 0, -64 }, LE = { 20, 0, 0 }, RS = { 40, 0, 64 }, RE = { 20, 0, 0 }, drop = -0.6 },
			Gallop = { R = { 2, 0, 0 }, W = { 10, 0, 0 }, N = { -14, 0, 0 }, RH = { 44, 0, -22 }, LH = { 44, 0, 22 }, RK = { -38, 0, 0 }, LK = { -38, 0, 0 },
				RA = { 14, 0, 0 }, LA = { 14, 0, 0 }, LS = { 20, 0, -96 }, LE = { 6, 0, 0 }, RS = { 20, 0, 96 }, RE = { 6, 0, 0 }, drop = -0.35 },
		},
	},
	---------------------------------------------------------------- added from the fighting-styles work
	pilgrim = {
		name = "Pilgrim's Amble", rarity = "common",
		inspired = "Travellers on the Gilded Path",
		desc = "Reins loose in one hand, the other resting on the thigh, looking about at the road as it goes by.",
		amp = { roll = 1.3, rock = 0.9, pump = 0.4, look = 2.2 },
		gaits = {
			Idle = { W = { 4, 0, 0 }, N = { 0, 15, 0 }, RH = { 70, 0, -24 }, LH = { 70, 0, 24 }, RK = { -70, 0, 0 }, LK = { -70, 0, 0 },
				RS = { 25, 0, 5 }, RE = { 55, 0, 0 }, LS = { 5, 0, -5 }, LE = { 35, 0, 0 } },
			Walk = { W = { 6, 0, 0 }, N = { 2, 0, 0 }, RH = { 72, 0, -24 }, LH = { 72, 0, 24 }, RK = { -70, 0, 0 }, LK = { -70, 0, 0 },
				RS = { 25, 0, 5 }, RE = { 55, 0, 0 }, LS = { 5, 0, -5 }, LE = { 35, 0, 0 } },
			Canter = { R = { -6, 0, 0 }, W = { -6, 0, 0 }, N = { 6, 0, 0 }, RH = { 78, 0, -24 }, LH = { 78, 0, 24 }, RK = { -80, 0, 0 }, LK = { -80, 0, 0 },
				RS = { 35, 0, 5 }, RE = { 65, 0, 0 }, LS = { 20, 0, -10 }, LE = { 50, 0, 0 } },
			Gallop = { R = { -18, 0, 0 }, W = { -14, 0, 0 }, N = { 10, 0, 0 }, RH = { 86, 0, -24 }, LH = { 86, 0, 24 }, RK = { -85, 0, 0 }, LK = { -85, 0, 0 },
				RS = { 45, 0, 5 }, RE = { 70, 0, 0 }, LS = { 40, 0, -5 }, LE = { 70, 0, 0 }, drop = 0.1 },
		},
	},
	sidesaddle = {
		name = "Courtly Side-Saddle", rarity = "uncommon",
		inspired = "Noble riders of Auramvale, after the medieval side-saddle",
		desc = "Both legs to the left, back straight, hands together low on the reins. Graceful at a walk, determined at the gallop.",
		amp = { roll = 0.5, rock = 0.5, pump = 0, look = 0.6 },
		noFit = true, -- both legs hang down the left side; the leg fit would split them
		gaits = {
			Idle = { R = { 0, 35, 0 }, W = { 2, -30, 0 }, N = { 0, -5, 0 }, RH = { 80, 0, -10 }, LH = { 70, 0, 18 }, RK = { -80, 0, 0 }, LK = { -85, 0, 0 },
				RS = { 20, 0, -15 }, RE = { 50, 0, 0 }, LS = { 20, 0, 15 }, LE = { 50, 0, 0 } },
			Walk = { R = { 0, 35, 0 }, W = { 2, -30, 0 }, RH = { 80, 0, -10 }, LH = { 70, 0, 18 }, RK = { -80, 0, 0 }, LK = { -85, 0, 0 },
				RS = { 20, 0, -15 }, RE = { 50, 0, 0 }, LS = { 20, 0, 15 }, LE = { 50, 0, 0 } },
			Canter = { R = { 0, 35, 0 }, W = { -6, -32, 0 }, RH = { 80, 0, -10 }, LH = { 70, 0, 18 }, RK = { -80, 0, 0 }, LK = { -85, 0, 0 },
				RS = { 30, 0, -12 }, RE = { 60, 0, 0 }, LS = { 30, 0, 12 }, LE = { 60, 0, 0 } },
			Gallop = { R = { -6, 30, 0 }, W = { -14, -30, 0 }, N = { 6, 5, 0 }, RH = { 80, 0, -10 }, LH = { 70, 0, 18 }, RK = { -80, 0, 0 }, LK = { -85, 0, 0 },
				RA = { 12, 0, 0 }, LA = { 12, 0, 0 }, RS = { 40, 0, -10 }, RE = { 65, 0, 0 }, LS = { 40, 0, 10 }, LE = { 65, 0, 0 } },
		},
	},
	hussar = {
		name = "Hussar's Lean", rarity = "rare",
		inspired = "Winged hussars and light cavalry sabre drill",
		desc = "Upright and proud at the walk; at speed the rider leans far out to the right, sword arm low, as if cutting at a man on foot.",
		amp = { rock = 0.7, pump = 0.6, give = 0.5 },
		gaits = {
			Idle = { W = { 4, 0, 0 }, N = { -4, 0, 0 }, RH = { 66, 0, -22 }, LH = { 66, 0, 22 }, RK = { -60, 0, 0 }, LK = { -60, 0, 0 },
				RS = { 10, 0, 15 }, RE = { 20, 0, 0 }, LS = { 25, 0, -5 }, LE = { 60, 0, 0 } },
			Walk = { W = { 4, 0, 0 }, RH = { 68, 0, -22 }, LH = { 68, 0, 22 }, RK = { -60, 0, 0 }, LK = { -60, 0, 0 },
				RS = { 10, 0, 15 }, RE = { 20, 0, 0 }, LS = { 25, 0, -5 }, LE = { 60, 0, 0 } },
			Canter = { R = { -4, 0, 10 }, W = { -10, -10, 14 }, N = { 4, 0, -10 }, RH = { 76, 0, -22 }, LH = { 70, 0, 22 }, RK = { -70, 0, 0 }, LK = { -60, 0, 0 },
				RS = { 20, 0, 45 }, RE = { 10, 0, 0 }, LS = { 35, 0, -5 }, LE = { 70, 0, 0 } },
			Gallop = { R = { -10, 0, 18 }, W = { -22, -14, 24 }, N = { 12, 0, -18 }, RH = { 82, 0, -22 }, LH = { 72, 0, 22 }, RK = { -75, 0, 0 }, LK = { -55, 0, 0 },
				RS = { 30, 0, 60 }, RE = { 5, 0, 0 }, RW = { -20, 0, 0 }, LS = { 45, 0, -5 }, LE = { 75, 0, 0 } },
		},
	},
	hauteecole = {
		name = "Haute École", rarity = "rare",
		inspired = "Classical dressage, the high school of riding",
		desc = "Tall, still and exact: heels down, elbows in, hands quiet above the withers. The horse moves; the rider seems not to.",
		amp = { roll = 0.25, rock = 0.25, pump = 0.1, give = 0.3, look = 0.2, bob = 0.1 },
		gaits = {
			Idle = { W = { 6, 0, 0 }, N = { -6, 0, 0 }, RH = { 52, 0, -20 }, LH = { 52, 0, 20 }, RK = { -45, 0, 0 }, LK = { -45, 0, 0 }, RA = { -6, 0, 0 }, LA = { -6, 0, 0 },
				RS = { 15, 0, -5 }, RE = { 75, 0, 0 }, LS = { 15, 0, 5 }, LE = { 75, 0, 0 } },
			Walk = { W = { 6, 0, 0 }, N = { -6, 0, 0 }, RH = { 52, 0, -20 }, LH = { 52, 0, 20 }, RK = { -45, 0, 0 }, LK = { -45, 0, 0 }, RA = { -6, 0, 0 }, LA = { -6, 0, 0 },
				RS = { 15, 0, -5 }, RE = { 75, 0, 0 }, LS = { 15, 0, 5 }, LE = { 75, 0, 0 } },
			Canter = { W = { 4, 0, 0 }, N = { -6, 0, 0 }, RH = { 54, 0, -20 }, LH = { 54, 0, 20 }, RK = { -48, 0, 0 }, LK = { -48, 0, 0 }, RA = { -6, 0, 0 }, LA = { -6, 0, 0 },
				RS = { 18, 0, -5 }, RE = { 80, 0, 0 }, LS = { 18, 0, 5 }, LE = { 80, 0, 0 } },
			Gallop = { R = { -8, 0, 0 }, W = { -6, 0, 0 }, N = { 4, 0, 0 }, RH = { 60, 0, -20 }, LH = { 60, 0, 20 }, RK = { -55, 0, 0 }, LK = { -55, 0, 0 }, RA = { -4, 0, 0 }, LA = { -4, 0, 0 },
				RS = { 25, 0, -5 }, RE = { 80, 0, 0 }, LS = { 25, 0, 5 }, LE = { 80, 0, 0 } },
		},
	},
	parthian = {
		name = "Parthian Turn", rarity = "legendary",
		inspired = "The Parthian shot of the steppe archers",
		desc = "Low over the saddle at the gallop, the rider twists all the way round to face what is chasing them, bow arm out, and looses behind.",
		amp = { roll = 0.6, rock = 0.6, pump = 0.6, give = 0.2 },
		fx = { bow = 1 },
		gaits = {
			Idle = { W = { 2, 0, 0 }, RH = { 72, 0, -24 }, LH = { 72, 0, 24 }, RK = { -75, 0, 0 }, LK = { -75, 0, 0 },
				RS = { 20, 0, 5 }, RE = { 50, 0, 0 }, LS = { 20, 0, -5 }, LE = { 50, 0, 0 } },
			Walk = { W = { 2, 0, 0 }, RH = { 74, 0, -24 }, LH = { 74, 0, 24 }, RK = { -75, 0, 0 }, LK = { -75, 0, 0 },
				RS = { 20, 0, 5 }, RE = { 50, 0, 0 }, LS = { 20, 0, -5 }, LE = { 50, 0, 0 } },
			Canter = { R = { -6, 0, 0 }, W = { -10, 30, 0 }, N = { 4, 25, 0 }, RH = { 82, 0, -24 }, LH = { 82, 0, 24 }, RK = { -85, 0, 0 }, LK = { -85, 0, 0 },
				RS = { 40, 0, 10 }, RE = { 60, 0, 0 }, LS = { 50, 0, -10 }, LE = { 30, 0, 0 } },
			Gallop = { R = { -6, 20, 0 }, W = { -4, 75, 0 }, N = { 0, 60, 0 }, RH = { 90, 0, -24 }, LH = { 90, 0, 24 }, RK = { -95, 0, 0 }, LK = { -95, 0, 0 },
				RA = { 24, 0, 0 }, LA = { 24, 0, 0 }, RS = { 90, 0, 45 }, RE = { 120, 0, 0 }, LS = { 90, 0, 60 }, LE = { 5, 0, 0 } },
		},
	},
	ashen = {
		name = "Ashen Sovereign", rarity = "unique",
		inspired = "The Aspect of Ash, as the Seers glimpse it riding the Wastes",
		desc = "Utterly still while the horse surges under them, reins held high in one fist, the free arm thrown back like a banner at the charge. The head turns slowly, surveying.",
		amp = { roll = 0.15, rock = 0.15, pump = 0.1, give = 0.1, look = 1.8, bob = 0.1 },
		gaits = {
			Idle = { W = { 8, 0, 0 }, N = { -8, 0, 0 }, RH = { 58, 0, -22 }, LH = { 58, 0, 22 }, RK = { -55, 0, 0 }, LK = { -55, 0, 0 },
				RS = { 70, 0, -10 }, RE = { 70, 0, 0 }, LS = { 0, 0, -12 }, LE = { 10, 0, 0 } },
			Walk = { W = { 8, 0, 0 }, N = { -8, 0, 0 }, RH = { 58, 0, -22 }, LH = { 58, 0, 22 }, RK = { -55, 0, 0 }, LK = { -55, 0, 0 },
				RS = { 70, 0, -10 }, RE = { 70, 0, 0 }, LS = { 0, 0, -12 }, LE = { 10, 0, 0 } },
			Canter = { W = { 0, 0, 0 }, N = { -6, 0, 0 }, RH = { 62, 0, -22 }, LH = { 62, 0, 22 }, RK = { -60, 0, 0 }, LK = { -60, 0, 0 },
				RS = { 80, 0, -10 }, RE = { 60, 0, 0 }, LS = { -30, 0, -20 }, LE = { 5, 0, 0 } },
			Gallop = { R = { -10, 0, 0 }, W = { -16, 0, 0 }, N = { 0, 0, 0 }, RH = { 68, 0, -22 }, LH = { 68, 0, 22 }, RK = { -65, 0, 0 }, LK = { -65, 0, 0 },
				RS = { 95, 0, -10 }, RE = { 45, 0, 0 }, LS = { -70, 0, -25 }, LE = { 0, 0, 0 } },
		},
	},
}

S.Order = { "hearthholm", "drover", "school", "jockey", "cossack", "archer", "lancer", "pendulum", "hollowlegs", "lowline", "valkyr",
	"pilgrim", "sidesaddle", "hussar", "hauteecole", "parthian", "ashen" }

-- Merge every style over the base once, so the animation only blends tables.
local GAITS = { "Idle", "Walk", "Canter", "Gallop" }
local function copyPose(p)
	local o = {}
	for k, v in pairs(p) do
		if type(v) == "table" then o[k] = { v[1], v[2], v[3] } else o[k] = v end
	end
	return o
end
for id, st in pairs(S.Styles) do
	st.id = id
	local amp = {}
	for k, v in pairs(AMP) do amp[k] = (st.amp and st.amp[k]) or v end
	st.amp = amp
	st.fx = st.fx or {}
	st.pose = {}
	for _, g in ipairs(GAITS) do
		local t = copyPose(S.Base[g])
		t.drop = 0
		for k, v in pairs(st.gaits and st.gaits[g] or {}) do
			if type(v) == "table" then t[k] = { v[1], v[2], v[3] } else t[k] = v end
		end
		st.pose[g] = t
	end
	st.tr = {}
	for name, base in pairs(S.BaseTrans) do
		local t = copyPose(base)
		for k, v in pairs(st.trans and st.trans[name] or {}) do
			if type(v) == "table" then t[k] = { v[1], v[2], v[3] } else t[k] = v end
		end
		st.tr[name] = t
	end
end

function S.get(id)
	return S.Styles[id or ""] or S.Styles[S.Default]
end

-- rng: Random. opts.rarity forces a tier. Returns a style id.
function S.roll(rng, opts)
	opts = opts or {}
	local rarity = opts.rarity
	if not rarity then
		local total = 0
		for _, k in ipairs(S.RarityOrder) do total += S.Rarity[k].odds end
		local x = rng:NextNumber() * total
		for _, k in ipairs(S.RarityOrder) do
			x -= S.Rarity[k].odds
			if x <= 0 then rarity = k break end
		end
		rarity = rarity or "common"
	end
	local pool = {}
	for _, id in ipairs(S.Order) do
		if S.Styles[id].rarity == rarity and id ~= opts.exclude then table.insert(pool, id) end
	end
	if #pool == 0 then
		for _, id in ipairs(S.Order) do
			if S.Styles[id].rarity == rarity then table.insert(pool, id) end
		end
	end
	return pool[rng:NextInteger(1, #pool)]
end

return S

-- Purpose: every number and every working thing of the seven mines (lifts, gates, bridges, water, light).
-- Dependencies: none. Places are studs from the mouth of each mine, y up, the same as in Data/<Site>.
-- Public: a table. Levels, pickaxes, gifts and times marked PROPOSED wait for the owner.

local G = {}

-- Where a mine stands. Until the map gives it a mouth, a mine lies in the old deep grid behind the old entrance.
-- The map gives a mouth by putting a part named "<Site>Mouth" into ElysiumMap.Locations: at the feet of the doorway, its front
-- looks out of the mine. Or a line here says where the mine's own zero point stands: LeadCave = { x, y, z, quarter turns }.
-- Both snap to quarter turns and to 4 studs sideways, the grain of the water; the height is taken as it is.
G.Places = {}
-- the fitted places: where the ground was cut for a mine (install/fit_ground.lua), it stands exactly there and needs no mouth.
-- Written by build.py from tools/mines/sites.py.
G.Spots = {
	EmeraldCave = { -6456, 119, -540, 2 },
	SapphireCave = { 2480, 48, 2260, 1 },
	CoalCave = { -11812, 116.5, -4224, 1 },
	LeadCave = { -6160, 98, -2460, 1 },
	AmethystCave = { -5252, 172, 4912, 2 },
	RubyCave = { -6332, 155, 3740, 1 },
	HearthholmDelve = { -6460, 75, 4560, 0 },
	DiamondCave = { 3504, 478, -10728, 0 },
	PlatinumGoldCave = { 1448, 349.4, -6280, 2 },
}
G.Door = { CoalCave = { -32, 0, 0 } } -- the doorway, where it is not the start of the mine's first way
G.Deep = -470 -- nothing in the grid may lie lower: Workspace.FallenPartsDestroyHeight is -500
G.Below = -260 -- the usual height there

G.Tick = 0.5 -- seconds between looks at who is in which mine
G.Near = 260 -- studs round a mine at which its lights and movements wake up on a player's machine
G.Clear = 34 -- a thing closes again only when nobody is this near
G.Ask = 11 -- studs from which a thing can be used
G.CallGap = 0.6 -- seconds between two uses by one player

-- what every surface is made of. `own` is a MaterialVariant of that name if the uploads are in, else the plain material.
-- tint: the colour of the part once that picture is in, because the picture brings its own (rock: `stone` and `tint` of the mine's look)
-- colour: a key of the mine's look, or a colour; the model's own shade is multiplied with it
G.Surfaces = {
	Rock = { material = "Rock", own = "MineRock", colour = "rock", solid = "exact", fine = true },
	Floor = { material = "Ground", own = "MineFloor", colour = "floor", solid = "exact", fine = true },
	Land = { material = "Rock", own = "MineRock", colour = "rock", solid = "exact", fine = true },
	Turf = { material = "Grass", colour = { 88, 96, 62 }, solid = "exact", fine = true }, -- the ground of the region outside the door; the map may colour it
	CoalFace = { material = "Slate", own = "MineRock", colour = { 124, 122, 130 }, shine = 0.06, solid = "exact", fine = true },
	Timber = { material = "Wood", colour = "timber", solid = "exact", picture = "MineBeams", tint = { 196, 190, 188 } },
	OldStone = { material = "Slate", own = "MineOldStone", colour = "old", solid = "exact" },
	Stone = { material = "Slate", own = "MineOldStone", colour = "rock", solid = "exact" },
	Brick = { material = "Concrete", colour = { 122, 74, 56 }, solid = "exact" },
	Bark = { material = "Wood", colour = { 186, 178, 164 }, solid = "hull" },
	Root = { material = "Wood", own = "MineBark", colour = { 134, 100, 78 }, tint = { 255, 255, 255 }, solid = "exact" },
	Crystal = { material = "Glass", colour = { 255, 255, 255 }, shine = 0.12, solid = "exact" },
	CrystalGlow = { material = "Glass", colour = { 255, 255, 255 }, shine = 0.16, solid = "exact" },
	Heart = { material = "Neon", colour = { 232, 150, 120 }, solid = "none" },
	Bronze = { material = "Metal", colour = { 128, 104, 66 }, shine = 0.1, solid = "exact" },
	Iron = { material = "Metal", colour = { 84, 80, 78 }, shine = 0.05, solid = "none" },
	Rope = { material = "Fabric", colour = { 116, 94, 64 }, solid = "none" },
	CoalLump = { material = "Slate", colour = { 52, 50, 54 }, shine = 0.06, solid = "none" },
	LeadBar = { material = "Metal", colour = { 116, 122, 134 }, solid = "exact" },
	CopperOre = { material = "SmoothPlastic", colour = { 255, 255, 255 }, shine = 0.05, solid = "none" },
	LeadOre = { material = "SmoothPlastic", colour = { 255, 255, 255 }, shine = 0.05, solid = "none" },
	SilverOre = { material = "SmoothPlastic", colour = { 255, 255, 255 }, shine = 0.12, solid = "none" },
	silver = { material = "Metal", colour = { 176, 186, 200 }, shine = 0.12, solid = "none" },
	GreatSeam = { material = "Metal", colour = { 255, 255, 255 }, shine = 0.22, solid = "exact" },
	Foliage = { material = "SmoothPlastic", colour = { 255, 255, 255 }, solid = "none" },
	FoliageGlow = { material = "Grass", colour = { 96, 158, 74 }, solid = "none" },
	MushStem = { material = "Sand", colour = { 255, 255, 255 }, solid = "exact" },
	MushCap = { material = "Sand", colour = { 255, 255, 255 }, solid = "none" },
	MushGill = { material = "Neon", colour = { 62, 128, 104 }, solid = "none" },
}

-- inside light. The mist is the mine's own (Data.look.mist); these say how strong everything is
G.Light = {
	Blend = 60, -- studs of way from the mouth over which day turns into mine
	Ambient = 3.4, Outdoor = 3, Air = 1.4, Brightness = 0, Exposure = 0.75, Density = 0.65, Haze = 2.2, -- set by eye in Studio, Dec 31
	Grade = { saturation = -0.28, contrast = -0.1, brightness = 0.03 }, -- the sky's own grading is made for daylight and too strong in the dark
	Lamp = { colour = { 255, 196, 140 }, glass = { 255, 104, 28 }, range = 38, power = 0.9, flicker = 0.12 },
	Hand = { colour = { 255, 190, 120 }, range = 22, power = 0.9 }, -- the player's own small lamp, on in the dark
	Pool = { [0] = 4, [1] = 8, [2] = 14, [3] = 22 }, -- lamps burning at once, by quality
	Sight = 150, -- a lamp farther than this never burns
	-- what a mine has of its own; the rest is as above. `shaft`: how the day falls in through its roof (a spot light and a beam one can see)
	Sites = {
		HearthholmDelve = { Ambient = 1.35, Outdoor = 1.15, Air = 0.8, Exposure = 0.3, Density = 0.6, shaft = { power = 7, width = 13, haze = 0.3, dust = 7 } },
		CoalCave = { Ambient = 1.7, Outdoor = 1.5, Air = 0.9, Exposure = 0.4 },
		DiamondCave = { Ambient = 1.5, Outdoor = 1.3, Air = 0.9, Exposure = 0.45, Density = 0.45, Crystal = 1.6 }, -- PROPOSED, by eye in Studio
		PlatinumGoldCave = { Ambient = 1.9, Outdoor = 1.6, Air = 1.1, Exposure = 0.5, Density = 0.4 }, -- PROPOSED, by eye in Studio
		AmethystCave = { Ambient = 2.1, Outdoor = 1.8, Air = 1.7, Exposure = 0.55, Haze = 2.6, Crystal = 2.6 },
		EmeraldCave = { shaft = { power = 5, width = 6, haze = 0.22, dust = 5 } },
		SapphireCave = { shaft = { power = 4.5, width = 12, haze = 0.2, dust = 5 } },
	},
}

-- loose chips of the model that hang in the way: taken out of the rock when a player's machine wakes the mine.
-- part, the chip's middle (studs from the mouth), how far round it every face goes, and how far up it is put into the rock
-- meshes whose vertex colours hold working numbers instead of a colour: what the crystal's dark and bright ends look like
G.Tints = { AmethystCave = { match = "^Move_%a+%d*_crysd$", skip = "Move_core_crysd", dark = { 30, 13, 68 }, bright = { 112, 48, 214 } } }

G.Mends = {
	HearthholmDelve = { { part = "Rock_17", at = { -113.7, 4.4, 35.5 }, r = 1.2, up = 14 } },
}

G.Ride = { speed = 16, empty = 34, ramp = 6, wait = 1.2 }

--[[ A work is a thing that people move.
  pieces  moving pieces of the model (Data.poses holds how each one goes); parts: still parts of the model that come and go with it
  solid   "shut": only while closed; "moved": before and after; "open": only when open; "never"
  ask     where the opener stands, what the button says, how long it is held; near: the button on the other side of a shortcut
  open    seconds it stays open (nil: until the server ends); saved: remembered for the player who opened it
  water   true: the mine's water sinks while it is open
  gift    ore for the one who does it; once: only one time in a life
  safe    where people are put who stand under it when it comes down (within `under` studs) ]]
G.Mines = {
	HearthholmDelve = {
		works = {
			{ id = "pump", ask = { 13, -53.4, -27 }, near = { 160, -53, 126 }, saved = true, text = "Work the pump", thing = "Old pump", hold = 3, open = 600, water = true, pieces = {}, swing = "pump", both = true, at = { 90, -95, 70 }, clear = 125, said = "The water is sinking. There are old steps under it, and a light." },
		},
		rides = {
			bucket = { thing = "Ore bucket", wheel = "wheel", far = "wharf", floor = { 4.0, 4.0, -4.0 }, rail = 2.6,
				stops = { ledge = { at = { -2.5, 3, -18.5 }, name = "the ledge" }, wharf = { at = { 7, -53, -21 }, name = "the wharf" } } },
		},
	},
	LeadCave = {
		works = {
			{ id = "prop", pieces = { "prop" }, solid = "moved", ask = { 101.6, -3.4, -6 }, text = "Set the prop", thing = "Sagging roof", hold = 2, open = 900 },
			{ id = "last", pieces = { "lastA", "lastB", "@roof" }, solid = "moved", ask = { 139.9, -4, -3.2 }, text = "Cut the last pillar", thing = "The last pillar", hold = 3,
				need = { tier = 2, level = 15 }, open = 1200, under = 24, at = { 143, -7.8, -4 }, safe = { 156, -5, 3.4 }, shake = true }, -- PROPOSED level
			{ id = "oldfall", pieces = { "@old" }, solid = "shut", ask = { 4.8, 0.6, 43 }, near = { 2, 3, 29 }, text = "Dig through", thing = "Old fall", hold = 3, open = 300, saved = true },
		},
	},
	AmethystCave = {
		works = {
			{ id = "bridge", pieces = { "bridge" }, solid = "moved", note = 8, open = 420 },
			{ id = "heart", pieces = { "@petals" }, solid = "never", tune = true, open = 240, gift = { "Amethyst", 3 }, chord = true },
			{ id = "plug", pieces = { "@plug" }, solid = "shut", ask = { 156, 27.6, -1 }, near = { 172, 33, 3 }, text = "Strike the thin wall", thing = "Daylight behind the stone", hold = 1.5,
				need = { tier = 1 }, open = 300, saved = true },
		},
		-- wide: how much broader the tops are than in the model, so that a jump from a walk reaches the next one
		-- the stone answers: a step carries for `hold` seconds after its note, else it sinks under whoever stands on it
		notes = { cross = 7, hold = 45, sink = 7, down = 2.4, back = 5, wide = 1.25, near = 17, tune = { 9, 15 }, pitch = { 0.5, 0.56, 0.63, 0.67, 0.75, 0.84, 0.94 } },
	},
	SapphireCave = {
		works = {
			{ id = "sluice", pieces = {}, ask = { 172.6, -16.6, -1.2 }, text = "Turn the sluice wheel", thing = "Sluice wheel", hold = 3, open = 420, water = true, swing = "wheel" },
		},
	},
	EmeraldCave = {
		works = {
			{ id = "ripe", pieces = {}, ask = { 67.5, -30.6, 8.4 }, text = "Take it", thing = "The one that woke", hold = 1, open = 1, gift = { "Emerald", 2 }, once = true, saved = true, need = { level = 55 } }, -- PROPOSED level
			{ id = "bowl", pieces = { "@arm" }, grow = 0.42, solid = "open", parts = { "FoliageGlow" }, ask = { 96.6, -37, -1.8 }, text = "Tip the bowl", thing = "Bowl of old sap", hold = 2, open = 900 },
		},
	},
	RubyCave = {
		works = {
			{ id = "great", pieces = { "great" }, vanish = true, solid = "shut", ask = { -1.6, 106.6, 1 }, text = "Strike it loose", thing = "The great ruby", hold = 3, need = { tier = 4, level = 65 },
				open = 1800, gift = { "Ruby", 3 }, red = true }, -- PROPOSED level
		},
		rides = {
			crane = { thing = "Crane", hook = "hook", hang = 9, arm = "crane", floor = { 5.4, 5.4, 0 }, rail = 2.2,
				stops = { gap = { name = "the gap" }, far = { name = "the far side of the gap" }, crown = { name = "the crown" }, foot = { name = "the foot of the tower" } } },
		},
	},
	DiamondCave = {
		works = {
			{ id = "plug", pieces = { "@plug" }, solid = "shut", ask = { 5.5, 6.7, -55.2 }, near = { -0.2, 6.7, -58.2 }, text = "Strike the thin crust", thing = "Cold crust", hold = 1.5,
				need = { tier = 1 }, open = 300, saved = true },
		},
		--[[ the mountain breathes: every so often warm air rises through the chimney and carries up whoever stands in it. All PROPOSED.
		  every   seconds from one breath to the next, while somebody is in the cave; warn: rumble before it; blow: how long it takes people along
		  late    whoever steps in this close to its end is only lifted a little and set down again
		  reach   studs from the middle in which it takes hold; over: how far above the gallery they are carried in
		  rise, carry, down   studs a second; most: no ride takes longer than this, then it sets down
		  heat    on the crust: seconds until it burns, health a second, and the share of health it never takes ]]
		breath = { every = 45, warn = 6, blow = 9, late = 2.5, reach = 20, over = 6, rise = 34, carry = 22, down = 7, most = 14, force = 60000,
			axis = { 1, 1 }, low = -78, crown = { 5.50, 32, 29.65 }, spots = { { 0, 0 }, { 3, 0 }, { -3, 0 }, { 0, 3.2 }, { 3, 3.2 }, { -3, 3.2 } },
			heat = { top = -71, r = 26, grace = 4, hurt = 4, leave = 0.15 } },
	},
	PlatinumGoldCave = {
		works = {
			{ id = "last", pieces = { "last" }, solid = "moved", ask = { 99.9, 22.6, 24 }, near = { 62.4, 2.6, 20 }, text = "Lay down three blocks of platinum", nearText = "Pull the rope", thing = "The last stone", hold = 1.5,
				pay = { "Platinum", 3, "It lacks the weight of three blocks of platinum ore." }, open = 600, saved = true, at = { 70.9, 3, 18 }, under = 8, safe = { 56.1, 3.4, 10.4 }, clear = 45, shake = true },
		},
		--[[ the stones on their needles tip under whoever stands on them. All PROPOSED. MineRules.lean has the sum.
		  hold    the weight, at its very end, that a stone's own ore bears before it swings over; one player weighs 1
		  soft    how much more or less swings it from level to either end; speed: degrees a second; step: degrees too small to tell anybody
		  ores    what weighs in a sack: every `block` pieces as much as one player, `most` players at the most; counted again after `again` seconds
		  look, idle   seconds between two looks while somebody is inside, and while nobody is; reach: from a player's middle down to the stone
		  said    what somebody reads whose sack is too heavy, at most every `tell` seconds ]]
		scales = { hold = { one = 2.2, two = 2.2, three = 2.2, four = 2 }, soft = 1.5, speed = 8, step = 0.4, ores = { "Platinum", "Gold", "Silver", "Lead", "Iron" }, block = 5, most = 2, again = 2,
			look = 0.25, idle = 1.5, reach = 5.5, tell = 30, said = "Your sack tips the stone. Carry less, or let somebody stand on its other end." },
	},
	CoalCave = {
		works = {
			{ id = "wall", pieces = { "wall" }, vanish = true, solid = "shut", ask = { 78, -186.6, -25.6 }, text = "Break the wall", thing = "Walled up hole", hold = 3, need = { tier = 3, level = 35 }, open = 600 },
			{ id = "wall2", pieces = { "wall2" }, vanish = true, solid = "shut", ask = { 31, -246.6, -51 }, text = "Break the wall", thing = "Fallen stones", hold = 4, need = { tier = 4, level = 65 }, open = 600 },
			{ id = "grate", pieces = { "grate" }, solid = "shut", ask = { 28, -195, 12 }, near = { 32.5, -187, 12 }, text = "Lift the grate", thing = "Iron grate", hold = 1, open = 20, saved = true },
			{ id = "boards", pieces = { "doorbar", "leafleft", "leafright" }, solid = "shut", ask = { 0, -246.6, -9.5 }, text = "Lift the bar", thing = "Boarded up door", hold = 2, open = 60 },
		},
		rides = {
			cage = { thing = "The lift", wheel = "wheel", floor = { 9.4, 9.4, 0 }, rail = 4.4, gate = 3,
				far = "workings", farOnly = true, -- the lift stops at the Old Workings only for those who once took it from there
				stops = { head = { at = { -7.6, 3, 0 }, name = "the yard" }, day = { at = { 7.6, -35, 0 }, name = "the Day Level" }, steps = { at = { 7.6, -187, 0 }, name = "the Black Steps" },
					workings = { at = { 3.6, -246.6, -12 }, name = "the Old Workings", opens = "boards" } } },
		},
		pools = { { at = { 84, -396.2, 9 }, size = { 30, 20 } } },
		-- the lowest hall: with the lamp out the eyes learn to see, and somebody looks back
		quiet = { below = -300, learn = 6, exposure = 1.5, cap = { colour = { 92, 214, 170 }, range = 34, power = 1.1 }, seam = { at = { 118, -370, 4 }, colour = { 170, 214, 224 }, range = 46, power = 1.4 },
			eyes = { { 107, -391.4, -14 }, { 62, -390.8, -22 }, { 40, -391.2, 24 }, { 92, -391, 30 }, { 18, -391.3, -4 }, { 74, -384, 36 } } },
	},
}

-- The ways to the sea below: where the mine's own rock ends (studs from the mouth, quarter turns) and where the way comes out below
-- (its floor, and quarter turns if the place there asks for a direction: -1 walks towards +z; else it goes on as at the mine).
-- One stands as soon as its mine has a mouth on the map, the Passage service is in and FallenPartsDestroyHeight is low enough.
-- With `to` a way ends in another mine instead (the same numbers there: the turn looks out of that mine). Its works are as in G.Mines,
-- with `beyond`: studs along the way after which a player stands on the far side, from where a shortcut is opened for the first time;
-- climb: the way's ladders carry only while it is open.
G.Joins = {
	DrownedStair = { mine = "HearthholmDelve", at = { 168, -56, 152 }, turn = -1, sea = { -6028, -2929.7, 3834 }, seaTurn = -1 }, -- at the top of the wet steps behind the hearth hall, walking south,
	AxholmGallery = { mine = "CoalCave", at = { 32, -192, 92 }, turn = -1, sea = { -12250, -2640, -2900 } },
	ShieldPool = { mine = "LeadCave", at = { 144, -16.05, 44 }, turn = 3, to = { mine = "EmeraldCave", at = { -12, -28.36, 0 }, turn = 2 }, works = {
		{ id = "gate", pieces = { "gate" }, solid = "shut", ask = { 55.6, -2.5, -4.2 }, beyond = 91, text = "Lift the gate", thing = "War gate", hold = 2, open = 300, saved = true },
	} },
	RedCistern = { mine = "EmeraldCave", at = { 116, -41.49, -4 }, turn = 0, to = { mine = "RubyCave", at = { -144, 19.05, -44 }, turn = 1 }, works = {
		{ id = "drain", pieces = { "wheel", "wheel2" }, solid = "never", ask = { 119.1, 4.1, -2.8 }, near = { 21.4, 3.6, -2.3 }, at = { 70.9, -3, 0.5 }, clear = 90, beyond = 114, text = "Turn the wheel", thing = "Cistern wheel", hold = 3, open = 420, water = true, saved = true },
	} },
	RootWater = { mine = "AmethystCave", at = { 176, 31.79, -16 }, turn = 1, to = { mine = "SapphireCave", at = { 168, -19.85, -20 }, turn = 1 }, works = {
		{ id = "raft", pieces = { "raft" }, solid = "moved", ask = { 82.2, -2, -2.1 }, beyond = 122, text = "Let the raft fall", thing = "Raft on a rope", hold = 1.5, open = 300, saved = true },
	} },
	NeedleLake = { mine = "CoalCave", at = { 48, -249.6, -64 }, turn = 1, to = { mine = "LeadCave", at = { 180, -7.97, 4 }, turn = 0 }, works = {
		{ id = "sluice", pieces = { "board" }, solid = "shut", ask = { 87.7, -1.6, -25.1 }, beyond = 147, text = "Pull up the board", thing = "Sluice in the dam", hold = 2, open = 300, saved = true },
	} },
	BucketWell = { mine = "HearthholmDelve", at = { 60, -21.47, -20 }, turn = 1, to = { mine = "AmethystCave", at = { -60, 4.96, 36 }, turn = 2 }, works = {
		{ id = "ladder", pieces = { "ladder" }, solid = "open", climb = true, ask = { 52, -27, 25.4 }, near = { 39, 3, 25.2 }, beyond = 68, text = "Let the ladder down", thing = "Rope ladder", hold = 1.5, open = 300, saved = true },
	} },
}
G.Join = {
	Keep = 26, -- studs into the way in which the mine behind you stays awake: until the first corner hides it
	Sleeve = 15, -- studs of hewn doorway between a mine's hall and the start of a way to another mine: they belong to the mine
	Width = 20, -- half the breadth of the halls on the ways between mines: so far from the middle line the Passage service still counts people
	Under = -1000, -- below this height nothing is a mine any more, it is the sea's
	-- the sea's own light, until ReplicatedStorage.Below brings its table
	Look = { ambient = { 20, 29, 34 }, exposure = 0.15, shine = 0.12, density = 0.38, haze = 1.6, mist = { 30, 48, 57 }, far = { 10, 17, 21 } },
}

-- whoever slips through the ground is brought back to where they last stood (FallRescue)
G.Fall = {
	Tick = 0.5, -- seconds between looks
	Speed = 120, -- studs a second downwards: divers and climbers never get there
	Drop = 90, -- studs under the last firm ground
	Look = 1200, -- studs down in which there has to be something to land on, or it is no real fall
	Lift = 4,
	-- places one can fall into and not leave (mine, studs from its mouth: from, to, and where one stands again after Wait seconds)
	Pits = { { "CoalCave", -6.5, -264, -6.5, 6.5, -254, 6.5, 9.5, -187, 0 } }, -- the foot of the lift shaft, whose doorway is boarded up
}

G.LampKey = "L"
G.LampPad = "DPadDown"

-- which site already had a mining level or none stays as in CraftConfig; these ways in are open to everybody
-- where F2 Travel sets one down before each cave (feet x, y, z) and what one looks at from there; found with the walking body of tools/mines/faults
G.Stands = {
	EmeraldCave = { -6387, 116.8, -556, -6410, 122, -549 },
	SapphireCave = { 2495.5, 50.9, 2316.5, 2482, 52, 2264 }, -- down the path, the blue water in view
	CoalCave = { -11812, 113.3, -4168, -11812, 120, -4192 },
	LeadCave = { -6169, 100.5, -2379, -6162, 104, -2402 },
	AmethystCave = { -5106, 208, 4753, -5150, 214, 4752 }, -- on the path, the whole geode in view
	RubyCave = { -6192, 221.5, 3877, -6218, 226, 3877 }, -- straight before the opening, not before its left wall
	HearthholmDelve = { -6520, 130, 4710, -6520, 135, 4684 },
	DiamondCave = { 3441.1, 478.4, -10854.8, 3451.6, 485, -10833.3 },
	PlatinumGoldCave = { 1463.1, 314.4, -6218.2, 1450, 352, -6278 }, -- at the foot of the steps, the fall and the gap above
}
G.Inside = { CoalCave = { -9, 4, 0 } } -- where the old entrance lets people in, when it is not the start of the first way

return G

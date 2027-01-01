-- Elysium mines, step 1: the code of the seven refined mines. Run in Studio (Edit mode). Safe to run again. One undo step.
-- Then run install_mines_data.lua, and arrange_mines.lua once the models are imported.
-- Without models in ServerStorage.MineModels nothing changes in the game: every mine stays the old cave until its model is there.
-- Changes four older scripts at marked places, all or nothing. To undo everything: set UNDO = true and run again.
local UNDO = false
local FILES = {
	{ "ReplicatedStorage", "ModuleScript", "MineConfig", [====[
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
G.Inside = { CoalCave = { -9, 4, 0 } } -- where the old entrance lets people in, when it is not the start of the first way

return G
]====] },
	{ "ReplicatedStorage", "ModuleScript", "MineRules", [====[
--!strict
-- Purpose: the sums and rules of the mines that need no world: is a point inside, who may open what, where a ride is, how a piece stands.
-- Dependencies: none, so it is tested outside Studio (offline-tests).
-- Public: inside, bounds, canOpen, rideTime, rideAt, along, nearestOn, pathLength, slab, frameAt, tune

export type Box = { number } -- x, y, z, size x, size y, size z (corner first)
export type Work = {
	id: string, pieces: { string }?, open: number?, saved: boolean?,
	need: { tier: number?, level: number? }?, once: boolean?, both: boolean?,
}

local R = {}

-- boxes come as one flat list of numbers, six for each box
function R.inside(flat: { number }, x: number, y: number, z: number): boolean
	for i = 1, #flat, 6 do
		local dx, dy, dz = x - flat[i], y - flat[i + 1], z - flat[i + 2]
		if dx >= 0 and dy >= 0 and dz >= 0 and dx < flat[i + 3] and dy < flat[i + 4] and dz < flat[i + 5] then return true end
	end
	return false
end

function R.bounds(flat: { number }): ({ number }, { number })
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for i = 1, #flat, 6 do
		for k = 0, 2 do
			lo[k + 1] = math.min(lo[k + 1], flat[i + k])
			hi[k + 1] = math.max(hi[k + 1], flat[i + k] + flat[i + k + 3])
		end
	end
	return lo, hi
end

-- side: "far" (where a shortcut is opened for the first time) or "near"
function R.canOpen(work: Work, side: string, saved: boolean, level: number, tier: number): (boolean, string?)
	if side == "near" and not saved and not work.both then return false, "It is closed from the other side." end
	if work.once and saved then return false, "You have taken yours. It will not give twice." end
	local need = work.need
	if need and not (saved and work.saved) then
		if need.level and level < need.level then return false, ("You need Mining %d for this."):format(need.level) end
		if need.tier and tier < need.tier then return false, tier == 0 and "You need a pickaxe for this." or "Your pickaxe is too soft for this." end
	end
	return true, nil
end

-- a ride speeds up, runs, slows down: seconds it takes, and how far along it is after t seconds
function R.rideTime(length: number, speed: number, ramp: number): number
	local d = speed * speed / ramp
	if length < d then return 2 * math.sqrt(length / ramp) end
	return length / speed + speed / ramp
end

function R.rideAt(t: number, length: number, speed: number, ramp: number): number
	local whole = R.rideTime(length, speed, ramp)
	if t <= 0 then return 0 elseif t >= whole then return length end
	local up = math.min(speed / ramp, whole / 2)
	if t < up then return ramp * t * t / 2 end
	if t > whole - up then return length - ramp * (whole - t) ^ 2 / 2 end
	return ramp * up * up / 2 + ramp * up * (t - up)
end

function R.pathLength(path: { { number } }, from: number, to: number): number
	local s = 0
	for i = from, to - 1 do
		local a, b = path[i], path[i + 1]
		s += math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
	end
	return s
end

-- the place s studs after point `from` on the way to point `to` (either may be the larger)
function R.along(path: { { number } }, from: number, to: number, s: number): (number, number, number)
	local step = to >= from and 1 or -1
	local i = from
	while i ~= to do
		local a, b = path[i], path[i + step]
		local d = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
		if s <= d and d > 0 then
			local u = s / d
			return a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u
		end
		s -= d
		i += step
	end
	local e = path[to]
	return e[1], e[2], e[3]
end

-- how far along a path a point is (studs from its start)
function R.nearestOn(path: { { number } }, x: number, y: number, z: number): number
	local best, at, run = math.huge, 0, 0
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
		local len2 = dx * dx + dy * dy + dz * dz
		local u = len2 > 0 and math.clamp(((x - a[1]) * dx + (y - a[2]) * dy + (z - a[3]) * dz) / len2, 0, 1) or 0
		local d = (x - a[1] - dx * u) ^ 2 + (y - a[2] - dy * u) ^ 2 + (z - a[3] - dz * u) ^ 2
		if d < best then best, at = d, run + u * math.sqrt(len2) end
		run += math.sqrt(len2)
	end
	return at
end

-- the slice of a box between two heights: its lower edge and its height, or nothing
function R.slab(y: number, h: number, low: number, high: number): (number?, number?)
	local a, b = math.max(y, low), math.min(y + h, high)
	if b - a < 0.05 then return nil, nil end
	return a, b - a
end

-- between which two frames of a movement second t lies, and how far
function R.frameAt(poses: { { number } }, t: number): (number, number, number)
	local n = #poses
	if t <= poses[1][1] then return 1, 1, 0 end
	for i = 2, n do
		if t < poses[i][1] then
			return i - 1, i, (t - poses[i - 1][1]) / math.max(poses[i][1] - poses[i - 1][1], 1e-3)
		end
	end
	return n, n, 0
end

-- a tune of n notes, every note once; roll(a, b) gives a whole number
function R.tune(n: number, roll: (number, number) -> number): { number }
	local out = {}
	for i = 1, n do out[i] = i end
	for i = n, 2, -1 do
		local j = roll(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

return R
]====] },
	{ "ServerScriptService", "ModuleScript", "MinePlace", [====[
--!strict
-- Purpose: puts a mine into the world (model, hollow ground, water, ore, ladders) and knows who is inside which mine.
-- Dependencies: MineConfig, MineRules, Data (ReplicatedStorage.Mines); models in ServerStorage.MineModels; CraftWorld calls build.
-- Public: has(site), build(site, W, atPos?, rng) -> record?, watch(), siteAt(pos) -> in, near, ladders(list, origin) -> Folder; records, joins

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local folder = ReplicatedStorage:WaitForChild("Mines")
local G = require(folder:WaitForChild("MineConfig")) :: any
local R = require(folder:WaitForChild("MineRules"))

export type Record = {
	site: string, data: any, model: Model, origin: CFrame, pieces: { [string]: Model }, level: number, under: boolean,
	lo: Vector3, hi: Vector3, mouth: CFrame,
}

local P = {}
P.records = {} :: { [string]: Record }
P.joins = {} :: { [string]: any } -- filled by MineJoins: the ways to the sea below

local function models(): Instance?
	return ServerStorage:FindFirstChild("MineModels")
end

function P.has(site: string): boolean
	local m = models()
	return m ~= nil and m:FindFirstChild(site) ~= nil and folder:FindFirstChild("Data") ~= nil and (folder :: any).Data:FindFirstChild(site) ~= nil
end

local function cframe(p: { number }): CFrame -- { second, x, y, z, nine numbers of the turning }
	return CFrame.new(p[2], p[3], p[4], p[5], p[6], p[7], p[8], p[9], p[10], p[11], p[12], p[13])
end
P.cframe = cframe

-- where the mine's own zero point comes to stand, if the map gave it a mouth. The map's part stands at the feet of the doorway and
-- its front looks out, so the first point of the mine's way lies on it. Quarter turns, and 4 studs sideways: the grain of the water.
function P.placed(site: string, W: any): CFrame?
	local cf: CFrame?
	local map = workspace:FindFirstChild("ElysiumMap")
	local places = map and map:FindFirstChild("Locations")
	local mark = places and places:FindFirstChild(site .. "Mouth")
	local spot = G.Spots[site]
	local ground = map and map:FindFirstChild("Ground")
	if spot and ground and ground:FindFirstChild("Mine_" .. site) then
		return CFrame.new(spot[1], spot[2], spot[3]) * CFrame.Angles(0, spot[4] * math.pi / 2, 0)
	end
	if mark and mark:IsA("BasePart") then
		local _, turn = mark.CFrame:ToOrientation()
		local way = CFrame.Angles(0, math.round(turn / (math.pi / 2)) * math.pi / 2 - math.pi / 2, 0) -- the mine runs along its own x, away from where the front looks
		local door = G.Door[site] or (require((folder :: any).Data[site]) :: any).mouth
		cf = CFrame.new(mark.Position) * way * CFrame.new(-door[1], -door[2], -door[3])
	elseif G.Places[site] then
		local q = G.Places[site]
		cf = CFrame.new(q[1], q[2], q[3]) * CFrame.Angles(0, (q[4] or 0) * math.pi / 2, 0)
	end
	if not cf then return nil end
	local _, yaw = cf:ToOrientation()
	local function snap(v: number): number return math.round(v / 4) * 4 end
	return CFrame.new(snap(cf.X), cf.Y, snap(cf.Z)) * CFrame.Angles(0, math.round(yaw / (math.pi / 2)) * math.pi / 2, 0)
end

local function fill(origin: CFrame, x: number, y: number, z: number, sx: number, sy: number, sz: number, what: Enum.Material)
	workspace.Terrain:FillBlock(origin * CFrame.new(x + sx / 2, y + sy / 2, z + sz / 2), Vector3.new(sx, sy, sz), what)
end

-- fills or empties the water of one basin between two heights
function P.water(rec: any, basin: any, low: number, high: number, wet: boolean)
	local b = basin.boxes
	for i = 1, #b, 6 do
		local y, h = R.slab(b[i + 1], b[i + 4], low, high)
		if y and h then fill(rec.origin, b[i], y, b[i + 2], b[i + 3], h, b[i + 5], wet and Enum.Material.Water or Enum.Material.Air) end
	end
end

-- ropes and rungs are climbed on hidden trusses
function P.ladders(list: { { number } }, origin: CFrame): Folder
	local ladders = Instance.new("Folder")
	ladders.Name = "Ladders"
	for _, c in ipairs(list) do
		local t = Instance.new("TrussPart")
		local h = math.max(2, math.floor(c[4] / 2) * 2)
		t.Size = Vector3.new(2, h, 2)
		t.CFrame = origin * CFrame.new(c[1], c[2] + h / 2, c[3])
		t.Anchored, t.Transparency, t.CastShadow = true, 1, false
		t.Parent = ladders
	end
	return ladders
end

function P.build(site: any, W: any, gridOrigin: Vector3?, rng: Random): Record?
	local id = site.id
	if not P.has(id) then return nil end
	local data = require((folder :: any).Data[id]) :: any
	local placed = P.placed(id, W)
	local lo, hi = R.bounds(data.air)
	local origin = placed
	if not origin then
		if not gridOrigin then return nil end
		local y = math.max(G.Below, G.Deep - lo[2])
		origin = CFrame.new(math.round(gridOrigin.X / 4) * 4, math.ceil(y / 4) * 4, math.round(gridOrigin.Z / 4) * 4)
	end
	local o = origin :: CFrame
	if o.Y + lo[2] < workspace.FallenPartsDestroyHeight + 20 then
		warn(("[Mines] %s would reach down to %d, but the world ends at %d: not built"):format(id, o.Y + lo[2], workspace.FallenPartsDestroyHeight))
		return nil
	end

	-- the ground gives way before the model stands in it
	if placed then
		local a = data.air
		for i = 1, #a, 6 do fill(o, a[i], a[i + 1], a[i + 2], a[i + 3], a[i + 4], a[i + 5], Enum.Material.Air) end
	end

	local model = ((models() :: Instance):FindFirstChild(id) :: Model):Clone()
	model.WorldPivot = CFrame.identity
	model:PivotTo(o)
	model:SetAttribute("Site", id)
	model:SetAttribute("Origin", o)
	model:SetAttribute("Placed", placed ~= nil)
	local pieces: { [string]: Model } = {}
	local box = model:FindFirstChild("Pieces")
	for _, p in ipairs(box and box:GetChildren() or {}) do
		local poses = data.poses[p.Name]
		if p:IsA("Model") and poses then
			p:PivotTo(o * cframe(poses[1]))
			pieces[p.Name] = p
		end
	end
	local rec: Record = {
		site = id, data = data, model = model, origin = o, pieces = pieces, level = 0, under = placed ~= nil,
		lo = Vector3.new(lo[1], lo[2], lo[3]), hi = Vector3.new(hi[1], hi[2], hi[3]),
		mouth = o * CFrame.new(data.mouth[1], data.mouth[2] + 3, data.mouth[3]),
	}
	for _, basin in ipairs(data.water) do P.water(rec, basin, -1e4, basin.level, true) end

	P.ladders(data.climb, o).Parent = model

	local home = workspace:FindFirstChild("Mines")
	if not home then
		home = Instance.new("Folder")
		home.Name = "Mines"
		home.Parent = workspace
	end
	local old = home:FindFirstChild(id)
	if old then old:Destroy() end
	model.Parent = home

	for _, v in ipairs(data.veins) do
		local at = Vector3.new(v.at[1], v.at[2] - (v.hang and 0 or 0.4), v.at[3])
		local cf = o * CFrame.lookAt(at, at + Vector3.new(v.face[1], 0, v.face[2]))
		W.makeVein(id, v.ore, rng:NextNumber() < W.activeShare and "active" or "static", v.zone, cf, rng, v.hang, v.hang and "Wall" or "Face") -- the last word: PR 54's vein shapes, a small one in a wall or a full one facing the way
	end
	P.records[id] = rec
	return rec
end

function P.localOf(rec: Record, pos: Vector3): Vector3
	return rec.origin:PointToObjectSpace(pos)
end

-- the mine this point is in; in the deep grid everything round the model counts, there is nothing else there
function P.siteAt(pos: Vector3): (string?, string?)
	for id, join in pairs(P.joins) do
		for side, cf in pairs(join.copies) do
			local q = cf:PointToObjectSpace(pos)
			if R.inside(join.data.air, q.X, q.Y, q.Z) then
				-- up to the first corner the mine can still be seen, so it stays awake
				local s = R.nearestOn(join.path, q.X, q.Y, q.Z)
				if side == "A" and s < G.Join.Keep then return join.mine, join.mine end
				if join.to and side == "B" and s > join.length - G.Join.Keep then return join.to, join.to end
				return id, id
			elseif join.to then -- the hewn doorway before it
				local far = join.path[#join.path]
				local x, y, z = q.X, q.Y, q.Z
				if side == "B" then x, y, z = far[1] - q.X, q.Y - far[2], q.Z - far[3] end
				if x > -G.Join.Sleeve and x <= 0 and y > -1.5 and y < 11 and math.abs(z) < 6 then
					local mine = side == "A" and join.mine or join.to
					return mine, mine
				end
			end
		end
	end
	local near: string?
	for id, rec in pairs(P.records) do
		local q = rec.origin:PointToObjectSpace(pos)
		local lo, hi = rec.lo, rec.hi
		local away = math.max(lo.X - q.X, q.X - hi.X, lo.Y - q.Y, q.Y - hi.Y, lo.Z - q.Z, q.Z - hi.Z)
		if away < G.Near then
			near = id
			if not rec.under then return id, id end
			if away < 0 and R.inside(rec.data.air, q.X, q.Y, q.Z) then return id, id end
		end
	end
	return nil, near
end

-- tells every player's machine which mine they are in (InCave) and which one is near enough to wake (NearMine)
function P.watch()
	local mine: { [Player]: string } = {}
	Players.PlayerRemoving:Connect(function(p) mine[p] = nil end)
	task.spawn(function()
		while next(P.records) do
			for _, player in ipairs(Players:GetPlayers()) do
				local root = player.Character and player.Character.PrimaryPart
				if root then
					local id, near = P.siteAt(root.Position)
					local low = root.Position.Y < G.Join.Under
					if id then -- on a way down the mark comes at its top: the sea's guard kills whoever is deep without it, and it may look first
						local char = player.Character :: Model
						local sea = G.Joins[id] and G.Joins[id].sea
						if (sea or root.Position.Y < -300) and not char:GetAttribute("Below") then char:SetAttribute("Below", "Way") end
						if root.Position.Y > -200 and not sea and char:GetAttribute("Below") then char:SetAttribute("Below", nil) end
					elseif low and mine[player] then
						mine[player] = nil
						player:SetAttribute("InCave", "Below") -- no weather and no open sea under the continent
					elseif not low and not mine[player] and player:GetAttribute("InCave") == "Below" then
						player:SetAttribute("InCave", nil)
					end
					if player:GetAttribute("NearMine") ~= near then player:SetAttribute("NearMine", near) end
					if id and mine[player] ~= id then
						mine[player] = id
						player:SetAttribute("InCave", id)
					elseif not id and mine[player] then
						if player:GetAttribute("InCave") == mine[player] then player:SetAttribute("InCave", nil) end
						mine[player] = nil
					end
				end
			end
			task.wait(G.Tick)
		end
	end)
end

return P
]====] },
	{ "ServerScriptService", "ModuleScript", "MineJoins", [====[
--!strict
-- Purpose: the ways from the mines down to the sea below and from one mine to another. Each is one bend that stands twice, at the mine (A) and at its other end (B);
--   the Passage service moves people between the two where nobody can see it, so there is no loading screen.
-- Dependencies: MineConfig (Joins), MineRules, MinePlace (records, joins), PassageService; models in ServerStorage.MineModels.
-- Public: build() -> { string } (one line for each way: that it stands, or why not)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")

local folder = ReplicatedStorage:WaitForChild("Mines")
local G = require(folder:WaitForChild("MineConfig")) :: any
local R = require(folder:WaitForChild("MineRules")) :: any
local P = require(SSS:WaitForChild("MinePlace")) :: any

local J = {}

local function marker(name: string, cf: CFrame, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.CFrame, p.Size = name, cf, size
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	return p
end

local function copy(id: string, side: string, at: CFrame, data: any): (Model, { [string]: Model })
	local model = ((ServerStorage :: any).MineModels:FindFirstChild(id) :: Model):Clone()
	model.Name = side
	model.WorldPivot = CFrame.identity
	model:PivotTo(at)
	model:SetAttribute("Origin", at)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local base = marker("Base", at, Vector3.one)
	base.Parent = model
	model.PrimaryPart = base
	local line = Instance.new("Folder")
	line.Name = "Path"
	for i, q in ipairs(data.path) do marker(tostring(i), at * CFrame.new(q[1], q[2], q[3]), Vector3.one * 0.2).Parent = line end
	line.Parent = model
	local pieces: { [string]: Model } = {}
	local box = model:FindFirstChild("Pieces")
	for _, p in ipairs(box and box:GetChildren() or {}) do
		local poses = data.poses[p.Name]
		if p:IsA("Model") and poses then
			p:PivotTo(at * P.cframe(poses[1]))
			pieces[p.Name] = p
		end
	end
	if #data.climb > 0 then P.ladders(data.climb, at).Parent = model end
	-- the end nobody ever reaches in this copy is shut
	local last = data.path[#data.path]
	local x = side == "A" and last[1] + 1 or -1
	local q = side == "A" and last or data.path[1]
	local wall = marker("Shut", at * CFrame.new(x, q[2] + 5, q[3]), Vector3.new(2, 18, 18))
	wall.CanCollide, wall.CanQuery, wall.Transparency, wall.Material = true, true, 0, Enum.Material.Rock
	wall.Color = Color3.fromRGB(30, 33, 35)
	wall.Parent = model
	-- lamps that always burn: they are seen from both sides of the join
	local lamp = G.Light.Lamp
	local glass = Color3.fromRGB(lamp.colour[1], lamp.colour[2], lamp.colour[3])
	for i, l in ipairs(data.lamps) do
		local g = marker("Lamp" .. i, at * CFrame.new(l[1], l[2], l[3]) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(1.1, 0.74, 0.74))
		g.Shape, g.Material, g.Color, g.Transparency = Enum.PartType.Cylinder, Enum.Material.Neon, l[5] and Color3.fromRGB(l[5][1], l[5][2], l[5][3]) or glass, l[5] and 1 or 0 -- with a colour of its own it comes out of stone or mushrooms, without a lamp
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = g.Color, lamp.range, lamp.power * l[4], false
		light.Parent = g
		g.Parent = model
	end
	return model, pieces
end

local function hollow(at: CFrame, a: { number })
	for i = 1, #a, 6 do
		workspace.Terrain:FillBlock(at * CFrame.new(a[i] + a[i + 3] / 2, a[i + 1] + a[i + 4] / 2, a[i + 2] + a[i + 5] / 2), Vector3.new(a[i + 3], a[i + 4], a[i + 5]), Enum.Material.Air)
	end
end

local function one(id: string, join: any): string
	local rec = P.records[join.mine]
	if not rec then return id .. ": " .. join.mine .. " does not stand" end
	if not rec.under then return id .. ": waits until " .. join.mine .. " has its mouth on the map" end
	if not P.has(id) then return id .. ": its model is not in ServerStorage.MineModels" end
	local service = SSS:FindFirstChild("PassageService")
	if not service then return id .. ": the Passage service is not installed" end
	local data = require((folder :: any).Data[id]) :: any
	local to = join.to
	local other = to and P.records[to.mine]
	if to and not (other and other.under) then return id .. ": waits until " .. to.mine .. " has its mouth on the map" end
	local a = rec.origin * CFrame.new(join.at[1], join.at[2], join.at[3]) * CFrame.Angles(0, join.turn * math.pi / 2, 0)
	local last = data.path[#data.path]
	local out: CFrame -- where the way comes out, looking on
	if to then
		out = other.origin * CFrame.new(to.at[1], to.at[2], to.at[3]) * CFrame.Angles(0, (to.turn + 2) * math.pi / 2, 0)
	else
		out = CFrame.new(join.sea[1], join.sea[2], join.sea[3]) * (join.seaTurn and CFrame.Angles(0, join.seaTurn * math.pi / 2, 0) or a.Rotation)
	end
	local b = out * CFrame.new(-last[1], -last[2], -last[3])
	local lowest = math.min(a.Y, b.Y, b.Y + last[2]) - 60
	if workspace.FallenPartsDestroyHeight > lowest then
		return ("%s: Workspace.FallenPartsDestroyHeight is %d, it has to be under %d first"):format(id, workspace.FallenPartsDestroyHeight, lowest)
	end
	local all = workspace:FindFirstChild("Passages")
	if not all then
		all = Instance.new("Folder")
		all.Name = "Passages"
		all.Parent = workspace
	end
	local old = all:FindFirstChild(id)
	if old then old:Destroy() end
	local home = Instance.new("Folder")
	home.Name = id
	local recs = {}
	for side, at in pairs({ A = a, B = b }) do
		hollow(at, data.air)
		local model, pieces = copy(id, side, at, data)
		recs[side] = { site = id, data = data, model = model, origin = at, pieces = pieces }
		for _, basin in ipairs(data.water) do P.water(recs[side], basin, -1e4, basin.level, true) end
		model.Parent = home
	end
	home.Parent = all
	local ok = (require(service) :: any).register(id, home, { kind = "Bend", width = to and G.Join.Width or nil })
	if not ok then
		home:Destroy()
		return id .. ": the Passage service refused it"
	end
	P.joins[id] = { mine = join.mine, to = to and to.mine, recs = recs, data = data, path = data.path, length = R.pathLength(data.path, 1, #data.path), copies = { A = a, B = b } }
	return id .. " stands"
end

function J.build(): { string }
	local said = {}
	for id, join in pairs(G.Joins) do
		local ok, line = pcall(one, id, join)
		table.insert(said, ok and line or id .. ": " .. tostring(line))
	end
	table.sort(said)
	return said
end

return J
]====] },
	{ "ServerScriptService", "ModuleScript", "MineWorks", [====[
--!strict
-- Purpose: everything people move in a mine: gates and shortcuts, bridges, falling roofs, water, lifts, the stones that answer.
--   The server decides and holds the result; the movement in between is drawn by MineView on each player's machine.
-- Dependencies: MineConfig, MineRules, MinePlace, CraftService (levels, pickaxes, saved flags, gifts).
-- Public: start(S), state(site, id), force(site, id, open) for tests and the admin menu

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SSS = game:GetService("ServerScriptService")

local folder = ReplicatedStorage:WaitForChild("Mines")
local G = require(folder:WaitForChild("MineConfig")) :: any
local R = require(folder:WaitForChild("MineRules"))
local P = require(SSS:WaitForChild("MinePlace")) :: any

type Running = {
	rec: any, work: any, node: Configuration, pieces: { string }, parts: { BasePart }, total: number,
	open: boolean, busy: boolean, turn: number, solids: { BasePart }, center: Vector3,
	twin: Running?, -- the same thing in the other copy of a way between two mines: both always do the same
}

local M = {}
local S: any
local works: { [string]: { [string]: Running } } = {}
local lastUse: { [Player]: number } = {}
local event: RemoteEvent

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum and hum.Health > 0 and char and char.PrimaryPart or nil
end

local function flags(player: Player): any
	local k = S.data(player)
	return k and k.book.flags
end
local function key(site: string, id: string): string return "mine_" .. site .. "_" .. id end

local function tierOf(player: Player): number
	local found = S.findPickaxe(player)
	return found and found.pick.tier or 0
end

-- one use each time, from close by: the prompt's own distance is checked again, a client may lie about it
local function allowed(player: Player, at: Vector3): boolean
	local root = rootOf(player)
	local now = os.clock()
	if not root or (root.Position - at).Magnitude > G.Ask + 6 then return false end
	if lastUse[player] and now - lastUse[player] < G.CallGap then return false end
	lastUse[player] = now
	return true
end

local function button(rec: any, at: { number }, text: string, thing: string, hold: number?, parent: Instance?): (ProximityPrompt, Vector3)
	local p = Instance.new("Part")
	p.Name = "Ask"
	p.Size = Vector3.new(1, 1, 1)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Transparency = true, false, false, false, 1
	p.CFrame = rec.origin * CFrame.new(at[1], at[2], at[3])
	local a = Instance.new("ProximityPrompt")
	a.ActionText, a.ObjectText = text, thing
	a.HoldDuration = hold or 0
	a.MaxActivationDistance = G.Ask
	a.RequiresLineOfSight = false
	a.Parent = p
	p.Parent = parent or rec.model
	return a, p.Position
end

local function nobodyNear(at: Vector3, clear: number?): boolean
	for _, player in ipairs(Players:GetPlayers()) do
		local root = rootOf(player)
		if root and (root.Position - at).Magnitude < (clear or G.Clear) then return false end
	end
	return true
end

---------------------------------------------------------------------------
-- Works
---------------------------------------------------------------------------
local function solid(run: Running, state: string)
	local rule = run.work.solid or "never"
	local on = rule == "moved" and state ~= "moving" or rule == "shut" and state == "shut" or rule == "open" and state == "open"
	for _, p in ipairs(run.solids) do p.CanCollide = on end
	for _, p in ipairs(run.parts) do p.CanCollide = false end
end

local function stand(run: Running, last: boolean)
	for _, name in ipairs(run.pieces) do
		local piece, poses = run.rec.pieces[name], run.rec.data.poses[name]
		if piece then piece:PivotTo(run.rec.origin * P.cframe(last and poses[#poses] or poses[1])) end
	end
end

local function shown(run: Running, open: boolean)
	-- a thing that is broken away is gone while open; a thing that grows is there only while open
	local hide = run.work.vanish and open or run.work.grow and not open
	if run.work.vanish or run.work.grow then
		for _, p in ipairs(run.solids) do p.Transparency = hide and 1 or p:GetAttribute("Clear") or 0 end
	end
	for _, p in ipairs(run.parts) do p.Transparency = open and 0 or 1 end
end

local function move(run: Running, open: boolean, led: boolean?)
	if run.twin and not led then move(run.twin, open, true) end
	run.turn += 1
	local mine = run.turn
	run.open, run.busy = open, true
	solid(run, "moving")
	local w = run.work
	run.node:SetAttribute("At", workspace:GetServerTimeNow())
	run.node:SetAttribute("Open", open)
	task.delay(run.total, function()
		if run.turn ~= mine then return end
		-- whoever stands where something heavy lands is put aside, never crushed
		if open and w.under and w.safe then
			local safe = run.rec.origin * CFrame.new(w.safe[1], w.safe[2], w.safe[3])
			for _, player in ipairs(Players:GetPlayers()) do
				local root = rootOf(player)
				if root and (root.Position - run.center).Magnitude < w.under and player.Character then player.Character:PivotTo(safe) end
			end
		end
		stand(run, open)
		shown(run, open)
		solid(run, open and "open" or "shut")
		run.busy = false
	end)
	if w.water then
		task.spawn(function()
			local steps = 24
			for i = 1, steps do
				task.wait(1)
				if run.turn ~= mine then return end
				for n, basin in ipairs(run.rec.data.water) do
					if basin.dry then
						local d = basin.level - basin.dry
						if open then
							local low = basin.level - d * i / steps -- whole cells of the grid: a thin slice of air clears nothing
							P.water(run.rec, basin, low, math.min(low + 9, basin.level + 1), false)
							run.rec.model:SetAttribute("Water" .. n, low) -- swimmers read it (Diving.InnerWater)
						else
							local high = basin.dry + d * i / steps
							P.water(run.rec, basin, math.max(high - 9, basin.dry), high, true)
							run.rec.model:SetAttribute("Water" .. n, high)
						end
					end
				end
			end
		end)
	end
	if open and w.open and not led then
		local function free(): boolean return nobodyNear(run.center, w.clear) and (not run.twin or nobodyNear(run.twin.center, w.clear)) end
		task.delay(w.open + run.total, function()
			while run.turn == mine and not free() do task.wait(3) end
			if run.turn == mine then move(run, false) end
		end)
	end
end

local function give(player: Player, run: Running)
	local gift = run.work.gift
	if not gift then return end
	local left = S.add(player, "Ore_" .. gift[1], gift[2])
	if left and left > 0 then S.notify(player, "Your pack is full. Some of it stays behind.") end
	S.save(player)
end

local function use(run: Running, player: Player, side: string)
	if run.busy then return end
	local w, id = run.work, key(run.rec.site, run.work.id)
	local f = flags(player)
	if not f then return end
	local saved = f[id] == true
	local ok, why = R.canOpen(w, side, saved, S.level(player, "Mining"), w.need and w.need.tier and tierOf(player) or 0)
	if not ok then
		S.notify(player, why)
		return
	end
	if run.open then return end
	if w.saved and not saved then
		f[id] = true
		if not w.once then S.notify(player, "This way stays open for you.") end
	end
	if w.said then S.notify(player, w.said) end
	move(run, true)
	give(player, run)
end

local function names(rec: any, list: { string }): { string }
	local out = {}
	for _, n in ipairs(list) do
		if n:sub(1, 1) == "@" then
			for _, m in ipairs(rec.data.groups[n:sub(2)] or {}) do table.insert(out, m) end
		else
			table.insert(out, n)
		end
	end
	return out
end

local function addWork(rec: any, w: any, home: Instance): Running
	local node = Instance.new("Configuration")
	node.Name = w.id
	node:SetAttribute("Open", false)
	local run: Running = { rec = rec, work = w, node = node, pieces = names(rec, w.pieces), parts = {}, total = 0.6, open = false, busy = false, turn = 0, solids = {},
		center = rec.origin * Vector3.new(unpack((w.at or w.ask or rec.data.marks.heart or { 0, 0, 0 }) :: { number })) }
	for _, name in ipairs(run.pieces) do
		local poses, piece = rec.data.poses[name], rec.pieces[name]
		if poses then run.total = math.max(run.total, poses[#poses][1]) end
		if piece then
			for _, p in ipairs(piece:GetDescendants()) do
				if p:IsA("BasePart") then
					if p.Transparency > 0 then p:SetAttribute("Clear", p.Transparency) end
					if p:GetAttribute("Solid") then table.insert(run.solids, p) elseif w.vanish or w.grow then table.insert(run.solids, p) end
				end
			end
		end
	end
	if w.grow then run.total = w.grow * #run.pieces + 1.2 end
	if w.water then run.total = math.max(run.total, 3) end
	for _, prefix in ipairs(w.parts or {}) do
		for _, p in ipairs(rec.model:GetDescendants()) do
			if p:IsA("BasePart") and p.Name:sub(1, #prefix) == prefix then table.insert(run.parts, p) end
		end
	end
	if w.climb then
		local trusses = rec.model:FindFirstChild("Ladders")
		for _, t in ipairs(trusses and trusses:GetChildren() or {}) do table.insert(run.solids, t) end
	end
	for i, at in pairs({ w.ask, w.near }) do
		local a, pos = button(rec, at, w.text, w.thing, w.hold)
		a.Triggered:Connect(function(player)
			if not allowed(player, pos) then return end
			local side = i == 1 and "far" or "near"
			if w.beyond then -- on a way the buttons may be reached round a gate: what counts is where the player is
				local q = rec.origin:PointToObjectSpace((rootOf(player) :: BasePart).Position)
				side = R.nearestOn(rec.data.path, q.X, q.Y, q.Z) > w.beyond and "far" or "near"
			end
			use(run, player, side)
		end)
	end
	shown(run, false)
	solid(run, "shut")
	node.Parent = home
	return run
end

---------------------------------------------------------------------------
-- Rides: a floor that really moves, so people stand on it
---------------------------------------------------------------------------
local GUARD = 9 -- height of the unseen sides of a ride on its way
local function addRide(rec: any, id: string, r: any, runs: { [string]: Running })
	local way = rec.data.rides[id]
	local piece: Model = rec.pieces[way.piece]
	if not (way and piece) then return end
	local path, stops = way.path, way.stops
	local order = {}
	for name, i in pairs(stops) do table.insert(order, { name = name, i = i }) end
	table.sort(order, function(a, b) return a.i < b.i end)

	-- floor and rails are plain boxes: the model itself never collides
	local fw, fd, fy = r.floor[1], r.floor[2], r.floor[3]
	local body = Instance.new("Model")
	body.Name = "Ride_" .. id
	local function plate(size: Vector3, at: CFrame): BasePart
		local p = Instance.new("Part")
		p.Size, p.Transparency, p.CanTouch, p.CastShadow = size, 1, false, false
		p.CFrame = at
		p.CustomPhysicalProperties = PhysicalProperties.new(4, 0.9, 0, 5, 1)
		p.Parent = body
		return p
	end
	local start = path[1]
	local base = rec.origin * CFrame.new(start[1], start[2], start[3])
	local floor = plate(Vector3.new(fw, 0.8, fd), base * CFrame.new(0, fy - 0.42, 0))
	floor.Name = "Floor"
	for _, s in ipairs({ { fw / 2, 0, 0.3, fd }, { -fw / 2, 0, 0.3, fd }, { 0, fd / 2, fw, 0.3 }, { 0, -fd / 2, fw, 0.3 } }) do
		if r.gate and (s[1] ~= 0 or r.gate == 3 and s[2] < 0) then continue end -- the open sides of the cage, where people step in and out
		plate(Vector3.new(s[3], r.rail, s[4]), base * CFrame.new(s[1], fy + r.rail / 2, s[2]))
	end
	local guards: { BasePart } = {} -- high sides on every edge, solid only on the way: nobody falls out over a crest
	for _, s in ipairs({ { fw / 2 + 0.3, 0, 0.3, fd + 1 }, { -fw / 2 - 0.3, 0, 0.3, fd + 1 }, { 0, fd / 2 + 0.3, fw + 1, 0.3 }, { 0, -fd / 2 - 0.3, fw + 1, 0.3 } }) do
		local g = plate(Vector3.new(s[3], GUARD, s[4]), base * CFrame.new(s[1], fy + GUARD / 2, s[2]))
		g.CanCollide, g.Massless = false, true
		table.insert(guards, g)
	end
	local function guard(on: boolean)
		for _, g in ipairs(guards) do g.CanCollide = on end
	end
	local function hang(model: Model, at: CFrame)
		model:PivotTo(at)
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") then
				p.CanCollide, p.Massless = false, true
				p.Parent = body
			end
		end
		model:Destroy()
	end
	hang(piece, base)
	if r.hook and rec.pieces[r.hook] then hang(rec.pieces[r.hook], base * CFrame.new(0, r.hang, 0)) end
	for _, p in ipairs(body:GetChildren()) do
		if p:IsA("BasePart") and p ~= floor then
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = floor, p, floor
			p.Anchored = false
		end
	end
	local hold = Instance.new("Attachment")
	hold.Position = Vector3.new(0, 0.42 - fy, 0)
	hold.Parent = floor
	local pos = Instance.new("AlignPosition")
	pos.Mode, pos.Attachment0 = Enum.PositionAlignmentMode.OneAttachment, hold
	pos.MaxForce, pos.MaxVelocity, pos.Responsiveness = math.huge, 80, 60
	pos.Position = base.Position
	pos.Parent = floor
	local turn = Instance.new("AlignOrientation")
	turn.Mode, turn.Attachment0 = Enum.OrientationAlignmentMode.OneAttachment, hold
	turn.RigidityEnabled, turn.CFrame = true, base.Rotation
	turn.Parent = floor
	floor.Anchored = true
	body.PrimaryPart = floor
	body:SetAttribute("Ride", id)
	body.Parent = rec.model

	-- where the way brushes the rock the two pass through each other: a bump would throw people off
	local probe = Instance.new("Part")
	probe.Size, probe.Transparency, probe.Anchored, probe.CanCollide, probe.CanTouch = Vector3.new(fw + 1.6, GUARD + 1, fd + 1.6), 1, true, false, false
	probe.Parent = workspace
	local around = OverlapParams.new()
	around.FilterType, around.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { rec.model }
	local free: { [BasePart]: boolean } = {}
	for i = 1, #path - 1 do
		local a, b = Vector3.new(path[i][1], path[i][2], path[i][3]), Vector3.new(path[i + 1][1], path[i + 1][2], path[i + 1][3])
		local n = math.max(1, math.ceil((b - a).Magnitude / 2))
		for k = 0, n do
			probe.CFrame = rec.origin * CFrame.new(a:Lerp(b, k / n)) * CFrame.new(0, fy + GUARD / 2, 0)
			for _, p in ipairs(workspace:GetPartsInPart(probe, around)) do
				if p.CanCollide and p.Anchored and not free[p] and not p:IsDescendantOf(body) then
					free[p] = true
					for _, own in ipairs(body:GetChildren()) do
						if own:IsA("BasePart") and (own.CanCollide or table.find(guards, own)) then
							local c = Instance.new("NoCollisionConstraint")
							c.Part0, c.Part1, c.Parent = own, p, own
						end
					end
				end
			end
		end
	end
	probe:Destroy()

	local counter: Model? = way.counter and rec.pieces[way.counter] or nil
	local here, busy = 1, false
	local function open(player: Player, i: number): boolean -- may this player go to stop i
		if not r.farOnly or order[i].name ~= r.far then return true end
		local f = flags(player)
		return f ~= nil and f[key(rec.site, id)] == true
	end
	local function aboard(): boolean
		for _, player in ipairs(Players:GetPlayers()) do
			local root = rootOf(player)
			if root then
				local q = floor.CFrame:PointToObjectSpace(root.Position)
				if math.abs(q.X) < fw / 2 + 1 and math.abs(q.Z) < fd / 2 + 1 and q.Y > 0 and q.Y < 8 then return true end
			end
		end
		return false
	end
	local function go(i: number)
		if busy or i == here or not order[i] then return end
		busy = true
		body:SetAttribute("Moving", true)
		local from, to = order[here].i, order[i].i
		local length = R.pathLength(path, math.min(from, to), math.max(from, to))
		local speed = aboard() and G.Ride.speed or G.Ride.empty
		guard(true)
		task.wait(G.Ride.wait)
		floor.Anchored = false
		if floor:CanSetNetworkOwnership() then floor:SetNetworkOwner(nil) end
		local t, whole = 0, R.rideTime(length, speed, G.Ride.ramp)
		local first, last = path[from], path[to]
		while t < whole do
			t += RunService.Heartbeat:Wait()
			local s = R.rideAt(t, length, speed, G.Ride.ramp)
			local x, y, z = R.along(path, from, to, s)
			pos.Position = rec.origin * Vector3.new(x, y, z)
		end
		local goal = rec.origin * Vector3.new(last[1], last[2], last[3])
		local late = 0
		while late < 4 and (hold.WorldPosition - goal).Magnitude > 0.08 do late += RunService.Heartbeat:Wait() end
		floor.AssemblyLinearVelocity, floor.AssemblyAngularVelocity = Vector3.zero, Vector3.zero -- a parked floor that keeps its speed carries people off like a belt
		floor.Anchored = true
		floor.AssemblyLinearVelocity = Vector3.zero
		body:PivotTo(CFrame.new(goal) * base.Rotation * CFrame.new(0, fy - 0.42, 0))
		if counter then -- the other bucket has gone the other way; machines near it drew it moving
			local c = rec.data.poses[way.counter][1]
			counter:PivotTo(rec.origin * CFrame.new(c[2], c[3] + (first[2] - last[2]) * (i > here and 1 or 0), c[4]))
		end
		guard(false)
		here, busy = i, false
		body:SetAttribute("Moving", false)
		local door = runs[r.stops[order[i].name].opens]
		if door and not door.open and aboard() then move(door, true) end -- barred from the far side; whoever may ride there is let out
	end
	body:SetAttribute("Moving", false)

	local function ride(step: number)
		return function(player: Player)
			if busy or not allowed(player, floor.Position) then return end
			if r.far and not r.farOnly and order[here].name ~= r.far and not (flags(player) or {})[key(rec.site, id)] then
				S.notify(player, "It is tied down below. Somebody has to free it from there.")
				return
			end
			local i = here + step
			while order[i] and not open(player, i) do i += step end
			if not order[i] then
				S.notify(player, step > 0 and "It goes no farther from here." or "This is the top.")
				return
			end
			local f = flags(player)
			if r.far and order[here].name == r.far and f and not f[key(rec.site, id)] then
				f[key(rec.site, id)] = true
				S.notify(player, "From now on it carries you from every side.")
			end
			go(i)
		end
	end
	for _, q in ipairs({ { "On", 1, 1.2 }, { "Back", -1, -1.2 } }) do
		local a = Instance.new("ProximityPrompt")
		local hook = Instance.new("Attachment")
		hook.Position = Vector3.new(q[3] :: number, 3.4, 0)
		hook.Parent = floor
		a.ActionText, a.ObjectText = q[1] == "On" and (path[#path][2] < path[1][2] and "Down" or "On") or (path[#path][2] < path[1][2] and "Up" or "Back"), r.thing
		a.KeyboardKeyCode = q[1] == "On" and Enum.KeyCode.E or Enum.KeyCode.R
		a.GamepadKeyCode = q[1] == "On" and Enum.KeyCode.ButtonX or Enum.KeyCode.ButtonY
		a.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
		a.UIOffset = Vector2.new(0, q[1] == "On" and 0 or 76)
		a.MaxActivationDistance, a.RequiresLineOfSight = 5, false
		a.Parent = hook
		a.Triggered:Connect(ride(q[2] :: number))
	end
	for i, stop in ipairs(order) do
		local info = r.stops[stop.name]
		local w = path[stop.i]
		local a, at = button(rec, info.at or { w[1], w[2] + 3, w[3] }, "Call it", r.thing, 0)
		-- a pump or a door often stands beside it: with one key for both, the camera chose which of them offered itself
		a.KeyboardKeyCode, a.GamepadKeyCode, a.Exclusivity, a.UIOffset = Enum.KeyCode.G, Enum.KeyCode.ButtonY, Enum.ProximityPromptExclusivity.AlwaysShow, Vector2.new(0, -110)
		a.Triggered:Connect(function(player)
			if busy or here == i or not allowed(player, at) then return end
			if r.far and not r.farOnly and stop.name ~= r.far and not (flags(player) or {})[key(rec.site, id)] then
				S.notify(player, "The other end is tied down below.")
				return
			end
			go(i)
		end)
	end
end

---------------------------------------------------------------------------
-- The stone that answers (Amethyst Cave)
---------------------------------------------------------------------------
local function addNotes(rec: any, n: any, runs: { [string]: Running })
	local places = rec.data.marks.notes
	local home = Instance.new("Configuration")
	home.Name = "Notes"
	home.Parent = rec.model
	local held: { number } = {}
	local tunes: { [Player]: { order: { number }, at: number } } = {}
	local rng = Random.new()
	Players.PlayerRemoving:Connect(function(p) tunes[p] = nil end)

	local function struck(player: Player, i: number)
		local good = true
		if i <= n.cross then
			held[i] = os.clock() + n.hold
			home:SetAttribute("Held" .. i, workspace:GetServerTimeNow() + n.hold)
		elseif i == n.tune[1] - 1 then
			local run = runs.bridge
			if run and not run.open and not run.busy then move(run, true) end
		else
			local t = tunes[player]
			local k = i - n.tune[1] + 1
			local run = runs.heart
			if not t and run and not run.open then S.notify(player, "The heart is closed. Listen to it first, then strike its seven crystals in that order.") end
			if t and run and not run.open then
				good = t.order[t.at] == k
				t.at = good and t.at + 1 or 1
				if t.at > #t.order then
					tunes[player] = nil
					move(run, true)
					give(player, run)
				elseif not good then
					event:FireClient(player, "Tune", t.order)
				end
			end
		end
		event:FireAllClients("Note", rec.site, i, good)
	end
	-- the heart's seven stand so close that the key may be offered for a neighbour: it strikes the one the player stands at
	local function meant(player: Player, i: number): number
		local root = rootOf(player)
		if i < n.tune[1] or not root then return i end
		local q = rec.origin:PointToObjectSpace(root.Position)
		local best, far = i, math.huge
		for k = n.tune[1], n.tune[2] do
			local d = (Vector3.new(places[k][1], q.Y, places[k][3]) - q).Magnitude
			if d < far then best, far = k, d end
		end
		return best
	end
	for i, p in ipairs(places) do
		local a, at = button(rec, { p[1], p[2] + 0.6, p[3] }, "Strike it", "Crystal", 0)
		a.MaxActivationDistance = 8
		a.Triggered:Connect(function(player) if allowed(player, at) then struck(player, meant(player, i)) end end)
	end
	-- the heart hums its tune to whoever comes up to it and has none yet
	local heart = rec.data.marks.heart
	local a, at = button(rec, { heart[1] - 6, heart[2] + 2.4, heart[3] }, "Listen", "The closed heart", 0.6)
	-- the seven crystals stand between it and the player: with one key for both, only the crystals ever offered themselves
	a.KeyboardKeyCode, a.GamepadKeyCode, a.Exclusivity = Enum.KeyCode.G, Enum.KeyCode.ButtonY, Enum.ProximityPromptExclusivity.AlwaysShow
	a.UIOffset = Vector2.new(0, -110)
	local function hum(player: Player)
		if runs.heart and runs.heart.open then return end
		local t = tunes[player]
		if not t then
			t = { order = R.tune(n.tune[2] - n.tune[1] + 1, function(x, y) return rng:NextInteger(x, y) end), at = 1 }
			tunes[player] = t
		end
		t.at = 1
		event:FireClient(player, "Tune", t.order)
	end
	a.Triggered:Connect(function(player) if allowed(player, at) then hum(player) end end)

	-- the seven tops: one that was not asked first sinks under whoever stands on it
	local tops: { { parts: { BasePart }, rest: { CFrame }, at: Vector3, r: number, busy: boolean } } = {}
	for i = 1, n.cross do
		local name = ("Step%02d"):format(i)
		local b = rec.data.steps[name]
		local parts, rest = {}, {}
		for _, p in ipairs(rec.model:GetDescendants()) do
			if p:IsA("BasePart") and p.Name:sub(1, 6) == name then
				if b and n.wide then
					local off = rec.origin:PointToObjectSpace(p.Position) - Vector3.new(b[1], b[2], b[3])
					p.Size *= Vector3.new(n.wide, 1, n.wide)
					p.CFrame += rec.origin:VectorToWorldSpace(Vector3.new(off.X, 0, off.Z) * (n.wide - 1))
				end
				table.insert(parts, p)
				table.insert(rest, p.CFrame)
			end
		end
		if b then table.insert(tops, { parts = parts, rest = rest, at = Vector3.new(b[1], b[2] + b[5] / 2, b[3]), r = math.min(b[4], b[6]) / 2 * (n.wide or 1) + 0.6, busy = false }) end
	end
	local function sink(i: number)
		local top = tops[i]
		top.busy = true
		home:SetAttribute("Sink" .. i, workspace:GetServerTimeNow())
		task.wait(n.down)
		for k, p in ipairs(top.parts) do p.CFrame = top.rest[k] * CFrame.new(0, -n.sink, 0) end
		task.wait(n.back)
		for k, p in ipairs(top.parts) do p.CFrame = top.rest[k] end
		top.busy = false
	end
	local told: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	local function tell(player: Player) -- why it sinks, now and then
		if os.clock() - (told[player] or -math.huge) < 20 then return end
		told[player] = os.clock()
		S.notify(player, "It sinks: this pillar was not asked. Strike the small crystal beside it first, then it carries you.")
	end
	task.spawn(function()
		while rec.model.Parent do
			task.wait(0.25)
			for _, player in ipairs(Players:GetPlayers()) do
				local root = player:GetAttribute("InCave") == rec.site and rootOf(player)
				if root then
					local q = rec.origin:PointToObjectSpace(root.Position)
					if not tunes[player] and runs.heart and not runs.heart.open and (q - Vector3.new(heart[1], heart[2] + 2, heart[3])).Magnitude < n.near then
						hum(player)
						S.notify(player, "The heart hums. Strike its seven crystals in the order they light up.")
					end
					for i, top in ipairs(tops) do
						local dx, dz = q.X - top.at.X, q.Z - top.at.Z
						if not top.busy and (held[i] or 0) < os.clock() and dx * dx + dz * dz < top.r * top.r and q.Y > top.at.Y and q.Y < top.at.Y + 4.2 then
							task.spawn(sink, i)
							tell(player)
						end
					end
				end
			end
		end
	end)
end

---------------------------------------------------------------------------
-- F2 menu: list, go, work, forget (the caller, AdminServer, has checked that the player is an admin)
local function admin(player: Player?, op: string, args: any): any
	if op == "list" then
		local list = {}
		for id in pairs(P.records) do
			local w = {}
			for _, q in ipairs(G.Mines[id].works or {}) do table.insert(w, { id = q.id, name = (q.thing or q.id):lower() }) end
			table.insert(list, { id = id, name = (id:gsub("(%l)(%u)", "%1 %2")), works = w })
		end
		for id in pairs(P.joins) do
			local w = {}
			for _, q in ipairs(G.Joins[id].works or {}) do table.insert(w, { id = q.id, name = (q.thing or q.id):lower() }) end
			table.insert(list, { id = id, name = (id:gsub("(%l)(%u)", "%1 %2")), works = w })
		end
		table.sort(list, function(a, b) return a.id < b.id end)
		return { ok = true, list = list }
	end
	local join = type(args.site) == "string" and P.joins[args.site]
	if join and op == "go" and player and player.Character and rootOf(player) then -- "Go" is its mine's end, "Deep" the other one
		local q = args.deep and join.path[#join.path - 1] or join.path[2]
		if args.deep and not join.to then player.Character:SetAttribute("Below", "Way") end
		player.Character:PivotTo(join.copies[args.deep and "B" or "A"] * CFrame.new(q[1], q[2] + 4, q[3]))
		return { ok = true, msg = "There." }
	end
	local rec = type(args.site) == "string" and P.records[args.site]
	if not rec and not join then return { ok = false, msg = "No such mine." } end
	if op == "work" then
		if not (works[args.site] and works[args.site][args.id]) then return { ok = false, msg = "No such thing in this mine." } end
		M.force(args.site, args.id, args.open == true)
		return { ok = true, msg = args.open and "It opens." or "It closes." }
	end
	if not player then return { ok = false, msg = "No player." } end
	if op == "go" then
		if not (player.Character and rootOf(player)) then return { ok = false, msg = "You have no character." } end
		local q = args.deep and rec.data.way[#rec.data.way] or (G.Inside[args.site] or rec.data.mouth)
		player.Character:PivotTo(rec.origin * CFrame.new(q[1], q[2] + 4, q[3]))
		return { ok = true, msg = "There." }
	elseif op == "forget" then
		local f = flags(player)
		for k in pairs(f or {}) do
			if type(k) == "string" and k:sub(1, #args.site + 6) == "mine_" .. args.site .. "_" then f[k] = nil end
		end
		return { ok = true, msg = "Your shortcuts and gifts in this mine are forgotten." }
	end
	return { ok = false, msg = "Unknown request." }
end

function M.start(service: any)
	S = service
	event = Instance.new("RemoteEvent")
	event.Name = "MineEvent"
	event.Parent = folder
	Players.PlayerRemoving:Connect(function(p) lastUse[p] = nil end)
	for id, rec in pairs(P.records) do
		local cfg = G.Mines[id]
		local ok, err = pcall(function()
			local home = Instance.new("Folder")
			home.Name = "Works"
			home.Parent = rec.model
			local runs: { [string]: Running } = {}
			works[id] = runs
			for _, w in ipairs(cfg.works or {}) do runs[w.id] = addWork(rec, w, home) end
			for name, r in pairs(cfg.rides or {}) do addRide(rec, name, r, runs) end
			if cfg.notes then addNotes(rec, cfg.notes, runs) end
		end)
		if not ok then warn("[Mines] " .. id .. ": " .. tostring(err)) end
	end
	local joins = SSS:FindFirstChild("MineJoins")
	if joins and next(P.records) then
		for _, line in ipairs((require(joins) :: any).build()) do print("[Mines] " .. line) end
		for id, join in pairs(P.joins) do -- what people move on the ways stands twice and moves as one
			local ok, err = pcall(function()
				works[id] = {}
				for _, w in ipairs(G.Joins[id].works or {}) do
					local pair = {}
					for side, rec in pairs(join.recs) do
						local home = rec.model:FindFirstChild("Works") or Instance.new("Folder")
						home.Name = "Works"
						pair[side] = addWork(rec, w, home)
						home.Parent = rec.model
					end
					pair.A.twin, pair.B.twin = pair.B, pair.A
					works[id][w.id] = pair.A
				end
			end)
			if not ok then warn("[Mines] " .. id .. ": " .. tostring(err)) end
		end
	end
	P.watch()
	local rescue = SSS:FindFirstChild("FallRescue")
	if rescue then (require(rescue) :: any).start() end
	if next(P.records) then
		local hook = Instance.new("BindableFunction")
		hook.Name = "MineAdmin"
		hook.OnInvoke = admin
		hook.Parent = game:GetService("ServerStorage")
	end
end

function M.state(site: string, id: string): boolean?
	local run = works[site] and works[site][id]
	return run and run.open
end

function M.force(site: string, id: string, open: boolean)
	local run = works[site] and works[site][id]
	if run and run.open ~= open then move(run, open) end
end

return M
]====] },
	{ "ServerScriptService", "ModuleScript", "FallRescue", [====[
--!strict
-- Purpose: brings back a player who falls out of the world. The world ends at -9,000 for the ways to the sea, so nothing else catches them.
-- Older than the game: the playtest file has roblox/safety/FallRescue.lua (PR 77), which also knows pits, hollows and wedged players.
-- Dependencies: MineConfig (Fall). Asks nothing of the client.
-- Public: start(); hopeless(root) -> true when somebody falls fast with nothing under them; count (rescues so far)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local G = require(ReplicatedStorage:WaitForChild("Mines"):WaitForChild("MineConfig")) :: any
local F = G.Fall

local R = { count = 0 }
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

function R.hopeless(root: BasePart, char: Model): boolean
	params.FilterDescendantsInstances = { char }
	return workspace:Raycast(root.Position, Vector3.new(0, -F.Look, 0), params) == nil
end

-- the last two places a player stood on: the newest may be the very edge they slipped off
type Stand = { now: CFrame, before: CFrame }

function R.start()
	local stood: { [Player]: Stand } = {}
	Players.PlayerRemoving:Connect(function(p) stood[p] = nil end)
	task.spawn(function()
		while true do
			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local root = char and char.PrimaryPart
				local human = char and char:FindFirstChildOfClass("Humanoid")
				if char and root and human and human.Health > 0 then
					local at = stood[player]
					if human.FloorMaterial ~= Enum.Material.Air then
						if not at then
							stood[player] = { now = root.CFrame, before = root.CFrame }
						elseif (at.now.Position - root.Position).Magnitude > 6 then
							stood[player] = { now = root.CFrame, before = at.now }
						end
					elseif at and root.AssemblyLinearVelocity.Y < -F.Speed and at.now.Y - root.Position.Y > F.Drop and R.hopeless(root, char) then
						root.AssemblyLinearVelocity = Vector3.zero
						local _, turn = at.before:ToOrientation()
						char:PivotTo(CFrame.new(at.before.Position + Vector3.new(0, F.Lift, 0)) * CFrame.Angles(0, turn, 0))
						R.count += 1
						warn(("[FallRescue] %s fell out of the world near %d, %d, %d"):format(player.Name, at.now.X, at.now.Y, at.now.Z))
					end
				else
					stood[player] = nil -- a new character starts from its own spawn
				end
			end
			task.wait(F.Tick)
		end
	end)
end

return R
]====] },
	{ "StarterPlayerScripts", "LocalScript", "MineView", [====[
--!strict
-- Purpose: what a player sees of the mines: the light and mist of each one, lamps, day falling in, everything that moves, eyes that learn the dark.
-- Dependencies: ReplicatedStorage.Mines (MineConfig, MineRules, Data, MineEvent); attributes NearMine and InCave set by MinePlace; Quality (0 to 3).
-- Public: none. It sleeps while no mine is near, and gives the sky back when the player leaves.

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local folder = ReplicatedStorage:WaitForChild("Mines")
local G = require(folder:WaitForChild("MineConfig")) :: any
local R = require(folder:WaitForChild("MineRules"))
local player = Players.LocalPlayer

local function rgb(c: { number }): Color3 return Color3.fromRGB(c[1], c[2], c[3]) end
local function quality(): number
	local q = player:GetAttribute("Quality")
	return type(q) == "number" and math.clamp(q, 0, 3) or 2
end
local function rootPart(): BasePart?
	return player.Character and player.Character.PrimaryPart
end

type Moving = { origin: CFrame, pieces: { any }, parts: { any }, started: number, open: boolean, total: number, grow: number? }
type View = {
	site: string, data: any, cfg: any, model: Model, origin: CFrame, bin: { any }, home: Folder,
	lamps: { Vector3 }, power: { number }, tint: { [number]: { colour: Color3, when: string? } }, pool: { PointLight }, moving: { [any]: Moving },
	quiet: any?, spin: { any },
	join: { path: any, length: number, from: { number }, mine: string, goal: any, sea: boolean }?, -- a way to the sea below or to another mine: its light turns into that of the other end
}
local view: View? = nil

---------------------------------------------------------------------------
-- Light. While inside, the sky system is asked to keep its hands off (SkyOverride), as the older caves do
---------------------------------------------------------------------------
local saved: any = nil
-- a mine's own numbers, and the common ones for the rest
local own: { [string]: any } = {}
local function lightOf(site: string): any
	local found = own[site]
	if not found then
		found = setmetatable(table.clone(G.Light.Sites[site] or {}), { __index = G.Light })
		own[site] = found
	end
	return found
end
local toSea = 0 -- on a way: 0 at its mine, 1 at the other end, the sea or another mine
local depth, eyes = 0, 0 -- how deep in (0 to 1); how far the eyes have learned the dark (0 to 1)

local function air(): Atmosphere? return Lighting:FindFirstChildOfClass("Atmosphere") end

-- the sea's own light: its table if it is in the game
local function seaLook(): any
	local own = ReplicatedStorage:FindFirstChild("Below")
	local ok, B = pcall(function() return own and own:IsA("ModuleScript") and (require(own) :: any).Look end)
	local l = G.Join.Look
	local look = { ambient = rgb(l.ambient), exposure = l.exposure, shine = l.shine, density = l.density, haze = l.haze, mist = rgb(l.mist), far = rgb(l.far) }
	if ok and B then -- what the sea does not name keeps our own value: one missing name stopped all light in the mines
		for key, name in pairs({ ambient = "Ambient", exposure = "Exposure", shine = "Shine", density = "Density", haze = "Haze", mist = "Mist", far = "Far" }) do
			if B[name] ~= nil then look[key] = B[name] end
		end
	end
	look.outdoor = look.ambient
	return look
end
-- a mine's light in the same words, as it is deep inside
local function litBy(mist: { number }, f: number): Color3
	return Color3.fromRGB(math.min(255, mist[1] * f), math.min(255, mist[2] * f), math.min(255, mist[3] * f))
end
local SHINE = 0.15
local function mineLook(site: string, mist: { number }): any
	local l = lightOf(site)
	return { ambient = litBy(mist, l.Ambient), outdoor = litBy(mist, l.Outdoor), exposure = l.Exposure, shine = SHINE, density = l.Density, haze = l.Haze, mist = litBy(mist, l.Air), far = litBy(mist, l.Air) }
end

local grade: ColorCorrectionEffect? = nil
-- the sea's surface lies at height 0 under the whole land; a hall below it would fill with it. It is only made
-- unseen here: taken out of the world, the sea's own script puts it back every step, and that costs 170 ms
local sea: RBXScriptConnection? = nil
local function veil(d: Instance, on: boolean)
	if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = on and 1 or 0 end
end
local function below(k: number)
	if k > 0 and not grade then
		local g = Instance.new("ColorCorrectionEffect")
		g.Name = "MineGrade"
		g.Parent = Lighting
		grade = g
	elseif k <= 0 and grade then
		grade:Destroy()
		grade = nil
	end
	if grade then grade.Saturation, grade.Contrast, grade.Brightness = G.Light.Grade.saturation * k, G.Light.Grade.contrast * k, G.Light.Grade.brightness * k end
	local own = workspace:FindFirstChild("ClientSea")
	if k > 0.5 and own and not sea then
		for _, d in ipairs(own:GetDescendants()) do veil(d, true) end
		sea = own.DescendantAdded:Connect(function(d) veil(d, true) end)
		own:SetAttribute("Unseen", true) -- SeaRender lets its waves rest meanwhile
	elseif k <= 0.5 and sea then
		sea:Disconnect()
		sea = nil
		if own then own:SetAttribute("Unseen", nil) end
		for _, d in ipairs(own and own:GetDescendants() or {}) do veil(d, false) end
	end
end

local function light(v: View?)
	if not v or depth <= 0.001 then
		if saved and player:GetAttribute("UnderSea") then -- came out at the sea: the day is given back when they are above again, the water at once
			below(0)
			Lighting.Brightness = 0.01 -- BelowClient takes any light but its own for a stranger's and writes the sea's again
			return
		end
		if saved then
			local s, a = saved, air()
			saved = nil
			below(0)
			Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness = s.ambient, s.outdoor, s.brightness
			Lighting.ExposureCompensation, Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = s.exposure, s.diffuse, s.specular
			SoundService.AmbientReverb = s.reverb
			if a and s.air then a.Density, a.Haze, a.Color, a.Decay, a.Glare = s.air[1], s.air[2], s.air[3], s.air[4], s.air[5] end
			Lighting:SetAttribute("SkyOverride", nil)
		end
		return
	end
	local a = air()
	if not saved then
		saved = {
			ambient = Lighting.Ambient, outdoor = Lighting.OutdoorAmbient, brightness = Lighting.Brightness, exposure = Lighting.ExposureCompensation,
			diffuse = Lighting.EnvironmentDiffuseScale, specular = Lighting.EnvironmentSpecularScale, reverb = SoundService.AmbientReverb,
			air = a and { a.Density, a.Haze, a.Color, a.Decay, a.Glare } or nil,
		}
		Lighting:SetAttribute("SkyOverride", true)
	end
	local s, L, k = saved, lightOf(v.join and v.join.mine or v.site), depth
	local mist = v.data.look.mist
	local w = v.join and toSea or 0
	local goal = v.join and v.join.goal
	local function lit(f: number, key: string): Color3
		local c = litBy(mist, f)
		return w > 0 and c:Lerp(goal[key], w) or c
	end
	local function mix(own: number, key: string): number return w > 0 and own + (goal[key] - own) * w or own end
	local quiet = v.quiet and eyes * v.cfg.quiet.exposure or 0
	below(k)
	Lighting.Ambient = s.ambient:Lerp(lit(L.Ambient, "ambient"), k)
	Lighting.OutdoorAmbient = s.outdoor:Lerp(lit(L.Outdoor, "outdoor"), k)
	Lighting.Brightness = s.brightness + (L.Brightness - s.brightness) * k
	Lighting.ExposureCompensation = s.exposure + (mix(L.Exposure, "exposure") + quiet - s.exposure) * k
	Lighting.EnvironmentDiffuseScale = s.diffuse * (1 - k)
	Lighting.EnvironmentSpecularScale = s.specular + (mix(SHINE, "shine") - s.specular) * k
	SoundService.AmbientReverb = k > 0.5 and Enum.ReverbType.Cave or s.reverb
	if a and s.air then
		a.Density = s.air[1] + (mix(L.Density, "density") - s.air[1]) * k
		a.Haze = s.air[2] + (mix(L.Haze, "haze") - s.air[2]) * k
		a.Color, a.Decay, a.Glare = s.air[3]:Lerp(lit(L.Air, "mist"), k), s.air[4]:Lerp(lit(L.Air, "far"), k), s.air[5] * (1 - k)
	end
end

-- how far inside: studs from the mouth, measured only while the player is under the rock
local function depthOf(v: View): number
	local root = rootPart()
	if not root or player:GetAttribute("InCave") ~= v.site then return 0 end
	if v.join then return 1 end
	local q = v.origin:PointToObjectSpace(root.Position)
	if not R.inside(v.data.air, q.X, q.Y, q.Z) then
		for _, join in pairs(G.Joins) do -- the first studs of a way down still belong to its mine
			local other = join.to
			local to = join.mine == v.site and join.at or other and other.mine == v.site and other.at
			if to and (q - Vector3.new(to[1], to[2], to[3])).Magnitude < G.Join.Keep + 10 then return 1 end
		end
		return 0
	end
	local m = G.Door[v.site] or v.data.mouth
	local u = math.clamp((q - Vector3.new(m[1], m[2], m[3])).Magnitude / G.Light.Blend, 0, 1)
	return u * u * (3 - 2 * u)
end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
local function cframe(p: { number }): CFrame
	return CFrame.new(p[2], p[3], p[4], p[5], p[6], p[7], p[8], p[9], p[10], p[11], p[12], p[13])
end

local function drawWork(v: View, m: Moving, now: number): boolean
	local t = math.min(now - m.started, m.total)
	local at = m.open and t or m.total - t
	for k, piece in ipairs(m.pieces) do
		if m.grow then -- a root that grows link by link
			local u = math.clamp((at - (k - 1) * m.grow) / 1.1, 0, 1)
			for _, p in ipairs(piece.parts) do
				p.part.Transparency = u <= 0.02 and 1 or 0
				p.part.Size = p.size * math.max(0.05, u)
			end
		else
			local a, b, u = R.frameAt(piece.poses, at)
			piece.model:PivotTo(m.origin * cframe(piece.poses[a]):Lerp(cframe(piece.poses[b]), u))
		end
	end
	return t < m.total
end

local function watchWork(v: View, node: Instance)
	local cfg
	for _, w in ipairs(v.cfg.works or {}) do if w.id == node.Name then cfg = w end end
	local model = node.Parent and node.Parent.Parent -- the mine, or one of the two copies of a way
	if not (cfg and model and model:IsA("Model")) then return end
	local function started()
		local names = {}
		for _, n in ipairs(cfg.pieces) do
			if n:sub(1, 1) == "@" then for _, q in ipairs(v.data.groups[n:sub(2)] or {}) do table.insert(names, q) end else table.insert(names, n) end
		end
		local pieces, total = {}, 0.6
		local box = model:FindFirstChild("Pieces")
		for _, n in ipairs(names) do
			local piece, poses = box and box:FindFirstChild(n), v.data.poses[n]
			if piece and piece:IsA("Model") and poses then
				total = math.max(total, poses[#poses][1])
				local parts = {}
				if cfg.grow then
					for _, p in ipairs(piece:GetDescendants()) do
						if p:IsA("BasePart") then
							if not p:GetAttribute("Full") then p:SetAttribute("Full", p.Size) end
							table.insert(parts, { part = p, size = p:GetAttribute("Full") })
						end
					end
				end
				table.insert(pieces, { model = piece, poses = poses, parts = parts })
			end
		end
		if cfg.vanish or #pieces == 0 then pieces = {} end
		if cfg.grow then total = cfg.grow * #pieces + 1.2 end
		v.moving[node] = { origin = model:GetAttribute("Origin") or v.origin, pieces = pieces, parts = {}, started = node:GetAttribute("At") or workspace:GetServerTimeNow(), open = node:GetAttribute("Open") == true, total = total, grow = cfg.grow }
	end
	table.insert(v.bin, node:GetAttributeChangedSignal("At"):Connect(function() task.defer(started) end)) -- after Open has come too
end

-- wheels, crane and the second bucket follow the ride itself, so they can never be out of step
local function watchRide(v: View, body: Model)
	local id = body:GetAttribute("Ride")
	local cfg, way = v.cfg.rides and v.cfg.rides[id], v.data.rides[id]
	local box = v.model:FindFirstChild("Pieces")
	if not (cfg and way and box) then return end
	local function piece(name: string?): (Model?, CFrame?)
		local m = name and box:FindFirstChild(name)
		return m and m:IsA("Model") and m or nil, name and v.data.poses[name] and v.origin * cframe(v.data.poses[name][1]) or nil
	end
	local wheel, wheelAt = piece(cfg.wheel)
	local arm, armAt = piece(cfg.arm)
	local other, otherAt = piece(way.counter)
	-- the floor arrives here in small jolts: whoever stands on it keeps their place on it, and may walk about slowly
	local stand: Vector3?, at = nil, os.clock()
	local function carry(floor: BasePart)
		local root = rootPart()
		local human = root and (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
		local now = os.clock()
		local dt = math.min(now - at, 0.1)
		at = now
		if not (root and human) or human.Health <= 0 then stand = nil return end
		local high, x, z = human.HipHeight + root.Size.Y / 2 + floor.Size.Y / 2, cfg.floor[1] / 2, cfg.floor[2] / 2
		if not stand then
			local q = floor.CFrame:PointToObjectSpace(root.Position)
			if math.abs(q.X) > x + 0.3 or math.abs(q.Z) > z + 0.3 or math.abs(q.Y - high) > 2.5 then return end
			stand = q
		end
		local walk = floor.CFrame:VectorToObjectSpace(human.MoveDirection) * human.WalkSpeed * 0.5 * dt
		local s = stand :: Vector3
		s = Vector3.new(math.clamp(s.X + walk.X, 1.2 - x, x - 1.2), high, math.clamp(s.Z + walk.Z, 1.2 - z, z - 1.2))
		stand = s
		root.CFrame = root.CFrame.Rotation + floor.CFrame * s
		root.AssemblyLinearVelocity = floor.AssemblyLinearVelocity
	end
	table.insert(v.spin, function()
		local floor = body.PrimaryPart
		if not floor or not body:GetAttribute("Moving") then
			stand = nil
			return
		end
		carry(floor)
		local q = v.origin:PointToObjectSpace(floor.Position)
		local down = way.path[1][2] - q.Y
		if wheel and wheelAt then wheel:PivotTo(wheelAt * (way.counter and CFrame.Angles(-down / 19, 0, 0) or CFrame.Angles(0, 0, down / 5))) end
		if arm and armAt then arm:PivotTo(v.origin * CFrame.Angles(0, math.atan2(-q.Z, q.X), 0)) end
		if other and otherAt then other:PivotTo(otherAt + Vector3.new(0, down, 0)) end
	end)
end

local function sound(id: string, at: Vector3, speed: number, volume: number)
	local p = Instance.new("Attachment")
	p.WorldPosition = at
	p.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId, s.PlaybackSpeed, s.Volume, s.RollOffMaxDistance = id, speed, volume, 220
	s.Parent = p
	s:Play()
	task.delay(6, function() p:Destroy() end)
end

local function ring(v: View, at: Vector3, colour: Color3, range: number, power: number, seconds: number)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = true, false, false, false, 1, Vector3.one
	p.Position = at
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Shadows = colour, range, false
	l.Parent = p
	p.Parent = v.home
	task.spawn(function()
		local t = 0
		while t < seconds and p.Parent do
			t += RunService.Heartbeat:Wait()
			l.Brightness = power * (1 - t / seconds) ^ 2
		end
		p:Destroy()
	end)
end

local function note(v: View, i: number, good: boolean)
	local n, p = v.cfg.notes, v.data.marks.notes[i]
	if not (n and p) then return end
	local at = v.origin * Vector3.new(p[1], p[2] + 1, p[3])
	local k = i >= n.tune[1] and i - n.tune[1] + 1 or math.min(i, #n.pitch)
	sound("rbxasset://sounds/electronicpingshort.wav", at, n.pitch[k] * (good and 1 or 0.94), good and 0.8 or 0.5)
	ring(v, at, good and Color3.fromRGB(190, 140, 255) or Color3.fromRGB(120, 90, 130), good and 40 or 14, good and 3 or 1, good and 1.8 or 0.5)
	if good and i <= n.cross then -- the top that answers lights up for as long as it carries
		local top = v.data.steps[("Step%02d"):format(i)]
		if top then ring(v, v.origin * Vector3.new(top[1], top[2] + top[5] / 2 + 2, top[3]), Color3.fromRGB(170, 120, 255), 24, 2.6, n.hold) end
	end
end

local function sinkTops(v: View, home: Instance)
	local n = v.cfg.notes
	for i = 1, n.cross do
		local rest: { [BasePart]: CFrame } = {}
		table.insert(v.bin, home:GetAttributeChangedSignal("Sink" .. i):Connect(function()
			local name = ("Step%02d"):format(i)
			local parts = {}
			for _, p in ipairs(v.model:GetDescendants()) do
				if p:IsA("BasePart") and p.Name:sub(1, 6) == name then
					rest[p] = rest[p] or p.CFrame
					table.insert(parts, p)
				end
			end
			local t = 0
			while t < n.down and v.home.Parent do
				t += RunService.Heartbeat:Wait()
				local u = math.min(t / n.down, 1)
				for _, p in ipairs(parts) do p.CFrame = rest[p] * CFrame.new(0, -n.sink * u * u, 0) end
			end
		end))
	end
end

---------------------------------------------------------------------------
-- The Quiet: put the lamp out and the hall appears
---------------------------------------------------------------------------
local lampOut = false
local hand: PointLight? = nil

local function handLamp(on: boolean)
	local root = rootPart()
	if on and root then
		if not hand or hand.Parent ~= root then
			local l = Instance.new("PointLight")
			l.Name, l.Color, l.Range, l.Brightness, l.Shadows = "MineHandLamp", rgb(G.Light.Hand.colour), G.Light.Hand.range, 0, false
			l.Parent = root
			hand = l
		end
		local h = hand :: PointLight
		h.Brightness += ((lampOut and 0 or G.Light.Hand.power * depth * (1 - (view and view.join and view.join.sea and toSea or 0))) - h.Brightness) * 0.35 -- on the way down the sea's dark takes over
	elseif hand then
		hand:Destroy()
		hand = nil
	end
end

local bound = false
local function offerLamp(on: boolean)
	if on == bound then return end
	bound = on
	if on then
		ContextActionService:BindAction("MineLamp", function(_, state: Enum.UserInputState): Enum.ContextActionResult
			if state == Enum.UserInputState.Begin then lampOut = not lampOut end
			return Enum.ContextActionResult.Pass
		end, true, (Enum.KeyCode :: any)[G.LampKey], (Enum.KeyCode :: any)[G.LampPad])
		ContextActionService:SetTitle("MineLamp", "Lamp")
	else
		ContextActionService:UnbindAction("MineLamp")
		lampOut = false
	end
end

local function buildQuiet(v: View)
	local c = v.cfg.quiet
	local function glow(at: { number }, spec: any): PointLight
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = true, false, false, false, 1, Vector3.one
		p.Position = v.origin * Vector3.new(at[1], at[2], at[3])
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = rgb(spec.colour), spec.range, 0, false
		l.Parent = p
		p.Parent = v.home
		return l
	end
	local q: any = { caps = {}, eyes = {}, gills = {} }
	for i, at in ipairs(v.data.marks.caps) do
		if i <= ({ [0] = 3, [1] = 5, [2] = 8, [3] = 11 })[quality()] then table.insert(q.caps, glow({ at[1], at[2] - 6, at[3] }, c.cap)) end
	end
	q.seam = glow(c.seam.at, c.seam)
	for _, at in ipairs(c.eyes) do
		for s = -1, 1, 2 do
			local e = Instance.new("Part")
			e.Shape, e.Size, e.Material, e.Color = Enum.PartType.Ball, Vector3.one * 0.16, Enum.Material.Neon, Color3.fromRGB(196, 214, 150)
			e.Anchored, e.CanCollide, e.CanQuery, e.CanTouch, e.CastShadow, e.Transparency = true, false, false, false, false, 1
			e.Position = v.origin * Vector3.new(at[1] + s * 0.26, at[2], at[3])
			e.Parent = v.home
			table.insert(q.eyes, e)
		end
	end
	v.quiet = q
end

local function stepQuiet(v: View, dt: number)
	local q, c = v.quiet, v.cfg.quiet
	local root = rootPart()
	local here = root ~= nil and v.origin:PointToObjectSpace(root.Position).Y < c.below
	offerLamp(here)
	local goal = here and lampOut and 1 or 0
	eyes += math.clamp(goal - eyes, -dt * 1.5, dt / c.learn)
	for i, l in ipairs(q.caps) do -- first overhead, then farther and farther
		l.Brightness = c.cap.power * math.clamp(eyes * (1 + #q.caps * 0.12) - (i - 1) * 0.12, 0, 1)
	end
	q.seam.Brightness = c.seam.power * math.clamp(eyes * 2.2 - 1.2, 0, 1)
	local blink = os.clock() % 5.3 < 0.16
	for i, e in ipairs(q.eyes) do
		local p = math.ceil(i / 2)
		local on = math.clamp(eyes * 3 - 1.9 - p * 0.08, 0, 1)
		e.Transparency = (blink and p % 2 == 0) and 1 or 1 - on
	end
end

---------------------------------------------------------------------------
-- Waking and sleeping
---------------------------------------------------------------------------
-- keep: another mine or a way down begins at once, so the light must not jump back to the day in between
local function close(keep: boolean?)
	local v = view
	if not v then return end
	view = nil
	for _, c in ipairs(v.bin) do c:Disconnect() end
	v.home:Destroy()
	eyes = 0
	offerLamp(false)
	if keep then return end
	depth, toSea = 0, 0
	light(nil)
	handLamp(false)
end

-- the day falling in, as one sees it: a few soft beams from the hole to the ground, and dust drifting in them
local function shaftOf(v: View, a: Vector3, b: Vector3, shaft: any, colour: Color3, strength: number)
	local way = b - a
	local home = Instance.new("Part")
	home.Anchored, home.CanCollide, home.CanQuery, home.CanTouch, home.Transparency, home.Size = true, false, false, false, 1, Vector3.one
	home.CFrame = CFrame.lookAt(a, b, Vector3.xAxis)
	home.Parent = v.home
	local beams = ({ [0] = 1, [1] = 2, [2] = 3, [3] = 4 })[quality()]
	for i = 1, beams do
		local turn = i * 2.4
		local side = i == 1 and Vector3.zero or Vector3.new(math.cos(turn), math.sin(turn), 0) * shaft.width * 0.22
		local from, to = Instance.new("Attachment"), Instance.new("Attachment")
		from.Position, to.Position = side * 0.6, side * 1.3 + Vector3.new(0, 0, -way.Magnitude)
		from.Parent, to.Parent = home, home
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = from, to, true, 1
		local w = i == 1 and shaft.width or shaft.width * (0.22 + 0.1 * i)
		beam.Width0, beam.Width1 = w * 0.75, w * 1.25
		beam.Texture, beam.TextureMode, beam.TextureSpeed, beam.TextureLength = "rbxasset://textures/particles/smoke_main.dds", Enum.TextureMode.Stretch, 0, 1
		beam.LightEmission, beam.LightInfluence, beam.Color = 1, 0, ColorSequence.new(colour)
		local clear = 1 - shaft.haze * strength * (i == 1 and 0.7 or 0.5)
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, clear), NumberSequenceKeypoint.new(0.6, clear + (1 - clear) * 0.35), NumberSequenceKeypoint.new(1, 1) })
		beam.Parent = home
	end
	if quality() >= 1 then
		local box = Instance.new("Part")
		box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch, box.Transparency = true, false, false, false, 1
		box.Size, box.CFrame = Vector3.new(shaft.width * 0.7, shaft.width * 0.7, math.min(way.Magnitude, 60)), CFrame.lookAt(a + way * 0.5, b, Vector3.xAxis)
		box.Parent = v.home
		local dust = Instance.new("ParticleEmitter")
		dust.Texture, dust.Rate, dust.Lifetime, dust.Speed = "rbxasset://textures/particles/sparkles_main.dds", shaft.dust, NumberRange.new(6, 10), NumberRange.new(0.1, 0.5)
		dust.Size, dust.Color, dust.LightEmission = NumberSequence.new(0.09), ColorSequence.new(colour), 0.6
		dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(0.7, 0.45), NumberSequenceKeypoint.new(1, 1) })
		dust.Acceleration, dust.SpreadAngle = Vector3.new(0.03, -0.06, 0.02), Vector2.new(180, 180)
		dust.Parent = box
	end
end

local function day(v: View)
	for _, d in ipairs(v.data.day) do -- one lamp of daylight at each hole
		local a, b = v.origin * Vector3.new(d.at[1], d.at[2], d.at[3]), v.origin * Vector3.new(d.to[1], d.to[2], d.to[3])
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = true, false, false, false, 1, Vector3.one
		p.CFrame = CFrame.lookAt(a, b, Vector3.xAxis)
		local s = Instance.new("SpotLight")
		local shaft = lightOf(v.site).shaft
		s.Face, s.Angle, s.Range, s.Brightness = Enum.NormalId.Front, d.angle, 60, (shaft and shaft.power or 2.4) * d.e
		local c = d.colour or { 214, 226, 240 }
		s.Color, s.Shadows = Color3.fromRGB(c[1], c[2], c[3]), not d.soft and quality() >= 2
		s.Parent = p
		p.Parent = v.home
		if shaft then shaftOf(v, a, b, shaft, s.Color, d.e) end
	end
end

-- a loose chip that hangs in the way is cut out of the rock on this machine: the picture and what stops a player both
local mended: { [string]: MeshPart } = {}
local function mend(part: MeshPart, m: any, origin: CFrame)
	if part:GetAttribute("Mended") then return end
	part:SetAttribute("Mended", true)
	task.spawn(function()
		local ok, why = pcall(function()
			local new = mended[part.MeshId]
			if not new then
				local assets = game:GetService("AssetService")
				local em = (assets :: any):CreateEditableMeshAsync((part :: any).MeshContent)
				local at = part.CFrame:PointToObjectSpace(origin * Vector3.new(m.at[1], m.at[2], m.at[3]))
				at *= (part :: any).MeshSize / part.Size
				local away = part.CFrame:VectorToObjectSpace(Vector3.yAxis * m.up) * (part :: any).MeshSize / part.Size
				local chip: { [number]: Vector3 } = {}
				for _, f in ipairs(em:GetFaces()) do
					local sum = Vector3.zero
					local ids = em:GetFaceVertices(f)
					for _, id in ipairs(ids) do sum += em:GetPosition(id) end
					if (sum / #ids - at).Magnitude < m.r then
						for _, id in ipairs(ids) do chip[id] = em:GetPosition(id) end
					end
				end
				for id, p in pairs(chip) do em:SetPosition(id, at + away + (p - at) * 0.02) end -- faces can't be taken out of a running game's mesh: it goes, tiny, into the rock above
				new = (assets :: any):CreateMeshPartAsync((Content :: any).fromObject(em), { CollisionFidelity = part.CollisionFidelity, RenderFidelity = Enum.RenderFidelity.Precise })
				mended[part.MeshId] = new
			end
			(part :: any):ApplyMesh(new)
		end)
		if not ok then warn("[Mines] a loose chip stays in the way: " .. tostring(why)) end
	end)
end

-- the closed heart and the crystal bridge came with working numbers in their vertex colours (red and green): they get the
-- amethyst of the crystals around them, dark at the root, bright at the edges
local tinted: { [string]: MeshPart } = {}
local function tint(part: MeshPart, t: any)
	if part:GetAttribute("Tinted") then return end
	part:SetAttribute("Tinted", true)
	task.spawn(function()
		local ok, why = pcall(function()
			local new = tinted[part.MeshId]
			if not new then
				local assets = game:GetService("AssetService")
				local em = (assets :: any):CreateEditableMeshAsync((part :: any).MeshContent)
				local dark, bright = Color3.fromRGB(unpack(t.dark)), Color3.fromRGB(unpack(t.bright))
				for _, id in ipairs(em:GetColors()) do em:SetColor(id, dark:Lerp(bright, em:GetColor(id).R)) end
				new = (assets :: any):CreateMeshPartAsync((Content :: any).fromObject(em), { CollisionFidelity = part.CollisionFidelity, RenderFidelity = Enum.RenderFidelity.Precise })
				tinted[part.MeshId] = new
			end
			(part :: any):ApplyMesh(new)
		end)
		if not ok then warn("[Mines] a crystal keeps its wrong colour: " .. tostring(why)) end
	end)
end

-- the copy of a way in which the player stands
local function standsIn(site: string): Model?
	local all = workspace:FindFirstChild("Passages")
	local home, root = all and all:FindFirstChild(site), rootPart()
	local best: Model?, far = nil, math.huge
	for _, m in ipairs(home and root and home:GetChildren() or {}) do
		local at = m:IsA("Model") and m:GetAttribute("Origin")
		if at and root then
			local d = (at.Position - root.Position).Magnitude
			if d < far then best, far = m :: Model, d end
		end
	end
	return best
end

-- how far the light of the other end has come: 0 to 1
local function onTheWay(v: View): number
	local root, join = rootPart(), v.join
	if not (root and join) then return 0 end
	local q = v.origin:PointToObjectSpace(root.Position)
	local u = math.clamp((R.nearestOn(join.path, q.X, q.Y, q.Z) - G.Join.Keep) / (join.length - G.Join.Keep * 2), 0, 1)
	return u * u * (3 - 2 * u)
end

local function openJoin(site: string)
	local model, dataModule, join = standsIn(site), (folder :: any).Data:FindFirstChild(site), G.Joins[site]
	local from = join and (folder :: any).Data:FindFirstChild(join.mine)
	if not (model and dataModule and from) then return end
	local data = require(dataModule) :: any
	local other = join.to and (folder :: any).Data:FindFirstChild(join.to.mine)
	local own = Instance.new("Folder")
	own.Name = "MineView"
	own.Parent = workspace.CurrentCamera
	local v: View = {
		site = site, data = { air = data.air, look = (require(from) :: any).look, poses = data.poses, groups = data.groups }, cfg = { works = join.works }, model = model, origin = model:GetAttribute("Origin"), bin = {}, home = own,
		lamps = {}, power = {}, tint = {}, pool = {}, moving = {}, quiet = nil, spin = {},
		join = { path = data.path, length = R.pathLength(data.path, 1, #data.path), from = data.path[1], mine = join.mine, sea = other == nil,
			goal = other and mineLook(join.to.mine, (require(other) :: any).look.mist) or seaLook() },
	}
	view = v
	if not other then return end
	toSea = onTheWay(v) -- it may begin at either end
	local home = model.Parent :: Instance
	local function came(d: Instance)
		if view == v and d:IsA("Configuration") and d.Parent and d.Parent.Name == "Works" then watchWork(v, d) end
	end
	for _, d in ipairs(home:GetDescendants()) do came(d) end
	table.insert(v.bin, home.DescendantAdded:Connect(function(d) task.defer(came, d) end))
end

local function open(site: string)
	if G.Joins[site] then return openJoin(site) end
	local home = workspace:FindFirstChild("Mines")
	local model = home and home:FindFirstChild(site)
	local cfg, dataModule = G.Mines[site], (folder :: any).Data:FindFirstChild(site)
	if not (model and model:IsA("Model") and cfg and dataModule) then return end
	local data = require(dataModule) :: any
	local own = Instance.new("Folder")
	own.Name = "MineView"
	own.Parent = workspace.CurrentCamera
	local v: View = {
		site = site, data = data, cfg = cfg, model = model, origin = model:GetAttribute("Origin"), bin = {}, home = own,
		lamps = {}, power = {}, tint = {}, pool = {}, moving = {}, quiet = nil, spin = {},
	}
	view = v
	for _, l in ipairs(data.lamps) do
		local at = v.origin * Vector3.new(l[1], l[2], l[3])
		table.insert(v.lamps, at)
		table.insert(v.power, l[4])
		v.tint[#v.lamps] = l[5] and { colour = rgb(l[5]), when = l[6] } or nil
		if l[5] then continue end -- light that comes out of the stone itself has no lamp
		local g = Instance.new("Part") -- the amber glass
		g.Shape, g.Size, g.Material, g.Color = Enum.PartType.Cylinder, Vector3.new(1.1, 0.74, 0.74), Enum.Material.Neon, rgb(G.Light.Lamp.glass)
		g.Anchored, g.CanCollide, g.CanQuery, g.CanTouch, g.CastShadow = true, false, false, false, false
		g.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
		g.Parent = own
	end
	for i = 1, math.min(#v.lamps, G.Light.Pool[quality()]) do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = true, false, false, false, 1, Vector3.one
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Shadows, l.Brightness = rgb(G.Light.Lamp.colour), G.Light.Lamp.range, false, 0
		l.Parent = p
		p.Parent = own
		v.pool[i] = l
	end
	day(v)
	if cfg.quiet then buildQuiet(v) end
	-- anything may stream in later
	local function came(d: Instance)
		if d:IsA("Configuration") and d.Parent and d.Parent.Name == "Works" then watchWork(v, d)
		elseif d:IsA("Configuration") and d.Name == "Notes" and cfg.notes then sinkTops(v, d)
		elseif d:IsA("Model") and d:GetAttribute("Ride") then watchRide(v, d)
		elseif d:IsA("MeshPart") then
			local wrong = G.Tints[site]
			if wrong and d:IsA("MeshPart") and d.Name:match(wrong.match) and d.Name ~= wrong.skip then tint(d, wrong) end
			for _, m in ipairs(G.Mends[site] or {}) do if d.Name == m.part then mend(d, m, v.origin) end end
		end
	end
	for _, d in ipairs(model:GetDescendants()) do came(d) end
	table.insert(v.bin, model.DescendantAdded:Connect(function(d) task.defer(came, d) end))
	table.insert(v.bin, model.AncestryChanged:Connect(function() if not model:IsDescendantOf(workspace) then close() end end))
end

-- which lamps burn: the nearest ones, chosen again twice a second; the rest are only glass
local function chooseLamps(v: View)
	local root = rootPart()
	if not root then return end
	local list = {}
	for i, at in ipairs(v.lamps) do
		local d = (at - root.Position).Magnitude
		if d < G.Light.Sight then table.insert(list, { d, i }) end
	end
	table.sort(list, function(a, b) return a[1] < b[1] end)
	local want: { [number]: boolean } = {}
	for k = 1, math.min(#list, #v.pool) do want[list[k][2]] = true end
	local free = {}
	for _, l in ipairs(v.pool) do -- a lamp that still counts keeps its light, so nothing blinks while walking
		local has = l.Enabled and l:GetAttribute("Seed")
		if has and want[has] then want[has] = nil else table.insert(free, l) end
	end
	for _, l in ipairs(free) do
		local i = next(want)
		l.Enabled = i ~= nil
		if i then
			want[i] = nil
			local part = l.Parent :: BasePart
			part.Position = v.lamps[i]
			l.Color = v.tint[i] and v.tint[i].colour or rgb(v.data.look.lamp or G.Light.Lamp.colour)
			l.Brightness = 0 -- and a new one comes up softly
			l:SetAttribute("Power", v.power[i])
			l:SetAttribute("Seed", i)
		end
	end
end

local function frame(v: View)
	local now = workspace:GetServerTimeNow()
	for node, m in pairs(v.moving) do
		if not drawWork(v, m, now) then v.moving[node] = nil end
	end
	for _, fn in ipairs(v.spin) do fn() end
end

local running = false
local function run()
	if running then return end
	running = true
	local render = RunService.PreSimulation:Connect(function() if view then frame(view) end end)
	local last, slow = os.clock(), 0
	while true do
		local site = player:GetAttribute("NearMine")
		if view and view.site ~= site then close(site ~= nil and (G.Joins[site] ~= nil or view.join ~= nil)) end
		if not site then break end
		if not view then open(site) end
		local v = view
		local now = os.clock()
		local dt = now - last
		last = now
		if v then
			depth += (depthOf(v) - depth) * math.min(1, dt * 3)
			local root, goal = rootPart(), 0
			if v.join and root then
				local here = standsIn(v.site) -- the Passage service may have moved us to the other copy: the same place on the way
				if here then v.model, v.origin = here, here:GetAttribute("Origin") end
				goal = onTheWay(v)
			end
			toSea += (goal - toSea) * math.min(1, dt * 3)
			if depth < 0.002 then depth = 0 end
			if v.quiet then stepQuiet(v, dt) end
			light(v)
			handLamp(depth > 0.05)
			slow += dt
			if slow > 0.5 then
				slow = 0
				chooseLamps(v)
			end
			local L, live = G.Light.Lamp, quality() >= 1
			for _, l in ipairs(v.pool) do
				local s = l:GetAttribute("Seed") or 0
				local tint = v.tint[s]
				local on = 1
				if tint and tint.when then -- burns only while that work is open: the heart, the bowl
					local home = v.model:FindFirstChild("Works")
					local node = home and home:FindFirstChild(tint.when)
					on = node and node:GetAttribute("Open") and 1 or 0
				end
				local wave = not live and 0 or tint and 0.1 * (0.5 + 0.5 * math.sin(now * 0.8 + s)) or L.flicker * (0.5 + 0.5 * math.sin(now * 7.1 + s * 2.3) * math.sin(now * 3.7 + s))
				l.Brightness += (L.power * (tint and lightOf(v.site).Crystal or 1) * (l:GetAttribute("Power") or 1) * on * (1 - wave) - l.Brightness) * math.min(1, dt * 5)
			end
		end
		task.wait(v and 0.05 or 0.5)
	end
	render:Disconnect()
	running = false
end

player:GetAttributeChangedSignal("UnderSea"):Connect(function() -- up again by another way
	if not view and not player:GetAttribute("UnderSea") then light(nil) end
end)
player:GetAttributeChangedSignal("NearMine"):Connect(function() task.spawn(run) end)
task.spawn(run)

local humming = 0 -- a new tune ends the one before
local event = folder:WaitForChild("MineEvent") :: RemoteEvent
event.OnClientEvent:Connect(function(what: string, a: any, b: any, c: any)
	local v = view
	if not v then return end
	if what == "Note" and a == v.site then
		note(v, b, c)
	elseif what == "Tune" and v.cfg.notes then -- the heart hums: its seven crystals light one after another
		humming += 1
		local mine = humming
		for _, k in ipairs(a) do
			if view ~= v or humming ~= mine then return end
			note(v, v.cfg.notes.tune[1] + k - 1, true)
			task.wait(0.85)
		end
	end
end)
]====] },
}
local PATCHES = {
	{ "CraftWorld", [====[
-- the mine head on the surface: a timbered adit in a rocky outcrop; coal at the mouth
]====], [====[
-- [ElysiumMines] a refined mine takes the place of the old cave as soon as its model is in ServerStorage.MineModels.
-- With a mouth given by the map it stands under it and is walked into; without one it lies in the deep grid behind the old entrance.
W.activeShare = C.Caves.ActiveShare
local function refined()
	local m = game:GetService("ServerScriptService"):FindFirstChild("MinePlace")
	return m and ReplicatedStorage:FindFirstChild("Mines") and require(m) or nil
end
function W.buildRefined(site, entranceCF, rng)
	local MP = refined()
	if not (MP and MP.has(site.id)) then return nil end
	local rec = MP.build(site, W, entranceCF and caveOrigin() or nil, rng)
	if not rec then return nil end
	local way, special = rec.data.way, require(ReplicatedStorage.Mines.MineConfig).Inside[site.id]
	local from = special or { way[1][1], way[1][2] + 3.2, way[1][3] }
	local look = special and { 0, from[2], 0 } or { way[2][1], from[2], way[2][3] }
	local inside = rec.origin * CFrame.lookAt(Vector3.new(from[1], from[2], from[3]), Vector3.new(look[1], look[2], look[3]))
	if entranceCF then
		local lever = part({ Name = "WayOut", Size = Vector3.new(1, 1, 1), CFrame = inside * CFrame.new(0, 0, 4), Transparency = 1, CanCollide = false, CanQuery = false, Parent = rec.model })
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = "Go back out"
		pr.ObjectText = site.name
		pr.MaxActivationDistance = 9
		pr.RequiresLineOfSight = false
		pr.Parent = lever
		lever:SetAttribute("CaveExit", site.id)
	end
	W.caves[site.id] = { entrance = entranceCF or inside, inside = inside, zones = {}, name = site.name, origin = rec.origin.Position, cavs = {},
		minLevel = (C.Caves.Types[site.cave] or {}).minLevel }
	return rec
end
-- [ElysiumMines] end

-- the mine head on the surface: a timbered adit in a rocky outcrop; coal at the mouth
]====] },
	{ "CraftWorld", [====[
				local pos
				if site.live and site.anchor then
]====], [====[
				local MP = refined() -- [ElysiumMines]
				if MP and MP.has(site.id) and MP.placed(site.id, W) then
					W.buildRefined(site, nil, rng)
					table.insert(report, "mine " .. site.id .. " stands under its mouth")
					return
				end
				local pos
				if site.live and site.anchor then
]====] },
	{ "CraftWorld", [====[
					W.buildCave(site, entryCF)
]====], [====[
					if not W.buildRefined(site, entryCF, rng) then W.buildCave(site, entryCF) end -- [ElysiumMines]
]====] },
	{ "CraftServer", [====[
ReplicatedStorage:SetAttribute("CraftReady", true)
]====], [====[
-- [ElysiumMines] lifts, gates, bridges and water of the refined mines
if ReplicatedStorage:FindFirstChild("Mines") and SSS:FindFirstChild("MineWorks") then
	local ok, err = pcall(function() require(SSS.MineWorks).start(S) end)
	if not ok then warn("[Mines] " .. tostring(err)) end
end
ReplicatedStorage:SetAttribute("CraftReady", true)
]====] },
	{ "CraftClient", [====[
player:GetAttributeChangedSignal("InCave"):Connect(function()
	applyCave(player:GetAttribute("InCave") ~= nil)
end)
applyCave(player:GetAttribute("InCave") ~= nil)
]====], [====[
-- [ElysiumMines] a refined mine brings its own light (MineView)
local function oldCave()
	local id = player:GetAttribute("InCave")
	if type(id) ~= "string" then return id ~= nil end
	local refined, ways = workspace:FindFirstChild("Mines"), workspace:FindFirstChild("Passages")
	return not (refined and refined:FindFirstChild(id) or ways and ways:FindFirstChild(id))
end
player:GetAttributeChangedSignal("InCave"):Connect(function()
	if not saved and player:GetAttribute("InCave") == "Below" and player:GetAttribute("UnderSea") then return end -- on foot through a mine: the sea has its light already
	applyCave(oldCave())
end)
applyCave(oldCave())
]====] },
	{ "AdminServer", [====[
local lastCall = {}
local function invoke(player, action, a, b)
]====], [====[
-- [ElysiumMines] go into a refined mine, work its lifts, gates and water without level or pickaxe
handlers.Mines = function(player, op, args)
	local hook = ServerStorage:FindFirstChild("MineAdmin")
	if not hook then return { ok = false, msg = "No refined mine stands in this world yet." } end
	return hook:Invoke(player, op, type(args) == "table" and args or {})
end

local lastCall = {}
local function invoke(player, action, a, b)
]====] },
	{ "AdminServer", [====[
		lore = loreCatalog(),
]====], [====[
		lore = loreCatalog(),
		mines = ServerStorage:FindFirstChild("MineAdmin") and ServerStorage.MineAdmin:Invoke(nil, "list", {}).list or nil, -- [ElysiumMines]
]====] },
	{ "AdminClient", [====[
	end -- [ElysiumLore] end
]====], [====[
	end -- [ElysiumLore] end
	-- [ElysiumMines] every refined mine with everything that moves in it
	if cat.mines and #cat.mines > 0 then
		local ml = scroller(addTab("Mines", 10), { Size = UDim2.fromScale(1, 1) })
		local o = 0
		for _, m in ipairs(cat.mines) do
			o += 1
			row(ml, m.name, nil, "GO TO ITS MOUTH, OR TO ITS LAST PLACE", {
				{ text = "Go", width = 64, variant = "primary", onClick = function() call("Mines", "go", { site = m.id }) end },
				{ text = "Deep", width = 70, onClick = function() call("Mines", "go", { site = m.id, deep = true }) end },
				{ text = "Forget", width = 74, onClick = function() call("Mines", "forget", { site = m.id }) end },
			}, o)
			for _, w in ipairs(m.works) do
				o += 1
				row(ml, m.name .. ": " .. w.name, nil, "OPEN OR CLOSE IT, WITHOUT LEVEL OR PICKAXE", {
					{ text = "Open", width = 70, onClick = function() call("Mines", "work", { site = m.id, id = w.id, open = true }) end },
					{ text = "Close", width = 74, onClick = function() call("Mines", "work", { site = m.id, id = w.id, open = false }) end },
				}, o)
			end
		end
	end -- [ElysiumMines] end
]====] },
}
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer"):FindFirstChildOfClass("StarterPlayerScripts")
local PLACES = { ReplicatedStorage = RS, ServerScriptService = SSS, StarterPlayerScripts = SPS }

local function script(name)
	for _, at in ipairs({ SSS, RS, SPS, game:GetService("StarterGui") }) do
		local s = at and at:FindFirstChild(name, true)
		if s and s:IsA("LuaSourceContainer") then return s end
	end
	return nil
end
local changed = {}
for _, p in ipairs(PATCHES) do
	local s = script(p[1])
	if not s then
		warn("[mines] " .. p[1] .. " not found, nothing changed")
		return
	end
	local text = changed[s] or s.Source
	local from, to = p[2], p[3]
	if UNDO then from, to = to, from end
	local done = #to > #from and text:find(to, 1, true) or (#to < #from and not text:find(from, 1, true))
	if not done then
		local a, b = text:find(from, 1, true)
		if not a or text:find(from, b + 1, true) then
			warn("[mines] " .. p[1] .. " is written differently in this file, nothing changed: " .. from:sub(1, 60))
			return
		end
		text = text:sub(1, a - 1) .. to .. text:sub(b + 1)
	end
	changed[s] = text
end
for s, text in pairs(changed) do
	if s.Source ~= text then s.Source = text end
end
local home = RS:FindFirstChild("Mines")
if UNDO then
	if home then home:Destroy() end
	for _, f in ipairs(FILES) do
		local s = PLACES[f[1]] and f[1] ~= "ReplicatedStorage" and PLACES[f[1]]:FindFirstChild(f[3])
		if s then s:Destroy() end
	end
	print("[mines] taken out again")
	return
end
if not home then
	home = Instance.new("Folder")
	home.Name = "Mines"
	home.Parent = RS
end
for _, f in ipairs(FILES) do
	local at = f[1] == "ReplicatedStorage" and home or PLACES[f[1]]
	local s = at:FindFirstChild(f[3])
	if s and s.ClassName ~= f[2] then
		s:Destroy()
		s = nil
	end
	if not s then
		s = Instance.new(f[2])
		s.Name = f[3]
		s.Parent = at
	end
	s.Source = f[4]
end
print("[mines] code is in: " .. #FILES .. " scripts, " .. #PATCHES .. " places changed in older ones")

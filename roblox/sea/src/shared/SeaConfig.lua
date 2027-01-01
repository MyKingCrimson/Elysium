--!strict
-- Purpose: every number of the sea: regions, waves, tide, shore, harbours, beaches (data only, no logic).
-- Dependencies: none (plain numbers, so server, client and the offline tools read the same table).
-- Public: the table below. Colours are in ElysiumTheme.Sea, not here. Lengths in studs, times in seconds.
-- Directions are degrees the wave TRAVELS towards: 0 = east (+X), 90 = south (+Z), 180 = west, 270 = north.

export type Wave = { L: number, A: number, dir: number, Q: number }
export type Region = {
	id: string, name: string, range: number, breaker: number, great: number, drift: { number },
	seeds: { { number } }, waves: { Wave },
}

local Config = {}

Config.Gravity = 22 -- studs/s^2 for the wave speed; a 560 stud swell runs 44 studs/s
Config.Wrap = 14400 -- every wave repeats exactly after this many seconds, so huge server times lose no precision

-- Order matters: other systems may store the index.
Config.Regions = {
	{
		id = "orchard", name = "The Orchard's Sea", range = 27, breaker = 1, great = 1, drift = { 0.4, 1.6 },
		seeds = { { -14800, 1800 }, { -14200, -1200 }, { -12600, 4300 } },
		waves = { -- long rolling hills that all go home to the Orchard
			{ L = 560, A = 20, dir = 8, Q = 0.75 }, { L = 390, A = 8.5, dir = 31, Q = 0.7 },
			{ L = 205, A = 3.2, dir = -17, Q = 0.7 }, { L = 96, A = 1, dir = 48, Q = 0.6 },
		},
	},
	{
		id = "storm", name = "The Western Waters", range = 32, breaker = 1.35, great = 1.25, drift = { 1.8, 2.6 },
		seeds = { { -18200, -4900 }, { -21500, -6500 }, { -24500, 3000 }, { -19500, 9500 } },
		waves = { -- Hadad's: three swells that cross each other and pile up in peaks
			{ L = 620, A = 27, dir = 22, Q = 0.8 }, { L = 470, A = 18, dir = 104, Q = 0.8 },
			{ L = 290, A = 9.5, dir = -41, Q = 0.8 }, { L = 128, A = 2.6, dir = 66, Q = 0.7 },
		},
	},
	{
		id = "north", name = "The Beleth Sea", range = 18, breaker = 0.85, great = 0.6, drift = { 2.2, -0.6 },
		seeds = { { -12000, -17500 }, { 0, -18000 }, { 12000, -17000 } },
		waves = { -- short, steep and hard, one behind the other
			{ L = 270, A = 13.5, dir = 78, Q = 0.95 }, { L = 176, A = 6.5, dir = 96, Q = 0.95 },
			{ L = 92, A = 2.1, dir = 58, Q = 0.9 },
		},
	},
	{
		id = "reefs", name = "The Eastern Reefs", range = 24, breaker = 0.7, great = 0.45, drift = { -0.8, 1.2 },
		seeds = { { 19500, -6500 }, { 22000, 1000 }, { 20000, 7000 } },
		waves = { -- broken by a hundred reefs: low, quick, glittering
			{ L = 260, A = 4.6, dir = 186, Q = 0.55 }, { L = 131, A = 2.5, dir = 214, Q = 0.65 },
			{ L = 70, A = 1.3, dir = 152, Q = 0.7 },
		},
	},
	{
		id = "south", name = "The Southern Deep", range = 14, breaker = 1.2, great = 1.45, drift = { -1.2, 0 },
		seeds = { { -9000, 17500 }, { 4000, 17500 }, { 15500, 15500 } },
		waves = { -- glass mountains: enormous, slow and almost silent
			{ L = 1120, A = 48, dir = 262, Q = 0.5 }, { L = 720, A = 17, dir = 291, Q = 0.5 },
			{ L = 240, A = 1.6, dir = 240, Q = 0.4 },
		},
	},
	{
		id = "cradle", name = "The Cradle", range = 16, breaker = 0.4, great = 0.3, drift = { 0.3, 0.7 },
		seeds = {}, waves = { -- the sheltered, sunlit band before Siren's End
			{ L = 190, A = 2.0, dir = 196, Q = 0.5 }, { L = 88, A = 0.9, dir = 222, Q = 0.5 },
			{ L = 41, A = 0.4, dir = 170, Q = 0.5 },
		},
	},
	{
		id = "bay", name = "The Fishing Bay", range = 3, breaker = 0.14, great = 0, drift = { 0.1, 0.1 },
		seeds = {}, waves = { -- closed in by land
			{ L = 74, A = 0.6, dir = 35, Q = 0.4 }, { L = 33, A = 0.3, dir = 71, Q = 0.4 },
		},
	},
	{
		id = "sunless", name = "The Sunless Sea", range = 0, breaker = 0, great = 0, drift = { 0, 1.2 },
		seeds = {}, waves = { -- no tide, no shore waves: a low swell that only ever runs south
			{ L = 260, A = 1.5, dir = 90, Q = 0.5 }, { L = 118, A = 0.7, dir = 90, Q = 0.5 },
			{ L = 52, A = 0.3, dir = 90, Q = 0.5 },
		},
	},
	-- the two seas under the ground (Config.Below): nearly a mirror, and all of it goes south
	{
		id = "under", name = "The Sea Below", range = 0, breaker = 0, great = 0, drift = { 0, 2 },
		seeds = {}, waves = {
			{ L = 170, A = 0.6, dir = 90, Q = 0.4 }, { L = 74, A = 0.4, dir = 96, Q = 0.4 }, { L = 37, A = 0.24, dir = 83, Q = 0.4 },
		},
	},
	{
		id = "core", name = "The Core's Ring", range = 0, breaker = 0, great = 0, drift = { 0, 2 },
		seeds = {}, waves = {
			{ L = 210, A = 0.5, dir = 90, Q = 0.4 }, { L = 88, A = 0.25, dir = 84, Q = 0.4 }, { L = 41, A = 0.1, dir = 97, Q = 0.4 },
		},
	},
} :: { Region }

Config.Sunless = { x = 9560, z = 960, inner = 4700, outer = 5500, rim = 6900, eastFrom = 12000 }
Config.SunlessOurs = true -- read by the ships: the Sunless Sea is this water and no longer the engine's
-- The great whirlpool opens only once the map's island north of it is gone. Until then nobody finds its numbers (Config.Whirls.upper is nil).
Config.WhirlOpen = false

-- The waters under the ground, highest first. Top = a height below this is no longer the upper sea's; base = their still water, bottom = where the next one begins.
-- isles = { x, z, radius of the shallow water round them }. Bed and Deep = depth there and in the open, Slope = studs from the one to the other, Shore = how far from a shore the isles' own water counts.
-- Air = the painted light down there, as names in ElysiumTheme.Sea.Below.
Config.Below = {
	Top = -1500,
	Near = { Bed = 40, Deep = 200, Slope = 500, Shore = 160 },
	Waters = {
		{ id = "under", base = -3000, bottom = -4100, isles = {
			{ -8450, 1850, 1200 }, { 9770, 3412, 1200 }, { 5100, 2600, 1200 }, { -1710, -6150, 800 }, { -5710, -2530, 800 }, { 1130, -2526, 800 },
			{ 5930, -1020, 800 }, { -7360, -5130, 800 }, { -5990, 4040, 800 }, { -13900, 3770, 800 }, { 3600, -3000, 800 }, { 7800, -2900, 800 },
			{ 12900, -600, 800 }, { -2200, -900, 800 }, { 10500, -5500, 800 }, { -9820, -5000, 800 }, { -3900, 1200, 800 }, { -12400, -2400, 800 },
		} },
		{ id = "core", base = -6400, bottom = -math.huge, isles = { { 9770, 2260, 3200 } } },
	},
}

-- Harbour basins the shore grid (200 studs) is too coarse for: open water inside the box.
Config.Inlets = {
	{ name = "Siren's End", x0 = 4396, x1 = 4928, z0 = -3792, z1 = -3104 },
}

-- The great whirlpool, as SeaWhirl reads it. Studs, seconds, studs/s; a white-oak under full sail makes 46.
-- Sailing tried these numbers with the ships' own code: change them only together with that thread.
Config.GreatWhirl = {
	x = 9770, z = 2260, reach = 2400, fade = 500, brim = 190, -- inside the brim a ship goes over
	depth = 520, bowl = 2000, power = 3.8, wall = 60, wallWide = 110, throat = 640, -- the wall ships circle on (it leans 15 degrees at 900 studs, 28 at 600, 42 at 350), its last edge, and the fall inside it
	arms = 2, wind = 3, period = 72, armHigh = 15, armPull = 0.5, armFrom = 425, armTo = 2125, -- white water pulls half as hard again, the dark roads half as hard
	front = 0.75, foamLife = 9, tailMost = 2.1, -- how wide the foam lies on an arm, seconds until it is torn to nothing, and how far round it can trail
	ridge = { 8, 12, 18 }, ridgeHigh = 11, -- the long ridges along the arms (crests round, crests inward, period) and their height
	with = { 9, 22, 6.5 }, cross = 2.2, -- the low swell across them
	surge = 15, surgeEvery = 22, surgeRun = 70, beat = 14, -- the heavy surge: height, every, studs/s inward; how far the brim breathes
	stream = 26000, streamMost = 95, pull = 34, pullMost = 1.1, -- faster the lower she goes: 29 at 900 studs, 52 at 500, 87 at 300
}
Config.Whirls = { upper = if Config.WhirlOpen then Config.GreatWhirl else nil } -- by water
Config.Bay = { x0 = -300, x1 = 4600, z0 = -5700, z1 = -2500, bendX = 900, bend = 0.25, fade = 120 } -- its south shore climbs north-east from bendX
Config.RegionCell = 800 -- region weights are worked out once per corner of this grid
Config.RegionBlend = 2300 -- how softly neighbouring seas run into each other
Config.RegionHalf = 64800 -- the sea is known this far from the middle of the world

-- The painted strokes on a whirlpool: lengths and widths at the middle and at the rim.
Config.Strokes = {
	count = 1400, joints = 8, from = 200, to = 2100, life = 16, long = { 50, 420 }, wide = { 7, 34 }, lift = 0.6, liftFar = 0.004,
	torn = 0.3, -- this share lies along the borders of the dark roads and tears them
	road = 0.12, calm = 0.02, most = 1, -- road: this share of the strokes runs thin and long over the dark water too
	 near = { 50, 170 }, tone = { 0.95, 1.4 }, -- near: strokes this close to the eye fade away; tone: the water itself in the dark roads and on the arms
}

-- Tide. High water is TODAY'S shoreline (level 0): nothing that is dry now ever floods. The sea only draws away.
-- Hours count from high water (noon and midnight by WorldTime); low water sits on dawn and dusk.
Config.Tide = {
	HighEnds = 1.5, EbbEnds = 4.5, LowEnds = 7.5, FloodEnds = 10.5,
	Spring = { 0.78, 0.62, 0.86, 1 }, -- by the night's moon: crescent, half, gibbous, full
	DaySeconds = 2700, NightSeconds = 1800, -- must match WorldTime.CFG; SeaClock copies them at start
	WarnSeconds = 45, -- the harbour bells ring this long before the water turns
}

-- Swell loses its strength towards the land; a second family of waves runs straight at the shore and dies there.
Config.Shore = {
	FadeFrom = 60, FadeBase = 420, FadePerL = 3, -- full height at FadeFrom + FadeBase + FadePerL * L studs out
	BedShare = 0.4, -- a swell is never taller than this share of the depth under it
	Breaker = 4.2, BreakerEdge = 0.5, BreakerDepth = 8, BreakerPeriod = 9, -- period divides Wrap
	BreakerL = 170, BreakerFrom = 500, BreakerTo = 1500,
	CapFold = 0.3, -- a swell that folds more than this carries white water
	LandSink = 220, Sunk = -40, -- the drawn water ends this far under the land, and this low
}

-- The great wave: every Period one unnaturally big wave comes in, the water drawing back before it,
-- lays itself down before it reaches the green land, and pulls the shore bare again as it leaves.
Config.Great = {
	Period = 96, Travel = 60, From = 2400, Height = 150, Edge = 1.1, Full = 1200, Fade = 1.4, -- Fade: how much sooner than the depth asks it loses its height
	Front = 0.55, Back = 1.7, Width = 60, WidthFar = 500, -- steep front, long back; a hull climbs it at about 23 degrees
	DepthShare = 2.4, -- unnaturally tall for the water it stands in, yet it still sinks with the depth
	Draw = 8.5, DrawReach = 1000, Runup = 1.4, Stagger = 13,
}

-- Places where the tide is held back: river mouths, and harbours whose temple pays the prayer-toll. keep = share of the tide left.
Config.Holds = {
	{ name = "River of Wine", x = -9870, z = 210, r0 = 500, r1 = 1500, keep = 0 },
	{ name = "River by the Long Strand", x = -10500, z = -519, r0 = 120, r1 = 620, keep = 0 },
	{ name = "Bay stream", x = 993, z = -4973, r0 = 250, r1 = 700, keep = 0 },
	{ name = "Astorre meltwater", x = -9900, z = -3270, r0 = 300, r1 = 760, keep = 0 },
	{ name = "Ravine mouth", x = 2990, z = 665, r0 = 340, r1 = 800, keep = 0 },
	{ name = "Arrendell stream", x = 2500, z = 5580, r0 = 230, r1 = 700, keep = 0 },
	{ name = "Siren's End", x = 5060, z = -3400, r0 = 450, r1 = 1300, keep = 0.3 },
	{ name = "Hearthholm", x = -6700, z = 5250, r0 = 500, r1 = 1400, keep = 0.35 },
	{ name = "The Sunless Sea", x = 9560, z = 960, r0 = 5200, r1 = 6800, keep = 0 }, -- its water never moves, so no step where the two meet
}

-- Rivers that end higher than the sea: the sea rises to meet them inside their bed and carries their colour out. x, z = a place just before the river's last row of water,
-- ux, uz = the way upstream (length 1), High = studs the sea stands there, Up = studs it goes on rising per stud upstream (less than the river does, so that the river comes out of it),
-- Run = studs seaward until the sea lies at its own height, Side = studs to the side and Inland = studs upstream between which the rise ends, Spread = how much wider it is per stud seaward;
-- Meet = studs upstream where the two waters stand level and a low line of foam turns, half as wide as Seam.
-- The colour runs out as one tongue: From = where it leaves the river, Wide = half its width there, Long = how far it reaches, Bend = studs to the side at its end (the coast's stream takes it south).
Config.Mouths = {
	{ name = "River of Wine", x = -9712, z = 206, ux = 0.766, uz = 0.643, High = 4.6, Up = 0.006, Run = 420, Side = { 105, 205 }, Inland = { 200, 320 }, Spread = 0.8, Meet = 122, Seam = 55, From = 34, Wide = 98, Long = 340, Bend = -190 },
}

-- New tidal ground: where the bared bed runs far out. The seabed tool and the map thread build exactly these.
-- r = reach along the coast, w = studs of sand and reef at the lowest water.
Config.Beaches = {
	{ id = "long_strand", name = "The Long Strand", x = -10050, z = -1500, r = 1500, w = 1000 },
	{ id = "wine_sands", name = "The Wine Sands", x = -9300, z = 2800, r = 1100, w = 800 },
	{ id = "dalbry_flats", name = "The Dalbry Flats", x = -13350, z = -7600, r = 900, w = 620 },
	{ id = "beleth_skerries", name = "The Beleth Skerries", x = -2600, z = -13900, r = 1300, w = 620 },
	{ id = "merfolk_tables", name = "The Tables", x = 14500, z = -5300, r = 1100, w = 800 },
	{ id = "silent_shore", name = "The Silent Shore", x = 6800, z = 12200, r = 1400, w = 700 },
}

-- Deep water kept open through the new floor for ships: from the shore nearest to the place, straight out. y = its bottom.
Config.Channels = {
	{ name = "Dalbry", x = -13173, z = -6282, y = -43, width = 110 },
	{ name = "Ferry Isle", x = 15218, z = -4070, y = -37, width = 110 },
}

-- Weather makes the waves bigger or smaller (share of the region's own), by WeatherData's state names.
Config.Weather = { Clear = 0.85, Cloudy = 1, Overcast = 1.1, Rain = 1.2, Storm = 1.5, Fog = 0.7 }
Config.WeatherSeconds = 40 -- the sea never changes faster than this

-- A ship's wake: how long it lasts, full strength from this speed, how fast it widens, size of the holes it breaks up in, how hard they bite.
Config.Wake = { Seconds = 5, Full = 40, Open = 0.17, Hole = 22, Bite = 0.75 }
-- Where a wave that her hull threw up falls back: seconds it stays white, least fall that shows, share at which a fall has eased,
-- its middle out from the keel (beams) and forward (lengths), half length (lengths), half width (beams) from a small to a full fall.
Config.Churn = {
	Seconds = 5, Least = 0.08, Ease = 0.5, Out = 0.75, Ahead = -0.06, Long = 0.44, Wide = { 0.4, 1.15 }, Spread = 0.7,
	White = 0.92, Hole = 11, Most = 24,
}

-- Swimming in the open sea (it has no Terrain water of its own). Depths and heights in studs, speeds in studs/s.
Config.Swim = {
	Enter = 4.2, Leave = 3.4, -- depth at which feet lose the ground, and find it again
	Float = 1.1, -- the chest rides this far under the surface
	Speed = 13, Dive = 11, Pull = 6, Drag = 0.8, -- drag = share of the sea's own current that carries a swimmer
	Tint = 0.35, FogEnd = 160,
	-- horses: water over this share of the leg height lifts them; Sunk = how much of the body rides under
	Horse = { Enter = 0.95, Leave = 0.75, Sunk = 0.1, Pull = 5, Rise = 18, Sink = 12, HighWater = 1, Highest = 90 },
}

-- What the sea leaves behind. A place counts as bared ground this far out from the shore line and below this height.
Config.Bared = { From = -30, Below = 3 }
Config.Finds = {
	PerBeach = 7, Search = 60, -- finds per beach and low water; tries to find a dry spot for each
	Nearest = 0.35, Farthest = 0.95, -- how far out they lie, as a share of the beach's width
	Reach = 9, Hold = 1.4, -- prompt distance in studs, seconds to dig
	Wash = { Ships = 6, Chests = 1, Barrels = 3 }, -- what comes ashore of a ship the sea took
	Kinds = { -- w = weight, items = what the server gives: id, least, most
		{ id = "sea_chest", name = "Drowned chest", w = 14, items = { { "PathCoin", 8, 18 }, { "WhaleOil", 1, 2 } } },
		{ id = "barrel", name = "Ship's barrel", w = 24, items = { { "Ration", 1, 3 }, { "WhaleOil", 1, 1 } } },
		{ id = "coins", name = "Coins in the sand", w = 26, items = { { "PathCoin", 3, 8 } } },
		{ id = "coral", name = "Coral branch", w = 22, items = { { "SeaCoral", 1, 2 } } },
		{ id = "pearl", name = "Giant clam", w = 8, items = { { "SeaPearl", 1, 1 } } },
	},
}

-- The drawn sea, per quality level 0..3. n = cells across (its rings always reach 2048 studs: cell = 256 / n),
-- Rate = how often each ring is worked out per second (in between it glides), Foam = rings that carry lace.
Config.Look = {
	Reach = 2048, Rings = 5,
	PressFrom = 40, -- studs beyond half a hull's length within which her own press function is asked
	Cells = { [0] = 16, 24, 32, 40 },
	Rate = { [0] = { 8, 6, 4, 3, 2 }, { 10, 8, 6, 3, 2 }, { 10, 6, 4, 2, 1.5 }, { 10, 6, 4, 2, 1.5 } },
	Sectors = 16, -- directions round the eye: what lies behind it is worked out and moved less often
	Show = { 0, 0, 1 / 30, 1 / 30, 1 / 15 }, -- seconds between two movements of each ring's corners: far out nobody sees single frames
	Foam = { [0] = 1, 2, 3, 3 },
	Tile = 2048, Far = 15, -- flat pieces beyond the waves, side in studs (the engine's largest part) and how many from the world's middle each way
	FarLow = 3, FarStep = 1, -- they lie this much under the still water; the fixed ones another step under those that travel with the waves
	FarDeep = 32, -- how thick they are: their sides close the small steps between one stretch of tide and the next
	Looks = 12, -- corners near the eye whose ground is looked at again each frame: land that loads late or moves gets its foam
	FarTurn = 4, -- seconds in which every fixed piece has followed the tide once
	Pale = { 1, 16 }, Clear = { 14, 124 }, -- depths between which the water turns from pale to clear, and from clear to dark
	StrokeTone = 0.86, StrokeDepth = 1.8, -- mean brightness and strength of the painted brush strokes; the flat pieces carry none and are toned down as much
	Swell = 256, SwellTile = 2048, SwellDark = 0.2, -- the picture of long swell on the flat pieces: pixels, studs per repeat, how strong
	FoamFrom = 0.14, FoamGain = 1.7, -- thin foam is left out and the rest drawn whiter: clear shapes instead of a grey haze
	FoamClear = 0.02, -- the foam sheet's own transparency: the engine only fades corners above 0.01
	Texture = 512, StrokeTile = 118, CoarseFrom = 4, LaceTile = 46, -- picture size in pixels, studs per repeat; from ring CoarseFrom on the pictures double in size, so that they never turn into glitter
	Shine = 0.06, -- reflectance of the water, near and far
	DeckShare = 0.25, -- how high above her waterline a deck lies, as a share of the beam
	HideZ = 21500, -- the walkable city copies stand beyond this line: no sea is drawn there
}

-- What shows through the reefs' water: Bank and Head = studs across of pale sandbanks and dark coral heads.
Config.Reef = { Bank = 210, Head = 46, HeadFrom = 0.16, HeadSoft = 0.12, Patch = 170 }

-- Still pools on the bared beaches (SeaPoolData). Range = studs from the eye, Every = seconds in which each is looked at once, Over = the sea takes them back once it stands this much above them,
-- Match = studs by which the real ground may differ from the planned hollow, Under = studs below the brim, Thick, Shine and Clear = thickness, reflectance and transparency, Pale = how far their colour goes from the shelf's to the shallows'.
Config.Pools = { Range = 900, Every = 1.5, Over = 0.5, Match = 1.5, Under = 0.15, Thick = 0.3, Shine = 0.22, Clear = 0.3, Pale = 0.35 }

-- SeaFocus and SeaCoast: what is loaded round a ship, and the land's rough shape where the real one is gone. Studs and seconds.
Config.Coast = {
	Lead = 600, LeadWeak = 280, -- how far ahead of the ship the loaded world's middle runs at most; Weak: after the machine ran out of memory once
	Slow = 12, Seconds = 16, Least = 40, -- it runs this many seconds ahead of her speed above Slow; under Least it stays with her
	Swing = 150, Beat = 0.5, Leap = 400, -- studs a second it moves at most, seconds between two looks, a way in one look that is no sailing
	Loaded = 1280, Spare = 100, -- Workspace.StreamingTargetRadius; other players and leviathans within it stay this far inside
	From = 40, Under = -300, Dry = 3, Deep = 12, -- the rough shape shows this far off the shore and above this height; lowest ground drawn; how far a block goes into the ground
	Reach = { [0] = 1200, 1350, 1600, 1600 }, Overlap = 100, Slack = 60, -- drawn this far by quality level (the painted horizon stands at 1,600), and this much before the real land goes
	Look = 0.4, Fade = 0.7, Slice = 0.001, Again = 30, -- seconds: between two looks, to fade in, of building in a frame, until the next try when there was no room
}

-- SeaHeart: the bright hearts of jellyfish and the light at the foot of corals, one picture each. Count per quality level; Texture = pixels of the picture; Range and Fade = studs to where they are gone;
-- Core = size of the pale heart in the soft glow, Pale = how far it goes to white, Soft and Bright = strength of the two, Day = share left by day, Pulse and Beat = its breathing,
-- Lift = studs above the still water, Pull = how far it may move towards the eye at most, Beside = width of the soft edge at a ship's side.
Config.Heart = {
	Count = { 4, 8, 16, 24 }, Texture = 64, Range = 260, Fade = 60, Core = 0.5, Pale = 0.5, Soft = 0.42, Bright = 0.62, Day = 0.2, Pulse = 0.05, Beat = 1.05, Lift = 1.5, Pull = 0.35, Beside = 0.4,
}

-- The surface Sunless Sea is pitch black at every hour. From and Full = share of its region at the eye where that begins and is whole, Left = what stays of red, green and blue,
-- Neon = how black it must be to go back to the engine's light, and to leave it (SeaRender).
-- On = false until the sky over it is dark as well (the roof of ash comes with the burning oil): black water under a bright day would look broken.
Config.Dark = { On = false, From = 0.45, Full = 0.9, Left = { 0.03, 0.04, 0.055 }, Neon = { 0.85, 0.95 }, Pale = 0.88 }

-- Burning whale oil on the water (SeaRender.shine). Light = its colour, Pale = how far the water's own colour is washed out under it, Gain and Sheen = how much of it dark water throws back.
Config.Fire = { Light = { 1, 0.13, 0.035 }, Pale = 0.85, Gain = 1.5, Sheen = 0.02 }

-- A ship's lanterns on the black water (SeaRender.lanterns). Light = washed-out amber, Reach = studs, Near and Count = which are painted, Water and Foam = how much of it each throws back.
Config.Lantern = { Light = { 1, 0.56, 0.27 }, Reach = 60, Near = 260, Count = 8, Water = 0.2, Foam = 0.9 }

-- Looking into the water (SeaClear). The water's own colour comes first; what is below is only hinted at.
-- Rings = how many of the finest rings let the eye through, per quality level (each ring doubles the 128 studs of the first),
-- Most = how clear straight down, Open = share of it left over the open deep, Flat and Steep = cosines of the view between closed and open, Rim = where it starts to close towards the edge, Storm = share a storm takes away,
-- Drift = { studs across, studs a second, least share }: clearer and murkier patches that pass over what is below, so that it comes and goes,
-- Drop = how far below the water the middle of its part hangs (drawing order), Floor = height of the dark that lies behind everything (under the deepest dive), Tone = its brightness against the region's deep colour,
-- Reach = the depth at which colour and detail, then the bare dark shape, then a light's own body are gone; open = share left in the open sea, storm = share a storm takes from it; Shape = brightness of that shape against the deep; Dim = how much darker the water round a shining body is at night, Unlit = how much darker the water over a near floor is at night; Dusk = hours from noon between day and night.
-- Glow = strength of the reefs' own light at night, Cluster = { studs across one group of shining corals, light left between the groups }, Violet = share of the second colour, Breath = studs across and seconds of its slow pulse; Spots = most things painted from below, Slide = how far the line of sight is followed below the water at most, in shares of the way from the eye to the water,
-- Halo = share of a light's shine on the clear water above it at night (half of it by day) and Shine = how far it may close that water, Gloom = how strongly a dark body darkens the water above it, Veil = { share of the water's own light left over it, share of its own colour }, Feather = { studs its edge is soft, more of it per stud of depth }, Bend = how far the slope of a wave bends the sight of it, Through = how closed the water still is over such a body, FromBelow = how closed the surface is for a swimmer looking up.
Config.Clear = {
	Rings = { [0] = 1, 1, 2, 2 }, Most = 0.54, Open = 0.64, Flat = 0.1, Steep = 0.62, Rim = 0.3, Storm = 0.5, Drift = { 46, 5, 0.35 }, Drop = 400, Floor = -230, Tone = 0.75,
	Reach = { detail = { day = 62, night = 22, open = 0.4, storm = 0.5 }, shape = { day = 90, night = 50, open = 0.62, storm = 0.4 }, light = { day = 45, night = 72, open = 0.95, storm = 0.3 } },
	Shape = 0.3, Dim = 0.4, Unlit = 0.42, Dusk = { 5.4, 7 }, Glow = 0.4, Cluster = { 34, 0.12 }, Violet = 0.55, Breath = { 90, 6 }, Spots = 24, Slide = 1.5, Halo = 0.85, Shine = 0.86, Gloom = 1, Veil = { 0.34, 0.35 }, Feather = { 2, 0.1 }, Bend = 0.3, Through = 0.48, FromBelow = 0.55,
	Hull = { 12, 46 }, -- studs from a ship's sides: closed up to the first, as clear as anywhere from the second
}

-- Light painted into the water's colours (SeaLight). Sky = strength of the mirrored sky and SkyMost its limit, Rough = ripples too small for the grid, Wet = in the hardest rain: that roughness, and how much of the mirrored sky and of the sun's road is lost,
-- Through = light inside a thin crest, ThroughSun = more of it with the sun behind.
Config.Light = {
	Sky = 0.85, SkyMost = 0.24, Rough = 0.035, Wet = { 0.16, 0.35, 0.8 }, Through = 0.8, ThroughSun = 1,
	-- the broken path of light under the sun: Wide = half its width as an angle, Near = studs it is wide at the eye, Close = it fades out right in front of the eye, Across and Along = size of its pieces in cells of the grid,
	-- Soft = how soft their edges are, Most = how much light it adds (the strokes on top are SeaGlint's), Hollow = what is left of it where a wave turns away from the sun
	Path = { Wide = 0.15, Near = 7, Close = { 18, 90 }, Across = 5.5, Along = 2, Soft = 0.3, Drift = 0.35, Most = 0.2, Low = 0.7, Hollow = 0.3, Fade = { 1500, 2040 } },
	-- three clear steps of colour, as if laid down with a broad brush: deep, middle, crest. All in shares of the region's full wave height:
	-- Middle and Crest = where they begin, Soft = how far one runs into the next, Wander = how far the border strays;
	-- Glow = light in the crest, Ink = the dark line under it, only on waves this near (InkNear, InkFar)
	Steps = { Middle = -0.1, Crest = 0.52, Soft = 0.09, Wander = 0.13, Glow = 0.6, Ink = 0.34, InkNear = 260, InkFar = 620 },
	-- pale mist that lies in the troughs between far crests
	Mist = { From = 160, Full = 1100, Most = 0.55, High = 34 },
	Shelf = 0.2, -- clear shallow water glows this much brighter: the light comes back from the sand
	Clear = 0.92, -- how much of the mirrored sky and sun clear shallow water and the reefs leave out: there the floor's colour wins
	Height = 0.16, HeightFull = 26, -- troughs darker and crests lighter by this share, in full from this many studs
	Cloud = { Size = 1500, Dark = 0.18, Wind = { 9, 5 } }, -- drifting shadows: studs across, how dark, studs a second
	Streak = { Across = 13, Along = { 60, 190 }, Gap = 230, From = 9, Full = 34, Most = 0.55 }, -- foam lines down the wind, short and long ones with gaps, on seas between these heights
	Rain = { From = 350, Full = 1500, Most = 0.9, Inner = 0.866, Outer = 0.643 }, -- far waves disappear in the sky's veil of rain: distances, and the cosines of its half width
	FoamLift = 0.3, -- foam keeps this much of its white in a storm's dark, so that a captain can read the waves
	Grey = 1, -- how grey the sky on the water gets in a storm
}

-- How far out somebody is: 0 on the shelf, 1 in her open ocean.
Config.Deep = { From = 1600, To = 5200 }
-- Ships must stay north of this line: the walkable city copies stand at z 22500 and beyond.
-- Stones and wrecks that stand in the water: x, z, r. The sea draws white water round them; the map builds them there.
Config.Stones = {
	{ x = -10449, z = -1325, r = 17 }, { x = -10430, z = -1410, r = 16 }, -- the drowned arch
	{ x = -10405, z = -1522, r = 13 }, { x = -10463, z = -1262, r = 14 },
	{ x = -9850, z = -1745, r = 40 }, -- the wreck
	{ x = 20040, z = 190, r = 9 }, { x = 20085, z = 235, r = 17 }, { x = 20185, z = 330, r = 24 }, -- the Eastern Reefs
	{ x = 19925, z = 400, r = 30 }, { x = 19850, z = 260, r = 12 }, { x = 20260, z = 180, r = 10 },
	{ x = 19905, z = -60, r = 8 }, { x = 19860, z = -20, r = 13 }, { x = 19790, z = -150, r = 19 }, { x = 19740, z = -105, r = 9 }, { x = 19930, z = -190, r = 7 },
}
-- The map's spot for Labbu's sleeping ring: flat, dry at every low water, clear of the ship channel.
Config.SleepingRing = { x = 13650, z = -5070, y = -7.7, r = 118 }
-- White water that lies close round a stone or a hull: how many at once and how often, by quality level 0..3.
Config.Collar = { Count = { 2, 4, 6, 8 }, Rate = { 8, 12, 20, 30 }, Range = 1100, Lift = 0.35, LiftFar = 0.0024, FarFrom = 1000, Before = { 30, 70 }, Around = 28, Width = 0.55 }
-- Water torn off the crests by the wind: emitters by quality level, how far, from which foam on.
-- Water a ship's bow throws: ships at once and particles a second by quality level, from which strength, how high at full force.
Config.Bow = { Ships = { 1, 2, 3, 4 }, Rate = { 14, 26, 42, 60 }, Range = 500, From = 0.18, Cruise = 0.45, Up = { 10, 34 }, Size = { 2.5, 9 }, Life = { 0.7, 1.5 }, Every = 0.1 }
-- Strokes of light on the sun's path, drawn as pointed leaves: how many by quality level, from and to which distance, Every = seconds between two in one place,
-- Life in seconds, Long = length in studs per stud of distance, Wide = depth as a share of the length, Aside = how far beside the middle in path widths,
-- High = share left when the sun stands high, Road = from which strength of the sun's path on, Lift = studs above the water.
Config.Glint = { Count = { 30, 50, 80, 110 }, From = 34, To = 980, Every = 1.3, Life = { 0.8, 1.25 }, Long = 0.19, Wide = 0.24, Aside = 0.75, Low = 0.55, High = 0.5, Road = 0.4, Lift = 0.5 }
-- The lights of the cave's roof, mirrored in the sea below it, each a streak of soft flecks straight below its light. Count = lights by quality level, Pieces = flecks in a streak, Above = which of them
-- lies where a still mirror would show the light; From..To = how far off on the water; Every = seconds between two choices; Ease = how fast a streak comes and goes, per second; Lift = studs over
-- the still water (the calm waves reach 1.2); Least = smallest half width and Thick = half height of a fleck, Apart = how near two streaks may stand, Step = from one fleck to the next, all in radians as the eye sees them;
-- Most = longest half length, in studs; Sway = how far a fleck is pushed aside, as a share of the distance; Dim = what the water gives back near the eye and far off;
-- Ahead = cosine of the view's half width; Tone = how bright a streak is beside its light; Late = seconds the water answers after the roof.
Config.Mirror = { Count = { 12, 24, 34, 44 }, Pieces = 8, Above = 2, From = 24, To = 900, Every = 0.4, Ease = 1.5, Lift = 1.3, Least = 0.0085, Thick = 0.0044, Apart = 0.035, Step = 0.0085, Most = 40, Sway = 0.0055, Dim = { 0.2, 1.8 }, Ahead = 0.35, Tone = 0.7, Late = 1.3 }
-- The glowing folds of the roof, painted into the water's own colour as broad soft bands. Count = folds by quality level, Sides = directions round the eye they are sorted by, so that a corner asks only those before it, Stray = radians a wave may throw a glow aside,
-- Rough = how many times steeper than the painted wave the water throws it back (stands for the ripples on it, which break a glow into streaks), Wide = radius as a share of a fold's width, Tall = how many times longer towards the eye than wide, Every = seconds between two looks at the roof,
-- Give = what the water gives back looking down and at a low angle, Fade = studs from where to where it ends, Gap = { across, along, studs a second }: size of the dark gaps between the bands and how fast they drift south, Bare = light left in a gap.
Config.Sheen = { Count = { 12, 24, 36, 48 }, Sides = 16, Stray = 0.3, Rough = 2, Wide = 0.85, Tall = 2, Every = 0.2, Give = { 4.5, 12 }, Fade = { 900, 1900 }, Gap = { 50, 22, 2.2 }, Bare = 0.06 }
Config.Spray = { Count = { 3, 6, 10, 14 }, Range = 260, Foam = 0.45, Every = 0.25, Burst = 5, Tries = 12, Above = 2, Wind = 0.8, FullWind = 25,
	Texture = "rbxasset://textures/particles/smoke_main.dds" }

Config.Bounds = { x0 = -60000, x1 = 60000, z0 = -60000, z1 = 20000 }
Config.MaxDisturbances = 8

-- What the leviathans do to the water (SeaBeast). Lengths in studs, times in seconds, speeds in studs/s.
-- Step = studs between two points of the curve, Cuts = pieces between two given places, Points = longest curve, Keys and Feet = most places and footfalls in a record, Most = leviathans at once, After = seconds the water needs to forget her.
Config.Beasts = {
	Step = 100, Cuts = 8, Points = 200, Keys = 40, Feet = 6, Most = 2, After = 30,
	Look = { Own = 0.35, Dark = 0.46 }, -- share of the water she lifts that keeps its colour, how much darker the smooth water over her back is
	Ring = { Speed = 84, Life = 26, Half = 900 }, -- a wave from where she came through: how fast, how long, where it has lost half its height
	Boil = { Before = 5, Rest = 16, Dome = 0.24, Hole = 0.3, White = 2.2, Heave = 5, Speed = 62, Run = 9, Last = 0.75 }, -- seconds the sea rises before her, seconds it stays white after her, height of the dome as a share of her thickness, depth of the hole as a share of half of it, how far the white reaches, studs it seethes up and down, speed and seconds of the white belt that runs out after the wave, height of the last wave as a share of the first
	Throw = { Early = 0.9, Lasts = 2.6, Up = 128, Low = 0.55, Out = { 26, 48 }, Boil = 34 }, -- water in the air: seconds before her nose is out, seconds the blow lasts, speed up of the inner ring, share of it for the outer, speed outward of both, speed at which it goes on boiling
	Fall = { Cell = 58, Every = 1.7, Dry = 7, High = 620 }, -- water that runs off her and lands: studs between two strikes, seconds from one to the next, seconds until she is dry, height from which nothing whole comes down
	-- shows = depths of her back between which the surface begins to tell of her, reach = how far from her way anything happens; breach, plunge and wave = height of the rings when she comes out and goes in, and half their width;
	-- length = nose to tail, thick = her thickest, girth = shares of it from nose to tail in equal steps, calm = share of the waves that die over her back, suck = depth of the trough behind her, drag = speed of the water that goes with her.
	Kinds = {
		-- a row of long smooth humps that come against the wind
		lotan = {
			length = 5950, thick = 268, girth = { 0.19, 0.51, 0.84, 0.87, 0.88, 0.91, 0.9, 0.82, 0.73, 0.62, 0.47, 0.29, 0.28 }, shows = { 40, 330 }, reach = 2000, ahead = 1500, trail = 1500, breach = 40, plunge = 66, wave = 140, calm = 0.92, suck = 16, drag = 16,
			hump = { high = 34, long = 1100, pace = 0.085 }, swell = { high = 8, long = 700 }, arms = { open = 0.12, wide = 40, high = 9, long = 2600, white = 0.92 },
		},
		-- one heavy ring for every foot that comes down
		kishar = {
			length = 3500, thick = 1100, girth = { 0.35, 0.6, 1, 1, 0.8, 0.3, 0.1 }, shows = { 40, 500 }, reach = 2200, ahead = 900, trail = 900, breach = 30, plunge = 44, wave = 190, calm = 0.55, suck = 8, drag = 8,
			step = 28, -- height of the ring a foot throws up
		},
		-- every small wave dies in a wide circle, then one straight sharp crease
		shaqum = {
			length = 3500, thick = 420, girth = { 0.5, 1, 0.9, 0.7, 0.5, 0.3, 0.1 }, shows = { 40, 300 }, reach = 2000, ahead = 900, trail = 900, breach = 40, plunge = 40, wave = 120, calm = 0.9, suck = 20, drag = 20,
			hush = { radius = 1500, share = 0.85 }, hump = { high = 20, long = 3600, pace = 0 }, arms = { open = 0.07, wide = 26, high = 16, long = 2600, white = 1.2 },
		},
		-- the water turns slowly and draws a ship towards the lights
		nuru = {
			length = 1500, thick = 1000, girth = { 0.6, 1, 1, 0.7, 0.3 }, shows = { 60, 600 }, reach = 2000, ahead = 700, trail = 500, breach = 26, plunge = 38, wave = 170, calm = 0.5, suck = 6, drag = 5,
			bowl = { radius = 1300, sink = 15, flat = 0.1, breath = 0, every = 1, arms = 3, turn = 0.25, draw = 7, round = 11 },
		},
		-- a round stretch of sea sinks, smooth as glass, and breathes
		labbu = {
			length = 2700, thick = 900, girth = { 0.9, 1, 0.8, 0.6, 0.4, 0.15 }, shows = { 60, 600 }, reach = 1900, ahead = 300, trail = 300, breach = 44, plunge = 50, wave = 170, calm = 0.6, suck = 6, drag = 6,
			bowl = { radius = 850, sink = 30, flat = 0.62, breath = 0.55, every = 13, arms = 0, turn = 0, draw = 9, round = 0 },
		},
	},
}

return Config

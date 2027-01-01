-- Built by roblox/sea/install/build.py for the playtest file. Command bar or execute, Edit mode. Safe to run twice.
local UNDO = false
local MODULES = {
{ place = "ReplicatedStorage", name = "SeaConfig", class = "ModuleScript", old = 817880386, source = [=[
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

-- Order matters: other systems may store the index. "sunless" is reserved and stays as it is today.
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
		id = "sunless", name = "The Sunless Sea", range = 0, breaker = 0, great = 0, drift = { 0, 0 },
		seeds = {}, waves = { -- no tide, no shore waves: a low swell that only ever runs south
			{ L = 260, A = 1.5, dir = 90, Q = 0.5 }, { L = 118, A = 0.7, dir = 90, Q = 0.5 },
			{ L = 52, A = 0.3, dir = 90, Q = 0.5 },
		},
	},
} :: { Region }

Config.Sunless = { x = 9560, z = 960, inner = 4700, outer = 5500, rim = 6900, eastFrom = 12000 }
-- false: the Sunless Sea still lies in the game's old Terrain water and this sea keeps out of it, whirlpool included.
Config.SunlessOurs = false

-- Great whirlpools, as SeaWhirl reads them. Studs, seconds, studs/s; a white-oak under full sail makes 46.
-- Sailing tried these numbers with the ships' own code: change them only together with that thread.
Config.Whirls = {
	upper = {
		x = 9770, z = 2260, reach = 2400, fade = 500, brim = 190, -- inside the brim a ship goes over
		depth = 520, bowl = 2000, power = 3.8, wall = 60, wallWide = 110, throat = 640, -- the wall ships circle on (it leans 15 degrees at 900 studs, 28 at 600, 42 at 350), its last edge, and the fall inside it
		arms = 2, wind = 3, period = 72, armHigh = 15, armPull = 0.5, armFrom = 425, armTo = 2125, -- white water pulls half as hard again, the dark roads half as hard
		front = 0.75, foamLife = 9, tailMost = 2.1, -- how wide the foam lies on an arm, seconds until it is torn to nothing, and how far round it can trail
		ridge = { 8, 12, 18 }, ridgeHigh = 11, -- the long ridges along the arms (crests round, crests inward, period) and their height
		with = { 9, 22, 6.5 }, cross = 2.2, -- the low swell across them
		surge = 15, surgeEvery = 22, surgeRun = 70, beat = 14, -- the heavy surge: height, every, studs/s inward; how far the brim breathes
		stream = 26000, streamMost = 95, pull = 34, pullMost = 1.1, -- faster the lower she goes: 29 at 900 studs, 52 at 500, 87 at 300
	},
}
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
	Rate = { [0] = { 8, 6, 4, 3, 2 }, { 10, 8, 6, 3, 2 }, { 12, 10, 7, 4, 2 }, { 12, 10, 8, 4, 2 } },
	Foam = { [0] = 1, 2, 3, 3 },
	Tile = 2048, Far = 15, -- flat pieces beyond the waves, side in studs (the engine's largest part) and how many from the world's middle each way
	FarLow = 3, FarStep = 1, -- they lie this much under the still water; the fixed ones another step under those that travel with the waves
	FarDeep = 32, -- how thick they are: their sides close the small steps between one stretch of tide and the next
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
Config.Dark = { From = 0.45, Full = 0.9, Left = { 0.03, 0.04, 0.055 }, Neon = { 0.85, 0.95 } }

-- Burning whale oil on the water (SeaRender.shine). Light = its colour, Pale = how far the water's own colour is washed out under it, Gain and Sheen = how much of it dark water throws back.
Config.Fire = { Light = { 1, 0.13, 0.035 }, Pale = 0.85, Gain = 1.5, Sheen = 0.02 }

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
]=] },
{ place = "ReplicatedStorage", name = "SeaBedData", class = "ModuleScript", old = 625655379, source = [=[
--!strict
-- Purpose: height of the seabed (and of the first land) per 100 studs (generated by roblox/sea/tools/make_sea_field.py, do not edit).
-- Dependencies: none. Public: the table below; SeaField decodes Text (one character v per cell: height = 24 - (v / 63)^2 * 344).
return {
	Cell = 100,
	X0 = -24600,
	Z0 = -18800,
	Width = 493,
	Height = 377,
	Text = [[
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////62222238/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////1ggggffghkqmmry7/////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++99988776665544332211100000011122222333332221111100000110000000
00111112222333344445555665555444332221111110111yedcbaaacdeefffgiv34444333333223332222223333333333444455555554444444445555544444444433333222222211111111110111110000000111101111111221111111000zzzzzzzzzzzxxxxxxxxxyz00000000111112223333444455666778899+++//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////+987643210yxwutsqonljhgedcbbcdefhiklllmmnomljihgfeddddddeedcbbbbbcdeefghijklmnoppqrsstuvwxwutsrrqonljihgffeeddefdcbZZYXXYaaaabcdfgjopnkjjjkkllllmllllllllmmmmmnnoppqrrstuuttssrrrrrrrsttutssrrrrrrqponnmllllkjiihgfeeeffeddeefgedbaZacdfeeddeeeffghiihhggggfdbaYSLLLLVMLLAAAAAAAAAAASZabcdddddefghiklmnoopqrstvwxz012356789+////////////////////////////////////////////////////////
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+87654320zyxvusrpomkihedbZYZabcdfhjkjjklmmmkihfedcbaaaabccbaZYYYZaabcdefgijkllmnoppqrstuvwvusrqponmkihfedccbbbcccaYWWWWXXXXYYYYZbegiihfeeeefhjjkkjjjjjjjkkkkkklmmnoopqrtttsrrqqqqqqqqqrsssrqqqqqqqpnmmlkkjjjjihgfedcccddcbbbcdedbZVSYacdccbbbcccdegggffeeeddcaWEAAAAAAAAAAAAAAAAAAAAATX
Zaaaaabcdefhjkklmnopqrtuvxyz12345679+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654210zxwvtsqpnlkigebZWQRWZacegiihhijkkljhfecbaZXXXWYaaZWSAGLUWXZabcdfghijklmnnopqrstuvutsqponmljhfecbaaZYZaaaYWUUVVVVWXXWWWWYadgfdbZZZbdeghiiihhhhhhiiiiiijkllmnoprssrrqppooooooopqqrq
ppooooponmlkjiihhhhhfedbaaaabbaZYZabdcaXAARZaaaaZYaaaabdeeddccccbaaYNAAAAAAAAAAAAAAAAAAAAAAAAJUXXWVYabceghijjklmoprstvwyz012456789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98754321zyxvutrqomljhfdbXMAAATYbdfggffghijjigecbZXSAAAARYWTAAAAAAFLVVYacdefghijklmmopqrstuusr
ponmkkihfcaZXUULSUXYWUUUUUUUUVVWWWWXYadbZYYYYZbdefgggffffffgggggghijkkmnpqrqqpoonmmmmmmnnoppponnmmnnnmlkihhgfffffecaZYTUXYZXPFUYabaZQAAAYZYVSKGUVTVabccbbaaaaaXSMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIVZbdffghijklnoqrtuwxy012345789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+
98654321zyxvutrqomljhfdaWAAAANXacefeddefhiihfdbZUHAAAAAAXAAAAAAAAAAAAQYabcdefhhijklmopqrtutsqpnmkjihgebZVAAAAAAITSSSSSTUUUTTUUUVWXYZYYXWWWWZbcdeedddddddeeeeeefghijlmoppponnmllllllllmmnnnmllllllmlkihgeeddddddbZTBAAAPWAAAAAXaZTAAAAALAAAAAAAAAXZaZZZXPRPPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUacddefghjlmoprsuvwyz023456789+//////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////+98654321zyxvutrqomljhfdaWAAAAVZbdddcbbcdfggfecaXHAAAAAAAAAAAAAAAAAAAAARXZabceffghjklmoprsttrqomljihfedbZMAAAAAAAAANOOQRSTTTTTTTUWXXYXXWVVVVXZaabcbaaaaabbcccccdefhiklnoonmmlkjjjjjjjjkllmlkkjjjjkkkihgecbbaaabbaXAAAAAAAAAAAAAXVAAAAAAAAAAAAAAAAAWZTLCAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARZaabcdegiklnoqstuwx
y012356789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987643210yxwutrqonljhfdbZRAETZbcdcaZYYacefedcbZTAAAAAAAAAAAAAAAAAAAAAAAKUYZaccdeghjklnoqrssrpnmkigfdcbZYAAAAAAAAAAAAAAGPRRRRRSTUVXXXXVVVUUTUXXYZaZYXXVWYZaaaaabcdfhjlmonmlkjiihhhhhhhijkkjjihhhhijihgedbZYYXWYaYMAAAAA
AAAAAAAASEAAAAAAAAAAAAAAAAAASAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVXXYabdfhjkmoprsuvxyz02345678+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywvtsqpnmkigecaYUWZacdcaYWQUZbddcbaYXMAAAAAAAAAAAAAAAAAAAAAAAAAIWYZabdeghjkmnpqrrqonljhfdcaZWOAAAAAAAAAAAAAAAAA
AAAAQTUVWXXWVUTSSSSTNNUVTCAAAANWWVVUVYacegikmnmljihggfffffffghiiihgffffghhgedbaWAAAAPUSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGXacegiklnpqstvwxz012456789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98654321zyxvutrqomljhfdcaZa
bcddbYRAAEWaccbZUQAAAAAAAAAAAAAAAAAAAAAAAAAAAAATUXZbdegijlmnpqqpomkigecaZTAAAAAAAAAAAAAAAAAAAAAAAPSUUWXWVUUTRPMAAAAAAAAAAAAAAAAADKUZbdfhjlmljihfeddddddddefghgfeddddeffedbZVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPZbdfhjlmoqrtuwxyz12345789+/////////////////////////////////////////////////////////////////////////////////////////////////////////////
/////////////////////////////////////////////////////////////////+987654210zxwvtsqpnlkigfddccdeecaWAAAAVZaaZVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOXabdfhiklmooponlkigebZTAAAAAAAAAAAAAAAAAAAAAAAAOSUUVWVUUTSIAAAAAAAAAAAAAAAAAAAAAJXacegiklkihfecbaaaaaabcdefedcbaabcdedbZVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWacegikmnprstvwyz013456789+///////////////
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+87654320zyxvusrpomkjiggfeeffebZUAAAAIXXYYPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQXaceghiklmnnnmkjhfdbYEAAAAAAAAAAAAAAAAAAAAAAAAERTUVVUUTTRAAAAAAAAAAAAAAAAAAAAAAARZbdfhjkjhfecaZYWWWWWZabcddbaXXXXabdcaWAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQZbdfhjlnoqrtuwxy012346789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987643210yxwutrqonlkjiihgggfdbYMAAAAAAAANAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQYbdeghjkklmmljihfdbZFAAAAAAAAAAAAAAAAAAAAAAAAARTUUUUTSRLAAAAAAAAAAAAA
AAAAAAAAAAJYbdfhjihgecbZWFAAAAAQWZbcbZXFAAAXabbaTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWacfhjkmoprsuvxyz02345678+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywvusrponmlkjjiihfdaXCAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAXZbdeghijjkkjihfedbYFAAAAAAAAAAAAAAAAAAAAAAAAAQTUUUTSQAAAAAAAAAAAAAAAAAAAAAAAAAJYbdfhhhfedbZUAAAAAAAAAXabZYGAAAAAWXXYTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATacegikmoprsuvwyz023456789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////+98754321zyxwutrqponnmllkihfdbYNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJXZbdefghhijihfecbaYFAAAAAAAAAAAAAAAAAAAAAAAAAQTTTTSRPAAAAAAAAAAAAAAAAAAAAAAAAAJYbdfgffecbaYAAAAAAAAAAVZYVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUacegikmnpqstvwxz012456789+//////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654210zxwvtsrqqpoonlkigecaYOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALYabcdeffghgfecaZXXAAAAAAAAAAAAAAAAAAAAAAAAAAPTTTSPGAAAAAAAAAAAAAAAAAAAAAAAAAAJXbdfedccbZYRAAAAAAAAAASXQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAWacegijlnoqrtuwxy012346789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+97654321zyxvutssrqpomljhfdbZWAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASXZabccdefedcaZVHAAAAAAAAAAAAAAAAAAAAAAAAAAAPSTSPAAAAAAAAAAAAAAAAAAAAAAAAAAAAJYbdedbaZZVKAAAAAA
AAAAAALAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHYacdfhikmoprsuvwyz023456789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987653210yxwvuutsrpnmkigecaWMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAL
SYZZabcddbaYUAAAAAAAAAAAAAAAAAAAAAAAAAAAAARSSPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGZbddbaXQPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOWZacdfhjlnoqstuwxy012356789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////+987654320zyxwwvtsqpnljigebZSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIPTYZabbaXOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMRRKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFYabbZXKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQYacfhjkmoprsuvxyz02345679+/////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////////////////////////////+987643210zyxwvtsqpnljigdbYPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJTYZaZUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQQFAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGXaZYXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATZ
cegikmnpqstvwxz012456789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+9876543210zxwvtsqpnljigdbYMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANXZXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGXYWJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMZbdgijlnpqstvwxz012356789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+986543210zxwvtsqpnljigdbYNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIRNAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOYWAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOZbdgijlnpqstvwxz012356789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987653210zxwv
tsqpnljigdbYPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXZVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMZbdgijlnpqstvwxz012356789+////////////////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////+987654310zywvtsrpnmkigecZVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPYYQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJZbdgijlnpqstvwxz012356789+///
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98654321zyxvutrqomljhfdaYLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGGTXVVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJZbdgijlnpqstvwxz012356789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987643210yxwutrqonljhfdbYPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAABTVXWVNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARZbegiklnpqstvwxz012456789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywvusrpnmkigecaXNAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATZZZYJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASVYacehikmoprsuvxyz02345678++////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
/////////////////////////////////////////////////////+98654321zyxvutrqomljhfdbaXTGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXZZXOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPYabcdfhjlnoqrtuwxy012346789+////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654210zxwvtsqpnlkigedbaZXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXYTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAMQRSWZabdefgikmnprsuvwyz013456789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+97654320zyxvusrpomkjhgedcaYOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWRAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVZZZZabcdeghijlmoqrtuwxyz12345789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987643210yxwutsqonlkjhgfecZXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARYZbccccdefghjkklnpqstvwxz012456789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//////////////////////////+987654310zywvusrpomlkjihfcaYCAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHYZabceeeefghijklmnoprsuvxyz02345679+//////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987543210yxwutrqpomlljhfdbZTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWabcde
fggghijkllmoopqstvwxz012356789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654210zxwvtsrqponmkigecZWAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQZbdefghiiijkllmnopqrrsuvwyz013456789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98654321zyxvutsrqpnmkigecaVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWaceghijkkklmmnoopqrsttuwxy012346789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
+987653210zxwvutsqpnlkigebZUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXXZbdfhjkllmmnnoppqrrstuvvwxz012456789+///////////////////////////////////////////////////////////////////////////////////////////
/////////////////////////////////////////////////////////////////////////////////////////////+987654320zyxvutrqomljhfdaYJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAYabceghjlmnnoopqqrssttuvwxxyz12345689
+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+9887654321zyxvutrqomljhfdaXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATZabdfhjkmoppqrrsstuuvvwxyyz012356789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+9876654321zyxvutrqomljhfdaYAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPYabegiklnpqrsttuuvwwxxyz00123456789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98765543210zyxvusrpomljhfdbYR
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGYbdfhjlnoqrtuvvwwxxyzz01123346789+/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////+9876433221zyxwvtsqpnmkjigecZWAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXadfhjlmoqrtuvwxyyzz0012234456789+////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98765432110zywvutrqomljihfecaVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXacegikmoprsuvwyzz00122334556789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987653210zzyxwutsrpnmkigfedbZXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARZbegiklnpqstvwxz012233445667789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+97654321zyyxwvusrqonljhfdcaZYWAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGYbdfhjlnoqrtuwxy01234455667889+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
/////////////////////////////////+987654210zxwwvutsqpomkigecaYUMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUZbegiklnpqstvwxz0124556677899++//////////////////////////////////////////////////////////
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++987543210yxwuutsrqonljigdbZUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AATZbcfhjkmoprsuvxyz02345678889++/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywvussrqpnmkjhfdaXJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUZacefhjlnoqstuwxy0123567899+++//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+976653210yxwutsqqponljigecaVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHWWZacefhikmoprsuvwyz023456789+/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
///+987654320zyxvusrponnmkihfecaTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVabcefhijlnoqrtuwxyz12345789+/////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////+987543210zxwvtsqpnmlkjhfecbZUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQZabdegiklnpqstvwxz012456789+
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654321zyxvutrqomljihgfcaYWPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGWZbdfhjlnoqstuwxy012356789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987653210zywvusrpnmkihffecZUKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXacfhjkmoprsuvxyz12345679+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+87654320zyxwutrqonljhfdcc
bZOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUacegikmoprsuvwyz023456789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////+987654210zxwvusrpomkigecaZZTMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUacegikmoprsuvwyz023456789+///////////////////////////
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98654321zyxvutsqpnlkigebZTMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXacfhjkmoprsuvxyz12345679+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywvtsrqpnlkigebZTOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALXabdfhjlnoqstuwxy012356789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987643210yxwutrqponmkigecaZYVLAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASXYabdegikmoprsuvwyz0134567899++///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////+987654320zyxvusrponmlkjhfdccbYRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATYaabcdeghjlnoqrtuwxy0123456778899++////////////////////////////////////////////////////
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987653210zxwvtsqpnllkjihgfedbZSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAVZacddefghikmnpqstvwyz013455566778899+++//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98654321zyxvutrqomljihgfffedaYOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAYbceffghijklmoqrtuvxyz123444455667788899++///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654210zywvtsqpnmkigfeddddbZVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKVaceghhijkklmnpqstvwxz012333334455666778899+++/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
///////+98754321zyxwutrqomjhgfdcbbbbaYLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHZacdfhijkllmnopqrsuvxyz023322222334455667788999++//////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywvusrpnkfeedcaZYYYYOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEYbcefhiklmnoopqrstuwxy0122
21111122334455667778899+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987653210yxwutsqplhdcbbaZUNKMJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUZacefhjlnopqrrstuvwyz011100zz0001223334455667789++///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987643210yxwutrqoieaZYXYYQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATZbcfhjkmoprsttuvwxyz0100zzyyyzz00112233445566789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++++++///////////////+87654320zyxwutrqmgdYX
WVVWOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVZbegiklnpqstuvwxyz00zzyyxxxxxyzz001122334456678+////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////++999999+++++/////////+987654210zyxvutrpifbYXWUTTOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAZbdfhjlnoqrtuwxyzzzzyyxxwvvwwxxyyzz0011223456789+//
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++99988888889999+++//////+98654321zyxwvtsqkgdZXXWUTSOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAYbdfhjlnoqrtuwxyzyyxxwwvvuuuvvwwxyyzz00112345689+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++9988777777778888899++///+987654310zywvutroieaYXWVUTTQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAYbdfhjlnoqrtuwxyyxxwwvuutttttuvvwwxxyyz0123456789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+++99887766666666667778899++++987643210yxwutsrmgdYXWVUTTSQAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAYbdfhjlnoqrtuwxxwwvvuutssrrrsstuuvvwxxyz012346789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//////////++99888776655444455555667788999987654320zywvusrqkfbXXWVUTSPGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAZbdfhjlnoqrtuwwwvuuttssrqqqqqrssttuvvwxyz023456789+////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////+++9988777665544333344444556677788987653210zxwvtsqnieaXWVUTSOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAARZbegiklnpqstvwwvuttsrrqppoooppqrrsttuvwxz012356789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++999887766554433222222333344455667787654321zyxvusrojgcZXVVUTRHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARYacegikmoprsuvwvutsrqqpoonmmnnoppqrrstuvxyz02345679+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++99887776655443322111111222223344556677654210zxwvtsqkgdZYWVVUTRDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAURAAAAAARYacdfhjlnoqrtuvvutsrqponnmlllllmnoopqrstvwxz012456789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+9988776655544332211000000
011112233445556543210yxwutroheaXXWVUUTRDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFZaXVWWXYZacdfgikmnprsuvvutsrqpnmmlkkjjjkklmnopqrtuwxyz12345789+///////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////+987766554433221100zzyyyyzzzzz0011223344554310zywvusrlgcYXWWVUUSRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIabbaaaaabcdfhijlmoqrtuvvu
srqpnmlkjiihhhijjklmoprsuvwyz013456789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98766554433221100zzyyxxxxyyyyyzz00112233443210yxwutrqjfaXXWUUTSSPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAYaccdddddefhijkmnpqstvvutsqpnmlkihhgfffghijklnoqstuwxy012356789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98765443221100zzyyxxwwwwwwxxxxxyyzz0112223320zyxvusroieZYXVUTSOQKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQZbdeffffghijkmnoprsuvvusrpomlkihgeedddefghjlmoprsuvxyz02345678+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++976543221100zzyyxxwvvuuuuvvvvvwxxyyzz00112210zywvtsqnh
dYXWVUSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXabdfghhijklmnopqstuvvtsqpnlkihgecbaabcdegiklnpqstvwxz012456789+/////////////////////////////////////////////////////////////////////////////////
/////////////////////////////////////+98765431100zyyxxwwvvuttttttuuuuvvwwxxyyz001110zxwvtsqngdYXWVUSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFYacegijklmmnopqrsuvvutrqomljhgedbZXXYabdfhjlmoqrtuv
xyz12345789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////9876543210zyyxxwwvuuttsrrrrssttttuuvwwxxyyzz01zyxwutrqmgbYXWVUSPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOZbdfhjlmnoppqrstuvvtsrpnmkigedbZWKAOYacegikmnprstvwyz013456789+/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////876654310zyxwwvvuttssrqqqqqqrrrrsstuuvvwwxyzz0zywvusrpkfaXWWUTSMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAYbdfhjlnopqrrstuvvutrqonljhfdbZWAAAATZbdfhjlnoqrtuwxy012346789+/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////865543210yxwvvuttsrrqppooooppqqqqrssttuuvwxyzzyxwutrqojeaXWVTTREAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAARZbdfhjlnpqrsttuvwvusrpomkifecaWAAAAAAXacegikmoprsuvwyz023456789+///////////////////////////////////////////////////////////////////////////////////////////////////////////
/////////76543220zyxvuttsrrqpponnnnnnooooppqrrsttuvwxyyyxvusrpoidaYWUTTQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOXAAAAAAAAEGADGJSYacegikmnprstuuvwwvtsqpmiedcbbZSAAAAAATacegikmnpqstvwyz013456789+//////////////
//////////////////////////////////////////////////////////////////////////////////////////////////////75432110zxwvtsrqqpoonmmllllmmmmmnoopqqrstuvwxxxwvtsqpnhdcbYWVTRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUZYA
AAAAAAUYYYZaZZacdfhjlmnpqrsttuvvutsqmgecbaZZXPAAAAAAQacegikmnpqstvwyz013456789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////7532100zyxvutrqponnmlkkjjjjkkllllmnnopqrstuvvwwvutrqomkfdccZXVLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALZXLAAAAATZbbbbbbbcdfgijklmopqrrsttutsrpiebbZYXWUNAAAAAASacegikmnpqstvwyz013456789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////64321zyyxwvtsrponmlkjjihhhhijjjjkklmmnpqrsttuvwvtsrpnmkifdbZWJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAZYYWAAOYZbcdddddddefghijklmopqqqrsssrpifbZYXVUUSOAAAAAAWacegikmoprsuvwyz013456789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////53210zyxwvutrqonlkj
iihgffffghhhhiijklmnpqrrstvwvtsqpnljigdbZOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASYYZZabcefeddccccdefghjklnooopqqrrpiebZYXVVUTSQAAAAITXacehjlnoqrtuwxyz12345789+///////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////5221zyxwvutsrpomkjihgfeddddeffffghhiklmnopqrtuvvtsqpnljigdbYMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAZabbcddeedcaaaZabcdeghjkmnmn
nopnliebZXWWVVUUTSQADPSUWYbchklnpqstvwxz012456789+/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////5210zywvutsrqonljigfedcbbbbccdddeeghiklmnoprstvutsqpnljigdbYNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAZbdccbcccbZYTPQWZabdegikllllmmmggfbZXWVVVVUUTTSSSSTTVXZcekmoqrtuvxyz12345689+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////410zyxwutsrqpomkjhfdbbZZYZZaaaaabceghijklnoqrtuvtsqpnmkigecZUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAZbcbaZZaaZRAAAAARXabdfhjkjjjklhedbZXWVVVUUUTTTTTTTTTUWZbdinpqstvwxz012356789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////410yxwvusrqoonlkigecaYVAAAATXXXYZbdeghijkmoprsu
vusrpomkjhfcaYRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAZbbZWMWXXXVQMAAAAJXacegiihhhiiedbZYXWVVUTSSSSTTTTTUVVVXadfnprsuvwyz023456789+////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////40zyxvutsqpnmlkjhfdbYAAAAAAAAAAJWZbdefgijlnpqstuutsqonljhfdcaYQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIAHDAAAAAAAAAAAAAMYaaXFAAAAALVSAAAAALYbdfhgfffgfdbaYXXVVUTSRQQQSSTTTUVVVWZ
cflqrtuwxy012346789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////30zxwvtsrqomlkjigecaWAAAAAAAAAAAAWZbcdfhjkmoprsuvusrpomkihfdcaWAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAATYYXYXVOOPPAAAAAAAASVXYXMAAAAAAAAAAAAAAXbdffedddedbZYXWWVVUSRMAAAMQRSTUUUVWZcglrstvwyz013456789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////3zyxvutrqpnmkihgfdbYAAAAAAAAAAAAAAVYacegiklnpqstvutrqonljigfdbZVLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGXXWVVVVVVVVUTNAAAASUVVVVUUTQAAAAAAAAAAAYbdfecbabccaYWVWWUUUSRAAAAAALRTTUUUVYbflrsuvxyz0123456789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////2zywvtsqpomljhfedcaWAAAAAAAAAAAAAAARXbdfhjlnoqrtuvtsqpnmkjigecaZYSAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQAAAKVVVWWWWVVVVVVVUVVVVVVVWVVVVVVUURMKIAAAAQZbeedaZXYabZXVVVVVUTTRAAAAAAAPSTTUUVXaekrsuvwyz0122356789+////////////////////////////////////////////////////////////////////////////////////////////////////
//////////////////2yxwutrqonlkigecbbYAAAAAAAAAAAAAAAAAWadfhjlmoqrtuvutrqonmkjhfecbaXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASFOKAAAAAAAAAEQSSYZWAAKMKAAAAAAAAAAAAAAAAAAOAAAAAAAAAAAAAAWXPBNVVVWWWWWWWWWWWVVVVVVVVWWWWVVVVVVVVVVNAAAXaceecaVPQYZYWUUUVVUTTSPAAAAAAAQSTUUVWadiqstvwxyz012345679+///////
///////////////////////////////////////////////////////////////////////////////////////////////////////////////2ywvusrpomkjhfdbYMAAAAAAAAAAAAAAAAAAWadfhjlmoqrtuvvtsqponlkihfedaYMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPZaaZYVSTUUUTSTZaaaabZWUZZZUAAAAAAAAAAAAAAAAAUPLOTAABIOOPSSUVVVVVVVWWXXXXXXXXW
WWWWWWWWWWXXWWWWWWVVVVVTGAIWZdffdaXUMUTXUTTTUUUTTSRAAAAAAEPSTUUVWZdiqrtuvwxyz012456789+/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////1xwutsqpnljigecaZAAAAAAAAAAAAAAAAAAAWadfhjlmoqrtuvvusrqpomljihgebZUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAFRUZcccbaaaaaaaaaaabccccbaabbaZVAAAAAAAAAAAAAATTXXTOPAAAHXWWWVVVVVVVWWWXXZaZYYYYXXXWWWWWXXXYYXXXXWWWWWVVVTRTVWadfdcbZXWTUQSTTUTTSRQLNKAAACQRSTUVVWZdipsttuvwxyz12345789+/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////1xvusrpomkjhfdbaAAAAAAAAAAAAAAAAAAAJZbdfhjlnoqrtuwwutsrqpnmlkigecaWBAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJWZbcdeeddcccccccccdeeeeedccddcbZVAAAAAAAAAAAAHZYVHAAAAAJSVVVVVWWWWWWWWXXZceecbbbaZYXXXXXYZaccaZYYXXXXWWVVVVVVVWXbddbaYXYUIRSTTTTRMAAAAALORSTTTUUWXadhnrrstuvwyz013456789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////0wvtsqpnlk
igecaYAAAAAAAAAAAAAAAAAAAUacegikmnpqstvwwvutsrponmljhfdbYTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARYacdfgggfeeeeeeeeefggghgffeffecaZTAAAAAAAAAAANXRAAAAAAQUUVVWWWWWXXWXXXYZcfjjhhhgfdcaZZZZbdfhhfdcbZZYXXWWWWVVWWWXYXYZYMAXYTSTTTTSOAAAAAAAFRSTTUUVYabdfmpqrstuwxy0123467899++///////////////////////////////
///////////////////////////////////////////////////////////////////////////////////0wutrqomljhfdbXAAAAAAAAAAAAAAAAAAAAZbdfhjkmoprsuvxxwvutsrqpnlkigecaYWQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANWZbdfgiiihggggggggghiiiiihhghhfecaXAAAAAAAAMUUUNAAAAALUUVVVWWXXXXYYXYZacegjmnmmmlljigeeeegikmmkiigedcaYXXWWWWW
XXXXWWVWMAXYWUTUTTSIAAAAAAAANSTUUWZaZacemopqrsuvxyz02345678899++////////////////////////////////////////////////////////////////////////////////////////////////////////////////0vusrpomkjhfcaVAAAAAAAAAAAAAAAAAAAVZbcegikmoprsuvxxxwvutsrpomkjhfdcaZXRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHRXadegijkjjiiiiiii
iijkkkkkjjijigfdaXAAAAAAAAUZUAAAAAARVVVVWWWXXYZacbbbdfhjlnppppppponlkkkkmnopponmljjiebaYXXXXXYZZXXWVVUVYaYWVUUTSHAAAAAAAAKRTUVaYWXadflnopqstvwxz0124566778899+///////////////////////////////////////////////////////////////////////////////////////////////////////////////0wutsqonljhfdbZAAAAAAAAAAAAAAAAAAAAVZbegiklnpqstvwxyxwvutsqpnljigfedbaXQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFMWZbdfhjklllkkkkkkkkkllmmmmlkkkjhfcaXAAAAAAANYTAAAAGPUVVVWWWWXYZbdfhgggjlmopqqqqqrrrqqpppppqqqqqqqpponmjhfcaZZZabdcYXWWVVVWZaYWVUTSNAAAAAAAAKSTUZXUVXadhklnoqrtuvxyz123455667788+///////////////////////////////////////////////////////////////////////////////////////////////////////////////1wvusrpomkigecaVAAAAAAAAAAAAAAAAAAAAYb
dfhjlmoqrtuvxyxxwvusrpomkjihgedbaXLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQWYacegiklnnmmmmmmmmmmmnnnmmlkkjigecZTAAAAAAADEAAAERVVVVVWWWXYZbdfikmllmnpqqrrrrrrrsssssrrrrrrrrrrrrrqqpomkigdddegheaXWWWWVWWZZXWVUSRJAAAAAAAPSTWZUUWYbdhjkmnpqstvwyz0123445566789+///////////////////////////////////////////////////////
///////////////////////////////////////////////////////1xwutrqonljhfdbaAAAAAAAAAAAAAAAAAAAAYbdfhjlmoqrtuvxyyyxwutrqonlkjihgedbZPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKSYabdfhjlmooooooooooooonmllkjiihgfdbYKAAAAAAAAAAALVVVVVWWWXYZbdgilmopppqqrrrrsssssssssssssssssssssssrrrrqqonljiiklkgcYXXWWWWXXZZXVUTSRQKAAAAK
RSSYWSUWZcegijlnoqrtuwxy0112233445789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////1xwvtsqpnljigdbZAAAAAAAAAAAAAAAAAAAVZbegiklnpqstvwxzzzywvtsqponlkihfecaZOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOXacdegikmnpqppppppppppnmlkjihhggfdcaXAAAAAAAAAAA
PUVVVWWWXXYadgilnopqqrrrrssssstttttttttttttttttttttsssssrrrqponnnomjebaYXXXXYYZZYWVUTTSSROAMRRRRWUSVXZbdfgikmoprsuvwyz0011223456789+/////////////////////////////////////////////////////////////////////////////////////////////////////////////1ywvtsrpnmkigecZRAAAAAAAAAAAAAAAAAVZbcehikmoprsuvxyz0zyxvutrqonljhfecaZTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGLUYbdfghjlmopqpppppppppomljihgfeeddcaZFAAAAAAAAAATUVVWWWXXYZcehlnopqrrrrsssttttttuuuuuuuuuuuuuuuuuuttttttssssrrqqqqpoljgecaZYZaccaZYWVUUUTSSRRRRNAAAAAMXabdgijlnpqstuwxyyzz0012346789+/////////////////////////////////////////////////////////////////////////////////////////////////////////////2yxvutrqomljhfdbZPAAAAAAAAAAAAAAAWZbdeghjlnoqstuwxy00zyxvusrpomkjh
fcaZVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANTVYacegijklnopoooooooooonmkihfedcbbbaZHAAAAAAAAAASVVVWWWXYZbegjlopqrrrssstttttuuuuuuvvvvvvvvvvvvvvuuuuuuuttttssssrrqqponljhfdcdfgfcZYYXVVUTTTSSPAAAAAAAAMYadfhjlmoqrtuvwxxyyzz023456789+/////////////////////////////////////////////////////////////////////////////////
///////////////////////////2zxwvtsqpnlkigecbZJAAAAAAAAAAAAATabdeghikmnprsuvwyz00zxwvtsqpnlkigebZVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARXZacdfhjklmnnnmmmmmmmmmmmljhfdcbaZYZXAAAAAAAAAAAOVVVWWWXZbegjlnpqrrrssstttuuuuuvvvvvvvvvvwwwwwvvvvvvvvvuuuuuttttsssrrqqponmkihijjhecaZZYXWVUTTSJAAAAAAAAAUZcegikmnprstuvvwwx
xz012356789+////////////////////////////////////////////////////////////////////////////////////////////////////////////3zyxvusrpomkihfecbaRAAAAAAAAAAMWabdeghiklmoqrtuwxyz00yxwutrqonljhfdbYNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQXacdfgiklmmmmllkkkkkkkkkkkigecaaXAAAAAAAAAAAAAAAVVVWWXXZbfjlnpqrrrsstttuuuuvvvv
vvwwwwwwwwwwwwwwwwwwwwwvvvvvuuuutttsssrrqqppnmllmlkigecaZaZYXWVUKAAAAAAAAATZcegikmnpqrsttuuvwxyz12345679+////////////////////////////////////////////////////////////////////////////////////////////////////////////30yxwutrqonljihfecbbAAAAAAAAAKZabceghiklmnpqstvwxz010yxwutrqonljhfdbXJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAMVZceghjkllkkkkjiiiiiiiiiiihgdbZJAAAAAAAAAAAAAAAAUVWWXYZcfjmpqqrrsstttuuuuvvvvwwwwwwxxxxxxxxxxxxxxxxwwwwwwwvvvvuuutttsssrrqqpoonnmmkjhgecaabaZYXNAAAAAAAAATZcegikmnopqrrsstuvwyz012456789+///////////////////////////////////////////////////////////////////////////////////////////////////////////30zywvusrpnmljihfecaXAAAAAAASabcdeghiklmnpqrtuvxyz010yxwutrqonljhfdbXLAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASZbdgijkkjjiiihggggggggggggfdaYAAAAAAAAAAAAAAAAAVVWWXZdhkmpqrrsstttuuuvvvvwwwwwxxxxxxxxxyyyyyyyxxxxxxxxxwwwwwvvvuuutttssrrrqqpoonnmlkjhebZbcbbZOAAAAAAAAAVZcegikmmnoopqqrstuwxy012345789+///////////////////////////////////////////////////////////////////////////////////////////////////////////4
1zyxwutrqonmljihfdbaWTLAAJUZbcefghiklmnpqrstuwxy0110zywvtsqpnmkigecZVLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUZbegijjihhgggfeeeeeeeeeeeeecZHAAAAAAAAAAAAAAAAMUVWWXbglopqrsssttuuuvvvwwwwxxxxxxyyyyyyyyyyyyyyyyyyyyyxxxxxwwwwvvvuuutttssrrqqpponnmlkjgcZYacbZTAAAAAAAAQYadfhjklllmnnopprsuvwyz023456789+//////////////
////////////////////////////////////////////////////////////////////////////////////////////410zxwvtsrponmljigedbaaZXXYabcefhijklmnpqrstuvwyz0121zyxvutrpomkjhfdbZYXVWXWXXWXWXYUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHTYacehijhgffeeedcccccccccccccbZAAAAAAAAAAAAAAAAAPVVWXYcinqrrssttuuuvvvwwwwxxxxyyyyyyyzzzzzzzzzzzzzzyyyyyyyxx
xxxwwwvvvuuuttssrrqqpponnmlkieaYXYbaYXXXWWVMQYabdgijkkjjklmmnpqstuwxy012356789+//////////////////////////////////////////////////////////////////////////////////////////////////////////520zyxvutsrponmkjhgedccbaabcdefhijlmmnpqrstuvwxy012210zxwvtsqpnljigecbbaaaaabaaaaaaYSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPVYabdfhihgedcccb
aaaaaaaaaaaaaaaZAAAAAAAAAAAAAAAAAPVVWXZdjorrssttuuvvvwwwxxxxyyyyyyzzzzzzzzzzzzzzzzzzzzzzzyyyyyxxxxwwwvvvuuuttssrrqppoonmljgcZXWYbbaaaaaZYZacdfgijiihiijklmoprsuvxyz02345678+//////////////////////////////////////////////////////////////////////////////////////////////////////////5210yxwvutsrponlkihgffeddddefghijlmnopqrstuvwxyz012320zyxvusrpomkjhgeeddddddddddddcaYQAAAAAAKTNJIEAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUZacdfgggfedbaZZZYWWWWVSRTTVWVUNPAAAAAAAAAAAAAAAAATVWWXaflprsttuuuvvwwwxxxxyyyyzzzzzzz00000000000000000zzzzzzyyyyyxxxwwwvvvuuttssrrqqpoonmlieaXWXbdddddccbbcdfgiihhgfgghiklnpqstvwxz012456789+/////////////////////////////////////////////////////////////////////////////////////////////////////////5310zyxwvutsrpomlkjihhgffffgh
ijklmnopqrstuvwxyzz1233210yxwutrqonlkihhgffffffffffffecZXVSAAANVTUWXWMMFAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASYacdefeeedcbaXUUTQLEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJVVWXYchnrsttuuvvvwwwxxxyyyzzzzzz0000000000001000000000000zzzzzyyyyxxxwwwvvuuttssrrqqpoonmkgcYXXZefffffeddefgiihgeeddefhjlmoqrtuwxyz12345789+/////////////////////////////////////////
////////////////////////////////////////////////////////////////63210yxxwvutrqpnmmlkjjihhhhijkklmnoprsstuvwxyzz01234310zywvtsrpnmlkjiihhhhhhhhhhhgfdbaZZUHNWXXYYXXVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARYacdeedcccbaZXJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANVVWXYdjpsttuuvvwwwxxxyyyzzzzz0000001111111111111111110000000zzzzyyyxxxxwwvvuuuttsrrqqpoo
nliebZYXZfhhhhgffghijihedbbbcegikmnprstvwyz013456789+////////////////////////////////////////////////////////////////////////////////////////////////////////64310zyxxwvtsrqponnmlkkjjjjklmmnopprstuuvwxyz0012344321zyxwutrqpnmmlkkjjjjjjjjjjjigedcbaZUVWWVVVVUTDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKXabdddbaaaaaZOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAKUVWWXagmrttuuvvwwxxxyyyzzzz000001111111111222222111111111100000zzzzyyyxxxwwwvvuuttssrqqpoomkhfdbZYchjjjihhiijjigebZYZbdfhjlnoqrtuwxy012346789+////////////////////////////////////////////////////////////////////////////////////////////////////////643210zyxwvutsrqqpoonmmllllmmnoppqrstuvwwxyzz01234554210zxwvtsrqponnmlllllllllllkjhgecbZXWVUUUUTSSPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALXacdcaZYWWWWFAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABUVVVWWYcjosuuvvvwwxxxyyzzzz0000111111122222222222222222221111110000zzzzyyyxxwwwvvuuttssrqqponmkjhfdbbikkkjiihhhihfdbYUXacfhjkmoprsuvxyz023456789+///////////////////////////////////////////////////////////////////////////////////////////////////////7543210zyxwvutssrqqpoonnmmnnoppqrrstuvwwxyzz012345554320z
yxvutsrqqpoonmmmmmmmmmmlkjfcbZYWUTTUUUTSRMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADVZbdbZWRGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATVVVWWWXaflrtuvvwwwxxyyyzzz00001111122222222222333332222222222111110000zzzyyyxxxwwvvuuttssrqqponmlkigfdejlkihgfffggfdbZXYbdfhjlnoqrtuwxy0123356789+///////////////////////////////////////////////////////////////////
////////////////////////////////////75443210zyxwvuuttsrrqppoooopqqrssttuvwxxyz011234556653210yxwvuttsrrqppooooooooonmmgdcaXWVUUUUVUTSRMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPYacaXNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWVVWWWWXYciosuvvwwxxxyyzzzz00011112222222333333333333333333222222211110000zzzyyyxxwwvvuuttsrrqpponmmkjhgeejihfedcdefgecbab
cegikmnpqstvwxz0012345679+///////////////////////////////////////////////////////////////////////////////////////////////////////865443210zyxwwvvuttssrrqqqqrrsstuuvvwxxyz0122345567654310zyxwvuuttssrqqqqqqqqqppojdbaYWVUVVVVVUTRQIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFVZaYTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGVVVWWWXXZcglquvvwwxxxyyzzz0001
1112222223333333333333333333333333222221111000zzzyyyxxwwvvuuttsrrqpponmlkjhdbfhgecbabcegfedcdefhjlmoqrtuvxxyzz012456789+//////////////////////////////////////////////////////////////////////////////////////////////////////876544310zzyyxxwvvuutsssrrssttuuvwwxxyzz012334556777543210zyxwwvvuutssrrrrrrrrrqnfcaZXWVVVVVVUTSRPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAQWYWMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASAAAVUVVVVWWWXYadgkpsvvwwxxyyyzzz00011122222333333344444444444444443333333222221111000zzzyyxxwwvvuuttsrrqpoonmljgcZYcedbZWYbdfggfffghiklnpqstuvwwxxyz12345789+//////////////////////////////////////////////////////////////////////////////////////////////////////98765432100zzyyxxwwvuutttttuuvvwwxyyzz00123445667887654210zzyyxxwwvuutttttttttsrhebaY
WWWWVVVVVUTRPIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMSNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAYNATVVVVVWWWXZdgjmpsuvwwxxyyyzz00011112222333333444444444444444444444443333322222111000zzzyyxxwwvvuuttsrrqponnljfbYXYcbZXRXacfhihhhijkkmoprsttuuvwwyz013456789+/////////////////////////////////////////////////////////////////////////////////////////////
////////98876543221100zzyyxwwvvuuuuvwwxxyyzz0012234456778887654321100zyyxxwwvvuuuuuuuuuoifbZYWWXXXWVVUUSRQNDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWUTVVWWWWWWXadimprtuvwwxxyyyzz0001112222333334444444455555555555544444444433332222111000zzzyyxxwwvvuutssrqqponlieaXWWYZTVXZbdfhjjjjkllmnopqrrsstuuwxy012346789+
/////////////////////////////////////////////////////////////////////////////////////////////////////+987655433221100zzyyxxwwvvwwxxyzz001122334456788999876543221100zzyyxxwvvvvvvvvvtjgdaYXWXXXXVVVUTSROIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQVVVVVWWWXXYadimqsuuvwwxxyyzzz0001112223333344444455555555555555555
55544444443333222211100zzzyyxxwwvvuttssrqppomidZXWWVXLMXacegiklklmmnnnnoopqqrssuvxyz023456789+/////////////////////////////////////////////////////////////////////////////////////////////////////+98766554433221100zyyyxxxxyyzz00112233445567889++987655443222110zzyyxxxxxxxxxwvnhecaYYYXXXWVVUTSRPHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAWVVVWWWXXYacfimqsuuvvwxxyyyzz00011222233334444455555555555555555555555555444443333322211100zzzyyxxwwvvuttsrrqpomieZXWWVVGAUZcegikmmmnnmlllmnnoppqstvwxz012456789+/////////////////////////////////////////////////////////////////////////////////////////////////////+9887766554433221100zzyyyyzz001223334455667889+//+98766554433221100zzyyyyyyyyxwsigedcaZYXWWVVUTSRPHAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATVVWWXXYacfiknpstuvvwwxxyyzz0011122223334444455555555666666666666665555555544444333322211100zzzyyxxwwvuuttsrqqpnjeaXWWVVKATacegikmnmmlkkjkklmmnoqrtuvxyz12345689+//////////////////////////////////////////////////////////////////////////////////////////////////////+99887766554433321
1100zz00112233445566777889+///+9887766554433221100zzzzzzzzyyxohgfedbYXWWVUUTSSPJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATVVWXXZbeiknprstuvvwwxxyyzz001112223333444455555566666666666666666666665555554444333322211100zzzyyxxwvvuutssrqpnkfaXWWVURUYadfhjlmmlkjjihiijklmnpqstvwyz012456789+//////////////////////////
////////////////////////////////////////////////////////////////////////////++9988776665544332211111122334455667788999+/////+99887766555443322111111110zzyyulhgecZXWWVUUUSSRNFAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUVWWXZdgjloqrstuuvwwxxyyzz00111222333444445555566666666666677666666666666555555444433322211100z
zyyxxwwvvuttsrqqolhcYXWVVVXacegijkllkihhgfgghijlnoqrtuwxy012346789+////////////////////////////////////////////////////////////////////////////////////////////////////////++99988776655443332222334455666778899+++///////++998887766554433222222221100zzxohecZYXVWVUUTSRQNDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARVVV
WWXafknpqrsttuvvwxxyyzz0001122233344445555566666666777777777777777666666655555444433322211100zzyyxxwwvuutssrqpnjeZXWWVVYcdeghijkkjhffedeefhikmoprsuvwyz02345678+//////////////////////////////////////////////////////////////////////////////////////////////////////////+++998877666554433334455667788899++////////////++99988776655444333333322110zyvhfcaYXWWVVUUTSRQMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWWVVWWXYcimpqrsttuvvwwxyyzzz00112223334444555566666667777777777777777777766666665555544433322211100zzyyxxwvvuutsrrqolgbYWWWWXcddefgikkigecbbbcdfhjlnoqstuwxy012356789/////////////////////////////////////////////////////////////////////////////////////////////////////////////++9988877665554455566778899+++////////
////////+++998877766554444444433210zxjgdbYXXWWVUUUTSROCAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPZWVWWWXafkoqrrstuuvwwxxyyzz0011122333444455556666677777777777777777777777777666666555544433322211000zzyyxwwvvutssrqpnidZYXXWWbbbcdfhjjhfdbZYZacfhjkmoprsuvxyz02345679//////////////////////////////////////////////////////
/////////////////////////////////////////////////////////+++99887766655667778899++//////////////////////++9998877665555555544320zypgebZXWWWWVUUTSRQLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXYWWWXXZchmpqrsttuvvwwxyyzz00111223334444555566666777777778888888888887777777776666655554443332221100zzyyxxwwvuutsrrqokgcaYXWVX
YYacegiigecaVNWZcegikmnpqstvwxz01245679//////////////////////////////////////////////////////////////////////////////////////////////////////////////////++9988777667788999++//////////////////////////+++99887776666666543210yvifdaYXWWWWUUTTSRMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATYYWWXYZbfjnqrrstuuvwwxxyyz00011223
33444555566666777777788888888888888888877777776666655554443332211100zzyyxwwvvuttsrqpmjfaYXWVVVQYbdfhigecaVJVZbegiklnpqstvwxz01245679////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++99988888899+++///////////////////////////////++998888888877654310zymgecaYXWWWUUUTSRMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPYYWWWXadfimpqrsttuvvwxxyyzz0011222333444555666667777778888888888888888888888877777766665555444333221100zzyyxxwwvuutsrrqokgbYXWVVTQZbdfhihfdaYWYacegikmoprsuvwyz02345679//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+++999999++////////////////////////////////////+++9999999
87654320zyuifdaYXXWVUUTTSQJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVZZVWXYcgjmoqrrstuuvwwxxyzz001112233344455566667777778888888888888888888888888877777766665555444332221100zzyyxxwvvutssrqpmicZXWVVVYacegijigdcaaabdfhjlnoqrtuwxy012345789//////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////++++++/////////////////////////////////////////++++++987654210zxwifdaYXXWVUUTSRNBAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMZaYWXXaeimopqrsstuvvwxxyyzz0011223334445556666777778888888889999999999998888888887777766665554443332211100zyyxxwwvuttsrqpnkfaXWWVVZcdfhjkigfedcddegikmnpqstvw
yz01345678+/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywlfdaYXXWVUUTSRPKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATZaWWXYbgknppqrsttuvwwxxyzz00112223344455556667777788888888999999
999999999998888888777776666555444333221100zzyyxwwvuutsrrqolhcYXWWVZefgikljihgfefgghjlmoqrtuvxyz12345689+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98754321zyxlgdbXXXWVVUUSRRRPLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAWZZWWXZchlopqrrstuvvwwxyyzz001122333444555666777778888888999999999999999999999888888777776666555444332211100zyyxxwvvuttsrqpnjeZXXXWaghijklkjjihghiijklnpqstvwxz012356789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654210zxngebYXXWUVUUTSSSR
QMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWXVWXYbgkopqrsttuvvwxxyyz0011222334445556666777788888899999999999999999999999998888877777666555544333221100zzyyxwwvuutsrqqokgcaZYXZgjjklkllkkjijjklmmoprsuvxyz02345678+///////////////////////////////////////////////////////////////////////////////////////////////////////////////
/////////////////////////////////////////////////////////////////+97654321zyphecZXXXWUUUUTSSSROAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASVVWWYafkopqrstuuvwwxyyzz00112233344555666677778888889999999999999+9999999999999888887777766655544433221100zzyyxxwvvutssrqpmjgecaZagkkkjjjkkllkllmnnopqstuwxy012346789+//////////////////
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+97654320zyogecZYXWWVUUUTSSSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASVVWWYafkoqrrstuvvwxxyyzz01122233444555666777788888999999999++++++++++++99999999988888777766
6655544333221100zzyxxwvvuttsrqpomkigecbhkjihhhijkklmnoopqqrsuvwyz013456789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654210zwifdbYXWWWUTUTSSRQGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
ARVVWWYafkoqrsttuvvwxxyzz0011223334455566667777888899999999++++++++++++++++9999999988888777766655544433221100zzyyxwwvuutsrqppnmljhecfihgfffghijlmopqrrsstuwxyz12345789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987543210yrhecZYWWVUUUUTSRNGAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQVVWWXafloqrsttuvwwxyyzz001122334445556667777888889999999+++++++9999++++++++999999988888777666655544332221100zyyxxwvuutsrrqponmkifbaffedcdefhiklnpqrstuuvwxz012456789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////+987654310zyngdbZYWVVUUTTSRQKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATVVWXYbhmpqrstuuvwwxyyz00112223344555666677788888999999+++++++975555789++++++99999998888777766655544433221100zzyxxwvvutssrqponmkieaYeecbabcdfhjlmoqrtuvwwxyz02345678+////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987643210yxlgdaYYWVUUUTTSRPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMVVWWXZdjnqrrstuvvwxxyzz0011223334455566677778888999999+++++98741xwwwz3689+++++9999998888877766665544433221100zzyyxwwvutt
srqponmkhcZYddbZXYacegikmnpqstvwxyz012356789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+97654320zyxogdaYXWVUUTTSRQLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALVVWWXaejoqrsstuvvwxxyzz0011
22334445566667778888999999++++9863zvqmlllpty1479++++999999888877776665554433222110zzyyxwwvuutsrqponmjgbYXacaXJSZbdfhjlnoqrtuwxyz013456789+///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywtiebYWVVVUTTSRNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJUVWWXaekoqrsttuvwwxyyzz001122334455566677778888999999++++82xtokfbbbbdinrw059++++999998888877766655544433221100zyyxxwvuutsrqppomkfbYXYbaWAAXacegikmoprsuvwyz013456789++////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//////+987654310zywvmgdaYWXVUUUSSNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMUVWWXaekoqrstuuvwwxyyzz01122333445556667778888999999++++95xoidaYXXXXXZcglt059+++999999888877776665544433221100zzyxxwvvutsrrqpomkgbYXXbaXAARZbdgijlnpqstuwxz01235678899++/////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywvrifcaZZYWWWVVTKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATVVWXYbglpqrstuuvwxxyyz00112233444555666777888899999+++++82siaXXWWWWWWXXYdkt059+++99999888877776665554433221100zzyxxwvvutssrqponlhcZXXbbYSAVZbegiklnp
qstvwxz0124556778889////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywvumhfdccbZZZYXXXOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATVVWXYbglpqrstuvvwxxyzz00112233444556667777888899999++++
+6yncXWWWVVVVWWWWYdkt17++++9999988887776665554433221100zzyyxwwvuttsrqponlieaYYccaZXZbcfhjkmoprsuvxyz0234555566778/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98654321zyxvutpkgeedccbaYVWWSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEUVWWXafkoqrstuvvwxxyzz0011223344455666777888899999+++++93uiZWWVVVVVVVVWWXYdmx59+++9999988887776665554433322110zzyyxwwvuttsrqponmjgbYZedcbabcefhjlnoqstuwxy01234444455668/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987653210yxwutsqomjh
fedbZSMUVVURAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADUVWWXafkorrstuvvwxxyzz0011223344555666777888899999+++++70pdXWWVVUTTUUVVWWXZht28+++9999988887777665554433322110zzyyxwwvuttsrqponmkhdZZgfedcdefhikmoprsuvwyz02333223344557/////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////+987653210zxwvtsqpnljigdbZSEAJQTTTQNPQQNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOVVWXXafkorsstuvvwxxyzz0011223344555666777888899999++++94vkaXWVVUODAJRUVVWWXdoz6++++9999888877776665544433221100zyyxwwvuutsrqponmliebbhhgfffghijlnoqrtuwxyz12222112233346////////
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987653210zxwvtsqpnljigdbZSDAAAAAQSSRONPOOLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOUVWWXafkorsstuvwwxyyzz0012223344555666777888899999++++81rfYWWVVSAAAAARUVVWXaju49+++
9999988877776665544433221100zyyxwwvuutsrqponmjhecbiiihhhijklmnpqstvwxz012210000112235/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987653210yxwutsqonljhfdbZTAAAAAAAAAAAAAAIMMLKJHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAALVVWWXafkorsstuvwwxyyzz001223334455566677788889999+++++6yncXWWVUAAAAAAASUVWWXeq07+++9999988887776665544433221100zyyxxwvuutsrqponmiebZchiiiijkllmnoqrtuvxyz11100zzzz001124/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98654321zyxvutrqomljhfdaYTFAAAAAAAAAAAAAAAAAAAAG
CAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALUVWXXafkorsttuvwwxyyzz001223334455566677788889999++++94vkaXWVVUAAAAAAAOUVWWXdny69++9999988887776665544433221100zyyxxwvuutsrqponlhcZXZgggghijlmooprstvwxz0000zyyxxyyzz003/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////+987654310zywvusrpnmkigecaXTLDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMUVWWXafkorsttuvwwxyyzz001223334455566677788889999++++81rhZWWVVSAAAAAAAPUVWWXdoz6+++9999988887776665544433221100zyyxxwvuutsrqponjfbYWXdeeefhikmopqrtuvwyz0zzyyxxwwwxyyzz2////////////////////////////////////
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98654321zyxvutrqomljhfdaYWTUMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMUVWWXafkorsstuvwwxyyzz001223334455566677788889999++++93ujZXWVVTAAAAAAASUVWWYgs28+++9999988887776665544433221100
zyyxxwvuutsrqpomidZXWWabbcdfhjlnoqstuwxyzzyyxwwvvvvwwxxy1/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987653210zxwutsqpnljigdcaZYZWQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALVVWWXafkorsstuvwwx
yyzz0012233344555666777888899999++++6yncXWWVVNAAAAAMTVVWXblw59+++9999988877776665544433221100zyyxwwvuutsrqpolgcYXWWZZZacfhjkmoprsuvxyyxxwwvuuttuuvvwx0/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654320zywvusrpomkigfedcbbZWMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKVVWWXafkorsstuvvwxyyzz0011223344555666777888899999++++82shYWWVVUPAAFRTVVWWXeq07++++9999888877776665544433221100zyyxwwvuutsrqpnjfaXWWWYSVZcegikmnpqstvwxxwvvuutssssttuvvz/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
/////////////////+987643210yxwutrqonljigedccbaXPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKUVWWXZejorsstuvvwxxyzz0011223344555666777888899999++++95xlbXWWVVUSRUVVVVWXaju49+++9999988887777665554443322110zzyyxwwvuttsrqpnidZXWWWYVXacegikmnprsuvwwvvuttssrqqrrsttuy////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywvtsqpnmkgedcbaZYXPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUVVWXYcinqrstuvvwxxyzz0011223344555666777888899999+++++71qfYWWWVVVVVVVWWWYdoz6++++9999988887776665554433322110zzyyxwwvuttsrqplhcYXWVWWVZbdf
hjkmoprsuvvuuttsrrqppppqqrssx///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98654321zyxvutrqolgeccaZXWWUOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARVVWWXbgmprstuvvwxxyzz001122334445566677778888
99999++++94vlcYWWWVVVVWWWWXbjt28++++9999988887776665554433222100zzyyxwwvuttsrqokfbYWWVWSOXbdfhjkmnprsuvvussrqqpoonnoopqqrw///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654210zxwvtsqpjgdbaZXVUUSOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQVVWWXbglprstuuvwxxyyz00112233444555667777888899999+++++70rjcXWWWWWWWWXZchpy69+++99999888887776665554433221100zzyxxwvvutssrqokfaXWWVVPPYbdfghjlnoqrtuutsqqpoonmmlmnnoppv////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+87654320
zyxvusrqmhdaYXWVUTSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJUVVWXYchmqrstuuvwwxyyzz01122333445556667778888999999++++94zrjdZYXWWXXYbflqx38++++99999888877776665544433221100zzyxxwvvutssrqolgbYXWVVVWZbcdegikmoprsuusrponnmlkkkklmmnou////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////+987643210yxwuttsoheZYXWVUUSRKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPUVVWWXZejoqrsttuvwwxyyzz00122233445556667777888899999+++++84ytojebYYadhmrv048++++999999888877766655544433221100zyyxxwvuutsrqqpmidZXWWWZaZZabdgijlnpqsttsqpnmlkjjiiijkllm
t////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywvvutpheaYXWVUUTRMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOXZWVWWYbgloqrsttuvwwxxyzz001122334445566677778888999999+++++852zuqlhhjosx147
9+++++999998888777766655544333221100zyyxwwvuutsrqponjfbYWWZcaYUYadfhjlmoqrstrqomljihhggghijkmt/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98754321zyxwwvupheaYYWVUUTRMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAATZbXWWXZdimpqrsstuvvwxxyzz0011223344455566677778888999999+++++98640wssuz2589++++++999999888877776665544433221100zzyyxwwvuutsrqponlgcYXYcdaXLWacegikmoprssrpnmkihffeeefghjlt/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654210zyywvuoheaYXXVUTTRMAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUacXWXYaejnpqrrstuuvwxxyyz00112233344555666777788888999999+++++++975224689+++++++9999998888777766655544433221100zzyxxwvvuttsrqponlidaYYddaYNXacegikmoprsrqonljhfdccbcdegiks////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////+976543210zxwvtmheaYXWVUTTRLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUacYWYadgknopqrstuuvwwxyyzz00112233444555666777788889999999++++++++9889++++++++999999988888777766655544333221100zyyxxwvvutssrqponmjfcZZedbZYZbdfhjlnoqrsrpomkigecaZZabdgijs///////////////////////////
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987653210zxwutlhdaYXWVUTTRIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATXYXNASacaXYaeilnopqrsttuvwwxxyzz0011223334455566677778888899999999+++++++++++++++++999999988888777766655544433
221100zzyyxwwvuutsrqqponljhdabfecbabcegikmnpqssqpnlkigebZVVYadfhjr//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+++++///////////////////+987654310zywvumhdaYXVVUTTSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWZaZWMUaceYYaejmno
pqrsstuvvwxxyyz00112223344455566677778888899999999++++++++++++++99999999888887777666655544333221100zzyxxwwvuttsrqponmljfdbfhfedcdefhjlmoqrsrqonljhfdbYPOWacegir///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+++99999+++/////////////////+98754321zyxwuohebXWVVVUTTROAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATZbbZVYadeYYbfjmnopqqrstuuvwwxyyzz0011223344455566667777888889999999999++++++++99999999998888887777666555444332221100zyyxxwvvutssrqponmkhdaZehggfffghiklnpqssrqonljhfdbYTSYadfhjr////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
/++99988788999++///////////////+987654210zywvrifcYXWVVUUTSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQYbcbaacefbZcgjlmnopqrsttuvwwxxyzz0011223334445556667777788888999999999999999999999999998888887777666655544333221100zzyyxwwvuutsrrqponmjgcZYegfeffghijkmoprstsqpnmkigecZYYacegiks///////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////////+++998887767778899++//////////////+98654321zyxvukgdaXWWVVUTSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXacccddfhgacfhjlnopqrsstuvvwxxyyzz001122333445556666777788888889999999999999999999999888888877776666555444332221100zzyxxwwvuttsrqpponlieaY
afedcddegiklnoqrtutrpomkjhfdbaacdfhjks///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+++998887776655667788999++///////////+987653210zxwvohecZYWVVUTSQDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASZbdeffgihaacegikmoqqrstuuvwwxxyzz00112223344
455566667777788888889999999999999999999888888877776666555444333221100zzyyxxwvvutssrqponmkhdZXadcaaabdfhjlnoqrtutsqpnljigedcdefgijlt/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++99988776665554455667788899++/////////+987654210zywvtjgdaYXWVUUSQGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXacdfgiigZXYacegknpqrsttuvvwxxyyzz0011223334445556666777778888888899999999999999888888888777766665555444332221100zzyyxwwvuutsrrqponmjfbYXadaXVYacegikmoprsuusrpomkjhgfffghijkmt///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++998887766555443334455566778899+++//
////+987654310zywvtlheaYXWVUTTRKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARYacdfhhgcXXXYadhloqrrstuuvwwxyyzz001122233444555566667777778888888888999999988888888887777766665555444333221100zzyyxxwvvuttsrqpoonlidaXYdcaULUZcegiklnpqstutrqonlkjihhhijjklnu///////////////////////////////////////////////////////////////////////////////////
/////////////////////////////////////////////////////+++99887776655443332222334455667788899++////+987654310zywvumhebYXVVUTTROAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASYacfffecWWWXYadimpqrsttuvvwxxyyzz00112223344455556666777777888888888888888888888888877777666655554443332211100zzyyxwwvuutsrrqponmkhdZXZecaVUYacehikmoprsuvtsrpnmmlk
jjjkklmnou//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++998887766554433322111112233445566777889++////+98754321zyxwuohfbYXWVUTTSRNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATZcdddcaXWWWXYafkoqrsstuuvwwxxyzz0011122333444555566667777777888888888
888888888888777777666655554443332221100zzyyxxwvvuttsrqqponljfbYXcdcbZZacdfhjlnoqrtuvutrqponnmlkllmnoopv///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+++9988777665544332211100zz001123334455667789++///+987654210zxwvsifcZXXWVUTTSRHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAARZbdcaaZXVVWWXZdinpqrsttuvvwxxyyzz00112223334445555666667777777788888888888888877777776666655554444332221100zzyyxxwwvuutssrqponmlhdZXZdcaaabcdfgikmnprsuvwutsrqpponnmmnoopqqw/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++99988776655444332211000zyyyzz001122334455677899++//+98654321zyxvukgdaXXXW
UUUTROAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANXacdaYTSVVVVWXYbgloqrsstuuvwwxxyzzz0011222333444555566666677777777777788877777777777766666555544443332211100zzyyxxwvvuttsrqqponmjgcYXcdbZUYbdegijlmoqrtuvvutsrqpponnmmnnoppqv///////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////++998877766554433221100zzzyyxxxxyzz001122334456778899+++987653210zxwvohebYXXWWVUUSRMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQXabdcaVHAATVVWWXZejnqqrsttuvvwxxyyzz000112223334445555566666677777777777777777777777666666555544443332211100zzyyxxwwvuutssrqponmkheaYXccaXHSacegiklnpqstvwvtsrqponnmlkllmnnopu//////////////////
//////////////////////////////////////////////////////////////////////////////////////////////////////////+++998877665554433221100zzyyxxwwvwwxxyyzz0011223456677889++987654320zywvqifcZXXXWVUUTSQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUYabdedbYPAAATVVWXYchmpqrsstuuvwwxxyyzz00111222333444455556666666777777777777777777666666655555444433
32221100zzyyxxwwvvuttsrqqponmjfbYXZdbZWTXadfhjlmoprsuvwutrqpnmmlkjjjkkllmnt///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++98887766554433221100zzyyxxwwwvuuuvvwwxyyzz001223455667889+987654310zywvpiebYXXWVUUUTSSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVZbdefec
aWFAASVVWXYbgloqqrsttuvvwwxxyyzz001112223334444555556666666666777777777666666666555554444333322211000zzyyxxwvvuutsrrqponmlhdZXXddbZXXabdgijlnpqstvwvusrpomlkjihhhiijklls//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////++9877666554433221100zzyyxxwvvvuutsttuuvwwxxyyz01223445567889987653210yxwuqheaYXWVUUUTTUTAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPYaceghfdbZTASWVWWXZdhmopqrrsttuvvwwxyyzzz0011122233344444555556666666666666666666666665555554444333322211000zzyyxxwwvuutssrqpponmjfbYXadcbaaabdegikmoprsuvwutsqonlkihgfffgghijjr////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+++9876655443322110
0zzyyxxwwvvutttssrrsstuuvvwxxyz011233445678887654320zyxvuqheaYXWVVUUUUTOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARYaceghgecaZYZaXWWXaejmoppqrsstuuvwwxxyyzzz00111222333344445555555666666666666666666555555544444333222211000zzyyxxwwvvuttsrrqponmlieaXXbcaaYacdeghjlnoqrtuvvusrpomkjhgedcdeefghiq//////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////++998877654433221100zzyyxwwwvuuttssrrqpqqrssttuvvwxyz00122344567887654210zxwvtrifbaZYXXWWTMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIVZbdfhhfdcbabcaWXYbfjmnopqrrsttuvvwwxxyyzzz001112223333444445555555555666666665555555555444443333222111000zzyyxxwwvvuutssrqpoonmk
gcYXYdbZWRZbdfhjkmnprsuvvutsqpnlkigedbaabcdefgp/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+99887766543322100zzyyxxwwvvuutssrrqqpoooppqrrsttuvwxyzz001234456787643210yxwutrkgdcbaaZZYRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGWacfhigfedddefaXZdgkmnoopqrrsttuvvw
wxxyyzzz0011122223333444444555555555555555555555544444433333222111000zzyyxxxwvvuutssrqqponmliebYXbcaWJVZbegiklmoqrtuuttsrqomljhfdbZYYZabcdeo////////////////////////////////////////////////////////////////////////////////////////////////////////////////////+9887766554322100zzyyxxwvvuuttsrrqqppoonmmnoppqqrstuvwxxyzz012345677654320zyxvusrnhfedccbaYNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWacegiihgfffgheYaehklmnoppqrsstuuvvwwxxyyzzz00111122233333444444455555555555555554444444333332222111000zzyyxxxwwvuuttsrrqponnmkieaYadcaXPYacfhjkmopqstttsrrqpnmkigecZXRSVXYabdo///////////////////////////////////////////////////////////////////////////////////////////////////////////////////+988766554433210zzyxxwwvvuttssrrqpponnnmlkllmnoopqrs
tuvvwxxyz01234577654310zywvtsqpnligfdcZTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANXacfhjjjihhhijjgcfhklmmnopqqrsstuuvvwwxxyyzzz000111222233333444444444444444444444444443333322221111000zzyyxxxwwvuuttsrrqpoonmlkifbcgfdbZYZbdfhjlnoqrsssrqqqqpnljigebZTFFLQUYacn//////////////////////////////////////////////////////////////////////////
/////////////////////////////////////////+98765543332210zyxxwwvuuttsrrqqpoonmmllkjjjkklmnopqrsttuvwxxyz0134567654310zywvtsqpnmkigecZUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUZbdfhjllkjjjklmlfgijklmnoopqrrsttuuvvwwxxyyzzz000111122223333334444444444444444444433333322222111000zzzyyxxxwwvvuttssrqppomlkjjifcgigecbbbdegikmoprrrrqqpooo
onljigdbZTAAEKNVZcn//////////////////////////////////////////////////////////////////////////////////////////////////////////////////+98765443221100zyxwvvuutssrrqpponnmllkjjihhhijjklnopqrrstuvwwxy0123467654320zyxvusrpomkjhfcaXQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVZbdgijlmmlllmmnolhhijklmnoppqrrsttuuvvwwxxyyyzz0000111122222333
333333444444444333333333222221111000zzzyyxxxwwvvuttssrqppnmkigghhghkjhfeddeeghjlnoqrrqpponnmnnnlkigebZULHAAKVZcn//////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654321100zzyxwvuttssrqqpoonnmlkkjiihgfffghijklnoppqrstuvwxyz0234567643210yxwutrqonljhfdbaYUGAAAAAAAAAAAAAAAAAAAAAAAAAAAAUXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAASYbdfhjlmnnmnnoppqmgijkllmnoppqrrsttuuvvwwxxyyyzzz000111112222223333333333333333333332222221111000zzzyyyxxwwwvvuttssrqpomkifdcdeegmlkihggfghhikmnpqqpoonmmlllmmmkigecaYTRMAIVZcn/////////////////////////////////////////////////////////////////////////////////////////////////////////////////+99865432100zyyxxwvutsrrqpponnmllkjiihggfedcdefgijklmnopprstuvwxz0124567654310zywv
usrpnmkigedbaYRAAAAAAAAAAAAAAAAAAAAAAAAAAAMXYAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXacegikmoooopqqrsqihijklmnnopqqrssttuuvvwwxxxyyzzzz000111112222222233333333333332222222111110000zzzyyyxxwwwvvuttssrqpnkifdbZYZabhmmlkjiihiijklmoqqponmllkjjjkllljhfdbaYXVNQXacn//////////////////////////////////////////////////////////////////////////////////////////////////////
///////////+987654210zyyxwwvvutsrqpoonmmlkkjiihgfeddcbabcdfgijkklmnoprstuvxyz1234566543210yxwutrqonljhgedbZVAAAAAAAAAAAAAAAAAAAAAAAAAANWZVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOYadfhjlmopqqrrssturjhijklmnnopqqrssttuuvvwwxxxyyyzzz000001111122222222222222222222221111110000zzzzyyxxxwwvvvuttssrqpnkhdaZYXXXYeklmmmlkjjkklmmnpqqpnlkkjihhhijkkkigedcbaZWWZbdn/////////
////////////////////////////////////////////////////////////////////////////////////////////////////////+876543210yxxwvvuttsrqponmllkjiihggfedcbbaZXYabdfghijklmnoprstvwyz0134567654210zxwvtsqpnmkjhgecaWGAAAAAAAAAAAAAAAAAAAAAAAANWZRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATZbdgijlnopqrrstuuvvlhhijklmnoopqqrssttuuvvwwwxxyyyyzzz0000011111111222222222222211111110000
0zzzzyyyxxxwwvvuuttssrrpnkhdaYXXWWWXgiklmnnmlllmnnopqrqomljihgfffghijkjhgfedcbZZbceo////////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zyxwvutssrrqpomllkjihggfeedcbZYYXUPSYacdefghijlmnoqrtuwxy0123467654321zyxvusrpomlkigecaWHAAAAAAAAAAAAAAAAAAAAAALUXZbVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
ATZcegiklmnopqrstuuvvukhijjklmnoopqqrrsttuuvvvwwxxxyyyyzzzz000001111111111111111111111000000zzzzyyyxxxwwwvvuuttssrrqnkhdZYXWWWVXcfhjkmooonmnoopqqrqpnmkigfedddefhijkjihgfedccdefp////////////////////////////////////////////////////////////////////////////////////////////////////////////////+986543210yxwvutsrqqpoonmkjihgfeedccbaZVPNFAAAQYabcdefhijlmoprsuvwyz0234567653210zxwvtsqpnmkigecaWEAAAAAAAAAAAA
AAAAAAAAIQVZabbaUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASZceghijlmmnpqrssttuvtlhijkklmnoopqqrrssttuuvvwwwxxxyyyyzzzz0000000011111111111100000000zzzzzyyyyxxxwwvvvuuttssrrqolhdaYXWWVVVZcegijlnoppoppqrrsrqonljhfdcbabcdfhjkkjjihgfeefghp///////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zyxvutsrq
ponnmlljhgfedcbbaaZYUAAAAAAAAMUZabcefhiklnpqstvwxz0123567654210zxwvtsqpnlkigebZVAAAAAAAAAAAAAAAAAAHRSUYZbccbYQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANZbdfghijklmnopqrrsttvulhijkllmnoopqqrrssttuuvvvwwwxxxyyyyzzzzzz00000000000000000000zzzzzzyyyyyxxxwwwvvuuuttssrqqomjeaYXWWVVUVZbdfhjkmopqqqrsstsrpomkihecaYXYacegikllkjiihgghiiq/////////////////////////////////////
//////////////////////////////////////////////////////////////////////////+987643210zxwvtsrponnmlkkjigedcbaZYUUTFAAAAAAAAAAAQXZbcefhjlmoqrtuvxyz12345654321zyxwutrqomljhfdbYTMAAAAAAAAAAAAAAAAAOXZZabcdcaXLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWZcdefghiklmnoppqrrtuvohhijkllmnooppqrrssttuuuvvwwwxxxxyyyyyzzzzzzzzz000000000zzzzzzzzyyyyyxxxxwwwvvvuuttssrrqpnligbYXW
WVVVRMVZcegikmnpqrsstttsqpnlkigebZTPUYbdfhjlmmlkkjiijkkr//////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654320zyxvutrqonmlkjjihgfdbaZVPJAAAAAAAAAAAAAAAAATZacegiklnpqstvwxz012456653210zxwvtsqpnljigdbZXWTMAAAAAAAAAAAAAAJVZbccdeecZVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEXabcdeghiklmmnoppqstvvnhh
ijkllmnnoppqqrrssttuuvvvwwwwxxxxyyyyyyzzzzzzzzzzzzzzzzzzyyyyyyxxxxxwwwvvvuuuttssrrqpnkhebZXWWVVVSAALZbdfhjlnoqrtuuutsqpnlkigebZUPSYacfhjkmnnmllkkllmt//////////////////////////////////////////////////////////////////////////////////////////////////////////////+987653210zxwvusrpomljiihgfedcaXMAAAAAAAAAAAAAAAAAAAAATZbdfhjlnoqrtuwxyz12345654320zywvusrpomkigecbaaYWLAAAAAAAAAAAJUYYaceffgecZQAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXZabdeghijkllmnoqrtuwwnghijkllmnnoppqqrrssttuuuvvvwwwwxxxxxyyyyyyyyyyyyyyyyyyyyyyyyxxxxxwwwwvvvuuuttsssrrqpolhdaYXWWVVVSAAARZbdfhjlnpqstuwvusrpomkihecaYXXZbdfhjlnooonmmmmnou//////////////////////////////////////////////////////////////////////////////////////////////////////////////+98654321zyxvutrqonlkihgfedcbaZUAAAAAAAAAAAAAAAA
AAAAAAAWacegikmoprsuvwyz013456643210yxwutrqonljhfedcaZXVNAAAAAAAAOVYYYZbdfhhgecaXJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGESYZbdefghijklmnprsuvwwnghijkklmnnoopqqrrsssttuuuvvvvwwwwxxxxxxxyyyyyyyyyyyyyyxxxxxxxwwwwwvvvuuutttssrrqqppnjeaXXWWWVVTAAAOYacegikmoprsuvwwutrqonljhfdcbaabcegikmnpqpponnoppv/////////////////////////////////////////////////////////////////
////////////////////////////////////////////+987654210zxwvtsrpomkjhfedbaaZXRAAAAAAAAAAAAAAAAAAAAAAAAUZcegikmnprstvwyz013456654310zywvtsrpnmkihfdbaYYYYUKAAHNSWYYYYYaceghihfdbYMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVZbcdefghijlnoqstuvwvnhhijkklmmnooppqqrrsssttuuuuvvvvwwwwwxxxxxxxxxxxxxxxxxxxxwwwwwwvvvvuuutttssrrrqqponlhcYXWWVVVVPAJVYacdfhjlnoqrtuwxwvusrpn
mkigfeddddefhjlmoqrrqqppqqrw/////////////////////////////////////////////////////////////////////////////////////////////////////////////+987543210yxwutrqpnlkigecbZYVSAAAAAAAAAAAAAAAAAAAAAAAAANYadfhjlmoqrtuvxyz123456654320zyxvusrpomkihfcaYYYYYYYXYYXYYYYYYZbdfggggfdbXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWZabcdefhjkmoprsuuvvvmghijjklmmnnoppqqqrrsssttuu
uuvvvvvwwwwwwwwwwwxxwwwwwwwwwwwvvvvvuuuutttsssrrqqppoomjeaXWWVVUVSAAXZabdfgikmnpqstvwxxwutrqomljihgfffgghiklnpqsssrrrrssx////////////////////////////////////////////////////////////////////////////////////////////////////////////+987654310zywvusrpomljhfdbZUNAAAAAAAAAAAAAAAAAAAAAAAAAAUYabdgijlnpqstuwxz0123566654310zywvtsqpnmkigecZYYYYYYYYYYYYYZaaabceeeeeeedbAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWXYabcegiklnpqrsttuutnkhiijkllmnnooppqqrrrssstttuuuuuvvvvvvwwwwwwwwwwwwwwvvvvvvvuuuuttttsssrrqqppoonnkhcZXWWVVSOAAAVZcdfgijlmoqrtuvxyxwvtsqpnlkkjihhhiijklmoprstttssttuy////////////////////////////////////////////////////////////////////////////////////////////////////////////+987643210yxwutsqonlkigecZVAAAAAAAAAAAAAAAAAAAAAAAAAAAYabcdfgikmoprsuvwyz02345
66654320zywvusrpomkigecaYYYYYYYYYYYZabcccdddcccccccbZHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADQVYadfhjlmopqrrsttttskhiijkklmmnnooppqqrrrsssttttuuuuuuvvvvvvvvvvvvvvvvvvuuuuuuttttssssrrqqqppoonmljfbYXWVVUAAAAAPZbdfhjklnpqstvwxyyxvusrponmllkjjjjklmmnpqstuvuttuvvz/////////////////////////////////////////////////////////////////////////////////////////////
////////+++////+97654320zyxvusrpomkjhfdbYKAAAAAAAAAAAAAAAAAAAAAAAAAARZbdefgijlnoqrtuwxy012344555543210yxwutrqonljhfdbaZYYYYYYYYZacdeeeedbaaaaaabbZPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATacegikmnoopqrrrrstrjhhijjkllmnnoopppqqrrrsssstttttuuuuuuuuuuuuuuuuuuuuuutttttssssrrrqqqppoonmlkjhebYXWWXWLAAAANZbdgijlnoprsuvxyzyxwvtsqpoonmmllllmnnopprsuvwvvvvwx0
///////////////////////////////////////////////////////////////////////////////////////////////////++99+++/+987654210zxwvtsqpnlkigecaTAAAAAAAAAAAAAAAAAAAAAAAAAAARacefhijkmnpqstvwyz012333444332210zywvtsrpnmkigedcbaZZYYYYYZcdeeffdbaYRQNOUYaYWAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARZcegijllmnoopqqqqrsrkihiijkklmmnnoopppqqqrrrsssssttttttttuuuuuuuuttttt
ttttssssrrrrqqpppoonmljihfedbYYYaaZTAAAASZbegiklnpqrtuwxyzzywvusrrqpponnmmnoopqqrstuwxxwwxxy1///////////////////////////////////////////////////////////////////////////////////////////////////+988899++98654321zyxvutrqomljhfdbZTAAAAAAAAAAAAAAAAAAAAAAAAAAARZcegijklnoqrtuvxyz122222233221100zyxvutrqomljhgfedcbaZYYYZaccccdddaYAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAARaceghijkklmnooooppqrrpihhijjkllmmnnoooppqqqqrrrrssssssttttttttttttttssssssrrrrrqqqpppoonmljhfecbaaaZcfdaZQAAAAXacehikmoprstvwyz00yxwuttsrrqqpoooppqrrsstuvwxyyyyzz2///////////////////////////////////////////////////////////////////////////////////////////////////98777889987654310zywvusrpnmkigecaXFAAAAAAAAAAAAAAAAAAAAAAAAAAARacegiklnopqstvwxz01111011211000zzyxxwvtsqpnlkjihfeca
ZYYYZZaaaaabbbaVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWaceffghijkllmmnnnoppqroihhiijkkllmmnnooopppqqqqrrrrrrssssssssssssssssrrrrrrqqqqpppooonmkjhfdbaZYYZadgecaVAAAAUZbdfhjlnoqrtuvxyz10zxwvvuutssrqqqqqrrsttuuvwxyzzzz003///////////////////////////////////////////////////////////////////////////////////////////////////87666778887643210yxwut
sqonljhfdbYOAAAAAAAAAAAAAAAAAAAAAAAAAAAAQZcegikmnpqrsuvxyz0100zzz0000zzyyyxwwvutrqonlkjihfdbZYYYYYYZYYYZZZZZSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIZabcddefghjkkklllmmnoopqpnhhhijjkkllmmnnnoooppppqqqqqrrrrrrrrrrrrrrrrrrqqqqppoopoooonnljgecaZYXXXXafhgecZUAAATYacegikmnprsuvwxz011zyxxwwvuuttsrrrssttuvvwwxxz0001124////////////////////////////
///////////////////////////////////////////////////////////////////////75555667777643210yxwutrqonljhfdbXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQacegikmnpqstuwxyz00zzyyyzzzzyxxxwwvuutsrpomkjigfecaZYYYYYYYYYYYVRQRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVXZabbcdeghiiijjjkklmnnpqrojhhiijjkkllmmmnnnooopppppqqqqpppqqqqqqqqqqqpooonllllmnnnmmljgdaYYXXXXYae
fggfdaYWUXYacdfhjlmoqrtuwxyz0110zyyxxwwvvutttttuuvvwxxyyzz0112235///////////////////////////////////////////////////////////////////////////////////////////////////64444455666643210yxwutrqonljhfdbXAAAAAAAAAAAAAAAAAAAAAAAAAAAAASacegikmnpqstvwyyzzyyxxwxxyyxxwwvvvutssrqpnljigfdcaZYYYYYYYYYXUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANVYYZ
abdefggghhhijjklmnpqrsnkghiijjkklllmmmnnnooooopoonmklnnnnnnooponmkkkiggfgijklkkigdaYXWWWZabccdeffdcbaaabcdfgiklnpqstvwxz0122100zzyyxxwvvuuuvvwwxxyyzz001233346///////////////////////////////////////////////////////////////////////////////////////////////////5332334455654321zyxwutrqomljhfdbYAAAAAAAAAAAAAAAAAAAAAAAAAAAAASZcegikmnpqstvwxxxxxxwvvwwxwwvvuuuttsrqppomkjhfdcaZZYYYYYYYYTAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOPSXabdeeeefffghijklmopqrrqmjhhhijjjkklllmmmnnnnnmlkjhfgijjjjjjlmljhffedbaabdeghhgfdaYXWWXZabaaabcdefedcccdefhijlmoprsuvxyz023222110zzyyxxwwvvwwxyyzz001122344557///////////////////////////////////////////////////////////////////////////////////////////////////4221223344554320zywvusrpomkigecaVAAAAAAAAAAAAAAAAA
AAAAAAAAAAAASZcegikmnpqstvwwwwwwvvuuuvvvuutttssrqqponmlkigecaZYYYYYYYYVDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPXabccbcdddefghikmnoopqpponihhhiijjkkklllmmmlkjhfdcabceeeeeeghgecaaaZYXXYZabdcccaYXWXZaaaZWVXZabdfffeeefghijkmnpqstvwxz0123433221100zzyyxxxxyyzz00112233445668////////////////////////////////////////////////////////
///////////////////////////////////////////3100011223343210zxwvtsqpnlkigebYNAAAAAAAAAAAAAAAAAAAAAAAAAAAADUacegikmnprsuvvvvvvuuttsttuutssrrrqqpoomllkjhfdbZYYYYYYYWMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPXZZZZabbbcdeghjllmnoooooppmihhhiiijjkkkklkjgecaZYXXYZZZZZZbcbZYYXXXXWWXXXYZZYYYXYZcbaYSQAAAPXacefhggghijkkmnoprsuvwyz01
3454433221100zzyyyzz00112233445566778///////////////////////////////////////////////////////////////////////////////////////////////////20zzz00112233210zxwvtsqpnljigdbYJAAAAAAAAAAAAAAAAAAAAAAAAAAAAVZadfhjlmoqrtuuutttttssrrrssssrqqqpponnmlkjihgecaYYYYYYXRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANTWUUXYYYZbcegijkklmnmmnno
oplkjghhiiijjijigdaYXXXWWXXXXXXXXYYXXWWWWWWWWWWXXXXYccedbaXAAAAAAARZbcegiiijkllmnopqstuwxy0123456554433221100zz0011223344556677889///////////////////////////////////////////////////////////////////////////////////////////////////1yyxyyzz00112210zxwvtsqpnljigdbZLAAAAAAAAAAAAAAAAAAAAAAAAAAASYbcegiklnpqstutsssssrrqqpqqrrqppooonmmlkkjhgfedcaZYYYYUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGLLOXZbefghijkllkkllmnooppnighhhggfggeaYXWWWWWWWWWWWWXXXWWWWWWVVVVVWXXXaeffecaWAAAAAAAAAWZbegijklmmnoopqrsuvwxz012456766554433221111122334445566778899+///////////////////////////////////////////////////////////////////////////////////////////////////0xwwxxyyzz001110yxwutrqonljhfdbZIAAAAAAAAAAAAAAAAAAAAAAAAAAAXacefhjkmoprssssrq
qqqqppooopppponnmmllkjiihgedcbbZYYYUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOYacdefghjjjjijkllmnopqonnifecccdcZXWWWVVVVWWWWWWWWWWVVVVVVUVVVWaccdddddbZHAAAAAAAAAJYadfhjlmnoppqrrstuwxyz1234567776655444332222334455667778899++/////////////////////////////////////////////////////////////////////////////////////
///////////////zwvvvwwxxyzz000zyxvusrpomkjhfcaXAAAAAAAAAAAAAAAAAAAAAAAAAAAASZbeghjlnoqrrrrqpppppoonmmmnoonmlllkkjihgggfdbaZZZXVHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXaabcdegiihhghijklmnnpponmliccccaYWWVVVUUVVVVVVVVWWVVVVVVSMHOXadcbbaabbaZUAAAAAAAAAAXadfhjlmopqrrsttuvwxz01235678887776655443333445566778
8999++//////////////////////////////////////////////////////////////////////////////////////////////////////yuutuuvwwxxyyzzzywvtsqpnmkigecZVAAAAAAAAAAAAAAAAAAAAAAAAAAAAQZbdgijlnpqqqqpoonnnnnmllkllmmlkkjjjihgfeeedbaWPNMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEXZYYabdfggffefghijklmoonllkjihihdbaaXUTPRTUU
UUUUVVWWWSNMMAAAAVbcaZVGAAUYZZTAAAAAAAAQYbdfhjlnoqrstuuvvwxyz023456789998877665544455666778899+++////////////////////////////////////////////////////////////////////////////////////////////////////////xtssstuuvvwwxxyzywvtsqpnmkigecZTAAAAAAAAAAAAAAAAAAAAAAAAAAAKYacegikmnppoooonmmllllkjjijkkkjjihhhhgedccccaXJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFXYRPXacefedccdefhijkmnnlkjihgggghfedaVLAAAAACFMRWYbZYNAAAAAAAXbbXAAAAAAAGZZXXXWYYWVYacegiklnpqstuvvwxxyz012346789+++99887766655667788899++///////////////////////////////////////////////////////////////////////////////////////////////////////////wrrqrrsttuvvwwxyywvtsqpnmkigecZTAAAAAAAAAAAAAAAAAAAAAAAAALTYacdfhjlnoonnmmmlkkjjjjiihghiiiihgffffedbaZZZZV
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJXXJAQZbcccbaabcefghjllmljigfedeefffdaWIAAAAAAAAVZbdcZVAAAAIQVZaaPAAAAAAAAXabaZYWYZZbcdfhjkmoprsuvwxxyyz0123456789+++++998887766778899+++/////////////////////////////////////////////////////////////////////////////////////////////////////////////vqpppqrrsstuu
vxyxwvusrpnmkigecZUAAAAAAAAAAAAAAAAAAAAAAOVVXZabdfgikmnnmmlllkjjiiiihggfefghggfeddddcbZXTTSPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHXVAACWZaaZZXWZacdegijkkkigfdcbbcddedbZXWQAAAAAOYacecbZXVVVYZZaZYAAAAAAAAAXabZULARWacdfgijlnpqstuwxxyz00123345678899++/+++9988888899++////////////////////////////////
////////////////////////////////////////////////////////////////////////////////uoonoopqqrsstvwwxxvutrqomljhfdaZRAAAAAAAAAAAAAAAAUYXXXZaaabcdfgijlmmmlkjjjihhggggfeddcdeeeedcbaaaaZWNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQFAAALXYYVQFDVYabdfhiiijhfdbaZZaabcdcbaZYXXXUKVZbcddcbaaaaabaZHAAAAAAAAA
ATbaXAAAAOZbdfhikmnprstuvwxyz012234556677889++///++999999++//////////////////////////////////////////////////////////////////////////////////////////////////////////////////tnmlmnnoppqrtuvvwwwvtsqpnlkigecaZZXAAAAAAAAAAAANYZaaaabccddefgijklmlkjihhhgffedddddbaabcdcbaZYXYXXVMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAINLAAAAAPYacfgggghgecaYUTVXZacddccbaaaZYXYZabdedccccdcaXAAAAAAAAAAAAaYHAAAAFYacegikmnpqsttuvwxy0122334455667789++////++++++////////////////////////////////////////////////////////////////////////////////////////////////////////////////////slkkklmmnoprsttuuvvvusrpomkjhfdcbaaXAAAAAAAAAAAVZbcddddeefgghijkllkjihgfffedccbbbbbaXWYabaZYVPGECAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVaceeeeeffebZSAAAAWZbdeeedcccaYNMWYacddddeedcZSAAAAAAAAAAAORAAAAAAATYbdfhjlnoqqrstuvxyz0011223344567789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////rjiiijkllnoqqrsstuuvutsqonljigfeedbaXAAAA
AAAAAMYbdeffffgghiijklllkjihfedddcbaZZZZZZWPHQYZWSRIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOTDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQZbdcbbcddcbZNAAAAAXZbcddccbaaXAAATZbbbbccddbZAAAAAAAAAAAAAAAAAAAAAAUacegikmnopqrstvwxyzz001122334567789+/////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////phgghhijkmnopqqrssttutsrpnmkjihggedbaYWUAAAAADXZceghhhhiijjklmmljiigfdcbaaaZYTQNFAAAAAALOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMYXKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALXabaZZabaaaYNAAAAALWYaaaaZYYYTAAANZZYYZZabbaXAAAAAAAAAAAAAAAAAAAAAASacegiklmmnpqrtuv
wxxyyz0011233456789+/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////ofeeefgiklmnnoppqrrstutrqonmlkjihgedcbaZXXVSRXZbdfhijjjkkllmmmljihgfdcaZXXXVEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVZXKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAASYaZVSZYYXXUAAAAAAAANXXXWWNGDAAAAAUSAAOWYYZZMAAAAAAAAAJUPAAAAAAAALRXadfgiijklmnprstuvvwxxyyzz0123345679+/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////ndcbcdfhijklmmnoopqrsttsqponmmlkjhgfedcbbbaaZabcegijkllmmmnnmljihfedcaYQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWZXLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACSYYSGTTKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMVVAAAAAAAAAAYaZQAAAAPSUYZabdefghhiklnoqrstuuvvwwxxyz0123456789+////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////mbaZaceghijjkllmnopqrttsrqpponmlkjihgfeedddcccdefhjkmmnnooonmkihfecbZ
XRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGWZXLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASXOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAYaaWAAARYZaabbbbcdeeghjkmopqrrsttuuvwwxyz012345789++///////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////laYWYbcefghhijkklmopqrstssrqqpomlkjjihggfffeeffghiklnoopppomljhfecbZVMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWZZXLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXaaVAAAOZbbbaaZZaabcegijlnoppqrrsstuuvwxyz0134567899++////
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////lYVMXZacdfffghijklnopqrsttssrqponmlkkjiihhhgghhijklmopqqqonlkigecbZVFAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUZaZWMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANZaWAAALZbbZYWTSVXZbdfhjkmnnoopqqrsstuvwxz012356778899++///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////lXiFQWYacdddefghjkmnopqrrsstsrqpoonmllkkjjjiijjklmmnoqrqpnmkjhgdbZTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAZaaYTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHYZUAAAAYZZWMAAAANXZcegiklllmnnoppqrstuvxyz023456677889++//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////lXfAAOUZabbbcdegijllmoppqrrstsrrqpponnmllllkkklmnnopqrrqonljigedaXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAYbaXNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXYIAAAAMOMAAAAAAAAZbdfhjkkkklmmnopqrstvwxz0123455667789+//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////lXhA
ADQXYYYYabdfhijklmnoopqrstssrrqppoonnnmmmmnoopqqrrqpnmkigfdcaXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGXbaXNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFAAAAAAAAAAAAAAANYbdfgiiiiijklmnopqrtuvxyz1223345567789++///////////////////////////
/////////////////////////////////////////////////////////////////////////////////////////lXlAAAHPQQQRYacefghjkllmnopqrstttssrqqppooonnoopqqrssrqomljigdcaYWAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGYbaYNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAABXabdfggggghijkmnoprstvwyz011223345678899+++/////////////////////////////////////////////////////////////////////////////////////////////////////////////////lXlAAAAAAAAJTYacdeghijkkmnopqrsttutssrrqqqqpppqrrsttsqpnmkihfdaYQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGYbaXLAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOYabdfeeeefgijkmnpqrtuwxyzz0112234567788999++///////////////////////////////////////////////////////////////////////////////////////////////////////////////lXrAAAAAAAAAQWYabdefghijkmmnoprstuuuttssrrrrqrssttutrqonljhgecZTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOZaZSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATYacdcbbcdfhijlmoprsuvwxyyzz0123455667778899++/////////////////////////////////////////////////////////////////////////////////////////////////////////////lXsAAAAAAAAAJQTYaccdefhijklmnopr
suvvvuuttttssstuuuusrpomkigecbZQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKYZaYRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASYabaZZacdfhiklnpqstuvwwxyyz01234455566778899++//////////////////////////////////////////////
/////////////////////////////////////////////////////////////lXrAAAAAAAAAAELVZaabcdfghijlmnpqstuvvvvvuuuutuuvvutsqonljhfdbZXGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEYaaZVBAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AUZaZVVYacdfhjlmoqrstuuvwwxyz012233445566778889+//////////////////////////////////////////////////////////////////////////////////////////////////////////lYXEAAAAAAAAAAFQVWXZacdefhijlmoprstuuvvvvvuuuuuuttsrpomkjhfcaXPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAATZaZXIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANVYVMMVZacegikmnpqrsstuuvwxyz011223344556677889+/////////////////////////////////////////////////////////////////////////////////////////////////////////lZWGAAAAAAAAAAABKKOTZabcefhiklnpqrssttuvuuttsssssrrqpnlkigebZVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASZZVRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGQLAANVZbdfhjlnopqqrsstuvxyyzz00122233445567889+////////////////////////////////////////////////////////////////////////////////////////////////////////maWHAAAAAAAAAAAAAAAJUYZbcefhjlmoppqrrstttssrrrrrqqpoonljhfdb
YPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQZVFAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADQXacegikmnnopqqrstvwwxyyzz0011223344567889+//////////////////////////////////////////////////////////////////////
/////////////////////////////////maWHAAAAAAAAAAAAAAAAKRWZbcegiklmnoopqrsssrqqpppppoonmmljhfdbYKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAASZRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKUZbdfhjklmmnopqrtuv
vwwxxyyz00112234456789+///////////////////////////////////////////////////////////////////////////////////////////////////////maWJAAAAAAAAAAAAAAAAAANWZbdfhjkllmnopqrrqppooooonnmlkkjjhfdbXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKXZRAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEQYbdfhiijklmnoprsttuuvwwxxyyzz00123445679+///////////////////////////////////////////////////////////////////////////////////////////////////////maWJAAAAAAAAAAAAAAAAAAAPYaceghijkklmopqpponmmmmmmlkjjiihgecaXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAATWYZaXJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARYbdefgghijklnoqqrssttuvvwwxyyzz0123456789+//////////////////////////////////////////////////////////////////////////////////////////////////////maXOAAAAAAAAAAAAAAAAAAAGUZbdfgghijklnooonmllkkkkkjihhgggfdbZUAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPZaabaYPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQYacdddefgijkmnopqrrrsttuuvwwxxyz0123457899+////////////////////////////////////////////////////////////////////////////////////////////////
/////mbZTAAAAAAAAAAAAAAAAAAAAOYacdeefghjlmnnmlkkjiiiijihffedddcaXKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAELUacddbZUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOYZaaabcdfgiklmnopppqrrsstuuvwxxyz013456789+///
//////////////////////////////////////////////////////////////////////////////////////////////////ncZVAAAAAAAAAAAAAAAAAAAABSYabbcdegikmnmkjjihgggghhfdccbbbbZUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOYYZbdfecaYJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHSWXXYZabdfhijklmnooopqqrsstuvwwxy012346678+/////////////////////////////////////////////////////////////////////////////////////////////////////ncZUCAAAAAAAAAAAAAAAAAAAAKWYZZabdfhjklljihgfeeeeffecaZYZZZYQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAUYabcdegfdaXIAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAELPQSVYaceghijkllmmnnoppqrstuvwxyz023456789+////////////////////////////////////////////////////////////////////////////////////////////////////mbZUFAAAAAAAAAAAAAAAAAAAAAPTTUXacegijjkigfedcccccddbZWSSRSQCAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJUZacdefggfdaWLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHTYbcefgijjkkklmmnopprstuvwxz012345689+////////////////////////////////////////////////////////////////////////////////////////////////////maYQAAAAAAAAAAAAAAAAAAA
AAAAACLVZcefghiihgdcbaaaaabbaYQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALWXZacdfghhgfdbYQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANXZacdfghhiijjkllmnoprstuvxyz013456789+/////////////////////////////
//////////////////////////////////////////////////////////////////////maWJAAAAAAAAAAAAAAAAAAAAAAAAAIVZcddefghhfdaYWWWXXZYXXOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMWZabcdfgiihgecaYQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAADRWYabdeffgghhijklmnoprstvwyz012346789+///////////////////////////////////////////////////////////////////////////////////////////////////lZWJAAAAAAAAAAAAAAAAAAAAAAAAAHVZbbbcdefgecZVNMMNRVUTRJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALXZbdeefghhhgfdbZVKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALTYabcddeeffghijlmnoqrtuwxyz02345678+///////////////////////////////////////////////////////////////////////////////////////////////////lYWFAAAAAAAAAAAAAAAAAAAAAAAAAHVYZYYZbddeecZUIAAAJLMLIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAOYacefgggggfedbZWPAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFTXZaabbccdefhijlmoprsuvwxz012356789///////////////////////////////////////////////////////////////////////////////////////////////////kXlAAAAAAAAAAAAAAAAAAAAAAAAAAAQWVQSXZabddcZVJAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMYacdfffedddcbaYUIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIQVXXYZaabcefhiklnpqstuvxyz12345689/////////////////////////////////////////////////////////
//////////////////////////////////////////jorAAAAAAAAAAAAAAAAAAAAAAAAAAAANIAKVWYabdcZVMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACTYacdddcbbbaYXUNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAINNSWWXZbcefhjlmoqrstvwxz01245679///////////////////////////////////////////////////////////////////////////////////////////////////kxnAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKNRXZbbZVNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHTYaccbZYZYXVQKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHMMQWZbcegiklnpqrtuwxy01234578///////////////////////////////////////////////////////////////////////////////////////////////////p1jAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJRXYaZVMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAHUYbbZXTTTPLHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGPWZbdfhjlmoprsuvwyz0134568///////////////////////////////////////////////////////////////////////////////////////////////////jtsAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJQUYYVMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFKOIAAMXZZXRCAEBAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGQXacegiklnoqstuwxy0123468/////////////////////////////////////////////////////////////////////////////////////
//////////////jtpAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEMTWSKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKSWXUSNRYYWQKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJVZbeghjkmoprsuvx
yz023457///////////////////////////////////////////////////////////////////////////////////////////////////jtfAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKNKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFQXZaZYXXYVOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJJKKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACSYadegiklnpqstvwxz012457///////////////////////////////////////////////////////////////////////////////////////////////////jtiAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEOQRQQVYbcaZZYXSBAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKOOOOOOQRSSROAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIQPPUVRQQOJAAAAAAAAAAAAAAAAAAAAAAAAAAALWZbdfhjlmoqrtuvxyz12346///////////////////////////////////////////////////////////////////////////////////////////////////jvuAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAMZXUOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARWYYXXZaccaYXWRMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMTSSSSSSSTTTSRLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEGGIMQVYYYZZYYYXUTOAAAAAAAAAAAAAAAAAAAAAAAAACSYacegikmnprsuvwyz01346///////////////////////////////////////////////////////////////////////////////////////////////////s3wAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPaaaZKAAAAAAAAIQRMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHUZabbbbcdbZTPNGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIVVUUUUTTTTTTTSQKAAAADAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIGAAAAISUVVVWXZabbbbbbbaZYXPLLGAAAAAADOTMAAAAAAAAAAAAKTZbdfhjlnoqstuwxy01236////////////////////
///////////////////////////////////////////////////////////////////////////////v4oAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAYaccaYTAAAAAAAXZZYOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIVZcddddeecZXSIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALWVUUUUUUUUUVUTSQAAHOQOAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGNVVO
MMRVYZZZZZabcdddddddcbbZXWWTOOLAALVXXRBAAAAAAAAAAAOTZbdfhjlnoqstuwxy01236///////////////////////////////////////////////////////////////////////////////////////////////////v4oAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVXXXXYabddcaZYXXVIAAYabaXMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIVZcefffgfdbZWNAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAALWWUUVVVUUVVVUUSRJMQRSRPGAAAAFAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHOQPTXYYYXXYZabccccddefffffffeecbaaZYYXUIHVYaZXSLAAAAAAAAAOXYacegikmnprsuvwyz01346///////////////////////////////////////////////////////////////////////////////////////////////////54oAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWYYYYZZWAAAAAAAAAUZaaaabcdffedbbaaaZZZabdcaYYWFAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIVZbefghhfdcaXSAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKWWUUVVVWWXWVVUTRQRSTTSRQQPPPQQKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHUYYYZabbaaabbcdeeeefgghhhhhhhhfedcccbaZXQQXabbZZVRSSRSSTTTXZacdfhjlmoqrtuvxyz12346///////////////////////////////////////////////////////////////////////////////////////////////////64kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVZabbbbaZKAAAAAAAAYacddddefghgfedddcbbbcdedcbaZWDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGTYbcdfhhfcbZXQCAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARVUUUVVWXXXWUUTTSSTUUTSSSSSSSRQNJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARXabbbcddddddeefgggghiijjjjjjjihgffeedcbZXXZbddcaZZZZZZZZZZabcefgiklnpqstvwxz012457////////////////////////////////////////////////
///////////////////////////////////////////////////64jAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKZbcddddcaZAAAAAAIYaceffffghiiihgfffedddefgfedcbZWEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPWZaceggebZWSMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQTTUUVVWXXXVUUTTUUVVUUTTUTUTTSTURNMNMIAAAAAAAAAAAAAAAAAAAAAADOWZbdddeffffffghhiiiijjklllllllkjihhggf
edbaabdefedcbbbbbbbbbcdeghijkmoprsuvxyz023457///////////////////////////////////////////////////////////////////////////////////////////////////64ZAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJXaceffffdcaZSLRYaabcdfghhhijkkjjihhhgfffghihgfedbZWIAAAAAAAAAAAAATWVMAAAAAAAAAAAAAAAAAAAAAJQVZbeffdbYSMHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQSTUUV
VXXXWWVUUUVVVVVUUUVVUUUWYYXXXXWOAAAAAAAAAAAAAAAAAAAAMUYZaceffghhhhhhiijkkkkllmnnnnnnmmlkjjiihgedccdegggfeddddddddeefghijklnoqstuwxy0123468///////////////////////////////////////////////////////////////////////////////////////////////////64gAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHLNMAAPWabdfhhhgfdcbbaabccdefgijjjkllmlkkjjjihhhijkjihgecbZWRPONKIAAAAAQVYaZXTLFAAAAAAA
AAAAAAAAAAAGOWZbeffdbYRHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQSSRAAAAAAAAAAAAAAAAAAAAAAAAAAAAQSTTUVWXXXWVVUWWWWWVVWVVVVUVXZaaaaaZUAAAAAAAFGAAAAAAAAAALWZabcefhhijjjjjjkklmmmmmnoooppooonnmlkkjihgfeefghiihggggggggggghijklmnoprsuvwyz0134568///////////////////////////////////////////////////////////////////////////////////////////////////64uAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAOXYYYZWWYabdegijjihfedddddeefghijkllmmnnnmlllkkjjjklllkihgedbZYZZZYYVTTTVYZabbZYWSKGAAAAAAAAAAAAAAAAIQXacegfdbYRDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARYYYXRAAAAAAAAAAAAAAAAAAAAAAAAAAAAOSTUVVXXXXVVVWXXXXXXXXXWWWXZbcdddcaYQBAAAANUVPCAAAAAAAATZbcdefhijklllllllmnnnnnoppqqqqqqqpoonmmlkjihgghijkjjiiiiiiiiiiijkklmnopqrtuwxy01234578////////////////////////////////////////////////////////////////////////////
///////////////////////64pAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAKPMAQYabbbbaabcdeghjkkjihgffffggghijjklmnnoppponnmmmlllmmnmlkihgedcbbbbbaaZZZZabcddcaZYWSKAAAAAAAAAAAAAAAJQXacegfdbYRGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJWZbaZUAAAAAAAAAAAAAAAAAAAAAAAAAAAAGRTUVVXXYXXXXXXYYXYXXXXWXYabdefffdbaYWWVWWXYZXWUQQAAAAAWacefghijlmmnmmmmnooppppqqrrrssrrrqqpoonmllkjiijkllllkjjjjjjjjjkllmnop
qqrstvwxz01245679///////////////////////////////////////////////////////////////////////////////////////////////////w4oAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMUXXYYXXYabddddccdefghjklllkjihhhhiiijkklmnoopqqrqppooonnnnnoonmlkihgfeedddddcccccddeffedbaZXQEAAAAAAAAAAAAAAHPWZbeffdbYSHAAAAAAAAAAAAAAAAAAAAAAAAAAAAALVZbccZUAAAAAAAAAAAAAAAAAAAAAAAAAAAAPSTUVWXXabaaZaabbaZZZZZYYZbdfhhh
gedbaaaaaaabbaZZYXQAAAGWacegijklmnooooooppqqqqrrsstttttttsrrqpponmmlkklmmnnmmlllllllllmmnoopqrsttuvxyz12345689///////////////////////////////////////////////////////////////////////////////////////////////////v4fAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGVYaaabaabcdffgfeefghijklmnmmlkjjjjjkkllmnoopqqrsssrqqqpppoopqqpnmlkjihgggggffeeeeefgghhgfecbYUJAAAAAAAAAAAAAAAMSYbdffdbYRIAAAA
AAAAAAAAAAAAAAAAAAAAAAHLRVZacdcaWNAAAAAAAAAAAAAAAAAAAAAAAAAAHSVUVVWXYbeedddeeeedddddcccdfijjjhgeddccccccddccbaaXTKALWacegiklmnopqqqqqqrsssssttuuuuuuuuttsrrqpponnmmnnopponnnnnnnnnnnoppqrrstuvvwxz012356789///////////////////////////////////////////////////////////////////////////////////////////////////v4mAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGONNSUVYacddddddefghihgghijkllmooonmmlll
llmmmnoppqqrsttutssrrrrqqqrrrqpnmlkkjiiiiihhggggghiijiihgecaXOAAAAAAAAAAAAAAAKSYbdffdbYSIAAAAAAAAAAAAAAAAAAAAAAAAGOTVYZacdedbZXUSMAAAAAAAAAAAAAAAAAAAAAAASWXWWWXXZdfhhhhhiihggggggghhjllkkjhggfeeeeeefffedcbaYTNSYbdfhjlmopprrrrrrsstttttuuvwwwwwwvvuutssrqqpoooopqqqqpppppppppppqqrssttuvwwxyz02345678+///////////////////////////////////////////////////////////////////////////////////////////////////v4qAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAHQWWWYZZabdefffffghijjjiijkllmnopqpponnmmmnnooppqrrsttuvvvuttttssrssssrqponmllkjjjjjjiiiiijjklkjihfdbYUGAAAAAAAAAAAAAAJSYbdffdbYSHAAAAAAAAAAAAAAAAAAAAAAANVXZZabcdfgedbaZYUGAAAAAAAAAAAAAAAAAAAAAHWZaZYXXYaehlooopqrpnmmnoooononnmlkjiihgggggghhhgfedcaYWYacegiklnpqrsstttttuuvvvvvwwxxxxxxxwwvuutssrrqppqrrssrrqqqqqqqqqrrsstuuvvwxyyz012346789+///////////
////////////////////////////////////////////////////////////////////////////////////////v4kAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIPSSWZaaabccdeghhhhhijkkllkklmmnoopqrrqqpoooopppqqrssttuvvwwwvvuuuutttuutsrqpoonmmllllllkkkkkllmmmljigebZVIAAAAAAAAAAAAAAIRYbdffdbYSHAAAAAAAAAAAAAAAAAAAAAAAUYabcddefhhgedcbaXOAAAAAAAAAAAAAAAAAAAAAOXacbaaZZcfiqsssttttssssssrqqppoommlkjjiiiiiijjjihgfdbaaacdfhj
kmoprstuuuuuvvwwwwwxxyyyyyyyyxxwwvuuttsrrrrsttttsssssssssssttuuvwwxxyzz0113456789+///////////////////////////////////////////////////////////////////////////////////////////////////v4dAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPUXYYZbccdeeefghijjjjkllmnnmmnnoppqrrsssrrqqqqqrrrsstuuvvwxxyxxwwvvvuuuvvutsrrqpponnnnnnmmmmmmmnoonmkigecZVJAAAAAAAAAAAAAAHRYbdffdbYSIAAAAAAAAAAAAAAAAAAAAAAAUZbdefggh
iihgfedbZVOAAAAAAAAAAAAAAAAAAAOXZbdddccdfinstttuvvuuttttttsrrqqponnmllkkkkkkllkkjigeddcdefgijlnpqstuvvvvvwxxxyyyyzz000000zzyxxwwvvuttssttuvvuttttttttttuuvvwwxyyzz00122345689+////////////////////////////////////////////////////////////////////////////////////////////////////v4qAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANXYabbcceefggghijkllllmmnoooooopqqrssttuttssrrrsssttuuvwwxxyyzzyxxxxwwwwww
vuttssrqqpppppoonnnnnopppnmkigecZUJAAACGGEAAACGIMMSYbdffdbYSIAAAAAAAAAAAAAAAAAAAAAAAVZceghiijkkjihgecbZVNAAAAAAAAAAAAAAAAAMWZbdegfeehjortuvvvwwwvvvvvuuttssrqqpoonmmmmmmmnnmlkjhggfefghijkmoprsuvwxxxxxyyzzzzz0011111100zzyyxxwvvuuuuvvwwvvvvvvvvvvvvvwxxyyzz0011234456789+////////////////////////////////////////////////////////////////////////////////////////////////////v4tAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAPYacddeffghiiijkllmmmnnoppqqppqrrsstuuvvvuutttttuuuvvwwxyyzz000zzyyyyxxxxxwvvuutssrrqqqqqqpppppqqponlkigecZULAAAHKKIDAAHMQUVXZcegfdbYSHAAAAAAAAAAAAAAAAAAAAAAIWZcegijkllllkjhfecaZWOAAAAAAAAASUJAANVXZbdeghjihlpqstvwwxxyxwwwwwwvvuutssrrqppoooooooooonlkjiihghijjklnoqrtuwxyyyyzz000001122222222100zzyyxxwwvvwwxxxxwwwwwwwwwwwxxyyz001122334556678+/////////////////////////////////////////
////////////////////////////////////////////////////////////v4oAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPYbdffghhijkkklmmnoooopqqrrrrrrsttuuvwwwwwvuuuuvvvwwxxyyzz00111000zzzyyyyyxxwwvuuttssssssrrqqqrrqpnmkjigecaWPICFJKKFAAAJTXZaabdfgfdbYSHAAAAAAAAAAAAAAAAAAAAAARYadfhjlmnnnmlkihfecbZYUIAAAAAOTYZWPOWZabdeghikmnoqrtuvxyyzzyyxxxxxxwwvuuttsrrqqppppppqqpommlkjjijkklmnopqstvwyzzzz0011111223333333
3221100zzyyxwwxyyzzyyxxxxxxxxxyyzz00112233445567789+/////////////////////////////////////////////////////////////////////////////////////////////////////w4pAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQYbdfhijjkllmmnnoppqqqqrssttssttuvvwwxxyxxwwvvvwwwxxyzz001122222111100000zzyyxwwvvuuttttttsssssrqonljihfedaYTLJJKLIAAAAMTYbccdeghfdbYTLJFAAAAAAAAAAAAAAAAAAANVZbdfhjlnoppomljihfecbaZVLAANSXYaaZWXZ
bcdeghiklmoprstvwxyz000zzzzzyyxxwwvvuutssrrrrrrrrrqponnmllkllmnoopqrtuvxyz0111222333334445544433221100zzyyyyzz00zzzzzzzzzzzzz0112233344556678899+/////////////////////////////////////////////////////////////////////////////////////////////////////64qAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARYbdfhjklmmnnoopqqrrrrsttuuuuuuvvwxxyyzzzyyxxxxxyyyzz0011223343322221111100zzyyxxwvvvvvvuuutttsrpomkih
fdcbaYSMLLKJAAAAAISYbdefghhgebZWUTMAAAAAAAAAAAAAAAAAAAKUYacegikmopqonmljihfedcaZWSRXZabccbZZbcefghiklmnpqstuvwyz0111000000zzyyxxwvvuuttsssssstsrqqpoonmmmnoppqqrstvwxz01222334444455566665554433221100zz00111100000000000112233445566677889++//////////////////////////////////////////////////////////////////////////////////////////////////////vzuKAAAAAAAKMNNNONMAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACTZbdfhjln
nopppqrrssttttuvvwwvvwwxxyyzz000zzyyyyzzzz001123334455443333222221100zyyxxwwwwwwvvvutsqonljhfdcaZYWPLLKGAAAAAAARYbdfhijihfcbaZYSHAAAAAAAAAAAAAAAAAAALVZbdgijlnpqponmljihgfdcaZYXZbcdeedccdefhijklmnpqrsuvwxy0122221111110zzyyxxwwvvuuuuuuuutssrrqppoooppqrrsttuvxyz02334445555566777777665544332211001122221111111111122334455667788999+////////////////////////////////////////////////////////////////////////
////////////////////////////////jXXWSRRRRQRWWWXXXXWRMAAADKKLLLLLKKKJIHHILKAFOHAAAAANWZcegikmnpqqqrrsttuuuuvvwxxxwwxyyzz001121100zzz000112233445566655444433333221100zzyyxxxxxxwvusrpomkjhfcaYVUSMLKJAAAAAAAKUZbdfhjkjhfedcbZTLFAAAAAAAAAAADOPPIAAGSYadfhjlmoqqponmlkjigfedbbabdefggfeefghijlmmnpqrstuwxyz0133332222221100zzyyxxwvvvvvvvvuuttsrrqqpqqrssttuvvwxy0123455666666778888887766555443322223343332222222
22334455666778899+++/////////////////////////////////////////////////////////////////////////////////////////////////////////laaZYYYYYYYZaaaaaaZYWTSMOTUTTUUUTUUTTSTTUVSUYUTSSSSUYbdfhjlmoqrsssttuvvvvwwxxyyyyyyzz0011223221111111222334455667776655555444433322110zzzzzzyxwvtsqpnmkigecZVNKMNMQMCAAAAAAOXacegiklkihgfecZXTSSPHDADGGLQSUXYYVSPQVYadfhjlmoqrrponmlkjihgfedcdeghiihgghiijlmnopqrstuvwyyz1234444333
33221100zzyyxxwwwwwwwwvvuutssrrrsstuuvvwxxyz0134566777778889999998877766554433334455443333333334455667788899++////////////////////////////////////////////////////////////////////////////////////////////////////////////mdcbbbbbbbbccddddccaZZYWWYZZZZZZZZZZZZZZZZZZZZZZZZZZacegiklnpqsttuuvvwxxxxyyzz00zz0011223344433222223334455566778887776666666554433221100000zxwvtsqpnlkigebZUMSVVVXUMEGJKLLQXadfhjlmlk
jihfdbZZZZXUTUVVVWYZZaaaZYXXZabdgijlnpqsrrpponmkjiihgfffghikjjiijkklmnopqrstuvwxyz0124555555554433221100zzyyyyyyyyxxwvvuuttsttuuvwwxxyyz0123456788888999++++++99988776655444455665555555555555667788999++//////////////////////////////////////////////////////////////////////////////////////////////////////////////ofeedddddddeffffffedcbaZabbbbbbbbbbbbbbbccbbccbbbbbbcdfhjkmoprsuvvwwxxyyyyzz0011001122334
455544333334445566778889999888777777665544332211110zywvusrpomkigecaYWYZZZZYWSTWWWVWZbdgijlnmlljigedcbbbaZZZZZZaabbcdcbbaabcdegikmoprsssrqponmlkjjihhhijklllkkllmnnoprrstuvwxyz0123456666666554433221100zzzzzzzzyyxxwwvvuuuvvwwxyyzz001224567899999+++//////+++99887776655667776666666666667778899+++////////////////////////////////////////////////////////////////////////////////////////////////////////////
////phggfffffffghhhhhggfeddccdddddddddddddddeedeeedddddeefgiklnoqstuwwxyyzzzz001122222233445556665554445555667788999++++9999888887766655443322210yxwutrqonljhfdbaaabccbbZYYaaaaabcegikmnonmkihgfedddccccccccddeefeedccdefghjlnoqrtttsrqponnmlkkjjjklmmnmmmmnoopqrstuuvwxyzz0234567777777665554433221100000000zzyyxxwvvwwxxyyzz001122345678+++++////////////++9988877667788887777777777788999++//////////////////
/////////////////////////////////////////////////////////////////////////////////////////////////qjiihhhhhhhijjjjjiihgffeefgggggggggggggggggggggggggghhijkmoprsuvwyyzz0011112233333344556677777665556667778899++/////++++999998887766554433310zywvtsqpnmkigeddcdeeeedcbbcccccdefhjlnoponljiihgggfeeeeeeeeffgghhgfeefghijkmnprsuvutsrqqpoonmllklmnnooonnoppqrrstuvwwxyz00123456788888887766554433222222221100zzyy
xxwxxyzz001122334456789+//////////////////+++9988778899998888888888899+++/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////rlkkjjjjjjjkkllllkkjihhgghiiiiiiiiiiiiiiiiiiiiiiiiiiijkllnoqrtuwxyz0112222334444444556677888887766677788999++///////////+++++9998877665554321zyxvutrqomljhggfefggggfeddeeeeffghikmnpqpnmlkkjiiihgggggggghhiijiihgg
hijkllmoqrtuvvuttsrqqpponmmnoopqqqppqqrrsttuvwxxyzz01234567899999998877665544333333333221100zzyyyzz00112233445567789+/////////////////////++998899++++99999999999++////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////422222222222222222222211112222222222222222222222222222223334455566777888888889999999999+++++++++++++++++++///////////
//////////+++++9999988877665544433222111111111110111111111222334333222222211111111112222221111222233344555555544444333333334444444444555556666777788899++++///++++++999999888888888888777776677777788888999999+++/////////////////////////++++//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////]],
}
]=] },
{ place = "ReplicatedStorage", name = "SeaShoreData", class = "ModuleScript", old = 705763945, source = [=[
--!strict
-- Purpose: distance to the shore per 200 studs (sea positive) (generated by roblox/sea/tools/make_sea_field.py, do not edit).
-- Dependencies: none. Public: the table below; SeaField decodes Text (two characters v per cell: distance = v * 2 - 400).
return {
	Cell = 200,
	X0 = -24600,
	Z0 = -18800,
	Width = 246,
	Height = 188,
	Text = [[
/////////////////////////////////////////////////////j+O857l6S5A3v2g1R0Dy3xswjvbuVtRsPrPqRpVobnkmwmAlSkokBjfjAiniSiCh3hwhvhxh4iFiWirjDjHi1ikiXiPiIiDh7hvhohlhkhmhth4iIidi2jSjvkPkylWlulek7kaj8jgjGixihiViPiNiRiZini5jQjrkJknlDlalrl3l2lrljlflclXlVlUlVlXlelql5mKmYmnm6nRnsoGoSoSoSoToInpnImrmQlulIkkkFjrjUjDi2iuiriniXh+hnhVhIhAg9g/hHhThlh7iTidiLhthSg7gqgegXgUgMf+fzfufsfsfsfsftfvf3gEgWguhKhriOisjEjfj/kilKl2
mlnVoIo9p1qvrqsitcuXvVwVxXybzg0n1v254E5Q6d7s87+L/c//////////////////////////////////////////////////////////////////////////////////////////////+29g8K615h4O281r0bzMx+wxvnudtWsQrMqLpLoOnTmalkkykDjXiviLhshRg7gqgegYgWgZgggtg/hWhuhxhehMg/g3gwgqgjgXgPgMgMgOgVgggxhHhhh9iai8jgkEkdkNjpjGioiLhwhahJg9g2g1g5hBhQhjh7iXi0jSjukDkTkgkfkTkLkHkDj/j8j8j8j/kGkSkikzlBlQlkl7mXmxm6m6m6m7mzmXl1lWk7kcj2jRixiVh+hrhehWhShQ
hCgogQf9fwfoflfnfvf8gOglg9hHg3gZf8flfTfGe/e7e1enebeVeUeUeUeUeUeXefetfAfYf2gYg7hWhuiLisjRj6kolXmJm8nzotpoqhrasVtSuRvTwWxbyizq001+3L4Y5n628G9X+p/8///////////////////////////////////////////////////////////////////////////////////////////d+F8u7X6B4s3X2D0xzfyPw/vxultasQrIqDo/n+m/mClIkQjbiqh9hTgugMfwfZfHe7e0eze1e9fLfdf1gOgRf9fqfcfTfMfHfAe0esepeoeqexe+fPfngBgdg8hfiDiojDiyiMhohIgrgQf5fnfafTfRfVfeftgBgag3
hVhziNihixi+i8iwinijigibiYiYiYibijivjAjRjejukCkbk4lQlWlWlWlXlUk5kWj3jbi/iah0hSg1gcgJf7fyfvfsfhfIevebeNeEeBeDeMeZetfFfcflfZe6eceDdwdjdbdYdSdEc4cycwcwcwcwcwc0c8dLdfd5eYe8fdf1gOgshPh2ihjQkAkzlpmhncoWpPqJrFsEtGuJvOwVxdymzy0+2M3b4q577M8e9x/F//////////////////////////////////////////////////////////////////////////////////////////+v9W7+6m5O342i1Nz5ymxUwDuztlsYrMqDo7n1mylxkzj3i9iGhTgkf4fQeueQd4dldYdQdPdR
dadod8eVevexebeHd5dvdodjdddRdIdFdEdHdOdbdueGehe+fegBgmhNhphXgwgKfpfLeveXeEd3dvdtdxd7eLege6fYf2gTgsg/hOhchahNhDg/g8g3g0g0g0g4g/hMhehuh7iMihi7jZjvjyjyjyj0jzjci5iXh7hgg+gXfzfVe7eneYePeLeJd/dodOc5cpcgcdcgcoc3dLdld6eCd6dcc8cicOb/b3b0bvbhbUbObMbMbMbMbMbQbZbob+cZc6dfd9eUeufOfygbhIh4iqjekWlQmLnEn9o5p4q4r8tBuHvPwZxlyxz/1O2e3v5B6T7n87+Q/m//////////////////////////////////////////////////////////////////////
/////////////////e+D8p7Q534e3G1v0ZzDxvwbvIt3snrYqLo/n1mulokljkinhrgyf9fLeed0dPcwcWcCb0btbrbub3cGcbc2dQdRc6clcWcMcFb/b5bubkbhbgbjbqb4cMcmdBdfeAekfJfygQf+fUeteLdsdPc2chcTcLcJcOcYcpc/dbd4eXezfKfcfrf6f3fqfgfbfYfTfQfQfQfUfcfqf7gLgYgqhAhch6iNiOiOiOiQiSiAhcg5gbgAfie7eVd1dadEc1crcnclcecIbtbWbGa8a5a8bFbVbqcEcYcfcab+bdbBaracaTaQaMZ+ZxZqZoZoZoZoZoZsZ2aGada6bdcBccczdPdweWfBfwghhUiLjFkAk5lymtnrorpuqzr6tCuMvYwl
xzzC0T1k224J5c6x8H9d+0//////////////////////////////////////////////////////////////////////////////////////+19a7/6k5K3w2X0/znyQw6vluQs9rrqbpMn+mylokgjbiYhYgafgeod0dEcZbybQa1agaRaJaHaKaTaka6bWbybybabDayaoahabaWaLaBZ9Z8Z/aHaWarbGbhcAcjdHdueZe3eld6dRcscMbvbVa/awanalaqa1bHbfb7cZc4dSdpd5eJeYeVeGd8d3d0dvdsdsdtdwd5eHeZeoe1fIfgf9gbgrgrgqgqgsgwgjf/fbe7egeEdfc4cWb5bibSbHbDbBa7aoaMZ1ZjZZZVZYZiZzaKaka1a8a7ah
Z+ZhZJY5YwYsYpYcYOYGYEYEYEYEYFYIYTYkY9ZcaBaja7bTbwcTc8dpeZfLgAg5h0iujmkhlemenhomptq1r/tLuYvnw2yHzY0r1+3S4o5+7U8s+E/c///////////////////////////////////////////////////////////////////////////////////s+P8z7W574f3E1q0Qy3xfwIuxtbsGqypgoPm/lxkljbiThOgLfLePdUcebsa+aVZyZUY+YuYlYjYmYwZCZaZ3aUaTZ5ZhZPZEY9Y4YzYoYdYZYYYbYkY0ZLZlaCaibFbqcTdAdhdNcgb1bPataPZ0ZdZNZEZBZGZSZlZ/aca6bYbxcHcXcnc3czcjcYcTcQcLcIcIcJcM
cWclc3dEdTdmd/eee8fIfHfGfGfIfNfFejd9dbc/cmcEbca3aZaAZvZjZfZdZYZIYsYTYAX1XxX0X/YRYpZEZSZYZbZEYgYBXoXWXMXIXFW5WqWiWgWgWgWgWhWlWwXDXdX/YlZEZZZyaSa3bicRdCd2eufpgjhbiVjSkRlUmYnfoopyq+sMtauqv7xNygz01J2f315M6k799W+v///////////////////////////////////////////////////////////////////////////////////J9r8N6w5U332b1AzlyLwxvYuAsorSp8oonVmDkzjkiYhOgGfAd+c/cDbKaVZlY5YUX0XcXLXBW/XDXOXgX6YZY3Y2YZYAXtXhXZXUXQXFW5W1
W0W3XBXSXqYFYjZEZoaPa6bqcLb2bHaaZyZOYwYTX7XqXgXeXjXwYEYfY8ZbZ4aQala0bFbVbRbBa1avataoakakalapaybDbUbhbwcFcgdAdddldjdididkdqdldHcgb9bfbGaoaAZaY5YfYMYAX7X6X1XoXNWyWeWSWNWRWcWvXKXjXuX1X6XoXDWhWGVzVoVkViVXVHU/U8U8U8U8U9VBVNViV+WiXIXjX4YTY0ZcaJa6bscjddeYfRgJhFiEjGkLlSmanloxp/rOsftwvCwWxqzA0W1t3F4d527P8p+C/c////////////////////////////////////////////////////////////////////////////////+o9J7r6N4v3S110Yy8
xgwFurtRr4qgpJnzmelKj4inhYgLfAd4czbxazZ3Y/YMXfW2WVV6VoVeVbVfVrV/WaW8XcXZW6WeWKV9V2VwVsViVWVRVQVUVeVwWKWlXEXnYLY0ZiaUa4ahZvZAYWXwXQWzWaWHV8V6V/WNWjW/XdX8YXYvZDZRZjZ1ZvZeZRZLZJZEZAZAZBZFZPZgZyZ+aOakbBbib+cCb/b+b+cBcGcFbsbEafZ/ZlZLYmX9XaW+WpWcWXWWWSWHVuVRU7UuUpUtU6VOVqWBWLWRWZWLVnVCUlURUFUAT/T1TkTbTYTYTYTYTZTeTrUBUgVHVrWBWXW0XYYCYyZjaYbRcNdGd+e5f4g5h+jEkNlYmknzpCqTrls4uMvhw3yOzl0+2W3w5J6i789W+w//////
/////////////////////////////////////////////////////////////////////////o+J8p7K5s4N2v1RzzyWw5vduBsmrMpyoZnBlqkUjAhsgbfLd+czbramZlYnXsW2WFVaU2UZUFT6T3T7UIUeU8VfWBV9VcU+UoUaUSUMUJT/TyTtTsTwT7UPUqVGVmWKWvXaYMZBZnZOYZXoW7WTVxVTU5UkUZUWUcUrVDVgV+WdW2XOXgXuYCYUYOX7XuXnXlXgXdXcXdXhXtX/YPYbYsZEZiaFafafabaaaaadajajaPZpZBYfYEXsXLWhV8VdVHU5UzUyUuUlUPTxTZTLTGTKTXTuULUfUnUuU4UvULTlTFSuShSdSbSSSCR3R0R0R0R0R1R6
SJSiTDTsUMUgU3VWV9WqXaYOZGaBa7bzctdresfwg3iAjLkYlnm3oIpaqtsCtYuuwGxey30Q1p3D4c527Q8r+G/h/////////////////////////////////////////////////////////////////////////////M9s8M6s5M3t2O0vzRxzwVu3tar+qipHnsmSk5jiiLg2fiePc/bxamZeYZXYWbVhUtT/TYS5SjSWSTSYSmS+TeUEUoUjT/TeTGS3SuSoSmSdSPSJSISMSZSvTKTnUJUtVVWDW3XwYXX9XFWQVhU3UST0TYTCS1SyS5TKTjUAUfU9VVVtV+WMWhW0WuWZWKWEWBV8V5V4V5V+WKWdWsW4XKXkYEYpY/Y7Y3Y2Y2Y5ZAZA
YxYPXlXBWjWMVwVHUeT9TlTWTPTOTLTDSxSRR3RnRiRmR1SOSrS8TETLTXTSSwSIRlRMQ+Q5Q3QwQfQTQQQQQQQQQRQXQnRDRoSRSrS+TXT5UjVSWEW6X1YwZoahbecfdjeqfzg+iLjakrl8nPojp5rPsmt+vXwwyKzj092X3x5L6m8C9e+6////////////////////////////////////////////////////////////////////////////+y9R7x6Q4w3Q1w0QyxxSvzuVs3rZp8ofnDlnkNizhagCesdXcEazZlYZXQWMVLUPTXSmR7RZRAQzQvQ1RFReSBSqTQTKSjR/RkRTRLRFRDQ6QsQlQkQpQ3RORqSISrTQT7UtVlWgXHWuV0U7
UITbS1SUR4RgRSRORWRoSDShTBTdT1UMUbUpVAVVVNU3UnUgUeUZUVUUUVUaUoU7VJVWVpWFWoXNXfXYXTXSXSXVXdXdXSW1WKVjVDUrUTTtTCSeSDRyRrRqRnRgRSQzQWQEP+QDQUQvRMRZRgRnR2R3RVQsQHPrPaPVPUPOO9OwOsOsOsOsOtO0PGPlQOQ1RKRcR4SeTLT7UwVpWlXeYWZSaSbWccdmexf/hOifjxlFmanwpHqfr4tRuqwExdy30R1s3H4i5/7b84+V/z/////////////////////////////////////////////////////////////////////////8+b857Y534W211Uz0yUw0vUt1sWq3pZn6mdlAjkiIgtfTd7cjbNZ5
YnXYWMVDT/S/SEROQgP6PfPPPLPSPjQAQlRRR5RzRIQhQDPwPnPhPfPYPJPBPBPFPVPuQKQqROR1SkTaUVVOV0VhUlToSySCRYQ1QYP+PuPrPzQIQkRCRjR8SUSrS4TITgT2TtTVTES8S6S1SxSwSxS3TFTZTmTzUIUmVMVyV+V1VvVuVuVxV5V6VwVaUwUGTkTKS1SURnRAQiQPQHQGQEP9PzPVO2OhOaOgOzPRPsP2P8QEQVQcP8PROpOKN3NxNwNsNbNMNININININJNRNmOJO1PYPoP8QbRERzSmTeUaVUWLXGYFZIaPbYckdzfDgUhni7kRlom/oYpxrLskt+vXwyyMzn1D2g385Z638V9z/R//////////////////////////////////
///////////////////////////////////////o+G8k7C5g3+2d08zbx6wZu4tYr4qYo5nal7kci/hhgFepdOb0abZEXvWcVMT/S2RyQzP5PHOdN+NsNoNvODOiPKP6QlQePwPEOiOOOEN9N8N3NmNdNdNiN0OOOrPNPyQcRPSJTET4UfUWTZSYRdQpP8PXO4OdOLOHOROnPEPkQEQbQ0RJRVRmSBSXSMR0RhRYRWRRRNRMRNRTRkR3SDSRSoTJTxUXUdURULUKUKUOUWUXUOT+TYSrSFRoRUQ5QOPjPCOtOkOiOgOaOTN5NWM/M3M9NTN0OLOSOZOhO1PBOkN2NNMqMUMNMMMJL6LpLkLkLkLkLlLvMIMwNeN4OFOcO/PrQcRSSOTJUAU6V4W7
YCZLaYbnc3eJfdgyiIjgk5mSnrpEqer4tSutwIxkzB0d173Z436V709T+y/////////////////////////////////////////////////////////////////////////W9z8R6v5M3q2I0mzExiwBufs+rdp9ocm8lcj9idg/fgeDcmbJZuYUW8VlURTARyQpPlOnNwNBMeMJMEMMMjNGNyOlPSPJOZNpNDMrMgMZMZMWMEL6L5L/MTMuNMNwOWPGP+Q6RwSgTKTLSRRMQMPTOiN5NYM8MoMjMvNINlOGOjO6PVPnPyQFQjQ5QtQTP/P0PzPuPpPoPpPwQCQVQgQvRJRtSYS9S8SuSnSmSmSqS0S1SrSgSBRRQoQIPyPdO2OINjNKNAM/M9M2
MyMdL4LdLTLbL1MXMpMvM1M/NVNlNNMeLyLMKyKpKoKmKZKGKAKAKAKAKCKNKrLZMFMXMjM9NlOUPIQCQ/R2SuTrUuV0W+YLZbasb+dTepgBhZiykLllm+oYpzrNspuFviw/ycz61Z234W527V81+U/0///////////////////////////////////////////////////////////////////////H9k8B6e473Y120TyxxOvsuKsorGploDmilBjgiAggfBdhcDakZHXqWPU1TdSHQ0PlOcNZMcLoK/KnKgKqLELrMcNTOBN1NEMRLmLJK9K2K2K1KiKWKVKdKzLPLvMTM9NzOvPnQZRIR2SDRMQEO/OBNKMdL5LcLGLALNLoMHMoNDNaN1OE
OPOlPHPdPNOzOcOROPOLOFOEOFOOOhOzO8POPrQSRBRiRbRLRDRCRCRHRRRSRHRAQpP6PMOoOQN/NeMvMFLpLcLbLaLTLQLDKdJ8JwJ6KYK8LHLMLSLdL2MGL1LIKYJvJRJFJEJDI4IkIdIcIcIcIeItJSKEKoK0LCLgMMM+N2O0PtQjRfShTnUyV/XPYhZ0bKchd5fSgsiFjfk5mTnupKqmsDthu+wdx7za062Z355Y648X92/V//////////////////////////////////////////////////////////////////////+69X7z6Q4t3K1n0Eyhw+vbt4sWqzpRnumMkqjJhngGeldEbkaFYlXHVpUMSwRWP+OpNZMPLMKSJjJFI9JJJnKT
LJMDMsMiLwK7KLJpJZJSJUJVJBIzIxI7JTJwKSK4LoMjNeOSPBPwQkQ9QMPAN3MzL2LDKbJ8JkJdJtKJKpLKLiL6MWMhMtNHNsOCNuNSM6MtMsMnMhMgMiMrNANQNaNtOOO6PsQIP6PoPgPePfPjPvPwPkPePQOlNzNKMvMfMFLYKqKIJ5J3J3JvJtJoJEIdINIaI/JgJkJoJuJ8KZKnKaJ2JAITHxHiHgHgHYHDG5G4G4G4G7HPH8ItJJJRJiKGK1LrMpNjOZPSQURaSlTzVDWWXrZCaabzdMemf/hZi0kPlrnHolqCrhs/uev9xdy90c183b466Y739W+1////////////////////////////////////////////////////////////////
//////+w9M7p6F4h2+1bz3yUwwvNtqsHqkpBnel7kYi2hTfxePctbLZqYJWpVJTpSLQtPRN3MgLOKCJAIKHlHaHpINI+J6KyLRLQKfJmIzIKH2HvHyH1HhHPHOHaH0IRI1JfKYLVMKM7NpOcPVP4POOCM0LqKmJsI/IdIDH7INIqJLJrKAKcK2K+LLLqMTMnMQLyLZLKLJLEK9K8K+LJLgLuL3MOMzNkOaOuOaOFN8N6N7OAOOOPOBN7N0NTMdLuLOK+KsKBJQIpIWIUIVIMILIPHxHBGrG9HpIEIBIGIMIcI+JII7IkHvG6GSF/F8F8F3FjFVFUFUFUFZF2GoHSHnHuIDItJhKdLaMPNHOHPNQYRnS4UMVjW6YTZtbGcgd6fUgwiMjplGmkoDpi
rBshuBvhxAyfz+1c274Z547Y83+X/2////////////////////////////////////////////////////////////////////+o9E7g594Z211SzuyKwnvDtfr8qYo1nRlukLinhEfhd+cba4ZWXzWRUvTORtQNOuNPLyKYJDH2G2GHF4GKG1HvIvJcJzJ+JUIUHdGuGUGMGQGXGCFtFqF7GVG0HaINJKKCK0LjMSNLOKOwOKNEL2KoJdIbHlG+GiGZGtHMHvIMIgI/JVJbJrKQK+LMKyKSJ4JnJmJiJaJYJaJoKAKKKVKwLbMTNLNVM6MjMYMWMXMdMtMuMeMXMVMBLLKUJuJbJQIsH5HMGzGxG0GqGoG2GlFsFNFmGWGlGeGkGqHBHoHrHaHM
GiFnE4EdEXEZEWEFDxDtDtDuD5EiFSF2GFGMGoHXIRJRKHK8L6NAOMPbQuSETbU0WNXnZAaab1dRetgKhojHkmmFnlpFqlsEtjvCwgx/zd082b375b678b97/c////////////////////////////////////////////////////////////////////+j8/7b534T2w1MzoyEwgu8tYr0qRotnJllkCieg6fWdzcPasZIXlWCUeS8RZP2OUMzLSJzIVG8FsEvEXEvFkGoHmIAIWIvIPHKGKFWEzEpEyE+EmELEIEeE4FYGDG/H6IsJdKKK/L+NANpNGMAK5JsIcHRGQFhFEE6FPFvGTGsHBHiHzH4INI7JvJzJUIzIXIEIDIBH2H0H3IIIfIn
I0JVKILHMAL+LbLBK0KyKzK6LNLPK8KzK0KsJ9JAIRH5HyHaGmFzFTFPFXFIFHFfFfEkD5EYFFFGE8FEFLFrGUGQF5FuFSEeDjC7CwC2CyClCOCECDCGCcDPD5EYEiEsFQGHHIIBIyJtKzMANROlP8RUSuUHVhW7YWZybPcseLfqhJipkJlpnIonqGrktDuhwAxfy/0f1/3f4/6g8B9i/D////////////////////////////////////////////////////////////////////+h897Z514R2t1JzlyBwdu5tVrxqNopnFlhj9iZg1fRdtcJamZCXeV6UWSyRPPrOHMkLBJeH7GaE8DpDADgElFzGeGiG8HkHRGKE/EADUDGDbDtDNCpCmDA
DcD/E0FxGlHWIFI1JyK0L5MpMHK8JzIuHjGTFGEJDmDeDzEVE3FMFlGEGPGWG0HvInIeH3HVG3GiGiGhGTGQGUGqG+HEHVH+I7KDK6KrJ/JgJRJOJPJYJwJyJaJQJRJUIxHyG4GXGQGHFaEfD2DxEADqDmEJEbDlC2DYD0DlDaDkDwEdE/E1EaEOD5DSCaBiBOBYBRBDAwAgAeAlBIB3CbC1C9DND+FCGAGsHiInJ0LHMdN1POQnSBTbU3WTXwZPaucNdtfOgtiNjslKmooGplrEsjuDvjxDyj0E1l3G4n6I7q9L+t////////////////////////////////////////////////////////////////////+g887Y504Q2s1IzkyAwcu4tUrw
qMoonElgj8iYg0fQdscIakZAXcV4UUSwRMPpOFMhK9JZH1GSEwDSCjDOEcFTFRFGFrGaGLFSEDCzB6BuCXCnB6BOBKBjB/CpDoEfFQGBGtHmInJtK4LwLRKBIwHnGjFcEOC+CLCBCYC7DZDqEIEkEsE4FnGyHqHQGcF3FYFBFCFDExEsEzFNFdFhF5GwH4JHJ4JbImIAHuHrHrH4IVIYH6HsHvH6HlGoFnE5EtExEaDXCgCbC0CWCLC6DaCnB3CMCaCEB3CCCbDTDpDVC8CrCcB7BQAWAAAAAAAAAAAAAAAAAAAdA9BSBbB6C/EHEvFZGbHpI+KVLvNIOiP8RYS1UTVyXSYyaSbydSewgOhsjKkpmInnpHqnsHtovIwqyLzs1O2v4R5z7V83+a/8
//////////////////////////////////////////////////////////////////+h897Z514R2t1JzlyBwdu5tVrxqNopnGlij+iag2fSducKamZCXfV7UXSzRQPsOJMmLDJhH/GhFGD4DaEFE2EsD+DyEmFXE+ENDPB8AzAmBRBZArAAAAAGAnBcCVDID9EqFbGbHhIuJ+K4KiJQH4GlFbEZDWCKBCAoBABfB2CICoC+DHDnEyGLG7GQFLEcD7DhDgDjDNDFDTDvD4EAEnFtG/IQI4IPHSGiGLGHGIGaG9HDGeGJGMGhGdFhEcDhDJDUDUCeBbBWBxBSBCB5CaBrAzAyA8AnAYAkBOCKCXB2BdBJA+AhAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AFA+CLC6DWEQFgG2IPJpLCMdN6PXQ2SWT3VXW3YXZ1bTcxeOfthMirkLlrnMosqNrvtQuywTx1zX062c3+5h7D8m+J/s//////////////////////////////////////////////////////////////////+k9A7c544U2w1NzpyFwhu9tZr2qSounKlnkDifg8fYd1cRauZKXnWEUhS+RcP6OZM4LYJ7IhHMF+FDEwFJFCD9CzCuDuEXD3C7CJBKAAAAAAAAAAAAAAAAAAAOBAByClDSEOFVGkH1I/JvJuItHRF1EeDQCLBNAIAAAAACAUApBIBbB1C6EZFwGJFWEMDICeCCB9B/BsBgB0CKCPCkDjE3GQHkH+HIGEFKEqEkEmE/FoF3FKEo
EsFNFZEgDTCQBpByB6BbAhAOAdAIADAzBLAoAAAAAAAAAAAAAFA+BFAfAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGBCBfCIDXExGKHkI/KcL8NcO9QeR+TdU6WYX1ZTaxcQdvfPgviQjxlSm0oWp4ras8uewBxjzG0p2M3u5R608X97/e//////////////////////////////////////////////////////////////////+p9G7i5+4a231TzvyMwovFthr+qao3nTlwkNiqhHfkeBcea8ZZX3WVU0TTRzQTO1NZL/KoJWIKHIGbGJF7E7DdCHB5CqDECxByA3ADAAAAAAAAAAAAAAAAAAAAAAAfBNCBDKEbFsG2HyIWInICG3Fg
ECCiBLAFAAAAAAAAAAAAAAAHBDCeEBFRFREVDVCKBLAmAcAcANACAXAnAzBhC1EWF1G8G/GGE8D4DKC+DEDoEeEzEADNDPEAEbDrCXBJAUATAZAGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPBSCrEHFkHDIkKFLmNGOkQBRdS6UXV1XUYzaTb0dVe2gYh6jck+mhoDpmrJsruOvxxUy40b1+3h5F6o8L9v/S//////////////////////////////////////////////////////////////////+x9O7q6H4k3A1dz5yWwzvQttsJqmpEnhl+kbi5hXf1eTcxbQZvYOWuVPTx
STQ3PdOGMyLiKWJSIbHxHJGME0DSB0BFBSBjBdAtAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABACQDgEsFtGbG6HTG6GCFBD1CWA0AAAAAAAAAAAAAAAAAAAsCPD0EtEUDaCVBOAGAAAAAAAAAAAAAAAABHCoEOFnGFFuFCD9CuBxBcBrClDpDvC1B8B+CzDNC4B1AeAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA5CTD0FWG3IVJxLLMlN/PcQ5SYT4VYW5YbZ8bedBejgGhpjLkumSn1pYq7sfuCvlxJys0Q103X476e8C9m/J////////////////////////////////
//////////////////////////////////+89Z726T4w3M1p0HykxBvet8sZq3pUnymQkvjNhsgLeqdKbqaLYsXPVyUWS9RlQQO9NuMjLdKdJfIaHJFzEcDCBmAXAAACAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFBQCdDlEbE/FgF/FrE0D6DDCAAnAAAAAAAAAAAAAAAAAAAxCQDoD+DLCXBdASAAAAAAAAAAAAAAAAAABCCnEMFQFBEWDyC6BxAoAHAtB7C0CgBoAxAyBdBsBnBDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABICgD0FJGeHyJIKiL+NdO9Qe
R/ThVDWmYJZsbPcyeVf5hcjAkjmHnrpOqysWt5vdxByl0I1s3Q406Y779f/D///////////////////////////////////////////////////////////////////G9m8E6h4+3c150Xy0xSvwuOssrLppoImnlGjmiGgmfHdocKatZRX2WcVETuSaRJP6OvNkMYLHJuIQGwFQDyCXA/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQBbCUDADhEHEwEnDnCoByBDAAAAAAAAAAAAAAAAAAAABRClDVC+CABGAXAAAAAAAAAAAAAAAAAAAAA+CjEBEhD5DACYBqAvAAAAAABEBmBMAYAAAAAAAJAHAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABCCODPEaFtHGIjKDLlNHOqQNRwTUU3WbX+ZibGcqeNfxhVi5kdmAnkpIqssQt0vYw8yf0D1n3L4v6T739b+//////////////////////////////////////////////////////////////////q+z9r8S6y5Q3u2M0qzIxnwFuktDriqCoinClikDikhGfpeMcwbVZ7YjXMV4UlTVSFQ2PiOJMrLJJmIDGgE+DbB4AaAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPA9BkCECuDhDoCnBdAfAAAAAAAAAAAAAAAAAAAAAABaCcCgBw
A1AAAAAAAAAAAAAAAAAAAAAAAABICmDrDcCrBvA/AVAAAAAAAAAAAKAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMBMCVDvFPGxIUJ3LbM/OjQGRqTOUyWWX6ZdbBcleJfthRi0kYl8ngpEqosLtvvTw3ybz/1i3G4q6O7y9W+6/////////////////////////////////////////////////////////////l+7+T9s9B8I695j4D2i1Azfx/weu+tdr+qeo/ngmCkkjHhrgPe0dbcCarZWYCWwVfULS0RYP3OUMxLOJqIHGkFCDfB8AfAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIAqBZCOCbBqAeAAAAAAAAAAAAAAAAAAAAAAAAApBQBLAgAAAAAAAAAAAAAAAAAAAAAAAlBCBzC8DWCbBcAiAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAmB9DjFJGsIQJzLXM7OeQCRmTJUtWRX0ZYa8cgeEfohLivkTl3nbo/qjsHtqvOwyyWz61e3C4m6K7u9S+2/////////////////////////////////////////////////////////o+5+L9g
838R7s7H6c5h4T251az5yZw6vat7scq+pgoDmmlKjuiUg6fheKc0bgaMY5XjWIUqTIRlQCOfM9LaJ4IWG1FWD5CbBIACAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIA1A/AgAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABLCACcCxDJC6BvAdAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAANBGCLDkFGGpIMJvLSM2OaP+RhTFUpWNXxZVa5cdeBflhJitkRl1nZo9
qhsFtpvNwwyUz41c3A4k6I7s9Q+0/////////////////////////////////////////////////////3/D+R9g8y8G7c606P5s5J4m362/1w0Vy3xZv6ucs/riqFopnOlzkajBhpgTe9dpcTa6ZeX+WcU5TXR0QSOxNPLvKPIwHTF2EdDMCJBLABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAApCDDLDfDFCaB2A8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAIA5BPBhCODEEDFYG2IWJ3LZM8OfQCRlTJUsWQX0ZXa7cfeDfnhLiukSl2nao+qisGtqvOwyyWz61e3B4l6J7t9R+1///////////////////////////////////////////////////b+j9u868J7Z6s6B5Y4y4O3s3K2r2K1g0jzUx6wdvAtksIqtpTn5mglIjyichFfueTc0bUZyYQWuVMTrSKQqPKNsMNKwJTH4GhFVEUDVCIAyAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA6CcDcDKCRBQAg
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAqBbCQCyDBDiETFGGIHaI0KRLwNQOwQSRzTVU4WbX+ZhbEcneKfuhRi1kYl8ngpDqnsLtvvSw2yaz+1i3F4p6N7x9V+5/////////////////////////////////////////////////D+I9Q8Z7k6y6B5S4m393V2x2O1s1M0v0Tz2zNyQxAvnuNsyrZqAoonRl6kijJhsgMerdKboaHYmXGVmUGSnRJPrOOMxLWJ+IrHgGdFbENC0BXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA8CcC+CHBGAHAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAvB4CxDmETElE9FmGYHOISJhK3MSNuPNQsSLTrVMWtYPZxbTc1eYf6hdjAkjmGnqpNqwsUt3vbw+yi0F1p3M4w6U739b+//////////////////////////////////////////////v+w9z83797F6P5b4p363M2h151T0w0OztzPy0ycyFxrxDwFu2te
sGqupXn+mjlFjliEgjfCdhcBahZCXjWFUnTJRsQQO1NcMGK2JsInHgGOE1DWB1AVAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA6CVCoBdAJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAtBsC5ECE6FrGGGaG+HsIfJZKeLrM/OWPwRNSqUJVnXHYnaHbodJeqgMhujQkzmVn4paq9sguDvmxJys0Q1z3W466d8A9k/H////
///////////////////////////////////////k+i9i8j7m6r5y474F3S2h1z1H0dz2zSywyOxvxTw7wlwSwBvqvBt7sjrKpvoSm0lWj3iYg5fad8cebAZiYFWnVKTvSUQ7PkOQNBL0KoJZIBGmFJDnCBAdAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAApBzB9A+AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAjBzCuDyFD
GIHAHkH5IZJDJ0KoLlMrN3PIQdR1TPUrWIXmZFakcDdjfDgjiEjllGmooKpsrOswuTv1xYy60d2A3j5G6p8M9v/T/////////////////////////////////////////e+a9X8V7V6X5b4g3n2x181K0aztzCyax1xSwwwQvzvZvDuwuhuUuGtfsSq2pZn9mglEjpiOg0faeBcobQZ3YeXGVuUWS/RpQVPENxMaK9JcH7GaE6DZB3AXAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAoAsAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA2CVDhEdFnG4IBI5JXJ2KcLKL9MzNyO4QDRSSmT8VUWuYKZnbEcieBfgg/ifj+lfm/ogqBrjtEumwIxqzM0u2Q3z5V648b99/g///////////////////////////////////////d+W9R8M7K6I5J4L3P2V1d0nzzzCyTxnw+wYv0vSuxuTt5thtOs+sxsosZrpqUo2nZl7kfjDhogNe0dccFavZbYJW4VqUcTMR3QgPJNxMWK3JXH1GTExDPBwAUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAkB9DIEHFTGsIHJcKeLNL3MiNTOGO+P/RFSPTeUwWEXbY0aObpdFeigAhei9kcl7nbo6qar7tbu8wdx/zg1C2k4F5n7K8s+O/x/////////////////////////////////////g+Y9Q8J7D5/4937281/1D0KzSydxrw7wNvju7uWt0tSszsYsArrrbrOrFq+qrpuoVm3lYj6idhAfkeIcubVZ9YnXTWB
UzTnSeRRP8OjNJLxKaJEHuGYFBDlCFAkAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABDCGDVExGOHtJLKnL7NBN3OpPbQQRKSMTSUcVqW6YOZja6cTdtfIgkiBjek8man5pYq3sXt2vWw2yXz41Z264b587e9A+h/////////////////////////////////////p
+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
ZCZAZAZAZCZJZVZYZVZWZeZtaCada9bhcJcpcjcQcBb4b1b3b/cOcic6dMdZdseEehfCfogShAhximjckTlLl4l5lklQlBk1kikBjgjEiriYiJiAh7h7h9iFiSiji5jUj0kXk/lqmZnLoBo6pzqXqNp2pjpTpIpAo9o9pBpIpPpQpQpQpQpQpTpapkpzqFqcq2rUr1sZtBtsuavLv+w0xsynzi0e1b2a3b4d5h6m7t819+/J////////////yDw5vnuVtFr2qopcoSnKmElAj/jBiGhOgafqe+eWdwdPczcdcNcDb/b7b2b0b2bubXbBaxaoalapaybCbRbRbNbMbMbMbMbMbMbMbObUbgbycLcpdNd2ejfVgLhFiCjCkFlKmPnDnfnyoGoPoMoL
oNoToeoso/pWpwqJqFpKn8mvljkajSiNhLgLfPeXdicycHbhbBanaSaFZ+Z9Z7ZyZqZpZrZ0Z8aEaRaka+babhbPa8auamakakakamata4a8a5a6bCbPbjb9ccc+dkeFeEdydkdbdZdbdjdweDebeue8fNfkgAgghEhsiYjHj7kwlmmdnOnYnFmzmkmXmAlflAkkkNj7jtjkjfjejhjpj0kFkak0lSl0manEnxohpVqMrErvrtrYrFq2qrqkqhqhqlqsqyq0q0q0q0q0q3q9rIrWrnr9sWsztTt2udvGvzwixUyIy/z30y1u2q3o4n5o6q7u8096/C//////////////y6xywhvRuCs1rpqfpXoRnNmMlNkRjYijhxhDgZfyfOeueUd/dwdndidf
dadYdZdPc4cjcUcMcJcMcWclczc1cxcwcwcwcwcwcwcwcxc3dDdUdreIepfQf8grhfiWjRkPlPmSnXoXo/pUpopypwpvpxp3qBqPqhq3rQrlrOqIo8nwmnlgkbjYiYhbghfre6eMdjc/chcIb1bobibhbfbVbObNbPbXbgbnbzcGcec5dCcxcecRcKcIcIcIcKcQcbcfcdceclcydFddd6ebfAfhflfUfHe/e9e/fGfTflf8gRgfgvhFhfh+igjHjxkflQmEm6nwojo2onoVoHn5nfm9mfmFlvldlQlHlDlClFlMlXlnl8mUmxnSn2oepKp4qqrfsWtGtMs6sosZsPsIsFsFsIsPsWsYsYsYsYsYsbshsrs4tJtet2uSuxvTv4whxMx6yqzd0S1J
2D2+36435060718398/B////////////////z0ysxdwPvCt3strlqfpboZnamdljksj5jJidh1hPgsgOf1fifTfKfGfDe+e8e8eweZeGd4dvdtdwd5eHeWeYeVeUeUeUeUeUeUeUeVebele2fMfngHgshViDi0jpkhldmbncogpkqaq2rKrVrUrTrVrarkrysDsYsws7sSrIp+o0ntmollkkjnish1hCgSfnfAeeeBdqdYdMdGdFdCc5cycwczc7dDdLdWdod+eYeieSeBd1dudsdsdsdud0d+eDeBeCeIeVeme9faf5gcg+hFg3grgjghgjgqg2hHhdhziCiSimi/jdj+kjlLl3mnnZoOpEp4qTqJp4pqpao9ocn/nmnRnAmzmrmnmmmpmwm7nK
ndn1oQowpTp5qjrQsBs0tpuburucuKt9tytstptptstzt6t8t8t8t8t8t/uFuOubusvAvXvywQwxxVx8ymzS0B0z1m2c3V4P5K6G7D8B9B+C/F//////////////////0vzpybxPwEu6tyssroqmpmopnum2mClQkjj4jRisiLhvhXhEg3gugqgmgigggfgRf7fofbfTfRfUfcfqf5f8f5f4f4f4f4f4f4f4f5f+gJgYgthHhliIiwjbkKk9l0mtnpoopqqtrssVsrs4s4s3s5s+tHtUtlt5uPuMtUsLrCp7o1nymxlzk4j/jKiZhrhCgdf9fifLe7eveqepeleceWeUeXeeeneue5fKfff4gDf0fkfYfSfQfQfQfSfXfhfmflfmfsf3gIgeg5hY
h5ibimiaiOiHiFiHiNiZipi+jUjlj0kIkgk8lcl/mmnRn+ovpjqZrNrwrrrbrNq6qbp8pgpHozojoXoPoLoKoNoToeoso/pWpwqOqwrVr+sptYuJu9vxwJv+vtvgvWvQvNvNvQvXvevgvgvgvgvgvjvovxv+wOwhw4xSxvyPyyzY0A0r1Z2J283w4n5g6a7W8S9P+O/O////////////////////1t0ozcyRxHwAu5t1szrzq1p5pBoLnYmpl9lUktkKjqjPi5iniaiSiOiKiGiEiChyhdhLg+g3g1g4g/hMhbhfhdhchchchchchchchdhihsh6iOinjEjlkLk1limTnHn/o5p2q1r3s5tvuNubucubucuiuru3vHvbvsvYuYtPsIrDp/o+n/nD
mKlUkhjxjGieh7hdhDgugegTgOgMgJgAf6f4f7gCgLgSgcgshAhYhkhWhHg8g2g0g0g0g2g7hEhKhJhKhQhahqh/iZi3jXj5kHj9jyjrjpjqjxj8kLkfk2lIlXlpmAmbm6ncoCorpXqGq4rtsitKtMs+swsZr6rbrAqpqWqGp6pzpvpupxp3qBqPqhq3rQrtsOsxtZuDuwvgwSxGxmxgxQxDw6w0wxwxw0w6xBxExExExExExHxMxVxhxxyDyZyyzOzt0P001b2F2y3h4S5F566y7r8m9i+e/c//////////////////////2s1p0ezVyNxHwCvAt/tBsFrLqVphowoCnYmwmKlolKkwkbkKj9j2jyjujqjojkjTi/iuiiibiZibijivi+jDjBjA
jAjAjAjAjAjAjBjGjPjdjwkHkjlDlnmPm7nqocpRqKrFsCtCuEvCvsv+wAv/wAwGwOwawqw8xGwhvcuVtQsMrLqMpPoVndmpl4lLkhj7jai9ikiQiBh3hxhwhshjhehchfhlhuh2iAiOiii5jFi5iqifiaiYiYiYiZieioiuitiuizi+jNjhj5kWk1lWlolglVlPlNlOlUlflumBmXmqm5nLnhn7oZo6peqFqwresOtBt3ukutuhuRt4tYs7shsLr4rprerWrTrSrVrarkrysDsYswtMtsuOu0vdwJw3xoybzBzCyzynydyXyVyVyYyeylyoyoyoyoyoyrywy4zEzTzlz60T0u1M1t2Q233g4L455o6b7P8F8993+y/u////////////////////
////3r2p1g0YzSyNxLwKvLuOtUscrnq1qGpaowoJnlnEmnmPl6lqlelXlTlPlLlJlEkykekOkDj8j6j8kDkPkekkkikhkhkhkhkhkhkhkiknkvk9lPllmAmenBnnoRo/pvqjrasTtOuMvNwOxExdxhxgxhxmxvx7yKyayZxmwhvbuXtVsWrYqdplown9nOmjl7lWk2kakDjwjhjXjTjRjNjEi/i9jAjGjPjXjgjukAkXkjkYkKkAj7j5j5j5j6j/kIkOkOkPkUkeksk/lXlymRmxnFnAm2mwmumvm1m/nNngn2oKoZoqo/pYp1qVq4resIs0tjuUvJv5wLwBvwvUu1uYt/tqtYtJs/s3s0szs2s7tFtStit2uOupvHvpwOw1xgyNy9zu0Z0g0T0H
z+z4z2z2z5z/0G0J0J0J0J0J0M0R0Z0k0z1E1Z1x2L2o3I3r4Q445i6P697u8h9W+N/G////////////////////////////]],
}
]=] },
{ place = "ReplicatedStorage", name = "SeaPoolData", class = "ModuleScript", old = nil, source = [=[
--!strict
-- Purpose: the hollows of the tidal beaches that keep their water at ebb. Written by tools/pools.py, do not edit.
-- Dependencies: none. Public: a list; x, z = the deepest spot, y = the water's height, deep = its depth there, boxes = { middle x, middle z, width, length }.
return {
	{ x = -10490, z = -3250, y = -25.2, deep = 2.5, boxes = { { -10480, -3270, 120, 20 }, { -10490, -3240, 100, 40 }, { -10470, -3210, 100, 20 } } },
	{ x = -10350, z = -2830, y = -13.7, deep = 1.7, boxes = { { -10320, -2850, 120, 20 }, { -10310, -2820, 100, 40 }, { -10370, -2810, 20, 20 } } },
	{ x = -10410, z = -2730, y = -14.1, deep = 2.6, boxes = { { -10420, -2770, 40, 100 }, { -10390, -2740, 20, 120 }, { -10450, -2750, 20, 60 }, { -10370, -2720, 20, 80 }, { -10330, -2710, 60, 60 }, { -10410, -2700, 20, 40 } } },
	{ x = -10750, z = -2710, y = -13.9, deep = 1.3, boxes = { { -10740, -2720, 40, 80 }, { -10770, -2720, 20, 40 }, { -10710, -2710, 20, 60 } } },
	{ x = -10830, z = -2690, y = -13.9, deep = 1.2, boxes = { { -10810, -2690, 100, 60 }, { -10870, -2680, 20, 40 }, { -10750, -2680, 20, 40 } } },
	{ x = -11050, z = -2530, y = -20.7, deep = 0.8, boxes = { { -11060, -2540, 120, 40 }, { -11070, -2510, 100, 20 } } },
	{ x = -10990, z = -2490, y = -20.7, deep = 0.8, boxes = { { -10990, -2510, 60, 60 }, { -11030, -2500, 20, 40 }, { -11000, -2470, 40, 20 } } },
	{ x = -10970, z = -2450, y = -20.7, deep = 2.2, boxes = { { -10960, -2460, 40, 80 }, { -10990, -2440, 20, 80 }, { -10950, -2410, 20, 20 } } },
	{ x = -10250, z = -2450, y = -10.3, deep = 1.4, boxes = { { -10260, -2470, 40, 60 }, { -10230, -2450, 20, 60 }, { -10250, -2430, 20, 20 } } },
	{ x = -10270, z = -2390, y = -11.8, deep = 1.4, boxes = { { -10270, -2400, 60, 80 }, { -10290, -2350, 20, 20 }, { -10250, -2350, 20, 20 } } },
	{ x = -10710, z = -2330, y = -24.3, deep = 0.8, boxes = { { -10700, -2340, 120, 40 }, { -10690, -2310, 100, 20 } } },
	{ x = -10270, z = -2270, y = -12.7, deep = 2.0, boxes = { { -10270, -2280, 60, 80 }, { -10230, -2250, 20, 60 }, { -10260, -2220, 40, 40 } } },
	{ x = -10810, z = -2250, y = -24.6, deep = 1.2, boxes = { { -10820, -2250, 40, 100 }, { -10790, -2240, 20, 80 }, { -10850, -2220, 20, 80 }, { -10830, -2190, 20, 20 } } },
	{ x = -10810, z = -2150, y = -24.6, deep = 1.4, boxes = { { -10800, -2180, 40, 80 }, { -10830, -2160, 20, 80 }, { -10790, -2130, 20, 20 } } },
	{ x = -10490, z = -2170, y = -18.7, deep = 1.1, boxes = { { -10480, -2160, 40, 80 }, { -10510, -2150, 20, 60 } } },
	{ x = -10790, z = -2090, y = -24.9, deep = 1.2, boxes = { { -10790, -2110, 60, 60 }, { -10790, -2070, 20, 20 } } },
	{ x = -10770, z = -2050, y = -24.9, deep = 1.1, boxes = { { -10760, -2070, 40, 60 }, { -10790, -2050, 20, 60 }, { -10770, -2030, 20, 20 } } },
	{ x = -10450, z = -2030, y = -16.7, deep = 1.9, boxes = { { -10450, -2060, 60, 40 }, { -10490, -2000, 20, 80 }, { -10440, -2010, 40, 60 }, { -10470, -1990, 20, 60 }, { -10450, -1970, 20, 20 } } },
	{ x = -10430, z = -1910, y = -17.7, deep = 1.2, boxes = { { -10450, -1920, 20, 80 }, { -10410, -1910, 20, 100 }, { -10430, -1900, 20, 80 } } },
	{ x = -10250, z = -1810, y = -12.5, deep = 2.0, boxes = { { -10250, -1840, 60, 120 }, { -10250, -1770, 20, 20 } } },
	{ x = -10550, z = -1790, y = -20.3, deep = 1.5, boxes = { { -10540, -1790, 80, 60 }, { -10590, -1780, 20, 40 } } },
	{ x = -10050, z = -1770, y = -10.5, deep = 1.7, boxes = { { -10050, -1780, 100, 40 }, { -10040, -1750, 80, 20 } } },
	{ x = -10190, z = -1750, y = -12.5, deep = 1.0, boxes = { { -10160, -1770, 120, 20 }, { -10150, -1740, 100, 40 }, { -10210, -1730, 20, 20 } } },
	{ x = -9970, z = -1650, y = -10.4, deep = 1.1, boxes = { { -9980, -1670, 40, 60 }, { -9950, -1650, 20, 60 }, { -9970, -1630, 20, 20 } } },
	{ x = -10590, z = -1610, y = -23.4, deep = 1.2, boxes = { { -10580, -1630, 80, 20 }, { -10570, -1600, 60, 40 }, { -10610, -1590, 20, 20 } } },
	{ x = -10110, z = -1510, y = -15.8, deep = 1.3, boxes = { { -10110, -1510, 60, 60 }, { -10100, -1470, 40, 20 } } },
	{ x = -10110, z = -1350, y = -16.1, deep = 1.0, boxes = { { -10100, -1350, 40, 100 }, { -10130, -1340, 20, 80 } } },
	{ x = -9790, z = -1250, y = -8.2, deep = 0.9, boxes = { { -9780, -1270, 80, 20 }, { -9770, -1240, 60, 40 }, { -9810, -1230, 20, 20 } } },
	{ x = -10070, z = -1210, y = -12.4, deep = 2.2, boxes = { { -10090, -1200, 20, 80 }, { -10050, -1210, 20, 60 }, { -10070, -1190, 20, 60 } } },
	{ x = -10050, z = -1150, y = -12.4, deep = 2.1, boxes = { { -10040, -1170, 40, 60 }, { -10070, -1150, 20, 60 }, { -10050, -1130, 20, 20 } } },
	{ x = -10030, z = -1130, y = -12.4, deep = 1.9, boxes = { { -10010, -1130, 60, 60 }, { -10050, -1120, 20, 40 } } },
	{ x = -9950, z = -1130, y = -12.2, deep = 0.8, boxes = { { -9950, -1150, 60, 20 }, { -9930, -1120, 60, 40 }, { -9970, -1110, 20, 20 } } },
	{ x = -10410, z = -990, y = -23.6, deep = 1.0, boxes = { { -10390, -1030, 100, 20 }, { -10400, -1000, 80, 40 }, { -10400, -970, 40, 20 } } },
	{ x = -10430, z = -950, y = -23.6, deep = 0.9, boxes = { { -10440, -970, 40, 60 }, { -10410, -950, 20, 60 }, { -10430, -930, 20, 20 } } },
	{ x = -9830, z = -910, y = -10.7, deep = 1.5, boxes = { { -9850, -950, 60, 100 }, { -9810, -900, 20, 80 }, { -9780, -890, 40, 60 }, { -9840, -880, 40, 40 } } },
	{ x = -10310, z = -930, y = -22.5, deep = 1.5, boxes = { { -10300, -920, 40, 80 }, { -10330, -910, 20, 60 } } },
	{ x = -10290, z = -870, y = -21.5, deep = 2.2, boxes = { { -10310, -860, 20, 80 }, { -10270, -870, 20, 60 }, { -10290, -850, 20, 60 } } },
	{ x = -9990, z = -850, y = -13.3, deep = 1.2, boxes = { { -9970, -860, 60, 40 }, { -10010, -840, 20, 40 }, { -9980, -830, 40, 20 } } },
	{ x = -10270, z = -810, y = -21.5, deep = 2.6, boxes = { { -10260, -820, 40, 80 }, { -10290, -800, 20, 80 }, { -10270, -770, 20, 20 } } },
	{ x = -9930, z = -830, y = -13.3, deep = 0.9, boxes = { { -9930, -840, 60, 40 }, { -9970, -820, 20, 40 }, { -9940, -810, 40, 20 } } },
	{ x = -9530, z = -690, y = -4.6, deep = 1.4, boxes = { { -9500, -790, 40, 60 }, { -9530, -770, 20, 60 }, { -9510, -700, 20, 120 }, { -9470, -720, 60, 40 }, { -9540, -680, 40, 80 } } },
	{ x = -10250, z = -770, y = -21.5, deep = 2.5, boxes = { { -10240, -770, 40, 60 }, { -10270, -750, 20, 60 }, { -10210, -760, 20, 40 }, { -10250, -730, 20, 20 } } },
	{ x = -9890, z = -770, y = -12.6, deep = 1.4, boxes = { { -9870, -760, 20, 80 }, { -9900, -750, 40, 60 } } },
	{ x = -9870, z = -710, y = -12.1, deep = 1.8, boxes = { { -9890, -700, 20, 80 }, { -9850, -710, 20, 60 }, { -9870, -690, 20, 60 } } },
	{ x = -9850, z = -650, y = -12.1, deep = 1.1, boxes = { { -9840, -670, 40, 60 }, { -9870, -650, 20, 60 }, { -9850, -630, 20, 20 } } },
	{ x = -9870, z = -310, y = -9.1, deep = 0.8, boxes = { { -9880, -310, 40, 60 }, { -9850, -290, 20, 60 }, { -9870, -270, 20, 20 } } },
	{ x = -10190, z = -190, y = -11.3, deep = 2.5, boxes = { { -10190, -270, 60, 20 }, { -10190, -200, 20, 120 }, { -10150, -200, 20, 120 }, { -10220, -190, 40, 100 }, { -10170, -190, 20, 100 }, { -10130, -200, 20, 80 } } },
	{ x = -10050, z = -70, y = -10.0, deep = 1.2, boxes = { { -10060, -70, 40, 100 }, { -10030, -70, 20, 60 } } },
	{ x = -9430, z = 1770, y = -12.3, deep = 1.3, boxes = { { -9440, 1700, 40, 40 }, { -9410, 1770, 20, 140 }, { -9470, 1760, 20, 80 }, { -9430, 1780, 20, 120 }, { -9450, 1780, 20, 80 }, { -9390, 1790, 20, 60 } } },
	{ x = -9330, z = 2330, y = -8.3, deep = 1.6, boxes = { { -9350, 2310, 20, 180 }, { -9310, 2310, 20, 180 }, { -9330, 2320, 20, 160 } } },
	{ x = -9590, z = 2330, y = -17.9, deep = 2.8, boxes = { { -9580, 2320, 40, 80 }, { -9610, 2340, 20, 40 } } },
	{ x = -9390, z = 2650, y = -14.4, deep = 3.0, boxes = { { -9430, 2560, 140, 40 }, { -9520, 2580, 40, 40 }, { -9350, 2610, 20, 100 }, { -9470, 2640, 60, 120 }, { -9390, 2590, 60, 20 }, { -9550, 2620, 20, 40 }, { -9510, 2650, 20, 100 }, { -9430, 2650, 20, 100 }, { -9380, 2640, 40, 80 }, { -9530, 2650, 20, 60 }, { -9410, 2660, 20, 80 }, { -9390, 2690, 20, 20 } } },
	{ x = -9350, z = 2790, y = -16.0, deep = 1.9, boxes = { { -9350, 2790, 60, 60 }, { -9340, 2830, 40, 20 } } },
	{ x = -9510, z = 3350, y = -22.3, deep = 2.0, boxes = { { -9450, 3290, 140, 60 }, { -9530, 3340, 20, 120 }, { -9490, 3350, 60, 60 }, { -9500, 3400, 40, 40 }, { -9470, 3410, 20, 20 } } },
	{ x = -8950, z = 3390, y = -9.4, deep = 1.9, boxes = { { -8960, 3370, 80, 60 }, { -8900, 3420, 40, 80 }, { -8950, 3420, 60, 40 }, { -8870, 3410, 20, 20 }, { -8930, 3450, 20, 20 }, { -8870, 3450, 20, 20 } } },
	{ x = -9410, z = 3430, y = -22.6, deep = 0.8, boxes = { { -9410, 3420, 60, 40 }, { -9450, 3440, 20, 40 }, { -9420, 3450, 40, 20 } } },
	{ x = -9350, z = 3510, y = -22.6, deep = 0.8, boxes = { { -9340, 3510, 40, 100 }, { -9370, 3510, 20, 60 } } },
	{ x = -9190, z = 3850, y = -14.8, deep = 0.9, boxes = { { -9190, 3840, 20, 80 }, { -9210, 3850, 20, 60 }, { -9170, 3850, 20, 60 } } },
	{ x = -8610, z = 3910, y = -13.4, deep = 1.4, boxes = { { -8590, 3890, 100, 60 }, { -8660, 3920, 40, 80 }, { -8690, 3920, 20, 40 }, { -8610, 3930, 60, 20 }, { -8620, 3950, 40, 20 } } },
	{ x = -8690, z = 3950, y = -13.4, deep = 0.9, boxes = { { -8710, 3940, 60, 40 }, { -8670, 3960, 20, 40 }, { -8700, 3970, 40, 20 } } },
	{ x = -13170, z = -8470, y = -21.1, deep = 0.8, boxes = { { -13160, -8470, 40, 100 }, { -13190, -8460, 20, 80 } } },
	{ x = -13350, z = -8350, y = -24.8, deep = 1.2, boxes = { { -13370, -8360, 20, 80 }, { -13330, -8360, 20, 80 }, { -13350, -8350, 20, 60 } } },
	{ x = -13490, z = -8070, y = -23.2, deep = 1.2, boxes = { { -13480, -8070, 80, 60 }, { -13530, -8060, 20, 40 } } },
	{ x = -13150, z = -8050, y = -10.7, deep = 0.7, boxes = { { -13140, -8070, 120, 20 }, { -13140, -8040, 80, 40 }, { -13190, -8030, 20, 20 }, { -13090, -8030, 20, 20 } } },
	{ x = -13310, z = -7630, y = -13.0, deep = 0.8, boxes = { { -13300, -7640, 80, 40 }, { -13290, -7610, 60, 20 } } },
	{ x = -13370, z = -7590, y = -13.0, deep = 1.4, boxes = { { -13390, -7620, 60, 40 }, { -13370, -7580, 60, 40 }, { -13410, -7570, 20, 20 } } },
	{ x = -13330, z = -7610, y = -13.0, deep = 1.4, boxes = { { -13350, -7620, 60, 40 }, { -13310, -7600, 20, 40 }, { -13340, -7590, 40, 20 } } },
	{ x = -13830, z = -7350, y = -25.3, deep = 1.0, boxes = { { -13830, -7350, 100, 60 }, { -13890, -7340, 20, 40 } } },
	{ x = -13550, z = -7110, y = -9.7, deep = 2.3, boxes = { { -13510, -7150, 60, 60 }, { -13560, -7060, 40, 200 }, { -13590, -7060, 20, 120 }, { -13520, -7110, 40, 20 }, { -13530, -7040, 20, 120 } } },
	{ x = -3450, z = -14670, y = -11.9, deep = 2.1, boxes = { { -3440, -14680, 40, 120 }, { -3470, -14670, 20, 100 } } },
	{ x = -3250, z = -14570, y = -10.9, deep = 2.0, boxes = { { -3270, -14570, 20, 100 }, { -3230, -14570, 20, 100 }, { -3250, -14560, 20, 80 } } },
	{ x = -2630, z = -14590, y = -15.7, deep = 1.6, boxes = { { -2660, -14590, 80, 60 }, { -2610, -14580, 20, 40 } } },
	{ x = -2510, z = -14290, y = -9.3, deep = 2.4, boxes = { { -2510, -14280, 20, 120 }, { -2530, -14270, 20, 100 }, { -2490, -14260, 20, 80 } } },
	{ x = -1730, z = -14190, y = -10.7, deep = 1.8, boxes = { { -1700, -14200, 40, 80 }, { -1730, -14170, 20, 100 }, { -1670, -14190, 20, 60 }, { -1760, -14110, 40, 180 }, { -1790, -14110, 20, 140 }, { -1710, -14150, 20, 20 }, { -1730, -14060, 20, 80 } } },
	{ x = 14250, z = -6370, y = -14.6, deep = 0.8, boxes = { { 14260, -6360, 40, 80 }, { 14230, -6350, 20, 60 } } },
	{ x = 14270, z = -6250, y = -13.8, deep = 1.4, boxes = { { 14250, -6230, 20, 140 }, { 14290, -6220, 20, 160 }, { 14270, -6210, 20, 140 } } },
	{ x = 14550, z = -6230, y = -8.6, deep = 1.9, boxes = { { 14550, -6250, 60, 100 }, { 14530, -6190, 20, 20 }, { 14570, -6190, 20, 20 } } },
	{ x = 14530, z = -6150, y = -9.0, deep = 1.1, boxes = { { 14530, -6170, 60, 60 }, { 14540, -6130, 40, 20 } } },
	{ x = 14010, z = -6090, y = -14.8, deep = 2.4, boxes = { { 14070, -6160, 60, 40 }, { 14030, -6090, 20, 100 }, { 14080, -6070, 40, 140 }, { 13980, -6110, 80, 20 }, { 14050, -6060, 20, 120 }, { 14130, -6110, 60, 20 }, { 13990, -6080, 60, 40 }, { 14120, -6080, 40, 40 }, { 13950, -6070, 20, 20 }, { 14150, -6070, 20, 20 }, { 14110, -6050, 20, 20 } } },
	{ x = 14490, z = -6130, y = -9.0, deep = 2.1, boxes = { { 14500, -6130, 40, 60 }, { 14470, -6120, 20, 40 }, { 14530, -6120, 20, 40 } } },
	{ x = 14210, z = -6110, y = -13.8, deep = 1.0, boxes = { { 14190, -6130, 60, 20 }, { 14210, -6100, 60, 40 }, { 14170, -6090, 20, 20 } } },
	{ x = 14430, z = -6110, y = -10.7, deep = 1.5, boxes = { { 14420, -6130, 80, 20 }, { 14430, -6100, 60, 40 }, { 14390, -6090, 20, 20 } } },
	{ x = 14350, z = -6090, y = -10.7, deep = 2.5, boxes = { { 14350, -6090, 60, 60 }, { 14300, -6050, 40, 100 }, { 14390, -6080, 20, 40 }, { 14340, -6050, 40, 20 }, { 14330, -6020, 20, 40 } } },
	{ x = 14690, z = -6090, y = -8.0, deep = 1.1, boxes = { { 14700, -6100, 80, 40 }, { 14710, -6070, 60, 20 } } },
	{ x = 13890, z = -6070, y = -16.2, deep = 1.5, boxes = { { 13900, -6080, 80, 40 }, { 13910, -6050, 60, 20 } } },
	{ x = 14650, z = -6070, y = -8.0, deep = 2.5, boxes = { { 14660, -6070, 40, 60 }, { 14630, -6070, 20, 20 }, { 14690, -6060, 20, 40 } } },
	{ x = 15070, z = -6070, y = -9.4, deep = 1.0, boxes = { { 15060, -6080, 80, 40 }, { 15050, -6050, 60, 20 } } },
	{ x = 13850, z = -6030, y = -16.2, deep = 1.3, boxes = { { 13860, -6040, 40, 80 }, { 13830, -6030, 20, 60 }, { 13890, -6040, 20, 40 } } },
	{ x = 15110, z = -6050, y = -9.4, deep = 0.8, boxes = { { 15110, -6060, 60, 40 }, { 15070, -6040, 20, 40 }, { 15090, -6030, 20, 20 } } },
	{ x = 14610, z = -6010, y = -8.0, deep = 1.8, boxes = { { 14600, -6010, 40, 100 }, { 14630, -6000, 20, 80 } } },
	{ x = 14930, z = -6030, y = -8.2, deep = 1.3, boxes = { { 14920, -6030, 40, 60 }, { 14950, -6020, 20, 40 }, { 14930, -5990, 20, 20 } } },
	{ x = 15310, z = -5890, y = -13.4, deep = 2.4, boxes = { { 15310, -5940, 60, 120 }, { 15260, -5870, 40, 220 }, { 15370, -5950, 60, 60 }, { 15230, -5850, 20, 220 }, { 15210, -5920, 20, 40 }, { 15350, -5900, 20, 40 }, { 15390, -5890, 20, 60 }, { 15190, -5850, 20, 100 }, { 15370, -5880, 20, 40 }, { 15210, -5830, 20, 100 }, { 15300, -5850, 40, 60 }, { 15290, -5790, 20, 60 }, { 15270, -5750, 20, 20 } } },
	{ x = 13850, z = -5930, y = -15.8, deep = 1.3, boxes = { { 13860, -5950, 40, 60 }, { 13830, -5930, 20, 60 }, { 13850, -5910, 20, 20 } } },
	{ x = 13890, z = -5670, y = -12.8, deep = 0.8, boxes = { { 13870, -5640, 20, 120 }, { 13910, -5640, 20, 120 }, { 13890, -5630, 20, 100 } } },
	{ x = 13430, z = -5510, y = -13.5, deep = 1.7, boxes = { { 13420, -5530, 80, 20 }, { 13430, -5510, 60, 20 }, { 13410, -5490, 60, 20 } } },
	{ x = 13910, z = -5350, y = -9.0, deep = 3.1, boxes = { { 14040, -5450, 80, 60 }, { 13990, -5410, 20, 100 }, { 13970, -5410, 20, 60 }, { 13940, -5410, 40, 20 }, { 14010, -5390, 20, 60 }, { 14050, -5410, 20, 20 }, { 13950, -5360, 20, 80 }, { 14030, -5390, 20, 20 }, { 13910, -5340, 60, 80 }, { 13970, -5350, 20, 20 }, { 13860, -5290, 40, 100 }, { 13830, -5270, 20, 100 }, { 13810, -5260, 20, 80 }, { 13900, -5290, 40, 20 }, { 13780, -5250, 40, 60 }, { 13890, -5270, 20, 20 }, { 13850, -5230, 20, 20 } } },
	{ x = 13650, z = -5350, y = -12.4, deep = 1.7, boxes = { { 13640, -5360, 40, 80 }, { 13610, -5360, 20, 40 }, { 13670, -5360, 20, 40 } } },
	{ x = 15450, z = -5250, y = -11.8, deep = 5.2, boxes = { { 15440, -5300, 40, 160 }, { 15410, -5310, 20, 100 }, { 15470, -5280, 20, 160 }, { 15490, -5300, 20, 40 }, { 15390, -5220, 20, 80 }, { 15360, -5210, 40, 60 }, { 15410, -5210, 20, 60 }, { 15490, -5230, 20, 20 }, { 15430, -5200, 20, 40 }, { 15450, -5190, 20, 20 } } },
	{ x = 15430, z = -4610, y = -11.2, deep = 2.1, boxes = { { 15410, -4600, 20, 160 }, { 15450, -4640, 20, 80 }, { 15430, -4590, 20, 140 }, { 15450, -4540, 20, 40 } } },
	{ x = 5950, z = 12150, y = -8.6, deep = 2.0, boxes = { { 5950, 12130, 60, 60 }, { 5930, 12170, 20, 20 }, { 5970, 12170, 20, 20 } } },
	{ x = 5450, z = 12210, y = -12.0, deep = 0.9, boxes = { { 5480, 12150, 80, 20 }, { 5460, 12190, 80, 60 }, { 5510, 12190, 20, 20 }, { 5460, 12230, 40, 20 } } },
	{ x = 5430, z = 12250, y = -12.0, deep = 1.0, boxes = { { 5420, 12240, 40, 80 }, { 5450, 12250, 20, 60 } } },
	{ x = 6030, z = 12230, y = -12.4, deep = 0.8, boxes = { { 6040, 12210, 80, 20 }, { 6030, 12240, 60, 40 }, { 6070, 12250, 20, 20 } } },
	{ x = 5410, z = 12310, y = -12.0, deep = 0.9, boxes = { { 5410, 12300, 60, 80 }, { 5420, 12350, 40, 20 } } },
	{ x = 6470, z = 12370, y = -10.2, deep = 1.3, boxes = { { 6470, 12370, 60, 60 }, { 6480, 12410, 40, 20 } } },
	{ x = 5710, z = 12750, y = -11.9, deep = 1.5, boxes = { { 5680, 12730, 120, 20 }, { 5670, 12760, 100, 40 }, { 5730, 12770, 20, 20 } } },
	{ x = 5750, z = 12770, y = -12.4, deep = 0.9, boxes = { { 5760, 12760, 80, 40 }, { 5750, 12790, 60, 20 } } },
	{ x = 5850, z = 12850, y = -12.8, deep = 1.2, boxes = { { 5860, 12830, 40, 60 }, { 5830, 12850, 20, 60 }, { 5850, 12870, 20, 20 } } },
} :: { { x: number, z: number, y: number, deep: number, boxes: { { number } } } }
]=] },
{ place = "ReplicatedStorage", name = "SeaCoastData1", class = "ModuleScript", old = nil, source = [=[
--!strict
-- Purpose: the coast's rough shape, part 1 of 3, baked by tools/coast from the map: ground corners every 40 studs, buildings as blocks on 20. Only data.
-- Dependencies: none. Public: X0, Z0, Cell, Side, Offset, Alphabet, Palette, Tiles { x, z, corners, blocks }; read by SeaCoast.

return {
	X0 = -18400, Z0 = -15000, Cell = 40, Side = 16, Offset = 64, Alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_",
	Palette = "4b8170b1a791a8864c6a875483775f36393b857f737080575b5142bfb5a3581a22736c617483596979514a3e30504a44945e3f1e202377895c72755198937e5a6f5c49433e9493742a2d2e6d8268403b3676644c78815e635e566d7c534d41338a906e5144366d6f4d7c705265744d38332fbaae926c655969ab92aca289687c62a19c827b756d8e8167737d558e887a7d8762c9bfac705f4780856a3e44456c664b63775e756b4f7a7a564e53535166575c66465f584db7ae9b6b715a828d67",
	Tiles = {
		{ 0, 14, "!_000!_000!_000!z0001Qz!E0001ic3Wz!D00024933z5oz", "" },
		{ 0, 15, "!D00024933z5oz!90001Xc1Qc2b13f94Hz5Nz7Mz!80001Vc21c2w15Cz64961970z8iz!90001az3O96lz7pn7mn8jzA1W!90001P15418l1A069aK9up9uP!90003pf7U19WK9sr9rr9p-9l-!80003316018J19WK9hr9ld9j-9kg!70002h951z7518K19Wp9cT9id9j-9k-!70002Vn5Uz7Lz8XK9W-9e-9i-9k-9kg!60001LZ2Un5m97oh8kK9Y-9f-9j-9k-9k-!50001b11oz4Xn7a18bf9FP9a-9h-9jd9k-9k-!30001Nc1jc22z4Oz73z8jP8yP9Gg9bg9h-9j-9k-9k-!30001Xc2413Vf5k17lf8ms8-P9Ig9dP9iP9jS9k-9k-!30001w12t14Ez68n7lh8cs92g9Lg9fP9ig9j-9k-9k-!30001S12gz4L95v97O18UP92g9Kg9dg9ig!29kg!50002u95K96tz8OK8_s9Ig9cg9ig9kg9kg9kP!50001Tn4i96L97m98-P9Ig9bg9ig!29kg", "" },
		{ 0, 16, "!50001Tn4i96L97m98-P9Ig9bg9ig!29kg!50001h944z5pn7Ln8XP94P9Wg9ig9kg9ks9kg!60003295Qz70f82P8fP9IP9gg!29ks!60001Xz4C16lf7us8bg9FP9cP9ig9ls9kg!70002kf5jf7ls8Ts9Cs9Zg9gg9lg9kg!70001-f5G17pP8Ys9Cs9Ts9fg9kg9lg!70001qf4zz7el8gs94s9Js9Ys9jg9kg!70001ez4X97Eh8es8vs9AP9QP9es9jg!70001r942n6o18OP8eg8_s9KP9Ys9gs!60001Uf20f3Dz5xz83P8Ls8ig94g9Qg9Zg!70001Vf1e13t96fz7-s8Og8ng97P9SP!900022n4X971K7_s8Ps8og98g!A0002Ez4mf6kK7_s8OP8qg!B0002Qf4Xf6gh7zl8Rp!C0002B14N16Xz7Hz!C0001r12g14F95_z!D0001qf2b1409", "" },
		{ 0, 38, "!o0001Tf!F0001j11W11Qf1NX!C0001y11l11fc1c41UE!B0002EN1_W1th1r11gZ1QV!A0002YD2OU2MJ2Mj24f1Yl!A0002iD2da2WR2Xt2JW1qf1RK!90002wD2ra2cY2at2Mm1-N1cf!900035R32r2rr2eY2PI27m1qf1Xc!80003BR36R30r2oY2eC2NC26C1qh1aj1Tt1V11UK1SX1NV1KV0000003NR3BR35r2-Y2o72d72O727C1uS1tN1uN1uN1tJ1oD1jD1XN0003VR3KR3FY37J2_D2rD2f72TI2GC2JU2Kk2Ik2FC27C24C1v_1fc3dR3UY3PY3JY3BD33D2v72nC2j72l72lJ2jJ2fC2XC2QC2EC21N3mJ3ha3cU3UU3OD3GD39D33U31732C34u34J33D2xU2mC2YC2LI3xD3sU3pD3jD3fU3aD3RD3OU3K73MC3Pu3Rr3Pa3HD3AU2tC2ZC", "" },
		{ 0, 39, "3xD3sU3pD3jD3fU3aD3RD3OU3K73MC3Pu3Rr3Pa3HD3AU2tC2ZC44U40C3zC3xD3tD3qD3mU3hD3eU3kU3mk3n73j73WD3LU36C2qC4DD4A749D4BD4CD48D43C3_U3za41U45C47C46C3rD3VD3JC33C4OD4NU4PD4RD4SU4RU4O74K74JC4NC4OC4OI4OI49C3pC3WU3H74bD4b74eU4fI4gI4h74hU4d74cC4fC4gC4XC4XI4NC41C3k73WU4oU4oU4qU4rC4tC4uD4vD4uD4u74xC4-C4qC4gC4bC4JC3_C3m74za4zU4_U50753754D54a56a5BU5EU5HU5B74_74lC4TD4HC42C59D59U5AU5BU5DU5FD5Ja5Pa5UD5VD5WU5PU5EU50J4jY4aY4TY5NU5JD5KD5KD5LD5PU5Wa5da5hD5ia5jU5cU5SU5LD55Y4wY4nr5T75RU5SD5Sa5TU5b75ha5qD5ta5ua5wU5qC5hU5aD5SY5HY57Y__0__05XC5Y75aI5i75qa5-D63a65a66761C5wR5nR5fR5YR5PD!4__05lU5tD61U67a6BD6GJ6EJ69t5_R5sR5kR5eR!8__06HU6NY6Oo6MR6ER64R5xt5ru!9__06Sr6To6VR6SR6KR69R5_u!B__06eR6bR6YR6NR6ER!C__06hR6gR6eo6So!D__06pR6oo6ho", "" },
		{ 0, 40, "!D__06pR6oo6ho!E__06xR6rY!E__06-R6zR!F__071t!F__074k!___0!___0!___0!B__0", "" },
		{ 0, 44, "!___0!___0!___0!S__05N75JU5EC59754D55D55a51D4zC4uC4sU4mU4fU4ZC4SC4Ja4Aa5CU57a53a4yD4va4wD4yD4wU4sC4r74pU4jU4e74YU4RD4Ja4Ba51a4yr4tr4oa4la4kD4nU4p74oU4mU4mU4h74b74XU4RU4Ja4Ca4tY4px4ja4fD4ca4bD4dC4h74iU4hU4hU4d74bC4Z74UD4Na4HD", "" },
		{ 0, 45, "4tY4px4ja4fD4ca4bD4dC4h74iU4hU4hU4d74bC4Z74UD4Na4HD4jY4fa4aD4WD4Ua4S74SC4XC4b74dU4dU4cC4cC4Z74XU4Ra4Ma4Yr4Wt4Rt4NJ4KD4JD4IU4MC4QC4U74VU4XJ4Xk4W74U74S74NU4OR4LR4IJ4EU4Da4Ca4CD4CU4GC4IC4M74QJ4Rk4P74Q74NC4MU48a48a46D46745744D!244J47J4BJ4FR4IJ4LJ4MU4LD4KD3ya3ya3xU3xC3wC3wk3vJ3ut3ut3xt3zt41o43r45r45t49Y4Ba3lU3l73lC3lU3kD3jY3jt3jt3hR3kR3kR3nr3rt3qR3qt3ut3zt3WI3WC3W73WU3Wa3Va3VR3UR3To3To3Tt3VY3YJ3Yk3ZR3eo3jo3GC3HC3GC3GU3GD3HD3HR3Fo3Fo3Do3ER3FY3FJ3Ht3It3No3To30731I3172-D2_U2_U2-t2zt2zJ2y72xk2zC2-C30k32t36R3CR2nU2lU2ka2ja2iU2ik2it2iR2gJ2gu!22hC2kC2nY2sR2wt2Ka2FD2H72GN2GC2HW2Hj2Ct2AJ2AN2D72F_2Fh2Dk2Ha2hY2lY1sN1qN1jf1hK1ih1jc1jc1fj1eh1gh1hN1hf1ic1gf1mu2CY2ba1Yf1Wc1Nh1Ky!20001MX1NV1LX!20001OX1Ro1hc291!F0001ec!X000", "" },
		{ 0, 59, "!_000!_000!_000!_000!W000", "GM214CfFN124ATGN213phGO214Cf" },
		{ 1, 14, "!Q0001L11mz1xn1kn1f11j11h1!80001rn2l92_z35931f3613Dz3Gz!40001f11kc1c92Nz3I14AK4L64Jl4P64Vp4Z64dP!30001o12f12k93Dn3v14q64sP57p5JP5MP5TP5WP5YP!30002Df3S148K4oh5I65ag5mP64P6Cs6Gs6Lg6Ns6Qs!30001a13h156f5q16Mg6Ts6hP6uP70s77g7EP7DP7Fg!30002t15B96G97367Dg7Mg7ag7ig7ug7-g82g83s80s!20002X14e96Zn7Zh7ns7xg81s8Cg8Mg8Sg8Ws8Yg8ZL8YL0000002Yz4D960n7vz8Sg8Wg8ag8hg8qg8vg8ws8zs90s8_s8-s0001p93Gz4rn6cn8wp8zg8yg90g99g9Fg9Ig9Ls9Is9Gs9Fg9Ds0001m13K14y97of9Pg9Ng9Lg9Qg9SP9Vg9Xg9Xg9Xs9Vs9Tg9Rs0001_13Xz5P98gf9fs9ds9bs9bg9dg9eg9fg!29gg9g-9f-0002B94195w98Vz9ts9ms9hs9gg9hg9hg9ig9ig9i-9ig9jP9i-1Qz3I95Pz7Gn9bf9zg9sg9lg!49kg9k-9l-9l-9ld3Wz5s97T19N1A5g9qg9kg9kP9kP9kg9kg9ks9kg9kg9k-9k-9kr5oz7w19ShACP9uP9jg9js!39kg9ks!29kg9k-9kd", "QT22AjwOV11B0vPV11BRvQV21BjwSV11BLw" },
		{ 1, 15, "5oz7w19ShACP9uP9jg9js!39kg9ks!29kg9k-9kd7Mz96fA7p9uP9jP9jP9ks9kg9ks9kg9ks9ks9kg9k-9kd0000008izA5p9ug9iP9jP!49kg9ks9ks!29k-000000A1W9ys9js9jP!39kg9ks9kg9ks!39k-__0__09uP9mg9jg!39kg9ks9ks9kg9k-9kd9kd9k-9k-__0__09l-9kP9kP9ks9ks9kg9ks9ks9kg9kg!29k-9kd!2__09kg9kP9kP9kg9kg9kP9ks!29kg!29k-9kr!2__09k-9k-9kg9kg9kP9kP9kg9kg9kP!29ks9k-!3__09kg9kg9ks9kg9kP9kg9kg9kP9kg9kg9ks9k-!4__0!29k-9kg9kP9kg9kP9kP9kg9kg9k-!5__0!29k-9kP9kg9kP9kg9ks9ks9kg!6__09k-9k-!69kg!7__0!29k-9kg9kg9kP9kP9ks!8__0!29k-!29kg9ks!9__09kg9kg!39k-9ks!9__09kP9k-9k-9kd9kd9kg9kP!9__09kg9kP9kg9kd9k-9kP9kP!9__0", "M031AqvT031ApvJ141AsvU1139xqV112AXvI214Ak0L222B10O221A-0R221AkeT212B00H311Ay0J322AU0N321Ay0S311B40K531Ah0N532B20R521At0G631B4qJ641BCvQ642BCvE721AivG711BJvH711Bg5I712BKqJ711CGwK711BswL731BBvO711BYvP712BIqD821CrqF811AzwG811BnqH812CKHJ811BlvK821BVqM831C6PQ831BSqE911AhTF911BRLG911C9vI931CLwL921CnqN961CSqFA12BsvGA12CivHA21D90JA12CqvKA51Do0PA32CevHB11DI0IB12Ds0KB12DV0LB31CqvOB11DEwCC12C1vDC11CHvEC11BHvFC11DEvGC21DjvJC11DgvLC11D2qMC41Dc5QC11DFqDD11CavFD41E9qJD12F8eKD21EXvMD32F50PD12E9vEE11CNTFE21E6dHE21EHqKE22FM0EF11CrPFF11EALGF11EovHF11FE5IF21Ek5MF11EmwNF21E9FEG13DIiFG12EuTGG61FhvMG21FpvDH12CHdGH12FtvHH11GFLIH13GbPJH21FrvLH21GfHFI11FdLHI12Gs0JI11G1wKI21Gg0FJ13FCLGJ11GXvJJ11GwvKJ11GdwGK31HJvJK11HcwGL13HfvHL11IYPIL11HtwFM12G0vHM11J7eDN11A-qEN12C0v" },
		{ 1, 16, "9kg9kP9kg9kd9k-9kP9kP!9__0!29kg9kd9kg9kP9kP!9__09ks9kg9kg9k-9kP9kP9kg!9__09kg9kg!29ks!29kg!8__0!29kg9ks!39kg9k-!7__09lg9ks9ks!29kg!29ks9kg!6__09kg9kg9ks9kg9ks9kg9kg9ks9kg9kP9kg!5__09jg9kP9kg!29ks9k-!39kg9kd!4__09gs9jg9kP9kg9ks9ks9k-9k-!29kg9k-9k-!2__09kP9Zg9hg9jg9kg9ks9kg!29k-9ks!29k-9kg__09kP9kP9SP9ZP9hs9is9j-9kg!69k-9kg9kg9kP9kg98g9Qg9Zg9g-9i-9j-!59k-!29ks9kg9kg8qg97g9P-9Xd9ed9gd9id9kd9kd9k-9k-!59ks8Rp8rg95g9M-9U-9cd9fd9id9jd9jd9j-9k-!39ks9kg7Hz82z8jg8_s9Ds9N-9X-9a-9d-9fd9f-9g-9h-!29j-9ks5_z6vn7-18Ys8rs96-9H-9R-9V-9Y-9a-9c-9d-9ed9h-9id9j-4095qn6wn7yl8Kg8es8tg92g9E-9Kd9Pd9U-9X-9Zd9ad9cd9e-", "D012BZd2413AhvE511DCLF612Dkv3711BDwG712E7v3811BgwF811CGvH811E7q4911AkvF912BzTG931Csv5A11AkvGA42Cbv6B11AkvFB11BfTKB11Ccv7C11AkvFC13A-LGC61Bgv8D11AkvED11ASPGD32BHvJD12C90KD11BYvLD22BDq9E11AkvKE12B6vNE11BAvAF11AkvGF11BCvJF15AuwOF11A-5VF14Av5BG11AkvIG12AyeKG14AxePG11A_0CH11AqvDH11BOvHH12AYeLH22B00DI11BmwEI31AmvII12AieOI21Am0RI31Ar0HJ11AqvLJ12Aw0OJ22Aw0SJ21A-eMK21AqvTK31Aq0OL11A-vPL12BGvQL21BmwSL21B5wQM21B9wQN22Ajw" },
		{ 1, 17, "4095qn6wn7yl8Kg8es8tg92g9E-9Kd9Pd9U-9X-9Zd9ad9cd9e-1tz3nn5t970z7rp86s8Qs8fg8s-92-98d9Cd9Hd9Ld9Pd9S-9Z-0001x93zn5zn6wf7dg7us8Es8Q-8b-8oT8td8-d92d95d95d91d0000002Sn4in6296rK7Gs7Xs7os84L8ET8NT8VT8YT8bd8c-8Zd0000001M13Tz5715sf6Qg6mg71s7Ks7a-7md7yT80T83T83-82-!20002Sz3zz4r15Sh5xg6Fg6Zs6kP6--77s7Hs7Os7Sg7EP!20001R12s93hz4Q94s958z5W15zp6Cg6Ms6Us6as6WP6Jl!30001ln2fz3013cn3in40n4l15KP5UP5ZP5hP5bP5Fz!40001Zf23P2Jf2T92a93R94Hf4dP4hP4mP4hh4B9!50001O41b11o11uf23f2q13dh3Y13a13Mn2zK!90001Pf1Zf2Cf2Ff2Ez2211zp!D0001Q81S81MF!_000!K000", "" },
		{ 1, 38, "!_000!_000!_000!S0001fc1N1!E00021N1gf!E0002LI1-N1b1!D0002ZC2J71xh1Vc!C000", "" },
		{ 1, 39, "2ZC2J71xh1Vc!C0002qC2WD2DD1yh1X1!B00033C2j72QD2HC2B_1pf1ON!90003H72-72i72Z72S72K720I1fm1Mo!70003WU3MC34C2u72n72eU2UU26I1gf1Q8!60003m73bC3UC3E73672zU2oU2e72Bf1hh1TE!500042C3t73j73aC3RC3H72_72s72cD26a1ff1N8!40004TY4JD48U4073pC3dC3JU2xU2oU2Ym24c1cc!40004nr4eD4YD4Qa4BC3vC3bC3DU2wC2kI2KK1tf1Of!300057Y4-D4sD4kD4SC45C3mC3RC3672sC2R722W1aN!30005PD5EU58D53D4i74MU3-D3eD3J73072gD2ED1np1T8!20005eR5VU5IU5AD4vC4Y74BD3rD3V73C72-a2mD2Bf1YK!20005ru5kk5ZC5MC53U4m74Sa43a3j73NU3772s72ZW1vc!20005_u5uC5kU5WC5La52U4jD4Na3_C3a73CD2u72cU2Fh1dc0000006ER62t5vD5jU5XU5LD50D4hU4ED3rD3QU30C2f72MD1zK1cc0006So6Io65Y5vk5lC5XC5KI4yC4RD3_a3g73MI2vI2cC2JS1uc1V16ho6Wo6Kr6875zC5m75WU5FU4g748a3sC3bC3HI2wm2d72AN1hm", "" },
		{ 1, 40, "6ho6Wo6Kr6875zC5m75WU5FU4g748a3sC3bC3HI2wm2d72AN1hm6rY6lY6YJ6Kk65U5uD5aa5Ka4_D4TU41I3mI3UI39D2pa2PD1xW6zR6tJ6kk6Uk6C75zD5fa5Ma54a4ma4L73wI3eI3JD2-a2ba2A_71t6_k6tC6f76NC6475na5Ua5Aa4ua4ZD4CC3q73Ta38a2ma2Sm74k75I6_C6mD6S76BC5w75dD5Ma53a4l74NC3_C3c73DD2-D2cD__07BU75U6uU6bC6J761D5nD5WD5Fa4xC4YC4BC3oD3Qa3472nU__0__07AU6_D6oD6X76F75_D5iC5RD55C4hC4KC3zU3ca3NC34C__0__07FC7476uC6hC6QD6AD5uC5cC5FU4sU4TU49C3qC3ZU3Rk!2__07AC6zC6mC6V76Ga60D5j75PD51D4gU4UC49C3wU3oY!2__07GC73C6rC6c76KU64a5qD5VD5BD4u74kC4X74LU4AY!3__078I6xI6hU6PD6AU5x75i75ND59C50C4tk4jJ4ZR!3__07CC70I6n76VD6HD6175rC5dU5QI5LI5DJ55J4wt!4__07576tD6dD6OU6975-U5o75it5cr5Wr5Ot5It!5__06-a6la6YJ6K76AY60U5vJ5pr5kr5er5Yt!6__06uY6hY6VJ6JY6DY66J60t5xt5rt5mJ!7__06rR6dR6To6Nr6Hr6Dr68r5_C5sC!9__06bo6Zo6Wo6Qr6Lt6DU61D", "" },
		{ 1, 41, "!9__06bo6Zo6Wo6Qr6Lt6DU61D!A__06ko6it6cu6Wu6NU6BD!B__06wt6pJ6hk6YU6LD!B__072Z6yI6qC6d76RC!C__06xt6pk6bI6OC!C__06tr6iY6XD6L7!D__06Yr6OD6G7!D__06RR6KY6CU!E__06Jo6Ar!F__067r!___0!s__0", "" },
		{ 1, 44, "!___0!___0!___0!S__04Aa45D42D!D__04Ba45U41D40D3_U!B__04Ca46U43U3_U3yU3vU3t7!9__04HD49D45U41D3xU3uC3sU3pU3l7!7__0", "" },
		{ 1, 45, "4HD49D45U41D3xU3uC3sU3pU3l7!7__04Ma4FD4AD45D3-D3uU3qU3lJ3j73i73hU3f73d73bU3Y73XI3WC4NU4KD4DD47D40D3vk3p73kC3im3hI3fU3eD3cD3ZU3WC3VC3UD4MU4LD4Fa49D41k3vk3p73kC3jI3gC3eU3dD3bD3XU3U73SD3SD4KD4ID4BJ47t41t3wJ3qk3kk3iU3gD3dD3cD3aa3Va3SU3QC3PI4Ba49D45R45R3_t3xJ3s73nk3kU3iD3fa3bD3Za3Ua3Q73PI3MI3zt!241R3_Y3xY3sJ3pU3nU3lU3gU3cU3YU3TU3P73MC3K73jo3po3uR3tR3wr3sY3q73qU3pD3nU3hU3b73XC3RC3M73IU3G73To3bo3io3kR3oR3pD3pU3qU3qD3oU3hU3aU3UD3OU3I73F73C73CR3Jk3RJ3aR3bt3ea3ga3gD3h73iU3bU3VU3OD3Ia3CD38U36D2wt31J3Ak3Ja3Ot3Qa3Ua3XD3Y73aU3WU3OU3ID3BD34U30U2-U2lY2pa2ua32D38U3DD3GU3JU3MC3PI3LU3FU3AC34I2y72u72qU2ba2ea2ga2oD2xU33U35U36739C3CI38734730C2w72pU2lD2hU2912JD2SD2YD2hU2sU2v72vC2xC2yU2xC2uC2rU2kD2dD2ZD2XD1ec1sh1zD28D2RU2fU2hD2h72hC2j72j72jU2gD2XJ2QD2L72I70001Mc1TN1gS20_2IW2LU2Fm2MW2T72XJ2ZU2WD2KJ2CS27C247!20001Lr1NK1ef1jm1jh1sf2DI2HJ2OU2MD26W1kf1hf1g1", "" },
		{ 1, 46, "!20001Lr1NK1ef1jm1jh1sf2DI2HJ2OU2MD26W1kf1hf1g1!70001KK1rN20J28u2A_1f1!C0001gt1if1f1!_000!_000!_000!n000", "" },
		{ 1, 58, "!_000!_000!_000!_000!W000", "BT1143BCT114SjAU124CfBU113e1CU124CfBV113x1" },
		{ 1, 61, "!_000!_000!_000!_000!W000", "BA134EnCA133u1DA134F9" },
		{ 2, 14, "!G0001h11Pn1P9!D0003Gz2-n2Un1yz!C0004dP4M13r93Lz2f92091e91Un1Tc1a11Xc1T11OK!30005YP5Qp57h4g14Az3Zz3Cz2-92m92Zh2Wl2SP2Mp2EK21l1Wl0006Qs6Kg68g5mg5Mg4wP4bl4L642i3gi3UB3N-3Eg2_P2mg2FP1XK7Fg77s6rg6cg6Eg5og5Wp5Dp4wP4gi4RB4G-4Di3nP3Vg30g2PK80s7ug7gg7Lg71g6jg6TP6AP5yP5fi5PB5CB54i4dp4EP3nP3El8YL8Rs8Fg85s7os7Ys7Ig74d6sd6dB6MB6Ad5zi5Zz4_14Wl41p8-s8xg8ng8es8Ts8HT86T7sy7cy7Ry7Fy77y6yT6ad62l5TK4r69Ds9B-96P90T8ud8ly8Yy8Ly8Ay7zy7wy7ny7ZT7Gy6qT6F-5c69Rs9Q-9N-9IT9FT96T8yT8ny8fy8Wy8Ty8Ny89y7vy7YT6-T6Md9f-9dd9br9Yr9Sr9Od9Gd9Ad92T8uy8pT8jd8aT8My85y7cL6-L9i-9id9hd9fr9br9Xd9Ud9Od9Hd99T92y8zT8sd8mT8WT87T7bs9ld9kd9k-9jd9j-9g-9d-9Z-9T-9O-9H-9D-96-90-8u-8Ws84s9kr9kT9k-9kr9kd9j-9js9f-9cs9W-9Q-9L-9Fg99g92-8p-8Qg!29kd9kr9kr9k-9js9jg9h-9dd9Z-9U-9Pg9H-9A-8ys8ks", "" },
		{ 2, 15, "!29kd9kr9kr9k-9js9jg9h-9dd9Z-9U-9Pg9H-9A-8ys8ks0009k-!29kd9kP9kg9kg9jg9h-9e-9a-9Vg9Pg9H-96g8us000__0__09kd!29k-9kg9ks9ks9h-9e-9a-9Vg9Pg9Fg94g!7__09ks9ks9j-9h-9d-9Z-9Tg9Lg99g!8__09k-9j-9i-9g-9d-9W-9O-9Dg!7__0!29k-9j-9i-9fd9Zd9Rd9F-!6__0!49k-9j-9hd9b-9Ur9E-!6__09kg9k-9k-9kd9kT9k-9i-9dr9Vr9E-!5__09kg9kg!29k-9kd9ks9j-9eT9Vd9Hd!5__09kg9kg9k-9k-!39kg9e-9Vd9H-!5__09kP9kP9kg9kP9kg9kg9k-9kg9g-9X-9Hg!5__09kg9kg9kP!29kg9k-9k-9fB9Z-9Hg!5__09ks9ks9kg9ks9kg9kg9k-9kd9f-9Zd9DT!5__09kg9kg9ks9ks9kg9kg9k-9k-9fd9Zr9Ci!5__09ks9kg9ks!29k-9kd9kd9fd9Yd9Kd!5__09kg9kg9ks9k-!39kd9fd9Wd9Kd!5__09kP9ks9ks9k-9kT9kr9kd9kd9dd9Ur9Kr", "0131Alv0212ACw2251Aq08211BMv1331Au07311BHv8311Bkw5421AhO9411AqvFA11ApvEB12B0eGB11ApvDC11B1wFC13An0HC11A-vDD11BdOGD15AsHID11BgwCE11Bq5IE13ArvCF11Cc5DF12BoqCG13DGqHG12As0JG15ArvBH13EuvDH12BK0EH21B00EI22AjeCJ12D25DJ12C4qAK13HIvBK11FkqHK21A_0KK13ApvBL11GIqCL11EIODL12CEHFL22Ag0HL11B1eBM11H6qCM12FwHEM11AbHHM31Ae0AN11I6eBN11Hh0DN11Bu5FN22Ay0JN11AheLN13AqvAO11HavBO11GVvCO12EVvHO31Ax5AP14HIFBP13GJvDP11ChvGP11AseJP11B0eCQ11Ep5LQ11Bs0CR11ES5DR12B_HLR11BAvBS11GbqCS11E25ES31AweHS21Ae0JS31Ay0AT11HfvBT11GyqCT11FrODT11DUOFT31ApeLT11AqvAU11IO0BU12HHqCU11GVHDU12FpOEU21AqeHU41AwwAV11HUvCV11GtOFV11AieKV11Aqv" },
		{ 2, 16, "!5__09kP9ks9ks9k-9kT9kr9kd9kd9dd9Ur9Kr!5__0!29ks9kd9kr9kr9kd9jr9d-9Ud9JT!5__0!29kg9k-9kd9kd9kr9jr9d-9U-9GT!6__0!29kg9k-9k-9kd9j-9d-9T-9E-!4__0!29kg9kP9kP!29k-9h-9b-9O-9B-!2__09kg9kg9kP!59kg9j-9f-9Yg9Kg92g__0__09kg9kg9kP9kg9ks9kg9kg9ks9kg9ks9ig9eg9RP9BP8vP__09kg9ks9kg9kP!29ks9kg9kg9ks9js9hg9aP9KP93P8gL9kP9kg9ks9kg9kg!29ks9kg9kg9ks9is9gg9SP9DP8rs8GL!29kP!29kg9ks9ks9kg9kg9j-9hs9bs9Mg92g8Us7zs9kg9kP9kP!29kg9ks9kg9lg9lP9k-9h-9as9Is8tg8Kg7gP9kg9kP9kP!39kg9lg9mg9ng9l-9hg9Vg9Ag8jg84g77h9ks9kP9kP!29kg9ls9ng9qg9s-9n-9ig9VP92g8Sg7fK6499kg9kP9kP9kg9kg9ms9ps9sg9vg9x-9rd9k-9PP8rg87K6d95699ks9kg9kg9lg9ms9ps9sg9ug9y-A2-9yd9cK8M17yK7Iz5i93p99j-9kg9lg9lg9ps9tg9vg9xgA1-A8-A2l88n7Dh7CP6Oz4Sn2Zn9e-9h-9j-9kg9ns9ss9tg9wgA3-A9S8pz6-95Sf4-14A92fn000", "A031HBvD011Gv5F011AheH011AgeI031AteA111HEqB121G0vJ114ApLB212F9vC212EEvD211CewE212Ax0H214B1OD311D3vF321B10I314Aq0B411EeFC411DAqD411C3vG414B15C511CP5D515BVqF513B3eA612EAvB612DlqC612CwO9711EJqI711BBv7841DvLB812DKvC812CL5E812AzwH811BHwI811Bu06911DWe7911Cyv8921DO0A911DteG921Aqv4A11Dn05A11D0w6A42CdFAA11CuwBA11C1wCA11BCwDA14AqeFA12Aqv3B21Ctw5B11CcvAB11CKvBB21Av0EB11Ay02C21Bfv4C31CGe7C21Bhq9C11B-qBC21AX01D12Buw2D12Bav3D12BBq4D11Bsq5D11CGq6D11Bz07D12BAv9D21B2wCD11Amv0E16Axv4E11BGq5E11Bdq6E12B0w8E12Az0BE12Aqv1F32Ai55F11Auw7F11Ar0AF11Aov6G11Ace9G12Auv1H13Ax03H23Ax08H11BPv5I21Aqv7I11B8v8I11Blw2J11Aqv0K11Aqv" },
		{ 2, 17, "9e-9h-9j-9kg9ns9ss9tg9wgA3-A9S8pz6-95Sf4-14A92fn0009Z-9c-9g-9ig9is9ms9os9qg9dp9Hl7ez4X92091u921z00000091d93-97-9Hg9Xg9Q-9I-8W17sz7F95811rf!40008Zd8Zs8Y-8eg8lg8f-7-h6Zz5o95092bf!500082-83s81s81P7yP7al63z4bz3o92e9!60007EP79i73670l6j15v14M12yz1m9!70006Jl69K60h5Vn4yn4J92x91f9!80005Fz4yz4Pn3un3Sn2z91jz!90004B93i133z2hz2Fz1h1!A0002zK2df2J128f1bh!B0001zp1kf1g11Yf!C0001MF!_000!a000", "" },
		{ 2, 35, "!F0001cn!E0001T11y9!E0001kc2Df!E0001nN2Rm!E0001__2jS!D0001OZ1_h2sS!D0001S822m31m!D0001T827h34_!D0001Tr27h3B1!D0001Tj24W3Ez!D0001Yf22h3D9!D0001c11wz2z9!E0001Zc26z!F0001Vj!o000", "" },
		{ 2, 40, "1hm1OX!E0001xW1Vh!E0002A_1h1!E0002Sm2011c10001Lf1Oc1Pc1P11Q11Rc!60002cD2Xm29f1p11rf1rc1t11rf1qf1qc1Uf1L8!40002nU2dD2ZU2NW2Lh2Jh2If2Ff2Eh2Bf1rf1W41LE!300034C2uu2pD2lC2lJ2hY2fD2dC2W72SU23S1gh1My!30003Rk3Fu38J34t34R31Y2zJ2s72hC2VC28c1hc!40003oY3ht3bJ3UR3So3Pt3AJ30k2pC2X729f1jc!40004AY46r42t3xt3uR3rR3Zt39J2rU2WU29N1if!40004ZR4Uo4Qo4Lo4CR43R3cR3Dt2tY2YD2BN1ff!40004wt4qR4ko4do4QR4BR3jo3GR2vr2cY2Ch1gc!40005It5BR56R4yo4fo4CY3iJ3Fk2w72eU2BN1df1MV!30005Yt5Mt5BR50o4Za41J3ck3BC2v72dU29U1ch1LE!30005mJ5ek5LJ4yU4V744U3f73D72tC2cU26a1cm1LV!30005sC5i75ND4-U4XD47U3l73JC2-C2gC2MD1qa1PK!300061D5pD5Ra53a4eD4DD3qC3SC34C2lC2VU2DU1o11Qf!2000", "" },
		{ 2, 41, "61D5pD5Ra53a4eD4DD3qC3SC34C2lC2VU2DU1o11Qf!20006BD5yD5ea5GD4rU4RU3zU3ea3HD2wU2eC2R72AC1qW1TN1Ot1X16LD65D5qD5SU54U4eU4873pa3Xa3DD2xC2jI2Tt29t1sR1q41_46RC6975t75Z75CC4q74Q740U3ja3Ta3DC2_I2tr2eR2LR2IR2Rr6OC67C5r75Z75FC4xU4hD4K73_U3jD3U73IC39r33r2oR2lR2rr6L764C5p75bU5GU50U4pC4c74MU43D3rD3aJ3Sr3MR3GR3Ar3DY6G75_75mU5fD5OD5CU51C4pC4iU4VU4Ja4Aa3vY3it3cR3ZY3aJ6CU5zD5lD5bU5VU5JU5CU5374wU4qD4mU4bU4R74E742k3x73yC6Ar61D5oD5hD5a75TC5NC5ID5HD5BD5AU55U4xC4iC4V74P74OC67r5_D5uD5nD5jD5eC5YC5VU5YD5ZD5YU5YU5R75975174v74o7__062D5-75xU5tD5qU5o75lU5oU5sU5sC5tI5qC5YD5JD5C754C__0__068U66765U61U60C60U63D67D67766C62I5w75jD5WD5L7!2__06GU6G76F76DU6Fa6JD6MU6Ia6Ha6875zD5s75fD5UD!3__06O76PC6QU6TU6S76Q76IU6Fa66U5zD5s75m75ZD!4__06Qm6R76RC6SC6RC6KC6ED65D5zD5sU5l75fU!5__06PU6M76MI6JI6DI69760U5wa5rU5n75iU!7__06EI6AC68765760D5xD5tD5qa5mD", "" },
		{ 2, 42, "!7__06EI6AC68765760D5xD5tD5qa5mD!9__065C66C64C6175-U5xa5tD!___0!___0!___0!-__0", "" },
		{ 2, 44, "!___0!___0!___0!___0!P__04IC4NI4OI4MI4IC4D7__0", "" },
		{ 2, 45, "!9__04IC4NI4OI4MI4IC4D7__03WC3XD3ZU3cU3hU3nU3uU3-D43a49C4DC4GC4FI4AI46C44C4573UD3VD3XU3a73fC3lU3r73xU41746U48U47744I40C3yC3yI3yU3SD3TD3VD3X73d73jU3oU3u73z741742a40D3zC3tD3oC3o73qD3PI3QI3SI3V73ZD3fD3l73pC3sU3xU3wD3vD3rU3kD3g73g73ha3MI3NC3OI3R73WD3cD3hU3kC3lI3o73oC3mU3jD3e73b73aD3aa3K73JC3KC3MC3RU3XU3cU3e73fC3g73fD3dD3cU3YC3VU3TU3SD3G73F73FC3HI3JC3Ok3Rk3Ta3UD3UD3TD3TU3R73OD3N73LI3K73C73B73BC3CI3DI3GC3Hk3Ia3Ja3JD3J73J73IU3GD3EI3EI3DC36D35C33C33I34C35C36736C37U37U37C37736U34U33C32I32I2-U2y72x72wC2x72wU2vU2vI2wI2x72x72y72xU2vD2uI2uI2tI2qU2q72oD2na2nD2mD2mD2lD2m72n72mC2nC2mU2lU2kk2ju2jk2hU2gD2fa2da2ea2dD2cD2ba2cD2d72eC2eI2cU2b72ak2ZJ2aJ2XD2Xa2Va2UD2TU2T72SU2TD2Ta2TD2UI2UC2TI2SC2RU2SY2TY2I72JU2LD2Ka2K72IC2HC2IC2JU2JD2KD2MU2Lm2L72KU2Lt2Kt24725m26_25N26N27W26W27_24N24N22K20f1_f20f21124f26h1g11gc1ec1fc1gf1jf1if1jf1gc1d11cf1df1bf1c11dc1h11jf", "" },
		{ 2, 59, "!_000!_000!_000!_000!W000", "9M124G9AM113vhBM134MjAN113dh" },
		{ 3, 14, "!_000!K0001XK!F0002PK!F0003El2D9!E00041p3Gf2Gn1MK!C0004r648p3Nh2T91Nh!B0005c64oK47p3Qf2Un1Zf!A0006Md5bf4sl47W3Rf2c11uf1Pi1NE1NV!60006-L6Ip5Ul4pP45P3bP2q62Fl1e61iV1QX!50007bs6sP6Cp5Rp4hP4CP3fP34K2Gn1mB1UX!500084s7UP6nP62P5Kg4fP4Eg3mP2ul1yl1Yy!50008Qg7zg7NP6bp5vP55p4Sg3wP2wp21W1Y1!50008ks8Jg7og78P6TP5fp4np41p33p24l1dc!5000", "" },
		{ 3, 15, "8ks8Jg7og78P6TP5fp4np41p33p24l1dc!50008us8cg88g7Pg6ig62P59P4GK39h27K1Y1!500094g8ng8Ss7ks70s6Hs5Pg4Xl3P92D91a1!500099g8tg8Xs7sL75L6OL5hs4jl3Y12Q91jc!50009Dg8xs8as7vL7FL6ZL5rL4_K3h12Uc1kc!50009F-8y-8cs7ys7Hs6ag5vl4cz3Bz1uc!60009E-8x-8XL7xL7Js6cl5H13wz2S1!70009E-8x-8QL7tL7HL64n4m93M11s1!70009Hd8vg8Us7ss7As5_n4Xz2w11g1!70009H-8sg8Rg7ng77P5p94Dz2hz!80009Hg8sg8Kg7gg6Zf4tn3On1r9!80009Hg8kg88g7LK5fz4792fz!90009DT8g-7yK6e14cz2if!A0009Ci8If7K15kz2x9!B0009Kd8aK7W16Mz3m91MK!A0009Kd8ud8Fl7G15fz3Fz1iK1QX!80009Kr8vT8TT7x66hz5893U91qf1L8!7000", "" },
		{ 3, 16, "9Kr8vT8TT7x66hz5893U91qf1L8!70009JT8sy8Qy7vy73h5p94Z93391u1!70009GT8qT8NT7oT75d63z4v93gz2di1ii!60009E-8qd8OT7nP75T6Id5F94592lh1oi!60009B-8os8Os7kP74g6KL5Vi4O136z1tK!600092g8hs8Ag7VP6vg6Ag5MK4Rz3Jz25z!60008vP8Us7ws7Gg6ap5a94en3iz2hK1h6!60008gL86L7Us6oP5uf4r93wz2jf1qf!70008GL7nL75s6DK57146z2vf1dh!80007zs7Kg6bl5Qz4Jz2_91e9!90007gP6sK5T14Az2zn1hn!A00077h5p14N12_11gz!B0006494g13Df1cf!C0005693V11x1!D0003p924n!E0002Zn!W000", "" },
		{ 3, 32, "!_000!_000!u0001Uf2P9!B0001Kx1Qa1e12dn3ZK!90001Ld1w129a2HK2tn3uN4DI!80001T81t92kz30W3Sz4AW4VI4qC!80001g62dh3VN40_4M74j753C5NC!80002C13J_3_74W74wU5KC5dI5-C!70001O12wK3mD4ND4_U5R75uC6GC6b7", "" },
		{ 3, 33, "!70001O12wK3mD4ND4_U5R75uC6GC6b7!60001R12Kz3U744D4gD5GU5oC6PC6lr70Y!50001h12Kc39W3n74ND4_D5cU6J76uY7Cr7Ur!50001of2d_3N73zI4gD5HD5_U6j77Fa7XY7ur!50001q_2km3UC4GI4zU5f76MC7AU7ca7_a8MY!50001oW2o_3gI4QI5875pI6Y77EU7jU85U8VD!50001pf2aW3Xm4SI5CI5vC6bD7FU7kU88U8ZD!40001Kf24130W3wp4jC5JD60D6fD7HU7pU8CU8eD!40001l12l13gp4IC4n75OD6AD6sU7PC7p78DU8e7!20001OE1aK2Tz3Vh3_74S74u75X76J77177QC7p78BU8b70000001NV1a42Gz3E13vU4G74hU5FU5v76hU7A77XC7sI8DI8a70000001V823W2xm3o74DD4aU56U5eU6H76tD7F77c77vI8GC8c70000001ih2N73C744U4Q74vC5V76276fU74U7O77i77_I8MI8fI0001KK1-K2hW3Xm4K74gC5DC5s76R77077H77Z77rD89C8RC8iC0001R_23D2h73eK4bI5175dI6GI6r77C77SU7ja7_U8G78X78nU0001Nc20W2fW3tf4w75Q761C6a77377NU7cD7tU8878PU8eD8sD0000001sf2hz3_155I5hI6Ma6pD7I77Z77o78178I78XD8lD8xU", "" },
		{ 3, 34, "0000001sf2hz3_155I5hI6Ma6pD7I77Z77o78178I78XD8lD8xU0000001cf2gz45f56I5yS6kD7CU7cC7w77_U8CC8QC8gD8tU9270000001Rl2ez49h5MC6EC7177SU7tC85U8B78NI8aI8oC8-C99C0000001Xd2az4DK5MC6HI7677YS8Im8RU8Q78bI8nC8xC96C9GC0001PE1h42iz4MK5TI6Km7AI7wm8e78eU8fU8nC8wC93C9DU9K70001Zy2Hz3U94l45SU6H778U7uU8VU8ZD8pD8-C98C9CU9HD9P71QX1r13194Gj4no5Qt6CJ73U7oD8SD8iD92U9DC9GU9HU9LU9U71Zh2L93Xz4Uo4vo5VJ6Lk74I7tI8PC8nU9CU!29LU9Q79a71mc2Vz3rf4vR5OR5yk6eI7KI7yI8KC8fC8y79E79P79RU9W79e71r12bz3_156r5dY6DJ6sJ7W77y78OD8eU8vU9779IC9S79aU9i71i12az3vz5AZ5iU6Mk71U7b784U8PD8g78tU96D9K79U79cU9l71ZK2Yz3tz5DW5s76U77677g787D8NU8dI8s794U9J79W79g7__01Rl2Z13of58W5rC6SC73C7e783D8L78aI8p793D9IC9WC9hk__01S12jz3sz53m5m76N76zC7c77zD8I78XI8nC9179G79YC9rk__01Tf2nz41152U5mD6OU6z77b77u78CU8TI8iS91S9JI9bC9wk__01Nf2oz46h5075m76QD71U7YC7rC8978O78dC8xk9I79hJAAJ__01cn2xn4GW4zC5kI6M76-77UI7oI84I8JI8aC8qa9Ba9cYA7J__0", "" },
		{ 3, 35, "1cn2xn4GW4zC5kI6M76-77UI7oI84I8JI8aC8qa9Ba9cYA7J__01y93Dh4F_51U5fC6K76u77MI7hI7_I8HI8YI8pa92a9UY9zY__02Df3HW4Im54U5k76M76xa7N77g77-78G78X78oU90D9Lk9rk__02Rm3Vp4P75F75r76Ra6xa7R77l78478NU8cD8sU92D9G79dC__02jS3fC4WC5SC60U6Wa75r7Wa7qa8AU8RU8gU8tD93D9K79c79u72sS3pS4km5iI6J76rx7Ir7dr7ya8ED8TU8hU8ua96J9P79gk9xu31m40_4-W65_6c772D7OY7kY81U8GD8UD8jD8wY9CJ9Uk9kJA4C34_45h5I16MU6pD7C77XU7sD8878M78aC8lU91J9IJ9ZY9wYAKk3B14Uz5sh6YD6xD7IU7eD7zD8G78YC8kC8v799S9Nk9jrABJARJ3Ez4W95o96dC7177Q77j78278K78UI8nC8yI9BI9SJ9xCAIkAHY3D94Xn5hn6d77277QI7fI7wC8CD8NC8kI8-I9FJ9eYA3kA5kA2k2z94E95Wn6XC6_77P77cU7fU7kD7zI8TI8xC9Jk9kkA3C9vC9nk26z3Z14y95z76SC6rS6pD6nU6y77Cm7r_8SC8_79XC9vC9j79UD1Vj2Y94694mf4tz53n5U95sN69I6S_79W7q_8UC92I9bC9N79BD0001MK2i92xf30z3Bn3R946n5HW5fK6UW7Em7r78RI8-I8uU8kU!50001cK2Yn3v94rh5jf6am7A77oC8PC8TD8LD!60001bc2bn3x94-95xh6YI7BI7lC7pU7qU", "" },
		{ 3, 36, "!60001bc2bn3x94-95xh6YI7BI7lC7pU7qU!70001mz2k94095Gz64I6dI79C7KU7RU!80001dz2on44n59K5o_6M_6dI6p7!90001ez2o93-14zN5O_5l_60m!A0001v92nz3p14Kz4Yn4p9!B00022c2lz3913In3a9!C0001jK2012Az2P9!D0001Nj1Z11cf!_000!_000!O000", "" },
		{ 3, 41, "0001Pf1jf1-_1w_1rj1n41bV!80001X11qh2Ak2Pa2IU24m1y11f4!80001_42ID2dD2uD2lD2XU23N1k1!80002Rr2fD31D36D2yD2n72Hm1th1PK0000001K4!40002rr33D3FD3FD2_D2p72QC2GC2AW1lf1lc1nf1if1NN!20003DY3I73P73PU39U2v72dm2UC2ND2FD2BD2AY27J1qf1Sh0000003aJ3eC3iU3c73K73272tC2fI2dI2Z72TD2LD2Kr2Dt1th1Vf0003yC3x73yC3r73X73F732C2tC2oD2m72lk2dY2Xr2PY2Gm1sf1Tf4OC4F74B748U3q73Z73MC39C32x2-a2xJ2st2kr2YJ2PJ2AK1pf4o74f74U74M748U3s73hC3Sk3Kt3FR37R32t2xt2gY2YJ2Ru28f54C4vC4m74c74OU49D3zt3mt3dR3XR3NR3ER36J2qD2g72Y72SC5L75974-74p74e74RY4Gt44R3xR3rR3fR3RR3HJ31U2qU2f72Y75UD5KU5AU50U4q74ht4WR4No4Go47Y3wD3iD3SU3DU3372sa2h75ZD5SD5IU59D50D4ut4nt4fo4Xo4PY49D3xD3hU3PU3EC35C2w75fU5XU5Q75IY5AY56t50R4vr4no4eY4OD4AD3uD3eD3Q73HC3975iU5dC5X75S75MD5Ht5Ft58t50r4sJ4c74ND4Aa3wa3gU3X73O75mD5iC5g75dU5XU5TJ5RR5NJ5Fk56k4qD4ZD4M74973xU3n73fU", "" },
		{ 3, 42, "5mD5iC5g75dU5XU5TJ5RR5NJ5Fk56k4qD4ZD4M74973xU3n73fU5tD5n75lC5o75kU5eU5cJ5ZY5MU5Dk51U4lD4Y74MI4B741U3uU!2__05s75v75sU5pU5mD5YD5KD5874y74m74Z74NU4FU47U!4__060U5_C5xI5mC5ZD5LU59C4yC4n74aU4S74JU!5__064763C5wC5mC5a75N75BC5074rU4fU4XU!7__06FC6475tU5f75S75FU55U4u74jD!8__06QC6FD60D5jC5WU5MD5BU50D!9__06Wa6Ia64U5oU5dD5TD5KU!B__06ID66U5wa5nD5dU!C__06MU6BD62a5vU!D__06O76EU63D!F__06BD!___0!K__0", "" },
		{ 3, 45, "!G__045748U4AC4Du4GZ4IR4JR4KR4MR4Qk4WC4d74m74y753U57U59U3yU41D44D48R4BR4CR4DR4DR4FR4JR4QJ4YJ4fC4r74wD4yU4-U3qD3va3-a42J45t47R46R46o47o4CR4Jt4Qt4Yt4gk4la4na4oU3ha3mD3sD3wU3xU3zJ3zY3zo3_o44R4CR4KR4Qo4Vo4Yr4Yo4Zt3aa3da3jD3m73nk3pu3qY3qo3to3xo43o4AR4GR4Ho4JR4Io4Io3SD3WD3a73c73dk3eS3fk3hr3jo3mo3vo40o48R46o44R44R43R3K73L73PI3QC3SU3UC3VC3WD3XY3aR3hR3pR3tR3sR3qR3qt3pY3DC3Da3FU3GI3GC3I73KC3LU3Ma3OY3UR3bR3dt3bt3aY3Za3Za32I33U35D36D36D37739U3AD3Ba3DD3Ft3LZ3OJ3OJ3Nk3Ma3La2tI2uU2wU2yU2yU2zU2-72_U30a31U34Y36t39739J38k37737U2jk2kC2mC2o72oU2pU2pC2rC2sD2sC2uC2vD2x72x72xD2xU2xD2aJ2bU2cC2dC2e72eU2f72h72gD2hC2jI2k72lU2mD2na2na2nD2TY2UJ2VJ2VD2UU2UU2V72V72XU2Y72aa2ca2d72eC2dU2da2ca2Kt2MU2PJ2PD2OD2NU2OU2OD2PD2R72SC2UD2V72UC2SU2TD2Va26h26h25h!224f25K29N29K29f29f2Ch2Fh2GW2F_2DW2BK1jf1g11ef1f11f11cf1fc1gc1gc1fc1ic1l11o11nc1m11jf1hf", "" },
		{ 4, 32, "!D0001nW29h2dh!A0001Of1UN29_2am32m3IC!90001Wf1lh2JW2x_3Rm3dI3mC!90001cf2Dm2_m3iI3vI41I4EU!90001ff2GC34C3vC45I4OC4dU!80001PN1t_2P_3H_4574TD4qC5DI!70001ec28N2aC35W3yW4Ra4oU5OC5qI!50001Pj1p12Mc2wh3L73r_4PU4mU5DD5u76FU!30001Kf1k12Oz2yf3Uh3oS4Bm4W74qU5C75kU6DC6aU!20001Mh1wc2Zz3d94JK4f74g74v75275N75j76976Y76v72P92Nz2Wf2g93Dz43154N5PC5PI5PI5T75a75u76D76b76_U7AD3ZK3qN3wh4E14rN5PI5l75y760U6276576A76R76g76-U79U7KU4DI4aI4z75HI5ZC5tP6GI6XU6aD6eD6iC6l76x77477D77M77VU4qC58U5WU5q764C6OI6lI7277BD7EU7HU7IU7R77Q77WU7cD7gU5NC5j76176JU6Y76v77F77bU7lD7pU7q77o77k77j77kC7m77qC5-C6JC6bC6oD71D7KU7dD7rD81U8978C78A781U7v77vI7wC7yI6b76p771Y7Ha7VY7i77u78878L78U78X78Z78ND89U847837837", "" },
		{ 4, 33, "6b76p771Y7Ha7VY7i77u78878L78U78X78Z78ND89U84783783770Y7F-7Or7ea7n-7y78CC8MC8W78fC8i78t78jU8Wa8IU8978877Ur7er7nr7x-84-8G78PC8YC8hC8n78-79F79A78sU8g78O78D77ur82r86Y8I-8SU8c78i78n78q78-D9GD9WD9YU9E78uC8Y78H78MY8Rr8XY8hU8t79078_78v78_D9DD9SD9jU9h79N78-C8dC__08VD8cY8vJ98Z9Hk9GU9B79879M79aU9rUA1C9g79LC!2__08ZD8hJ9OJ9ju9q79lU9jU9g79pD9_UAE7A9C9n7!3__08eD9BU9okAF7AJCAGCACCA8CAFCAQ7AO7!5__08e798C9iCAHCAWCAcIAiCAfC!8__08b792I9XCA5CAeCAlI!A__08a78qI9G79rUARC!B__08c78n78z79W7A67!B__08fI8qI8x79779ZI!B__08iC8sC8z7987!C__08nU8wD90U94C!C__08sD8_D94U!D__08xU937997!D__0", "" },
		{ 4, 34, "8xU937997!D__09279A7!E__099C9GI!E__09GC9LI!E__09K79SC!E__09P79XC!E__09U79c7!E__09a79hD!E__09e79mJ!E__09i7!F__09l7!___0!r__0", "" },
		{ 4, 35, "!n__0Ao7!D__0A3CASCAbU9u7AG7!A__09cI9uCADCAS79xuAHuAcC!8__09NC9SC9X79kC9wIA4CARkAbJAVU!6__09FJ9GJ9G79KC9OC9RCAKkAXJAVJAQ7!6__09At9AY97Y92795I97CARJARJAQJAU7Ac7AkJ!3__09Mt98t93Y8_Y8vY8rU8g7AHYAFrADrAHrATtAgtAqZAarA2r9jt9Wt9It90r8vJ8qJ8fr8MrA2kA2JA0rA2rA7tAFtAUtAktAYrA4t9ft9Qt98r8sY8fY8Mr83r9nk9mk9kk9oJ9tZA0tAHtAZJAktAatA2t9aJ9C78u78Vu88u7nD9UD9RU9Qk9VY9dJ9mrA5tAOCAktAkkAKr9oJ9Ck8r78Uk8277i79BD99D96D9Au9Hu9RJ9rYAECAbkAfUARU9-J9OJ8sk8PC7y77TD8kU8o78nD8pU8vk9179NJ9qUAECALUA7J9yJ9NU8pU8I77rU7OU8LD8MC8S78VU8YU8g78-79LU9kU9-U9tk9hU9Ca8ba8AU7kD7B77qU7ya82a8Aa8GD8LU8cC8wC9DU9VU9KU97D8ga8FD83U7dU76C", "" },
		{ 4, 36, "7qU7ya82a8Aa8GD8LU8cC8wC9DU9VU9KU97D8ga8FD83U7dU76C7RU7YD7eD7la7wD82U8H78XC8nC8-U8nD8ZD8FD8677xU7b773I6p76zC72C7N77aD7j77v77z786C8I78777x77v77q77i77PD6qm60m6AS6NI6kI73C7P77X77ZD7XU7f77U77NC7N77S77KU77U6VI4p94_f5K15y_6II6bU6mU71U6_D71U6xC6tC6t76x76pC6X75wm3a93m93yz4p95UW5l75xU6776IU6HU6K76IC6J76M76DC5-75PI2P92W92iz3Nn4I94vW55S5K75R_5SW5SN5SK5gI5jC5dU5Pm4ph1cf1cc1rf2JN32z3lz3-z42947148f4Bf4D14hf4vI4om4K13mz!20001gh2Gh2Yz2Rz2P92ph2_m35S3C_3Xz3zf3ih3F12mK!30001hc1x11r11mf1r_2Cf2LC2Q72cW2wz2qm2Ph241!40001M1!20001Mh1Vh1bC1mI1xN1xh1mf1Rh!C0001Q11Xc!_000!M000", "" },
		{ 4, 40, "!_000!_000!d0001K41Ny!C0001Rc1oc1mN1k4!B0001Of1vc2Ij2GR2E4!B0001Xc1zc2KJ2RY2aa!B0001Uf1yf2IY2WY2ka!B0001Tc1vf2J32ba2sU!B0001Qc1uh2G32bU2sU!B0001N11rf2D72YU2sU", "" },
		{ 4, 41, "!B0001N11rf2D72YU2sU!B0001Mj1qc2Ah2WD2p3!B0001OX1kf25h2TW2mC!B0001PV1jh21I2O72jI!B0001PV1kh2012KI2f3!B0001NE1ll21c2Jh2bC!C0001lj24h2MI2bk1Tf!B0001lt25N2Mm2cY1pf1Rf!A0001m424K2MD2dr28f1of1Rf0001M8!60001Kr1lp24D2ND2eo2SC2EK1vc1dc1bc1Rj!50001P11nN26D2OD2go2Y72T72Om2AN1_h1nc1Qh!40001Tf1oN27D2PJ2hr2h72cC2YC2RD2GC25I1oh1Sf!30001c11vf2A72T72hY2w72o72i72bD2SU2G723m1mh1bf1Tf1Mj1Th1j11_12FC2U72kU3973172w72mU2dD2WY2GY22u1vW1nh1jf1jf21f2GI2R72fI2pU3O73HD3A72z72oD2hY2ZY2KY2FU2C728K2Bf2Pm2SU2fI2lI2wU3fU3XD3PU3C72zU2sr2lr2fr2bY2Za2XD2YC2aD2dD2kC2rC30U", "" },
		{ 4, 42, "3fU3XD3PU3C72zU2sr2lr2fr2bY2Za2XD2YC2aD2dD2kC2rC30U3uU3kD3dD3SU3CJ32R2xR2rR2oR2mY2lU2kD2ma2pa2va2_73AC47U3zD3oD3eJ3Tt3HR39R34R2_o2xY2xU2xD2za31D37C3EC3OD4JU4BD3_D3uY3jR3YR3PR3IR3DR3AY39U3973Ba3FU3MC3UC3ca4XU4ND4DD45D3_Y3po3gR3ZR3SR3OJ3OC3OC3OD3TU3aC3hC3rU4jD4ZU4Q74IJ4CZ45t3wY3ot3hJ3ck3bI3bm3c73i73oC3x741a50D4qa4hD4YU4OU4HJ47Y3_U3uk3nk3m73mC3oC3tC3-U46U4CD5KU58C4xI4i74ZC4Q74ID4BD44a3za3xC3wI3z742D48U4FU4NI5dU5PC5AI4x74g74X74OD4I74ED45a43D42C47D4Ba4GU4PU4YI5vU5f75P75AD4wD4fU4VU4O74J74FU4BD4BU4F74JU4O74a74jC63D5qU5aU5JD52D4pU4d74VC4PC4LU4ID4GU4J74ND4TU4gD4q76BD5zD5jD5Sa5Aa4yD4mU4cC4WI4R74OU4M74OU4TU4Ya4ma4w7__0__05j75Va5Da51U4sD4j74dC4XU4U74SC4TU4X74da4qa4xC!4__05774yU4q74iC4c74Za4YU4Y74c74ia4pa!p__0", "" },
		{ 4, 44, "!___0!___0!___0!___0!A__06A768C67765767U!2__058U55754U59a5Ga5Tr5fY5qJ5_D61I5_C5-75xD5vD", "" },
		{ 4, 45, "!2__058U55754U59a5Ga5Tr5fY5qJ5_D61I5_C5-75xD5vD59U56U53U4_74y74x74_U55D5GY5St5dZ5pk5sI5t75qD5nD5lD4-U4xD4vU4sD4oD4nU4rU4wD54J5Gk5R75b75fU5fU5ea5ba5YD4oU4n74l74iD4fa4eD4gD4ka4uJ54U5DU5P75R75SU5Qa5NU5LD4Zt4bC4ZC4YU4SD4Ta4VU4X74iU4vD52D5CU5FI5E75C75975774Io4KC4NC4LU4HD4HI4JI4LI4W74hD4tD50751C50C4yC4uC4t743R43746745U43a43744I48C4JU4VU4f74o74o74lU4f74cU4e73pY3qU3rU3rD3ra3qa3rU3v745U4ID4Q74Z74XU4SU4ND4Ka4Ma3Za3ZD3cD3cD3dD3cD3cD3f73sU4374BU4JU4EU48U45a42a44a3La3NU3N73OD3ND3MU3K73QC3c73p73vC3_73wU3rU3oU3mU3o737U38C39738U36D34D3373AC3OC3a73fC3i73eU3YU3VU3SU3WU2xD2ya2xD2wU2uD2tI2sI2yC3A73LD3PU3SU3NU3GC3DC3A73EU2nD2ma2na2mU2iD2hD2gI2kC2wC36D39a3CU38I31I2yI2sC2xD2ca2da2da2bD2XU2VU2TU2XC2j72sC2tC2xC2tI2jI2XC2Um2eU2Va2Va2Ua2SD2K72HC2CK2Dm2X72dC2eC2fC2eI29C1z_1p12AK2BK2DN2FN29N25W1_h1uf1t_2F_2P_2P_2Q_2CW1cY1M40001Yc1hf1i11kc1hf1ef1YK1Tr1S81Wh1nc1n11nf1Qd1NX!2000", "" },
		{ 5, 31, "!_000!_000!_000!80001PX1OB1uK!B0001P11q_20m2Fz2n9!50001kc1sf1if1hf1ef1of26K2cm2th3J93sN!30001PN1nh2Kh2gN2RN2P_2QW2XN2s13RK3tN4HS4VU1ic1ph1wh25h2D_2jW3F_3XC3X_3R_3Up3X_3p94DW4MD4fU4rD2dh2jm2sW2xU38m3d_43m4M74Q74Tm4Vm4V_4dI4gI4q74-U5H7", "" },
		{ 5, 32, "2dh2jm2sW2xU38m3d_43m4M74Q74Tm4Vm4V_4dI4gI4q74-U5H73IC3Q73cD3bU3vC4QC4s750D57D5A757I55C58U5DC5N75cD5v73mC3yU4DU4PU4h75475Q75dD5iU5nU5l75f75k75s760D6AD6SU4EU4TU4oD52D5J75gI5yI6IU6L76TU6KD6GU6LU6RD6aa6oD6wU4dU5275LD5da5w76EI6hm6_U75U79D6-D6tU6vU6vD71U75U7B75DI5dI5v76DD6XU6xC7U77hD7jD7i77X77MC7HD7FU7JU7NU7Q75qI6BI6XU6oD6zD7ND7mU7qU7z77_77p77gI7aC7YU7a77b77ba6FU6fU6zC7B77MU7eU7wU88U8LU8G-85-7wU7r-7nU7n77n77nD6aU6z77BC7Q77YD7ha7wa8Ar8Tr8Yr8Lr89a7z-7tD7t77uU7uU6v77D77OU7UU7bD7kD7x-8Er8ar8pr8et8QD8BD7_D7-U7-U81U7AD7NU7VD7cU7kU7vU85J8Nr8ir8wr8rt8dU8QC8CC85U8578PI7KU7U77cU7j77s-83Y8GY8RY8kY8_Y8_J8oD8bU8O78L78SC8kC7VU7cU7kD7ta80r8Cr8Lr8Qr8dJ8vU98U90C8qI8g78iU__0__07gU7n77t77_r88r8Hr8Ka8Or8ar8nU!6__07qC7wI7_788D8Da8Ha8Ka!9__07yI82U87D8Da8Ha8KD!A__083789U8ED8GD8JU!B__0", "" },
		{ 5, 33, "83789U8ED8GD8JU!B__08878D78E78HU!C__08D78EC8F7!D__08H7!___0!___0!___0!i__0", "" },
		{ 5, 34, "!___0!___0!___0!r__0A5CA779-79pU9cD9U79T79SU9IC!5__09zU9wI9wCA17A479vU9iU9cC9ZC9X79P7!3__0A7U9w79g79f79d79o79xU9rD9cD9RY9MY9CU95J", "" },
		{ 5, 35, "!3__0A7U9w79g79f79d79o79xU9rD9cD9RY9MY9CU95J__0__0AvUARUA379aI9CC9H79K79R79iU9eD9HU94D8wU8kU8gkAo7At7ArUANU9r79E78sU8uU8-U94U9MU9LD8_D8n78a78N78O7AbUAd7AdCAAC9d792D8lD8hU8jD8p78zD92D8na8X78L789U8BCAS7AR7AIC9tC9M78xa8dD8aU8WU8XU8gD8kD8WD8IU87U7yU7x79wI9wC9jS9Pu9DJ8pY8U78O78JC8HU8KD8I78G78977-D7pD7qU9RC9SC9MJ9GJ93J8eJ8IU8AI86I7_C7xC7uD7sD7lI7eI7ZC7V797C8yI8oY8mr8lr8Pr7-Y7vI7hI7SC7R77PU7LD7A773I6yI6t78g78QC8Hr8Lr8Nr7_r7fJ7OI77I6wC6vC6s76jU6d76UI6KI6F78Mr86r7_o82r7gr7Fr6vC6c76SC6D76AI6575_D5xU5rI5kI5dC83r7nY7jr7Lr6tr6RS67C5uC5dI5SU5N75Jm5GS5EC5775074xD7nD7XD78-6g-6BD5jC5OC59C4tC4s74n_4Cz43f3u13qz3r13nf7i779C6d767D5dD5BD4o74Z74S74O_3m937z2tf2Nz2K12Lf2M97TD6x768D5da58D4ga4G73_I3um3L12iz1xz!30001L47OU6dC5m75Da4eU4AD3Wm31m2ef23f1Kl!50007B76II5SI4n74A73aI2vI28f1P1!700076C6FI5J_4cI3yI3LI2Rh1Rc!8000", "" },
		{ 5, 36, "76C6FI5J_4cI3yI3LI2Rh1Rc!800073I66W57_4QI3nI2_K1j1!90006qm5um4wC4JI3cW2Lf!A0006VI5b74m743C3FW2Dz!A0005wm5CI4SU3iC2Vz1a9!A0005PI4mU45U3Ch1c9!B0004ph4Eh3dN2F9!C0003mz3CN2df1O6!C0002mK2H41d41OE!C0002411cN1SE!D0001Rh!_000!r000", "" },
		{ 5, 40, "!_000!_000!O0001Ny1SE1YE1VV1RX1Oy1LZ!70001LE0001k41mh1pu1oj1mN1nN1m11dc1X11S11Ly!20001OE1Y81SX2E42F_2Ck2E72GN2FC2HI26N1th1n11Zh1R81QX1PV1Y41l11kN2aa2ca2XD2a32cI2a32V32MU2Ca26W1tc1hK1ef1e11ph1yK1vN2ka2ka2nU2m32mI2l32f32V32N32JI2I_26N20h20f2BI2Ba2Ba2sU2x331D3032z32w32p32g32Z32VI2UI2S32P32PI2P32RD2S32sU2ya3Aa3CU3A33933132x32p32jI2gI2e32fD2e32e32g32g32sU33U3ID3O33R33R33G33A33332-32v32rD2sa2t32v32y32yD", "" },
		{ 5, 41, "2sU33U3ID3O33R33R33G33A33332-32v32rD2sa2t32v32y32yD2p333C3IC3SU3bI3j33bC3U33M33J33D33AD3AD3C33FI3K33GD2mC31C3FC3UC3jC3tC3uI3oU3h33c33X33U33U33Y33d33j33i32jI2yI3BC3TU3j33qI3vI4533_33wk3sU3q33q33v33_34634432f32tI3733PU3h33pI47C4LU4LU4Fk4Ck4A74B34G34N34U34V32bC2qI35I3NC3hD3_D4J34aD4ba4bD4XD4VU4X34dI4kI4sI4u32bk2qI35I3RI3jD42a4PD4fY4iY4rR4sR4rJ4t34-I5635A35DD2cY2qk35C3Rk3lU48U4VD4lD4yD53Y54a5375CI5K35Q35U35XD2dr2qr38Y3SD3nU45U4TD4ka4-U58D5735FI5R35ZD5f35jD5m32eo2vo3BY3VD3pt46R4Qr4gr4wr59U5IC5UC5eD5mD5r35w35w32go2yo3Er3XR3rR49o4So4ko4yr58I5M35Z35jU5qD5x35-35_D2hr2zY3Gr3ao3uo4Co4Vo4mr4xU55I5MI5b35kU5sD5z35_360D2hY3073IY3do3za4HD4YD4or4zr5B35R35b35i35q35wa__0__02kU30C3JY3fx42a4MU4fU4uo55Y5IC5RC5Z35h3!3__02pU3573MD3ja49D4S74kJ4zJ5BY5Ko5So5aY5iI!3__02wU3CU3UU3sD4CD4Uk4oJ51U5Gr5Po5Xr5fY5oC!3__030U3JU3cU3xD4Fa4YC4qk54k5LY5VY5dY5lY!4__0", "" },
		{ 5, 42, "30U3JU3cU3xD4Fa4YC4qk54k5LY5VY5dY5lY!4__03AC3UU3lD41D4Ja4b74rU51J5Kt5XR5fR5mR!4__03OD3ba3qa43a4La4c74r751Y5Et5Qr5br5lr!4__03ca3qD3z74ED4Qa4a74nC4yU57r5IY5RY!5__03rU3z745D4Ga4Qa4bD4k74v752D5AD5HY!5__041a47D4DD4ND4VD4dJ4nU4rD4za54D!6__04CD4HU4ND4XD4bU4jD4nD4qC4vU4_D!6__04NI4SI4Y74cU4hU4k74o74qC4tI!7__04YI4eI4h74lD4nU4q74r74q7!8__04jC4nC4qU4sD4uU4t74s7!9__04q74t74yD4yD4yU4vC!A__04w750756U53D!C__04xC51758U!___0!H__0", "" },
		{ 5, 43, "!___0!___0!___0!z__05m7!D__05yI5tC5oU!C__06075v75n75hU", "" },
		{ 5, 44, "!C__06075v75n75hU!B__05_75w75o75f75YU!A__05ya5uD5pU5gU5WU5N7!9__05zC5oD5ja5XD5OD5DU54C!8__06375r75eD5SD5GD54D4xD4n7!7__06975-D5jD5Ra5Ga4-a4pa4cD4R7!6__06G76675s75V75Fa50a4la4Xa4JD46D!5__06KU6BU5_D5jm5M757D4sa4aa4Ma49a3-D!5__06GU66U5ua5cC5JD51a4ia4QD4DD41a3rD!4__06Pa6Da61U5qD5Xa5Ga51U4jU4R74DC3y73g7!4__06Oa6Ca5-U5la5Wa5GD5274nC4V74E73vU3d7!4__06O76CC5_C5l75Va5Ia53U4o74X74CC3sI3aU!3__06W76NC6CC5-75kU5UD5Ga53D4rD4ZU4D73uC3ak!3__06TU6L76A75y75j75TU5HD53D4ra4aD4DD3rU3Tu!3__06N76ED6675r75eU5QU5EU52a4qa4YD4873m73OJ67U6DU6J7__06GC68U6075oD5cD5P75D75074mU4S744C3hk3Io5vD5yU61C63I64I5-U5xC5mU5bI5QC5DC4zI4iU4N73-C3et3Ho", "" },
		{ 5, 45, "5vD5yU61C63I64I5-U5xC5mU5bI5QC5DC4zI4iU4N73-C3et3Ho5lD5kD5n75q75tU5vY5sY5mU5cC5OI57I4sI4bD4IU3wJ3bt3Fo5YD5Xa5bY5gD5jU5oY5pY5iD5aD5LC52C4nC4UD4CD3tt3Zt3DR5LD5Ja5OY5VY5aJ5eY5kr5fa5YD5I75074lC4TD48C3oJ3WR3DR5775675BJ5HY5NY5Tt5XZ5Xr5SY5Fu4zk4jk4Q74573nJ3VZ3CR4t74wC4yI52k58Y5Fo5It5Ir5LY5Au4wS4kI4RY45k3nt3Ut3CR4e74gC4k74pD4wD4_R54R58Y5DY57C4zI4nI4UY45J3nt3Rr39R4Ma4T74W74aU4ga4lr4qR4ut4zt4y74q74mC4VU46J3nY3NY37R44a4AD4I74M74RU4VY4ar4ft4jJ4j74fC4c74ND43U3jD3LY33t3o73u73_U45U4AU4ED4Ia4Lk4NC4NU4KU4LU4673xI3a73Ea2yD3WU3c73iU3pD3uU3zU41D41Y42J41U43U45U3xI3oC3Ra36a2nD3EU3KU3SU3ZD3g73hC3lU3la3la3k73mC3p73f73Za3Fa2wa2jD2xD33U39U3JU3R73RI3R73Sa3Qa3QU3RC3Q73Ma3Ma31a2qD2hD2eU2mD2rU2-734U37D36a38a37D35U33C33736U36D2xD2mD2SU2AK2Q72XC2ZC2hD2la2ma2ma2na2mU2m72lU2nU2ma2eD2ZU2EC1Yc20N29C2DI2IC2Lk2Om2N_2O_2N_2MU2J_2IK2JN2MW2O_28W0001Yc1kf1jf1m11l11m11mc1pc1t11q_1n_1nf1kf1mc1sc1ef", "" },
		{ 6, 31, "!_000!H0001Of1ef1d1!B0001KX1Rp1km1yS1yS!90001KV1R81hf27a2Ta2Sa2Ma!30001Nd1Sy1Xy1Y81a81cT1Zi1t12Pc2uS2y_2xN2vp0000001MV1Sf2B_2DN2Hz2K12N12W92l93E13fz3o13vf43f3w10000001Wf2Zn3BN3F13Uf3bh3h13s94Fz4Z14q152h56N5Al5CK0001Yp2Vn3TN3r740U4ED4UD4iU4zC5E75TU5jS61a63a65r5yr1uK2Uf3RN3w749U4QU4gU4vU5FU5WC5l761S6dD6ka6ir6fr6Sr2n93RN3uI4M74g74-75M75d75t763U6La6na7DD7La7Fa7Ca6xU3sN46I4SI4vU5H75i76B76UU6ZD6dD6sD7KD7oU82a7va7ka7YU4VU4hU4z75Q75o76GI6k76-C7877IU7QD7pU8H78dD8T78H78374rD54D5W75wU6B76eC6_D7EC7O77h-7vr8678WD8oa8tD8l78T75H75hU6076JU6d76-U7ED7U77lD80D8Aa8MD8hD8yD91D95U8q7", "" },
		{ 6, 32, "5H75hU6076JU6d76-U7ED7U77lD80D8Aa8MD8hD8yD91D95U8q75v76ED6OC6hI70C7DU7U77dU7rD85a8KU8XU8q795U9BU9GC94C6SU6ea6o773I7C77O77W77eU7sY86r8OD8g78x79EU9M79OC9CI6wU6-U7677FU7MD7TD7ca7kY80r8Dr8UI8mC93C9LC9W79R79F77B77FI7LU7Q77WD7ea7na7wY87r8Lk8bm8tC99C9NC9ZU9Q79B77Q77RI7WI7bI7hC7p77zU87r8Hr8YJ8oJ8_C9DC9S79aU9PU9AU7ba7cI7hI7mI7sI7--8Cr8Vr8mY92Y95J9879NU9aU9gC9WU99U7nD7n77sC7zC81C8GY8hY8zY9DJ9D7!4__09RU9177uU86U8FC8LC8Ok8e-8uY9Au9JJ!5__09EU8pU81U8R78eC8hC8kk8vU96k!6__09ID91U8qU8PI8nC8w78z791U!8__090U8u78jC8kC91C!A__08qU8hD8b78Z7!C__08X78NU8K78KC!C__08C784D82783C!C__07x77qC7nC7oC!C__07l77gC7fC7dC!C__07d77c77Y77WC", "" },
		{ 6, 33, "!C__07d77c77Y77WC!C__07cI7ZD7TU7QC!C__07aI7Va7OD7J7!C__07Ya7Ra7Ka7BC!C__07Va7ND7EU74D!C__07RU7I77976-a!C__07MY7EY75D6v7!C__07Nr7Eo75r6ur!C__07Nr7Fr75r6wr!C__07OY7Fr76r6wr!C__07ar7Io78r6zr!C__07pr7Zy7Hr73Y!C__08477rY7cr7JD!C__08M789C7vD7dD!C__08Z78HC8077s7!B__08dC8V78J38577y7!A__08fU8QU8FU87D8177s7", "" },
		{ 6, 34, "!A__08fU8QU8FU87D8177s7!A__08HU84C7uU7oD7i77g7!9__088C7x37mC7dD7Za7W77W3!9__07-37p37e37WD7QU7M37I3!8__080I7sC7h37Y37QU7J37D3743!8__07wI7lI7d37V37O37H37936-I!8__07rI7kC7b37U37M37E37536w3!7__07yU7qU7jD7c37UD7ND7F37636wI!7__07xI7q37iD7bI7U37ND7FD7836tU!6__08237w37p37i37b37T37M37F37536kD!6__081a7vD7n37h37aa7Ta7MD7E37136e3!6__08037u37n37iD7c37T37M37G36v36V3!3__08QD8Hx8Ax80I7tI7o37lD7hD7a37T37N36z36X3__0__08q78o78eU8OU8Ea83I7t37p37o37l37i37b37W37436d39IC96I8xC8uI8kJ8XU8I387D7xa7t37v37y37t37iD7eD7E36lI9P79EC94C8w78mU8ZU8L78B37_D7x383D8838737_D7ja7Oa6tD95J93k8w78qD8m38a38B381I7xI7w37z380D84383U7rD7TD6q3", "" },
		{ 6, 35, "95J93k8w78qD8m38a38B381I7xI7w37z380D84383U7rD7TD6q38gk8k78iU8kD8mU8PU7x37pI7iI7i37k37na7sU7rD7Wa79a6fC8O78U78c78g78j78D37tD7iD7X37U37V37YY7cr7RY73Y6mo6Jk8BC8J78RC8aC8dC8CU7uD7h37QI7N37Ma7Lo7Bo6_r6fo6Oo5xk7x78578D78L78SC8AI7kI7VC7H378D72r6vo6ko6Zo6Ho60o5d77qU7uU8038138377nI7NC7836vD6mD6er6To6Go61o5oo5Zo5F37V77Y77X77YI7YC7K37136mD6WD6MY6Dr5_o5lo5Xo5Fo52t4gN6t76uC6t76v36uI6lU6VD6Ha61r5rr5Zo5Lo5Ao4wo4ft4913T96F76D76D76ED6E366U5vD5hr5Qr54j4vZ4ho4Yo4LZ3b12wz2Mh5dC5d75ZU5ZU5WU5L75EU50D4V13hn3f93f13hK3Ez2Vz1lh1Zr4xD4ta4qD4m34i74bC4X74313792In2Iz2H12I11-11Y41RX1MV3nf3h13ef3hh3hf3c13Qz2d91o90000001Nr1Q81SX1LV0000002M92Iz2K12Q92Rn2L9249!90001L41KB!_000000000", "" },
		{ 6, 40, "!u0001NE1S81S81Pd1NK1PN1Tc1ZN1XW1Nh!50001LX1U61sK1tJ1qW1tf1x31_h22W2331wf1qc!40001RK2LN2Xr2Y32R32PW2RI2V32ZI2X32VI2VI!40001vf2Rk2c3!22w32uI2v32w32v32r32p3!30001MK1zf2U32t33A33933733633833A33A3393383!30001Uf21f2UC2s33733933833J33O33R33S33U33T3!30001bf21f2TI2o33133933K33X33d33h33k33n33o31SX0000001Th1p12Dh2XI2o33233E33R33g33n33v33y341342I1kN1c81dj1vf2EW2RI2d32u33233F33V33o33z34634C34G34I31vN1tm20_2F32O32a32k32w33533I33c33v34734JD4Qa4V34a32Ba2Aa2II2R32Y32j32s33133CD3P33h33y34A34Na4Ua4ea4k32S32TD2Y32c32i32s32_33933L33X33m33-a4DD4Ra4bx4lr4tY2g32iI2kI2o32w33333C33L33W33k33w345a4Kr4Vo4eo4oo4wo2yD2xD2z33533A33H33P33X33j33v34334EY4Oo4Yo4ho4ro4-o", "" },
		{ 6, 41, "2yD2xD2z33533A33H33P33X33j33v34334EY4Oo4Yo4ho4ro4-o3GD3HD3H33Q33U33cD3gD3nD3y341D4CU4Jo4So4co4lo4wo53o3i33dD3e33l33p33ua3uD41D4434AD4Hk4No4Wo4fo4qo4_o58a4434033_343346346a47D4934B34GJ4LJ4So4ao4jo4ro4_o59Y4V34M34M34O34L34K34K34JI4JC4Nt4SR4Wo4eo4mo4to4_o__04u34lI4gI4dI4b34Z34Y34W74U34WY4ar4do4lo4oo4vo__0__05DD5634-34wI4s34mD4k34iU4gU4hr4ho4lo4oo4ro!2__05XD5Q35I35C357J52D4zD4uY4qo4oo4mo4oo4ro!3__05m35f35W35Q35JJ5AJ54J50Y4xo4uo4so4uo!4__05w35q35k35e35XJ5Mt5Dt56Y52D4-Y!6__05_D5wD5p35j35dY5To5Ko5DU583!7__060D5-35u35n35hY5Xr!___0!V__0", "" },
		{ 6, 43, "!___0!___0!5__04w34xa!B__04tI4t34uD4v34wD!A__04tC4tI4tC4tD4tD4s3!9__04tk4tC4t34q34pD4oD4n3!5__05Ft58k50t4wI4tC4s34q34n34l34j34i3!3__05RY5LY5EJ57C50C4xD4sC4pI4m74iU4gI4eU4bU__0__05bU5WD5Qa5Ja5DU5674_74vC4pI4mU4ha4dD4aD4XD4UD5m75hC5c75VD5OD5IU5C755U4-D4t74oU4i74d74XD4Ua4OD4HD5oU5j75b75TC5NU5H75B754D4yD4sU4ka4dU4WU4RD4KD4CD47D5hU5bU5SC5KC5K75F75AU52U4w74o74h74Y74RU4IC4AI42C3uD", "" },
		{ 6, 44, "5hU5bU5SC5KC5K75F75AU52U4w74o74h74Y74RU4IC4AI42C3uD5YU5QU5IC5D75FU5BU57U4_C4uC4m74c74S74JU4AC3-73oU3eD5N75G758757U59U56a52U4uI4mI4cI4UI4JU48U3yC3mC3aD3QU54C4yC4s74sD4sD4pD4l74dC4XI4PI4FC44U3wD3m73Za3MD3B74n74fC4YC4YI4X74WU4T74MC4D74673y73qU3gU3XD3La37U2w74R74IU4EC4CI48747U40U3wU3qD3l73dC3U73MY3GY34a2wU2mC46D3-D3uC3qI3k73gU3aU3Wa3Ta3O73H73BD36r30Y2tY2kJ2dC3-D3q73hC3aC3Tm3Om3GC3Aa37a3272xU2tY2qr2nR2ft2aJ2UU3rD3cI3T73K73Dm37m2_I2uU2oD2kD2hY2br2YR2YR2UJ2Su2JU3g73TU3JD3AD2z72s72l72fU2c72Yr2Sr25o25t26h27c2711uc3d73OD3ED30D2oU2fU2ZD2W72Qk2Go1wo1eZ1d11cc1e11d11Sj3aU3KU3472q72c72X72Nm28f21f1lc1Tj1PX1LX!30003ak3Cu2yI2kI2aI2FC1l_1bc1cc1Nj!60003Tu37J2rI2gI2FN1kh1MZ1K8!80003OJ2zY2jI2FI1kN!B0003Io2uo2QJ1ru!C0003Ho2uR2QZ1ru!C000", "" },
		{ 6, 45, "3Ho2uR2QZ1ru!C0003Fo2rR2PZ1nh!C0003DR2rR2O41k1!C0003DR2sR2OR1kj1LX!B0003CR2tR2O41j11OX!B0003CR2vR2No1kf1NX!B00039R2tR2Lo1jZ1NV!B00037R2qR2HR1hK1KX!B00033t2nt2EW1hN!C0002yD2iU2CU1fN!C0002nD2d727N1if!C0002jD2Wm21f1UK!C0002hD28m1eN1P8!C0002SU1qu1bX1NV!C0002EC1k41XV!D00028W1gj1SV!D0001ef1S8!E000", "" },
		{ 7, 12, "!E0001Zf!E0001Uf1xf2Hg!D0001Zf1_f2Os!D0001ff26h2Zg!D0001ff27h2dP!D0001bc23N2gs!D0001U128N2ms!D0001Qf2FK2xs!D0001kf2V430-!C0001Nj2442ad37d!B0001MX1gB2BT2gT3Ad!B0001Rh1u42PT2vT3KT!B0001d126j2bd32d3YT!B0001e12Aj2fd3Fd3ry!B0001g12EW2u-3ad49d!B0001j12Lp33p3wP4R-!B0001f12Th3QW4JP4kT", "" },
		{ 7, 13, "!B0001f12Th3QW4JP4kT!B0001Sc2Rn3jK4cp4zP!C0002Mn3i94uW5HP!B0001mh38f4Fh5MP5Pg!A0001yz3J14ll5Is5Rs5TP!90001tz3Rz4xW5EL5Os5Ug5UP!60001Pl2Dz2Yf3C14hW59s5Ls5TP5Ug5UP!50001Od29f36f40h4QK53s5Gs5SP5TP5Us5Ug!50001Ml2Of3UK4NP4tP59g5Ng5TP5UP5UP5Ug!60002Qz3dh4QP4tP5Fs5Ns5Us5Ug5Ug5Us!50001Ml2U13hK4RP4wg5Eg5Os5Us5Ug5Us5Us!50001T42R93fW4MP4wg5Dg5Os!25Ug5Us!50001Zr2Q93iP4Jg4tg5Bg5NP!35Us!40001MV1ey2Mh3TP4Cg4lg57T5Jg5U-5Us5Us5Ug!50001eX28l3KN47s4as51d5Er5Qd5UT5UT5Ug!50001SE1kr2e13l64Ms4pT53d5GT5Uy5UT5U-!60001VE1ol33f43p4XT4sT57T5Jy5T-5Ts", "V911608TA11608SB115_8VC116MVRD115_8UD136KbQE115-8VE116JbTF116ObPH12608SH216KXSI156FEVI126OVTJ126JEVK11638PL12608TL126CEVL126JVQO11608TO216HbUP226JVRQ11608VR116QEUT11608VU115_8" },
		{ 7, 14, "!60001VE1ol33f43p4XT4sT57T5Jy5T-5Ts!70001b427n3Fn4Ji4bT4tT53T5Fg5Sg!70001Nj1mc29n3Jn4I64ad4nT4zP5GP!80001Vc1sc2D93Qn4CK4Vg4kP51P!90001Mc1nf2Gn3Bn3uz4Tp4mg!A0001Qf1q12NK37W3wp4MP!B0001f125P2oP3dg3zg!B0001Xr1yP2dP3LP3bP!C0001Xp25p2kp3AP!D0001Zf1zN2TW!E0001Yc1k1!_000!b000", "" },
		{ 7, 31, "!_000!30001d11Y4!E0001yS1sY1cV!D0002Ma2Ja1yx1cX!C0002vp2mJ2W71xa1dX!B0003w13du3J_2i_26p1VT!A0005CK4cK4Am3a_2_K2711M6!90005yr5St4xR4OR3uZ3EK2H11r11ch1Qh!60006Sr62t5aR58R4it45Z3Sh2nz2Sh2B41-11Pf!40006xU6fJ6Fo5po5Rt4y44Rj3tf3F12z42ef1rc!40007YU7AJ6vD6Vo69o5qR5L44uj4R14093Y92nn1nn!30008377mC7OU75D6nr6Ro67o5kR5Qt56U4gp3n12wz2ON21W1dS1Oh8T788C7sU7WU7Gu6_r6fo6OR62t5nJ5NU4yW45f3Pf2sp2XW1i18q78V78C77v77h77Sk7Dr6yr6hY6NJ66U5gU5Fm4c_40_3LN2Wz", "" },
		{ 7, 32, "8q78V78C77v77h77Sk7Dr6yr6hY6NJ66U5gU5Fm4c_40_3LN2Wz94C8l78PC8377rU7g77YD7Na79D6vU6ZU66U5gD5Ia4hU45C3Kz9CI8yC8cI8EC7zU7pD7eD7Ya7QD7D76z76aU65D5ea5CD4fC4IW9F79278i78J784D7wa7ma7ga7cU7S77F76-76XD65U5ja5RU4w49B78w78c78J783780D7sa7oU7z77o77Y77H76xU6WU6AD5-a5qD9AU8qU8X78H78077-77zU81U84D7qa7W70000006fY6OD6FD66a99U8jU8Q78AD7xD7u77s77p77nU7b77NI!20006QD6Ia60R9178cU8LD85D7sD7nD7kU7gU7cD7P77C76uC0000006QU66J5lJ8pU8cU8KU83D7tD7oD7dU7Ya7Oa7B76vC6TC0000005p75RU59r8qU8dU8K780D7tU7h77U77LD7BD6x76U76370000005874rZ4Y48jC8a78PU86U7oI7aI7OC7D76_76fD6ED5mI0000004Sh3r93R98Z78W78P78DU7xD7Z77H77176m76PD5-I5XI0000003O92e92Gn8KC8JC8DU84D7va7Ya7CU6vU6cU6CC5k75A74R_3Vz2P91eK00083C83C80U7zD7qa7QD7676r76TU5uD5ID4d_3Xn2Sn1a10000007oC7pC7p77m77X77A76t76a766U5XD4u_3o92d91f1!20007dC7cI7c77R77D76s76Z76A75m758_47n2_n1tc!30007WC7UC7L77876u76aU6DC5p75N74R13Mz2G11P1!3000", "" },
		{ 7, 33, "7WC7UC7L77876u76aU6DC5p75N74R13Mz2G11P1!30007QC7L77876yC6jU6JI5vI5W74_744K2-N2IN1V1!30007J77976-I6oI6TC63I5fI5A74g73tW35I2Nh1Y1!30007BC7076qC6eI6KC5x75V74wU4LU3iC2_I2FK1Yc!300074D6tD6hC6TI6C75n75J74nU4BD3Z72uC2Eh1cc!30006-a6n76b76O768D5jD5E74eU42D3U72t72Dh1c1!30006v76iC6V76J761a5ga5B74bC3-73S72u72Hf1e1!30006ur6gr6T-6HU5-I5dC5BU4XU3xD3T72xC2Ih1f1!30006wr6io6Vr6Jk5_I5dU5FU4Y73wU3aU3472Gk1ah!30006wr6ko6Xo6LY5-U5dU5FU4d73zU3eD3AU2Ok1ak!30006zr6nr6by6Pr6575l75P74jU43U3hD36-2Ok1cN!300073Y6sD6ga6Uy6ED5yU5UU4nU4AD3cY32Y2Kp1jh!30007JD73D6o76b76N76775a74vU4CD3ea32D2PU1lm!30007dD7LD6-U6m76YC6J75lC5074IU3jD33U2QC1hc!30007s77X77DU6wU6hC6R75nU55U4PU3q73A72KN1Yf!30007y77iC7LI6_76kI6S75rU5BU4W73y73MC2J_1MN!30007s77i37MC71U6j76RC5qI59I4XC3yU3NI2JW!4000", "" },
		{ 7, 34, "7s77i37MC71U6j76RC5qI59I4XC3yU3NI2JW!40007g77Y37ED6va6dU6GC5iI5474SU3tU3Jm2GN!40007W37O373I6lC6SD6875a74-U4NU3m73G_2A1!40007I37936tI6X36ED5uC5O74lC4EC3n73Em2Ah!40007436y36f36L35-C5bC5674gC4AC3mU3Fm2B_!40006-I6q36ZC6A35lI5Ek4kU4KU3-D3eD3E72B_!40006w36lD6W35wU5Nk4qk4GD40r3mr3OD2zU2DK1Wf!30006wI6i36MD5hU54J4VJ45r3ro3aZ2sf2I11xc!40006tU6Ya69D5S34sJ4LJ40o3Zj2Lz1mz1h11W4!40006kD6Q35tU5ED4iU4Ck3QN2D11T61Yy1XV!50006e36E35hD5434X346C39f23N1gX1YV!60006V36335Z34-34P341_30n1rf1aE!70006X36535X34v34NI3Hn26n1TB1NE!70006d36735Y34w342h2az1Qz!90006lI6GI5f354I3uf2cf!A0006tD6M35k356m3t12a1!A0006q36EI5a351D4BW2oz1X1!9000", "" },
		{ 7, 35, "6q36EI5a351D4BW2oz1X1!90006fC60I5Q34vD4E33JK211!90006Jk5hk5F34m34633N32ZW1q_!80005xk5S35434h34733HI2T31oN!80005d75J34z34a33s_2_W2Hh1dc!80005F34x34c346I3GW2Om1df!90004gN47h3k93Ef2Yz1kf!A0003T933N2ff2WN1kz!B0002Mh20j1nI1a_!C0001Zr1TX1LX!D0001MV!_000!r000", "" },
		{ 7, 38, "!W0001lf!E0001h_2I3!D0001g124_2f3!C0001Lc1kf2AI2i_!C0001Nf1of2CK2-1!C0001Qc1rc2Jh3L_!C0001Uc1zc2cN3Y_!C0001hc2Gf2y_3q_!B0001X127N2nI3Y_4PI!90001MX1ah1uN2aI3MI4BI4vI!90001M81bh2F732I3qN4m_5YI!90001Ky1oC2hC3YW4SW5NW6GK!90001Xh2H_38I3w34o_5ph6nW!80001Yf2312j33L342157z6G17Hz!80001nh2Gm2_D3ba4C95Pn6Xz!80001MZ1sm2d33Ia3ra4P15W16gN000", "" },
		{ 7, 39, "!70001MZ1sm2d33Ia3ra4P15W16gN!80001Sy1_c2mI3Q33z34aI5aW6iW!80001XX1x_2m33N33y34ZI5a_6dW!80001Zt0000003LI3u34ZI5Y_6Y_7JI!70001bf0000003OI3w34VI5M_6KI7E3!70001gc1_c0003Q33vD4S35G365I6z3!70001k125f0003S33y34R35735-36m3!70001o10000003V33_34S35535q36c3!60001Rc1u10000003Xa3_a4TD55I5mI6S3!60001Z11_f!200040r4VY5635kC6NU!50001NK1nf28h2XZ32r3RY0000005Eo5nr6Ja!50001hh25Z2eo3Cr3WY!20005Oo5ro6Gr!40001Z822r2Xr31o3Oo3hY3xY4Qo4_r5Sr5uo6Ho!40001e42Dx2ko3Co3bY3wI4IY4oY5935aD5ua6CY!40001sN2Qo2vo3Pr3n34B34aU4x35I35g35uD6Ba!30001KK21K2bo33r3Va3v34I34kD5335P35iI5w3693!30001Uf2512gu37a3Ya3y34P34pD5935X35m35zD6BD", "" },
		{ 7, 40, "!30001Uf2512gu37a3Ya3y34P34pD5935X35m35zD6BD!30001ic2RN2pD3DD3e34234U34v35G35b35pD61a6Ga!20001bf2Ah2bY2yY3J33h34634a35035O35e35s364a6KD0001N41ef21N2Qo2mo3733S33q34B34h357I5T35k35z36A36Q31qc1x12F42To2fo30D3H33e33x34L34p35C35Y35s36636L36b32VI2U32bJ2lY2wD3B33V33m34234UD4v35H35d35x36C36S36lD2p32o32vJ32D3A33SY3gD3w34Fa4ga5135L35h35-36F36V36r33833933CD3JD3Vr3gr3s34734TD4p35635Q35j36036G36X36uD3T33T33Ta3cD3no3yY4834P34h34z35G35W35r36436J36br6zo3o33n33pD3vU46Y4GD4SU4g34s35635N35e35u36736NY6jo74o42I44347I4F34OD4ZD4i34t35235H35XD5l35y36BU6Vo6po79o4I34L34QI4W34fD4n34t35235E35Ra5g35r35_36Ea6Zx6uo7Eo4a34f34j34o34u34x35235C35Oa5d35n35wI6436Ja6da6yD__04k34p34va4-35335735C35Pa5b35k35q35_36A36N36i3__0__04tY4zD5335935E35G35N35a35h35n35u36436F36T3!2__04wo51o5BU5H35L35P35Y35i35l35r35-369D6Ma!3__04-o57o5Ia5O35S35Z35i35l35p35wI643!5__0", "" },
		{ 7, 41, "4-o57o5Ia5O35S35Z35i35l35p35wI643!5__053o5Dx5Na5T35Z35f35l35o35s35yI!6__058a5Ia5Q35V35a35f35l35q3!8__059Y5JD5P35T3!___0!___0!___0!f__0", "" },
		{ 7, 43, "!V__06M36MC!C__06I36GD6DD67Y!B__063D64Y60R5zo5uo!9__05m35oa5qa5qY5nR5ko5iY!8__05Z35YI5X35YY5YR5Wr5Wr5Ur__0__05635CD5ND5SD5X35W35Q35M35KI5I35G75GY5IY5IY5JU4xa4_a52D5935H35M35Q35NI5HI5BI56I54353U54D55J57J56a4wD4wa4yD4_356D5CD5HI5DI5735034v34tU4sU4tD4wD4xD4tD4s34t34t34u34xU52U5835534zU4sI4l34i34h34h34jC4kk4fJ4n34nI4m34m34rU4x35134yU4qD4j34d34ZC4Y34X34WI4Xk4SJ4i34gC4e34e34j34p34v34n34g34bU4VU4R34P34OD4MD4IY49Y4bU4X34VU4UU4YC4eI4hI4cC4b34VU4OU4HD4F34Da4Ba43a3yr4UD4OU4K74I74NU4S34W34VD4RU4J74B746345343U3-U3ua3nr4HD4CD46U4574674974FU4Fa4DD4673_C3v33u33qC3pC3kD3er47D3_D3uU3t73t73v73xU3-U40U3uC3mC3i33cD3aI3ZI3YU3Qo3uD3nD3eD3Z73Z73a73dD3hD3iD3eU3W73RU3MD3KI3LI3KI3BU", "" },
		{ 7, 44, "3uD3nD3eD3Z73Z73a73dD3hD3iD3eU3W73RU3MD3KI3LI3KI3BU3eD3UD3MD3HU3FC3F73ID3MD3PD3LU3E73AU34D35U37C36C32J3QU3F73773172zC2z731D33a37a32a2za2uD2oD2mU2oU2nU2nU3B72-72t72kC2h72j72mD2pa2sa2na2ka2Za2MD2J32IC2I72IU2w72k72eD2XW2LN2OU2Q_2VC2ZD2Va2PI2D71yN1qf1pN1px1mx2mC2dC2VU2C11yf1__22h22K25I23m20W1s_1Uf1Mh1OX1QE1PE2dC2UI2GK1tc1af1af1dN1fh1gW1g41fu1PZ!40002UU2JU1vf1Yh0000001MV0000001NV1MV!50002JU1vm1bt1NV!C0001uc1by1SV!D0001Sj1NE!_000!q000", "" },
		{ 7, 60, "!_000!_000!_000!_000!W000", "V4124GE" },
		{ 8, 0, "!_000!_000!50001Of1gN!D0001U11of2BU!D0001Zc1-f2TI!D0001hc2Eh2tm!D0001nc2EN32Z!D0001ic2Cj32R!D0001hc27j30Z!C0001Mc1mc2Bj2gZ!D0001Wc1-f2ZS!E0001bc26f", "" },
		{ 8, 9, "!_000!_000!_000!A0001Pc!D0001kc24c27W!C0001nc2E12gW2tg!B0001Nr1n12Jp2wg32g!B0001S81sP2Wg35P3MP!B0001PV1wh2e-36P3aP", "" },
		{ 8, 10, "!B0001PV1wh2e-36P3aP!B0001QE1xh2hS3Fg3og!B0001RE1yr2gd3Fs3q-!B0001RE1wd2dd3F-3q-!B0001PX1wd2cd3Cd3hP!B0001OX1wT2cd3Br3Wg!B0001Q81wd2cd3AT3UT!C0001gh2Id2td3IT!C0001Vf1zh2Xd2-d!D0001Zh2E42xd!D0001OZ1vB2gB!D0001bf29-2t-!C0001UW24W2WP2_g!A0001Uc1iW23s2bg2vP3Fg!90001qc25h2Fg2gg2-P3GP3eg!70001SN1vW2MN2eP2oP34P3LP3eg42g!60001Rc1sh2KP2ls2xP39g3RP3jg42g4Sg", "" },
		{ 8, 11, "!60001Rc1sh2KP2ls2xP39g3RP3jg42g4Sg!50001Pc1pc2Fh2fg2vg37P3VP3qP46P4QP4qP!50001N11rN2OP2oP31P3OP3xP4GP4VP4qP5DP!50001MN1vg2Wg2xP3JP3rP4OP4fP4wP5CP5KP!50001LW1zP2Zg32g3Ss3yg4VP4rg56P5Jg5Rg!60001zK2Zg30g3Sg3zP4XP4zP5CP5Os5Us!60001xc2Yg2zs3Ss3_s4Ws4-g5Cg5Ns5Ts!50001Of1z12Vg2_g3Sg3-g4Us4yg5Ag5Ls5Rs!50001Tf1_f2Xg32g3Wg3-P4Ts4xg57P5Kg5Qg!50001Uf22f2bg34g3Wg3-P4Tg4vg56g5KP5QP!50001V124f2cp34g3Xg3-P4VP4vg56g5KP5SP!50001Tf23P2fP37P3Xg3-P4Wg4wg58P5LP5SP!50001Zf2E12kg38s3Ys3_g4Xg4yg59g5Lg5Rg!50001wc2Yp2n-39-3c-47g4fg4yg59s5IP5Ns!40001fc2JN2c-2o-3D-3os4Kg4sg4_g58g5GP5JP0000001Xf1Rc1W128W2UP2hP2zg3X-45s4ag4xP54P5Dg5Fs5Jg00000020f20f28W2Ss2eg2vs3Us3_-4Og4kP4_P5AP5Ds5Fg5IP", "" },
		{ 8, 12, "00000020f20f28W2Ss2eg2vs3Us3_-4Og4kP4_P5AP5Ds5Fg5IP2Hg2VP2Wp2UP2XP2gP2sg3Rg3_g4Is4bP4sP57g5Cs5Eg5Gg5Kg2Os2lP2qP2ws31P37s3Qg3-g4Gg4Xg4tg53s58s5Cg5EP5Gg5Kg2Zg33g3Es3Ms3Vs3is42g4Ig4Ug4rg52g56s5Ag5CP5FP5Hs5Ls2dP3As3Sg3iP3_s4Ds4SP4hP4qg54g58g5Cg5Dg5EP5Hg5Js5Ns2gs3Fs3ig49g4Og4eg4tP4_P57g5BP5Eg5Eg5Fg5Gg5Is5Ls5Og2ms3Ms3tg4MP4gP4yg56g5AP5EP5HP5Ig5Hs5Hs5Ig5Lg5NP5QP2xs3Ug3zP4UP4rg53s5DP5HP5KP5MP5MP5Mg5MP5NP5OP5QP5SP30-3Z-42s4Wg4ug56s5LP5OP5QP5RP5Rg5Rg5RP5SP5TP5UP5WP37d3bd43d4Y-4vs5Gs5Sg5Vg5Xg5ZP5Zg5Wg5WP5XP5YP5ZP5bg3Ad3dd47d4dT4_d5KT5U-5Z-5dd5fs5fs5eP5cP5cP5dP5eP__03KT3md4HT4kT53y5JT5U-5ZT5fT5gT5gs5eg5cP5es5fg__0__03YT3-r4Pd4pd54T5Kd5UT5aT5gT5hd5h-5fg5cg5bs!2__03ry4FT4ed4wd5Ad5K-5R-5Vd5b-5dg5cs5aP5YP!3__049d4Wd4pd53d5C-5I-5O-5Sg5Wg5Xs5Xs5WP5VP!3__04R-4mT4_d5B-5G-5Mg5Ng5PP5SP5Vg5Ug5Vs!4__04kT4zT5A-5G-5Lg5MP5N-5Og5QP5Rg5Sg5Ug!4__0", "" },
		{ 8, 13, "4kT4zT5A-5G-5Lg5MP5N-5Og5QP5Rg5Sg5Ug!4__04zP59g5Hg5Mg5Ng5Og5Og5OP5OP5QP5SP5TP!4__05HP5KP5Ng5PP5Pg5Qg5Qg5Pg5Pg5RP5SP5UP!4__05Pg5Qg5SP5SP5Sg5Sg5Ss5RL5Qs5Rs5Ss5Us!4__05TP5TP!45Tg!35Ss5Ts!4__05UP5UP5Us5Ug5UP5UP5Tg5Tg5Sg5Ss5Ss5Ts!4__05UP5UP5Ug5Ug5UP5UP5Ug5Us5TP5SP5Sg5Ts!4__0!35Ug!25UP5Ug5UP5TP5SP5T-!4__0!25Ug!75UP!5__05Us!25Ug!25UP5Ug5Ug5UP5UP!5__05Us!45Ug5UL!25Us!6__05Us!45Ug!35Us!6__05Us!35Ug000!25Us!7__05Ug5Ug5UP5Ug!20005Ug5Ug5VP!6__0!45Ug0005Ug5Ug5Vg5WP!6__05U-!25Ug5Us5Ug5VP5Wg5Yg5Zg5dg5hg!4__05Ts!25Tg5Us5Vs5Wg5Yg5ag5eg5ig5mg5qg!3__0", "18215_848115-849216MX79216HVB9115_88A136GECA115_81B126HX4B216NE7B116JbDB116080C126FE9C316IEEC116083D226Ib7D156JXAD316KEFD115_81E116JE6E1167E8E226IXBE316Eb2F116JE4F136GECF216JEGF116080G116Kb3G126N89G216IEDG126O8AH236FEEI136LFHI116084J316Db4K216BbBK116NbDK116JV0L146IX7L226FbAL126DEHL116085M126KVBM116MbDM216GE1N126JE4N116EE8N116HECN136FVGN126083O136FX6O136KVDO116JE4P216HX0Q126JV4Q116NVFQ116082R126ME7R126CXER116083S416IEAS216DEDS116083T116KE5T216N88T1369XCT116180U11608BU116581V21608" },
		{ 8, 14, "5Ts!25Tg5Us5Vs5Wg5Yg5ag5eg5ig5mg5qg!3__0!25Sg5Ug5Ws5Ws5Ys5as5cg5hg5os5ss5ws5-g5_s__0__05GP5Qg5Sg5Wg5Ys5Ys5Zs5cg5fg5ls5tg5zg63g67s68s68s__051P5HP5Sg5Xg5Zg5ag5aP5dP5ig5ps5zg64g6As6Fg6Fs6Fg__04mg51g5Eg5Ms5Vg5Yg5bg5gg5lg5ts63s6Bs6Js6Ng6Ns6Ng6NP4MP4dg4ps4yg5DP5KP5QP5lg5qg5zP6Ag6Is6Rs6Us6Us6Ug6UP3zg4Cg4Os4Xg4qg56P5BP5eg5xg65g6Dg6Lg6Tg6Wg6XP6as6Zg3bP3ng3ys48g4Qg4lg4yP5Pg5u-66-6E-6Mg6Tg6XP6ag6bL6bs3AP3MP3QP3YP41P4MP4d-51T5T-5ug67s6Gs6Ps6Ug6Xg6Ys6YP2TW2up30P37P3N-3ug4H-4f-53-5Rg5pg67g6Hg6Ng6Rg6Sg6Tg1k12FN2fP2xP33s3VT3rT4HT4is5Dg5bg5wg67g6CP6Fg6Gg6Hg0001XW21g2Rg2sg39-3W-3xd4ML4ys5Ns5gs5vg62P64P65P65g!20001kh2Df2sg3Lg3jg49P4hg5Dg5Tg5kg5xg5xP5yg5zg!30001Tz2cP31g3cg3-g4Vg54P5LP5cg!25qg5rg!30001Pf2EN2pg3Lg3sg4Ng4wg5HP5XP5kg5lP5mg5og!30001b12HK2tg3Mg3ng4Eg4lg5EP5Wg5es5hP5ig5ms!30001U12Hh2ug3Hg3hg44g4bg56g5Ug5Ys5bg5eg5ig", "" },
		{ 8, 15, "!30001U12Hh2ug3Hg3hg44g4bg56g5Ug5Ys5bg5eg5ig!40001l12ZP37g3Wg3sg4IP4qg5JL5Ts5Zg5cs5gg!40001Xo22P2kP3Mg3gs42P4aP57s5Js5Vg5bg5eg!50001n12Up38g3Zg3rP4OP4yP5Fg5Sg5Zs5bg!50001Y12Lf33P3Sg3qP4LP4sP59g5Ng5Ys5Zg!50001LW23g2pg3Cs3ag42P4YP4rg53g5Ig5Rg!60001wW2eg32g3Jg3kg49P4QP4eg4sg55g!60001of2RN2xP38g3Ls3ng40s4Es4Sg4mg!70001uN2aP37g3As3Jg3bP3ns3_g4Qg!80001yf2df2m-2qg39P3LP3dg3-g!90001oc1-h21g2YP2yP3Cg3Yg!B0001MB1qN2Up2qg3Bg!C0001OZ1nc2Lg2mP!D0001Sr1og2Fg!E0001Xf1vW!F0001h1!F0001Nc", "" },
		{ 8, 16, "!F0001Nc!_000!_000!_000!A0001P8!E0001Nd1iB!D0001Of1jh23p!D0001j126p2oP!C0001Wf22_2hg3Ls", "" },
		{ 8, 17, "!C0001Wf22_2hg3Ls!B0001My1t_2cp3Hs3oL!B0001SN25P2zP3cP44P!B0001Z125P2zP3fP49P!A0001K11h127p2-P3kP4Fg!A0001L11mc2IW32g3pP4GP!A0001O11u12ON36g3vP4FP!B0001Xh24S2mg3Ss49s!B0001NX1gp2JW2uW3Vp!C0001Ny1l125f2Sf!E0001X11ef!_000!b000", "" },
		{ 8, 32, "2Wz1k1!E0003Kz2Oz1j1!D0004IW3Nz2Uz1o11Nf!B0004w44E93Jz2R11iK!B0005qD5F14Bn3Cz2KN1ZK!A00066a5iZ4cj3Wj2ej1p1!A00060R5Wt4eZ3Xj2fu1tW!A0005lJ5Et4PZ3U42gm1tN!A00059r4nt42S35h27n1N6!A0004Y44Gj3Oh2D11X6!B0003R935n2Jf1UB1LX!B0002Gn1tn!_000!Z000", "" },
		{ 8, 37, "!D0001Wh20m2TW!A0001Mr1X81jK27h2cN3E1!90001Sc1fc1t_2O32nI3IW44h!80001Nc1mc1zW2Y32-I3V_46N4yz!80001g122W2b33EI3h_4KW50z67n!70001dN21_2f33GI3z_4Yh5D169n7E9!50001Wf1mf26_2j_3I_40N4nz5kz6S17H98CN!40001V120f2JW2v_3R_48W4r15x96q17Y18TW8yW!30001T12312ZK31I3e_4I_4xK5v17117tK8cK9AC9lW!30001T12CN3333eI4LW50N5w17317-f8pN9T_9__AY1!30001Q_2NI3JC4BI4x_5q16t17-K8sh9gNAINAt1Ba1!30001Nl2Tm3TI4GI5816Gz7Qf8Zj9UhAa1BI9BwnCaN!40002TK3Xm4P15Vz6hz85f9GzAczBezCK9D21DYI!40002Qf3bN4fN5hh6y98On9z9BZfCN4C-KDqfE5U!40002Q13bW4fW5jh6z98Rn9-nBVfCP1DOnELWESD!30001bn2qz3l14rz5yz7Gz8anADnBZhCijDmjEjCEpU0001fc1_f21z2mz3S_4Fz5N96Sz7i98znAXzBg1CojDxjEqCEyY", "" },
		{ 8, 38, "0001fc1_f21z2mz3S_4Fz5N96Sz7i98znAXzBg1CojDxjEqCEyY1lf2Kc2mc36z0003lK4sz5yh6zn8Cn9V9Ah9BozD4KE4NExmFNu2I32v3!20004bh5j_6T_7Vn8jzAE1BQ9Cb1E4fF69FrnGOf2f33Fm3ha4B34n35Um6AC70I7z99OfB11CD1DmfFKfGahHHWHVI2i_3ah4934j35LI66_6uu7e48jfAHhBgfD11ES1FqzH64HjCHq32-143W4e35J35z_6kW7au8Oj9NhAZKBfzD89EVzFvzHM1I33IG33L_4GI5135oI6Ym7RW8H_96S9tfA-hBcjCjnEDnFT9GcnHVfI333Y_4QI5BI63_70h8098-h9lJAQmB3ZBcRCCfDcnEenFZnGTnHMN3q_4i_5bW6YW7WW8ZN9e_AH3AyJBSYBoYCItCv1Do1Ed1FU1GK14PI5CI5_W6-W81K9AfA7IAqCBSJBuYC9YCYtCsJDGjE0jEsj__04vI5fI6Yh7X98h99l1AcIBIIC1kCIYCXUCmCD1kDDZDYu__0__05YI6Lh7Ln8Fn9RnAT9BIIB-ICfkCyDCvUD5CDBtDDt!2__06GK79h81h93hA2hB6hBzCCZCDFWDO3DGUDLJDIt!3__06nW7h98g_9Y_AXWBVWCPID0KE1hE7IDp3DTC!4__07Hz8A999I9y_AyWB-WCtNDpKEnWEp3Eb3E9I!4__00000009N3A7UA_IBvWD1hE7IF0CF8UF3DEXD!4__00000009PUA8DAt3BhKCs1EAhFDIFN3FDU!5__0", "" },
		{ 8, 39, "0000009PUA8DAt3BhKCs1EAhFDIFN3FDU!5__00000009KU9_3AnIBgzCq1E11FJKFa3!6__00000009D39s3AefBl9CvzE6zFsKFf3!6__07JI8A396U9lmAf9Bq9D5zEk9GGNFt3!6__07E389I8w39b7AUKBW9CufEhzG0_FkU!6__06z37r38i39Q7AImBEfCe1EQ9FVjFHt!6__06m37dI000000A7jB9jC9cDknEjREPj!6__06c37N3000000A1KB7NC94D1zDxuDRNCuN!5__06S37D37zD8iY9SNAT9BdhCchD7jCfZCKZ!5__06NU7637pY8QY99t9w4AsNBhjCSjCDZByZ!5__06Ja6-a7hr8Do8so9aRAOtB5ZBlZBhRBRt!5__06Gr6sr7Sr80o8go9KoA0RAdZBAZB9tBAt!5__06Ho6ir7HY7tY8Pr91Y9hYACtAlJAwJ!6__06CY6aa7437dD89Y8jY9KD9pCAIkAfk!6__06Ba6VD6x37T37y38Wa8_D9WI9vCAGI!6__06936Q36q37H37p38O38v39N39pIA6I!6__06BD6RD6q37G37h38D38o39F39m3!7__0", "" },
		{ 8, 40, "6BD6RD6q37G37h38D38o39F39m3!7__06Ga6XD6w37JI7l38H38p39L39uU!7__06KD6a36-I7PI7u38S39239bU!8__06Q36j376I7X38538i39J3!9__06b36w37J37nI8PI8-3!A__06lD7437W38538f3!B__06r37C37j38O3!C__06uD7FD7v3!D__06zo7No!E__074o7Vo!E__079o!F__07Eo!___0!a__0", "" },
		{ 8, 42, "!c__0000!E__0000000!E__0000000!___0!E__0000000!E__0000000!E__0000000!E__0000000!E__0000000!T__0O-TRnT!6__07yU8lC9aIAUhBl9DN9GHzJtiNkTQld__0__06MD6KY6bY6mJ72t7qY8ht9OuADKBe1CwzFXnJ9nMeKPdd", "" },
		{ 8, 43, "__0__06MD6KY6bY6mJ72t7qY8ht9OuADKBe1CwzFXnJ9nMeKPdd6MC6Gk6AY69R6MY6mY70R7pr8aR9Ct9-hBVfD21FEzIB9LTKOBd67Y61Y60r60r67D6WU6zU7jk8UC9AC9rWB0fCV1DZfGXnJi1MqT5uo5rr5qo5qr5vD6J36t37V38JI95I9pCAhmBnfD6_DtzH5nJQl5iY5eY5er5dY5l36736m37P37-I8oI9S_AFfBRNCYWC-IERnGpn5Ur5T35S35U35d35w36SD7237g387I8pI8-N9wnB6zBC1BlzD195JU5IU5H35J35W35k36DD6nD7J37k388I8L38Vh9J19Bf9F19tz56a53351I5335H35X35q36E36i36zI7OI7aI7kI7iz7dn7an7tf4tD4q34oI4p35135H35W35r36A36L36TI6mI6gh6a16J969n6N94fJ4bD4XD4U34a34l34xD5835T35d35m35m_5ZK5Rh5CW57I5F_4SJ4Ia4Ea4A346D4A34Ka4SD4h34t350a4z34m34f34Q34JD4K349Y41Y3v33s33p33n33kD3sa3-347a4Aa4F34433v33j33W33S33yr3ro3kU3a33PI3MI3J33I33P33T33W33TI3JI3BI2-32n32f33nr3hr3Tt3Dt2-J2xD2p32o32n_2l32l32jI2e32S32F323m20h3er3Ro3DR2vR2dY2TD2F32Bh1yh1xI1_h2111zh1rh1f11c11e13Qo3Do2vR2YR2EY1y31dN1Pf!30001Nc!30003BU30t2bR29R1mJ1Mx!A000", "" },
		{ 8, 44, "3BU30t2bR29R1mJ1Mx!A00032J2wt2TZ1uh1K4!B0002nU2hW27c1Tf!C0002IU29N1ef1K8!C0001mx1hu1T8!D0001PE1PV!_000!_000!_000!9000", "" },
		{ 8, 60, "!_000!_000!_000!_000!W000", "04223wXJU114I8IV213g8KV114B8" },
		{ 8, 61, "!_000!_000!_000!_000!W000", "H03146E" },
		{ 9, 0, "!_000!N0001UV!D0001Yt1p41z_1pc1ff1TN!90001gN23K2PD2bD2ON2Cf2071qh1Zc!70002BU2dU30a3B72_72nN2b72N728f1cc!60002TI3EC3e73tC3hm3U_36m2sC2dI28h1fc!50002tm3kS4II4ek4UD4KI3w_3Q_36I2jC29h1Zc!400032Z3xZ4VZ50t4_r4mo4Ht3ot3HR2hR1_j1Tj!400032R3yZ4YZ5FR4uo4Wo43R3bo32R2Ko1gt1QE!400030Z3wZ4XR4mo4Mo41o3oR3MZ2b41sK1Vo!50002gZ3XZ3zR4Ao3ro3ho3IZ2Zj21f1bf!60002ZS3At3bo3go3Yo3DR2ZZ23h1lc!700026f2kk3Ft3Qo2zo2UR1yK1kc1Oc!7000", "" },
		{ 9, 1, "26f2kk3Ft3Qo2zo2UR1yK1kc1Oc!70001jc29h2ZI2ih2KN1q41bh1Oc!90001gc1t_1_h1dK1UV!D0001NN!_000!_000!_000!f000", "" },
		{ 9, 2, "!_000!_000!d0001NX1XK!E0001ZN24c!D0001MV1jf2Fc!D0001P81th2pN!D0001Uh21I2tm!D0001e124W2zS!D0001jf2Aj31_!C0001L11o12Gh3HN", "" },
		{ 9, 3, "!C0001L11o12Gh3HN!C0001Mc1pc2Ff3Lf!C0001Nc1nc2Fh3Jh!C0001Qc1qc2Eh3HN!C0001P11nf2CN39W!C0001O11k128_35S!D0001af2372tm!D0001NN1yU2jS!E0001fc2K1!F0001nh!F0001LZ!F0001Mh!F0001Wc!F0001Pc!o000", "" },
		{ 9, 7, "!_000!_000!_000!h0001PV1ZV!D0001KE1YX1l6!D0001Qo1-f2lK!D0001Wf2BZ3CR", "" },
		{ 9, 8, "!D0001Wf2BZ3CR!D0001g12B439R!C0001Tc1rc2E434R!B0001ac1xc21f2Hr2yt!A0001a41xm20S27C2XC30u!60001Of1bf1TW1hf2MS2QU2W72cC2wI3KI!60001xf2F_2Lm2eN2sD2uU2zC2_C3JI3IC!50001Lf1uf24f2Q_33K3I73JC3J73J73I73IC!60001nf1r11oh2D931h3Nm3Nm3NC3L73I7!60001Tf1Vf1U41Vd2312lK2mN2uh3Nm3K7!B0001jh1nc2512uh3M7!D0001OK2Mf3G_!D0001QZ2AN2xD!D0001WF1-s2hs!D0001U81zg2es!D0001S81yg2bg!D0001R81wP2bP", "S8112mZP9412_xT9313VTOA623N-VA113jxNB113maMC2149TOC413PUED113BhJD113tKMD233xxNG123pxOI513PgOJ512ziUJ213uxSK112xxTK113Sd" },
		{ 9, 9, "!D0001R81wP2bP!D0001S81xp2oW!D0001Xd2BW39_!C0001T81vh2ZN3LP!B0001NV1ih2H131W3ZP!C0001o12dz3eP3-g!B0001Qf2Jz3Il3wg49g!A0001Lc1yz2xf3bg41g4Is!A0001wc2Yf3Cg3hg47g4bs!90001xP2YP2ys3Rs3xs4Ng4tg!80001tf2YP2yg3Ig3kg4Ag4bs51s1Pc1Sp1YN1f11ac1T10000001iz2Yh2-g3Kg3hP47P4ag4vs5Hs27W2Cg2DP2IK2DK29p29N2Ch2eK2_P3IP3cg45g4YP4ss5Ds5Xg2tg2xs2vs2ts2pT2lT2o-2y-37g3Ng3fg42g4Ts4ss5As5Xs5mg32g3Ks3O-3Ns3Md3JT3N-3Ud3X-3pg45-4R-4r-5As5U-5og5wP3MP3kg3r-3q-3r-3sd3ud3yd3-d4Ed4cd4ud5Ed5Ty5my5vd5-d3aP45g4B-4Jg4Rg4Pg4Rd4Ud4Yd4td5Ad5Nd5Xd5ny5wT5-r62T", "" },
		{ 9, 10, "3aP45g4B-4Jg4Rg4Pg4Rd4Ud4Yd4td5Ad5Nd5Xd5ny5wT5-r62T3og4Ls4mg50g55g50g4-d54T59d5PT5XT5hT5pr5yT5_T63T66T3q-4Ms4xg5Jg5Lg5Ks5Qd5Ss5W-5eT5ly5vd5-d61y65d69T6Ed3q-4NL4_s5Qg5Vs5es5is5kg5n-5sT5yd61-64-68-6F-6Kd6N-3hP4EL4rL5Os5ds5ms5rg5vs5-s5-s63s66s6Ag6Hg6Ns6Td6Wg3Wg42s4cL5Bs5Xg5lg5pg5tg5xs60g67s6BP6IP6Ps6XL6c-6fP3UT3qs4Os4-g5Ng5fg5pP5tP5xP62g6Bg6JP6Rg6Ys6fs6ls6ms3IT3d-4Bg4iP5GP5UP5ig5tP5xP63s6Bs6Jg6SP6ag6gg6mL6os2-d3V-40g4bg59g5TP5dP5nP5xg62s69s6Is6Rg6Yg6gg6mg6rs2xd3R-3zg4Xg55g5TP5dP5nP5xg62g69g6Gg6PP6VP6cs__0__02gB3O-3ws4Tg4_g5Pg5dP5oP5xg62g69g6Gg6OP6UP6ag__0__02t-3Og3_g4Yg51g5Tg5fg5pg5yP62P6AP6HP6Og6Vg6cg__0__02_g3Tg43g4hP59P5Us5gs5sP5zP64P6BP6Ig6Qg6Xg6eg__0__03Fg3jP4OP4rP5GP5Zg5ks5tg5-g65g6BP6JP6RP6YP6gs__0__03eg46P4cP51P5KP5bg5ng5ug5_g66P6DP6KP6SP6bg!2__042g4Tg4sg57s5Ss5ig5oP5vP60g67g6Eg6Mg6U-6d-!2__04Sg4rg58g5Ks5eg5kg5pP5wg63s6Ag6Hg6Ps6W-6e-!2__0", "" },
		{ 9, 11, "4Sg4rg58g5Ks5eg5kg5pP5wg63s6Ag6Hg6Ps6W-6e-!2__04qP5CP5Mg5Zg5gP5lg5rP5ys65-6Dd6Kd6R-6Yd!3__05DP5KP5Vg5dP5iP5nP5sP5z-65-6Ed6MT6UT6cT!3__05KP5SP5aP5fP5kP5pP5vP5_g66d6Fd6OT6WT!4__05Rg5Yg5dg5hg5mP5sP5yg63-6Ad6JT6PT!5__05Us5ag5gs5ks5pg5vg5_-66-6D-6LT6QT!5__05Ts5as5hg5ms5rs5xs61s69s6Hs6Ns!6__05Rs5Ys5fg5ng5ss5ys63g6Cg6Kg!7__05Qg5Wg5cg5kg5tP5yg64g6Dg!8__05QP5Xg5bg5jg5qP5yg63g!9__05SP5Yg5cs5gg5og5wg61P!9__05SP5Zg5cP5fg5lg5ss!A__05Rg5Yg5ag5eg5jg5qg!A__05Ns5Tg5Yg5bP5iP5oP!A__05JP5Pg5Ug5ZP5gP5mP!A__05Jg5MP5SP5YP5fg5mg!A__05IP5NP5TP5aP5hs5ps!A__0", "" },
		{ 9, 12, "5IP5NP5TP5aP5hs5ps!A__05Kg5Os5Ug5bg5j-5s-!A__05Kg5Pg5UP5ag5jg!B__05Ls5Pg5UP5ag5iT!B__05Ns5Qs5Us5a-!C__05Og5Qg5Us5ag!C__05QP5Sg5Wg!D__05SP5Ug!E__05WP!F__05bg!___0!___0!6__0", "" },
		{ 9, 14, "!___0!3__06NP!F__06UP6UP!E__06Zg6ag!E__06bs6as6Xg!D__06YP6Wg6SP!D__06Tg6Rg6OP6MP!C__06Hg6Fs6Es6Es!C__065g!265s!C__05zg63P64s64g!C__05rg5tP5_P65g65P!B__05og5pg5uP60P67g6Dg!A__05ms5pg5tP5_P68g6D-6G-!9__05ig5ng5tP61P69g6E-6G-6I-!8__0", "" },
		{ 9, 15, "5ig5ng5tP61P69g6E-6G-6I-!8__05gg5kg5rs5zP63L6As6DL6EL6HL!7__05eg5hP5nP5vg5-L62s66s69s6DL6Hs!6__05bg5eg5hP5pP5vg5ys61-65-69P6Dg6Gg!5__05Zg5cg5eg5jP5og5tg5ys63s67P6BP6Fg69g!4__05Rg5YP5cg5eg5iP5nP5ug60g65g68P6CP67g5zg!3__055g5KP5UP5dg5eg5ig5rg5_g64-66g69P62s5ts5ps!2__04mg52g5LP5Vg5dg5ed5l-5w-60g62g63g5vg5oP5mP5kP__0__04Qg4jg56g5LP5Us5c-5hT5p-5tg5sg5sP5lg5kP!25iP__03-g4Pg4lg59g5Ms5W-5er5id5kP5iP!25hP5gP5fP5gg5gs3Yg3xs4N-4ps5AT5Ly5Tr5Zd5dg5bg5dg5eP5eP5dP5dg5es5fs3Bg3Vg3y-4R-4td57T5Jr5PT5V-5Xg5ag5cg5bg5cg5cg5ds5es2mP37P3W-3xs4QT4ld55d5Id5P-5Wg5YP5ag5aP5ag5bg5cg5dg2Fg2eg36-3X-3-T4Md4id51d5K-5R-5Xg5YP5YP5ZP5ag5bg5cg1vW2Mg2d-30y3WT3xd4O-4kB51g5N-5T-5Xs5Xs5Y-5Zs5as5cs1h123h2Mg2c-30T3S-3z-4Q-4lg5Ds5Q-5U-5Ws5X-5Zs5as5cP1Nc1lc1zW2Eg2eg33g3YP3-P4SP4yg5O-5R-5U-5X-5Y-5as5cg", "" },
		{ 9, 16, "1Nc1lc1zW2Eg2eg33g3YP3-P4SP4yg5O-5R-5U-5X-5Y-5as5cg0001Pc1d11tg2Gs2ng3Fg3kP4CP4pg5BP5Qs5V-5Xd5Zd5b-5ds!20001YS20s2Vg2_g3Ug3_g4dg51g5Fg5Us5Y-5as5e-5gg!20001Nj1-p2Rg2wP3Pg3ug4Wg4_g5Ig5Ys5as5fg5ig5kP!30001mh2OW2rP3IP3og4Pg4wg5Hg5Zs5ds5hP5ng5pg!30001c12Fh2qg3HP3mg4Os4xs5Jg5as5dP5oP5ug5wg!30001Z12Df2pP3IP3ng4Ns4-s5Lg5ag5hP5uP5_g63g!30001cc2HW2sP3JP3os4Qs51s5Ls5cP5oP5-g64g69s!30001hp2KP2wg3Rg3ws4Yg56s5Ss5hg5uP5zg62g67g!30001wg2Zg39P3dP47g4kg5Gs5Pg5hP5qP5tP5vg5-g0000001Tc1uW2Ws2--3VP42P4Tg52g5Os5Ss5bg5kg5nP5os5pg0001Yc1zc2SW2x-3R-3xP4O-4p-5Bs5Rs5Ws5as5dP5dP5eg5gs1P81m12GW2xs3Rd3vd4LT4ld4_-5Kd5O-5Os5Ts5Ts5TP5Ug5Ug1iB26p2nP3Rg3x-4M-4id4wd5Bd5HT5K-5K-5Lg!35Jg23p2op3Op3yP4Lg4kd4yd5Ad5CT5E-5Hs5Hs5HP5Gp5FP5FP5GP2oP3SP3-P4LP4l-51d5AT5ET5ET5DT5Es5Eg5EP5CP5Cg5CP5DP3Ls3ys4Mg4js53s5B-5Fr5Fd5Ed5Dd5Cg5CP5BP5Bg!25Cg", "MU215q8TU215k8KV115l8" },
		{ 9, 17, "3Ls3ys4Mg4js53s5B-5Fr5Fd5Ed5Dd5Cg5CP5BP5Bg!25Cg3oL4JL4ks55s5Eg5Hg5G-5Ed5Cd5Cs!25CP5Cg5Cs5Cg5Cg44P4bg50P5Fg5Fg5GP5GP5DP!35Cg5CP!35Cg49P4fg58P5Lg5Ig5Fg5FP5DP!25Cg5CP5CP!35Cg4Fg4ng5GP5Pg5NP5IP5FP5DP5Cg5Cg5CP5CP5Cg5Cs5Cg5CP5CP4GP4kP58g5Bg5HP5FP5Dg5DP5Cg5Cg5CP5Cg5Cg5Cs!25CP4FP4bP4tg4-g54g59P5Ag5Bg!55Cg!25CP49s4Ts4ds4ns4_g55g5AP5C-5Fg5Eg5Dg5Dg5Cg5CP5CP5Cg5Cg3Vp48p4Og4Xs4ns52g5Ag5G-5Jg5Hg5Gg5Ig5NP5Op5Op5PW5OW2Sf31h3E13j13rz40z4B14Oz4Rz4g14ez4Rz4Cz4Bf4Bn49n4791ef1vh26W2Bz2Pn2X92fz2an2h92o92jn2h92bz2U92Xn2Wn2Wn0001Ky1P81Y81dh1uc1yc1MK!20001Pz1cc1X9!_000!N000", "J0115k8Q01266ES01267bH1115k8N1315wET1215vEK2225xET21163EV21263EG3115k8J3135-EO3215-bS31261EF4115k8K4115yEP4325-ET41267EI51160EM5215_XU5255-bK6315xER6125-XE7115k8H721668K72360EN72161EQ71162EH8155_ET81166bE9125l8I9145-bQ9215yXKA135yEPA215xELB1260ETB3163VEC115k8UC225-EMD1365bFE115o8IE2166FNE225_ETE22638KF1265VPF3162EGG115q8JG1160VPG2166E" },
		{ 9, 36, "!_000!_000!N0001W1!E0001u12HK!D0002692jW2u3!30001S11Yj1hj1ih1gc1U91Tz1Y11d12O13AS3KI3Qh0000001Th1wc2Cj2bZ2o42hj2f12en2h12n12-f3i43yh4B94Rn0001Wm2332fm39o3W43v13y93uz3r93wn44n4Ln4r95Cz5O15ih1Sc1-_2ah3TN3uN4bn5cz5hz5dz5Oz5I95Rn5qn6C96ez6rK6v_1xh2RN3Iz4Kz5Gn6In7Az7Sz7bz7Xz7T97On7K97kn80z82f8612TW3D94B95U96Yn7in9699V99uz9rz9x99o99-9AE9AS1AKfA31", "" },
		{ 9, 37, "2TW3D94B95U96Yn7in9699V99uz9rz9x99o99-9AE9AS1AKfA313E146z5B96c98399cnAs9BknCBzCIzCFzCOzCZzCizCwzCn1CW144h4_96N97z19bzB6zD5zDz9EkzEx1FDzF69Er9EyzEszEh9EK14yz6Dz7i19U1A_zDC1FKzGofHT_HI3HAIHIWH3hGt1GSzGM9GKz67n7O993zAu1DA1FJ1HiNIFKIEmH-7Hm_HNIHe3HpIH_WH-NHzN7E98W9AC9By1EM1Gd1IbKJE1J94InmIVIHr_HaIHm3HpII83IT38CN9P9B09CV9F19HazJahKCfK8mJimJ9_IZIHwmHkCHjCHr3IF38yWAE9BV9Cv9FRzHkfJa_KV7KcIK7IJRWIPKHn7HfCHaIHfII239lWAt9C59DJzFX1HX1J5KJ_hKRzJ_zJa9INnHaWHRIHLIHTJHtJAY1BgzCmWDahEpzGTzIFWIufJGnJDNJ59H-NHHIHCIHBIHFkHiYBa1CMKD7NDwhEy9G6zHPKHw_IVWIs3IaWHeWH5CH2kH1JH0J__0CaNDEfDumED3EdfFezGkWH0mHa1IEC!6__0DYIDw3EG3Ea3EsCFBfGCmG9CGe1!7__0E5UEFUEcUEv3F5CFMIFjIFw3!8__0ESDEbUEx3F03FBCFR3!A__0EpUExUF23F53FD3!B__0EyYF7DF1UF33!C__0", "" },
		{ 9, 38, "EyYF7DF1UF33!C__0FNuFY7FKCFDW!C__0GOfGMzGDhGKK!C__0HVIHThHIhH9_!C__0Hq3Hh3HE3!D__0IG3I63HL3!D__0I33I83!E__0HMNHf3!E__0GK1!___0!___0!N__0", "" },
		{ 9, 42, "!___0!___0!n__0WCRVgtV8oUjRUDRTeRSmdQ_BOw1!4__0WXRWFdV-dVYdV3dUZRU2RTYRSoTRydP_fNA9!3__0ViRVWrV5TUodUITTtyTFySkySJTRZBQhiOa9Ly1__0__0UndUpdUnrUETTlTTMdSxTSNyReyR9yQgBPr6OxiNN1L21RnTTXTTSdTOBT4BSfTS8TRlTRBdQGBPPTOrTOX9NrfM_1Lw9Jh9QldRtyRlyRbdR4TQNyPwTPVTOsdO1TNCTMZfMInLyzLLnKK9IhnPddQadQfBQadPpTObdNydNMBMehLrfKzzKPnK8nJO9JJ9Iv9H-n", "" },
		{ 9, 43, "PddQadQfBQadPpTObdNydNMBMehLrfKzzKPnK8nJO9JJ9Iv9H-nOBdPLdPmBPjdOidN2dM2dLClKH9JOzIa9I0nH9nGU9GQ9G79FynMqTO2TOXdOpdN6dLATK0dIezHbnGtnG8zF49E3nDR9DMnD39Cx9JQlLbyMByMgyL1TI-THulGAzF4nEA9DE1CFzBLzAwzAl9Ag9AezGpnIQlIzhJUhIXlGf6FDzDW1CD9BS1AW19ez9Bz8j98d98Xn8J9D19EX9FV1Fv1Eg1E59Ce9BCnAK99R98Vz7kn7Pn7Fn72n6u16mz9tzAr9BpzCO1Br9BW9ARn9Yn8dn7e96cz6Ff5-z5l95fz5Wz5Hn7tf8Y195z9r99h19P18az7f973n6415f_5LI4W14Cn4893vz3g96N96p17817m97cn7Jz6n96Fn5Yz55_4lI4Bh2g92Y92M12Hn2Dn5F_5W_5mW62N61N61W5g951z4gI4FI3pK2Cf1bj1gf1lf1hf1Zh4K34am4r_53I5AI55W4ef4M342D3XN2G91Ly0000001Lf0000003S33eI3uI4BI4H34A_3zD3nD3JK289!60002f32h_36m3R33dD3fa3W333120z1Nc!600020h1_f2A_2Y_2tI2x32h11u91ac!70001e11ec1ch1o_21K1_W1r11Wf!A0001Ly!U000", "" },
		{ 9, 59, "!_000!_000!_000!_000!W000", "46314GV57213fF5821448" },
		{ 9, 61, "!_000!_000!_000!_000!W000", "60214U861213p862113l8721248X631148b" },
		{ 10, 1, "!S0001TX1LV!D0001UV1nB1a8!A0001OX1U81c81zh2NK1sN1P8!70001NX1cN1t72172AN2vf2xU2Su1ph!60001N81dh2Af2XC2hI32h3P73GU31U2WN1oh!50001am27m2im3EC3Y_3rm3oD3X_33C2h72471TI!40001uW2U739I3eh4Gz4QC4K74B_3Hf2gm277!40001Vc2Cm2rD3T74D74-W52U4-U4n_3wh2yN29h!40001VN2KU30D3nC4XN5ef5s75iU5Sh4N93OW2eW1jz!30001bN2UW3GC48m5496J96f76T761f5093wf3Cm2Nc!300021f2nU3VI4Qh5a96t17SU7HU6k15k94hz3qW38m!20001gS2JD2x73jm4ff5zz7J18CU82U7Tf6Uz5Rf4Wf3km0000001MV1sC2TC3D_48S4-z6Ln7d98WS8ND8Cm7Lh6If5WK4Uf0000001T82172pC3gC4RU5E16U97i98fm8pU8tS82m7EK6Qp5gN0000001Tj22D2vU3h74LU5Cf6Qn7g98om9HC9SW8kh7yf7Df6bf0000001X12172pC3U74CC59W6H97Xh8a_9PI9ou9rK9098Pz7o1", "" },
		{ 10, 2, "0000001X12172pC3U74CC59W6H97Xh8a_9PI9ou9rK9098Pz7o10000001a11__2iC3NC47m59_6Dh7FW8F_9Bm9su9vu9y49Xl8r4!20001XN2IS3273t14xW5un70h83m8zS9iu9qZA6ZA5Z9Z4!30001vC2o73ZK4fK5hh6q17xW8uu9gtA1ZALZAEZA7u!20001TY2GU32U3vN4wW5rW70W7_m8vZ9itA5tAVtATZAMu!20001la2aD3NC4IW5B_67m77m87491Z9ktA8JAatAatAZt0000001Yy2572uU3hI4Ym5SI6NS7J78EZ96Z9oZADZAdZAfZAfJ0001LX1of2QU39C3zC4qm5hS6bC7V78LJ9AJ9qZAFZAYZAjJAuU0001bm23_2m_3Z_4LC51_5ym6tm7kI8YC9DC9sZAAtAVtApJB3J1XK23N2d_3Lm41U4b75Mm6Im7BS82U8nC9QC9uJABYATtApJBAJ24c2ch38I3jU4KU4-m5km6fm7U78F78-C9XC9vJAAJATJApJBBJ2Fc35m3aC48U4iI5Tm6Hm74I7qm8ZI98I9bI9wkA8kAQkAqkBKk2pN3QC3yC4cC5IC61I6nI7SC87C8kC9BI9dI9wkA7kALkAwkBSk2tm3hI4Im57C5pI6am7FC7q78S78uk9CC9bC9uUA3kAGkAokBLk2zS3wm4nm5cm6Jm77C7eU8978dk8yk9GC9ZC9rUA0UABkAjk__031_4A_52m5yI6kC7ND7uD8N78pk98k9QC9hk9yIA7CALkArk__03HN4N_5H_6Fm6-D7XD83U8Z78zk9Gk9Yk9rkAACAMUAeU__0__0", "" },
		{ 10, 3, "3HN4N_5H_6Fm6-D7XD83U8Z78zk9Gk9Yk9rkAACAMUAeU__0__03Lf4UK5Vm6U775a7fa8AU8hU92k9Gk9VU9kUABUAWUAtk__0__03Jh4RW5Rm6RU76a7ga8BU8d78zC98k9LU9XU9uUABD!2__03HN4M_5H_6G76yD7ba8AU8XU8t793C9Ek9OU9bD9vDAEU__0__039W4BI4-_5xm6nU7UD82C8TD8oC90C9BC9Lk9VD9tUACk__0__035S40C4nS5fm6VI7H77tC8K78jC8wI97C9HC9Sk9rUACUAck__02tm3lD4Om5I_6Am6_I7i78DU8eC8rI92k9Gk9QC9nIADCARUAjU2jS3Qa3z74nN5o_6fI7LI81C8aC8mC8-k9Bk9QC9nCAHCAQkATD2K138Z3mr4Rm5Om6HC72U7mU8YU8i78uk92k9Ik9Ok9vkA6CA8k1nh2Z43QZ45S55_64S6vU7nD8aD8gD8pU8yU96k9BU9Fk9Xk9dk1LZ2343243-Z4w45yZ6Wm7KW8278DD8VD8eD8qD8-D92D98U9FU1Mh25432Z3wZ4rZ5gJ6OD6dm7NC7gD7_78GD8SD8fD8qD8wD94D1Wc25Z2tZ3gt4S45Gj61k6K76h77377SC7q783D8HJ8XJ8mU8vk1Pc1tf2Sj3Ct3tZ4h45FJ5Y75x76JU6dU70I7SN7yu8Ct8Ut8kk0001if2Df2j43PR4244RJ4pk59C5b75u76F76dK7Nh7qZ87R8Vt0000001cf29S2hS3Nk3pa45D4QI4pC5EC5bI5_S6c47G47sR8Co!20001Z_22m2fS3GD3fD3kC43C4SC4vC5Mu5zZ6fZ7K47yR", "" },
		{ 10, 4, "!20001Z_22m2fS3GD3fD3kC43C4SC4vC5Mu5zZ6fZ7K47yR!30001Yh1v127z2-h3DI3LU3oU4FU4lu5UJ65Y6wZ7dR!30001L81XN1Yf1ez2SN2sU3Aa3dD48u4s45hJ6N47NZ!800022f2jD39D3fC4O75AC5__6xm!80001L622K2uC3OC4474oC5d_6U_!90001XK2Kp34I3nC4SC5Gm66S!90001X12D_2yC3UC46C4ym5qC!90001V12C12sW3OI3tC4bm5US!A0001fc2K93CW3kC4KC57S!B0001b92l93YI4974uC!C00029N3C_41U4nD!C0002BK3CC3-U4jU!C00023f32_3pD4UU!C0001Zj2Z_3PS47U!C0001P820_2tm3kC!D0001bK2dI3XC!E0002Of3Sm", "" },
		{ 10, 5, "!E0002Of3Sm!E0002Gf3M7!D0001Rr2E_3JU!D0001Ty2Cm3D7!D0001Ry2DS3B7!D0001Tp2Fm3BS!D0001hf2Qm3LU!C0001Pc1vc2XS3PS!C0001dc2E139K3q7!C00026S2yS3aU43U!C0002CN35U3dD49D!B0001Mh2Gc3AC3nD4OD!B0001Of2IN39C3h74O7!B0001Mh2HC3AC3bC4CU!B0001LW27_2y_3aI3xJ!C0001ih2U_3BI3et!C0001hc21N2ju3JR", "" },
		{ 10, 6, "!C0001hc21N2ju3JR!D0001d92Of37R!D0001Ny1xK2th!D0001PV1yu2oZ!D0001VE1yu2lt!D0001ZE1_Y2jJ!D0001RV1-I2ik!D0001Mt1tm2aI!E0001ih2Qm!E0001b12EW!E0001hz2V9!D0001ah2Z13cf!80001Q41Z11g_23h23N2JN3C149_!60001SE1dr1pf1yN2M72pN2tm36W3xN4K7!60001Yt22m2GS2XS3173Zk3iU3tS4J74WC!600020c2ck2p43NS3oJ40t48Y4Mk4aI4vI!50001kc2d13Ak3du3_Z48R4HR4Xo4lY5175K7", "" },
		{ 10, 7, "!50001kc2d13Ak3du3_Z48R4HR4Xo4lY5175K7!40001Sr23h2uC3WJ3rt4FR4MR4io4-r5Dr5V75dC!30001LX1kJ2IU30U3gJ43t4SR4mo58o5Po5co5kR5sJ!30001Vh1xm2eJ3FJ3tt4HR4oo5Ao5Qo5io5po5sR5_r!30001gc2AS2sk3VJ45t4dt58r5SR5lo5yo5wo5_Y63D!30001lc2F_2yU3cU4Dk4kD5GY5ct5wJ62U61U62I667!30001rc2MN30D3jD4LD4vD5SY5jD5vD62C62764C69U!30001m12MC35a3nD4J74sU5QD5hD5uU6076176576BD!30001i_2RC39a3k74FC4mU5KD5cD5rU5zI60766U6DD!30001jC2T73A73hC4BC4iC5BU5TU5n75x760D69D6GD!30001h12Qm35I3dU49U4h756C5R75kU5yD65D6CD6KD!30001uf2ZW3A73eD4Ba4ga5875U75nU5_D69D6HD6ND0001QX1Pj1kf2Qj2yY3UJ3pY4Ia4sa5OU5kU5wD63a6CY6IY6Pt1ZV1gt1qc2Gj2no3HJ3eJ3wY4QY51Y5cD5sD5_D68J6DY6Kt6St1l628t2L42fR39R3PJ3it44R4dY5BU5e75yU65J6AY6Ft6Ot6WR2lK31R2yR33R3MR3Ut3tR4GR4nU5G75jC63J68t6Eo6JR6RR6ZR3CR3NR3KR3Ko3Qt3Zt3zR4Or4n75DC5gI64Y6Ao6Fo6NR6VR6dR", "" },
		{ 10, 8, "3CR3NR3KR3Ko3Qt3Zt3zR4Or4n75DC5gI64Y6Ao6Fo6NR6VR6dR39R3NR3MR3Nt3Tu3cZ3zr4Lr4la5BD5d760Y6Ao6GR6Rt6ZR6gR34R3No3Mo3N73UU3bU3tD4Fa4gD58D5ZU5-769k6JC6TI6bm6iI2yt3Mo3KJ3MC3Q73X73pC48U4XD4_D5TU5u76876KI6UI6cI6lC30u3KJ3JJ3L73Q73U73l74274PD4ua5Ma5o76876KC6WI6fC6s73KI3JC3IU3J73PU3TD3eU3zU4MD4sa5Ja5oD69U6L76YC6k7__03IC3IC3H73H73K73SU3ZD3sU4KU4pD5Ha5ka6B76PI6dC__0__03IC3HC3HU3H73KI3Q73YC3rU4KU4qU5M75s76H76YI!2__03I7!23HC3JI3PC3a73u74MD4zU5Y75x76JC6fC!2__03K73I73HI3HI3K73P73fU3yU4UU5675d76276VC6oU!2__03M73KU3IC3IC3MU3SD3ma45D4b75C75l76AC6i76zU!2__03G_3M73K73J73OD3ba3va4GU4m75I75uC6OC6rC777!2__02xD3OC3OC3N73SU3la43U4W74_75Y760C6YU6wU7BD7RU__0__02hs3M73PI3PS3dD3uU4I74m75G75lU6D76gU71a7Ha7XU__0__02es3J73PI3bP3qs4As4c752D5YD60U6P76pU76a7ND7Y7__0__02bg3Hg3ag3pP42s4Rs4ws5La5rU6E76Z76wU7CD7OU7a7__0__02bP3RP3hs3zs4Is4ks5Es5hs65s6Sg6kU71U7Fa7Qa7ba__0__0", "0A123vB1C123tx5C114067D114A66E113-w1G227ix7Q114KL" },
		{ 10, 9, "2bP3RP3hs3zs4Is4ks5Es5hs65s6Sg6kU71U7Fa7Qa7ba__0__02oW3Ys3ts4Es4ds54s5Yg5ys6NU6hs6vs73s7DU7PD7aa__0__039_3iL43L4Rs4tP5NP5qP6FP6ag6ng6xg73g7DD7PD7a7__0__03LP3sL4Fs4js5CP5hP65P6OP6gg6rg6-g76g7FU7Q77ZC__0__03ZP41s4Xg51P5WP5xP6Eg6Xg6jP6sP6_g78s7Hg7OC!2__03-g4Ig4qP5OP5sP67P6Pg6Yg6gP6qP6_g79g7Jg7L7!2__049g4bP59P5hg60g6Gg6Os6Wg6fP6pP6zm79P7Jg7Mg!2__04Is4sP5Qg5ps65g6Hs6Ns6Xs6hP6oP6yP76m7Hg7Mg!2__04bs57g5Ys5us6Ag6Gs6Os6Xs6gP6oP6xP74P7FP!3__04tg5Ig5eg5_g69g6EP6Og6Ys6iP6qg6_g77g7Fs!3__051s5Qg5jg60g6AP6EP6Ns6as6kP70P7Bg7Hg!4__05Hs5YP5rP65P6AP6Eg6Qd6d-6og72P7FP7JP!4__05Xg5mg60g66g6BP6LP6Xd6g-6od6_g7CP!5__05mg5yg62L69s6HP6RP6ZT6hd6pd70-7Bg!5__05wP5-s65L6D-6MP6SP6ZT6ir6v-72-!6__05-d61d69d6IT6OT6Ud6cd6pT6zT!7__062T66d6Er6LT6RT6aT6kT6vT73T!7__0", "" },
		{ 10, 10, "62T66d6Er6LT6RT6aT6kT6vT73T!7__066T6Ad6Id6PT6YT6gd6pd6zT!8__06Ed6Jd6Rd6Xd6fT6nd6wd!9__06N-6S-6Y-6gd6md6ud!A__06Wg6as6hg6nP6vP!B__06fP6kg6qP6xP!C__06ms6rs6zg!D__06os6us!E__06rs!___0!___0!N__0", "" },
		{ 10, 15, "!___0!___0!O__05gs!F__05fs!F__05es5fs!E__05dg5eg!E__05cg5dg5fg!D__05cs5dg5fg!D__05cP5eg5gP!D__05cg5eP5iP!D__0", "" },
		{ 10, 16, "5cg5eP5iP!D__05ds5gP5kP5pP!C__05gg5jg5ng5sg!C__05kP5ng5rs5wg!C__05pg5rg5wP5_g!C__05wg5-P62P65g!C__063g67P6AP6Ag!C__069s6Eg6Fg6Fg!C__067g6Cg6DP6DP!C__05-g62g67g6AP!C__05pg5tg5wg5_g!C__05gs5jg5mg5pg!4__063s5z-5o-5jr5fT5bd5Zs5Yg5Ug5Xg5cg5gs!20005zP5_P5_g5y-5n-5gT5cT5Y-5Wg5Wg5Jg5Mg5Rg5Vg!20005tg5wP5xP5vs5ls5e-5a-5Ws5Vg5Ug5GP5HP5KP5MP!20005ns5sg5tg5rg5jg5fg5Zg5Wg5Ug5T-5DP5EP5HP5JP5Lg5Pg5WP5fP5oP5qg5pP5lP5gg5bg5Vg5T-5S-5Cg5Cs5Dg5Gg5JP5MP5Sg5ZP5ig5pg5pP5lP5fg5ag5V-5TT5Sd", "0V115k8" },
		{ 10, 17, "5Cg5Cs5Dg5Gg5JP5MP5Sg5ZP5ig5pg5pP5lP5fg5ag5V-5TT5Sd5Cg5Cs5Cs5Cg5GP5JP5Os5UP5dg5mg5pP5ks5dg5Y-5Vr5T-5S-5Cg5Cs5Cs5Cg5DP5GP5Ks5Pg5Yg5hg5og5is5cd5Yr5Ur5Sd5R-5Cg5Cs!25Cg5Eg5Hg5Lg5Ug5eg5l-5fd5ar5Ur5Qd5Q-5P-!25CP5Cg5Ds5Cg5Eg5Eg5Gg5Sg5Vd5Nr5Hr5Br55d53-53-!25CP5Cs5BP59g5As51s4yg53-51r4-r4vr4lr4gr4h-4g-5CP5CP5Cg5Cg59P56g4-L4rs4kg4h-4fy4cy4Vr4Mr4Hr4Ir4J-5Cg5Dg5Es5Eg5Ag50g4sg4hg4eg4L-4Hy4Dy44r3_R3w-3yg3-g5OW5Np5Kp5KP5Bs4-s4nP4Rp4DP42g3vy3py3jr3dt3gt3ig3jg47947949n4En4193t93p13Ph3FW3CW3C433431p31S2vp30W34g2Wn2Vz2W92Vn2P92Pz2Nz2If29W24W24622h23K1_N1y11_W2IP0001LB1PT1Y81Td0001Ld1V81WX1Q81Ny1Kt!30001gh!F0001L1!_000!3000", "10115k803225-E43115k824155_E15116AE55115j8361460E08115zV481165V0B1267E2B235-X6B115o81E1369V5E115o80F116FE2F116BE" },
		{ 10, 36, "!_000!q0001Q11ih0000001PN1Ty1Xh1b11Y_1lW1pc1x_24N1sc1mz1w127f2Pf2dI1W11t122_25329_2E_2QC2ZC2gN2uI30N2-12_z2-z38f3PI3ZI2HK2Y32l32qD2w33333DI3QW3f_3rK4E94B94A94E94In4Vn4k92u33133NI3b33hI3sI47W4RN4mh5Dn5i95nz5x960z6396396593Qh3dz49N4QI4Z_4p_5AW5Wf5-96a97Gz7Wz8Kz8Xz8r98Ln8Bn4Rn4lz57I5K_5V_5nN6A96k97G987n8u99y9AyzBOzBk9BDnAfn5ih5pW5_h6G96Y96_n7Pn7xn8kn9knAwfCAzDWnE5nEf1EK1De16v_6vW7G17bn8098Rn8-n9X9AHnBIzCd1EBnFW9GSfHIfH3fGVf8618Az8Yz9699g9AC9AW9Ax9BvzD51EX1GF1HezIqzJsNJhjJEKA31A7zAZzB39Bg9C59CU9CwzDx1F01G9fHe1IwzK6NKiZKeRKMR", "" },
		{ 10, 37, "A31A7zAZzB39Bg9C59CU9CwzDx1F01G9fHe1IwzK6NKiZKeRKMRCW1C5zCQ9D99Dc9E69EWzE-zF-1Go1HjzIx1KFNKrZLFZLAtKrtEK1E71ERnF3nFczG11GbnH29Hj1IK9IwzK4hKuuLHJLVYLOJL7JGKzG7zGTnH7nHY9HyzIF9IczJ61JXzK1hKnCLKJLSYLPJLIJLBJHzNHzNIGhIgnI-9JB1JVzJtWK6_KZmKsCLMkLVDLU3LRCLLILC3IT3IYWJ49Jv9KE1KNfKefKiSKzmLFJLXCLrZLmYLaDLXCLO3K_3IF3IhCJTUKGUKx7LR_LkuLZuLlYLsJM4tMBtM3kLpkLbCLB3__0I23ITIJJIK7UKqDLJU!A__0HtJIHkJ3uJyCKkD!B__0HiYI6tIru!___0!___0!4__0", "" },
		{ 10, 42, "!F__0Aru!E__0BH3BdC!C__0BP3BfIBwICII!B__0BECBYIC7NCdID51!A__0A_3BaCByhCwWDSfEK1!9__0Al3BL3Bt_CghDdWEL_F0I!9__0B23Bd3C13CfIDW3E43EeI!8__0B03BC3Bc3C13CUCD6CDW_DuI!7__0AxIB2IBB3BX3Bw3CK3CkUChID1I!7__0AxIB2IBB3BR3Bq3C93CO3CK3CDIOw1LqnJ49G8zE6nCYNBckArUArIAyIB23BJ3BfCBq3B-3BvIBbINA9KY9Hp9FsnD_nCMKBaJAsJAlkAqCAx3BC3BT3BY3BZ3BGIAvWLy1JXzHHnFHnDNnC41BGtAloAarAiYAnDAuUB63BCIAy3AdI9nzL21Id9GcnEjnDCnBt9B5RAioARoAVrAdJAjUApkAf3AL39iK8mWJh9HuzFn1E1zCg9BTNA-tAbtAEtAItAOJAVuATIAE39sC92N7-hIhnGy1F3zDUzCENBKZAqtAOtA4tA4tACJABIA2I9o39HI8I17FfH-nGGzESzCr1BuNB1jAWkA6J9wt9ut9uk9lI9bI9II8dW7W16Yz", "" },
		{ 10, 43, "H-nGGzESzCr1BuNB1jAWkA6J9wt9ut9uk9lI9bI9II8dW7W16YzFynEfnD4zB-zB5hARj9uI9Zk9UU9Uk9IJ9BJ8xk8W_7wN6rz5p9Cx9CUnBNnAP99yf9M18xW8h_8iI8f38W38K388m7dW75h65n57zAezAL99C99Cz8n18Hf7vW7lI7mI7p37e37RI77_6iN64z5294GW8J98097_97t97cz7D16zI6pI6q_6xI6mI6U_6D_5jh50z4EW3e_6mz6an6On6Dn5zz5xz5un5qf5vm60I5sI5YI5E_4mN4E_3dI2-I5Hn54n4t94p94m94mz4mh4pW4oW52_5034nI4O_3_I3eI30_2J_3g93cn3a93Vn3Sn3Wn3Wz3Zz3oK4AD49_3tW3Oz3012nh27n1W92Dn2Cn2Cz2An2An2Dn2Fz2H12Xz3RC3JW2lz2Oh29m1wK1e11Nf1Zh1Wo1U81Ro1Nd!30002Tf2LW20h1r11h11b11Pc!90001Tl1eK1Wf1P1!D0001MX!_000!Q000", "" },
		{ 10, 59, "!_000!_000!_000!_000!W000", "5I2146X4J114085J113Uy6J114MV4K114P8" },
		{ 10, 60, "!_000!_000!_000!_000!W000", "C6313w8C731448" },
		{ 11, 1, "!_000!a0001h11TI!C0001Qc1tc2F_!C0001Mc1uc2MW2v7!C0001o12FK30C3gU1jz!B0001lf2gK3aU4BD2Nc1kc!A00026f3Ah42D4i_38m2Z91tn0000001Ph1Pf1QN!30001d92of3mI4NN5EW3km3KD2th2Ih2Mu2LK2Mj2Mj1_h1W41cN1vh2WW3E74274uz5kK4Uf3_13fn3N93L13Eh3EZ3FR2pS2KS2OU2fU3473lC4SK5Qh6J_5gN54m4nh4Xz4Vj4L93r93ij3VU33k39U3MS3m_4TN5F_5yC6jI6bf67h5u95j95f15S95194X949z3rf41f4HW4Yf5Kh5w_6d_7EW7o17Jj79K6_z6x16h96I95on5I95015Gp5H75af66_6i_7OW87K", "" },
		{ 11, 2, "7o17Jj79K6_z6x16h96I95on5I95015Gp5H75af66_6i_7OW87K8r48HZ87Z80k7xU7tS7Qz6_96Qn69h6EW6Jp6UW6vW7NN86N8wK9Z495Z8zZ8pk8kU8eD8Wm88z7in7Hz7N17N97Xz7zK8Ph90f9fSA7u9xu9mu9ek9YU9TU9MU9FS8tf8Uz8V98Yn8lf96_9MN9vSA6DAMuAGCA9CA4kA4kA1I9tC9kC9aU9Mk9Mk9Tk9ck9tkA5DAJDAUJAZtAVkARkAOCAMkAIIADIA6I9xk9qU9lk9pUA0kADDAPDAZUAhkAfJAmUAkkAjCAWCAXkAPCAJCAECA7CA4UAAUAKkAVCAbCAhCApCAuUB2UB5kB8CArIAcCAVkAOCAJCAKCAIkAPCAWkAaCAeCAlIAsCB3JBJuBTuBakBKCAyCAfuAWuAPkASkAYCArkA-DAuDApkAqCAxIBAJBOuBYkBzkBrCBUCB7kAwuAmDAnkB2kBUUBdDBZCBVkBCUBGSBBJBbkC8UCUkCICBzCBgkBOkBCUB8kBekC9kCIkCEkC8kBwkBd_BKkBrk!2__0CHCB_CBfkBUUBRkBvkCQkCUkCWCCnk__0__0BSk!F__0BLk!___0!2__0", "" },
		{ 11, 3, "!___0!b__0AjU!F__0ATDA5D9wJ!D__0A8k9pk9nC9tU!C__09dk9Xk9ek9kC9qU!B__09FU9Mk9Uk9cI9iC9oD!A__094D9EU9Lk9TU9Zk9gU9nD!9__08vk92U9DU9Kk9TD9Zk9ik!9__08kk8uD94U9Ck9ND9Tk9ck9kU!8__08Vt8jD8vD94k9Fk9Nk9WC9fk9nD!7__08Co8Zr8ot8zU97U9Hk9RC9ak9iU!7__07yR8Ko8it8uk91k9Bk9Kk9Uk9dk!7__0", "" },
		{ 11, 4, "7yR8Ko8it8uk91k9Bk9Kk9Uk9dk!7__07dR87t8Vt8nZ8xu95J9DJ9Ok9XC9fC!6__07NZ7rt8Ht8dZ8pZ8_J97Y9IJ9Rk9ZC!6__06xm7eJ83Y8TJ8hD8uD93k9Dk9Mk9Vk9eC!5__06U_7FI7rC8J78ZD8oD8-U98k9Hk9Tk9ck!5__066S6wD7YU88U8RC8hU8tU93U9DU9OU9ak9wk!4__05qC6aa7Ia7vU8HU8a78pU8-D99D9MJ9hkA1k!4__05US6Ga6wa7eD87C8T78hC8uC95u9RJ9pkA3k!4__057S5-a6ka7PD7z78KC8cC8pI94u9Wu9tJA7U!4__04uC5ja6Va7DU7iU8DC8U78jC92u9Wu9xkA7kAEC!3__04nD5ba6MD74U7a786I8PI8fU8xk9Ok9pJ9_kAFC!3__04jU5UD6HD6wU7SU80C8Mk8hD8xk9Bk9bZ9rkAEC!3__04UU5DI5z76ja7JD7tD8JU8iD8zU97k9Pu9jCAAkApk!2__047U4tm5kC6Va78a7iD8B78VD8tD92U9LC9kIABIAhk!2__03kC4XI5LI6EU6tD7XD84D8ND8gD8wU9HC9kkAFCAjC!2__03XC4K75575zC6hU7JD7uU8Ea8YU8sU9GU9qUAOkB0k!2__03Sm4DU4-U5nC6VC7977i785U8R78nU9Jk9qkARCBBm!2__0", "" },
		{ 11, 5, "3Sm4DU4-U5nC6VC7977i785U8R78nU9Jk9qkARCBBm!2__03M747D4vU5eC6NI71C7b78178O78kU9FD9lUAHmBC9!2__03JU43a4oD5YI6Gm6yI7X77xU8M78hD9BD9iDAEfBNn!2__03D740D4nU5SU6CU6tD7TC7tC8HU8cD92D9ZUA7mB8z!2__03B742U4n75SD67D6pD7NU7qC8A78RD8wU9VUA3CAuN!2__03BS44U4kI5O76476m77GU7k785C8PC8wC9WCA6IAsm!2__03LU44a4kC5NC67C6j77G77lU86C8UC90C9cCA9IAvm!2__03PS44a4jD5R76C76v77VU7na8Aa8aD92k9ekACNB41!2__03q74ID4-U5i76UC7B77YU7qa8Aa8ZD92k9emAZzBeh!2__043U4YU5HU5_k6oC7J77bU7tU8CD8aD8-m9m1B6fB-C!2__049D4nJ5Vr68Z6qC7HC7bC7tU8F78f78zm9u_Ap_BkI!2__04OD50Y5eo6CJ6mC7EC7YU7zD8M78cC8rC9SSAJm!3__04O753r5cR6BY6gJ77U7XU7sU8CU8T78i79GC9wJ!3__04CU4or5Nt5vr6Lr6sY7I77aU7tD8FD8YU94k9itAJJ!2__03xJ4Wr54o5eR66R6et76U7PU7ia80a8NY8uJ9VZA5Z!2__03et4Eo4no5MR5vR6Ot6sJ7HD7ZY7qa89Y8ct9HZ9vZ!2__03JR3vo4Uo51R5eR6DR6eR77R7Qr7hr7-r8Rr8_Z9gZ!2__0", "" },
		{ 11, 6, "3JR3vo4Uo51R5eR6DR6eR77R7Qr7hr7-r8Rr8_Z9gZ!2__037R3jR4IR4vR5UR66o6Zo73R7JR7Zo7qR8Ho8mZ9PZACZ__0__02th3cR49o4mR5NR5xo6Ro6vo7Co7Ro7jR88R8et99Z9r4__0__02oZ3WR43o4eo5FR5ot6Co6ko72o7Io7Zt7zR8PR8ut9Q4__0__02lt3SR42R4bo58o5gt63t6To6so77o7Pt7lJ89Y8Zt8_t__0__02jJ3Qk3qY4MJ4xt5WY5vY6IY6gr6yo7EY7WC7sk8EJ8cJ__0__02ik3KC3kC4Ak4gk5EY5hY67D6RD6lr72Y7H77b77wk8FJ__0__02aI3Rm3xC4O74s75EU5iD66U6QU6iU6y77877NU7gU7-k__0__02Qm3MW4CI4j757U5TU5vU6GU6b76pC6-C79C7JU7VU7nC__0__02EW39N4EN4-75I75gU64U6TU6f76q76_C79C7JD7TD7fU__0__02V93mz4a74z75JU5mU6D76WD6ha6sa6_U7A77KD7UD7fa__0__03cf4DU4ZU4y75OU5wU6O76Y76jU6sD6_C79C7KU7VD7fD__0__049_4OU4jD5675dU66U6RI6e76o76wa7377CC7NC7XC7iC__0__04K74aU4-U5QI5s76FU6Z76jU6sa6_a7777HC7QC7aC7nC__0__04WC4uI5KU5gm63I6OC6aD6m76wC7277BD7LD7U77f77rI__0__04vI5GC5bU5uC6876N76aU6oC6_C76D7Fa7PD7Z77kI!2__05K75ZI5qI5_76C76QU6bU6pU70C78C7H77T77dC7l7!2__0", "" },
		{ 11, 7, "5K75ZI5qI5_76C76QU6bU6pU70C78C7H77T77dC7l7!2__05dC5nI5-76476JD6RU6c76o76_C79C7JC7T77d7!3__05sJ5_76576BU6La6TD6dD6oU6z778U7KD7TD7d7!3__05_r64769C6HD6Qa6Wa6fU6n76wU75D7Ha7RD!4__063D6876F76ND6Ua6aa6g76m76u773U7ED!5__06676CD6KU6SD6Za6eU6l76pC6uC71I!6__069U6GD6OD6WD6dU6kU6p76qC6uI70I!6__06BD6Ia6QD6YU6dU6l76pU6rU6w7!7__06DD6LD6SU6ZU6eD6j76oU!9__06GD6NU6UU6bU6gU6kU!A__06KD6RU6YU6bU!C__06ND6UD6Zr6cJ!C__06Pt6Xr6bo6gD!C__06St6Zr6fo6lr!C__06WR6dr6ho6nR!C__06ZR6go6ko!D__06dR6jR6no!D__0", "" },
		{ 11, 8, "6dR6jR6no!D__06gR6nR6vo!D__06iI6rk!E__06lC6y7!E__06s7!___0!___0!___0!R__0", "" },
		{ 11, 16, "!___0!___0!w__05Yg!F__05Wg5Wg5Xs5aP5gs!B__05Ug5Ug5Vg5YP5fP5lP5tP5_P!8__05T-5Tg5Ug5Wg5cg5hg5nP5uP60g!7__05S-5S-5Sg5Vg5Zg5dg5iP5og5wg62g68P!5__05Sd5Rg5Sg5Us5Ys5cg5iP5og5ug5_g66P65P!4__0", "" },
		{ 11, 17, "5Sd5Rg5Sg5Us5Ys5cg5iP5og5ug5_g66P65P!4__05S-5Rs5Rg5Ss5Xs5cg5iP5pg5us5-g64P62g5-s!3__05R-5R-5Rs5Rs5Ws5bg5jP5ps5vs5-s61g5_g5xs!3__05P-5Qg5RP5RP5Vg5bs5js5qs5ws60P60P5-P5vs5nL!2__053-5Bg5Dg5Os5Rs5Zs5is5ps5xg61g5_g5zg5uL5mL5fs__05Vg4g-4tg4_g5Cs5Ls5Tg5eg5os5vP60g5_s5yg5tL5la5d-5Ys5Ta4J-4Wg4os4_s5Ds5Og5Zg5lg5ug5_g5-g5xg5r-5j-5a-5Wr5Rd3-g47s4Os4pP51P5Kg5Zg5js5vs61s5z-5x-5q-5gg5Yd5U-5R-3jg3ps3-s4Ng4rP56s5Us5js5vL62s5-s5w-5og5dP5X-5TS5Rt34g3Jg3ks3yg4Qg4sP5Gs5dg5pP5zI60P5xP5pP5fP5Ws5Ts5Q72IP2bg36g3eg42g4YP4-P5OP5cI5pI5wP5-P5wg5rP5fa5Ts5Q71gh26K2aD39D3cU46C4ZI4zU5I75X75kC5rP5yC5vs5jI5UC5QD1L11qc2Ef2jD3CD3bC43I4W74vU5C75Q75b75kU5nD5aI5UU5QU0001W11yc2Lh2l73B73cD42D4N74n75375H75SU5bD5Z75U75QU0000001Wf1vc2Jh2j73Ha3la3-Y4974RU4f74u756D5DU5J75K7!20001Vc1xc2LN2qD3Pa3kY3lY3sD44U4I74ZU4nU4vU51U!30001hc25h2OD2xD3ID3MC3OC3UC3qU4AU4SD4eU4mU", "" },
		{ 11, 18, "!30001hc25h2OD2xD3ID3MC3OC3UC3qU4AU4SD4eU4mU!30001SZ1ph28U2XD2na2ta2ym2_73G73lU43D4ED4UU!30001ME1cr1uW27N26U2BD2Qh2YC2r73I73j73zD48D!50001Mj1Zc1Vf1V71kc24W2RC2u73JC3d73oU!A0001Wt21_2U72t73AU3PU!B0001Pf20N2T72iD2xD!C0001Vf22K2MD2YD!D0001Xf1yK2ED!E0001X11uf!F0001Vc!_000!s000", "" },
		{ 11, 36, "!s0001VX1YV1QV1LV!B0001f11vN1wD1la1bY1OX!90001eh24N2M32R32K326h1ef!60001ff1ih1zm2L_2dI2q33032p32gW2D11g1!40001df2DK2dI2tm3F_3aI3f_3kh3cW3KI2km24N1cj1RK1Qf1Mc1Y128N2i33ZI3r_45W4Sh4ih4rf4d14Dh3gh2zh2Mz2Hn2G12IW2Mh2mf3G_4k94qz5K15l162z69n5rz5an50z4Jf3jz3e93Tz3NW3Yf3_N48I65969z6j17K17W17Vn7Cn6t96In5e950z4u14jz4Vf4m_4tW52I8Bn87z8Z18tz9Qz9Vn99z8f97m17616Sz6Az5y95gn5nn5_h5wIAfnAkzB49BinCZnCDnBhnBG99xn8vz8Dz7k97Oz6vn70h6w36qIDe1DS9E5nEVzE-fERjDumDMhC3nAnn9kN8_m8Pt80o7ut7pY7hUGVfGT9H0nGd9GC1FX1EBjDaNCS9BFnAAN9Wu8oR8Go86R7za7a3JEKJJhJPjIwjIAKH31FGzDkfCdzBTzAPN9ZC8_o8Sr83U7j37N3KMRJqNJaZJBtIQjGt1F0zDM9CBfAzz9zN9H38jr89U7i37M3763", "" },
		{ 11, 37, "KMRJqNJaZJBtIQjGt1F0zDM9CBfAzz9zN9H38jr89U7i37M3763KrtKQ4JrjJFNHh1G81ERnCn9Ba1AUz9cm9038P37r37K37536t3L7JKfNJxRIkzH99FT9DonCF1B9hAAW9N38h38137U379I6wI6m3LBJKtNJyhIQzGj1E_zDL1BnfAq_9v_9838M37f37I372I6tI6i3LC3KlCJrWIAfGYfEg1CtfBPzAQ_9eI8y38C37c37H37336u36g3K_3KZCJc_ICfGC1EJ1Cd9BBnAGI9Y38r38937a37J37436t36e3!5__0Ca1BAzAJ39a38s38A37Z37HI73I6qI6a3!___0!___0!f__0", "" },
		{ 11, 41, "!___0!___0!___0!p__0BSIBG3BFUBHUBL3BYUB-DCSUCu3DF3DfW__0__0A_CBLZBduBduBg3BdCBU3BOIBU_ByICPDCpUD8UDXUDnCAruAouAtuB74BQ4BjmBoWB_NC5_CAzCj1CzfDGzDezDozE5zEU9", "" },
		{ 11, 42, "AruAouAtuB74BQ4BjmBoWB_NC5_CAzCj1CzfDGzDezDozE5zEU9BdCBauBX1BkzB_9CF9ClzD6hDGzDv9EN1Eo1FGzFTzFS9Fn9Ft9CIICW1Cl9D2zDI9Ds9E0zEN1E-1FdzG31Gg1H51H7zH7zHDzHI1D51DszE6nEdzF7nFvnG4zGNfH2fHU1Hx1IXlIwBIuhIw1I-fJ6dEK1FJ9FsnGKnH7nHw9I51I8zIp1JJfJm6KSiKdTKkyKmlKsBL7dF0IFQWG4nGZzGw9HKzGozGLnGs9IGzIezJQzJXzJU1JSzKP9Ks1EeIEoIEvhF81F0zEvzEtzEY9EXnF7zF6zFCnFfnFhnFe9Gm9Hy9DuID-CD-NDg9DXzDOzCt1CT1CP1CSzCH1C7zB-9CAzCNzDD1EQzD1ID6_CcfCDzBk1AwfAV1A119zzA099r19jn9dn9Xz9jz9yzAwzCDIBqWBKKAJf9Wf8kf8Ch7w17hz7gz7Z97Nn7In7D97Lz7T97h9BbIB7_9xf9318L97X176f6Wz6D165z5vz5l95f95df5j95pn5vnAvW9p18qh80K7Fh6Wz5t95Hz4dn4V94Nn4Gn48942142946n4An9nz8pN82_7HW6Q95Xn4vz3tz3Fn39n31n2vn2u92X12Un2M92Qz8mW81_7JW6H95Qn4Y93Uz2Sz1nn1qn1m91pc1e90000001Rr1Wy7-h7E_6J15Mz4J93N92Hz!90007Ff6Mh5H14I93En2H11Sh!90006Yz5Mz4Hf3Tm2ZK1i1!A000", "" },
		{ 11, 43, "6Yz5Mz4Hf3Tm2ZK1i1!A0005p94nf3yI39C231!B00057z4HI3e32gh1Xz!B0004GW3l_38N211!C0003e_31W2Gf!D0002-I2Dh1Wc!D0002J_1XN!E0001W9!F0001Nf!_000!_000!N000", "" },
		{ 12, 0, "!_000!_000!60001bc!E0001jc28f!B0001S81WK1nc2KN2iU!90001NN1j41__27N2QN2va3DS!80001T11qh2FC2X72i733I3W741S!70001T11zf2Lm2mC3373P73oS4GS4lK!70001hh2ES2mu3DS3jD42N4g_58h5uz!60001Lh1um2W734S3n_4GW4_h5dK6Ez73z!60001Tm2872m73QN4KK56h61h6ef7S18Ez!60001mC2RI39W4214vW5mh6pf7gW8Tf9Kh", "" },
		{ 12, 1, "!60001mC2RI39W4214vW5mh6pf7gW8Tf9Kh!50001Q82372vC3gW4eW5c16Y17gf8cf9VKACD!50001XN2Ca33N4Fh5Ih6Hz7Rf8V19RfAKmAnD!50001lc2PN3df4xh5z17898919E1AHhAsUBDk0000001O11Tf1X11_92Xn3F14Qf5Zf6j97w98-99y9A_hBRkBQD1h11if1kf1s12Tz36z3en4Hz5K16Qz7W98Y99b9AZzBahBwkBnk2F_2F72KK2xf3ch4B_4f_5Jz6Kn7R98Fz9CKA6nB99C6mCEkCGC2v733W3RK3zh4V_4-_5Yf6Q97V18Cm8-N9jWAchBTkCEDCUkCvC3gU41C4P_4r_5H_5m96en7Yf8G_8um9Y_AFmAukBakCLUCvkDSk4BD4bm58m5bW66z6kn7b98L_92m9WCA9mAfIB7CBqCCKCCmCDNk4i_5H75tm6Uh7717j18S_95I9gCAECAhCAzCBLCBkCC1uCauDFu5EW5sm6X97NN7zW8Xm9Am9dkACkAfDAtDB9kBLCBckBvuCauDMk5kK6d97Yn8K_8lI9Hm9kDA9kAdDAqDB3UBFCBPCBZkBvuCkkDVk6J_78W83W8pU9KU9tkADkAakAoUA_JBAkBJkBSIBcCCGSD3SDpu6jI7SW8SW9BU9kDACCAXCAmkAzJB8JBHJBOkBekC8kCpSDPuDru7EW8218-W9dkA5kATuAk_A_4B9tBHJBJJBTkBzkCVJD0JDRu__087K8s19Tm9uCAMkAiKBKzBnjBZZBcJBMJBMkBnJCYJDCY__0__0", "" },
		{ 12, 2, "87K8s19Tm9uCAMkAiKBKzBnjBZZBcJBMJBMkBnJCYJDCY__0__08wK9Y_9qCABkAeuBMNC7jCXuCHJC0ZBkZBfuCC4!3__09fS9vCAFkAaJBCJBwuCduC_uCbZCIJC5uCJu!4__0A6DAMkAgJB4ZBkZCMZCrZDFuDAZCgZ!6__0AUJAhJAwuBSZC5ZCYZC-ZDUJDdk!7__0AhkAxCBCZBntCEtClZDCuDiJ!8__0ApCB3CBeuCBRCiYD2kDYC!9__0AsCB9mC3mCpYD7DDTk!A__0AxIBd_CVmD6kDGC!B__0BGSC0CClCDAU!C__0Bd_Bgm!___0!q__0", "" },
		{ 12, 17, "!N__05aJ5CZ4tJ4bU4GU4HC!6__05a-5gk5mJ5qJ5XR5Br4pt4Tt4AJ4BI4GI4M74QD__0__05Wg5Wr5Xr5bR5fo5lo5Yo5Bo4oR4SR47Y4774BI4HI4MU4QD5Vg5Ud5Ur5Vr5XR5bR5eR5Zo5AR4nR4Sr47r43U48D4C74H74MU5Ta5Sd5SR5Tt5TR5Xo5bR5bR5Bo4mo4SY4BD42U45a4AD4FU4KU5Rd5Rr5Rr5RR5RR5Sr5Xo5bR59R4hD4RD49U41744U48D4DU4IU5R-5Rr5Qt5QR5Qo5Rr5WR5aR58Y4ZD4GD4273_C43U46D4BD4GU5Rt5QR!25Pt5QY5VY5ZR50D4PD46U40C3-C41745D4BU4GU5Q75P75OS5OS5PC5P75RD5TU4uC4J742D3zU3w73-742D47D4CD5Q75P75OI5O75P75PC5O75IC4hC4873wa3pa3oU3uU3yD40D46D5QD5PU5N75O75I75DI5B74xU4TU3-U3mD3eD3fC3kC3pD3tD3xU5QU5O75L75G75074v74iD4RD3-U3h73XU3TU3TC3ZI3fU3jD3nC5QU5MC5CU4zU4hU4QJ4DD3yD3g73P73LU3HU3G73N73SU3XU3c75K75ED4xD4hD4ID41J3mD3WD3EU2-C32I31I31U3AU3GU3IU3LU51U4yU4cD4Ga3xY3dY3IY2-U2jC2SC2UC2hI2mD2vU30732U36C4mU4f74GU3vY3ar3FY2vY2VU2DU1y_1-h2Eh2R72b72g72j72mI", "" },
		{ 12, 18, "4mU4f74GU3vY3ar3FY2vY2VU2DU1y_1-h2Eh2R72b72g72j72mI4UU4J73tU3WY3Br2tY2RD1zS1fK1Mc1Xf1wh2Gh2II2Lm2OW2PW48D3w73W738k2pU2R_1wN1Oy00000020f2411zc1tN1sW1tf1g13oU3S734C2i72JU1uW1Sr0001if1n11q11i11bc1W11TI1L10003PU3372i72FC1t71Uy1O11S11W11a11Uf!50002xD2j72H71uU1bX!B0002YD2L71vC1cX1MX!B0002ED1yN1Zh!D0001uf1dc!E0001Vc!_000!_000!6000", "" },
		{ 12, 22, "!_000!_000!_000!_000!W000", "AI441-T" },
		{ 12, 36, "!P0001K81P81X81S8!20001Kx!60001MV1U81ff1qf1zI2231_3223213213!50001RX1cX1nh2Ef2R_2h32p32n32p32p32o3!30001Qf1ac1jh1w72KC2kI3333MI3XI3b33b33a33d31ff1iW1iN1hc1mf1w126_2Ua2x33633M33kI3uI4234A34C34ID2DK2D32Eh2Bc2Bc2I_2i33333G33ZI3qD4934K34a34h34l34r32i32l32m32k32j32q33F33S33i_4E34U34mI4y35535A35Fa5L33G_3I33N33L33G33P33c33tI4R_4v35A35MD5Ta5Za5eD5jD5l348I4CI4E_46_3y33x34534aI58I5T35ha5jY5ma5sa5rD5u35-I52I58I59I4zI4lI4k34y35G75eU5za5_Y60Y62a61a5_a6236635wI5t35y35k35R35N35a35gU60Y6BY6DY6Eo6Do6Ba6Aa6B36Da6qI6eI6d36Q366360360363U6Ho6Mr6Mo6Ko6Jo6Ho6Ga6GU6ID7hU7PI74I6p36T36JI6II6JI6N36RR6Po6No!26Ma6MD6L37a37D36_36k36S36LI6HI6HI6NI6SJ6Qt6Oo6Na6Ma6Ma6MU6N37N37536w36f36RI6MI6GI6F36M36SU6Rr6Pr6Oa6ND6MD6N36O37636w36kD6U36I36D36E36I36O36SD6Ro6Po6OD6O36N36O36P3", "" },
		{ 12, 37, "7636w36kD6U36I36D36E36I36O36SD6Ro6Po6OD6O36N36O36P36t36jD6Z36MI6B36B36G36L36P36R36Ro6Po6OD6O36O36P36Q36m36e36V36JI6836736A36H36P36S36St6Qo6Pr6P3!2__06i36a36S36H367364366369D6Ja6SU6TJ6RR!4__06g36YD6Q36H365361361366J6Ir!7__06e36X36P36F3653603!A__06a36T36M3!___0!___0!T__0000000!E__0000000!6__0", "" },
		{ 12, 41, "!___0!___0!___0!j__0DfWEWzFi1HUzJZ1LnzO2iPd-QFJQYJQnCR3CR5JQrt!2__0DnCEDmF6fGi9IZzKs9ND9PJ4QEZQWtQZJQlIQl3QhkQjUQmUQpUEU9EkzFLzGinIrnKjfMu1P4NP_ZQVtQYtQbJQbuQauQdUQgkQik", "" },
		{ 12, 42, "EU9EkzFLzGinIrnKjfMu1P4NP_ZQVtQYtQbJQbuQauQdUQgkQikFt9GF9GonI6nKB1LZfNn1P9hQDZQWtQbtQZtQYJQWtQUJQUuQWCHI1Hp9ISnJkzL51MR1NuzPTNQERQVtQbRQYRQWRQUtQQtQMtQJuJ6dJdzKJ9KunM71N1fOYfPgZQHtQWZQgRQfRQZoQWRQPtQKtQGZL7dLTfLx9MH9N2INihOz4PuZQJZQWZQiRQlRQeRQaRQStQKZQEuKs1LT9Lf9LmzMhzNnfOYfPMhPszPyzQ2hQ2ZPxtPvhPVzPH9P3nHy9IQnI-nJDzK0zKuzLq9MqzNnzOSnOd9OtfO-KORzNw9NhnNbnEQzEz1FV1G01GC1HK1IJ1JlzKxzM89MZ9MK9M7nLunLw9LrzLjzAwzBY9B_fCG9CYzDgzEo1FtzHTzIf9Ij9Il9IcnIe9ImnJCzJ3z7h986n8Tz8qn9N9A09B59CAzDh1F39F89FE9FJnFV9Fn9GKzHCz5vn6496Pn6d97197Lz8Cn9DnA8zBfzBz9C4nCEnCTnD29EWfFG94An4Hz4Q94i14uz52z5O96An73n8698c99H99iz9wzAd9Bz9DFn2Qz2Y92h93013E13Tz3Zn3K934n3z95b16N985f8tW9K9AF9BYz1Wy1MB0000001e11rn1Wn!20002Q93h95Kz7218J99599_1!90001vn39n4cz66f7TW8QW9NW!90001cn2m94F95e170_7w_8nN!A0002993F94j96QN7H_82N", "" },
		{ 12, 43, "!A0002993F94j96QN7H_82N!A0001cc21c3J95716dW7NI!B0001RK1rf3bz5Y16j_!D0002Jz3nn54z!D0001Q12m93f9!E0001Tz2Gn!_000!_000!w000", "" },
		{ 13, 0, "!_000!s0001bc1Yc1hW1cW1Zh1YW1gf1nf1j11i11RN1LV!400028f2Hf2TW2S72RW2Qh2Rf2Rh2NW27f1u11e4!40002iU2uI3Fm3OS3Of3dn3jn3e13K_3111-91mK1MV0000001Tc1Tc3DS3g_4F_4OK4ez4xn55z4sh4Yh43z2un1pz1OX0001U11wc2Hh41S4Xm57N5ZW5_W6CN6EK5R14w74RK3G92790000001Rf1-c2zj4lK5Of5_N6S_6_m7Gm7KK6b95Jz4dK3P92Iz1Lf0001Vz2Yz3ah5uz6Xz7017Xh80W8AI8Nm7Sz6Dn52n3p92i11s91P92M93Sf4M173z7fn8A18dK8uW8ez8VW7_h6kz5b94Vn3Sh3CN2hz3Rh4G_4_18Ez8qn9Fh9am9om9lh9EN8hW7dz6S95az4d94Nn3_n4In4_z5w99Kh9xWAKmAVSAdkAWU9vk9Hk8fK7Y96rz6095t95dn5on6Wz7C9", "" },
		{ 13, 1, "9Kh9xWAKmAVSAdkAWU9vk9Hk8fK7Y96rz6095t95dn5on6Wz7C9ACDAgDB7UB7DB7DB1kAOu9ru9Nu8gh85z7Pz7Iz7C97F97of8MzAnDBAkBCUBADBADB8UAhuAFIA7S9dS9Ch8l98df8VN8az90z9Y_BDkBGCBIkBFaBDDB9kAzkAhIAfIAPSAAC9sh9nf9ff9fhA4CAMCBQDBPUBOkBLDBHDBDUB8JB8tB9tB8JAyUAkCATkAQDARCAjCAyDBnkBlkBmkBgkBZkBYJBfJBhtBsRC0JBmkBYCB7mAtkA_CB5kBIJCGCCFCCHCCCCC5ICAICGkCRJChJCluCXCCFCBpUBQDBIUBMDBTJCvCCyCD8CD3CCwID0kD2JDIJDUZDYuD8mCpCC9kBmDBQkBRDBYDDSkDlkDtkDuuDluDnJDrJDrJDuJDvuDjCDSCCoSC5kBlkBWkBYCDNkDkkE2CEAuE4ZDxtDuJDtJDwJDwuDpCDckDBUCZIBwUBZkBaCDFuDrtECJEUJ__0E5RDxtDwJDwJDvuDpCDhCDPkCwkCRCBoCBaUDMkD_tEPZEYt__0__0E1ZDuuDsCDqkDkCDgkDcCDFkCukCNSB-kDVkE9ZEPZ!5__0DkkDhkDhkDcCDWCDDkCxkCUkDpuE6J!E__0Dru!n__0", "" },
		{ 13, 17, "!o__04QD4Xa4eD4l74sC4-C5775EU5IU!7__04MU4TU4aU4i74pU4za55a5Da5La5SU5ZU5cU5fU!3__04KU4R74Y74gU4nD4ya56a5Fa5ND5XI5g75i75e75l75G74rU__04IU4PU4WU4dU4lD4xr56r5Ga5SC5fC5n75WI5c75j75CC4tU4wD4GU4MU4UD4b74jU4xa57r5IY5Uk5gu5pC5bI5bI5eU56D4uD4zD4GU4Ma4Sa4Z74iU4uD56a5JJ5Vk5ek5lk5eC5dI5YU50a4vD4_D4CD4ID4Oa4WU4eU4rJ53t5Ft5OJ5XU5bD5WJ5SC5JC4wa4yD4_U46D4CU4ID4QD4ZU4kD4wJ56R5ER5MY5RU5JJ5G75074a73yk3Q83xU43a49a4ID4SD4cU4mU4tr4-o54r5CU5B75574j74E73Xr3Ly3nC3tD3za41D4AU4MU4TD4aa4ir4oa4xa4_74kU4KU3u73B83mY3c73iU3ma3pa3tU41U4BU4KU4R74YU4fD4bC4JD3u73Hr35y4AD3LU3PD3TI3VU3YU3gC3sC43C4BC4JC4M746C3uU3MU2x83XC47U36C37U3AI3CC3F73N73Z73kC3uC4073_U3l73NU2n83FY3rC4OU2mI2oI2qD2xD2-U3573I73UC3eC3lU3eC3c_2by2lr3YD47D4kU", "" },
		{ 13, 18, "2mI2oI2qD2xD2-U3573I73UC3eC3lU3eC3c_2by2lr3YD47D4kU2PW2MI2Pa2Xa2fD2pS34D3IU3Q73Wa3EC2bu2S83FD3sD4Ma4_71g11bh1bY1hy1wN2P12ya38738m2ym2ZS2C82uC3YD48D4hU4wU!20001PX1Sj2JK2gJ2QS2Bk1ur1_82YJ3I73tU4PU4i74qU!40001b81g81g81ld2EJ2dk3773YU41D4TU4dC4kU!40001SX1dX2682wC31m3A73R73iU45U4N74XC4eD!50001To2IN2pJ2_k3773R73kk3-k4Fk4QC4a7!60001w12ht2uR36R3LJ3it3yu4CZ4Ok4WU!50001NZ1vZ2YR2zo3Bo3Mo3hR3vt47R4JR4UY!50001hf29R2lo2_o3Eo3To3iR3yR47R4Io4St!30001Kc1a120h2Wo2mo31o3Ho3WR3mR3_t49t4IR4Qt!30001Vf1mc2AN2aJ2qt34r3Lr3cR3sR44R4DR4Lo4Qo!30001Xf1vf2Et2gJ2wY3AY3Pr3iR3yR4BR4Io4No4So!30001TN1qu2IY2lD2_k3Ek3V73nk41C4Gt4KR4PR4Vo!40001pN2Nk2ka31D3HU3YU3oU43k4GJ4MR4Rr4Yr!40001qf2PU2la31a3JD3YU3pU44k4GJ4PR4Ur4Zr!30001S81sK2Pa2ma32D3GD3WU3oU4174F74Pa4Tr4Xr", "" },
		{ 13, 19, "!30001S81sK2Pa2ma32D3GD3WU3oU4174F74Pa4Tr4Xr!20001NE1dX1uS2RU2oD30D3FU3V73mU3z74A74Na4Rx4Ux!20001RX1kK2B_2fC2qU3473IC3Z73oD3xD48U4Ka4Nx4Px!20001cK21f2T_2kC2vC38I3MC3dU3ra3za46U4GD4Jx4Jx0000001Kf1mc2Bc2bm2mC2y73AD3QU3d73rx3-I4774DD4Ga4Ha!20001nc2Ef2YI2mI2x73973NU3bD3pa3-745U4Ba4Ea4FD!20001lc2GN2WC2i72uC36I3II3XD3jD3wa42a49x4CD4ED0000001My1kc2E_2OD2aa2mD2-73AI3OU3eD3pa3_x45x4Ba4DD0000001PV1jf2A_2NU2UD2bJ2qJ32J3GD3Va3kY3uY43r48t4Dt!20001cy1_W2EU2ND2VY2ht2uJ36r3Mx3cx3rt3_R47R4Ct!20001VX1nj23C2D72OY2ar2mt2-r3Cr3Tr3lY3yR45R4Ct!20001LX1eh1_N2BI2LZ2VR2iR2wR39R3PR3fR3uR42R4GR!30001Uc1q12B_2Kt2Ut2eR2to36R3MR3dR3sR43R4IR!30001L11ic23f2Lt2Ut2eY2sY36R3No3dR3vR47R4Lo!30001Kj1hc21c2LZ2VY2eY2st38R3Oo3iR3yR4Ao4Mo!30001L81fc1_12Mk2WJ2fJ2sJ39t3Ro3lo3_o4Bo4Oo!30001PV1iN24U2OD2XU2hU2vD3C73VU3qJ41k4Ek4Rk", "" },
		{ 13, 20, "!30001PV1iN24U2OD2XU2hU2vD3C73VU3qJ41k4Ek4Rk!30001RV1jl26N2PU2YU2hD2xU3CU3VU3nU3_D4CD4PC!30001TX1kj26h2N72VU2ea2ua3A73Q73jU3xU49D4MC!30001TX1j425K2K72S72bU2qD35U3MI3eC3t746U4IC!30001OX1ft20h2GU2O72XI2h72y73FC3Wm3jI3xI4A7!30001MX1at1vf2ES2KC2TI2dI2o73473NC3cI3mI3-7!40001U81if1-K2CC2NC2WI2f72s739C3P73cU3nD!50001Sy1hh20W2C72NC2X72iD2t737C3O73cD!60001Q81jh21W2DD2OU2YU2l72vU3AD3RD!70001S81ll21N2DD2OU2a72kC2_D3Ga!80001XX1kf20h2EU2OU2aC2r736D!80001KX1T41i121K2HS2TU2jC2-U!A0001Qh1kf23f2Mm2bU2uC!B0001f11_12KW2WU2o7!B0001Vc1-12JW2T72h7!C0001f12GW2Q72b7!D0001n12BS2S7", "" },
		{ 13, 21, "!D0001n12BS2S7!D0001Rc1uh2JC!D0001Vc1tf2J7!D0001Vf1wf2KU!D0001W11x12LU!D0001Xc1zc2NC!D0001Zc2012Q7!D0001e12212TU!C0001SK1sf2HS2Zx!B0001Tj1sf2Gu2Ux2hx!A0001V41p129N2Pa2da2ma!A0001af1z12Nm2WD2cD2iU!A0001S41nf26h2Hm2VU2fU!B0001Td1mf1xh25m2Ja!C0001St1d11o11yh!D0001N41Wc1gf!F0001Pf", "" },
		{ 13, 22, "!F0001Pf!_000!_000!N0001QX!E0001T41gh!E0001gl23N!E0001zN2QS!D0001kK24j2N7!C0001T41nl27j2Q7!C0001bj1xj2Km2dU!B0001NE1jj27j2Wu2la", "" },
		{ 13, 23, "!B0001NE1jj27j2Wu2la!B0001dE1t42Dk2YD2oa!A0001VX1mZ20C2I72c72uD!90001PV1kZ1_42DC2VC2nC2_C!80001RV1eR1zZ2ES2SC2iC2xI36C!80001cR1uZ27Z2PU2dU2qC31C3DC!70001OR1oR28J2KD2WD2jD2u735U3LU!70001OX1p42D72ND2XD2iD2xD3CU3S7!70001P81lR25C2M72V72i72za3F73V7!80001c81zR2HJ2VU2iU2_a3GD3WD!A00028x2OU2fC2vC3CU3Za!C0002Nk2em3873Wa!D0001xY2eI3BC!E0001R82aS!E0001MA1SX!E0001MA1RA!90001Mo1ho0001KA1MA1NA1QA", "ON362AARO162CANP1629ASP162EAMQ1629ATQ262HAVR152JALS1429AKT1328AOT332CARU122FAJV1128ANV112BASV112IA" },
		{ 13, 24, "!90001Mo1ho0001KA1MA1NA1QA!90001MV1rr2Fa1Q81RA1SA1SA!A0001tZ2JD2Pa1s81TA1UA!90001U42742TD2cU2ZD2RY1VX!90001P81z42Tu2dU2oD2vU2nU!90001TX1t42E42bu2rD38U3I7!90001WE1rx2CU2YD2sD3DD3Q7!90001YV1sy2EC2aC2wD3GD3bU!90001XV1qr2GU2c72yD3GD3YC!90001UE1or2EJ2eU2zD3IU3cC!90001TE1mj2Cj2dD2zD3I73g7!90001TE1lt29a2aa2xU3JU3iC!90001XE1m82AD2Z72va3Ca3UD!90001aV1o428C2X72kD31D3HD!80001OV1ZE1m424W2S72WD2f72zI!80001RX1ZV1l421f2NS2MD2LU2bm!80001PV1YV1hZ1wf28f26K22K2BW", "L0112AAN0612FAT0352LAO1512HAQ2312JAR3212KAU5212MA" },
		{ 13, 25, "!80001PV1YV1hZ1wf28f26K22K2BW!A0001OV1cj1pf1nf1cc1dc!C0001SZ1Mj!_000!_000!_000!l000", "" },
		{ 13, 35, "!_000!_000!_000!60001Nh1a71Vf1NK1Kp!A0001ff1pU29U2Fh2AW2O_!80001Mf1jh25I2TD2qD31m3F_3RI!80001bN20I2R32t33E33c33pD3z3!70001bf1zI2OI2r33GU3iU44D4GY4N7!50001TK1i120_2X32y33SD3sD4DY4Xo4mr4vJ", "" },
		{ 13, 36, "!50001TK1i120_2X32y33SD3sD4DY4Xo4mr4vJ1Kx1Px1Q81U81Z81hK1uf27h2Z331U3Ya41a4QY4po57r5Kr5Wt2132232532632632II2T32i33DU3go48r4ao4yo5Mo5eo5no5uo2o32r32w32_33233C33Aa3Q73to4Do4gr51o5Po5mo5yo63o69o3d33h33m33s33r33r33o346a4TY4tr5Eo5ao5oo65o6Bo6Io6Oo4ID4N34S34UD4P34N34T34ma59o5Xo5vo60o6Co6Jo6Oo6Ro6To4r34y35535935234_35A35PY5sR6Go6Ro6Qo6Vo6Uo6V36WU6ZU5L35R35b35i35i35e35p35-D6Mr6mr6mo6ko6eo6cY6d36eD6h35l35w36436B36D36F36M36WU6vY73r72r6-Y6sa6kD6k36m36p35-I6736FD6M36U36g36q37037B37J37B373371a!26v36y36636Er6KY6VJ6hU6s37237D37J37LD7DD7537537437337837C36Da6Ia6Mr6Yr6la6z37C37JD7OD7Q37K37B37B37D37G37K37M36ID6Ma6PY6bD6pD7337G37RD7T37U37W37R37S37V37U37S37W36L36O36Q36d36s37537J37V37XI7Z37a37c37h37n37o37kD__06N36P36T36c36q37537K37Y37bI7e37g37j37q37x37-I__0__06O36R36U36a36q37537J37Y37f37i37m37p37u3!3__06P36R36U36a36mI7037G37U37Y37a37c3!5__0", "" },
		{ 13, 37, "6P36R36U36a36mI7037G37U37Y37a37c3!5__06Q36R36U3!___0!___0!___0!v__0000!F__0000__0", "" },
		{ 13, 41, "!___0!___0!___0!h__0PlCQ1o!C__0PF3PLCPa7PrRQpU!9__0P8JP5JP57P9CPYCPtrQikQfk!7__0PNJP2JO_JO-JP0UPNUPq7", "" },
		{ 13, 42, "QikQfk!7__0PNJP2JO_JO-JP0UPNUPq7QWCQTkQPZQPt!4__0PqtPLYP0UO_kO_uO_DPJDPlCQJuQGZQEtQARQBt!2__0Q0ZPjJPJJP2UP1UP0kP3DPKDPgCQGZQEZPzRPrRPltPnt__0PstPZJPVDP9kP2UP1UOykP3UPJUPbCQEuP_jPGKPKJPJtPMtPPtPPtPLDPJDP5JOuCOmCOekOoUP0mPCNP3nOS9O8hOUuOaJOlJOrYOvCOpCOl3OVUOGIO9CNr7NxCNrhNlfNbnN8zN7lNT4NqkO3JOFYOFCO93O63NuCNiINR7N37MyNMIfMDfLjzLRzM7hMWWMy_NFINVINXINUCNRCNHCM_7Mm7MLCLgKL9hK5fJ3zJQnKDnLU1L_WML_MeIMiIMgCMf7MY7MJUM4CLU_KqhJJnIGfHCzHb9IXnJfnKvfLSmLmILrILpILnILj7LYCL8WKdNJ7nHS9Ev1FG9G01H39IRnJYnKTNKyIK-7KwCKvIKmIKc_KFNJD9HbnEw1CMzDFnEH9FPzGpzI99JNzK7NKBWK2NJuKJhhJWKJ21Hf9F99CQzA8zBYzCj1Dz9FNzGnzIB1J2zI-zInfIefIW1IBzHezFi9D7nAu98rz9_1BPzChnE9nFYzGtfHrzHnfHXfHO1H7zGlzGGzDm9BX99r97qz9NWAIzBI1CfzEAzF79Fv1FrfFjzFEnEo9EU9DgzBB19z98Jn6Z98nN9eKAZWBHhCW1DI1DxzDvzDHnCmnCT9C69Acz9Z18Kn6sn5Fn82N8x99kNASKBLhBmzBs9BSnAvnANn9s99W98ez7kz6n95G93ln", "" },
		{ 13, 43, "82N8x99kNASKBLhBmzBs9BSnAvnANn9s99W98ez7kz6n95G93ln7NI7zf8tK9KN9zf9t99Rn98n8R97mz7M97596Vz5zz5193Yn2Bn6j_7G_7zN8RC8ph88z7V16Wf5uf5O15Hn5794Z13y13Rz20900054z5M96Nz6Uf6Jf5d14lf3mf3a13Oz3Nn37z2e12b12710000003f93j93sf3-K42N3bK2vN2If1t11Zz1Sn0000001P1!20002Gn2V92qz2vN30m2mW22N1ff!90001M91j91sc1xN1r_1Lh!_000!_000!p000", "" },
		{ 14, 0, "!_000!T0001g11gc1dc1ac1ef1gc1ef1Mh!60001Vh21f2S12Mz2Iz2HW2DN2BW27h1nf!30001kf1zU1uh2KN2xn3XK3g13Xn3E93AS2_C2yK2Ln!20001Yc2Lc2om2kh3En42n4XK4uf4on4Vn47z3zm3qm3HW1Tc0001X92Ln3H13rh3xn4X95E95t96Cz66z5on5N94wK4hm42W2Hh2Nz2d93Xf49f4lK5G15xz6ez7G97Xz7P16xf6W15w15PW4pW2zj3F43q14a15Gz6696z17if8N98e98kh8a_81W7XN6wf6Pf5i13ah4Iz5K164z6tz7qz8o19Rn9in9yz9sm9Um91W8UW7zK7Kf6gf4M15N96h97Zn8Fz9OzAGSAWCAn_AzCAiCANkA2S9UN8vh8O17jz4_16H17sz8iz9NzAVjAmJB2CBHCBLkBAkAxkAekAQkA9W9X199n5w97O98y19wKAdNB0JBIkBXCBeCBmkBZCBNkBBkAvUAjDAXUAPN7C98Y99UmAJCB2kBNUBlkBuCCEkCLkBykBlkBkUBWkBHUB7DAxk", "" },
		{ 14, 1, "7C98Y99UmAJCB2kBNUBlkBuCCEkCLkBykBlkBkUBWkBHUB7DAxk8Mz9O_9pSAX4BKuBekC3kCZkCwkCqCCSCC8CC6kC5kBuUBiUBUU9Y_9vCAN4BA4BRuBkkCDCComDVmDVmDEmCt_CgmCekCHIB_kBskAMCAbCB04BMuBauBrkCRuD9_E14E8uE7SDo_DT_DGSCtICLIBwuAyDBBJBLYBWYBjtB-ZCWZDDmE9uELkETJEZkEBDDrUDUkCzICRkBIJBPZBXYBktBpZC6ZCctDH4EEuEMZEXZEgkEdkEDUDrUDZkD1kBTJBbJBhtBmtBrtCBRCetD94E7ZENtEaZ__0__0EUkE0kDgkDVIBYDBdCBgtBiRBnRCBtCftD8ZDrZEGR!6__0BYCBbCBdJBftBjtC9ZCgtD9ZDlZ!7__0BaCBaUBYkBZJBbtBsZCHZCtZ!8__0BaUBXDBTUBTCBWkBpJ!A__0B-kBrUBikBbkBkJ!B__0CUkCPU!___0!I__0", "" },
		{ 14, 17, "!___0!b__04wD50D!E__04zD52D58D!D__04_D55D5AD5GD5LD!B__04_U50U5175675EC5R7!A__03Q84D74sU56U5EI5UU!A__03Ly4M74uD5Dk5Fu5YJ5Ut!9__03mY4KJ4qt5GR5Gt5ZZ5Xt5TR!8__04AD4QJ55R5Ko5IR5aZ5ZZ5VR!8__047U4ja5Mt5Oo5Mo5aR5YR5Uo5Po!7__04OU4_D5JR5OR5PR5YR5VR5QR5NR!7__04kU57J5Bu5YZ5YR5WR5SR5OR5Jo!7__0", "" },
		{ 14, 18, "4kU57J5Bu5YZ5YR5WR5SR5OR5Jo!7__04_756C58C5Uk5VJ5TR5PR5Lo5Go!7__04wU54C5GC5OU5RU5OY5MY5Io5Do!7__04qU4zU5875GU5LU5LU5KD5Ft5BR!7__04kU4tD4-U56D5CU5FU5D75AC56C!7__04eD4ka4sa4yD52757757753C53C!7__04a74fa4ka4rU4v74-U51751751U!7__04WU4aD4eD4k74pI4vU4zU4zU4xU!7__04UY4Xa4aY4gU4jC4pC4t74uU4rU!7__04St4Xr4br4gU4i74j74o74n7!8__04Qt4WR4br4hY4j74i74i74gD!8__04Qo4Xo4ao4fo4iY4hY4gC!9__04So4XR4ZR4do4hY4gC4eC!9__04Vo4XR4YR4bo4eJ4du!A__04Yr!24aR4aZ4Zu!A__04Zr4Yo4Wo4Xo4WJ!B__04Xr4Uo4Sr4RU4Q7!B__0", "" },
		{ 14, 19, "4Xr4Uo4Sr4RU4Q7!B__04Ux4QJ4OU4M74L7!B__04Px4Ma4L74JC4Ia!B__04Jx4Ja4JU4I74IU!B__04Ha4Ha4ID4HU4JU!B__04FD4Ga4HD4IU!C__04ED4FD4GU4Ja!C__04DD4FC4H74Kx!C__04Dt4Ft4IJ4Ma4Oa!B__04Ct4FJ4K74OU4RU!B__04Ct4HJ4Mt4RJ4UJ!B__04GR4NR4To4Xt4aR!B__04IR4So4Zo4fR4iR!B__04Lo4Uo4cR4jR4nR4oR!A__04Mo4Wo4hR4oo4sR4uR!A__04Oo4ZR4mR4so4xR4-R!A__04Rk4cJ4nR4ur4-r52R54o!9__0", "" },
		{ 14, 20, "4Rk4cJ4nR4ur4-r52R54o!9__04PC4aJ4nY4xY52r56o5Ao5Fo!8__04MC4Vk4hJ4uD54D5AU5FD5KD5LU!7__04IC4RC4bk4oU4_75AU5GD5MD5S75VU!6__04A74LI4UI4gC4tC5575Ex5Lx5TU5XI!6__03-749U4LC4XI4kC4zC5Ba5Jx5S75WC5bU!5__03nD3_D4BU4PU4dU4qU53D5GD5PU5W75dU!5__03cD3qD42U4IU4YU4lD4yD58a5La5VC5cC5i7!4__03RD3ia3xU4C74S74hx4sa52a5Da5PU5XC5d7!4__03Ga3ba3rD45C4M74da4pU4za58a5JC5QI5WC5a7!3__036D3QD3jU40C4Fk4Wx4na4wx53x5CC5HI5M75Ua!3__02-U3HU3aU3sD47C4MY4dD4nx4ux52U57C5D75MU!3__02uC3AC3TC3jJ3_k4EJ4Sk4dY4jY4pD4yU54U5B75KU!2__02o735C3OI3dC3tJ44D4HJ4U74Z74f74nD4wU52U5B7!2__02h72_C3JI3YI3lk3yU47U4Ik4Q74WU4eD4lD4vD51D!2__02b72vU3E73RU3eD3qD40U4C74KU4Q74Wa4eU4lD4ta50U__0__02S72nD34C3IC3WD3jD3wD4574E74KC4Q74XU4eU4lD4tU__0__0", "" },
		{ 14, 21, "2S72nD34C3IC3WD3jD3wD4574E74KC4Q74XU4eU4lD4tU__0__02JC2g72y73B73Q73d73q740C4974GU4M74S74ZD4gD4na__0__02J72hU2yU3B73PU3c73pC3zC45C4Ca4IU4O74UU4ba4ja__0__02KU2ha2yD3AU3PU3bU3n73wC41C49a4Fx4Ka4Rx4Xa4fa__0__02LU2hx2yx3BD3OD3bD3mD3vD40748U4Ex4Kx4QY4Xk4X7__0__02NC2gU2za3AU3NU3aU3la3ua40D47U4ED4KY4Pr4VJ4XU4YU__02Q72jU30U3DC3PI3bC3ma3vD41747C4BD4Hr4Go4KR4LD4NU4N72TU2mD32U3GI3RI3cU3oD3w741747C4Ak4Co49o48R49Y49749C2Zx2qU36D3JY3SY3dU3nr3pY3vY3_R40R41R40o3_R40740742C2hx2xD3Ar3Ko3UY3er3lo3oY3nY3qR3rR3sR3sR3sY3tY3u73w72ma2vr34o3Gr3Rr3Yr3cY3fo3go3hY3kY3lJ3lY3mY3oa3pU3qU2iU2mY2yR33R3Er3Kt3Ot3Ro3Wo3XJ3b73ek3gC3iJ3jU3kU3lx2fU2hD2oR2wr30Y36D3AD3Fa3KJ3PU3TU3XU3cU3da3fU3ga3hx2Ja2Ya2eD2gD2oD2uD2zx32x3Ba3GD3MD3SU3XD3ax3ba3dD3ex1yh2Ah2Nh2SC2W72gU2lD2sa2-737U3Fa3LD3Ra3Vx3Ya3ZU3bD1gf1p120c22h28I2Q72dI2iU2qD2zD38a3FU3Oa3TC3W73ZI3bC1Pf1Vf1dh1eh1i_22U2T72bD2iD2qx2_x3Aa3Ia3R73WU3ZC3cC", "" },
		{ 14, 22, "1Pf1Vf1dh1eh1i_22U2T72bD2iD2qx2_x3Aa3Ia3R73WU3ZC3cC0000001LE1RV1UX1fl22K2S72dD2la2xx36x3H73PD3Va3Zx3eD!40001UX1hN26S2OU2ga2tx34a3FC3Q73Xx3ex3hx!40001MV1Yy1qm2E72gU2ta3473GI3Ra3bx3iD3lD!40001MZ1cf1xW2P72iU2vU3673Ha3Ux3gx3l73o7!40001U11n124N2SU2jU2xC38U3Lx3Yx3kr3pr3ro!30001Ot1ef1xh2Bm00000030C3DU3RU3et3nx3s83uo!20001NV1b81q_29D2PD00000037Y3KY3XR3iR3qr3uo3wt!20001Uy1mf2772SU2ZC0000003IY3To3eo3nR3tR3xR3yt1QX1Po1PY1ih25f2Sm2hI!20003RR3bo3io3ro3wo3zo3_t1gh1fN1oU26U2XD0000002-U3CJ3Qt3at3jo3ro3xo3-r42r44k23N27D2IU2fD2ja0000003AJ3NJ3at3kr3to3-o42o45r46Z48k2QS2a72j72nC2q72zC39C3LC3Yk3kY3ua40r45r49Y4AJ4BJ4CU2N72hC2qC2uU31D3A73K73V73iJ3rJ3-747Y4BD4GD4IU4HD4GD2Q72k72yC35I3CC3M73UY3dr3nr3xt43t4BJ4Gu4MI4MI4LI4J72dU2rD31C3AI3JC3TJ3bo3ko3tR3-R46t4Du4Km!24QI4PU2la2wa3673H73RJ3Zr3ho3pR3wR40R48J4GD4ND4TU4VU4XU4VU", "" },
		{ 14, 23, "2la2wa3673H73RJ3Zr3ho3pR3wR40R48J4GD4ND4TU4VU4XU4VU2oa30a3DD3PY3XY3eY3ko3oo3uo3-o46t4EU4LD4SD4UD4YU4ZD2uD37a3Ma3Vr3cY3io3ko3no3so3yr43r4BD4IU4QD4T74bU4bD2_C3EU3Ta3Za3gY3jt3lJ3nR3sR3wR40a48D4ED4MU4S74YC__036C3LD3Ya3fD3jJ3mk3nk3oR3rR3vR3-R44D4AD4GD4ND4SU4VI3DC3T73ea3ja3nD3oU3pJ3qu3tt3wR3-R42J47D4DD4Ix4Oa4SU3LU3aU3mD3qD3rD3rI3rJ3tR3vR3zJ40k44U4974DC4Ha4Na4RU3S73f73sU3uU3uU3vC3uC3wU3yt3_R42t45Y4AY4FD4ID4Ox4RU3V73gU3yU3zU3zU3z73yC3-J3_t41R45R49R4Er4ID4Mr48E4B83WD3nD42D43D43D42D40D40Y41R45R49R4ER4Ir4MY4Qr4EX4Qo3Za3qa45a44D44746D44a43a44Y48r4Dr4HR4MR4So4Wo4ZR4do3Wa3qa45D4674B74CD47D47U48D4Bt4Ht4MR4Ut4aR4dR4gR4ko3BC3XU3_74BC4HC4HU4Ca4BD4CD4GC4L74SJ4ak4er4ir4mo4rR2aS39C3Y73w74CU4DU4BU4EU4GU4L74SU4Zk4fk4jr4oo4tR4yR1SX2MJ2ym3QC3ka3uD40C4974JU4RU4YC4dI4gk4mJ4rJ4-D53J1RA1TA1yr2jS3473U73f73n73vU43D4C74S74kk4p74t754J5AC1QA1TA1VA1XX1wr2WS2nW2-N3DK3cS3kD3wU4HU4g74wU56k5Bu", "0S242KA2T132LA3U122MA4V212NA" },
		{ 14, 24, "1QA1TA1VA1XX1wr2WS2nW2-N3DK3cS3kD3wU4HU4g74wU56k5Bu1SA1TA1VA1WA1YA1aA1cX1d81kt2Oj2-S3KU3nU4BU4Xm52I56I1UA1UA1VA1WA1YA1ZA1bA1cA1eA1fA1hA1u42uf3TW3xI4LI4ZS1VX1WA1WA1XA1YA1ZA1aA1cA1dA1eA1gA1iA1kX2Lj35W3XK3rW2nU28r1Y81ZA1aA1bA1cA1dA1eA1fA1gA1hA1jA1lA1o82Gj2hh3I73FC2yS2Uu21t1cy1dX1eA1fA1gA1hA1iA1jA1lA1nA1oA1rA3Q73R73SU3VC3Gm35W2u_2iW2US1i81jA1jA1kA1lA1mA1oA1pA3bU3sU43D41U4073zC3rI3f73Um2-N2M41lX1mA1nA1nA1oA1qA3YC3vC4H74V74g74e74YC4RS4Km3ym3T_31_29R1o81pA1qA1rA3cC43C4P74f74xC54U4-U4-U5674fm49I3pI3Xt3DN2kf2E41zR3g742C4MC4Y74qC4-C5575ED5JD5LU4_m4aS4Ft3-R3o43cN3SN3iC40C4JC4VC4f74mU4tD4_758k5FJ5IJ5It52R4oR4et4Mt4Ht3UD3kC4174B74JU4UD4dD4l74u752k57J5DR5HR53o51t53D50Y3HD3TD3i73qU3yU48U4LD4V74f74ok4xJ52R5AR5ER57Y5EY5MY2zI3BD3NU3XU3fU3oC3-C4DJ4Qo4cR4lR4vt53t5BJ5JJ5QJ5Xu2bm2pI33U3DC3KU3RU3eC3tY4Ao4NR4bR4mR4-t55J5DJ5Kt5Ru2BW2UI2kC2t72_739J3JJ3Xr3ro47R4PR4dR4rR51t58J5FJ5MJ", "00662NA60362QA91462TAD2562WAI3362YAL4262aAN5162bA06612OA66332RAO6262dA27412PA97432TAQ7262eA48212PAD8532WAS8262gA79212SAI9342aAU9262iABA212UALA242cAFB312YANB152dAOC242eAKD112cAQD242gAME112dASE242hAUF212iAUG122iA" },
		{ 14, 25, "2BW2UI2kC2t72_739J3JJ3Xr3ro47R4PR4dR4rR51t58J5FJ5MJ1dc1_N2Hk2SJ2Zk2lY32o3Io3co3vo4CR4VR4kR4yR55J5CJ5KR0001Uc1rf22f2Bf2Nj2mo34R3QR3lo42o4Mo4dR4ut53Y5Ar5IR0000001Uc1jc1vc26j2do2xo3ER3aR3wo4Do4Yr4qt51U5Ar5HR!20001N41bj1tZ2SR2po33R3MR3jR43J4OC4iC4y756k5Gt!30001OV1br28f2ir2zo3Do3YR3vt4DI4XI4oU4_k5Au!40001PV1fj2DJ2mu35r3Po3jr43D4MC4cU4rJ4_k!40001MV1Ut1wc2Wk2_J3HU3dD3wa4Da4Ut4hJ4wC!50001Vy1sW2SC2yU3FU3XU3qD46a4NJ4dU4qI!50001TV1qc2S_2wC3DC3WC3oa44r4JY4WJ4ku!50001VV1sW2PU2vC3CC3WI3qa45r4Kr4YU4kU!50001Zj1tW2OC2vU3Dk3YC3sD47k4LU4ZU4lU!50001bc1vN2RD2ya3IJ3cC3vC49C4NJ4aJ4kJ!50001dc1xW2YD2-J3Ju3eu3yJ4AC4OJ4aY4kr!50001d11xW2XD2zD3Ft3aJ3tr46k4LZ4Xt4eo!50001b11vW2SD2xa3ED3YU3oY41J4FJ4St4bu!50001ac1v_2Nk2tU39U3S73iJ3yJ48k4Kr4Vk", "VN135B2UO14572TP164_2SR154n2UU124tfTV114tf" },
		{ 14, 26, "!50001ac1v_2Nk2tU39U3S73iJ3yJ48k4Kr4Vk!50001V41pu2JY2nU34D3LU3ck3rJ42C4Dk4PJ!50001P81ih2AC2gU2zU3EU3Wk3lJ3zJ49J4KC!60001e11_f2TD2rD3673OC3fJ3tD46J4Hk!60001Zc1vc2IN2dY2-k3Gu3ZJ3oD41D4FJ!60001R11oc29h2XU2tU3B73U73nD42U4EC!60001L11h121K2OU2nD38U3TJ3nU43k4Eu!70001cf1yN2PD2pa39Y3TR3nt44t4Et!70001Z41t_2Nt2rU39D3Vt3oJ44t4FZ!70001Xo1sj2MJ2rk3AI3WC3qJ46k4Ik!70001Y11tj2LJ2qk3B73XJ3sY47J4LC!70001Xc1uW2KC2n73AU3Wr3tr49Z4Pu!70001Xj1sW2K72n739Y3Yr3ut4CZ4TC!70001WX1s42JY2nr3Bo3Zo3wt4FZ4XJ!70001ch1uj2Jo2po3Dr3cR3yR4Gk4cJ!60001Pf1gc1x42OR2vo3HR3eR3-k4K74hJ!60001Sf1l12842aR2yt3JY3gY3_J4K74fJ", "T0244mGV1164kGU4164dfV7144lGUA114fGVK164v2UM114goUP114ioVQ1655G" },
		{ 14, 27, "!60001Sf1l12842aR2yt3JY3gY3_J4K74fJ!60001ac1zc2M42io2yt3JJ3ir3-o4Gr4ZY!60001Rj1oc2Dj2Zo2ut3FD3ZU3p744k4LU!70001Xy1rh2Et2aJ2zJ3J73Zu3nu43U!70001MV1Zy1sf2Eu2fJ30k3Ju3aC3p7!90001Wj1tc2K42lk35C3NC3dk!A0001Vf1z12Qm2pU3973UU!A0001LK1mf2Dj2gY31D3MD!B0001cf24N2Ur2vY3HD!B0001cc23f2UD2sJ3EC!B0001f12312UY2ra3BJ!B0001cf2212Sa2pa39Z!B0001c12112RD2oa37Z!B0001b12012QD2ma35U!B0001af20f2Qk2ka33a!B0001Y11-12QU2ja31a!B0001Vc1vf2M72iD2_J", "" },
		{ 14, 28, "!B0001Vc1vf2M72iD2_J!B0001Wc1tK2IC2hJ2zJ!B0001T11qW2B72cU2wU!B0001Qr1o_29I2ZC2sU!B0001NX1hj2142Pu2k7!B0001LV1cN1xc2GW2cm!C0001Wr1lf2312PN!D0001Ur1j1251!E0001RZ1nc!F0001Qo!_000!s000", "" },
		{ 14, 29, "!_000!_000!_000!A0001W1!E0001f1241!D0001W11_c2TW!D0001Zf2212Sa!D0001Uc22h2ea!D0001Nh22f2kD", "" },
		{ 14, 30, "!D0001Nh22f2kD!D0001jU2JD2qx!C0001Zc27a2kx30x!B0001Oc21c2da2ux3Cx!B0001af2AN2kU2_C3OD!B0001aj2Bu2lk37U3YD!B0001Uf21c2YD2ya3JU!B0001M81lf2Ea2da30U!C0001X81z_2LU2jU!D0001Yc20f2IW!E0001bc1sc!F0001U1!_000!K000", "" },
		{ 14, 35, "!z0001N81Ph1b11bh1Ut1S8!90001VX1pm29_2V_2TW2MW2F_!80001XV1sS2Wm2vC3GC3XI3PW3K_!70001VE1o-2VW3Gm3hI43C4G74TC4NS!70001ZV2Bm36_3xm4TC4pk4_U52J50o!70001U828m37m44I4eJ56J5KJ5Qt5Sr!60001MV1oS2eW3WW4JC4pU5Ku5Ut5jR5kR!50001OE1ir2T_3I_3-74SU4yJ5Wt5lo5_R5_R1Kp0001M40001Sf1gf22W2Oz3Eh3p74F74ik5CZ5iR5_R6Et6Ct2O_2WW2Vh2a12kh2ym2_C3Ih3t74F74gU57J5bR5tR6AR6Dt6DJ3RI3NI3O33b73la3ta3zD45U4KU4gD52D5TJ5mY63Y69Y6Ca6DU3z33yI3vC44U4Ca4JD4QI4b34pI5AD5YU5u76BU6JU6BD6Ea6FU4N74P74RC4XU4eD4lC4v354C5NI5i765C6Pk6bk6dD6TD6Ia6HU4vJ4xJ51a55357D5HD5PD5X75oC69I6Uk6bu6jC6oC6ha6Xa6Pa", "" },
		{ 14, 36, "4vJ4xJ51a55357D5HD5PD5X75oC69I6Uk6bu6jC6oC6ha6Xa6Pa5Wt5dY5jr5h75fD5mD5sD5-76EJ6Sk6bk6iC6qC6vC6rC6kU6dD5uo5wR5_r62J61R67R6ER6Jo6Qo6Ut6Y76kD6sU6zU6w76pI6hC69o6Eo6Jr6Ko6Fo6Ko6No6Po6Uo6WR6Yt6eD6na6vU6xC6tC6kI6Oo6TR6ZU6YD6Rr6Qo6So6Uo6Wo6YY6aD6d76l36t36yI6xD6p76To6ZD6d36eI6aY6Vo6Uo6Wo6Yo6aD6d76g36o36z37036-D6sa6ZU6e36i36i36hU6cr6Yr6YR6aY6dD6gU6k76t374376372D6wD6h36l36o36n36m36hD6cY6dJ6fJ6iY6mU6w375I7DC7Ga79U__06p36sD6w36u36rD6mD6hU6ik6lJ6rD6_U7A37I37N37MD__0__06y36-37136-a6wa6sa6nD6nk6qD6za7Aa7J3!4__07C37B37737236zD6wa6ta6r36vD!7__07M37I37D3!D__07W37V3!___0!I__0", "" },
		{ 14, 41, "!___0!Y__0KhlK86Jhi!C__0N8dM-dMTTM5T!A__0PPBP9BOtBOkdOXdORB!9__0QyoQuBQeBQYBQvBQqBQpd!8__0RgZS0tSItSNdSDBSkBT5tSvr!7__0SDtSRBSdBS_RSoRT2tTFtT2BS_R!6__0SWRSkBS-BTIRTjRTORT8tSzBSgBSaR!2__0RtdS_tSpRSYoSToSpRT6RT6RTARSoRS0TRUTQiTQ2dQ1oQVoQyrReBSatSLoS4oS0oS8oSIoSDRSARRQTQFTPNTO3TNEBPrRQIRQpdROTS5dRuBRkBRmRRqoRiRRZRR4dPsdObBMxdLbdKBfPtrQ9oQadQzBRXdRWBRUBRVoROoRERQjdQ0dOxBN1BLLlJ89Hb1Pq7Q9iQSoQqoRCoRMRRLdRAdQ_RQOrPfdOydNrdLlBJJ1H2zFa1", "" },
		{ 14, 42, "Pq7Q9iQSoQqoRCoRMRRLdRAdQ_RQOrPfdOydNrdLlBJJ1H2zFa1PlCQ84QRRQpoRAoRKoRDBR1BQbRQ2RPLtOTCM-dKMBI6zFInDv1PgCQ3IQQRQooR9oRFdR1BQDdPLdODdNgTN86LPhIz6GLnDVnBk1PbCPvIQIkQgkQbBPzBO-TO3BMwBLlTL56K39IGnGxzES1Bq1ABfPCNPcWPpmPOiOfBNuTMsBLR6KDiJC6IP1HCnGJ1FQ1DDfBGf9f1NlfODfNfzMzzMFhKf1J1nHl9Gs9G49FEzEenE79Da9B_9Aa98snMDfLpfKrzJ-zIJzGhnFOnE39DFzCYzC9zBk9BVfBFzAA99X98AhK5fJJfHhfF_fEczD69CN9BX9AMz9uz9fz9W99L99Cn8on8Nn7g9IGfFyfDafCUfBI9Ae9A399F98V184z7tz7r97in7mn7Sn7C96bnEv1CczApz9fz8Yn84n7dn78z6h16F16696496896En67n5-n5AnCMzAH98Zz6pz5594en4Kz4Bz3k93n93Z93Yn3c93h93Tn3Kn2enA8z7_96Bz3y11v91P10000001Mz1b9!40001L41Uy8rz6Lz3d11Ph!C0007qz4P91ef!D0006Z92z1!E0005Fn2mz!E0003ln2Gz!E000", "" },
		{ 14, 43, "3ln2Gz!E0002Bn!_000!_000!_000!_000!E000", "" },
		{ 15, 0, "!_000!K0001Mh!F0001nf1RN!E0002Ln1rz1by1Zl1if1j11ff!90003HW2dW22m23N2Df2C127f1af!800042W3Om2n72nD2gC2eI2dI2D_1hW1UW1Yc1Y11Rc!30004pW46_3a73TU3MC3AI2_I2sU2W_2HI2LN2H11w11ic!20005i14y14ON4H74EU40m3qm3VC3FD32730U2xD2d72E_1gh0000006gf5z15Sf5Fh53N4xm4jm4Lm3y73kC3YC3TU3Ca2q72BC1Zm0007jz7996dz6Uz6Hz5xz5d15Ah4oh4U_4JD45U3kU3S72tC2E_1TN99n8f98Cz7hz7b17D16pz6Qf5xh5Wh56h4tS4NS3x73UC2pW28fAPNA5f9jf9Bf8uh8WW7-m7V_6z_6Qm62J5iu59S4RS3wJ3Tu2oNAxkArCAgCAJJ9qJ9Lk8qk8RC7u_7OW6oS6Su5s_58m4Su3wk3UI", "" },
		{ 15, 1, "AxkArCAgCAJJ9qJ9Lk8qk8RC7u_7OW6oS6Su5s_58m4Su3wk3UIBUUBMkBCkAmCAOJA2J9ek9Fk8sS8L_7hW7Dm6bW5sp53j4OS3xIBskBgJBQJAzuAbJAMJA3k9ok9Xk9DU8dU83J7MZ6Z45qp53_4XIBwuBoZBZJB9JAmJAZJAMkA5k9rk9XU97U8ct7_Z7Hj6Wj5mW5HCCRkC0tBmZBKkAykAnUAdCATkAAk9xU9ZD9Bt8hZ8547N16dz5_SD1kCeJCEJBfmB7kA-UAqkAkCAZkAKUA5J9hR9Kt8rZ8C47Vf6smDVID8CCjCCDCBWmB8CB1CAykAukAlJAYJAEt9ot9Rt8wm8Im7nS__0DVIDBCCkUC6IBfIBQCB8uB4JB3JA-uAiuALZ9_t9Zu8-m8VU!3__0CgkCFCBsCBVuBHkBGJBEJBAJApJAUJA8k9eu99k!5__0CKCBfIBGCBJkBKJBGJB4UAkDASkA7C9mC!6__0BtmBACBCkBIkBKJB9kAzUAhkAUkAAC!7__0BDIBBUBGUBKUBHUB5kAxkAmJAXJ!8__0BAUBFUBJUBGUBEUB7kB1kAsJ!A__0BIUBGkBHkBIUBCUB5Z!C__0BMkBPDBOJBGZ!E__0BVJBPZ!G__0", "" },
		{ 15, 21, "!___0!b__04N7!F__049C4AI!E__042C43I43U!D__03w73x73z73-a!C__03qU3rD3ta3uD!C__03lx3mx3nx3pU3rU!B__03hx3ix3ka3m73oU!B__03ex3fa3gD3jU3lU3pU!A__03bD3cU3ea3gx3iD3mD!A__03bC3b73dx3fx3hU3mD3rx!9__03cC3dU3e73gC3i73na3sx!9__0", "" },
		{ 15, 22, "3cC3dU3e73gC3i73na3sx!9__03eD3f73hU3j73kU3pU3ta!9__03hx3jU3k73k73mD3qa3ux!9__03lD3mU3ma3mD3oC3s73v7!9__03o73pD3ox3oa3qC3t73y7!9__03ro3sr3rx3qx3sD3wD3-D!9__03uo3uY3tD3tU3va3zY40Y!9__03wt3wt3wY3xJ3zY40t42R!9__03yt3zt3-o40o41o44R!A__03_t41t43o45o47o49r!A__044k46D48o49R4Bt4EY!A__048k4Aa4Br4Dr4GY!B__04CU4DD4Fa4Ix4Lx!B__04GD4HD4HU4KD!C__04J74Ja4KD4NU!C__04PU4Na4OD!D__04VU4RD!E__0", "" },
		{ 15, 23, "4VU4RD!E__04ZD!F__04bD!W__04VI4WC!E__04SU4Tk4Uk4W74YU4YU4Z74d74i74uU5G75nW!4__04RU4TU4U74Wa4aD4b74b74f74l74y75MI5__6zS7ut!2__04RU4TU4Vx4Zx4cr4dU4eI4jI4oD5375XC68J72J7-Y8mZ9VZ__04B84UJ4Za4ex4eY4fI4jI4oC4wx5DD5kk6Lt7Dr7_o8aR9MZA2R4Qo4aJ4fJ4hY4h74lC4pU4xa53D5Uk64J6ct7Kr7tr8UR96Z9st4do4ho4kr4lR4o74sC4vU50a59Y5UJ61t6et7Ft7rJ8Qt96r9uJ4ko4oo4rR4tR4wC4zC4_755r5Cr5WD5yJ6SJ79o7pt8SR98o9qk4rR4vR4zJ4_U51753755k59J5GD5WU5vU6NJ73Y7kD8SY9Br9lk4yR50t54k56k5875975AU5EY5HD5Sx5kD6Gk6-J7jJ8Mt93r9jC53J58C5BZ5Dk5FY5FC5FC5I75Kk5Qx5nt6Jt6sJ7Tt84C8jI9Lk5AC5GC5Jt5NY5Pt5Mk5P75Nk5Lt5Mt5pt6Nt6xt7P47vu8LC8tU5Bu5GI5Mu5UJ5Wk5T75PU5MY5LY5LJ5jt60u6FW6n47H47mj89h", "" },
		{ 15, 24, "5Bu5GI5Mu5UJ5Wk5T75PU5MY5LY5LJ5jt60u6FW6n47H47mj89h56I5BI5Ik5GD5BU53k4sU4oa4n74pu4xx57x5Q45z46Uu6uu7Dm4ZS4ck4X74Q74KU4Gm45N43N42W4B_4Ju4Nk4du55j5Yj5x46Bj3rW3sm3g_3Tf3F93092jh2Xh2XK2nK3JN3d43tj4CN4Yj4t_56j2hh2j12Gj1xo1yX1zX1-A1_A21A22A23A25X27430h3S13uh4HK1rA1sA1uA1vA1wA1xA1zA1-A1_A21A22A24A26A28A2A82L439f1pA1rA1sA1uA1vA1xA1yA1-A1_A21A22A24A25A27A29A2AA2DA1qA1rA1sA1uA1wA1xA1zA1_A21A22A23A25A26A27A28A2AA2CA1rA1sA1tA1vA1xX1zo2Hj2eK2hK2Ol25R26V28A28A29A2AA2CA1zR1zR2Qj2uh39f3S13kK40N45N3zK3gc3F92iK2A82BA2CA2DA3SN3TW3lN40_4BZ4Ru4gm4vu4zZ4uZ4iZ4V44Dj3s43RW2Zj2Fo4Ht4Lk4cU4kU4yZ5JZ5cI5fu5fS5ku5Tu5BZ4zZ4hu4SS46N3sh50Y56k5CC5LU5SJ5gD5qk5rt5sC5tZ5oZ5iZ5YZ5KZ5Bm4_m4mZ5MY5Sk5Zk5cJ5eJ5nt5oZ5oY5ot5oJ5mt5lR5pR5jR5vZ5-45hj5Xu5bu5gC5iC5ju5kZ5ku5ko5lR5mt5lo5lR5pu5_R6ER6SZ6j45Ru5VI5ZC5cu5eu5eu5gu5ho5hR5jR5ko5ko5lJ5uR6DZ6v47Y45MJ5Rt5Wt5bZ5du5eu5eu5et5et5gt5ht5jt5kt5vZ6gZ7QZ8B4", "D6162tAG6162vA97462rAE7262uAH7462wA38662nAL8462zA09362kAP93630ASA3632AVB1634ADC142sAGC142vA9D432qAED232uAHD432xA3E632nALE432-A0F332jAPF3331A9G112pAKG112zASG3333A3H312lANH2130AVH1335AQI2132ATJ2134A" },
		{ 15, 25, "5MJ5Rt5Wt5bZ5du5eu5eu5et5et5gt5ht5jt5kt5vZ6gZ7QZ8B45KR5Pt5Ut5ZZ5cu5eI5eI5et5fJ5hU5ik5ik5jR62o6qR7cR8KZ5IR5Ok5Su5Xu5bu5dC5ek5ft5gt5iC5hC5hJ5iZ6646tZ7fZ8Ru5HR5Nt5RJ5WZ5cu5eJ5gJ5ft5gt5gm5gm5eu5du5dK6jK7bj8MS5Gt5Mt5RJ5WZ5cJ5fJ5hJ5gk5fu5du5bC5ZI5Xu5Wj68z7D1__05Au5IZ5NJ5UY5YJ5au5dt5cZ5am5Xu5VI5Tm5Ru5RC!2__04_k58C5Gu5Nk5UJ5Wk5YZ5XZ5Um5RZ5P45Nm!4__04wC53U5CJ5Jk5QZ5Su5UI5Sm!8__04qI51k5At5Iu5OZ5Pt5QS!9__04ku4xZ58Z5Gu5Mt5Nt5Nu!9__04kU4wJ56t5Fk5LJ5KJ5Iu!9__04lU4wJ55t5DZ5HJ5EJ5AZ!9__04kJ4wJ54t55Z59t56R52Z!9__04kr4tr50t52t52Z4_Z4w4!9__04eo4mr4vt4wZ4xZ4uZ4vu!9__04bu4hZ4ou4pS4qZ4qZ4rZ!9__04Vk4au4hZ4ku4lI4nu4oZ!9__0", "0M225L20O115E2" },
		{ 15, 26, "4Vk4au4hZ4ku4lI4nu4oZ!9__04PJ4VJ4Zu4dI4gu4jZ4lZ4nZ!8__04KC4RZ4WR4aZ4dI4f_4h_4j4!8__04Hk4OZ4TY4XD4cC4dI4e_4g4!8__04FJ4Mt4Su4WZ4bZ4dI4eu4et!8__04EC4Ot4TS4Yt4ct4dJ4cR4ct4ZC!7__04Eu4OZ4VJ4Zt4cJ4cJ4bt4Yu4Vu!7__04Et4Pu4XC4bZ4dD4dY4bu4Yt4Vo!7__04FZ4RI4Zu4et4Qt4KR4dk4au4Wu!7__04Ik4SC4cu4gZ4eu4UZ4fm4c44Z4!7__04LC4VC4eu4it4lu4ju4jm4gZ4cZ!7__04Pu4ZZ4iJ4mJ4pt4pu4nu4kZ4gt!7__04TC4dt4mU4pk4sJ4sR4ru4oZ4kZ!7__04XJ4jJ4pk4sk4vJ4wt4vJ4rt4oZ!7__04cJ4oJ4ta4wr4-o4-J4zY4vo4rt!7__04hJ4uJ4-o52o57Y55C50t4yR4tR4rZ!6__04fJ4ut4-t53k5Bt5AC5544_Z4xZ4uu4sR!5__0", "0K164_f0Q135B21R135GG0T135GG" },
		{ 15, 27, "4fJ4ut4-t53k5Bt5AC5544_Z4xZ4uu4sR!5__04ZY4pJ4-J56k5DJ5Fu5A455u4_u4yt4wt!5__04LU4bU4ru56t5DI5Gu5GZ5BS55I51t4-J!5__043U4MU4du4zt5Cu5HZ5JZ5FZ5Au56t53R50t!4__03p747k4Tt4oR56J5HJ5Ku5FC5CC5AJ57R54u!4__03dk3_k4Ku4ft4zJ5Ek5Ht5Ek5Ek5Dk5At58Z!4__03UU3qD4Bu4Wu4su55u5FZ5Fu5Fu5Du57t57o!4__03MD3ka44D4Pt4lt4zm57J58Z58u54t51R50o50o!3__03HD3eD3-D4KD4et4tu4zJ4-J4_u4-J4xt4vo4vR!3__03EC3ZD3ut4Ct4ZJ4lJ4sZ4t44uZ4tR4qR4qJ4qR!3__03BJ3Vk3pJ46U4QJ4dZ4lt4mZ4nZ4lR4lt4kk4gZ!3__039Z3TZ3nI42k4KJ4Xt4eZ!24hZ4gZ4dZ4YZ!3__037Z3Ru3jI40I4It4St4Zt4fZ4fZ4eZ4dZ4aZ4V4!3__035U3PY3iJ3_U4HJ4St4aR4ft4fZ4eZ4cZ4ZZ4U4!3__033a3Mt3gU3_U4GJ4R74cJ4gR4gt4fZ4dZ4bZ4W4!3__031a3JY3dU3xD4FJ4QC4d74gI4gI4hZ4gR4dR4Y44TZ!2__02_J3Hr3aU3wa4Et4QJ4fC4gI4iC4mZ4mJ4kx4gt4bt!2__0", "00315Hf11225Hf32135R223115KG43145Nh55135PG66155Hf79125Ff" },
		{ 15, 28, "2_J3Hr3aU3wa4Et4QJ4fC4gI4iC4mZ4mJ4kx4gt4bt!2__02zJ3GY3ZD3va4EJ4SU4gC4iC4ok4rI4qC4qt4mZ4ju4ek__0__02wU3CD3Vk3sC4Fa4UD4ik4m74xk4_I4_r50J4_u4xu4vJ4pZ__02sU38D3Rk3pC4Ba4Tx4ja4xU56k58D5AD5BJ59Z59u58u55Z__02k731a3L73i74474Oa4ka51U5FJ5Ir5KY5OJ5Ok5OJ5Ot5Pm5NZ2cm2u73E73b73y74I74lD55k5NU5St5Yk5dZ5fu5hk5lu5l45fZ2PN2iJ30U3SU3pU4CJ4dY54Y5Pk5eJ5mJ5sk5uk5zZ64C62J5-Z2512Ru2mu35U3XD3yJ4MJ4qa5K75aJ5pZ61k65k6Du6FI6Ek68J1nc2AN2Vk2qk3AU3gU47Y4bJ57Y5aY5vt6AJ6Lk6QC6QC6Qk6MY1Qo1mh2BJ2eJ2zD3RJ3ut4Rr4vr5Tx5zr6GY6UD6Yk6Xk6Xk6TU0001Q81nJ2HJ2nJ3BU3fY4DY4jx5Ix5ux6IJ6QZ6XJ6Yk6Xk6XC0000001VK27N2gk2-x3Qx3_x4Yx4zx5XD61C6AI6Jt6RJ6QU6Va!20001t12VW2qD38a3gx4Hx4jD5475b75xC63r6DJ6KD6Px!20001Xf2Af2am2tD3La3sD4PC4qU5Da5a75sk61C6G76RY!30001qf2GN2cD32a3Tx3_74Va4xx5LU5gC5w76H76Ya!30001Tf1xf2Mk2px3Ex3fx46x4ea5575Va5x76I76bu!40001SN1wN2TD2-a3Sx3sx4Ox4ux5Ma5r76J76dY", "" },
		{ 15, 29, "!40001SN1wN2TD2-a3Sx3sx4Ox4ux5Ma5r76J76dY!40001MX1Yr1z72ZU3ED3jD4Dx4jx5Fx5kY6DY6ft!50001Ty1tK2Y73AY3cU46x4gx5Aa5iD6AY6ZR!50001Nr1u_2YS36a3WD42a4cD58U5eU68Y6Ut!60001sm2Vx34x3U73zC4W74_J5VJ5yY6JJ!60001uh2VD31x3Ra3s74Nk4uD5MJ5lJ66J!60001uJ2VY2-x3Nx3oJ4JJ4oJ5Fk5ck5vC!60001v12V42z83Kr3mu4FJ4lt5Ck5au5qu!50001Q120c2dW30r3Ot3qR4GY4lr5Br5aY5qJ!30001Ph1Zc1mc2HN2i735r3Uu3vY4Pa4vr5KY5fx5xY0000001Qf1dm1mD1x726_2Ra2tx3Fk3dJ44k4ZU54Y5QD5mx64a1W11jf1th25U2FD2OD2aD2x73KD3ZC3wa4LD4px5Jx5g75z76AU2412Cf2Lm2YD2iD2uD37D3Ua3fx3ra4Da4ex59x5da5tC64C6JU2TW2XD2lD2zD3Ca3Ra3gx3sx42a4HD4gx50x5Ux5ox63U6H76TI2Sa2ra36x3Pa3ea3tx46x4Ja4WU4sU53a5Ja5ga5_x6Fx6Ra6dU2ea3Cx3Ux3nx42a4Ka4aa4oa54a5Ex5Px5bx5wx6AU6Mx6Yx6ix2kD3Cx3cx3wU4M74gU4yU5Ba5MD5Yx5ix5ux66x6E76Pa6Yx6fx", "QA155JT" },
		{ 15, 30, "2kD3Cx3cx3wU4M74gU4yU5Ba5MD5Yx5ix5ux66x6E76Pa6Yx6fx2qx3Gx3ja46D4aD4wU5DU5VD5hD5sa5_76576Cx6Ja6Ox6Vx6ax30x3Tx3va4Ka4nD57U5SU5nD5yx68x6Ca6EC6KU6MD6La6Ra6Sx3Cx3fx43a4Yx50D5MU5lU62D6ED6Hx6Ga6LC6OC6QU6MD6MD6La3OD3qa4E74i75675NU5mD62D6Ba6DU6NI6T76SU6PU6ND6JD6Ja3YD3xD4MU4jD51a5KD5eD5vU68U6GI6OC6PC6N76MD6Ja6GD6J73JU3ca3-a4Ea4Wa4na5Aa5ZU5o761C6AI6CC6CU6DU6B76C76HU30U3GU3XD3mD3_a4Fa4ca50a5TU5hD5uU60763U65U6676976GC2jU2uC3673LD3cD3vC4BU4f756D5Ra5ga5sD5yD5_U62U67D6Ea2IW2Um2h72-73CD3bU3wU4KU4oa55a5Ra5ha5rD5xU60U64J6AJ1sc1_c2Tm2fC2t73B73dD42D4Ua4va5Da5W75jI5su5yJ62r68r1U11Sc1uf2UI2iC2zI3Na3lD4AD4da53a5M75ak5pZ5wR62o68o0000001Mf24h2W72nC38a3Wa3wa4LD4rU5FY5WY5mR5xo63R6AR!20001iK2DU2a72ua3Ka3ja49U4h759J5TY5ko5zo66R6DR!20001Tr1wD2KD2ja38a3Za3_Y4UY4_J5Ot5ho5xo69R6JR!20001Lo1nh2ID2ia35a3VY3wY4Pr4uR5HR5dR5uR68R6Ko!30001R126f2hU35a3UY3rJ4KY4mR59R5XR5oR62R6GR", "" },
		{ 15, 31, "!30001R126f2hU35a3UY3rJ4KY4mR59R5XR5oR62R6GR!30001Lj1tf2Wh3373RC3qJ4Ho4jr55r5UR5kR5_o6Bo!30001U81uN2S73173QC3pU4Eo4eR53r5RR5iR5xo68o!30001U81rf2PI2-73RD3oU4EJ4dt50t5Qo5ho5yR68R!30001NZ1pc2Qh2_U3QD3qU4Gk4iJ58J5Yr5qo62R6Fo!40001r_2QW2z73Pa3rD4MU4sa5Ga5gJ5zJ69o6Oo!30001Mf1uh2RU2_D3Pa3sD4PU4_a5PJ5oJ65R6Fo6So!30001P11x12Th2_U3PD3vC4XI55k5TY5uY69o6Jo6Vr!30001P11xf2VW33I3SC3_m4bI55I5MD5nY60r6DJ6NC!30001Ph1-m2ZI3673ZU42I4YI51I5MC5cY5oY5_Y6BI!30001Wh28h2lS3BU3cD3vU4DC4iC4-C5IU5WY5nJ5yI!20001Pf1ph2Ok2pa3FD3dD3vD47U4M74b74r755D5Ia5aD!20001X11tW2CD2XD2pD37a3Ra3iD3yD4BD4P74c74rD58a!20001Rt1n11lN1yD2FD2XD2qa3Aa3UD3j73v746C4L74mD!20001RE1gt1kN1bN1gk1-S2DD2aD2uD3BC3R73c73rU4HD!30001LV1NE0000001ZK1ph1xU2ID2Y72sU3HI3U73zD!80001QK1Wf1gU1zC2H72n73FU3eD", "" },
		{ 15, 32, "!80001QK1Wf1gU1zC2H72n73FU3eD!A0001Mo1fh2372Z731U3SD!B0001Y81rS2ND2vU3KD!A0001P81g41uf2D_2ak2uU!E0001kh2Fm!F0001Mf!_000!_000!w000", "" },
		{ 15, 34, "!_000!_000!_000!h0001Vf1_K!C0001Uf1-N2fB3S6!A0001Nh1wh2Ti3Ki43i4ti!80001Lf1tN2Ti39i41B4ji5ai6Ki", "" },
		{ 15, 35, "!80001Lf1tN2Ti39i41B4ji5ai6Ki!60001Lf1tf2O632i3ii4bi5NB6DB6_i7fd!30001Rf1Xf1lK2I62zB3bi4Ei5166266qB7dB8N-8iS1S81Xd2Fl2S62ei2qB2xB3UB4Bd4ud5cB6c67UB88-8LJ8Cm85m2F_2BK2s93bz4Gz4T64bB4xi5VB5xB6ui7TJ7dJ7dC7cC7bI7bI3K_3CW3jn4Vf4zS5OD5a75pU6ID6iU6oa6xD72777I77I7BC7CC4NS4GS4Zj4pJ54J5NU5bU5yU6JU6a76e76jD6la6mD6r76y771750o4vr4to55o5IY5da5mD65U6Pa6V76YC6dD6ia6ja6pD6vU6-75Sr5Or5Nr5Xr5la5ra5-D6FD6La6PU6TC6XU6ca6ha6ma6sU6xU5kR5hY5gr5sJ5vU61U68U6EU6ID6NU6SD6WD6aD6fD6lU6qU6vD5_R5-R61Y5_U5_U66U6AU6EC6JU6OU6SU6WD6bD6hU6nC6rC6wD6Ct69t67a67a66D68D6BU6F76KC6O76S76XI6dI6kI6oI6tI6yU6DJ6AY69a69D68D6AD6CU6HC6LI6P76UU6aI6gI6lC6pI6v76-U6DU6CD6BU6BU6AU6CU6EC6II6M76RU6XU6cC6hD6lD6rD6wU6_U6FU6EU6DU6C76D76FU6HC6KC6OJ6TJ6ZJ6eJ6ia6lU6rD6wU7076HU6GU6EU6E76FU6HU6K76NU6QJ6VR6aR6eR6iY6kJ6qJ__0__06Pa6JD6ID6HU6I76K76M76QC6Sr6Wo6bo6eR6ir!3__0", "" },
		{ 15, 36, "6Pa6JD6ID6HU6I76K76M76QC6Sr6Wo6bo6eR6ir!3__06dD6VU6N76LI6M76O76P76Sr6Vr6Xo!6__06hC6YU6RC6QI6QC6RC6SJ!9__06kI6cC6WC6UC!C__06p76gC6aI!D__06sa6lU!E__06wD!___0!___0!v__0", "" },
		{ 15, 41, "!___0!5__0HszHmiIGlIPlIjlJ2lJRTJbzJR9JIz!4__0JhiJdBJjyK5TKcBKyTLQdLmTM9dMCiM4BLvTLRTL8BKehKAz__0M5TM1dMHTMidM-dNPdNkdO3dOIdOcyOYBOHdNyTNedNKBMs1LtnORBOTdOcTOtTPIBPfBQ3dQNTQhdQsTQzdQjdQadQ8dPrdPX6OZhQpdQaTQkyR1dRPBRhBRqdS9TSIBSHBSJdRSdRJRQ_BQkBQvBQnTSvrShTSsdT3BT2BT5BTAdTHdTEBS_BSKBRodRHdR5dRPdRrdS0dS_RT4oT7oSjdS1BS1BRhTRkdQiTPwBO-BOWBOLTOlyPFyPeyQQySaRSYRSCjRclQyiQZdQ4BOudNhTMhBLiBLFTLYyLwyMOTM-yNjyQ2dPjiOp9ORnNs9M_fMBfLCfK11J8zIIfIQlIllJ4KJbfKEKKrKNEBMO1LP9Ky9JqzIqfIK1HCfGHfFX9EwzF1zFizGC1Go9HMfH_fKBfJ91I9zG-zFlzF1zEazDz9DU9CtfCS1CcfDC1Dd1E3zEYzFKzHb1GV1FHzDp9Cc9CSnCKnBi9B21ARfAAfABfAzfBM1BpzC89Cq9Fa1ES1CszBJzA19AA99x99O18cf8617vz8B18jz9K99Z99v9AWn", "" },
		{ 15, 42, "Fa1ES1CszBJzA19AA99x99O18cf8617vz8B18jz9K99Z99v9AWnDv1CE1Akz8fz7Iz7Iz76z6bf5_15s95tz6A96Jn77f8698S98s9Bk1A1182z5oz4Rz4N94193ez3I13Tz3yz4Gn4G94rf5rf6uz7PzABf8Zz61n3Y91iK0000001K11ff1l12Fz2sz34n36z3t14z15xz9f182z5vz381!70001l91uz1x12wz4298sn7Qh5wK3Bf!A0001V12qn8Ah7ES5qK3Oz!B0002S97g96gn5592ln!B0001q96bn5892u9!D0005An369!E0002en1R4!E0001Uy!_000!a000", "" },
		{ 15, 59, "!_000!_000!_000!_000!W000", "JR123LfKS223GNMT133GjLU113FjNU123KKOV113Fj" },
		{ 15, 60, "!_000!_000!_000!_000!W000", "O0313GjP1413IjR2413GjT3313JhV4113FjUB114LnVB114d9UC116gnVC116B9UD114R9VD114s9" },
		{ 16, 0, "!_000!_000!_000!S0001TN!F00028f1Lj!E0002oN1yh1ON1Mj1KZ!B0003UI2qN2F_2Af1vf!B000", "" },
		{ 16, 1, "3UI2qN2F_2Af1vf!B0003xI3Vm33I31m2df1z11MK!90004XI48m3g73aU3NS2qh2Jh20h1u1!70005HC4oI4PC42D3qU3aU3E_2ym2ff1wh1Ky!50005_S5ZS5BC4oI4P74BD3-73iU3RI2eW1wm1OY!40006sm6OS62C5dC5FC4y74h74O744I3N_2hm23I1YJ1O81RX1T81LX7nS7Hm6uS6UC69m5kI5TC5474lm42m3Lm2q_2IW1wI1yU1tm1ih8VU8AS7gC7K76ym6dm6G75tD5QK4Wh3sS3b738_2km2iC2gI2E_99k8uk8b78E77tC7TC72U6dD68U5K94Q140I3oI3aC3V73N730C9mC9UC9Ck8qk8SI81C7f775U6fD67S5G14hS4QI49U3wD3mU3U7AAC9_C9lk9RU92C8hC8C77iC7EU6fU66C5XS52S4lD4Sa4BU3v7AXJAMkA9k9uU9bk9FD8na8PU7q77FC6l76HU5r75ND50a4kD4NCAsJAhJAVkADk9zm9gk9Rk8zC8WC7zC7T76vU6V76375mU5OD4wCB5ZAwuAgkAXUAWf9wK9fU9FC8rC8T77u77Zk78C6qD6TU6375cCBGZB6uA-JBDJBFhAQn9tm9Vk94C8j78I77wk7ik7PY7DY6sk6FkBPZBPJBhJBvJBzKB61ABf9lk9KC8yU8fD8Kt89t7zR7mo7SY6wJ__0BwJCAYCQkCW_BW_AamA9D9iC9OU92Y8wR8mR8bZ8KR7-r7YY", "" },
		{ 16, 2, "__0BwJCAYCQkCW_BW_AamA9D9iC9OU92Y8wR8mR8bZ8KR7-r7YY__0__0ChCD3ICz_BzWAyWAVUA8k9pk9ZJ9St9Pt99Z8wt8bt84Y!3__0DWNCXzBgKA_mAhUAKkA2k9tu9qu9kJ9Ut97t8gJ!4__0DHhCTWBm_BDSAtkAZkAMkABJA0C9wC9fJ9CJ!6__0CWmBumBbmBFmAruAdJATIALIA8C9cC!9__0C1SBeSBAkAsCAlCAdCA5k!9__0CbkC1DBPDB3kA-CAtkAUk!A__0C6UBVDBDkB8kB2kAjD!B__0BdUBLUBFDB9DAsU!B__0BtDBRDBCDB4DAqk!C__0BckBLUB3UArD!D__0BakBJUAvD!E__0BWkB7u!F__0BHu!o__0", "" },
		{ 16, 23, "!___0!___0!7__0A2R!F__09stAMU!E__09uJAMYARU!D__09qkAGJASxAfx!C__09lkACZAXoAkYAyu!B__09jCABuAatAnuB0ZB2Z!A__09Lk9vCAIZAdtAvZB6Z!A__08tU9Ku9dZ9rRA7ZAMuAXZ!9__089h8cK8tj99N9Kj9ZK9oK!9__0", "" },
		{ 16, 24, "89h8cK8tj99N9Kj9ZK9oK!9__07Dm7aN7p17z98B98Pn8Zn8qh!8__06Bj6R16f16qf71h7Ih7Vh7gf!8__056j5NW5ku5vZ6Bt6Nu6Zm6k4!8__04HK4Z44nt55Z5HR5SR5fZ5qZ!8__039f3Yn3xN4EZ4TR4hZ4sZ50u!8__02DA2F82X43AN3WN3mN43j4F4!8__02CA2EA2FA2HA2JX2Lo2fZ36j!8__02CA2DA2EA2GA2IA2KA2MA2OA!8__02DA2EA2FA2GA2IA2JA2LA2MA!8__02Fo2GV2HA2IA2JA2KA2LA2MA!8__03sh3jZ36j2KZ2L82MA2NA!9__04mZ4W44H43vf3hh3bj3GR!9__05hj5T459Z4wZ4hR4St!A__06j46S46BW5t45ZZ5IR!A__07Y47V479j6r46W4!B__08B48AZ86u7oZ!C__0", "0B2635A2C3637A5D463AA9E463DADF333GA0H2436A2I3338ADI243GA5J433BA9K433EA3L2139A7M213CADM123GABN213FA" },
		{ 16, 25, "8B48AZ86u7oZ!C__08KZ8bZ8xZ!D__08Ru8tu!E__08MS!___0!___0!___0!i__0", "" },
		{ 16, 28, "!___0!3__05NZ!F__05fZ!F__05-Z5vZ!E__068J64R61u!D__06MY6Gr6Cu69Z!C__06TU6OD6LI6Iu!C__06XC6Uk6RJ6OY6Mx!B__06Va6Ux6Rr6Sx6R8!B__06Px6Ua6WC6ak6Yx6Qx!A__06RY6aC6eI6ht6bo6Ur!A__06Ya6hY6mJ6lr6fr6XU!A__06bu6kx6ot6ox6jt6aJ6TJ!9__06dY6mx6st6pR6lR6eZ6Xo!9__0", "3L146sT2M146sT" },
		{ 16, 29, "6dY6mx6st6pR6lR6eZ6Xo!9__06ft6pr6vt6sR6pZ6it6bk!9__06ZR6nZ6sR6sR6su6mu6fC!9__06Ut6it6sR6yr6vk6pk6kk!9__06JJ6ct6pJ6vr6yx6vk6qZ!9__066J6RJ6hJ6rY6vx6yx6wJ!9__05vC6Gk6YI6ku6tx6wx6yx!9__05qu66Z6Qk6du6nJ6wx6ya!9__05qJ65Y6Jk6WS6ix6sa6x7!9__05xY6Ca6JD6UC6hU6tD6xC!9__064a6Ea6LU6WU6gU6tU6z7!9__06AU6Ja6Q76Z76jU6vJ!A__06JU6Oa6V76ea6mY6yk!A__06TI6X76eD6lx6sx70a!A__06dU6hU6ma6qx6xx!B__06ix6kx6oY6tJ6za!B__06fx6hx6ka6oJ6uD!B__0", "" },
		{ 16, 30, "6fx6hx6ka6oJ6uD!B__06ax6ca6iU6lC!C__06Sx6Sx6bD!D__06La6Na6V7!D__06Ja6Nx!E__06J7!F__06HU6OC!E__06GC6S7!E__06Ea6Oa6XC!D__06AJ6Ha6QI!D__068r6Dr6K7!D__068o6Eo6LY6Ta!C__06AR6HR6Qo6XR!C__06DR6OR6WR6iR!C__06JR6WR6gR6sR!C__06Ko6WR6jR6wo72o!B__06GR6TR6gR6so70r!B__0", "" },
		{ 16, 31, "6GR6TR6gR6so70r!B__06Bo6Oo6co6qo71r!B__068o6Jo6Xo6no6_o!B__068R6KR6YJ6nJ6_r!B__06Fo6Uo6iC6wC74a7G7!A__06Oo6co6oU6yD76D7IC7VU!9__06So6eY6lD6uD74a7LD7XD7kC!8__06Vr6bD6ia6rD71U7JD7a77oI7-7!5__089D81U6NC6S76dD6ka6wU7977T77nU7-7867__0__08Ea8ED8CU8577wI6BI6I76S76fD6pU73U7J77eU7v78478C78GC8FD8EU88C7yI7lI5yI68C6KU6VD6j76xI7CI7T77q77-U89D8FU8ED8977_D7nD7ZD5aD5tU66D6QD6dU6r774C7LU7g77vU81U88D86D7_D7oD7bD7OD58a5TD5mJ69r6TJ6iC6xk7AC7U77jD7qD7wD7vU7nD7cU7P77CU4mD59D5Vu5tu6FJ6Tk6ik6yk7FC7Ta7bD7gU7gU7aD7ND7C772D4HD4lD5Bk5Y75y76FC6TC6kk6-k7CD7LD7R77SC7Na7Da72C6v73zD4OD4sU5F75e75_C6FC6WC6n771U7BU7FU7GI7Ca71D6rC6i73eD48D4YC4yI5LC5jC60C6IC6X76pU72U73U73771D6oD6cU6SD", "" },
		{ 16, 32, "3eD48D4YC4yI5LC5jC60C6IC6X76pU72U73U73771D6oD6cU6SD3SD3ta4J74iI5575VC5qD6776MU6aU6q76t76qD6jD6VD6HD65a3KD3hD4774T74r75FU5gU5xD6CU6PD6bD6cD6Ya6OD68D5xD5ja2uU3Ik3o64Rp4w-5ID5XU5n75t-5qD5tD5yk6375sD5dk5F-51a2Fm2bC3463ji4Hi4id4xk57S4y-4zD58D5FU5L-52i4fi4Nd49d1Mf1qh2L62ri3Li3gU40k4BS48D4FD4C-4EB4HB44B3hi3V-3Nk0000001RK1u62O62rJ35U3Lk3LD3KD3FB3DB3EB31d2o-2kU2ek!30001Rl1zj2NC2Zk2QD2ND2KB2E626l20N1uN1oh1jh!50001Sf1ah1Uh1Rh!30001Lf1Lf!_000!_000!8000", "" },
		{ 16, 34, "!_000!H0001Mf1eh2Ei!80002043Zi0000001i63B63yi4JB!60004Zi7uk7uU7uk50i6yB6gi9JiA1i9UB!50007L-7uD7uD7u-7u-8Ti9CB9diAfiB9BANB!40003p66DB7u-5nB4ni7li9FB8lB73B8sB93i7lB!40001Pj2162md38B3ui4-B6TB77B6uB7LB8Di8fi!30001Mf1oK2Vi3Bi3yB4rB5tB6mi7S67_68Q69FiAEi!20001fN2E62zB3pd4Ui5JB6JB7MB81B8b697i9piAdiBci0001bK2Bi2nB3bB4Gi52i5vi6mB7qB8ai9B69mBANBB36C11D3f1_K2kB3RB4AB4pB5Z66Ii7GB89B9AB9lBANiA_BBeiCQWCwhD6z3S64CB4xB5Rd60d6li7ni8ui9jBAWdA_BBX-BjCBpCBrCC3_C2_4ti5ai66B6bB7Fi8Bi9GBA8-AbJAuCB4CBCCBJCB5kBACB8CB7S6Ki6rd7K67wB8m-9RB9jJ9rkA0kA6IAQCAUCAaCAUkAPkAOkAQk", "" },
		{ 16, 35, "6Ki6rd7K67wB8m-9RB9jJ9rkA0kA6IAQCAUCAaCAUkAPkAOkAQk7fd81d8a-8x-90D93U99U9DC9Jk9SD9aC9fk9kk!29mk9jk8iS8bm8ZU8WD8WD8YI8cI8dC8gk8nY8vY91t97t9Bk9Bk9Ak9Ak85m84U84U81a7_a7_D80I83J8Bt8Gr8Or8VR8at8hU8kk8jk8kk7bI7bI7aD7YD7Wa7ba7fa7mJ7ot7tR7zR81r82R8878D78K78OU7CC7FJ7Jr7KJ7KY7PY7UY7cJ7gt7kR7qR7wa7xa7-I85C8DD__071776J79r7Br7Dt7Ht7Kt7Qt7Yt7co7hR7lY7qD7wD82D__0__06-773J77r79Y7BR7FR7JR7MR7SR7Xt7bt7h77mC7u7!2__06xU70t74o76t7AR7ER7IR7Mo7QR7Ur7YJ7e7!4__06vD6-t71o75R79R7DR7IR7LR7Oo7SY!6__06wD6_Y73r76r7AR7Et7Ht7Kt!8__06yU71U75m78I7CD7FD!A__06-U73U77I7BU!C__06_U7477BU!D__0707!n__0", "" },
		{ 16, 41, "!___0!b__0LtnKqnKAzJJz!C__0OZhNThMZKLcKKghKCK!A__0QnTPmyOgTNqyMvyMnyMTTLoT!8__0S0dROdQqdQ8dPPTPPTP8dOPdNbB!6__0HjzQQyQCdQ6dQeSRBZR1RQoRQGBPKBOVd!3__0Kz1K91JBfNjyOZTOwTPi-QXBRltRcRRURR6dQKdPWd__0__0NLBMRfLWzKW1KrKL-KN3iO9dPUdQiTS1TR-dRpdRPRQqoQCtPPSOQ-Ne_MjWLoNH_fInzJnnKmKMH6O3iPUdQkTRpdRZRR5RQZoP_tP2TO5uNKSMT_FKzG4zHAnII9KK1M6fNo6P9dQNdQfyQayPoyP3BOYTN-BNNTMdTCq9DT9Ea9Fn9Ho1K81Lq6NYTOpdPKyP2yONyO0WNVBM_NMOdLhTAWnB0nBs9DI9FG1Hk1K1lLjTNQTN-yNgyNDSMupMSpL-pLPSKzm", "" },
		{ 16, 42, "AWnB0nBs9DI9FG1Hk1K1lLjTNQTN-yNgyNDSMupMSpL-pLPSKzm8s99SnAC9BW9DC9FmzI91KHKM0dMdTMGdLzdLkWLOBKxSKXmK5p7Pz7vz8e9A1zBN9DnzGE1IpzKafK_dKnBKcBKUpKGdJsTJWdIOT5xz6az7T18jzAC9C2zEi1H6zIh1JAdJ3KIxBJ3hJ5TIeTIN-HD64295Cz6Mf7ff8w9AtnD5zFNzGuzHNKHPKHXhHgfHniHcSHPBFt12qn4Qf5YK6q186z9OnBnnDOzEo1FMzFMzFk9F_zGIfGDhFU1D_z2S93_156460K7Jz8ZnA0nBM9CMzChzCtzD7zDc9E1zEHzDb9Cs91q93Bz49f5Ff6Oz7X18Wz9H1AD1ARzAanAm9BHzBi1C29BrnBA90001X12Sn2bn3o95h16Zz7Mz82z8Gn8On8bn8w19O19uz9dn9Mn0000001PB1Pl1Vh3i94dz56z5k95i95zz69z6Q16v17Vz7y98Bn!40001g12e92fz3J93Gn3Dz3S13cz3_z4az5f96fz!A0001KB1P41gc22c2g94F9!D0001Tf1f11nn!_000!3000", "" },
		{ 16, 59, "!_000!_000!_000!_000!W000", "O2114P9P2116enQ2114LnO3114m9P31168nQ3114d9O4313P1GB126C2LB1164BQB116A2VB117f2LC116SvQC116U2VC117B27K115-i8K116GT7P116C28P116a27U1164B8U116Sv" },
		{ 16, 60, "!_000!_000!_000!_000!W000", "31123Mc41123ff03123Hj73117f283117B214613In74125YN84124iK94124Lf35413Jj76117f286117B20B133Pc7B116A28B116U27G1164B8G116Sv7L216C2GT116GTLT116a2QT116SvVT117B2GU115-iLU116C2QU1164BVU117f2" },
		{ 16, 61, "!_000!_000!_000!_000!W000", "T1213ffT2213McV5143IjU7143GNT9143IjSB133GNRD133IjQE133HKPF133FjOG133IjNI113Kf" },
		{ 17, 1, "!_000!K0001LX!F0001ih1Yh!E0002E_21f1bf!D00030C2Y_26h1X1!C0003U73672dU1xW1SZ!B0003v73c73672S71um1Xf!A0004NC43C3ZI2x72NI24f1ec!90004wC4bC43m3PI2xI2ZN24c1WN!80005cC58C4ZI3v73RU3372Ym1mN!80006Fk5iS53I4L73tD3MD2lN1pf!80006wJ6FS5XI4n749D3eD3DC2Mz1Qf!70007YY6wS65m5I74WU3zD3XD32N2Bz1P1!6000", "" },
		{ 17, 2, "7YY6wS65m5I74WU3zD3XD32N2Bz1P1!600084Y7dp6jp5qS5274BU3nD3OD2sK26N1OW!50008gJ86m7Ef6L_5W_4lm46U3cU3HD2o721N1LK!40009CJ8ku7pz6uf65_5HI4eD43D3VU3EU2hN1-K1M4!30009cC9BC8XN7bz6fh5rS5CC4aD3wC3V73Er2fm23W!3000A5k9ck90C8HS7Vh6Pf5kI5774T73nI3Ur3Br2iW1oc!2000AUkA0C9SC8mC80775z69m5aa4wD4Ek3ia3LD2-C2Nh1Vf000000AjDAGC9ik99k8QD7hK6nW5xC5LD4eU46a3ZD37m2W_1vK1Q8000AsUAWU9yU9LU8qU88U7N_6W_5lU56D4WU40I3Yk37_2RW1sK1gcAqkAXUA3U9XU93D8VU7s774_6JS5cD51D4Uk3zm3nJ3GW2j_2HNArDAckAAk9jU9Gk8qU8BU7Z76tS6Eu5h45Bf4h14Gp43S3Z_37mAvDAfUAKI9xk9Xk9Dk8jJ8477XJ72u6XZ66Z5jK5IN4up4V_46pB7uAkuASuA6u9oJ9WJ99t8ek8CY7pu7Rj7116un6Sz6015Zz561BHuAuuAmZATuACZ9_J9kt9K49Aj8qf8Yz8On8Hn7s97H16mz6Hz__0B1uAvZArZAaZATZAFtA3t9uZ9vt9yj9nh9h99Hn8cz85z7Sz__0B9IB2uA-ZAwtAoYAgZAUZAGZAERAERAAJACtAGS9-N9NN8mN__0__0BBIBAuB6tA_tAuZAmZAaZAOtAMtAHJACJACkA2k9rk9Vk", "" },
		{ 17, 3, "__0__0BBIBAuB6tA_tAuZAmZAaZAOtAMtAHJACJACkA2k9rk9Vk!2__0BJuBGtBBtB5ZAzZAqZAfZAUZANJAHJAAkA2C9tC9hU!3__0BOZBKtBEZB7ZA-uApkAduARkAGkA8kA1C9vC9oC!4__0BSkBNkBGkB7CAxCAjCAXDAKD0000009wC9qk!5__0BTCBNCBECB3CAsCAbCANU0000009wI9rk!6__0BTkBLkBAkA-CAkCATkAFU0009xC9tC!8__0BEDB3UApkAYkAJUA6U9-k9tC!B__0AdkAODAADA0k9vC!D__0ACCA0I9vC!F__09uC!___0!s__0", "" },
		{ 17, 30, "!___0!___0!___0!h__05qY5qD!C__05qY5qY5qU5q7!B__05qo5qk5qJ5q75q7!A__05rC5qC5q75qJ5q75q7", "RQ246vTQR146sTOS246hTUS2469TMU117ITNU116hTRU126dTLV217lTNV117NTQV116YT" },
		{ 17, 31, "!A__05rC5qC5q75qJ5q75q7!9__05tC5rI5rI5qU5qa5qD5qD!8__05_U5xC5uC5rI5qk!25qD!7__06HI6875_C5yC5vC5rD5qD5qC5q7!5__06-U6l76WI6NI6E763C5zC5vU5rD5rC5oC!3__07fD7Pa7776wU6iU6b76R76Ga64a5z75uC5nC5kC__0__07yD7vU7nD7fa7RU7676vU6mU6dC6L768a5_75uC5iC5e781U7w77tC7q77mD7jD7e77QC7676xU6n76XC6GC62U5sC5dC5PD7wI7lI7iC7fD7cD7a77cI7QC7D770a6mD6VD6EU5z75jU5NU53D7lI7bC7XD7VD7T77WI7aC7N778D6xD6cD6K763I5n75OU4-U4cU7ZD7PU7M77KU7M77UC7VC7H772U6mD6P76675p75PD50J4dk4Bk7OD7DU79D73D7AU7G77FI7AC6xD6WD68D5nD5RD52R4fR4Hu3mJ7CU71D6yD6vC6yC71C75U7076fa6Ha5ya5cD5DJ4no4Ot3yR3YY72D6wD6qD6oC6oI6pC6t76m76Qa64a5na5RD4zt4WR47t3ht3LY6v76mU6ha6eU6f76hC6gC6VC6Ca5vD5bU58J4gJ4Dt3pJ3Ot3AD6i76YU6TD6PD6Pa6M76GI66I5sC5WS4_64TD47a3uY3YJ3DI2wS6SD6JD6BU64U5_C5vI5pC5cU5J-4f647S3oD3ba3LB2v-2SS1_j", "K0417uTP0356ZTU02269TJ1417zTI2337_TL2317cTH3127_TL3157vTM3127fTN31170TO3116ZTG4127ZTN4117MTO4116vTH5317dTK5137qTM5547rTR5127GTI6217hTT6126ZTR7167vTS7117LTD8228eTK8148JTS8147sTT8117MTI9228JTN9327bTQ9137wTT9127bTLA138CTJB118JTMB2282TPB117ZTTB117KTSC1173TTD216NTUE216ITOF2285TVF116FTGH2198TGI1198TMJ2185TPJ117TTVJ125CTNK1185T" },
		{ 17, 32, "6SD6JD6BU64U5_C5vI5pC5cU5J-4f647S3oD3ba3LB2v-2SS1_j65a5wa5nD5a75W75OC56C4ua4JB3oi3SU36U2qJ2O621K1aN0005ja5Ua5J75674yC4nI4R-3zi3W632S2iU2LS1zN1UK1Kf00000051a4lD4bD4TD4Di3rd3Pd2_B2cB2C61qh1Sf!400049d3zD3lD3XY3EB2sB2S621N1gK1QK!60003Nk3AU2wD2dk2I61sl1Tf!90002ek2SS24N1gf1Rf!B0001jh1Wf!_000!_000!d000", "" },
		{ 17, 33, "!_000!_000!_000!f0001MB1PB1Rj1Wc!A0001Yf1yK2W62i12n12kz!80001eh24j2gi3KB3ni4I64Qf4M1!50001Nf1gf2Al2si3Zi4364f65865c65sh5qN", "" },
		{ 17, 34, "!50001Nf1gf2Al2si3Zi4364f65865c65sh5qN!30001Lf1jh2F62ui3dB4Ji4vi5Ni5u66R66sl6mf6dN0000001Nh1nN2G62-63l64WB5Ai5pi6Ei6li7Di7wi8Bd7zB7mi0001qN2Oi2yd3ei4Si5Ki60i6Yd70i7R67wi8iB9UiAV6AaB9vi2Ei2xB3ei4GB5XB5zB6ni8li80d8EB98B9xiAEBB9BC3iCkiCRB4JB5iB96iBiiCWiCvBAmiDqiErBBhBE2iEdBEdBFhiG4BHcBFrB9UBAyBBkBC-iD-BEdBEWBF5BGSdFlBH7BIDBJQBK6dKRBLDdLEdANBCWBBMBACBBOBBGiBciCpBFpBGvdFMdHHBJjdLFdJ-BHidI2d7lBA8B9xiA7iA_iBZ4C86CbYDddFGdEqTGKdGZdGOdGLBGMoGXo8fi9qiAiiBeiCN6CvZDH4DntEZBFOBGIBGaJGHTGAdG7BG6dGJoAEiBDiC7BD31DchEBZEeNFAzG8KH16H0mGUCG4uFwoFqdFpBG5oBciChiDgKEFzErzFL1FzNGbzG_1GTzF_1FU1FBzFBBFDBFFdFddD3fE7fEn1FL9FenGD9GPzGHzFdzFAzEnzEV9EE9E9iEIiEUdEsTD6zDE9DF1DSzDo9D-9EIzEV9EWzE3zDdzDNzD7zD9fDPlDil__0C2_C51CINCLSCLfCk1Cs1D69D89Cz1CezC2zBo9Byn!2__0B7SB9KBQzBlWBguBWNBUfBh9BonBtnBq9B89!4__0AQkARWAjzAxzB8NB4uArjAmnArnAvn!6__0", "" },
		{ 17, 35, "AQkARWAjzAxzB8NB4uArjAmnArnAvn!6__09jk9j_9wzA7zAL9AZhASZAGj!8__09Ak9Ak9Em9J_9XW9n1!A__08kk8qU8uU8zU!C__08OU!___0!___0!___0!R__0", "" },
		{ 17, 41, "!___0!___0__0B9kAwDAeUAUk!4__0EmzE91DLNCvkCekCQkC6UByCBiUBQDB6DAtCAkCAlUAoDHjzGpzFuzF0zEE9DNND5CCqSCeSCaSCM_C1WBkSBSuBEuBBkBBCJBfIAzHA9GFzFFnEGzDoSDfSDX_DU1DPnC-9Cg9CH1C14BzCB_CKW1JezIVnHP9GMnFInEhhEefEa1EjzEp9ECnDpnDQ9CzfCq_CrKLoNKwKJn1IgzHb9GZzFpnFonFlzFvKFySFjWFBzEXzE91E6fEH1MT_LcWKpWJf1IlnHynH29GznG_hGxkGvSGhSGVSGAhFyKFgKFxKMdTLwkLDmKPNJQnI89HZSHT_GvWGYpGChGYfGeCGQkGJSFzzGkSLhTLCkKcmJhBIX1HX_HF_GU1FrNFRKE_1FK9G2fGLmFbzFF9Gm1KzmKNmJQ-IJdHCKG3zFMzEtzEa1Dz9DT9DDzDozE7zE49EQ9FQn", "" },
		{ 17, 42, "KzmKNmJQ-IJdHCKG3zFMzEtzEa1Dz9DT9DDzDozE7zE49EQ9FQnK5pIdBHGlF_zEl9Dd9CtzCXzCVzBunApnAYzAhzB19B51Bb1CWnIOTH2KFN9Dq9CK9BJ9AezAS1AR99On8Bn84z80z8Az8K18ez9c9HD6FizE4nCNzAtz9qn9398sz8Zz7Vz6P96Mz6U16bn6o97En85nFt1ERzCq9Ajz9an8Un7f97Qz7Dz5wz5494y94xz51n5Gn5jn6enD_zD69BRn9jz8Xn7Pn6895az5F14A13iz3a13Xz3d93oz4N95KnCs9C89Af98z17kn5p93dz2-z2w12Kn28z22122z24z2Rz3493z9BA9Aqn9v189h6Wh40z1oz0001Uy1Y81YV1XV1WV1Yr1kc2Cc2-19Mn9en8jh7nD6YK3wz1Wz!50001KE1Kj1ic2Dc8Bn8Mn7vh71f6Gf3wn1e9!80001pf6fz6pz6In5hW5Bf2yn!90001Sh4F95Hz4sW4gS4612Pn!A0001nn3An3Lz3B12qf1Zh!C0001Rz1W1!_000", "" },
		{ 17, 58, "!_000!_000!_000!_000!W000", "9N213Lh8O223Gj7P133Hj6Q133IN8Q113Fj5S133Gj4T133Jj3V113Fj" },
		{ 17, 59, "!_000!_000!_000!_000!W000", "30213Fj21223Jh13223Gj15163In07143Jj37213M138213f90B215YN2B117f27B1164BCB116C2HB115-i0C214ij2C117B27C116SvCC116a2HC116GT0D214LfPK216C2PP116SvQP1164BPU116U2QU116A2" },
		{ 17, 60, "!_000!_000!_000!_000!W000", "P3117B2Q3117f2O4124LfP4124ijQ4125YNR4423HjV5113H4P6117B2Q6117f2T7123f9U7123M1PB116SvQB1164BPG116a2QG116C2PL116GTQL115-i0S214Lf0T214iK2T117B27T116U2CT116SvHT126C20U215YN2U117f27U116A2CU1164B0V213Fj" },
		{ 17, 61, "!_000!_000!_000!_000!W000", "00233Ij03143J475313Pc76114d986116B996114s977114Ln87116gn97114R9" },
		{ 18, 2, "!_000!_000!70001gc1ac1Mc!D0002HN26c1vc1hc1Mc!B00037m2hN2TN2FW1qh!B00046p3h_3LW37_2gW1_K1WW1Vh1Qf1U11V1!50005614lh4Q_41K3XN2wW2a_2N_2GN2AN28K1cK!40006Hz5tz5KN51K4P93th3am3N_34_2tu2oJ2Lm1iS1XN1ff1Lf0007Sz75z6U160h5Rn4r14Wm4Fm3wm3Zm3LJ35u2XS2CC2Ah1rf1Lf8mN8FN7hN74N6Sz5pz5PW57_4kS4M73zC3eJ3Jk3172rC2Um1zI9Vk8-k8WD7yC7R76zW6MW65_5dS57C4lm4II3xD3ZD3DU30U2lC", "" },
		{ 18, 3, "9Vk8-k8WD7yC7R76zW6MW65_5dS57C4lm4II3xD3ZD3DU30U2lC9hU9KU90k8eI8Em7fm7D76r76Tm5_m5YC50C4cU4CD3nD3OD3GU9oC9cU9JD92C8hm8MI7wC7cU7CC6dm6BI5j75EU4rU4VU43D3kD9qk9ik9Vk9Hk94U8mk8Rk8AJ7pC7R76vC6Q75y75ZI5Em4om4UU9rk9kk9ck9Ok9HU94U8mU8YJ8HC8277bU77U6lC6Lm61m5dm5JC9tC9lk9ek9Vk9Ok9Gk96k8wk8gC8RC8D77uD7Y77DI6pI6UI68C9tC9oC9hC9bk9XC9PC9Ik9CU96D8v78dC8QU89U7-C7hC7K76-k9vC9pC9lC9gC9dk9XC9Rk9NU9JD9CD98U8yU8lU8Z78O788U7oU9vC9qI9mI9iC9fk9dk9Zk9Wu9TJ9Na9Ia9FU9Ak94C8vk8kU8XU9uC9pI9mI9jk9hU9ek9dU9ck9Zk9WU9RD9Pk9Qk9NC9Lk9ED92D__0__09lk9jk9gU9ek9dU9ck9cu9bk9Zk9Yk9YC9bk9YD9UU9Ia!5__09ck!29cu9ak9Zk9hC9lU9qD9qk9TU!7__09cu9cZ9bJ9gk9pU9-UA8DA6k9mk!9__09fJ9mD9yDAAUAMUAOC9-C!A__09uDA6UAKkAkkAfkAFk!B__0A0CAFkAekAqDAWD!C__0A7kATUAeDAjD", "" },
		{ 18, 4, "!C__0A7kATUAeDAjD!E__0AckAfD!___0!___0!___0!-__0", "" },
		{ 18, 30, "!___0!2__07Wk!E__07j77VC!D__07qD7hk7TC!C__07RU7cD7Xa7MD!A__06rU78U7L77PD7NU7DD!8__0!20006nD6_D7877Am75I!7__05_D!20006YD6iD6o76rI6tI!5__05ra5uD5z7!20006KD6PD6TD6YC6ek!3__05qa5qa5ra5ua5yC5_C67D69a6BD6FY6Ja6OU6Tk__05qU5q75q75qD5qa5qD5uD5xC5-C63D65D68a67a6Ba6FD6JD5qD5qU5qD5q7!25qU5tD5wa5za61a6275_C5_760a5_a5zD5q75q75qU5q75q75qU5qD5qD5ta5xa5zU5yC5wI5uD5oD5oa5mk5q75qC5q75q75qC5q75qD5p75mD5oa5qa5pD5kC5c75JU5JD57u5q75q75qU5qU5q75q75ok5kU5lk5j75hD5bC5QI58U4tU4gD4VJ", "IF137sTGG227sTJG117sTNJ147aTOK237bTHL337ATML117aTUL227mTGM127ATQM137pT2N216GQDN127mTPN117nT2O116IQHO216aTIP116VTNP127fT9Q1268T0S1469TKT217cT7U216gTMU217KTGV216MTKV116ZTNV117KT" },
		{ 18, 31, "5q75q75qU5qU5q75q75ok5kU5lk5j75hD5bC5QI58U4tU4gD4VJ!25qD5qU5q75p75mU5kU5fU5bU5NU5C74_D4ea4OJ4DJ3zR5qD5qD5qU5qU5p75lU5gD5ZD5UU5ED4_D4oC4TD4CY3-J3iY3Pr5q75qU5oU5lU5gD5XD5Oa5Ia57D4qU4bU4GC3_C3lC3Wk3IU31U5oC5lU5i75b75UD5HD56a4-a4jD4TU46D3pI3XI3LC3BU2-U2dU5kC5hk5Yk5SU5FD51D4sa4aa4HU3x73gU3OD39U2-a2qa2a72Gm5e75RU5KU52U4pa4cD4JD42U3qC3UI3HC30D2o72ea2Sa2D71xh5PD5BD4uD4cD49-3EB3jk3ZC3KC35m2tC2fC2Tm2Gm24U1rW1a153D4mU4WD46D2_i23l2Zi31C2rI2bC2U72KC1-f1o11ej1ZX0004cU4FD3yU3Ai2Bj22f22h2QS2I72EU29U1wK1Y11Lj1LE0000004Bk3sD3QU2Tp22f22f21f1tf1nf1lf1kf1Qc!40003mJ3QD2yU2Ej22f22N!A0003YY3Ga2wa2MU1yc1O4!A0003LY36a2ca23S1cZ!B0003AD2uD2FD1o41WE!B0002wS2Rk1wN1ZK1LE!B0001_j1YN!E000", "001265T20427YTH0216RTJ01276TK0127ZTI1116hTO1236rTG2116QTN2126rT04117YT64516aT55336YT95316PTD5226CT46146GT86316MT87126STN7325HT58326HTC8125qTJ8215yTB9115qTK9115yTAA115mT3B3263TFB125zTMB1253T0G225UT6G124bT7G124BT8G113wTAG142LT8H113dTBH132PT0I234_T5I214AT7I123rT2J124pT5J213rT9J112KTFK112UT2L224ET4L113pTEL162ATDM112PT1N124JTAO1124T" },
		{ 18, 33, "!y0001az1W91Xn1Zz1iz1tf21W!800020z2k92rn2sn2y92uz2-K32W!700022n2_n3qn4694D94l94p94c94Tf!60001hf2yn3un4_95L95i966z69n67n5_9!60002Q13qn4wn5hf69z6d96x97A97En75n!50001Rf2h94G15bf6B16t97i98Nn8h98h98d9!50001k12k14Bf5WK6Y17X98iz9ThAIfAGzAG6!50001u13014Hf5bf6t17_n9SnAXlBzKC31B_T!50002B13H14c15wf7Ez8inAKzBtBDWiDv6DiT!50001_13K14sz64z7U997nAwiChTEUTFPTFNT1Wc1ec1fc1aK1O61S12Xz3uz5Iz6Jz7k99TzBIlD5TEvTG4RG5R2kz2e92g92hz2kz2y14295Ez5uz6fz87z9zzBpfDbBF6BG7tGER4M14K14Lz4Fz4Pf4jf5Z15_z6Oz7C98pzAW9CMlDoBF8BGDRGNR5qN5pN5oK5iK5kf5sf6G16d96y97z99X9BB9CvlEETFZdGJRGUo", "" },
		{ 18, 34, "5qN5pN5oK5iK5kf5sf6G16d96y97z99X9BB9CvlEETFZdGJRGUo6dN6ZN6WN6Uh6Zf6g17097Qz819919AT9Bz9DalEryFoyGQoGbo7mi7ki7J67I17Oz7Yz7y18az9DzAP9BP9Cw9EOKFNdFyTGVrGko9vi9hi9Qf9G99Kn9Pf9tfAIzB21Br1CbzD-zF0iFfBGJdGiBGsRCRBBx6BihBTfBWhBo6CCiC5dCqlFkBFhBGABFeBGBBIABHCBHadFrBHcdIuBG2BG_BIQdFLBFXBF4dJ7dKzdLUdLMBKABL-BL9BM9BLEdL1dLddKAdKzdLcdLeBL0BLUBLYBLfdM4BMHdKodJiBL7BNFBI2dJ_dM4dKCBJGBLZdMXBJ3BJtdLedLZBM0dIXdH6BHFBHXBIudGXoGndGrdGwBG_rHArHHdH0RGzRI9dHBdH9BGvBG_BH6oHKBHhdGJoGboGkdGnBGrrGxoGyoGwoGuoGtRGvdGstGpBGvtH1o__0__0G5oGMoGYRGcdGZoGeoGeo!2GgRGjoGkoGkRGpR!2__0FddFyTG4TGBoGBoGIoGMRGPRGSRGSRGVoGXo!4__0EsTF9yFOTFcTFroFzoG2RG6RGBR!___0000!A__0", "" },
		{ 18, 41, "!___0!___0!7__0AoDAmDAxD!D__0BBCBACBTCBukC8JCPU!A__0B_CC3ICOICbCCquD5KDez!9__0CrKCwfD0KDDNDcfE91Ev9Fp1!8__0EH1EVzEQzEb1Ew1FQzGM9HS1IGzJ59!6__0FxKG3fGE1GQ1GdzH1zH-zIm1Jh9KQ9LGK!5__0GkSH7kHlmIBNIOhIZzJNfKIKKkNLH_LdkLxk!4__0Gm1HiSILkIxmJPCJdDJvDK9kKICKUCKrkLDkLYULzUM4U__0__0FQnGpzH5zHbzIEzIlfJ9kJRSJrkJ-kKNUKcUKsULFkLbkLtU__0", "" },
		{ 18, 42, "FQnGpzH5zHbzIEzIlfJ9kJRSJrkJ-kKNUKcUKsULFkLbkLtU__0CWnD-nFE9FazGg1HL9IHfIYSJ6mJQkJjkKHUKcDKtkLDCLLkLYk9c9B7nCjnDmzEr1G19GznHkNICmIoSJFkJjCKBSKYCKvCL9CL4k85n9A1AP1BnzDK9EW9FSzGI1HA1HizID1IsKJIWJg_JvNKKWKPk6en7e98rzA39BanDGnE79Ep9FNzFyzGXzHNzI41IfKIzNJEhJNh5Kn6G97O98a99qzBH9C8nCqnDB1Dh1EJzF3zFc1GNzGj1H49Hd93z94x961z7A98H19ZzAGnAcnB81BW1C5zCfzDOzDxzETzF39Fg92-13y14p95rn6r97zn8c18p993z9Sz9o9AX9BMnC99Cf9DUfEBf2Dc2xf3kz4en5Y16Rn7Df7Gz7Yz7kz8298dn9NnADnAs9Bm9Cn11pf2Ou2-m3nW4PK5715l15rh6316K96d97GN7gK8Hn9D9AD9BN91Sh21u2Su39S3k74I74dm4k_4__5Ih5Y96Cz6qu7MN82z9NzAMz0001cj25j2WW2-m3Y_3em3h_3xm4FS4dm5B95xf6aS74W7_19Z10000001gc1_c27N2dK2eK2fW2-h3YU3sD4OK5095oW6IU72f8P1!20001Wc1V11fh1if1fK1qf2Zf39C3am4914v15dp6Lf7Y1!80001Wh2912w_3Sm47N4rW5af6gz!90001T424z2z_3Ym4Cm4tS5r1!A0001WB2Ez2y_3b74JS51W", "" },
		{ 18, 43, "!A0001WB2Ez2y_3b74JS51W!B0001YB2Ef30U3gU4LS!B0001NE1ZB2IW2ym3gS!C0001KE1TB2Em2um!E0001VW2Ch!F0001ef!_000!_000!w000", "" },
		{ 18, 59, "!_000!_000!_000!_000!W000", "1S133P12S114m93S114P92T1168n3T116en2U114d93U114Ln" },
	},
}
]=] },
{ place = "ReplicatedStorage", name = "SeaCoastData2", class = "ModuleScript", old = nil, source = [=[
--!strict
-- Purpose: the coast's rough shape, part 2 of 3, baked by tools/coast from the map: ground corners every 40 studs, buildings as blocks on 20. Only data.
-- Dependencies: none. Public: X0, Z0, Cell, Side, Offset, Alphabet, Palette, Tiles { x, z, corners, blocks }; read by SeaCoast.

return {
	X0 = -18400, Z0 = -15000, Cell = 40, Side = 16, Offset = 64, Alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_",
	Palette = "4b8170b1a791a8864c6a875483775f36393b857f737080575b5142bfb5a3581a22736c617483596979514a3e30504a44945e3f1e202377895c72755198937e5a6f5c49433e9493742a2d2e6d8268403b3676644c78815e635e566d7c534d41338a906e5144366d6f4d7c705265744d38332fbaae926c655969ab92aca289687c62a19c827b756d8e8167737d558e887a7d8762c9bfac705f4780856a3e44456c664b63775e756b4f7a7a564e53535166575c66465f584db7ae9b6b715a828d67",
	Tiles = {
		{ 18, 60, "!_000!_000!_000!_000!W000", "05313Kn16413Ij37413GN58413Ij79313GN9A313IjAB313HKBC313FjCD313IjEE113Kf" },
		{ 19, 2, "!_000!_000!v0001W7!D0001c11uN26U!C0001f12712RU2cU!C0001kc2Mn36U3Jm1Lf!B0001un2tn3nW4Cm1zI1TS!90001Tz2Xn3hf4QD50m2lC2DC1km1Y1!60001SK2R93Uj4BJ4tK5tz", "" },
		{ 19, 3, "2lC2DC1km1Y1!60001SK2R93Uj4BJ4tK5tz3GU3172X71yW1Zc!40001Ph2Kh3Am3qC4bm5c96mf3kD3aU3A72aI1vN1WN!30001VN2QW3Km47p53467z7Fh4UU44C3nU3LN2YK1sh1dJ1Vm1Sh1T925n31z3mm4g_5a_6Z17hj5JC4um4PC4673aK2r12ZW2ZW2WW2Th2yz3dU4Im5DC62W73j7wt68C5im5E_4p_4NW3zh3dK3Zh3Zh3Xh3kf4Bh4pK5gK6Xu7HZ88t6-k6bS65W5im5Lf4v14p14m14jf4hz4mn5Bh5j16bp71Y7mt8QR7oU7TC72m6bm6Lm61K5yK5tK5tK5rh5xf6FW6hN78Y7Ut82o8cR8XU8BU7tC7VC7BC6yt6xk6tC6ok6uu6x_7Cm7Uu7qk81t8Rt8tt92D8rU8Z78E77w77gt7kt7hJ7gk7lJ7uk84U8Ik8Wk8lJ8xJ92J9Ia99U93C8-78iU8Tt8SR8SR8Qt8LZ8LJ8bU8lJ8tJ8zD94U9AU9TU9JU9Bk97U95D8zD8xY8tt8pt8mt8jJ8wD8xJ91J96D9CU9FU9mk9Tk9Lk9FD9FD9Dk9AZ96Z96J97t96J97D96D9Aa9ED9HD9JU9-C9dk9QD9LC9KU9Jk9Iu9EZ9CJ9FJ9Fk!29Gk9HC9Jk9KUAFk9rk9UU9RC9PC9NC9MC9Lk9KJ9Lk9KU9JU9Hk9Gk9Gk9IU9KDAWDA8U9tD9bD9VU9Tk9UC9TI9Rk9RU9RU9Pk9Pk9Nk9Tk9Xa9cDAjDAOUAAU9xD9lU9bU9bk9ck9dU9bU9ak9Xk9Xk9fk9nm9vCACm", "" },
		{ 19, 4, "AjDAOUAAU9xD9lU9bU9bk9ck9dU9bU9ak9Xk9Xk9fk9nm9vCACmAfDAgDATkALUA8k9xk9mk9oD9pU9qD9sk9qk9_kABCAW1AmhAz___0__0A_CB0UAYUALkA7C9_UA2DA8DAEJASuAjkAvh!___0!___0!___0!m__0", "" },
		{ 19, 29, "!___0!s__0000000!E__0!2000!E__0000!x__0!29OT!29RT!8__096T!39OT!29RT!6__07-T7-T!487T7pT000000!5__07sT!27-T!387T7pT000000!4__06dr7sT!27-T!387T7pT000000", "NN22AiTPN12A6TQR219qTES129gTJS129XTRS119lTIT119XTUU227jTEV218WTTV117jT" },
		{ 19, 30, "!4__06dr7sT!27-T!387T7pT000000!2__06nD6WY6Qr6qT!46sT6qT6qT6mT000000__07KJ6xJ6ba6Mr6Ir!36qT6pT6pT!26mT0000007Wk7HD6vY6RY6Fr6Br!36qT6pT6pT!26mT0000007VC7DY6jr6IY6DT6NT!26qT!26pT6mT6mT6bT0000007TC76Y6YY68r64T!46NT!46bT0000007MD6va6LY60x68T!46NT!46bT0000007DD6ma68Y5wr68T!46NT6MT6MT5rT5yT!200075I6iU67Y5wY!368T4wT4wT!35rT00020Y2KY6tI6cU6DY5_Y5vd!268T4wT4wT!35rT2i-2PJ2bi6ek6Vk6LD61J5bJ5EY4ka4Tr!24wT5rT5rT2ed2bY2K42Gp6Tk6Vk6KJ5xU5ZU56D4fa4Ca40a3zr43T4aT4bT2Rr2Lx1y81ti6JD6ED63D5m75P74zU4Va44a3sa3ja3gY3cY2tY2Rx21T1f81fj5zD5wU5g75M74_C4f74AU3ok3Za3BD2pk2ku2fr2Mx1p81Mo1RB5mk5WC5LC53C4jC4K73t73SU2wU2US29h1ym1ur1hr0000001bB57u4-u4nY4bk4E73wU3UD2t72O71uf1Uf!50004VJ4Kr4Ar40Y3mU3SU2v72G71kW1RN!6000", "E0218WTT0327jTM3217hTD4227jTE6137mTD7127oTK8217LTD9517ETJ9227DTL9227nTEA417BTFB316wT8C127wTGC216wT7D117wT4H228STIK115NT" },
		{ 19, 31, "4VJ4Kr4Ar40Y3mU3SU2v72G71kW1RN!60003zR3mR3ho3cr3NY2x72JC1gY1P8!50002dB38i3Pr3Go3Do3Bo2yU2LI1mx1RV!40001v63a64gi5Ep31U2qt2pt2nZ2GN1kB1SE!40001ey3wi4ri5ni5vB2dU2Ru2ES1uW1VB1QE!50001hT3563IB3E646i2Gm1y11df1LZ!80002G62zi30B3Yi1xh1dc!A0001Op29i2qi45B1a1!D0001Y63Qi!E0001Y42Bp!D0001SV1jY2P_!D0001dX23S2yI!D0001X824431C!D0001Z82H43Dt!C0001Po1n42ft3SR!C0001a42TN38Z3tu!B0001MX1hN2mZ3bZ4IJ!B0001Pj2Nj2_t3mt4cJ", "" },
		{ 19, 32, "!B0001Pj2Nj2_t3mt4cJ!B0001Xi3Ai3Id3kY4Tk!B0001ur2H42ut3Wk4FS!C0001ic2Oc3AN43C!D0001o12jh3iK!D0001MJ2KN3Q9!D0001Sr2J_3S9!D0001Y42Nl3m6!D0001bh3864Xi!D0001uK3ei4aB!C0002ei3qB4zi5MB!B0002y65b66QB6-B6YB!B0001rB57i5RB5Ei5iB!D0001l12r14Ef!D0001Xz2v94H9!D0001P63SK4J1!B00024d1gB2Gi6UB5pi", "" },
		{ 19, 33, "!B00024d1gB2Gi6UB5pi!A0004bi7Si!38e7!80001XB6FB8eD8e78e78l78i78e721W22f1pc1cz!30004wB8ek8eU8eD8e78f78t78q78k732W30c2yz2wz2Ez1r11eK5r-8eU8e78eD8eD8e78p78_k91-9gB4Tf4Nz4F94F93U934l5FB8eD8eD8eU8eD8iU96-9eiARBBDBByB5_95t95f95Xz5Xi6ei!38eU8k-9jBAnBBjBCZBDRBEFB75n6x96j96W97Gi8eD8eD8f78m79FiAViBjiCsBDjdEbdFXdGId8d98Iz7yz7mn84l8fD8eD8s79NiAwiCLiDTiEgBFfdGcdHZdIJdAG69vl9Vn8wn8ih8g-8eU9IBAyBCYiE1iFFBGFBHNdILdJVdKPBB_TBdTBUlA_nAUnA469nKAkBCRBE7BFpBH3dIIdJldL5dMHBMtBDiTDZTDSBD2hCXKB_6BeBCNiE1BFnBHeBJGBKbdMYdNqdOHdObBFNTFIdF0yEdTEGBDhdDKdDsiFfBHSBJHdL3dMqdOLdPGdPkBQEBG5RGAtGAdFxyFfyFOTE-dFMdGzdIgdKNdM5dNpdPwdRBdSIdSjBGERGMRGRdGMTG7yG1oFsoGTdINdK5dLpdNWBPEdS1dTzdV1dVcBGNRGWdGXdGXdGWTGNoGEoH3dJDBLEBNZBP6BQXdTNdWHdXVBZXBGUoGddGeRGftGgdGeTGZTHjBJiBMKBOtBQPBRndUQdX3BZ5B__0", "" },
		{ 19, 34, "GUoGddGeRGftGgdGeTGZTHjBJiBMKBOtBQPBRndUQdX3BZ5B__0GboGkRGmRGntGodGprHDBIVBKrBNXBPrBRYdTEdVTBXci__0__0GkoGsRGvRGvRGxoG-oHaBJFdLaBOOBRTdSbdTyd!3__0GsRGzRHRBHQdHZdHAdISBKDBLFBOfBRkd!5__0HadJrdMlBKiB!C__0M9BNOBNNd!D__0NFBNad!E__0IudJjB!E__0Hhd!___0!___0!N__0", "" },
		{ 19, 42, "!G__0LYkLgC!E__0L4kL4IKtCKkI!C__0KPkKVCKUCKMCKHC!B__0JNhJe_JrIJ-CK4CK7C!A__0Hd9I8zI__JLNJukJ_UJqa!9__0Fg9GgzHj1IazJVKJpUJzDJ-D!8__0EBfFYzGjzHq1IsWJdkJquK1uJgU!7__0Cn1EC9G4zHDnIhhJTDJouJzuJgCJ9U!6__0BN9CwnEpnGnzICfJMCJeJJuuJYuJ9uINk!5__0AMzBvnD-nF-nHpzJOWJUkJhuJNuJ0uIJkHVDGoDGLUG8UGBUGEU9Z1A-9D39F8nH19IvhJWmJSmJ7mInmICCHZkGtDGMkGAkGDkGCk8P19w1BynE2nFq9HizIbhIdWIGWHwmHSmG-mGWIG3kFpCFmCFck7Y18v1AlzCdnEO9GE9HV9HbfHNWH2_GiWGGNFymFWkFIkF9kE-k6gz7vn9W9BFnCP9EC1FknF-nFq1Fe1FXzFAhE-mEikEfkEXCENC5r170n8Bn9unB2nCCzDZnDznEKzER1ENhEGmE7CE4UE3kDuCDfI51W67n7In8Un9knAh9BRzB-zCUzCh1CszC-1D3fD8jD5NCyfCih", "" },
		{ 19, 43, "51W67n7In8Un9knAh9BRzB-zCUzCh1CszC-1D3fD8jD5NCyfCih4LS5796817N185z97z9kzA9zASzApzB4nBTzBe9ByfB-NBpfBij3gS4Lf5Ez67z6hz7Pz7wz8Dz8ez8zz9Hn9inA89AS9AnfAnNAtW2um3am4Hh4_95Rn6396Iz6j97697M97r98G98cz9299Nn9c99g92Ch2pm3Y_43K4RK4pN55l5Wj5qK67f6Nz6r97B17dz7wz8Bz8Jz1ef2Dm2km3Ku3ku46t4HR4XZ4uZ5645H45ah5ph6A16V16i16oz0001iC27_2bj31u3Vu3go3kR3yt47Z4L44aj4kh4xh58f5F15Gz0000001bc21c2I42ht2uR2zZ30Z3Bj3Cz3Kn3Tn3U93k93ln3mn!20001Tj1kf1vZ1zZ1_Z23j2Df2942312An2B92D92En2Hn!30001RV1WV1QX!30001Ky1O81UX1ZV1TV1Ty!_000!s000", "" },
		{ 20, 1, "!_000!20001QX!E0001Qd1sh!D0001Tl23z2th!C0001af2JK3Bh3vz!A0001Mf1lf2Kf3Ah40z4zz!90001Mf1j12F138h40n5095-9!90001O12312vK3e_4Vn5en6vN!90001lf2Yh3L73_N51n6Cn7MS!90001bh2SS3MC44W5Cn6Q97gk!90001SW2NW3H_4I_5Lz6l97wS!90001Of2Jf3Kj4Nj5Xn6s989u!A0002KW3Oj4Rf5dn70z8MW!A0002Kj3Oj4V95j97898SN!90001Qf2IN3Oj4Q15gn74n8TW", "" },
		{ 20, 2, "!90001Qf2IN3Oj4Q15gn74n8TW!90001Wj2Pj3Hj4KN5Tz6v18JN!90001Tf2O43FZ4Dj5Kf6Zz82j!90001Rc2Kh3DZ4CZ5EK6S97nj!90001e12Qj3Kj4P45Ml6hN7mu!50001Of1Z11Vf1Kh1vK2cl3ZK4dN5cl6m47lu!40001cf1o126f2Hf2Fz2rn3VW4H15Hz6F97Bz81h!30001df1_c2bn3GN3TW3Y141N4S_5516496-97x_8c7!20001Z127z2vz3nN4Fm4PW4rz5Dn5fn67n71n7tW8QC94C0000001l12Dc2v13nN4Vp56N5ez6E96kn6zn7Qn8CW8VI8_C9VC1W71wU2MD2v_3h_4TW5FW6Dn6zn7g182f8FN8am8rD96U9NI9mC26U2SD2zD3Zm4Pp5EW6117Cn81K8f793U9BU9AD9RD9UC9hIA2k2cU33D3dD4Em56N5zh78187C8jk9Kk9tk9uU9rU9xC9pCA0CAJC3Jm3r_4K_4xf5tz6hN7nN8Vk9Ak9muADuAGCAHkABkA6kAIJAhJ4Cm4m_5Hm5pf6hN7RW8N_8wk9TJ9uJAEJAEuAHZARZAduAvtB9J50m5g16Ah6ih7ON8A_8qU9Ck9MU9jUA0J9_ZA4tADtARZAgJAzZ5tz6lh7BW7c_8HW8kD94k9Ik9QD9ZU9pJ9nt9ttA1tABtAOJAZZ", "" },
		{ 20, 3, "5tz6lh7BW7c_8HW8kD94k9Ik9QD9ZU9pJ9nt9ttA1tABtAOJAZZ6mf7VU7vU8Mk8lu8_k9Ck9Ok9XJ9YD9cJ9ek9gU9qU9_JA5kADJ7Fh7tU8Hk8kk95u9Dk9Pk9Tu9UY9WY9XJ9ak9bU9eU9mk9rC9wJ7hj8EY8fY94J9JZ9NZ9OZ9PZ9QJ9SJ9Tk9Wk9YD9aD9ck9dk9ek7wt8Vo8xR9ER9Kt9LZ9MZ9Mt9NZ9Pu9Qu9SC9Vk9YD9aC__0__088t8lR8_t9ER9IR9Jt9JR9Jt9Kt9Mu9Ou9Qk!4__08QR8rZ94t9GR9Ht9IZ!29Jt9Lk9NU!5__08cR8yR97R9HR9HR9Ht9IZ9Jt9JZ9Lu!6__08tt91t9DJ9JJ9JJ9Ik9JU9Jk9LD!7__092J9AJ9GU9LJ9Lk9Mk9Mk9Nk!8__09AU9EU9JU9Nk9Ok9PU9QU9RU!8__09FU9JU9ND9Qk9RU9TD9UU!9__09JU9ND9QD9SU9VU9XD9YD!9__09KU9NU9Qk9Uk9XC9bk!A__09KD9MU9Rk9WU9bD!B__09cD9dD9aU9fD!C__0ACmA2C!E__0", "" },
		{ 20, 4, "ACmA2C!E__0Az_!___0!___0!___0!___0!E__0", "" },
		{ 20, 29, "!___0!___0!___0!B__09RT9RT9hT9hT9fT!B__09RT9RT9hT9hT9fT9fT9hT!9__00000008ET!28qT9CT9FT9FT!7__0!20008HT8qT8qT9CT9CT9FT9FT!6__0!20008HT8qT8qT9CT9CT!29FT!5__0", "4N32ALT7O13AKTBO13AlT4P33ATTAP11AjTCP21AmTCQ11AmT8S11AJTES129XTJT12AuT0U417xTKU11AuT0V117lTAV119BTDV119UT" },
		{ 20, 30, "!20008HT8qT8qT9CT9CT!29FT!5__0!20007cT7iT7iT9CT9CT!39FT!4__0!20006iT7cT7cT!48qT8nT8nT!3__0!20006iT7cT7cT!48qT8nT8nT7Er!2__0!2000!26HT!48qT8nT8nT7fT!2__0!30006HT6HT!27GT!37tT7fT7fT__0__0!30006HT6HT!27GT!37tT7gT7fT__0__0!200024r5pT5rT7GT7ST7ST!37tT7gT7fT__0__02KY3Pi3Gi2Xi27d5rT5rT7ST7ST!47gT7fT7cY__02bi43B4GY3hB3hd5rT5rT7ST7ST!27gT7br7fa7nD7pk__02Gp3ji51-4ci3w-34d5gT5mT5mT7gd7gB7jB7nY7sa80D817__01ti3ji5ni5Wi3zi2EB25d5mT5md99iAiB94i8FY8Hr8HY8CD__01fj3Fi5Mi5qB50i3di3Li3hB7UiBdiAli8qi8Ma8MY8LY8DU__01RB3IB4Si5PB5lB5QB4li4hi9FiCxiA4i0000008PD8Oa8HU__01bB2rB3ii4MB5UB67B6ki7XiB4iDbi!20008QU8RU8KU86D0002Qi3fd4fi5si7Qi8oiA6iBkiCjiBMi0009FB8pB8YS8KU88D0002Ni3nB5Vi74B9EiAyiCIiCMBBqBAqiAYiAFBA8B9Q68TS88U", "00127jTC0219UTK51294T87317zT88117tTA81181TAA127GTGA1283TIA218hTIC128YTCE227jTMP119UiNP1297iKQ12BTiLQ12AsiMQ129tiOQ128lTNR119MiPR118giLS13B6iMS11ARiNS129_iOS119DiMT11Aki" },
		{ 20, 31, "0002Ni3nB5Vi74B9EiAyiCIiCMBBqBAqiAYiAFBA8B9Q68TS88U38i40B4uB67l000000ChiDpBCyBBpiANB9ei9W69fi91B8TC86U5Ep5nB6Gd79i000AVBCMBDUBCQBBQB9_i9068kS8ek8U78IC__05vB6G677i8Ki9x6BSiBmBCaBB66A0d9OB8Z68dC8b78R78FD__046i5Oi77i8xdApdBeBBr6BkBA7i8vB8id8S78ZU8V78P78Ca__03Yi4Ti6gB8tiAkiBViBqBBfiAEB8cB8Mi8MU8ZU8UU8OU8Aa__045B5gi7O68Xi9i6AUiBOBBTiBJBA7d8vi8TC8c78W78O7__0__03Qi5Wi7668AB8UB8f6A36BDiB9dANi90d8TU8d78X78O78B7__02Bp4Mi5si6yi7hB87B9f6AziA_BA6B8RB8OU8e78Y78P78B7__02P_39k3v-52B6Gi7m69fBBKiB9iA7B8H-8R78f78ZU8QU8DU__02yI3ZU3xJ4Ok5BB78i9XpBviBy6Aoi8kB8ZC8gU8ZU8RU__0__031C3dJ43J4ci5ai7Bd9NiC1iClBBSi9ti8l-8lU8cU8SU__0__03Dt3to4NZ5Mi6N680B9pdBQiB4iABd8xS8nD8nD8kU8YU__0__03SR4Ct4sW5ei78B976Ah6BUBAXB9Al8nU8-J8vJ8rJ8i7__0__03tu4cu5Qm68i7lB9kBBFiCBiAyB9B69979MJ9GJ98D!2__04IJ55S5_S6pB8miADBBAiBk6Ak69g-9e79kJ9cD9TU!2__04cJ5Up7Li8jBATiBB6B6iB8i9_i9-DADUADYA6U9-U!2__0", "" },
		{ 20, 32, "4cJ5Up7Li8jBATiBB6B6iB8i9_i9-DADUADYA6U9-U!2__04Tk5OB7ci9DiAYBBMBBNiAViAAJAXJAwYAooAhUAbU!2__04FS5Gi6mi8gi9WiAABA-BB1BArJBFJBedBToBHYBDU!2__043C4-16El7T68ph9wSAFkB7iBf-CCdCh-CWoCDUB-U!2__03iK4hl6367Ui8s19kWAKhBaBCXBDFdDcDDY-DI-Cz-!2__03Q94X16Hi7f68wiA86BKhCZBDPBE4BEkBEnBEVBEGi!2__03S94Zz5s67HK8mfAN6BgBDCBDoBFCBF_BG2BFsiFci!2__03m65665t17Mz8zzAZzC6lDhiEbiG5iH1BH9BG_dGvB!2__04Xi5ii6Mf7Zn9DzApfCYhE7iFNiGoiHldHkBHbdHGd!2__04aB5f66al7rl9i6B5lCY6EDiFiiHKBH-dI9dHsdHPd!2__05MB6BB6w68HBAsBCU6Cy6DYBF1iGcBHCdHadHkBHVB!2__06YB6rB7fB8wiArBCcBCZiCsiE8iFeiGUdGvdH7BHHd!2__05iB6tp8Fi9DlAX6BgiBq6C8iDDBEgBFlBGCBGRBGiB!2__04Ef5jN6gh7I98V99BKAMzBDzCJlD0iDUBEakEfkF2p!2__04H95W_6FW6sz7ln8Zn9ZnAO9BLzCETCnkDBCDgCEJm!2__04J15R_6CN6oi7p68CW92W9v9Ap9BekC9kCdkD7CDhI!2__05pi6Si6ti7qi8eU8TD8p79SmAB1B5NBekC5kCYCDCC!2__0", "" },
		{ 20, 33, "5pi6Si6ti7qi8eU8TD8p79SmAB1B5NBekC5kCYCDCC!2__0!68e79979smAjKBKJBpCCJDCyk!2__0!68e78pU9b_ANiA_6BcpCLDD1k!2__08k78g78iU8wU93D94U97k91U9VhAGfAwfBciCfU!3__09gB9zBA2iAMiASBAWBAWBANBA0iASKA-lBmdC-J!3__0ByBCNBCKBCGiCPBCbBCjBCaBC9iBpiBQiB_TDJ-!3__0EFBElBF7iF5BEpiEmBF0dF6BEuiEDiDQiCwi!4__0GIdH2BHNBHOBH4BG_BHnBHsdHDBGaBFaBET-!4__0IJdIkBJ3BJAdIwdJGBK6BJhdIrdIAdHQd!5__0KPBL3BLYdLkdLcdLjBMWBM2BKkBJqBJCd!5__0MtBNbdOCdOTdOUdOXdOmBNxBMrdMEB!6__0ObBPoBRLBROBRJdRNBQmBPeBOud!7__0QEBRYBTYBUQdU4dTwBTGBSGB!8__0SjBUDBVqBWsBWFBVmd!A__0VcBXEBYX6Z46!C__0ZXB!W__0", "" },
		{ 20, 42, "!___0!___0!5__0EL9D09!C__0FQuFANDuzCZz!B__0FOJFGtEmhDPzC59GEUGFUGGCGIkGJDGLDGJCGGC__0__0FhDFRUFEJF5tEUKD79Bs9GCkG8kGBCGFDGIDGNDGJkGAkF_kFokFZUFIUF3JEotECKCx9Bj9FckFXCFVkFVUFaDFfDFmDFrUFhkFUIFGUF1CEVuEFJDmKCenBQ1E-kEukElkEmUEsDEwDF5DFEDFGkF8CErSEImDnuDPuCySC59B2_ENCE9CD-kE1UE5UECkEPkEWUEZUELCDx_DT_CyhCT1B-KBIfAONDfIDQIDHIDDCDLkDRkDckDqkDlkDTSCuNCAfBdfBJNAuNACN9jmCihCamCWICSCCbCCgCCvCD7kD2DCemB-_BH_AmSAMm9sh9NK8vN", "" },
		{ 20, 43, "CihCamCWICSCCbCCgCCvCD7kD2DCemB-_BH_AmSAMm9sh9NK8vNBijBmSBhCBikBzkC4CCFCCRCCPCBpWB3_AP_9wN9If8nh8IN7shAtWAtNAvNAy_B6SBNmBbIBmIBYKAtNAEK9VN8tW8Mh7mK7IW6pf9g99gz9i99h9A1hAKWAamAp_AT99tz97f8bW81h7Hn6ih6E95h98Jz8Q98V98X98uz9Fh9XN9kh9J18i18Ah7Yh74h6Ph5lW5HW4mm6oz6n96tz6y97Jn7ln8B98L17vh7ZN74z6fW6GW5bW4wm4Qm42C5Gz5Fz5Hz5Uz5qz6Cn6b96xf6kK6UN68N5n_5QW4p_49m3eI3JC3mn3u93t94Hh4jj53W5Eh5af5Nf5FN56_4p_4Ym42S3KS3BU2l_2Hn2O92X92v13ah41_48W4AK4BN4BW43S3xU3nD3MS3FS2dW1-W1Ty1YK1j11tN2Xp32K37m3A_3D_3B_38_2_m2yN2iK2Vf1sf!20001Mj1V11hp21c27f2Bm2B_27m21W1-f1vh1t11ah!_000!d000", "" },
		{ 21, 0, "!_000!_000!60001Sc!E0001z120c!60001KV0001Uc1kK1uU1tU1jK1_42cS2am!50001TE1er1oh2BK2US2eU2cD2ZU2jp3B_3QW!40001ME1er2A72bS39h3QN3Yz3W93V93az4514Tj!40001Tu2CW2-m3Rf4JN4YW4l14kz4gz4kz5Jf5V4!400021m2tm3e_4KW56m5K_5wz68z61z6296Tz6Wh!30001Lx26m2_W40m4lf5sW6G174z7Xz7Nz7Pn7mn7uz!30001N42JW3LW4FN5Z16bK7PK8FK8th8i18jn8_n9Bf!30001Th2S_3YN4cz5u174Z7nt8e49X49hu9rjA2uAEt", "" },
		{ 21, 1, "!30001Th2S_3YN4cz5u174Z7nt8e49X49hu9rjA2uAEt!30001i12eK3mf4v16217JW8AW93W9x4AAuAIuAYuAlZ!20001gc2J13N94QW5J16ff7lN8hW9X4AGuATtAftAxZBPZ1QX1Zj1-12O13Ef4MN4_m5tf70f8DW96u9suAZuAmtB4ZBhJC7J1sh2P_2qK3I94B151_5gh6U17hK8km9ZmAKkAokB2kBVDC2DCSD2th3Kh3mn4Gn56_5j_6Uz7Iz8JN9E_A3UAYDB1kBMkBoDCEaCXa3vz4O94tz5K95v96Y17Gz87W8y19oSANDAtkB9kBSDBxUCDkCYk4zz5Tz5v96Pn6-f7QN88S8om9Y_AEkAlkB6CBJkBRkBnUC3kCMk5-96a96-97Xf7r78E_8q_9PI9xCAZCAyCBLkBSkBYkBgUBwUCCU6vN7OU7r78GU8U78x_9XI9qCAUkAqCBDCBXkBdUBgDBkDBoDB_U7MS7zD8WU8zk9B79eI9wCAHkAiDB2kBQuBdDBgDBlDBpkBskBwU7gk8ED8tk9NU9hk9zIAIIAYkAskBAuBSZBakBdDBgDBmIBrI__07wS8ak9Gk9gk9vCABIAPIAckAwCBBuBQZBZuBbkBdkBhkBnI__089u8qY9aC9wkACCAUkAhuAqCB3CBNJBfZBwZByuB-JBwk__0__08MW96C9qCAOkAoUAwJA_JB8kBUUBpuC5ZCNZCUJ!3__08SN9BC9vIAcDB6UBHDBLUBdUByJCLZCdZCtZ!4__08TW9BmA2mAmUBJUBdDBnkC8UCVJCqZ!6__0", "" },
		{ 21, 2, "8TW9BmA2mAmUBJUBdDBnkC8UCVJCqZ!6__08JN9ChAAhAxkBXkB-kCJkCekCzuDPu!6__082j8qj9mzAimBKIBxkCWUCyUDFkDXu!6__07nj8ek9WSAKIA-CBckCHkCwDD9DDRk!6__07mu8h79YkAJIA_IBXkC1UCkkCskD8k!6__07lu8jk9WCAGIB6IBbDByUCXkCjkCqk!6__081h8um9iSAQUB8CBhUC5UCOkCTkCKC!6__08c79JIA0kAgCBQIC2kC6kC4CBvCBpC!6__094C9ikACCAsCBZCC3kBwkBgIBWIBOC!6__09VC9rDAFCAsCBZCC0kBeCBLIBHk!7__09mCA1UAKIB1IBgIBhDBKDB9UB8k!7__0A2kAGCAiIBPIBakBHDB3DAxDA_D!7__0AJCAhCB7CBNkBBkB0UAqDAjU!8__0AhJB8DBJJBCCA-CAhkAaUAfk!8__0B9JBKYBGYB2CAhuAQuAWk!9__0AzZA_uAvuAbZACuAEJ!A__0AZZAbuAPCA6Z9zu!B__0", "" },
		{ 21, 3, "AZZAbuAPCA6Z9zu!B__0ADJA5k9vk9lu!C__09wJ9oU9hD!D__09ek!___0!___0!___0!i__0", "" },
		{ 21, 30, "!___0!___0!___0!j__086D!F__088D!F__088U!F__0", "" },
		{ 21, 42, "!___0!Q__07rU7H76nC6OC5_C!6__0C2nAon9gf8sS8AU7cU7576iI6LC5wC5YC5J75674_74v7__0D09Bl9AY99SN8Zk7vU7MD6zU6c76FC5sC5TC5EU4_D4wU4q74iICZzBIzA9K95m8GU7cU7CD6qU6WU6C75pI5RC5DD4yD4s74kI4bIC59AvN9qW8nS82a7SU7576hU6QC6875mC5QC58U4uU4lC4dC4VCBs9AlW9c_8fU7uD7JU6uD6XU6FC5-75eU5K752I4qC4gC4Y74S7Bj9AXW9Wm8Yk7lD78U6kU6MU65U5qU5VU5CU4z74o74c74V74P7BQ1AOW9M_8RS7cU6z76aC6A75tD5bU5IU5374rU4f74Y74RD4NkB2_A7W9EW8Lm7VU6o76KI5xC5eU5KU58U4v74h74aC4VI4OD4LtAON9Y18gf7r_78m6TI5_I5a75C74zD4nU4cD4Xa4RD4MD4FY4CZ9jm8xf7_N7I_6cI5_I5W759D4qU4dD4TD4LD4GD4CU4AD47Y44Z8vN8C17Mf6d_5__5TI52U4gU4OD4CD44D3yD3wU3tU3ya3zJ3zJ", "" },
		{ 21, 43, "8vN8C17Mf6d_5__5TI52U4gU4OD4CD44D3yD3wU3tU3ya3zJ3zJ7sh78f6PW5mm5HI4jI4M746U3uD3oD3iD3cD3aU3e73ja3mJ3mk6pf6215Um56D4eD4173lC3cU3RD3ND3ID3HD3K73O73Ta3Xa3bU5h95B_4qD4WD3v73HS2yI2rC2oC2jD2jU2rU31739C3E73IC3NC4mm4R74873t738S2WS28C1z_1yW1_N25N2Q_2iU2uU2_C34C3AC42C3kC3VC38S2T_1qN1hf1b11a11cf1g11uh2OU2gD2oI2uI2xI3JC3372-C2VN1wh1Tf!40001Tf1pm2LC2b72hC2lC2l_2ND2HK1sf!70001Oy1l127K2AD2M71-W1jm1ef!A0001Zf1eN1o7!E0001Ko!_000!t000", "" },
		{ 22, 0, "!_000!s0001Sc!F00020c1T1!E0002am2BS1kW1gf1la1bW1Wc!90003QW2zK2bh2Rk2Ta2JD27h1ec!80004Tj4A93mn3I13GS2wW2m72Hf1Zc0000001Oc!40005V45Sj5694cn4Eh3wf3Hf2nW2CW24h28f28c1rf!30006Wh6Rh6Nf5_95an4-z4Gn3dz2wW2mC2qC2u72Z_1qN1Ot1Nt1Mj7uz7mn7kn7Tz6_96Mz5M94bz3r13Rm3MJ3AD2-k2cS26_23W24h9Bf9Ch97N8kN8LN7oz6dn5Yn4on3_13nt3aR3KY36Y2yR2pR2kJAEtABZA3Z9cu9CC8kW7fn6Zn5en4un4IK45R3ro3aY3Sr3NR3GY", "" },
		{ 22, 1, "AEtABZA3Z9cu9CC8kW7fn6Zn5en4un4IK45R3ro3aY3Sr3NR3GYAlZAutAs4ATu9xS9NW8Zh7Xn6gn5sn57n4cj4Mo42r3-r3vr3oJBPZBZJBfNB0fAZIA5m9IN8YW7iz6o96195Kf4wJ4dJ4Xk4UU4TCC7JCLJCTSBpfB1hAYmA0_9Dm8Vm7jN6_f6Dh5j_5NC5JI5FC5DICSDCVkCZUCDIBWCAwkASk9um99_8Sm7pS78S6em6Fm68m63_63_CXaCdCCWkCACBkIBAkAnkAKC9um98m8ZS7wS7YS76I72I72m6__CYkCfCCZkCTUBwUBXkB6CAeCAGk9rC9FS8pS8LW7-_7t77uU7wCCMkCUCCpUCnDCaUCCkBnCBKmAtkAUkA2C9Yk9Jk8-_8pS8i78kCCCUCSkD1UCvDComCyNCafC4NBZCB4kAjkACkA1k9tk9iI9dI9ZUB_UCJDClDCkpDHKDeIDfhD7zCDhBjCBGkAuCAnIAfCAXCAPIAPJBwU__0__0DDhE6WEJIERIECfDJ9CMfBwIBVCBNIBCIB7IB8IBDC!6__0EyIEIhDFnCQ_BvCBfCBUIBOIBPCBXC!8__0DqmD5_CKmB_CBnCBfCBikBqk!F__0CFt!o__0", "" },
		{ 22, 42, "!___0!s__04iI4eI!E__04bI4YI4VU4VC!C__04VC4TC!24SC!B__04S74QC4P74Pk4PC4PJ4NY!9__04P74NC4M74MJ4MJ4MY4LY4LD4LD!7__04Nk4MJ4JR4IR4Io4Jo4Jr4KD4LD4LU4LC!5__04Lt4Ht4FR4Eo4Do4Fo4Hr4ID4KD4LU4LC4HC4F7!3__04CZ49Z49Y4Ar49Y4CJ4EJ4GD4ID4LU4I74EU4CD48D47a__0__044Z43Y43Y44t45Y48U4BU4E74HD4JD4HU4DD49D46D44a42D40I3zJ3zJ3-Y3_J40U43I46I49C4BD4DD4CC4A747U43D41D3_D3zU", "" },
		{ 22, 43, "3zJ3zJ3-Y3_J40U43I46I49C4BD4DD4CC4A747U43D41D3_D3zU3mk3q73sC3uU3wU3yC40I43745U48U48746743U3_D3zU3x73wC3bU3eU3hU3kU3oU3s73vC3yU3_U41U40D4073y73wU3wY3vY3tY3NC3S73VU3ZU3dU3iU3o73sU3uU3wD3v73tC3r73rU3sD3sY3rY3AC3EI3JC3ND3RD3XD3fU3lU3oD3p73oC3lC3lU3lU3mU3nD3oY2xI2_I3473Aa3Fa3Ma3Ta3aD3eD3ga3eD3e73gD3ga3iU3jU3lJ2lC2nC2rU2yD33a39a3Ia3OU3SU3WU3YC3ZC3b73dD3eU3gU3iD2M72dU2fU2k72q72x733C3B73FU3KU3M73PC3UC3XC3Z73c73eC1o72I72VU2ZU2e72k72rC2y732737U3B73EI3JI3QI3T73YU3bC0001j127h2HI2LC2a72gU2nU2sU2wU2-U3373AC3FC3M73Sa3XD0000001Xf1n11wW2BI2a72fU2d72hD2qU2va2_D35C3DI3L73Qa!20001Oy1aX1l429h2Om2N72SD2bD2la2qa2xD34I3DI3MU!30001MV1SX1eh1vf20S28a2Oa2Xa2fU2pU2yU38C3HD!60001Pf1XN1ju1-p2Em2UU2g72qU30U3C7!80001QN1mf22h2JJ2Zk2kU2xD37I!90001Vf1qK28J2PJ2fJ2sD33C!90001MK1ff21j2Ht2YR2pr30U", "" },
		{ 22, 44, "!90001MK1ff21j2Ht2YR2pr30U!A0001Wf1u12DZ2UR2mr2-U!A0001N41jc24h2OR2ht2zk!B0001bf1_f2JU2aU2sU!B0001Nf1sf2E72SU2h7!C0001b121h2KC2ZC!D0001kf26N2P7!D0001Y11zh2OU!D0001Lh1xN2KU!E0001th2HC!E0001tN2FI!E0001sN2F7!E0001pN2F7!E0001rK2E7!D0001Mc1tf2FC!D0001Pc1w12LU!D0001Qf1v12Ja", "" },
		{ 22, 45, "!D0001Qf1v12Ja!D0001Vf1vf2FD!D0001Rf1qf29C!D0001Pf1jf25m!E0001Zc1tf!F0001Xc!_000!20001Xc!E0001V11ph!E0001Zc1xK!E0001cc20K!D0001Mh1l129N!70001Pf1Yf1Z11k11mf1l11tf2BN2KU!60001K81cc1q120c2A12Ef2Ch2N_2KI2HJ!60001U41uc2Cm2O72XS2Tk2M72II2EY2Dr", "" },
		{ 22, 46, "!60001U41uc2Cm2O72XS2Tk2M72II2EY2Dr!50001R81lN25h2PN2aI2T72MU2FS2Cu2AZ28r!50001O81ic26_2TI2S72DU24_1m11j11kf1mf!50001My1fc2412ON27W1qh1Yc!A0001QK1if1sc1fc1Uc!D0001Lc!_000!_000!_000000000", "" },
		{ 23, 0, "!_000!_000!_000!S0001Mj1K4!E00024h22h23N25W23I20I1iW1Zf1Q81LE!60002kJ2i72hD2ia2mD2jC2JC1zN1kK1cV1QE!50003GY3EU3DD3Ha3Ja3CI2s72aU2QN1wf1lc1Yf!4000", "" },
		{ 23, 1, "3GY3EU3DD3Ha3Ja3CI2s72aU2QN1wf1lc1Yf!40003oJ3lk3k73k73kC3Z_3UK3GS39734S2bj29W1yf1df1R_1NS1LK4TC4UC4SC4TI4dm4a_4Vh4113sS3kU3MU2vu2zS2mh2aW2Uf2Sn5DI5HI5GI5Mm5Ym5c_5aK58z4f14OS41_3fW3eS3mS3kK3i93j963_62_69S6LS6Ym6eW6aN6Az5iz5I14-f4n14fh4jS4qS4y15696__6_S75S7ES7QS7dW7hW7Nz6tz6U16C15w15pz5lN5w16Bn6Mn7wC7_I80C8A78Qk8XS8eS8Zh82z7i17N178z73f6y17A97U97o98kC8qC8rC8zJ9BJ9GS9fp9lj9M19998s18cn8Vz8S18bz8oz94f9ZU9aJ9ZJ9im9wuAE4AZ4Ap4AijATzAH9A719-f9rh9-W9_m9_kAPJARJAWZAeSAkZB3ZBSZBdRBYuBc4BXhBL9B31AxjAfCAaDAVDBDCBNuBSuBXuBWjBqjCC4CNZCRuCauCWZCO4C74BquBYkBBkB6UBXCBgCBvkC2hCYNCsmD2kD9tDFtDJZDCZCzZCjuCSuCDUBwDBakBqkC8JCVuD2NDYSDdkDiUDqtDpZDhZDhZDVZDHZD1uCpUCcDCGkCFtCXtCjtDLZDpkE0CEFkEGkEBuE0uDukDcCDSCDRIDNIDECCmk!3__0DyuECkEGDEBkE5kDmkDWkDIkDIkDJkDMUDOkC_k!5__0EADE6kDlkDUkD9kClDCrkCqUCuaCxUChD!9__0CfUC8DCBDCOUCQDCMCCDD", "" },
		{ 23, 2, "!9__0CfUC8DCBDCOUCQDCMCCDD!C__0BpDBvkBrkBiD!C__0B4UBCkBBkB6k!C__0A_kAoCAfkAXk!C__0AokAdCAWCASU!B__0AtUAdkAWCASkAQD!A__0B2UAlkAYkAUDAPkAMk!A__0BCUAnUAXkASkAMCAHk!9__0BUDBJkAwCAWkARkALUADk!9__0BTDBOUA_kAdUAQUAHDA9k!9__0BFCB5UAnUASUALCACCA4k!8__0AxCArkAkDANDAKUADCA6C9yC!8__0AXkATDAMDAGDADkA9CA5k9qD!8__0AGuADuAAkA7DA5JA0J9vC9eD!8__0A8CA4CA1k9-J9xk9qC9jC9HU!8__0A0C9zk9xJ9uJ9sk9jk9hk9Ek!8__09vC9sk9rJ9oJ9mk9hk9gk9GC", "" },
		{ 23, 3, "!8__09vC9sk9rJ9oJ9mk9hk9gk9GC!8__09ok9nk9kJ9jJ9hk9gk9fk9Fk!8__09kk9hu9fZ9eZ9dJ9dk9aJ9Fa!9__09cZ9aZ9aJ9at9bR9aJ9GU!9__09Yt9YY9XJ9XJ9YY9Zt9Ok!9__09VY!29VJ9WJ9XJ9RU!A__09TR9UZ9UZ9UJ9WJ9XY!B__09SR9Tt9Ut9VJ9WJ!B__09RY9SJ9UC9VC9XU!C__09SJ9UC9XC9Zk!D__09VU9YU9ak!E__09Yk9ak!F__09cC!___0!3__0", "" },
		{ 23, 42, "!___0!___0!___0!-__040I!F__03zU3zD!E__0", "" },
		{ 23, 43, "3zU3zD!E__03wC3wC3xU3wD!C__03tY3ta3ua3ta3ra!B__03rY3rY3ra3qa3pa3n7!A__03oY3pY3pa3oa3na3lU3jD!9__03lJ3mt3ma3la3lD3jD3ha3gD!8__03iD3jJ3ka3jD3jD3hD3gD3fD!8__03eC3gC3h73h73iU3hC3gC3fC3gU!7__03bC3cC3d73e73fU3gU3g73gU3hD3iU!6__03XD3ZU3aU3aU3cU3e73f73g73h73i7!6__03Qa3VD3YD3YD3aa3dU3f73gC3h73hU!6__03MU3RU3VU3XU3YD3bD3eU3f73g73hU3iU!5__03HD3PU3TD3WU3XD3aU3c73f73hD3hU3hU!5__03C73LU3QC3UC3WJ3ZJ3bU3e73hU3iU3hD3iU!4__037I3I73OI3Sm3Va3YJ3aJ3dD3gD3iD3hY3jU!4__033C3DI3LC3P73UD3Xa3aJ3dD3gD3iD3jY3lY3kr!3__030U38I3ID3OD3SU3W73ZU3cJ3fk3iJ3jo3jo3io!3__0", "" },
		{ 23, 44, "30U38I3ID3OD3SU3W73ZU3cJ3fk3iJ3jo3jo3io!3__02-U36C3EU3Ma3RU3U73X73aY3cu3eZ3fR3go3fr3eo!2__02zk34C3BU3ID3PD3T73W73YY3aD3ZY3Zo3aR3aY3ao!2__02sU31739U3GD3OD3T73U73WU3W73UD3Ur3Uo3Wt3Wo!2__02h72u733U3Ea3Ma3SU3TU3TD3RD3PD3Pa3PY3QR3Sr!2__02ZC2pC2_U3AD3KD3PC3RD3Qa3ND3LU3KD3Ka3Mr3OR3Pt__0__02P72h72xD36D3HU3K73N73MU3JU3GU3GU3GJ3Jo3Lo3Mo__0__02OU2gD2ua31D3CD3FU3IU3HU3ED3D73CC3D73GY3Jo3Ko__0__02KU2hD2ta2_a37D3AU3DU3Da3BD39C39C3973DU3Hr3Ir__0__02HC2e72rI2yI33736C3973Aa37D35C35C35738U3CJ3FR__0__02FI2cC2nC2uI2_U32D36C37D33U31730731C33736Y39o__0__02F72b72m72t72z730C33733U2_U2zU2yD2x72z730J31o__0__02F72Y72l72s72yU2_U32C3172yI2vU2tD2rU2s72uJ2vr__0__02E72V72l72sU2xU2z73072_C2vC2rU2qU2na2oa2mY2nt__0__02FC2W72kD2sU2x72xU2z72yC2tC2qU2nD2ja2ha2fY2gY__02gY2LU2YD2kD2tC2wC2xD2wU2wC2r72oU2hD2da2ZD2XY2XY__02YD2Ja2Va2ia2qU2tU2w72wC2uC2p72jU2dD2ZD2WU2TU2TD2TU2VC", "" },
		{ 23, 45, "2Ja2Va2ia2qU2tU2w72wC2uC2p72jU2dD2ZD2WU2TU2TD2TU2VC2FD2Sa2fD2l72oD2r72t72s72nD2ha2aa2XD2TD2QU2PU2PU2QC29C2JC2YC2g72j72mU2pU2oD2jU2da2ZU2VD2Ra2Pa2P72P72QC25m2F72PC2YU2eU2jU2lU2kU2f72bD2XU2TD2Ra2Pa2O72P72QU1tf2BI2MC2TU2ZD2e72gC2em2bI2Y72V72TD2Qa2PU2OC2PU2TU1Xc20f2JC2QC2WD2Z72aC2YI2XC2UC2SI2QU2PC2OI2OC2PU2U70001lc2HW2N72SU2Va2V72UI2TC2RC2QI2PC2OI2OI2OC2Q72X70001mc2EW2K72PD2Ra2SD2RI2Q72PC2O72OD2PI2PI2P72TU2a70001mc2Dm2H72MD2Oa2PD2O72N72M72MD2ND2PD2P72SU2W72f71Xc1wh2DC2IU2M72NU2OU2PC2OU2ND2ND2PD2RU2UU2YU2e72n71ph24C2FU2JU2M72NI2O72OC2P72PD2SD2V72YC2b72gU2n72vU1xK2B72IU2LU2NC2Om2OU2P72PD2TD2XI2c72f72jD2qD2w732D20K2HU2LU2N72OC2P72PD2Q72UU2YI2fI2kC2oU2uU2_C3573CD29N2KD2N72O72P72QD2QD2SD2UU2Z72f72n72uI2-C36U3DU3GD2KU2MU2NU2NU2OU2OD2O72QU2UD2Y72f72o72vI31D3AU3FU3GD2HJ2MU2OU2OU2MU2K72K_2MS2RU2X72fU2oU2wU34D3973E73GD2Dr2JD2OU2LU2G72DN1wc20f2J72RU2bU2kU2sU2_D32U36C387", "" },
		{ 23, 46, "2Dr2JD2OU2LU2G72DN1wc20f2J72RU2bU2kU2sU2_D32U36C38728r2Bm2Ah23h1_h1pf1W11e124N2IU2UU2e72o72wU2zD2-U2-71mf1m11k11ef1cf1Rf0001LZ1gc26N2K72U72c72mC2qa2nD2ja!70001Ro1gc23h2HS2Rm2aI2fD2YD2SD!80001Ny1a11v12512F12JW2D_25h!A0001Q11h11rc1uc1rN1gc!C0001Rj1WZ1V8!_000!_000!g000", "" },
		{ 23, 60, "!_000!_000!_000!_000!W000", "UJ113-lVJ124CKTK124HTUK113RiUL1146i" },
		{ 24, 1, "!G0001LK1a11jf1Zf1Ql1Q41PB1V11ec1P1!60002Sn2Q92On2V92W92Q92L92Eh24K1d1!60003j93n13qn3pn3rz3fN3Cj34R2s420K!60005695D95Ez5C15914UN41j30K2vr2CD!60006Mn6b96Zz6Tz6N15ez4mh3m12rj2CS1Mf!50007o97-z7zN7rW7cC6gh5k_4af3F12Bf1L1!500094f9BW93f8iN8Um7Bz5uN4f13Fz2711Rc!50009_kA7UAAS9o_9KN82n6L94s93O927f1ac!5000AVDATDAWkAAC9Wz8En6nn5En3sn2SN1qW!5000B6UA_kAtkAVk9Zz8G96-95e14Hz2tK2DC1ZJ!4000BakBTCB9kAik9iW8Uz7Cz66N4lf3N12SN1kW!4000CGkBvkBQUAsS9k_8cN7Qz6GW56h3q12of1xN!4000CmkCCkBeUApC9nN8gW7ZN6TW5P_4Hh38N23h!4000C_kCQkBhSAlS9o_8j_7i_6b15PK4Kf3Bh22K1M8!3000ChDC8UBJ_AO_9q_8mW7lW6hh5Yz4N93C122K1SX!3000CDDBhkAq_AFI9o_8jW7hW6hW5a14On3F924h1TV!3000", "" },
		{ 24, 2, "CDDBhkAq_AFI9o_8jW7hW6hW5a14On3F924h1TV!3000BiDBFkAWmAHC9rm8mW7hW6eW5cN4Q93In2691RX!3000B6kAlkAWkAFk9nC8pm7oN6ff5cW4Xh3P92D91Kj!3000AXkAXkAQkAIC9dS8nS7rN6jz5dh4XN3QN2Lf1Pf!3000ASUASUANkAFk9Ym8hI7rI6kW5f_4Z_3VW2P_1Tf!3000AQDAPUAJCABC9SI8bC7oS6j_5cm4cS3c_2Xm1SW!3000AMkALIAFCA5k9NC8YC7km6df5UW4Tm3Zm2U_1Wh!3000AHkAFCA9k9xU9I_8Oh7L96C95I74Km3SW2Zf1mc!3000ADkABk9yD9lU8xN7yf6u15uN4-W40937_2Mh1ff!3000A9k9_D9lD9PU8WN7Xh6P95TN4VK3SN2ja1yW1Lj!3000A4k9pU9aD8_U85z6-n5v14uN3x_39D2JD1Yu!40009yC9hk9Ik8Vh7V96SN5Sp4R_3ZS2jU1w_!50009qD9XD8tm7z_6wh5tf4xK42m3Am2O_1Sf!20001NX1YJ1wW9eD98D8RS7TN6Hf5Kf4RW3Y_2gh1h1!30001TK29W2gW9HU8fD7_m6wf5mf4mW3sW2y91qn!40001tn2dW3IN9Ek8ZU7rC6lf5dz4p_3pW2xf20z1WW1bf1cf1gf1-n2oh3273km9GC8fk7w76-m5z154m4I_3dC33h2ZS2Y_2ch2eN2-13LU3TW49K", "" },
		{ 24, 3, "9GC8fk7w76-m5z154m4I_3dC33h2ZS2Y_2ch2eN2-13LU3TW49K9Fk8mk7-C72S67_5Nm4h_45m3im3am3am3c_3eS3j_41_4HN4wn9Fa8tD8DU7QC6cS6175Tm4-m4em4bm4b_4Wm4ZI4hm4w_5DW5mW9GU8xU8b77sm7CI6jS6LC5zh5bK5Y_5U_5Qm5VS5bS5uS67k6Ou9Ok95U8sD8WC7tC7W778C6uS6af6X_6QW6Om6SS6WS6ok6yY7Cu9RU9FU92D8sD8YU8HD7-k7sU7cS7VS7TS7R47T47Wu7gY7pY80r9XY9Pa9LJ9CD90J8qD8cJ8UJ8ID8Ft8Bk8Du8FZ8Ft8Lt8Wr8aR9WJ9YY9UJ9VJ9RJ9Iu95J90Z8tt8ut8vZ8vZ8tZ8rt8xt8-t93Z9XU9Zk9bU9ck9du9bt9Wt9Qt9JR9HZ9FZ9Du9Du9Cu9Du9Ek9Hk9Zk9cC9ek9eu9fu9et9ct9Xt9Tt9PZ9PZ9OZ9Nt9MJ9Ku9Ik9Lk9ak9dk9fk9gk9gJ9gu9fZ9dt9bR9ZZ9XZ9VZ9RJ9QY9NJ9Mu9LC9ak9ek9hk9hJ9kJ9ju9rZ9yZ9uR9qZ9fZ9dZ9XZ9TJ9PD9Mu9LC9cC9gk9iJ9lJ9mJ9vZAJZAKZACZA4Z9rZ9jJ9eJ9YJ9SU9NU9Kk__0__09kk9mU9pkAAuAdZAoZAeZAXZAMR9yR9iJ9cJ9TD9OU9Kk!4__0ABYAeYA-ZB1ZB7ZA-ZAWY9_R9gt9XD9OU!Y__0", "" },
		{ 24, 41, "!___0!J__060U!D__05q75u75vC!C__05o75l75l75nC!A__05m75n75kD5iD5fU5e7!9__05iD5jU5h75eD5ba5Ua5SU!8__05g75g75eD5aD5Ua5Oa5Ia5Da!7__05ZD5b75a75YD5TD5Kr5DY54J4_o!6__05TC5UU5WU5UU5RD5KU5AY51C4uI4nJ!6__05OC5PC5QU5OD5LU5DU52U4uD4l74dC!5__0!25LC5K75G75C753U4wU4n74e74UD!4__05II5IU5IU5GU5DD58a53D4xD4o74f74W74Ha!4__05F75F75CU59U56D50a4uD4m74cC4S74FU3_C!4__05CD5AD56D53U4-U4sU4kU4c74PD4DU4073nC", "" },
		{ 24, 42, "!4__05CD5AD56D53U4-U4sU4kU4c74PD4DU4073nC!4__058D56D52D4_74vU4mU4e74S74GD4073nU3ZD!3__055754U52U4-74v74oU4f74XU4KD44J3pJ3ZD3KD!3__04-74-I4x74tU4qU4jD4ba4Ta4EY3yY3gt3OJ39J!3__04u74s74p74ok4nJ4hJ4bD4OY47r3pt3Xt3Ft2-R!3__04oU4lk4jt4iR4hR4ct4WR4Io3_r3kJ3TJ3BY2vo!3__04hU4et4dR4cR4bR4XR4Tr4Eo3zY3jJ3QY37Y2qt!3__04bJ4ZY4Xr4WR4VR4SR4Pr4CY3xJ3fD3MD33U2p7!3__04ZU4Wr4Rr4PR4NR4Lt4HJ44k3r73aU3H732I2pC!3__04XJ4TJ4PJ4LJ4HJ4Bk4673zU3k73WU3HC32C2p7!3__04XY4TJ4NJ4Jk4ED48741D3vD3hU3VD3G73072oU!3__04XY4Rt4MJ4HD4BD45D3-a3sD3fD3TU3E72_U2n7!3__04VY4Pt4JY4Ea4A744U3yD3rD3gU3SU3DU2_72nC!3__04SY4MY4IY4EC4BI45U3zU3sD3fU3RU3D72-72nC!3__04OJ4JJ4JY4Ha4ED47a3_a3ta3gU3S73E72_U2oD!3__04KJ4KZ4LY4Ja4Ha4Ba42a3wa3j73U73F731U2oD!3__04Kt4LR4Mt4K74I74GU47U3zD3mD3XU3ID33D2qY", "" },
		{ 24, 43, "!3__04Kt4LR4Mt4K74I74GU47U3zD3mD3XU3ID33D2qY!3__04HY4Jt4LR4K74IU4GU4AU40D3sD3fU3PU39U2sD!3__04DY4GY4IY4Jk4I74HC4CC4573wU3mU3WJ3EJ2zY!3__049Y4CY4EY!24GC4DC48I42C3t73fJ3NJ33r!3__044J47J4AJ4CC!24EC4AI45S3_J3nY3Wt3At!4__043U45C47C4Ak4CC4CJ48t43R3-o3po3bo3Jo!4__03-741743C45C47J47r45R43R3zo3qo3bR3OR!4__03xC3-U3-73_C41k42u40R3_R3vo3nR3dR3OR!5__03wU3xU3xU3yJ3wu3vR3uR3oR3kR3eR3Po!5__03uD3ua3ua3u73sk3qR3oR3lo3hR3bR3No!6__03sa3sa3r73qY3oR3mR3hR3dR3XR3Jo!6__03qD3qD3pY3oY3mt3kt3go3cr3UY3Go!6__03oD3pD3pa3oa3na3lJ3io3aD3SY3Er!6__03mI3nC!23nD3mU3hU3YD3PD3BD!6__03kI3iI3iC3iD3ja3jU3hC3Z73P73D7!6__03hI3eI3dI3dC3eD3fa3f73aC3S73G7!7__03ZC3Y73Y73YU3Za3aD3X73TI3HC", "" },
		{ 24, 44, "!7__03ZC3Y73Y73YU3Za3aD3X73TI3HC!7__03TU3TU3S73SD3Ua3VD3SC3RI3IC!7__03OD3Ma3MU3LU3Oa3PD3PI3PC3J7!7__03IU3GD3FC3E73HD3JD3LD3MD3G7!7__03DU3A73A739U3BD3ED3GD3JD3FU!6__03CU38D36U35U34C36D3Aa3ED3GD3BU!5__03AU38U34D32U30D30C33k36a3Aa3DD3AU!4__039C3873573272_72-U2_C31J35r39Y3CU3AC!3__037C36U35U32730I2-72zU2-k30C33r3Ar3D73CU!2__035J33a33a33D3072zU2za2yD2zR2_R32r37o3Dt3Fk__0__031Y30Y2-a2_a30a2-D2xD2xa2xY2yo2-R31t35o3AR3Bt__0__02yr2wY2wD2yY2zD2xJ2wY2wo2wo2vo2xR2yo31o34J34k__02to2sY2ra2sU2uJ2xY2wt2wo2xo2vo2to2sR2tR2so2wY2vC__02no2nD2nD2nU2qU2sU2vJ2vJ2uo2so2qo2po2oR2nR2nR2m72gY2gr2ga2hD2iC2k72mU2qJ2rJ2qo2pR2mo2lo2hr2hr2fJ2da2YD2aU2cD2eU2gU2i72k72lC2nu2nR2lR2io2er2bY2YU2WU2TD2VC2XC2a72cU2eD2jD2k72mI2nC2mZ2kJ2hr2cY2XU2UU2PU2MU", "" },
		{ 24, 45, "2VC2XC2a72cU2eD2jD2k72mI2nC2mZ2kJ2hr2cY2XU2UU2PU2MU2QC2TC2WC2aC2dD2ha2lD2nC2nC2mJ2jY2fY2YU2TU2O72Km26N2QC2SU2WD2aD2eU2i72mC2oD2oD2lJ2iJ2eD2WU2R72NS20f1if2QU2VU2ZD2da2kU2pC2uC2va2sD2oD2hJ2cJ2W72RS28f1e10002TU2YU2dD2kU2r72xC3173072y72rk2j72bk2Wk2HN1qc1Uc1MX2U72bI2iC2q72-C35738U36C3172sD2jC2ck2St25h1mc1Wh1NV2X72f72nU2yD36U3B73Ek3ER35t2vY2kk2Zt2IR21K1of1XK0002a72jC2tU30D3CU3I73LR3KR3BR2-o2nR2ZR2Lo27S1tf1cf0002f72p72yU36D3IU3Pt3RR3QR3Ho34R2tR2fR2RR2Cm1-W1ff0002n72w733U3ED3O73Ut3VR3UR3Mo3BR2zR2pR2ao2FS1_h1jf1Mj2vU3173BU3K73R73XR3Zo3WR3Qo3Eo32R2uR2kR2TJ24U1lN1OV32D3CD3ID3PD3Xa3Zt3ct3XR3Qo3Eo34R2wY2nD2XU28W1l41PE3CD3JD3Oa3Ua3Zr3ao3Zt3VR3Oo3Co32J2uk2kU2UW27c1l41QX3GD3KD3Oa3Qa3Ua3WU3WJ3QY3Kr38o2-k2rk2dU2Eh1xc1fo1MV3GD3ID3La3La3Na3PC3NI3Ha3EY35Y2wU2jU2LD1yK1gt1OV0003GD3HU3Ha3Ha3HD3GI3EI3Aa39Y30J2sk2VD27D1kr1SV00000038737C35a35D35D34D33U32U3072uC2q72WC27D1lx1QX000000", "" },
		{ 24, 46, "38737C35a35D35D34D33U32U3072uC2q72WC27D1lx1QX0000002-72w72vD2uD2uD2tD2sD2qU2pD2ok2lk2X72871mx1RX0000002ja2fD2cD2gD2gD2cD2YD2YD2Wa2Xu2YJ2LU22_1oK1Sy0000002SD2KD2J72N_2N_2I72DD2DD2ED2Eu2Jm2Bh20c1nf1Tf00000025h1x11s11s11u11p11mf1mf1nf1sf1wf1sf1k11b1!20001gc1Rc1M11N11M1!30001Oc1Xf1Tf1Oc!_000!_000!-000", "" },
		{ 24, 61, "!_000!_000!_000!_000!W000", "Q4214FlQ5213aiQ6214Hv" },
		{ 25, 1, "!_000!_000!_000!x0001Y11wc1yn!D0001m12GK2fk!D0001nc2MK2mK", "" },
		{ 25, 2, "!D0001nc2MK2mK!D0001qc2OK3OK!D0001mW2e_3a1!D0001xm2nK3wz!70001Yc1dc2812Bf2412D92l93O94cf!60001d11x12Lz2_134z3K93Z942n4if5TW!50001Y11v12M939z3-K4IS4Z_4v15In5t96Uf!40001Mf1q12Nn3G944z4qh5CN5nz6Q96an7Bh7W7!40001d129f3Cf48W4v_5g16Y97M97if7mN85m8Mm!30001Zh2FW2zK3yp4a75Nh6a97Wn8Kz8lW8hm8sm95k!20001ck2EN2zN3lW4RS5CW6617Hh8A_8oC9Nk9Rk9bU9nU0001X_21m2Sm2xW3kN4Rm57C5jW6gW7V78KC8-C9hk9ykABUAMU1wW2MW2rm3Gm3iW4ON54m5im6LC6xS7pS8WC9FC9-UAXkAnUB1U2gW38K3iW43W4Zf5Mm5rm6TC6u77ZS8G78sI9eUADDAquBFkBTJ3IN3-f4ah5395rK63C6dS72D7RU8678ak9BD9oDARJB3ZBVtBhR3km4cm5KI64f6bU6sC7E77c77-78S78uk9RZ9_ZARZAqtB7tBER49K53W5s16nz7B77aC80I8LI8aC8vk9Ck9eZA1tA8ZARZAmtAqY", "" },
		{ 25, 3, "49K53W5s16nz7B77aC80I8LI8aC8vk9Ck9eZA1tA8ZARZAmtAqY4wn5jW6RW7Nm7qC8AC8Y78k78wk9Ek9Wk9kt9qt9vRA5tARtAXt5mW6FS71_7dI87C8SC8q791k9Dk9Vk9dU9hZ9mt9qR9sRA5RABt6Ou6pu7IC7vC8M78l795k9Jk9PJ9UJ9au9fZ9it9kR9mR9pt9sZ7Cu7VY7vk8Ou8ek8_J9HZ9Mu9PJ9SZ9XZ9cZ9fZ9gZ9jZ9lZ__080r8Cr8RJ8fJ8sJ98t9HZ9LZ9OZ9St9VZ9ZZ9cZ9eZ9gZ__0__08aR8hZ8oD90k95t9IZ9KZ9Nt9PR9RZ9UZ9Xt9aZ!3__093Z96Z9DC9Ck9Kt9LZ9OR9PR9PR9Qt9SZ9Wt!4__09Hk9KC9Kk9LJ9MR9MR9Nt9NR9OR9PZ!6__09Lk9KC9Ku9Ku9Kt9LR9LZ9Lt9Lt!7__09LC9KC9Jk!49JZ!8__09LC9KC9Ik9Ik9IJ9HJ9HZ!9__09Kk9Ik9ID9ID9GD!B__09Kk9IU9ID!___0__0", "" },
		{ 25, 40, "!___0!J__07MC!F__06-C!E__06a76bC!E__06FU6HU!E__067U637!D__061760D5zC!D__05_D5yU5v7!D__05_D5yU5s7!D__05_75wk5rJ!D__06275xk5sJ!D__068U6175tu!D__06Ck64u5vt!B__06K76L76FC66k5vR", "" },
		{ 25, 41, "!B__06K76L76FC66k5vR!A__06JU6M76LU6BD60Y5ot!9__06BU6HU6KU6BD61J5tJ5hJ!3__05y75vI5yC5-C61U65U6AU6DU6C760D5rU5eC5SI60U5_U5-U5vD5sI5oI5qC5vC5xU60a64D6875_U5nU5aU5NU5C75vC5uC5sC5n75kU5i75i75n75s75wa5_D61U5qU5d75QU58D4xC5nC5m75jC5eI5Ya5Va5Va5ca5kD5rU5v75qU5iU5W75BD4uD4i75e75d75aC5RC5LD5JD5Ha5OD5WD5eD5jD5fD5YD5JD4za4eD4RD5SU5QD5H75CU58D56D55a5Aa5ID5OD5UD5PD5IU55D4nU4TU4Ha5Da57D53U4_U4xD4vD4wa4-a52a57U5ED59D50J4tk4Y74G73xU4_o4vk4q74ka4ha4fD4cD4ga4na4qJ4tY4oY4kY4aC4IC41C3j74nJ4fU4Za4Va4Ra4NU4JU4NU4Sa4Vt4Wt4VY4VY4J745C3r73UD4dC4SD4LD4FD49U43C3_C42C45J46t48t47R46t3yJ3lJ3bY3Fa4UD4Fa47D3zD3rC3lI3gC3h73jY3ko3kt3jo3it3XJ3Qu3IJ2-C4Ha41D3rD3hU3W73QC3JU3JD3JY3Lr3Lr3Lo3Lt3Eu37u32k2lU3_C3mC3dD3OU3C736D31a31Y31R31R31t31o2_r2yk2v72r72b73nC3ZC3K73572xU2sD2kY2lJ2lt2iR2e42dj2bY2a72c72eC2WC", "" },
		{ 25, 42, "3nC3ZC3K73572xU2sD2kY2lJ2lt2iR2e42dj2bY2a72c72eC2WC3ZD3JD34C2vC2nU2VY2Ok2KJ2Gt2D42A12A129u2972A_2Bh2A73KD35U2vk2kk2Rr24j1yN1sN1oZ1jj1gh1fK1ij1kW1mf1of1oh39J2ut2kJ2Nu2141n11df1YK1S81MX1MV1OV1QX1Ty1Vf1Xf1V12-R2kt2PJ1_Z1kf1V1!A0002vo2gR2Jr1q41ZV!B0002qt2dR2G41mf1SV!B0002p72bJ2EN1gf1ME!B0002pC2bJ2BC1gh1OV!B0002p72bD29U1gu1QE!B0002oU2b72Bk1fK1OE!B0002n72aC2Bh1f11OE!B0002nC2bC2A71gN1MX!B0002nC2bC2AK1hc!C0002oD2aD2AS1hh!C0002oD2aD2Bm1gW!C0002qY2cY2Gj1mf1Py!B000", "" },
		{ 25, 43, "2qY2cY2Gj1mf1Py!B0002sD2eY2It1tN1ZX1OE!A0002zY2ir2MR20R1j81XV!A00033r2oo2Zo2ER1ph1Xy1MV!90003At2uo2go2So25N1Zh1Mj!90003Jo2_R2mR2XR2LR21h1fc1a11Vf!70003OR37R2sR2dR2QR2Ko25K1vc1pf1Sf!60003OR39o2xo2ho2Ut2OY2HJ27_1lf1QK!60003Po3Ao2xo2io2VY2LD2EC1vh1UN1KX!60003No39r2vU2gJ2VD2LD2A_1gf1O8!70003Jo34R2sJ2eu2TD2ID25_1ef!80003Go32Y2qJ2cJ2PJ2FD23_1cf!80003Er30U2p72cY2PY2FJ20K1bf!80003BD2zU2nk2ak2OY2GJ1_h1a11KX!70003D72-U2mY2ZY2Or2Gr1_h1c11My!70003G732U2qD2bD2Pt2Ft25j1k11Kj!70003HC36C2uD2ga2Tt2Jt29t1zj1ZK!7000", "" },
		{ 25, 44, "3HC36C2uD2ga2Tt2Jt29t1zj1ZK!70003IC3A730C2mU2at2Ot2Et24R1uj1U8!60003J73B73372pC2eJ2TJ2Hu28h1_h1ht!60003G73A733U2t72h72XJ2LJ2Bu22h1hc!60003FU39733U2vU2k72aJ2QJ2FU24S1gc!60003BU37U33C2vC2mU2da2SU2GU21U1gK!60003AU38U3372w72mU2eD2SU2ED1_D1gr!60003AC39U36U2yD2pU2gD2Ua2Ga22a1hh!60003CU3FU39U2_U2r72iU2XD2Ia24D1ic!60003Fk3Hk3BU3272t72i72ZU2LC26W1kc!60003Bt3DJ3AD35U2w72i72YU2NU26h1jc!600034k34733I2_C2w72h72YU2OU26h1i1!60002vC2v72tI2qC2iU2fD2bD2TU27f1g1!60002m72lU2kD2ga2fD2eU2ba2Rk2711h1!60002da2ca2ba2Sa2Oa2TD2Ra2OD29f1gf!60002TD2UD2Oa2Da27a2Ca2GS2FN23f1bf!60002MU2JD2Aa20S1ph1rf1tf1rf1kf1Mh!6000", "" },
		{ 25, 45, "2MU2JD2Aa20S1ph1rf1tf1rf1kf1Mh!600026N28m1yK1gc1V11Sf1Uf1S11Of!70001if1i11cf!U0001MX!F0001NV!_000!20001Mj!F0001OV!F0001PE!F0001QX!F0001MV!_000!2000", "" },
		{ 26, 1, "!n0001PR!B0001Sc1Xf1V41Zr1qc!A0001Y11zh28m28N2E92jh!40001SE1Wr1Yf1fc1i11l12512-h38h3B13ON3ea!40001ct1-C26m2CN2Gj2Rz3Cn3vu41r4ES4Sm4ZN!400020f2cm2nf3Aj3K13n94OS4TJ4hm54_5ON5Zn!30001a12Qf3DK3rf4Cl4YK4yh59f5O95h160f6R96hn!30001h12Z_3Ut4CN5445of6V16in6xn7D17Uz7an7vn!30001k_2dS3XN4q96Af7B182z8E98Mn8fz8k18n195f!300022W2-m3rh5B96oz7x995f9RN9lf9sh9t_9umADm!20001kh2ZN3RK4J16017L98g99y1AYhB6zBKzB2fAtmA_I0000001s12Sh3H94Fz5I16vj7s99D9AW1BRZC94CXmC0DBXuBQI1yn2Jn2rK3RN4Cz5Ff6L17Z48P99czAj1BnZCUSD1kCSJC3uBqS2fk30j3p44Pj5716H17NN80j8rnA0nB7zC1mCwSDIkC-uCdSCIS2mK3-K4fN5Q16S17O98EN8tN9j1AUjB84C1WD4jDXUDOUDHkC_m", "" },
		{ 26, 2, "2mK3-K4fN5Q16S17O98EN8tN9j1AUjB84C1WD4jDXUDOUDHkC_m3OK4R45Fj6Dh77j84l8-Z9b4A6ZAdZB6NC5fD9NDVDDQUDQkDPk3a14l45bz6lh7mj8jK9VZAC4ApZBH4BxhCzNDOUDMkDJkDKUDJk3wz51h65n7Mh8Ih9LlA84At4BW4C44Cm_D3kDHkDGCDEkDDUDDU4cf5bz6i97vh8u49ltAStBDRByZCSuClkCrCD3CD2kD1kD7UD8D5TW6F17In8Oh9Ct9ttAdZBHZC2ZCSkCmJCpUCrkCoUCmCCsI__06Uf70f7-z8su9SRA2tAG4AsjBbjCBZCUZCXDCXUCbkCbD__0__07W77wh8nu9CJ9ktA0tAItAO4AwjBc4C7JCBDCDkCIC!2__08Mm8gu97J9dk9sJA6JALtARtAbZBH4BrZBwkB-k!3__095k9Lk9ju9zkA7JAMtAatAiZB5ZBctBeZBlu!4__09nU9xkA7uAEuAQtAgtAvZB6ZBMtBMtBQuBXu!4__0AMUAYJAlZAtZB0tBDZBJZBPZBNZBKtBIk!5__0B1UBDJBKJBSJBZZBdZBjZBWZBRZBFJBCk!5__0BTJBiJBnDBoDBouBwJBmkBXkBHCA_C!6__0BhRBrJBwkBwkBvJBlDBWkBFkAzC!7__0BERBPuBTSBWCBXkBOUBECAxC!8__0AqYAwZA_uB4CB2UB3DAsC!9__0", "" },
		{ 26, 3, "AqYAwZA_uB4CB2UB3DAsC!9__0AXtAVJAZuAfkAhk!B__0ABtADuADC!D__09sZ!___0!___0!___0!i__0", "" },
		{ 26, 39, "!___0!r__0O3i!D__0MYBMOdMcd!B__0KO9KOiKUyKTlKc1!A__0Hp9HpnHsdHvKHu1Hrz!9__0FM1FLzFG9FIfFJ9FGzFIz!7__0DCzDCzDC1DDfDGzDGnDEnDBzCvz!6__0BghBYzBQzBNzBJzBH9BInBDnBG9BIn!5__0AZNAW9AO9AE9A6zA1n9tn9y99_99zn9xn!4__09am9Pf9H99En9398wf8uh8yW8rN8nf8hz8an!3__097C8-U8na8aa8SU8RU8WD8Oa8H789783C7va7fU!2__08fU8WU8NU8GD8CD87D84D87D7za7d77VC7QC7DU6vC", "" },
		{ 26, 40, "!2__08fU8WU8NU8GD8CD87D84D87D7za7d77VC7QC7DU6vC__0__08PD8Ia8AD8077vC7rC7n77iU7jU7PC7CI75I6qC6ZU6FD__088D84a7ya7qD7gC7YC7TC7NC7JC7C76_I6nC6S76C75s75WU__07nD7ia7aa7T77K77Bk76k6zk6vI6jI6UC68D5nU5YU5ED4uD7MC7OD7ID7H77C773k6wu6qJ6bk6RI6AI5xU5UD59D4ta4ba4FD6-C7076-C6zC6wk6oJ6et6Rt6CJ5xC5iC5GD4qD4Ya4Fa3ya3iU6bC6dC6bk6at6Xt6Pt6IR65R5pt5aY55D4c74I741a3gD3Oa34D6HU6JD6JY6IY6Ft67R5_R5nR5UR50t4WY49C3qC3UU37U2ta2dS63765U65Y64Y61t5vR5qo5aR5CR4iR4Hr3vI3XC3B72qa2aU2Fh5zC5u75tJ5sY5qR5lo5go5MR4xo4To41o3e73I72uU2YU2Af1of5v75q75ou5lJ5fo5ao5RR57R4io4Fo3pr3SU2_D2bC21f1gc0005s75mk5hY5aY5Uo5MR5DR4to4Vo43o3er39D2eD2111Uf0000005rJ5kt5ct5Tt5Jt59t4_t4hR4Ko3to3TY31r2YD1of!20005sJ5lt5bJ5P75Dt52D4pJ4WJ4Br3nJ3RD2zY2UD1nh!20005tu5jJ5V75J756J4vD4fD4OD43U3jU3LD2vD2RD1sh!20005vt5hu5Uu5GU5274sD4dD4JU3-73g73I72wD2Vk1wc1Lf0000005vR5gJ5SD5ED5174rU4bD4HD3yD3fU3KU2-U2bU24h1O1000000", "" },
		{ 26, 41, "5vR5gJ5SD5ED5174rU4bD4HD3yD3fU3KU2-U2bU24h1O10000005ot5cU5O75C751a4ra4dD4JD3_D3jU3OU32D2iD2IU1gh0000005hJ5WJ5K75BC51D4rD4dU4MU42D3mD3UU38D2mD2MD1yC1Wt0005SI5I75BC55C4_74oU4eC4OU47D3sD3ZD3FU2xk2Zk2AC1wW1V15C752U4xI4vI4sC4jC4aC4PC4BU40U3ma3UU3Ck2su2TC2D71yK4xC4n74iC4hI4cC4SC4JI4AC44D3vD3mU3cY3RJ35k2mC2VJ2Ju4i74V74QI4LI4DI45C3zC3xC3sD3lU3fU3XJ3VJ3OJ31C2n72bJ4RD4EU45C3-C3sC3jC3fD3dU3Y73T73NJ3PR3St3SY3KJ3372t74Ha3yU3n73cC3SC3LU3GD3ED3973472-J31r38R3HR3MY3ED3373xU3dU3QU3FD34D2zU2tU2qU2mU2gJ2aJ2fo2pr2ut35t3FJ38D3j73ND3Aa2zD2oU2gU2YC2UC2OC2KJ2012MN2Xr2ZY2eJ2rJ2_J3UD37D2uD2gU2VU2MU2EI27m22I1kK1Rc1tc2E42HY2JY2NJ2aY3Fa2tU2e72T72KD21W1of1fh1co0000001Q11pc1vc1wc2012CJ2-C2cC2SC2IC21K1fc!50001Rc1Wc1Vc1bc1oc2lU2X72MU27N1lc1Lf!90001Pj2b72SC2Hm1tf1X1!B0002WC2OC23h1gf1LZ!B000", "" },
		{ 26, 42, "2WC2OC23h1gf1LZ!B0002A726W1pf1Wf!C0001oh1of1b11Mf!C0001V11U1!l0001Oc!E0001Xc1oc!D0001Rc1nc1-c!E0001Uc1dc!F0001LZ!_000!s000", "" },
		{ 26, 43, "!_0000000001NV1PX!E0001dX1lR!D0001QX1lK1vc!D0001PK1m121f!D0001Oc1n12AD!D0001M41lc2Dh!D0001N81lm2Bm!D0001Mr1kh2C7!D0001Lr1jN2CW!D0001MZ1kK2CC!D0001Nt1k12CN!D0001Ny1kf2BD!D0001P81jN26h!D0001OV1k127N", "" },
		{ 26, 44, "!D0001OV1k127N!D0001RE1mK28k!D0001TE1oJ26D!D0001UX1oj25N!D0001SE1mW24m!D0001QE1mh22h!D0001RV1kh22h!D0001RX1jK24I!D0001OX1ih25K!D0001Ny1jW27U!D0001My1j129U!D0001Ly1k12BN!D0001My1if2Ah!D0001N81i125f!D0001OX1ih25m!D0001PV1ih23h!D0001PX1jK23j", "" },
		{ 26, 45, "!D0001PX1jK23j!D0001QX1jj25R!D0001QX1kZ27o!D0001PV1jh264!D0001PX1ij244!D0001My1g123N!D0001Lo1a11y1!E0001Vh1kf!E0001Sj1df!F0001MK!_000!s000", "" },
		{ 27, 1, "!I0001Mt1Pr1L4!B0001PR1h11nW1yW1hh1d11Mc!40001Qh1Z11j92290001qc2CW2RI2im2KK20h1uc1f11Xf1Rh1R61Z11oc20z2e93E90002jh2z73FC3UC3Lf2nz2L92D92Fn2Jn2Mn2Yz2nz3D13l14Gz0003ea3t744D45744C3zh3R93T93Wn3bn3en3m93_94Tz5790000004ZN4h14n94u94t14hf4bz4en4mz4rz4w957n5Oz5uz6R96on76n5Zn5y962z68z5-z5sz5tn5yn6396En6Nn6gz6oz7Sz87989n8Dn6hn7997Hf7J97Cn79n7Dn7K97Tz7fz7pz89f8T997n9fh9fN9Um7vn8Mz8Xz8Zn8Xn8Un8X98y18vz8tz9919O99anAD1ARCAACA3U95f9Yh9of9in9mn9in9-1AX1AYfAHhAJfAW1AifA-IB4CAqIAaCADmARCAakAiCAoNB11BVfBwNBt_BZmBQ_BdmBhUBYkBWIBQCB7CA_IA_uBCuBU4BojCCWCSSCjCCokCcSCQCCTUCUUCPkC0CBkCBKIBQIBTuBjuC6uCSuCZZCWJCiUCsDCnUCmDCsDCyDD5CCjCCJUBxSBqSBzuCKZChuD0JC-uCguCiUCsDCuUCrDCyDDKkDQCDGCCyJCeJCISCXJCvJDHJDRYDMJD4uCoJCrDCvDCxDDHkDhkDhtDVtDJuCzuC_mD6kDWkDaUDXDDPUD6kCokCdUCqUCykDICDdCDlkDbtDUCDFu", "" },
		{ 27, 2, "C_mD6kDWkDaUDXDDPUD6kCokCdUCqUCykDICDdCDlkDbtDUCDFuDPkDRkDVCDXkDRkDGCCykCfkCNkCRDCjDD4kDVCDhkDhJDaCDWCDJkDLkDPkDTkDMCD4CCokCRUCGkCGkCPDCnkDIJDWtDYZDYkDTkDDU!6__0C6CC8CCCkCXUD0JDKZDLJDIkDEkD8D!8__0BxkCBJCfYD1JDAuD6kC_k!___0!___0!___0!B__0", "" },
		{ 27, 3, "!___0!___0!6__09lu!F__09jt!E__09it9fu!E__09ek9bk!D__09bC9Zk9WC!D__09Wk9TC9Sk!C__09Wk9Sk9Pk9Nk!C__09Sk9Ok9MU9KU!C__09Qk9NU9KD9IU!C__09Pk9LU9Ik9Gk", "" },
		{ 27, 4, "!C__09Pk9LU9Ik9Gk!C__09Ou9Lu9IC9Ek!C__09Nu9Ku9Gk9Ck!C__09Nu9Jk9Ek9Ak!C__09MZ9Ik9Dk99U!C__09NZ9Ik9Ek9Ak!C__09Wu9Ru9NC9HC!C__09iu9bJ9VC9RC!C__09uJ9mt9fk9ak!C__0A6J9zJ9rk9jU!C__0ALkADDA5k9zU!C__0AaCATUALkAEC!C__0AoCAikAaCAUI!C__0B9kB6kB6CB9I!C__0BtmBvmBw_Bzh!C__0CzhCu_CxND2n!C__0E81DxfD-9EHn", "" },
		{ 27, 5, "!C__0E81DxfD-9EHn!C__0Fc1FO1FPnFW9!C__0HBfG_1H09HAz!C__0IVWIQ_IOjIP4!C__0J91IPNIMJICu!C__0J7zILzHojHi4!D__0HD1GijGf4!D__0FwfFg4Fd4!E__0EZjEfj!E__0DeSDfm!F__0D2k!___0!b__0", "" },
		{ 27, 17, "!___0!___0!___0!A__06XI!E__06ND6SI!D__06GD6Ia6Qa!C__060D65a6AD6AD!C__05ua5ya5_U5_I!B__05gC5iD5ka5na5oC", "" },
		{ 27, 18, "!B__05gC5iD5ka5na5oC!B__05VC5WU5XD5Za5bD!A__05QD5QD5PD5OD5Oa5QD!A__05QD5ND5LY5Kr5Kr5KD!A__05OD5L75JC5IC5IY5It!9__05SD5PD5M75II5GI5Gr5Et!9__05WU5RU5NJ5JJ5FJ5Do5AR!9__05W75SJ5Nr5Jo5GR5Do58o!9__05Wk5RJ5Nr5JR5HR5DR58R!9__05W75S75OU5Lt5JR5Fr59R!9__05W75T75QU5NU5LJ5HJ5Bk!9__05Y75Vk5SJ5QD5OU5K75EC!9__05a75XI5VD5Ta5RD5O75HC!9__05bY5aJ5YD5Wa5VD5SD5OC!9__05eY5cY5dY5eY5cD5ba5YD!9__05hY5iU5kY5kY5kD5jD5iD!A__05nk5r75rU5t75u75sD", "" },
		{ 27, 19, "!A__05nk5r75rU5t75u75sD!A__05uk5yk5-762763U617!A__05zJ60k6576BC6BU6F7!B__068k6E76JD6RD6V7!B__06HU6Pa6Xa6fa6jU!C__06ca6la6sD6t7!C__06m76tC6zD6-U!C__06nC6vC6_D73U!D__06wD71U76D!D__06ra6za73D!E__06ta6_a!F__06pa!F__06ba!___0!3__0", "" },
		{ 27, 38, "!___0!___0!v__0SeT!D__0WHyTWTPad!C__0TbyShTQbdNTd!B__0SadRpdQwdObdLvl!A__0SQRREBQNdOydMpiLVz!9__0SVdRDTPwTOXdNBdLg9K9n!8__0SzBRNTPwyOITMvTLaBK2nIY9", "" },
		{ 27, 39, "!8__0SzBRNTPwyOITMvTLaBK2nIY9!6__0WPBUWdS3BQDdOddMviLPKJpKIG9Gt9!5__0X4BYdlX9BSsBPIBNddLXKJyzI81GczF1z!4__0S2-T-BXU6VaBQgdOJBMCTKAhIFfGVzEh9D29!2__0QpmQwSRECS7BVoBU1BPIdNOdL4fIkzGo1Ej9CynBL9__0__0PfpPkpPwpQ9lQc4TtdUidP_dMy6JphHS9FM9DB9BM99wzO3iOBdOUBObiOfKOvlPOhRLBUQBS4BNKdIPiFi9DZ9BVz9wz8knMcdM-TNETNT6NRzNbhO91PiBTNdQwBJmBGjKDv1C4zAAz8Z97onKc1KdnKp1L11LJ9LYzLmzMq6PedOFdL2dGOdBfK9qz8N17W96p9HrzHunHznI0zIC9IL9IE9I8zJ4BKRBH7BCHi9MK86174z6NK5w4FIzFO9FS9FTzFV9FXzFU9FL9F9lHOBFvdBbi8016sn5-N5Ym54jCvzCuzCt1Cw1CuzCx1Ct9CU9CbKFEBEDdBbB6zf5tf5A_4jK3w9BInBEnB9nAv9Ag9APzAG99ln9gfCeBDaBBhB61l4__4JN3Zh2xf9xn9rn9en9Ln93n8q98bn8B97zh9fBC3BBOB55p4Gh3Nf2hh23c8an8N985f7uK7kN7ZW7HN6sN6i69OBBAiAKi4J63J92bc1zc1Oc7fU7RU7IU6z76pC6bm6L_5x_5WW5si7HB8xB4Di2Ec1xc1Mc0006vC6dU6LS62C5qm5e_5M_4yW4XN4Kl5wi88B4Li1gN!2000", "" },
		{ 27, 40, "6vC6dU6LS62C5qm5e_5M_4yW4XN4Kl5wi88B4Li1gN!20006FD5sU5R755S4tI4hI4US4773uU3hp54B8F-6TB2JB!20005WU5AU4hI4M748U3_D3pD3ZD3Om2jn2pi80k7uU1uB!20004uD4R740C3eC3WC3KW37S3572i11v92aB6h-6gB!30004FD3v73O732I2rh2D91_N2111Zh1M80003DB6PB3hB!20003iU3J72r72Lh1mc1NB1O81TX1LV0000003Xi7O-5v-!200034D2hU2CI1gN!60003ui4XB1kB!20002dS2Cc1fc!D0002Fh1qc!E0001of1Q1!_000!_000!5000", "" },
		{ 27, 41, "!o0001V1!F0001yK1Yc!E0002Ju1vh1Vf!D0002bJ2Ea1pW1QN!C0002t72ba2Aa1jm1SX!B0003372uk2bk2871hh1O8!A00038D2_U2sJ2hJ2Af1d1!90001L42_J2_C2uY2mJ2M_1kc!80001OE1X42aY2jJ2pJ2lJ2Jm1kW!70001TV1bE1j42CJ2Ma2VY2Wu2011Wf!60001S81gK1oN1vS1oc1_S27Y2Em1mf1Tf!50001Qt1hf2212Eh2K71Pj1bZ1k41nh1e11Of!30001P11Wc1nW24C2P_2g_2j7!80001Mf1e11qf2EN2aC2nC2r72xD!80001Y11tN2FS2eS2oa2vD33I3A7", "" },
		{ 27, 42, "!80001Y11tN2FS2eS2oa2vD33I3A7!80001Z123_2Sa2jY2ta30k3CI3MJ!80001j12FW2aY2mY2wJ3AJ3LJ3VJ!50001Mc1Tc1cc22c2Rm2eU2qJ32J3EY3OY3Yr!40001Xf1lc1rc1zf2Ik2UD2hJ2ut37Y3Hr3Qr3Yo1Oc1Vf1Pf0001X11zh28m2C72I72Q72ZU2nt2-Y3AY3Kt3SR3bt1oc1wf1rf1rf21N2IC2PD2VD2aU2j72ok30J38D3GY3Ot3Wt3cJ1-c2HN2H72H72K72RI2aa2ia2qU2yU33U3BU3FD3LU3TC3ZC3gC1dc1xc2Gh2OC2SI2aI2ia2r730737D3FD3LU3PD3X73YC3e73j71LZ1bf1y12IN2ZC2jI2rU30U3BD3LD3UU3YU3eU3d73cU3gD3lD0001Ny1hh21_2WU2hU2uD33a3DD3QC3b73fC3i73hU3fU3jD3lD0000001Ty1lS2EU2dU2qU31D3D73R73e73i73m73k73iU3jD3jD0000001OE1cN20c2Sm2kD2y73AI3P73dU3fU3gU3iC3hC3g73f7!20001Yj1sc2F72ZD2s735C3KC3ZC3cI3dI3dC3cC3b73aC!20001TZ1mc2572S72nD2_U3F73T73YI3ZI3ZC3YC3WC!30001O41h125m2SU2lU2-D3BD3O73VC3VI3VC3UC3SC!30001O41m127m2QU2kD2yU39D3MD3RU3SU3RU3Q73PU000", "" },
		{ 27, 43, "!20001O41m127m2QU2kD2yU39D3MD3RU3SU3RU3Q73PU!30001f41-_2EC2WD2na2zU36D3JD3ND3OU3OU3ND!30001aV1tm25C2L72b72n72-C37U3FD3ID3KD3LD3LD0000001PX1XX1th1_N2F72Sa2eC2rI2_m3673DD3ED3GD3HD3HU3ID3JD1lR1tj1_h28_2KD2WD2hI2sI2_m35I3BD3CD3DD3ED3FD3GD3HD1vc24N2DI2I72VD2da2lU2wC2_I35C39D39D3AC3CU3DU3FU3GD21f2KW2QC2U72ca2ha2q72wC30m35I38U38U38C3AC3BU3D73FD2AD2SD2Y72cU2hU2lD2s72y731C36u38k38U38C39I3A73C73E72Dh2WU2bC2h72mD2sa2yU30D33k36u37u37u38C39C3BC3D73F72Bm2ZD2eD2kC2s72yU32D33D34J35t36t37Y38Y3AU3CU3FU3GU2C72aa2gI2oI2vC2_C32U34U34J34t35R37t38Y3AD3Da3GU3HU2CW2bC2jm2qI2xC30C33C35C35C35735k37J38J3BD3FD3IU__02CC2ZI2hm2oI2x731C34C36C36I36736k37k39k3D73GC3JC__02CN2VC2eI2mC2v731C35C37C38I37I36k38k3AU3E73H7__0__02BD2VU2dU2kC2t72_U35738739D38U37U39J3Ca3Ga3Ja__0__026h2UC2cU2k72sC2-733C37C39I38C39D3CD3Fa3ID3M7__0__027N2SD2c72k72sU2-734I3973CI3B73DD3FD3HD3LJ3O7__0__0", "" },
		{ 27, 44, "27N2SD2c72k72sU2-734I3973CI3B73DD3FD3HD3LJ3O7__0__028k2QD2b72j72sU2_U36C3A73EI3FD3Ha3KD3LD3OD3QU__0__026D2NU2cC2jC2sU30U37U3CU3GD3Ja3Ma3ND3OD3QC3SI__0__025N2O72b72jI2sC30C39D3EU3Ka3Ma3PD3RU3TU3TU3TC__0__024m2OI2bD2iU2sU3073973F73MD3QD3T73W73Y73ZU3WU__0__022h2M72bU2jU2tU30C3973GD3OU3RI3UI3XI3aI3dI3b7__0__022h2MW2cU2kU2tC2_C38U3Ga3N73RC3UC3YC!23eC__0__024I2OI2c72k72t72_C37U3Ea3L73PU3S73X73d73d73e7__0__025K2RI2cC2iU2sD2-736D3DD3JC3M73QC3WC3b73c73j7__0__027U2U72bD2hU2rI2-734a3Aa3H73LU3OU3UU3a73fC3k7__0__029U2SC2aU2hD2qU2z733a39a3FC3LU3O73UD3a73f73m7__0__02BN2Q72Y72hC2qC2za34a39a3F73K73OU3U73aU3gD3nU__0__02Ah2QU2Y72gI2pD2-a35a3EU3JU3NU3QD3W73cU3jC3pI__0__025f2R72Y72gU2qD30U39C3HC3M73OC3S73YU3eC3k73r700000025m2Q72Y72gU2r731C39I3HI3N73QI3V73a73fC3l73sC00000023h2QZ2Yt2gJ2sD3173AI3II3OC3SI3XC3cC3hC3mC3tC00000023j2RR2ZR2it2sD30U38U3FU3M73QU3VU3ca3ha3nD3u73_U44Y", "" },
		{ 27, 45, "23j2RR2ZR2it2sD30U38U3FU3M73QU3VU3ca3ha3nD3u73_U44Y25R2SR2aR2jR2sU2_736U3DU3J73M73QU3YU3ga3na3vD40745J27o2So2bo2kR2rR2yJ32D37U3DU3I73L73UD3eD3nU3vU4074672642To2cR2kR2qo2wr2_D31U34D3CU3HU3RU3cD3mD3vU3_U4672442Ro2ao2ho2nt2oJ2sC2wI2zU35D3DD3Oa3ZD3jD3s73zC45723N2Qo2Vo2Zo2dR2eJ2h72nC2s72_D36U3KD3WD3fU3oU3u73zC1y12LN2Uo2Uo2Ur2WY2Z72f72kk2uU31U3EU3SD3cU3lU3q73u71kf1-f2BY27a2AD2PD2SU2Z72ek2rJ2-D39D3Ma3Xa3eU3lU3rU1df1of1qf1jN1om26_2LS2S72Y72kJ2yU36U3Ha3Sa3Ya3f73l71MK1Vf1Uf1S81Wo1kh21h2Lm2SC2ea2sa34U3FD3Ma3Sa3YI3dC!40001M41gf28h2N72aD2na2-U3BU3Ia3Ma3RI3VI!50001QN1tc2H72W72kU2wD36D3DD3GD3HD3KC!50001QX1pW2AU2S72j72sU2_734U37D38a38U!50001PX1ph23m2MI2b72f72mU2rC2wU2zU2zU!50001MK1qc2412F_2UU2VU2YD2cD2hU2iU2l7!60001h11-129f2GN2HN2GN2GK2MW2PC2RC!70001Y11ef1nf1pf1pc1mc1mc1uh1xm", "" },
		{ 28, 1, "!50001Pc1R1!A0001Nf1Oh1ON1eh1kc1kc1dc1Sf1Kr!60002IW2Uh2UK2QN2K12F92C12Bh2B_1-h!60003dW3ah3cf3d13cf3X13P13J13Df2uW28K1PW!40004on4ln4qf4ph4lN4i_4ZK4Hf3w_3b733_2IW1vW1y11yW1xh0005_95_n60h5yN5sN5mm5jW5Of4b14E73iU34_2hm2eh2gI2bN76n7Cn7Ez79W72W6yW6pK6m16Wn5in4wf4NI3tC3ZC3NI3KU3IU8Dn8Qz8KW8FW85N8317y97u97Sn6in5w156h4ZI49U40U3va3sD9Um9OC9Nk9IS9HN9Jh9Eh93h8R17fz6u165z5Gf4pC4aU4VU4P7A3U9xk9zk9zU9_DA9kA2U9nC9H_8TW7o_7596Dz5d_5LI5EC59CAaCASkAVkAXkAckAsUAhUARk9vI9Gm8Vm7s_7Ah6YW6CC64C5zhB7CAtkApCAjCAnUB6UB4DAsUAMk9iU98U8cI82I7SW76C6zh74zBKIB4kAwkApkAzkBLUBLDB9UAdkA5k9bk9Ak8hC8IC80K8818GzBxSBVZBGZA-KBJNBbSBYkBNDAuUANk9_k9cI9Jk8xU8wC96N9QzCeJCMZC2ZC14CAZCKuC2mBcCB7kAdkAIDA5U9pU9XC9jfAD9Am1CzuCvuChuCZuCkuCqkCEIBfCBXIB0IAdUARDAADAA_ApWBP_Bt_DFuDBuDDuD5uDAkD4kCUmBkCBZIBNIAzkApDAdmB2WBn_CDSCg_", "" },
		{ 28, 2, "DFuDBuDDuD5uDAkD4kCUmBkCBZIBNIAzkApDAdmB2WBn_CDSCg_DWCDQuDUuDYkDRkDLkCjIBqIBbCBUkBKkB8kBQWC0_CQkCwSDXmDTkDTkDWCDUkDPkDLkCrkC2CBnUBgDBYUBdmCGWCekCXkCekDEkDEkDFkDKkDOUDOUDNkCtkCJk!2__0CRmD1SCuUChkCkkCskC_kC-UD5UDAUDHUDHU!9__0CWI!F__0BpC!F__0BFt!F__0AoZ!___0!6__0000000!A__0ATJ!2__0000000!9__0ALRAEt!2__0000000!6__0AYZAPJAFJA9JA3J!2__0000000!3__0B4tAftAVtAMuACuA6uA2J9zD!2__0000000__0__0ApZB1YBBYAvtAQtA9uA4uA1k9zD9vD", "" },
		{ 28, 3, "!2__0000000__0__0ApZB1YBBYAvtAQtA9uA4uA1k9zD9vD!4__0ACtARZAjZA-YB8YBFYAitA8J9-k9wk9sk9pk!3__0A2RA5RAAtAItAfJB4YBCkAmkAFJ9xU9ok9lk9hk!2__09yt9zZ9-ZA0ZA5uA6uAWuAruAeCAKU9-U9hU9bk9Zk__0__09tt9vR9ut9uZ9tu9vu9vI9uSA6SA0k9uk9aU9PD9JC9Fk__0__09ru9qt9pt9oZ9nZ9mZ9jC9hk9ek9Uk9Nk9EU97U90C8rC__09nu9mZ9kZ9jt9hZ9fZ9Yt9VU9MD93D8wk8mk8fI8SC8DI85I9lu9ju9hZ9eZ9ct9Zt9Rt9Lt96D8qD8WD8KU8677u77g77TI7MI9jt9gC9eC9ZZ9Xt9Rt9KJ93J8jU8OU7ym7am78N6__6nN6Qh6Gz9fu9cC9YJ9Ut9Qt9Lt94J8kJ8NC7g_73_6bh6AK5sh5Sf5Fz5199bk9Yk9Tk9Pt9Kt9Dt8st8UY7rD79D6SS5uU5F_4rS4Qh45_3zW9WC9Tk9PJ9Lt9EZ95Z8jY8BD7YD6im5yC5HK4RN3zK3Iz31m2z_9Sk9PD9MJ9FR97t8yJ8QD7sD77_6BW5Q_4VK3lW39_2V_2LU2EK9Nk9LD9IJ9BR93R8pJ8ED7bC6gm5mW4sS47I3WC2qm21m1qm1jc9KU9HJ9EJ97t8tJ8cJ89C7HC6Hp5HW4WI3uI3HI2MW1U_0000009IU9EU9BD90U8mk8T77sC6_D5zm4zS4L73eN2lh1of!20009Gk9BD96a8xU8d78J77aU6iU5hm4q_3p12o92111a1!2000", "" },
		{ 28, 4, "9Gk9BD96a8xU8d78J77aU6iU5hm4q_3p12o92111a1!20009Ek99D94D8sD8UD89U7OU6ZC5ZS4Zm3V_2Nz1pc1NN!20009Ck97D91D8qD8TD85U7GC6NC5US4Xm3S128n1Zj!30009Ak95k8_C8oC8R78277EI6LI5RI4aW3Jn25n1Yj!300099U93C8yC8oC8P77_77II6NI5TI4dK3Ln26n1dc!30009Ak93C8yC8nC8NC7zC7KC6R75aC4f_3S929z1jc!30009HC9CC95C8r78Q77_C7GS6M75X74gS3Rf2811gc!20001Kc9RC9LC9FC8x78TU82U7JS6MS5U74gC3Tf2A11eR1MV0001Wc1sc9ak9Uk9MI8-78XU86U7MS6PS5SC4dC3W92Dn1T80000001ic2Rz9jU9dk9UC9578e78AU7MS6RC5UU4ZC3eK2Hz0000001O42G93Z19zU9qk9gI9Jk8oU8JU7V_6Xm5by4gx3dh2G11Qr1RV1TB2U93ozAECA5C9yI9cC93k8bU7j_6f_5lF4qM3df2Ez1X81XE1YB2Tn3wzAUIARCAHUA4k9Vk8wx7zF6zF5tM4_F3gb2GF1aX1aE1cB2Z93_fB9IB7NAwNAjNA7_9Wx8Nb7LM6Eb5DM3pb2Jb1SE1XX1hM2Zb40bBzhC09BtnBknAoKA0x8qM7nQ6eb5Vb3zb2Qb1RM1cF1uF2Zb44bD2nDG9D49CpnBizAZ-98Q7-M6ob5gb3-b2Lb1KE1VX1pF2Zb47bEHnEN9EBzDp9CazBFK9cb8DQ71b5lb44b2Kb0001VM1sM2qb4Yb", "" },
		{ 28, 5, "EHnEN9EBzDp9CazBFK9cb8DQ71b5lb44b2Kb0001VM1sM2qb4YbFW9FfnFWnF59Df1CClAIb8eb7Fb5-b4jb3Cb1-Q2DF2hM3eb5JbHAzHFnHAnGC9ErzDIlBBb9Eb7mb6aQ5Kb49b2yb34M3YM4Zb5ibIP4IBuI04Gp9FL9DyKBeb9gb8RQ78Q6iM5Xb4Pb4Bb4cb5bb6tQICuHzuHyYH4zFI9DrlBlbA5b8eM7fM75F6hF5vQ5lb6Gb71Q7XMHi4HfuHZtG_fFGnDoiCFQAdb99b8Fb7kQ7Pb7Bb7Ab7Xb80b8SbGf4Gh4GjZGJfEkhDiQCaFBJQA2b9Kb8vM91Q8eb8db8ub9GbA2bFd4Fj4Fo4FhlEdTDZMCeQBgQA-QAOb9wbA7bABbAEbAQbB9bBubEfjEw4F3REqzE0lDqFDGQCSbBwMBVbBCbBQbCAbCLbCebDMbE4bDfmDxmEHSEE4E8rE2yDcFDGQCtMCcQCkbDSbEAbERbEmbFSbGXbD2kDGDDiJE8ZEPuEKrE4QEEbDybE3bErbFWbGObH1bHNbIFbJBb__0CfDD7JDXJE5JEZYF28FKQFUbGAbGtbHtQIoMJTFJqFKVbLRb__0__0CfUDBCDtkEPkF8CFt8GcbHHbI4MIXMJJQKBFKcbLzbN2b!2__0Ckk000000EvCFixGTbHLbIDMIgQKBQKxQM6bNRbOTb!3__0000000EfWFVJGU8HVQILQJYbL3bM6bN9bOKQPMQ!3__0000000EEfFGWGNhHV_IdQJtbLEbMIbNTbOpQPyb!3__0000000!3__0ITTJm6L2fMW1Np1P6d__0", "" },
		{ 28, 6, "!3__0000000!3__0ITTJm6L2fMW1Np1P6d!___0!___0!___0!___0!G__0", "" },
		{ 28, 15, "!___0!___0!___0!z__04qt!E__04pt4kt!C__04qx4oa4jD4eD", "" },
		{ 28, 16, "!C__04qx4oa4jD4eD!B__04oU4ma4iU4eD4ZD!A__04p74lU4hU4cU4YD4TD!9__04t74nI4hU4dD4YD4UI4PC!8__04xD4r74k74eU4aD4VU4P74KU!7__050U4wD4qU4jC4cU4YD4QU4MU4ED!7__050U4vD4oC4hI4aU4TD4MD4Gx48x!6__055D5074w74oD4gU4YD4QD4Ia4Ax41x!6__056D5274wC4pD4hD4ZD4Qa4FU47D3xD!6__057I52C4xU4qD4iD4Ya4Oa4DD41D3pa!5__05DY58C5274xU4qD4h74Wa4Ma49U3zD3ix!5__05DJ58J5274x74pD4fU4VU4IU46U3tD3ca!5__05CJ57U50C4uD4la4cU4SU4GD43a3oD3YU!5__05BU56U4zD4qD4iD4aU4RU4Ca3-a3kD3U7!5__05AJ53U4x74na4fU4Y74MC49C3yU3iU3S7!5__057a51a4va4la4dD4V74KC4773wU3g73Q7!5__055x4_x4sx4jx4aa4Sa4Ia4673w73hC3QI", "" },
		{ 28, 17, "!5__055x4_x4sx4jx4aa4Sa4Ia4673w73hC3QI!5__054D4-Y4rx4iJ4Zk4Rk4IY46J3w73gC3QI!5__059Y51J4vt4kt4dt4Vt4Nt4BR3zr3hD3R7!5__05EY56Y4_R4st4jR4ct4TR4GR43o3no3VY!4__05QU5Mk5Eu55t4zR4pR4hR4YR4NR4AR3wt3gJ!3__05jx5ga5aU5Su5JR5AR51t4st4io4YR4NR4At3xt!2__061a5zD5va5oU5gJ5Wt5Pt5FY53r4tY4kt4at4Ot49t!2__06JY6Ia6Ar61Y5vY5jY5aY5QY5EY51D4nJ4eJ4RY4GJ__0__06WD6gY6cr6Wr6Kr6BY5_Y5oY5dY5Oa5AU4vU4hJ4TY4GY__0__06rD6-Y6xY6qr6dr6PY6775u75iI5VI56D4mD4RD4A73zJ__06kD6uD6zt6wt6tt6lY6VY6875s75fI58I4eD4LD41D3n73eJ6XI6d76j76rr6oo6lY6iU6ZU6B75r75MC4kC4Ja40a3ja3Q73GU6SI6aC6Y76cr6ar6bD6ZU6QJ66C5hU59x4XD3_a3fa3ED3172sU6Qa6V76T76O76P76QD6MD6Fk5t75TD4-a4LU3kU3QU31D2oD2PW6AD6CD6BC6B76B76Ax66a5yD5ZU58D4jD46C3g73FU2uD2La1tS5_I5_C5z75z75zD5yD5na5fa5FD4tD4TD3zJ3Wk30C2aU1_D1SS5oC5oC5m75mU5mD5cU5Qx5Cx4pa4SJ46t3cr3FC2wC2bU1__1Wf", "" },
		{ 28, 18, "5oC5oC5m75mU5mD5cU5Qx5Cx4pa4SJ46t3cr3FC2wC2bU1__1Wf5bD5b75Z75ZU5S75F752x4mx4QY44Z3gt3NY32C2q72UN1zc1Rc5QD5QU5OU5K75874w74iC4J73-U3fJ3Lt35t2oU2OD1qK1Nf0005KD5K75GC5BU4-D4hU4MC3z73bJ3EY2yt2it2JU1kS!20005It5Du59u52k4kU4O73-73bJ3Et2vt2cC2KW1tc!30005Et59C52C4s74X74A73nD3HY2vt2bR2G_1y11Wc!30005AR53t4yt4jr4Lr3-Y3XD34D2iY2Ku1vf1b1!400058o52R4uR4fo4Io3sr3QU31U2eD25h1Zf!500058R4_J4qY4er4Ar3kt3KU2yk2WK1vf!600059R4_C4rD4aJ49J3iJ3JU2xJ2O_1n1!60005Bk50U4rU4ZJ48J3jJ3JU2xk2NC1nI!60005EC55D4uU4XC48k3jk3JC2xU2PI1qW!60005HC5A74t74ZC4873i73I72ya2Um1sN!60005OC5GI4-D4fa4CU3jU3JU2_D2mJ27D1aK!50005YD5QI5CI4tD4LU3vU3RJ35D2uJ2bJ1yh!50005iD5aC5K75374ZC46C3eC3Dk2_r2qt2Lh1cf!40005sD5iI5TC5A74iC4EC3sI3RC37Y2wr2PR1qf!4000", "RC112XT" },
		{ 28, 19, "5sD5iI5TC5A74iC4EC3sI3RC37Y2wr2PR1qf!40006175s75cC5G74q74OC3_C3dC3HY31r2ZR1xZ1O4!30006F763I5qD5WJ53U4ct4CZ3oZ3RR38o2wo2Qt1nj1N8!20006V76HI6275jJ5NJ4wY4SR41Z3cR3Eo30o2oo2Oj1Wl1LE0000006jU6Z76JI5xJ5aJ5BY4iR4FR3po3Qo34R2rR2YR1rh1WX1KE0006t76kU6X76DJ5sY5Sr4zo4So40R3cR3Ft2wR2bR23R1dy1X81P86-U6vY6iY6WY66Y5gt5CR4iR4Dt3qZ3Uk37J2rk2Lu1sm1mh1if73U6zD6pY6dr6HY5qt5Pt4xt4VY40t3hU3Mk36k2-k2Vu2DI26h76D70a6ta6ka6OJ60t5bR5AY4lD4ID3w73d73M73G735k2pC2bC73D6ya6ra6ja6QD64J5lr5MY54D4iU4LU4573qU3fU3VU3LD38D6_a6wD6sU6fU6OU67D5va5ZD5GU4zU4jU4XU4H74873zU3mU3aU6pa6kC6iI6WI6IC69U6375p75eC5KC57C4z74kC4aC4NU4BU4176ba6bI6ZI6SI6KC6CC65C6075sC5nC5WC5L75DC5074pU4fa4SU__06V76UC6TI6Pm6Gm6BI6575_U5vU5qD5iC5YC5OU5Da53J4sD__06ID6P76OI6PI6LI6GI6DC67U63D5_a5zD5sU5kU5aD5QJ5GU__0__06GU6KI6MI6NC6MC6JI6FC6C76Ar68o66o5_a5sa5mU5c7!2__06KI6N76UU6SU6PI6MC6KC6JY6Jr6Hr6Cr65a61D5z7", "" },
		{ 28, 20, "!2__06KI6N76UU6SU6PI6MC6KC6JY6Jr6Hr6Cr65a61D5z7!3__06V76a76Y76WC6TC6SC6RD6RD6Rk6N76IU6GY6GU!4__06m76f76cC6aC6ZC6YU6ZC6aC6WI6Yk6aY6a7!5__06qD6jD6gU6f76hU6j76lC6nI6sC6t76x7!7__06oa6mU6pU6tC6yI72I77C7DC7FI!A__071C77C7GC7N77SC7VC!C__07TD7Xa7XD7aU!F__07aD!___0!___0!O__0", "" },
		{ 28, 36, "!F__06nJ!E__07ED74W!E__07j76tz!D__08677lK6Nf!D__08Hk7395-r!C__08RU7kf6Ej684!C__07uz6mj6Ny7Qf!C__06_d6ht7-N8Mt!C__07Jl81f8h48Rt!B__084u8iW8y48nZ8Wt!A__089x8ka8zY8zJ8qt8dR!9__08B88gD8zD8zr8zZ8wt8mR!9__08Vx8vJ8zY8yY8mR8z48sR!8__08vk8Ur8yu8zJ8-Y8wJ8kk8ij!8__08_C8X88zk8-C90k91k96u8p7!7__09Mk90U8X88_k90C91I92I94C98C!7__09Xk91k8X892J95C93C94C95k96U", "" },
		{ 28, 37, "!7__09Xk91k8X892J95C93C94C95k96U!7__0A2j9QK8Xy8zY9Hk9GD98D94a95a!6__0Bl1B4zA798X48xu9pN9bC9QU94D94a!6__0DizCDzBE98bj8r4AlKAMm9pm9MU94D!6__0FfzEPnCU98hjA2JBhWB2NAU_9k_9Jk!6__0IyzGp9Cun8cBB4hCahBwWBAWAU_9km!5__0MqzLz1JY9B_18jyAWnDgzCiWBOhAYk9wD!5__0PuBOfKL5lAM48-rD79EnzDJhBm1AVK9nD!5__0QsdOQKEIjA0XAP1HDnFifDkzC7zAr19iK!5__0OUKEQKBTyBDKHY9Id9GW1Dr9C8nAvz9nK!5__0FJ6D9yEdfKm1La9JLzGt9E09CAnAun9rh!5__0GOBRmoR4dOe6Lz9JD1GYnEC9By1Agf9rS!5__0PQ4SPRR0dOfTLO1HQzFdnDcnBVzAXm9om!5__0T3RSKoQnTNaTJXhGCnErnCqnBGKARC9bK!4__0ToySzRS4dPhdNuBIs1FAnE2nCSzB8hAJC9YK!4__0TxySudRVdP2dMpBJW9Fo9Ds1CUnB31A5W94f!3__0UbTTRTSGdPNTMjBJ-dGezEa_DzfC6z9P17y17J9", "" },
		{ 28, 38, "!3__0UbTTRTSGdPNTMjBJ-dGezEa_DzfC6z9P17y17J9!2__0WYTUuyTCTQPTMvTK7dH4iEs_EZkCh99xn7Y16sN5vW__0__0XoBWByU5yRbTOTTLJdIl9G99EMWDVKARn7-96_I6IS5gD__0__0XUdVEySbyQ3TNbdL9dIe9F_9DrhBZn8Xn72_6aI5-U5O7__0__0WmBUSyRoyPydNZyKBBHg9FEzC3z8dz7I_6tI6DC5f74sS__0YBdVxBTgTRadPvBMZdIClF01Bk18Rh7iC76C6V75tC57S4LS__0XUTVMTS-BQydM3THElF61BLf9Bh8Qk7bK6pa6DS5HN4Xm3lm__0XNdU5BREdL4yFhlE0nBx1AVf9Lh8Lf7If6Ym5X14fW3r_2_W__0UdBRZBMqdGRiEknDDnBhzAR19Hf7_n6x15_K4yK44m3Im2Gz__0RXBOCBJ-dGX1Eu9DC9BSzAI18zf7kz6hW5g_4i_3tS2h91Q1SeTOa6L6KIGhGT1En9D1nBM9A4f8nf7bW6U_5Xm4Wm3Nz24n000PadMEhJVzHm1G71EK9CXnBA99rf8gW7Z_6Rm5TS4SS3Kz26z000NTdKp1J6zHPzFd1DszCTzAzz9iK8a_7T_6Qm5OS4SC3Mz2Cz000LvlKS9Iq9GyzF7zDT1C61Alf9cN8Vp7Op6Q_5PS4Vm3Qf2Dz000LVzK69IJzGTzEmzD11BqfAe19WN8QW7J_6L_5O_4LW3ON2If1LcK9nIe9G-nFQzDw9CT9BJnA0z95h82h78W65W5II4I_3Lm2LS1QNIY9H09FS9E11CZ9BKzA9z9Om8Sf7iI6o_5zI5CI4Fm3H_2Q_1hf", "" },
		{ 28, 39, "IY9H09FS9E11CZ9BKzA9z9Om8Sf7iI6o_5zI5CI4Fm3H_2Q_1hfGt9FP9D-1Ca1BF1ALz9RW8hN82h7NN6ah5lf4tK3-130p2KD1bUF1zDTzC2zAkf9lz8z98C17Vf6u96UW5iz4yN4RC3Zf2ra29D1YcD29BVzAHz9Bh8Th7lf73K6Sh5pj5W450W4UU42C3KS2fa21h1XcBL9A6z97K8Q_7ch6p162K5R94tj4dZ4FR3st3aJ2_72Bh1Yf0009wz8w98En7Yf6mz5w159W4Xh3pz3ff3TK3EN30N2Cf!20008kn7xn7I16il5pz53f4OW3Rz2Zn2O92Bf25f1xf!30007on74z6P45kl4_z4Gf3Cz26z1Mh!70006p96545W453Z4LZ3I12E91V1!80005w45MZ4wR4bR3ih2Sz1r1!900054j4cl4Ho3y42l92Hh1jc!90003w93M93PK3Aj2h42Hf1df!90002xf2Jz2K12UW2C_1_c1Rc!900023c1bc1fc1nN1gf1Wc!A0001Oc!n000", "" },
		{ 28, 41, "!_000!I0001Lt1ef!C0001Nt1Sr1hh22f!B0001ic1qc1o129K2OS0000001MV1P81Ot1Mt1Lt!20001NN1of2EN2JS2HS2La2RU0001LZ1cf1r_1oK1pf1pS1qf1rc1rc1_h2O_2SC2PD2Sa2Xa2d71L41l12Af2Xm2R72NW2MD2O_2ON2ON2QC2UC2W72ZD2fD2kU2n71X41yf2O_2iC2iC2jD2iD2e72cC2bI2c72eU2ha2mD2s72v72yU1j427_2U72o72rD2xD2ta2rD2pU2nC2pD2sa2va2z730C33C3671vS2ID2iD2uD2zD31U2_U2yD2xU2yU2zU2-D30U33C35C38I3E72K72eD2qU2xD30D35D33U2_U2zU2zD2-731U33735C39C3CC3ED2j72q72z731a34738736732U2-U2zC2-I31I34C37I3BI3DC3EU2xD3373AU3Ba39D3CC38C32C2-72zC2zC30I33737I3AC3B73C73A73IU3ND3Na3JD3G73A734U2_U2zU2y72_C3373673AI3BI3DC", "" },
		{ 28, 42, "3A73IU3ND3Na3JD3G73A734U2_U2zU2y72_C3373673AI3BI3DC3MJ3TI3YU3VD3QC3JC3A735U31D2_U2_D31D34U38D3BC3DI3GI3VJ3bJ3dY3dY3WD3Ok3F736U33D32D31a34D3773AU3E73GC3II3Yr3eR3hR3gr3Xt3OJ3FU38D36735D35a39C3DC3GU3JD3LU3OD3Yo3gR3io3gR3XR3Ot3HY3AJ38I38U3A73FC3K73Na3QD3TU3UD3bt3iR3iR3go3Zo3QR3LR3Dt3CR3Cu3FC3K73QU3UD3YU3ZU3aU3cJ3jt3kR3go3ao3SR3OR3IR3Go3GR3J73PU3VU3a73d73f73g73gC3lU3lC3jI3ck3Wt3Ro3Mo3KR3Lo3O73U73aC!3__03j73nU3m73kI3hI3bu3Wt3So3Po3Qo!6__03lD3oD3nD3mI3jI3fk3bt3XR3Vr!7__03lD3lD3mD3mU3lI3jC3gY!9__03jD3iD3jU3lD3lD3l7!A__03f73e73g73i73lD3mD!A__03aC3a73cU3fU3iU!B__00000003Z73c7!C__00000003X73aU!C__00000003V73Y7!C__0", "" },
		{ 28, 43, "0000003V73Y7!C__00000003R73V7!C__00003LD3OY3Rt!C__03JD3KC3KU3No!C__03HD3HU3I73JJ!C__03GD3GD3GU3HC!C__03FD3FD3FU!D__03E73FI3FC!D__03F73FC!E__03GU3G7!E__03HU!___0!r__0", "" },
		{ 28, 44, "!___0!___0!___0!S__0000!F__0000!F__0000447!E__044Y47D45D!D__0", "" },
		{ 28, 45, "44Y47D45D!D__045J49U47U447!C__04674Aa48a46U4373-73zI__0000000!4__04QC4T746749a49a46U4474173_742D44D0000004GU4MJ4PD4S74VU4YU45749D48U46U43U41D43U46U4AD0000004MY4Pr4Sr4Va4Ya4ca3zC44D45743U42D45a48U4BD4ED4Jt4Nr4Po4Rr4Ur4Wa4Za4ca3u73zU41U43745749U4DU4GU4Kk4Nt4Pt4Rt4Sr4Ur4Wa4YD4bU3rU3v73_I43C46C4CU4G74KI4OJ4QR4Rt4SY4Sr4Sa4QD4TU4WU3l73r73xI42I47U4FU4I74NC!34RY4Qa4OD4MD4N74Q73dC3iC3rI3zI4574ED4GD4JU4Ma4LD4KD4KU4I74G74D74DU4G73VI3aI3kI3uI4174A74DY4FD4GD4FD4EU4C74A747744743D45U3KC3OD3XU3iJ3t73-k41Y42J43a42D41741C3-C3yC3vC3uC3uU38U3DD3KD3SY3dY3nJ3qJ3q73qD3o73nU3o73oC3l73i73hU3fU2zU2_J38R3Eo3Mo3Wo3aa3aa3a73Y73XC3ZU3YU3XU3UD3RU3PU2l72pU2wJ31o36o3Eo3Ia3ID3I73HC3HC3JC3JU3GD3ED3B73A72RC2bU2i72pJ2st2zr30D32D31731C31C32C32730a2xa2wa2ua1xm29J2Tk2ZC2aC2eJ2j72kU2m72k72hU2g72e72fD2ba2ca2ea", "" },
		{ 28, 46, "1xm29J2Tk2ZC2aC2eJ2j72kU2m72k72hU2g72e72fD2ba2ca2ea1Qu1hu27u2Jm2L_2MW2LN2Nh2Mh2LW2LC2J72E72EC2GD2Ha2Kk0000001Tf1rc1wc1wc1vc1qc1qc1sc1pc1nh1nh1lf1lc1mc1n1!30001Sc1Uc1Rc1Mc1Lc!_000!_000!_000!a000", "" },
		{ 29, 1, "!c0001LE!20001Mf!70001Px1XX1ZE1cE1dE1d41ef1ec1g11X1!50001xh1wI1yC1-I1xU1xU1xm1zW1-W1_W1rf1ac!40002bN2dC2m72hC2eC2aC2Z72W72SU2Sa2Et1xc1ac!30003IU3GU3FU3DU39U39D37D33U3172-72iY2IS1tf1Tf!20003sD3kU3eU3cU3gD3kD3hD3mU3Yk3M73AU2rY2C41YN!20004P74JI4EI4BD4F74KS4SS4em4Ju3wu3Yu3HJ2i71-U!200059C58755C52U57K5M_5V15j958h4g444W3cu36C2R71m_0000005zh5xz5wz5wf6B16Rz6jn6x96Jz5df4vW44p3Sm2vC2FN1gf00074z78n7697P97ez7wz8Cz8C17X16p15gh4rS42h3DW2c_1lh0008Gz8M98a98-99E19gh9sh9ih8p18216n15ZN4lh3p12xK1_K1Q89Qz9rfAD1AXzApzAtzAvmAZ19ym9Dh7lf6Tf5F147135W1_f1Q8Am1BBzBf9CB9CDzCDzBy1BO9AKz9PK7z16a158144_31m1_N1P8Bt_CR_C__DCSD1DCbkCBkBJhAIh98f7m96Dz54W42m2_m1zm1P8Cg_DGmDMkDBUCiCC7kBbkAqh9nN8ph7Iz66K50W3_m2z_1yf1My", "" },
		{ 29, 2, "Cg_DGmDMkDBUCiCC7kBbkAqh9nN8ph7Iz66K50W3_m2z_1yf1MyDXmDTkDJkCrkCECBfCB1CAGW9L_8NN77h62f4zW3_m30W1y11LyDEkDEkCuCCJkBemAymARC9wk97U8DN7395u14wS3zS2_m1_N1N8CskCuCCHSBd_An_AXkA9D9oD93m86W6x95kh4rU3w72-m1z_1P8CWIC8SBXmAtmAmkAakA8D9mD8vm7vN6nf5eK4fU3mD2ym1-_1TVBpCBMSAoSAjCAlkAmkABk9lU8p_7mN6cK5UK4WC3mD2x_1vm1ZEBFtAutAfJAgIAgkAhkAIk9lk8nW7if6aN5RW4U73lU2vm20h1R8AoZAaJAcuAcIAbIAakAGk9jC8nm7if6az5Rf4W73nD2xN27f000__0AXJAZJAZIAYIAUCA9k9eC8jI7jK6bh5UN4ZC3qU2z_26c000__0AaCAWUAWCAYCAXCA7C9lC8lm7n_6lW5fW4gI3xU32C25_000__0AlCAcCAVkAdkAekAFU9tm8sW7t_6w_5q_4sS41737C2BS000__0AcCAQCAMkAYkAbCAVkA7S8yf7y_6-_5-_4ym48U39N26W000ATJALkAGkACkANkAQUALkAFS9CK81N72_61_54m4AC3EK23f1R8AEtA9JA5UA3UA7kADUA9U9-S90W7__6__5zm4_C4B73BW23f1SyA3J9_k9yk9wD9yDA1U9wU9iC8lm7xm6wm5tm4yC4CU3AN23h1Ry9zD9wk9tC9sU9sD9qk9gk9TC8bC7p76rS5om4yC4B73AW23N1TX9vD9sC9pk9nD9mD9kU9Zk9DC8SD7lk6mm5km4rC4873AW22K1ZV", "" },
		{ 29, 3, "9vD9sC9pk9nD9mD9kU9Zk9DC8SD7lk6mm5km4rC4873AW22K1ZV9pk9lU9fk9cU9dk9ck9Wk94D8ND7iU6im5km4pC45U37h1y11T89hk9dk9VI9Qk9QI9RC9Ok9BU8SU7V76aW5T14Y73p730N1zc1Lt9Zk9TC9JC98C99I99C97J92S8H_7J_68950h4IU3a72sm1wc0009Fk95k8rC8cD8X78XC8Wk8Xu7o_6r_5lz4m_3y73Gm2Jf0000008rC8YC8GC86U7z77uC7sC7um7Gh6KK5Jf4PK3bK2O11Lh00000085I7rC7Xm77_6y_6tm6v_6gz6B95NW4g13oh30K1wf!20007MI74W6ah64h5z_5v_5g95P94-h4cU3xK3RC2Yh1rf!20006Gz5_n5Tn5214vN4tW4cW4Rm4ED3sC3Tm2s_2Gc1Tc!20005194rn4M13p13o13tm3xC3u73VI36m2i_2Af1dc!30003zW3lz3C12x_34C33C3DU36C2jI2N_1yh1Pf!40002z_2fh2UC2MI2A_25I2KC2L71yW1af!30001ZF1YF1UF2EK24c1xc1mf1RN1Ox1bx1jy1Q8!30001p62Ey2EF2DM1jc1Zc1V1!30001PV0000001NM1WM1vF2UF2-F32M32Q!80001cQ1vQ28Q2bF35F3hM3tb3vQ!80001tQ2Ab2fQ3NF3yF4JQ4MQ4bM!70001SF29Q2eb3XQ49F4aF4sF57F5RM", "" },
		{ 29, 4, "!70001SF29Q2eb3XQ49F4aF4sF57F5RM!60001KF1wF2dF3SF4NM4oF5DF5fF5wF6HM!50001LF1tF2TF3CF3_M4lb5JM5zM6TF6kF74M!40001Z42242X83CF3uM4ZQ5PF5-b6cQ7DF7cF80F!20001b81xj2Sj2xy3JF3wM4db5LM5yM6aQ7AM7jM88F8ZF0000001hh2H92q93Ql3kQ44M4iM5NM5_Q6bM77M7hM8DM8hF8zF1Kc1mc2Rn3Pn3yN4Fr4VM4rF5QM62F6bQ7AF7mF8HF8gF8_F9CM1sc2V93d94RS4ia4wF5FF5dM6BF6eF7CF7rF8KF8dF8-F9DM9PM2Rz3kf4bU4wx5Kb5kQ64F6NM6xM7RF7uF8SF8kF95F9IM9SM9bF3Z14WU4w75ab66b6YF6qF7BM7fF85F8WF8xF9DM9NM9WQ9cQ9lM3oz4gU5DS5-b6ab7HF7bF7zM8NF8oF9AF9LF9VM9gM9ob9sQ9_Q3wz4om5fS6Tb7Hb7yM8IQ8eQ92F9NF9XF9eF9mM9zMA5bABMAGM3_f55S6Ad73M7sM8aM8_M9KM9YF9iF9qM9ybA6MAGMAPMAUMAZM40b5Pb6Rb7RF8JF94F9YF9uMA6MAFbAMFARQAaMAgQAlMArFBDF44b5ab6ob7tQ8hQ9VMA7MAWMAkQAsQAwFA_FA_FB3MB9MBaFB_Q47b5mb70b8Db97M9yFAPFAtFB6FBFQBKFBMFBNFBSFBkMC8Q__04Yb60b7Pb8WM9SMAGFAgFB4FBOQBWQBbFBiFBnFByF!2__0", "" },
		{ 29, 5, "4Yb60b7Pb8WM9SMAGFAgFB4FBOQBWQBbFBiFBnFByF!2__05Jb6Yb7gQ8pF9hbAfMB2FBXFBoFBwFC5FCFFCQMCfb!2__05ib6xb82F93QA3bB2MBWFB-MCLFCUMCiMCvQDUbEFb!2__06tQ7eF8SM9ZbAfbBgbCVbD5bDTbDXbDzbERbF8bFxb!2__07XM86F8zbADbBbbDIbEDbEvbF4bFJbFibG8bGqbHmb!2__08Sb92bA1bBNbDJbFBbGAbGsbH3bHBbHbbI1bItb!3__0A2bAnbC7bDnbFbbHEbIBbIsbJ5bJ9bJYbK6bKqb!3__0BubCubENbG5bHdbJGbK7bKmbL1bL9bLWbM6b!4__0E4bFPbGpbIAbJ_bLPbMEbMbbMybN4bNUbO6b!4__0GXbHrbI_bKebMFbNcbOAbOabOobOxbPWb!5__0JBbK2bLRbMnbOLbP8bPXbQ3bQYbQhb!6__0LRbMRbNLbOUbPYbQKbQsbRLbRnb!7__0N2bO3bOwbPxbQvbRPbRwbSVb!8__0OTbPPbQEbRJbRwbSVbT2b!9__0PMQQXbRbQSLMSyQ!B__0PybR5bSIQ!U__0", "" },
		{ 29, 14, "!___0!___0!N__06y7!E__06la6fa!C__06mC6Y76Qa6Jx!B__06aC6NC6B764a5-x!B__06IU66U5-U5tD5la!A__06ID65a5-x5ta5ja5aa!9__06JD67D60D5vx5kD5aU5QU!9__06BD6375xU5oa5cU5SU5HU!8__06DC65U5zU5sD5ga5UU5J757U", "" },
		{ 29, 15, "!8__06DC65U5zU5sD5ga5UU5J757U!8__063D5yD5qx5ia5Wa5J757U4yD!7__05zx5xa5px5hx5XU5ID57U4yD4mD!7__05sY5ox5gx5XU5M75774w74lD4aD!6__05lY5jx5ex5Xa5OC5AU4xU4kD4ax4Px!5__05fa5ca5Ya5Ua5M75Da50a4oU4dU4Sa4FD!5__05UD5RD5OD5ID5BU53x4vx4hU4UU4HU43U!4__05ND5K75ID5Ba55a4_U4vU4la4Za4MD47C3u7!3__05Ix5Ex5Ba55a5074wU4rU4ka4ca4Sx4Gx4173l7!2__05EY59x54a4_D4wD4sD4nD4gD4ZD4TU4Jx47x3tU3XU__0__058t53Y50x4yD4t74oU4jD4cD4VD4OU4HC4773vx3dD3KU__0__04_o4xr4ur4qk4k74gU4YD4QD4KU4FU45C3wC3iU3S737U__04yo4uo4qo4na4hu4cu4X74OU4GD4AU42U3s73gC3U73EU2zU__04ro4no4jr4ea4au4VC4P74GD46D3-U3oU3cD3T73G733U2pU4qt4lk4gJ4c74YU4T74NC4IC48C3-73nD3b73Ox3Fx32D2qD2ga4kt4fk4b74W74RD4LD4HC4CI42C3sU3hU3QI3BU32x2ua2hU2aa4eD4aD4VU4QU4LU4GC4CU46U3wU3mU3YC3II34U2vD2ka2Z72VD", "" },
		{ 29, 16, "4eD4aD4VU4QU4LU4GC4CU46U3wU3mU3YC3II34U2vD2ka2Z72VD4ZD4UD4Q74MU4HC4BI46U3_U3qU3g73SI3BC2zD2pD2ca2LS2R74TD4PU4L74G74CI47C41U3vU3k73Z73MC3472sD2eD2PU1wW1fu4PC4JU4FU4AC46C4173wC3p73d73T73E72yD2lU2XU2HU1eK1Ko4KU4Da48a43D3_U3wC3pC3ia3YU3L736U2qa2dU2TU2Na1gY0004ED46a41D3yU3t73nC3gC3ZU3PY3Dr2_J2lU2UU2CI2KD1j800048x3_a3wU3oU3j73dC3XU3SJ3Io37o2vJ2hJ2Nm1uW1nr1N800041x3u73m73ca3WD3QC3Ku3Ht37o2xo2nR2bt2KI1hh!20003xD3n73ZU3QD3J73CC38u35R30o2pR2fR2TJ2GI1ih!20003pa3bD3NU3E738731U2xo2ut2tY2iR2Xt2GJ23W1Zh!20003ix3Ux3EU37U2yU2oU2it2bu2cZ2bt2JZ24u1i1!30003ca3N737C2y72n72cU2Pk2Jk2Ij2LK25j1nj1K8!30003YU3IC32C2t72dD2DD23I1sh1qh1tc1cN1NV!40003U73CI2y72dD2FD1vW1f41Xy1V11Tf!60003S73AI2v72VU28_1jN1bX1LV!80003Q73972vU2am2811iK1QE!90003QI3AC2wD2ZD28U1k_1Pt!9000", "" },
		{ 29, 17, "3QI3AC2wD2ZD28U1k_1Pt!90003QI3AI2xC2da2AD1oK1Sf!90003R73BD2xD2eU2Ea1th1Vc!90003VY3EJ2-D2eC2H71wh1df1L1!80003gJ3Na3772sC2TI27m1of1VK!80003xt3Yu3I731U2lC2NC1z_1gl!800049t3qu3Tk3CU2zU2g72FU1or1PV!70004GJ40Y3hk3MU3672qC2ND1nY1OE!70004GY40r3jY3PD38U2s72Pm1lk1OE!70003zJ3mY3ZY3IU31U2f722f1Zy!80003eJ3QD3ED2-U2Y72771fd1NE!80003GU33D2sD2aD25D1k81TV!90002sU2gD2PD26D1kx1RE!A0002PW28h1wN1jx1QV!B0001tS1Y11Tt1LX!C0001SS!F0001Wf!F000", "" },
		{ 29, 18, "1Wf!F0001Rc!_000!_000!t0001P11Nc!C0001Of1uf20K20N!B0001d42942Vu2SJ2c7!80001eX1eN1uf2Kt2ir2mJ2_J3EU!70001KV1sZ2Fu2Zj2oo2yo3DR3XR3oY!70001To1_N2PY2mU36o3HR3bR3wR4Ht", "8F112XT" },
		{ 29, 19, "!70001To1_N2PY2mU36o3HR3bR3wR4Ht!70001dh26f2Zk2-U3Mr3eR3-R4JR4dt!60001Tf1wf2QW2oU3ED3eY3yR4OR4kR53R!50001S11uf2Lm2hC36D3Ua3vY4NR4nR58R5VR!50001ef24h2SC2sU3Ha3ia47Y4iR5DR5aR5uR1P8!30001jZ1yN2Bh2cU32D3Ta3vD4MY4zt5UR5uR6Co1if1YK0000001kt1_h24c2XC2uU3GD3iY4AY4eJ5AJ5lo67R6VR26h1-c1fh1mt20h25c2Vm2wU3GU3ZD3zY4QD4uJ5UD5zR6OR6gR2bC2QN29W1-S2BW2ZS2tJ3Ik3ak3sJ4Gr4jr59Y5gD6Dt6Yk6oU38D2xU2n72fD2xY2_Y3JJ3ck3tu4Ck4co55r5PJ5u76GI6YC6oU3aU3O73M73Ma3Pa3SY3hJ3wk4CC4ak4yY5Et5a75y76HC6XU6mU4173q73l73la3pa3vY46r4KY4fk4yD5B75TU5mD66C6II6SU6gD4SU4G748749a4Ea4MY4Za4nY51D5FD5T75iD5zC67I6HI6Q76cD4sD4ja4aa4aa4iD4oD4_D5BD5LC5YC5lC5zU64U6E76MC6U76cU5GU5774-a4_D56U5CD5QD5WD5iC5q760766D6EC6LC6QC6YU6ea5c75YC5UC5aU5bU5fD5la5sa60U66U6CU6F76KC6PC6VC6ar6dr5z75u75qI5oC5sD5wD62U68U6D76H76LU6L76QC6UC6WC6ZJ6cR", "26332XT6C342tT9D122tTER536LT4S625yTAS415yTAT215yT4U515yTFU216NT" },
		{ 29, 20, "5z75u75qI5oC5sD5wD62U68U6D76H76LU6L76QC6UC6WC6ZJ6cR6GU6EU6AU67D69a69a6Ea6Ja6ND6QD6RU6S76TI6VC6XC6aJ__06a76U76QU6L76Ja6Ma6Qa6Ua6YD6bD6YD6ZU6aI6c76cD__0__06x76p76fU6a76VU6XD6bD6fD6jU6nD6lD6hD6hC6gU!2__07FI77C6zC6q76i76hI6l76oD6tD6-a6yU6uU6nU!3__07VC7II76C6zU6q76rU6ua6xa73D7GD7Fa!5__07aU7OU7BJ74Y6xY6yo70o73R7HJ7TJ!6__07aD7QU79J76t6_r6_o!___0!___0!Z__0", "" },
		{ 29, 35, "!___0!m__08Im9zmALCAWCANIA8C!8__07tI8km9R_9pI9rI9tI9kC9ju!6__06f77QI7uI8g_9Lm9Qk9NI9HC9Fu9Ju!5__06LI6vI7e77nC86m8b_8wJ8qJ8rZ8qZ8xt!4__06Ck6SC6uU7TC7gI7vI81m8Nk8PJ8Tt8VR8fR!3__05l86GJ6X76v77GU7XU7dC7mI7wC7zk82R84o88R!2__06Ct5l86LC6ak6s77577FU7L77PC7WI7YI7cR7eo7go__0__06Oo67o5l86Lu6aD6n76uI6_I72U74U7977AC71J74Y79r__06SR6IR5l86Br6JJ6Ta6hU6iC6jm6gI6iU6k76fI6MC6OU6Ju__06Uo6CR5l86GU6MU6OD6ZU6dU6YU6UC6NI6HC61I5oI5aS5TS6nJ6QJ5m865Y6PU6OD6PU6RU6YU6UU6KD6GD66I5oI58S4ym4oC", "" },
		{ 29, 36, "6nJ6QJ5m865Y6PU6OD6PU6RU6YU6UU6KD6GD66I5oI58S4ym4oC74W6Em5n86M76ZU6QU6P76N76SU6RU6GU6C75hS51S4Vm4GI43U6tz5ry6EY6lD6gU6V76PU6N76MU6ND6IS5ih4zm4IS3sC3dC3UU6Nf5v86dp6_D6oD6eU6WD6OU6OU6SU60154z4HS3pU3SU36U2lU5-r7OZ7TY79D6vU6lU6cD6RD6SD6T75Xh4Th3n73RU32U2X728W6847XK7er7KY71C6n76hD6WD6VD64D58N44W3W736U2UU1_m1bc7Qf81j7kR7Mo75t6qJ6hD6aD6LD5gS4ef3ih35U2WU1xC1Ru0008Mt87o7qo7Oo77Y6tJ6lC6fI65W4jf3j13Am2dI22N1Of0000008Rt8Do7oo7TR7BR6zY6sa6cm5Gz4013OU2tU2CN1Wc!20008Wt89R7oo7TR78R6yY6fD61C4vz3tW3CU2cI1iN!30008dR8BZ7lo7PR75o6qY6A75Xk4gN3hW32C29_!40008mR8EZ7YR7FR6zR6Nt5mt55S4GS3SC2kW1xf!40008sR8947NZ72R6ao63t5QS4am3x73LD2eU1uh!40008ij8M47It6-o6Ro5jK4pf4Iu3j73JY2ZJ1ru1L8!30008p78Hm7OS76o6QK4o14RZ44J3ha3Ja2cu1pf1M8!300098C8p_7wN7DN5rn4Zh46R3oR3Tt38t2Th1nf1NE!300096U9Bk8b17nf6e95C93pK3NR32t2UZ1rN!5000", "" },
		{ 29, 37, "96U9Bk8b17nf6e95C93pK3NR32t2UZ1rN!500095a9AD9IW8Xh7bf6694H931N2Oj1mN!600094a99U9JU99m8GN6Un4Ez2Kc1lc1Oc!600094D9Ak9LC9Tm7u95az3911q11bc1Kc!60009Jk9Nk9ak9ON7Fz4fz2Bz1Wf!80009km9bk9Vk8qh6Ez3iz1o1!90009wD9aD9MW7uz5N12hz1U1!90009nD9aN8W96s14Sz2C9!90001PV9iK8yh83h64z3r91e11K8!80001YV9nK9Ym8fW67z3f91i11NK!80001dK9rh9qU9NN6Zz3h91s11Vf!80001dc9rS9qS8Hz5Vn2w91x11Xf!80001Z19om8I16Kz4K931128f1ff!80001Xy9bK7en5bz4512rK2AK1c1!80001UE9YK7Z95Jz3gh2vU2Hf1cf!80001UE94f6tn4ez3hS3072F11bc!80001WE7J95Iz4TI3oU30I2Df1Z1!80001ZE", "" },
		{ 29, 38, "7J95Iz4TI3oU30I2Df1Z1!80001ZE5vW5EC4YC3qC2_C2Bh1Xf!80001dR5gD4_74LU3fD2sU22N1Pf!70001Sj1_15O74kU46U3RC2fm1xm1Ky!70001yc2gh4sS4C73gC2n_22N1Pr!800021c2rm4LS3fS2tm26_1Qy!90001yN2wI3lm2zW28K1Ld!90001Lu1-_2wC2_W2Cz1M9!A0001i12NI2-72Gz1Lf!A0001c129h2lI3MD1Q1!A0001ff2E_2lU3JU3Xa!90001M11p12IS2kD3FU3XD3la!90001Kc1u12X72-I3NC3fU3xU!A00028h2jC37C3XC3sC4B7!60001O11Sf1Nc1oh2ZS2zD3N73kC45I4PI1Lc!50001p11uc2412Xm2pU3C73Z73vC4HC4iU1QN!40001kh2E_2Wm2h72sU3773SC3rC4AD4Wa4wD1hf!30001hm2Ck2k73173973LU3W73oD42a4Ia4hU567", "" },
		{ 29, 39, "1hf!30001hm2Ck2k73173973LU3W73oD42a4Ia4hU5671bU!30001uo2To36J3Pm3bC3nU3u746a4La4Y74xC5K71Yc!20001Pf1-o2ar3Lk3gI3xD4874OC4dD4mC4-C5JC5YC1Xc!20001Y126u2nJ3Yk3w74C74VC4jC4uU5175G75W75kU!30001Xf24_2m73Q73r745C4OD4jC4vU52C5S75g75yU!30001T81wk2Z738U3bU3w74GD4dU4x75FC5eU5tU657!40001cj2C_2jD3Ga3ja46D4UD4t75I75cU5qD607!50001m12KN2rD3QD3vD4KD4jI54C5P75hU5wU!50001Vf28N2gC3BU3lC49a4Y74u75E75V75n7!50001Wc22_2XI3173ZC3-74PU4m756U5OU5g7!50001Uc1vS2Na2sD3NU3oU4FD4d74_a5MD5dD!50001O41oS2Ba2da3B73eD43a4V74sa5Fa5dD!60001bu21D2RD2wU3UU3wD4LD4la57a5Xa!70001eK2772i73OD3tD4Ia4ia55a5UU!70001Of1y_2b73G73ra4Ea4fa52U5OU!70001Pf1yS2cU3H73qa4CD4cU4x75HU!70001Qf1-S2gD3LU3sa4CD4WU4rU5BU", "" },
		{ 29, 40, "!70001Qf1-S2gD3LU3sa4CD4WU4rU5BU!70001Sf1-m2gU3LU3mU42D4MD4gD4-U!70001bc23K2gU3CU3c73uU4BD4UD4oU!70001gc2812Z72-U3PU3kC40D4JD4dD!70001c123f2SI2m739U3VC3pU46U4QD!70001Zf1zf2KC2f72zD3Ha3eD3xU4FU!80001ff29W2VU2qJ3Aa3Va3oD47U!80001MN1sf2K_2gJ32J3Na3hD3_D!80001Oh1of2I_2g732k3M73jC437!70001K11mc2Em2XD2rk3Au3SC3pI46C!70001bc22h2PY2ft2-I3HC3aU3vU4C7!60001Po1mc2BN2St2ot3673PD3fD3zU4FC!50001LV1ar1xh2F42aR2yr3DY3VY3mJ4274KU!50001XZ1qh2BD2Tt2oo31o3Jt3aR3st48U4ND!40001Rj1mf25h2TJ2gY2ur37R3OR3fR3xt4CU4QD!40001VK1tN2GU2cJ2pJ32r3Ho3ZR3nR42J4H74TD!30001NV1cN1_72OD2lu2-J3Co3SR3jR3yR49J4LC4X7", "" },
		{ 29, 41, "!30001NV1cN1_72OD2lu2-J3Co3SR3jR3yR49J4LC4X7!30001U81s12FN2aS2t737J3Nt3et3tR45o4FJ4RI4aI!20001WK1qN28C2QU2lU32U3HJ3XJ3pt40r4Ar4Lk4UI4dI0001Xf1i_1q128m2N72i72-U3DD3QJ3hr3wY44Y4FY4Pa4YD4h71ef1yh2072Bh2RC2f72yC3AD3MU3YJ3mY3-Y49Y4Ka4Va4e74jC22f2JC2L72VI2i72wU37U3JC3V73gD3sa43U4ED4PD4aD4h74mC2OS2SD2ZU2kD2wU35D3J73T73dD3na3-U48C4JD4UU4c74hU4s72RU2b72m72x73673HU3S73cU3la3vU43C4DC4OU4W74c74l74wD2d72m72w734C3FC3RC3b73kU3uD4074A74K74SU4ZU4h74rU4zU2n72v73273DC3OI3aC3j73s740U4974IC4Q74YU4hU4oU4vD5172yU34C3D73JC3V73d73n73y747U4I74SC4b74iD4p74vU4_a56D3673E73JU3P73Y73g73r74374EU4S74dC4l74s74x74_U54a5BU3E73GU3L73RU3XC3gU3uU46U4ID4XD4k74pC4tU4x75075675CU3ED3GD3JU3Oa3Va3cU3oD40D4CD4PD4cD4lU4sU4wU4-7567__03EU3HU3JU3LD3SD3ZD3jU3uU45U4I74T74c74l74tD4y7__0__03C73FD3HD3KU3QU3WD3fD3pU3z74974LC4S74c7!3__03DC3Ga3JD3LD3SD3XD3dD3kU3tU4174BC4KC!4__0", "" },
		{ 29, 42, "3DC3Ga3JD3LD3SD3XD3dD3kU3tU4174BC4KC!4__03GI3Ia3L73OD3UU3ZU3eD3lU3t73_C46I!5__03II3LU3OC3RU3WU3aU3gD3nD!8__03OD3PI3TC3WU3bC3eI3kI!9__03UD3WI3Y73cC3fI!B__03aU3cC!E__03g7!___0!___0!v__0", "" },
		{ 29, 44, "!W__05VU!F__05PD!E__05F75IU!E__05BI5EI!E__05875BI!D__052U5675A7!D__053D58C5B7!D__056D5B75B7!D__059t5C75DU!D__05Ct5FJ5EU!D__05ER5Ft5Fr!D__05ER5Gt5Er!C__05Ao5FR5Fr5Er!C__057r5Dr5BD58Y!8__04eU4kJ4sJ4zJ54U56C53C4_D!5__04TI4SD4Ta4Xa4eD4lD4ta4xU4zC4w74qD", "" },
		{ 29, 45, "!5__04TI4SD4Ta4Xa4eD4lD4ta4xU4zC4w74qD!2__04UD4U74SC4T74Oa4Qa4Sa4WD4cD4jD4nD4q74l74fD4T74WD4XD4Xa4UU4T74PU4KD4K74LC4NC4RU4XU4bU4dU4YU4VD4YU4aD4aD4ZD4WD4TU4ND4GD4D74CI4EI4IC4NU4Q74PU4OU4L74ca4dU4bU4a74X74S74L74E749747745C4874CU4ED4FC4DC4BI4ca4c74b74aC4YI4T74N74H749U43741C3-U40D41a43I43C40I4bU4b74a74YU4WU4SU4NU4IU4AU42U3zU3w73rD3sD3tC3tC3rC4WU4W74VU4UD4SD4QD4La4Ha48740U3yU3oU3ka3jU3iU3h73h74Q74RU4QD4PD4PD4ND4Ka4FU4473yC3nC3e73aD3YD3WU3WU3V74G74HU4HU4H74FD4CD4A74473wU3lI3cI3SD3Na3Ma3LU3LU3KC45U46D46D45D43a41D3-73u73lU3aC3RD3HD3Aa39a39U3773773uU3uD3tD3sU3qU3mD3iC3fC3YD3OD3ED35D2yC2xm2v72tU2sU3fU3f73eD3aD3XD3RD3PI3NC3Ga38a2_U2rI2jI2gI2f72eU2dD3PU3PU3MU3GD39D37U35I3372zD2uU2n72cC2R_2R_2Pm2OS2OC3A736U2-U2wD2rD2oU2nC2m72gU2dC2ZU2D71pK1qf1pf1pf1qc2ua2pD2iD2a72XU2U_2PN2OK2Lm2E725W1Wj1Mt!30002ea2ZD2QD2I72BN1zc1u11rc1of1k_1Vp!5000", "" },
		{ 29, 46, "2ea2ZD2QD2I72BN1zc1u11rc1of1k_1Vp!50002Kk2IS26m1vf1hc1Tc1Lf!90001n11jf1bc1Vc!_000!_000!_000!w000", "" },
		{ 30, 2, "1My!F0001Ly!F0001N8!F0001P8!F0001TV!F0001ZE!F0001R8!_000!Z0001nF1R8!D0001sM2OM1Sy!C00027M2dM3GM1Ry!B0001rb2uM3TM42M1TX!70001PF1bb1Vb1hb2kb3fQ4AQ4iM1ZV!60001SF25F2Mb2Ob2nb3lM48Q4fM5PM", "" },
		{ 30, 3, "1ZV!60001SF25F2Mb2Ob2nb3lM48Q4fM5PM1T8!50001YM28Q2nM3CQ3RQ3vM4CM4gQ5NQ62M1Lt!30001Ry1t12h83EM3bF3uF4GF4hQ52b5Zb69Q6jM!30001RX1zm2bx3Rb3vb4Bb4gF5BM5aM62M6SQ6rb7JF!30001RX1_x2zb45b4cb56b5hF6BQ6eF6-F7KQ7lF7xF!30001TX2HM3OM4WF5PM69Q6kQ7EM7aF7wF8DF8PF8dF!30001dF2QF3TF4aF5VF6TQ7JM7nF87F8SQ8gF8wF97F!30001mF2ZF3cF4fF5db6lb7hF8DF8dQ8sQ97F9BF9HF!20001QF1uQ2-b3uQ4sb60b75b7uQ8WF8xM96Q9Ab9Fb9LQ!20001WM2Sb3RQ4MF56b6Ib7Gb7vb8XM8_F97F9Bb9Db9GQ!20001yb33Q3_M4iF5OM6QM7Ob7-b8bQ91F96F9BF9DF9GQ1UF1WF1jQ2aM3RF49F4xF5qF6lF7fQ8DM8iF90M95F99F9DQ9HQ2DM2CF2KF36F3zM4aF5KF68F74M7rM8NF8uM93F96F9BF9EF9JF32Q2_F35M3nM4NM4xF5jF6NM7Jb7_Q8aF8_b96F99F9EF9IF9MF3vQ3tF3xM4MM4nM5NF5-F6kQ7Sb8Bb8nM91b99F9DF9HF9LF9PF4bM4kM4mQ57M5ZQ5-F6YF74M7mM8TM8xM93M9CQ9GQ9KM9PF9SM5RM5Zb5gb61Q6PQ6yF7FM7kF8JF8jF8_F98F9GQ9KQ9OQ9RQ9UF", "" },
		{ 30, 4, "5RM5Zb5gb61Q6PQ6yF7FM7kF8JF8jF8_F98F9GQ9KQ9OQ9RQ9UF6HM6Rb6XM6tF7GM7ZF7vF89F8aF8zF95M9EQ9KF9NQ9Qb9UM9WF74M7Kb7PF7lF82F8MF8VF8dF8xF94F9EQ9Jb9NM9Qb9TM9WF__080F8BM8NF8ZF8qF8uF8zF91F98F9FM9Jb9Nb9RQ9UQ9XF9aM__08ZF8qF8zF91F96F99F9FF9GF9NF9RM9TQ9XM9bQ9cb9eM__0__08zF99F9EF9JF9NF9SF9VF9XF9aF9dF9gF9jF9kM9lM!2__09CM9KF9hF9uF9xM9sF9nF9qF9pF9rF9tF9wF9xF9zF!2__09PM9eFAJFASMARMAKFAAFA6FA6FA4FA6FA8FA9F!3__09bF9zFAVFAcFAjQAibAZQAZFATFARFANF!5__09lMA3MAUFAgbA-bAzMBEFBJFB5FAvF!6__09_QAHbAebA_bBPMBlFC6FC5F!8__0AGMAXbAuQBNM!C__0AZMAuMBUQ!D__0BDFBpQ!E__0B_Q!n__0", "" },
		{ 30, 14, "!F__0Dt9!C__0BbfCHKCnSCdh!A__09f99f1A2hArWBKNBcm!9__08317sh8cN9eSA5SAPSAcW!8__07q77fC7wC8QS8uS9EI9RS9nW!5__07oD7jU7X77QC7GC7DC7fS81S8KI8cS91S!3__07QD7La7JU7D776770C6z76t76sC7FS7Vm7wU8VU__0__07C775772U6-D6xa6sU6mU6TU6L76DD6876TC6tN7aU80m6y76wC6pU6j76fU6da6Za6VU6NU67U5y75mU5nU5vU6Sf6Zh5X16fa6X76R76LU6ID6Ea6Ca68D5zU5nU5b75TU5b75iU5I14Rj4T86Jx6Ca65762D5xD5sU5pU5hU5Xa5NU5DU5GD5OS4w947j48r5Pz5-x5sD5o75iD5bD5W75TU5NU5Ca53D52U55D5Am3n43nr4q16YW5la5fa5aU5UU5O75JI5DI5374uD4pU4sC4gh43j3Uy4Tz5hW5sC5aa5T75NI5H75BC55C4yI4nC4aC4aU4c_3ef3Iy42z5L_5TU5b_5QU5JU5B75474-74jC4XI4RC4II4FS4Np3383jf4tN5975C74lh5HU58U4_C4u74k74OI4II4AD4073VS2v83EJ4JN4kU4r74Vm3s_57U4yU4o74eU4TD49J42D3wD3ZC2kr2px3kS4JC4VU4Gm3c_2zp", "" },
		{ 30, 15, "57U4yU4o74eU4TD49J42D3wD3ZC2kr2px3kS4JC4VU4Gm3c_2zp4yD4nD4ba4QY4DJ3yJ3pU3jD3MJ2b83MC3x745D47U3Zh2sh2CN4mD4aa4Oa44J3uJ3kD3cD3YD2V82yS3YN3813fK3OS2y_2F11Z14aD4Pa49a3qu3fu3WU3QU31W2I835_2_127z2Mf1_f28_1fh0004Px4Ca3ya3eD3Pk3K73FD2Zx2A82dK2Oz1XK!40004FD40U3kD3Ta3F739C2wU23x2041YB1N8!500043U3qU3bD3HU38731C2eU1x81Zy!70003u73ZU3L737U2wU2oD2IY1eX!80003l73PD3A72yD2lD2WU1-81Z8!80003XU3ED30a2nD2bD2QY1rX1U8!80003KU34x2sx2cU2Ta1tX1W8!900037U2wx2ix2Vx1-81aX!A0002zU2na2Za2Ra1-X1Z8!A0002pU2dU2TU22r1z81Y8!A0002ga2V72Q71vX1Z81MX!A0002aa2QU2Nr1fX!C0002VD2Oa1u81Y8!C000", "" },
		{ 30, 16, "2VD2Oa1u81Y8!C0002R72Fr1mX1V8!C0001fu1Y81UX1L8!C0001Ko!_000!_000!_000!i000", "" },
		{ 30, 18, "!_000!J0001KK!F0001qf!E0001t92Y1!A0001NX1Ut1kf2Fn2tf3TW!A0001vK2IN2mh3Fh3rN4O_!90001_n2p13GW3n94F94o15G7!70001K92693193k14If4pn5Kf5iU5ra1Nc1Q11R11Of1Lf1Mh1Lh1f12Jn39h3up4hN5IK5fm5xU64D6Da20N1-N1-W1-N23h27h2G_2c13KW3tS4b75I75nC6476IU6SU6aU!22c72bC2lC2uC3AU3VI3_I4WI5BI5qC67U6PU6bD6e76fU3EU3F73D73CC3HI3V73m747C4cC57I5kI6876PD6Za6fU6gC6gU3oY3tU3rU3qU3vC4474QD4mD5DU5c76076PD6Wa6ea6i76hC6i74Ht4LD4KY4QY4ZU4eD4va56D5Z75xU6GD6UD6da6ha6iU6i76i7", "" },
		{ 30, 19, "4Ht4LD4KY4QY4ZU4eD4va56D5Z75xU6GD6UD6da6ha6iU6i76i74dt4oY4vR51t54Y58J5HU5WI5rC68D6NU6cD6gD6iD6iU6iU6i753R5GR5MR5To5XY5bU5iC5oI6576GU6WU6eU6hD!26iD6ia5VR5eR5mR5to5-o61k5xC6676DU6PU6YU6fD6ha!36ia5uR62R6AR6Io6Jo6Io6BR6Gt6Nt6SC6aU6ga6hD6iD6iD6ia6iD6Co6NR6UR!26Wo6QR6WR6Wo6Xk6da6gD6hU6hU6iU6iI6iI6VR6dR6lR6oR6lR6jR6gR6eR6cR6bR6fR6hY6hk6i76iU6i76i76gR6rJ70k73Y70Y6zt6tR6kR6hR6fR6it6jY6iJ6ik!26iU6oU6-U7A77KD7GD7CJ75t6zt6rR6jR6jr6kr6kD6jD6jU6iU__06oU6-77GC7TU7SD7OJ7DJ79Y71t6wR6to6so6pU6oD!2__06mU7077K77bU7dU7YJ7Mu7GJ7DJ78t74t71t!4__06gD6tD78U7SJ7cu!B__06cD6oD6yD7CD!C__06cU6jY6ta71Y!C__06ea6jJ6pJ!D__06dr6ht!E__06cR!F__0", "U3217NGU4117GXU6117noV6127OG" },
		{ 30, 26, "!___0!___0!___0!R__08Dx!F__086D!E__07da7wD!E__07YD7jU!E__07RU7dD", "" },
		{ 30, 27, "!E__07RU7dD!D__07IU7N77WD!D__07HD7KD7QD!D__07GD7Ja7La!D__07FD7IY7KY!D__07CU7GD7JY!D__079t7Dt7Ht!E__07BR7FR!E__078R7DR!E__075o7Ao!F__077o!F__073J!F__06_k!___0!3__0", "" },
		{ 30, 29, "!___0!a__08WR!F__08Uo!F__08TR!F__08Ur!F__08UY!F__08QU!F__08V7!F__08c7!___0!3__0", "" },
		{ 30, 35, "!___0!b__0A8CA9uA8uA7CABmAEI!A__09juA5ZA9uABtANJATCATCAUI!8__09Ju9iZA4ZAFtATtAZIAcIAhCAkCAoC!6__08xt9Jt9kt9ot9-tA7IA9IAOCATkAYkA-CBFI!4__08fR91R9Qt9Pt9Ht9PZ9XI9gIA3CAGkAgkBCCBSm!3__088R8ZZ90t8-R8nR8nu8tZ8-I9PC9rCABkAfkB4CBOC!2__07go7so8CZ8DR8ER8Gu8Tu8am8pI9CC9aC9-kARkAvCB6C__0__079r7Ht7SZ7bt7ft7kC7uC86u8PC8fC8_C9KC9qIAEIAeCAjC__06Ju6QS6ZS6jS6qJ6yC7877TR7wY8GU8PJ8jC8_m9N_9nmA4m__05TS5UI5cS5qm5-u6AC6PC6lt7Ht7kY83J8Au8PI8hI8xS9GS9ak4oC4hD4lC4-I5BI5XS5ku68I6dI7AC7Vu7eJ7rJ8578MI8iC8yu", "" },
		{ 30, 36, "4oC4hD4lC4-I5BI5XS5ku68I6dI7AC7Vu7eJ7rJ8578MI8iC8yu43U3-D3-749I4NI4hI54S5WI61I6YC6sZ74Z7Io7Xt7qI86I8Ku3UU3VU3UU3lm40C4IC4e74zJ5Uu62t6Ro6io6zR7Co7Ot7eu7xk2lU2sU30U37m3gI3wC4HC4eJ54J5aR5_o6Mo6dR6uo76r7Jt7ak28W2I_2RI2cI33I3bC3yC4Nk4pJ5Jt5hR60t6LJ6bt6qJ72D7H71bc1bf23N2F72qD3KJ3kk4AJ4cY56t5SR5ot66I6Ok6cC6p77170000001Tf1yW2ZU3Dk3du41J4SY4vt5GR5dt5xI6CC6S76eI6rC0000001Mh1v12c_3AU3YU3wJ4Lt4mt59t5YJ5sC67I6MD6XC6kI0000001L41xN2c_37Y3WY3st4IR4it55t5UJ5mC60I6GU6RD6dC0000001Kj1yN2dJ37r3Uo3tt4Dt4eY51D5OU5j75zU6CU6NC6XC!20001x12ej36r3SR3qt4Et4bJ4yJ5KJ5iC5w768D6LD6YC0000001M41wf2bZ33R3QR3oo4At4Zt4wJ5JD5j75xU67D6LU6Zk0000001T81t42WR32R3NR3lo47o4Vt4vD5HD5jU5xa67D6LU6bU0000001UX1uh2UR31R3KR3io43o4To4st5HR5iJ5zU6AU6PU6eU0000001S81sc2UN2_o3HR3cR40o4So4sR5IZ5qU62D6LU6ZU6g70000001Ry1sc2UN2xR3FR3bo40o4Ro4uu5Su5uk6Ek6S76Z76gk0000001SX1th2ZR2vR3ER3ao40o4SR4vt5SC5uS6Du6T76a76hY", "" },
		{ 30, 37, "0000001SX1th2ZR2vR3ER3ao40o4SR4vt5SC5uS6Du6T76a76hY0000001XV1vj2ck2xJ3GJ3bt40R4RR4vR5QJ5lI67I6U76bU6iY0000001XV1vW2ZC2z73I73bJ40t4VR4zY5NU5i75xI6JC6RD6bD0000001UV1s_2WC2_73JC3bJ44t4Xt4-U5KU5g75s76376DU6OD0000001YV1th2VW2_D3Ia3gD47D4c753D5OU5gI5m75xU63U6GD0001NE1Xy1wS2TD2yD3Ka3lD4E74j759U5TC5hI5lI5q75wU66U0001TE1gk2GU2pU3CD3VD3sU4M74q75DC5V75i75oU5ta5wU65I1PV1f825I2hU38D3MD3gU43U4YU4-U5N75eD5qU5va5ua5yU66I1YV1rJ2YC31U3GU3VD3uD4JD4lU5FU5YC5m75xD5wD5vD5z767U1dK1_S2gU3773MU3gD45a4YD4-D5PU5gC5w75_75z75zC61C6AU1dc1-m2d739U3XD3wa4Ma4ma5Ba5XD5oD61763C6176176576BD1Z11yk2i73ED3ea46a4YD4vY5Ga5ZU5pD62764C64U6BU6DC6ID1Xy1yU2iU3JD3pa4Hk4eu4yJ5JU5ZU5pU63U67U6EU6LU6MI6R71UE1-C2j73MU3u74LC4hC52k5KC5ZC5nC60U6BD6ID6TD6UU6ZC1UE1yC2mU3MD3u74MC4nC57J5Kk5YC5mC5-76AD6LU6ZU6dC6iC1WE1-C2lU3ND3ta4KY4lY56U5LD5YD5lD5yD6BU6ND6bD6h76nU1ZE1x72jU3Ja3na4GY4gJ54J5KU5XD5kD5xD69U6NU6ZD6eU6jU", "" },
		{ 30, 38, "1ZE1x72jU3Ja3na4GY4gJ54J5KU5XD5kD5xD69U6NU6ZD6eU6jU1dR25W30u3KY3nY4Fr4bt50J5Hk5WD5jD5xU66D6JD6VU6bU6fU1_12mm37Y3Ur3ur4Gr4er5175HC5W75lU5wU64D6ED6PD6TU6Z72gh33Y3FY3ar3zr4Jr4jR54J5JC5a75l75wk64D6DD6KU6OU__02rm36C3KJ3iY44r4Qr4po59J5O75bD5m75xJ64J6DD6Ik6LC__02wI36U3TJ3pY4Cr4Xr4to5BY5QD5cD5oJ5zJ65J6DJ6IJ6Jk__02wC3FU3cD3xY4Ha4er4yo5Dt5NJ5bU5mY5wY61k68J6Co6Do__02-73PC3l744a4Ra4jr51t5Dt5Mt5WY5gR5mY5vJ5_r62o__0__03MD3cU3wU4Ea4Ya4sY53J5EY5OD5WJ5br5kJ5oD5tY5vo__0__03Xa3oU46D4QD4ka4-J59Y5IY5SD5VJ5aY5gY5mI5pD!2__03la3_D4Ia4ba4ta55J5EJ5ND5R75Va5aD5gD5kC5nC!2__03xU4FD4Ya4pa5475CC5LC5RI5VI5Za5ea5iD5mU5oa!2__04B74TD4nD53D5DU5L75R75WC5ZC5dD5hD5lD5nD!3__04PI4mC53C5FU5OC5UU5aI5c75ga5hD5kC5oI5pC!3__04iU5375L75UC5ZC5eC5hI5kD5lD5mD5oI5rI!4__04wD5KU5YD5gU5kD5nU5pa5rU5tU5uU5sU5u7!4__05675RD5lD5sD5uD5wD5_a61D5_U60U5zD!5__0", "" },
		{ 30, 39, "5675RD5lD5sD5uD5wD5_a61D5_U60U5zD!5__05K75eU5wU61D61D65a6Aa6DD6BD69U!6__05YC5qC63769U6AD6FY6Lt6NR6Kt6HD!6__05kU5yD6BU6HJ6LU6Ot6SR6VR6TR!7__05yU6CD6IU6NJ6RY6Wt6aR6co!8__06576G76ND6TY6ZY6eR6fR6gR!8__06076GI6NU6TD6ao6io6io!9__05wU69I6MU6Ur6dr6lY6nJ!9__05n762C6ID6Sa6ba6ia6nD6nu!8__05g75y76CD6Na6Ya6fa6ka6oD!8__05dD5tC67U6GD6RU6bU6g76iU!8__05dD5uC68U6GD6LU6V76a76cU!8__05Xa5sU65U6EU6KU6Q76T76WU6aa!7__05UU5nU5-U69D6B76HU6LU6OU6WU!7__05OU5lU5vU63766768U6CD6IU6Qk!7__05HU5dU5m75wI5_I61U68D6DD6JY!7__05BU5QD5bU5lI5tI5xU64D6AY6FY!7__0", "" },
		{ 30, 40, "5BU5QD5bU5lI5tI5xU64D6AY6FY!7__04-U5GD5SD5bI5iI5qC5zC64r69o!7__04oU55U5JD5S75b75lC5sI5zr62o!7__04dD4v759C5N75W75fa5oD5uD5zY60t!6__04QD4lU51C5EU5RU5aD5ka5rD5yU61J!6__04FU4b74v756U5JU5WD5fa5oa5xU62k!6__047U4SD4oC52U5EU5QU5gU5pD5yU6BU!6__03_D4Ka4iD4zU59U5NU5c75qU62U6H7!6__04374Oa4jD4yC58D5L75b75sC65I6NI!6__046C4SD4jU4yC5775KC5cC5tI69I6RI!6__04C74T74jC4wC5775KC5cI5vC6BC6T7!6__04FC4WC4km4xC5775LC5cC5wC6B76R7!6__04KU4ZC4lC4xU5775LU5dU5x76BU6Q7!6__04ND4a74l74xa58D5MU5ea5yD6D7!7__04QD4cD4na4-D5AD5ND5fa5za6DU!7__04TD4ga4sa52D5Ea5RD5kD60a!8__04X74ja4xa57a5Ja5YU5qC67C!8__0", "" },
		{ 30, 41, "4X74ja4xa57a5Ja5YU5qC67C!8__04aI4mC4y759C5OC5gI5-m!9__04dI4oU4-U5C75VU5p7657!9__04h74r751C5HU5YU5rU!A__04jC4vC5575LD5bU5vU!A__04mC4zC5Aa5Pa5gD!B__04s753D5Ga5UU!C__04wD56U5J75WU!C__04zU5AC5LC!D__05175DC5NC!D__056D5HU!E__05BU!F__05CU!___0!J__0", "" },
		{ 30, 43, "!___0!p__07PD7HU7EC!B__07OD7Ta7SD7KD7DU!9__076D7FD7OD7Ta7SD7MD7FU!7__06mr6wo73t7AY7JY7OD7PU7LU797!5__06XR6fo6lo6uo70t75Y7Dr7HY7JU7EC727!4__06QR6YR6gR6mt6sR6zJ72J78Y7BY79C70C6pU!3__06Jr6Rr6Zt6fZ6lJ6rC6vk6yu70U6-76uC6j76WU!2__067J6HY6QY6WJ6cJ6iY6ja6lU6o76mC6k76d76O76AU__0__05w762a6AJ6JD6La6Qa6Ua6Va6WU6YC6WI6SI6IU63U5rU__05oD5tU5yD64D6CD6Ea6Ea6HD6Ha6HD6HC6CI65I5yU5iU5QU__05hU5mU5s75zI64766D66D65U63D62a5y75qC5h75TU5GU4yU", "" },
		{ 30, 44, "__05hU5mU5s75zI64766D66D65U63D62a5y75qC5h75TU5GU4yU5VU5bD5gU5lU5rC5yU5yD5tU5qU5nD5hU5Z75N75DU4w74h74MU5PD5UD5YD5e75k75nU5k75gC5dC5V75NU5774xC4f74N747U3sU5IU5MD5RD5YC5eI5gC5bC5WC5N75E74yU4iU4RC4573pU3aa3KU5EI5HD5MC5RI5ZI5Z75V75ND5DD4wU4dU4LU3x73W73Fa34a2rD5BI5Fa5JU5PI5UI5X75SU5KD55D4hU4NU3-73W73972xU2gD2LU5A75CD5HD5KC5QI5V75QU5FD4qD4SU4073X73772qC2bU28m1lS5B75Ca5FD5HD5JC5N75Kk55U4gD4Ck3hC3GC2tD2dD25h1fj1VV5B75CD5DD5FD5GD5Gk55k4xt4St3_J3VC3072dD25D1b41QX0005DU5DC5EC5DU5ED5A74_t4qo4MR3ro3MD2vU2NC1pk1UV0000005EU5EC5EC5DC5CU55Y4vo4jo4Jo3rr3ND2tD2IU1nx1WV0000005Fr5EJ5EJ5DR5CR55t4uC4hC4KU3ra3LY2tY2I71nZ1VE0000005Er5EZ!25Do58o4xY4kC4MI3vU3P72vY2JW1iN1PE0000005Er5Do5Co5Bo0005Ao4-o4oJ4OC3z73TC2wC2M_1iN1MV00000058Y56o55R!20004wa4iC4I73vU3RI2yC2NC1kc!20004_D4-Y4-r4xY0000004mC4XI4BU3oU3OC2yC2PN1mf!20004qD4qa4pa4lU4mD4ja4Va4GC3zU3cU3A72nU2EI1eh!2000", "" },
		{ 30, 45, "4qD4qa4pa4lU4mD4ja4Va4GC3zU3cU3A72nU2EI1eh!20004fD4ea4ZU4VD4Ta4OD4CC40C3kU3PU2_D2bU24N1dc!20004VD4SD4MU4GD4CD4273tC3gI3NC38U2nD2OS1zc1Xc!20004L74EC48C40D3uD3jC3WI3JI35I2vU2WU22N1gh1My!20004BI44m3ym3qa3ea3P73D72_72r72f72B71n41WV!300040I3wm3om3fa3PU3BU2xU2mD2XD2IU1wK1c1!40003rC3lC3dC3VD3CD2-a2nD2b72LC28m1o11Uf!40003h73cU3WD3RD3Ba2-a2iD2ZU2PC2A_1nc1Qf!40003V73VU3UD3PD3D72-C2oC2aU2QD2Em1pc1Qc!40003KC3JU3LU3EC3EI3DC31C2pC2aU2ND26f1kc1MN!300037736U38U3D73FC3EC3DC34C2sC2dU2QS27f1kf1NN!20002sU2tD2xU31J37D3BU3CI3BI35C2sC2bC2R_21c1fc!20002dD2ea2kD2pJ30D33D38738I37C32C2mC2TC2Bh1h1!20002OC2O72VD2cD2pY2xU2_U3473273072wU2eU2KS1vf1LK0000001qc1pc1r12Bu2au2nI2pI2q72sD2uU2m72f72SC2GW1pc1Sf!20001Ot1ZK1-f2G_2Jm2Mh2XD2Z72TC2Lm2Df25f1qc1Nf!40001ON1kW1nh1rc27W2DU26I1-11tf1kf1R1000000", "" },
		{ 30, 46, "!30001ON1kW1nh1rc27W2DU26I1-11tf1kf1R1!80001Kc1T11sC1nh1ec1Xf1Nf!B0001Tr1Qo1N8!_000!_000!_000!o000", "" },
		{ 31, 2, "!E0001wh2Zm!D0001ZF2OF3AT!D0001pF2gM3TF!C0001OF29F2zF3rQ!C0001wM2iF3ZF4Rb!B0001qb2aQ3OF47F50Q!80001aM1gQ22b2hb3LM3-F4lM5bb!70001fM27M2Pb36b3cM3xM4cQ5Sb6Pb!60001gQ2BQ2kF3GM3rM4CF4dM5Rb6Jb76b0000001rF1sF1kM1rM21b2IQ2oF3OM3wb4VQ4rF5QF6Bb72M7mb0001sF2PF2RF2RM2Zb2rb32Q3XF40M4aQ54M5eF6FF70M7ZF8PF1nF2QM30M34M3Kb3cb3pb3wQ4OF4mF5IF5nF6RF71F7bF8HF8_F2OM32M3eM3zQ4Sb4cb4jb4sQ5BM5VF62F6XF79F7mF8KF8sF9cQ3GM3oM4QM4yF5NF5aF5gF5nM60b6Lb6uQ7MF7vM8WM8_F9TM9vb42M4gM5FM5pF6LM6hF6mF6tQ78b7YQ7tF8FF8fM92M9WF9rMAEM4iM5KM5zb6dF7Eb7gF7sF80F8GM8bM8uF8_M9KM9iM9wFABFAPF5PM62M6lb7SQ89b8hM8rM93F9JQ9YM9hM9pFA2MA9MANMAVMAhQ", "" },
		{ 31, 3, "5PM62M6lb7SQ89b8hM8rM93F9JQ9YM9hM9pFA2MA9MANMAVMAhQ62M6lQ7ZQ8Gb8yQ9NF9WF9iF9uFA0FA5FABFAIMAVQAabAeMAnb6jM7KF86Q8qQ9HM9bF9mFA1FA7FABFAHFAKFAQMAZbAdbAkFAtb7JF7yM8iQ98Q9XM9qQA2QABFAGFAMFAQFATFAXMAcbAgQAqFA-Q7xF8aM91Q9OQ9jM9xQA3FA9FAEFAKQAPMATFAXFAcQAiMAvQB7M8dF93F9HM9aQ9mQ9xMA1MA6FACFAHQAMbARFAWFAbFAhMBDM__097F9HM9Sb9bb9nb9vQ9_bA4bA9MAFFAKFAPFARFAVM!2__09HF9Qb9Ub9cb9kb9rM9-bA3bA8QADFAHFAMF!4__09LQ9QM9UM9bQ9iF9rF9-MA2MA7M!7__09GQ9MF9SM9Zb9kQ9sMA0QA3F!8__09GQ9Kb9QM9XM9hM9rM9_F!9__09HQ9MM9SF9YF9fF9mM!A__09JF9PM9UF9aF9gF!B__09MF9SF9WF!D__09PF9UF9YF!D__09SM9WM!E__09UF9XF!E__0", "" },
		{ 31, 4, "9UF9XF!E__09WF!___0!___0!___0!___0!E__0", "" },
		{ 31, 13, "!___0!___0!O__0000!F__0000000!E__0000!___0!6__092y9ShBbNBXC!8__0Dt9E2WDMNCGh9k18t8B3NBOCAfCAPYAVtAZtAdZAluBD4BrN__0", "" },
		{ 31, 14, "Dt9E2WDMNCGh9k18t8B3NBOCAfCAPYAVtAZtAdZAluBD4BrN__0CdhCQnCR1C2KBBz8oK9ZrAvkAJk9sJ9vY9yYA2tALCAmkBK4CB1BcmBY_BamBUUAqK8Jj8f4APC9rk9fk9kU9qU9qk9zIAMkArSBc1AcWAjkAtkAmk9Lz7ry9Lh9zm9fk9Zk9dU9TU9Vk9kU9_UATDAxN9nW9hSA0kA1S81f7Qy9hm9XC9Sk9OJ9Gk92k9CC9Qk9hkA9DAck91S9Hk9UU9EK71l75493N9MC9Gk99C90I8hC8r794k9OC9rkAGk8VU8-U9FS8416Dr76f9GN9Gk90u8lu8j78BU8DI8l792C9cCA0k80m7bz6P15Ol5dy8Uf95k8yD8dD8SD8BU7gS7f786U8hk9979fC5X14qj4zo5G482K8uU8fD8Sa80D84D7gN6vf7377ZD84U8d791C4T84nj7Jh8BS8IS8EC8BU7-C7nS7Vf6oz6G_6Vk6_k7Wk82U8UC5Pz6b17YS7ta7yU7rW7817V_7ID6gf6Gk63a5-D6KJ6mk7L47qm6YW6qI6uU7O77YN7E_6tm6x76YS6Hk63D5tS5mN5lW65k6WS6-S5sC67W61f6qC5ez69h6HS60m5gS5RS5Cm4kz4Yn4dn5215WW5z45b_5Sz5Sz5JK3z13i94i157S4nC4Z_46f3cz3Rn3b14214V151j4lh4Hz4T931z2V12Az2sz3l93Xz39z2nz2S12c_2oU3143Wj3-j3s_3AW2Th1g10000001Tz1vn1d90001Sf1jf20N2CD2PD2eu32j2zp2MW1YW!80001KK1cS1p_20_2EN", "" },
		{ 31, 15, "2zp2MW1YW!80001KK1cS1p_20_2EN2CN1ZW!C0001Lh1Zf1Z1!_000!_000!_000!z000", "" },
		{ 31, 18, "!S0001Kr1SX1WV1T81Ry!80001Lf1Sf1af1jf1nK1sK1tc1v_0000001S81UV1VV1WV1VV1Wt1a11gf1lf22f2AN2FI2Q72Wh2YU1KK1kf1ym1_U20U1-D1zU1wD1wS20W2F_2Vm2fC2oC2v733C36U1qf2KK2hI2sD2qU2rU2k72kD2iI2mC2_72-736D3Ga3P73WC3cU2Y133_3YI3fC3d73c73VU3UC3OC3T73Q73Ra3ba3la3uD3_D46U3TW3zm4DC4MI4LC4LU4HD49U47U3-73x73za48D4G74Ma4UD4d74O_4m74z751C51752U4-D4q74i74Z74V74ZD4f74l74rC4zC55U5G75TU5ZU5YU5ZU5XU5VD5Pa5I75BU52U50I52C5675AI5JI5Na5ra5_D64U63D61U5_U5zD5va5nD5hU5YD5TI5RI5RC5WI5ZC5ga6Da6N76O76T76VU6S76PC6J76975_U5vD5nU5nI5lI5mU5pU5ua6aU6a76ZC6d76dU6dU6a76V76Q76JU6CD64D5_C5zC5zU5-U64D6fU6ga6ha6ia6hU6hD6gD6dD6YU6TU6OU6IU6DD6AU69769C6D76gU6ha6ia6iD6i76i76hD6gD6dD6YU6VD6RU6KJ6IJ6HU6H76K76i7!66iD6gD6dD6aD6WD6SJ6QJ6PJ6OJ6S76i7!36iD6ia6i76ia6hU6gU6ea6ba6ZY6WJ6WJ6XJ6c7", "3V317LR7V117H2" },
		{ 31, 19, "6i7!36iD6ia6i76ia6hU6gU6ea6ba6ZY6WJ6WJ6XJ6c76i76iU6i76i76iU6i76iU6ia6ia6hY6Tr6ea6ca6cJ6fJ6iJ6nU6ia6iU6iI6iI6iC6i76iU6iU6i76iD6Ur6hD6gD6jD6nJ__0__06ia6i76iI6iC6i76i7!26iU6i76j7!5__06iD6iC6iC6iU6iU6iD!A__06iI6iU6iC6iD!C__06i76iD6iD!D__06iU!___0!___0!e__0", "00217N270117E231217Jo51127dZ81117J232117MZ62227K292117Ko03117GG13217Xo53117K224117T8A4137KGC4117M265237I226217j296117Jo27217L257117Oo08117G238117KG48117h288117Po29117L279117MZ3A317L2" },
		{ 31, 26, "!j__0AGZAEZABtAJtAPJ!8__0AOZAAZ9_Z9uZ9kZ9jt9vtA0J!6__0AHZALtACt9zt9hZ9Vt9KZ9It9St9ct!5__0A6uADZAEtA5t9lt9Pt9At94t97J9Et9LZ!4__09stA1tA7tA7t9tR9VR98R8yR8xt8-u93J95J!3__09au9lZ9wt9_R9sR9bR9ER8wR8kR8kJ8mk8pk8m7!2__09ID9TZ9dZ9ot9nR9aR9LR91R8jR8Wt8Tu8US8UC8WC__0__090a9At9It9KZ9VZ9TZ9HZ94t8oR8UR8EZ85C7-I7-C89U__08h78uY90J98t9BZ9BZ98Z90Z8st8bR89t7wu7hC7bI7XI7fa__08aU8mk8qY8xY8-Z8yk8l78f78Wk8CJ7rt7YU7K77AC6_771C8Dx8UU8dC8fa8lY8nJ8ZC8N78D783k7mJ7TD7BJ6rk6YU6KU6II86D8O78Va8Xx8YY8PC88C7x77qU7gk7OU7376lU6Fm5sD5Y-5Km7wD8EC8LI8ND8Pa8AD7tU7g77YC7J76_C6d76Dm5V_56a4Xy4Im7jU83C8AC8CC8FC8277k77TU7E76_76c76DC5X_4n_46d3TT3GM7dD7y785U83785C7w77eC7NU78D6kU6JD5ba4nm46_3SC2mm2KU", "SM427RTQN217RT" },
		{ 31, 27, "7dD7y785U83785C7w77eC7NU78D6kU6JD5ba4nm46_3SC2mm2KU7WD7qD83D80x7ya7pC7ZI7I76-x6Wx5vm4wU4E_3S_2m_1w_1WW7QD7hC7-a7yx7ux7eD7OC7DU6px6Ka5Q_4VS3n72rS1z11Qt0007La7Za7pU7qD7ax7Pa7G774U6dD6475B74JC3Wd27d1Ut1KX0007KY7ND7bU7cU7QU7IU7AU7076UU5yU52x45U33S20_1TZ1KE0007JY7LY7NY7QU7MD7ED7A76z76aU6575774CC3R72W_1l11Or0007Ht7Jt7Lt7Lk7HD7Ex7Ba6x76b76F75R_4VW3cm2xU2Ah1bf0007FR7GR7Ht7Iu7Gr7Dx7Ba74C6q76NU5nU52m4AW3MC2Ym1jK0007DR7ER7ER7Ft7Eo7Da7Ca77D6zD6bU5xD5ID4h73pS2zW21K0007Ao7Co7Co7CR7Dr7DJ7Ca7Bx71a6lC6DD5ZD4nI40J31h1_f00077o79o7Ao7BY7Cx7DJ7D77Dx75x6qC6PI5lU4y_44S31W1uW00073J76t77Y7Ax7Ca7DI7EI7GD79x6xa6XU60U55m4Gm3WT2Vy1WQ6_k73k76a79x7CD7E77HD7ID7Ga74x6lU6AU5OU4bC40U3Ey2FQ__071J74a79x7Ca7GU7KU7KC7IC7G76_U6cU5r753S4KI3q72xd__06zD73U79D7DU7H77L77NC7LC7KC7D76wU6O75VS4fm41C3AQ__06zU73D78U7EU7IU7MD7SU7SU7Ta7RD7B76lU63S54_4Em3Jb__06-a74D7AJ7ED7ID7QC7c77ca7pa7pD7X77676WD5e_4gm3zx", "" },
		{ 31, 28, "__06-a74D7AJ7ED7ID7QC7c77ca7pa7pD7X77676WD5e_4gm3zx__0__076D7BY7FJ7M77ak7lD7ya8Ca8BD7wU7Yx70a66W59W4PD__0__07Bx7Er7HY7Or7bo7st87Y8PY8a78HU7xa7RU6kW5rN4iT!2__07Ir7Io7SR7io7xR8Er8ZY8m78bD8FD7rD7Em6OW5I8!2__07Ro7Uo7gR7vR7zo8Go8et8r78nU8PU82U7a76hI5ua!3__07go7tR7wR7_o8Io8cr8r78o78R782U7Z76vC647!3__07tR7vt7vt82t8Lt8ft8pD8rU8T78677a76-76RS!4__07-J7_J8AJ8SY8hY8mY8nU8W78977gC7AC6qD!4__08Da8AD8J78Wk8dk8fk8fC8RI8AC7j77C76qC!4__08Ox8MD8UC8YI8W78VC8TI8GC86U7lD7F76r7!3__08S78TU8T78SU8R78PU8MU8BU8477-77mD7JU6uU!3__08Ja8KU8KC8JD8ED8CU81D7qU7g77X77HU76a6na!2__08Gx8Ex8BD88786U83D7rD7dD7QU7976wC6g76Sa66U!2__08Bx85D7s77rU7pC7l77YU7LU7CU6tD6bU6G75tS5GS!2__08277h77ZD7YU7V77T77IU79770U6jU6H75tS58m4RS!2__07p77a77Ua7Pa7LD7FU77U70U6sU6RD61D5NJ4lZ3uZ__0__082U7ma7WD7Rx7Ma7HD7CD74D6v76iU6ID5iU53J4G43OZ", "" },
		{ 31, 29, "__0__082U7ma7WD7Rx7Ma7HD7CD74D6v76iU6ID5iU53J4G43OZ__08MC85U7nU7WU7Qx7Kx7FC7AU6-a6na6ZD5_75QU4iZ3mZ2_Z__08R788U7qU7ZU7SU7M77HC7876za6na6PD5s75Hk4WZ3jR2sR__08UC8FD7yD7hx7Xa7QD7HU77U6yD6bD6FU5nC58C4Ou3bu2qJ__08SR8Or8Cr7xx7ix7Ya7Ma76a6t76YI67m5YI4jI3zu3Bk2YD8WR8To8Oo8Jo8Cx7yx7ja7TD79U6p76OI5xI5AI4II3Xu2yD2GW8Uo8RR8Pr8Jx8CU7_U7kU7Q775C6i76F75cU4m73xC3EC2a_1rf8TR8SR8Pr8G787I7y77f77L76_C6a760D5LU4VC3fI2v_1-_1Pd8Ur8Sr8Hx86a7-D7n77X77DU6r76OD5mD52U4F73UD2hm1mW0008UY8J784x7wx7i77VC7ED6zD6ca68a5XD4oU42D3Pa2fS1qh0008QU8BU7zD7jC7V77FD71a6pD6NU5xU5IU4fD3_a3Ma2jk1vf0008V78D77-U7mC7VD7Fx71a6pD6OU5tD5FD4hD46U3Sa2qa26W1Xf8c78MC84C7o77ZC7Ja7376pD6LD5qD5ID4mD4C73aD2ya2Nk1vh__08SC8AC7vC7g77PC7776tU6OU5w75NC4uU4Pt3oZ3Ku2su2Tm__08Z78HC80C7oC7WI7DI6yU6W760C5Uk4_k4fR4CJ3n73OC2xI__08g78O78477q77ZU7JI71I6bC6Ct5mt5Gt4xr4Zu4AI3n73P7__08nD8WU8B77sU7a77J773C6lC6Mt5-t5XY5Fr4yk4XI46I3h7", "" },
		{ 31, 30, "__08nD8WU8B77sU7a77J773C6lC6Mt5-t5XY5Fr4yk4XI46I3h7__0__08e78OD83a7j77SC7AC6tt6Vt69R5mY5Rt53J4c749U3aD__0__08m78bU8Ha7y77c77Kk74R6lR6Pr5wr5QY51J4ZU3zD3La__0__08t78k78VU8A77pU7TU7Dt6xt6co64Y5WY4xk4KU3iU34D__0__08-C8mC8eI8M780D7fJ7Gt6zt6Xt5wJ5LJ4f741C3QC2-U__0__094C8pC8eI8UI8Gk7pJ7PJ6_t6QZ5kJ5374O73mC3CC2bW__0__094C8qC8U78JU88D7lU7JU6yU6IY5aD4w74C73e738U2Rm__0__092C8fC8F782D7vD7aU7IU6rk69k5XU4u74C73eU3572Tf__0__08zU8YU86U7v77m77W77F76fC6775WU4rU4DU3fC3972Rh__0__08-k8UU81U7qU7fC7S77976b76575TU4tU4HU3iC3EU2WU__0__08mU8I77_U7ra7gU7UC7976l76AC5cC4zD4LD3nU3LU2cN__0__08YU8A780U7sa7ia7WC7DC6qU6O75rI5F74dD41D3UU2nU__0__08L78B78277tU7jU7Y77HI6v76U76475WI4vU4KD3jD37I__0__08N78EI8477wU7lU7aI7Jm6-C6aC69C5hI58I4WD3sa3QU!2__08II88I7-77oU7bI7JI72I6fI6DI5kC5EC4cU40U3RD!2__08MI8BC80C7rI7aI7JI71C6cU69I5g75974XC3zC3M7__0__08i78XI8HI83C7uC7bI7HI6-C6YD64U5X74z74O73k73BC", "62238sT75118sT6E168zT5J128zT6K118zT4N168jT" },
		{ 31, 31, "__0__08i78XI8HI83C7uC7bI7HI6-C6YD64U5X74z74O73k73BC__0__08uk8iC8UI8EC80C7lU7Pa73D6b76975W74uU4GU3eU2wI__0__093C8sC8cI8PC8AC7vC7aD7CD6i76C75WU4vU4HU3fU2sm__0__09HC92C8rI8bI8NI87C7nI7M76t76II5eC4yC4KC3fC2r___0__09bC9Lk98C8uI8bI8MC7_C7f77E76eI5q_55I4RC3h72x___0__09zC9fk9Tu9BI8wm8im8QW7xN7YI73_6C_5Qm4Vm3km2____0__0AcCAGk9_u9lm9Um9Im9A_8g97yN7UW6VN5fm4mm3rm32m!2__0AyuAfuANmA5m9zI9uC9Mh8eN7wN6xN5_N51m46m3Dm!2__0BcuBMZB7uAomAOmAGk9tf8wK8GS7HW6J_5IW4Ij3Lm!2__0CGCC7ZBvtBfSBB_AhmASN9Qz8UK7XN6YW5ZW4UN3WW!2__0CjuCiuCZuCMkBtIBJIAnI9iN8j_7lj6lj5o44l43n4!2__0CbuCcuCaSCKCBtCBICAem9e_8hC7n46wZ60Z514404!2__0B_mB__B__Bx_BiIB6IAVm9Wm8fm81u7AZ6K45NW4QN!2__0B7IB7mB7_BAIB3IAdCA4I9Nm8qI8Eu7UZ6f45mm4x_!2__0AMIANCAPIARIAQIA1C9kI9HI8hI8GI7hS6wS66u5Iu!3__09eI9gI9pI9pC9YI9KI8qI8TI83I7jI7Cu6Ou5aJ!3__090I96C9B79EC90I8pI8UI8HI7-I7kC7Fu6eu5uY", "ML1599TMS1299T" },
		{ 31, 32, "!3__090I96C9B79EC90I8pI8UI8HI7-I7kC7Fu6eu5uY!4__08fC8kU8hC8WI8PI8GI86C7xC7hC7AC6kC6EU!4__08BC8F78AI8CI8CI86C80C7rI7WC7AC6lC6G7!4__07oI7rI7uI7uI7vI7rC72I6sI6hI6XI6Jm60C!5__07bI7cC7bC7UI6yC6nC6bI6Qk6Ek61I5mI!5__07T_7TI7Sm6tI6i76VI6FI64U5uk5eI5TI!6__07Mm7A_6jC6RI68m5uI5ZS5MN5eW5Cu!7__06_I6cZ6DR5tt5Cu4aY4Ly4Ay3y4!8__06Ut63R5Qo4p84tj4wK59z5B1!8__06GR5sR5385Ao5sZ61u64U5_C!8__062R5fo5A85kR6Ct6SY6T76N7!9__05L85jo62R6TZ6qJ6mk6f7!A__064R6HR6mR77J7GJ7NC!A__067R6YR6_R7CJ7Ku7JI!B__06ut70C7GJ7Hk7HC!C__071I7GY7GU7GC!D__0!27GC", "JN117CHKO127CHLP227CHNQ227CHMR117CHNS117CH" },
		{ 31, 33, "!D__0!27GC!F__07GC!___0!___0!___0!-__0", "" },
		{ 31, 36, "8yu!F__08Ku8bu!E__07xk85C!E__07ak7iU!E__07H77S7!E__07177E77PU!D__06rC72C7BU!D__06kI6w775U!D__06dC6qU72D!D__06XC6kC6-D!D__06YC6kC6xJ!D__06Zk6nJ6vY!D__06bU6pU6sD!D__06eU6oD6rr!D__06g76oC6tr!D__06gk6nC6uJ!D__06hY6nJ6uu!D__0", "" },
		{ 31, 37, "6hY6nJ6uu!D__06iY6na6sY!D__06bD6jD6nD!D__06OD6bD6jD!D__06GD6T76eU!D__066U6ND6dk!D__065I6LI6bJ!D__066I6MU6bD!D__067U6MD6bJ!D__06AU6OD!E__06BD6PY!E__06ID6WU!E__06R7!F__06ZC!F__06iC!F__06nU!F__06jU!F__0", "" },
		{ 31, 38, "6jU!F__06fU!F__06Z7!___0!___0!___0!z__0", "" },
		{ 31, 42, "!___0!___0!t__07EC7AD76I!C__078C75D71D6xU!A__06uo6-r6_a6wD6r76lD!9__06kt6nR6rr6oD6j76eU6ZD!8__06go6iR6iY6fD6aJ6VU6QD6Ma!7__06gr6dr6YY6UY6RY6LJ6IU6DD69D!6__06oJ6fY6WY6TJ6NU6Ia6ED68a63U5-7", "" },
		{ 31, 43, "!6__06oJ6fY6WY6TJ6NU6Ia6ED68a63U5-7!5__06vY6mY6aY6SJ6MC6H76CD65D60D5wC5sC!4__070U6t76hk6Wk6MD6GU6A765D5-D5u75iU5TU!4__071I6qC6fC6R76Ia6Ca64Y5z75rD5jD5MU54U!3__07776-I6nC6a76N76Ea66Y5-D5pD5hD5O75274k7__07IU7E779774770I6nC6ZD6MD6EU66D5sD5ia5PD54C4lC4Q77EC7C77777176_C71C6v76gD6RD6GD60D5lD5TD56D4mC4TC4877DU7876-76sU6sC6xI6yC6oD6Ya6C75vC5d75Ka4ua4X74C73nU7FU7476nU6iD6iU6nI6tI6oC6eD6IC5rC5Y758a4fa4J73sU3OU7976t76bD6ZD6XD6SC6ZC6XD6MD6775mC5Ok4uJ4Qk3z73WU3577276iD6SD6Oa6Ca65a65C63D5yD5l75OC54C4ck4873h73FC2sC6pU6VD6CD62a5ua5ma5iD5dD5VD5FD4uD4ca4Ha3na3PU2_72bC6WU6CU5s75h75YC5Na5FD55D4u74dD4Na48a3oa3Qa34D2iD2OW6AU5t75W75JC55I4t74k74Y74L747U3vD3hD3Oa36D2qU2e72Bh5rU5V756C4tI4aI4QC4D74273rC3fC3TC3FC2zC2qC2eC2GC1h15QU51C4gI4MI45C3v73l73Y73PC3EC2_C2qC2jC2ZW2B_1mI0004yU4WD4AC3v73b73PC3G73872-U2r72f72UC2L_2Af1lf1K4000", "" },
		{ 31, 44, "4yU4WD4AC3v73b73PC3G73872-U2r72f72UC2L_2Af1lf1K40004MU4273j73MU3872_72vU2nU2e72Sm2GU25I1_f1mf1PZ0000003sU3aU3K730C2lC2bC2WC2QC2J_28c1vh1kr1ct1Sy!20003KU37D2x72eC2LC2BC29C26C1-h1pc1b41PX!40002rD2lD2aI2FI1z_1th1qK1nS1eK1Rf!60002LU2CN24_1nW1ff1b11Yh1RX!80001lS1ij1eW1V11N1!B0001VV1SE1NE!_000!_000!c000", "" },
		{ 32, 1, "!_000!_000!-0001Qf1e11mf1n71nf1k11ic1kc1n_1nK1oK1oF1qF!20001R127h2Ih2Th2RK2Q12Q92Q92Rh2Um2Xp2WF2YF2YQ0000001YW2D_2oI3373Kh3Sn3Vn3Sn3P93Z13Yz3W63Kb3Kb3JQ0001nh2NW2ym3Ym3xf4Rh4eh4fn4iz4r14-z4zn4xl4cb4Lb4Fb1tI2Ym39_3j_4Oh5195Yz5kz5-16Bz6N16T66Ob6Hb5wb5fb5Ib2Zm3G_3__4ZN5g16Wz6uz7Cf7V17g184f8J17r67lQ79b6db6Jb", "" },
		{ 32, 2, "2Zm3G_3__4ZN5g16Wz6uz7Cf7V17g184f8J17r67lQ79b6db6Jb3AT3-T4op5mf7817tz8J18df91f9Oh9uhAB69l69Dd8gb7xb7KQ3TF4KM5YB6mz8C991n9bz9-1ADNAcNA-nBMKA_QAYFA2b9Eb8Ub3rQ5Fb6W67w19AKADhAg1B6NBHmBehC0zCShCAbBdbB8bAWb9lb4Rb5sb7FQ8Yb9iQAeUBFFBeaBlFC8bCdQDDMDQbC_bCSbB_bBPb50Q6Kb7gb8ubA4QA-MBObBmFB-MCOMD0FDfQDsQD-bE7bDebD9b5bb70b8Ab9JbAXMB1FBRFBsFC2MCSFD0FDVFDbMESbEhbEbbF1b6Pb7Xb8hb9rMAeFB4FBUFBvFBzMCFQCfMD9MDtbFHbFLbGMbHKb76b87b9FQA5QAmFBBFBdMBvQB-FC5QCYMD6bEabG3QH8MIHQJNb7mb8qM9mbAXMB0MBOQBebBsMBxFCEFCiFD9QEXbG2QHDMIhbKQb8PF9JFADMAmFB8MBMQBaQBoQC2FCPFCrFDIQEWbG0bHebJpbLJb8_F9tMAVFAyQB8MBKFBXFBlbBzbCLQCuFDTFEIbFwbHtbJtbLJb9cQAAbAiQA-QB9MBKMBUFBhbBtQC4MCjFDNFECbFvbHibJWbLEb9vbAQQApMA_MBAMBKQBUQBdFBnMC4b__0DJFEFbFsbHYbJBbL5bAEMAWMAoMAzMB8FBIMBSMBaFBhM!2__0EHbFobHSbJ9bKnbAPFAeMAqMA-FB8MBJMBSFBXF!3__0ENbF-bHXbJ8bKqbAhQAnbAuQB2bBAQBKMBRF!5__0G3bHebJGbKtb", "" },
		{ 32, 3, "AhQAnbAuQB2bBAQBKMBRF!5__0G3bHebJGbKtbAnbAtbAyMB3MBCMBJM!7__0HlbJMbL1bAtbAzbB0QB7FBEF!9__0JibLNbA-QB1QB3M!D__0B7MB1F!___0!___0!___0!Q__0", "" },
		{ 32, 14, "!G__0CB1DN1!D__0LvRBc1CozDrzEg1Fa1GU1HV9IjzJrjKduLEJLsYLxJLzJL_uM1tLzRAxNBozCs9Dm9EY9FofGpfH-nJKfKZULLYMEYMKDMJDMDDM8JMLJAckAzNBy9Cq9De9Ep9GI9HXzJMhKxJLsTMuYMuDMrDMnUMrUN1kAGkAfkB4hBznCsnEAzFjnHB9JF1LLBMZdNV-NUUNVCNVCNcCNjmA0kAQCAsCBPWCB9Dj1FO9Gu9IziLddN8dO7YOEDOGIOPCOVCOeI9fC9_CAPCAvSBgNCv9Eq9GchI_dLXdNJyOQYObkOXCOPkOGkOJI91C9YC9yCAMUB2NCC9DsnFqzIM6L1dMbyNkYNmmNa_NnCNfkNgI8UC8vC9LC9qDAOWBa1Cz9F81Hf1KAiLhBN3-MvmMf_Ms_M_CMzS7qm88_8X_9049fNAe1C5zDZnFhnHOzIl1KMzKg1KpfKizKpzKPh6-S7FS7aK85h8i19fzAn9BunDEnEG1FI1GN9GM9G99GInGHnFqn5z46946RW6nn7Kn7rz8zz9fzAlzAwzBd9CL9CB9B-zC71C71C3951j5B45Uj5eN5xn6Nn7717S185z8R18818S98Iz83z8718Jf8Df3-j4Fm4Qh4Xn4f94sz5Nz5d15x16315w15p15n15kf5az5bz5en32j3EW3HW3H93Pz3az3hz3-n45z4Dz45145141f3_f3n13h13j12EN2Kf2Kh2Fh2Ef2OK2aN2i12lz2m92b92K12If2If2B12N12Rj", "" },
		{ 32, 15, "2EN2Kf2Kh2Fh2Ef2OK2aN2i12lz2m92b92K12If2If2B12N12Rj1Zf1nc1q11mf1ff1Wh1UN1cf1Yc1X91V91jc1a11Yr1aK1oc1tK!F0001Kf!_000!_000!_000!j000", "" },
		{ 32, 18, "!70001Pc1Pf1Qf1W11Uc0000001Mc1Oc1Ry1MZ0001QX1XE1WV1WZ1dc1kc1nf1yf23c21c1yc1rc1sc1r11v_1wN1x11xf1vS1wS1zm25W2Nf2Wz2cz2e92e92az2az2Xn2Qn2YU2dD2gm2dm2d72hI2kW34h3Uh3tf3xf3zf44h49K4Ah41f3q936U39U3DD3HD3GD3MC3ZJ3_J4PJ4sS4x74xS4wm50_4_m4zS4t73cU3ga3ra3rD3xD40J4IJ4gJ55S5US5g75fS5k_5s_5sm5tS5np46U4FD4OD4TU4dU4nJ4_J5PS5pS6BS6LS6QS6cS6kS6lS6km6oW4d74nC4vC4z758U5PD5j76376U76nS6mS6r76_D7A77I77RU7ZU55U5BC5H75UU5jU5xD6H76dD6z77FS7CS7GD7PD7Z77iS7rS7-S5Na5Va5h75tU65U6JD6dC6ya7NU7cC7VS7XU7i77qS7ym84m8G45ga5qa5zU6BU6NU6bC6v77E77YC7pC7jC7j77sS7ym84m8Fm8P45ua60U6876JU6WU6kI74I7QI7kC7_77y77u77_78578FS8Nu8at64D6AC6G76QU6d76sI7FI7d78278I78C78878CU8EU8MS8Vu8lZ6D76J76P76YU6kD71D7RU7sI8MI8Xk8SC8NC8OC8Rm8Vm8iS91S6K76QC6XC6gD6vD7CD7a77zI8Sm8iU8g78bC8dm8bm8jm91S9MZ6S76Z76f76rU74U7N77j785C8U78o78oC8pS8nm8nm9149Ju9bt6c76jU6oU6-U7C77QC7nC86I8RD8j78oC8pk8rk9149Lu9XZ9mt", "" },
		{ 32, 19, "6c76jU6oU6-U7C77QC7nC86I8RD8j78oC8pk8rk9149Lu9XZ9mt6nU6sD6xD75U7F77UC7oC85m8OC!___0!___0!___0!___0!6__0", "" },
		{ 32, 20, "!n__0B1Z!E__0BFtBTZ!E__0A-RBFt!D__0B4ZAzZAuZ!D__0B0ZAvZAKZ!C__0B2JAqZACZ9kZ!C__0ApZAIZ9hZ9WZ!B__0BLuAkJA7t9dZ9Ut!A__0BlCBYuAxtAFt9cZ9JZ!9__0BokBpJBbJBAZARR9mZ9GZ!9__0BskBrJBdJBMJAbu9wZ9PZ!8__0BgUBkUBlUBXJBKJAeC9_t9TR!7__0BaDBZUBcUBdUBSJBFJAfJ9_J9St!7__0BNkBOkBGCBECB1CAokAL49ok9JZ!6__0AZCAakAXkAVkAXkARkA7k9kk9OU8zZ", "" },
		{ 32, 21, "!6__0AZCAakAXkAVkAXkARkA7k9kk9OU8zZ!6__09_UA0k9_CA2kA5k9yk9gk9MC91C8fk!6__09oU9lC9iC9ek9ik9Uk9JC90C8gC8HU!5__09bk9YC9TC9QC9Mk9Ik9AC95U8pC8TC80C!5__09QC9NC9Jk9Ek9BD95U91D8-D8jC8GC7nC!4__09Ok9NU9Jk9Ek97U91U8tD8oD8i78NC7_C7ZC!4__09OU9ND9Jk99C8yU8lC8ZD8UU8CC7sC7YI7Cm!3__0AAJ9kJ9NU9Jk8wC8jC8SC8GU81C7jC7SI7OI6wJ!3__0AQt9xt9aZ98k8nC8VC8EC7pC7TI7Bm6tm6nm5-b!2__0B0YAgtA8t9kJ99k8e78MC7tC7FC6m_6G_5zm5jk4x8!2__0B1ZAoZAJJ9pJ9AJ8Zk84C7UC6f-5um58F4qb4cQ46F!2__0AxZAoZAKZ9fZ92J8PC7qC6wy5fT4ld3rM3Wb3Ab2_F!2__0AsZAnZABu9Wu8uu8AC7K-6D-5ES42b3Na33U2pU2w7__0__0AttAotAftA9C9Sk8r78DD7JU6O_5GN45M3WD3HD33U3AI__0__0AsJAokAbkA9U9TU8sC8K77VS6QK5HK4Ga3gD3Ua3I72s___0__0AtkAwDAjkABk9cD8zD8O77mS6mx5iM4hF42T3g-3Qx2nF__0__0AvkAyDAokACk9dk93U8Zk84C7MS6dk5-y5PF4zQ4PF3q-", "" },
		{ 32, 22, "__0__0AvkAyDAokACk9dk93U8Zk84C7MS6dk5-y5PF4zQ4PF3q-!2__0AyUAsUAQk9uk9KC8oC8LC7z77H76z-6Tr64b5gQ4gd!2__0AxDArUAakA8k9bk91C8fC8S77y77n77Nd7Cr6rQ5yy!2__0AukAskAZCAHk9mk9GU8xU8mk8bk8Sk8MJ88J7zy778!2__0AskApCAXkAEk9qk9KU92D8zD8rJ8pt8wr8uk8kk83Q!3__0AnUAVDACk9ok9Rk97U93k92J9Ht9YJ9WC9DC8Sk!3__0AsDAgDAOUA9k9ok9Vk9RC9au9pJ9qC9YC93I8TS!4__0AqDAeUAQkACk9wk9yIA9kA7k9uk9NC8wC8PC!4__0B1DAvkAnCAdCAOkAVkAakAGkA4k9RI8rU8LC!5__0BBkB3kAzkAtkAykB0kAhkAFk9cI8vI8GC!5__0BOuBNCBHkBDkBIkBLUAyDASU9gU8xU888!4__0BYZBcZBcCBaCBYCBZkBRUB1UAUk9ek8rk7_8!4__0BmZBqtBqCBpIBlIBfIBQCB4kAPk9Zk8mk7v8!4__0BztC3tC2JC0CByCBhIBRkAnk9-k9Ak8QD7XF!4__0CAZCGZCFtCFtC9uBnuBCkAPU9cU8sD88D77y!4__0CNZCRtCOtCMRCGtBuZBKZAeJ9qD8nT7_U6rT!4__0CatCbtCaZCVtCOtBztBQZAntA8t9Ad83-6rT", "" },
		{ 32, 23, "!4__0CatCbtCaZCVtCOtBztBQZAntA8t9Ad83-6rT!4__0CjZCmZCmZCgtCVRC7RBTRAptA9t9Dj89W6oB!4__0CmZCptCmtCfRCKZCAtBZZAqZA9t99j86j6qd!4__0CkRCkRCgRCIRBtZBfZB24AO49_48_j7w46uX!3__0CfRCgRCeRCNRBsRBStB0tAN4A0Z9k48l47xR708!3__0CftCeRCbtB_tBTtAytARZA0Z9vZ9YZ8kR7wR70y!2__0CeZCfZCdtC9ZBbtB6RAjtA9u9_u9uZ9VZ8jZ7wt6vr!2__0CeZCetCJtBntBFtAqtAStAAkA0u9pk9Ok8gU7vJ6k8!2__0CetCftCOtBwtBPuApSANuACk9xu9iC9GC8YU7OT5vQ!2__0ChZCgtCStC8tBikB1CARuA9k9su9WC94k82y6Ty4_8__0__0ChJCjJChJCStC7tBkkB7UATJA4k9jk9JJ8jY7J85pQ4Ub__0__0CWkCdYCeDCPtC4kBhUB1YAMY9yk9bk8zJ8QY6_Q5Db3ub__0__0CNUCSYCYJCMJC4uBkJB7JAQJ9zJ9aJ8-D8Ta79F5Mb3lM__0__0CFUCMkCTUCRZC5uBjuBRJAjJA7t9gJ93J8VY78y5eM418!2__0CMUCTUCZJCFtBsJBZCB4JATJ9uJ9Lk8kx7HQ5uQ4Ry!2__0CPUCZUCeJCatCCJBukBUkA-uAQJ9oJ9Cx80b6bQ5LT!2__0CVUCfJCjZCfuCSuCBkBkuBHuAnkABk9bk8Ob72M5iT", "" },
		{ 32, 24, "!2__0CVUCfJCjZCfuCSuCBkBkuBHuAnkABk9bk8Ob72M5iT!2__0CfJCptCttCouCWICBuBkuBFuAlCADC9eC8hx7K85ny!2__0CmJCwtC_tCfyC68BUFA5J9RJ9Ik9IC8zC8Ky6vy5dy!2__0AXJAbZAZtAoVAXQAFy9VY90J90a8-Y8O-7rT6ky5K8!2__09nr9st9n89f89K88xy8AT7KM70b6aF6685ay4wF49y!2__07NF7SF7MM7FF6qQ6TM5sF5BF4iQ4Ux4F842x3pa3KF!2__05Kb5HF5By4_T4ky4PQ43b3fQ3CF2q82iV2ZX2T82GX!2__03-E3r83j83a83R83JX3A833X2y830V36Q3AM38Q2w-!2__04NX48F3_y3xX3wQ4L84d-4KQ4Y84qF4xF4u84ey48y!2__05-M5l85cM5WQ5eb5uF60y6JQ6O86cQ6lF6Zb6By5Ny!2__08wM8nb8fM8Xy8WM8Qy8C88FF8Gx8J885D7h76x-5hy!2__0BADBAaB4JAqDARk9rk9Vk9Bk8zk8vC8SC7tm6zd5eF!3__0CDDC7DBuDBSkB1kAeDA9D9mk9IC8sI7vm6x_5eT!3__0C9DCCUCFUB_kBUkAzJAMJ9tk9Lk8sS7rm6sW5jy!4__0CACCGkCEkBrkBHuAgk9_J9OJ8vu7yj6wj5hM!4__0C9kCMUCMkC7CBhSAq4AAZ9Xt8xu83472S5jQ!4__0CEkCQkCUkCBCBrCB5kANu9kZ97J89-78-5jQ", "" },
		{ 32, 25, "!4__0CEkCQkCUkCBCBrCB5kANu9kZ97J89-78-5jQ!4__0CGCCQDCRDCDkBrCBHkAcZ9-Z9Nt8DT7Cr5lb!4__0CBkCIkCDZB-uBZJBFJAnuAAZ9ct8Ry7Hy5lQ!4__0B-CC1uBnuBOuB1YAqRAWu9zJ9VJ8VT7GF5nM!4__0BnkBfuBFuAnuAbZAOZA7J9iY98D8ND7EM5nb!4__0BQkAxuATuAKtADuA1u9nJ9SJ92U8Fk7E-5jy!4__0AokADu9-t9zt9ru9gC9Vk9Gk8_C86_76S5lF!4__0ALZ9nZ9kt9iZ9dC9Xk9SJ9FJ91k88_76_5nF!4__09_Z9cZ9aZ9dZ9Zk9Wu9Tu9GJ93k8CW78W5rb!4__0A4J9XJ9Tt9Xt9XZ9Uu9RC9DC92J8Cm7Bm5vQ!4__0AMuA3J9et9dt9bt9Ru9MC9Ak90J8FS7E_5-M!4__0ARkAGkA6Z9pt9ht9Tt9Ju99J90Z8Oj7Lj68Q!3__0AHkAACADIAAJ9wr9gt9Tt9MJ9FZ93Z8eZ7k46Mb!2__0AFkA2CA5IA8C9-D9lx9ct9VR9Pt9Nt94Z8dZ89R6db!2__0A3C9tI9vC9mU9bk9Ru9RZ9Yt9TR9St9AR8ht8BR6lM__0__0AHC9nC9hC9ZD9OU!29Du9NZ9Vt9Vt9Et8mt8Gt6xy__0AUkA2k9ck9Nk9CU93k92u92k8-J8-t92t8wS8ZC8Ck7i86pQ", "" },
		{ 32, 26, "__0AUkA2k9ck9Nk9CU93k92u92k8-J8-t92t8wS8ZC8Ck7i86pQ__0AQUAAU9Yk9Fk95D8xU8u78pC8iJ8Yt8NS82m7pk7EM6Yb5hQAPJABUA1D9Wk9AD90D8pU8hU8aU8Pa8ED7-D7h770W6Cp5TF4mxA0J9qD9rD9Vk96k8uU8eU8SU8GD85x7wD7c76uN69W5Qp4683RM9ct9dU9bk9Ok94C8rC8aC8EC80a7qx7cx6tW60W5H_41T33-2lC9LZ9JC9FC96k98C8vI8SI82U7qx7cx6za6Mm5S_4a-3WS2Ym2CC95J92k94k9Ak9Ek8k78EU7tU7da71a6QD5oI4xm42r33-25S1dN8m78mC8tk93k95D8Xa89D7qU7WC6rU6E75Km4Xa3Ob2PQ1iN1PV8WC8W78ea8ua8wD8TD89D7rD7T76jS5om4w-3nb2eM1_h1W100089U8BC8Ga8Yx8ja8Oa86D7tU7S76bC5gx4WQ3Jb2J41u11Q10007fa7p77uC81U8CU81D84U7wD7fU6iF5YM4SF3DQ2F41m100000071C7FC7NS7SS7cS7ba7Qa7CU79U6Jy59T4Sk3Cy29p1cc0000006II6MS6PS6US6Zm6dm6bU6XU6YU5vy54S4TS3CF21y1Wj0000005Km5LS5S-5Vx5Y-5X-5Y85iM5-x5eY50C4NS3FQ1_F1X80000004Im4GM4Ib4Hb4Jb4Ky4Ky4Vb4kb4bb42b48r3F822F1Yf0000003GM39b35b38b38b38Q3AF3Fb3TQ0000003nZ3142341e10000002KU27-20B21B22d21B2442HD2bU2tj0003fZ!4000", "0M317fTDM317dT" },
		{ 32, 27, "2KU27-20B21B22d21B2442HD2bU2tj0003fZ!40001WW1Mf!40001Xf1sS2Nj3843OZ!D0001gj2RZ2w4!E0001_N2QZ2Oo2Oj1i1!B0001ic2Hj2MJ2Kh1jc!B0001T421W27W1vc!D0001l41mh1Xf!_000!60001WQ!F0002FQ1RQ!E0002xd244!E0003AQ27l!E0003Jb2Jb!E0003zx36Q238!D000", "N0133dTO0153ETP0152xTQ0122jTR0152ITS0161_TQ2132QTN3123ITN5312oT" },
		{ 32, 28, "3zx36Q238!D0004PD3mD2x41_6!C0004iT3oD38C2PN1OK!B0005I84Ay3Ba2WC1jh!B0005ua4nQ3gF2vm25p1bf1Mc!90006475Na4K83am2qm23_1hf1Rf!80006RS5j_4y_4Am3Wm2p-24d1if1S1!70006qD6RS5j_4z_4Em3b731-2Ad1kh1My!60006qC6fI6JI5Ym4hm3y73N72vU2FU1fr!60006r76bI6K75rm54m4Bk3b736U2fU1tK!60006uU6YC6F75y75NI4XJ3oU3LU2tJ2BN!60006na6RU67D5pD5Sk4cM3ro36Z2UZ1kK!600066U5n75Rk4-m4Y43q83Et2dZ1-u1Mr!60005GS4vS4bm43S3kZ3FR2eR1z11P4!70004RS42m3im3NZ3CR2et1xt1Lt!80003uZ3RR2-42jZ2Vj1w11L4!90003OZ2vZ2AN1xh1lN1MZ!A000", "" },
		{ 32, 29, "3OZ2vZ2AN1xh1lN1MZ!A0002_Z2DN1RN!D0002sR20j!E0002qJ20Z!E0002YD1lS!E0002GW1i1!E0001rf1Ky!E0001Pd!_000!20001Xf!F0001vh1X1!E0002Tm22f1af!D0002xI2Y_2811R4!C0003P734C2e_1nh1QE!B0003h73EI2jm1tN1N8!B000", "" },
		{ 32, 30, "3h73EI2jm1tN1N8!B0003aD34a2cD1tW1Ky!B0003La2ta2Wa1lW!C00034D2na2Q_1l1!C0002-U2YK1o1!D0002bW1wK1Mt!D0002Rm1nf!E0002Tf1pf!E0002Rh1mc!E0002WU1mh!E0002cN1r11N8!D0002nU22_1Xy!D00037I2Rm1kN1Ny!C0003QU2-I2KW1d1!C0003RD39U2pI23c!C0003M734C2WN1Vh!C0003BC2X_1lS1OV!C000", "" },
		{ 32, 31, "3BC2X_1lS1OV!C0002wI2BU1fX1KV!C0002sm1wC1YV!D0002r_1uK1TV!D0002x_1yc1L8!D0002__20N!E00032m27h!E0003Dm2Df!E0003Lm2Dn!E0003WW2Sn!E0003n42hz1b9!D00040431h25c1Zc!C0004QN3O12U11qf!C0004x_48f2un1q1!C0005Iu4mm3Y92L91nz1Sf!A0005aJ4vk4W_3Gf2X11b9!A0005uY5Ak4Zm4Hm3Oh2cn1en!9000", "" },
		{ 32, 32, "5uY5Ak4Zm4Hm3Oh2cn1en!90006EU5YU4vI4T741C3jh2lz1i1!80006G75m75B74hI4MC4AC3xW2r11WR!700060C5dI5FI4j_4UI4LW3Vf2O11lX1UX!60005mI5TI5674oI4I13K92Gj1-y1-l2Rf2R41bj1bf!30005TI4xK4Oz3u13AK2Zy2N42-13Xh3fZ37j2TZ2Gh1bf1Pu1SZ0005Cu3j43Ur3F83043Hf3sf4Dm47Y3-R3iu3LC2_m2Uh2Oh1xZ1K83y43yl47f4Bz4I14YW4f74gI4XC4Ou4Du3xu3oI3mI3Nh2Uf1e45B15MK5PW5DI50C50756C54_4zC53U4vu4gu4OI4GI44u3P12Sf5_C5sI5iI5WI5QC5bC5pC5RC5SU5nU5ZU5Mu51I4oI4au4Im3W16N76BC64I65_65I6NC6VC6S76TC6MI6BI61I5lI5OI4-I4iI4Gm6f76RC6cI6qI6vI6_C6uC6qC6pI6jI6cI6SI6GI5vC5SC53C4c77NC7LI7GI7JI7II7FI79I76m74m71m6tC6iI6Rm6AI5qJ5PJ4wu7JI7Im7I_7HI7HI7GI7DI7AI77I75_71_6rI6XI6FI5-C5dJ5Et7HC7GC7GI7GI7GC7G77FI7CC79C76I6_I6pI6Um6HI62C5nI5TR!37GC7GD7FC7Bm77C7376y76qI6eI6PI6II65U5qu5cR!27GC7GU7F77CI78m73I6yI6qC6hI6VC6Ok6Hk64J5tt5ho", "" },
		{ 32, 33, "!27GC7GU7F77CI78m73I6yI6qC6hI6VC6Ok6Hk64J5tt5ho7GC7Gm7GI7FI7F_7BI76_71m6vC6m76bC6Qu6IU68J5zt5tR5oo__07G_7GI7Fm7E_7A_76_6_m6sC6iC6Xu6Lu6BJ61Z5wZ5qt5lR!4__07B_76_70m6rI6hI6Uu6IZ67u5yu5rZ5nR5jR!6__06_m6rm6gI6TS6HS65m5vm5pu5lu5mR!7__06sC6hC6VI6II67I5xm5s_5om5uZ!8__06jI6WI6KI69C5_I5u_5tm5-Z!9__06Ym6Mm6AI61C5wI5xI63J!A__06Pm6EI64I60I61I6B7!B__06IC68C66I67I6NC!D__06CI6Gm6T_!E__06QI6X_!E__06XC6e_!E__06gC6mm!E__06qk6wk!E__071k7AJ!F__07KJ", "" },
		{ 32, 34, "!F__07KJ!F__07aC!F__07nC!___0!___0!___0!j__0", "" },
		{ 32, 42, "!___0!___0!P__07CI7AI71C6p76Y76KC6CC66761U5z75v75rU5mU5ka__0__076I74C6-D6q76cU6MU6BC63I5yU5uD5pa5mU5iU5fU5cD5ZD5VD6xU6ta6na6dU6QU6ED6275w75pU5kD5ha5dU5aU5X75UU5QU5MJ6lD6gD6cU6R76FU64D5wU5oC5hU5bD5YD5U75R75QC5M75KU5GU6ZD6VD6RD6Fa63U5x75o75gD5YD5SD5O75K75J75JC5HU5FU5AC6Ma6ID6ED62D5v75n75dD5Va5Na5G75D759U5AU5BC5AI58D52a69D65D62D5u75l75cD5Ra5Ia5AU54U51U50D50D53C53U52D4xD5-75w75q75iC5YC5OD5DD54D4xD4sa4qa4oU4qC4s74v74tU4nU", "" },
		{ 32, 43, "5-75w75q75iC5YC5OD5DD54D4xD4sa4qa4oU4qC4s74v74tU4nU5sC5cC5QC5HI54C4xC4q74iD4bD4Xa4WU4W74bC4d74jU4jU4f75TU5D75074p74cU4VD4PD4JU4ED4E74F74G74KC4OU4UD4bU4a754U4p74ba4Ma47a41D3zU3vU3wa3wU3yC3-744749U4DD4JJ4TD4k74O748D3sU3gD3bD3ZD3Za3ba3cD3e73ha3ka3qa3zr42Y4BJ4Q74173i73TC3ID3ED3DD3Ea3Ga3G73J73LD3Qa3XD3gD3nY3xU4873e73J736U2yU2vD2uD2va2wU2y72_C30U35D3BD3LU3WY3ga3nU3IU31a2sa2VI2IN2MC2Pm2R72R72S_2Qh2YU2kD35a3Fa3UU3OU31U2mD2W71_I1hh1ih1jK1mK1kW1i11pf1zN2AD2gD30a3GD3572m72Wm1wK1VW0000001OV1QX1PX0001N81X81nW2H72lD39Y2sC2Ym1nf!90001U41xh2TC2va2bC20h!B0001mc2Df2gU2OW1sf!B0001Xc28h2d72Bh1ff!B0001Lf20N2fC1h1!D0001_m2jC!E00022C2lC!E0001zU2kU", "" },
		{ 32, 44, "!E0001zU2kU!E0001qN2RU!E0001d123_!F0001ef!_000!_000!_000!S000", "" },
		{ 32, 59, "!_000!_000!_000!_000!W000", "K5214HQK6213a8K721428" },
		{ 33, 1, "!_000!_000!w0001qF1qQ!E0002YQ2bb2AF1RM!C0003JQ3MM2wM2EQ1ab1MM1RM!90004Fb3wM3hM3DM2cQ2PQ2CQ1Tb!80005Ib4qF4MQ3vF3RF30M2pQ1uM!80006Jb5pQ5Lb4iQ4GM3bM38Q24b!8000", "" },
		{ 33, 2, "6Jb5pQ5Lb4iQ4GM3bM38Q24b!80007KQ6tQ6GQ5eM53F4FM3UF2IM!80008Ub7rQ77Q67M5WF4UQ3cF2Ob!60001TF1ZF9lb90b8Bb76b5zQ4vb3nQ2cb!50001XF1pF1xQBPbAeb9mb82b6ub5Yb4Bb2ob1Vb!30001lM1zM2BQ36bD9bCSbBVb9Ob7gb6Fb4sb3Db1pb1VV0000001pM2HQ33b3ub4jQF1bEPbD2bAyb8eb6qb5Lb3ub2Eb1oF1bF1sF2XQ3gb4Yb5Hb5mbHKbGrbFDbCDb9wb7Tb5ub4Qb30b24F25F2dF3jb51b5mb6Lb6rbJNbIubHIbD_bA-b8lb6eb57b3jb2fb2-Q3ZQ4ib5nM6dM7Qb87bKQbKdbJWbFybCgb9qb7zb6Hb4rb3tb4BM4BQ5Hb6GQ7Lb8Yb9dbLJbLXbLZbH_bEcbBMb99b7db62b51Q4rQ4ob6Eb7Wb8rbANbCGbLJbLdbMKbJsbGhbDLbAZb9Cb7Vb6Rb62b6Tb7ub9DbAjbCubElbLEbMGbN0QKhbIYbG0bD6bAyb9Gb8Ab7fb8Fb9ebAxbDBbFAbHPbL5bMYbNQFMHQK8bI_bGmbErbCtbBobAqbAtbBkbDzbFqbI6bLHbKnbMWbN4FN1FLpQKnbJcbI7bG_bFwbFKbFWbG_bItbL4bNTbQMbKqbMTbNFMNDMNabNXbMkbMCbL6bKjbJybKbbM9bNubQFbRvbUFbKtbMYbNqMO1QP2bPwbQDbPjbPtbPKbOsbPpbQkbSXbTzbVMbXOb", "" },
		{ 33, 3, "KtbMYbNqMO1QP2bPwbQDbPjbPtbPKbOsbPpbQkbSXbTzbVMbXObL1bMhbOJQPIQQJbR8bRnbSVbSObS8bSAbTEbUXbVXbWgQXoQYpbLNbN4bOkQPibQ_bRnbSvbU5bUTbUEbUhbVnbWRbX1QXxFYPMZSM__0NVbP5bQPbRibSwbU9bVLbWJbWrbXMbXrQXxMY9FYXFZ6MZVF__0__0PNbQgbSGbTbbUzbWUbXibYJbYgbYvbYrMY-FZRFZRFZeF!3__0SqbUNbW6bXcbZ0bZVbZoba7QZ-QZtMZqFZlF!8__0a9bagbb1QazQ!___0!___0!k__0", "" },
		{ 33, 13, "!___0!___0!s__0V_dVmdVTdUmR!9__0RidS_TU0TVFRVYRVddU_d!8__0PvBR8TSTTTVTUUoUsRVHRVJR!6__0O4ZOp4PpWQwpS8dS_TTxoUXoUxrV8d!5__0MzZNu4OmmPn_Qs_Rw4SldTPoU4oUiRUtd!4__0MRZN74N_4Ox4PymR0iR-BSpRTPoU9RUfoUsd!2__0LnZL_jMgjNKuODuP64Q3BR3BS3BSuoTXoT-rTyrUOr", "" },
		{ 33, 14, "!2__0LnZL_jMgjNKuODuP64Q3BR3BS3BSuoTXoT-rTyrUOrLvRLrRLrZM3uMbfNC4NUkONkP8DPLJP-TR2dRidRaBR5TR3TRSTLzRM5tMNuMlmNG4NSuNkkONUOsJOuSOr-PNdPJBOvBOJBO9TNmyMLJMikMzkNLkNUkNekNWkNvkNoBNjBNqBMidMXBLXfKbzJazJZlN1kNIkNWkNfUNbkNOCN2kN4BMaBMYBKxBJ1dIMlGV9FQnEYzEM1NjmNzmO7SNekNNCN0CMf-LpdLGBJbBHSBFb6DazCI9BK1AozAOzOeIOjCOmkNsdN1-L-TKyTJpiIrKGvzEezCu9B8n9Z98p186z7h9OJIORIO6BMyTLX6KGTIkKHAnF_9D_zC29AYz90z7q972n63z5Z1NgINWSMwdLbiJhKIPiGIfELnC_nBInASn8vz7pf6g95Xn4M93kfMzSMCBLcdJz1HmhFwfDPzBd9AVn9fn8o97if6af5b943n2d91hKKPhJwhJV1H99F29CKnAln9Fn8e97yn7U16Wf5kS54f3V9241000FqnFXnFGnDO9BE99in8Mn7996pz6N96815SW5FU4oh3S12Af1O1C39BpnBZn9a98p97Xz6995V158z53n4k94fW4Rm3_12_n23z1Mf8Df84z7t97996W95R94Z93s13kn3gn3Tf3R13UN3Bf2Fz1nf0005en5an5P94wz4k13s12-z2af2aK2Th2Cf2Bf2Ff2Gf1pf0000003j13in3Qz3Wz3Of2Z11jz1W91cN1Vh1L11O11Wf1bf!20002Rj2Sj2Rj2Uj2Mh1W1!A000", "" },
		{ 33, 15, "2Rj2Sj2Rj2Uj2Mh1W1!A0001tK1q41of1kj1dj!B0001Kf!_000!_000!_000!z000", "" },
		{ 33, 18, "1Oc1L1!A0001YN!20001r11r11gc1U41Py!40001PE1fb2Ib2Ql2LT2dF25Q2Qn2Pz2JW2EW2JW2LW2ON2Op2ay2hQ2kF30b3WM3qQ44M4LM40F3q93d93T13JK3HW3PW3Vp3iT3wT46F4M84eM5Fy5bQ5xy67F6Bb4t74nW4gN4VK4LW4Nm4bW4qW5E_5XS5vS6PS6sS79S7NS7a-7br5np5qW5gW5VN5IN5H_5TW5nm5vS66m6S_6r_76m7Am7Im7RS7R76oW6tW6n_6bW6MW6DW6Jm6PS6TS6fm6p_75m79m7Fm7MS7O77M77ZU7fS7am7Pm7Hu78m71m71m75S75S7Am7Im7Mm7Pm7U77R77O77-S87S86m7zS7uJ7oJ7ku7fm7am7Ym7Wm7YS7YS7ZS7Zm7V_7Qm8G48R48Wt8RZ8Lu8EJ88J81m7xm7pm7nS7iS7iS7gS7cS7Z_7U_8P48gZ8pt8lt8gu8aS8VS8PS8Fm87m7zS7wS7sS7pS7kS7dm7Y_8at8rt93Z8_t8xS8rm8mm8eu8Xm8Qm8GS87S83S7_S7sm7lW7bm8lZ93Z9Hu9Du99S96m90S8uJ8mu8fm8US8Mm8Hm8CS80S7t_7h_91S9OZ9TS9NS9KS9JS9FS98u8_S8sm8hm8Vm8PS8LS89S7zS7nS9MZ9bZ9fS9WS9SS9Q49OS9Ik99m8_S8pS8em8S_8LS8AS7-77q-9bt9qt9sk9ik9bS9ZS9Xm9Um9OS9BS90k8rk8cS8Pm8CS7_S7r79mt9_J9-k9vCA0S9sm9pm9nS9qS9c_9Fm94k8nS8am8Nm87m7um", "" },
		{ 33, 19, "9mt9_J9-k9vCA0S9sm9pm9nS9qS9c_9Fm94k8nS8am8Nm87m7um!7__0AESAA_9h_9JS92S8kS8Xm8I_84_!6__0AimAjmAYSA7S9hS9JS8zS8im8Um8A_!6__0BAmB4mAkmAMS9xS9ZS9ES8xm8gm8MS!6__0BJmBDmAoSAOmA0m9jS9NS99m8tm8US!6__0BUSBLmAuSAQmA1m9nm9WS9Jm92m8em!6__0BlSBSSAzSAXSA4m9rS9hm9W_9FS8rS!5__0C9SBtmBNkAvSAUSA7m9_S9sS9mm9TS92S!5__0CASBrSBISAtSAWSABmA6mA1S9-m9dS9FS!4__0CESCGSB-mBTSA-mAYSADSA9mA6m9zm9bS9BS!4__0CISCPmC3mBcSB7SAdSAESABSA6m9pm9VS8xm!4__0CJmCMmC0SBZSB3SAckADkAASA4S9nS9Hm8bm!4__0CKSCGSBtSBVSB1SAbSABSA7SA3S9hm8um87m!4__0CASC3mBi_BTSB7SAhmAHmA6mA2m9OS8dS7ld!3__0BskC0SBtmBXmBPkB8kApSAQmABSA3S9LS8bk7ad!2__0BI4BluBpmBgmBUCBLkB6SApmAVmAIkA4k9LS8cS7Vd__0__0Ay4BOSBhSBemBZSBRkBGkB1SAlmAWmAJmA5k9Rk8ip7ai", "" },
		{ 33, 20, "__0__0Ay4BOSBhSBemBZSBRkBGkB1SAlmAWmAJmA5k9Rk8ip7ai__0AtZB9uBTJBjJBfkBUkB8SAzSAsSAdSAXmAKmA6S9Um8jW7cNB1ZBGZBRuBnJBnJBckB4UAiSAdSAZSAWSAXmAJmA3S9cS8sN7fNBTZBcZBmZButBouBBkAZuANSANSAPSAXSAVmAAm9dy8_T8J879yBFtBatBnZBcuB8mAV4A5SA2CA4kACSACS9nW9Jd8PQ7oM77F67-AuZA_ZBIuAxmAQS9-k9hS9im9kS9aS9Jk8_-85b7IQ6fb63F5K_AKZAC4AO4A849mm9Pm9Gk9ES8w_8d_8Tm7kQ6qb5_b5NQ4sF4FM9kZ9fZ9Z49D48um8mC8iC8OW81W7lS6yT64Q5Mb4Ub3ty3XT34Q9WZ9Ut99Z8ou8b78Q787S7nS7Om6oS61-4wy3z839y2nt2O420j9Ut9DR8tJ8eU8Sk8GD7zS7Qm6sm6C-4_T3vy32Q2QZ23h1jc1NN9JZ90Z8mu8Yu8Jk86U7cI71I6Om58y3rT2_82F-1q11Uc0000009GZ8xZ8ju8TJ8Ba7s77NC6j_5qW4aT3T-2im1th1Nc0000001QV9PZ8xZ8cJ8JY82Y7eC76m6BN5EN47-3GU2UW1XK0000001LE1WE9TR8wt8UR8Ct7tk7QC6g_5jN4g-3f_2x_23y!20001KE1TE9St8rt8Pt83J7h76_C6E_5D-3vb30_2Dm1O8!30001QE9JZ8iZ8Et7sY7K76e75i84OF3Kr2YC1mm!30001NV1QV8zZ8MZ7wR7bt6_a62b51M41-3F72Q_1Xc!30001PV1QV", "" },
		{ 33, 21, "8zZ8MZ7wR7bt6_a62b51M41-3F72Q_1Xc!30001PV1QV8fk83U7aD7Ix6Gy5FT4QS3fm2id1qy!40001QV1QE8HU7lU7Hx6NM5Rd4bm3qm2zy1ty!50001RV1QV80C7SC6eS5hS4rS44m33d1-b1ME!50001SV1QX7nC75S6BS5E-4MS3Zk2By!60001RV1SE1QE7ZC6dS5jS4iT3l-2Y8!60001SV1TE1QE1OV7Cm6ES5DT4BT3F822M1Lh!40001OE1UX1RV1QX1OV6wJ5lM4aF3jD2va1_N1Kf!40001PV1TV1RE1PV1OE5-b4rQ4BD3LC2T-1Zc!50001ME1SE1QE1OE1ME4x84RU3o72ud1mT!60001ME1RE1PE1ME1KE46F3r83MT2JT!70001RV1PV1NV1LE0002_F37U2tB27h1R1!50001SV1QE1NV1LE0000002w734C2ah1yf1LK!40001LV1TV1OV1MV1KV0000003AI2m_21h1QK!50001MX1SV1OE1MV1KE0000002s_2B_1VN!70001SV1OE1LE!20002nF23M1R8!70001SE1PV1MV!20003q-39-2O-1m-!60001TE1QE1NE1LE000000", "" },
		{ 33, 22, "3q-39-2O-1m-!60001TE1QE1NE1LE0000004gd3__3C_2Vm1om!40001LV1UV1RE1NE1MV0000005yy4od43_3LW2e_1pc!20001SX1TV1UV1SV1PE1MV1LV0007785yy4td41S3Fk27F1NQ1QE1SE1TE1TV1UE1SV1QV1NV1LV00083Q6uF5ky4MT3PY28y1SE1UE1VE1UE1UE1TE1SE1PV1NV1MV0008Sk7R-6PT4zy3RT27d1V81XE1ZE1YE1WV1UE1SE1QV1NV1MV0008TS7RS6KT4qy3FT26K1NZ1SV1YE1YV1WX1TV1RV1PX1NV1LV0008PC7HT69T4iT3BB2Df0000001RV1YV1WX1TV1SX1PX1NV1LV0008LC7F-64y4fT3B-2I_1LN0001PE1YV1WX1TV1SV1PV1OV1LV0008GC7D_66d4eT3C-2Jm1PW0001QV1YV1WV1TV1SE1QV1OV1MV00088874m64-4by3FS2Of1Vh1NX1VX1YE1WV1UV1SE1PV1OV1MV0007_86t85oM4QM3M72VI1fh1UX1YV1YE1WV1UE1SE1PV1OE1LE0007v86lQ5Jy41F33a2L71cm1XX1ZV1XE1VV1TE1RE1PE1NE1LE0007XF6784j83Wb2Yx1rm1aN1XX1YV1XE1VX1TV1RV1PV1NE1LV00077y5Wy4DQ34b20d1of1bl1ZV1YV1WX1UX1SV1QV1OV1MV1KX0006rT57y3qb2nb1dd1cc1ef1bE1YE1VV1TV1RV1PV1NX1LX0000006rT57y3hM2LM0000001W81aE1XE1UV1SV1QV1OX1MX1LX000000", "" },
		{ 33, 23, "6rT57y3hM2LM0000001W81aE1XE1UV1SV1QV1OX1MX1LX0000006oB53T3WT2L80001LV1XE1ZE1WE1UV1SE1QV1OV1MV1KV0000006qd56y3Wy2Hb0001QE1XE1ZV1WV1TE1RE1PV1OV1MV!20006uX5Db3Xy2Hy1OX1TV1aV1XV1VE1TE1RV1PX1NX1LV!20007085I83by2L41c81bE1ZE1XE1VE1UE1RV1PX1OV1LV!200070y5Ib3ZQ2Kj1eh1aX1ZV1XE1VE1TE1SV1QV1NV1LV!20006vr5EF3XM2KB1nc1aj1ZV1XV1VE1TE1SV1PV1NV1MV!20006k856F3Y82Hd1rc1e11ZV1XV1VV1TV1SV1PV1OV1MV!20005vQ4M83DB2D-1lh1a41ZV1XV1VV1TV1RV1PV1OE1LV!20004_83-m2zS2FU1eS1aV1ZV1XV1VV1TV1RV1PE1NE1LV!20004Ub3Sb2Qj1lK1ay1ZV1ZV1XV1VV1TX1QX1PV1NV1LE!20003ub2cb1aj1W81aV1aV1YV1WV1UV1SX1QX1OV1MV!30003lM1_Q1TZ1WV1bV1aV1YV1WV1UE1SV1PV1NE1MV!30004182Yy1-f1dK1c81aV1YV1WE1UE1SV1QV1OV1MX!30004Ry37d2MK1xc1c41aE1YE1WE1UV1SV1QX1OX1MX1KX!20005LT44T3Ca2DS1ik1b81ZE1XE1VE1TE1RX1PX1NX1LX!20005iT4IT3Q72nU2DU1au1ZE1XE1VE1TE1SV1QX1NX1MX!2000", "" },
		{ 33, 24, "5iT4IT3Q72nU2DU1au1ZE1XE1VE1TE1SV1QX1NX1MX!20005ny4MT3PC2mU27N1aZ1ZE1YE1WE1TV1SV1QV1OX1MX!20005dy4QQ3LM2jm23f1by1ZE1XE1VE1UX1SV1QX1NX1MV!20005K84NF3I82XS1um1Uy1ZE1XE1VE1UE1RE1QX1NX1ME!200049y3mM3Ba2Jy1fx1WV1WV1XV1VE1UE1RV1QX1OE1ME!20003KF3Jx32F1yV1f81Y81ZX1XX1UE1SE1QV1PV1LV!30002GX20X1n81fX1bV1ZX1Z81Y81VV1TX1RX1PV1MX!30002w-2e_2RW27r1a81a81ZX1YX1WX1UX1S81Q81NX1LX!200048y3g_3G-2u-1by1ZX1Z81X81V81TX1SX1QX1NX1M8!20005Ny4Xd3FT2Lk1cx1aV1XV1WV1VX1T81S81P81NX1M8!20005hy4Vy3H-2KU1d41ZN1W41Vy1TV1SV1RX1PX1O81M8!20005eF4Ry3L-2IQ1iN1e11af1VZ1SE1RV1QV1OV1MV1LX!20005eT4Py3KF2F81mf1i11aj1XV1WV1TE1SE1MV1LX!30005jy4QQ3Eb2D41p11fh1a81XV1WV1UE1SE1LV!40005hM4Ob3Ab2BW1i41cy1ZE1YV1WV1UV1SV1PV!40005jQ4LQ34Q2Gf1dj1YE1ZE1YV1VV1UE1SE1PV1NE1ME1KV0000005jQ4Oy32d2Jc1bh1YV1ZV1XV1VV1UE1SV1PX1NV1MV1KV000000", "" },
		{ 33, 25, "5jQ4Oy32d2Jc1bh1YV1ZV1XV1VV1UE1SV1PX1NV1MV1KV0000005lb4MF34-2FW1bl1ZV1ZV1XV1WV1UV1SX1PX1NE1MV!20005lQ4GQ37D2HC1dY1aE1ZE1XE1VV1TX1RX1QX1NE1MV!20005nM4KT3AS2L71bx1YE1ZE1XV1WV1UV1SV1PV1NV1MV!20005nb4JM3AU2RU1ea1XV1ZV1YV1WV1TE1RE1PV1NV1MV!20005jy4IF3Ca2R71ga1XV1YX1XV1VV1TE1RE1PV1OV1MX!20005lF4Kb3Ca2Ra1ga1XV1YV1XE1VV1TE1RE1PV1OV1MV!20005nF4MT3Dk2Qa1fx1XX1ZV1XV1VE1TE1RE1QV1NV1MV!20005rb4TM3LS2SS1ba1YV1ZV1XE1VE1TE1RE1QV1OV1MV!20005vQ4TF3Lm2Q_1bJ1aV1aV1YE1WE1UE1SV1QE1OE1ME!20005-M4Uy3MY2Im1dr1cV1bV1ZV1XE1VE1TE1RE1PE1NV1LX00000068Q4hb3my2Yb1ed1dV1bV1ZX1XX1WV1UV1SX1QX1NX1LX0000006Mb4zb3yR36828j1cZ1bX1YX1XX1WV1UV1SV1QV1OX1MV1KV0006db5Gb4Ao3MR2ej23f1at1YX1YX1XV1VV1TV1RV1PV1NE1LV0006lM5Ob4KR3VR2nR2D41gf1ZV1ZV1YV1WV1UV1SE1QE1OE1ME0006xy5WQ4UR3fR2zR2PR1n41Y81ZV1XX1VV1UV1SX1QV1OE1MV1KX6pQ5Z84c83d82yJ2Gu1gN1YE1ZE1XE1VE1TV1RV1PV1NV1LV000", "" },
		{ 33, 26, "6pQ5Z84c83d82yJ2Gu1gN1YE1ZE1XE1VE1TV1RV1PV1NV1LV0005hQ52-43Q3HD2cj21f1er1bE1ZE1XE1VE1TV1RV1PV1NV1LV0004mx4A-3Ua2sm28c1fj1dE1aE1ZE1XV1VV1SE1QE1OV1ME1LE0003RM3DU2vm2IC1kK1dV1bE1ZE1XE1VV1TV1RE1PV1NV1LE0000002lC2Zm2If1mN1c81bE1ZE1XE1WE1UE1SE1QV1OV1ME1KE0000002CC1_f1if1Sr1aE1ZV1YE1WE1VV1TE1RV1QV1OE1ME!20001dN1OK0000001ZV1YX1XV1VV1TV1SV1RV1QV1OV1LV!20001PV!30001WV1VE1UE1TV1SV1RE1PV1MX1LV!80001UV1TX1TV1RE1PE1NV1MV1LV!80001PV1TV1RX1PV1OV1MV1LV!A0001RX1PX1OX1MX1LV1KE!90001KE1PE1OV1MX1LX1KV!A0001LE1NV1MX1KX!C0001MV1MX1LX!E0001MV1KX!E0001PV1KV!E0001OE1KE!7000", "" },
		{ 33, 28, "!_000!H0001MX!F0001OX1LX1KV!C0001PV1NV1MV1ME!C0001MV1MX1OV1OE!C0001MV1NV1PV1QX!C0001LE1NE1RE1SV!D0001OE1VE1UV!D0001OV1WV1VV!E0001SV1VV!60001M11ON1ef1Tf1Ld!20001PE1VE!50001Qc1lh29_2iK2aW2Ry1sF1lh1d11VN1XX!50001h127N2bI38S3a73R-2rS2J-1wh1i11Z8!50001T11rf2JW2om3h73rC3mm3AS2NQ1n41c8", "" },
		{ 33, 29, "!50001T11rf2JW2om3h73rC3mm3AS2NQ1n41c8!60001bf24f2WW3O_3y73_740I3Jb2Qb1jj!60001Uc1xc2ON3F_3kU3s74873zx3FQ2HQ!60001Q11tc2MW3B73c747C4c74FD3fD2zx!70001Sc1x12OM3O84374aC4273RU2q7!80001Qc1ij2L83Ky4C73mC3F72gC!90001U827I31_3nm3LI2nC2B_!90001OX1v82na3Hm2kU2871Zh!B0001jb2OK1wh1Zt!D0001RB!_000!v000", "" },
		{ 33, 32, "!_000!b0001K8!F0001e4!F0002Sf1Sl!E0003W12P11PK!D0004Gm3Q12Oz1N6!C0004c748C3Uh2I11MB!B0004wu4Uu41J3Gh2811Ty!A0005Et4lu4KY3-J37f23f1dd1dy1e81ZX1WV1OV!40005TR51t4ir4Mr42433n2Yh2Th2P91_h1vm1qm1Zf!30005cR5IZ53o4lo4To4IN3gh3d93b93Az2X12NW2CW1zf1jc1U10005ho5Rt5DR51o4uo4mt4n_4oK4oh4O13oz3Cz2l_2dN2KK1yf1Of", "" },
		{ 33, 33, "5ho5Rt5DR51o4uo4mt4n_4oK4oh4O13oz3Cz2l_2dN2KK1yf1Of5oo5ho5YR5Ro5MR5OC5RI5UI5bC5Tm58f4Tz3oh3MW2V125h1X15lR5hR5hR5rR5zk61C64C6AC6JC69C5_I5gN52N4IN3Jz2Cz1ff5jR5jR5yR67t6Kk6QC6fC6oC6xC6jI6V76A_5Bm4XU3Y12Az1Yf5mR5_R6DR6Rr6fk6su77S7H77W77UI6zI6W_5UN4V_3S12D11Oh5uZ67Z6KR6bo6vk7CC7U77d77eC7OI73C6L_5JW4Rm3U12Cn0005-Z6BZ6OR6gR6_77H77W77hC7UI7EI6j75t_4zS4KC3P_2Fz1Rf63J6GJ6TY6sJ78I7NI7dI7ZC7LC6-C6G75WC4tm3y12z925c1Pf6B76QC6kY73I7JI7ZI7gI7VC79m6YI5sC5DN4893En2Hz1W40006NC6gC6_k7FI7VI7cC7gC7L76_U6NC5gI4kW3fN2fN1v_1N80006T_6n_73C7L77hC7p77vC7MC70D6NI5b_4gW3bK2Y_1lh0000006X_6q_78C7aC7wC8478AC7bI71C6Km5Xm4cN3Sh2Rh1ef0000006e_6w_7DI7hI82I8BC8CI7aI71I6II5VI4cS3X12U_1hf0000006mm6__7GI7fI7-I8AI87I7XI6_I6II5UI4bm3dN2qN20N0000006wk7AJ7MS7fI81I8Em8AC7dU6_76S75iI53C46W3c_2-f2491f97AJ7IZ7RC7oI8AI8LI8BI7n77EU6cD5zC5H74jC40I3iI3Hf2Pn7KJ7TC7bt7yR8Lu8Nm8FI7sC7UC6s76F75dU4_D4QU4573n73J_", "" },
		{ 33, 34, "7KJ7TC7bt7yR8Lu8Nm8FI7sC7UC6s76F75dU4_D4QU4573n73J_7aC7fI7ot8At8TC8WI8QI87I7kI7B76d76475aU4zD4VU4AC3uI7nC7rI7zJ8Ik8cC8cC8aC8K77-77YC72C6a761C5TI4_74VD4DU__082I8EC8ak8pI8pI8pC8cU8FU7x77ZC7476XD5-C5WI51D4fa__08Qm8cC8tC90C90C91C8s78W78A77uU7W76y76Q75-75b75BD__0__08zC9Bk9JC9Ik9JU8zU8bC8D77uU7bC78C6b76BU5oU5VI__0__09Nk9Yk9dC9bC9Wk95U8fk8H77uU7ZC7DC6mU6KU5yC5fI!2__09mC9lI9ek9Xk98k8kC8JC7tC7VD76D6jD6HD60U5oI!3__09yC9jI9VC95I8hI8FI7pI7MD6-D6YD6Ea5zU5nI!4__09gm9GC8tC8XC83U7eU7CU6p76WU6ED5yU5n7!5__091k8cC8HC7sU7SU76C6oC6WU6F75-75pD!7__085C7iI7OU75a6nD6X76FC5-75qa!8__07XC7KU71a6mD6ZU6J76075tU!B__06qD6cU6L76575xD!C__06e76Q76A75zU!E__06E7607!G__0", "" },
		{ 33, 42, "!___0!___0!f__05VD5RJ5N7!D__05MJ5JJ5G75CU587!B__05GU5C756D53a4zC4sC!A__05AC54C4-U4tD4o74kC4j74k7!8__052a4yD4sD4mD4k74fC4gU4jU4l7!7__04xD4rD4lD4iD4f74d74dU4hU4k7!7__04nU4i74gU4eU4c74b74b74e74i74l7!6__0", "" },
		{ 33, 43, "4nU4i74gU4eU4c74b74b74e74i74l7!6__04f74eC4dU4bU4a74a74aC4dI4hC4kU4lU!5__04a74a74b74aC4Z74Z74a74eU4h7!24kU!4__04TD4TU4XC4ZC4Z74Z74dU4ha4kD4kD4iD4f7!4__04BJ4LU4O74XC4Y74bU4gD4jD4jD4iD4eD4cD4aa!3__03xU47C4J74T74aa4fa4mU4nD4mD4jD4dD4ba4Za!3__03ga3rD41C4K74cD4kD4vU4xD4qD4mD4fD4aD4XC!3__03UU3gC3sU49U4aD4ta52D53D4xU4pU4iU4cU4WC4UI!2__03GD3WU3kU44D4ha51D5AD58D51U4uU4lU4dU4Y74T74TD4Ta__039Y3Pr3fY47Y4kY55D5EU59U5174uU4kU4d74YD4T74T74TU4UJ2va3Oa3iY48D4hD4-D58U52C4xC4o74i74cU4Ya4UU4T74U74V72gU39U3gU4BU4Za4oa4-U4vC4oI4kD4fD4aU4XU4UU4V74V74X72d73873m74ID4Ya4ga4qC4jI4hI4eD4ZD4X74U74VU4VU4XD4bU2fC3FC3s74JD4Xa4Za4eC4cI4bI4YD4WU4UU4VU4VD4YD4bD4gD2jC3JC3p74474ND4Ta4U74SU4PD4Pa4Oa4TD4VD4W74Z74dU4lD2lC3I73e73w748U47D48U48U4AD4Ca4Ea4Ia4PD4VU4ZU4gU4nC2kU37D3OD3cD3lU3mC3lC3p73q73zU3_D49D4FD4MU4YU4fU4oI", "" },
		{ 33, 44, "2kU37D3OD3cD3lU3mC3lC3p73q73zU3_D49D4FD4MU4YU4fU4oI2RU2jU34D3Da3KD3LD3K73P73V73aC3nU3sD45D4DD4O74d74oI23_2KU2eU2mU2sC2sI2tI31C3873EC3PC3cD3oD41D4E74TC4iC1ef1w_2D72G72IC2LI2OI2ZI2oI2-C3773IC3XC3mU41U4K74ZC0001X41n41ph1rh1wh20h2BU2QD2h72wC3573JU3YU3sD49D4UC0000001P81Sc1Vc1df1if1sN24D2LC2fC2uC37U3O73jD42U4NC!50001Pf1Zf1kS2372O72k72zD3DU3a73u74FC!60001LX1Yj1-W2NU2l72qU33D3KU3j744D!70001Ml1pc2IK2j72n72xD3AD3S73p7!80001ZN23f2Vm2ha2nC3173IU3f7!80001P81fj26m2O72fC2tC36U3TU!90001ZX1op2572QU2i72x73HC!A0001Xh1qN29U2SD2kU347!B0001ac1uh2AD2TD2r7!C0001cc1r_28U2WI!C0001Lc1Y11nC2EI!E0001UZ1tK", "" },
		{ 33, 60, "!_000!_000!_000!_000!W000", "I412428J4123a8K4124HQ" },
		{ 34, 1, "!_000!_000!_000!20001oF1hF1eb1jQ1nM1eQ1eF1ZF!70001rb2eF2eb2rb2ub2pb2jQ2QM25F1LF!50001Ub2kb3YM3kM3-Q4Bb46b3qQ3IF2hb1tM!40001Wb2bb3kF4GF4ZQ5Ob5mb5Qb54b4DQ3cb2ab!30001ib2ib3iQ4JQ4-b5vb6sb7Ob6pb6Qb5ab4gb3nb!20001bb2tb3kM49Q55b6Qb7Nb8Rb9Tb93b8Gb6ub5yb56b", "" },
		{ 34, 2, "!20001bb2tb3kM49Q55b6Qb7Nb8Rb9Tb93b8Gb6ub5yb56b0000001eb2jb3qM4BM5Eb6bb7vb9KbB0bCMbBhbAeb8Lb7Gb6Kb1ZF1fQ2qb3zQ4bQ5Sb6eb7yb9LbB5bD0bEvbEvbD4bARb8bb7Tb1xQ2sb41b4tb5sb6sb7-b9ObArbCwbFgbH_bIBbFxbC-bARb8yb36b4HQ4zb5wb6tb81b9RbAsbDUbG2bIvbKxbLUbJEbFhbCebANb4jQ5BQ5qb6qb7_b9ObBGbDzbGfbJObLqbNwbOnbMgbJ2bFhbCHb5mb6Cb73b80b9LbB5bDxbGbbJObMFbOubQgbR5bPrbM3bIhbFOb6rb7Ub8Ob9MbAqbDRbGLbJSbMSbPSbS1bT9bT2bRwbOtbLgbISb87b8lb9_bBCbDSbG9bIobM5bPNbSMbUibVWbV6bTxbQvbNybL3b9dbBZbCrbEDbGMbISbKhbN-bR1bTnbWDQWEMVKbU6bSLbPlbNJbCGbEDbFgbHSbJQbL3bMvbPWbSNbUdbWrQWGFVLMUCQSTbQqbOtbElbGkbJQbLBbMabN-bOfbR2bSubUUbWLbV_QV6FU3bSibR0bPGbHPbKdbN5bOabPabPobQUbS5bTCMU5bViQVeFUsFTxbSfbRNbPxbLHbOVbQvbS1bScbSgbSdbU1MTkFTqMUybV3FUgFUGbT9bRwbR7bQMbSrbUfbVZbVNbUkbUtQUyMUMMUEFUZM__0UdMUDbTdbSTbRfbUFbWgbXHbXXbW_bWYbW8QVcMV4FUYF!3__0TbQT7QSMbXObYGbYnbZ1bYcbXobXMbWZbVpQ!7__0", "" },
		{ 34, 3, "XObYGbYnbZ1bYcbXobXMbWZbVpQ!7__0YpbZsMZ-MZzFZTQYlFX-M!9__0ZSMZuFZzFZoFZKQ!B__0ZVFZqFZqFZdM!C__0ZeFZsQ!___0!___0!___0!Q__0", "" },
		{ 34, 13, "!___0!___0!f__0UmRU4RTjoTWoT5BSkB!A__0U_dUJRTsoTSRSztSZBSFdS3oRxR!7__0VJRUYRTyRTWoT4oScoSGRS1RRnoRfo!6__0V8dUtRUJRTqoTPoStRSWRSBRRvoRaoRVrRTJ!4__0UtdV0dUjoUGoTnoTHoSorSRoS6oRioRRrQzZQG4!3__0UsdU-dUqoUZoU5oTdoT8dSkBSNoR_BRKBQZZPXBOsS!2__0UOrUsrUOyTsyTnoTRoSzdSmdSYdS2dR4dQ7dOpdNWBMIBL86KFf", "" },
		{ 34, 14, "UOrUsrUOyTsyTnoTRoSzdSmdSYdS2dR4dQ7dOpdNWBMIBL86KFfRSTRedSOyR_yS6TSmoSKdS9dRuBR2TQATOaTMnyLBBJ-6IyzI2zNmyNwdPJBQ2yQNTRPTRldRKBQiiPpTOBBMXTKTyIriHj9GozFpzJZlJlKLGlMnlNw6OrKPklPDdONdN7TLaiKAlH-6GszG3nF8nEC9EM1EOzFMzGg9IG9JozKsnLpKLKdJz6Ja9Hv1GOnFT9ERnDZnCynAOzADzB59C09DMzEmzGDnHN9IIhH-zHe9G89Em9DpzCu1CM1Br97h97nz8M18xzABzBZ9CznELnFY1FPzFB9E09D7zCCzBbNBLfB6S5Z15Y96Nz72z7uz9a9AuzC4fDG1DEzCvzCFzBSzAqhAZWAVCAQU3kf3894Jn5Xn6Tz7qz9J9A81BH1BQzBHzAXzA3f9jh9dS9ek9Zk1hK0001-n3c95G96Tz7p98b99T19kz9g99Gz8vz8j_8iS8d_8Z_0000001Oz2nz4Qz5Sz6bz7Qz8818Pf8Sn8417uS7kS7fW7YN7Uh1O10001bc2Kz3Yz4Yz5Xz6Pz7617HW7FK72m6wm6gN6aK6UK6O11Mf00000022f2dz3Zz4c95Mz60f6CW69W61_5kh5D95Bn5Gz5Cz!20001Nf1sc2Sz3U94En4y156W52W4kh4C13p93w93wz3qn!40001jc2Iz38h3yN48m40W3Z12z12hh2oW2s_2l_!50001kc2Rh35m36m2z_2b11s11jf1sW1t_1p1!60001qc2PN2LC2BW1oc!4000", "" },
		{ 34, 15, "!60001qc2PN2LC2BW1oc!C0001hh1g_1ec1Qc!_000!_000!_000!_000!3000", "" },
		{ 34, 16, "!_000!_000!d0001fi!D00021i3Fi3Ri3Q6!C00039i4ii4u-4zB!B0002Ki4Ui61B69S5U-!A0002Ii4Di64B70J6uk6iJ!A0002Hi4Di63i70k6uJ6hD!A0002Si4L665B72J6vJ6iJ!90001rd30i4ei65B72J6wJ6iJ", "" },
		{ 34, 17, "!90001rd30i4ei65B72J6wJ6iJ!80001Oy34i40i57i6L-71J6tJ6hD!80002ei4Li56i5ii6fk74k6uk6gk!500026b2Qb2xM4Ei5Ci6Ki6j873Y76F6vF6gY!30001LF2fF3tb4Ib4nM5nB6ui7Ld7N-7Ek7386tx6hD!40003NT5rQ6HF6Iy6_T7SS7Pm7Nm7Fm73m6tS6hD!30001hT5XT76S7Hm7RS7VS7OS7MS7Im7Cm75m6uS6i7!30003zT6Ey6zS7BS7Lm7QS7KS7K77IS7Cm76m6-S6pS0000001My31y50F6Hy6tm73S7Fm!27KS7IS7Em78m6wm6nS00000022Q3vM5JQ6Ut6__79_7Km7KS7KS7J77Dm7AS6-p6cS6YJ00000024y4JF5ky6YR7A_7Km7Km7K_7KS7FS76m6vm6iS6aJ6WJ0000002MT4cT5qZ6eZ7Ku7Ku!27Km7Dm74_6wm6hS6aJ!20002ey4ld68Z6mR7Bt7Km7Km7KS7K77D-73S6vm6hS6ak!20002qM4z86JZ6kZ79Z!27Km7KS7DS73S6vS6fS6aJ!20002rQ4-y6cZ6_47ES7KS7KS7Km7KS7Fm75S6tU6fU6ZY!20002tF56F6rt75Z7Iu7KS7KS7Km7KS7GS75S6s-6e-6ZT!20003Ab5N877r7Qt7Lu7KS7Km7K_7Km7G-75S6s-6eT6ZJ000", "" },
		{ 34, 18, "0000003Ab5N877r7Qt7Lu7KS7Km7K_7Km7G-75S6s-6eT6ZJ00025Q25T3Z85Ny7Tr7UJ7Nu7KS7Km7K_7Km7GS75-6rd6eY6ZJ00040F3dy52y76T7WJ7Qt7Lt7Ku7KS7Km7KS7HS73m6sm6e-6Zr0006Bb5w873T7ZJ7OJ7Jt7KR7Ku!27KS7Gm76m6sm6eS6ZY0007br7dr7b-7Q-7JJ7Jt7Kt7Kt7Ku7K_7KS6G675m6s_6eS6aD0007R77RS7P77JJ7JZ!27Kt7KZ7Km7Ku7Gm76S6uS6gS6aD6VJ7M77L77KS7KS7KZ!37Kt7KZ7Ku7Dm76m6wS6hS6aJ6VD7O77L77KS7Km7KS7Kt7Kt7Ku7Ku7Kt7Ku7Jm79m6wm6hS6aJ6XJ7Qm7Nm!27KS!37Ku7KJ7KS7JS7Gm6sS6mg6b-6YJ7U_7O_7Lm7Ku7Km7KS7Km7K47KS7KS7Km7KS7Jm7Gg7AJ6rt6hu7Y_7R_7Mm7KS7K_!77Km7Iu79t6zu6pZ7bm7US7NS7LS7KS7KS7Km7Km7KS7K_7K_7Km7Km7FS74S6vS6iZ7h_7VS7OS7LS7KS7KS7Kk!27KS7K_7Km7Km7DS72S6tS6gZ7nS7Zm7QS7MS7KS7K-74x7KY7Ku7KJ7Kk7KS7JS7DS73S6vu6iJ7q-7eS7US7Om7LS7KJ7KY7LJ7MZ7KZ7KJ7Ku7Im7Dm74m6wu6iZ7r77i77ZS7Sm7MS7Lu7LJ7Nt7Ot7LZ7KJ7Ku7KS7Dm75m6vZ6hu7um7jm7bS7VS7PS7Mu7Mt7HF6wQ7Ny7Kt7KZ7Iu7Eu7546vZ6h4", "" },
		{ 34, 19, "7um7jm7bS7VS7PS7Mu7Mt7HF6wQ7Ny7Kt7KZ7Iu7Eu7546vZ6h484_7o_7em7YS7OS7Mu7886Mb5ub6Vb7LR7MZ7Iu7EZ77Z6v46hj8A_7w_7im7Zm7Im7Fu6W45b44p85x46o47PZ7OZ7Di75-6vJ6g48MS7_m7mm7V_7Dm6nt5_Z4JM2dF3lB5ui7SB7QB6xi72-6tJ6gk8US88k7qS7Wm72u6LZ4L82CT1Ky2ci4ui70B7IJ77T72k6uJ6hJ8em8FS7tS7Kk6fJ5d823F0000002ki4J66iS74Y6zB72-6t-6g-8rS8PS7rS72J6LY3cb!20002Ed4DB63i6Mi5Fi58i56i57i92S8dS81S7Bk6Or3nb!20001MX29y40i4ui4Ni3xi3li3ki9FS8qS87u7HS6Xr3sb!20001QV1gX1rT2_i3Qi2ni2Z-2Ii9BS8em7qZ73Z6Yt3cF1KE0000001VV1fV1dV1cy2CB1fd1fT1bT8xm8Em7RZ6_Z5wd2qT1X81TE1PV1XV1aV1YV1VV1TF1VF1Zy1Xy8bm7pS6_46HB40T1iK1Q81XE1WE1WE1XV1VV1UE1UE1UV1WV1UV87m75d6FB4HT2761T10001QV1YE1YV1WX1UE1UE1VE1UV1UV1TV7ld6bQ4vQ34Q1gK0000001PE1WE1XX1VV1UE1VE1VE1TV1SX1SX7ad6HF4Ob2Rb0000001OV1UE1WE1VV1UE1TE1TV1TV1RX1QX1QV7Vd6Dy4NQ2Sb0001K81SV1VE1WV1UV1TV1SE1SE1QX1PX1OE1OE7ai69y4Py2WQ1ah1Rj1WE1XE1WV1UX1TX1RE1QV1OX1NE1ME1MV", "" },
		{ 34, 20, "7ai69y4Py2WQ1ah1Rj1WE1XE1WV1UX1TX1RE1QV1OX1NE1ME1MV7cN68y4Ly2aF1rc1ec1Y81XX1WX1UX1SX1QE1OE1NE1ME1LE0007fN6YT4gM2oy1rN1go1ZX1XE1VV1TV1RV1QE1OE1MV1LX00000079y69B4Xy2fT1o81fE1ZV1XE1WV1TX1SX1PV1NV1ME!200067-5SW47T2XS1kr1ZE1ZV1XV1VX1TX1RX1PV1NV1LE!20005K_4gW3kB2b_1e-1YE1YV1XV1VV1TX1RV1PV1NV1LE!20004FM3fM3182Md1Zr1YV1YV1WV1UE1SX1QE1OE1MV1LX!200034Q2Tb1q81YF1YV1YX1XX1VE1TE1RE1PE1NV1MV!300020j1Zd1ZE1YE1YX1XX1WV1UE1SE1RE1PE1NV1LV!30001NN1RX1XV1ZE1YX1XV1UE1TV1SE1QE1OE1MV1KE!40001SE1UX1ZV1XV1VV1TV1TX1RE1PE1NE1ME!40001QV1VE1UV1WV1VE1TE1TV1SE1QE1OV1NV1LV!40001WE1WE1WV1UV1TE1TE1SV1RE1PE1OV1MV1LV!40001TE1VE1UV1TE1SE1RE1RE1PV1OE1MV1LE!50001QE1TE1TE1RE1QE1QE1PE1OE1ME1LV1KE!50001QV1RV1RX1PX!21OV1ME1LE!70001QV1QV1PX1OX1NV1MV1LV1KE!8000", "" },
		{ 34, 29, "1c81YV1XV1XE1WE1UV1TE1RE1PV1NV1LE!50001jj1cc1XZ1XV1XV1WE1UV1SE1QV1OV1MV!50002HQ1pf1fc1Zo1YX1XV1UV1SV1RV1PV1NX1LX!40002zx21-1sc1gc1Zy1XV1VV1TV1RV1PV1NV1MV1KV!30002q726m1sc1h11Yr1XV1VE1TE1SV1PV1NE1ME1KE!30002gC1_W1pf1df1YX1XV1VE1TV1RV1PV1NV1LE!40002B_1df1j11Zf1WE1VE1UX1SX1QX1OX1NX1LV!40001Zh0001Mc1Vh1TE1UE1TX1RX1PX1NX1LX!90001SV1SX1SV1QV1PX1NX1LX!A0001RX1RV1PV1OX1MX1KV!B0001QV1PV1OX1MV!C0001QV1OE1NE1LV!C0001SV1PX1MV1KV!D0001NE1NE1LE!F0001LE!F0001MV!F0001ME!6000", "" },
		{ 34, 33, "1Of!F0001X1!F0001ff!F0001Yf!F0001Oh!W0001Rf!F0001Pf!_000!r0001f91dc1Rc!D0002Pn25c1sc1fc1P1!B0003J_2hm2NS23m1oh1U1!A000", "" },
		{ 34, 34, "3J_2hm2NS23m1oh1U1!A0003uI3IC2zD2kD2JR1uN1cf1Sj1SV1PX1OX1L8!40004DU3v73bD3KD31t2WR2741xZ1sR1sD1sD1l_1ff1UK!20004fa4MD43U3lD3Vr3ER2nR2eo2bR2Ut2UD2LU25N20f1W40000005BD4qU4VC4B73xY3mo3aR3Qo3Io3BR35R2-U2jU2TN1_f1Xr0005VI59C4u74cC4MJ4Bo3_R3-R3wR3sR3lR3ak3H731U2Yu1xu1VZ5fI5NI57U4z74jk4cr4SR4TR4TR4Oo4Nr4973lC3S732U2WU1_m5oI5WI5JD5AJ50k4vJ4qR4rR4qt4pJ4lD4eU4F73tC3QC2y72Yr5nI5bI5RU5JU5E756k52R54R54J52J4_U4tU4gU4HC3qI3N72_r5n75c75VU5OC5II5FU5CD5CJ5D75E75EC5474x74gC4DC3nC3NY5pD5d75XU5S75NI5LC5HD5GD5G75II5LC5J75A74yU4aC4AU3nD5qa5fU5ZU5U75RI5PI5N75KU5K75P75SD5QU5NU59D4sU4XU4AD5tU5kU5a75V75SI5PC5KC5K75LU5RD5Xa5Ya5WU5Na56D4pC4UU5xD5nD5eU5V75RC5M75JC5KC5NU5UU5ba5da5ea5VU5J755C4nI5zU5nD5eU5V75RU5MU5KI5M75QU5YD5ga5ia5iC5ZU5MI5CU4_76075p75d75X75SU5OU5NC5QU5VD5b75iU5kD5j75eD5OU5D754D__05nC5eC5aU5UC5RI5R75VY5WD5ZC5fU5ga5ga5cU5QD5DD53a", "" },
		{ 34, 35, "__05nC5eC5aU5UC5RI5R75VY5WD5ZC5fU5ga5ga5cU5QD5DD53a!4__05WC5WD5Xr5XD5Z75cD5bU5XC5U75J757U4za!6__05UD5UD5VC5XU5UD5RD5M75C75074wU!7__05RY5QC5R75PD5L75F75574yC4rC!8__05NI5MC5K75EC58C50C4tC4n7!9__05II5FD59D53U4xC4rC4lU!A__05AD55D50I4vI4pC4j7!C__04-C4tI4oI4iS!E__04nI4hm!___0!___0!7__0", "" },
		{ 34, 43, "!___0!___0!O__04UJ4Vk!E__04V74XC4ck!D__04X74cC4gJ4lJ!C__04bU4fJ4oY4vD53C!B__04gD4qJ4yY57a5HU5KD!A__04lD4vY56r5Ir5Oa5QD!A__04nC4_U5CY5MY5RD5TU5WU!9__04oI5075Bt5Ka5QD5VU5YU!9__0", "" },
		{ 34, 44, "4oI5075Bt5Ka5QD5VU5YU!9__04oI50I5AJ5FY5La5RD5VU5XU!8__04iC4uC54D5CD5Ha5Ma5SU5VU!8__04ZC4mC4xU56D5BU5GD5NU5WU5aU5ZU!6__04UC4g74qD4_D5775C75KD5SD5bD5ea5gU!5__04NC4bD4na4zD5675DU5MD5UU5dU5ia5m75mI!4__04FC4Za4ka4xa57U5FU5N75X75fU5mD5t75sC5qk5oJ__0__05iU44D4SD4lD4xD59U5HU5T75d75kD5rD5zU5zJ5wY5uC5r75oU5nU3p74AU4YU4wD59U5KU5a75jU5pD5xD61763761U5-75xC5v75u73f740C4TI4p75A75SD5gI5nI5v75_C64C64763764D62a5_D5_73TU3rC4Gm4nI5A75YU5k75rD5yU62C63C63764765D66D66a6673HC3gC43I4aC5275OU5dU5oU5zU62U63763U65D66U68D69D6BU3473SC3sI4NI4o754U5OU5XU5i75sU5xa5_a62a64U6876AU6DD2r73E73eC4574ZU4tD56U5FD5RD5b75kU5ra5wa60D66U6BD6CD2WI2_I3JD3ca42D4HD4bU4sU57a5KD5aU5lD5rD60U69D69D64D2EI2hI31U3IU3XU3m73_74JU4eU4-U5FD5WD5mD5yD5-U5xU5gC1tK2Kh2fU2tC3573JI3bC3v74BD4Z74wU5BD5RD5bU5YU5T75EI", "" },
		{ 34, 45, "1tK2Kh2fU2tC3573JI3bC3v74BD4Z74wU5BD5RD5bU5YU5T75EI1Vd1vW2AD2PU2fC2v73CC3WC3q74A74X74qU55D5AU56D5274mI0001S81YK1nf23h2WU2pD38a3Ra3nU48U4PD4fU4ja4eD4WC4HI!30001Sh1__2La2ia32a3OU3mU3xa46U47D4473-I3mC!40001WX1ua2GU2e73073MU3U73eC3gI3dI3VU3I7!50001QX1tx2A72cC2-U35D3AU3GI3DU33U2pU!60001NV1nx29C2bU2jD2oU2s72tD2gC2RC!70001SV1hj25f2LN2Sm2XI2aD2Qm27h!80001MX1ZN1p11-129K2DN22f1i1!A0001Rl1cc1pc1tf1hf1Ml!C0001T11X11OK!_000!c000", "" },
		{ 35, 1, "!_000!_000!N0001MX!E0001MX1pF!D0001LE1oQ2SQ!D0001SM22b2ib1LF!C0001iF2Gb3Rb1tM!C0001sF2ab3ub2ab1jb!B0001yM2nQ4Db3nb2vb1lb!A0001tF2qb4Kb56b47b2qb1gQ1ZF1RM1OQ1Tb1YM1VM1Vb!20001lM2rb4Wb", "" },
		{ 35, 2, "56b47b2qb1gQ1ZF1RM1OQ1Tb1YM1VM1Vb!20001lM2rb4Wb6Kb5Qb45b2cb1tM1jM1ib1pb1uQ1tM1qQ1jb1Tb1Qb1rb3Kb5Cb7Tb6ab5Yb4Db36b2yb2zb2yb31b33b31b2xb2lb3Fb3Tb4qb6hb8yb7db6eb5jb5Ib57b4zb52b51b54b56b4rb4nb53b5Nb6Db7mbANb8-b7ub73b6sb6gb6ab6Rb6Yb6cb6cb6gb6Xb6mb6-b7Zb90bCHbASb9Mb8Mb8Gb8Fb81b7_b7rb7tb7rb85b8Fb8Tb8kb9AbAIbFObCVbAyb9tb9gb9obA3bA7bA3b9kb9Xb9kbATbAmbB1bBNbCGbISbFPbDNbB-bBjbBlbCAbCobCfbCMbBvbBnbCwbDRbDobECbFSbL3bIPbGNbETbDobE5bEpbFXbGPbGGbFqbFgbF_bGrbHjbIYbKFbNJbKlbIwbHGbGKbHXbI5bJebKabKxbL0bL2bLobMfbN7bNQbPIbOtbMyQLNbJqbJQbKhbLzbNfbOBbOKbOfbQ6bRkbSFbSPbSabTJbPGbNVQMnFLkQLebN2bOXbPbbQ6bQIbR9bTBbUUbV4bVfbVrbVYbPxbOCbNLbMjbNIbOvbQAQRAbR-bSdQU7bU-bW5bWmbX9bXMbWwQR7bPTbOPbNqbOfbPwFQhMRqQSlMTjMUZFVPFWNMXQbXzbY6MXLMRfbQfbPjbO-bPhMQTFREMS7MSxMTwFUbFVFFV_MX3bY6bXyMXPMSMbRgQQzQQKbQnbRSQS2QSnbTUMU5MUjbVKbVyMWwbY6QXsMXIM__0SiQSTFRsbSFQSpFT7QToQU7FUabUwQVVMWHFX6bYHQXlMX7M", "" },
		{ 35, 3, "__0SiQSTFRsbSFQSpFT7QToQU7FUabUwQVVMWHFX6bYHQXlMX7M!___0!___0!___0!___0!F__0", "" },
		{ 35, 13, "!___0!___0!___0!___0!F__0KFfJIfIW1HU1!C__0", "" },
		{ 35, 14, "KFfJIfIW1HU1!C__0I2zH4zG99F8nEDnDPnChnBl9!8__0FpzF09EF9DUnCdnCCnBe1BMCB3kA-k!6__0EC9DdnC-9C7fBn_BaCBIkB0kAhCAdCAWkASU!4__0CynCR9ByWBiDBTCBACArkAXCACCA4C9yk9uU9sU!3__0Br9BZ_BPDBDDA-CAfkALkA0k9jk9YC9RU9Uk9RD9QD9WU__0__0B6SAyDAnDAekAPCA8k9rk9YU9Ak90k90a90790U8_D96U9DU__0AQUALUACkA2k9sC9fk9KU8-U8ek8YD8ba8cC8b78fU8kU8qJ8pY9Zk9TC9NS9MC9Dm91C8i78Mk85U89D8DD8J78NU8QD8RU8WJ8XD8Z_8Xm8V78U78OC8HU81U7nD7i77pU7wU8378AU8DU8EU8GJ8HD7Uh7Pf7VW7Xm7ZS7VU7ID7F77PI7Y77gU7pU7wU7_D81U84786J6O16I16LK6aS6dC6g76qC6yC76I7FI7P77WU7fU7mD7r77uC7wC5Cz57z5US5gS5-763D6J76WI6jC6yU76U7G77OC7XC7e77kI7nm3qn3n94Nz4om54_5U75jD6076JC6b76rU7077AC7IC7O77TD7a72l_2hf37z3hf4C_4eI58U5TD5uD6ED6WU6m76w77477AC7G77P71p11vc2Cc2c13Kh3w74QC4yU5MU5uD6CU6U76j76uU72C76D7D70000001Nc1nc2G93CK3jC4DC4k75IC5r769U6SU6fD6pD6-D72U", "" },
		{ 35, 15, "0000001Nc1nc2G93CK3jC4DC4k75IC5r769U6SU6fD6pD6-D72U!20001L11gc2H131_3hC4DU4fC5CI5j764U6KU6ZD6nU6xD!40001aN2BN2vN3f_47U4ZC57U5lU60U6M76Z76kU!50001ch2BN2vN3jW4FC4nU5QD5qU6OU6jC6r7!60001f12A13013wh4cm5BC5qU6RU6y77B7!60001Pc1iz29934z4IN4tI5W76Dk6uk7RD!70001Oc1P929z3P14W_5975t76ak7FU!90001Lh2W13jh4oJ5Uk69S6w7!A0001a12i13tQ53Y5kS6Xm!A0001Nh1t12tF49Q5Kk68_!B0001ic2PQ3lb55S63m!B0001Vr2TQ3rQ51_62k!B0001PQ2O83md4xp61Q!B0001Kb2Wb3gy4q862b!B0001Op2YN3hy4sT60T!C0002T83gQ4tT64T!B0001Ky2Tb3iQ4vF68F", "" },
		{ 35, 16, "!B0001Ky2Tb3iQ4vF68F!B0001cK2Sb3hb4_b6HM!A0001O11sc2QF3lb56Q6NF!A0001bK29W2k847b5Lb6aF!A0001tS2Tk3PQ4bb61y71T!90001Th1_S2mM4Tb5fy6UB7ZT!90001gf2B83hb5OM6Qp76S85W!90001jK2pF4aF6MS70p7dp8XW!90001Rd32i55i72S7c785m8x_!70001ZT1-T2t63xi65i7Di7vS8RS90S3Q637i2ci1si1KB1Md1aB2JB2ji3S647i55B5Ji5ai5pi5vi5zi4zB4wi4sB4bi4Vi4Ti4Ti4gi4dB4oT4fB4Oi3ni3di35i2li2ii5U-5Tk5bB5W-5U-5U-5TJ5dJ!700027J6iJ6Tk6EJ61k5sJ5kJ5iD!90006hD6TJ6Ek62k5sJ5kk5hY!90006iJ6TJ6FJ62k5s85lx5hD!90006iJ6TD6FJ62J5sx5kQ5hJ!9000", "EO165klFO365GlIO264m6KO264KlMO263ulOO263Y6QO2636lSO262glUO162E6VP162E6DT115klEU125klFU325GlIU224m6KU224KlMU223ulOU223Y6QU2236lSU222glUU122E6VV112E6" },
		{ 35, 17, "6iJ6TD6FJ62J5sx5kQ5hJ!90006hD6TJ6EJ62F5sF5kY5hJ!90006gk6Tk6Ed61a5sM5kJ5hD!90006gY6S-6Ed61Y5rD5kJ5iD!90006hD6SD6ED61J5rD5lJ5iD!90006hD6TD6ED61k5rJ5lk5iD!90006i76TJ6EJ62J5uk5nJ5jJ!90006pS6cS6Pk6Dk63J5zk5vJ!90006nS6jS6dk6XJ6QJ6Lk6HJ!90006YJ6Yk6YJ!26Vk69i!90006WJ!_000!r000", "E0165klF0325GlI0264m6K0264KlM0263ulO0263V6Q02636lS0262glU0262E6F2265LlH2164y6D6255klI6254m6K6264MlM6253ulO6263S6Q62636lS6262glU6262E6F8245LlH8134y6DB116LiEB115y6HB215TiJB124o6MB114RiNB163p6DC167ETEC516MiKC114h6LC255CdOC263V6QC2636lSC262glUC262E6ED156RiFD216dTHD256AdJD255ldFE126xTGE146WdFG126YdLH215RdNH133k6DI116aiEI315u6HI115fBII215BiKI214oiMI164giOI223Z6QI213DlSI212h6UI212El3J566cl8J117Ji9J11716AJ216G6CJ215q6EJ216JBGJ165_BHJ126OTIJ165YBJJ115odKJ124e6LJ1158dQJ113WiRJ1445TSJ313PBVJ162Fn1K266cl8K128JT9K267iBBK167CBCK126rBDK1271TEK166NBFK166pTJK1467TLK165UTNK164-TOK224QBQK163vBSK133VBTK143uTUK143Yi0L166clHL146WTKL1253B8M1482TCM1177TDM116iBOM144LBPM144gTCN136odDN1274TKN134d6RN113ZBSN133JiJO125tTMO124jBRO124QTTO212hi3P566clDP116cBGP115uBHP116ITIP115RBTP362J61Q266cl8Q166dl9Q217HiBQ146RiCQ235llEQ235MlGQ224yiIQ224T6KQ234AlMQ233hiOQ223GiQQ222riSQ162gi0R156cl9R117fdAR117yT9S216viGS315VTJS1155iOS1142dPS123pdQS212oi9T116TiAT116A6CT416JiGT126gTHT125pBIT136DTJT135cTKT514TiQT133sdRT1144d9U116xBAU216biCU1276TDU126YdEU1271TFU1267dKU125OTLU224xTNU224UdPU123zBRU124JT3V516cl9V217UdBV116vTGV216JTTV312J6" },
		{ 35, 18, "!_000!K0006VJ!F0006VD!F0006XJ!F0006YJ6Yk6Yk!D0006hu6gu6gu6bJ6VJ6QJ6Ok!90006pZ6fu6TJ6Jk6AJ65D60D!90006iZ6WZ6HJ65k5wk5oJ5jJ!90006gZ6TJ6Ek61J5sk5kJ5hJ!90006iJ6Tk6Ek61D5sD5kk5hJ!90006iZ6TJ6ED61J5sD5kJ5hJ!90006hu6Tk6FJ62k5sJ5kD5hD!90006h46Sj6E461d5sY5kD5hD!9000", "00666cl60366cl90216zBB0416bTF0315sBI0215RTK0114rTL01158TM0214STO02143TQ0213VTS0222gBU0262Ll91216cdB1316FiE1215tTG1215UTI12150TK1114QTL1134uBM1113-TN1154UBO1113YTP1124DTQ12136T923170dC2116mTD2146KTE2125kdF22164dH2315hTK21152TM2114gTO2114DTQ2213iTS2213ET93227SdB3216zTF3115niG3116LTH3135kBI3136DTJ3235fTM3134zTO3214XTQ32148TS3133DTT3123cTB4126mTC4117ATE4126gTF4126ABG4126fTL41257BO4124VTP4324Kd95216sBC5116bBT5112-B06636cl66436alA651656F6135gBG6134u6H6115GBI6115wTJ6115UTK6413xlO6133NiP6412zlT6312LiA7126BiB7116aTC71170TD7226IdH7124siI7224V6K7323xlN7123biP72230lR7122j6S7213MTU7222KfB8216GiS8212xB19656cl79166cl89117ld99217KiB9316-BE9216JBG9215uiI9215RBK9154g6L91158dM9214liO9214GBQ9213mBS9123FiT9233TdV9162En8A1287T9A227YBBA1475BCA217LTEA156PBFA126iTGA145-BHA126ITIA165SBJA145uTLA125RTMA114fiNA115BTOA114HBPA223eiRA154CTCB136odDB157DTMB313v6SB143VB8C128JT9C227jBFC1273THC126cTLC125lTMC214xBOC224SBQC123xBTC1241TUC123hBMD2150B2E516cl8E1182T9E117TBAE116xiBE116ZiCE127LTFE116kTGE215X6JE116BTKE124rBLE115QTME114mBNE115BTOE114HBPE213diTE113idUE113Ai4F616hlAF216G6EF225c6GF125LlHF114s6JF115UBLF114pBMF214SiOF123viPF323AlSF312o6VF132GnDG115klHG2158iJG314S6MG21446SG11316TG112c6UG112ElDH116eBEH115z6FH216TdHH2562dJH615BiPH113tiQH1136lRH163niSH124PTTH163GiUH112piDI147QTEI146cBFI1271TGI126fdJI225qdLI225LdNI114uBOI115ATPI114DBQI114YTUI113gTVI152TKNJ114OiOJ114jdPJ213riSJ134BTUJ112WiFK215wiJK215cdLK4157BPK2140BUK133aTFL116ddGL126SBJL314jiML114RiNL114_dOL115ITPL214QBDM116qBEM116EiFM116wTHM215PiJM264Y6LM2159dNM363f6QM114YTSM114RTEN315glHN264-iLN214K6QN213K6SN11316TN162hlUN262E6EO165klFO265LlLO2646lQO2636lSO162glJS244Y6NS343e6HT234-iTT132glUT232E6EU125klFU225LlLU2246lQU2236lSU122gl" },
		{ 35, 19, "6h46Sj6E461d5sY5kD5hD!90006hj6Sj6Ed61T5sr5kY5ir!90006g46SS6E-61Y5sr5lY5iT!90006gk6Sk6EJ61k5sJ5kD5hk!90006hJ6Sk6Dk5_k5sk5kk5hJ!90006g-6PB6BS5-S5qS5g-5h-!800027D57i59B56i54i55i55B5Ek5M-56S4iB4J-3nB3P-2-B2Z-2C-24-3ki3Yi34i2qi2pi31i3Wi3-i3zi3qi3Pi34-2Xi1zB1hB1bT1ey2Ii1oB1ZT1Xy1Uy1Uy1dB26B2N62R62B61_-1eB1Vy1Sy1Py1Py1bT1Xy1Uy1SX1SV1SX1RV1R81RT0001Sy1PT1Oy1Oy1NV1MV1Ly1Xy1Vy1SX1RV1QX1QX!21PV1OX1NF1MF1MX1MX1LE1L80001UV1TV1SE1QE1PV!21OV1NE1ME1LE1LV!40001TV1TV1RV1PV1OV1MV1ME1ME1LE1KE!60001SX1RV1QX1OV1NV1LX1KE!90001QV1PV1OV1NE1MV1KX!A0001OE1NV1NV1MV1LV!B0001MV1LX1LV1KV!C000", "E0165klF0315GlI0264m6K0264KlM0263ulO0263U6Q02636lS0262glU0262E6F1265LlH1164y6D4115klE6155klI6254m6K6254KlM6253ulO6253T6Q62536lS6252glU6242E6F7245LlH7144y6" },
		{ 35, 34, "!_000!K0001VZ!F0001_m1WJ!E0002Yr20Y1X8!D0002_r2VY1vY1aX1MX!B0003NY32Y2SD1uY1gj1Sh!30001L81KV!40003nD3S73272TD2Ga2A_1xf!20001pf1fK1W81V81hf1fc0004AD3qD3P730U2kU2e72WC1-W1eW2CW2gm2M_1uS1sj2Nh2Ef1fh4UU49D3yU3XU3ED30U2vC2m_2RW2xS32a2xa2bD2cU2z72vS2ZW4nI4U74FD46D3lU3UU3H73AI38C3HU3La3Da37a3AC3N73Kk39J4_74iI4Y74RD4HD43C3oI3k73fC3mC3r73kD3fa3im3oS3tu3kt54D4x74lY4dr4VY4SU4MC4Gk4Fk4HC4VC4M74CD4CS4MC4QS4MS53a4wa4ro4ho4ZY4Xk4Vk4au4eS4om4yS4xC4q74nm4tm4wS4rZ", "" },
		{ 35, 35, "53a4wa4ro4ho4ZY4Xk4Vk4au4eS4om4yS4xC4q74nm4tm4wS4rZ4za4sa4or4ko4dJ4ck4iu4mS4uI54S5ES5ES5AC58m5Fm5HS5Ck4wU4pU4lY4iY4jY4nY4rr4zr57J5JS5TS5Tm5Tm5TS5Wm5Wm5TU4rC4kC4hD4fY4jR4qY4ur51Y5EY5PS5ZS5am5bS5bm5b_5Zm5XS4n74hC4eC4cJ4it4rt4zJ57k5Jk5Sm5XS5XS5Wm5Up5Vm5V_5Vp4lU4fC4c74b74fU4ok4ym56S5HS5NS5PS5PS5O_5Mp5Mp5L_5Mp4j74dS4bS4ZS4cS4k74u_52_5Dm5HS5IS5I_5G_5E_5Dp5Bp5Dp4iS4dm4am4Xm4Y_4fS4op4wp54m!258S56p56p53p52p54p4hm4cm4Zm4Um4V_4c_4hp4o_4wp4zW4-p4-p4_p4-p4wS4uS4wp__04bm4Xm4Sp4Rp4Wp4ap4e_4lp4qW4rp4sp4sp4qS4np4nW4pp!2__04Tp4Rp4Qp4Up4Xp4bp4fp4ip4jp4kp4ip4hW4hW4kN!B__04c64dl4cl4ep4h6!B__04VW4Yl4Yl4bp4fp!B__04Ol4Ql4Sl4Wl4al!C__04Hl4Jl4Ol4Sl!C__049l4Al4El4Jl!C__041642l47l4BK", "" },
		{ 35, 36, "!C__041642l47l4BK!C__03w63x63_643l!C__03sl3sl3vK3yl!D__03ql3rK3uK!D__03u63vK3xl!E__03-N416!E__044l466!F__04D6!___0!___0!O__0", "" },
		{ 35, 41, "!___0!___0!___0!R__066S!F__065S!E__06Bp66S!D__06K_6Fp67p!D__06M_6G_68W", "" },
		{ 35, 42, "!D__06M_6G_68W!C__06Zm6Op6Gp65_!C__06em6Qm6Hp63p!C__06fS6TS6FS62m!C__06bS6Nk69S5xS!B__06hm6XS6IS65k5sS!B__06em6TS6Ek60S5nS!B__06Wu6Nk6AS5yS5hk!B__06N-6DS64S5sk5d-!B__06EJ66S5zS5nS5Zk!B__064S5xS5q_5hm5SS!B__05uS5n_5g_5am5NS!B__05mS5hu5bS5US5Hk!B__05iZ5dS5Wm5OS5Ek!B__05ht5cu5TC5KS5BS!B__05ht5cu5Xu5NS5DS!B__05ku5gU5cU5TC5IS", "" },
		{ 35, 43, "!B__05ku5gU5cU5TC5IS!B__05qJ5pU5mU5fU5VC!C__05z75xD5pC5fU!C__069C6775-m5nC!C__06L76JC66I5uI!C__06PU6IC6775uU!D__06D76475rU!D__066U5yI5o7!E__05r75pD!F__05qU!___0!s__0", "" },
		{ 35, 44, "!Q__06bC6dI6eC6jU6o76tC!6__06O76TD6X76ZC6dI6fI6hI6lC6rC6w76_7!4__06FC6LC6SU6WC6YI6dI6gI6jC6nC6sC6w76_7!2__05zU65U6C76JC6P76U76ZC6eC6h76kU6nY6rY6wU6_7__0__05nD5vD62D69a6HU6O76UD6XD6cD6eY6eJ6iR6mr6qY6xk5iU5j75nU5uD60D68a6Fa6ND6TD6WD6ZD6aY6aY6ct6ft6kJ6qk5nU5oC5sU5yD62D69D6FD6Ma6S76UU6SD6RY6Mt6Lt6SZ6Yk6f75u75vC5zD60D66D6AD6Ha6MD6PU6MD6JD6Ft67R63t6Ct6LU6T75_760762I65C68D6CU6BC6EC6F76D762J5tR5jt5aJ5iY5sC64D66767C6AC6BD6CU6AC66765C6575uk5fU5Tt5HY58U5Ak5Jk5YC6BU6EU6E76EU6AU6575_75vU5hD5Ra57a4wa4mD4c74dC4i74wD6DD6EU6EU68a62U5u75j75b75BD4pa4VD4HD47U40C3_I45C4EU6CD6BD62D5-D5pC5fC5T70004cU4J73-73mU3YU3PI3RI3TC3c764D5uD5k75YC5LC56U4wD0000003sC3WU3IU3272yD2zI2_C3EC5gC5RC5G753U4qD4cD4O74173ik3MC31U2nC2V72RD2XU2c72p75EI4_I4oU4YD4JU4873zC3gU3OY2_J2g72NI1_f23W2DU2JU2VC", "" },
	},
}
]=] },
{ place = "ReplicatedStorage", name = "SeaCoastData3", class = "ModuleScript", old = nil, source = [=[
--!strict
-- Purpose: the coast's rough shape, part 3 of 3, baked by tools/coast from the map: ground corners every 40 studs, buildings as blocks on 20. Only data.
-- Dependencies: none. Public: X0, Z0, Cell, Side, Offset, Alphabet, Palette, Tiles { x, z, corners, blocks }; read by SeaCoast.

return {
	X0 = -18400, Z0 = -15000, Cell = 40, Side = 16, Offset = 64, Alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_",
	Palette = "4b8170b1a791a8864c6a875483775f36393b857f737080575b5142bfb5a3581a22736c617483596979514a3e30504a44945e3f1e202377895c72755198937e5a6f5c49433e9493742a2d2e6d8268403b3676644c78815e635e566d7c534d41338a906e5144366d6f4d7c705265744d38332fbaae926c655969ab92aca289687c62a19c827b756d8e8167737d558e887a7d8762c9bfac705f4780856a3e44456c664b63775e756b4f7a7a564e53535166575c66465f584db7ae9b6b715a828d67",
	Tiles = {
		{ 35, 45, "5EI4_I4oU4YD4JU4873zC3gU3OY2_J2g72NI1_f23W2DU2JU2VC4mI4WI4ID42U3tC3jC3Y73JY33Y2gk2Km1sc1Sc1M11if21m2AD4HI41C3p73fU3XU3MU2_r2to2fr2J41nf!30001Wf0003mC3Z73PC3I73BU2lY2Qo2Io2Gt1lh1Py!50003I738U32U2xU2cY2AY1q41uN1rf1Ot!60002pU2cD2YU2W72HS1nh1X81Vf1MK!70002RC2BN26f2411hc1M4!A00027h1q11jc1Rc!C0001i11NN!E0001Ml!_000!_000!6000", "" },
		{ 36, 1, "!O0001LM1LM0001Lb1OQ1UE1aE1XV1UE!60001TQ2MM2LQ2fb2eb2eb2Yb2Xb24M1sF!50001dE2fb3WM3oQ46b49b49b3-b3vb3Nb2nM!40001iF2Qb3lb4IF4oM5Rb5eb5fb5Nb5Ib4eb40b!20001TF1uF2Ub3ab4bQ58M5yb6ub7Cb7Db6tb6Ib5tb5Eb0000001gM26M2ZQ3Wb4Xb5Qb6Mb7Db82b93b9Ab8wb7tb76b6Pb0001Qb1rQ2WF3Fb4Gb5Hb6Hb7Sb8HbAXbBIbC0bBOb9eb8jb7ib1MX1iF2QF38F3_b52b65b7Ib8TbAhbDDbE9bEtbDnbC1bAKb9Hb1pF2ZF3FF3vQ4rb5sb6xb8LbAEbDMbGIbHEbH-bGIbDubC8bAKb2SQ3KF41F4mQ5ib6bb8GbAHbCrbGmbJRbKObLAbJJbGLbE5bC8b2ib44M4oF5YQ6Vb7tb9lbBqbFSbJKbLhbMUQMtMKqbHkbFIbDYb3Rb4pQ5cM6MM7Vb9AbB6bDwbHRbKrbN4QNOFNKMLUbIubGdbEvb3ub5JQ6GM7Bb8lbATbD3bFqbJBbMFbNuMNzFNsQMDbJobHybGEb4Db5ib6tb8Ib9tbBybEcbHNbKEbMwbOnbOeMO3bMkbK-bJobIJb4Kb5zb7gb9IbBBbDMbGIbIsbLMbNzbPKMPHFO_MNbbMMbLKbKBb4Wb6Ob8KbAHbCWbF7bIAbKDbMZbO7bPNQPlFPUFP3MNtbMybM2b", "" },
		{ 36, 2, "4Wb6Ob8KbAHbCWbF7bIAbKDbMZbO7bPNQPlFPUFP3MNtbMybM2b5Cb79b96bBIbDzbHBbJrbM0bNSbOVbPdbQ6FP-FPZMP2QOPbNnb6hb89b9xbCKbFQbJPbN5bOjbP4bQBQQQMQMFQSMQPQ__0__0Pzb7mb9AbAzbDzbHVbLnbQ2bQNbQnQQwMQaMQcFQlFQuF!2__090bAXbCebFPbJGbNibRKbRZbRMbQzQQaFQSFQaFQuF!2__0AIbBsbEGbG-bKjbOIbRmbRxbRNbQzMQXFQLFQOM!3__0CGbDRbGBbJ8bMsbQebSHbRbMRFFQnFQ6FPqMPpb!3__0FSbHKbKDbMYbPQbRWbReFRPFQ_FQIFPYFPIQPHb!3__0KFbLxbNUbP3bR8bS3bRWMRGFQnFQ0FPBFOxb!4__0PIbPcbR5bRYbS_bSgbRdQR8MQjFPvFO-FOeQ!4__0TJbTGbTfQTmQThbTCbSGbR9QQfFPkFOgF!5__0VYbVKbUvbUXQTzbTcbSZbRWbQXQPUQ!6__0WwQWPQVqQV8MUQQThQSmQRbbQcM!7__0XLMWcFVkFV1MUKQTfMSwMRmb!8__0XPMWgFVnFU_FUGQTcF!A__0XIMWfFVnFUyFUDM!B__0X7MWOF!E__0", "" },
		{ 36, 14, "!___0!s__08pY!F__08XD8Zt!E__08HD8JJ8Kt!D__086J87U87U87J!C__07wC7xU7xU7w77yk!B__07nm7pC7n77mD7p77s7!A__07a77g77gU7fU7iC7l77rC!9__07P77VC7ZI7ZI7a77eC7k7!9__07D77J77OC7SI7T77X77gU7rU!8__072U7877D77H77MU7Ua7cD7mD7vU!7__0", "" },
		{ 36, 15, "72U7877D77H77MU7Ua7cD7mD7vU!7__06xD7177977F77K77Ra7aa7iD7sU7vU!6__06kU6v773C7D77J77QU7Ya7ga7oD7sU!6__06r76-776C7EC7KC7TU7dD7nD7wU7-U827!5__07B77TC7ZC7f77nD7wD80788C8F78O78W7!5__07RD7k77k77sU82D8BC8KI8RC8nk8tk8xk!5__07FU7lC7y789U8IC8UI8dC8zk9Gk9Ik9Jk9ID!4__06w77cC88m8PC8bC8mC90k9GC9ZU9bU9eD9ak!4__06Xm7G783I8QU8aU8lC8yk9SC9nU9pD9pD9Zk!4__068_6_U7kU8Q78bC8mk8-I9XC9wD9zD9yD9ak!4__063m6xD7lU8W78ik8qU8zC9Tk9rD9xDA1k9RS!3__04ed62k6v77hU8W78oU8uU91k9OU9nJ9zu9zu9148At76y66y55y3kT61Q73I7pI8b78yU94C9Lk9jk9kk9ot9UZ8bZ7l46ij5ht4VM36d62b79-7-C8j79DC9UC9pk9mk9YJ9Gt8-t8EZ7L46KZ54Q3vM2sZ60T7E-7-C8lC9Ik9bU9mC9XI9Nu95J8jt7uR6_r5lb4Wb39b2IQ64T7M-80m8fC9AS9OC9YC9NC9Eu93u8et7aT6Xy5Cb3lb2HQ1rh68F7Sd87m8fS91S9Ek9Pk9IC9LS9Au8Y87VS6T-4wb3Mb2141T1", "" },
		{ 36, 16, "68F7Sd87m8fS91S9Ek9Pk9IC9LS9Au8Y87VS6T-4wb3Mb2141T16HM7Wd8AS8nC8-U96k9Hk9Jm9Vm9SS8jM7WQ6Ru4yb3Kb25l1P16NF7bT8Im8xk92k97k9DS9Qm9cm9gm8vb7ib6VQ4zM3NF2J41Ul6aF7od8gS92m97m9Cm9Um9hk9rk9vS9TQ87b6ub59Q3cd2vk28T71T8CT93m99m9MS9aS9sCAGkAJkAFC9zF8cb7M85ry4Ty3UM2w87ZT8ip9Em9Sm9qSA1SAJSAZkAPSACS9-J8yQ8AU7L-5qT4sb47b85W93_9Tm9zmALmAUmAekAMkA9SA0S9lk9Lx8XU82m7L-67Q5Vb8XW9Rm9rSAImAhmAnmAUSA9m9yu9pu9bu9Du8oS8Km7pm75S6KS8x_9cSA4SAcpAqmAhSAMm9ym9Yi9ZS9Tu9ES8lS8BS7ap6pp5ZT90S8ti7ci7Yi8Ii8ii9Ci7665Ji6Zi8Ni8Oi6oi4oi4Yi4gi4Gi5zi3Qi1fB1SB1wB4Ji4Fi2LB0001ZB2ki3Vi2Vi0001XB1SB0002ii!F00027J!_000!J000", "0P162El1U112El0V112El" },
		{ 36, 17, "!_000!_000!_000!_000!W000", "00162El06162El0C162EK4G123OT0I162En1K112Th2L112Gl1M112y62M512Vi7M512OTCM112mTDM112GB1N113ai2N113vT0O152Jn2O3225i1Q223Vi0T222bd0V2133T" },
		{ 36, 18, "!_000!_000!_000!_000!W000", "00112rK20622J680612PdE0522KB01162Jn81612HiJ1112Ei22112H642212RT72612RTE2212aTI2112WT13112lBI6314KT07162JfJ7214KT18223cT2C612K68C612LBEC112PT0D162E92D112Hl4D112PT1G112d61I112al0J262Gn0P162El0V112El" },
		{ 36, 19, "!_000!K00027D!F00024-!F0001ey!F0001Py!F0001Ly!_000!_000!6000", "00162El06132El" },
		{ 36, 34, "!_000!_000!w0001fh0000001Kj1LK0000001Sr1RV!70002ZW25h2A42Ao28N27428u26f1db1QV!600039J2zZ2yt2-t2_t2-t2-Z31Z2dr1vy1O8!50003kt3bt3ct3et3gR3hR3gZ3Xt39p2Xp1pK!50004MS4FZ4Ft4HZ4KZ4Ot4Iu3wZ3Wp30p2OW1hc!40004rZ4nZ4jS4im4im4tm4nS4Op3lp3F42np25h1T1!3000", "" },
		{ 36, 35, "4rZ4nZ4jS4im4im4tm4nS4Op3lp3F42np25h1T1!30005Ck59Z55S52S53m56S4-S4fm3zW3I_2jp24p1Th!30005TU5Pk5MS5KS5I_5Hp53m4hp40W3MW2iW22h1Qh!30005XS5TS5RS5PS5KW5AW4wW4Up3y_3Gp2hp21W1Qf!30005Vp5Wm5Tm5Pm5Fp53p4pp4Kp3rp3Hp2gp21p1ON!30005Mp5O_5Qp5Nm5Cp4_p4jp4Ep3jp3FW2f620l1Qf!30005Dp5FW5JW5Lp59p4vW4ep48p3eW3CN2fK2211R1!300054p56p5Ap5Ep52W4pW4XW43p3bN39K2dh1_c1Rc!20001Mo4wp4zp52p56p4xl4iN4Ul40l3ZN30K2WK1xc1R1!20001Oy4pp4sp4xp4-p4n64bl4Pl3zl3Vl31l2WK1wc1M1!20001Rl4kN4np4rp4s64il4Zl4Ll3xl3TK32K2Yh1wc1K1!20001Xf4h64j64op4tp4lB4cB4KB3v63VK32l2Zl1xc!30001gf4fp4jp4op4tp4pi4gB4LB3-63ZK37l2gl21l1Nc0000001b11_K4al4el4kl4pi4pi4iB4Ni4363ch3Ah2kl26l1Uh1NK1k126h2fK4Sl4W64d64ii4mB4iB4Ti4B63nl3Lh2yK2dK29h29f2PK2eK3CK4Jl4Pl4V64aB4fi4di4Ri4Ei3yl3YK3EK2yl2jl2l62ul3Al3Xl4BK4Gl4Mi4Ti4Yi4Wi4K64C649l3zK3fh3Sh3Cl3Il3PK3cl3y6", "" },
		{ 36, 36, "4BK4Gl4Mi4Ti4Yi4Wi4K64C649l3zK3fh3Sh3Cl3Il3PK3cl3y643l48l4F64Li4Si4P64K64J64Jl4BK43K3sh3hK3jl3qK3_64Ll3yl40l47l4Fl4Ll4Pl4Ol4Ol4Sl4Pl4LK4Eh45K48l4Dl4QK4ll3uK3zK43K4AK4HK4NK4Rl4Wl4bl4dl4ZK4aK4Vl4Zl4cl4ql4yl3xl40l46l4Cl4Il4OK4Vh4cK4il4nl4ol4pl4s64x64-l55l5Al41644l4Cl4Fl4Ll4QK4WK4el4kl4p64ul4-l54l58l5DK5Il5Jl4664Al4El4Il4Ml4Rl4Y64f64k64p64wK53h5AK5GK5Ml5Ml5M64D64Fl4Jl4Ll4Ol4U64Z64fl4k64ql4yK54l5Al5GK5Ml5M65NB__04Kl4Ml4Pl4Rl4V64bl4fl4k64rl4-l54l5Al5Gl5L65Ni5Oi__0__04Ql4Sl4UK4YK4cK4gK4kK4rK4yK51K57l5C65H65Ki5Mi!2__04Ul4WK4aK4dK4gK4kK4oK4uK4zl52l5765B65F65Ii!4__04bK4eK4hl4kl4o64si4x64_655i59i5Ci5F6!6__04hl4kK4nl4ri4vi4-653658i5C65Il!A__04u64y6526586!q__0", "" },
		{ 36, 41, "!___07Hl7Vl7iK7zl!9__06Ul6aK6kK6vl74l7Hl7Rl!7__06Di6D66Ei6Ji6Pl6Zl6il6sl72l!6__067B62i5_660i62i69i6F66Nl6Y66di!5__062B5yi5si5oi5ni5ri5vi5_666i6Bi6Ii!3__05zl5_i5vi5ri5mB5gB5di5fi5fB5gB5li5ri5yi!2__05w65tN5t65p65k65ei5Zi5Vi5Si5RB5RB5SB5Vi5ci__0__05z65uW5tl5n65j65el5Yl5R65Li5Ii5Fi5DB5EB5BB5Gi__061W5yp5u65n65hl5cl5Xl5R65J65Ci58i52i4zi4vB4sB4ui66S60S5xp5qp5jp5c65XK5Rl5H65A65364wl4ol4e64ai4WB4S665S60S5uW5np5gi5Yp5Tl5J65A64_64ql4el4Tl4J64B648i3_666S61S5up5lp5cp5Tp5K65B64_l4ol4bl4Pl4Cl3_l3r63jl3dl67p62S5up5ip5ap5Op5Dp52l4pl4dl4Ol48K3tK3cl3Ul3Ml3Hl68W61p5tp5hp5Vp5Jp55l4tN4dl4O649l3tl3bl3Ol3EK2_l2vK", "" },
		{ 36, 42, "68W61p5tp5hp5Vp5Jp55l4tN4dl4O649l3tl3bl3Ol3EK2_l2vK65_5_p5sS5gp5Up5Dp4zN4g64O64963vl3fl3Nl39l2wK2cK2Tf63p5yp5pS5ep5Mp54p4m64S64863w63g63Ql38l2uK2WK2DK1zc62m5uS5kp5Xp5Gp50p4gp4L63_p3l63Tl39l2xl2Zl2Bl1l41Oj5xS5op5fp5Pp5Ap4vp4YW49l3sl3XN3CK2yl2el2CK1hp1PE0005sS5ip5Xp5Ip54p4nW4NN40p3f63L62x62hl26h1gN1QX0000005nS5bp5Mp58p4rW4YW4BW3qp3V63662h62Cl1fl1PX!20005hk5US5FS51p4kp4PW41W3gW3GW2tW2TW1zl1Rt!30005d-5OS5BS4xS4e_4JW3yN3dN3GW2tW2Ul1uh!40005Zk5Jk55S4qS4Yp4Dp3vp3ap3Cp2rp2TK1qc!40005SS5Em4-m4mm4Up4AW3sS3YS3Ap2rp2VK1rc!40005NS5BS4yS4iS4Rm47_3pS3VS3Ap2qp2UN1t1!40005Hk57U4wS4hS4Pk46p3op3US3Bp2sp2SW1qh!40005Ek53-4tk4fS4NS45m3np3Tp3Ap2up2OK1mh!40005BS52S4tS4fm4Om46m3o_3V_3Bp2vS2SW1uf1Qr!30005DS54S4vS4hm4R_4Bm3rp3W_3Dp2wS2Xp1-W1Wt!30005IS58S4yS4om4WS4HS3zS3dS3MS31S2jm2Em1k41VX!2000", "" },
		{ 36, 43, "5IS58S4yS4om4WS4HS3zS3dS3MS31S2jm2Em1k41VX!20005VC5JS57C4zS4jS4TS48S3pS3WS3JS2_S2hS2Fp1oK1Z80000005fU5VC5JC57C4t74eC4LS3-S3iS3Vm3FS2zS2gS2IN1rj1Z40005nC5cC5QI5DI51U4nU4YS4C_3w_3i_3Xp3Hp2_p2kp2Ju1u41af5uI5j75XC5KC58k4xU4im4Vm4Hu42S3oS3bS3PS3742lu2Kt1t45uU5lU5aU5OU5HC54S4xm4k_4bS4PJ4CJ3xu3lt3Tt38t2mB2IB5rU5jU5dU5S75K75DC55C4-74sk4jS4au4I444t3pt3Wt38t2mt5o75kD5dD5WU5QD5N75Ik5AU56D5174uS4ku4RZ46Z3qZ3UZ36Z5pD5o75mU5fD5ZU5W75TC5NU5KD5HD5Bk53u4qZ4SZ4AZ3nZ3SZ5qU5pU5p75pU5kU5h75d75a75ZS5WS5US5MZ5Bt4tR4Xt47Z3nt__05xU5xU5-75xC5vC5tC5p75qm5sS5qu5gZ5Xt5Ht4zt4Ut47Z__0__06DU6G76CC69C65C63C63S65S64u5yZ5pZ5ZZ5IZ4tZ4P4!2__06TU6P76L76I76H76HC6IS6Iu67u5zZ5kZ5RZ54Z4iZ!3__06bI6WI6WC6YC6aC6VS6TJ6IJ67u5tt5at5Bt4nt!4__06kI6jI6lI6kC6gS6cu6RZ6GZ5xt5ZR5At4kt!5__06wI6vI6qC6k76fS6WS6KZ5xZ5Yt59t4ht!4__072D7176-76u76pD6hS6YS6Kk5yt5Yt56R4ct", "" },
		{ 36, 44, "!4__072D7176-76u76pD6hS6YS6Kk5yt5Yt56R4ct!4__073U7176zI6tS6n76fC6VC6BC5rk5SY4xY4NJ6_774D767__079D75D7176xI6nI6gI6XC6O764C5jC5IU4h746U6_773D75a78U78a74D6_C6qI6gI6WI6OC6F75xC5ZD54a4V73ua6_773D75D77775U7076tU6gD6XU6NU6E76675mU5KD4rD4KU3lU6xk6_770C70C6yC6qI6fD6XU6RD6Fa62D5xC5d75974fC47C3ZD6qk6vU6vD6uU6lC6dC6WU6SU6Ja63a5sU5hI5SC4xC4SC3z73QU6f76kU6mD6kU6bU6SI6Om6JC64U5rU5fU5VC58U4eC4BU3mU3J76T76ZU6cD6aU6RI6II6Bu63k5rD5fD5UU5974nU4MU3_D3b73EC64D6HD6PD6NU6FU64a5xY5lJ5YD5ID51D4f74R747I3mC3QC34C5YC5nD5-a67D60a5qa5eJ5QD59a4qD4YU4L74873nU3ND3372jU4wD5CD5UU5bU5TU5IU5AU4tU4ea4Na49U3z73m73O73172hI2Nm4EU4WU4vU51U4uU4rU4iU4Q747a3ua3kU3Y73K72z72e72Jm1jf3c73uU4C74TU4R74LU4D73y73eD3TD3LU3972-72g72Lm1of0003EC3O73k73z73xU3vD3nU3W73ED34a2zU2w72m72RW1-h1Qf0002p73373MD3cU3cU3ZU3RU3AU2u72lW2Vm2aI2SK21f1bf0000002VC2nI30D3HD3I73GI37D2qU2bC2Gh1ym1-h1qf1Sh!2000", "" },
		{ 36, 45, "2VC2nI30D3HD3I73GI37D2qU2bC2Gh1ym1-h1qf1Sh!20002AD2TC2jD2xD2-C2zI2oD2U72EW1lf1NN!70002QK2fD2iC2h72U72Am1if!80001ec23c2Mh2UU2MY2Cm1jc!90001ON1if21f28h2111r11Mf!A0001Rj1mf1n11cc1Qc!C0001S41PK!_000!_000!r000", "" },
		{ 37, 0, "!_000!_000!e0001jb!D0001QV1bb2mb!B0001Tb1Yb1ib2db45b!A0001mb2ib2ib3Tb4lb60b!A0002ob3yQ4rM5hb6hb7wb!90001Lb2yb4DM5mb7rb9KbBCb!90001ab3Yb5ob80bAEbD9bFZb!70001KV1OE37b59b7Cb9ObEWbI6bK_b", "" },
		{ 37, 1, "!70001KV1OE37b59b7Cb9ObEWbI6bK_b1UE1PE!40001MV1ZE2Bb4bb6hb8jbE1bJRbNabRNb1sF1hF1TF1LF!20001UV1jE3Bb5bb7nbBPbHMbM_bS0bW8b2nM2WF21F1nF1YM0001Qb1bb1ub3zb6pbA7bEgbJybPNbTubXJb40b3WQ2_Q2mb2zb3Ab3Fb3Kb40b6Fb8obChbGsbM3bR4bTobWrb5Eb4lb4nb4Zb4nb4sb56b5Qb6Fb8dbBXbEvbJ3bNubSTbU3bVzb6Pb5yb60b63b6Mb6lb7Fb7ib8gbAnbD_bHnbKzbPWbTLbUrbWLb7ib71b7Bb7cb7xb8eb98bAMbC1bEqbHzbKtbOAbRjbU4bVWbWpb9Hb8Mb8db94b9rbAibCCbDhbFzbJAbL_bOPbQcbTabUsbWBbXXQAKb9Pb9obAXbC2bEsbGRbIkbLMbOCbQ6bS0bTebV7bVtbXBQXnFC8bAobBEbCwbGFbJ8bLJbOAbQPbSCbU3bV7bW8bWRbW_QXcFXZFDYbCWbCubEubIWbMUbPEbRlbTkbUkbVQbWIbWJQWBFWLQWkQWebEvbDzbEZbGUbKkbOhbRHbUEQV5MVkQWRQWTQWSMWGFW4FV-MVdQGEbFhbGJbI0bMHbOwbR6bTybV5QVwFWbFWcMW0QVgFVUMUzbUPbIJbHsbINbJrbMmbP6bRDbTXbUkbVrQWlMWCbVFQUzMUNbTobT5bKBbJzbKSbLQbO0bPobRnbTMbUJbVSbWSbVabUcQTvQTHQSgbRtbM2bL-bMXbNMbP7bQfbSSbTQbUGbV6bV_bV3bT_QTMMSRQRPbQfb", "" },
		{ 37, 2, "M2bL-bMXbNMbP7bQfbSSbTQbUGbV6bV_bV3bT_QTMMSRQRPbQfbNnbO0bOcbP9bQ9bRfbSXbTabUObV4QVNQUObTQQSIbRKb__0__0PzbP-bQUbQTbRTQSAQT0bTuMT_FUFFURQTMM!___0!___0!___0!o__0", "" },
		{ 37, 15, "!V__028b1WE!C__02yD2_Y1qy1QV!A__01qc29c2Am2DY0001KV!7__04R73GT1jd1R11bc1Wf1Xk000000!5__06ey5Zm4Kd2oy1Md!5000!3__06u873C6dM5TF43y2Py1Kl!5000!2__06FS6BN6BW5bT4xa3rb2FQ1Sf!40001ib__0__05CQ51F51B54p4fY4ia3eb2Db1PN!30001Xb31b__04ZZ4943tF3uQ3xM3vd3zT3Jb27b1U80000001LV1YF2-b4NQ4ed3ZZ3682bF2kF2ob2gy2dy26b1QE1aX1TX1SX1by2r84EQ5Ma3kT2Xd1pQ0001RT1dM1Xy!20001VF1gX1i82nT4BT5Ja5sD36d29h1Oc!50001db2Wy2UT30T4Jd5ND5hD68a2sZ1zh1P1!40001gb36b3xT4JT4kd5dU5bU5oD5_D2IQ1qf!40001Zy2tb4N84ga5Ia5sD5pU5NY5OU53d1rh1M1!30001Ry2mT49M4qD55D5cD5tU5qY4ud4E-3id1T1!20001Pf1lB2gy42T51Y5FJ5QU5hU5dD4m83sk3Qm2yS", "" },
		{ 37, 16, "1T1!20001Pf1lB2gy42T51Y5FJ5QU5hU5dD4m83sk3Qm2yS1P10001Pf1of2DB2my3vr4eD5CJ5OS53m4tU4MQ3K833I2hS29C1Ul1UN20N2iT3Iy3tS4J_4uS58S4hm4BS3jM2rb2CB2Ih1-f1Wj28T2Np35T3zy4Z-4n_58S4-D4ba45a3Ky2UB1rh1Zo1dN1W41UV2w83Py4WT5Hd5OI5C74yD4hx3zQ37M2Vh1u11PZ1QV1VV1WV1XV47b4Dy5Id5QI57C4y74ix3ub31b2Px1z11Uj1RE1UV1WX1VV1WV5Vb58F5Om52S4p-4Tr3tb30b29M1wU1Yj1VE1UE1XV1WX1VV1UV6KS5L-4tk44T3ZT3S-2rF23B1q11cj1ZE1YE1XV1WX1VV1UV1TV5ZT4id3pd2wT2Xp2Op1yi1jl1gf1aX1ZV1X81WF1VV1UE1TE1SE4Gi3Ai2Qi1xT1gy1Vd1QT1Qy0001S81Ly0001VX1UV1SV1SV1RV!B0001TX1SV1SE1RV1QV!C0001RV1RV1QV1OV!B0001RE1RV1QV1OV1MV!C0001QV1OV1NV1LV!B0001PV1OV1NV1LV!C0001NX1MV1LV!E0001LE!2000", "" },
		{ 37, 35, "!_000!M0001Pf1ef1S41OV!B0001Uf20c2Ah1xh1ey1LV!90001Mo1k12EK2hl2UK2861fX!90001Oy1sl2Xl31l32l2gl23i1bX!80001Rl1-62fl3IK3KK34K2Ol1pB1NE!70001Xf2262lK3SK3dl3VK2Wh1ll1NX!70001gf26h32f3ol4563tl31h2Af1SN!70001_K2Zf3VK4Bl4V64Bl3cK2if1zc1Pj!60002fK38K3sK4aK4rl4al3yK3Hh2b11x11M4!50003CK3aK4IK4ol56l4xl4Tl3pK3GK2dh1zf!50003Xl40K4WK4yl5E65Hl4rl4Kl3oK3FK2hh21h1LK!30003y64NK4sK59l5Jl5Ql56l4bl47l3bK34K2jK22K1zK21l23l22f", "" },
		{ 37, 36, "3y64NK4sK59l5Jl5Ql56l4bl47l3bK34K2jK22K1zK21l23l22f4Ll4pK51l5Fl5Pl5Ul5Dl4rl4O63ul3UK3DK2pK2kl2ml2rl2xl4ll4yK5C65Ll5V65Tl5F650l4jl4Fl3v63gl3QK3RK3TK3UK3YK4yl58l5Ki5S65WB5R65El5264p64b64LK46K42K43K44K44K47K5Al5Ii5Ni5RB5TB5NB5AB56i4_i4pi4hl4TK4SK4XK4bK4fl4nK5Jl5JB5LB5OB5NB5JB5Bi58i58i52i4wl4pK4oK4tK4th4-l58l5M65LB5Li5Li5Ki5HB5Di5Bi59i5Bi58658K59K58h59h5El5NK5NB5LB5Ki5K65I65Gi5DB5Bi5Ai5DB5Gl5Ll5Nl5Ol5Pl5Qh5TK5Oi5M65Ki5J65G65Di5B659659i5Fi5L65R65Sl5Rl5Ql5RK5TK5Mi5Nl5Ml5Kl5H65Dl5BK5AK5A65Hi5Qi5X65Wl5Ul5Tl5RK5RK5Ii5Ki5N65Ll5Jl5Hl5El5CK5C65N65Wi5d65cl5Yl5Wl5UK5SK5F65JK5OK5Ql5Ol5Ml5Kl5I65Ll5X65ei5kB5gB5di5Z65Wl5TK5Il5Ol5Tl5Wl5Xl5Vl5Tl5Tl5X65e65m65qB5oB5fi5c65Yl5Ul!4__05dl5dK5dK5iK5pK5w65wB5vB5nB5fi5bl5Yl!6__05sK5vK5_664661i5_B5sB5li5f65bl!A__06Ci65B5yB5qi5k6!H__0", "" },
		{ 37, 41, "!V__07Ql7RK!B__07ph7lh7gl7fK7fh7zl8B68Ql8bl8hl8iK8ch8ZK8QK8Fl8AK85h80K7zK7vK7tK7tK7Rl7i67w68868L68QK8PK8Ql8Ml8Gl89l81K7vK7uK7vK7wl7yl72l7Fi7Si7g67sK83K85K83K80K7sK7oK7hK7b67Zl7cK7fl7fl6di6ni73B7Gi7Ql7dh7eK7dK7aK7WK7Rl7M67I67F67FK7JK7KK6Ii6Oi6bB6qi6_l7BK7Cl78l79l78l7567366_66z66xl6wK6uK5yi62i6Ci6P66TK6dK6gl6gl6fl6hl6fl6b66Z66YK6WK6UK6KK5ci5ji5si5-661K62K66l66l67l6AK6Al67l66l66l64l5wl5pK5Gi5Ii5M65T65Xh5ZK5aK5bK5dK5fK5eK5dK5Yl5Vl5T65M65E64ui4vi4yi4-651K52K53K52l54K56K58K53l4yl4yK4wl4ol4il4S64Sl4Vl4Wl4Yl4XK4XK4Vl4XK4ZK4Xh4TK4UK4SK4Ql4Kl4EK3_63-K40l42l42l43K40h3zK3zK3_K3-K3_K3_K3-K3zK3uK3lK3dl3bl3bl3al3al3XK3YK3ZK3ZK3bl3cl3bl3cl3bl3a63S63Ll3Hl3Gl3FK3EK3Cl3Bl3AK3BK3CK3El3El3D63El3El3C635i33i2vK2qK2ol2oK2ql2rl2rl2pK2rK2sl2r62r62rl2rl2q62pi2ii", "" },
		{ 37, 42, "2vK2qK2ol2oK2ql2rl2rl2pK2rK2sl2r62r62rl2rl2q62pi2ii2Tf2Gc2FK2Fh2Gf2Hl2Jl2Jh2JK2Kh2Jh2Il2J62K62J62IB2Ai1zc1gc1ic1hh1j11jK1ll1kh1iN1kl1jK1kK1k61mK1rK1rK1lh1Oj!20001LX1NX1PV1OV1OV1PV1SV1SX1S81TK1Xf1Vf1Nf!_000!_000!_000!S000", "" },
		{ 37, 43, "!o0001af!F0001t41Zf!E0002IB1sl1Sf!D0002mt2Ku1rW1X81LE!B00036Z2mZ2KW1rN1V8!B0003SZ3442h_2Ch1kh1Ot!A0003nt3Qp32_2fW2BW1jW1Ld!900047Z3pp3Tp35p2sp2Op1uf1T8!80004P444p3n_3Tp3DS2zS2XN1oj1Y81KV!60004iZ4G43wp3dm3J-31S2pS2GS1lh1Po!60004nt4Nt40t3hu3O-34-2pS2cm26h1af!60004kt4It3zt3au3Hk2-S2h_2JW1dl1L8!60004ht4Dt3nt3SS36S2mS2Mh1n11RV!70004ct43Z3dS3Fk2vk2fk2JW1l11PE!7000", "" },
		{ 37, 44, "4ct43Z3dS3Fk2vk2fk2JW1l11PE!70004NJ3pu3Pm30S2ok2b72C_1kp1QE!700046U3am3Dm2sm2cm2Nm21f1hr1OX!70003ua3OC2xm2am2KS22_1k41ZV!80003lU3AU2iC2IK23h1mu1ZE1PV!80003ZD33D2YC24h1mN1SV!A0003QU2xk2Nk1tS1W8!B0003J72vk2Hu1kN1LX!B0003EC2rk2HK1kh1NX!B00034C2jS2641bj!C0002jU2KJ1oh1OK!C0002Nm1rf1Rh!D0001jf!_000!J000", "" },
		{ 38, 0, "!_000!_000!O0001jb1vb1lb1Vb1Yb1Rb!70001gb21b2Nb2mb3Kb3Db33b2_b2kb1ub1UE1LV!30001qb2ub3Qb3kb45b4ub4qb4kb4Nb44b3Eb2Xb1db!200023b38b4Ab4cb58b60b6lb6Zb6Ob5ub5Tb4hb3pb32b1vb00022b3Kb4Tb5Rb5tb77b7wb8Zb8Yb8Eb7Zb71b6IQ5HQ4Jb2nb1hb2rb4RM5QM6NQ7gb9FbBCbB-bBFbAsb9hb8xb79Q6AF4gQ2Yb1hb31b4fQ64b7sb9abClbFZbFgbEpbDhbB-bAWb8kb6xb5Hb30b2Ab3zb5Sb7Lb99bBjbE_bK_bL3bIHbHAbEBbCLb9Zb7xb6db4mb3wb5ab6Nb8Ab9tbCLbGeb", "" },
		{ 38, 1, "K_bL3bIHbHAbEBbCLb9Zb7xb6db4mb3wb5ab6Nb8Ab9tbCLbGebRNbQubNHbKjbHrbEEbBLb8ib7cb6Xb5kb6hb7Sb8sbAZbDxbITbW8bVpbS8bOgbKKbGHbDDbAVb8qb7jb7Ab7_b8gbA8bC0bFzbKVbXJbW7bTEbPybMEbIXbFEbCWbAnb9Db90b9abACbC4bEHbILbM_bWrbWbbTobR7bOEbLCbIIbFYbDFbBbbB4bBibD8bFDbHPbLdbOsbVzbWNbUbbS8bQBbNPbLBbIpbG6bE3bDfbExbGSbIMbKZbOJbR2bWLbWObUWbSxbREbPYbNWbLXbJdbHTbGsbH_bJbbLSbNmbQKbSRbWpbWhbVIbTabSHbQobPlbOGbMNbL9bKebK_bMEbOAbPJbRRbTPbXXQWzbVSbUEbS-bRsQQybPwbOdb000N8MNKQOEbPEbQObSEbU5bXnFWyFVbbUTbTYbSLQRYFQkQPgb000O4FOIbOvQPxFQfQSUbUObXZFWdMVkQUebTfbSjMRyFR9F000000P1QP4QPbMQHFR3QSrbUYbWebVsQV7FU7bTCQSTFRlFR1F000000PibPdQPsFQcFRXQTAbUqbVdQU-MUJMTbQSwMSCFRTFR5F000000Q2QP-MQFFRDFS1MTKbUzbUPbThbS_bSeb__0RpMRUFR9FQuFQbFQSFQSFQyFRqFSeMTob__0T5bSPbS2b!5__0R5FQwFRBF!4__0RtbREb!E__0Qfb!F__0", "" },
		{ 38, 14, "!___0!J__0TmR!D__0TERTMRTSo!C__0SbTSadS-RT7o!B__0TCBRSdQ-BRnBSid!A__0SAyR4BP7TNxBOZBOHT!9__0QTyP-yOlTMNyKgdK6BJkd!8__0MQ8LuyLCMJnyHlTG_TGFyFh8!7__0G2THC8GlQGIQFBTEGTDWTCkMCbM!6__0BgbCQQDQMDKTCqMCAbBIQAbQAcbAgb!4__08RF8ay8qQ9abA9bAaFA7b9fb8yb8sb8oF8sb!3__06MD6yy6vT6t86q87Sy7sy7VF7HM7Bb6zb6vb6_M__0__02my48F4oy5DM57y5584rb4e854y4yy4-y4_84_Q4xM4m8__021W2Z_2ux36y3OM3KM3Q83182iM2VT2jy3Hd3bD3sU3yT2yy", "" },
		{ 38, 15, "__021W2Z_2ux36y3OM3KM3Q83182iM2VT2jy3Hd3bD3sU3yT2yy1WE1c81sk2Ba22T2BT2WD2VC27m1sN1fh1cT2MT3J-3e73zD3BT1QV1WV1dV1YX0000001Z81kp1Zf1Of0000001ap2UB3H-3p741Y1KV1NV1TV1RX0000001Sb23k1gh1S10001Vh2FW30y3_F4Mp4S7!50001yb2mr2H_1nh1qN2M43Bb4Ib58x5374oU!400026b36b3kb3J82iT2yy3eF4Pb5JF4v74k74ZU0000001VQ1qQ2pb3pb4gb52b4rb4BF4Ny4oy5VF5374R747D3ta1ib2Hb2fF3Fy4Ty5Uy5jx5yr5ox5Mx5Lk5cC5974RU3ix3II33S31b3eM3tT4OT5Zp6Am5rS5vJ5oY5GU5AI4wI4WC3k82wQ2SI2Gm4NQ4xY59-5ad6J-6-p6g_66_5PS4rS4Pm48m3nU33b2Bb1dk1er5Ma5iU5yr6by71u6bW5vW5Fm4bS3o-3T_3D_2pS26y1P81SV1cX5sD6La6zT6hB6AS5bS4-_4Pm3fd2op2RN26N1kS1SF1TX1aX1aX68a6Pa6CM5ST4ud4Y_48W3SB2ad2CW1qc1Wj1T81WV1aX1ZE1XE5_D5pF4vQ48-3r_3b_3AS2TB21_1hm1Zy1XV1XV1YX1XX1WE1VE53d4Vy3hx3K732U2qU2O_1-f1l11Z81YV1YV1XX1WX1WV1VE1UE3id3Br2ta2dU2MU27U1mN1hf1Zr1YV1XV1XV1VX1UX1UV1TE1SE2yS2S729S26f1ph1Yp1Wr1ZX1YV1XV1WV1VX1TV1TV1SV1RE1QV", "" },
		{ 38, 16, "2yS2S729S26f1ph1Yp1Wr1ZX1YV1XV1WV1VX1TV1TV1SV1RE1QV29C1gS1kf1mc1XN1WX1YV1YV1XV1WV1VX1TV1TE1SV1RV1QV1PV1Wj1Q81Vr1Xt1YV1YV1XE1XE1WE1VV1UV1TV1SV1QX1PV1OV1NV1UV1VE1XE1XE1XV1WV1VE1VV1UE1TE1SV1SV1RV1PV1OE1ME1LE1XV1YV1XV1WV1VV1UV1UE1TV1SE!21RV1PX1NX1MV1LV0001WV1XV1VV1VV1TV1SV1SV1RV1QV1QV1PV1OX1NX1MV1LV000000!21UV1TV1SV1QV1QV1PV1PV1OV1NV1MX1LX1KV!20001TV1SV1SV1QX1QV1PV1PV1OV1NV1MV1LV1KV!40001SE1RV1QV1PV1OV1OV1NV1MV1LV1LV!60001RV1PV1OV1NX1NV1MV1LV1KE!80001QV1OV1NV1MX1LV1KV!A0001OV1NE1ME1KV!C0001MV1LE!E0001LV!_000!2000", "" },
		{ 38, 35, "!_000!_000!_000!40001M8!E0001ch1nc1b81MX!80001NB0001Oh1wh2Tf2Pf20K1dt1LE!50001Yf1e928f2512Kh2tK3Bl33K2lK2711Ql!40001fh23K2pK35l30l3BK3Sl3kl3il3Ol2_l2Ed1U60001L422f2Al2T62o63Si3a63el3wl45K4Kl4Jl3-l3cl36B2Mi1z11sc", "" },
		{ 38, 36, "22f2Al2T62o63Si3a63el3wl45K4Kl4Jl3-l3cl36B2Mi1z11sc2xl2_l3El3Tl3ti44l4Nl4il4ul56l4uK4VK46l3il3D62kh2Sc3YK3el3rK44K4Sl4ml54l5Ml5ai5ji5j65Fh4qK4QK3yh3PK2vf47K4Il4WK4hK52K5Nl5fl5vl65i68i66i6165gK5Jl4lK3gh2_K4nK4vK56K5KK5eK5wl6Bl6Q66Yi6Y66Wl6Tl6Bl5Zl4rl3uh3Cl58l5Jl5Ul5gK5yl6Bl6O66ei6ai6a66a66al6Jl5cl4rl42K3Il5NK5Ul5cK5pl64l6Gl6Sl6d66ci!26a66GK5ZK4sK4BK3Pl5TK5Wl5fl5qK63K6El6Jl6Sl6T66Pl6Nl6M65-K5KK4tK4HK3Zl5TK5XK5fl5pl62l6Fl6Il6LK6IK6EK6BK6Al5ol5Pl4zl4Ml3il5RK5TK5aK5kl5yl69l6CK6EK6Ah67K65K60l5l65K64vl4Jl3ol5SK5RK5XK5f65rl61l65l66K64l61l5yl5tl5f65G64sl4Ll3rl5TK5SK5VK5bl5ml5vl5wl5zl5zl5wl5rl5ll5cl5Cl4pl4Tl3-K5Ul5SK5VK5bl5iK5n65ml5ol5oK5ol5k65f65Yl5964m64Tl48K5Yl5VK5Xl5al5fl5il5gl5dl5dl5e65cl5WK5SK5964nl4Vl4Dl5bl5ZK5al5b65cl5dl5Zl5Ul5Sl5T65Sl5NK5Nh5BK4qK4ZK4Il!4__05XK5Rl5Ll!25Il5Hh5IK0004sK4dl4Nl!5__05Ml5I6!45Fl0004wK4il4Tl", "" },
		{ 38, 37, "!5__05Ml5I6!45Fl0004wK4il4Tl!6__05G65El5EK!25Fl0004zK4mK4Yl!6__05Mi5I65I65HK5Hl5Il0000004tl4gK!7__05R65P65PK5MK5Ll0000004zl4ql!8__05Y65WK5TK5QK5Jl5El58l51l!9__05il5gK5cK5WK5Ql5Ll5El!A__060K5zl5qK5hK5ZK5Tl!B__06Jl6El63K5tK5ll!C__06al6Tl6HK64l!C__06wl6ql6eK6RK!D__079l6_l6nK!E__07Cl76K!F__078K000!F__0000!F__0000!F__0000!F__0", "" },
		{ 38, 41, "!G__07RK7QK7Ol7Sl7YK7Xh7Vl7bl7ll7vl7xK7vK7pl7al7Jl72h__07fh7eK7aK7cK7dh7Yh7Ul7Ul7el7nK7nK7kK7fK7Pl73l6oK6SK7tK7sK7mK7fh7bh7WK7Sl7Ol7Kl7MK7LK7HK7BK6vK6oK6UK67K7yl7pK7dl7TK7Ol7Il7CK77l72l6zK6wK6uK6lK6gK6WK69K5pK7fl7WK7Kl7Cl74l73l6_l6rl6ll6al6WK6Ul6Nl6H664i5ii5Vi7KK7Bl72l6vl6rl6rl6ll6Zl6Pl6Dl67l6465-65si5bi5Oi5Ei6uK6oK6hK6cl6d66el6Ul6G665i5vi5mi5hi5Zi5Si5Ji55i4xi6KK6FK6Bh6Cl6Hl6E663i5xB5ni5di5Ui5PB5Ii5Di5464x64p65pK5nK5mK5n65v65ui5ni5ei5Wi5Mi5EB56B50B4xi4v64q64j65E65C65Cl5Dl5I65Ci57i57i52i4yi4ti4kB4gB4fi4e64a64bl4il4dl4bl4bl4e64gi4gi4fi4ci4Zi4UB4OB4Li4P64O64RK4VK4EK46K43l43l46l4864B649646l43K41h3-l4364764Dl4Gl4Ll3lK3gK3b63b63bl3e63d63c63aK3bK3aK3YK3fK3ml3sh42K49l3Ll3F63A635l34K31K32K30K2_h2_K2-K2zh3BK3MK3VK3ml3vl33i2yB2Yi2S62Ul2UK2QK2PK2NK2Ml2Kl2Kh2Xl2wK35K3Ql3hl2ii2Ei1u61rh1vf1w11tf1o61ll1kl1i61h61xl2Ll2iK30K3Ll", "" },
		{ 38, 42, "2ii2Ei1u61rh1vf1w11tf1o61ll1kl1i61h61xl2Ll2iK30K3Ll2Ai1nK1Uf1My1Rf1Vc1QN1RE1OE1MV1OV1SV1aK25f2Wh2nK32K1lh1R1!90001K41nc2Lh2bK2sK1Nf!B0001SK1_h2QK2fK!C0001QX1hK25K2SK!D0001Py1j127f!E0001Ny1gh!F0001O8!_000!_000!O000", "" },
		{ 39, 0, "!_000!_000!80001PQ1eQ1mQ!C0002Nb2cb2pb2vb1sb1Mb!A0003kb3yb4bb4Sb3Qb2eb2Ab1ZQ!800058b5rb6Kb5vb4xb49b3Wb2-b1-M!700077b7mb8pb80b6rb5ub4_b4Ib32Q2FQ!50001NE9FbAmbCDbB7b9vb7nb6lb5pb4Qb35b25b!30001NV1XQClbEsbHRbGRbDybCJb8Nb7Ob5pb4Fb2ub1mQ!20001OQ2PbE_bIYbLzbMebJJbGWbCqb98b7Bb5Rb3pb2Eb1XM0001Mb2Ob3RbGebKNbN-bPVbMvbJxbFBbAzb81b6Fb4Ab2Yb1eb0001Xb2vb45Q", "" },
		{ 39, 1, "GebKNbN-bPVbMvbJxbFBbAzb81b6Fb4Ab2Yb1eb0001Xb2vb45QITbMBbQ5bRkbP6bMTbI0bCpb9hb6-b4-b2zb22b1Sb24b3Pb4WbKVbOPbSUbU8bRZbPFbKQbFQbBNb8Ob66b4Ab3Yb3Eb3ob4vb5bbM_bQRbTxbVebTybS1bNJbHzbDvb9nb7Db5ib58b59b5Ub5sb6kbOsbSGbVjbW_MVrbU1bPybKcbGLbCHb8yb76b6Qb6Nb6ib6_b7qbR2bTwbWZbXSQX8MVxQS6bN2bJJbF3bBLb8vb7Tb7eb83b8wb9-bSRbUsbXEbXubXbbXIbU3bPhbLtbIHbE4bBJb9Nb9AbA9bBbbE6bTPbVgbXtbYLbYJbYfbVtbSTbPNbL-bHwbDEbBUbBybDRbFobImbU5bWFbYLbZEQZuQa2QX9bUCbRUbOmbLUbGFbDkbF3bHGbK4bMtbUObWVbYfQZpFaOFarMYvbVtbTObQWbNRbJFbGpbIHbKYbNnbQ-bUYbWfbYtQa8FasFbOMZkbXXbU_bSUbPAbLUbJkbLZbNobRWbUubUqbWebYrbaNMb3FbcMaBbYFbW0bTfbQibNGbMTbNcbPvbTWbVnbUzbWjbYebZrQaoQbaMabbYhbWibUibRtbOqbOabPFbRobU5bW8b!2__0ZbFaUFbNMaXbZMQXYbVIbTDbQObQDMQnQSfbUibWbb!4__0bCMaTQZZMY1bWNbUObRibR9MR_bTabVIbWxb!6__0ZbQYdbXAbVrbTWbSibTgbUjbWUbXzb!9__0X1bVLbUnbVPbWLbXqbZ5b", "" },
		{ 39, 2, "!9__0X1bVLbUnbVPbWLbXqbZ5b!___0!___0!___0!___0!F__0", "" },
		{ 39, 14, "!E__0dZBcvy!C__0eYte_ReeBdly!5__0aqybpocTod6tdcBd_BeOBepRfIofXRerT__0__0WFBXSBYbBa4TbPBcARcrRdQtdsBeDdefRf8RfYofmofFTTmRUlTWOdXpBZCBaUBbcBcYRd6RdiReCBebRfCRfhRftRfoRfpoTSoUUyWJyY3dZNTaTdbdBcjtdPRe1ReXRfCRfmogBrgXdgLog3oT7oU7yVYyXOdZ7TaFob4dcCBdMBeFRewRfyTgpdhKBhbBg-dgZrSidTcyUvyW0BWaBXDdX_BYvdaAybUTcTddFde7TfATfJdewddydOHTP9yQFyRUBSKBT1yTsdUedVPTWQTXdBYwBZqTa2Ta1dZgdZFdJkdKEyLETMTBNjyOhTPYTQIdQ_dRudSddTKTTvdUDdUPdUQdU3dFh8F_FGlMHkQIvQJxTKpMLIyLhTMOTMRyN6TNUBNeBNfTNgyO0MCbMD0FDZMDvFEHMFIFG6bGf8GNTGkyGyyHIFH1yGtdGuyHKQHnbAgbAmbBKbBWFBU8BZFBlMC5FCCMCWbD9bDnbDXbCvbCdbCNbC7b8sb8yb93b9KF9MQ9TF9VQ9XF9YF9ob9ubAHb9_b9ib9Lb9Bb8-b6_M74b76b78M79M77b7Ab7BM7EF7CQ7Bb7AQ6-F6lM6qb6ob6vb4m84kb4ib4tb4uF4vb4wF4xQ4xb4yM4y84qQ4nQ4ib4fb4sb4sb2yy2WM2Xb2dQ2u83Fx3Jr37T37F39F3Ib3Vb3Ab2hM2bT2fF2qQ", "" },
		{ 39, 15, "2yy2WM2Xb2dQ2u83Fx3Jr37T37F39F3Ib3Vb3Ab2hM2bT2fF2qQ3BT2lS2MW1yW25_2f72gx2361-i1zy29F2Fb1wF1nh1h11fc1jc41Y3ZD3Hm2kW28_28S1dT!80001M84S74Ca3uD3QD2rD2D_1Uc!30001LV1LV0000001LE1QE4oU4VD49a3bx3082WN1lc0000001ME1QV1PV1PE1QV1PX1SE1UV4ZU4EU3Pb2hb2G42611SN1OE1SE1WV1VV1UV1UV!31VV3ta3IM2Tb1y41vf1gh1WX1XE1YV1XX1VX1UX1UV1TX1UX1UV1TV33S2Ny1d81c41d41b81aV1ZE1XV1WV1UE1TV1SE1SE1SV1SE1RE2Gm1ey1cV1cE1bV1ZV1ZV1YV1WV1UV1TV1RV1RE1QE1QV1QE1PE1er1dX1bV1aV1ZV1YX1YX1WV1VE1TE1RE1QE1PE!21OE1NV1cX1bX1ZV1YV1XE1WX1WX1UV1TE1SE1RE1PE1PE1OE1MV1LE1LV1aX1YV1XV1WE1VE1UV1TX1SV1SE1SE1RE1PE1OE1LE1LV1KV0001XE1WE1WV1VE1UV1TE1SE1RE1RE1QV1PE1OV1MX1KV!20001VE1VV1UV1TV1SV1RE1RE1QE1PV1OV1NE1NV1LX!30001UE1TV1SV1RV1RV1QV1PV1OE1NE1MV1LV1LV!40001SE1RE1QE1QV1OX1NV1NV1ME1MV1LV1KV!50001QV1PE1PV1OV1MV1MX1MV1LE!8000", "" },
		{ 39, 36, "1sc!F0002Sc1dc!E0002vf231!E0002_K2Ch1Nf!D0003Cl2Ql1cK!D0003Il2jl1zl!D0003Pl2pl2Fl1ey!C0003Zl2uK2Jh1nK1N8!B0003il2_l2KK1oh1RK!B0003ol3Il2fl1-h1Zc!A0001Oh3rl3Ol2ul2JK1vf1Xt!80001Mf2313-K3al36l2hl2IK1uh1Wh!70001sc2TK48K3ml3Pl2_l2gl2HK1uf1Zf!50001OZ1tK2dl4Dl3vl3cl3Il2zl2gl2Jl1wf1af!40001Tr1yK2lK4Il44l3ql3Wl3Gl2yl2hl2I11nc1Of!30001Qt1vf2hK4Nl4Bl3xl3kl3Xl3Gl31l2jK2GK1pK!30001Qj24h2nl4Tl4Il46l3vK3nl3b63Kl37l2rl2Ol!20001PN25f2sl38l", "" },
		{ 39, 37, "4Tl4Il46l3vK3nl3b63Kl37l2rl2Ol!20001PN25f2sl38l4Yl4Ol4El43l3zK3q63d63Pl3Al2-l0000001WK2C12th3Cl3Xl4gK4YK4Pl4HK4BK44l3w63j63T63Fi3362Nl2Pf34K3Hl3Zl3tK4ql4jK4bK4WK4Rh4Ll4Cl4263li3Wi3Ki3263DK3QK3fl3vK4QK51l4yK4rK4ml4iK4dK4Xl4P64Ai3yi3pi3ai3ci3m641K4YK4_K5El5Al54l50l4_l4wK4rK4k64bi4Pi4Hi46i4Ai4Hl4fK4_K5Kl5Tl5Ol5Il5HK5El5Dl59i53i4zi4qi4ji4ci4e64l64_l5Jl5c65ll5cl5WK5VK5UK5Sl5Rl5Ni5Fi58i53i4zi5065765Kl5aK5ml64l5vl5lK5kK5jl5gl5f65bl5V65Pl5I65D65I65Ql5Xl5kl5xl6RK6EK63l60l5_l5-K5ul5ol5fl5YK5QK5L65Ql5Xl5el5rK5_K6nK6aK6Rl6Nl6Jl6EK66K5yl5ql5iK5Zh5Sl5Xl5cl5jK5sK5-K76K6wK6oK6iK6bl6Sl6KK6BK5yl5qK5ih5aK5dl5jK5nl5wl60K78K74K6zK6zK6uK6kl6al6Pl6AK5xK5pK5iK5kK5nK5rl5xl62K__078K76K74l7366zl6nl6al6Ml68K5-K5qK5rl5u65yl62K67l__0__075l78l78674l6yl6nl6al6Ml6AK64K61l6466766AK6El!3__077l79l72l6vl6ll6Xl6Lh6GK6Dl6Fl6Il6Jl6Jl!6__07166vK6kK6ah6Sh6QK6Wl6cl6cK6X6", "" },
		{ 39, 38, "!6__07166vK6kK6ah6Sh6QK6Wl6cl6cK6X6!___0!___0!___0!___0!F__0", "" },
		{ 39, 41, "!X__06SK6Fl64K!D__067K5w65o65cK5Q6!B__05pK5e65V65Ll5Ai4_6!A__05Vi5Ni5Bi53i4vi4mi4hB!9__05Ei54i4xi4pi4gi4bi4Yi4bi!8__04xi4qi4ii4bi4Wi4Ui4Vi4Yi4ei!7__04p64ii4bi4Wi4Ui4Ui4Vi4ai4fi4ki!6__04j64di4Xi4Vi4Ui4Ui4Wi4bi4fi4k6__053l5Dl5J65Ol5Tl5Zl4bl4Vl4Vl4UB4Ui4Vi4YB4ci4g64ml4xl56l5El5Kl5Pl5U65e64VK4Vl4V64Vi4W64Yi4ai4e64jl4pl4zl56l5Dl5Jl5P65a65j64Ll4Ul4Ul4Vl4Xl4al4d64g64ml4s64z655l5Dl5KK5Ol5Yl5gl49l4Ll4Tl4Vl4YK4cl4g64j64o64u64_659l5IK5OK5Pl5Rl5Yl3vl46l4Nl4VK4ZK4dl4il4ll4ql4xl53l5Dl5Il5Pl5Q65Pl5N63hl3tl48l4Nl4WK4al4hl4ml4rl4yl55l5Dl5Gl5Hl5Fl5Al5863Ll3cl3vl4Bl4Rl4Yl4fl4ml4qK4ul50l52l4zl4zK4vK4rK4s6", "" },
		{ 39, 42, "3Ll3cl3vl4Bl4Rl4Yl4fl4ml4qK4ul50l52l4zl4zK4vK4rK4s632K3LK3dl3xh4DK4Sl4dl4l64lK4ol4tl4mK4hl4cK4YK4W64Yl2sK33l3Nl3eK3yK4Fl4Tl4il4h64hK4cK4TK4NK4GK4Dl4C64Dl2fK2sl3763Pl3jK40K4Kl4Xl4Zl4Vl4MK4DK43K3y63ul3vK3vK2SK2gl2u63963UK3nK43l4Jl4Hl4Dl45l3uK3o63f63Z63al3bK27f2Ul2e62x63El3Xl3ql41l3-l3yl3ol3cl3Ul3Kl3Dl3El3Gl1gh2Cl2Vl2jl2-K3G63bl3jl3jl3gl3W63Il39l3362yl2wl2yl1O81gf2GK2dl2rl3263L63Ul3Tl3Pl3B63262x62q62P62Ql2cK0001Py1hK2H62ll2y636l3Hl3El32l2t62q62g62Al1n61mf1zc0000001Qd1up2Mp2rp2-631l2sl2jl2Yl2SK24h1ZK1Ld0001Mf0000001Nj1sh2Oi2lp2op2pl2Yl2Bl20K1sc1Wh!60001rc2PN2ep2gp2Xl25l1gN1Tj1L4!70001kc2Hf2UB2Ui2DN1nf1Pl!90001hc29f2L42GN1xc1Wc!A0001Th1lf1r11o11dc!E0001L1!Q000", "" },
		{ 40, 0, "!_000!C0001jQ!C0001pb2Pb2YM2cM1qQ1RF!90001iQ2Vb3Eb3KQ3QQ2kQ1sM1PF!70001VF1yQ32b43b47b47b2-Q1sM!80001kM2Xb3zb4mQ4iQ4eQ3Xb1_b!70001SM2Hb3Xb4tb5ab5HM5BM4Xb2_b1jb!600028b3Bb4Ub5Sb6OQ67Q5qM51b46b2mb1nb!400020b3Kb4Sb5Pb6Vb7PM74F6kQ5vb4-b44b38b2Tb29b1rb1NE1gb39b4Wb5Pb6Ub7jb8RM8Cb8ab7ab6Zb5cb4bb3qb3eb3Mb1XQ2rb4NQ5Gb6Kb7nb93b9iQAAbATb9Hb8Ab7Bb6Eb5Kb5Ab5Zb2Pb3tb4-Q5lb7fb94bAmbC7bCmbDnbC6bAnb97b7mb73b7gb84b3Rb4fF5Tb76b8wbAlbDBbFtbGkbHobGsbEGbCTbB1b9obA8bB0b45Q4_M6Hb83bA7bCTbHIbLSbMXbMnbMDbJdbH9bF8bDqbEGbF4b", "" },
		{ 40, 1, "45Q4_M6Hb83bA7bCTbHIbLSbMXbMnbMDbJdbH9bF8bDqbEGbF4b4Wb5hb6-b96bBBbFUbL6bQCbRGbRcbR5bP8bMnbKIbIXbJ6bJpb5bb6ub83bA1bCzbHLbMnbSRbU6bV6bVZbTebSHbPcbO0bOSbOpb6kb7xb98bBKbEjbJCbOibU7bWNbXkbYJbX9bW6bVDbTUbTbbTjb7qb8_bAMbDvbHQbLobRJbU-bXBbZWbacQaEQZibZ9bYkbYqbYpb9-bBjbDhbGnbKAbOobSGbUGbWJbYTbZvba6FZ-FZfbZSbZZbZVbE6bFpbHsbKSbNFbQ2bSAbU3bVabXmbYqbZPQZSFZLFZIFZBFZHFImbLCbNibPobQUbScbU8bUdbVWbXCbXzbYTbYWbYVMYQFYWFYiFMtbQHbSFbSvbTmbUKbUtbVRbVzbWrbXKbXcQXeQXnMXuFX-FYAFQ-bTxbVibW9bV-bVcbW4bWXbX4bWzbWvMX5FXCMXJMXSMXVFXhQUubXbbYnQYPbY0bXebXKbXqbXHbWqQWlb!2__0W_MX5FXHbVnbYWba1FZtFZuMZMQYnFY1MXJbWoF!6__0W8bYXbaWQaWFaFFZnQZ1QYIMXSM!7__0WbbYHba7bagMaOFZvQZBQYNF!8__0WxbYFbZcbakMaPFa0M!A__0XzbZ7baHbamMaSF!B__0Z5baKb!E__0", "" },
		{ 40, 13, "!___0!___0!u__0evofDd!D__0f3RfMRffd!C__0fFRfXRfpRg7t!4__0d1odEodpBeCteUoe_of8ofCRfsRg6ZgdBhDB__0__0b-RcHRchtczod9odLBdkBeCoevofGRfftg7dgkdhMdhed__0cEobZoblRbOdazBatBZ9BZABZzTc6ddFBebBendfMTfDyfMBcvyc8ybOyaTdZQdYRBWIBUXBUWTV5TXGTZDdb4dcLdd3ycwyd6B", "" },
		{ 40, 14, "cvyc8ybOyaTdZQdYRBWIBUXBUWTV5TXGTZDdb4dcLdd3ycwyd6Bdlyd0ya_TZ6BXUBUKTSLyQXTQZyPGyQpdSkdWATXZTYHTZ1TZOyerTcjTZKTXKBStBQbyNgQMDFK9QIxFKRFMWyPJdShTTcdUZdUuyfFTbnTX_TTKdP4yLnbI-MH1yFlyE_FGPbIHQK_dNhBOrBQJdPLyfpobzyWkyRL8LNbI3bEsbCmFBqyAuFC9bEKbGkyJQBKCBKkdKNyg3obITWDTQ7iJZ8EubBjM9jb8fb84b9jbBZbDhMGiMH3QHwbHgbgZrb9TVnTPBFIGbCRQ9Ey6nQ5Yb5ub8AbAJQCQyF3MFXyFbQFGbdydZJTTgyN3bGHbAPQ6zF3sM2yb3vb6gb9AMBOTDeTEIJEIYDIbZFdUdTP-dJhbDGb9Fb5vb2xF26F2wb5fM8BFA9MCByDckCzQBebU3dQWBMGBGUbC1b8gF5aF2wy2R72my5Gy7ky9fFBDFCCMBGb9sMO0MM2QI9QD-bAA87pT4zT31-2H72MT40T6Wy8Gb9G8A9M9SM84bHnbGwbDzbAkM94T6-T4vT3A-29S2Cd3kT5Uy7Ab7vb8DM7Qy68QC7bBpbAYQ9EQ6zM5ET3IT2OM1pQ1sd3Gy4py5iQ6Cb6Ib5UM4vQ8-b8pM84T6wQ58y3LT2Hy1MM0001Mh28l3Fy3sy4SQ4Ly4H43gb6vb6gF5yy54Q3H82Ey1Ky!20001h12Jh2d43643H43JZ2ob4sb4cy47y3LQ2Jy1K8!20001LE1Rj1tf1rK27j2G42J41_Q2qQ2ky2UB2AB1Sy1NV1RV1WE1YV1ZV1YX1Yt1Vt1Sr1To1Uo1TX", "" },
		{ 40, 15, "2qQ2ky2UB2AB1Sy1NV1RV1WE1YV1ZV1YX1Yt1Vt1Sr1To1Uo1TX1jc1lc1mf1P41QE1WX1YV1XE1XE1XX1YV1YE1YV1WV1WV1VX1WE1M81Oy1P81RE1WE1ZV1XV1VE1VE1VV1WV1XE1XE1YV1YX1XX1XE1QE1RV1RX1TE1XV1WX1UV1UE1UE1TX1TV1VE1VE1WV1WX1WX1VE1UV1UX1UX1WV1WV1UV1TE1TE1SV1SX1SV1SE1TE1TV1UX1UX1TE!21VV1UV1TV1TE1SE1SE1RX1QX1QV1RE1RE1RV1SX1RV1RE1TV1TV1TX1SV1RV1RE1QV1PV1PV1OV1OX1PX1PX1PV1QV1QE1PE1RE1RE1RV1RV1QE1PE1OV1NV1NE1MV1MX1NV1NX1NX1OV1OE1NE1PE1PV1PX1OV1NE1NV1MX1LV1LV1LX1LX1LV1LV1MX1MV1ME1LE1NV1NX1NV1MV1LE1LX!A0001LV1LE1LE1KE!_000!o000", "" },
		{ 40, 36, "!_000!_000!O0001Oh!F0002311hf!E0002TK2A11hc!80001Lf1Sc1Z11k11vK2dl2VK2B11Zc0000001Tf1dc1dc1zc28h27l26K2Ac2Hf2SK2VK2lK2hK2WK25f1Of1Nf1kf21f2Kh2eh30K30K2_K2yK2-K35l39K2hK2uK2qK2kK2Df23h2QK2dK2-h3Sh3wK!23vK3uK3uK44K2nl2zK3BK31K2yK2tK2_K3Ih3rh4Jh4Uh0004nl4pl4ll4kl4tK38l3Ll3el3lK3aK3ZK3lK44h4Wh4vh0000005YK5Yl5WK5Ul5dl", "" },
		{ 40, 37, "38l3Ll3el3lK3aK3ZK3lK44h4Wh4vh0000005YK5Yl5WK5Ul5dl3Xl3nK48K4JK4GK4JK4WK4mh56h5Rh0000006Dl6Cl6AK69K6El3tK4HK4eK4tK4sK4vK58h5GK5aK5uK0000006fl6a66Vl6TK6Zl4QK4oK59K5OK5PK5WK5ch5pK67K6GK0000006rK6wl6q66ol6u64_K5Kl5hl5vl5xK62K67K6DK6Ol6Yl6el6ml6y678l7Al79l7865Kl5jl6Dl6PK6PK6QK6QK6Vl6al6e66i66n66wi77l7Al7Il7Ll5c65_66Ol6WK6XK6dl6dK6fK6iK6ii6mB6pi6wi7667Jl7Sl7VK5ml68l6QK6aK6fl6sl6oK6qK6nK6mi6pi6ri6wi7A67Nl7Z67fl5xl6CK6SK6eK6tl71K6zh6xK6sK6pl6r66tl7067E67Q67c67n65_K69K6Ql6fl6rl6-K72h70K70K6zl6_l73l7C67Nl7V67h67n65-K69K6KK6Xl6kl6uK71K74K76K77K7Bl7Fl7Ll7Sl7b67i67m660K67K6IK6QK6bl6ml6vl72l79K7BK7EK7JK7MK!3__062K6AK6HK6OK6VK6dl6nl6xl74l7DK7HK!5__067l6El6IK6MK6SK6Yl6el!9__06El6JK6KK6MK6QK!B__06Jl6KK6MK6NK!C__06X6!F__0", "" },
		{ 40, 41, "!___0!___0!O__05Zl5f65ii!D__05e65i65li5ni5ui5_i62i!9__05j65ni5pi5pi5ri5wi5-i63B!8__05gl5l65pi5pi5oi5oi5ri60666i6Ai!6__05Yl5dl5h65hi5di5dB5hi5q65_66A66I6!5__05N65S65V65Wi5Si5V65a65il5uK64K6Fl6O6!4__05865Di!25Ji5Li5V65bl5ol60l6BK6J66Lp6O66SK6XK6Zl4s64z65165965965Ci5Li5V65hl5vl66K6F66Gp6I66LK6OK6RN", "" },
		{ 40, 42, "4s64z65165965965Ci5Li5V65hl5vl66K6F66Gp6I66LK6OK6RN4Yl4f64k64vl4-65265F65P65Xl5ll5uK5_K63l66668l67l66l4Dl4Kl4S64cl4ol4t65565K65Sl5al5iK5ml5ql5r65p65o65nW3vK40h47K4Il4Vl4j64x65A65Hl5M65Rl5Wl5Z65b65Y65Tl5Sp3bK3hh3oh3yl46l4N64h64tl4-l55659i5Fi5Ii5Ji5Dp58p56p3Gl3Mh3WK3il3ql4264L64b64jl4q64si4xi4_i4yB4tB4q44op2yl33K3BK3Ol3cl3ol4064I64R64Z64a64di4fi4dB4Y44W44Tp2cK2m62u63663Ml3Yl3ml3z64664E64G64I64Jl4Hi4Di49p46N1zc2UK2e62r632i3Hl3WK3hl3ol3ul3tl3vl3uK3up3ri3r63nN1Mf1w12PK2d62p62_K3BK3Pl3Ul3Yl3Vl3Vl3Xl3X63W63V63Up0001Lh1r12Gh2el2pK2vK33l3963C63C63Bl3Cl3Fl3E63Ci3940000001Lf1l12Af2eK2lK2ql2s62u62ul2ul2vl2yl2w62si2q4!30001j127l2Yl2e62e62Z62Zl2Y62el2hl2gp2eB2b4!30001L41hK24h2MK2IK2D62D62El2JN2Nh2Oh2ON2Ll!50001h11y11u11r11sc1s11w11xc1xc1vc1n1!60001X11Vf1T11Vc1Wc1U11Xc1Vc!I000", "" },
		{ 41, 0, "!_000!_000!G0001NF1WM1iQ1rM1sQ!60001Xb1Xb1cb1pQ26F2MF2RQ2pb2ob2jb26b1Ub1RQ!20001ub2hb2ob32b3Bb3Ab3KQ3ib46b49b4Bb3nb38b2zb1rb1ab1nb30b3ub48b4Pb4eb4gb4nb5Db5Tb5Yb5Xb56b4jb4Vb3Mb3Nb3fb4db5Cb5ab5tb6Eb6Fb6Pb6Zb6db6rb6vb6eb66b5_b5Zb5tb6Pb7Fb8Rb8tb9JbA6b9mb9Xb96b8Lb8Rb8Eb7ub7ab7Rb84b8cb9tbAkbBzbCPbDZbE4bDxbDjbClbC3bAfbAKb9Qb8_b8rbB0bC3bDCbEQbFWbGbbI3bIAbI3bHnbGqbFpbEObCwbBobAubAGbF4bFybHAbInbKebMGbNobNwbNlbN9bLzbL8bJ9bHcbG9bEfbDhb", "" },
		{ 41, 1, "F4bFybHAbInbKebMGbNobNwbNlbN9bLzbL8bJ9bHcbG9bEfbDhbJpbLQbN2bOjbQ5bS8bS_bTMbTibT6bRGbQAbODbMGbKsbI-bHZbOpbQHbRsbTBbTZbU_bUmbV9bVRbV7bUDbTYbRsbPlbO7bMlbLcbTjbUubWWbWsbXEbX3bWmbWzbX0bWfbVkbUkbTUbS6bQPbQCbPYbYpbYxbYbbYSbYLQYKF!2YOMXxQWvbVnbUlbTRbSVbSJbSJbZVbZSbZ7bYvbYmbYnFYlFYTFYPFY5FXRMWNbVXbUkbUWbUcbUfbZHFZQMZMMZEMZ8QZFFZHFYwFYfFYFMXjbXJMWlbW5bWBbWPbW_bYiFZ3FZDFZ9QZXba1FaAFZpFZVFZ2QYPbYDFYBQXhbXsbYEbZ3bYAFYXFYxMZZMa7MagMazMajFaNFZwQZFQ__0Z8FZJQZiba8baObXhQX-FYWbZkbaeMb9QbSQbUFb9F!7__0XHbXZQYNbZWbabbbMM!___0!m__0", "" },
		{ 41, 13, "!___0!i__0fRRfrBgJRgrohNohsBiZBjABjJtjwR!3__0euofBofYofudgOdgtRhRoi1RigtjRtjnBjnBjwo__0__0f1df3of9ofTofuogLdgudhZRi8RiiRjKRjnRjsRjpdjbo__0fArfRRfQRfSRftogKRgudhbdiGRiqRjMRjgojbRjNtj8diqofDdferflofldf_RgTRgsdhUoiERiutjCojOojMRjHRj3RilRiNoffdfzog4ogEdgddg-BhOdh-tiKBidBijriuoixoixRieoiEohvog7tgIBgfBh0BhIohioh-Bi5BiLBiRdiDRhwdhdBh9TgmTgSTfryhDBhdBi0BiCtiFoicdiRBiRBiHThYygmdfzdfbTf4yefTdsdceThediXdj6djAoj8ripdhnTgTTeYTdMydeTdTTd5TcjTbiTZeTYDyfMBfuTgaTgVdfEdeAyczTb4TZOyYryYKdWZdWBdV8BToyRrTQZyd6BdRddddcCBaxBZRyXjTVvTUuTTGdRMBPedOKBNCBLwTKGTIry", "" },
		{ 41, 14, "d6BdRddddcCBaxBZRyXjTVvTUuTTGdRMBPedOKBNCBLwTKGTIryZOyZNyXcyWITUmBSvdQhTOcdN3QLQBJwFIWFHRyGGFG2FEwFEN8UuyTKyRRTPiBNddK_TIRyGuQFPME0FCyQBnFBBMBCbApFAQbA3yPLyNSyLjBKBdI68F3yDoFChTBqFAoy9my7kT76y6ey6OM6Eb5xFKNyIXdGsdEuQCLFBPbAHF9HF8rM7ly5OT3NT3Fy3IT38M32d2-FHgbFobE2bBDQ9Pb8Db71M6BM5QF3fT1hy0001MK1Zh1p12Bf26CFGbDabBjb9L87aQ5hF3ry34M2qF!50001Wh1VKDIbBXb9lQ7YQ6Ab4Pb2qb1rN!8000Beb9uM85F6Wb5Pb3tb2Zb1Rj!80009sM8Iy6hM5cb4WQ3Lb2Bb!40001ME1RV1RV1TE1RV84b6RQ5PF4JQ3Hy27b!30001NV1NV1RV1RV1RX1SE1VE68Q57y45837F22y1KE1OV1TV1SV1UV1TV1RV1SV1RV1RX1RX1SE4vQ3ub2zb1-b1LE1QE1bE1ZE1XE1WE1UE1SE1RV1QV1PX1QV1PE3gb2pb20b1ME1PV1XE1ZE1XE1VE1UE1SE1RE1PE1OV1NE1NE1OE2ob1tb1PE1SV1WV1YV1WE1VE1UE1SE1RE1PV1OV1NE1MV1ME1MV1_Q1SE1TV1YV1YV1XV1VE1TE1TV1RV1QV1PV1NE1ME1LE0000001TX1WV1ZE1YE1XV1VE1TE1SV1SV1RV1QV1OE1ME1KE!2000", "" },
		{ 41, 36, "!40001Mf1Z11jc1Yc1V11Qt!80001O11ff1s12712Jc1wc1pc1kc1eB1W81Ny!50001eK2Bi2Ti2nB34y2qy2PM2RQ2bF2C826B!50001-Q2zT3GB3jd4KT4C83-F4Dy4KF3fb32T2Dy!40002Tb3g849B4QB59d5HB5Zb5sb64M5FF4GF3LT2ET!20001LQ2Tb3h843B4uy63d6RT6_F7LT7JM5wQ4yd48l2-d1kB0000001OQ2Rb3i84OT5jd6uT7XB7vB87B81B6uQ5Vb4Pd3Y62Vi0000001RQ2Nb3hB4nl5zF7AT7hi83B8EB85i7SB6GQ57b49839M0000001Q82JM3cT4p863879i7ri8DB8JB8Ei7bi6ud5wF4_83_y0000001iB2td3oT4tb62y7Di7v68Di8Ji8Ni8367Yi6rF5rT4kT0001eh2Hl36K3v84yb65b7BB7l689i8Gi8Mi8C67z67Yi6hd5fT1vK2IK2qK3dB4aF5Zb6pd7E67li89i8Fi8R68P68E67ul78l6Xi2VK2wl3Ni4Hy5H86JT6tl7Ji7pi8B68Qi8i68gl8X689l7el6_639K3UK46z53960h6Wl6wl7MK7sK8Hl8al8t68tK8ml8Ml7wl7Rl44K4Oh50n5sz6Gh6fl71K7RK7uK8JK8d68v68vl8qK8Vl84l7il4tK5EK5ih63h6PK6mK76K7VK7wl8Ml8fl8w68w68sK8Xl8Bl7sl5dl5ul67K6PK6el6xl7Gl7b67_l8Nl8bl8qK8t68rl8gl8O689l", "" },
		{ 41, 37, "5dl5ul67K6PK6el6xl7Gl7b67_l8Nl8bl8qK8t68rl8gl8O689l6El6Nl6Yl6gK6pl77l7Ol7iK84K8Rl8aK8kK8oK8kK8cK8TK8Nl6Zl6i66kl6rl73l7Ml7bl7uK8Hl8Ql8Vl8fK8iK8eh8WK8TK8RK6u66w66v673l7Ll7al7nl84l8Hl8Nl8Ul8Yl8cK8bK8YK8XK8UK78677676l7JK7al7ml7zl87l8El8Ll8Ql8TK8WK8XK8Y68Y68X67Ll7Kl7Nl7bl7jl7uK81K85K87K8EK8Jl8MK8PK8SK8SK8Tl8Si7VK7Xl7bl7jl7oK7wh82l85686l88l8Cl__0__08PK8Ql8QK8Mi7fl7il7ol7ql7tK7zl7_681681l83l!4__08LK8Hi7n67oK7pl7r67u67wl!27xl!6__08Fl7n67pK7ph7oK7q67sl7rl!9__07m67ql7qK!___0!p__0", "" },
		{ 41, 41, "!___0!___0!___0!-__06Zl6ZN6bl6cp6Wp6Sp6OW6Qp6Vp6al6jN!5__06RN6SN6TW6Qp6Kp6FN6BW6GW6MW6SW6ZW6gp6lB!3__0", "" },
		{ 41, 42, "6RN6SN6TW6Qp6Kp6FN6BW6GW6MW6SW6ZW6gp6lB!3__066l67N68p65p61p5_N5yW61W67N6DW6Lp6T46bB6eB6nB__0__05nW5oW5pp5mp5lp5kW5iW5mp5uW5_W65p6D46M46UB6cB6nB__05Sp5Tp5Vp!25Up5SW5Vp5cp5kW5tp5_B68B6HB6S46eB6q456p56W56p5AS5Cp5CS5Dp5GS5Mp5Sp5cp5lS5xp62p6GS6SS6hS4op4np4mW4op4sp4vp4vp4__55_5DS5Om5Zp5j_5sW61p6IS6VS4Tp4QW4OW4Tp4Wp4Xp4Zp4hp4q_4zS58S5Kp5Up5gp5sp64m6KS46N44N41W46W48W4Cp4Fp4Op4Zp4iS4vS55S5Hm5Sm5em5um68m3nN3l63jW3kW3nW3sW3tp42p4DW4Qp4eS4qS54S5Hm5TS5hm5wS3Up3Qi3Pp3P63Rp3UW3Yp3jp3um49m4Mp4Zm4rS55S5IS5WS5iS39437B34434p3843CW3GW3Op3ZS3pk46S4K_4Zm4qS53k5DS5Q72q42p42o42n42r42vp2_p35S3Hm3W_3nm43_4I_4Y74jD4uU55k2b42a42TB2S42Vl2bp2ip2pp32S3GW3X_3o_3wm4A74LD4VD4kC2Ll2D425B25j26c28W2NS2Xp2o_31_3IW3Y_3dm3nS3xk45D4HS1n11l11i41hj1gj1h41uh2DW2Y_2nS2-S3GS3NS3PS3YC3iI3tI!50001Sy1jW2GW2ak2l72xm32m35C39S3II3Um!60001Sr1rf2FW2Q72XD2f72oC2t72yC33I", "" },
		{ 41, 43, "!60001Sr1rf2FW2Q72XD2f72oC2t72yC33I!70001RN1tc24729a2AU2JC2XC2g72nC!80001Wf1kZ1o81o81uu23K2IK2Tm!90001PV1SV1SX1VV1jr1yf241!D0001ME1Z81jh!F0001Py!_000!_000!w000", "" },
		{ 42, 0, "!_000!_000!O0001RQ1ZM1dM1bQ1jb25M28Q!90002zb2ob2kb2sb2yQ34F31Q1xb!80004Vb4Pb4Ib4Ib42b3-M3-M2yb1nb!70005_b5sb5rb5hb5Wb58b4oQ3yb2vb1Wb!60007Rb7Lb7AM6yF6Xb64b5ib4qb3wb2mb1Ob!50008rb8ob8Wb84F7ab6xb6Ob5db4pb42Q2ub1ob!4000AGbACb9wb9DQ8gb7wb7Eb6RQ5fM4kM48Q33b1wb!200029bDhbCrbCGbB3b9wb8yb87b79Q6IF5MQ4OQ3fb2db1XQ1SM25b2-b", "" },
		{ 42, 1, "DhbCrbCGbB3b9wb8yb87b79Q6IF5MQ4OQ3fb2db1XQ1SM25b2-bHZbGYbFFbDlbCKbAbb98b8Bb74Q64Q4hb3qb32b29b1tb2zb40bLcbLEbK1bIFbFcbCfbBHb9Ab86b73b5fb4bb3mb34b3Eb4Ib5CbPYbP7bOjbN3bKjbGobDJbBUb9Gb86b6-b5-b5Tb4lb57b5jb6kbSJbS8bSQbRhbPZbM4bIYbEpbCbb9Vb8Fb7bb6_b6Xb6ob7Wb95bUfbUvbW3bWNbU8bRJbOAbJubH0bD5b9zb9Nb8zb8Yb9ObBObD5bW_bYHbZVbZoMYAbVgbSybO-bKubHIbDGbBabAybBObDcbFqbI3bZ3baIbbHbalQZhbXCbUjbSRbPHbM2bILbF0bEkbGebIqbLlbOGbaObakbb3bb0baDbYKbWCbUCbS9bPlbMybJpbJwbLnbOjbRqbUGb__0ZsMZxbZcbYxbXHQWGMVmMU8bSzbSGbOxbOYbQ4bSybVJbW0b__0ZJQY_MYMMXgQX1FWNFVtMVQMUebUebUXbTDbU0bVsbWwbXGb__0__0Y8FXYFXPbXVQWoFWPMW9bVzbW9bWObWZbWcbXSbYGbYLM!2__0X2QXEbXPbXVQXJMXbQXZbXpQY3QY8bY7bYobZObZNb!3__0XLFXYMXsbYLbYhbYnbYvMZ3FZ9FZJMZqbaRbaTF!5__0Z0bZUQZlbZfbZbQZjFZpFa9QasbbUbbWF!6__0aEMapQagQaPMaAMaCMaLQb4bbubbZb!9__0aEMZuFZlFZlQZxbaVbaDM", "" },
		{ 42, 2, "!9__0aEMZuFZlFZlQZxbaVbaDM!___0!___0!___0!___0!F__0", "" },
		{ 42, 12, "!___0!___0!___0!i__0d1y!F__0cVd!F__0bld!F__0bLT", "" },
		{ 42, 13, "!F__0bLT!F__0aaT!F__0ZsT!F__0ZXy!F__0ZJy!G__0jwRjqBjkZjwRk4djZdimRiDohwBhRB!6__0jwojgdjaBjUBjStiwRiCRi2Rhmth4ogLofZoeGd!3__0jbojRrj0Biptifri4oh-RhrRhbtgrBg4dfKReDddNdcbBbZBaWoiqoiOTi8Bi0BhvBhtRhmRhZRhNRgwtg6ofBoeHRdWtcodb-taxRiNohxRhnBheBhWBhVthPRhCRh5RgsRg5ofIoeeRdqtd7RcMtbKBhvohWdhMBhDBh7Bh5Rh1RgwRgzoghRg5RfORemRe5RdYBcotbnBfryeZdexBfiBgCdg8yf_yfpyfSyeqde9BeDBdmddITdJdd4dc3BceTaQTa5dabBbUicddd0TdEdd6ycXBccBclBcNTc2yb-BcBdbXdYDyVsTVBTVfdWTBXVBYBdZCTZwTaZBavBbCBb6yanTaKBZgBaCdQZyP2yObdPAdPgTQWBRadSxyTeTU_TVvdWGdWcyWSdVsBVpBWryIryI4THIyHLyIDTJKTKldMETNVTOyTQPTREdRkTS2dR_BRodT8y", "" },
		{ 42, 14, "IryI4THIyHLyIDTJKTKldMETNVTOyTQPTREdRkTS2dR_BRodT8yEN8Da8DGFDSMDRMDkTFCTGYdHm8JCBKKBLe8LwdMCyMb8MzFO9yA3y9YQ9Xy9iy9pF9cy9pFB6yCdFDobEfTFeQF_QGXQH1bHVMIhy5xF5nQ64y6My6c86ab6mb87b9Fb9jbAVbBYbCGbCdbC-bDVMDgT2-F2zb3HM3Uy3mM3nb3mb52b6cQ71M7SM7qb8jb8tb8_b9PF9ZT26C1y11eK0000001aj21K2yQ4pF52T5ST5Zb5LQ5NM5WM5cM66Q1VK1S1!30001Sh1sB3HQ3TT3RT3jQ3YQ3Ky3Fy3KM3Nb!50001LX1Rt1o81_T1vT1pF1mQ1by1e81iX1gE!40001QV1TV1UE1QX1PX1OE1OE1OX1SV1bV1dV1bV1RV1PV1QE1SE1UV1VV1XV1YE1ZE1ZE1YE1YE1WV1WV1aV1aE1aE1VE1VE1VV1TE1TV1UV1VV1WV1XE1YV1YE1XE1XE1YE1XE1YE1YE1SE1SV1RE1RE1SV1SX1TV1UV1VV1WV1WV1VV1WE1VE1WE1VE1WE1PE1QV1PE1PE1QE1RV1SV1TE1TV1UX1UX1UV1UV1TE1TX1TV1UE1OE1NV1NV1NE1OE1PE1QV1QE1RV1SV1SX1RV1SE1RE1RE1RV1SE!21MV1ME1MV1NE1OE1PE1PE1QE1QE1PV1PV1PE1PE1PV1QV!30001KV1LV1MV1ME1NE!21OE1OV1NV1NE1NV1OX!60001LV1LV1ME1ME1LE1ME!21LV1MV", "" },
		{ 42, 35, "!20001LV1OV1PV1RE1RX1TV1TV1UV1VV1WV1XV1YV1YV1XX0000001MX1OV1QV1SE1SE1TV1UV1UV1WV1XV1YE1ZE1ZE1ZX1ZX0001LV1OX1QV1RV1QV1NV1UV1WX1WV1WX1YV1ZV1aE1ar1gc1ey!70001ZV1ZV1XX1YV1bV1c41nc1wc1nf!70001SV1cV1ZV1ZV1d41vW24N2BW22W!70001OV1ZV1aV1c426f2U_2gS2um2Yp!80001SV1Yd1zN2bK34m3NS3iS3IS!80001Ly1Zf21W2ip39p3Mm3im3vS!90001ef26W2jS3Dp3NW3Xp3pp!90001k12A42i-3C-3JT35M3J_!A0001hh1rQ2Fb27b1-F2Th!F0001aK!_000!K000", "" },
		{ 42, 36, "!_000!K0001kB!F0002Vi1gf!E00039M2DB1bf!D0003_y2xd2DK1lK1Of!B0004kT3kT2-l2UK24K1yf1mc!90005fT4cT3ol3BK2lK2cK2T11uc!80006Xi5VT4aT3_M3Ty3Kl37l2cK1nh1Sc1Vl1TK1R11U11TK1h11gh6_66L65Ul50B4Pb3sF3f63762cl2Bl2J62G62EK2EK2Dp2HK2LB7Rl6kh6Dh5th5Tl4pK4HK3oh3Ff33K34l34l31l30l33l35N37h7il7FK6mh6Th68h5aK52l4kl4Fh44K40l3_l40N3_N40l43l47l7sl7Yl7GK71K6oK6Fl5ll5QK56K4wl4ql4ul4vl4yl4_650l57W89l7yl7iK7YK7Fl6ol6Fl5_K5hK5Yl5Wl5Wl5YN5a65fW5kN5rW", "" },
		{ 42, 37, "89l7yl7iK7YK7Fl6ol6Fl5_K5hK5Yl5Wl5Wl5YN5a65fW5kN5rW8Nl8Kl89K7xK7dl79l6pl6Wl6Gl67l61l6266566B66JW6OW6XW8RK8Ol8Fl7-67il7Ml6-l6ql6cl6Ul6OK6M66Pl6X66d66nl71W8UK8Ql8Fl7w67el7Pl75l6yl6ol6fl6bl6Yl6jl6sl6zl7IN7VW8X68Sl8D67t67c67Pl7Bl75K6xK6qK6ml6ml6-l7Al7Tl7ll7yp8Si8Ni8Ci7vi7g67U67Hl7CK76K70h6wK6xl78l7Ll7f68168IW8Mi8Ii8Fi7_i7n67dl7TK7Ml7Il7D67667A67N67b67yp8KN8SW8Hi8Gi8Ei85i7vi7ui7ml7el7Yl7Vl7S67W67il7u68FW8TN8bW8Fl8Dl8Bl8968368268067wl7ql7lK7kl7ql80l8Dl8Tl8cW8hp__0__088K88h88l87K86K85K7zl7vK7zl8768K68Q68Xp8cW8gW!3__089K88K87K87h86K86K8Bl8G68M68Sp8Xp8cW8gW!___0!b__0", "" },
		{ 42, 42, "!o__06q46zW!E__06hS6vp70W75W!C__06VS6hm6tp6_p73p75W73p6vS6hp6WS6NS6Gm6DS6Eu6Hu6MZ__06KS6Up6g_6q_6zS71m73p6up6d_6PS6Hk6BS6BJ6DZ6KZ6SZ6V468m6K_6Vp6gp6sm6wS6_m6p_6Z_6MS6DS67466m6CS6Lu6Tu6TJ5wS6AS6Lm6bm6nm6rS6sm6pp6Xm6LS67S61m61m65m6GS6OJ6Ok5iS5yk69S6RS6iS6mm6nm6im6SS6FS61S5xS5xm60m69m6Fm6F_5Q75hU5tS6Cm6US6b76hm6YS6NS6AS5ym5rZ5qt5rS5vS62m62m55k5LU5a75wC6Ck6HD6JD6CC63C5-S5rS5lZ5lt5lJ5o75s75tC4kC4zC5E75WU5qU5qD5sU5j75j75dC5Y75ZU5cD5dD5gU5kU5n74HS4XI4nC57U5QU5P75N75N75M75K75I75JU5LU5OD5U75b75e73tI46I4LI4ZD4rU4s74u74vC4sC4qC4qI4xU4_D50D59C5I75VC3Um3hI3tC4374FU4GU4K74JU4MC4LI4MI4TC4cU4gD4nC4z75D733I3JC3WC3g73lD3mD3oD3oC3rC3sC3uC3-C48C4I74TC4e74uU", "" },
		{ 42, 43, "33I3JC3WC3g73lD3mD3oD3oC3rC3sC3uC3-C48C4I74TC4e74uU2nC2zC3A73GC3HU3ID3KU3JC3LC3LI3QI3XU3h73qI42D4IU4dD2Tm2fU2mU2p72r72sD2rD2pk2qk2vC2zC33C3CU3L73fD3wU4JD2412Ck2Ja2LD2K_2J42Iu2H_2GU2JC2Ph2Qf2bC2mC3E73bU3zU1jh1pf1qN1m_1l41kj1j41hh1jm1hf1gc1ic1yN2G72l73DU3cU1Py1Sh1T11Rt1PX1OX1PV1PV1NV1LE0001KV1Vo1mm2Fa2ka3KD!C0001Xc1pW2Fa2wa!D0001ef1yS2b7!D0001Yd1uS2TD!D0001KV1jN2CC!E0001QN1uf!F0001bc!_000!K000", "" },
		{ 43, 0, "!_000!_000!_000!40001ab1Vb1Rb1NQ1YM1mM1mb!70001QV1gb2-b34b2zb2pb2kb2fQ2_b0000001MQ!30001Vb1pb2-b4ZQ4XF4GM4Kb4Sb4Lb4Qb0001zb2Db2Wb2rb2uQ37Q3Qb3jb4rb5eQ5eQ5vb6Fb6Fb69b6Eb29b2wQ3TF3uM4HM4UM4jQ55b5bb6Rb7Hb81b86b89b85b81b80b2-b3-Q4VM50b5MF5gQ6Hb6gb7ab8RbAdbBbbBqbBxbBcbBKbATb", "" },
		{ 43, 1, "2-b3-Q4VM50b5MF5gQ6Hb6gb7ab8RbAdbBbbBqbBxbBcbBKbATb40b53Q5ab6Ab6TQ74b7gb8Mb9XbB4bDgbFLbFubF-bFDbEgbDtb5Cb6Eb6zb7eb8Ob8yb9bbAwbCqbFIbHjbJhbK3bJTbIXbI0bHIb6kb7-b8nb9ybAgbBgbCnbEcbHObJVbMAbOJbNmbMnbLmbL3bKgb95bAxbC0bC-bEWbFSbHFbJcbLWbN-bQfbRnbQsbPtbOnbNkbNTbD5bEdbGAbI1bJbbKdbMHbOBbPrbRubSabSubSGbRMbQrbPtbPQbI3bK4bLebNMbOhbPcbQabRibSNbT1bTobU1QTObSqbSFbRnbRebOGbQ7bRebS4bRxbSUbSobTbbTibUKbUSbUVMUfMUEbUSbTxbTlbUGbU-bV0MV8FVAMUaQUqbUybUsQUoFUhFUeMV1FVQMVrQW1QVrQW0bWBbVvQVtFVnFVWFVQbV7MUkFUgFUjFUlMVGFVuFWRFWvFWlFXGbXMbX5bWiQWHMVbMVKMUwFUXFUQFUjFUwFVeFWEFWiFX7FXBQYLMYXMY1MXIFWWMVibV7FUlFUIMU1QUCFUaQVIbVkM!2__0ZNbZ5MYMbXSMWabVbbUwMUVQU1bTcQTZM!5__0aTFa5FY_bXlbWaMVeFUrQUSb!8__0bWFb6MZpbYPbWsbVeFUsQ!9__0bZba_Qa0bYrbXMb!B__0aDMZuQ!E__0", "" },
		{ 43, 11, "!___0!___0!___0!y__0bzRc7R!C__0aUTb4BbMBbfB!B__0YcdY_dZbBZuBZhB", "" },
		{ 43, 12, "!B__0YcdY_dZbBZuBZhB!A__0XSdXQdXDTXTTXDyXAT!8__0Y5tX5BW0TVZTUvTUbdUIyTSy!7__0YodXQdVtTUSdTjdSLBRcdQHTOzT!5__0bIBa3dYQBWnTUyTT5dRZdPDBNxdMYBKcT!4__0burbKBZZBXmBW7TTOdRXdOodM5BKBBIF6Fk6!3__0bSdbFda6BYVBWzBV3dRqBOxdMUiJAnHInFgnDo9!2__0bMoasdZ-TYedXPdWETTjBQBBNK6JnnGZ9F1zDpzCT9!2__0awoZwdYidW-BVwBUhdRoyOUKKxzHNzEvzDfKC_hBa9__0__0bETZxTYhdWrTV9BToBSQBPA1MDnIZzFWzDGfCxkCBzAon__0bryaVTZCTX0dV3BT4dRodPgdMzKJq1GZhDgKCN_C0-B4K9ff__0bYya3TXiyVUdTHBR2dPWyNCyKKTHc8EoQC6MB9BAFT9Ol8PB__0bHyYpdWOBTjdRBBOvTM-yKp8IHQFlQD5bAzb9yb9DQ7tM79Md1yabyXsBUvdRTdP9dN1yL9TIV8FxFDgbBdbA3b99Q7qy6LM5bbcVdZhTWWdSrdPkdNZdL4yIjFG4FE1yCKbAtb9Ib7m86Fy4vQ3zbbldZATVlTS4BP6BMldJHFGpbE_yD8FBRb9-b80b6984fy3KM2NbbLTYjTV2dRXdOQdKqTHQyFjyEIyCOQAib8rb6fb4mF3Jy1xF000", "" },
		{ 43, 13, "bLTYjTV2dRXdOQdKqTHQyFjyEIyCOQAib8rb6fb4mF3Jy1xF000aaTYRdUliRSBOFBKjBHP8FMbDrMByyA6F7zF5w843y2ky1gd000ZsTYAdUkBS1BP4dLXBIXQG6QDrMCjSAkT92T79y5Ay3Py2DB1dcZXyY0TVMBSrBPudMddJwFHNTEzTCubBW89vy87y6Ey4YM2iy1x1ZJyX-yW3TThdR4BOEdLEQIvMGRTE0bC3QAcy94y7Cy4nM2x81w___0Y6TW8dUDdS4BPeBMwQKIbHnMFIQD7MB1y9Ty7wy5RM3D82Cm__0YEdWadU-BT3dR7yOoTMEyJbQGxQEEyBq89cy7wT5e83I82Jm__0YVTX0TVVTTxTS9TQ6TO3BLeBIqyFtyCoMAQQ8XF5_T3U82MdaWoZ9yXmyWMTUsTTIdRETPUdNCBKlyHdyEFyBRb9fb7qF54T3zTaxRZsyYSyX3yVgTU9BSUdQddP1BMSyJbTFyyCSFAib99b7G864ybKBaLBZ6TXoyWRyUyBTVdRsBQ8BNvBL5TI7yEPyBzQAQF8tF7uQbnBamBZjdYUTX6yVVdUBTSqTR1BP3BMLTJWyGbyDgMCEQAxFAGbc3Bb4BaDdYwdXhdWFTUvyTUTRwdPyBNjdK-TILTG9yF9TE9FCcbbXdavRaKdZGdY5dWqTVayUIySudQRBOUdN6dKtTIpyIlyHt8FvbaCdaOdaBdZHdYBTX7TW6yU-yTlTRkTPkyOZBMgBLRTLayLdyJoMWryXRdYPdYIdXJyWyoWJoVATU2rT9oRDyQXyPWdO1TOATOEdMRyT8yUTdVwBXFdX7oX5oWGoV6oU7rTKdSUTRwyRRyQodQgBQCdOFy", "" },
		{ 43, 14, "T8yUTdVwBXFdX7oX5oWGoV6oU7rTKdSUTRwyRRyQodQgBQCdOFyO9yPUyQ_BSPBTndTrTTUTSDdRmBR1BR8TSYTSYyS2yRuRQ_yOJTIhyJuyLATMpBONBPadQGdPbBPEBP2TPqyR9dSqdT6ySnRRYyO5yDgTEaTFj8HDQIjTK0yL5TKsTKpFLWQNYMPU8QwTRddQkdPayLfT9ZT9kyAeFBvFDATElyFTyFMQFVbGSbI6bK4bLjFMGTM5QLPFIfy66Q6cb7dM8yb9ZMA8TAaMAbbAdbBsbDFbEkbGRbHbQHqbHcQFzF3Nb3Wb4Uy66M74b7AF7YT7dy7gF8oyADQBEyCXQDVbDdbDabC4b1gE1eQ1gM2zy4WQ4iQ4sy5LT5kF6XT7ey8NM9FM9bb9xb9yb97b1bV1bE1aE1Yb2ob34y3Ky3ey4484lM5my6Db6bb6xb76b7Hb6LM1aE1aE1YV1TE1db1mb1oy27y2Qy32b3tF4Gb4FQ4MQ4VM4dF4cy1YE1YE1ZV1VX1RV1RE1TV1bV1iX1k82FB2by2oT2my2my2xy2ry1WE1WE1YV1YV1XV1YE1ZV1bV1cV1aV1eN1sf1e61by1d81eF1a81UE1VE1WV1XV1XV1XE1YV1ZV1aE1YE1UX1Sd1SX1TV1XX1bE1WE1SE1TE1UE1VV1VV1WV1WE1XV1YE1ZE1XE1VX1WX1WV1WX1YE1XE1QV1QV1SE1TE1TV1TV1UV1UE1WV1WE1XV1YV1YV1XE1XE1YV1YV1OX1PV1QV!21RE1SV1TV1UX1UX1VV1WX1WV1WE1WV1VV1WV1MV1NV1OV1PV1PE1PE1QE1RE1SX1SX1TX1UV1UV1TV1TV1UV1UE", "" },
		{ 43, 24, "1SV1TV1UE1VE1WV1XX1YX1YV1YV!31YE!21XV1WX1SV1UV1WV1XE1XX1XX1YX1YX!21YV1YE1YE1XV1XE1YE1YV1TV1VV1XV1ZV1aV1ZV1YX1Y41Yu1Zj1Zj1Yu1Yr1Y81Z81Z81ZV1UE1WE1YX1aE1cE1b81eh1qN1u71zN1zN1wI1qf1gf1hf1ff1Zo1VE1XE1ZV1bE1e81mf22N2EU2KC2Mm2Nm2J72Fm28N1xh1s11fc1WV1YV1aX1dV1f41rh2NC2f72mD2oD2rD2nU2lU2cU2Oa29u1q11XX1ZX1bV1dE1e420S2qC3873AD3Ea3LD3JU3H73672xD2ZY26t1XV1ZV1aE1co1n12b93Mm3V73ZD3jD3sD3s73n73bD3Oa37U2bC1XV1XX1fK1_c2c93Dm3SU3ZU3qU3_U4B74FI47C3_C3pD3XD3DU1YE1Xr1x12ch34D3JD3YU3oU4574H74T74aC4TI4L74CC3-U3cU1ZE1WZ1zK2mI3La3XD3r74D74WC4j74vU4xD4pC4eD4KD46C3l71YV1Vr23I2xI3bD3y74L74n751U5DD5QD5RD5CU4wD4VD49D3s71YV1V820m2-_3t74ND4hU59D5TD5gD5pa5d75HD4ua4VD4Ba3ta1YE1W81_W33W42m4hD4xU5OU5nD5oa5la5bD5Ea4sa4XD4Ea3va1XX1dh2IW3N_4C74fJ4vk5DI5eC5d75b75R754U4rU4ba4IU3-U1ef1yf2h_3S74474W74ok5575QC5T75R75E75174r74g74OD41C1jf25h2k73M73yU4Jk4ak4uC5975Ka5Ia56D4-U4sC4ga4QD3_D", "" },
		{ 43, 25, "1jf25h2k73M73yU4Jk4ak4uC5975Ka5Ia56D4-U4sC4ga4QD3_D1Uo1lN2RI3B73nJ3yJ4DJ4aY4u756a59a53U5474xC4h74PD3_D1VE1Sr23m2wm3XD3hY3rJ4DY4ZY4sD50D4-D4za4pa4cD4K73y71YV1VE1ZY2Km3073Sa3dD3sU4C74W74h74eU4ea4Wa4KU48C3lC1XV1YE1bE1lY2N72x73ND3eD3vD49k4J74J74JU4FU3_C3hS3CS1XV1YV1YE1dV1nx2IC2rD3IY3UY3lJ3vk3xU3nU3TC3AI2qm2JN1WV1YV1YE1YE1cE1mx2BD2fD30D3Mt3TJ3NU3072d72IS1xW1oc1VV1XV1YX1YX1YE1fX1l820R2RR2mR2oR2kJ2LD1-N1gj1by1cy1UX1VV1XV1YV1ZE1aE1fV1gX1nR29R28R22Y1nK1kf1XX1VV1YX1TX1UX1WV1XV1YE1ZE1bE1bE1bX1bo1b81cr1do1eV1VE1UX1VV1SV1SV1UX1VV1XE1YE1ZV1aE1ZE1aV1aE1aE1bE1YV1WE1VV1VX1RX1SV1SV1TV1VE1WE1XV1YX1YV1YV!21ZV1XE1XE1WV1VV1QX1RX1RE1SV1TE1UE1WE1WX!21XV1XX1XV1XE1VE1UE1UE1OX1QV1RE1RE1SE1SE1UE1UX1VX!21VV1VE1UE1TE1SE1SE1NV1OV1PV1PV1QV1QV1SE1TX1TX!21UV1TE1SV1RV1RE1QE1ME1NV1NX1NX1OV1PX1QV1QV1RV1SE1SV1SV1RV1QV1PE1PE1OE0001LX1ME1ME1MV1NV1OV1OE1PE1QV1QV1PX1PV1OE1NV1NX1MX", "" },
		{ 43, 35, "1XX1XV1WV1VV!41UV1UX1UX1UV1UV1UX1UE1UV1UV1ZX1ZV1YE1XV1WE1WE1WX1WV1WV1WX1WX1WE1WE1WV1WE1WV1WX1ey1dV!31YE!21YV1XV!31XE1XV1XE1XE1nf1jV1dV!51XE!21WE1XE1XE1XV1XE1XE22W1rS1lK1gh1Zh1WN1Wj!21W41WY1Wj1XN1ZW1YN1XJ1X42Yp2Mm2Dm22f1-c1sc1rf1pf1pf1oN1sa1y_1_11zm1zK1ym1wC3IS2tS2gm2Ym2OW2Hy2IT2Hd2Ly2G82Sa2Ta2S_2Tm2P72N_2KN3vS3RS3Cm37d3RT3ZM3f83hF3hb3Pb3Ab3Ab38b2yy2uU2lm2Ch3pp3xS46y4Ty4wT4yT52M52b4_b4qb4bb4Pb4Nb49y3ZT3ES2X_3J_3U_3q-4gy5S-5Mm5IS5NS5W-5lb5qb5hM5Ly4za4H-3Ym2gW2Th2v_3F_3gS4HB4Pp4OU4Rk4X_4g_4p84pd5174Ym3lW2vW26h1aK2BK2R82pM3GB3KW3KT3MQ3OF3UQ3bQ4Fx4XU3ym37m2US1sm0001Ql1jf1iy27y2Dh2EW29y2682AM2Ob38Q3xx3XS2xU2QS1lh0000001L8!40001LX0000001zb2vQ3Bx2e82Ch1bf!B0001Xb28b1t41Wf!Y000", "" },
		{ 43, 36, "!m0001fc1kh!D0001Sf26c2OF!D0001c12PN2zD!D0001Uf2EN2om!D0001Rc23N32_!D0001kc2Lh3D4!C0001lS2FU2mS3Y4!40001Kf1Yc1Yf1df1gf1d_1ih20W2P72vS3Xm4F4!40001p627W2DN2LN2L_2Nm2PW2aC33m3am4Cm4xt1gh1ij1hf1eN1wB2Zm2w_2_m3FB3JW3EW3EW3JW3pj4Oj4_u5OR2LB2Oj2NW2Um2lS3H_3h_3vT4KB4I_4G_4D_4K_4dp5AU5Rt5oR37h38h3Ep3Mp3bW44N4X_4_p5PS5IC5B754u58u5Ku5aJ5rR64R47l4HK4IW4RW4dN51W5Qp5s_60m5yC5p75kJ5iu5qu62Z68R6Oo57W5FW5Mp5Tp5fp5vm6Jm6V_6bm6WU6Rk6PJ6MJ6Kt6Lt6UR6fR5rW5zp66p6Fp6Km6gm6nm6u_6xS6tU6qY6ot6jJ6ft6ht6qR70t", "" },
		{ 43, 37, "5rW5zp66p6Fp6Km6gm6nm6u_6xS6tU6qY6ot6jJ6ft6ht6qR70t6XW6ip6rm6wm71m76m7Bm7Em7CS76C72J71t71t6zt71t7Bt7KJ71W7Cp7MS7Pp7Jp7MS7QS7RS7QS7L77F77FS7FS7Hm7KS7NJ7Rr7VW7ip7qp7m_7c_7Xm7Zm7Ym7XS7UC7S77OS7Nm7Mm7OS7Qk7Wr7yp89p8E_84_7vp7np7iS7fS7dk7ak7XS7aS7bm7bm7XS7X77da8IW8QW8Rp8HW81W7sp7kS7hS7eS7eS7km7rS7rS7sm7nm7gS7mD8SW8YW8a_8RS89S7ym7mm7kS7kS7rS7-S86m87m87S83S7_S8878bW8hW8i_8bp8HS80S7qS7oS7uS7_S8D_8Pm8QS8QS8RC8PS8WS8hp8lp8lS8hS8Sm88m7vS7zS83S8Dk8VS8hU8ik8jC8kS8jS__08gW8kp8kS8ep8Vp8Jm84S88S8FC8Rk8eS!5__08gW8kp8im8b_8Tm8KS8FS8KS!___0!k__0", "" },
		{ 43, 42, "!___0!b__06V46Ru6Eu!D__06TJ6Sk6E762S5yD!B__06Ok6N76CS61I5wa5ta!A__06F_6Em69m5_m5wD5uU5uD!9__062m62S5_m5vm5uC5uC5vD5yU!8__05tC5tC5sS5rI5qC5r75u760768I!5__06275zU5n75o75oI5pI5p75qC5w761C6Em6PI__0__06RU6MD6Ca64a5-a5e75i75jI5lI5nC5rC5yC66C6KC6Q76T76UU6Q76KD6BD63D5zD5VC5YI5fU5jU5mk5sJ5-D6BD6KD6JI6NI6O76M76H768U6275x75D75PC5WJ5iU5mJ5uY64D6FD6HD6GU6FI6G76II6D76676075uU4uU5Ck5QJ5dJ5oJ5-U6AU6ED6FU6D76BC67I68I64C5-C5uC5oC", "" },
		{ 43, 43, "4uU5Ck5QJ5dJ5oJ5-U6AU6ED6FU6D76BC67I68I64C5-C5uC5oC4dD4yU5IC5ZD5oY60J6DU6CD6AD67C62C5_C5-I5wC5sC5nC5hC4JD4iU5475O75j75yU67a66a65U62I5yC5vC5sC5nD5iD5dD5V73zU4MU4t75F75aI5sU60D60U60C5-I5u75r75iU5ba5Va5Jt5A73cU4374X753C5NI5kC5wU5xC5yC5vU5lD5f75W75OD5Ct4zJ4p73KD3nC4CI4lC56a5RD5da5eD5dD5aa5V75RC5I757a4ua4ba4ND2wa3a73_I4RI4uD56a5Ga5Ha5ID5IU5G75D752D4sa4Wa46a3qD2b73H73g74574XU4ea4na4nU4oU4qU4tU4q74d74Ua41a3ja3Oa2TD32U3Q73k743U43U4Ba4Ea4GD4J74NI4JC4HC3_a3ia3MD3072CC2kD2-U3MU3b73c73dY3gr3kY3o73s73tU3qU3bU3HU30D2gD1uf2N_2iU2wU36735Y34r37o3Br3FU3HU3HU3F73172qD2ha2MD1bc23c2Gm2T72aN2Y42WZ2ar2dt2dt2dJ2e72cC2bW2US2LU1_S0001ac1ph1xm1z11xc1zc1-N1_t20N1zt1-I1zf1xc1rc1pc1Sf0000001Pf1MN1Nc1Oc1Oc1Pc1RN1Qh1Lj1Mf!t000", "" },
		{ 44, 0, "!_000!F0001LM1sb2Mb!D0001jF2Db2ub46b4XM!A0001aF23F2WQ3wb57F5VF!A0001XF27Q35b4UM5QF65b!A0001qb2pb3mb4tQ5yb6-b!40001Ob1eb1rb2Ib2Mb2Wb3Ib4Rb52b66b74b85b!40002Bb2cb3Ob3qb3yb4Ab4xb5fb6Mb7Jb8Fb9Kb1mb1ub1db1Mb20b3Hb43b4kb5Ob5cb5qb6Yb7Ab87b9CbAhbBzb2_b3Eb2-b34b42b4jb5Nb6Gb6-b7Ub83b8jb9NbAVbCTbD_bGHb4Qb4Zb4pb5Ab5db6Ab71b85b9qbAGbBRbCGbDCbEqbGLbIcbL6b6Eb6Gb6Vb6qb7Ib7yb8rbAVbCBbDJbFGbGKbIDbJsbLbbO1bQQb80b82b8Db8Sb92b9fbB8bCzbEzbHJbJYbKzbN4bOibQsbTEbVdbATbAAbAJbAwbBdbCrbEdbGQbIDbKgbNObPLbRXbTFbV1bWNbY6Q", "" },
		{ 44, 1, "ATbAAbAJbAwbBdbCrbEdbGQbIDbKgbNObPLbRXbTFbV1bWNbY6QDtbD6bDBbDmbEtbGKbI8bJjbLWbNgbPbbRNbTBbUqbW2bXAQYAFHIbGWbGfbH7bIQbJubL1bMnMNGQOuQQEQRMbT4bUaMVbbWobXRMKgbJzbK4bKpbLlbMVbNiQNzMOPQPiFQcQRgbSgbT_FUkMVsbWVQNTbNIbNRbO1bOMbOobOgbOubPJbQBQQpQRLbSObTDbT-QUrbVYbPQbPVbPtbQEbQIbQJbQ0bPgbPubQVFQiQR0bRRbSGbS-bTmbUZbRebRqbRybS7bRxMRhMRBQQkMQSMQdMQiMQpFR7FRSFS9FSwQTqMTlbTobTcbTSbS-bSTQRkbR2MQnMQsQQmQQkFQpFR9FRVF__0__0VrQVZMV0FUUFTrFTCFSNFRWMR2QQybQrQQoF!4__0WlFWDMVKFUlFU4FT8MSHFRWFR5FR8Q!6__0XBQWcQVhQUjMTsFSwFS7M!___0!l__0", "" },
		{ 44, 11, "!___0!___0!___0!U__0c1ocDoc6oc4RbydbdRb9o!7__0c7RcHocTRcaRcCob-RbdRb2RaeRaVRaPRaKR!4__0bfBbaBbgBbMBaOBZOBZSTZ4yYuTZIdZGda0RZ_Ra4R!2__0ZhBZaBZ8BXoBWsBVeBVCdVlTVnyWryXQBY7BZKdZpRaLR__0__0", "" },
		{ 44, 12, "ZhBZaBZ8BXoBWsBVeBVCdVlTVnyWryXQBY7BZKdZpRaLR__0__0XATWiTVMBTzBSiBRRiQjiR8dRldTNdUqdWXdXpTZ7dZvRaLt__0TSySITQedOABMv6Lj1KxzMe6N4dOvBQfBTpBW-TYKdZGda4Ra3tOzTNeiKtKIlhH99Fx9FFzGZzIN6K5BMOiPjBTndXUdYYBZRBZqrKcTIEKFsnDunCHzBT1BX1CrzEI9G4zI4fMIdRMTV5BXtBZ7BZQdFk6Dw1CGzAiz97z8Rf8I19a1AszD4zFS1JuBOmBT4TVXyX_TY4yDo9CRzAmz92n7Vz6cz599709941B6zDs9HnlMrBRKTUPyWPyWGyCT9A-99A97On5y94L92i942n7C99V1C59GDzKhBP1dT4yURyUDyBa9A0n8P96qn5Zn3w92P93gn6j99DzAn9EY9IdiMwdQyTSEyRqyAon9In7rn6hn5Xn3Sz2F940n6K98ozAs9DonH3lKTTOUTPUyP0T9ff8ei7XK6Yf5I12r61w94896Nl8C9AHzCSnFbfILTMCTMyTMPT8PB7dT6iy5gM49b1xT2Id3r15-y7iT9dzBZzE7zGvdI_TLVyK_i79M6RF5SF3yM2VQ1wy2qy41d5Vy7GM8-6B0lC_fFRyHi8JayILi5bb4kb3fy2Ky1Md1KT2UQ3py57Q6yy8jTAHyCGyE8bFsbHQMGCy3zb31b2Cy!200026M3VM4rQ6bb8Oy9_TBZyDCbEPbFJME982Nb1yl!30001sT3ET4hF6Wb8N89UdA-TC2xD6bDNbC3b!50001jy3EF4kM6Oy8Hd9TYARdBQkBdMBJbAmb", "" },
		{ 44, 13, "!50001jy3EF4kM6Oy8Hd9TYARdBQkBdMBJbAmb!50001aQ38b4db60U7OS8D-9EbACTAPTA1y9TT1dc!40001ZQ2ub4Wb5qU6bd7A_7dy8Qy8xT8cT7jT1x1!40001aX1w83Qy4Fy50Q5wb6Rb6iy7Iy71y69y1w_!40001MV1NV1h82VT33Q4Wb58b5KQ5Xy5ay4oy2Cm!80001Rb2jb3tb43b4AQ47y3Wy2Jm!A0002IM2Xy2ey2fy2762Md!30001O81Td!90003zT3M83Mb3QF2_M2Xy2Ad1ac1Lc!700064y5gy5XM5Qy5CM41Q3ST1ti1Xc!70007uQ7kQ7LT7Ip6xd5sb4UF2WF1bh!7000AGb9_b9Jb8Py81S5w84XF2db1Lj!7000CcbCKbB0dA5Y8v86hQ4aF2ry!8000FvbEhbCnTAN-8-F6nb4eF2oy!8000JoMHXMEfFByM99Q6vb4pQ2sy!8000MRyJjTFqBCIM9Tb6ub4xb36Q!8000OFyLQTGwTCU89fb6vQ50F3DM1RM!7000", "" },
		{ 44, 14, "OFyLQTGwTCU89fb6vQ50F3DM1RM!7000OJTL8yGQyCMF9bb6sb4ry32y!8000O5yKUyG98CEQ9Xb6qb4hy2sT!8000LfTIkMEFbBIb8qb6Wb4R82fy!8000IfyG4MCPbA0b7db5ob4GM2bQ!8000FzFDeMAzb8cM6y85C83bF1qd1Lr!7000C4bB3b8cM75T5LM3pb2EB1kf1St1RX1NV!500097b84Q70y5aF3_y2Yy2Cf1sf1at1ZX1YX1VV!40006LM6Gy5S83yQ2Ud2CD1wh1cj1bX1ZV1XE1VV1OV1LV!20004cy4ay3lQ2Ly27f1sW1c41aX1YV1XE1VE1TX1SV1TV1UV1TV1SV2ry2zF1yT1v11qc1b41aV1YV1XV1VX1UX!21SV1UV1XE1YE1a81Wy1Yj1aj1at1ZE1YE1XV1VV1UX1SX!21RV1TV1UE!21WE1YE1ZE1ZE1XE1WV1VV1UE1TE!21RV1RE1SE1TV1TX1XE1XE1YE1YE1XE1WV1VV1UV1TE1SE1QV1QV1PE1PE1RE1RV1SX1YV1YE1XE1WV1VE1VE1UV1TV1SV1RV1QV1OX1NX1NX1PV1QX1QV1WV1VV1VV1UX1TE1SE1RV1RE1RE1QV1OV1NX1MX1MX1NV1OX1OX1UE1TV1TV1SV1RE1QE1QV1QV1PE1OE1ME1LE1KV1KV1LV1MX1MX", "" },
		{ 44, 24, "1WX1VV1UE1TV1SV1RV1QV1OE1NE1LE!60001YV1WV1VE1UE1TX1SV1RE1QE1OV1NV1LV!50001ZV1YV1XE1VE1UX1TX1SV1RV1QV1OV1NV1LV1KV!30001Zo1YX1YV1XV1WV1UE1SV1RX1RV1QV1OE1NV1MV!30001fc1XR!21XV1WE1UV1SV1RV1RV1QV1OE1NV1LV!20001q11ej1YX1YE1YV1XE1WE1UV1SV1SE1RE1QV1NV1MV!200026t1pN1hX1bX1aV1YV1XE1WE1UV1SE1SE1QV1NV1MX1LV0000002bC29C1p81jV1cV1ZV1YE1XV1VV1TE1SV1QX1OX1MX1LX0000003DU2h729U1m81fV1aV1ZE1YE1WX1VV1TV1RV1PX1NV1LV0000003cU3EU2f72371j81dE1aV1ZV1XV1WV1UV1SV1QV1OV1MV1KV0003l73NU2xU2L71yD1jX1eV1bV1ZV1WV1UE1SX1QX1PE1NE1LV1KE3s73VU35a2dU2EU1rC1jy1eX1aX1XV1VV1TV1RV1PE1NE1ME1LE3ta3YD3Aa2mD2J71u_1l11et1ZV1XV1WX1UV1SE1QV1NV1ME1MV3va3ba3ED2qD2MD1xW1pc1gc1Zy1XE1WX1UX1SV1QX1OV1MV1LX3-U3e73EC2p72JI1wh1mc1cK1ZV1XE1VV1TV1RE1PE1NE1MV1LV41C3dC3EU2hD2Fh1sc1g11bX1ZV1XV1VV1TE1RE1PE1NE1MV1LV3_D3cD39D2Ym29c1oc1dr1bV1YV1WX1UE1SE1QE1PV1NV1LV000", "" },
		{ 44, 25, "3_D3cD39D2Ym29c1oc1dr1bV1YV1WX1UE1SE1QE1PV1NV1LV0003_D3cD38D2L_1yc1ic1cZ1aE1XV1VX1TE1RE1PE1NV1LV0000003y73Y72_S27_1sc1i11br1YX1WE1UE1TV1QV1OV1MV1KV0000003lC3EC2U_1wW1mf1f81aX1XV1VE1UE1SE1QX1OX1MX1KV0000003CS2h_2DN1pJ1jX1dX1YV1WV1VE1TE1SE1QV1NV1ME1LE0000002JN2Ac1qK1gX1bV1YV1XV1VX1UE1SE1RE1OE1NE1ME!20001oc1nc1dy1YV1XV1XV1WV1UV1SE1RE1PE1NE1NE1KV!20001cy1cX1YE1YV1XV1XV1VE1TE1SV1QV1OE1NE1MV!30001YX1ZV1YV1YV1XV1VV1TE1TV1RV1QE1OE1NE1LV!30001VV1XX1XX1WE1VE1TE1TE1SE1RE1PE1NE1MX!40001VX1VV1VV1UE1TE1SV1SE1RE1PV1OV1NX1LV!40001VV1UE1UE1SE1SV1SV1QV1PV1OV1NV1MV!50001UE1TE1SE1RX1QX1QE1PE1OV1NV1MV1KV!50001SE1SE1RV1PV1OV1OE1NV1MV1MV!70001QE1QE1PE1OE1NV1MV!21LE!70001OE1OE1NE1MV1MV1KV!A0001MX1MX1MV1LV!C000", "" },
		{ 44, 35, "1UV1UV1TE1TE1SV1RV!21QE1PE1PE1QV1SV1TV1UV1VE1WE1WX1WX1VV1VE1UE1TV1SE1RE1QE1PE1PE1QV1TX1UV1WV1XV1YX1XE1XE1XV1XE1WE1VE1UE1SE1RV1QV1QV1RV1UE1VV1WE1XE1YE!21XE1YV1YV1XE1WE1VE1TV1SV1RV1TE1UE1VV1WV1XV1ZV1X41XZ1Xy1ZV1aE1ZE1WV1VE1RV1KV0000001LV1MV1LX1MX1Wt1wC1vK1qc1bN1aX1UX1QV1LE!70001V12KN2GN29f1bl1TV1OX!90001bc2Ch1_c1r11Ty1KV!B0002X_1sK1YK1LE!C0002gW1tN1Mr!D00026h1Tf!E0001sm!F0001lh!F0001bf!_000!2000", "" },
		{ 44, 36, "!X0001kh1z81cK1Tc!C0002OF2zT2UW1vK1bK!B0002zD3ZS3OW2lp2Nu22-!A0002om3qS4Cm3hp3GZ30-2Ky1Oy!800032_41S4Yu4ZS4H-3u-36-2C-!80003D44GZ4io4-o4Ur3_a3Fg2Lg!80003Y44NR51o5Bo4ao41r3N-29y!80004F44ro5Wo5Nr4nr4BY3Yx2Ub1ah!30001P11j81ug1qh4xt5No5fo5do52T4Rr3r-3Da2OK1Zh0000001dc1rl2VQ2ng2gg5OR5kR5vo5yo5zT5MT4a83rg3K-2Vy1ly1ny23B2RF3IM3ig3fp5oR61R68R69o6Go6Lo5o84ZF42s3W-2py2xT32g3UF45L4dL4jL64R6Jo6No6Mo6Ro6ao6hy5kb4z84Lb3ry3tP3-p4Ib4wQ5Pg5Xg6Oo6bo6do6go6rr6-x72x6o85sx5XL50M4vP54p5PM60L6Dg6LL6fR6rr6zo76r7Fo7Lr7R-77a6pL6Ps66s5vp69p6VL6rs71L72L70t79t7Hr7RY7aY7nJ7w-7fa7IL7Fs6xs6sp7Ag7KL7cL7Ys7Us", "" },
		{ 44, 37, "70t79t7Hr7RY7aY7nJ7w-7fa7IL7Fs6xs6sp7Ag7KL7cL7Ys7Us7KJ7TY7aS7gS7tD8CD8RU8Cg7ts7os7ks7os7wL81L87s80g7vg7Rr7Zr7gS7oU88D8QU8l78Yg8Ig8Ag84g89s8KL8Ts8Us8Dg84g7Wr7er7m783D8MU8o795U8sU8cg8Vg8Qs8VL8oL8zs8ss8as8Gg7da7lD80S8KS8dC94C9OC9B78w78pS8lg8_s9Hs9Hs92L8ks8Ps7mD7_U8IS8UC8oC9CS9US9SS9G79A799g9Og9Tg9Js94s8os8Ng8878KS8TC8e78v79F79XU9VD9TU9T79WU9Z-9Z-9Ls97s8ps8Mg8WS8bS8j78nU8z79JC9XU9WU9Z79d79d79fU9f-9O-99s8w-8cs__0__08pU8tU91C9IS9X79c79h79l79l79lU9jU9Zs9Ls99-8sx!3__090k9EI9Tk9a79f79iC9jC9j79iU9f79aU9O-9C-!6__09WU9b79d79fC9e79dD9aD!___0!e__0", "" },
		{ 44, 42, "!___0!___0!w__05zU5vU5wD5vU5wD5xU63D6DD6MD6YY6kY!5__05-a5wa5uD5sD5sU5tC5-U67D6GD6PD6bC6k76oD!3__05zD5vU5rU5pU5oC5oC5wC61U6BD6JD6SC6am6j76nD6qD__0__05x75q75n7!25kU5qD5xU6476C76JC6SD6ba6ha6ja6lD6mC5uU5m75i75gU5ga5hD5kD5qD5y76376BC6JU6RD6aa6ba6eD6f75oC5h75eU5dU5bD5bU5eC5kD5rU5z76576DD6Na6Va6Wa6WU6W7", "" },
		{ 44, 43, "5oC5h75eU5dU5bD5bU5eC5kD5rU5z76576DD6Na6Va6Wa6WU6W75hC5b75XD5WU5VC5V75YC5d75kD5sU5_768U6Ka6Ra6PD6O76O75V75O75J75KU5NU5N75R75T75aD5mD5w763U6ED6KD6HU6G76G75A752C4-74xD4wD4x74_a56D5ED5UD5hU5xD66D67765766C67C4p74gU4Y74W74UD4TD4Xa4iD4uU58U5O75hU5vU5v75uC5v75w74ND48D4273wU3tI3-a40D4CU4RC4lC51I5JD5ZU5c75b75eU5hD3qD3dU3TU3KU3KI3MI3S73i73x74GC4cI4wI5D75I75G75J75M73Oa38U2_D2u72uD2-a35D3Ek3W73u74ER4Wt4sY4xD4wU4wU4yY3072lU2e72YC2aC2eD2lU2vk3A73Y73uo49R4SY4XD4TU4UI4UJ2gD2NU2I72Bm28p2Ba2Lt2iR2rt37t3QJ3fD3wD43a40a3zU40I2MD1_D1q_1f11df1gN1o42KZ2gZ2mZ2_Z39J3JD3UD3VD3WU3U71_S1au1QZ0000001N81RX1iN2Mj2Wu2ZS2dk2nk30D33a33D2-U1Sf1L8!40001M81ef1mf1oW1tK1xC2FD2gD2eD2G7!80001Lt1K81O81Sr1ih27h22h1b_!C0001L41k11ac!Y000", "" },
		{ 45, 0, "!_000!40003pQ4Db4fb00059F5GM5Nb5Q85XR5M455o4wY4BK3113Rz3vz4XM4tb5Lb5jb65M6EF6LQ6ib6db6SF6Gp5pZ5eY5eU4yh4yz5iz5VF5xb6Jb6kb78M7GQ7db7-b7_i7hK7Jh6jh6Mh6Mh6Nh6Q96t965b6yb7Rb7nb8Jb8ubA0bAMbA7M9fh9618717k97i97c17i98Dn6-b7_b8Tb95b9ebB6bCVbCobClbBlMA_K9v194z9319219199Wn85b98b9sbAPbCIbELbFtbGMbGBbFObEMbCb6Bd1Bd1BgfBi9CYz9KbAIbC5bEQbGobIUbJfbKGbK6bJ9bIUbGVbEZBEYlElhE_zFYKBzbEMbGVbIybL9bN6bOKbOcbO7bNDbMMbKmbIlbI3bI0bIAbJ1bGHbIpbLAbO2bPpbRhbSnbShbSEbRPbQabP9bMwbM3bM3bMAbMZbL6bNibQJbSDbU4bVybWQbW2bVebUWbTVbSObQ5bOsbOybPGbPqbQQbSqbV6bWDbXpbYDbYKbYJbXvbW_bVubU_bTFbSBbRebS1bSEbVdbX_bZ1bZzba3ba8baIbaRba7QZ7QYFQXKQWNQVUbUcbUXQUhQY6QZ1MZXba9MaqMbFbbXbbUQb2Fa1FZ4FY8FXIMWTbVYbVAQVEM", "" },
		{ 45, 1, "Y6QZ1MZXba9MaqMbFbbXbbUQb2Fa1FZ4FY8FXIMWTbVYbVAQVEMYAFYSFYzMZaMaGQavQbWQbXMbNMaQFZWFYdFXpFXBMWNbVybVgQXRMXkFYMFYzFZsMadbbBMbUFb9FaMMZgFYtFYJFXnFXBQWoMWQMWVQX3FXlFYPMZKFaIM!8__0XCQWpMVYbWQMX6FXqQZ1M!B__0UZbVHbWXMXGQ!C__0TqMUUb!___0!___0!u__0", "" },
		{ 45, 10, "!___0!___0!M__0e7BdyB!D__0dyoduBdid!B__0daBdeodhodgddNt!A__0c-Rd4RcxdclBcTBcJB!A__0b_dbuTbnBbOBb0Bb1B!9__0bLRbBRaxyaVBaBBZQdZ4T!8__0agoaboaEyZnyZOdYaTXmTW2T!8__0a7RZtRZToZ7oYayXNyVLdTCd!7__0ZsRZeRZLRY-oYmoYCyWVTU3dQeB", "" },
		{ 45, 11, "!7__0ZsRZeRZLRY-oYmoYCyWVTU3dQeB!7__0ZNdZ7dYpRYYoYGoXNTUzTSKdNPB!7__0Z3dYiRY7RXhoWwTV9TS_BPgdKWB!6__0Z1RYetXxRX7TWGTVOTTFBRCBNATHiB!6__0YedXwRXDRWJTVETTddRXdOtTJqdFN1!6__0X-BX9dWMTV6TTdTRxTOyTM1BHPzDA9!6__0XZRWUdVFdTmBSHdPddN8BJW1FH9Bcz!6__0WnBVSBU9BSjBQUTNvBKqhHCzCu9Aq1!6__0W7TUUTT1TQnyOhTLylIK1EgzBx9A59!6__0VIBTZdRUBP9TM_iJpzGGzD1nBQnA7n!6__0UdBSKBQ1BNfiL69I39EL9CO9B4n9m9!6__0TyBRcBOnKLi9Iq1FdzCx9Bk9AWn9F1!6__0TJBQBzMx9JY9GbzDRzCH9BF9A118vh!6__0TKdQ36MazJ0zFVzD9hC9jB74AES9GW!6__0TRdQ8dMo6JCzFi9DW1CQfBNKAUC9cS!6__0TvBRkTODyKthHInEanDUnCOnBM9AV1!5__0W4iUbBSbTQCyMz6JhhGN1Ew9DpnConBz9", "" },
		{ 45, 12, "!5__0W4iUbBSbTQCyMz6JhhGN1Ew9DpnConBz9!3__0X-RXTRWadV7BTcdRYyPRTM-dJtTIOiGZ1F3hEu1a3t__0ZNoYfoYBdXmRXDRWHdUtdTQTRWTPqBNndLsTLUiJglJP1ZqrZjtZHoYooYQrY1RXURW_RW1dUpdTWdRnBQHBPPyO_TOYBNpiZQdZDRYwdYdBYLRXmoXHRWsRWiRW9dUwBUGBStdSeyScyS9dRnBY4yXnyXlTXkTXPdXCtX1RWwRWrRX5oWXdVvBVYdVGoV1oUhtUhRWGyVryVuyV9TUmBTWTTzBVCdVYdWTTWUdVZRVIoUvoTzBTdBUBRUDyTtTT1TSBTQ-TPndP7BQNTRSdT9yUTBV0oUloTyBSgBSMBTMBRqyRIBQPBOfdNGdLGnK0hKjyLllN8dOI1PABQudQwBR8BQnBPqTP0TOSdNTBKqBIqnGjnF69F86G5fHN6ISzJ01JpBKMBKWfKN9JziMPTLyiJufHV1F6fD9zCQnB-nBw9CSzCdzDO9E9zEM1ElzEhzEVzK_iJ81H7zEJfCKzAy9ABn9Tn9K99az9af9Qz9u99q99ez9tzAKzILiGgBEkdC1dAPi8mh7p16-f6WK6bh6df6Jf6316196R96X96hnGCyElyCkyArT9FF7q870r5QQ4tT4qy4ai4Df4AF43d4Fz4K14MnE98Cx8BMy9m88Ib76X5Mb3lQ37y2ny2XB2NF2Pb2Lb2HB2Hf2X1C3bBHbA788jb7O86D84Pb2dE2Tu2CN1oc1bc1Td1Uj1bf1hf1wfAmbA6Q91b7oM6lj5hd3-b2Td2111Xc!50001Nf", "" },
		{ 45, 13, "AmbA6Q91b7oM6lj5hd3-b2Td2111Xc!50001Nf9TT8iT7gy6oy5ky4fy2tQ25h1cf!70007jT6xT67y5Vy4Uy3My20d1kf!800069y5Oy4wT44M38M25F1ej1MK!80004oy4AT3OT2DQ1TQ1SX!A0003Wy2nT1lT!D0002761sB!_000!_000!u000", "" },
		{ 45, 14, "!M0001T4!E0001zM2IN1ch!C0001y12pM3872VW1yK1nh1mm1kk1aT1Kd!50001n12ZT3eQ3p73RS2uN2iW2eI2hS2f-2TY2Od2P-2Rm0000001h12Jp32a3mC3_U3fU3SC3WC3U73GU3HU3AF3Xb3Wb3YY0000001gf2IW2ZI3AI3QU3973EC3MC3OU3RC3p847b4db4k84V_0000001bc29N2SC2fI2u72xC30m33U3BC3fm44F4wb5eQ5im5Qm0000001ON1yf22S2DC2KK2J72LW2OW2SU2zm3RC3ax4EQ4hT4lM1SV1SV1VX1dN1bN1aZ1al1dj1fW1i11km2Cm2lI2y737U3Bx3Bx1YE1aV1aV1aE!31aV1ZV1YE1WV1bN25f2LS2S72OC2KI1WE1XV1YV1YE1ZE1ZE!21ZV1aX1aE1XV1cK1qK1mC1dU1cY1TX1VX1WV1WV1XE1XE1XV1XV1XX1YX1aV1ZV1X81XZ1WX1aE1bV1SX1TX1UX!31VV1VX1VX1WX1XV1XV1YV1YV1YE1aV1aV1QV1RX1RX1TX!31TV1UV1VV1WV1XE1XE!31YE1OX1PX1QX1RX1RV1RV1SE1RE1SE1TE1UV1UV1VE1WE1VV1WV1WE1MX1NX1OX1PX!21PV1PX1QV1RV1SV1TE1TE!31UV", "" },
		{ 45, 35, "1WE!21XV1YE!21XE1XV1YE1ZV1bV1gE1gM1hw1ph1bf1YX1YV1XV1XV!21XE1WX1WV1XV1a81fy1qF1zw2Fw2Kh2741YE1ZX1ZX1Yj1aK1Xj1Wj1W41Wd1ZN1jc1uh2Pv2YL2jv2tT3DM1ZV1c81gK1uf1v11vc1tc1rp1sL1uP1-12CT3Gv3eF3qM4CT4RT1Wt1r122c2Ep2Kp2Kl2Kg2LL2Lw2Nv2RM3JT3wL4FL4XL4nL50v1V123c2GK2pL2yL3DT3AT37T3B83Mb3dQ4PT4IL4bs4YL4pv51F1bc2GK2pL3OL3md4IT4QT4Wy4by4c84pM50w4hL4ds4aL4pF53F00020p2iL3FL3xs4YL4mL4zs5Rs5XL5Qv4iF4Vs4Ss46M4NQ4hQ0001YP2Fs2yL3dL4Cw4JT4WT4dy4hv4dF4Ov41w3NQ2WQ2Tb2eb0000001if2Ph2gy34y37B38T3KF3MQ3JQ30M30s2MQ1jN1Xc!30001gc1uf1zT20P1-g1_824y1_F20P1zP1a41M1!60001PX1SV1TV1TV1PV1QF1QF1QX!_000!O000", "" },
		{ 45, 36, "!_000!_000!O0001qh1lW1df!D0002gg2cp2Yp2Dh1hK!B0003fp3aP3Rg33p2bP22P1lp1ef1PW1Qh1Tf!50004jL4ig4Nd40p3Sp2zP2kg2el2UP2Gp27K1u1!40005Xg5eL5Us4-P4Up3uP3hP3eP3Pw3Bs2xs2gL20T1Yl1Sj1Ty1Qi6LL6Mw6Dw5ug5PP4vP4jP4ip4Ob3nQ3WL3JL33L2ZB2ZQ2ei2g972L73L6ww6gL6Ms5qg5nP5oP5Zy4zy4JL3ws3iL3ZL3lL3uP3_l7Us7Vs7PL77w6-L6cL6UL6TL6Ns5xp5H64lp4RL4LL4RL4aL4iL", "" },
		{ 45, 37, "7Us7Vs7PL77w6-L6cL6UL6TL6Ns5xp5H64lp4RL4LL4RL4aL4iL7vg7ns7hL7aL7PL7JL77L72L6yL6bs69P5cp5DP56L51L53L56L84g7zs7os7jL7fs7aL7VL7RL7JL7As6os6Ws64g5qg5mL5lL5kL8Gg87s7xs7mL7jL7gL7hL7fL7cL7SL7Js73s6rs6gs6Us6SL6PL8Ps8CL81L7sL7nL7rs7zL7zL7uL7bL7SL7Gs71g6yw6ws6oL6nL8Ng8DL85L7wL7us88s8FL8GL8EL7rw7cL7PL7Ds76w79w73L6wL8Mg8BL86L81s8Cs8Ss8YL8YL8WL88L7lL7ZL7NL7FL7KL7KL7BL8cs8Gs8Cs8Fs8TL8fL8gs8ds8cL8HL7wL7nL7bw7TL7XL7Ww7QL8sx8aa8Ts8Vs8fs8qL8sL8nL8hL8Mw83L7xL7pL7iL7mL7iL7ZL9C-8vx8q-8os8ys90L8ww8pL8jL8SL89L81s7yg7us7qs7gs7as!2__0!296L90w8sL8jL8UL8GL86L7zs7us7ls7fs7eL!6__08uL8iL8Ts8HL87L7-L7qs7eL7ZL7TL!8__08SL8GL84L7vs7jL7VL7PL7HL!___0!3__0", "" },
		{ 45, 42, "!___0!a__08cr!E__08dt8PC!D__08YC8OU8D7!C__08Q78MU8BU7y7!A__08D78I78F78BU7u77c7!9__082D85789C8677zD7iD7QD!8__07qI7-D80D81U7vD7nD7XD7ED!7__07c77n77x77yU7rD7jU7ZU7HD6_U!6__07R77b77l77uU7nD7fD7SU7FU6_D6o76mC6pU6t76t771a75U7F77R77W77e77jU7bD7MD78a6yD6gU6R76f76f76iD6l76tU74U7F77RU7Z77Y77YU7ID74D6nU6XU6J766U6W76X76cI6fI6m771U79D7LD7UU7QU7IU72D6hD6P768U5r75g7", "" },
		{ 45, 43, "6W76X76cI6fI6m771U79D7LD7UU7QU7IU72D6hD6P768U5r75g76O76P76VI6bC6k76zU71U78D7IU7CU71U6iD6Ia5_75hU5O75C76G76HC6PC6X76i76uU6zU70U73U6xU6mU6MU5-D5d75H74zU4iU67C6876KJ6TY6fY6rJ6sY6va6sU6hC6TC62C5aC5FI4u74SD4AD5w75xU6776LJ6VY6jY6mY6kY6ck6Rk67C5gC5DC4r74OD3xD3bU5hD5ia5sD67u6Gt6RR6YR6aY6SJ6ED5t75PI4s74O73xU3WD3AD5M75RU5YY5st62R6BR6Io6NR6JJ5_a5gD59U4cU49D3iD3JD2uU4yY4_Y59o5Qo5lo5to6BR6ER65R5pR5Xt4_C4S740D3X730U2eC4UJ4YY4ir4vo5Fo5bo5qR69R5yo5ko5QJ4oC4F73nC3IC2sU2QC40I45J4GJ4Tt4nR5AR5XR5uR5mR5YR5Er4hY49S3gI38I2bC2BC3U73cD3zC48u4SR4rR5Co5aR5SR5SR56Y4aJ45u3ZI2sm2II1uf2-U38D3VD3pU47o4Xo4vo5IR5KR5Ko50r4Sr3_J3LI2eI22h1bc2G72Zm32U3Ka3jR41R4Lo4jo4yo52o4pr4IY3tU3FI2bC1_h1Sc1b_1o_2Jm2xk3Fo3ao3ro47o4Ro4do4cr4BD3mD38I2aC1-c1Nc0001Lh1om2MU2or38R3PR3gR3xo47o4DJ3qU3aD3272T71uc1Lc0000001Wc1xW2LY2it2zt3DR3Tt3ht3kY3fa3ZD2yU2QU1qf1L1!20001gc1w42Jt2Yt2lr2_k3DI3SC3Z73LU2pD2IU1qh1Mc", "" },
		{ 45, 44, "!20001gc1w42Jt2Yt2lr2_k3DI3SC3Z73LU2pD2IU1qh1Mc!20001Pc1bh1vt27t2Jt2WJ2pC2-C3FC3972i72G71oK1Pc!40001V41jN1xf29f2a72lU2v72-I2bI2CI1oK1Sc!50001O41cc1q12N_2aU2eU2jC2RC25D1kf1Qc!70001Uh1_h2O72QU2RU2Ca1r_1Yf!80001LX1Zj21121N21U1rm1Uf!A0001RX1gj1ij1jr1Vd!C0001MV1QV1QV!_000!_000!S000", "" },
		{ 46, 0, "!_000!30003vz!20005Am58_57_56k5Eb5QQ5kb67b!30007b95iz6Bh6Ch6Jz6B965N64_63k6AQ6SM6qb7Eb7hb7zb8Md8dz8mz6t97H17M17U17NK7Kh7Fn7Bn7Gz7Vl7tb8Kb8nQ9AM9af9n99yd8Dn8Zz8e98n18oQ8tz8kn8dn8e98tz9Kb9hM9pFACKAozB2yBIb9Wn9siA2iA6FAEbAN9ADnA79A31AJiAdMAfMAmyBRdC7lCVfClBCYzCSQC1bC0bC0bBnSBcmBNmBCSBEQBSbBXbCEbD4yDx9EJ1EjQFYKFVbEWbE5bDVbCtQCZ8CKkCCSCAxCJbCybE0QEt1FzzGJMGrMJ1bIrbHpbG_bFbbEBbDpbDZbDKQDIQDpbEtbFxlGqnH-zIvzJv9MZbMBbLObKKbJWbI7bHXbH8bGtbGubHTbIabJYzKgnLX9MXnNZ9PqbPibOobNmbM-bM2bLUbKxbKybKwbLIbMCQNDyO2MP4BQ56QoySEbSMbSLbRmbRIbQXbPObP0bOxbPDbPZbQ9bQSbRJbRPFSPdSa8UhQUeMU8FToFTgbTNbTfbSlbSwbTGQTcQTnQT_QU8bU5bUC8UI8VEMVJbU_MUbFUfMUYbUxQVIMVFFVEFVGbV6QUuFUvFUuQUwMVAF", "" },
		{ 46, 1, "VEMVJbU_MUbFUfMUYbUxQVIMVFFVEFVGbV6QUuFUvFUuQUwMVAFVgQVjbVdbVMMVSMVWMVTFVQFVUFVaFVdMVZMVTMVUFVZFVdFVfFWQMW8QW0FVtFVqQVoMVrFVpFVsFW0FW5FV_FW3FW9FWBFWFFWAFWpMWVMWKQWBFW7FW7F!3__0WXFWdFWnFWpFWqFWoFWkF!___0!___0!___0!S__0", "" },
		{ 46, 8, "!___0!___0!___0!A__0c0b!E__0chbbSb!D__0cFFc5baqb!C__0bHMb_MbNbZwb!C__0aybbhba9bYSb!B__0ZnMaWbatbZCbXFb", "" },
		{ 46, 9, "!B__0ZnMaWbatbZCbXFb!B__0ZUMa7Ma5bY7bVsb!A__0YgbZQMZrFZHQX5bUHb!A__0YdbZNMZiFZKQWcbT2b!A__0YcbZCMZXFZFQVybSEb!A__0YdbZ6MZBFZHMV_bRkb!A__0YXMY_QZ4bZ7MVgFRDT!A__0YXFYuQYtQYpMW8TRQK!A__0YgFYpdYhoYZyWSTSQd!A__0YqFYxdYkZYbRX1BTHy!A__0YzFZ5dYsBYftX7BTrd!A__0ZJoZFRYzBYkBXGBUJd!A__0ZloZhRZ7RYlBXfBV9d!A__0a3BZ_BZORYsRXkBVXd!A__0aABa8BZRoYpoXkdVoT!B__0aFtZboYuoX-dWHT!B__0aMRZrRZAoY9BWpd", "" },
		{ 46, 10, "!B__0aMRZrRZAoY9BWpd!B__0aPRZwRZSRYLdWzd!C__0ZxRZSRYidXKy!C__0a4RZSRYodXid!D__0ZeRYvRXrR!D__0ZgRYvoY6o!3__0dDdd0RcrRcgocKrbwdbWRb2Rabda1R__0YnoX_o__0dzBdYRdARczdckocYRcMtbyrbcdbBRahdaCdZhRZAoYUoXqRdyBdhtdJRcxRchocQRcFtc3RbiRbJRarRaNdZpdZKRYsoYBoXkRdiddTRd2ocjRcXBcLBcCobsRbXRbBRajRa7RZZRZ2RYYRY3dXbRdNtd2tcotcedcRBc9BbnBbCBadBaMdZkBZKBYptYmRYLRXvRXUocJBb_BbttboBbcBbERahBZxBZKBYdTY5BXkBY3RYQRY9dY1dXjRb1Ba-dazyardaNtZtRZIdYYBXpyWyTWaBW-RXORXjRY0dXxBXrBZ4TXqyXoyWUdVyBUidUdTTydTiTTwTTbTSzTTUTUPBUWdVQdVSBW2TUjyTXTS2dR0BPldOsdNzdNSBNiTNfyNNTO5yPNyQSiRUTSOdTCdR7TPedMp1Kr1Jx1J1fHxKHRKHthI4hHohIb1Jz9L8zL_lN1iQeBO8iK7nGfnErzEAzD5zD0zC_zCmzCw1Ct1DJ9Eh9Fs9GnfHQ6", "" },
		{ 46, 11, "QeBO8iK7nGfnErzEAzD5zD0zC_zCmzCw1Ct1DJ9Eh9Fs9GnfHQ6NPBJ5nFJnBj9ASz9Uz9418q18j98Z98Tz8o99K99s9AT9BYzCW1KWBFozCO99c18bz7bz7I16-16_970n6_97717W97_98i98yn9fzHiBDF19pz7uz6j95mz5Th5Ch55z5Dz5L95cz5rz6In6vf7517EzFN1BRz8m97Ez5sz4nj4kZ3M93Bz3Ez3R93on46n4o95nh5_j5whDA9ALn8C96oz58z49K2b9!20001W91tn2L92-94Uz4Y14KzBcz9Yn7u969z4Y12x11Wf!40001lc2Bz3Kz3Gf2_zAq18xn7qz6114Mf2Zf1MB!50001Zc25z1_z1onA598vK7Yh5rf4Bf2Tf1Nd!9000A7n8qf7Qf5pf49f2Xf!A0009m98Qz70z5fz4692b9!A0009F17tz6d15Vz3-n2T9!A0008vh7mf6Z15Kz3oz2Gz!A0009GW8I_78f5u14b12sf1Y11O1!80009cS8j_7rK6kf5h14A12mz1xf1Uf!7000AV19d98zn7V96Vp5VK3uz2Mz1gc!7000Bz9B59AMn8pn7195rN4012Iz1hc!7000", "" },
		{ 46, 12, "Bz9B59AMn8pn7195rN4012Iz1hc!7000Eu1DtzCSf9kz8796Vz4l92y91s11M1!6000JP1Hn9Fu1Cd18uz7895o94B92l11f1!6000NpiLklJTKGI1CC182z6Xn5In3s92bz1Ph!5000RnBOidL4dIefEpzAj17vn6gn5893an2Qn1Kh!4000UhRTOdP3dKnBH59DY9AC980n6T94t93R92Iz!4000UBRTFBRaBOOdKLdGSzCj99t97Jz5gz4I93D127z!3000TMBSbBQiBNs6MLfJN1Fk9CD991z6Bz55h44f2_z20z!2000PqTNtTKx6KJ1IenH99EjnCfz8yz6fz5Bh4Fm3GW2Kh1Nf000000JziIC6HO1GczFHzEf1CanBVz8nz76z5Vn4HW3I_2K_1Nh000000EVzEPzDizD2zCizCCzB89A398cn6a15cz4Iz3JN2DK!2000AKzAWz9wz9mz9T99Hz8Sn7vn6V95iW4lz3jz2i11cK!20006hn6u96iz6b96Wz6Xz6L95yn5Hf4eh3wz2yz1y11O8!20004Mn4P94I94J94Jz4Kz4293zn3bn3L12lz1vf1Sy!30002X12Rz2Kz2J92J92Nz2M92L92E127f1fl1QV!40001wf1tf1kf1b11Pc1Sc1bc1cf1Yc1P41PV!50001Nf!F000", "" },
		{ 46, 13, "1Nf!_000!_000!_000!O0001Nc!90001dc1lc1vc1jc1lc1pc1oc!70001aW1yW2Lm2YW2hh2QW2Hd2OB2Gi1jf!30001fc1yh2C_2YW2uI38C3Im3c_3ZM3sy3py3Qy2cd1vh0000001p12Q12mp34_3QI3gS3tS4DS4Y-5Ax5IT51y4Zy3l82yy", "" },
		{ 46, 14, "0000001p12Q12mp34_3QI3gS3tS4DS4Y-5Ax5IT51y4Zy3l82yy0000001Lf29f2Ui30d3A_31_3Ed3pa4UM62-6HU6AT5hb4yb4Bb!20001af1of1zB24_1__2FT3984Ob67Q7D-7Sy73Q6Jb5Zb!20001Mh!30001hT2uS3sM5Tb6-a7V888k7id6xy2Rm2F_1oW1jf!30001zS2ym3w74tM6Wx7KQ8aa8RC8HU3YY38m2k72M71zF1Vd0000001m-2p-3o-4u-5t87Mb8yx8nJ8em4V_43W3d_3DC2uI2a-2Ly2SF27d25d2Oy46y5UT70y8qr8v_9OW5Qm4-S4NT3va3UD3FF3OY3TJ37t2ku2cr3jy5Er6mb8e89cCAFm4lM4Ab3lx3uD3gx4CM4GT4Gt3qR3OZ39Y48d5O46mb8kM9uDAgM3Bx3Na3gD3vD42F5AM5LF50r4YR45R3jt4V45Y46mb8lFA4aAoU2KI2ZC2wU3Ka3Zx4Fy4RM4VF44y3ny3hR3zd51y6GF7n89YxAMk1cY1p_28_2Z72ka2zy39y38837o37o36t3Mt3ky52b6XM8KQ9xD1bV1b81jK22h2B72EW2GZ2Qr2QR2O42Uf2aS33Y42y5QF6x899-1aV1aV1ZX1d41kh1m11jf1i41mj1sf1wc1yh2Jd3Ly4dM6Ab7g81YE1YX1YV1YE1Xy1Wy1Wy1XX1V81TZ1Pj1PN1Zy2hM3zM51T6by1WE1WV1XE1YE1YE!21XV1XX1VV1RX1RV1Xh21839b41Q5ET1UV1VV1WE!41XV1XX1YV1XV1bE1dl1_f2Pd3JF4By", "" },
		{ 46, 15, "1UV1VV1WE!41XV1XX1YV1XV1bE1dl1_f2Pd3JF4By1SV1TV1UE1VV1VX!21VV1WE1XE1YV1aV1by1of25c2H635T1QV1QV1SV1TV1TX1TX1TV1TX1UE1VE1XV1ZV1ZX1aK1pc1_c2B61OV1PV1PV1RV1RV1RE1SV1SX1TX1UE1VX1XX1YV1ZX1Z41if1vf1MV1NE1OV1OV1PV1PV1QV1RV1SX1SV1UX1WX1XX1YV1ZX1Zy1dh0001LV1ME1NX1NX1OX1PV1PE1RV1SV1SE1UE1VV1WV1YX1YX1ZX!20001LV1LV1MV1NX1OV1PV1RV1SE1TE1TE1VV1WV1WV1XV!40001LE1MV1NV1OV1QV1RE1RE1SV1TE1UE1UE1VE!50001KE1MV1NE1OV1PV1PV1QV1RV1SE1SV1TE!70001LV1MV1NV1NV1OV1PV1QE1QV1RV!80001KV1LV1LX1MX1NV1OV1PV1PE!C0001LV1MV1NV1OV!E0001LE1ME!F0001KE!o000", "" },
		{ 46, 35, "1bf1RB1Q41SN!C0002742Fb21y1yf1Sf!B0003DM3UM30M2QN1tc!B0004RT4883W82ny20B1Nf!A00050v4MF3iF2y82EF1Wy!A00051F4VF3ly2wy2Cy1Th!90001ld53F4a83my2uT21h!80001Zc1nB3Qy4hQ47y2td2Dh1SK!70001Rh1yB3VT5Id2eb2Ry1lh1bh!800028T3Uy4rg5ag!C0002Ly3nQ5aP66s!B0001M82SQ4nb6Dg5_L!B0001RF3b86Dw63s5yL!A0001Mb3JF5yT66w5zL5yL!70001QQ1Kb1ib3cb5kv63w5-L5zs5yL!60001xb3U83jM49Q5zv63L5zw5yL5yw5yw!50001Sb3ab5Nv5nw5ow5xL5zL5yL!25yw!50001rM42b5pw5yw5xL5-L5yg!25yL5yw", "V2116bHT3316OOS4216SOU421625Q5126POR5116cHS53167bV5117TOP6116aHR621655T6116sOU6119kHV611B1HO7116bHP7126NbQ7226j5S7117j5T7119THU711B5HV711AdHM8217THO8136C5S811C8HT811A4HU8117_OV8116TbM9116eHN9136J5P9116b5Q9216t5S9117L5T931645LA136ZOMA126AbPA146H5QA116s5RA416L5VA13665KB136YOOB116bqQB216M5SB11715TB216cqMC226pqOC116B5QC316g5TC116uqUC126A5JD146ZOLD136o5OD116e5QD316n5TD11685VD1179OIE126XOKE136pqME126s5NE226Q5PE126uqQE116bqRE136D5SE216eOUE1179OVE117kOQF116x5SF116U5TF127GOUF116r5VF117QOHG116gHIG126IbLG516b5QG126A5SG117DOUG117POVG126p5GH116gHHH116LOJH416J5NH316UqRH1176OSH217aOUH1176OGI117CHHI156Y5II246q5KI136VvLI226D5NI216o5PI12695QI116nORI217fHTI216q5VI12785GJ116wONJ236I5QJ217GOSJ117pHTJ2174bFK146aHGK146A5LK136d5MK146p5PK137GOQK147nHRK1579bSK216t5UK217pHKL166K5SL31705VL117fOIM116q5JM126P5NM126A5OM116nOSM127VOTM117sOUM127aOVM14775HN216O5LN116s5ON167QOPN117qOTN11775EO316TOHO31605LO116YqMO216I5PO217TOSO217iHUO127B5EP166VOFP11675GP226sqIP216J5LP22615NP116g5PP117nOQP117CORP216y5TP137QOFQ136Z5IQ226Y5NQ1271OPQ147POQQ116p5RQ247gOUQ126x5VQ117hbGR236jqKR3169qQR137EbVR1282OIS126M5JS326qqNS127aOTS21765FT126mqMT136qOOT117lOTT237SOVT118THDU127NHHU117xOIU118pHKU226gONU61745VU127p5EV116YbIV119SHNV316v5QV317ZO" },
		{ 46, 36, "!50001rM42b5pw5yw5xL5-L5yg!25yL5yw!500021y3tQ5OL61L62L5ys!25yL5yw5yw!50002N843M5BL5zL60L!35yL5yw5yL!50002eb4Fb5cL5sL!25yL5ys!25yL!40001sM3Ob4zF5kL5xL5yL5yL5ys5ys!25yL!40002iM4JM5DL5vL!65yL5yw!300022y3YF4cL5KL5-L5yL5yw5yw!45yL!30002Pb3nF4ZL5NL5_s5zL5yw!55yL!30002PM3jy4gL5VL60s5zs!65yL!20001kF36F4MT5Ag5ss60L5zL5ys!25yL5yw5yL5yL0000001Sf2PF3gT4tT5kL60L5-L5zL5ys5ys5yL5yw5yw5yL5yL0000001v12nB3wB51d5pw5-w5yw5yw!25ys5yL5yL5yw5yw0000001sd2oB3xd57T5sw5xw5xw5xL5yL5ys5ys5yL5yL5yw5yw1Qi1Yn2Mz3Bl4Dl5IB5sw5ww5xL5zL5ys5yL5yw5yL5yw5yL5ys2g92v93ap3-K4u65ay5sF5-y5-L5-L5zs5yL!35yw5yL3_l4Fp4WL4qT5CF5ZF5pF61y62L61L5_L5zL!35yL5ys4iL4rw50w56w5Qy5hv5wF65w67s65s61L5_w5zs!25yL5ys", "E0236BbH011AgHI011ABHK0116zqM0116yON0217mOP011705Q0317ZOT0237GOV01388OG1117_OH112BPHI112AqHN1417HOR1237iOG2117OOK2226eqN2117LOO2217XOQ2127BOE3136bHF32269QH3117rOI3119pHN32175bP3127GOT3117qHU3126-5V3127ebH4126TqI4119SHJ4117UOK4136a5N4217LOQ4116v5R4127IOS4127XOT411785F5216oOL5156uqN5116sOO5217gOQ5117GOT5217cOV5126-5F6146aOG6115_5O6616w5U611725G7126WqH7416kqM7146mqO7126xOP7127iOQ7216y5S7226pqU7137hOV7127JOH8316gqQ8147ROR8127DOH9316u5N9116b5P9117JOS9116p5T91276bV9127oOGA116zHIA326r5PA116sORA117sHSA117AbUA117LOGB117cHNB216h5RB317UOUB116r5VB117TOGC316kHMC11AmHNC118xOOC117E5RC126z5SC227gHUC1178OVC126p5HD116fHLD11AFHMD12B9HND11AEHOD118OOPD136b5UD117QOIE126gHLE1193HNE11AqHQE146cqSE156pOTE117KOUE136z5VE117GOJF126gHMF119rHTF116qOVF117dHOG116uqRG166r5VG117KOKH126fHMH216rqTH136gqVH116sOLI216dOOI216xqUI116y5LJ116gHNJ216evQJ166dqMK116kHPK126rqSK126l5ML217PHVL116XvNM117AHOM116fHRM136nqPN116gHTN326cqSP316eHTQ216gHVR116fH" },
		{ 46, 37, "4iL4rw50w56w5Qy5hv5wF65w67s65s61L5_w5zs!25yL5ys56L5Cw5Gw5Mw5cw5sw60w6Aw6FL6Bs66L61L5_s5-s!25yL5kL5ew5cw5iw5ww60L68L6Gw6KL6IL6CL65L62g60s5-L5zL5ys6PL6Kw6BL64L66L6AL6Gw6Kw6OL6OL6KL6CL68L64L60L5-L__06nL6gs6Ss6Hs6HL6JL6ML6PL6SL6TL6SL6LL6CL69w66w61s__06wL6rL6fs6Rs6RL6UL6WL6YL6as6es6dL6WL6OL6GL6Aw__0__07BL6_L6qL6eL6bL6eL6iL6ms6ps6tL6pL6gL6XL6QL!2__07QL7FL74s6uL6sw6uw6yL71s73s73L6-L6rL6hL6XL!2__07ZL7UL7IL77w77v79v7CL7GL7GL7EL79L6_L6oL!3__07as7Zw7Tw7Jw7DF7Cv7GL7LL7Nw7Kw7Gw!5__07eL7ZL7UL7Pw7Mv7Iv7Iw7Nw7SL7PL!6__07TL7NL7IL7Fw7Dw7Aw7AF7FF!8__07HL7BL78L76L73w!___0!F__0", "" },
		{ 46, 41, "!___0!___0!___0!e__08vC8vk8pU8fU8VU!8__08N78MU8RU8V78YC8UC8M789U!6__08JD86784781D82U8678EC8877yU7mD!4__08WD8HD83D7rD7nD7jU7kC7mD7sU7ja7Xa7JD", "" },
		{ 46, 42, "!4__08WD8HD83D7rD7nD7jU7kC7mD7sU7ja7Xa7JD!3__08T78CD7zD7o77eD7YD7Q77P77QD7PI7IU76a6y7!2__08WU8C77vU7kU7cU7OU7F77677377176yI6s76jD6fJ__0__08ZD8JU7z77jD7aD7LD78U6_U6q76mk6dY6YY6Rr6MY6DY__08cJ8MD86D7oU7YU7IU73U6tU6hU6XJ6Nt6Er68o61r5xY5mY8cr8PD89a7rD7ZC7GC71C6nU6Z76LD68o5zR5oR5jR5aR5Rr5Lr8PC8AD7ua7ZU7HC70C6kD6SD6Da5xa5lo5UR5NR5DR4_o4so4pY8D77zD7eD7KU71C6kD6QD69D5tC5bJ5Ho53o4rR4fR4PR4Nt4KY7y77cU7KU73U6mU6RD69D5sD5aC59t4mo4Xo4Ho45R3tR3qJ3mD7c77MI73I6mC6U76875rD5XD58k4fJ4Io3-o3lo3Zo3Qr3Ir3DY7QD79I6sI6XC6D75sD5WD5874bk4GJ3vR3eR3JR35r2yY2ua2qD7ED6yC6dC6GC5sU5VD5474Y749k3xk3bk3FY2ut2hJ2WS2R72N_6_U6mC6SC63C5d75874h74AD3uC3cC3Hk2wY2UD2I_22N1w71rf6o76c76HC5t75OI4sC4La3vU3dC3I72zJ2ZD2BD1th1Yh1PN0006R76GU5uD5WD52D4YU44D3dD3IU2zU2eU2D71mu1T4!200066U5tU5YU58D4iU4DU3ma3Na2_a2ja2PS1wh1To!30005g75RC58C4lC4JC3s73S734U2ra2Xa26h1af!4000", "" },
		{ 46, 43, "5g75RC58C4lC4JC3s73S734U2ra2Xa26h1af!40005C74tI4ZI4DC3rI3P739U2uU2ea2NS1tc1Q4!40004iU4NU44D3rU3RD36U2vD2iD2TD2411b11NX!40004AD3rD3d73S734U2gU2RD2HD24h1f11NN!50003bU3MU3BC3372h72DW23N1uN1cf1Kh!60003AD2x72rC2ZI20W1nf1ec1O1!80002uU2iC2KI1sm1WN1RZ!A0002eC2DN1oh1LN!C0002QC1_11Y1!D0002BC1mf!E0001uf1Rc!E0001bc!F0001Sc!F0001Nc!F0001Lc!F0001L1!F0001Mc!F000", "" },
		{ 47, 0, "!_000!30007b97mn7_984z81z7y97s9!30007h17cz7Tz7Kh0000008mz8-n9J99M19I19Hz9A991n8xn8sn8s19318_18fz8Vz8Dh7qz9ydACyAYTAd1Aa1Ac1AT9AMzAG1AA9AB9AR9AUzA519q19Q1911BIbBXbBqbB-6Bq1Bs1Bl9Bc1BXzBUnBZnBn9BqnBo9Ba1Bh9Bj1ClBCsbD3bDITDFzD4zD1zCuzCqnCpnCvnD3nDBnDJnE79Eq9EozEjQEsbEvbExdEm9Ec9EQzED9ECnECnEBzF21G19Gj9He9ILzIp9GrMH0bGqbGjdGTzGE9F_zFd9Fb9F_zG-1I41JK9KD9LJ9LyzMb9Jv9JvBJkbJaQIvhIM9I2nHy9IanJ6zKBzLLnMknNonOtKPWBQ4iNZ9Nc1NeyN7bMGQLfhLQ1LB1Ld1M7fNZnP2nQNzR8iRVBSBdShdQoyQlbQWbQ7bPKbOcbOHbO2bOCbP3FQcySRdTFTTodU8dUmrV1RSa8SebSVbSJbRybRBbQgbQRbQfbRXQSzyT_yUTTV3RVRRVWRVjoUI8UKQUJbU2QU6bTrQTHbSsbT1bTjQUoFV8MVUyVndV-dWDBWQyVAFV6FUtQUcMUYMUcMUhMUlMUuFVBFVTbVkQW1yWJdWTrWhdWoM", "" },
		{ 47, 1, "VAFV6FUtQUcMUYMUcMUhMUlMUuFVBFVTbVkQW1yWJdWTrWhdWoMVfFVbFVPMV7MV4FV0FV1FV3FVJFVdFVxMWGFWdyWqyWxyX4FXAMWAFW7FVvQVjMVdFVVFVVFVYFVqFW7FWNFWiFX0FX8FXJFXSFXXQWkF!4__0V_FW2FWLFWXFWkFX2MXFQXTMXcFXiQXhb!___0!___0!___0!S__0", "" },
		{ 47, 4, "!___0!___0!___0!R__0WfM!E__0WYFV_b!E__0VtQVOQ!D__0W5FVbFU-Q!D__0VxFVKMUaM", "" },
		{ 47, 5, "!D__0VxFVKMUaM!D__0VpMV2QUGF!C__0WIFVXMUgFTqQ!C__0WMbVVQUoMTjb!C__0X9bWLbVTQUYQ!C__0XrQXDbWObVLb!C__0YlbYCbXPQWWb!C__0ZkbZEbYCMXSM!C__0ajMaHbY-bY4M!C__0bZQbCba1bYrb!C__0c6Qc5Qa_bZob!C__0cbFckQbibaab!C__0cwFdHMcCbb2b!C__0cwMdEFcaFbSb!D__0d2FcSFbrM!D__0d7MciMc0Q!E__0cxFcLQ", "" },
		{ 47, 6, "!E__0cxFcLQ!E__0dKQcoQ!E__0d_Qd4Q!F__0crb!F__0cOb!n__0bmF!E__0bvFbXF!D__0c2FbgFbJM!C__0c7FbjFbNQbCb!B__0c7MbiFbJMb3MaqQ!B__0bXMb2MaRFaAFZVb!A__0bAFaoMaDMZdMZ7MY9b!A__0aNQZuMZ9QYdQXAbVMb!9__0Z5bY9bXPbVnbULbSibQeb!9__0WqbUqbT0bRNbPlbN-bLSb", "" },
		{ 47, 7, "!9__0WqbUqbT0bRNbPlbN-bLSb!9__0TabQCbOFbMdbKdbIdbGab!9__0PUbMSbJqbHsbGSbEebCIb!9__0M4bIabFRbD_bDCbBPbAqb!9__0IUbETbCOQBkMB5MAcb9vb!9__0FYbDBMCVFBzFBQFBJMAhb!9__0ESQDVQClMCLFBpFBoFBrQ!9__0F_bEmbE0bD4bCHQCGQCOQ!9__0IJbGnbFlbFbbEZbDBbD2b!9__0KmbJNbHpbHMbH7bFubESb!A__0MmbLKbKebK2bIdbH3b!A__0Q3bP0bO8bNSbLebJxb!B__0RabQhbPnbOSbMab!B__0TnbSWbRabQqbPMb!C__0U2QS_bSIbRPb!B__0UlFUSFToQTObSzb!9__0WJFVcFUuFUVFULMUAbUJb", "" },
		{ 47, 8, "!9__0WJFVcFUuFUVFULMUAbUJb!8__0XCMWSFVoFV3FUnFV3MV8bVpb!7__0Y8QXGMWXFVtFVBFVCbVaMWRFWqQ!6__0YpMX-QXCFWUFVuFVEFVMMWBFX0FXNQ!5__0ZLFYeMXvQX6MWQMVpQVIQVRQW0bWdbWub!4__0ZpFZ5FYOFXebWvFWFMVXFUjQUSbUjbUqbUZb!3__0aSFZVFYpFY6FXOMWhFVlQUwFT_QThbTLbSBbRFb!2__0atMa1MZCFYYFXsFX7MWAbVDQU6QSmbSTbPobO3bMbb!2__0aTFZdFYsFYAFXVMWabVcbUaQSrbRYbPabLwbJmbI9b__0__0atMa0FZCFYTFXpFX7FW1FUyMTXbRnbPrbM2bIRbG4bEVb__0bPQaNQZaFYfFXyFXQFWjFVeQUObScbPjbMebJBbFibDMbAnbc0bavbZuQZ0QYAMXSQWpQW5bUtbTUbRDbOBbKLbGgbDDbA7b7QbbSbaCbZBbYJbXCbWMbVgbV7bT_bSMbPzbMPbIhbF0bAzb7gb69QaqbZUbYUbXObWBbVBbUVbTJbRVbPAbNSbJubGQbCQb8Yb6LQ4ybZwbYJbXBbUubTgbRcbQFbPJbNhbMAbKBbGhbD6b9Sb6vQ5IQ2zbYSbWtbUdbS2bPkbNabMCbL8bJPbH_bGSbDnbAGb81b63b3Gb1fEXFbV7bSYbOybMfbIvbG_bFYbDobDObBLb9-b8ab6ib4ib2Ub1QE", "" },
		{ 47, 9, "XFbV7bSYbOybMfbIvbG_bFYbDobDObBLb9-b8ab6ib4ib2Ub1QEVsbSsbP2bLibHQbDTbBLb9-b9KQ91Q8Zb8Ab6sb5nb40b2fb000UHbQlbMobIMbDubAib9Gb8SM8MM7Ub6sb6Nb5Xb4Vb2zb1iQ000T2bO-bKKbG1bBSb9Ub8Ub7iM6pb5ub5Jb4hb3tb2mQ27M1bF000SEbNmbIyKEDbALb8-b7vb6jb5Fb4Mb3vb3Rb2ib2BM1qF1OF000RkbNBiHp9CqFA6b8ab7Nb68b4jb3Jb2pb2Ib1gQ1aF!2000RDTLs9GT9Bb69v68Kh71M5jb46T2Vi1r4!5000RQKLx9Gf9By99n98I16zf5gF3_z2Nn1V1!5000SQdNFhHQfCRzA298Hz6z95hz45z2Sz!6000THyOdiIyfDu9Ae98c17195mn46n2Q11Xf!5000TrdPRyKu6FR9B8n9617S15pz4C92Pz1pf1Nf!4000UJdQLdLkdG-9CMn9jz7uz63z4Dz2Oz1_11Zf!4000V9dR_BNjiIx9DyzAPn7p95rz45z2Tz2711m11MN!3000VXdSpTPZyKnlFt1Bqz8zf6Wz5193M12i122n1a11KZ!2000VoTTsTQgTMVyHsiDI1A717bz6Dn4r93z_3gf2tn1ez1Pf000000WHTUUdRbdN-TJNdF2KBmz8dz7Lz66z4_14r14R92b91j1000000WpdUxdSsdPPdLTdHEzDxnAhz9P18Hf6un6495T940z2Sz1Yc000", "" },
		{ 47, 10, "WpdUxdSsdPPdLTdHEzDxnAhz9P18Hf6un6495T940z2Sz1Yc000WzdVZdTKBQZdN8dJzKGNlD9fBg9Ab199n7Tn6Z95F94012p11bfXKyW3dUIBSKdPTBN1BKfdGwdEohDU9BYn9kn7e95zz4q93fz2OfXidWQdV8BTKdRkdPPBNvBLTBIyBH71EfzC399V96u95Kh4GK3BhXrRWsoVbyUPdT2dRwdQbTPCTNIdK-BH6zDb9APz7b95pn4KK3IjY6oX6oWDdVJBUlBTvdTQdSLTQgTO6BJHiFC1BR18R96en4rn3NhX_oXIBWQBW7RVXoUzoUWoThdS1TQ7dLnBHQlD2z9Uz7P95j93u9XqRXIdWcBWLdWEdVeoVHoUkrTDdRadNIKI39Cx99h17O95dz3t1XkRXEdWjdWSdWMdWFdVtoVVoUDdSjdNvBIgiDL69vz7O95c93r9XbRX4RWfRWUBWOdWGoW4RVhoUwRTUTOmdJ4dE66AQ17Uz5cz3qnXUoX1RWgtWVdWMoWCoW4RVpRV0RUFtPsTK0TEpfAxz7Zz5a93mzXjRXJRWyBWboWLoW9RVzoVpoVJBUXiQaTKjyFH9Atz7gz5Wz3k1XrBXYrXGdX0RWnRWSRW0RVgRVHRUttRYdLQTFv9Aq97lz5Wz3lfVSBVIdUvyUrdUvBUcBUEBTyBTwBTgBPsTKRBFQ9Ax97kz5Nz3jhSOdSwdS3yRwTSXdSZBSKBSVBRyBQJdLoTHATCiz9cz6nz4rz3dfN1iNtBOEiOndPKTPqdPmBPidNrdM2hIBfDd1Atz83z5ez4Un3J1HQ6I76Ix1Jy9KdBL7dL6BKRdJ1fHkzE7fB0z8Qz6a14kz3U125h", "" },
		{ 47, 11, "HQ6I76Ix1Jy9KdBL7dL6BKRdJ1fHkzE7fB0z8Qz6a14kz3U125hCW1DL1DtzEwnFinGK6GQ6G51Ei9DWzBJz8o973z5Iz3iz29f1f89fzAXzB1nBC9BTnCA9CT1COzBG9AI18B96y957z3pz2H91Ty1MV7Ez7h97-n86z8I98b98c98cz85z7H16A95393l92O9!20005wh5rz5tz5-96Dn6Sn6b96Y16595Uz4dz3f92Nn!30004Kz4D94E94H94M94R94X14S14Cz3vz33z27z1UB!30002_z2tn2un2yn2_930n2tz2dz2Wz2c91v91Py1LX!30001on1fn1dn1en1en1cn1Tz1Tc1Sc1O9!_000!_000!V000", "" },
		{ 47, 14, "2yy2Ej1th1g1!C0004Bb3Lb2ix2EU1fh!B0005Zb4ib3rb33F2J81jf!A0006xy62b50b45b37y2Bd1p11Mf!80008HU7QQ6Gb56b3xM2-b2Gl1qf!80008em8eF7Nb6Ab4Zb3p82t82Ff1c1!70009OW9eF8Tb7Eb5Vb4Ex3Lx2D61cc!7000AFmAe89UQ8BQ6YQ4gM3KQ27B1f1!7000AgMAvDA0d8pT70T56y3Ub20y1Yh!7000AoUAfUABk8rF70F5F83gb27M1Vy!7000AMkA9U9tD8Lb6dQ4nM3GM22_1SX!70009xD9nk9Yx7nF5vT4H839-21S1O8!700099-9Lk8y-7Ey5CT3dQ2WQ1Xj!80007g88dC8Bm6fy4VT2yF1xK!90006by7Ud6--6883wF2SK1Yc!90005ET5nT5lp5Sy3ny2G61Qf!90004By4b-4dd4UT34T28Z1Kh!9000", "" },
		{ 47, 15, "4By4b-4dd4UT34T28Z1Kh!900035T3Ny3Vy3MT2Lo1zt1MZ!90002B62Lr2Wr2Yj29N1kj1WX1MV!80001vf1z_25J1_f1dK1d81aV1QV1QE1PE!60001dh1jf1iW1al1bX1aV1ZE1UV1UE1UE!60001ZX1Zr1Z8!21ZV1XV1WV1WX1VV1PV!50001XV1YV1XX1XV1XE1WV1VE1VX1UX1TX1SE1MV1LE1KE!20001VE!21WV1VV1UE1TE1SV1RV1RV1RX1QE1OE1NE1KE0000001TE!21UX1TX1TE1RE1QE1QV1QV1PE1OE1NE1ME1KE0000001RV1SX1SX1SV1RV1RE1PE!21OE1NE1ME1LE!30001PE1QE1QV1QV1PE1OE1NE1ME1MV1MV1LE1KE!40001OV1OV1OX!21NE1ME1LE!8000!21ME1LV1LE1KE!A0001KE!_000!2000", "" },
		{ 47, 34, "!_000!20001NV!D0001LV1OV1RV!B0001KV1MV1PV1SV!B0001KV1OV1RV1SV!C0001NX!D0001LV1MX!P0001OX!E0001LX!_000!Y000", "CR3164OCS117CHDS116bOES117AHDT116HOET116oHCU117OHDU217DO8V316TOBV116nHCV1174ODV217LHFV216oHHV216MO" },
		{ 47, 35, "!s0001of20625T2FF24b1_b1mb!70001eb2Eb2mb34y3Dy3Py3Zv3pM3WQ1iQ1RX!30001ld2dy2zQ3ab40b4K84TT4Ms4Xg51s4zw3Ky2SQ29F1zQ1wb1sM3Qy4ST4cT4rM5HM5Wv5Ts5Ds5Js5dL5ML4nL45Q3lb3Lb3Hb2xF5Id60L5mL5cw5zw61w5zL5yL5ww60w5ss5Ts59L4xM4cb4Rb46b5ag68w65w61L5-L5xL5xL5yL5yw5yw5_L62L5oL5vL5qM5dQ5HQ66s62w60L60L5yL5xL!25yL5yw5yv60v61L63L64L61w5TT5_L5yL5zL5-L!35yL5ys5yw5yw5yv5zw5-L5_w5dw54w!25yL5ys5yL5yL5yw5yw!35yv5y85yy5tw5Lw4ow5yL!25ys!35yL5yw5yw5yv5yv5y85y85rw5cw58v!A5yL5yw5yy5yy5pw5dw5Qv5yw!65yL5ys5ys5yL5yL5yw5yL5yw5ov5Yv5yw!75yL!25ys!25yL5xw5dw5yw5yL5yL5yw5yw!35yL5ys5yL5yL5ys5yL5yL5xw5jw", "40516XH90516LOE041695I0126MbJ0516TO11117hO21516QO71236pq9121665B1216qqD124695F1126YqG1246D5J1316P5M111675N1246cOP1217LO02236TO22216D542316sq92156VqA216635B2116f5C216675I2526t5P2416W523136f533136E543346e5B315605F311655P3126d5Q3226D5S3216UO74216Q5F4136R5I411645J4316U5M4116y5S42165qU4116ZHV4156I5052162q75226n5D5126O5E5126b5G5226O5I5426d5M5516C5R5116n5S5116I5T52161q06127Cb162263536136f5M641625Q6117tbR611BFHS611AmHT61182HU614625472265567116-q77116e587216C5D7126p5E7116K5F741635J7326CqM731635P7216UqR7119-HS711CCHT711A4H081160518216Rq682167588116V598116nOA8317KOE8146s5F8317MOI8116a5M8215_5O8216V5Q82463qS8117OOT8116rb09216nq29416G569116r579137ZO891374599217cHB91178OC9117kHD9156_5F9417gOJ9217D5L9116ibM9416H5S92163qV9116Y50A316B53A116hb4A327XO9A117oHAA1176bBA126pQCA117AOFA117kHGA226_5IA517QONA1170OOA116R5PA11655SA11615TA216h5VA136F50B116451B116UO2B217RO9B216xOCB116p5FB116z5IB126vbJB117KOKB23775MB117M5NB137jOOB216yOSB116S5TB116xvUB126Gq0C116qO1C117CO2C127nH3C117U54C416-b8C117qH9C127VbAC327nbEC317mOHC117FOJC11705MC157lHOC327fORC116c5SC216G50D217SO3D217CO5D127VO6D117457D217ROED217J5GD217rHID117POJD117rORD1177OSD116gbTD11635UD216eO0E167eH1E3179O4E117iH6E317iH9E4270bDE227M5FE326y5IE117pHJE217WOLE137hONE21705PE417VOTE226oOVE126A51F216z53F137jO4F236w56F117SO7F117pO8F117OOIF217QOKF117qONF227fHPF116t5QF117DORF117nHSF126x51G127pH2G117256G317059G117ObAG617o5GG227rbIG117J5JG21705PG247dORG1274bTG227kOVG126_O2H167iH6H117G57H317mbAH118BOBH118iHCH317-OFH128VHIH2381HKH117V5LH21755NH117KOOH117sHSH117DO1I127WO3I217355I117YO6I117vb7I228IH9I1282bAI118XHBI158FOCI227vbEI128IOGI228COKI128RHLI137xOMI317C5RI127UOSI116s5TI2278OVI127qH3J117254J127lb5J127wb6J118kHAJ117_OFJ1184OMJ117m5NJ117S5OJ11785SJ137NO0K117kO1K1273O3K127lb6K1183O7K217m59K228aHCK21875EK428jHIK118COJK217m5MK11855NK217k5PK116w5QK217kOTK326_q0L117RO4L119eH5L11AOH6L117l57L228JOCL238dHIL168bHJL217-OLL238pHNL1185OOL157p5PL117T5QL12785RL117ZO0M116x51M117iO3M118db4M21CGH6M118db9M2184OEM268eOGM218BOJM248THNM118oHPM127u5RM1271OSM217gHUM117B5VM126u50N117Kb1N317qO4N11BoH5N1196O6N1187q7N518XOGN218a5NN118QOQN117kbSN217HOUN127pH0O117uO1O218aH3O317pb6O418eqAO119JOBO118gOCO1191ODO158e5GO119pHHO119POLO218L5NO117o5PO118kHQO118IHRO117S5SO126t5TO117RHVO127KO0P318EO3P618cH9P119POAP11CZqBP11995CP148dqGP21C5OLP268bHNP1185bPP317tbTP217BO0Q218LO2Q117r53Q128WH4Q418eH8Q218rOAQ258eqGQ268dqJQ248mONQ218SHPQ317l5SQ117B5TQ117VOUQ237pO0R118jH1R157u52R118HH4R118QH5R1181b6R428g5IR158dqNR118jHOR1287OPR127p5QR2186OSR157c5TR136u50S118EO2S418fHES218dqNS118LHQS218eH0T118XH2T418TH6T1197O7T318gqCT119-5DT11CvwET11C20FT118lqNT228aHPT128BHQT137rORT118hHUT137NOVT137fO0U127tb2U128AO3U318QH6U119s57U12AmO8U228dqCU11DFqDU11ONeEU12KA0FU12AWqJU118zqKU12BF5RU127lqTU127L53V118WH4V117l55V118T56V11AUOAV118dqBV1198qCV11H50DV11Q50JV119f5LV118t5MV11855NV317l5" },
		{ 47, 36, "5yw5yL5yL5yw5yw!35yL5ys5yL5yL5ys5yL5yL5xw5jw5yw5yL5yL5yw5yw!25yL5ys5ys!25yL5zL5zL5xL5nw!25yL5yw5yw5yL5yL!25ys5yL5yL5yw5zw5-w5zL5nL!25yL5yw5yw5yL!25ys5yL5yL5yw5yw5-w61L62L5tg5yL5yL5yw!25yL5ys!35yL5yw5yL5_L62L66L66L5yw5yL5yw5yL5yL5ys5yg!25yL5yw5yL5yL5-L67s6BL6AL5yL5yw5yw5yL5ys!75yL63L6Dg6CK60K!25yL5ys!25yL5xL5xL5yL5_w5-L65s5_h5694iz4Uz!35yL5yw5yL5xw5xL5_L64p61K5tf5J94Qn3a136f34z!25yL5yw__05yL5xw5_w66L5Hf4sz4R13kn2pz2bP26l251!35yL__0__05zL65L5bl4313X12p123z1mg1dP1Pf1Wc5yw5ys5yL!2__062L69g56z3L92Lc1jc!40005yw5yL5yL!3__06BP58l3k92G9!50005ys5yL5yL!4__053K3b12H1!50005yL5yL!6__03Ez221!50005ys5ys!7__024f1Of!40005ys!9__0!5000", "00158TH10137n520128BO30138iH40228PO60648gOC011B4OD011EkqE011CzqF0628eqL0418dOP0137p5Q0228BHS0137Y5T0136u5U0137TOV0147oHC1368gqL1248abN1118MHO11180b22118XH42228aHF2428dqJ21290OK2158c5N2228dHQ2148NOR2118gH13158PH23127o533118OOP3128JOR3127yOS3217C5U3117sO34117u544118KH54418iH9411A3OA412Bm5B4138nqF4138jqG411BVOH411B1OI4238fON4118WHO4117l5S4126x5T4117JOU4116-5V4137UO05117rb251384H351296O45118hO551183b65328a595119FOG5119jOH5119EOL5128IqM5117rQN51194HO5218dOR5117T5T5217oH06117YO4611AuH56118S596218cOG6218bOM6119QON611C8HO611AKOP6217ybR6126u5S6317IO071279537118qb4711C5H5712BaH67118F577217-597138UHA7117_5B7218KbD7228YOF741895J7128YHK7157w5L711AEHM711C2HN711AtHO7227gqQ7117HbS7117cOT7317Ab18127HO28227g54811ADH6811AcH78218ebA8318jHF8228dHH8228IHL8119fOM811BKHN8118SOQ8116x5R8147cOS811765T8316pq09147iO49127oq59118A569118-O79218QOA9118QHB9218gHD9218M5J91286OL9117kqM9118B5N9227bqP9116w5Q9117NOS9137kOT9147DbU9216t51A217fO3A117MO5A127p56A128WH7A1188O8A317o5BA218QHDA147v5EA218YHGA1185OHA217m5LA118WHMA127c5PA217mOUA217WO1B147ZO2B117Gb3B116p54B127GO7B218eH9B128XOAB317m5EB517u5JB118lHLB1181ONB116s5OB327VOUB137aOVB127iO2C227iO5C117056C117RO7C1183O8C118RHAC118cHBC127kqCC118oHEC418MOIC118iHJC118DHKC117WbLC31765RC217C50D127FO4D217dH6D216z58D127Gb9D117wOAD118CHCD118HOED4184OID117aOJD31705MD217dOOD317GORD116p5SD117GOTD117qOVD116-O2E117G53E227eO5E127MO6E237nH9E31725CE127EODE227VOFE2278bHE126r5IE217A5KE217aOME136-5NE317lHQE116_5RE137fOSE116t5TE117KOUE136hOVE126350F316r58F217qHAF217HOIF157MOJF117sHKF136_5LF117WONF126-5OF147TOPF1173bQF117hHSF117DOTF116rO0G517O55G117iH8G127VO9G417lHDG127C5EG427hOJG117ZHLG12705PG127VOQG12785SG116nOTG12615VG126dO0H317VO3H127oH4H417MO9H117kHAH117GOBH217iHJH12725MH217ZORH116nOSH11635UH126251I217EO4I217bO6I217Bb9I216s5BI1378HCI117cODI256y5FI217ROHI1275OKI417oHPI116-OQI116PbRI13615SI136T5TI136o5VI1262q2J116sO3J1179O4J317ROAJ11765CJ117COFJ216y5JJ127V5KJ317mONJ117FOOJ116eOPJ21655UJ136Wq0K216vq5K2170OAK117kHCK117aOFK227AOHK217jHKK21775MK116UONK21645PK216V5VK136o50L226bqBL216t5HL117FOIL116rOJL116YbKL326F5NL226Z5PL117YOQL118PORL116bbSL215_52M217Q55M12715CM116sOGM41645PM117sLQM21AoHSM11735TM236050N156aq2N127_O3N128JH4N127ZODN116b5GN16635HN126SqIN516oqNN116UqON136AqPN118zHQN11BAHRN11AmHSN1181HVN1161q1O11745EO216d5IO116t5JO416VqNO12625PO116h5QO119KHRO117PHSO116KbVO126RO1P126WqEP116gOFP116M5HP416A5LP216S5PP5163qUP116YH2Q116wq4Q116zqFQ125_5HQ216K5JQ426mqNQ316M5QQ2160qSQ216XOHR216nqNR136V5OR31675RR216bO0S116vH1S117hH2S116gHHS12695IS316hqLS226WqOS116POPS217MO3T116gHIT316QbIU116TO" },
		{ 47, 37, "5ys!9__0!50005yL!8__0!60005ys!A__0!4000!C__0!3000!C__0!3000!C__0!3000!C__01Lf!2000!C__01Rf!2000!C__01wf!2000!C__01sf!2000!C__02F1!2000!3__0000000!6__02_z1o11j11rf!3__0000!8__02xl2rK2nN!D__03ps3gs3XL!D__04Hs4Fs46L!D__04oL4jL4jL!E__05QL5QL", "" },
		{ 47, 38, "!E__05QL5QL!E__066L68L!F__06Qw!F__06jw!___0!___0!___0!S__0", "" },
		{ 47, 41, "!___0!___0!W__07mC7oU7mU7kD7iD7p77_C8P78mD!4__07j77fC7cC7ZU7ZU7XD7Ua7VD7Z77lU8878WD!3__07nU7b77UC7QC7M77KC7Ia7Ia7JD7ND7UU7sU8DU__0__08BD7r77aC7KC7F77AU73773771770C72778D7BU7N77nU8VU8FU7v77b77KC74U6-U6tU6oU6mU6kU6k76mC6sC6xU7377D789U7yD7ZD7KD73a6ta6ma6fD6VC6T76QD6MD6Na6Qa6Wa6eD6na7mD7UD7EU73D6ra6ha6aD6N76GI68D62D5yD5zD5-a60a66D6Ca7JD79D6-U6pD6ea6UD6I765C5yU5pD5hU5YU5W75V75WC5bC5jC", "" },
		{ 47, 42, "7JD79D6-U6pD6ea6UD6I765C5yU5pD5hU5YU5W75V75WC5bC5jC6y76tU6fC6VC6LC6DU60U5nU5aU5NU5EU52U4zC4_C50C5675CC6fJ6SD6GD69U61U5sU5eU5PU58U4wU4kU4YU4PC4RC4UC4aU4iC6DY61a5tD5mU5d75VC5GU4yC4hU4SU4E74073uC3vC3zC4274B75mY5ca5UD5N75EC56C4o74UC4C73xU3j73XD3P73S73VU3dU3lU5Lr5Ba51D4sU4j74cU4Ka3-D3j73V73J737732a32D38D3ED3MD4pY4hD4YU4PU4G74473sU3cU3L738U2w72nU2ia2ia2nD2tD2-D4KY4Ba3_a3zU3oC3hC3SC3B72-U2lU2bD2ZU2HC2HW2UC2ZU2eD3mD3ca3Ya3W73OC3IC32C2r72f72Wa2XU21C1o_1lf1sf2NI2SD3DY3BU39U3672_72uU2jU2X72SU2N_1_h1ZN1Pr1Kd0001nf2C_2qD2o72lC2hC2bU2dD2VU2CC28W1w11Yc!40001if2N_2MN2K_2GC2J72Nm26I1sm1g11Tc!60001rf1oc1nc1o11s11qf1Yj1S8!C0001Lf!-000", "" },
		{ 48, 0, "!_000!50004xz3yz2yz1w11Nc!90007qz72z6Ez5Nz4Wz3Nf2S12JW2FN28c1Yf!50009118Sf7p96fn5kn4x13if3LN3IW3812Un1if1NS!3000Bj1B8fAH98Mn7O96e15f14x14nf4Z13in33n2Ph2J_25N1s11eKEozDtfCo9AYn95z8J17w17F16qf6Dz5E14K93l13Lh3BN2rh2ihIp9Hoz000000BczBbzBG1AR99D18Tz6xz5z15Q94-n4Yz4Gz4CnMb9MOn!2000HFzFezE6zCOzB2z9Un84978z6qz6Mz61z5unQ4iQFBPedOklNk9N1iLIfJV1HC1FJzDpnCXnAq99i19418w98mnShdSwTSvySQFRd8QjBQ7dP7KMo1Km9IgnHCnFX9Dr9CY1Cb1CizV1RU_MUabUFMTbQStbSbTSKBS3iQLhO5KM1fKAzIKzHEiHdfIC1VjoVlFVfMVKMUzMUKbULQT-dTtBTxdSsTQedOghMrfMPyNGiNf1WQyWNFWGFW9MW6FVmQVmQVnFVUFV6FUmRUFRTKTRJlRkySXyTJBWoMWkbWeMWWbWQMWLFWHMWDMW7FViFVZFV9RV3FVMFViFW7FWeb", "" },
		{ 48, 1, "WoMWkbWeMWWbWQMWLFWHMWDMW7FViFVZFV9RV3FVMFViFW7FWebXAMX7bX1QWtQWkMWcFWUFWRMWRMWGFWAMW08VzMW0MWSFWsMXcbXXQXNFX9FWwFWkFWiQWcFWaFWcFWeFWfFWdQWWMWZQWyFXXMYFbXhbXSFXCFWyFWjFWhbWfQWdFWgFWmFWnQWsQWwQX9QXZFYBMYzb!4__0WhbWfQWgFWlFWsFWvMX4QXQMXiMYAQYoMZMQ!7__0WnFWvFX0QXQbXmMY9FYgMZJFZxM!C__0YUQZ0FZgFaDF!___0!___0!f__0", "" },
		{ 48, 3, "!___0!___0!___0!i__0Rcb!D__0UXQTPQSIQ!C__0VbFUoFU3MT0Q!B__0WZFVjMUwMUAFTTM", "" },
		{ 48, 4, "!B__0WZFVjMUwMUAFTTM!A__0XNFWhMVwbV5bUDMTUM!9__0XoFXGMWjFW4MVKbUKMTVM!8__0Y7bXabX3QWWFVyFVNFUNQTLQ!8__0XabX1MWPMVuFVKFUcMTgbS5b!7__0XfbW_FWUFVsMVCFUXFTwMSKbQbb!6__0XtbXBMWXFVvMVHbUcMTkQSYbQnbOsb!5__0XrQXJQWfMW2MVKQUeQTfQSPbR0bP1bMsb!3__0YBFXcFXHFWobW8bVNQUgFTvQSobRIbPWbNUbJXb!2__0XoMXGFW-FWlMWEbVUbUlQU0MT5bRjbQ5bOIbKLbGIb__0__0XHbWjbWKFWCFW6MVSbUobU0bT4bR-bQKbOUbLtbHrbDkb__0WtbWDQVeMVQFVHFV3MUXbThbSVbRJbQJbOKbLubJjbFSbBJbWfMW5FVUMUuMUXFUCMU2MTHbRvbQcbOYbMsbKobIkbGRbCIb9nbV_bVRMUjbUEMTeFTBMSYQRCbPobNRbL5bJ9bH7bEsbCxbA8b86bVOQUnbU8QTUFSwFR-QQZbP4bMhbKIbHsbFkbDvbC7bA9b8Wb6kbU-QUMQTYFSvMRhbQVbP5bMIbJgbH7bEZbC_bBCb9eb92b7Pb63bUaMTqMS_QRgbQQbO_bM5bJ4bGYbDmbBQbAQb9Fb8fb7_b6jb5Qb", "" },
		{ 48, 5, "UaMTqMS_QRgbQQbO_bM5bJ4bGYbDmbBQbAQb9Fb8fb7_b6jb5QbUGFTLQS7bQrbPHbMwbJgbGPbDcbAtb9Hb8Xb7nb7KM6wQ5kb4pQTqQSZbRFbPmbO9bLHbHZbEEbBUb9Gb7lb6sQ6aM6MF5rQ58M4WMTjbSRbRFbPVbNKbJXbFSbCVbABb82b6qM5Nb4mb4Wb4Ib40b3ibUYQT2bRdbPIbMebJMbFKbBqb9db7NQ5pQ3pb2ub2db2Ib2Ab21bVLbTobSHbPUbMVbJIbFFbBPb8yb6nb4yb36b1xM1OM1MM1TF1bFWWbUfbT1bQFbM-bJ-bFjbBjb8tb6jb4tb2tb1QM!3000XSMVkbTwbQ-bNtbKcbGCbCDb9Pb6fb4ib2hb!4000Y4MWPbUXbRkbOTbLJbGpbCvb9pb6vb4cb2gb1Sb!3000YrbX2bVDbScbPKbL_bHSbDnbAgb7Ub50b2rb1eM!3000ZobY2bWCbTobQKbMkbISbENbB2b7ob5Ob3Kb1wQ!3000aabZ2bX5bUdbRdbNZbJNbFEbBib8Cb5gb3pb2Rb1OM!2000b2bZgbXsbVlbS_bOYbKJbGHbCYb8rb6Ib4Sb31b1nQ1MX000000bSba8bYWbWSbUHbPvbLGbH7bDEb9Ub7Sb66b4Jb2hb1tM1bM000brMaQbYwbXBbV1bS8bNPbJHbFHbBRb8tb7eb66b4Ub2vb2Yb27bc0QagbZIbXcbVsbT9bPebLBbHVbDNbAXb99b7nb6Sb4fb3nb3NbcLQaxbZdbY5bWMbUDbRBbNfbJcbFlbCjbAeb9Ib7vb6Yb5Sb4Zb", "" },
		{ 48, 6, "cLQaxbZdbY5bWMbUDbRBbNfbJcbFlbCjbAeb9Ib7vb6Yb5Sb4ZbcoQbDbZxbYcbX6bVGbStbQ8bNEbJcbG7bDJbAsb9Qb82b6lb5kbd4Qbjba9bYqbXbbW5bU5bRxbPKbMtbJmbG-bDobByb9ub7-b6nbcrbbTbaHQZ7bXpbWVQV5bTAbRObOxbMebK7bGfbDibBXb8-b7JbcObb9Ma9MZ5bXsbWsMV_MUKbSvbR0bOpbMEbJNbG7bD8b9zb7vb__0b1Ma1QZ5MY7MXIbWLbVGbTibR_bPSbMqbJebGTbDObADb7yb__0__0aBbZOFYUMXdbWnQVmQTubS0bPYbM_bJQbFlbCqbA4b7ibbmFb2baKbZaFYqFXrFW_FVsQUAbS2bPVbMwbJFbFjbCOb9vb7YbbXFb8MaVQZrFZ8FYBMXAFVqbTsbRXbP0bMDbJ0bFQbBub9Yb7jbbJMazMadFa2QZPQYNFXLMUsbS7bPHbMzbKJbHubEbbBZb91b7UbbCbavFahFaEQZKbYDFVPbSZbPRbMYbJwbI0bFYbCGbAIb8DM73baqQaVQaRQa1QYrbWNbT1bPtbMlbJebHYbFfbCwbBBb96b7qF6ibZVbZ7bYMbVZbUCbRdbPFbMUbJXbGRbErbD3bBab9nb8PQ7Eb6AbY9bX1bU6bRKbOfbMBbJpbHSbEIbCTbAvbAFb9Mb8Hb7Db68b5HQVMbSSbPPbLebI_bGibESbC0bAeb9Kb8ob8Hb7rb74b6Eb5FM4VbQebN6bJ1bFrbDebBSb9-b9Eb83b7Qb7Ab76b6Wb60b5FQ4TM3kQLSbHwbEebCJb9kb8db7lb6lb69b5sb5lb5gb59b4mQ4Lb3Tb2Xb", "" },
		{ 48, 7, "LSbHwbEebCJb9kb8db7lb6lb69b5sb5lb5gb59b4mQ4Lb3Tb2XbGabDGbBib9Db80b76b64b52b4Xb4Db4Bb3-b3cQ3bM3Fb2Ob1UbCIbAjb8vb7Mb6Xb5pM5BM49b3ab34M2kQ2VQ2WF2bF2MM1TM000Aqb8wb7kQ6xb6Ib5fM4hQ3Rb2jQ28F1lM1rQ1sF1wF1lF0000009vb8vM8BQ7Gb6Pb5Zb4Ob3Db2HM1dF!6000Ahb9rb96b85b7Cb6Bb51b3zb2iQ23F!6000BrQB4bACb97b80b70b5yb4fb3Ub2WF1jF!5000COQBzbAob9jb8db7Zb6Vb5Ob45b2pM20F!5000D2bCRbBAbA2b90b7tb6hb5ab48b2xF26F!5000ESbD6bB-bAZb9RQ8Cb6yb5tb4Kb33Q2GM1SM!4000H3bF5bDJbBlb9rb8UQ7Xb6Kb5Gb3xb2fb1jb!4000JxbHhbFdbDBbBHb9Gb8Rb8EQ73b5pb4Ob2-b1ub1Rb!2000MabKZbIVbFzbDJbBQb9ob9KM9AQ83b6Tb4yb3rb35b1-Q1XM000PMbNUbLPbIpbG9bDdbBzbAebAjMAEb8Wb70b5lb4tb3kb2Pb1iMRPbP_bOGbMtbK6bHWbGubFubEdbDqbBobA0b7ob6ab5Kb3ub2YbSzbRvbQnbPqbONbMUbM0bLYbKnbLLbIqbFSbC3b8yb6ob5Qb42bUJbUKbTLbSObRibRMbQobQZbRLbSKbPSbKwbEmbBWb8Lb5ob4Ob", "" },
		{ 48, 8, "UJbUKbTLbSObRibRMbQobQZbRLbSKbPSbKwbEmbBWb8Lb5ob4ObVpbVlbVmbVBbVLbVRbVGbVJbWQbWrbU-bQxbJTbDqbALb7Hb4bbWqQWnbWkQX3QY2bYbba3baJbaxbaebW-bSEbLobFNbBJb7db4sbXNQXNMXUFXzbYPbYRbZSbX9bWEbUjbQ9bNObIWbDZb9gb7Cb4vbWubXCbXMQWebWMbVYbTPbQlbPNbO5bL5bIBbFcbBGb94b6mb4mbUZbUMbScbRebQlbOpbMPbKjbJLbHwbFJbCtbA8b8Pb6eb4lb3fbRFbPMbNHbLlbKBbIqbGnbEwbDRbBlb9jb7zb6nb5pb4fb3bb2VbMbbKlbITbGgbFnbErbCYbATb90b7Vb6Lb5Jb4Kb3eb30b21Q1RFI9bFnbDZbCLbC4bAvb98b85b6sb4yb3qb2sb2AQ2FQ20M1OF000EVbC6bA3b9Kb8Xb7db6ub5ub3ib34b2CQ1nM1iF1oF1ZF000000Anb8Vb7Rb6hb6Hb5ab45b2Kb22b1oQ1eM1PM0001OF!20007Qb6LQ5HQ4Rb49b3Hb1nQ1Ub1QE1TE!600069Q52Q31b2Ib29b1hQ!A0004yb2tb1kE1dV1YV!B0002zb1hE1XV1PV!C0001fE1UV!E0001QE!F000", "" },
		{ 48, 10, "!G0001bf!F0002Of!F0003Bh1yz!E0003Ij!F0003Nh!F0003u920z!E0003t12Gz1Od!D0003r92J11Nr!D0003qn2Of!E0003mz2Xf!E0003k12eN1Oh!D0003lf2fN1ZK!D0003jh2cN1Vh!D0003df2Yh1Qf!D0003J12Gf!E00025h1SB!E000", "" },
		{ 48, 14, "!_000!_000!_000!b0001PX1WK1a11af!B0001NX1hh1u11_f23N1ic!A0001M41oc21h29m2MD2D11jc!90001Rc1tc24h2GN2Xa2d_27c1dc000", "" },
		{ 48, 15, "!70001Rc1tc24h2GN2Xa2d_27c1dc!90001Qc1Tf1T11cd2qx2FW1ff1M8!C0001sQ2Gh1cN1bh!D0001sN1M41Qy!_0000001Uj1YK1aF!C0001mb2Rd2bb2W8!30001MV1OV!50001l42QW33D3gx33T0000001KE1MV1PX1UX1RV1ME1NE!20001bN2Q_34I3HU2rT!20001ME1OV1QV1TV1TE1WE1XE1QV0001LT2Ed2_73572fl!20001LE1NV1PV1RE1UE1WE1ZE1bV1SV1MX1ey2ND2WW2Cc!30001ME1OV1QE1SE1UE1WV1ZV1bV1VX1VX1iN1jc1Y1!30001LE1NV1PE1RV1TV1VV1WE1ZE1ZV1YE1YE1QX!40001KE1MV1OV1QV1SX1UV1VV1XE1XE1YE1YE1ZE1WE!40001ME1OE1PX1RX1SV1TE1VE1WV1XV1XX1YX1YV", "" },
		{ 48, 34, "0000001KE1LX1MX1MV1KE1NE1OV!80001KE1MV1OX1OV1QV!B0001MV1OV1RV1SE1SE!A0001NV1QV1RV1NV1KV!B0001RV1PV!U0001my!E0001wy2-y!A0001WM1Ob00022Q3GM4AT!80001iM2FF2gF2nF2my3LQ4JF4sF!70001xF2oM3Ob3sb4Fy4FF4eb5Xb6E8!600024834T3_M4Yb5Bb5by5iQ67b6vb7VM!40001VB2FB34F49b5AF5rF6TM6xQ7Bb7UM8AF8dw!30001Y12EP39d46F5HF5hs6Qg7IL7qw7-L8GL8eL96L!20001gc2Lf37y43F5BF5kv67L6sw7Uw7sL8DL8cL93L9WL!20001tl2vM4Db5FQ5kF65F6M86iF7OF7mL87s8TL8eL8vL!20002UQ40b5KQ5pF5tF68F6M86PF6wF7HF7aw7wL83w8Bw!20001kd3Ky4uM5nF5pF5sF67F6HF6K86Yy6sT7Bd7DF7KQ", "" },
		{ 48, 35, "!20001kd3Ky4uM5nF5pF5sF67F6HF6K86Yy6sT7Bd7DF7KQ!20001Nf1uB3OM5EQ5lF5oF5qF5wF5zF5xF5wT67-6Cg6Cy!30001gf2843bb4xQ5EF5GF5O85W85VF5NF5CF57i54y!40001Y122T3Mb4QQ4g84k84e84ZF4Ob44Q3_d3lF!50001TZ1yM2tF3cF3Xb3Pb3JF31y2zB2vy2eT1sM!50001PE1Y82Oy2CF1zb1ry1uK26K1-B2012xF25K1SK!C0001P146b2VQ1Vj!D0005HQ3oM28M!D0005TT3uy2Iy!D00054w3ny2FQ!D0004ow3cF27y!A0001mb1pQ1_y58v3bb1zF!90002Cb38Q3Ey3Oy5Qv45b2Hb!80001wF3UM4Wy4fT4oT5Yv55v3Rb1m8!60001Lc20T3pQ54L5GL5Sw5dw5Aw4hF3281Ky!40001Mc1oc2Ji3qF5Jw5Yw5nw5jw5Gw4nL3WT1Xy!40001u12H13Q957K5Xw5lw5-v", "05166UO16216TO17116B527226ZO18126g548117aH29426Lq1A146Aq0B116652B116x53B416O50C166N52C136Jq3C216g55C316Lq3D136V54D226o56D236Q58D116851E126xq8E126RO2F136wq4F216Zq9F156SO1G116h53G136z54G116E55G316mq8G126D51H126954H116pq5H216S57H11665AH166fH0I117AO2I116W54I126Qq5I115_56I236N58I156l5BI127IH0J147aO1J116rb2J216455J116V51K117SO2K216J54K226tq9K136p5BK136QO1L117qH2L116uO3L126856L236Z51M227dO4M126Fq5M136hqCM166RO0N146z53N116ib8N226JqAN216751O227lO3O127CO4O126756O116Y57O136G5AO216V55P216858P156Oq9P356i51Q117KO2Q257iH4Q316O5DQ126J50R147QO1R116p54R156h55R156E56R126hq7R116_v1S127FO7S116hqCS146C5DS126gH6T2170q1U126u56U216f58U42635DU127GO0V117fO2V216p56V216N5" },
		{ 48, 36, "5jw5Gw4nL3WT1Xy!40001u12H13Q957K5Xw5lw5-v5nw5Ds4Jp36T1by!30001sf2L13k15d65fL5hw5tF68F5nL4-s3Ry1pF!30001q12Y93e95Vp5lw5mL5pw61F6HF5tg4Q62uK1df1d11tz23n2jz3U940n5Hl5iL5nw5sL5yw6Bv6NF66L5o64Nf3C131z3A13e14Hh4tK5Qp5gw5qL5rL5xw61w6Iw6X86AL6BL63p4w14h94ef52p5Ds5ms5qg5vL5vs5vL5_w67w6Pw6e860K6Fs6Gs6Hs6B660P5zg62L61L5zL5zF5xv5ww64w6Dw6Vw6kF4Uz5b16Ls6LL6EL60L60L5-w5zL5zL5yF5wv5wL60v6Cw6Sw6ZL34z4M95sf6Ls65L5xw5yw5yL5ys5zw5xv5vw5wL5wL5-L67L6BL25130z4U95ph6Bg5_w5xw5xs5xL5yL5ww5rL5os5js5fL5eL5lL1Wc2Cz3Ez4T15YK65L5yw5xs5xs5xL5sL5iL5bs5Vs5Qs5Og5FP0001W92H93Jz4K15Pf61L5zL5yL5sL5iL5ds5Vg4th4Wp4RK3v1!20002In3Az4Iz61661L5tL5iL5as5ZP4gz3q13QK2tz2Pz!30002Hc3O957z5wL5lL5aL5WP4jz3k92qh2E11Z1!40001pf2-z4K95tp5jL5WL4xh3wz2yl2Kg1gf!50001XK2kn48n5Uh5es5PL4Rh3Df2Up1op!60001fz2in48z5Eh5Us5Cw4uw3l12Zc1kc!2000", "00127jO10136_b20157QO30157YO40126vO501565560136uq70216Fq90118vOA0118JOB02262qD0136cH71166Aq81116zO9111BXHA1119mH02117RO42126T582117kO9211BtHA2119GHB2135-qC2166Rb03116oQ13127LO63116bq83146K5931183bA3116X5D3116D504117RO44146D564126Kq942166q051478O15217kH351178O55126Y595316aq16217HO36116mO66126o596316F517117qH27117TO37126A557146wq77136R587126sq97236bqB7136Qb182176b48126fq68136F509217dH89136d50A127PO1A116rO7A126m59A216LqBA116lO3B136o59B116O5AB1175HBB117hO0C116iO2C126-q4C126r5AC116gH0D146E51D136bq5D316mq9D126gH2E126Yq5E216wq8E126gO3F136Yq4F116w57F136f51G226D54G136gq6G136n50H116eO5H146bq0I116351I166V52I116o53I116D50J126Yq2J326Lq0L126jq2L226Zq4L117UH0N126V52N116TO" },
		{ 48, 37, "!30001fz2in48z5Eh5Us5Cw4uw3l12Zc1kc!50001Pf1pc2jz3u14zf5JL52w4lL4RP3Ih29h!50001Sc1sc2j13vz4-h5IL52w4kL4SP3L12DK!50001Qc1qc2j14715Il5JL54w4mw4TL3P92C1!60001gz2qz4B15Hg5Hs57L4qw4VL3b92In!60001Th2tn4Uf55w5HL5CL4sL4TL3p12T9!60001l13894f-53w5Cw5Js4uL4TL3fg!60001V42Fz3fi4Yy57w5HL5Ts58s4iL0000001-z!30001QX1rf2kf3nd4ZT5BL5OL5cL5QL4yL0000002o11mz!30002393En4J-54y5SL5gL5_L5iL5KL0000003Ti2YK1o10000001Wl2b93mz4vy5JF5jw68w6JL5-L5cL59L0003-l3Ah2Y61rf2342Fd33148T4yF5SF64v6Yw6lL6Ow5_w5cs55s4gg3_13OP2nN2sy2xy3Td4Cy4-y5fw6Xw6zL78L6qL6TL62s5cs57L4pp4GP3XL3Xw3c83_T4kT5Kw5zL6cL74L7QL7EL6vL6cL6CL5jL5Mw55s46L48v4JF4iy5Av5Vw68T6kL74L7QL7ZL7ML76w6rL6RL65L5us4jL4rL51L5Bv5Uv5vT6fL6nL70L7OL7aL7hL7aL7TL76L6jL6Ss5QL5aL5cL5jv5_L6XL6mL6nL6yL7IL7WL7jL7lL7aL7KL72L6ls", "" },
		{ 48, 38, "5QL5aL5cL5jv5_L6XL6mL6nL6yL7IL7WL7jL7lL7aL7KL72L6ls68L66L63L6EL6SL6kL6mL6nL6xL7BL7PL7dL7mL7dL7PL78L6tL6Qw6NL6RL6dL6ls6lL6mL6os6uL75L7GL7TL7dL7aL7Ss7EL6zL6jw6cw6dL6mL6uL6uL6sL6rL6xL72L7CL7OL7aL7XL7Qs7Fs73L__06uw6qw6yL6-L6yL6wL6wL6_L75L7Fs7RL7gL7dw7TL7IL79s__0__072L74L72L!26_L74L77L7JL7aL7mL7iL7es7Ts7Js!2__079L76L73L72L73L77L7CL7OL7eL7lL7ks7ps7gs7VL!4__07Gs7Gs7HL7Is7IL7SL7dL7ls7ts7xs7vs7jL!6__07SL7QL7OL7aL7ks7pg7zs83s83s7wa!9__07js7ms7rs7_s89s8Aa85x!___0!s__0", "" },
		{ 48, 41, "!___0!___0__07yC81C89C8H78R78Pu8JJ!6__07v77m77gC7iC7k77sU7zD86783I7qU8mD8iD!3__07s77i77ZC7SC7SC7SU7VD7gD7kU7a77MU8WD8Ua8RD8GU81C7t77l77W77M77DU7BU79D75D7CD7HU76U6-78DU8HD8ED8377yC7p77WU7JU78U6zU6sU6mD6lD6nD6oU6j76dU7nU7xa7xa7pU7e77TU7DU7276s76k76bI6VC6OU6OD6QD6PC6L77D77Ra7TD7L77IC78U6yC6kC6e76W76MC6E764C60U61a61a61D6na6w76y76vU6pU6hU6VU6OI6HI6A761D5vU5nC5f75ZU5X75VU6Ca6KI6OI6M76JC6DU69U62I5yC5rU5gD5WU5L759D5375074-U5jC5qU5uD5wD5vD5rD5mD5iD5ZU5UU5FU51U4qD4cU4Y74V74TU", "" },
		{ 48, 42, "5jC5qU5uD5wD5vD5rD5mD5iD5ZU5UU5FU51U4qD4cU4Y74V74TU5CC5HU5OD5RU5TD5RD5OD5Ma5Fa53D4pD4ZD4KU46U4373-U3uD4iC4p74wU4zU4_D50D51D4_a4qD4dD4MD44a3rU3dU3VU3QU3MU4B74JC4TC4ZU4ca4e74fC4aD4Ra4AU3w73gU3Q73FC3873372_C3lU3s73zC44C4BU4FC4EU4AD3-D3k73U73FU3172vC2nC2kC2gC3MD3WD3bU3jC3qU3tU3qU3k73YC3MC37I2vI2pU2eD2I72FI2AW2-D37D3FD3LI3RC3WU3R73I738C2zI2mI2mU2TC1_S1mu1iK1gh2eD2lU2v731U36C39733U2yU2qC2dC2VC2Jf1xc1a41VE1QE1NE2SD2XD2cU2kD2nD2oU2kD2e72U72BD21K1n11SN1LV!20002C_2GN2JN2LN2LU2OS2PU2Gm20m1iJ1Y41Kt!40001if1mf1pf1q11nW1kh1j_1Yj1VX1QV!90001L10000001L8!_000!U000", "" },
		{ 48, 59, "!_000!_000!_000!_000!W000", "87214Hq88213a889214Fv" },
		{ 48, 61, "!_000!_000!_000!_000!W000", "80214Fv81213av82214Hq" },
		{ 49, 0, "!_000!s0001eK1W11Uc1kc1nc1qc1sc1wf1sf1cf!60002ih2Uh2Q12U12Xz2c12f12jf2Rh26f1ff!50004Cn4894814Ez4L94G14Kf4Of3Qh2_12S11p11Rf1S1!20005un61n62967n6Cz6616215v14r144h3bK35K2Rf23c1Sc0000008mn90z9I98un8W993n9P98Lz6z95nz4SW3xS2xN2Y_1vf000000CizD5zDehD_9EG9EY1E9zCxz95z84968z4kW3iz2em2171OK000IC1IfKJoBJ-zK9dKZ8J5BHWzDK9AD98Gz6L14Rz2rN29N1Xh000Nf1ON8P-iQAiQpbRLFQFTMV9GhnCcn9i970z4i12_N2LI1gN000TJBUcbWAyWibXbbY7QXHySYnMK9FO9BR986n5hn3Ql2ZU1uC000WebXebYTbZhbb1bc5badbVw8OwfIg1DK18n96Zn4Pl34Q2BD1ba", "" },
		{ 49, 1, "WebXebYTbZhbb1bc5badbVw8OwfIg1DK18n96Zn4Pl34Q2BD1baXcbYWbZSbaQbbKbcEbaqbWlbRHMLzTGnyBA87bT5ST47b2lQ1t8YFbZBbZnQaXFbQFcBMaabYXbTRbOzbKYbEybAZb7tb5mb4Ob2vbYzbZUba1QaiFbSFbpQaWbZRbVWbREbNMbIkbENbAib8Vb6bb50bZMQZxbaQMa_MbeFbnFb7ba9bXLbUMbQDbMBbI3bEobBqb9pb7nbZxMaOMalMbGFbWFbXFbMFapQZJbWWbTzbQhbM-bJtbGwbEDbC3baDFacFb6MbFFbTFbUFbMFbEFaBQY_bWibU2bRZbO_bMlbJsbG-b__0__0beMbeFbeFbiFbgFbZFbDQa5bZ2bX-bVubT_bSbbQSbNPb!2__0cEFb-FbsbbsbbpMbWFaybZtbYnbYaMYtQXdbWIbUEb!2__0cRQc5MbzbbvQbXFbGFbBFaTbZRbZHMZkMZmbYybXwb!3__0cCMbvMbXFbBFb3Ma_FaoFa6ba1FaWMaYbaYbZYb!4__0beFbHFaaQaWFaUFaNFaGFaMFacFaiMajMaQM!5__0aVbZtMZtFZqFZlFZfFZgFZpFZ-Ma4Ma0F!6__0ZHMZHFZBFZ5FYzFYuFYwFZ0MZEMZEF!7__0YcFYXFYPFYJFYEMY3FY6FYKMYSF!9__0XrFXjFXbFXTFXXMXnFX_F!B__0X5FX5MXCQXcMXoF", "" },
		{ 49, 2, "!B__0X5FX5MXCQXcMXoF!F__0XeF!E__0XCFXWF!E__0X7FXUF!E__0X1FXQF!D__0WRbWyMXMF!D__0WIbWsMXOF!D__0W5QWqFXRF!D__0VxMWpFXCQ!D__0VXQWgFWeF!D__0V8bWLQWRF!D__0UqbW9bWqF!E__0VobW-M!E__0VUbWrM!E__0VNbWgM!F__0WY8!F__0W1o", "" },
		{ 49, 3, "!F__0W1o!___0!X__0ReQSc8TZRUSo!9__0PGMPyMQoQRjbSdFTayUOo!7__0OhFOlQPFQPzQQnbRcQSZFTUFU6R!5__0OkFOVFOVQOVbP7bPsQQcMRPQSLFTGFTvR!4__0P3FOcFOJQOCbOFQOvMPfFQRFRFFR_FSwFTWo!3__0PQFOxFOUFO8QO1MO0FOnFPXFQGFR0MRhMSVFSoX__0__0Q9MPlFPIMOqQOKQNsFNnFNpMOTMPKMQ8MQsMRVMRyMS8bRcbQmQQLQPjQPFMOiQN-FNMFN4QM_bNNbO1bOfbPHbQCbQHbQ4bSIQRQMQdMP-MPMFOZFNpFMlMMBMLpbM3bLWbLubM6bLzbMCbM3bT0QR-QR5FQEMPdFOmMNObM3QL6QK5bJibIDbIDbHpbHgbHYbHFbTTMSXMRfQQhQPfQOAbMfbLNQJhbI5bGdbFEbE2bDXbDCbCsbCQb", "" },
		{ 49, 4, "TTMSXMRfQQhQPfQOAbMfbLNQJhbI5bGdbFEbE2bDXbDCbCsbCQbTUMSdFRqFQrMP1bNUbL-bJebHnbFnbEMbCpbBlbApb9ub9Mb91bTVMSdFRoFQVQORbMsbK6bHfbFObDVbBxbAgb9fb8gb7rb7Kb72bTLQSDQR6bPXbNfbKrbHzbFPbCubBJb9zb8mb7mb6uQ6Eb5gb50bS5bQpbPAbMxbKQbHQbEjbC7bASb9Xb8Ab7Xb6XQ5xM5Jb3_b39bQbbOybLvbJZbH1bEDbBYb9Xb8fb7fb6ub6BQ5eF4xQ3fb2Cb1kbOsbM3bIXbFvbDRbB8b99b89b7Ab6Ob5kQ5HF4hM3fb2Lb1ib1LbMsbIObEnbCZbAVb8sb7lb6nb5xb55b4iQ4OM3Ub2MQ1lQ000000JXbF8bCVbATb8eb75b63b5Ib4Nb3vb3bb30b20b1dM1OF000000GIbDCbAWb8db73b5Vb4Tb3ib34b2kb2Hb1Zb!4000DkbAvb8ab6tb5Mb3xb2zb2Gb1qb1cQ!6000BJb91b6qb5Mb3zb2fQ1jQ!90009nb7Ob5zb4db3Bb23F!A00086b6Lb5Bb3sb2aM1dF!A0006kb5Tb4Mb37Q28M!B00063b4qb3cb2Kb!C0005Qb48b2cb1PQ!C000", "" },
		{ 49, 5, "5Qb48b2cb1PQ!C0004pQ3Rb1nb!D0004WM34b1KQ!D0003ib2Kb!E00021b1mQ!E0001bF1SF!_000!_000!M00027b1RF!E0003Nb2HQ1hF!D0004Zb3Yb2VM1wF1KF!B000", "" },
		{ 49, 6, "4Zb3Yb2VM1wF1KF!B0005kb4Eb33b21Q!C0006nb5Cb3qb2gb1Sb!B0007Jb5jb48b2rb1Vb!B0007vb62b4Eb2pb1Qb!B0007yb5-b4Fb2lb!C0007ib5ub4Jb2qb!C0007Yb6Gb4Xb35b1eb!B0007jb6Qb5Eb3ob2ib1nb!A0007Ub6Jb53b43M32F2KQ1db!900073b5ub4_b3zF2yF2DF1Wb!90006ib5nb4ub3vF2xF2CF1PM!90006Ab56Q4QM3YM2Ub1cb!A0005HQ4YM3sQ2ib1eb!B0004Vb3pb2ob1ib!C0003kQ2gb1bb!D0002Xb1ab!E000", "" },
		{ 49, 7, "2Xb1ab!E0001Ub!_000!_000!_000!A0001iM!F0002Yb1Sb!E00042b2Pb!E0004Ob2cb!E000", "" },
		{ 49, 8, "4Ob2cb!E0004bb2kb!E0004sb2ob!E0004vb2sb!E0004mb2xb!E0003fb21b!E0002Vb1WE!E0001RF!_000!_000!e000", "" },
		{ 49, 15, "!G0001M81RK1lf!D0001bh23f2Tf1r6!C0001Qy1ef29h1P81OE1ME!B0001Ny1bK1QX1cE1dQ28Q28i1Rl!A0001NV1aX22k2YD2fm1vh!C0001bf2O72kU2II1Z4!60001aF!40001tN2iS2Q71r-!60002W81Wy!40001pQ1dF1UV!600033T23T!40001LV!80002rT1vh!E0002fl1yc!E0002Cc1Uf!E0001Y1!W0001WE1NE!E0001YV1WV1QV1KV!C000", "" },
		{ 49, 34, "!_000!K0001my1oh1g61Nl1S11Nf!A0002-y2qT2fi2Gd1tB1nN1R6!90004AT3xv3pM3Kb2zb2VF2HT1yM1Oj1O1!60004sF57Q5MQ4e841b3cF3CT2sQ1xM1j1!60006E86TT6iF6bQ5JM4h84FT3bQ2lb23j1W1!50007VM7qM83Q7ub6-b63Q5PF4AQ3982Ow1kp!50008dw8uL94s8vg89-7Q86i85RF3j82dF21L1O-!400096L9Qs9Wg9Qs8v-7_y7By6CQ4a83Sb2WM1uW!40009WL9hs9js9eL9Rs8mT7oy6yF5WM4DQ3Cb2Ji1i1!30008vL92L97s93L92s9As8fy7iF6Y84sy3ub2-p20K1Rh!20008Bw8Mw8ZL8YL8cs8ms8vs8eF7Nb6684bF3el2hl1qW!20007KQ7Sy7Uy7ey7dF7fy7iy7bM6VQ69T4-T47P35P25P!2000", "" },
		{ 49, 35, "7KQ7Sy7Uy7ey7dF7fy7iy7bM6VQ69T4-T47P35P25P!20006Cy6Ey6OT6Q86Pb6KT6My67M62L5lL50L4Fg39P23B1LF00000054y52b5BM58F56M52852y59M5dM56T4FT3lL2mT1dB!20003lF3oQ3oy3ly3gT3db3ZF3n84GM3oT3Ms31s2Dd1Xj!20002eT2Zi2Si2N62Ii2G62D62aB32g31L2iL2HL1rh1Tt!20002011z11bj1Sc0001Ti1g11mh1_P2KL1-w1gK1S1!30001P1!60001KK1Xi1Mp!f0001Ry!E0001Rh20h1Ly!C0001_y2Vy2yy2vw1gB1Nc1Oc!90003Oy3qy3_L3fg3162Uz2Rf1ff!80004oT4zw4rL4KL3pL3LL2ss25h1Oh!70005Sw5Zw5PL4vs4NL3ds3Bs26p1Nf!70005nw5ww5xw5Ws4ws4Ag3OP2Ql1Rl!70005-v64v64w5iw55L4ML3Vg2jp1mf!7000", "" },
		{ 49, 36, "5-v64v64w5iw55L4ML3Vg2jp1mf!700068F68F63v5ry58w4QL3YL2mw22s!70006HF6DF68F5_F5K84d-3tK30h2EP1Zp!60006NF6PF6QF6785W84zF4NF3vB2_126K1c11K8!40006X86d86iF6M85n85KF4uv4Mw3ql2v921l1d-!40006e86kF6nF6V86285eF5I84sw4Qw3g12af22p1Xh!30006kF6qF6oF6U869v5iw5KL53L4lL4Ng3Az2VK1yf1Lh!20006ZL6bw6Yv6Aw5oL5XL5KL53s4kL4PL3ZP2e11_1!30006BL6CL65L5ls5NL59L4vK4IK4Cp4AP3Vz2Mz1jc!30005lL5kL5bL5Gs4uL4dp3vn3Dh38p36p2cn1yz1Z1!30005FP5Ap52g4os4PP3m92s92Ch26P22K1c91W1!40003v13nz3n13d93K92f11u11ac1Pf1Mr!60002Pz2O12O12Cn22n1gz1Nc!D0001L81ME!z000", "" },
		{ 49, 37, "!_000!20001Pt!E0001cf1xf!90001P81W81Zl1ef1of2Gp2pK!70001Lo1f11sc22p27g2Ds2Ad!90001ef2Gc2VW2rg2z-33r33r0003to!20001L11Op0000001bj2HN2v43Iy3dy3jy3sy3xy4Ay4Io1o11v11y121h23824N1_62QB33d3b83vy4Ay4Hy4Nx4Wy4my4_o2Y62bP2dp2iy2m82qB30B3MB3m84884Wy4ky4qx4yx57r5Rr5eY3OP3Ps3UL3T83Z83ey3wy4880000004-y5Hr5Pr5Ya5qU66D63D4GP4FL4HL4G84J84Uy4e84k80000005Sr5qr60a6ED6QD6RD6OD55s53L50L54x56L5985G85Ly5Q85ey5-y6Ma6Zs6jD6lD6nD6gU5us5js5iL5nL5jL5n85sy5ty60y6Fx6aY6ma6zD71D73D72a6sI6Ss6PL6ML6ML6NL6N-6P-6RT6aa6ka6xs76s7DD7Ia7H77F77276ls6is6gL6fL6ds6gg6is6j-6pa6_L7As7KD7Sa7Ra7PD7M77A7", "" },
		{ 49, 38, "6ls6is6gL6fL6ds6gg6is6j-6pa6_L7As7KD7Sa7Ra7PD7M77A76tL6qs6qs6qL6rs6ss6ss6ua73L7Fs7PD7ZD7da7aa7XD7TU7C76zL6vs6ts6ts6us6vs6ws73s7Eg7QU7aD7ea7ba7Wa7P77HC6zC73L6zs6ys6ws6xs6xs75s7Es7PU7YD7Za7Va7Qa7La7CD7276sC79s72g70s6_s6_g72g7Ag7K77P77WU7VD7Ra7Na7FD77a6yC6m77Js7Ag74s73g75g76g7E77N77RU7UD7Ra7Na7HD7AD7176tC6iU7VL7LL7Cs79s7Aa7DD7MD7R77UU7Xa7Ta7ND7IU7CU72U6vC6lr7jL7XL7Ns7Js7Js7MD7RD7VU7Xa7Za7YD7TD__07IU7BD6zU6pr7wa7ls7Zs7UU7U77Va7Za7aa!5__07IY72r6vR85x!D__076r6yR!F__072o!F__07CR!___0!K__0", "" },
		{ 49, 41, "!___06C763C5vC5nU!9__06wD6ea6RU6BU5_C5tD5mD!7__07P77876r76bD6LI66C5_U5uD5nU!5__07ZU7QU7DI6z76jD6UD6EI67U6175vU5nU8JJ81Y7gJ7c77Y77T77Ok7E771C6pU6bD6NU6DU68U5_D5sD5oC7qU7WD7KC7LC7Jk7Eu77u6yU6jC6VC6J76875_75yC5qa5qa5o77MU78770C73S6_u6su6nt6eC6PC69C5-C5r75pC5mU5la5la5kU6-76nJ6eu6bu6Yu6PZ6Oo6GC62k5vJ5k75bU5ZD5Sa5RD5QD5QU6dU6RD6EY68J61t61o61o5xJ5nY5eJ5TC5KU5Ea59a55D56D56D6L768a5xY5pR5eR5do5dR5Yo5Ro5Kt5CD52D4wD4p74kC4mC4m761D5ra5eY5TR5IR5Do5BR57o50R50r4tY4lk4ZI4QI4LC4G74F75VU5OD5DJ54t4vR4oR4lR4iR4iR4fR4Xt4OC4FI45I3x73rU3oU4-U4sU4iJ4Yt4QR4MR4LR4JR4Ho4GR4BJ4373vI3jC3W73SU3OU4TU4Ku4CJ46t3_t3yR3wR3vR3to3so3lo3fo3UC3HC3A73572uC", "" },
		{ 49, 42, "4TU4Ku4CJ46t3_t3yR3wR3vR3to3so3lo3fo3UC3HC3A73572uC3uD3pU3hD3cY3Zr3XR3XR3WR3So3Po3Jo3Gr35C2zC2wC2oC2JN3MU3JU3HY3Gr3Dr3CR3CR3AR35o2_o2wr2tJ2nC2jC2fC2CC1kN2_C2-U2wU2yD2wr2vR2tR2sR2oo2mY2gk2X72U72O729N1aW1L82gC2cU2aU2cU2cY2dR2bt2ct2aJ2RD2GU28K1yW1p_1by1OV0002AW2D72EW2DN2Dh2DK2Bu2Ak25K1_D1sN1nf1df1U81NV0000001gh1gf1g11g11gc1gc1gf1fW1ff1am1Uf1Qf!40001NE1MV1LE1KX1KV1LE1ME1LV!_000!_000!X000", "" },
		{ 50, 1, "1ba1TF1NV!D0001t81lF1iM1bE1TQ1OQ1Pb1Ob1NE!70002vb2cb2bb2Xb2Zb2Yb2Tb2Mb2Ab1nb!600050b4Ob4Fb48b3zb3-b3mb3Wb3Ib2Zb1Wb!50007nb6mb6Gb5db5Rb5AQ4_M4aM4CF3Vb2Cb!5000C3bA4b9Mb7wb6fb6Pb5xQ5Nb4rQ47b2_b1xb!4000G-bEWbCJbAnb9Kb7yb71b6LM5iM4eb3lb2fQ1eM!3000NPbKWbHgbE2bBmbABb8Zb7Sb6WM5Xb4Hb3Db28Q!3000UEbQfbNHbJqbG5bCpbAqb8vb7Sb6Eb4zb3nb2bb1iM1MV000000XwbV8bRPbODbKFbGVbEDbAeb8tb73b5db4Fb2vb1tQ1TM000000ZYbXabUubRpbOPbKsbHebDmbAJb8Ob6Ob4sb3Lb21Q1dy000000aQMY_QX3bUrbRSbOTbKzbGqbCqb9Tb7Pb5ab4Bb2hM1o11O1000a0FZUFYEQWRbUNbRPbOQbKHbFebBub8Lb6Zb5Fb3rb2Q11Z1000ZEFYiFYUMXSbVlbTvbR8bN7bIqbE3bA1b7Qb5xb4Zb36K22K1NZYSFYKFYCQXfbWsQV6bTEbPobLubH0bBnb96b6mb4yF3Uz2Ff1dcX_FY8FXvFXKFWvFWDbUObSNbOibJobEjbAXb7sb5Ry3sn2O11ffXoFXtFXcFXGFX0MWZbVRbTcbRLbMabHjbCpM9PM65F4992O11ff", "" },
		{ 50, 2, "XoFXtFXcFXGFX0MWZbVRbTcbRLbMabHjbCpM9PM65F4992O11ffXeFXiFXeFXOFX5MWcQW7QUdbSZbOTbIqQD519kz6Q94An2Of1l6XWFXkMXuFXZQWcQW7FVpMUZbRpbODbIW6D5z9Mz69n42n2J91VMXUFXvMY2MW-bVyQV2QT_bT2bQdbNzMIM6Cyf8vn5u940h2QB1OXXQFXmFXwFWuMUcbTQbSPbOubLzbJkbEnbAxb8395KM3Tb27M000XMFXeFXuMVnbT4bRsbOCbK6bHFbEobCAb9bb6mi4kb38M27F000XOFXgMXLbUabRhbNhbK0bGGbDqbCAb9nb7bb5gb3lb2lb1kb000XRFXHbWJbTtbP8bL1QGQbCbbAsb9Lb7Hb5hb3zb2cb1Wb000000XCQWKQVYMSvbORyJgbE_MAw891b75b5nb4Wb3Db1qb1QM000000WeFVzMVPMShMNtBJ6MDm1A9M8Fb6Zb5Fb49M3ZQ2Fb1qQ1VF000WRFVwFVPFSRTNTBIA1CU99sB80B6NF52b3vQ3PQ2ob2Mb1-M1iFWqFWUFV-FUABQA6Le9G6nBh99Sn7ni6Tb5Ab4Ub3_b3Pb31b2gMW-MWqFWe8VQBSqBPDfKC9Fw9Co99il8Kb6xb65b5Rb4db49b3mbWrMWgFWvoXFBVATS-TPNfLRzHrzEglCObBEb8sb7-b6Pb5Mb4tbWgMWnoXcRXxBXTdVKdTFBQndNXdKX8H_bFcbCobAfb8sb7Gb6FbWY8XFoXyoY4yYZTXhBVgBUITS9yPAyNGbKQbHgbETbBmb9xb7qbW1oX0RXqoYWyZOTZ8dY2BWOdWNTTpyS98PcbMPbJKbFqbDAbArb", "" },
		{ 50, 3, "W1oX0RXqoYWyZOTZ8dY2BWOdWNTTpyS98PcbMPbJKbFqbDAbArb__0WYRXZRYiBZtdZorZVdYjdYVrXrrVyyTuyRayOCMKsbG_bD7B__0__0XDRYQdZNRZIoZGoY_oYbRXxRWxoVETT9dQWBNByJByEgf!2__0XoTYsoYsoYrRYZRY8RXiRWmoVxoUSTRydOhBL0lG81!3__0Y7oY6dY8ZXlRXiRXXRWcoW3RV3TTLTQ7dMelHFf!4__0XLtXORXNRXKRXBRWioWFRVEdTfdRYdO4lIv1USoUroVfRVwBWStWToWVRWdRWmRWjoWLoVtRUSBSZBQqBOjhJG9UOoUgoV3RVKBVWtVZoVaRViRVptVodVnRUydTDBRMBPk-OsNJO9U6RUNRUlRUrtUjtUioUboUIdUMdUPBUBBS4BQrBPO6MwpL0fGtnTvRU3RUCRU3BTrtThoTZoTBRSvdSzBQkTOclM81Ju9Hv1Fx1DI9TWoTVRTUtTJBSrdSbBSXtSBoRkdQ1dNMKKhnInnG99DKzBnzAVnSoXSkRSiBSGdRedRTBQ_TQTyPQTNEKK29HMnE_9BUz9Ez8O17FnS8bR-8RmdR6TQRTPlTOqdNqhMZKK5zGqzDtfAp67sT6qT5_T5P1Q4bPpbPPQONbNQMMcyLz8KzzJNzGhKDq8B9b8Pb6kb5mb4Zb42fM3bL-bLqbK_bKGQJVbIjMHadFpyDoQBIb9Ab7Cb5lb4Ob39M2aKHFbHDbH5bGVbFrbFEbEqbDXbCgbAzb8qb7ob5rQ5BQ3gb2Nb23QCQbCRbCKbBybBYbB8bB6b9wb9Zb7_b79b69b54M4kQ3Mb29b1cr", "" },
		{ 50, 4, "CQbCRbCKbBybBYbB8bB6b9wb9Zb7_b79b69b54M4kQ3Mb29b1cr91b9Gb9Rb8rb8Qb7ub7Ub78b6pb6Nb5Xb4cb44b3mb2fb1dQ1ME72b6ob6mb6Tb5_b5lb5fb5Mb5Cb53b4Gb38b2fb2Yb1gb1NV00050b4tb4kb4Ib4Ab44b3_b3rb3lb3Nb2Xb1yQ1ib1Nb!200039b2ub2jb2Zb2Yb2Vb2Sb2Mb2Hb1nQ1gM1VQ!40001kb1Xb1OQ!30001PE1WE1RX!60001Lb!_000!_000!v000", "" },
		{ 50, 14, "!_000!_000!60001Z9!E0001M92On!E00029n35h!D0001Nc2Bc36f!E0001vc2s1!E0001g12Pf!F0001yk!F0001YS!W0001N1", "" },
		{ 50, 15, "!F0001N1!m0001R11l1!D0001OK1vK2ON!B0001NK1jy2Kd2p-39J!A0001rh2F82r-3A73b73zJ!90001nK2br3Hy3sy48y4ZT4o-!80001UN2NQ3LM4CM4y85Hy5qy6Ly!70001N820y35F4BF5DQ5_F6ky7YT81p!70001Qr2GW3JT4xQ6CM7Xy8EB8lW93m!70001Q82R847M5lM7EQ8ay9KS9gIA9x!70001RX2ay4Ay5ny7AF8XF9GC9smAdC!70001UX2by49y5iy76y8T89MkAISB0-!70001SQ2UF40T5WB6id7yd8i-9kTAh8!70001OX2SQ3mF5B46E47Kd80-8gd9QQ!70001Oy1xB3Hy4Go52y63y6oT7RT82M", "" },
		{ 50, 16, "!70001Oy1xB3Hy4Go52y63y6oT7RT82M!70001QV1rh2eB3TR3my4Zy5RT68y6lb!70001SX1l42K12mj2vo39T3yT4jy5Ob!80001LX1dc1yc2Hh2Xt2qa3CT3_F!B0001bc1xh2EW2Wh2qN!C0001Sf1jf1_128f!E0001T11dc!_000!_000!f000", "" },
		{ 50, 32, "!70001LX1MV1OV1QE1RV1TX1UX1WV1XV!60001KX1MV1NV1PV1QV1TX1UX1VX1XV1ZE!50001LV1MV1NE1PV1QE1SV1UX1VX1XV1ZV1aV!30001KV1LV1ME1NV1OV1QV1SV1TV1UV1WV1YV1aV1YV!20001LX1MV1NE1NE1OE1QE1RV1SV1TV1VV1XV1ZV1aE1Z40001KV1MV1NV1OV1OV1PE1QE1RV1SE1TE1VE1WE1YE1YV1YX1jf1KE1ME1NE1OV1QV1QE1QE1SE1TV1UE1VE1WE1XE1WE1VV1ZX1mK1LE1NE1OV1QV1RV1SE1SV1TV1UV1VV1WE1WE1UE1TE1TV1dX1r41NE1OE1QV1RV1SE1SE1UX1VX1WV1XV1YV1XE1UE1NE1Uo1i42HS1NV1PE1RV1SV1TV1UV1WV1XE1YE1ZV1bV1YV1PV1Lj1jf2BW2fm1OV1QX1SV1SV1UV1WV1WV1WE1XV1cX1cV1bX1Vr1q12JB38p3dW1OV1QV1SV1UX1WX1XV1VV1VV1aX1g81fX1eX1lN2Ql3Fy49S4671PV1RX1TX1VX1XE1YE1WV1WE1ey1u11sf1w82nT3Qd4LF4uT4fS1QV1SX1UX1WE1YE1ZE1ZV1by21c2Gl2cM3HM40k4Ly5Ab5sy5dW1RV1TV1VE1XE1XE1YE1ZX1nN2UN37x3t84ia4tU5Cb62b6q86gm1RV1TE1WE1WE1TE1UE1WE1kf2Mu36I3xS4tS5CF5_b6nx7LU76I1SV1UX1UV1LV0001NV1OX1ah2Ef2xS3t-4s-5ky6ex7DD7dU7TI", "" },
		{ 50, 33, "1SV1UX1UV1LV0001NV1OX1ah2Ef2xS3t-4s-5ky6ex7DD7dU7TI1UX1RX!50001YK2Ll34d43y59-6Ad7EY7lD7XC1QX!70001d42Rj3Cd4Qy5nS6oB7pk7Eu!80001ht2QY3BT4iy66S74_7eu6-Z!70001QV1wJ2fD3ZF4zy6MB7FU7KJ6h8!70001U81_72jd4Cb5Sb6pa6-D6_a5wb!70001V821d3Py4oQ61-6zC6zC6dx5UM!70001c82fy41T5E-6B-77-6sF5oy4hy!50001KV1f82ZT3dd4lk5CC5Td6K85c84rT3lF!50001WV1v-2xT3px4QQ53m5C_5Hy4fF3-y2-Q!50001TX1vD2cT3WD3hx44x48m48F3XQ2q821b!50001P81uD2WD3CD3K73I73IC35F2RM1nM1QE!60001L81oT2Qp2SC2QC2Q_1_Q1Ob1LV!90001Q61Yh1aS1TK!s000", "" },
		{ 50, 37, "!o0001Pt!F0001xf1hc1W1!D0002pK2B91x11rJ1nh1f11cc!A00038z2RK2VZ2ON2BN1zh1cc!80003to3t43Jj3Eo2sR2ZR2HZ1sh!80004Io4Ao43o3oo3Vo34o2jo!90004_o4jo4ao4Co3to3Vt34o2do0001Lf!60005eY5QY58Y4kr4Jr3po3Po2_o!800063D5rY5ZJ55U4gY46R3Zo39o2Xo1uj1Tc!50006OD6Ba5xU5UC4-74St3kR3Bo2bo1-j1Vf!50006gU6SU6BU5hC5774UD3pu3NJ2mY24u1a1!50006sI6YC6F75mU5CU4WD3sk3YC31Y2KR1a4!50007276j76P75wU5OD4l743C3eI3Ik2ct1rt!50007A76w76cU67D5ZD50D4QU3wC3XC38D2Sk1pK!4000", "" },
		{ 50, 38, "7A76w76cU67D5ZD50D4QU3wC3XC38D2Sk1pK!40007C76wC6fC6775tD5L74i74DU3pU3PU2-U2QN1w11P1!20006zC6nC6aC69U5xD5gD5574b74AD3jU3LU2na27m1bf!20006sC6hC6S76DD5_D5lD5SU4y74bU4AD3gD38a2UD1qk1MZ0000006m76b76Q76Ea67D5tU5cU5JC4yC4XD46D3aU31C2TC1mh1OZ0006iU6X76O76Fr6Br65C5v75dC5HC4t74UU41D3YD30U2QN1oK1Qt6lr6aa6QY6Ko6Fo6AJ64I5xC5cU57C4lI4FU3kU3GU2-72R71pm6pr6fr6Wr6Qo6Lo6Go6AI67C5z75T74-C4V73yD3RU3DU3272SI6vR6kR6do6Zo6So6Nt6HJ6DD6AD5pC5II4qU4LD3kU3Ua3Ka2vI6yR6qR6jo6jo6go6at6Vt6NU6HD63D5h758U4ha4BD3oD3aD3FU72o6vo!26po6mY6gD6Z76RU6ED5sa5TD5174YU48D3rD3T77CR71o6xo6yo6zo6ta6ja6dC6WI6P75xU5YD5ED4m74MU41D3b7__07Bo75R75o77o73Y6sa6h76aI6TC6875f75IU4yU4aU4CD3p7__0__07Gt7Eu7Gu7D770U6rU6jC6bC6EU5l75RC55C4n74T7457!2__07NZ7Nu7IC7B770U6uU6iU6ID5sU5ZU5GU4-C4fC4I7!3__07QJ7HD7BU7276uU6jU6ND60D5kD5QD5FI4_C4fU!4__07FU7BU70D6rD6g76TU68D5tD5aD5QI5HI50U", "" },
		{ 50, 39, "!4__07FU7BU70D6rD6g76TU68D5tD5aD5QI5HI50U!5__06-C6u76lU6c76RU6GD60D5mD5b75U75LJ!5__06ZC6T76RD6K76DU6CD6CD5yU5oC5h75aU!6__06ED6AD66U64D64U6576675-75vC5oU!6__06IU6CU69C68U67C68I68766D63a5_D!7__06HD6FC6E76D76CC6C769U66U63U!8__06M76L76JD6H76GU6DU6AC667!9__06S76QD6ND6LD6Ha6E76A7!B__06UD6QD6La6HD6CU!C__06YU6PU6ID6BU!F__0677!___0!b__0", "" },
		{ 50, 41, "!M__05ka5jD5nC5vU5xD5vC5mI5iU5ca5XD!4__05dU5cD5bD5aD5d75jD5oa5lC5gU5cD5XD5R75LU5nU5iD5cD5ba5ZY5XJ5WJ5Ur5Wt5ZY5dY5eJ5ZY5VD5RC5L75I75mD5gU5cD5ZY5VY5TY5Pr5NY5No5Ot5QJ5RY5QD5PU5K75EU5AD5nU5f75bJ5VJ5RY5PY5Mk5IC5HC5FJ5HY5KD5NU5MU5F75BU58U5nU5g75Za5TJ5QY5MC5HI5FC5CC59C58J5CD5HD5JU5E75BU55U5oC5hC5Za5RD5N75I75EC5A757753C51k53D58D5DU5Bk58D50a5o75gI5XU5RD5LU5H759I54U4-U4t74r74oD4zU51U53u51Y4wa5kU5cI5V75PU5J75CI55I4zU4pU4hU4WU4VD4eD4pD4wJ4yJ4vD5QU5JC5ID5G75AC5474uD4fa4Ua4FD47D4674JU4RD4aY4et4iR56D54U55D5574zC4pD4aD4KD44U3oD3l73k73u745D4DY4IY4LR4m74mC4kC4g74a74TD4DD3v73h73RU3MU3NU3X73kU3sD3xY3_k4F74FC4JC4G74F745D3p73VU3Ga33D2-U30U3BU3O73WU3aD3fU3oU3qU3sU3sD3sU3eU3LU3Aa2va2jD2eD2iC2xI36C3B73FI3J73OU3P73RD3RJ3QJ37U31U2qa2bU2OU2F72KC2gI2sC2wD2yC2_72uC2vD2zD2_J2wU2q72jU2VU2G720m1oS1x_2Gm2cC2gD2hD2hS", "" },
		{ 50, 42, "2uC2vD2zD2_J2wU2q72jU2VU2G720m1oS1x_2Gm2cC2gD2hD2hS2JN2IS2La2Rm2Rm2PU2KU25m1uf1gc1Xy1at1rf28f2CN2C72B11kN1ih1lm1mK1mj1p_1sh1lc1Yc0001LX1PV1Rt1df1h11ij1jj1L81K81NE1MV1QV1V41X11Qc!60001LV1ME!_000!_000!_000!S000", "" },
		{ 51, 2, "1ff!F0001l6!F0001VM!F0001OX!_000!r0001iF1YF!E0002gM2WF1ob!D0003mb3TM2kb1Sb!C0004tb4Tb3jb2Lb1PQ!B0006Fb4_b4UQ3Hb2Eb1RQ!A0007qb6Rb59b4DM32M25F!A000Arb8Ob62M4aQ3UF2IF!A000", "" },
		{ 51, 3, "Arb8Ob62M4aQ3UF2IF!A000D7B9rb6md4mB3MM2JF!A000EgfAF678l5593J82BF!A000G81Bdz7az5Oz3Mf27B!A000HFfCC18595T93Gz28z!A000Iv1DV18Vz5r13Tz2Dz!A000JG9Do98-95pf3b92F9!A000JO9Dy99Tz5dz3nn2Qn!A000GtnBvz8q15Qz3qn2Tn!A000DI9Agf7m15Jz3cn2P91Oc!9000AVn8fn6xz4qf3Xh2Xc1Xc!90007Fn6in5Jh4RU3S_2ON1Sc!90005P15L14xK4K_3Q12L1!A00042f3tf3U13JN2in1tc!A0002aK2Ll2Eh2Qh2Cf1af!A00023Q1r61b11p11gf!B0001cr!F000", "" },
		{ 51, 12, "!_000!_000!60001ef!E0001fm2OK!D0001cK2Ih38z!C0001sW2RK3Rn4Pn!A0001O11n92kN3W94on5pn!90001Q11qz2m93e14on64n7F9!90001Qc2593H94fn5yn7Z99c9!90001Ol2bz4995sn7-9AL9CKn!90001SB2l14S96qz9OnBrnDTz!90001ad2o94u97W1AJ9CqzGz1", "" },
		{ 51, 13, "!90001ad2o94u97W1AJ9CqzGz1!90001ay31z55z7WfAczES1Ill!90001ad2-95797VzA_nF3lJvy!90001df2r95297OnB0nERhJT1!90001nc2r950n7LnAP9D41Et9!90001rf2d94ez6iz9E1AUfB-f!90001dK2Rn3oz5uz7b18_19If!90001V82Hn3Qn4xz6Mz7W17p1!A0001ic2dn3q94xn66160z!A0001MK1p12az3Xz4jz4yN!B0001N11m12S13W13mf!D0001q12O12N9!D0001M11l11S1!E0001M1!p000", "" },
		{ 51, 14, "!_000!M0001LZ1Pr1Ur1O60001U11Zf!80001nf2Pl2Nl2V12U12a12hN2cf1Z1!60001Z92bz3LN3eN3s13yf3w13mW3Xf2O91Vl1Ty1Ty1R81LE0000002On3Hh46S4QW4yn5J95I14o14bf3rz2az2BK2D42041Zo1SV00035h3w_4hW5Nn6Cn6Yn6g96Kz5fz4uz41z3Wf3Il2vZ2QZ1tR1UV36f4H_5EW6FN7Oh7Qh8397y980z6d15d14kK4Pj3bz34t2WZ1jr2s14215MK6dz7q98kn9c9AAnAe18y17Q16S15Wf4rz3x13742F42Pf3Zz4m16Ez7pn9PnAqnCO1C-fBDz9ez8096u95iz4Wj3a42nJ1yk2sN4015dz7G99CnAjnCO1DL_CRmBIh9p98G96n95G13_j3Et1YS2QS3F14qn6An8AnAGnB-9DOhCKfB7fAR18vz7Hz5nz4Rf3fZ0001v_2jh3w95Fn6Sn8b9AC9BqnAn9AwuAUz99z7cz68z4j13_J1N11o12Bf0004M15dz6kz8Mz9u9AJ1AZz9v98h97Jz62n4X13x7", "" },
		{ 51, 15, "1N11o12Bf0004M15dz6kz8Mz9u9AJ1AZz9v98h97Jz62n4X13x70000001df0000004V15j16qz8Mz9799Gn8N979z6Az4nn45C3YC0000001LN0000003Rf4i15hz6tz7d17vn6sz61159z47W3gU3971l11rN1uj0001Ud29z3Wz4bn5Uz5z16Uz5nz4o140K3Y73872e_2ON2TR2RN1af0001j12N13Nz4Vz4hW4kh4K13ih3DS2m72KS1-h39J3FJ3Ay2Ry1vK2Qf2z43Uj3tf3Q13Qz3An2b92Rk1_S1kf1W13zJ43_42F3RM36j3TR3b43kf2Yz2D11-11u91j11ZW1Pf0000004o-53S51M4Tb40B4143zl2s91jz1X11ec1rz1Yd!30006Ly6Sy6Ry64M5fF5844yB4Mi3D12ff2Xf2ic2Dz1bd!200081p83S8AM7my7M86aF63y5XF4uM4P64E93w93D92Hn1UN00000093m9BQ9Lb98Q8ny8M87eM7AQ6ib66Q5Z65E94Lf3I927z1O1000A9xAUFAVbAHbA7Q9pF9LM8wy8aF7_b7DQ6WB5Nf48f2wK2411PfAdCBM-BpJBgMBVbBFbAsbAfMAN89lM8qT7jT5ri4U132h2DK1V1B0-CETCkSCrSCx8CnMCSbCObCHMBGQA8M8ay6oy4w63Jz27h1Q1Ah8BJyBzxCAUCS8DKaDZaDa8Da8BuyAcy8vy6uy4_F3Wi26c1P19QQ9yFAaQBGxBdFCoMDQFEMQEtFCpyAiT94y6-y54M3bb2861Rc82M8ey9IMA0bAdMBbyCTFD4TDjFCWbAmQ8yy6yT57Q3MQ26i1Sc", "" },
		{ 51, 16, "82M8ey9IMA0bAdMBbyCTFD4TDjFCWbAmQ8yy6yT57Q3MQ26i1Sc6lb7JF7-y8lM9Mb9_FArQBLQBvyBAb9ab7tF6AQ4TM3ET22i1Rc5Ob61b6f87PF84b8kb9GQ9mbAIQ9tb8Ib6mF5Fy4DT2xT1vl1Nf3_F4kb5HF5sb6ab7Ab7jQ8JM8nb84b6lb5Hy4MT3TT2EB1kc0002qN3ap3vy4RF4xb5eb6Jb6nT7JQ6Wb5NM4Ny3Xy2gy20f1bc00028f2hW2vS2vM3Qb46Q4kF5IM5jF4v84BQ3Ob2bM21Y1Z10000001dc1nN1ym20W2B-2qx3WT40y4883j83Ax2ZB22p1Uj!40001Mh1c11of21W2g_3FS3PU34C2XW24f1Vh!70001Sf1Yh1v_2L72a72Vm1-f1af!A0001Lr1XN1th1_f1V1!D0001LK1Vc!J0001NE1ME1LX1Qy!C0001VV1Vb2YM2yT!B0001UV1lF2-83zr4Vr!B0001cK2N_3Om4It4qr!B0001sc2VW3Wj4YZ4yo!B0001sc2YW3Y44WR50R", "" },
		{ 51, 17, "!B0001sc2YW3Y44WR50R!B0001v12Zj3WR4PR53R!B0001tc2TW3Sk4Nk53J!B0001kc2O_3N_4Lk4_7!B0001bc2LS3LS4HS4x7!B0001Yc2JS3IC4H74qD!B0001U12HS3FS4EU4gD!B0001cf2F_3Dm4774SU!B0001gf2FN31C3kC47C!B0001Ml1zf2GB2rT38d!C0001Tj1if1s4214!D0001NV1SE1RX!30001KV1LE!E0001LV1MV!E0001KV1MV1PV!E0001NV1QV1LV!D0001LE1OE1LX!8000", "" },
		{ 51, 31, "!V0001KV!80001KE1LV1LX1LV0000001MV1OV!60001KE1LV1MV!21NV1MV1NX1QX1OV!30001LX1MV1ME1ME1NV1OE1PV1PV1QX1RX1RX!30001KE1MV1NX1OV1OE1OE1PV1QV1RV1RE1SV1TV!30001KE1ME1NX1OX1PV1QE1QV1RV1SE1TE1TE1UV1ME!30001ME1NV1PV1QV1RV1SV1SV1TE1UE1VE1WV1QV!40001NV1PV1QE1RE1SE1TV1TV1VE1WE1XE1TV!50001OE1QE1SE1SE1TE1UV1VV1XE1YE1TV1MV!50001QE1SV1SV1TV1UV1VX1XX1YX1aV1ZV1SV!5000!21SV1UE1WV1XV1YX1aX1bV1fV1eV1SE!40001SV1TV1UE1WE1XV1WE1YV1aV1dr1hx1pD1eX1OE!30001TV1UV1VE1XE1YV1VV1W81bK20c2NC2XI2My1dF1NE!20001UV1VV1XE1ZE1YV1V81j_2AW2eN31C3K737x2LY1d8!20001VX1XX1ZE1aV1VX1bf1-72Tu3A43ou41U3e82d81uW!20001XV1ZV1aV1UX1af1wf2Sp39_3sp4Pt4MD47x36M24d!2000", "" },
		{ 51, 32, "1XV1ZV1aV1UX1af1wf2Sp39_3sp4Pt4MD47x36M24d!20001ZE1aE1WX1Yh1y12QB3Dp3y44HR4Kr4Ix3gF2dy1qj!20001aV1XX1Wj1y12Q63ET41t49R4DR4GY3lM2vF2841Uy!20001YV1Wj1uh2Tj35d3-r3vo3zo42o3rr2wy2Gh1dh!30001Z41tK2SZ3BZ3qt3uR3jo3ko3P42yB2Al1jc!40001jf23Z2lR3VR3uR3iR3Vo31t2VB1-j1cc!50001mK2HR30R3bY3ar3R82FM1hB1ah1Vf!60001r42WR3Ht3ND3AF25b!A0002HS2vU3JD31M2Ab!B0002fm37m3Aa2AM!C0003dW3hU3IU2O-1K8!B0004673pU3Pk2iC1kr1LV!A0004fS4RC3zd2-k2A_1Z8!A0005dW5IS4hT3UT2ZS1ih!A0006gm6AS5Fd44B30S23c1KZ!900076I6gD5QT4Ep3CW2BN!A0007TI71D5lM4MM3CS2B_!A000", "" },
		{ 51, 33, "7TI71D5lM4MM3CS2B_!A0007XC6jJ5XQ4J43DW29W1Lf!90007Eu6QJ5O84H43Dj2JK1Yj!90006-Z5tE4mb3nb2nb1qb!A0006h859b43b2_b1vb1NE!A0005wb4eb3VW2SW1YY1MV!A0005UM4GF3C-28p1Vy!B0004hy3XQ2Wb1bb1NV!B0003lF2pb1lb1QE!C0002-Q24b1RE!D00021b1OE!E0001QE!_000!a000", "" },
		{ 51, 38, "!_000!K0001Qt!F0001pm1Yf!E0002SI1wN1bf!D0002vI2JI1oh1Vf!80001Lh1Tf1VN0003FU2hI1yC1Wh!70001Wf1nc1v_1sK1Xf3T733C2NC1hI1Mj!50001Uf1vf2Dh2I72Eh1tc3b73CC2jC20I1mc1f11Vf!20001RK1sf2IN2YD2YD2UD2Bf3p73K72rU2O72CK29f1_f1Zf0001Oj1n12FN2YD2kD2kU2fD2Qk4573f73ID2qa2YD2WD2TC25f1e11m12OW2aU2qD2xa2va2r72eU4I73-73dU3JD2_D2pD2jU2U729h2Qm2c72q730U39D35a2_U2oD4fU4L73xU3hU3TU3FU2_U2pa2bD2lC2xI31C3E73MU3IU39U2wD50U4iY4OY46D3s73a73M73972yU33I39I3HC3QU3XU3RU3JU35U", "" },
		{ 51, 39, "50U4iY4OY46D3s73a73M73972yU33I39I3HC3QU3XU3RU3JU35U5LJ53o4mt4Xr4Gk3-73hk3Uk3H73IC3N73T73cU3g73ZC3Q73Da5aU5Or55t4sY4cY4KJ41k3pJ3eJ3Za3da3j73pU3n73dC3U73Ia5oU5gY5RJ5CJ4xJ4eD4LD48Y3xa3pa3va3uD3uD3tU3j73aU3La5_D5uU5jU5TD5A74u74bD4PJ4CY44a45D3zD3sa3ra3kD3bD3PU63U60U5u75h75Q758C4s74eJ4RD4ID4DU46D3ya3pa3iD3ZU3P766762U5x75lI5X75E74y74mD4YD4LD4FU49U3_a3ra3hD3YD3RI6A764U5z75n75Y75IU5074qD4eD4RD4GD4973_73ra3iD3YD3RC6CU65U5vD5jD5VC5HC53C4t74h74VD4Ka48D3-U3rD3ka3ba3SU6BU5_U5qD5dD5QC5EI53I4s74fI4Ta4Ia46D3zD3rD3mU3ea3WD6775xU5lD5ZD5N75CC51C4qU4d74SU4H748740C3uI3n73iU3ZY__05u75iD5UU5IU5874_U4qU4cU4TC4JC4CU47U3-I3uC3oU3er!2__05Ra5DU55a4z74mC4dC4VC4LC4FD4AD4573-73vJ3ko!7__04dC4aU4RC4MD4HD4Ca47x42r3tR!7__04cC4ZD4XU4RU4QD4La4Ia4Dr42o!7__04cC4dD4aD4XU4WC4Wk4TY4Pr4Dt!8__04fU4fD4d74gI4iC4gJ4dY4RY", "" },
		{ 51, 40, "!8__04fU4fD4d74gI4iC4gJ4dY4RY!8__04g74jU4l74q74tJ4qt4mY4ea!8__04kU4nU4q74wU4_74-J4wY4ma!9__04sI4wC51756756754D4xD!9__04xI52C59U5C75CC5CD55D!A__059D5EU5HC5I75HD59D!A__05CU5I75LI5HC5HU5BD!B__05M75Q75N75I75DD!C__05SU5OU5JU5FD!D__05QU5KU5Ga!E__05MC5I7!F__05NU!___0!K__0", "" },
		{ 51, 41, "!X__05LU5HD!E__05I75ED5875074v74l74dU4kD4tD53J!6__05AD56D51C4zI4rU4fU4Z74eD4mD4zt5Bk5OD5a7!3__058U51U4y74vC4tD4iD4bI4eI4jJ4ut56t5JU5UU5f75fU5fC__055U4zU4u74rI4pD4mD4fC4hI4nJ4yR57R5GJ5Pk5ZU5bU5cC5Zk50a4ua4tU4qU4nU4mD4i74m74rU4-t59Y5GU5PU5WU5XU5WU5VD4wa4uD4sJ4sJ4pU4mU4nD4ta4ya58J5FY5KU5RU5TU5R75NU5MD4vD4tD4rJ4ru4sJ4rJ4vY50a59a5HY5JY5K75K75KC5GC5E75BD4iR4fr4eY4kU4nJ4qt4uJ52U5CU5G75CC59757756I53I53753a4LR4OR4PJ4UU4cD4kR4pt4zJ57U58C51C4y74x74uI4vC4yU4vD3_k41k43U47D4Ca4JY4Uk4aU4nU4nU4fU4gU4e74f74kU4mU4ja3fU3gC3iU3mU3oD3wY43D48I4FU4HU4C74GD4IU4MU4VU4aD4Ya3J73K73LU3Pa3TD3aI3hI3l73nC3p73qC3tD3wD42U4BU4I74JU2_730D31C34U36D3CI3Im3L73PU3S73VC3YU3bD3kD3sU3z73_72hS2fD2gU2iU2lD2qC2vI2z732a35U38I3A73FU3Oa3YD3d73hU", "" },
		{ 51, 42, "2hS2fD2gU2iU2lD2qC2vI2z732a35U38I3A73FU3Oa3YD3d73hU2B12DK2B72ED2HD2MD2QD2aU2m72p72tI2yU31U3673FU3OU3TU1jj1kj1mr1p81rm1tN1v_27U2QU2ZC2a_2fm2la2qa32D39Y3FD1ME1NV1QE1TV1X81af1c11nN22U29_28c2Ch2RD2XJ2rD2-t32t!60001WK1ju1iK1ef1kf20K2DJ2XJ2pt2tR!70001RX1SX1MV1Or1Zf1rN2Dt2bt2hR!C0001QK1sK2IZ2To!D0001PK1sh26h!F0001ff!_000!_000!7000", "" },
		{ 52, 12, "!_000!M0001Qr1Z81Xo1P4!B0001j11vc23h2611-c1wc1Qh!80001ef2Kc2gf34f3IK32j2h425f1Y1!70002OK3C13hn46h4FN3mJ3Qu2Xj1qf!700038z47z4r156u5FK4Zh4343B42BN1bf!60004Pn5In6A96F96Fz5an4jh3nh2rf1xc!60005pn6pz7dz7r97ez6q95l94Nn3Vn2T91Xc!50007F98Mz9an9cz9Pz8916vn5Zn4D931n1-n1Pt!40009c9AwnCX9B_1BSz9kz8K96cn5C93gz2Vn1dc!4000CKnEE9FZ9Eg9De1Bt19_z86965z4b932920f1Nf!3000DTzH91H_9HVBH7KDr1Bo18u96df4wn3Mn2BW1Qh!3000Gz1KzKLUdMH-LLiHZlDglARn7O95Gn3dn2TS1Xm!3000", "" },
		{ 52, 13, "Gz1KzKLUdMH-LLiHZlDglARn7O95Gn3dn2TS1Xm!3000IllMuTMLSMiSLEBGyBCjf9jz7B95Mn3mn2bm1bN!3000JvyOlyMnTM0SK1BFnhBpz9697Bn5Pn3an2Ph1Zc!3000JT1OIhNlBLnBIrKEb1Au98ln6hn4z937h2Mh1Vc!3000Et9IbzJ4iHShE91A-19C96rn5e945930m25m!4000B-fEPfEOfCO1AZz8_17Ez6594q93cK2sm1r1!40009IfAlfBUf9X17v96Xz5Sn4Un3j92wz26n!50007p180f8Gf6xz5j94o93q93F92hz24c!600060z6En6N95M94Qn3Zn2r92A91zf1O1!60004yN4if4cz3zz34n2Mn1i91Tf1Pf!70003mf3Yz35z2V1229!B0002N91yn1Uz!D0001S1!_000!J000", "" },
		{ 52, 14, "!_000!_000!O0001UV!F0001jr1QE!E0002F41f81PX!D0002nJ1x41Y8!D0003Et2P41pf1KZ!C0003fZ2v42IW1gS!C0003_J3TJ2nS29a1bf!B0003x73IC2qU2V722f1Vf!A000", "" },
		{ 52, 15, "3x73IC2qU2V722f1Vf!A0003YC2vC2OU2G728h1g1!A0003972XI21N23N1_f1Wf!A0002e_1th1g11f11Rf!B0001-h1Qj!E0001W1!_000!a0001Pf!F0001V1!F0001Q1!F0001P1!F0001Rc!F0001Sc!F000", "" },
		{ 52, 16, "1Sc!F0001Rc!F0001Nf!_000!g0001MV!D0001T81d81jX1X81KF1Ly1ZT1Xf1Ml1Pl!500027T34T3BT37F3FM3LF3OQ3Uy3Q13Fz39131932n2091Qy1sy2uy4Ay5Cr5Cr57y5D85Dx5Aa59a57m51m4wm4lm4b_3fz2yT3My4Oy5Co5KR5SY5VD5UD5KU5I75H75HC5EU59751U4tU4cW4Vr4tr5CR5JR5QY5RD5Sa5Ra5QU5P75PC5PI5PI5M75G75BU4-D4qr57o5Ho5OR5Qt5Qa5Ra5Qa5QD5Q75Q75QI5Qm5RI5O75JD59D4yo5Co5MR5OR5Qt5Qt5Qa5Qa5QD5QU5QU5Q75QI5QI5RC5MU5EU50R5IR5No5PR5Qt5QY5QJ!35QD5Q75QI5Q75R75M75FU", "" },
		{ 52, 17, "50R5IR5No5PR5Qt5QY5QJ!35QD5Q75QI5Q75R75M75FU53R5GR5Po5Qt5QJ5QU5QU5QD5QD5QU5QD5Qa5QD5QU5QU5LD5FD53J5EJ5Pk5QU5QU5Q75QU5QU5QD5QD5Q75Q75QU5QY5Rr5Nr5Gr4_75EJ5Ok5Q75QU5Q75QU5Q75QD5QU5QC5QU5QY5QY5Ro5Pr5Hr4x75Bk5NC5PC!25Q75QC5QU5QC5QC5QJ5Qr5Qo5Ro5RR5DR4qD55U5IU5OD5QD5QD5QU5Q75QU5QD5Q75QY5Qo5QR5RR5OR59t4gD4-U59U5G75N75QD5QU5RU5RU5RC5Rk5QY5Qr5PR5NR5KR53J4SU4n750C57I5EC5QU5QU5RD5TU5TC5LY5LY5Kt5Jo5Ho5CY4pJ47C4P74g74-C56D53F53M5G85Tx5Mr5FY5Et5Dt5Ao4-Y4kJ4QC38d3Wd3rF3-Q40M3nb3jb3vb41b4Ob4b84RT4GT4hD4WU4KU40721426d2Ly2Ob2Sy2TF2Pb2Sb2Ub2fb2iM2gT2cT3Ty42D3sU3QC1RX1PX1N80000001Tf1cc1XK1YX1RE1LV1TN1mf1vB2w83J-2j-!B0001Nf1Xc1cl1_81ml!E0001Oy!p000", "E0115pKJ01165lD2215qKG2216wcJ2215plE4115xlJ41165lF5115yK" },
		{ 52, 19, "!_000!_000!V0001KV1ME1NE!D0001LV1NV1OV1OV!40001b1!60001MX1OX1PX1QV1TV!30001eh!60001MX1OX1PV1UE1YE1TV!20001sI!50001KV1MV1OX1QV1TE1WE1UX1QV0001Vh26h!50001KV1ME1OV1QV1SV1UV1VX1VX1O81YN29m!60001MV1OV1QX1SX1UE1WE1XE1QV1Zf27I!60001MV1OV1QX1SX1UE1WE1YV1SV1bc27c", "" },
		{ 52, 38, "!_000!_000!O0001Xf!F0001tc1Xc!E0002Bf1oc1Qf!D0002Qk23f1lf1Oh!C0002eU2NJ24h1kc1Pf!B0002oD2bD2Lk24m1mf1S1!A0002wD2ja2V72GC1wf1af!A00035U2qD2bU2PC24h1cc!A000", "" },
		{ 52, 39, "35U2qD2bU2PC24h1cc!A0003Da2ya2jD2WJ2G_1o11Lh!90003Ia33a2qU2cY2RJ2EN1kf!90003La38a2vU2ik2YD2NJ27K1i1!80003PU3CU30U2pI2cD2QU2Gm1m1!80003P73D733U2vC2j72VC2GW1kc!80003RI3GC3572yC2lU2YC2FN1jc!80003RC3JC39D2_72nU2a72Dh1g1!80003SU3LC3BU3072pC2cC2DC1f_!80003WD3N73DD31U2pC2b72C_1hh!80003ZY3QJ3FY33r2rJ2cJ2Gh1j1!80003er3UR3Ko37o2wR2iJ2Gf1kf!80003ko3ao3OR3Dt2_Y2nD2MK1sf1Kh!70003tR3io3Xo3Jt35Y2rD2YD27N1cf!700042o3rR3eJ3RJ3CD2va2cD2HD1xW1Xc!60004Dt41t3n73Y73M735D2nC2UC2CC1x11Z11P81MK!30004RY4DY3-D3iU3S73K731C2nI2WC2FW1zW1pW1th1mc1dc1U11Uh", "" },
		{ 52, 40, "4RY4DY3-D3iU3S73K731C2nI2WC2FW1zW1pW1th1mc1dc1U11Uh4ea4PY4Da3yU3hD3UD3IU32D2oD2cD2N72ED2HU29N20c1t11s_4ma4dY4QY4Ba3wD3iD3XU3KD34D2wa2mU2fD2cU2VU2Nm2FN2F74xD4nD4eD4Pa49D3xD3lD3ZU3ND3ED36D30J2xJ2sD2kD2ba2dD55D4x74oD4cD4OU4E73-C3pU3fD3YD3RY3Lr3GY3CJ33D2wD2vU59D51a4wa4lD4cU4RD4HD45J3yr3rr3lr3ho3co3Wr3NU3G73BD5BD53a4yD4qU4kC4eU4TD4Kt4Br47o44r41R3yo3to3lR3d73XJ5DD5574-U4uD4pU4jU4dU4XR4QR4No4Lo4KR4JR4Eo47R3yY3tJ5FD58C5274za4ua4qD4kD4ht4dR4cR4ZR4Zo4Zo4XR4Tt4JY4DD5Ga5BU56751D4zD4vD4rU4nJ4lt4lR4mR4mo4no4mt4it4gY4ZU5I75E75BC57I5174zC4vC4tC4sC4sY4tY4vt4zY4-D4yD4vD4pU5NU5K75IU5H759U51U4zC4yC4x74yY4_J54t5AY5CD5CD58D4_D__05PC5OC5M75GU58C51750750753I58C5CD5Ia5LD5ND5NU5D7!2__05ID5CU55C51U50D52C5575AU5Ga5OD5Ta5Oa5P75DI!3__059U54C50751I52757D5DD5Ka5Ta5aD5UD5OU5AC!6__050D52757D5FU5LD5Ua5YD5TU5LU58U!B__05UD5WU5S75K757C", "" },
		{ 52, 41, "!B__05UD5WU5S75K757C!D__05R75FD53D!E__059U53k!F__052u!X__05Zk5ZY!E__05VD5VD5Ur5YR!C__05MD5KY5Lo5Oo5Qo5SR!A__05BD59Y5Br5EY5Fo5Io5Kt5Hu5Du5C75E7!5__053a51D52U51U52t55R56t54I51I53D5675AU5CD!3__04vD4ta4rD4qY4sR4uR4vJ4tI4uI4wD4-U52U56U5074qC4eU4WU4ja4ha4fa4fR4fr4hr4iJ4kC4lC4ra4va4z752C4wU4kD4Ya4Qa4Ya4Va4UR4TR4Ur4Wr4YJ4bC4e74kU4sU4w74_74rD4ea4Ta4Ka4JU4HJ4Jr4Jo4Jo4LR4Nk4SC4XU4fU4n74rI4vI4lI4YC4NU4FU3_741J43Y46r47r4Ar4GD4LC4QU4ZD4jU4o74qI4gI4S74IU4B73hU3nU3rk3tk3wJ41Y47a4Da4ID4SD4bU4hU4iU4Z74M74CU487", "" },
		{ 52, 42, "3hU3nU3rk3tk3wJ41Y47a4Da4ID4SD4bU4hU4iU4Z74M74CU4873TU3ZD3f73gC3kU3oU3wa42a49D4IU4SU4YU4WU4O74D747D42a3FD3LD3RD3TD3WU3ZU3gD3qD3_a47U4HU4KU4FU4BU46740D3_a32t37D3DD3Ea3Ga3KD3QU3ZU3kU3uU41U41D3-U3zU3uU3sU3vD2tR2wt2_D30a31a34D39U3HU3SU3cU3nU3nU3m73mU3jU3jU3nD2hR2lR2ot2pJ2qJ2ra2uD30U39U3Ja3Ta3VD3VD3W73XI3WC3ba2To2YR2ct2bY2bY2cD2fa2l72tU30D39a3DU3D73E73I73IC3PD26h29f2Cc2Ef2EN2EC2NU2YU2i72qC!22v72wU2_U3473BU1ff1hf1kc1mc1hf1dN1sS2GU2X72bC2W72W72Z72aD2ia2pU30D!40001OV1Tt1nf29f2BN2Am2972CI2FS2La2UD2jU!60001M41cf1h11j11jc1kc1nc1zK28C2UI!C0001Pc1fc1vN2HC!D0001Wc1ph2CC!D0001R81iK26I!E0001W81sf!F0001ZX!G000", "" },
		{ 53, 16, "!_000!_000!P0001Mf!E0002091s11S1!D0003fz2Z91xc1V1!C0004cW3R92Tn1tc1Sf!B0004-D4Q13Nn2Qn1nc!B00059D4qC4Az38n22n1Wc!A0005EU4yk4WC3sf2ln1e9!A0005FU53Y4bY45t3Jh25z1Oy!9000", "" },
		{ 53, 17, "5FU53Y4bY45t3Jh25z1Oy!90005FD59Y4gt43R3IN26z!A0005Gr57r4dr3_r3Kj281!A0005Hr52o4cR3_r39S22h1Oy!90005DR4-t4WJ3xJ31S20m1TV!900059t4rJ4LU3oU2zS1zm1MX!900053J4fJ48U3f72xx1rx!A0004pJ4Ok3x73B_2Eb1TQ!A0004QC43C3K_2WW1iQ1RV!A0004073W_2iW1sW1aV!B0003QC2o_21h1Yc!C0002j-2Ah1hc!D0001ml1a1!_000!I000", "" },
		{ 53, 19, "!_000!P0001Y11Uc!D0001Mc1t11l11Wc!C0001Nc1-11rf1U1!C0001Nf1-f2111a1!90001Sh!20001R11Zc!90001b11zf26B1Qy!C0001eh28m2TC1_c1Vh!B0001sI2XI2hU2Im1rc1Q1!A00026h2j_34U2i71zW1Y1!A00029m2kI3G73872KS1fh!A00027I2iC3H73X72kC1xm1QZ!900027c2e_3B73XC2yC27W1ec!9000", "" },
		{ 53, 20, "27c2e_3B73XC2yC27W1ec!900022D2YU2-C3G72h_20h1Yf!90001tk2QU2n72ca1-W1gf!A0001wh2G72Ba1wa1UK!B0001ef1tf1eh!D0001U81SN1Lr!D0001WV1RV!E0001ZX1WV1KV!D0001XV1ZV1NV!D0001VX1WV1NV!D0001SV1UV1PV!D0001QV1SE1VV1PE!C0001NX1PV1SV1WV!C0001MX1NV1QE1VE!C0001MX1NX1QV1TV!C0001KX1MV1QE1TV1OE!B0001LV1NV1PV1SV1VX1LE!A000", "" },
		{ 53, 21, "1LV1NV1PV1SV1VX1LE!A0001MV1OV1QV1SV1VV1YV1PV!20001LV1K8!40001NV1PV1RE1TV1WV1ZX1YV1TV1MV1QZ1bf1rc!40001OX1QV1SE1UV1WV1ZV1ZV1VV1Ut1jW2Am2Gf1Zc!30001OX1QV1SV1UX1WV1ZE1YX1WX1aZ1kf25I27c1Tc!30001OV1PV1SX1UV1WV1YE1ZX1bX1hZ1r123K20c1Uf!30001NE1PE1RE1TV1VX1XV1ZE1cV1it1t12111bh!40001ME1OE1QE1SE1UV1WV1YV1ZE1cZ1e11S1!50001LE1NE1PE1RE1TE1VE1XV1YX1WV!70001KX1MV1OE1RE1TE1UE1WE1XV1SV!80001MV1OE1QE1SE1TV1UV1WV1VV!80001LV1NE1PE1RV1RV1SV1TV1VE1QX!70001LV1NV1OV1PV1PV1QV1RE1TV1UV1LX!60001KV1ME1NX1NX1OX1OV1PE1QV1UV!80001KV1LV1LX1LX1MV1NV1OV1SV!D0001LV1LV1NE!N000", "" },
		{ 53, 28, "!_000!R0001LV!F0001PV!E0001LX!V0001LV!F0001NV!y0001bB!E0001VF2Nl!20001MV!90001UV1sy2-S!20001MX!90001Sy27_2zD", "" },
		{ 53, 29, "!20001MX!90001Sy27_2zD0000001KV1NX!90001L41pi2ZB0000001OV!A0001Yf1Nh1Sd0001NV!A0001Th1nf1if0001KE!C0001if1k10001KV!_000!k0001Yf1Lf!D0001Yf29f1lc!C0001jm2Im2b_1ti!B0001w12W_2O_1r-1NX!A0001Pf2DW2dm25_1Tu!B0001Oj28u2lS2AN!6000", "" },
		{ 53, 30, "!50001Oj28u2lS2AN!D0001jT2f420f!E0001N81Th!_000!_000!_000!q000", "" },
		{ 53, 40, "1Uh1UK1Oj1Mo!C0001s_1tK1m11gS1eW1Rh!A0002F72FN29m28D26D20h1p11NK!80002dD2eS2bD2aD2YU2W72LW1rS1ON!70002vU2x72yD2uD2p72l72dD2GU1pf1Sf!60003BD3DD3CC3772-D2rU2i72YI27c1ic!60003XJ3ZD3V73PI38C30U2tC2aC2Dh1oc1Mh!50003tJ3uD3r73h73TC3CC2yC2d72IC1wh1QK!50004DD4DU43U3uD3dU3N736C2q72VU2Jm1ph1R41KV!30004ZU4WU4KU46D3pD3X73GC2-C2k72X72L_1vh1Yd1RE1LX0000004pU4kU4VD4ID3ya3fa3TU3DU2yD2pU2c72VC2071jN1ef1W10004_D4vU4dD4MD44U3kD3bU3TU3DD33a2wU2oC2dC2FI23h1sc1Vf5D75174kU4QU4I73yU3mU3dD3SU3KU3BU33U2z72p72Ym2Gc1rc5DI50C4o74U74LC4B74073sU3jU3d73V73Na3DU3672vU2bC2Fh5AC4zC4n74aU4S74L74FU45U3-73v73qU3ha3Va3NU3CJ2yY2bt58U4yC4q74gU4f74c74WD4QD4IC4DC4773yD3pD3bk3NJ3Bt2uR57C4z74sD4ma4nD4pU4n74gC4bU4V74OU4EU44D3rJ3aJ3Mt34t", "" },
		{ 53, 41, "57C4z74sD4ma4nD4pU4n74gC4bU4V74OU4EU44D3rJ3aJ3Mt34t53D4-74yD4tD4uU4wI4w74rC4mD4kD4ba4Ra4Ia43J3ot3YR3GR53k4_75074-U4_I50I51C50U4xD4sa4mD4cY4RY4GY3-t3io3Ro52u4_750D50U50I53I56C51D4ya4sU4o74hD4XY4NR48r3-o3hR__04_C4-D4zD4y74wC4yC4wa4va4s74p74kU4cD4SR4JR4Ao41o__0__04xa4xD4v74s74qC4qD4q74rC4p74kY4fY4Zo4So4Mo4Ho!2__04oD4k74iC4gI4iD4j74lC4l74lU4jr4io4ko4go4bo!4__04ZC4YC4ZU4c74fC4iC4k74mJ4pR4rR4ut4wt!5__04UD4XU4aC4fC4jC4k74st4uR4yr52t56k!3__04RC4RC4R74UU4Y74eC4jC4qC4wt4_r57r5DJ5I7!2__04OU4Q74RC4RC4U74XU4c74hC4pI4xu52Y58Y5DY5HC4WU4OU4LD4LU4NU4Q74R74UD4WD4bU4f74m74tS4_J55Y5AY5Dk4Qa4KD4JU4IU4LU4OU4RU4Ua4Xa4Ya4bD4gJ4mt4tr4zr53Y56Y4Ka4DD4DD4FU4IU4MU4P74TU4YU4YU4ZU4ZY4bt4gR4mR4sR4yr4FU49U4BD4DD4GD4JD4OD4UC4ZC4Z74VD4RJ4RR4Sr4Yr4fY4mY4B747U49a4CD4ED4JD4QU4VI4aC4UD4MU4GY4DR4Bo4Hr4Pr4YY48745U46a4Aa4DD4JU4RC4UI4PC4HC49741D3_a3yD3_J44D4CD", "" },
		{ 53, 42, "48745U46a4Aa4DD4JU4RC4UI4PC4HC49741D3_a3yD3_J44D4CD42a41D42D46a4AC4FI4KI4KC4CC4373x73qD3ka3gU3g73iU3qD3_a3-D3_C41D45C47I4CC4673_73r73iU3bD3Ra3N73J73MU3SU3vD3v73v73x73z73_740C3t73jD3ZD3PD3FI38733I2-C33C3BC3nD3o73p73p73pC3p73jU3Za3Ra3GD34U2zU2t72q72oU2m72vC3ba3dC3eU3eU3e73aD3PD3FU38730D2r72k72TW2Wm2U72U72jU3PD3RC3SC3T73SD3FD35U2z72s72lU2b72M71s_1o124N2B72ZU3BU3F73F73FU3AC2-C2sI2lI2fC2JW2EN1oh0001L81c81tu2IU30D37C34C3072xC2pU2hC2VC20U1fh1d11OK0000001UE1mN2DN2jU2zU2-C2v72o72f72JW1qh1L4!40001NE1if26f2UI2pU2uU2pU2i72JU1hK1Lt!60001S41pf2HC2eC2oa2jD2MD1mk1Nr!80001V82CC2cC2ia2dU25D1cK1K8!900026I2V_2aU2T71-K1Zf!A0001sf2Bh2FC28h1q11RN!A0001ZX1qm1sf1m11SN!C0001ZE1WX1Lr!C000", "" },
		{ 54, 23, "!g0001bf2Bj1Ob!C0001N41yf2cr2Sy1R8!B0001Vr20B36M3ED2Jd1Wd!A0001bX0000003XU2__27c!A0001VX0000003gD3JS2EW1Kc!90001V82DT3Xa3eD3Y72ZS1a4!90001T82B-3La3bD3j735-28T!90001P81_-3B-3d73t73NC2hU1xK!90001L82SF3Ga3ax2-Q29d1Tf!A0001eM2YM2qx21l1Sf!C0001fF1nM!_000!7000", "" },
		{ 54, 25, "!_000!K0001LV!30001Uc!A0001RE!20001Sc26c25f1UK!80001QV!20001a12311pf1P8!80001OX!30001fl1ay1NX!80001NX!20001KE1bV1TX!90001OX1LX0000001RE1VV!A0001PV1MV1LV1K81Qt1Ny!A0001OV0000001f41kf1bf!A0001MV0001Nj2Kp2Nm25N1c1!90001LV0001Xf2PD2Va21S1Z1!90001MX0001c_2Tk2Na1tD1QN!90001OX0001zh2dC2P71p_1M8!9000", "" },
		{ 54, 26, "1OX0001zh2dC2P71p_1M8!90001TX1aN24_2YN2Qf1nc!A0001UV1Ot1ff22f1vc1Q1!A0001SV0000001Qf!C0001RX!F0001QX!w0001g123B!E00021k2fW1xK!C0001Lc1_h2hk1wW!C0001Tc24c2jW27_!C0001Of22m2jm2941Mj!C0001ph2MB1cb!D0001Of1l8!d000", "" },
		{ 54, 28, "!J0001SV1VE1XV1SX!B0001KE1eE1j81vS1lh1Ny!A0001UE1rx2EC2jC2UN1jl!A0001YV1rX21a2Va28y!B0001VV1qV1jX1va1R8!C0001iE1dE1WX!D0001KE1KE!_000!W0001bB1Lc!E0002Nl1zc1Sc!D0002-S2T_1n_!D0002zD2UW1nc!D000", "" },
		{ 54, 29, "2zD2UW1nc!D0002ZB2Lc1Zc!D0001Sd1c1!_000!_000!_000!y000", "" },
		{ 54, 40, "!_000!_000!w0001Vf!F0001rc1U1!E0002Fh1wc1X1!D0002bt2F41tf1T1!C0002uR2Zo2AR1ph1cf1U4!A00034t2pR2SR27R1zr1rr1hm1Rh!8000", "" },
		{ 54, 41, "34t2pR2SR27R1zr1rr1hm1Rh!80003GR35o2pR2Ut2Lr2Dr22a1tN1cc1Wc1Qf1Uc1Qf1MR1LX0000003Ro3Io3Ao2st2jt2br2Ta2ID25f1yf1vN1xh1xf1pf1f41V80003hR3YR3Oo3Et35J2zJ2pa2ea2VU2OD2KD2MD2NU2D72471sh1Yf41o3rR3jR3bR3St3JJ3AD2_a2tU2oU2kD2kD2g72WU2JU28N1vK4Ho4AR42R3wt3na3iD3XC3NC3G73BC36732C2z72q72d72Q72EC4bo4Xt4SR4IJ4ED46D3wU3kC3eU3a73WU3P73IC3672vC2iU2bU4wt4vt4pt4jt4fD4W74L74974273-U3uD3na3fU3QU3DU2_U2wU56k57U55U54D53U4yC4lC4a74TC4PU4ID49a41U3rC3cU3N73GC5I75KU5LD5ND5R75N75BI4-C4tC4q74lD4YD4OU4FC42C3t73k75HC5P75W75Z75b75dD5XD5MU5Fa5BD5674z74o74dJ4Sk4FJ47k5Dk5J75S75Z75bU5iU5ga5ZD5Sa5Ra5N75H75BU51Y4tJ4hJ4ZJ56Y5CU5LU5UU5dU5iU5iU5fU5cU5YJ5XJ5RJ5Mt5KR5Ao51Y4ta4yr50U5AU5KU5TU5cU5ck5bJ5ZJ5YZ5XJ5YJ5TR5RR5PR5IY58a4mY4sD4_U58U5ID5QD5UY5UY5Ut5WJ5XJ5Y75Za5Xa5Wa5TD5N74YY4gD4mU4w75375DD5Ir5JY5KR5OR5SY5Vk5XD5aD5aa5Xa5T74CD4MU4Ya4hD4rU4_U55r57r5AY5FU5LC5PC5RU5SU5WU5ZU5W7", "" },
		{ 54, 42, "4CD4MU4Ya4hD4rU4_U55r57r5AY5FU5LC5PC5RU5SU5WU5ZU5W73qD3-74CU4Oa4ba4pa4wr4zr50Y57U5DI5IC5KU5JU5NU5RD5S73SU3c73t744U4Ka4ZD4mU4rD4uD4-U55C5AI5E75DU5DU5Ia5NU3BC3LU3b73r747U4MD4ZC4lD4oD4vU4zU4-D54U54755U57D5BD2vC33U3MU3b73v748U4MC4ZC4jD4qD4uU4rU4tU4uU4uU4xD4-D2jU2tU37U3NU3h73_C4C74PU4bU4j74oD4lD4iU4gU4hD4hD4kD2ZU2pD32D3HU3a73x749I4LI4U74b74gU4cU4YU4VU4TD4TD4VD2IU2l72z73A73RD3nD3xI43I4D74KD4OD4KD4H74EC4ED4FD4GU2DN2gC2sC33C3Fk3WD3hC3nI3w743U46D42U3_73-U3-D3_73_C26f2VW2jJ2rt30R3FJ3P73WC3b73jC3pk3mI3kC3kU3j73jC3lC1pf2Bj2Qt2Yt2io2tR34Y3AD3GC3MC3RY3Tk3TI3SC3T73SU3TU1V81r423u2Ft2Po2ZR2jr2sr2yD30U32Y34Y37a39C3BC3CD3BD0001SX1Xh1j129j2OZ2Wr2Yr2fY2ga2da2ha2ka2ma2o72oD2pU!30001Yc1-f2Ij2Nj2Lm2HD2BD2HD2La2Na2OD2PU2MC!40001Yc1vc1vf1tf1qf1n41pN1th1vf1vf1x11th!50001Uc1S11Rf1N41LX1L41Oc1Qc1Pf1Q11Nf!G000", "" },
		{ 55, 21, "!50001Lf1of25D2Bh1mc!B0001Rc26c2gm2eC2AN1i1!A0001Qc1uc2W_2iC2CI1jm!A0001Mc1uc2LW2fC2311Kf!C0001s11wh!_000!_000!_000!I000", "" },
		{ 55, 41, "!o0001Yf1Rc1Qc1S11Rf1Q1!A0001vK1rf1r11sc1sf1r11Z11My!80002EC2AI2Cm2E_2E_2Eh1yh1ch1RX!70002bU2WC2UC2VI2RI2P72MD1zC1eh1NZ!60002wU2r72qU2nD2hU2aU2SJ2N422f1g1!60003GC3CD37a35D2xD2pU2fY2Vt2LZ24K1lf!50003k73cU3Wr3NY3Dt31J2tY2dY2Uo2Ko27j1gf1K4!300047k3-73tJ3ko3WR3KR36t2uJ2eY2To2Ko22K1cf!30004ZJ4QJ4HU47Y3uo3eR3NR37Y2tY2cY2So2LZ1-f1bf!20004ta4iU4Y74QU4At3tr3cJ3MJ33D2pa2aD2SC2A11ic!200058a4_74oC4eU4Pk47r3rr3aJ3EU2wD2gD2VC2C11kc!20005N75F754C4t74eD4Na42a3kD3QC3672o72b72GK1qc1Oc0000005T75Ka5BU5074kD4Ta4Aa3rD3XI3DC2wI2gI2PC21W1bh0000005W75OD5FD56U4rC4bC4IU3-D3f73KI31I2oC2W72871om1UX000", "" },
		{ 55, 42, "5W75OD5FD56U4rC4bC4IU3-D3f73KI31I2oC2W72871om1UX0005S75L75D759751C4mI4VU4CU3sU3WC3BC2x72j72Q721W1WN0005NU5J75GU5C75374y74h74O74373iC3O736U2rU2gU2HN1nf0005BD5DU5CD57U51U4_D4s74ZI4Fk3w73ZC3GU2zU2iU2V724h1af4-D4_U51D52D53D53D4xU4j74QU45D3m73RC3772m72X72G71vN4kD4oD4qa4rU4u74yD4sD4hD4YD4Ga3wD3c73HC2y72eC2M723U4VD4YD4cD4fD4hI4lC4hD4aa4TU4LD43D3kD3PU37U2oC2bI2K74GU4H74KC4MI4QC4TC4T74QD4JD49a41D3hU3Oa3Aa2wU2i72U73_C40D40742I46C49C4AU49a44a3za3sD3aa3Ka35a2nD2bU2UC3lC3kD3lD3mU3oC3q73tD3ta3rD3kD3fU3UD3FD2u72eD2Ua2AN3TU3SD3PD3QD3TC3V73WU3XU3U73PC3M73AU32C2gI2SD2E_1lf3BD39D36D34U3673A73AU39739C36C3172y72qC2VC2GS1mh0002pU2nU2oU2lU2lU2kC2j72j72iU2i72hC2eC2ZC2FI1rh0000002MC2LU2MU2OC2JC2GI2HI2GC2H72FC2FC2D72AC1rN1Oh0000001th1sh1r11r11ph1nh1mh1lf1kh1lf1mN1nW1lr1Lt!20001Nf!W000", "" },
		{ 56, 31, "!_000!_000!-0001PE1UE1NE!B0001Ly1Zl1mj1oW1gc1Wf!A0001W11t127C2Ba1-_1sc1Zc!90001ef23f2K72aU2N725W1jc1Lf!80001Qf1m11vK2AC1x_1zf1dc1LK!90001RK1Yf1f_1lh1rf1df1M4!6000", "" },
		{ 56, 42, "!o0001af!F0001vN1Qt!E00023U1iY1KX!D0002K720W1ky1ME!C0002U72I_20f1do!C0002UC2J725N1gf!C0002AN22h1_N1gc!C0001lf1cf1c11T1!_000!o000", "" },
		{ 56, 59, "!_000!_000!_000!_000!W000", "22214KH23223mQ" },
		{ 56, 61, "!_000!_000!_000!_000!W000", "25223mO27214KH" },
	},
}
]=] },
{ place = "ReplicatedStorage", name = "SeaField", class = "ModuleScript", old = 24828769, source = [=[
--!strict
--!optimize 2
--!native
-- Purpose: seabed height, distance to the shore and region weights for any place, from baked grids.
-- Dependencies: SeaConfig, SeaBedData, SeaShoreData.
-- Public: bed(x,z), shore(x,z) -> distance, seawardX, seawardZ, weights(x,z,out), region(x,z), deepness(x,z), hold(x,z).

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local BedData = require(here:WaitForChild("SeaBedData"))
local ShoreData = require(here:WaitForChild("SeaShoreData"))

local SeaField = {}

local floor, sqrt, exp, clamp, huge = math.floor, math.sqrt, math.exp, math.clamp, math.huge
local REGIONS = Config.Regions
local COUNT = #REGIONS

local DIGIT = buffer.create(256)
do
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, #alphabet do
		buffer.writeu8(DIGIT, string.byte(alphabet, i), i - 1)
	end
end

local function decode(data: any, chars: number, value: (number) -> number): buffer
	local text = buffer.fromstring((string.gsub(data.Text, "%s", "")))
	local n = data.Width * data.Height
	local out = buffer.create(n * 4)
	for i = 0, n - 1 do
		local v = 0
		for c = 0, chars - 1 do
			v = v * 64 + buffer.readu8(DIGIT, buffer.readu8(text, i * chars + c))
		end
		buffer.writef32(out, i * 4, value(v))
	end
	return out
end

local bedGrid = decode(BedData, 1, function(v)
	return 24 - (v / 63) ^ 2 * 344
end)
local shoreGrid = decode(ShoreData, 2, function(v)
	return v * 2 - 400
end)
local BW, BH, BC, BX, BZ = BedData.Width, BedData.Height, BedData.Cell, BedData.X0, BedData.Z0
local SW, SH, SC, SX, SZ = ShoreData.Width, ShoreData.Height, ShoreData.Cell, ShoreData.X0, ShoreData.Z0

-- Height of the seabed at a place (coarse: 100 studs; the server's raycasts have the last word for footing).
function SeaField.bed(x: number, z: number): number
	local fx, fz = (x - BX) / BC - 0.5, (z - BZ) / BC - 0.5
	if fx < 0 or fz < 0 or fx >= BW - 1 or fz >= BH - 1 then
		return -320
	end
	local ix, iz = floor(fx), floor(fz)
	fx -= ix
	fz -= iz
	local at = (iz * BW + ix) * 4
	local a, b = buffer.readf32(bedGrid, at), buffer.readf32(bedGrid, at + 4)
	local c, d = buffer.readf32(bedGrid, at + BW * 4), buffer.readf32(bedGrid, at + BW * 4 + 4)
	local top = a + (b - a) * fx
	return top + (c + (d - c) * fx - top) * fz
end

-- Studs to the nearest shore (sea positive, land negative) and the direction that leads out to sea.
function SeaField.shore(x: number, z: number): (number, number, number)
	local cx = clamp(x, SX + SC, SX + SC * (SW - 1))
	local cz = clamp(z, SZ + SC, SZ + SC * (SH - 1))
	local fx, fz = (cx - SX) / SC - 0.5, (cz - SZ) / SC - 0.5
	local ix, iz = floor(fx), floor(fz)
	fx -= ix
	fz -= iz
	local at = (iz * SW + ix) * 4
	local a, b = buffer.readf32(shoreGrid, at), buffer.readf32(shoreGrid, at + 4)
	local c, d = buffer.readf32(shoreGrid, at + SW * 4), buffer.readf32(shoreGrid, at + SW * 4 + 4)
	local top, low = a + (b - a) * fx, c + (d - c) * fx
	local gx = (b - a) + ((d - c) - (b - a)) * fz
	local gz = low - top
	local g = sqrt(gx * gx + gz * gz)
	if g > 1e-3 then
		gx /= g
		gz /= g
	else
		gx, gz = -1, 0
	end
	local far = sqrt((x - cx) ^ 2 + (z - cz) ^ 2)
	return top + (low - top) * fz + far, gx, gz
end

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local INDEX: { [string]: number } = {}
for i, r in REGIONS do
	INDEX[r.id] = i
end
SeaField.Index = INDEX

-- Region weights at a place, worked out from the seeds (slow; only for the cached corners).
local function measure(x: number, z: number, out: { number })
	local s = Config.Sunless
	local r = sqrt((x - s.x) ^ 2 + (z - s.z) ^ 2)
	local ring = 1 - smooth((r - s.rim) / 500)
	local sunless = 1 - smooth((r - s.inner) / (s.outer - s.inner))
	local east = smooth((x - s.eastFrom) / 1500 + 0.5)
	local best = huge
	for i, region in REGIONS do
		local near = huge
		for _, seed in region.seeds do
			near = math.min(near, sqrt((x - seed[1]) ^ 2 + (z - seed[2]) ^ 2))
		end
		out[i] = near
		best = math.min(best, near)
	end
	local sum = 0
	for i = 1, COUNT do
		out[i] = if out[i] == huge then 0 else exp(-((out[i] - best) / Config.RegionBlend) ^ 2 * 3)
		sum += out[i]
	end
	for i = 1, COUNT do
		out[i] *= (1 - ring) / sum
	end
	out[INDEX.sunless] += ring * sunless
	out[INDEX.reefs] += ring * (1 - sunless) * east
	out[INDEX.cradle] += ring * (1 - sunless) * (1 - east)
end

local CELL, HALF = Config.RegionCell, Config.RegionHalf
local RN = floor(2 * HALF / CELL) + 2
local corners = buffer.create(RN * RN * COUNT * 4)
local known = buffer.create(RN * RN)
local scratch = table.create(COUNT, 0)

local function corner(ix: number, iz: number): number
	local n = iz * RN + ix
	if buffer.readu8(known, n) == 0 then
		buffer.writeu8(known, n, 1)
		measure(ix * CELL - HALF, iz * CELL - HALF, scratch)
		for i = 1, COUNT do
			buffer.writef32(corners, (n * COUNT + i - 1) * 4, scratch[i])
		end
	end
	return n * COUNT * 4
end

-- How enclosed a place is by the Fishing Bay's shores, 0 or 1 with a soft edge.
local function bayShare(x: number, z: number): number
	local b = Config.Bay
	if x < b.x0 or x > b.x1 or z < b.z0 or z > b.z1 then
		return 0
	end
	local south = b.z1 - math.max(0, x - b.bendX) * b.bend
	return smooth(math.min(x - b.x0, b.x1 - x, z - b.z0, south - z) / b.fade)
end

-- Fills out[1..#Regions] with the share each region has here (they add up to 1).
function SeaField.weights(x: number, z: number, out: { number })
	local fx = clamp((x + HALF) / CELL, 0, RN - 1.001)
	local fz = clamp((z + HALF) / CELL, 0, RN - 1.001)
	local ix, iz = floor(fx), floor(fz)
	fx -= ix
	fz -= iz
	local a, b, c, d = corner(ix, iz), corner(ix + 1, iz), corner(ix, iz + 1), corner(ix + 1, iz + 1)
	local wa, wb, wc, wd = (1 - fx) * (1 - fz), fx * (1 - fz), (1 - fx) * fz, fx * fz
	local bay = bayShare(x, z)
	for i = 0, COUNT - 1 do
		local o = i * 4
		out[i + 1] = (buffer.readf32(corners, a + o) * wa + buffer.readf32(corners, b + o) * wb
			+ buffer.readf32(corners, c + o) * wc + buffer.readf32(corners, d + o) * wd) * (1 - bay)
	end
	out[INDEX.bay] += bay
end

local pick = table.create(COUNT, 0)
-- The region that rules a place: its id and its index in SeaConfig.Regions.
function SeaField.region(x: number, z: number): (string, number)
	SeaField.weights(x, z, pick)
	local best = 1
	for i = 2, COUNT do
		if pick[i] > pick[best] then
			best = i
		end
	end
	return REGIONS[best].id, best
end

-- 0 on the shelf, in the Cradle, the Bay and the Sunless Sea; 1 in her open ocean.
function SeaField.deepness(x: number, z: number): number
	local id = SeaField.region(x, z)
	if id == "bay" or id == "cradle" or id == "sunless" then
		return 0
	end
	local from, to = Config.Deep.From, Config.Deep.To
	return smooth((SeaField.shore(x, z) - from) / (to - from))
end

-- Share of the tide a place gets (1 = all of it, 0 = held still: river mouths, paid harbours).
function SeaField.hold(x: number, z: number): number
	local share = 1
	for _, h in Config.Holds do
		local dx, dz = x - h.x, z - h.z
		local r2 = dx * dx + dz * dz
		if r2 < h.r1 * h.r1 then
			share *= h.keep + (1 - h.keep) * smooth((sqrt(r2) - h.r0) / (h.r1 - h.r0))
		end
	end
	return share
end

return SeaField
]=] },
{ place = "ReplicatedStorage", name = "SeaWhirl", class = "ModuleScript", old = nil, source = [=[
--!strict
--!native
-- Purpose: a great whirlpool as one pure function of place and time: its shape, its white arms and its pull.
-- Dependencies: none (its numbers come in as a table, SeaConfig.Whirls; the sea above and the sea below each pass their own).
-- Public: SeaWhirl.arm, .shape, .ridge, .flow, .current (w, x, z, t), .dish, .light (w, r). t = the sea's server time.

local SeaWhirl = {}

local sqrt, exp, log, cos, sin, atan2, clamp, max, min, abs, noise = math.sqrt, math.exp, math.log, math.cos, math.sin, math.atan2, math.clamp, math.max, math.min, math.abs, math.noise
local TAU = math.pi * 2

export type Whirl = {
	x: number, z: number, reach: number, fade: number, brim: number,
	depth: number, bowl: number, power: number, wall: number, wallWide: number, throat: number,
	arms: number, wind: number, period: number, armHigh: number, armPull: number, armFrom: number, armTo: number,
	front: number, foamLife: number, tailMost: number, ridge: { number }, ridgeHigh: number, with: { number }, cross: number,
	surge: number, surgeEvery: number, surgeRun: number, beat: number,
	stream: number, streamMost: number, pull: number, pullMost: number,
}

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Studs from the middle, and how far up an arm of white water this place stands: 0 in the dark road, 1 on the crest.
function SeaWhirl.arm(w: Whirl, x: number, z: number, t: number): (number, number)
	local dx, dz = x - w.x, z - w.z
	local r = sqrt(dx * dx + dz * dz)
	local turned = t % w.period / w.period * TAU
	return r, smooth(0.5 + 0.5 * cos(w.arms * (atan2(dz, dx) - turned) + w.wind * log(max(r, 1) / w.brim)))
end

-- The dish without its arms, r studs from the middle: a long slope, a wall that steepens to the brim, and the fall behind it.
function SeaWhirl.dish(w: Whirl, r: number): number
	local k = clamp(1 - (r - w.brim) / (w.bowl - w.brim), 0, 1)
	local over = 1 - r / w.brim
	over = 0.5 * (over + sqrt(over * over + 0.02)) -- the edge is round, so the water bends over it instead of breaking
	return -w.depth * k ^ w.power - w.wall * exp(-max(r - w.brim, 0) / w.wallWide) - w.throat * over ^ 1.1
end

-- -pi..pi
local function wrapped(q: number): number
	return (q + math.pi) % TAU - math.pi
end

-- How much of a swell this long a grid may draw that shows nothing shorter than minL.
local function shown(long: number, minL: number): number
	return smooth((long - minL) / minL + 1)
end

-- The long ridges that lie along the arms: height -0.5..1 with a sharp crest, and the side of it (-1..1, 1 = the face that hangs over).
-- They drift against the arms so slowly that the water pours over them, and a ship rides one after the other.
function SeaWhirl.ridge(w: Whirl, x: number, z: number, t: number, minL: number?): (number, number)
	local dx, dz = x - w.x, z - w.z
	local r = max(sqrt(dx * dx + dz * dz), 1)
	local k = w.ridge
	local bent = noise(x / 520 + 9, z / 520, t % 3072 / 12) -- no ridge runs quite like the next
	local q = k[1] * atan2(dz, dx) + k[2] * log(r / w.brim) - t % k[3] / k[3] * TAU + 2.6 * bent
	local top = 0.5 + 0.5 * cos(q + 0.4 * cos(q))
	return (1.5 * top * top - 0.5) * (0.8 + 0.9 * bent) * shown(TAU * r / sqrt(k[1] * k[1] + k[2] * k[2]), minL or 1), sin(q)
end

-- Rise (mostly below 0), white water 0..1 and the arm as in SeaWhirl.arm. minL: swells shorter than this are left out (drawing only).
-- White water is born where a crest breaks and stays behind in the stream, so it lies on the side of the arm that the water runs to.
function SeaWhirl.shape(w: Whirl, x: number, z: number, t: number, minL: number?): (number, number, number)
	local dx, dz = x - w.x, z - w.z
	local r = sqrt(dx * dx + dz * dz)
	if r >= w.reach then
		return 0, 0, 0
	end
	r = max(r, 1)
	local a, lr = atan2(dz, dx), log(r / w.brim)
	local out = 1 - smooth((r - w.armFrom) / (w.armTo - w.armFrom))
	local wide = 1 - smooth((r - w.reach + 700) / 700) -- the smaller waves reach nearly to the rim
	local shore = smooth(r / w.brim - 0.6) -- nothing rolls inside the throat

	-- the arm: steep on the side it breaks to, drawn out where its foam drifts off
	local p = wrapped(w.arms * (a - t % w.period / w.period * TAU) + w.wind * lr)
	local rate = (w.arms * w.stream - w.wind * w.pull * w.brim) / (r * r) - w.arms * TAU / w.period -- how fast a drop leaves the crest
	local side = clamp(rate * 14, -1, 1)
	local arm = smooth(0.5 + 0.5 * cos(p))
	local crest = smooth(0.5 + 0.5 * cos(p + 0.5 * side * cos(p)))
	local tail = w.front + max(min(abs(rate) * w.foamLife, w.tailMost) - w.front, 0) * abs(side) * (if p * side > 0 then 1 else 0)
	local white = 0.9 * exp(-abs(p / tail) ^ (if p * side > 0 then 2 else 5)) * out

	-- ridge behind ridge along the arm: white on top, torn off down the back, dark water between them
	local least = minL or 1
	local ridge, face = SeaWhirl.ridge(w, x, z, t, least)
	local top = smooth((ridge - 0.12 - 0.12 * face) / 0.6)
	white *= 0.42 + 0.63 * top
	local tall = w.ridgeHigh * min(r / 480, 1) * (0.3 + 0.7 * smooth((arm - 0.1) / 0.5)) * wide * shore

	-- a low swell runs across them with the turn
	local gust = noise(x / 330, z / 330, t % 2048 / 8)
	local k = w.with
	local low = cos(k[2] * lr - k[1] * a + t % k[3] / k[3] * TAU + gust * 2.4) * shown(TAU * r / sqrt(k[1] * k[1] + k[2] * k[2]), least)

	-- a heavy surge runs in from the rim, curls once round the hole and falls in
	local s = wrapped((r / w.surgeRun + t % w.surgeEvery) / w.surgeEvery * TAU - a)
	local surge = exp(-(s / (if s < 0 then 0.34 else 0.8)) ^ 2) * wide * shore
	white = max(white, smooth((surge - 0.5 + 0.55 * gust) / 0.4) * (if s > 0 then exp(-s / 0.45) else 1))

	-- the brim breathes: it opens when the surge has gone over, and never quite the same all round
	local near = exp(-max(r - w.brim, 0) / 240)
	local beat = w.beat * near * (0.6 * cos(t % w.surgeEvery / w.surgeEvery * TAU - a) + 0.4 * sin(2 * a - t % 14 / 14 * TAU))
	local y = SeaWhirl.dish(w, max(r - beat, 1))
		+ w.armHigh * (crest - 0.5) * out * shore
		+ tall * ridge
		+ w.cross * low * min(r / 900, 1.25) * wide * shore
		+ w.surge * surge * (1 + 0.4 * near)
	local lip = (r - beat - w.brim * 1.12) / (w.brim * 0.2)
	white = max(white * shore, exp(-lip * lip) * (0.3 + 0.35 * arm + 0.45 * surge))
	return y, min(white, 1), arm
end

-- Where the drop that is here now belongs: seconds and turns, both unchanged for as long as it lives. A picture laid out by these two
-- runs in with the water, faster and more drawn out the nearer it comes, and never slides over it.
function SeaWhirl.flow(w: Whirl, x: number, z: number, t: number): (number, number)
	local dx, dz = x - w.x, z - w.z
	local r2 = max(dx * dx + dz * dz, 1)
	local sink = w.pull * w.brim
	return t + r2 / (2 * sink), (atan2(dz, dx) + w.stream / sink * 0.5 * log(r2 / (w.brim * w.brim))) / TAU
end

-- How much light the water keeps: 1 on the open sea, falling to black in the throat.
function SeaWhirl.light(w: Whirl, r: number): number
	return 0.02 + 0.98 * smooth((r - w.brim * 0.55) / (w.brim * 1.9)) ^ 0.6
end

-- How the water carries a hull or a swimmer, studs/s along x and z. It turns from east to south: clockwise on the map.
function SeaWhirl.current(w: Whirl, x: number, z: number, t: number): (number, number)
	local r, arm = SeaWhirl.arm(w, x, z, t)
	if r >= w.reach then
		return 0, 0
	end
	r = max(r, 1)
	local dx, dz = (x - w.x) / r, (z - w.z) / r
	local edge = clamp((w.reach - r) / w.fade, 0, 1)
	local round = min(w.stream / r, w.streamMost) * edge * min(r / w.brim, 1)
	local inward = w.pull * min(w.brim / r, w.pullMost) * edge * (1 + w.armPull * (2 * arm - 1))
	return -dz * round - dx * inward, dx * round - dz * inward
end

return SeaWhirl
]=] },
{ place = "ReplicatedStorage", name = "SeaBeast", class = "ModuleScript", old = nil, source = [=[
--!strict
--!native
-- Purpose: what a leviathan does to the sea: swell before her, a hump over her back, wake, trough, boiling water and waves where she breaks through.
-- Dependencies: SeaConfig.Beasts. Pure numbers; Sea puts them into its height, so ships, swimmers and the drawn water get the same.
-- Public: build(record) -> Beast?, at(beast, x, z, t) -> rise, white water, calm (1 = the waves as they are), dark; pull(beast, x, z, t) -> vx, vz; head(beast, t) -> x, y, z, throw(beast, gate, t, sheet, surface) feeds the water she throws into the air; spine(beast, t, behind) -> x, y, z.
--
-- A record is { who, path = { { t, x, z, y, open? }, ... }, feet = { { x, z, t, strength }, ... }? }: the way the middle of her body goes, y above still water
-- (below 0 while she is under it), open 0..1 for a mouth that drinks, and where a walking one has set down her feet. Her body follows her head along that very curve,
-- so one short list tells everybody where all of her is, and at which spots and moments she comes through the surface.

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))

local SeaBeast = {}

local sqrt, exp, sin, cos, max, min, abs, clamp, floor = math.sqrt, math.exp, math.sin, math.cos, math.max, math.min, math.abs, math.clamp, math.floor
local TAU = math.pi * 2
local ALL = Config.Beasts
local STEP, SKIP = ALL.Step, 4

type Gate = { x: number, z: number, s: number, t: number, gone: number, out: boolean }
export type Beast = {
	kind: any, n: number, back: { number }, flat: { number }, x: { number }, y: { number }, z: { number }, t: { number }, path: { { number } }, feet: { { number } }, gates: { Gate },
	x0: number, x1: number, z0: number, z1: number, reach: number, from: number, to: number,
	when: number, open: number, head: number, lo: number, hi: number,
}

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Time at which her head is `s` studs along the curve; beyond its end she goes on as fast as before.
local function timeAt(b: Beast, s: number): number
	local i = clamp(floor(s / STEP) + 1, 1, b.n - 1)
	return b.t[i] + (b.t[i + 1] - b.t[i]) * (s / STEP - (i - 1))
end

local function headAt(b: Beast, t: number): number
	local lo, hi = 1, b.n - 1
	while lo < hi do
		local m = (lo + hi + 1) // 2
		if b.t[m] <= t then
			lo = m
		else
			hi = m - 1
		end
	end
	return (lo - 1 + (t - b.t[lo]) / (b.t[lo + 1] - b.t[lo])) * STEP
end

-- Half her thickness `u` studs behind her nose.
local function girth(kind: any, u: number): number
	local list = kind.girth
	local p = clamp(u / kind.length, 0, 1) * (#list - 1) + 1
	local i = min(floor(p), #list - 1)
	return kind.thick / 2 * (list[i] + (list[i + 1] - list[i]) * (p - i))
end

-- nil when the record can't be followed: unknown animal, fewer than two places, or times that don't rise.
function SeaBeast.build(record: any): Beast?
	local kind, path = ALL.Kinds[record.who], record.path
	if not kind or type(path) ~= "table" or #path < 2 then
		return nil
	end
	for i = 2, #path do
		if path[i][1] <= path[i - 1][1] then
			return nil
		end
	end
	-- a soft curve through the places, then cut into equal lengths
	local x, y, z, at = {}, {}, {}, {}
	local px, py, pz, pt = path[1][2], path[1][4], path[1][3], path[1][1]
	local left = 0
	local function put(qx: number, qy: number, qz: number, qt: number)
		local far = sqrt((qx - px) ^ 2 + (qy - py) ^ 2 + (qz - pz) ^ 2)
		while far > 0 and left <= far and #x < ALL.Points do
			local k = left / far
			table.insert(x, px + (qx - px) * k)
			table.insert(y, py + (qy - py) * k)
			table.insert(z, pz + (qz - pz) * k)
			table.insert(at, pt + (qt - pt) * k)
			left += STEP
		end
		left -= far
		px, py, pz, pt = qx, qy, qz, qt
	end
	for i = 1, #path - 1 do
		local p, q = path[i], path[i + 1]
		local before, after = path[i - 1] or p, path[i + 2] or q
		local long = q[1] - p[1]
		for j = 1, ALL.Cuts do
			local u = j / ALL.Cuts
			local function mix(c: number): number
				local m0, m1 = (q[c] - before[c]) / (q[1] - before[1]) * long, (after[c] - p[c]) / (after[1] - p[1]) * long
				local u2, u3 = u * u, u * u * u
				return (2 * u3 - 3 * u2 + 1) * p[c] + (u3 - 2 * u2 + u) * m0 + (3 * u2 - 2 * u3) * q[c] + (u3 - u2) * m1
			end
			put(mix(2), mix(4), mix(3), p[1] + long * u)
		end
	end
	local n = #x
	local still = n < 2
	if still then -- she stays where she is: one step in a hundred days
		local p = path[1]
		x[1], y[1], z[1], at[1] = p[2], p[4], p[3], p[1]
		x[2], y[2], z[2], at[2] = p[2] + STEP, p[4], p[3], p[1] + 1e7
		n = 2
	end
	local b: Beast = {
		kind = kind, n = n, back = table.create(n, 0), flat = table.create(n, 0), x = x, y = y, z = z, t = at, path = path, feet = record.feet or {}, gates = {}, x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge,
		reach = kind.reach, from = path[1][1], to = path[#path][1] + (if still then 0 else kind.length * (at[n] - at[1]) / ((n - 1) * STEP)) + ALL.After, when = -1, open = 1, head = 0, lo = 1, hi = 1,
	}
	for i = 1, n do
		-- her back stands over her middle where she lies level, and beside it where she rises or falls
		local h, k = max(i - 1, 1), min(i + 1, n)
		local flat = sqrt((x[k] - x[h]) ^ 2 + (z[k] - z[h]) ^ 2)
		b.back[i] = y[i] + kind.thick / 2 * flat / max(sqrt(flat * flat + (y[k] - y[h]) ^ 2), 1e-3)
		b.flat[i] = if i == 1 then 0 else b.flat[i - 1] + sqrt((x[i] - x[h]) ^ 2 + (z[i] - z[h]) ^ 2)
		b.x0, b.x1, b.z0, b.z1 = min(b.x0, x[i]), max(b.x1, x[i]), min(b.z0, z[i]), max(b.z1, z[i])
	end
	for i = 1, n - 1 do
		if (y[i] < 0) ~= (y[i + 1] < 0) then
			local k = y[i] / (y[i] - y[i + 1])
			local s = (i - 1 + k) * STEP
			table.insert(b.gates, {
				x = x[i] + (x[i + 1] - x[i]) * k, z = z[i] + (z[i + 1] - z[i]) * k, s = s, out = y[i] < 0,
				t = timeAt(b, s), gone = timeAt(b, s + kind.length),
			})
		end
	end
	return b
end

-- The middle of her body `behind` studs after her nose.
function SeaBeast.spine(b: Beast, t: number, behind: number): (number, number, number)
	local s = headAt(b, t) - behind
	local i = clamp(floor(s / STEP) + 1, 1, b.n - 1)
	local k = s / STEP - (i - 1)
	return b.x[i] + (b.x[i + 1] - b.x[i]) * k, b.y[i] + (b.y[i + 1] - b.y[i]) * k, b.z[i] + (b.z[i + 1] - b.z[i]) * k
end

function SeaBeast.head(b: Beast, t: number): (number, number, number)
	return SeaBeast.spine(b, t, 0)
end

-- Remembers the head's place for the many corners that ask for the same moment.
local function tick(b: Beast, t: number)
	if b.when ~= t then
		b.when, b.head = t, headAt(b, t)
		local path, j = b.path, 1
		while j < #path - 1 and path[j + 1][1] <= t do
			j += 1
		end
		local from, to = path[j][5] or 1, path[j + 1][5] or 1
		b.open = from + (to - from) * smooth((t - path[j][1]) / (path[j + 1][1] - path[j][1])) -- how wide a mouth stands open
		b.lo = clamp(floor((b.head - b.kind.length - b.kind.trail) / STEP) + 1, 1, b.n - 1)
		b.hi = clamp(floor((b.head + b.kind.ahead) / STEP) + 1, b.lo, b.n - 1)
	end
end

-- The nearest spot of her way: how far along it, how far aside, which way it runs there, on which side, and 0..1 how clearly it is the nearest.
local function nearest(b: Beast, x: number, z: number): (number, number, number, number, number, number)
	local X, Z = b.x, b.z
	local best, at = math.huge, b.lo
	for i = b.lo, b.hi, SKIP do
		local d = (x - X[i]) ^ 2 + (z - Z[i]) ^ 2
		if d < best then
			best, at = d, i
		end
	end
	best = math.huge
	local s, dx, dz, ux, uz, along = 0, 0, 0, 1, 0, 0
	for i = max(at - SKIP, b.lo), min(at + SKIP, b.hi) do
		local ax, az = X[i + 1] - X[i], Z[i + 1] - Z[i]
		local long = ax * ax + az * az
		if long > 1e-4 then
			local u = ((x - X[i]) * ax + (z - Z[i]) * az) / long
			-- past both ends of what counts now her way goes straight on
			u = clamp(u, if i == b.lo then -1e3 else 0, if i == b.hi then 1e3 else 1)
			local ox, oz = x - X[i] - ax * u, z - Z[i] - az * u
			local d = ox * ox + oz * oz
			if d < best then
				local m = 1 / sqrt(long)
				best, s, dx, dz, ux, uz = d, (i - 1 + u) * STEP, ox, oz, ax * m, az * m
				along = b.flat[i] + u * long * m
			end
		end
	end
	-- inside a bend several stretches are equally near: there none counts, or the water would tear. Measured against a straight way.
	local d, sure = sqrt(best), 1
	for i = b.lo, if d > 60 then b.hi else b.lo - 1, SKIP do -- right over her there is no doubt
		local away = abs(b.flat[i] - along)
		if away > 150 then
			sure = min(sure, (sqrt((x - X[i]) ^ 2 + (z - Z[i]) ^ 2) - d) / (sqrt(best + away * away) - d))
		end
	end
	return s, d, ux, uz, dx * uz - dz * ux, smooth((sure - 0.08) / 0.4)
end

-- One wave running outward from a spot, `age` seconds old: a crest and the trough behind it.
local RING = ALL.Ring
local function ring(r: number, age: number, high: number, wide: number): (number, number)
	if age <= 0 or age >= RING.Life then
		return 0, 0
	end
	local at = RING.Speed * age
	local s = (r - at) / wide
	if s > 2.6 or s < -4 then
		return 0, 0
	end
	local fall = smooth(age / 1.2) * smooth((1 - age / RING.Life) * 2.5) / (1 + at / RING.Half)
	return high * fall * (exp(-s * s) - 0.5 * exp(-(s + 1.7) ^ 2)), fall * exp(-(s - 0.25) ^ 2 * 5)
end

local FALL = ALL.Fall
-- Falling water where it lands: each cell of the sea is struck again and again, a white burst that opens to a ring and drifts apart. force 0..1 = how much comes down.
local function landing(x: number, z: number, t: number, force: number): number
	if force < 0.02 then
		return 0
	end
	local i, k = floor(x / FALL.Cell), floor(z / FALL.Cell)
	local n = (sin(i * 127.1 + k * 311.7) * 43758.5453) % 1
	local beat = t / (FALL.Every * (0.75 + 0.5 * n)) + n * 7
	local age, blow = beat % 1, floor(beat)
	local m = (sin(i * 269.5 + k * 183.3 + blow * 77.7) * 24634.6345) % 1
	if m > force * 1.6 then
		return 0
	end
	local px, pz = (i + 0.35 + 0.3 * m) * FALL.Cell, (k + 0.35 + 0.3 * ((m * 9.7) % 1)) * FALL.Cell
	local r = sqrt((x - px) ^ 2 + (z - pz) ^ 2) / (FALL.Cell * (0.2 + 0.36 * sqrt(age)))
	local torn = math.noise(x / 13, z / 13, blow * 3.1)
	return smooth((1.05 - r + torn * 0.9) * 1.8) * (1 - 0.75 * smooth((0.75 - r) * 2) * smooth(age * 2)) * smooth(age * 9) * (1 - age * age) * min(0.45 + force, 1)
end

local BOIL = ALL.Boil
-- The spot where her body comes through the surface: it domes up before her, boils round her and sinks in when she is gone.
local function gate(b: Beast, g: Gate, x: number, z: number, t: number): (number, number)
	local age = t - g.t
	if age < -BOIL.Before or t > g.gone + RING.Life then
		return 0, 0
	end
	local kind = b.kind
	local R = max(girth(kind, b.head - g.s), kind.thick * 0.15) -- what of her is in the hole now
	local r = sqrt((x - g.x) ^ 2 + (z - g.z) ^ 2)
	local high = if g.out then kind.breach else kind.plunge
	local y, foam = ring(r, age, high, kind.wave)
	local y2, f2 = ring(r, t - g.gone, high * BOIL.Last, kind.wave * 0.8) -- the hole she leaves closes with a blow
	y, foam = y + y2, max(foam, f2)
	local q = r / R
	if g.out and r < kind.thick * 3 and t < g.gone + 5 then
		-- the sea swells into a dome over what comes, white veins open on its top, then it hangs round her like a collar
		local lift = smooth(1 + age / BOIL.Before) ^ 2 * (1 - 0.65 * smooth(age / 3)) * (1 - smooth((t - g.gone) / 5))
		y += kind.thick * BOIL.Dome * lift * exp(-(r / (kind.thick * 0.85)) ^ 2)
		if age > -2.4 and age < 3 then
			local open = smooth((age + 2.4) / 2) * (1 - smooth(age / 3))
			local vein = 1 - abs(math.noise(x / 70, z / 70, g.s)) * 5 + math.noise(x / 24, z / 24, t * 0.7)
			foam = max(foam, smooth((vein - 1.3 + 2.1 * open * exp(-(r / (kind.thick * 0.75)) ^ 2)) / 0.5) * smooth(open * 3))
		end
	end
	if q < 7 then
		local left = 1 - smooth((t - g.gone) / BOIL.Rest)
		if not g.out then
			-- she drags the sea down after her, a rim round the hole
			local drag = smooth(age / 3) * (1 - smooth((t - g.gone - 3) / 7))
			y -= R * BOIL.Hole * drag * (exp(-(q / 1.6) ^ 2) - 0.45 * exp(-(q - 2.7) ^ 2))
		end
		-- torn white water: a closed belt at her skin, streets and patches farther out
		local hole = math.noise(x / 46, z / 46, t * 0.35 + g.s) + 0.5 * math.noise(x / 19, z / 19, t * 0.6)
		local wide = BOIL.White * (0.55 + 0.45 * smooth(age / 9))
		local belt = smooth(age / 0.8 + 1) * left * (1 - smooth((q - 1.1) / wide))
		foam = max(foam, smooth((hole + 1.5 * belt - 0.42) / 0.35) * smooth(belt * 4))
		y += BOIL.Heave * hole * belt -- it seethes
	end
	-- the first white belt lets go of her and runs out after the wave, drawn into threads and thinner on its way
	if age > 0 and age < BOIL.Run then
		local out = R * 0.9 + BOIL.Speed * age
		local band = exp(-((r - out) / (R * 0.5 + 9 * age)) ^ 2) * (1 - smooth(age / BOIL.Run))
		if band > 0.02 then
			local n = max(r, 1)
			local torn = math.noise((x - g.x) / n * 7, (z - g.z) / n * 7, (r - out) / 90 + g.s) + 0.6 * math.noise(x / 21, z / 21, t * 0.3)
			foam = max(foam, smooth((torn + 1.5 * band - 0.5) / 0.4))
		end
	end
	return y, foam
end

local THROW = ALL.Throw
-- The water she throws up where she breaks through or goes in. sheet: the ships' ThrownSheet, two strips, each a closed ring of points; call it before every step of the sheet.
-- The inner ring is thrown high, the outer one low and wide; while the rest of her follows, both go on boiling. False once nothing more is thrown.
function SeaBeast.throw(b: Beast, g: Gate, t: number, sheet: any, surface: (number, number) -> number): boolean
	local age, n = t - g.t + THROW.Early, sheet.points
	local R = max(girth(b.kind, b.head - g.s), b.kind.thick * 0.2)
	local blow = smooth(age / 0.9) * (1 - smooth((age - THROW.Early - 0.6) / THROW.Lasts))
	local boil = THROW.Boil * smooth((age - THROW.Early) / 2) * (1 - smooth((t - g.gone + 1) / 2))
	local live = age > 0 and t < g.gone + 1
	for q = 1, 2 do
		local up = if q == 1 then THROW.Up else THROW.Up * THROW.Low
		local out = if g.out then THROW.Out[q] else THROW.Out[q] * 1.35
		local far = R * (if q == 1 then 1.05 else 1.6) + 6
		for i = 1, n do
			local a = (i - 1) % (n - 1) / (n - 1) * TAU -- the last point is the first
			local c, e = cos(a), sin(a)
			local tongue = 0.95 + 1.1 * math.noise(c * 1.5 + g.s, e * 1.5, t * 0.35 + q * 5) + 0.22 * math.noise(c * 4, e * 4 + g.s, t * 0.9)
			local force = if live then clamp(tongue, 0.25, 1.4) * (up * blow + boil * max(0, 0.6 + 2.2 * math.noise(c * 3, e * 3, t * 0.8 + q))) else 0
			local x, z = g.x + c * far, g.z + e * far
			local side = out * (0.35 + 0.65 * blow) * (0.8 + 0.4 * tongue)
			sheet:launch(q, i, x, surface(x, z), z, c * side, force, e * side, force)
		end
	end
	return live
end

function SeaBeast.at(b: Beast, x: number, z: number, t: number): (number, number, number, number)
	if t < b.from or t > b.to or x < b.x0 - b.reach or x > b.x1 + b.reach or z < b.z0 - b.reach or z > b.z1 + b.reach then
		return 0, 0, 1, 0
	end
	tick(b, t)
	local kind = b.kind
	local s, d, _, _, side, sure = nearest(b, x, z)
	local u = b.head - s -- studs behind her nose, below 0 before her
	local i = clamp(floor(s / STEP) + 1, 1, b.n - 1)
	local back = b.back[i] + (b.back[i + 1] - b.back[i]) * clamp(s / STEP - (i - 1), 0, 1)
	local deep = max(-back, 0)
	local near = 1 - smooth((deep - kind.shows[1]) / (kind.shows[2] - kind.shows[1])) -- 1 = just below the surface or through it, 0 = too deep to be noticed
	local begun = smooth((t - b.from) / 4) * smooth((b.to - t) / 6)
	local y, foam, calm, dark = 0, 0, 1, 0
	near *= begun * sure
	if near > 0 then
		local R = girth(kind, u)
		local w = R * 1.15 + deep * 0.8 -- the deeper, the broader and flatter
		local over = exp(-(d / w) ^ 2)
		local body = smooth(u / (kind.thick * 1.7) + 0.3) * -- it grows in slowly: her head lifts a stern before the bow, and throws nobody
			 (1 - smooth((u - kind.length * 0.55) / (kind.length * 0.45)))
		local through = 1 - 0.75 * smooth(back / R) -- once she is out of the water the hump runs off her
		if kind.hump then
			local h = kind.hump
			local beat = 0.62 + 0.38 * cos(TAU * (u / h.long + t * h.pace))
			y += h.high * near * body * through * beat * (over - 0.38 * exp(-((d - 2.1 * w) / w) ^ 2))
		end
		-- long low swell that runs before her, whatever the wind does
		if u < R and kind.swell then
			local p = kind.swell
			local v = max(R - u, 0)
			local fade = smooth(v / (p.long * 0.4)) * (1 - smooth(v / kind.ahead))
			y += p.high * near * fade * exp(-(d / (w * 1.9 + v * 0.35)) ^ 2) * cos(TAU * v / p.long)
		end
		-- behind her the sea sinks after her
		local gap = u - kind.length * 0.8
		if gap > 0 then
			y -= kind.suck * near * smooth(gap / (kind.length * 0.15)) * (1 - smooth((gap - kind.length * 0.2) / kind.trail)) * exp(-(d / (w * 1.2)) ^ 2)
		end
		-- two arms of white water that open from her head
		if u > 0 and kind.arms then
			local a = kind.arms
			local thin = smooth(u / a.long)
			local arm = w * 1.1 + u * a.open + a.wide * 1.1 * math.noise(s / 210, side * 0.002, 9.3)
			local wide = a.wide * (1 - 0.6 * thin) + u * 0.02
			local k = near * (1 - thin) * smooth(u / R) * exp(-((d - arm) / wide) ^ 2)
			y += a.high * k
			-- long threads that lie the way she swims, torn off one from another
			local torn = math.noise(s / 230, side / 15, 2.7) + 0.7 * math.noise(s / 95, side / 9, 7.1) + 0.35 * math.noise(x / 24, z / 24, 4.4)
			foam = max(foam, smooth((torn * 1.25 + 1.55 * k * a.white - 0.62 - 0.25 * thin) / 0.45) * smooth(k * 5))
		end
		-- over her back the small waves die: the sea lies smooth and dark as oil
		local quiet = near * smooth(u / (kind.thick * 1.7) + 0.7) * (1 - smooth((u - kind.length) / (kind.trail * 0.5))) * (1 - smooth((d - w * 1.1) / (w * 0.9)))
		calm = 1 - kind.calm * quiet
		dark = quiet * through
		-- where her back lies bare the sea breaks along both its sides
		if back > 0 and u > 0 and u < kind.length then
			local torn = math.noise(x / 34, z / 34, t * 0.5) + 0.5 * math.noise(x / 14, z / 14, t * 0.8)
			foam = max(foam, body * smooth(back / 25) * smooth((torn + 1.7 * (1 - smooth(abs(d - R) / (R * 0.55))) - 0.8) / 0.35))
		end
		-- what runs off her strikes the sea under her
		if back > R and u > 0 then
			for _, g in b.gates do
				local gone = b.head - g.s
				if g.out and gone > u then
					local wet = exp(-(t - g.t) * (1 - u / gone) / FALL.Dry) * smooth((back - R) / 60) * (1 - smooth((back - R) / FALL.High))
					foam = max(foam, landing(x, z, t, wet * (1 - smooth((d - R * 0.8) / (R * 1.1)))) * smooth(near * 2))
				end
			end
		end
		if kind.hush then -- she listens, and the sea holds its breath in a wide circle round her head
			local r = sqrt(d * d + u * u)
			calm = min(calm, 1 - kind.hush.share * begun * (1 - smooth((r - kind.hush.radius * 0.6) / (kind.hush.radius * 0.4))))
		end
		local bowl = kind.bowl
		if bowl then -- the sea sinks in a circle over her, and breathes or turns
			local hx, _, hz = SeaBeast.spine(b, t, 0)
			local r = sqrt((x - hx) ^ 2 + (z - hz) ^ 2) / bowl.radius
			if r < 1.8 then
				local breath = 1 - bowl.breath * (0.5 + 0.5 * cos(TAU * (t - b.from) / bowl.every))
				y -= bowl.sink * near * breath * b.open * (1 - smooth((r - bowl.flat) / (1 - bowl.flat)) - 0.3 * exp(-((r - 1.15) / 0.16) ^ 2))
				calm = min(calm, 1 - near * 0.8 * (1 - smooth((r - 0.6) / 0.5)))
				dark = max(dark, near * (1 - smooth((r - 0.55) / 0.45)))
				local turn = math.atan2(z - hz, x - hx)
				local line = if bowl.arms > 0
					then smooth((sin(turn * bowl.arms + r * 7 - t * bowl.turn) + 0.5 * math.noise(x / 60, z / 60, 3.1) - 0.55) / 0.4) * smooth(r * 4) -- threads that wind inward
					else smooth((1 - abs(r - 1.02 - 0.07 * abs(sin(turn * 5.5))) / 0.07) + 0.6 * math.noise(x / 40, z / 40, 1.2)) -- a torn rim with points like teeth
				foam = max(foam, near * line * (1 - smooth((r - 1.05) / 0.25)) * 0.85)
			end
		end
	end
	for _, f in b.feet do -- one heavy ring for every foot that comes down
		local ry, rf = ring(sqrt((x - f[1]) ^ 2 + (z - f[2]) ^ 2), t - f[3], kind.step * f[4], kind.wave * 0.7)
		y += ry
		foam = max(foam, rf * 0.55)
	end
	for _, g in b.gates do
		local gy, gf = gate(b, g, x, z, t)
		y += gy
		foam = max(foam, gf)
	end
	return y, min(foam, 1), calm, dark
end

-- How she drags the water: along with her body, into the hole where she dives, round and inward over a bowl.
function SeaBeast.pull(b: Beast, x: number, z: number, t: number): (number, number)
	if t < b.from or t > b.to or x < b.x0 - b.reach or x > b.x1 + b.reach or z < b.z0 - b.reach or z > b.z1 + b.reach then
		return 0, 0
	end
	tick(b, t)
	local kind = b.kind
	local vx, vz = 0, 0
	local s, d, ux, uz, _, sure = nearest(b, x, z)
	local u = b.head - s
	local back = b.back[clamp(floor(s / STEP) + 1, 1, b.n)]
	local near = (1 - smooth((max(-back, 0) - kind.shows[1]) / (kind.shows[2] - kind.shows[1]))) * smooth((t - b.from) / 4) * sure
	local w = kind.thick * 0.9
	local along = kind.drag * near * exp(-(d / w) ^ 2) * smooth(u / w) * (1 - smooth((u - kind.length) / kind.trail))
	vx, vz = ux * along, uz * along
	for _, g in b.gates do
		if not g.out and t > g.t then
			local dx, dz = g.x - x, g.z - z
			local r = max(sqrt(dx * dx + dz * dz), 1)
			local k = kind.drag * 1.5 * smooth((t - g.t) / 3) * (1 - smooth((t - g.gone - 3) / 7)) * exp(-(r / (kind.thick * 2.4)) ^ 2) * min(r / kind.thick, 1)
			vx += dx / r * k
			vz += dz / r * k
		end
	end
	local bowl = kind.bowl
	if bowl then
		local hx, _, hz = SeaBeast.spine(b, t, 0)
		local dx, dz = hx - x, hz - z
		local r = max(sqrt(dx * dx + dz * dz), 1)
		local q = r / bowl.radius
		if q < 1.8 then
			local k = near * min(q * 2, 1) * (1 - smooth((q - 0.8) / 1))
			vx += (dx * bowl.draw + dz * bowl.round) / r * k
			vz += (dz * bowl.draw - dx * bowl.round) / r * k
		end
	end
	return vx, vz
end

return SeaBeast
]=] },
{ place = "ReplicatedStorage", name = "Sea", class = "ModuleScript", old = 865209082, source = [=[
--!strict
--!native
--!optimize 2
-- Purpose: THE water. One pure function of place and server time for height, slope, current and tide (no instances).
-- Dependencies: SeaConfig, SeaField, SeaWhirl, SeaBeast. Runs the same on server, client and in the offline Luau tool.
-- Public: height, sample, level, tide, depth, bed, shore, current, region, deepness, open, nextGreat, whirl, place + surface (drawing), ride (what floats out at sea),
--         setClock, setRough, setDisturbances, setBeasts, beasts. t is always workspace:GetServerTimeNow().

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local Field = require(here:WaitForChild("SeaField"))
local Whirl = require(here:WaitForChild("SeaWhirl"))
local Beast = require(here:WaitForChild("SeaBeast"))

local Sea = {}

local sin, cos, sqrt, exp, log, max, min, clamp, floor = math.sin, math.cos, math.sqrt, math.exp, math.log, math.max, math.min, math.clamp, math.floor
local TAU = math.pi * 2
local WRAP = Config.Wrap
local COUNT = #Config.Regions
local Shore, Great, Tide = Config.Shore, Config.Great, Config.Tide

export type Disturbance = {
	kind: string, -- "swell" | "ring" | "hollow" | "hush" | "rogue"
	x: number, z: number, t0: number, t1: number, radius: number,
	height: number?, dirX: number?, dirZ: number?, speed: number?, span: number?, spin: number?, strength: number?,
}

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

---------------------------------------------------------------- waves, unpacked once
type Packed = { n: number, k: { number }, w: { number }, dx: { number }, dz: { number }, A: { number }, Q: { number }, ph: { number }, L: { number }, fade: { number } }
local packed: { Packed } = {}
for i, region in Config.Regions do
	local p: Packed = { n = if region.id == "sunless" and not Config.SunlessOurs then 0 else #region.waves, k = {}, w = {}, dx = {}, dz = {}, A = {}, Q = {}, ph = {}, L = {}, fade = {} }
	for j, wave in region.waves do
		local k = TAU / wave.L
		-- snapped so that the wave closes after WRAP seconds
		local turns = floor(sqrt(Config.Gravity * k) * WRAP / TAU + 0.5)
		p.k[j], p.w[j] = k, turns * TAU / WRAP
		p.dx[j], p.dz[j] = cos(math.rad(wave.dir)), sin(math.rad(wave.dir))
		p.A[j], p.L[j], p.ph[j] = wave.A, wave.L, (i * 2.39 + j * 1.71) % TAU
		p.Q[j] = wave.Q / (k * wave.A * #region.waves) * min(1, k * wave.A * #region.waves) -- crests never fold over
		p.fade[j] = 1 / (Shore.FadeBase + Shore.FadePerL * wave.L)
	end
	packed[i] = p
end
local WB = floor(WRAP / Shore.BreakerPeriod + 0.5) * TAU / WRAP

---------------------------------------------------------------- shared state (same on every side)
local epoch, clockScale = 0, 1
local daySeconds, nightSeconds = Tide.DaySeconds, Tide.NightSeconds
local roughFrom, roughTo, roughT0, roughT1 = 1, 1, 0, 1
local disturbances: { Disturbance } = {}

-- WorldTime's epoch and scale (WT_Epoch, WT_Scale); the tide follows the game clock and the moon.
function Sea.setClock(e: number, scale: number, day: number?, night: number?)
	epoch, clockScale = e, scale
	daySeconds, nightSeconds = day or daySeconds, night or nightSeconds
end

-- Weather: wave size goes from one share to another between two server times (1 = the region's own waves).
function Sea.setRough(from: number, to: number, t0: number, t1: number)
	roughFrom, roughTo, roughT0, roughT1 = from, to, t0, max(t1, t0 + 0.01)
	roughAt = -1
end

function Sea.rough(t: number): number
	return roughFrom + (roughTo - roughFrom) * smooth((t - roughT0) / (roughT1 - roughT0))
end

-- At most Config.MaxDisturbances records; replace the whole list when one starts or ends.
function Sea.setDisturbances(list: { Disturbance })
	disturbances = list
end

-- The leviathans near the surface, as records { who, path }; replace the whole list when one changes.
local beasts: { Beast.Beast } = {}
function Sea.setBeasts(list: { any })
	local out = {}
	for _, record in list do
		local b = Beast.build(record)
		if b and #out < Config.Beasts.Most then
			table.insert(out, b)
		end
	end
	beasts = out
end

function Sea.beasts(): { Beast.Beast }
	return beasts
end

-- All of them together: rise, white water, what is left of the waves, how dark and smooth.
local function beastly(x: number, z: number, t: number): (number, number, number, number)
	local y, foam, calm, dark = 0, 0, 1, 0
	for _, b in beasts do
		local by, bf, bc, bd = Beast.at(b, x, z, t)
		y += by
		foam, calm, dark = max(foam, bf), calm * bc, max(dark, bd)
	end
	return y, foam, calm, dark
end

---------------------------------------------------------------- tide
local STATES = { "high", "ebb", "low", "flood", "high" }

-- ebb 0 (high water) .. 1 (low water), the moon's pull 0.6..1, the state, and real seconds until the next state.
function Sea.tide(t: number): (number, number, string, number)
	local cycle = daySeconds + nightSeconds
	local run = (t - epoch) * clockScale / cycle
	local n = floor(run)
	local pos = (run - n) * cycle
	local clock = if pos < daySeconds then 6 + pos / daySeconds * 12 else 18 + (pos - daySeconds) / nightSeconds * 12
	-- the morning before noon still belongs to last night's moon
	local night = if clock < 12 then n - 1 else n
	local pull = Tide.Spring[night % 4 + 1]
	local h = clock % 12
	local ebb, state, edge
	if h < Tide.HighEnds then
		ebb, state, edge = 0, 1, Tide.HighEnds
	elseif h < Tide.EbbEnds then
		ebb, state, edge = smooth((h - Tide.HighEnds) / (Tide.EbbEnds - Tide.HighEnds)), 2, Tide.EbbEnds
	elseif h < Tide.LowEnds then
		ebb, state, edge = 1, 3, Tide.LowEnds
	elseif h < Tide.FloodEnds then
		ebb, state, edge = 1 - smooth((h - Tide.LowEnds) / (Tide.FloodEnds - Tide.LowEnds)), 4, Tide.FloodEnds
	else
		ebb, state, edge = 0, 5, 12 + Tide.HighEnds
	end
	local function posOf(c: number): number
		return if c < 18 then (c - 6) / 12 * daySeconds else daySeconds + (c - 18) / 12 * nightSeconds
	end
	local start = clock - h
	local to = start + edge
	if clock < 6 then
		clock += 24
		to += 24
	end
	local left = if to > 30 then posOf(30) - posOf(clock) + posOf(to - 24) else posOf(to) - posOf(clock)
	return ebb, pull, STATES[state], left / clockScale
end

---------------------------------------------------------------- the surface
-- What a place always is; the drawn surface keeps one per vertex so that only the waves are worked out each time.
export type Place = {
	weights: { number }, range: number, breaker: number, great: number, hold: number,
	shore: number, outX: number, outZ: number, bed: number,
	waves: { number }?, coast: { number }?, grain: { number }?, -- what never changes at this spot, worked out once by the drawn surface
}
local function newPlace(): Place
	return { weights = table.create(COUNT, 0), range = 0, breaker = 0, great = 0, hold = 1, shore = 0, outX = 0, outZ = 0, bed = 0 }
end
local scratch = newPlace()
local weights = scratch.weights
-- what the last prepare() worked out for its place
local pTide, pBreaker, pGreat, pDepth, pShore, pBed, pOutX, pOutZ, pRough, pHush = 0, 0, 0, 0, 0, 0, 0, 0, 1, 1
local pT = 0

local tideT, tideNow = -1, 0
local function tideShare(t: number): number
	if t ~= tideT then
		local ebb, pull = Sea.tide(t)
		tideT, tideNow = t, ebb * pull
	end
	return tideNow
end

local function gather(x: number, z: number, into: Place)
	local share = into.weights
	Field.weights(x, z, share)
	local range, breaker, great = 0, 0, 0
	for i = 1, COUNT do
		local w = share[i]
		if w > 0.004 then
			local r = Config.Regions[i]
			range += r.range * w
			breaker += r.breaker * w
			great += r.great * w
		end
	end
	local hold = Field.hold(x, z)
	local calm = 0.35 + 0.65 * hold
	into.range, into.hold, into.breaker, into.great = range * hold, hold, breaker * calm, great * calm
	into.shore, into.outX, into.outZ = Field.shore(x, z)
	into.bed = Field.bed(x, z)
end

local roughAt, roughNow = -1, 1
local function use(place: Place, x: number, z: number, t: number)
	weights = place.weights
	pTide = -place.range * tideShare(t)
	pShore, pOutX, pOutZ, pBed = place.shore, place.outX, place.outZ, place.bed
	pDepth = pTide - pBed
	pBreaker, pGreat = place.breaker, place.great
	if t ~= roughAt then -- the same for every corner of one moment
		roughAt, roughNow = t, Sea.rough(t)
	end
	pRough = roughNow
	pHush = 1
	for _, d in disturbances do
		if d.kind == "hush" then
			local env = smooth((t - d.t0) / 6) * (1 - smooth((t - d.t1 + 8) / 8))
			local r = sqrt((x - d.x) ^ 2 + (z - d.z) ^ 2)
			pHush *= 1 - (d.strength or 1) * env * (1 - smooth((r - d.radius * 0.5) / (d.radius * 0.5)))
		end
	end
	pT = t % WRAP
end

local function prepare(x: number, z: number, t: number)
	gather(x, z, scratch)
	use(scratch, x, z, t)
end

-- One Gerstner sum over the regions that matter here: rise, sideways motion and how far the crest folds (0..1).
local function swell(x: number, z: number, minL: number): (number, number, number, number)
	local y, ox, oz, fold = 0, 0, 0, 0
	local lim = max(0, pDepth) * Shore.BedShare
	local out = pShore - Shore.FadeFrom
	if out <= 0 or pDepth <= 0 then
		return 0, 0, 0, 0
	end
	local scale = pRough * pHush
	for i = 1, COUNT do
		local share = weights[i] * scale
		if share > 0.004 then
			local p = packed[i]
			for j = 1, p.n do
				if p.L[j] >= minL then
					local f = out * p.fade[j]
					local a = p.A[j] * share * (if f >= 1 then 1 else f * f * (3 - 2 * f))
					if a > lim then
						a = lim
					end
					local dx, dz = p.dx[j], p.dz[j]
					local th = p.k[j] * (dx * x + dz * z) - p.w[j] * pT + p.ph[j]
					local c = cos(th)
					y += a * c
					fold += p.Q[j] * a * p.k[j] * c
					local q = p.Q[j] * a * sin(th)
					ox -= q * dx
					oz -= q * dz
				end
			end
		end
	end
	return y, ox, oz, fold
end

-- The same for a corner of the drawn grid, which stands still: the region's share, the fading at the shore and the place in every wave are
-- kept as seven numbers per wave (height, phase, turn, fold, sideways x, z, region's share); only the moment changes.
local function wavesAt(place: Place, x: number, z: number, minL: number): { number }
	local list = { minL }
	local out = pShore - Shore.FadeFrom
	for i = 1, COUNT do
		local share = place.weights[i]
		if share > 0.0015 and out > 0 then
			local p = packed[i]
			for j = 1, p.n do
				if p.L[j] >= minL then
					local f = out * p.fade[j]
					local dx, dz, n = p.dx[j], p.dz[j], #list
					list[n + 1] = p.A[j] * share * (if f >= 1 then 1 else f * f * (3 - 2 * f))
					list[n + 2] = p.k[j] * (dx * x + dz * z) + p.ph[j]
					list[n + 3] = p.w[j]
					list[n + 4] = p.Q[j] * p.k[j]
					list[n + 5], list[n + 6], list[n + 7] = p.Q[j] * dx, p.Q[j] * dz, share
				end
			end
		end
	end
	place.waves = list
	return list
end
local function swellAt(place: Place, x: number, z: number, minL: number): (number, number, number, number)
	if pShore <= Shore.FadeFrom or pDepth <= 0 then
		return 0, 0, 0, 0
	end
	local list = place.waves
	if not list or list[1] ~= minL then
		list = wavesAt(place, x, z, minL)
	end
	local waves = list :: { number }
	local y, ox, oz, fold = 0, 0, 0, 0
	local lim, scale, now = pDepth * Shore.BedShare, pRough * pHush, pT
	for j = 2, #waves, 7 do
		if waves[j + 6] * scale <= 0.004 then
			continue
		end
		local a = min(waves[j] * scale, lim)
		local th = waves[j + 1] - waves[j + 2] * now
		local c, q = a * cos(th), a * sin(th)
		y += c
		fold += waves[j + 3] * c
		ox -= q * waves[j + 4]
		oz -= q * waves[j + 5]
	end
	return y, ox, oz, fold
end

-- Past this many studs from the shore even the wave's long back is flat.
local GREAT_END = Great.From + 2.6 * Great.Back * (Great.Width + Great.WidthFar)

-- Where the great wave stands now for this stretch of coast: studs from the shore, 0..1 of its run, seconds into the period.
local function stagger(x: number, z: number): number
	return Great.Stagger * (sin(x * 0.00061 + 1.3) + cos(z * 0.00053 + x * 0.00017))
end
local function greatAt(late: number): (number, number)
	local tau = (pT + late) % Great.Period
	local run = tau / Great.Travel
	return if run < 1 then Great.From * (1 - run) ^ 1.5 else 0, tau
end

-- The waves that run at the shore, and the great wave. Returns rise, white water 0..1 and how much the great wave lifts here.
-- What the coast is at one spot, whatever the hour: share of the breakers, bend of their line, their phase, the great wave's delay, unevenness and reach.
local function coastAt(x: number, z: number, into: { number }): { number }
	local D = pShore
	local along = 1.1 * sin(x * 0.0043 + z * 0.0021) + 0.9 * sin(z * 0.0051 - x * 0.0016)
	local e = max(D, 0)
	into[1] = 1 - smooth((D - Shore.BreakerFrom) / (Shore.BreakerTo - Shore.BreakerFrom))
	into[2] = along
	into[3] = TAU * (e / Shore.BreakerL + 0.35 * log(1 + e / 60)) + along
	into[4] = stagger(x, z)
	into[5] = 0.86 + 0.14 * sin(x * 0.0031 - z * 0.0027)
	into[6] = 1 - smooth(D / Great.DrawReach)
	return into
end
local passing: { number } = table.create(6, 0)
local function shoreWaves(x: number, z: number, place: Place?): (number, number, number)
	local D = pShore
	if D > GREAT_END or pBreaker + pGreat < 0.01 then
		return 0, 0, 0
	end
	local coast = passing
	if place then
		coast = place.coast or coastAt(x, z, table.create(6, 0))
		place.coast = coast
	else
		coastAt(x, z, passing)
	end
	local d = max(pDepth, 0)
	local rough = 0.7 + 0.3 * pRough
	local y, foam, lift = 0, 0, 0
	-- the steady breakers
	local far = coast[1]
	if far > 0 then
		local along = coast[2]
		local ph = coast[3] + WB * pT
		local s = ph + 0.55 * sin(ph)
		local c = 0.5 + 0.5 * cos(s)
		local crest = c * c * (0.6 + 0.4 * c)
		local grow = smooth(d / Shore.BreakerDepth)
		local a = pBreaker * rough * pHush * far * (Shore.BreakerEdge + (Shore.Breaker - Shore.BreakerEdge) * grow)
		a *= 0.75 + 0.25 * sin(pT * TAU / 72 + along * 2) -- they come in sets
		y += a * (crest - 0.3)
		foam = smooth((crest - 0.62) / 0.3) * clamp(1.5 - d / 11, 0, 1) * min(1, pBreaker * 1.4)
	end
	if pGreat > 0.01 then
		local at, tau = greatAt(coast[4])
		local run = tau / Great.Travel
		-- the shore is drawn bare, then the last thin sheet runs up, then all of it slides back
		local draw = smooth((run - 0.3) / 0.45) * (1 - smooth((run - 0.86) / 0.13))
			+ 0.8 * smooth((tau - Great.Travel - 5) / 9) * (1 - smooth((tau - Great.Travel - 14) / 16))
		local up = smooth((run - 0.9) / 0.1) * (1 - smooth((tau - Great.Travel - 2) / 9))
		local reach = coast[6]
		y += pGreat * pHush * (up * Great.Runup - draw * Great.Draw) * reach
		if run < 1.06 then
			local s = D - at
			local w = Great.Width + Great.WidthFar * smooth(at / Great.Full)
			s /= w * (if s > 0 then Great.Back else Great.Front)
			if s < 3 and s > -3 then
				local H = Great.Edge + Great.Height * smooth((at + 60) / Great.Full) ^ Great.Fade
				H *= pGreat * rough * pHush * coast[5]
				H *= smooth(tau / 9) * (1 - smooth((run - 0.97) / 0.09))
				H = min(H, Great.DepthShare * d + Great.Edge)
				local bell = exp(-s * s)
				lift = H * bell
				y += lift
				-- it breaks from the crest forward and leaves a white road behind it
				local broke = 1 - smooth((at - 500) / 700)
				local white = if s < 0 then bell else exp(-s * 1.1)
				foam = max(foam, broke * white * smooth(H / 2.5) * (if s < 0 then smooth((bell - 0.25) / 0.4) else 1))
			end
		end
	end
	return y, foam, lift
end

-- Leviathans, storms and skills that move the water. Returns rise and white water.
local function disturbed(x: number, z: number, t: number): (number, number)
	local y, foam = 0, 0
	for _, d in disturbances do
		if d.kind ~= "hush" and t > d.t0 and t < d.t1 then
			local age = t - d.t0
			local env = smooth(age / 2.5) * smooth((d.t1 - t) / 3)
			local h = d.height or 0
			local speed = d.speed or 0
			local dx, dz = x - d.x, z - d.z
			if d.kind == "swell" then -- a hump over something that moves under the surface, with a trailing wake
				local ux, uz = d.dirX or 1, d.dirZ or 0
				dx -= ux * speed * age
				dz -= uz * speed * age
				local along, side = dx * ux + dz * uz, dx * uz - dz * ux
				local r = d.radius
				local hump = exp(-(along * along / (r * r * 2.6) + side * side / (r * r)))
				y += env * h * hump
				if along < 0 and along > -r * 7 then
					local arm = math.abs(side) + along * 0.45
					local w = r * 0.45
					local wake = exp(-(arm / w) ^ 2) * (1 + along / (r * 7))
					y += env * h * 0.3 * wake
					foam = max(foam, env * wake * 0.7)
				end
			elseif d.kind == "ring" then -- one circle running outward
				local r = sqrt(dx * dx + dz * dz)
				local at = speed * age
				local s = (r - at) / d.radius
				if s < 3 and s > -3 then
					local fall = smooth(age / 0.4) * (1 - (age / (d.t1 - d.t0))) / (1 + at / (d.radius * 6))
					y += h * fall * (exp(-s * s) - 0.45 * exp(-(s + 1.5) ^ 2))
					foam = max(foam, fall * exp(-(s + 0.5) ^ 2 * 2))
				end
			elseif d.kind == "hollow" then -- drawn down, and turning if it has spin
				local r = sqrt(dx * dx + dz * dz) / d.radius
				if r < 3 then
					y -= env * h * (exp(-r * r) - 0.22 * exp(-(r - 1.5) ^ 2 * 3))
					if d.spin then
						foam = max(foam, env * smooth(1.4 - r) * (0.35 + 0.35 * sin(math.atan2(dz, dx) * 3 + r * 5 - t * d.spin * 2)))
					end
				end
			elseif d.kind == "rogue" then -- a wall of water, steep in front, `span` studs long
				local ux, uz = d.dirX or 1, d.dirZ or 0
				local s = dx * ux + dz * uz - speed * age
				local side = math.abs(dx * uz - dz * ux)
				local span = d.span or 1200
				s = -s / (d.radius * (if s < 0 then 1.6 else 0.6))
				if s < 3 and s > -3 and side < span then
					local crest = env * exp(-s * s) * (1 - smooth(side / span * 1.6 - 0.6))
					y += h * crest * smooth(pDepth / 40)
					foam = max(foam, crest * 0.8 * smooth(1 - math.abs(s + 0.15) * 2.4))
				end
			end
		end
	end
	return y, foam
end

local WHIRL = Config.Whirls.upper
-- Whether the great whirlpool reaches this place. Its middle lies far from every other region, so a box is enough.
local function whirls(x: number, z: number): boolean
	return Config.SunlessOurs and math.abs(x - WHIRL.x) < WHIRL.reach and math.abs(z - WHIRL.z) < WHIRL.reach
end

-- The great whirlpool at this place: studs from its middle, white arm 0..1 (strong pull) and the way its water runs; nil outside it.
function Sea.whirl(x: number, z: number, t: number): (number?, number, number, number)
	if not whirls(x, z) then
		return nil, 0, 0, 0
	end
	local r, arm = Whirl.arm(WHIRL, x, z, t)
	local m = max(r, 1)
	return if r < WHIRL.reach then r else nil, arm, -(z - WHIRL.z) / m, (x - WHIRL.x) / m
end

---------------------------------------------------------------- public: reading the water

-- Height of the visible surface at x, z (the waves' sideways motion is already undone).
function Sea.height(x: number, z: number, t: number): number
	prepare(x, z, t)
	local by = 0
	if #beasts > 0 then
		local _, calm
		by, _, calm = beastly(x, z, t)
		pHush *= calm
	end
	local _, ox, oz = swell(x, z, 0)
	_, ox, oz = swell(x - ox, z - oz, 0)
	local y = swell(x - ox, z - oz, 0)
	local s = shoreWaves(x, z)
	return pTide + y + s + by + (if #disturbances > 0 then (disturbed(x, z, t)) else 0) + (if whirls(x, z) then (Whirl.shape(WHIRL, x, z, t)) else 0)
end

-- Height, unit normal and velocity of the water there: y, nx, ny, nz, vx, vy, vz.
function Sea.sample(x: number, z: number, t: number): (number, number, number, number, number, number, number)
	local e = 3
	local y = Sea.height(x, z, t)
	local later = Sea.height(x, z, t + 0.1)
	local sx = (Sea.height(x + e, z, t) - y) / e
	local sz = (Sea.height(x, z + e, t) - y) / e
	local n = 1 / sqrt(sx * sx + sz * sz + 1)
	local cx, cz = Sea.current(x, z, t)
	-- water at a crest moves with the wave, in a trough against it
	prepare(x, z, t)
	local _, ax, az = swell(x, z, 0)
	prepare(x, z, t + 0.1)
	local _, bx, bz = swell(x, z, 0)
	return y, -sx * n, n, -sz * n, cx + (bx - ax) * 10, (later - y) * 10, cz + (bz - az) * 10
end

-- The still water level (tide and holds, no waves). Compare it with the ground to know if a place is dry.
function Sea.level(x: number, z: number, t: number): number
	prepare(x, z, t)
	return pTide
end

function Sea.depth(x: number, z: number, t: number): number
	prepare(x, z, t)
	return pDepth
end

-- Slow drift of the water in studs/s: the region's own stream, the tide going out or in, and whirlpools.
function Sea.current(x: number, z: number, t: number): (number, number)
	prepare(x, z, t)
	local cx, cz = 0, 0
	for i = 1, COUNT do
		local w = weights[i]
		if w > 0.004 then
			local d = Config.Regions[i].drift
			cx += d[1] * w
			cz += d[2] * w
		end
	end
	local open = smooth(pShore / 1500)
	cx *= open
	cz *= open
	local outX, outZ, D = pOutX, pOutZ, pShore
	-- the tide pulls out on the ebb and pushes in on the flood, strongest over the flats
	local pull = (tideShare(t + 1) - tideShare(t)) * 700 * (1 - smooth(D / 1800)) * smooth((D + 40) / 80)
	tideT = -1
	cx += outX * pull
	cz += outZ * pull
	for _, d in disturbances do
		if d.kind == "hollow" and d.spin and t > d.t0 and t < d.t1 then
			local env = smooth((t - d.t0) / 2.5) * smooth((d.t1 - t) / 3)
			local dx, dz = x - d.x, z - d.z
			local r = max(sqrt(dx * dx + dz * dz), 1)
			local q = r / d.radius
			local turn = env * d.spin * min(q, 1) * 2 * exp(-max(q - 1, 0) * 1.4) * 10
			cx += -dz / r * turn - dx / r * turn * 0.35
			cz += dx / r * turn - dz / r * turn * 0.35
		end
	end
	for _, b in beasts do
		local bx, bz = Beast.pull(b, x, z, t)
		cx += bx
		cz += bz
	end
	if whirls(x, z) then
		local wx, wz = Whirl.current(WHIRL, x, z, t)
		cx += wx
		cz += wz
	end
	return cx, cz
end

Sea.bed = Field.bed
Sea.shore = Field.shore
Sea.region = Field.region
Sea.deepness = Field.deepness

-- 0 over shallows and the reefs, 1 over the open deep: how soon the water closes to the eye (SeaClear).
function Sea.open(x: number, z: number, t: number): number
	local near = Config.Look.Clear
	local s = clamp((Sea.depth(x, z, t) - near[1]) / (near[2] - near[1]), 0, 1)
	return s * s * (3 - 2 * s) * (1 - Sea.place(x, z).weights[Field.Index.reefs])
end

-- True where this sea is the water: not on land, not in the Sunless Sea while it keeps its old water, not at the city copies in the far south.
function Sea.covers(x: number, z: number): boolean
	return z < Config.Look.HideZ and Field.shore(x, z) > -Config.Shore.LandSink and (Config.SunlessOurs or Field.region(x, z) ~= "sunless")
end

-- For the drawn surface only. place() reads the ground once per vertex; surface() then gives the moved point and what colours it.
function Sea.place(x: number, z: number): Place
	local place = newPlace()
	gather(x, z, place)
	return place
end

-- Seconds until the crest of the next great wave passes this spot, and how strong it is on this coast (0 = none comes here).
function Sea.nextGreat(x: number, z: number, t: number): (number, number)
	local strength = Sea.place(x, z).great
	if strength < 0.01 then
		return math.huge, 0
	end
	pT = t % WRAP
	local _, tau = greatAt(stagger(x, z))
	local share = clamp(Field.shore(x, z) / Great.From, 0, 1)
	return ((1 - share ^ (2 / 3)) * Great.Travel - tau) % Great.Period, strength
end

-- How strongly the great wave is laying itself down at this stretch of shore now, 0..1.
function Sea.mercy(place: Place, x: number, z: number, t: number): number
	if place.great < 0.01 or place.shore > Great.DrawReach then
		return 0
	end
	pT = t % WRAP
	local coast = place.coast
	local _, tau = greatAt(if coast then coast[4] else stagger(x, z))
	return smooth((tau / Great.Travel - 0.92) / 0.08) * (1 - smooth((tau - Great.Travel - 5) / 9)) * min(1, place.great)
end

-- minL drops waves too short for the caller's grid. Returns y, sidewaysX, sidewaysZ, white water 0..1,
-- depth of the water there (waves included), fold of the swell 0..1, the great wave's lift, still water depth, how much a leviathan smooths it, her own share of the rise.
function Sea.surface(place: Place, x: number, z: number, t: number, minL: number): (number, number, number, number, number, number, number, number, number, number)
	use(place, x, z, t)
	local y, ox, oz, fold = swellAt(place, x, z, minL)
	local s, foam, lift = shoreWaves(x, z, place)
	local dy, df, bed = 0, 0, pBed
	local by, dark = 0, 0
	if #beasts > 0 then
		local bf, calm
		by, bf, calm, dark = beastly(x + ox, z + oz, t) -- where this corner stands
		y, ox, oz, fold, df = y * calm, ox * calm, oz * calm, fold * calm, bf
	end
	if #disturbances > 0 then
		local foams
		dy, foams = disturbed(x, z, t)
		df = max(df, foams)
	end
	if whirls(x, z) then
		local wy, wf = Whirl.shape(WHIRL, x, z, t, minL)
		dy += wy
		df = max(df, wf)
		bed += wy -- its throat falls through the floor and is no shallow
	end
	y += pTide + s + dy + by
	return y, ox, oz, max(foam, df), y - bed, fold, lift, pDepth, dark, by
end

-- Where the water of a rest place stands and how far it has moved sideways, for many things that float far out (burning oil): rise, sideways x, z.
-- One place serves every spot of a small field. No shore waves: only from 1,500 studs off the shore, 5,000 where the great wave comes.
function Sea.ride(place: Place, x: number, z: number, t: number): (number, number, number)
	use(place, x, z, t)
	local y, ox, oz = swell(x, z, 0)
	if #beasts > 0 then
		local by, _, calm = beastly(x + ox, z + oz, t)
		y, ox, oz = y * calm + by, ox * calm, oz * calm
	end
	if #disturbances > 0 then
		y += (disturbed(x, z, t))
	end
	if whirls(x, z) then
		y += (Whirl.shape(WHIRL, x, z, t))
	end
	return y + pTide, ox, oz
end

return Sea
]=] },
{ place = "ReplicatedStorage", name = "SeaStrokes", class = "ModuleScript", old = nil, source = [=[
--!strict
--!native
-- Purpose: the painted strokes of white water that run with a whirlpool's stream, as plain numbers (no instances).
-- Dependencies: SeaWhirl for height and arms; its numbers and SeaConfig.Strokes come in as tables.
-- Public: SeaStrokes.new(whirl, look) -> strokes; strokes:update(t, ex, ey, ez, from, to) fills .x .y .z .alpha (points corners a stroke).
--
-- Stream and pull both fall off as 1/r, so every drop runs a logarithmic spiral: r^2 shrinks evenly in time. A stroke is a
-- piece of such a path, a function of time alone: nothing is stored, and every client sees the same strokes.

local here = script.Parent :: any
local Whirl = require(here:WaitForChild("SeaWhirl"))

local SeaStrokes = {}
SeaStrokes.__index = SeaStrokes

local sqrt, log, cos, sin, max, min, clamp, floor = math.sqrt, math.log, math.cos, math.sin, math.max, math.min, math.clamp, math.floor
local TAU = math.pi * 2

export type Look = {
	count: number, joints: number, from: number, to: number, life: number, long: { number }, wide: { number }, lift: number, liftFar: number,
	torn: number, road: number, calm: number, most: number, near: { number },
}

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end
local function hash(n: number): number
	local v = sin(n * 12.9898) * 43758.5453
	return v - floor(v)
end

function SeaStrokes.new(whirl: Whirl.Whirl, look: Look)
	local n = look.count * look.joints * 2
	return setmetatable({
		whirl = whirl, look = look, points = look.joints * 2,
		x = table.create(n, 0), y = table.create(n, 0), z = table.create(n, 0), alpha = table.create(n, 0),
	}, SeaStrokes)
end

-- Works out strokes from..to for server time t and the eye at ex, ey, ez.
function SeaStrokes.update(self: any, t: number, ex: number, ey: number, ez: number, from: number, to: number)
	local w, look = self.whirl, self.look
	local X, Y, Z, A = self.x, self.y, self.z, self.alpha
	local joints, points = look.joints, self.points
	local sink = 2 * w.pull * w.brim -- how fast r^2 shrinks
	local bend = w.stream / (w.pull * w.brim) -- turn for every e-fold inward
	for i = from, to do
		local torn = i <= look.count * look.torn -- it lies along the border of a dark road, half its life ahead of the arm and half behind
		local life = look.life * (0.7 + 0.6 * hash(i)) * (if torn then 0.4 else 1)
		local run = t / life + hash(i + 0.31)
		local turn = floor(run)
		local age = run - turn
		local seed = i + (turn % 997) * 0.618
		-- born denser towards the middle, where the water is whitest
		local share = hash(seed + 0.17)
		local r0 = look.from + (look.to - look.from) * share ^ 1.7
		local a0 = hash(seed + 0.53) * TAU
		if torn then
			local mid = life * 0.5
			local rm = sqrt(max(r0 * r0 - sink * mid, 400))
			local turned = (t + (0.5 - age) * life) % w.period / w.period * TAU
			local border = (if i % 2 == 0 then 1.35 else -1.35) + 0.5 * (hash(seed + 0.29) - 0.5)
			a0 = turned + (i // 2 % w.arms * TAU + border - w.wind * log(rm / w.brim)) / w.arms - bend * log(r0 / rm)
		end
		local size = r0 / look.to
		local long = look.long[1] + (look.long[2] - look.long[1]) * sqrt(size) * (0.5 + hash(seed + 0.71))
		local wide = (look.wide[1] + (look.wide[2] - look.wide[1]) * size) * (0.4 + 1.2 * hash(seed + 0.93) ^ 2)
		local flow = min(sqrt(w.stream ^ 2 + (w.pull * w.brim) ^ 2) / r0, w.streamMost)
		local now = age * life
		local grown = smooth(age * 5) * smooth((1 - age) * 4)
		local lonely = not torn and hash(seed + 0.37) < look.road -- a thin line of old foam that is out on the dark water by itself
		if lonely then
			long, wide = long * 2.4, wide * 0.4
		end
		if torn then
			wide *= 1.3
		end
		long = min(long, 0.5 * sqrt(max(r0 * r0 - sink * now, 400))) -- close to the hole a long one would show its corners
		wide = min(wide, 0.07 * long)
		local base = (i - 1) * points
		for j = 1, joints do
			local k = (j - 1) / (joints - 1)
			local r = sqrt(max(r0 * r0 - sink * (now - long * k / flow), 400))
			local a = a0 + bend * log(r0 / r)
			local ca, sa = cos(a), sin(a)
			local px, pz = w.x + ca * r, w.z + sa * r
			local y, white = Whirl.shape(w, px, pz, t)
			local d = sqrt((px - ex) ^ 2 + (y - ey) ^ 2 + (pz - ez) ^ 2)
			y += look.lift + d * look.liftFar
			-- a brush laid down round, dragged and lifted off thin; it only paints where the water is white, and the stream draws it out
			local touch = if torn then 0.55 * (1 - smooth((r - w.armFrom) / (w.armTo - w.armFrom))) elseif lonely then 0.9 * (1 - smooth((d - 700) / 400)) else look.calm + (1 - look.calm) * smooth((white - 0.12) / 0.45)
			local half = wide * (0.35 + 0.65 * r / r0) * grown * touch * min(k * 3.2, 1) ^ 0.6 * (1 - k) ^ 0.7 * 0.5
			local o = base + j * 2 - 1
			X[o], Y[o], Z[o] = px - ca * half, y, pz - sa * half
			X[o + 1], Y[o + 1], Z[o + 1] = px + ca * half, y, pz + sa * half
			A[o] = look.most * touch * Whirl.light(w, r) * smooth(r / w.brim * 2 - 1.5) * smooth((d - look.near[1]) / (look.near[2] - look.near[1]))
			A[o + 1] = A[o]
		end
	end
end

return SeaStrokes
]=] },
{ place = "ReplicatedStorage", name = "SeaClock", class = "ModuleScript", old = 800620042, source = [=[
--!strict
-- Purpose: feeds the water function what changes: the game clock (tide), the weather (roughness), disturbances, leviathans.
-- Dependencies: Sea, SeaConfig, WorldTime's and WeatherService's attributes on ReplicatedStorage. Same on server and client.
-- Public: start(), now() -> server time, tide() -> ebb, pull, state, secondsLeft, Changed (clock or weather set anew).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local Sea = require(here:WaitForChild("Sea"))

local SeaClock = {}
SeaClock.Attribute = "SeaDisturb" -- the server's list, as JSON on ReplicatedStorage
SeaClock.Beasts = "SeaBeasts" -- the leviathans near the surface, the same way

local changed = Instance.new("BindableEvent")
SeaClock.Changed = changed.Event
local started = false

function SeaClock.now(): number
	return workspace:GetServerTimeNow()
end

function SeaClock.tide(): (number, number, string, number)
	return Sea.tide(SeaClock.now())
end

local function number(name: string, fallback: number): number
	local v = ReplicatedStorage:GetAttribute(name)
	return if type(v) == "number" then v else fallback
end

local function readClock()
	local ok, cfg = pcall(function()
		return (require(ReplicatedStorage:FindFirstChild("WorldTime") :: any) :: any).CFG
	end)
	local day = if ok and cfg and cfg.DayMinutes then cfg.DayMinutes * 60 else Config.Tide.DaySeconds
	local night = if ok and cfg and cfg.NightMinutes then cfg.NightMinutes * 60 else Config.Tide.NightSeconds
	Sea.setClock(number("WT_Epoch", 0), math.max(number("WT_Scale", 1), 0.01), day, night)
	changed:Fire()
end

local function readWeather()
	local waves = Config.Weather :: { [string]: number }
	local from = waves[tostring(ReplicatedStorage:GetAttribute("W_From"))] or 1
	local to = waves[tostring(ReplicatedStorage:GetAttribute("W_To"))] or 1
	local start = number("W_Start", 0)
	Sea.setRough(from, to, start, start + math.max(number("W_Len", 0), Config.WeatherSeconds))
end

-- Hands a list the server keeps as JSON to the sea; a text that can't be read changes nothing.
local function read(name: string, set: ({ any }) -> ())
	local text = ReplicatedStorage:GetAttribute(name)
	if type(text) ~= "string" or text == "" then
		set({})
		return
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, text)
	if ok and type(list) == "table" then
		set(list)
	end
end

function SeaClock.start()
	if started then
		return
	end
	started = true
	for _, name in { "WT_Epoch", "WT_Scale" } do
		ReplicatedStorage:GetAttributeChangedSignal(name):Connect(readClock)
	end
	for _, name in { "W_From", "W_To", "W_Start", "W_Len" } do
		ReplicatedStorage:GetAttributeChangedSignal(name):Connect(readWeather)
	end
	for name, set in { [SeaClock.Attribute] = Sea.setDisturbances, [SeaClock.Beasts] = Sea.setBeasts } do
		ReplicatedStorage:GetAttributeChangedSignal(name):Connect(function()
			read(name, set)
		end)
		read(name, set)
	end
	readClock()
	readWeather()
end

return SeaClock
]=] },
{ place = "ReplicatedStorage", name = "SeaFloat", class = "ModuleScript", old = 352340372, source = [=[
--!strict
-- Purpose: answers the older systems' question "is this water?" now that the open sea is no longer Terrain water.
-- Dependencies: Sea, SeaClock (client side for the moving height), SeaConfig.Swim.
-- Public: drowned(p) (under today's high water), wet(p) (under water now), surface(x, z, ground) -> y, horse(human, root) -> boolean

local here = script.Parent :: any
local Sea = require(here:WaitForChild("Sea"))
local SeaClock = require(here:WaitForChild("SeaClock"))
local Config = require(here:WaitForChild("SeaConfig"))
local HORSE = Config.Swim.Horse

local SeaFloat = {}

-- Ground the sea covers at high water. World builders must not put land things there.
function SeaFloat.drowned(p: Vector3): boolean
	return p.Y < HORSE.HighWater and Sea.covers(p.X, p.Z)
end

function SeaFloat.wet(p: Vector3): boolean
	return p.Y < HORSE.Highest and Sea.covers(p.X, p.Z) and p.Y < Sea.height(p.X, p.Z, SeaClock.now())
end

-- What lies on top at x, z: the ground, or the still water over it.
function SeaFloat.surface(x: number, z: number, ground: number): number
	if ground > HORSE.HighWater or not Sea.covers(x, z) then
		return ground
	end
	return math.max(ground, Sea.level(x, z, SeaClock.now()))
end

local STATES = { Enum.HumanoidStateType.Freefall, Enum.HumanoidStateType.Running, Enum.HumanoidStateType.GettingUp, Enum.HumanoidStateType.Landed }
local afloat: { [Humanoid]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function set(human: Humanoid, on: boolean)
	if (afloat[human] == true) == on then
		return
	end
	afloat[human] = if on then true else nil
	for _, state in STATES do
		human:SetStateEnabled(state, not on)
	end
	human:ChangeState(if on then Enum.HumanoidStateType.Swimming else Enum.HumanoidStateType.GettingUp)
end

-- Called by the rider's client each frame while riding. Lifts the horse until its back is above the water.
function SeaFloat.horse(human: Humanoid, root: BasePart): boolean
	local p = root.Position
	local hip = human.HipHeight + root.Size.Y / 2
	if p.Y - hip > HORSE.Highest or not Sea.covers(p.X, p.Z) then
		set(human, false)
		return false
	end
	local y = Sea.height(p.X, p.Z, SeaClock.now())
	local deep = y - (p.Y - hip)
	set(human, deep > hip * (if afloat[human] then HORSE.Leave else HORSE.Enter))
	if not afloat[human] then
		return false
	end
	local up = math.clamp((y - root.Size.Y * HORSE.Sunk - p.Y) * HORSE.Pull, -HORSE.Sink, HORSE.Rise)
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X, up, v.Z)
	return true
end

return SeaFloat
]=] },
{ place = "ReplicatedStorage", name = "SeaLight", class = "ModuleScript", old = 836489588, source = [=[
--!strict
--!optimize 2
--!native
-- Purpose: light on the water, painted into its colours: the sky at a low angle, the sun's road, light through a crest, cloud shadows.
-- Dependencies: SeaConfig.Light (pure numbers; the colours of the hours come from ElysiumTheme.Sea.Sky through the caller).
-- Public: air(hours, hour, sunX, sunY, sunZ, grey) -> Air, shade(air, toEye x3, normal x3, through, glow x3, colour x3, foam, distance) -> r, g, b, cloud(x, z, t) -> 0..1, path(air, toEye x3, distance, x, z, t, cell) -> 0..1

local here = script.Parent :: any
local LIGHT = require(here:WaitForChild("SeaConfig")).Light

local SeaLight = {}
local sqrt, max, min, abs, clamp = math.sqrt, math.max, math.min, math.abs, math.clamp

-- toward / away / high: the sky low beside the sun, low on the other side, and overhead. sun: colour of its road. r, g, b in 0..1
export type Hour = { hour: number, toward: { number }, away: { number }, high: { number }, sun: { number }, road: number }
export type Air = { toward: { number }, away: { number }, high: { number }, sun: { number }, road: number, x: number, y: number, z: number, fx: number, fz: number, low: number, grey: number, wet: number?, rain: { number }?, rainTone: { number }? }

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- The sky of this hour, between the two nearest entries (hours rise; the list closes over midnight). grey 0..1 = a storm's lid.
function SeaLight.air(hours: { Hour }, hour: number, sx: number, sy: number, sz: number, grey: number): Air
	local n = #hours
	local a, b = hours[n], hours[1]
	for i = 1, n do
		if hours[i].hour <= hour then
			a, b = hours[i], hours[i % n + 1]
		end
	end
	local k = ((hour - a.hour) % 24) / max((b.hour - a.hour) % 24, 0.01)
	local function mix(p: { number }, q: { number }, lid: number): { number }
		local out = {}
		for c = 1, 3 do
			out[c] = p[c] + (q[c] - p[c]) * k
		end
		local tone = (out[1] + out[2] + out[3]) / 3 * (1 - 0.25 * lid)
		for c = 1, 3 do
			out[c] += (tone - out[c]) * lid
		end
		return out
	end
	local flat = max(sqrt(sx * sx + sz * sz), 1e-4)
	local road = (a.road + (b.road - a.road) * k) * (1 - 0.85 * grey) * smooth((sy + 0.08) / 0.12)
	return {
		toward = mix(a.toward, b.toward, grey * 0.6), away = mix(a.away, b.away, grey * 0.5), high = mix(a.high, b.high, grey * 0.6), sun = mix(a.sun, b.sun, 0),
		road = road, x = sx, y = sy, z = sz, fx = sx / flat, fz = sz / flat, low = 1 - smooth((sy - 0.15) / 0.7), grey = grey, rain = nil, rainTone = nil,
	}
end

-- The broken path of light under the sun, 0 beside it. It lies on the water between the eye and the sun, in pieces as large as the grid can hold.
function SeaLight.path(air: Air, vx: number, vy: number, vz: number, away: number, x: number, z: number, t: number, cell: number): number
	local P = LIGHT.Path
	local ahead = -(vx * air.fx + vz * air.fz)
	if ahead < 0.2 or air.road < 0.02 then
		return 0
	end
	local wide = P.Wide * ahead + P.Near / away
	local side = abs(vx * air.fz - vz * air.fx) / wide
	-- looking down steeper than the sun stands, there is little left to mirror
	local reach = (1 - (1 - P.Hollow) * smooth((vy - max(air.y, 0) - 0.02) / 0.3)) * smooth((away - P.Close[1]) / (P.Close[2] - P.Close[1]))
	if side >= 1.6 or reach <= 0 then
		return 0
	end
	local along, across = (x * air.fx + z * air.fz) / (cell * P.Along), (x * air.fz - z * air.fx) / (cell * P.Across)
	local piece = math.noise(across, along, t * P.Drift) + 0.5 * math.noise(across * 2.3, along * 1.9, 7.7 + t * P.Drift)
	-- whole at its heart, only single pieces at its sides
	return smooth((piece + 0.36 + 0.1 * air.low - 0.62 * side) / P.Soft) * (1 - smooth((side - 0.7) / 0.9)) * reach * (1 - smooth((away - P.Fade[1]) / (P.Fade[2] - P.Fade[1])))
end

-- The place on the water this far from the eye under the sun, aside = an angle to its left or right.
function SeaLight.under(air: Air, x: number, z: number, away: number, aside: number): (number, number)
	return x + (air.fx - air.fz * aside) * away, z + (air.fz + air.fx * aside) * away
end

-- v = unit vector to the eye, n = the surface, through = how thin the crest is (0..1), g = its glow, then the water's own colour, foam and distance,
-- clear = how much the floor shows (0..1), low = how deep in a trough (0..1), path = SeaLight.path.
function SeaLight.shade(air: Air, vx: number, vy: number, vz: number, nx: number, ny: number, nz: number, through: number, gr: number, gg: number, gb: number, r: number, g: number, b: number, foam: number, away: number, clear: number, low: number, path: number): (number, number, number)
	local facing = nx * vx + ny * vy + nz * vz
	-- clear shallow water shows its own colour: glare over it would only turn turquoise into mud
	local own = 1 - LIGHT.Clear * clear * (1 - foam)
	-- a crest between the eye and the sun lights up from inside
	local against = max(-(vx * air.fx + vz * air.fz), 0)
	local lit = min(through * (LIGHT.Through + LIGHT.ThroughSun * against * against * air.road * (0.4 + 0.6 * air.low)), 0.85)
	r += (gr - r) * lit
	g += (gg - g) * lit
	b += (gb - b) * lit
	-- what the water mirrors: small ripples the grid cannot hold keep it from ever becoming a clean mirror
	local rx, ry, rz = 2 * facing * nx - vx, abs(2 * facing * ny - vy), 2 * facing * nz - vz
	-- rain beats the ripples rough: the mirror goes dull
	local wetness = air.wet or 0
	local coarse = LIGHT.Rough + (LIGHT.Wet[1] - LIGHT.Rough) * wetness
	local slant = 1 - sqrt(facing * facing * (1 - coarse) + coarse)
	local s2 = slant * slant
	local mirror = min((0.02 + 0.98 * s2 * s2 * slant) * LIGHT.Sky, LIGHT.SkyMost) * (1 - 0.7 * foam) * own * (1 - LIGHT.Wet[2] * wetness)
	local side = (rx * air.fx + rz * air.fz) / max(sqrt(rx * rx + rz * rz), 1e-4) * 0.5 + 0.5
	side = side * side * side
	local up = smooth(ry / 0.55)
	local T, A, H = air.toward, air.away, air.high
	local mr, mg, mb = A[1] + (T[1] - A[1]) * side, A[2] + (T[2] - A[2]) * side, A[3] + (T[3] - A[3]) * side
	r += (mr + (H[1] - mr) * up - r) * mirror
	g += (mg + (H[2] - mg) * up - g) * mirror
	b += (mb + (H[3] - mb) * up - b) * mirror
	-- mist between the far crests, in the colour of the sky low in that direction
	local M = LIGHT.Mist
	local mist = M.Most * low * smooth((away - M.From) / (M.Full - M.From))
	if mist > 0 then
		local towards = 0.5 + 0.5 * against
		towards = towards * towards * towards
		r += (A[1] + (T[1] - A[1]) * towards - r) * mist
		g += (A[2] + (T[2] - A[2]) * towards - g) * mist
		b += (A[3] + (T[3] - A[3]) * towards - b) * mist
	end
	-- the veil of rain (air.rain = where the sky hangs it) swallows the far waves
	local rain, tone = air.rain, air.rainTone
	if rain and tone then
		local W = LIGHT.Rain
		local wet = W.Most * smooth((-(vx * rain[1] + vz * rain[2]) - W.Outer) / (W.Inner - W.Outer)) * smooth((away - W.From) / (W.Full - W.From))
		r, g, b = r + (tone[1] - r) * wet, g + (tone[2] - g) * wet, b + (tone[3] - b) * wet
	end
	-- a glow under the strokes of light, added to the water: mixed in, a warm sun on blue water turns brown. On clear water only slopes that face the sun keep it
	if path > 0 then
		local P, S = LIGHT.Path, air.sun
		local faces = smooth((nx * air.fx + nz * air.fz) * 5 + 0.1)
		local road = min(path * air.road * P.Most, 1) * (1 - LIGHT.Wet[3] * wetness) * (P.Low + (1 - P.Low) * air.low) * (1 - 0.6 * foam) * (1 - clear * (1 - faces) * 0.9)
		r, g, b = r + S[1] * road, g + S[2] * road, b + S[3] * road
	end
	return min(r, 1), min(g, 1), min(b, 1)
end

-- How bright it is under the drifting clouds: 1 in the open, less in a shadow.
function SeaLight.cloud(x: number, z: number, t: number): number
	local C = LIGHT.Cloud
	local u, v = (x + t * C.Wind[1]) / C.Size, (z + t * C.Wind[2]) / C.Size
	return 1 - C.Dark * smooth((math.noise(u, v, 2.3) + 0.4 * math.noise(u * 2.7, v * 2.7, 8.1) - 0.02) / 0.28)
end

return SeaLight
]=] },
{ place = "ReplicatedStorage", name = "SeaClear", class = "ModuleScript", old = 833718708, source = [=[
--!strict
--!optimize 2
--!native
-- Purpose: the one rule for looking into the water: how closed the surface is, and how much of a thing below it shows at which depth.
-- Dependencies: SeaConfig.Clear (pure numbers, no instances).
-- Public: opacity(facing, rim, foam, grey, open) -> 0..1, night(hour) -> 0..1, seen(depth, kind, night, grey, open) -> 0..1, tone(colour, deep, depth, light, night, grey, open) -> Color3

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local CLEAR = Config.Clear
local BEHIND = CLEAR.Tone * Config.Look.StrokeTone -- the dark behind the clear water against the region's deep colour; what fades must end in that, or it stays visible as a pale shape

local SeaClear = {}
local min, max = math.min, math.max

export type Kind = "detail" | "shape" | "light"

local function smooth(a: number): number
	a = min(max(a, 0), 1)
	return a * a * (3 - 2 * a)
end

-- facing = cosine between the surface and the way to the eye, rim = distance from the middle of the clear water as a share of its half width,
-- open = 0 over shallows and reefs, 1 in the open sea (Sea.open).
function SeaClear.opacity(facing: number, rim: number, foam: number, grey: number, open: number): number
	local through = smooth((facing - CLEAR.Flat) / (CLEAR.Steep - CLEAR.Flat)) * (1 - smooth((rim - CLEAR.Rim) / (0.95 - CLEAR.Rim)))
	return 1 - CLEAR.Most * (1 - (1 - CLEAR.Open) * open) * through * (1 - foam) * (1 - CLEAR.Storm * grey)
end

-- 1 in the dark hours, 0 by day, with a dusk and a dawn between.
function SeaClear.night(hour: number): number
	return smooth((math.abs(hour - 12) - CLEAR.Dusk[1]) / (CLEAR.Dusk[2] - CLEAR.Dusk[1]))
end

-- How much of a thing this many studs under the surface is left: its colour and detail, its bare shape, or the body of a light. Gone at the limit.
function SeaClear.seen(depth: number, kind: Kind, night: number, grey: number, open: number): number
	local reach = CLEAR.Reach[kind]
	local limit = (reach.day + (reach.night - reach.day) * night) * (1 - reach.storm * grey) * (1 - (1 - reach.open) * open)
	return 1 - smooth(depth / limit)
end

-- The engine puts no fog inside the water, so whatever lives there takes on its colour by itself, in three steps:
-- tinted just under the surface, then only a darker shape, then nothing but water. light = the thing shines by itself: it has no dark shape.
function SeaClear.tone(colour: Color3, deep: Color3, depth: number, light: boolean, night: number, grey: number, open: number): Color3
	-- a light's body takes no shade from the night around it, so what it fades into is darkened here
	local k = if light then BEHIND * (1 - CLEAR.Dim * night) else BEHIND
	deep = Color3.new(deep.R * k, deep.G * k, deep.B * k)
	if light then
		return deep:Lerp(colour, SeaClear.seen(depth, "light", night, grey, open))
	end
	local shape = Color3.new(deep.R * CLEAR.Shape, deep.G * CLEAR.Shape, deep.B * CLEAR.Shape)
	local tinted = shape:Lerp(colour, SeaClear.seen(depth, "detail", night, grey, open))
	return deep:Lerp(tinted, SeaClear.seen(depth, "shape", night, grey, open))
end

return SeaClear
]=] },
{ place = "ReplicatedStorage", name = "SeaFar", class = "ModuleScript", old = 316318255, source = [=[
--!strict
--!native
-- Purpose: the flat sea beyond the waves: which big still pieces lie where, how low and in what colour. Pure numbers.
-- Dependencies: Sea, SeaField, SeaConfig.Look.
-- Public: tiles(tones) -> { Tile }, level(tile, t) -> y of its top, colour(tile, y, air, eye) -> r, g, b, under(tile, cx, cz) -> boolean, skirt() -> { { x, z } }, tile(x, z, tones) -> Tile?

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local Sea = require(here:WaitForChild("Sea"))
local Field = require(here:WaitForChild("SeaField"))
local Light = require(here:WaitForChild("SeaLight"))

local SeaFar = {}
local LOOK = Config.Look
local SIZE, HALF = LOOK.Tile, LOOK.Tile / 2
local SHARES = { -0.5, -0.25, 0, 0.25, 0.5 }

export type Tile = { x: number, z: number, r: number, g: number, b: number, spots: { { number } } }
type Tones = { [string]: { deep: { number }, mid: { number }, shallow: { number } } } -- r, g, b in 0..1

local function between(v: number, range: { number }): number
	v = math.clamp((v - range[1]) / (range[2] - range[1]), 0, 1)
	return v * v * (3 - 2 * v)
end

local weights = table.create(#Config.Regions, 0)

-- One piece with its middle at x, z; nil where it would lie wholly under land or in the Sunless Sea.
function SeaFar.tile(x: number, z: number, tones: Tones): Tile?
	local spots: { { number } } = {}
	local mixed, sum = { 0, 0, 0 }, 0
	for _, i in SHARES do
		for _, j in SHARES do
			local px, pz = x + i * SIZE, z + j * SIZE
			if Field.shore(px, pz) > 0 then
				Field.weights(px, pz, weights)
				if Config.SunlessOurs or weights[Field.Index.sunless] < 0.5 then
					table.insert(spots, { px, pz })
					-- the same turn from pale to dark as in the waves
					local depth = -Field.bed(px, pz)
					local clear, pale = 1 - between(depth, LOOK.Clear), 1 - between(depth, LOOK.Pale)
					for n, region in Config.Regions do
						local w, tone = weights[n], tones[region.id]
						sum += w
						for c = 1, 3 do
							local v = tone.deep[c] + (tone.mid[c] - tone.deep[c]) * clear
							mixed[c] += (v + (tone.shallow[c] - v) * pale) * w
						end
					end
				end
			end
		end
	end
	if #spots == 0 then
		return nil
	end
	local tone = LOOK.StrokeTone / sum
	return { x = x, z = z, r = mixed[1] * tone, g = mixed[2] * tone, b = mixed[3] * tone, spots = spots }
end

-- The whole world's far sea, fixed in place.
function SeaFar.tiles(tones: Tones): { Tile }
	local out: { Tile } = {}
	for ix = -LOOK.Far, LOOK.Far - 1 do
		for iz = -LOOK.Far, LOOK.Far - 1 do
			local tile = SeaFar.tile((ix + 0.5) * SIZE, (iz + 0.5) * SIZE, tones)
			if tile then
				table.insert(out, tile)
			end
		end
	end
	return out
end

-- Its lowest still water: harbours and river mouths that hold their water must not lift the piece above the open sea.
function SeaFar.level(tile: Tile, t: number): number
	local y = math.huge
	for _, s in tile.spots do
		y = math.min(y, Sea.level(s[1], s[2], t))
	end
	return y - LOOK.FarLow
end

-- The piece in this hour's light. Its nearest edge and its middle share the angle, so near pieces don't turn dark.
function SeaFar.colour(tile: Tile, y: number, air: any, eye: { number }): (number, number, number)
	local dx, dy, dz = eye[1] - tile.x, math.max(eye[2] - y, 1), eye[3] - tile.z
	local m = math.sqrt(dx * dx + dy * dy + dz * dz)
	local tone = LOOK.StrokeTone
	local r, g, b = Light.shade(air, dx / m, dy / m, dz / m, 0, 1, 0, 0, 0, 0, 0, tile.r / tone, tile.g / tone, tile.b / tone, 0, m, 0, 0, 0)
	return r * tone, g * tone, b * tone
end

-- True where the piece would lie under the waves around cx, cz and could show in a trough.
function SeaFar.under(tile: { x: number, z: number }, cx: number, cz: number): boolean
	local near = LOOK.Reach + HALF
	return math.abs(tile.x - cx) < near and math.abs(tile.z - cz) < near
end

-- The pieces that travel with the waves and close the gap to the fixed ones, from the middle of the waves.
function SeaFar.skirt(): { { number } }
	local out: { { number } } = {}
	for ix = -2, 1 do
		for iz = -2, 1 do
			if ix < -1 or ix > 0 or iz < -1 or iz > 0 then
				table.insert(out, { (ix + 0.5) * SIZE, (iz + 0.5) * SIZE })
			end
		end
	end
	return out
end

return SeaFar
]=] },
{ place = "ReplicatedStorage", name = "SeaChurn", class = "ModuleScript", old = nil, source = [=[
--!strict
--!native
-- Purpose: the broken white water where a wave that a hull threw up has fallen back: it lies on the sea, drifts with it and dies.
-- Dependencies: Sea (its stream), SeaConfig.Churn
-- Public: SeaChurn.new() -> churn; churn:step(now, ships) with each ship's port and star (0..1, how much falls back on that side now; nil = 0); churn:land(x, z, radius, strength, now): water that comes down anywhere;
-- churn:at(x, z) -> white 0..1

local here = script.Parent :: any
local Sea = require(here:WaitForChild("Sea"))
local LOOK = require(here:WaitForChild("SeaConfig")).Churn

local SeaChurn = {}
SeaChurn.__index = SeaChurn

type Patch = { x: number, z: number, ax: number, az: number, side: number, born: number, power: number, low: number, long: number, beam: number, reach: number, white: number, wide: number }
type Held = { port: Patch?, star: Patch? }

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

function SeaChurn.new()
	return setmetatable({
		patches = {} :: { Patch },
		held = setmetatable({}, { __mode = "k" }) :: { [any]: Held }, -- the patch still being fed, per ship and side
		now = 0,
	}, SeaChurn)
end

-- A patch grows while the water still comes down harder; once that has eased (low = the least since), the next fall starts a patch of its own.
local function feed(self: any, ship: any, was: Patch?, side: number, power: number, now: number): Patch?
	if was and (was.low < 1 or power < was.power * LOOK.Ease) then
		was.low = math.min(was.low, power)
		if power < was.low + LOOK.Least then
			return was
		end
		was = nil
	elseif was and power <= was.power then
		return was
	elseif power < LOOK.Least then
		return nil
	end
	local ax, az = -math.sin(ship.yaw), -math.cos(ship.yaw) -- the bow looks along -Z
	local out = ship.beam * LOOK.Out * side
	local new: Patch = was or { low = 1, reach = 0, white = 0, wide = 0 } :: any
	new.x, new.z = ship.x - az * out + ax * ship.length * LOOK.Ahead, ship.z + ax * out + az * ship.length * LOOK.Ahead
	new.ax, new.az, new.side = ax, az, side
	new.born, new.power, new.long, new.beam = now, math.min(power, 1), ship.length * LOOK.Long, ship.beam
	if not was then
		if #self.patches >= LOOK.Most then
			table.remove(self.patches, 1)
		end
		table.insert(self.patches, new)
	end
	return new
end

function SeaChurn.step(self: any, now: number, ships: { any }?)
	local dt = math.clamp(now - self.now, 0, 0.25)
	self.now = now
	for _, ship in ships or {} do
		local held = self.held[ship] or {}
		self.held[ship] = held
		held.port = feed(self, ship, held.port, -1, ship.port or 0, now)
		held.star = feed(self, ship, held.star, 1, ship.star or 0, now)
	end
	for i = #self.patches, 1, -1 do
		local p = self.patches[i]
		local age = (now - p.born) / LOOK.Seconds
		if age >= 1 or age < 0 then
			table.remove(self.patches, i)
		else
			local cx, cz = Sea.current(p.x, p.z, now)
			p.x += cx * dt
			p.z += cz * dt
			p.wide = p.beam * (LOOK.Wide[1] + (LOOK.Wide[2] - LOOK.Wide[1]) * p.power) * (1 + LOOK.Spread * age)
			p.reach = math.max(p.long, p.wide) ^ 2
			p.white = LOOK.White * (0.45 + 0.55 * p.power) * (1 - smooth(age))
		end
	end
end

-- Thrown or falling water comes down here: a round patch of its own, wherever it came from.
function SeaChurn.land(self: any, x: number, z: number, radius: number, strength: number, now: number)
	if #self.patches >= LOOK.Most then
		table.remove(self.patches, 1)
	end
	table.insert(self.patches, { x = x, z = z, ax = 1, az = 0, side = 1, born = now, power = math.clamp(strength, 0, 1), low = 1, long = radius, beam = radius / LOOK.Out, reach = 0, white = 0, wide = 0 })
end

-- It breaks open from the edge inwards as it ages.
function SeaChurn.at(self: any, x: number, z: number): number
	local white = 0
	for _, p in self.patches do
		local dx, dz = x - p.x, z - p.z
		if dx * dx + dz * dz < p.reach and p.white > white then
			local along, across = (dx * p.ax + dz * p.az) / p.long, (dz * p.ax - dx * p.az) * p.side
			across /= if across < 0 then math.min(p.wide, p.beam * LOOK.Out) else p.wide -- it never reaches under the keel to her other side
			local d = along * along + across * across
			if d < 1 then
				local hole = math.noise(x / LOOK.Hole, z / LOOK.Hole, p.born % 64)
				white = math.max(white, p.white * smooth((1 - d + hole * 1.1 - 0.55 * (1 - p.white / LOOK.White)) * 1.6))
			end
		end
	end
	return white
end

return SeaChurn
]=] },
{ place = "ReplicatedStorage", name = "SeaSurface", class = "ModuleScript", old = 866554954, source = [=[
--!strict
--!native
--!optimize 2
-- Purpose: the drawn water as plain numbers: a grid that follows the camera, fine near it and coarse far out.
-- Dependencies: Sea, SeaField, SeaLight, SeaClear, SeaConfig (no instances: SeaClient puts the numbers into meshes, the offline film draws them).
-- Public: new(layout, palette) -> surface; surface:follow(x, z), :update(t, ring, ring), :move(t, corner, corner), :slope and :shade(corner, corner). Set .air and .eye for the light.

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local Sea = require(here:WaitForChild("Sea"))
local Field = require(here:WaitForChild("SeaField"))
local Light = require(here:WaitForChild("SeaLight"))
local Clear = require(here:WaitForChild("SeaClear"))
local Whirl = require(here:WaitForChild("SeaWhirl"))

local REEFS = Field.Index.reefs
local SeaSurface = {}
SeaSurface.__index = SeaSurface

local floor, sqrt, min, max, clamp = math.floor, math.sqrt, math.min, math.max, math.clamp

-- n cells across (a multiple of 4), the finest cell in studs, how many rings (each doubles the cell)
export type Layout = { n: number, cell: number, levels: number }
export type Tone = { deep: { number }, mid: { number }, shallow: { number }, glow: { number } } -- r, g, b in 0..1
export type Palette = { [string]: Tone, foam: any, sand: any, light: any }

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local SECTORS = 8
function SeaSurface.new(layout: Layout, palette: Palette)
	local parts: { { ring: number, sector: number, a: number, b: number } } = {}
	local n, cell, levels = layout.n, layout.cell, layout.levels
	local gx: { number }, gz: { number }, level: { number }, first: { number } = {}, {}, {}, {}
	local index: { [number]: number } = {}
	local function key(x: number, z: number): number
		return (x + 100000) * 200000 + z + 100000
	end
	-- corners, ring by ring; a ring's inner edge belongs to the finer grid
	for l = 1, levels do
		local c = cell * 2 ^ (l - 1)
		local half = n / 2
		first[l] = #gx + 1
		local ring: { { number } } = {}
		for iz = -half, half do
			for ix = -half, half do
				if l == 1 or math.abs(ix) > half / 2 or math.abs(iz) > half / 2 then
					local x, z = ix * c, iz * c
					table.insert(ring, { x, z, floor((math.atan2(x, -z) / (2 * math.pi) * SECTORS + 0.5) % SECTORS), #ring })
				end
			end
		end
		-- corners that lie the same way stand together, so that what is behind the eye can rest
		table.sort(ring, function(p, q)
			return if p[3] == q[3] then p[4] < q[4] else p[3] < q[3]
		end)
		for _, p in ring do
			gx[#gx + 1], gz[#gz + 1], level[#level + 1] = p[1], p[2], l
			index[key(p[1], p[2])] = #gx
			local last = parts[#parts]
			if last and last.ring == l and last.sector == p[3] then
				last.b = #gx
			else
				table.insert(parts, { ring = l, sector = p[3], a = #gx, b = #gx })
			end
		end
	end
	first[levels + 1] = #gx + 1
	local count = #gx
	local tris: { number } = {}
	local function at(x: number, z: number): number
		return index[key(x, z)]
	end
	local function tri(a: number, b: number, c: number)
		table.insert(tris, a)
		table.insert(tris, b)
		table.insert(tris, c)
	end
	local cells: { { number } } = {} -- per ring: where the triangles of each square begin in the list, row by row
	for l = 1, levels do
		local c = cell * 2 ^ (l - 1)
		local half = n / 2
		cells[l] = {}
		local inner = if l == 1 then -1 else half / 2
		for iz = -half, half - 1 do
			for ix = -half, half - 1 do
				cells[l][(iz + half) * n + ix + half + 1] = #tris + 1
				if not (ix >= -inner and ix < inner and iz >= -inner and iz < inner) then
					local x, z = ix * c, iz * c
					local a, b, d, e = at(x, z), at(x + c, z), at(x + c, z + c), at(x, z + c)
					-- the side that touches the finer ring has a corner more in its middle
					local inX, inZ = ix >= -inner and ix < inner, iz >= -inner and iz < inner
					if inX and iz == inner then
						local m = at(x + c / 2, z)
						tri(a, e, m)
						tri(m, e, d)
						tri(m, d, b)
					elseif inX and iz == -inner - 1 then
						local m = at(x + c / 2, z + c)
						tri(e, m, a)
						tri(m, b, a)
						tri(m, d, b)
					elseif inZ and ix == inner then
						local m = at(x, z + c / 2)
						tri(a, m, b)
						tri(m, d, b)
						tri(m, e, d)
					elseif inZ and ix == -inner - 1 then
						local m = at(x + c, z + c / 2)
						tri(b, a, m)
						tri(m, a, e)
						tri(m, e, d)
					elseif (ix + iz) % 2 == 0 then
						tri(a, e, d)
						tri(a, d, b)
					else
						tri(a, e, b)
						tri(b, e, d)
					end
				end
			end
		end
	end
	-- neighbours for the slope of each corner
	local east, west, south, north = table.create(count, 0), table.create(count, 0), table.create(count, 0), table.create(count, 0)
	for i = 1, count do
		local c = cell * 2 ^ (level[i] - 1)
		local function find(dx: number, dz: number): number
			return index[key(gx[i] + dx * c, gz[i] + dz * c)] or index[key(gx[i] + dx * c * 2, gz[i] + dz * c * 2)] or i
		end
		east[i], west[i], south[i], north[i] = find(1, 0), find(-1, 0), find(0, 1), find(0, -1)
	end
	-- the last stretch lies down to still water, so the flat sea beyond can take over
	local edge = table.create(count, 1)
	local reach = n / 2 * cell * 2 ^ (levels - 1)
	for i = 1, count do
		edge[i] = 1 - smooth((max(math.abs(gx[i]), math.abs(gz[i])) / reach - 0.8) / 0.2)
	end
	local tones, tall = {}, {}
	for i, region in Config.Regions do
		tones[i], tall[i] = palette[region.id] or palette.orchard, 0
		for _, wave in region.waves or {} do
			tall[i] += wave.A
		end
	end
	local function zeros(): { number }
		return table.create(count, 0)
	end
	return setmetatable({
		parts = parts, soon = {} :: { [number]: any }, -- the corners of each ring by direction (0 = -Z, on towards +X); places worked out ahead of the next jump
		n = n, cells = cells, count = count, tris = tris, first = first, levels = levels, level = level, cell = cell,
		reach = n / 2 * cell * 2 ^ (levels - 1), -- half the width of the whole grid
		step = cell * 8, -- the grid jumps this far, so near corners always stand on the same spots of the sea
		cx = 0, cz = 0, gx = gx, gz = gz, east = east, west = west, south = south, north = north,
		ships = nil :: { any }?, -- set by the client: { x, z, yaw, speed, length, beam, slam } per ship near by
		churn = nil :: any, -- set by the client: SeaChurn, the white water that fell back beside the hulls
		raise = nil :: ((number, number) -> number)?, -- set by the client: studs the water stands higher at a rest place, near by only (the wave a bow pushes up)
		ground = nil :: ((number, number) -> number?)?, -- set by the client: height of the true ground at x, z
		places = table.create(count) :: { any }, looks = table.create(count) :: { any }, known = {} :: { [number]: any },
		ids = table.create(count, 0), edge = edge, tones = tones, tall = tall, palette = palette,
		x = zeros(), y = zeros(), z = zeros(), nx = zeros(), ny = table.create(count, 1), nz = zeros(),
		r = zeros(), g = zeros(), b = zeros(), wr = zeros(), wg = zeros(), wb = zeros(), thin = zeros(), -- shown colour, the water's own, how thin the crest is
		alpha = table.create(count, 1), shelf = zeros(), shut = zeros(), window = nil :: number?, under = { 0, 0, 0 }, below = {} :: { any }, night = 0, still = 0, -- how closed the water is, how near its floor, how much a whirlpool closes it, the dark behind it; set by the client: half the width of the clear water, what swims below, the dark hours, the height of still water
		clear = zeros(), low = zeros(), time = 0, -- how much the floor shows, how deep in a trough, the moment worked out
		air = nil :: any, eye = nil :: { number }?, -- set by the client: SeaLight.air() and the camera's place
		dark = 0, left = { 1, 1, 1 }, shine = nil :: ((number, number, number, number, number, number) -> (number, number))?, flare = zeros(), -- set by the client: how black it is here, what that leaves of each colour, the firelight (SeaRender.shine); flare = its strength on the foam
		foam = zeros(), light = zeros(), up = zeros(), -- up: what raise added at each corner
	}, SeaSurface)
end

-- Which triangle of the two finest rings covers a rest place, given from the grid's middle: its corners and the shares of the first two. nil outside them.
function SeaSurface.find(self: any, x: number, z: number): (number?, number, number, number, number)
	local n, tris, gx, gz = self.n, self.tris, self.gx, self.gz
	local half = n / 2
	local far, c = max(math.abs(x), math.abs(z)), self.cell
	local l = if far < half * c then 1 else 2
	c *= l
	if far >= half * c then
		return nil, 0, 0, 0, 0
	end
	local at = (floor(z / c) + half) * n + floor(x / c) + half + 1
	local k = self.cells[l][at]
	for q = k, k + 6, 3 do
		local a, b, d = tris[q], tris[q + 1], tris[q + 2]
		if not d then
			break
		end
		local ax, az, bx, bz, dx, dz = gx[a], gz[a], gx[b], gz[b], gx[d], gz[d]
		local area = (bz - dz) * (ax - dx) + (dx - bx) * (az - dz)
		local wa = ((bz - dz) * (x - dx) + (dx - bx) * (z - dz)) / area
		local wb = ((dz - az) * (x - dx) + (ax - dx) * (z - dz)) / area
		if wa > -1e-6 and wb > -1e-6 and wa + wb < 1 + 1e-6 then
			return a, b, d, wa, wb
		end
	end
	return nil, 0, 0, 0, 0
end

local REEF = Config.Reef
local function spotAt(self: any, px: number, pz: number, level: number): any
	local place = Sea.place(px, pz)
	local look = table.create(15, 0) -- four colours, the full height of the waves here, coral below and which of its two lights
	for r, tone in self.tones do
		local w = place.weights[r]
		if w > 0.004 then
			look[13] += self.tall[r] * w
			for c = 1, 3 do
				look[c] += tone.deep[c] * w
				look[c + 3] += tone.mid[c] * w
				look[c + 6] += tone.shallow[c] * w
				look[c + 9] += tone.glow[c] * w
			end
		end
	end
	-- the reefs show through: pale sandbanks and dark coral in patches
	local reef = place.weights[REEFS]
	if reef > 0.05 then
		local n = math.noise(px / REEF.Bank, pz / REEF.Bank, 3.7) + 0.45 * math.noise(px / 74, pz / 74, 9.1)
		local bank = smooth((n - 0.05) / 0.25) * reef * 0.85
		-- coral heads: round dark spots with a clear edge, in groups, beside the sandbanks rather than on them
		local head = math.noise(px / REEF.Head, pz / REEF.Head, 5.9) + 0.3 * math.noise(px / REEF.Patch, pz / REEF.Patch, 1.3)
		local coral = smooth((head - REEF.HeadFrom) / REEF.HeadSoft) * reef * (0.9 - 0.35 * bank)
		look[14], look[15] = coral, smooth(math.noise(px / REEF.Patch, pz / REEF.Patch, 6.4) * 2.5 + 0.5)
		for c = 1, 3 do
			local pale, dark = look[c + 6], self.palette.coral[c]
			look[c] += (pale - look[c]) * bank + (dark - look[c]) * coral
			look[c + 3] += (pale - look[c + 3]) * bank + (dark - look[c + 3]) * coral
		end
	end
	-- near the camera the true ground (if the caller can read it) decides where the edge of the water lies
	local ground: any = self.ground
	if ground ~= nil and level <= 2 and math.abs(place.shore) < 700 then
		place.bed = ground(px, pz) or place.bed
	end
	return { place, look, level <= 2 }
end

-- The number of the spot at x, z (a corner of the finest grid), as in ids.
function SeaSurface.idAt(self: any, x: number, z: number): number
	return floor(x / self.cell + 1e6 + 0.5) * 4e6 + floor(z / self.cell + 1e6 + 0.5)
end

-- Works out the places the grid will need when it stands over x, z, without moving it. rest may yield.
function SeaSurface.ahead(self: any, x: number, z: number, rest: () -> ())
	local cx, cz = floor(x / self.step + 0.5) * self.step, floor(z / self.step + 0.5) * self.step
	local soon = {}
	self.soon = soon
	for i = 1, self.count do
		local px, pz = cx + self.gx[i], cz + self.gz[i]
		local id = floor(px / self.cell + 1e6 + 0.5) * 4e6 + floor(pz / self.cell + 1e6 + 0.5)
		local spot = self.known[id]
		if not spot or (self.ground and not spot[3] and self.level[i] <= 2) then
			soon[id] = spotAt(self, px, pz, self.level[i])
			rest()
		end
	end
end

-- Moves the grid under the camera. Returns true when it jumped (the caller then moves its parts as well).
-- rest, if given, is called between corners and may yield, so that a long jump can be spread over frames (sea_jump)
function SeaSurface.follow(self: any, x: number, z: number, rest: (() -> ())?): boolean
	local cx, cz = floor(x / self.step + 0.5) * self.step, floor(z / self.step + 0.5) * self.step
	if cx == self.cx and cz == self.cz and self.places[1] then
		return false
	end
	self.cx, self.cz = cx, cz
	local old, kept = self.known, {}
	for i = 1, self.count do
		local px, pz = cx + self.gx[i], cz + self.gz[i]
		local id = floor(px / self.cell + 1e6 + 0.5) * 4e6 + floor(pz / self.cell + 1e6 + 0.5)
		self.ids[i] = id
		local spot = old[id]
		local early = self.soon[id]
		if early and (not spot or early[3]) then
			spot = early
		end
		if not spot or (self.ground and not spot[3] and self.level[i] <= 2) then
			spot = spotAt(self, px, pz, self.level[i])
			if rest then
				rest()
			end
		end
		kept[id] = spot
		self.places[i], self.looks[i] = spot[1], spot[2]
	end
	self.known, self.soon = kept, {}
	-- the dark behind the clear water takes the deep colour at the middle of the grid
	local tone, middle = Config.Clear.Tone, Sea.place(cx, cz)
	local dark = { 0, 0, 0 }
	for r, own in self.tones do
		for c = 1, 3 do
			dark[c] += own.deep[c] * middle.weights[r] * tone
		end
	end
	self.under = dark
	return true
end

-- White water a ship leaves: a collar round the hull and two arms that open behind her. ships = the sailing client's list.
local WAKE = Config.Wake
-- Only the ships whose white water can touch the grid; nil when there are none.
local function wakesNear(ships: { any }?, cx: number, cz: number, half: number): { any }?
	local near = nil
	for _, ship in ships or {} do
		local reach = ship.length + ship.speed * WAKE.Seconds + half * 1.42
		if (ship.x - cx) ^ 2 + (ship.z - cz) ^ 2 < reach * reach then
			near = near or {}
			table.insert(near :: { any }, ship)
		end
	end
	return near
end
local function wakeAt(ships: { any }, x: number, z: number): number
	local foam = 0
	for _, ship in ships do
		local dx, dz = x - ship.x, z - ship.z
		local reach = ship.length + ship.speed * WAKE.Seconds
		if dx * dx + dz * dz < reach * reach then
			local ax, az = -math.sin(ship.yaw), -math.cos(ship.yaw) -- the bow looks along -Z
			local ahead, side = dx * ax + dz * az, math.abs(dx * az - dz * ax)
			local go = min(ship.speed / WAKE.Full, 1)
			local touch = if ship.fore then 1 - smooth((ahead - ship.fore - 2) / 6) else 1 -- no white water ahead of where the hull meets the sea
			local e = sqrt((ahead / (ship.length * 0.54)) ^ 2 + (side / (ship.beam * 0.75)) ^ 2)
			foam = max(foam, touch * (1 - smooth(math.abs(e - 1) / 0.45)) * (0.55 + 0.4 * max(go, ship.slam or 0)))
			local behind = -ahead + ship.length * 0.35
			if behind > 0 then
				local arm = ship.beam * 0.45 + behind * WAKE.Open
				local gone = behind / (ship.speed * WAKE.Seconds + 1)
				local age = 1 - smooth(gone)
				local ridge = 1 - smooth(math.abs(side - arm) / (ship.beam * 0.35 + behind * 0.05))
				local churn = (1 - smooth(side / arm)) * 0.6
				-- it opens in holes, wider with age, so the water shows through; the churned middle goes first
				local whole = smooth(math.noise(x / WAKE.Hole, z / WAKE.Hole, 5.3) * 1.5 + 1.2 - WAKE.Bite * gone)
				foam = max(foam, touch * go * age * whole * max(ridge, churn * (0.4 + 0.6 * age)))
			end
		end
	end
	return min(foam, 0.95)
end

local GREAT = Config.Great.Height
local MIST_HIGH = Config.Light.Mist.High
local PALE, PALE_W = Config.Look.Pale[1], Config.Look.Pale[2] - Config.Look.Pale[1]
local CLEAR, CLEAR_W = Config.Look.Clear[1], Config.Look.Clear[2] - Config.Look.Clear[1]
local STEPS = Config.Light.Steps
local HEIGHT, HEIGHT_FULL, STREAK = Config.Light.Height, Config.Light.HeightFull, Config.Light.Streak
local LAND, CAPS, SUNK = Config.Shore.LandSink, Config.Shore.CapFold, Config.Shore.Sunk
local BEAST = Config.Beasts.Look
local TURNING, WHIRL = Config.Strokes.tone, Config.Whirls.upper
local SUNLESS, KEEPS_OLD = Field.Index.sunless, not Config.SunlessOurs
local SHELF = Config.Light.Shelf
-- The grain of the brush at one spot: the stray border of the three steps, the torn edge, and (when first needed) the lines of old foam.
local function grainOf(place: any, x: number, z: number): { number }
	local grain = { math.noise(x / 40, z / 17, 3.7) + 0.2 * math.noise(x / 15, z / 9, 8.2), 0.72 + 0.6 * math.noise(x / 17, z / 17, 6.6) }
	place.grain = grain
	return grain
end
local function linesOf(grain: { number }, x: number, z: number): number
	local across, along = (x * 0.55 - z * 0.83) / STREAK.Across, x * 0.83 + z * 0.55
	local line = max(math.noise(across, along / STREAK.Along[1], 4.4) - 0.08, math.noise(across * 0.7, along / STREAK.Along[2], 9.4))
	local gap = smooth((math.noise(x / STREAK.Gap, z / STREAK.Gap, 2.2) + 0.22) / 0.3)
	local k = gap * smooth((line - 0.12) / 0.3)
	grain[3] = k
	return k
end
-- Works out the rings from..to (1 = finest) for server time t: positions, slopes, colours and white water.
function SeaSurface.update(self: any, t: number, from: number, to: number)
	self:move(t, self.first[from], self.first[to + 1] - 1)
	self:slope(self.first[from], self.first[to + 1] - 1)
end

-- Corners a..z1 only, so that a caller can spread one ring over several frames.
function SeaSurface.move(self: any, t: number, a: number, z1: number)
	local X, Y, Z = self.x, self.y, self.z
	local cx, cz, gx, gz = self.cx, self.cz, self.gx, self.gz
	local R, G, B, F, M, thin = self.wr, self.wg, self.wb, self.foam, self.light, self.thin
	local clear, low, shelf, shut = self.clear, self.low, self.shelf, self.shut
	self.time = t
	local places, looks = self.places, self.looks
	local foamTone, sandTone, lightTone = self.palette.foam, self.palette.sand, self.palette.light
	local edge, ships, churn, raise = self.edge, wakesNear(self.ships, cx, cz, self.reach), self.churn, self.raise
	for i = a, z1 do
		local place = places[i]
		local x, z = cx + gx[i], cz + gz[i]
		if place.shore < -LAND or (KEEPS_OLD and place.weights[SUNLESS] > 0.5) then
			X[i], Y[i], Z[i], F[i], M[i], thin[i], self.up[i] = x, SUNK, z, 0, 0, 0, 0 -- under the land nobody sees it; the Sunless Sea keeps its own water
		else
			local minL = self.cell * 2 ^ (self.level[i] - 1) * 2.5
			local y, ox, oz, foam, depth, fold, lift, still, oily, hers = Sea.surface(place, x, z, t, minL)
			if ships and self.level[i] <= 3 then
				foam = max(foam, wakeAt(ships, x + ox, z + oz)) -- where the corner is drawn, not where it rests
				if churn then
					foam = max(foam, churn:at(x + ox, z + oz))
				end
			end
			local rim = edge[i]
			if rim < 1 then
				ox *= rim
				oz *= rim
				y = place.bed + still + (y - place.bed - still) * rim
				foam *= rim
			end
			local up = if raise and self.level[i] <= 2 then raise(x, z) * rim else 0
			y += up
			self.up[i] = up
			X[i], Y[i], Z[i] = x + ox, y, z + oz
			local look, grain = looks[i], place.grain or grainOf(place, x, z)
			-- shallow water is pale, the shelf is clear, the deep is dark
			local thick = still + max(lift, 0) * 5 -- a tall wave is dark, however thin the water it stands in
			local s1 = 1 - smooth((thick - PALE) / PALE_W)
			local s2 = 1 - smooth((thick - CLEAR) / CLEAR_W)
			local wet = 1 - smooth(depth / 3.2)
			local gloom = 1 - 0.55 * smooth(lift / (GREAT * 0.55)) -- the great wave comes in dark
			local rise = y - place.bed - still - hers * BEAST.Own - up * 0.6 -- above or below the still water; what a leviathan lifts is her shape and not a crest
			local r, arm = Sea.whirl(x, z, t)
			local turning = 0 -- how much of the whirlpool there is here
			if r then
				turning = 1 - smooth((r - 900) / 1300)
				rise = (rise - Whirl.dish(WHIRL, r)) / (1 + 5 * turning) -- its slope is no wave, and its waves stand far higher than this sea's own
			end
			shut[i] = turning
			local tone = gloom * (1 + SHELF * s2) * (1 + HEIGHT * clamp(rise / HEIGHT_FULL, -1, 1)) * (1 + (Light.cloud(x, z, t) - 1) * rim * (1 - turning))
			tone *= 1 - BEAST.Dark * oily
			if r then
				local road = smooth((arm - 0.4) / 0.2) -- the border between the dark road and the white arm; SeaStrokes tears it
				tone *= (1 + (TURNING[1] + (TURNING[2] - TURNING[1]) * road - 1) * turning) * Whirl.light(WHIRL, r)
				-- a ridge has a dark face and light in its upper edge
				local ridge, face = Whirl.ridge(WHIRL, x, z, t, minL)
				tone *= 1 + (0.55 * smooth((ridge - 0.35) / 0.5) - 0.34 * smooth(0.45 - ridge * 0.6 + 0.4 * face)) * turning * (0.4 + 0.6 * road)
			end
			-- the three steps: which one this corner stands in, its border straying like a brush
			local full = max(look[13], 1)
			local at = rise / full + STEPS.Wander * grain[1]
			local middle, crest = smooth((at - STEPS.Middle) / STEPS.Soft), smooth((at - STEPS.Crest) / STEPS.Soft)
			local near = 1 - smooth((sqrt(gx[i] * gx[i] + gz[i] * gz[i]) - STEPS.InkNear) / (STEPS.InkFar - STEPS.InkNear))
			if near > 0 and full > 15 then
				tone *= 1 - STEPS.Ink * near * max(1 - math.abs(at - STEPS.Crest + 0.02) / 0.09, 0) * (1 - s2)
			end
			-- thin lines of old foam drawn out down the wind, only where the sea runs high
			if self.level[i] <= 3 then
				local high = smooth((math.abs(rise) + 8 * math.abs(fold) - STREAK.From) / (STREAK.Full - STREAK.From))
				high *= 1 - oily
				if high > 0 then
					foam = max(foam, STREAK.Most * high * (grain[3] or linesOf(grain, x, z)))
				end
			end
			-- light shines through the top of a wave
			local glow = min(smooth((fold - 0.12) / 0.6) * 0.55 + smooth((lift - GREAT * 0.7) / (GREAT * 0.35)) * 0.5, 0.6)
			glow = max(glow, crest * STEPS.Glow * clamp(full / 20, 0.4, 1) * (1 - smooth(lift / (GREAT * 0.3))))
			-- white water where the swell folds over, and a lace along the very edge
			foam = max(foam, smooth((fold - CAPS) / 0.3) * 0.9)
			if depth < 3 and depth > -1.5 then
				-- the edge itself, torn into tongues, and behind it the thinner line the last wave left
				local torn = grain[2]
				foam = max(foam, 0.95 * torn * (1 - math.abs(depth - 0.6) / 2.4))
			elseif depth >= 3 and depth < 11 and self.level[i] <= 3 then -- farther out the grid is too coarse for it: it would lie there as white specks
				local rest = math.noise(x / 26, z / 26, t / 9)
				foam = max(foam, 0.42 * smooth((rest - 0.05) / 0.3) * (1 - math.abs(depth - 6.5) / 4.5))
			end
			-- by night the white road behind a wave is only a few long lines along the coast, seen from afar
			if r then
				foam *= smooth((r / WHIRL.brim - 0.6) / 0.5) -- swallowed: nothing is white in the throat
			end
			if self.night > 0 and foam > 0 then
				local far = self.night * smooth((sqrt(gx[i] * gx[i] + gz[i] * gz[i]) - 110) / 130)
				local line = smooth((math.noise(place.shore / 85, (x * place.outZ - z * place.outX) / 900, t / 60) - 0.16) / 0.16)
				foam *= 1 - far * (1 - 0.6 * line)
			end
			-- her mercy: where the sea lays itself down, a pale light runs along its edge
			local mercy = Sea.mercy(place, x, z, t) * (1 - smooth(math.abs(depth - 0.8) / 2.6))
			for c = 1, 3 do
				local v = look[c] + (look[c + 3] - look[c]) * max(s2, middle * gloom * 0.8)
				v = (v + (look[c + 6] - v) * s1) * tone
				v += (sandTone[c] - v) * wet * 0.75
				v += (foamTone[c] - v) * foam * 0.18
				v += (lightTone[c] - v) * mercy * 0.9
				if c == 1 then R[i] = v elseif c == 2 then G[i] = v else B[i] = v end
			end
			F[i], M[i], thin[i] = min(max(foam, mercy * 0.8), 1), mercy, glow
			shelf[i] = s2
			clear[i], low[i] = max(s2, place.weights[REEFS], turning * 0.7), clamp(0.5 - rise / MIST_HIGH, 0, 1) * (1 - turning)
		end
	end
end

function SeaSurface.slope(self: any, a: number, z1: number)
	local X, Y, Z = self.x, self.y, self.z
	local NX, NY, NZ, east, west, south, north = self.nx, self.ny, self.nz, self.east, self.west, self.south, self.north
	for i = a, z1 do
		local e, w, s, n = east[i], west[i], south[i], north[i]
		local ax, ay, az = X[e] - X[w], Y[e] - Y[w], Z[e] - Z[w]
		local bx, by, bz = X[s] - X[n], Y[s] - Y[n], Z[s] - Z[n]
		local ux, uy, uz = by * az - bz * ay, bz * ax - bx * az, bx * ay - by * ax
		local m = sqrt(ux * ux + uy * uy + uz * uz)
		if m > 1e-6 then
			NX[i], NY[i], NZ[i] = ux / m, uy / m, uz / m
		end
	end
	self:shade(a, z1)
end

local CLEARING, FIRE = Config.Clear, Config.Fire

-- Beside a hull the water is closed: 1 at her planks, 0 where it is as clear as anywhere.
local function besideHull(ships: { any }, x: number, z: number): number
	local from, to = CLEARING.Hull[1], CLEARING.Hull[2]
	local most = 0
	for _, ship in ships do
		local dx, dz = x - ship.x, z - ship.z
		local reach = (ship.length + ship.beam) * 0.5 + to
		if dx * dx + dz * dz < reach * reach then
			local ax, az = -math.sin(ship.yaw), -math.cos(ship.yaw) -- the bow looks along -Z
			local ahead = max(math.abs(dx * ax + dz * az) - ship.length * 0.5, 0)
			local side = max(math.abs(dx * az - dz * ax) - ship.beam * 0.5, 0)
			most = max(most, 1 - smooth((sqrt(ahead * ahead + side * side) - from) / (to - from)))
		end
	end
	return most
end

-- Bright water has to stay closed enough to be that bright over the dark behind it.
local function closedFor(r: number, g: number, b: number, under: { number }): number
	return max((r - under[1]) / (1 - under[1]), (g - under[2]) / (1 - under[2]), (b - under[3]) / (1 - under[3]))
end

-- What swims below, made ready for the corners.
local function spotsFor(below: { any }, level: number): { any }
	local out = {}
	for i = 1, min(#below, CLEARING.Spots) do
		local s = below[i]
		local deep = max(level - s.y, 0)
		local to = s.to
		-- a long body: a line from here to there, its radius running from the one to the other
		local dx, dz = if to then to.x - s.x else 0, if to then to.z - s.z else 0
		local r1 = if to then to.radius else s.radius
		local soft = if s.light then 0 else CLEARING.Feather[1] + CLEARING.Feather[2] * deep
		out[i] = {
			x = s.x, y = s.y, z = s.z, dx = dx, dz = dz, long = max(dx * dx + dz * dz, 1e-6), r = s.radius, dr = r1 - s.radius, soft = soft,
			bend = deep * CLEARING.Bend, mx = s.x + dx / 2, mz = s.z + dz / 2, reach = (sqrt(dx * dx + dz * dz) / 2 + max(s.radius, r1) + soft) ^ 2,
			colour = s.colour, strength = s.strength, light = s.light,
		}
	end
	return out
end

-- The light of this hour on corners a..z1, as the eye sees it. Without air and eye the water keeps its own colour.
function SeaSurface.shade(self: any, a: number, z1: number)
	local X, Y, Z, NX, NY, NZ = self.x, self.y, self.z, self.nx, self.ny, self.nz
	local R, G, B, WR, WG, WB, thin, F, M = self.r, self.g, self.b, self.wr, self.wg, self.wb, self.thin, self.foam, self.light
	local air, eye, looks = self.air, self.eye, self.looks
	if not air or not eye then
		table.move(WR, a, z1, a, R)
		table.move(WG, a, z1, a, G)
		table.move(WB, a, z1, a, B)
		return
	end
	local ex, ey, ez = eye[1], eye[2], eye[3]
	local clear, low, level, cell, t = self.clear, self.low, self.level, self.cell, self.time
	local alpha, shelf, shut, window, under, night = self.alpha, self.shelf, self.shut, self.window, self.under, self.night
	local gx, gz, living = self.gx, self.gz, self.palette.living
	local spots = spotsFor(self.below, self.still)
	local ships, shine, flare = self.ships, self.shine, self.flare
	local kr, kg, kb = self.left[1], self.left[2], self.left[3]
	for i = a, z1 do
		if Y[i] == SUNK then
			continue
		end
		local vx, vy, vz = ex - X[i], ey - Y[i], ez - Z[i]
		local m = sqrt(vx * vx + vy * vy + vz * vz) + 1e-6
		local look = looks[i]
		if vy < 0 and NX[i] * vx + NY[i] * vy + NZ[i] * vz < 0 then
			-- seen from below: day falls through, and nothing is mirrored
			local k = 0.35 + 0.4 * thin[i]
			alpha[i] = if window and max(math.abs(gx[i]), math.abs(gz[i])) < window * 0.95 then CLEARING.FromBelow else 1
			R[i], G[i], B[i] = (WR[i] + (look[10] - WR[i]) * k) * kr, (WG[i] + (look[11] - WG[i]) * k) * kg, (WB[i] + (look[12] - WB[i]) * k) * kb
			flare[i] = 0
			continue
		end
		vx, vy, vz = vx / m, vy / m, vz / m
		local path = Light.path(air, vx, vy, vz, m, X[i], Z[i], t, cell * 2 ^ (level[i] - 1))
		local r, g, b = Light.shade(air, vx, vy, vz, NX[i], NY[i], NZ[i], thin[i], look[10], look[11], look[12], WR[i], WG[i], WB[i], max(F[i], M[i]), m, clear[i], low[i], path)
		-- by day a near floor throws light back into the water; by night none comes back, and what shines there needs the dark
		if night > 0 and shelf[i] > 0 then
			local left = 1 - CLEARING.Unlit * night * shelf[i] * (1 - F[i])
			r, g, b = r * left, g * left, b * left
		end
		-- nor may the pale seas shine: their own colour goes down into the same dark blue
		if night > 0 then
			local k = night * smooth((WR[i] - 0.2) / 0.3) * (1 - F[i])
			r, g, b = r * (1 - 0.74 * k), g * (1 - 0.5 * k), b * (1 - 0.38 * k)
		end
		-- the reefs glow by themselves in the dark, in slow breaths
		if look[14] > 0.02 and night > 0 then
			local BREATH = CLEARING.Breath
			local group = CLEARING.Cluster
			local shining = group[2] + (1 - group[2]) * smooth(math.noise(X[i] / group[1], Z[i] / group[1], 8.3) * 2.4)
			local k = look[14] * shining * night * CLEARING.Glow * (0.75 + math.noise(X[i] / BREATH[1], Z[i] / BREATH[1], t / BREATH[2]) * 0.5) * (1 - F[i])
			local one, two, hue = living[1], living[2], look[15] * CLEARING.Violet
			r += (one[1] + (two[1] - one[1]) * hue - r) * k
			g += (one[2] + (two[2] - one[2]) * hue - g) * k
			b += (one[3] + (two[3] - one[3]) * hue - b) * k
		end
		local a, by = 1, 0 -- how closed the water is here, how near a hull
		local out = max(math.abs(gx[i]), math.abs(gz[i]))
		if window and out < window then
			local D = CLEARING.Drift
			local patch = D[3] + (1 - D[3]) * smooth(math.noise(X[i] / D[1], (Z[i] + t * D[2]) / D[1], t / 14) * 1.6 + 0.55)
			a = Clear.opacity(NX[i] * vx + NY[i] * vy + NZ[i] * vz, out / window, max(F[i], M[i]), air.grey, 1 - clear[i])
			a = 1 - (1 - a) * patch
			if ships then
				by = besideHull(ships, X[i], Z[i])
				a += (1 - a) * by
			end
			a = max(a, closedFor(r, g, b, under))
		end
		-- bodies and lights below, painted where the eye cannot look in; their shine spreads in the clear water too, most at night, because their own bodies are lost there soon
		local closed = max(smooth((a - 0.6) / 0.4), CLEARING.Halo * (0.5 + 0.5 * night)) * (1 - F[i])
		local dark, body = 0, nil -- the bodies form one shape: where two meet it gets no darker
		local lr, lg, lb = 0, 0, 0 -- the lights come after them, or a creature's own shadow would swallow its lamps
		for _, s in spots do
			-- where the line of sight through this corner reaches the depth of the body; the slope of the wave bends it a little, so the shape lies under the water and not on it
			local on = clamp((Y[i] - s.y) / max(ey - Y[i], 1), 0, CLEARING.Slide)
			local x, z = X[i] + (X[i] - ex) * on - NX[i] * s.bend, Z[i] + (Z[i] - ez) * on - NZ[i] * s.bend
			local mx, mz = x - s.mx, z - s.mz
			if mx * mx + mz * mz < s.reach then
				local px, pz = x - s.x, z - s.z
				local u = clamp((px * s.dx + pz * s.dz) / s.long, 0, 1)
				local ax, az = px - s.dx * u, pz - s.dz * u
				local away, wide = sqrt(ax * ax + az * az), s.r + s.dr * u
				if s.light then
					local k = s.strength * closed * (1 - smooth(away / wide))
					lr, lg, lb = lr + s.colour[1] * k * (1 - lr), lg + s.colour[2] * k * (1 - lg), lb + s.colour[3] * k * (1 - lb)
				else
					local k = s.strength * (1 - smooth((away - wide + s.soft) / (2 * s.soft)))
					if k > dark then
						dark, body = k, s.colour
					end
				end
			end
		end
		if body then
			-- a dark body also darkens the clear water above it, before it can be seen itself
			local k = dark * max(closed, CLEARING.Gloom * (1 - F[i]))
			-- it keeps the bright haze out of the water above it, so there the eye looks deeper and finds the creature itself
			if a < 1 then
				a = min(a, a + (CLEARING.Through - a) * smooth(dark * 2.5) * (1 - F[i]) * (1 - by))
			end
			-- never black: the light of the waves keeps running over it
			local own, tint = CLEARING.Veil[1] - 1, CLEARING.Veil[2]
			r, g, b = r + (r * own + body[1] * tint) * k, g + (g * own + body[2] * tint) * k, b + (b * own + body[3] * tint) * k
		end
		r, g, b = r + lr * (1 - r), g + lg * (1 - g), b + lb * (1 - b)
		-- mixed so that clear water over the empty deep looks just as it was painted; over a near floor the floor itself is the colour
		if a < 1 then
			a = max(a, min(closedFor(r, g, b, under), CLEARING.Shine)) -- a shine is a soft patch without edges: it hides what it comes from
			local left, own = (1 - a) * (1 - shelf[i]), (1 - a) * shelf[i]
			r, g, b = max(r * (1 - own) - left * under[1], 0) / a, max(g * (1 - own) - left * under[2], 0) / a, max(b * (1 - own) - left * under[3], 0) / a
			local top = max(r, g, b, 1) -- too bright: all three give way together, or the hue would turn
			r, g, b = r / top, g / top, b / top
		end
		r, g, b = r * kr, g * kg, b * kb
		if shine then
			-- firelight falls on the water's own colour, washed out: red on blue would stay black. What it adds closes the clear water just enough to carry it
			local water, lace = shine(X[i], Y[i], Z[i], NX[i], NY[i], NZ[i])
			flare[i] = lace
			if water > 0 then
				local grey = (WR[i] + WG[i] + WB[i]) / 3
				local L, own = FIRE.Light, 1 - FIRE.Pale
				local fr = L[1] * water * ((grey + (WR[i] - grey) * own) * FIRE.Gain + FIRE.Sheen)
				local fg = L[2] * water * ((grey + (WG[i] - grey) * own) * FIRE.Gain + FIRE.Sheen)
				local fb = L[3] * water * ((grey + (WB[i] - grey) * own) * FIRE.Gain + FIRE.Sheen)
				local shown = max(a, min(max(fr, fg, fb), 1))
				r, g, b, a = min((r * a + fr) / shown, 1), min((g * a + fg) / shown, 1), min((b * a + fb) / shown, 1), shown
			end
		end
		alpha[i], R[i], G[i], B[i] = a, r, g, b
	end
end

return SeaSurface
]=] },
{ place = "ServerScriptService", name = "SeaService", class = "ModuleScript", old = 955068851, source = [=[
--!strict
-- Purpose: the server's hand on the sea: tide turns, dry reef, and everything that disturbs the water.
-- Dependencies: Sea, SeaClock, SeaConfig.
-- Public: start(), disturb(record) -> id?, calm(id), beast(id, record?) -> boolean, isDry(position), DryChanged(state, secondsLeft), Turning(secondsLeft).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = ReplicatedStorage :: any
local Config = require(folder:WaitForChild("SeaConfig"))
local Sea = require(folder:WaitForChild("Sea"))
local SeaClock = require(folder:WaitForChild("SeaClock"))

local SeaService = {}

local dryChanged, turning = Instance.new("BindableEvent"), Instance.new("BindableEvent")
SeaService.DryChanged = dryChanged.Event -- "high" | "ebb" | "low" | "flood", seconds until the next
SeaService.Turning = turning.Event -- the water comes back in this many seconds

---------------------------------------------------------------- disturbances
local list: { any } = {}
local nextId = 0
local KINDS = { swell = true, ring = true, hollow = true, hush = true, rogue = true }
local NUMBERS = { "x", "z", "t0", "t1", "radius", "height", "dirX", "dirZ", "speed", "span", "spin", "strength" }

local function publish()
	ReplicatedStorage:SetAttribute(SeaClock.Attribute, if #list == 0 then "" else HttpService:JSONEncode(list))
end

function SeaService.calm(id: number)
	for i, d in list do
		if d.id == id then
			table.remove(list, i)
			publish()
			return
		end
	end
end

-- Server code only (leviathans, storms, skills). Returns nil when the record is bad or the sea already carries its fill.
function SeaService.disturb(record: any): number?
	if type(record) ~= "table" or not KINDS[record.kind] then
		return nil
	end
	local clean: any = { kind = record.kind }
	for _, key in NUMBERS do
		local v = record[key]
		if v ~= nil then
			if type(v) ~= "number" or v ~= v or math.abs(v) == math.huge then
				return nil
			end
			clean[key] = math.round(v * 100) / 100
		end
	end
	if not (clean.x and clean.z and clean.t0 and clean.t1 and clean.radius) or clean.radius <= 0 or clean.t1 <= clean.t0 then
		return nil
	end
	local now = SeaClock.now()
	if clean.t1 <= now or #list >= Config.MaxDisturbances then
		return nil
	end
	nextId += 1
	clean.id = nextId
	table.insert(list, clean)
	publish()
	local id = nextId
	task.delay(clean.t1 - now, SeaService.calm, id)
	return id
end

---------------------------------------------------------------- leviathans
local beasts: { [string]: any } = {}
local BEASTS = Config.Beasts

local function sendBeasts()
	local out = {}
	for _, record in beasts do
		table.insert(out, record)
	end
	ReplicatedStorage:SetAttribute(SeaClock.Beasts, if #out == 0 then "" else HttpService:JSONEncode(out))
end

-- Rows of plain numbers, rounded; nil when one of them isn't.
local function rows(list: any, most: number, least: number, wide: number): { { number } }?
	if type(list) ~= "table" or #list > most then
		return nil
	end
	local out = {}
	for i, row in list do
		if type(row) ~= "table" or #row < least then
			return nil
		end
		out[i] = {}
		for k = 1, math.min(#row, wide) do
			local v = row[k]
			if type(v) ~= "number" or v ~= v or math.abs(v) == math.huge then
				return nil
			end
			out[i][k] = math.round(v * 100) / 100
		end
	end
	return out
end

-- Server code only: a leviathan's way through the water, `id` = her own name for it. record = { who, path = { { t, x, z, y, open? }, ... }, feet? } (SeaBeast).
-- Send it again when places are added; a place once sent must stay, and the newest should lie a second or more ahead, or the water jumps. No record = she is gone.
-- False when the record is bad or the sea already carries as many as it can.
function SeaService.beast(id: string, record: any?): boolean
	if record == nil then
		if beasts[id] then
			beasts[id] = nil
			sendBeasts()
		end
		return true
	end
	local path, feet = rows(record.path, BEASTS.Keys, 4, 5), rows(record.feet or {}, BEASTS.Feet, 4, 4)
	if not path or not feet or #path < 2 or not BEASTS.Kinds[record.who] then
		return false
	end
	for i = 2, #path do
		if path[i][1] <= path[i - 1][1] then
			return false
		end
	end
	if not beasts[id] then
		local count = 0
		for _ in beasts do
			count += 1
		end
		if count >= BEASTS.Most then
			return false
		end
	end
	beasts[id] = { who = record.who, path = path, feet = if #feet > 0 then feet else nil }
	sendBeasts()
	return true
end

---------------------------------------------------------------- tide
local token = 0

local function follow()
	token += 1
	local mine = token
	local _, _, state, left = SeaClock.tide()
	ReplicatedStorage:SetAttribute("SeaTide", state)
	ReplicatedStorage:SetAttribute("SeaTideEnds", SeaClock.now() + left)
	dryChanged:Fire(state, left)
	if state == "low" then
		task.delay(math.max(0, left - Config.Tide.WarnSeconds), function()
			if mine == token then
				ReplicatedStorage:SetAttribute("SeaTurns", SeaClock.now() + math.min(left, Config.Tide.WarnSeconds))
				turning:Fire(math.min(left, Config.Tide.WarnSeconds))
			end
		end)
	end
	-- a breath past the edge, so the next look lands in the next state
	task.delay(left + 0.25, function()
		if mine == token then
			follow()
		end
	end)
end

-- True where the sea has drawn away and left its bed bare: below today's shoreline, above the still water.
function SeaService.isDry(position: Vector3): boolean
	if Sea.shore(position.X, position.Z) < Config.Bared.From then
		return false
	end
	return position.Y > Sea.level(position.X, position.Z, SeaClock.now()) + 0.5 and position.Y < Config.Bared.Below
end

function SeaService.start()
	SeaClock.start()
	SeaClock.Changed:Connect(follow) -- the clock was set by hand
	follow()
end

return SeaService
]=] },
{ place = "ServerScriptService", name = "SeaFinds", class = "ModuleScript", old = 331242866, source = [=[
--!strict
-- Purpose: what the sea leaves on the bared reef at low water: chests, coins, coral, clams. First hand takes it.
-- Dependencies: SeaService, Sea, SeaConfig, ElysiumTheme, ServerStorage.GiveItem (GameServer).
-- Public: start(), spawnAt(position, kindId?) -> boolean (F2 menu), wash(x, z) (a ship lost there: wreckage at the next low water), clear(), count().

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Sea = require(shared:WaitForChild("Sea"))
local SeaClock = require(shared:WaitForChild("SeaClock"))
local Theme = require(shared:WaitForChild("ElysiumTheme")) :: any
local SeaService = require((script.Parent :: any):WaitForChild("SeaService"))

local SeaFinds = {}

type Kind = { id: string, name: string, w: number, items: { any } }
local FINDS = Config.Finds
local rng = Random.new()
local folder: Folder
local alive: { [Model]: boolean } = {}
local lost: { { x: number, z: number } } = {} -- ships taken since the last low water

local function pickKind(id: string?): Kind
	local total = 0
	for _, kind in FINDS.Kinds do
		if kind.id == id then
			return kind :: any
		end
		total += kind.w
	end
	local at = rng:NextNumber(0, total)
	for _, kind in FINDS.Kinds do
		at -= kind.w
		if at <= 0 then
			return kind :: any
		end
	end
	return FINDS.Kinds[1] :: any
end

local function part(model: Model, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, offset, color, material
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- Half sunk in the sand and leaning, as the sea laid them down. The first part carries the prompt.
local LOOKS: { [string]: (Model, CFrame) -> () } = {
	sea_chest = function(model, at)
		local tone = Theme.Sea.Finds
		local lean = at * CFrame.Angles(0.18, 0, -0.22)
		part(model, Vector3.new(3.4, 1.8, 2.1), lean * CFrame.new(0, 0.35, 0), tone.Wood, Enum.Material.WoodPlanks)
		part(model, Vector3.new(3.5, 0.7, 2.2), lean * CFrame.new(0, 1.5, -0.25) * CFrame.Angles(-0.35, 0, 0), tone.Wood, Enum.Material.WoodPlanks)
		part(model, Vector3.new(0.35, 1.9, 2.25), lean * CFrame.new(0.9, 0.35, 0), tone.Metal, Enum.Material.Metal)
	end,
	barrel = function(model, at)
		local tone = Theme.Sea.Finds
		local lean = at * CFrame.Angles(0, 0, 0.35)
		part(model, Vector3.new(3, 2.2, 2.2), lean * CFrame.new(0, 0.5, 0), tone.Wood, Enum.Material.WoodPlanks, Enum.PartType.Cylinder)
		part(model, Vector3.new(0.3, 2.34, 2.34), lean * CFrame.new(0.9, 0.5, 0), tone.Metal, Enum.Material.Metal, Enum.PartType.Cylinder)
	end,
	coins = function(model, at)
		local tone = Theme.Sea.Finds
		for i = 1, 5 do
			local a = i * 2.4
			part(model, Vector3.new(0.12, 0.55, 0.55), at * CFrame.new(math.cos(a) * 0.28 * i, 0.12, math.sin(a) * 0.28 * i) * CFrame.Angles(0, a, 1.35), tone.Gold, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end,
	coral = function(model, at)
		local tone = Theme.Sea.Finds
		for i = 1, 5 do
			local a = i * 1.26
			local tall = 1.2 + (i % 3) * 0.6
			part(model, Vector3.new(0.35, tall, 0.35), at * CFrame.Angles(math.cos(a) * 0.45, 0, math.sin(a) * 0.45) * CFrame.new(0, tall / 2, 0), tone.Coral, Enum.Material.Slate)
		end
	end,
	pearl = function(model, at)
		local tone = Theme.Sea.Finds
		part(model, Vector3.new(2.6, 0.7, 2), at * CFrame.new(0, 0.25, 0), tone.Shell, Enum.Material.Slate)
		part(model, Vector3.new(2.6, 0.6, 2), at * CFrame.new(0, 1.05, -0.7) * CFrame.Angles(-0.7, 0, 0), tone.Shell, Enum.Material.Slate)
		part(model, Vector3.new(0.8, 0.8, 0.8), at * CFrame.new(0, 0.85, 0.15), tone.Pearl, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end,
}

local function take(model: Model)
	alive[model] = nil
	model:Destroy()
end

local function give(player: Player, model: Model, kind: Kind)
	if not alive[model] then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not human or human.Health <= 0 then
		return
	end
	if (root.Position - model:GetPivot().Position).Magnitude > FINDS.Reach + 5 then
		return
	end
	local hook = ServerStorage:FindFirstChild("GiveItem")
	if not hook or not hook:IsA("BindableFunction") then
		return
	end
	alive[model] = nil -- claimed before anything can yield: nobody gets it twice
	local took = false
	for _, item in kind.items do
		local count = rng:NextInteger(item[2], item[3])
		local ok, left = pcall(hook.Invoke, hook, player, item[1], count)
		took = took or (ok and (tonumber(left) or 0) < count)
	end
	if took then
		model:Destroy()
	else
		alive[model] = true -- a full pack: it stays where it is
	end
end

local function place(kind: Kind, position: Vector3)
	local model = Instance.new("Model")
	model.Name = kind.name
	model:SetAttribute("SeaFind", kind.id)
	LOOKS[kind.id](model, CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	local first = model:FindFirstChildWhichIsA("BasePart") :: BasePart
	model.PrimaryPart = first
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Take", kind.name
	prompt.HoldDuration, prompt.MaxActivationDistance = FINDS.Hold, FINDS.Reach
	prompt.RequiresLineOfSight = false
	prompt.Parent = first
	prompt.Triggered:Connect(function(player) -- goes with the model
		give(player, model, kind)
	end)
	alive[model] = true
	model.Parent = folder
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function ground(x: number, z: number): Vector3?
	local hit = workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -160, 0), params)
	return hit and hit.Position
end

-- Lays up to `left` finds on dry sand along a beach; side = where along the coast, -1..1, or nil for anywhere.
local function scatter(beach: any, left: number, side: number?, kindId: string?)
	local _, outX, outZ = Sea.shore(beach.x, beach.z)
	for _ = 1, FINDS.Search do
		local along = (if side then math.clamp(side + rng:NextNumber(-0.08, 0.08), -0.75, 0.75) else rng:NextNumber(-0.75, 0.75)) * beach.r
		local x, z = beach.x - outZ * along, beach.z + outX * along
		local toShore, ox, oz = Sea.shore(x, z)
		local out = rng:NextNumber(FINDS.Nearest, FINDS.Farthest) * beach.w - toShore
		local spot = ground(x + ox * out, z + oz * out)
		if spot and SeaService.isDry(spot + Vector3.new(0, 0.6, 0)) then
			place(pickKind(kindId), spot)
			left -= 1
			if left == 0 then
				return
			end
		end
	end
end

-- The sea brings a lost ship's goods to the tidal beach nearest to where she went down.
local function washUp()
	for _, wreck in lost do
		local best, least = Config.Beaches[1], math.huge
		for _, beach in Config.Beaches do
			local d = (beach.x - wreck.x) ^ 2 + (beach.z - wreck.z) ^ 2
			if d < least then
				best, least = beach, d
			end
		end
		local _, outX, outZ = Sea.shore(best.x, best.z)
		local side = ((wreck.z - best.z) * outX - (wreck.x - best.x) * outZ) / best.r
		scatter(best, FINDS.Wash.Chests, side, "sea_chest")
		scatter(best, FINDS.Wash.Barrels, side, "barrel")
		task.wait()
	end
	table.clear(lost)
end

local function spread()
	SeaFinds.clear()
	params.FilterDescendantsInstances = { folder }
	for _, beach in Config.Beaches do
		scatter(beach, FINDS.PerBeach)
		task.wait() -- one beach a frame
	end
	washUp()
end

function SeaFinds.wash(x: number, z: number)
	if #lost < FINDS.Wash.Ships then
		table.insert(lost, { x = x, z = z })
	end
end

function SeaFinds.clear()
	for model in alive do
		take(model)
	end
end

function SeaFinds.count(): number
	local n = 0
	for _ in alive do
		n += 1
	end
	return n
end

function SeaFinds.spawnAt(position: Vector3, kindId: string?): boolean
	params.FilterDescendantsInstances = { folder }
	local spot = ground(position.X, position.Z) or position
	place(pickKind(kindId), spot)
	return true
end

function SeaFinds.start()
	folder = Instance.new("Folder")
	folder.Name = "SeaFinds"
	folder.Parent = workspace
	SeaService.DryChanged:Connect(function(state: string, left: number)
		if state == "low" then
			spread()
		elseif state == "flood" then
			task.delay(left * 0.5, function() -- the water is over them by now
				local _, _, now = SeaClock.tide()
				if now ~= "low" then
					SeaFinds.clear()
				end
			end)
		end
	end)
end

return SeaFinds
]=] },
{ place = "ServerScriptService", name = "SeaFocus", class = "ModuleScript", old = nil, source = [=[
--!strict
-- Purpose: lets the shore astern of a sailing ship go and brings in the one ahead: the middle of what each player aboard has loaded runs ahead of her.
-- Dependencies: SeaConfig.Coast, ShipService (riderAt, get), tag LeviathanZone. Server only. The client's SeaCoast draws the land's rough shape where the real one is gone.
-- Public: lead(dx, dz, speed, kept) -> studs, start(). Each focus is a part workspace.SeaFocus_<UserId>.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require((ReplicatedStorage :: any):WaitForChild("SeaConfig"))
local COAST = Config.Coast

type Ship = { x: number, z: number, dx: number, dz: number, speed: number }
type Focus = { part: Part, x: number, z: number, most: number }

local SeaFocus = {}

-- How far ahead the focus may run on the course dx, dz at this speed. `kept` lists what must stay loaded (other players, a leviathan), seen from the ship.
function SeaFocus.lead(dx: number, dz: number, speed: number, kept: { Vector3 }): number
	local most = math.clamp((speed - COAST.Slow) * COAST.Seconds, 0, COAST.Lead)
	local reach = COAST.Loaded - COAST.Spare
	for _, r in kept do
		local away = r.X * r.X + r.Z * r.Z
		if away < reach * reach then
			local along = r.X * dx + r.Z * dz
			most = math.min(most, along + math.sqrt(along * along + reach * reach - away))
		end
	end
	return most
end

local focuses: { [Player]: Focus } = {}
local ships: { [number]: Ship } = {}

local function drop(player: Player)
	local focus = focuses[player]
	if not focus then
		return
	end
	focuses[player] = nil
	if player.ReplicationFocus == focus.part then
		player.ReplicationFocus = nil
	end
	focus.part:Destroy()
end

local function make(player: Player, at: Vector3): Focus
	local part = Instance.new("Part")
	part.Name = "SeaFocus_" .. player.UserId
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Transparency, part.Size, part.Position = 1, Vector3.one, at
	part.Parent = workspace
	local focus = { part = part, x = 0, z = 0, most = COAST.Lead }
	focuses[player] = focus
	return focus
end

-- Course and speed of every ship with somebody aboard, from where she was last time.
local function sail(service: any, id: number, dt: number, seen: { [number]: Ship }): Ship?
	if seen[id] then
		return seen[id]
	end
	local ship = service.get(id)
	if not ship then
		return nil
	end
	local x, z, old = ship.state.x, ship.state.z, ships[id]
	local now: Ship = { x = x, z = z, dx = 0, dz = 0, speed = 0 }
	if old then
		local mx, mz = x - old.x, z - old.z
		local way = math.sqrt(mx * mx + mz * mz)
		if way > 0.1 and way < COAST.Leap then
			now.dx, now.dz, now.speed = mx / way, mz / way, way / dt
		end
	end
	seen[id] = now
	return now
end

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function keptBy(player: Player, id: number, ship: Ship, service: any): { Vector3 }
	local kept = {}
	for _, other in Players:GetPlayers() do
		local root = other ~= player and service.riderAt(other) ~= id and rootOf(other)
		if root then
			table.insert(kept, root.Position - Vector3.new(ship.x, 0, ship.z))
		end
	end
	for _, zone in CollectionService:GetTagged("LeviathanZone") do
		if zone:IsA("BasePart") and zone:IsDescendantOf(workspace) then
			table.insert(kept, zone.Position - Vector3.new(ship.x, 0, ship.z))
		end
	end
	return kept
end

local function follow(player: Player, service: any, dt: number, seen: { [number]: Ship })
	local id = service.riderAt(player)
	local root = rootOf(player)
	local ship = id and root and sail(service, id, dt, seen)
	local focus = focuses[player]
	if not ship or (player.ReplicationFocus and not (focus and player.ReplicationFocus == focus.part)) then
		drop(player) -- ashore, or somebody else (the title menu) looks elsewhere
		return
	end
	if focus and player.GameplayPaused then
		focus.most = COAST.LeadWeak -- a machine with little memory: what is under the player must stay in
	end
	local lead = math.min(SeaFocus.lead(ship.dx, ship.dz, ship.speed, keptBy(player, id, ship, service)), if focus then focus.most else COAST.Lead)
	if not focus then
		if lead < COAST.Least then
			return
		end
		focus = make(player, Vector3.new(ship.x, 0, ship.z))
		player.ReplicationFocus = focus.part
	end
	-- it swings round with the ship instead of jumping, so a tight turn does not fetch the harbour back
	local mx, mz = ship.dx * lead - focus.x, ship.dz * lead - focus.z
	local way = math.sqrt(mx * mx + mz * mz)
	local share = if way > 0 then math.min(1, COAST.Swing * dt / way) else 0
	focus.x += mx * share
	focus.z += mz * share
	if lead < COAST.Least and focus.x * focus.x + focus.z * focus.z < COAST.Least * COAST.Least then
		drop(player)
		return
	end
	focus.part.Position = Vector3.new(ship.x + focus.x, 0, ship.z + focus.z)
end

function SeaFocus.start()
	local module = ServerScriptService:FindFirstChild("ShipService")
	if not module then
		return
	end
	local service = (require :: any)(module)
	Players.PlayerRemoving:Connect(drop)
	task.spawn(function()
		while true do
			local dt = task.wait(COAST.Beat)
			local seen: { [number]: Ship } = {}
			for _, player in Players:GetPlayers() do
				follow(player, service, dt, seen)
			end
			ships = seen
		end
	end)
end

return SeaFocus
]=] },
{ place = "ServerScriptService", name = "SeaServer", class = "Script", old = 173323456, source = [=[
--!strict
-- Purpose: starts the sea on the server and answers the F2 menu.
-- Dependencies: SeaService, SeaFinds, SeaFocus. Installed as ServerScriptService.SeaServer.
-- Public: ServerStorage.SeaAdmin (BindableFunction): op, player, argument -> ok, message.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local SeaService = require(here:WaitForChild("SeaService"))
local SeaFinds = require(here:WaitForChild("SeaFinds"))
local SeaFocus = require(here:WaitForChild("SeaFocus"))
local SeaClock = require((ReplicatedStorage :: any):WaitForChild("SeaClock"))
local Config = require((ReplicatedStorage :: any):WaitForChild("SeaConfig"))

SeaFinds.start()
SeaService.start()
SeaFocus.start()

-- ships a leviathan takes come ashore in pieces, once that system is in the place
local leviathans = game:GetService("ServerScriptService"):FindFirstChild("LeviathanService")
if leviathans then
	task.spawn(function()
		(require :: any)(leviathans).Ended:Connect(function(_, how, _, x, z)
			if how == "taken" and type(x) == "number" and type(z) == "number" then
				SeaFinds.wash(x, z)
			end
		end)
	end)
end

local HOURS = { low = 17, high = 12, ebb = 14, flood = 20 }
local ops: { [string]: (Player, any) -> (boolean, string) } = {}

function ops.tide(_, state)
	local hook = ServerStorage:FindFirstChild("SetClock")
	if not HOURS[state] or not hook then
		return false, "Unknown tide."
	end
	(hook :: BindableFunction):Invoke(HOURS[state])
	return true, "The sea is at " .. state .. " water."
end

function ops.find(player, kind)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false, "You have no character."
	end
	SeaFinds.spawnAt(root.Position + root.CFrame.LookVector * 7, kind)
	return true, "It lies ahead of you."
end

function ops.disturb(player, kind)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false, "You have no character."
	end
	local now = SeaClock.now()
	local look = root.CFrame.LookVector
	local at = root.Position + look * 500
	local id = SeaService.disturb({
		kind = kind, x = at.X, z = at.Z, t0 = now, t1 = now + 40, radius = if kind == "hush" then 700 else 90,
		height = 30, dirX = -look.X, dirZ = -look.Z, speed = 30, span = 900, spin = 2, strength = 1,
	})
	return id ~= nil, if id then "The water stirs." else "The sea carries enough already."
end

function ops.beach(player, id)
	for _, beach in Config.Beaches do
		if beach.id == id and player.Character then
			local hit = workspace:Raycast(Vector3.new(beach.x, 300, beach.z), Vector3.new(0, -400, 0))
			player.Character:PivotTo(CFrame.new(beach.x, (if hit then hit.Position.Y else 0) + 6, beach.z))
			return true, beach.name
		end
	end
	return false, "Unknown beach."
end

local hook = Instance.new("BindableFunction")
hook.Name = "SeaAdmin"
hook.OnInvoke = function(op: string, player: Player, arg: any)
	local run = ops[op]
	if not run then
		return false, "Unknown request."
	end
	return run(player, arg)
end
hook.Parent = ServerStorage
]=] },
{ place = "StarterPlayerScripts", name = "SeaPaint", class = "ModuleScript", old = 126823923, source = [=[
--!strict
--!native
-- Purpose: paints the sea's small pictures once: brush strokes for the water, lace for the foam, a soft glow (no uploads).
-- Dependencies: none (pixel buffers only). All tile without a seam.
-- Public: glow(size) -> buffer, ripples(size, seed, mean brightness, depth) -> buffer, lace(size, seed) -> buffer, swell(size, seed, dark) -> buffer. RGBA, 8 bits, row by row.

local SeaPaint = {}

local floor, max, clamp, abs = math.floor, math.max, math.clamp, math.abs

-- Smooth noise that repeats after px by pz cells.
local function noise(rng: Random, px: number, pz: number): (number, number) -> number
	local grid = table.create(px * pz, 0)
	for i = 1, px * pz do
		grid[i] = rng:NextNumber(-1, 1)
	end
	return function(u: number, v: number): number
		local x, z = u * px, v * pz
		local ix, iz = floor(x), floor(z)
		local fx, fz = x - ix, z - iz
		fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
		local x0, x1, z0, z1 = ix % px, (ix + 1) % px, (iz % pz) * px, ((iz + 1) % pz) * px
		local a = grid[z0 + x0 + 1] + (grid[z0 + x1 + 1] - grid[z0 + x0 + 1]) * fx
		local b = grid[z1 + x0 + 1] + (grid[z1 + x1 + 1] - grid[z1 + x0 + 1]) * fx
		return a + (b - a) * fz
	end
end

local function rest()
	task.wait() -- the pictures are painted over a few frames while the game loads
end

-- A value in clear steps with narrow soft edges, as a brush leaves them.
local function stepped(value: number, steps: number, edge: number): number
	local v = value * steps
	local n = floor(v)
	return (n + clamp((v - n - 0.5) / edge + 0.5, 0, 1)) / steps
end

-- Broad brush strokes in a few quiet tones, bent like water. Painted, not photographed: no net of fine ripples.
function SeaPaint.ripples(size: number, seed: number, mean: number, depth: number): buffer
	local rng = Random.new(seed)
	local bendX, bendZ = noise(rng, 5, 5), noise(rng, 6, 6)
	local wash, stroke, stroke2, hair, patch = noise(rng, 3, 4), noise(rng, 5, 13), noise(rng, 9, 22), noise(rng, 14, 90), noise(rng, 4, 4)
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = x / size, y / size
			local bu, bv = u + 0.03 * bendX(u, v), v + 0.05 * bendZ(u, v)
			local bristle = hair(bu, bv)
			-- the bristles fray the edges of a stroke
			local under = clamp(0.5 + 0.55 * wash(bu, bv) + 0.35 * stroke(bu, bv) + 0.04 * bristle, 0, 1)
			local over = clamp(0.5 + 0.8 * stroke2(bu, bv) + 0.3 * patch(u, v) + 0.06 * bristle, 0, 1)
			local light = clamp((over - 0.74) / 0.03, 0, 1) -- single light strokes on top, where the paint was thick
			local tone = mean + (0.3 * (stepped(under, 4, 0.1) - 0.5) + 0.07 * light + 0.012 * bristle) * depth
			local c = floor(clamp(tone, 0, 1) * 255 + 0.5)
			buffer.writeu32(out, (y * size + x) * 4, 0xFF000000 + c * 0x010101)
		end
		if y % 16 == 15 then
			rest()
		end
	end
	return out
end

-- Painted foam: bent bands round holes of open water, thickening into clumps, gone in other places, all with a clear edge.
function SeaPaint.lace(size: number, seed: number): buffer
	local rng = Random.new(seed)
	local bendX, bendZ, curlX, curlZ = noise(rng, 5, 5), noise(rng, 5, 5), noise(rng, 17, 17), noise(rng, 17, 17)
	local wide, wide2, thin, thin2, patch, clump, grain = noise(rng, 8, 9), noise(rng, 13, 12), noise(rng, 14, 15), noise(rng, 19, 18), noise(rng, 6, 6), noise(rng, 15, 15), noise(rng, 53, 53)
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = x / size, y / size
			local bu = u + 0.05 * bendX(u, v) + 0.012 * curlX(u, v)
			local bv = v + 0.05 * bendZ(u, v) + 0.012 * curlZ(u, v)
			-- where a soft noise passes through zero lies a thread
			local a = max(1 - abs(wide(bu, bv) + 0.6 * wide2(bu, bv)) / 0.2, 0)
			local b = max(1 - abs(thin(bu, bv) + 0.6 * thin2(bu, bv)) / 0.24, 0)
			local torn = clamp(0.68 + 0.9 * patch(u, v) + 0.5 * clump(bu, bv), 0, 1)
			local mass = clamp(1.3 * clump(bu, bv) + 0.8 * patch(u, v) + 0.35 * grain(u, v) - 0.22, 0, 1)
			local foam = clamp((0.8 * a + 0.6 * b) * torn + 0.75 * mass, 0, 1)
			-- two coats of white: a thin one, and a full one with a clear edge
			foam = 0.03 + 0.25 * clamp((foam - 0.2) / 0.08, 0, 1) + 0.72 * clamp((foam - 0.5) / 0.08, 0, 1)
			buffer.writeu32(out, (y * size + x) * 4, floor(foam * 255 + 0.5) * 0x1000000 + 0xFFFFFF)
		end
		if y % 8 == 7 then
			rest()
		end
	end
	return out
end

-- A round glow that fades out to its rim, white: SeaHeart gives it the colour.
function SeaPaint.glow(size: number): buffer
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = (x + 0.5) / size * 2 - 1, (y + 0.5) / size * 2 - 1
			local far = clamp(math.sqrt(u * u + v * v), 0, 1)
			local light = (1 - far * far * (3 - 2 * far)) ^ 1.5
			buffer.writeu32(out, (y * size + x) * 4, floor(light * 255 + 0.5) * 0x1000000 + 0xFFFFFF)
		end
	end
	return out
end

-- Long lines of swell seen from far away, dark on clear: it is laid over the flat pieces' own colour.
function SeaPaint.swell(size: number, seed: number, dark: number): buffer
	local rng = Random.new(seed)
	local lines, broken, cloud, bend = noise(rng, 5, 26), noise(rng, 13, 40), noise(rng, 3, 3), noise(rng, 4, 4)
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local u, v = x / size, y / size
			local w = v + bend(u, v) * 0.02
			local tone = clamp(0.42 + 0.55 * lines(u, w) + 0.3 * broken(u, w) + 0.5 * cloud(u, v), 0, 1)
			buffer.writeu32(out, (y * size + x) * 4, floor(tone * dark * 255 + 0.5) * 0x1000000)
		end
		if y % 32 == 31 then
			rest()
		end
	end
	return out
end

return SeaPaint
]=] },
{ place = "StarterPlayerScripts", name = "SeaMesh", class = "ModuleScript", old = nil, source = [=[
--!strict
-- Purpose: turns a finished editable mesh into one of fixed size with its part. A growing mesh holds memory for 60,000 corners; a few of them
-- use up what the engine grants, and then the sky's own pictures vanish.
-- Dependencies: AssetService. Client only. Public: finish(mesh, ids) -> (mesh, part) or nil; the ids (verts, normals, colors, uvs) are brought up to date in place.

local AssetService = game:GetService("AssetService")

local SeaMesh = {}

local LISTS = { verts = "GetVertices", normals = "GetNormals", colors = "GetColors", uvs = "GetUVs" }

-- What each id of the first mesh is called in its copy; nil when the two don't match corner for corner.
local function translate(old: any, new: any, ids: any): { [string]: { number } }?
	local out = {}
	for key, get in LISTS do
		local mine = ids[key]
		if not mine then
			continue
		end
		local a, b = old[get](old), new[get](new)
		if #a ~= #b then
			return nil
		end
		local name = {}
		for i, id in a do
			if key == "verts" and (old:GetPosition(id) - new:GetPosition(b[i])).Magnitude > 0.01 then
				return nil
			end
			name[id] = b[i]
		end
		local list = table.create(#mine)
		for i, id in mine do
			list[i] = name[id]
		end
		out[key] = list
	end
	return out
end

local function fix(mesh: EditableMesh, ids: any): EditableMesh
	local ok, copy = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(mesh), { FixedSize = true })
	if not ok or not copy then
		warn("SeaMesh: the mesh keeps its growing size:", copy)
		return mesh
	end
	local names = translate(mesh, copy, ids)
	if not names then
		warn("SeaMesh: the copy differs, the mesh keeps its growing size")
		copy:Destroy()
		return mesh
	end
	for key, list in names do
		table.move(list, 1, #list, 1, ids[key])
	end
	mesh:Destroy()
	return copy
end

function SeaMesh.finish(mesh: EditableMesh, ids: any): (EditableMesh?, MeshPart?)
	local fixed = fix(mesh, ids)
	local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(fixed), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not ok then
		warn("SeaMesh: no part for the mesh:", part)
		fixed:Destroy()
		return nil, nil
	end
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	return fixed, part
end

return SeaMesh
]=] },
{ place = "StarterPlayerScripts", name = "SeaCollar", class = "ModuleScript", old = 468946702, source = [=[
--!strict
--!native
-- Purpose: white water lying close round stones, wrecks and hulls: a small ring that rides the surface and climbs a little.
-- Dependencies: Sea, SeaMesh, SeaConfig.Stones / Collar / Wake, the lace picture SeaRender paints. Client only.
-- Public: new(folder, lace, level) -> collars; collars:step(now, dt, eye, wakes), collars:destroy()

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Sea = require(shared:WaitForChild("Sea"))
local Config = require(shared:WaitForChild("SeaConfig"))
local SeaMesh = require((script.Parent :: any):WaitForChild("SeaMesh"))
local COLLAR, WAKE = Config.Collar, Config.Wake
local AROUND, RINGS = COLLAR.Around, 5
local POWER = { 0.95, 0.95, 0.7, 0.35, 0 } -- white water from the stone outward

type Collar = { mesh: EditableMesh, part: MeshPart, verts: { number }, colors: { number }, spots: { Vector3 }, alphas: { number } }

local SeaCollar = {}
SeaCollar.__index = SeaCollar

local function build(folder: Instance, lace: Content, reach: number): Collar?
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil
	end
	local verts, colors, normals, uvs = {}, {}, {}, {}
	for j = 0, RINGS - 1 do
		for i = 0, AROUND do
			local n = #verts + 1
			local a = i / AROUND * math.pi * 2
			local r = reach * (0.6 + 0.4 * j / (RINGS - 1))
			local p = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			verts[n], colors[n], normals[n] = mesh:AddVertex(p), mesh:AddColor(Color3.new(1, 1, 1), 0), mesh:AddNormal(Vector3.yAxis)
			uvs[n] = mesh:AddUV(Vector2.new(p.X, p.Z) * 2.2 / Config.Look.LaceTile)
		end
	end
	local function face(a: number, b: number, c: number)
		local id = mesh:AddTriangle(verts[a], verts[b], verts[c])
		mesh:SetFaceNormals(id, { normals[a], normals[b], normals[c] })
		mesh:SetFaceColors(id, { colors[a], colors[b], colors[c] })
		mesh:SetFaceUVs(id, { uvs[a], uvs[b], uvs[c] })
	end
	for j = 0, RINGS - 2 do
		for i = 1, AROUND do
			local a = j * (AROUND + 1) + i
			local b = a + AROUND + 1
			face(a, a + 1, b)
			face(a + 1, b + 1, b)
		end
	end
	for _, y in { -reach, reach } do -- specks that keep the box centred while the ring rides the waves
		mesh:AddTriangle(mesh:AddVertex(Vector3.new(0, y, 0)), mesh:AddVertex(Vector3.new(0.01, y, 0)), mesh:AddVertex(Vector3.new(0, y, 0.01)))
	end
	local fixed, part = SeaMesh.finish(mesh, { verts = verts, colors = colors })
	if not fixed or not part then
		return nil
	end
	part.Name = "Collar"
	part.DoubleSided = true
	part.TextureContent = lace
	part.Transparency = Config.Look.FoamClear
	part.Parent = folder
	return { mesh = fixed, part = part, verts = verts, colors = colors, spots = table.create(#verts, Vector3.zero), alphas = table.create(#verts, 0) }
end

function SeaCollar.new(folder: Instance, lace: Content, level: number)
	return setmetatable({
		folder = folder, lace = lace, made = {} :: { [any]: Collar }, building = {} :: { [any]: boolean }, wait = 0, dead = false,
		count = COLLAR.Count[level + 1], every = 1 / COLLAR.Rate[level + 1],
	}, SeaCollar)
end

-- half: half the length and half the width of what stands in the water. The ring lies on a circle or along a hull.
local function lay(c: Collar, x: number, z: number, yaw: number, long: number, wide: number, now: number, power: number, lift: number, eye: Vector3?, leanX: number, leanZ: number)
	local s, k = math.sin(yaw), math.cos(yaw)
	local hull = long > wide * 1.5
	local middle = Sea.height(x, z, now)
	if eye then -- far off, a crest in front of the stone hides its foot: the foam rides that crest
		local dx, dz = eye.X - x, eye.Z - z
		local far = math.sqrt(dx * dx + dz * dz)
		for _, step in COLLAR.Before do
			middle = math.max(middle, Sea.height(x + dx / far * step, z + dz / far * step, now))
		end
	end
	local climb = math.clamp(1.5 + wide * 0.16, 1.5, 4.5)
	for i = 0, AROUND do
		local a = i / AROUND * math.pi * 2
		local ca, sa = math.cos(a), math.sin(a)
		-- both ends of a hull are finer than its middle
		local slim = if hull then 1 - math.abs(ca) ^ 3.2 * 0.55 else 1
		local wob = 1 + 0.12 * math.sin(a * 5 + now * 0.7) + 0.08 * math.sin(a * 9 - now * 1.1)
		for j = 0, RINGS - 1 do
			local out = j / (RINGS - 1) * COLLAR.Width * wob
			local along = ca * long * (1 + out * (if hull then 0.35 else 1))
			local side = sa * wide * (1 + out) * slim
			local px, pz = -s * along + k * side, -k * along - s * side
			local y = if hull then Sea.height(x + px, z + pz, now) - middle else 0
			if hull and j < 2 then
				y = math.min(y, wide * Config.Look.DeckShare * 1.75 + px * leanX + pz * leanZ) -- a wave beside the hull must not throw its foam through the deck
			end
			local n = j * (AROUND + 1) + i + 1
			c.spots[n] = Vector3.new(px, y + lift + (if j == 0 and not hull then climb * (0.7 + 0.3 * math.sin(a * 7 + now * 1.3)) else 0), pz)
			c.alphas[n] = POWER[j + 1] * power
		end
	end
	c.part.Position = Vector3.new(x, middle, z)
	c.mesh:BatchSetValues(c.verts, c.spots)
	c.mesh:BatchSetValues(c.colors, c.alphas)
end

function SeaCollar.step(self: any, now: number, dt: number, eye: Vector3, wakes: { any }?)
	self.wait += dt
	if self.wait < self.every then
		return
	end
	self.wait = 0
	local near: { any } = {}
	local function offer(key: any, x: number, z: number, yaw: number, long: number, wide: number, power: number)
		local d = math.sqrt((x - eye.X) ^ 2 + (z - eye.Z) ^ 2)
		if d < COLLAR.Range then
			table.insert(near, { key = key, x = x, z = z, yaw = yaw, long = long, wide = wide, power = power, d = d - long })
		end
	end
	for _, ship in wakes or {} do
		offer(ship, ship.x, ship.z, ship.yaw, ship.length * 0.49, ship.beam * 0.57, 0.6 + 0.35 * math.min(ship.speed / WAKE.Full, 1))
	end
	for _, stone in Config.Stones do
		if Sea.level(stone.x, stone.z, now) > Sea.bed(stone.x, stone.z) + 1 then
			offer(stone, stone.x, stone.z, 0, stone.r, stone.r, 0.9)
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local kept = {}
	for i = 1, math.min(#near, self.count) do
		local n = near[i]
		kept[n.key] = true
		local c = self.made[n.key]
		if c then
			lay(c, n.x, n.z, n.yaw, n.long, n.wide, now, n.power, COLLAR.Lift + math.max(n.d, 0) * COLLAR.LiftFar, if n.long == n.wide and n.d > COLLAR.FarFrom then eye else nil, n.key.leanX or 0, n.key.leanZ or 0)
		elseif not self.building[n.key] then
			self.building[n.key] = true
			task.spawn(function()
				local made = build(self.folder, self.lace, math.max(n.long, n.wide) * (1.3 + COLLAR.Width))
				if made and self.dead then
					made.part:Destroy()
					made.mesh:Destroy()
				elseif made then
					self.made[n.key], self.building[n.key] = made, nil
				end -- no memory for it: stays marked as building, so it is not tried again
			end)
		end
	end
	for key, c in self.made do
		if not kept[key] then
			c.part:Destroy()
			c.mesh:Destroy()
			self.made[key] = nil
		end
	end
end

function SeaCollar.destroy(self: any)
	self.dead = true
	for _, c in self.made do
		c.part:Destroy()
		c.mesh:Destroy()
	end
	table.clear(self.made)
end

return SeaCollar
]=] },
{ place = "StarterPlayerScripts", name = "SeaSpray", class = "ModuleScript", old = 144953873, source = [=[
--!strict
-- Purpose: water the wind tears off the crests: a few pooled emitters that jump to the whitest crests near the camera, and the water a ship's bow throws.
-- Dependencies: SeaConfig.Spray and Bow, ElysiumTheme.Sea.foam, SeaSurface's own foam values, workspace.GlobalWind. Client only.
-- Public: new(folder, level) -> spray; spray:step(dt, surface, eye, now) (surface.ships = the sailing client's Wakes: slam and dig, 0..1 each; splash = true leaves her bow to her), spray:destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Theme = require(shared:WaitForChild("ElysiumTheme")) :: any
local SPRAY, BOW, WAKE = Config.Spray, Config.Bow, Config.Wake
local Sea = require(shared:WaitForChild("Sea"))

local SeaSpray = {}
SeaSpray.__index = SeaSpray

local function emitter(at: Attachment): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPRAY.Texture
	e.Color = ColorSequence.new(Theme.Sea.foam)
	e.Rotation = NumberRange.new(0, 360)
	e.LightInfluence = 1
	e.Parent = at
	return e
end

local function anchor(): Part
	local p = Instance.new("Part")
	p.Name = "Spray"
	p.Size = Vector3.one
	p.Transparency = 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	return p
end

function SeaSpray.new(folder: Instance, level: number)
	local holder, prow = anchor(), anchor() -- one follows the eye, one stays: moving a part would shift the other's jets
	local pool = {}
	for i = 1, SPRAY.Count[level + 1] do
		local at = Instance.new("Attachment")
		at.Parent = holder
		local e = emitter(at)
		e.Enabled = false
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.55), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) })
		e.Lifetime = NumberRange.new(0.8, 1.6)
		e.Speed = NumberRange.new(3, 8)
		e.SpreadAngle = Vector2.new(35, 35)
		pool[i] = { at = at, emitter = e }
	end
	-- each bow has a sheet of water on both cheeks
	local bows = {}
	for i = 1, BOW.Ships[level + 1] do
		local pair = {}
		for side = 1, 2 do
			local at = Instance.new("Attachment")
			at.Parent = prow
			local e = emitter(at)
			e.Rate = 0
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) })
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, BOW.Size[1]), NumberSequenceKeypoint.new(1, BOW.Size[2]) })
			e.Lifetime = NumberRange.new(BOW.Life[1], BOW.Life[2])
			e.SpreadAngle = Vector2.new(14, 26)
			e.Acceleration = Vector3.new(0, -workspace.Gravity * 0.16, 0)
			e.EmissionDirection = Enum.NormalId.Front
			pair[side] = { at = at, emitter = e }
		end
		bows[i] = pair
	end
	holder.Parent, prow.Parent = folder, folder
	return setmetatable({ holder = holder, prow = prow, pool = pool, bows = bows, rate = BOW.Rate[level + 1], wait = 0, bowWait = 0, turn = 1, rng = Random.new() }, SeaSpray)
end

-- The nearest ships push water off both cheeks of the bow: a little at full sail, sheets of it when she drops off a crest.
local function throwBows(self: any, ships: { any }, eye: Vector3, now: number)
	local near = {}
	for _, ship in ships do
		local d = (Vector3.new(ship.x, eye.Y, ship.z) - eye).Magnitude
		local force = math.max(ship.slam or 0, ship.dig or 0, math.min(ship.speed / WAKE.Full, 1.4) * BOW.Cruise)
		if d < BOW.Range and force > BOW.From and not ship.splash then -- splash: the ship throws her own
			table.insert(near, { ship = ship, d = d, force = math.min(force, 1) })
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	for i, pair in self.bows do
		local one = near[i]
		for side, jet in pair do
			if one then
				local ship, turn = one.ship, if side == 1 then -1 else 1
				local ahead, across = ship.length * 0.45, ship.beam * 0.2 * turn
				local s, c = math.sin(ship.yaw), math.cos(ship.yaw) -- the bow looks along -Z
				local x, z = ship.x - s * ahead + c * across, ship.z - c * ahead - s * across
				local out = Vector3.new(c * turn - s * 0.5, 0.75 + one.force * 0.6, -s * turn - c * 0.5)
				local from = Vector3.new(x, Sea.height(x, z, now) + 0.5, z)
				jet.at.WorldCFrame = CFrame.lookAt(from, from + out)
				local up = BOW.Up[1] + (BOW.Up[2] - BOW.Up[1]) * one.force
				jet.emitter.Speed = NumberRange.new(up * 0.6, up)
				jet.emitter.Rate = self.rate * one.force * one.force
			else
				jet.emitter.Rate = 0
			end
		end
	end
end

-- Each step moves one crest emitter, so the cost is one look-up however many there are.
function SeaSpray.step(self: any, dt: number, surface: any, eye: Vector3, now: number)
	self.bowWait += dt
	if self.bowWait >= BOW.Every then
		self.bowWait = 0
		throwBows(self, surface.ships or {}, eye, now)
	end
	self.wait += dt
	local every = SPRAY.Every / #self.pool
	if self.wait < every then
		return
	end
	self.wait = 0
	local last = surface.first[math.min(3, surface.levels)] - 1
	for _ = 1, SPRAY.Tries do
		local i = self.rng:NextInteger(1, last)
		if surface.foam[i] > SPRAY.Foam and surface.y[i] > SPRAY.Above then
			local p = Vector3.new(surface.x[i], surface.y[i] + 1, surface.z[i])
			if (p - eye).Magnitude < SPRAY.Range then
				local wind = workspace.GlobalWind
				local one = self.pool[self.turn]
				self.turn = self.turn % #self.pool + 1
				self.holder.Position = eye
				for _, other in self.pool do
					other.at.WorldPosition = other.spot or p
				end
				one.spot = p
				one.at.WorldPosition = p
				one.emitter.Acceleration = Vector3.new(wind.X, -4, wind.Z) * SPRAY.Wind
				one.emitter:Emit(math.ceil(SPRAY.Burst * math.clamp(wind.Magnitude / SPRAY.FullWind, 0.2, 1)))
				return
			end
		end
	end
end

function SeaSpray.destroy(self: any)
	self.holder:Destroy()
	self.prow:Destroy()
end

return SeaSpray
]=] },
{ place = "StarterPlayerScripts", name = "SeaGlint", class = "ModuleScript", old = 74386502, source = [=[
--!strict
--!native
-- Purpose: the sun's light on the sea as painted strokes: pointed leaves that lie on the water in a line from the eye to the sun, open, and close again.
-- Dependencies: SeaConfig.Glint and Light.Path, Sea.height, SeaLight.path and under, SeaSurface's air, SeaMesh. Client only.
-- Public: new(folder, level) -> glint; glint:step(dt, surface, eye, now), glint:destroy(). One mesh, two triangles a stroke.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Sea = require(shared:WaitForChild("Sea"))
local SeaLight = require(shared:WaitForChild("SeaLight"))
local SeaMesh = require((script.Parent :: any):WaitForChild("SeaMesh"))
local GLINT, WIDE = Config.Glint, Config.Light.Path.Wide
local AWAY = Vector3.new(0, -250, 0) -- where a closed stroke waits, under the sea floor
local BOX = 1020 -- half the mesh's box: the engine's parts end at 2048 studs

local SeaGlint = {}
SeaGlint.__index = SeaGlint

type Stroke = { near: number, far: number, born: number, life: number, a: Vector3, b: Vector3, along: Vector3, wide: number, rise: number, fall: number }

function SeaGlint.new(folder: Instance, level: number): any
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil -- the device's memory for editable meshes is spent; the painted glow does alone
	end
	local count = GLINT.Count[level + 1]
	local ratio = GLINT.To / GLINT.From
	local strokes: { Stroke }, verts, normal, color = {}, {}, mesh:AddNormal(Vector3.yAxis), mesh:AddColor(Color3.new(1, 1, 1), 1)
	for i = 1, count do
		strokes[i] = {
			near = GLINT.From * ratio ^ ((i - 1) / count), far = GLINT.From * ratio ^ (i / count),
			born = -math.huge, life = 0, a = AWAY, b = AWAY, along = Vector3.zero, wide = 0, rise = 0, fall = 0,
		}
		local v = {}
		for k = 1, 4 do
			v[k] = mesh:AddVertex(AWAY)
			table.insert(verts, v[k])
		end
		for _, t in { { v[1], v[2], v[3] }, { v[1], v[4], v[2] } } do
			local id = mesh:AddTriangle(t[1], t[2], t[3])
			mesh:SetFaceNormals(id, { normal, normal, normal })
			mesh:SetFaceColors(id, { color, color, color })
		end
	end
	-- two specks far apart hold the mesh's box, so that its middle stays the part's middle
	for _, side in { -1, 1 } do
		local v = {}
		for k = 0, 2 do
			v[k + 1] = mesh:AddVertex(Vector3.new(side * BOX, side * BOX / 4, side * BOX) + Vector3.new(k % 2, 0, k // 2) * 0.01)
		end
		mesh:AddTriangle(v[1], v[2], v[3])
	end
	local fixed, part = SeaMesh.finish(mesh, { verts = verts })
	if not fixed or not part then
		return nil
	end
	part.Name = "SunStrokes"
	part.Material = Enum.Material.Neon -- light, not something that is lit
	part.Parent = folder
	return setmetatable({ mesh = fixed, part = part, verts = verts, strokes = strokes, spots = table.create(#verts, AWAY), due = 0, turn = 0, shown = true, red = -1, rng = Random.new() }, SeaGlint)
end

-- A new place for one stroke. Its two points ride the wave from where they are to where they will be when it closes.
local function open(self: any, s: Stroke, surface: any, eye: Vector3, now: number)
	local air = surface.air
	local away = self.rng:NextNumber(s.near, s.far)
	local aside = (self.rng:NextNumber() + self.rng:NextNumber() - 1) * WIDE * GLINT.Aside
	local x, z = SeaLight.under(air, eye.X, eye.Z, away, aside)
	local y = Sea.height(x, z, now)
	local to = eye - Vector3.new(x, y, z)
	local m = to.Magnitude
	if to.Y <= 0 then
		return
	end
	local ring = math.max(math.ceil(math.log(away / surface.cell / 20, 2)), 0)
	local path = SeaLight.path(air, to.X / m, to.Y / m, to.Z / m, m, x, z, now, surface.cell * 2 ^ ring)
	if self.rng:NextNumber() > (GLINT.Low + (1 - GLINT.Low) * path) * math.min(path * 4, 1) * math.min(air.road, 1) * (GLINT.High + (1 - GLINT.High) * air.low) then
		return
	end
	-- long strokes in the middle, short ones at the sides
	local half = away * GLINT.Long * self.rng:NextNumber(0.35, 1) * (1 - 0.5 * math.abs(aside) / (WIDE * GLINT.Aside)) / 2
	local across = Vector3.new(-air.fz, 0, air.fx) * half
	local a, b = Vector3.new(x, 0, z) - across, Vector3.new(x, 0, z) + across
	s.life = self.rng:NextNumber(GLINT.Life[1], GLINT.Life[2])
	s.born = now
	local ya, yb = Sea.height(a.X, a.Z, now), Sea.height(b.X, b.Z, now)
	s.rise, s.fall = (Sea.height(a.X, a.Z, now + s.life) - ya) / s.life, (Sea.height(b.X, b.Z, now + s.life) - yb) / s.life
	s.a, s.b = a + Vector3.yAxis * (ya + GLINT.Lift), b + Vector3.yAxis * (yb + GLINT.Lift)
	s.along, s.wide = Vector3.new(air.fx, 0, air.fz), half * GLINT.Wide
end

function SeaGlint.step(self: any, dt: number, surface: any, eye: Vector3, now: number)
	local air = surface.air
	if not air or air.road < GLINT.Road then
		if self.shown then
			self.part.Transparency, self.shown = 1, false
		end
		return
	end
	if not self.shown then
		self.part.Transparency, self.shown = 0, true
	end
	local strokes, spots = self.strokes, self.spots
	self.due = math.min(self.due + dt * #strokes / GLINT.Every, #strokes)
	while self.due >= 1 do
		self.due -= 1
		self.turn = self.turn % #strokes + 1
		open(self, strokes[self.turn], surface, eye, now)
	end
	if math.abs(self.red - air.sun[2]) > 0.01 then
		self.red = air.sun[2]
		self.part.Color = Color3.new(air.sun[1], air.sun[2], air.sun[3])
	end
	local home = Vector3.new(eye.X, 0, eye.Z)
	for i, s in strokes do
		local k = (now - s.born) / s.life
		local n = i * 4 - 3
		if k >= 0 and k < 1 then
			local age = now - s.born
			local a, b = s.a + Vector3.yAxis * (s.rise * age) - home, s.b + Vector3.yAxis * (s.fall * age) - home
			local middle = (a + b) / 2
			local wide = 4 * k * (1 - k)
			local full, thick = math.sqrt(wide), s.along * (s.wide * wide) -- it opens from a line and closes to one
			spots[n], spots[n + 1] = middle:Lerp(a, full), middle:Lerp(b, full)
			spots[n + 2], spots[n + 3] = middle + thick, middle - thick
		else
			spots[n], spots[n + 1], spots[n + 2], spots[n + 3] = AWAY, AWAY, AWAY, AWAY
		end
	end
	self.part.CFrame = CFrame.new(home)
	self.mesh:BatchSetValues(self.verts, spots)
end

function SeaGlint.destroy(self: any)
	self.part:Destroy()
	self.mesh:Destroy()
	table.clear(self.strokes)
end

return SeaGlint
]=] },
{ place = "StarterPlayerScripts", name = "SeaPools", class = "ModuleScript", old = nil, source = [=[
--!strict
-- Purpose: still water left behind in the hollows of the tidal beaches while the sea is out.
-- Dependencies: SeaPoolData, SeaConfig.Pools, Sea, SeaFar.colour (the same light as the flat sea). Client only.
-- Public: new(folder, tones, params) -> pools; pools:step(dt, surface, eye, now), pools:destroy(). A hollow the map has not built stays empty: the ground is asked first.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Data = require(shared:WaitForChild("SeaPoolData"))
local Sea = require(shared:WaitForChild("Sea"))
local SeaFar = require(shared:WaitForChild("SeaFar"))
local POOLS = Config.Pools

type Pool = { at: any, parts: { Part }?, tile: any }

local SeaPools = {}
SeaPools.__index = SeaPools

function SeaPools.new(folder: Instance, tones: any, params: RaycastParams): any
	local list: { Pool } = {}
	for i, at in Data do
		list[i] = { at = at, parts = nil, tile = nil }
	end
	return setmetatable({ folder = folder, tones = tones, params = params, list = list, turn = 0, due = 0 }, SeaPools)
end

local function lay(self: any, pool: Pool)
	local parts = {}
	for i, box in pool.at.boxes do
		local p = Instance.new("Part")
		p.Name = "Pool"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Reflectance, p.Transparency = POOLS.Shine, POOLS.Clear
		p.Size = Vector3.new(box[3], POOLS.Thick, box[4])
		p.CFrame = CFrame.new(box[1], pool.at.y - POOLS.Under - POOLS.Thick / 2, box[2])
		p.Parent = self.folder
		parts[i] = p
	end
	local tone = self.tones[Sea.region(pool.at.x, pool.at.z)]
	local function mix(c: number): number
		return tone.mid[c] + (tone.shallow[c] - tone.mid[c]) * POOLS.Pale
	end
	pool.parts, pool.tile = parts, { x = pool.at.x, z = pool.at.z, r = mix(1), g = mix(2), b = mix(3) }
end

local function drain(pool: Pool)
	for _, p in pool.parts or {} do
		p:Destroy()
	end
	pool.parts = nil
end

-- True when the sea has left the hollow and the ground there really is one.
local function holds(self: any, pool: Pool, eye: Vector3, now: number): boolean
	local at = pool.at
	if (Vector3.new(at.x, at.y, at.z) - eye).Magnitude > POOLS.Range or Sea.level(at.x, at.z, now) > at.y + POOLS.Over then
		return false
	end
	local hit = workspace:Raycast(Vector3.new(at.x, at.y + 30, at.z), Vector3.new(0, -60, 0), self.params)
	return hit ~= nil and math.abs(hit.Position.Y - (at.y - at.deep)) < POOLS.Match
end

-- A few pools a frame: each is looked at once in POOLS.Every seconds.
function SeaPools.step(self: any, dt: number, surface: any, eye: Vector3, now: number)
	local list: { Pool } = self.list
	self.due = math.min(self.due + dt * #list / POOLS.Every, #list)
	while self.due >= 1 do
		self.due -= 1
		self.turn = self.turn % #list + 1
		local pool = list[self.turn]
		if not holds(self, pool, eye, now) then
			drain(pool)
			continue
		end
		if not pool.parts then
			lay(self, pool)
		end
		if pool.tile then
			local colour = Color3.new(SeaFar.colour(pool.tile, pool.at.y, surface.air, surface.eye))
			for _, p in pool.parts or {} do
				p.Color = colour
			end
		end
	end
end

function SeaPools.destroy(self: any)
	for _, pool in self.list do
		drain(pool)
	end
end

return SeaPools
]=] },
{ place = "StarterPlayerScripts", name = "SeaCoast", class = "ModuleScript", old = nil, source = [=[
--!strict
-- Purpose: the land's rough shape, seen from a ship, where the real land is not loaded: coarse ground, blocks for the buildings, and the great landmarks as they are.
-- Dependencies: SeaCoastData1 to 3 (baked from the map), SeaField, SeaConfig.Coast, SeaMesh, workspace.SeaFocus_<UserId> (SeaFocus). Client only.
-- Landmarks: copies in ReplicatedStorage.CoastLandmarks, each with the attribute Landmark of the real one (tag CoastLandmark) it stands in for.
-- Public: new(folder, level) -> coast; coast:step(dt, eye), coast:destroy(). One tile is made at a time, in thin slices.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Field = require(shared:WaitForChild("SeaField"))
local SeaMesh = require((script.Parent :: any):WaitForChild("SeaMesh"))
local DATA = { require(shared:WaitForChild("SeaCoastData1")), require(shared:WaitForChild("SeaCoastData2")), require(shared:WaitForChild("SeaCoastData3")) }
local COAST = Config.Coast

local FORM = DATA[1]
local CELL, SIDE = FORM.Cell, FORM.Side
local WIDE = CELL * SIDE
local NONE = -1000 -- a corner too far inland to be stored

type Tile = { x: number, z: number, corners: string, blocks: string, part: MeshPart?, mesh: EditableMesh?, shown: number, want: boolean }

local digit: { [number]: number } = {}
for i = 1, #FORM.Alphabet do
	digit[string.byte(FORM.Alphabet, i)] = i - 1
end
local palette: { Color3 } = {}
for i = 1, #FORM.Palette, 6 do
	table.insert(palette, Color3.fromHex(string.sub(FORM.Palette, i, i + 5)))
end

local SeaCoast = {}
SeaCoast.__index = SeaCoast

-- Heights (studs) and colours of a tile's corners, row by row.
function SeaCoast.corners(text: string): ({ number }, { number })
	local heights, colours = {}, {}
	local at, missing = 1, string.byte("_")
	while at <= #text do
		local count = 1
		if string.byte(text, at) == 33 then -- "!": the next corner comes this often
			count = digit[string.byte(text, at + 1)] + 1
			at += 2
		end
		local a, b, c = string.byte(text, at, at + 2)
		at += 3
		local height = if a == missing and b == missing then NONE else (digit[a] * 64 + digit[b]) / 2 - FORM.Offset
		for _ = 1, count do
			table.insert(heights, height)
			table.insert(colours, digit[c] + 1)
		end
	end
	return heights, colours
end

-- x, z (studs from the tile's corner), width, depth, top, colour of every block.
function SeaCoast.blocks(text: string): { { number } }
	local out, half = {}, CELL / 2
	for at = 1, #text, 7 do
		local x, z, w, d, a, b, c = string.byte(text, at, at + 6)
		table.insert(out, { digit[x] * half, digit[z] * half, digit[w] * half, digit[d] * half, (digit[a] * 64 + digit[b]) / 2 - FORM.Offset, digit[c] + 1 })
	end
	return out
end

function SeaCoast.new(folder: Instance, level: number): any
	local tiles: { Tile } = {}
	for _, data in DATA do
		for _, t in data.Tiles do
			table.insert(tiles, { x = FORM.X0 + t[1] * WIDE, z = FORM.Z0 + t[2] * WIDE, corners = t[3], blocks = t[4], part = nil, mesh = nil, shown = 0, want = false })
		end
	end
	local store, marks = ReplicatedStorage:FindFirstChild("CoastLandmarks"), {}
	for _, copy in if store then store:GetChildren() else {} do
		if copy:IsA("BasePart") then
			table.insert(marks, copy:Clone())
		end
	end
	return setmetatable({ marks = marks, folder = folder, reach = COAST.Reach[level], tiles = tiles, live = {}, due = 0, busy = false, rest = 0, gone = false }, SeaCoast)
end

local function build(tile: Tile): (EditableMesh?, MeshPart?)
	local stop = os.clock() + COAST.Slice
	local function breathe()
		if os.clock() > stop then
			task.wait()
			stop = os.clock() + COAST.Slice
		end
	end
	local ok, made = pcall(AssetService.CreateEditableMesh, AssetService)
	if not ok or not made then
		return nil, nil
	end
	local mesh = made :: EditableMesh
	local paint: { [number]: number } = {}
	local function facet(a: number, b: number, c: number, pa: Vector3, pb: Vector3, pc: Vector3, colour: number)
		local face = mesh:AddTriangle(a, b, c)
		local normal = mesh:AddNormal((pb - pa):Cross(pc - pa).Unit)
		paint[colour] = paint[colour] or mesh:AddColor(palette[colour], 1)
		mesh:SetFaceNormals(face, { normal, normal, normal })
		mesh:SetFaceColors(face, { paint[colour], paint[colour], paint[colour] })
	end
	local heights, colours = SeaCoast.corners(tile.corners)
	local row, half = SIDE + 1, WIDE / 2
	local ids: { [number]: number }, places: { [number]: Vector3 } = {}, {}
	local function corner(i: number): number
		if not ids[i] then
			places[i] = Vector3.new(((i - 1) % row) * CELL - half, heights[i], ((i - 1) // row) * CELL - half)
			ids[i] = mesh:AddVertex(places[i])
		end
		return ids[i]
	end
	local function ground(a: number, b: number, c: number)
		local low, high = math.min(heights[a], heights[b], heights[c]), math.max(heights[a], heights[b], heights[c])
		if low == NONE or high < COAST.Dry then
			return
		end
		local ia, ib, ic = corner(a), corner(b), corner(c)
		local top = if heights[a] == high then a elseif heights[b] == high then b else c
		facet(ia, ib, ic, places[a], places[b], places[c], colours[top])
	end
	for z = 0, SIDE - 1 do
		for x = 0, SIDE - 1 do
			local a = z * row + x + 1
			local b, c, d = a + 1, a + row, a + row + 1
			if (x + z) % 2 == 0 then
				ground(a, c, b)
				ground(b, c, d)
			else
				ground(a, c, d)
				ground(a, d, b)
			end
		end
		breathe()
	end
	for _, block in SeaCoast.blocks(tile.blocks) do
		local x0, z0, top, colour = block[1] - half, block[2] - half, block[5], block[6]
		local x1, z1 = x0 + block[3], z0 + block[4]
		local foot = heights[math.floor(block[2] / CELL) * row + math.floor(block[1] / CELL) + 1]
		foot = math.max(if foot == NONE then top - COAST.Deep else foot, -COAST.Deep) - COAST.Deep
		local p = {
			Vector3.new(x0, foot, z0), Vector3.new(x1, foot, z0), Vector3.new(x1, foot, z1), Vector3.new(x0, foot, z1),
			Vector3.new(x0, top, z0), Vector3.new(x1, top, z0), Vector3.new(x1, top, z1), Vector3.new(x0, top, z1),
		}
		local v = {}
		for i, place in p do
			v[i] = mesh:AddVertex(place)
		end
		local function side(a: number, b: number, c: number, d: number)
			facet(v[a], v[b], v[c], p[a], p[b], p[c], colour)
			facet(v[a], v[c], v[d], p[a], p[c], p[d], colour)
		end
		side(5, 8, 7, 6) -- the top, then the four walls
		side(1, 5, 6, 2)
		side(2, 6, 7, 3)
		side(3, 7, 8, 4)
		side(4, 8, 5, 1)
		breathe()
	end
	if next(paint) == nil then
		mesh:Destroy()
		return nil, nil
	end
	return SeaMesh.finish(mesh, {})
end

local function put(tile: Tile)
	if tile.part then
		tile.part:Destroy()
	end
	if tile.mesh then
		tile.mesh:Destroy()
	end
	tile.part, tile.mesh, tile.shown = nil, nil, 0
end

-- Nearest and farthest distance from a place to a tile.
local function span(tile: Tile, x: number, z: number): (number, number)
	local dx, dz = math.abs(x - tile.x - WIDE / 2), math.abs(z - tile.z - WIDE / 2)
	local nx, nz, fx, fz = math.max(dx - WIDE / 2, 0), math.max(dz - WIDE / 2, 0), dx + WIDE / 2, dz + WIDE / 2
	return math.sqrt(nx * nx + nz * nz), math.sqrt(fx * fx + fz * fz)
end

-- The middle of what is loaded: the ship's focus part, else the character.
local function middle(eye: Vector3): Vector3
	local player = Players.LocalPlayer
	local focus = workspace:FindFirstChild("SeaFocus_" .. player.UserId)
	local root = focus or (player.Character and player.Character:FindFirstChild("HumanoidRootPart"))
	return if root and root:IsA("BasePart") then root.Position else eye
end

-- A landmark's copy stands exactly where the real one does, so it is there only while the real one is not.
local function raise(self: any, sailing: boolean, eye: Vector3)
	local real = {}
	for _, part in CollectionService:GetTagged("CoastLandmark") do
		if part:IsDescendantOf(workspace) then
			real[part:GetAttribute("Landmark")] = true
		end
	end
	for _, copy: BasePart in self.marks do
		local there = sailing and not real[copy:GetAttribute("Landmark")] and (copy.Position - eye).Magnitude < self.reach
		local parent = if there then self.folder else nil
		if copy.Parent ~= parent then
			copy.Parent = parent
		end
	end
end

local function look(self: any, eye: Vector3)
	local sailing = eye.Y > COAST.Under and Field.shore(eye.X, eye.Z) > COAST.From
	raise(self, sailing, eye)
	local at = middle(eye)
	local first: Tile?, least = nil, math.huge
	for _, tile: Tile in self.tiles do
		local near = span(tile, eye.X, eye.Z)
		local _, far = span(tile, at.X, at.Z)
		-- two distances each way, so a tile on the border does not come and go
		local slack = if tile.want then COAST.Slack else 0
		tile.want = sailing and near < self.reach + slack and far > COAST.Loaded - COAST.Overlap - slack
		if tile.want and not tile.part and near < least then
			first, least = tile, near
		end
	end
	if not first or self.busy or os.clock() < self.rest then
		return
	end
	self.busy = true
	task.spawn(function()
		local tile = first :: Tile
		local mesh, part = build(tile)
		self.busy = false
		if not mesh or not part then
			self.rest = os.clock() + COAST.Again -- no room for it now
			return
		end
		tile.mesh, tile.part = mesh, part
		if self.gone then
			put(tile)
			return
		end
		part.Name, part.Material, part.Transparency = "Coast", Enum.Material.SmoothPlastic, 1
		part.CFrame = CFrame.new(tile.x + WIDE / 2, 0, tile.z + WIDE / 2)
		part.Parent = self.folder
		self.live[tile] = true
	end)
end

function SeaCoast.step(self: any, dt: number, eye: Vector3)
	self.due -= dt
	if self.due <= 0 then
		self.due = COAST.Look
		look(self, eye)
	end
	for tile: Tile in self.live do
		local goal = if tile.want then 1 else 0
		if tile.shown ~= goal and tile.part then
			tile.shown = math.clamp(tile.shown + (if goal == 1 then dt else -dt) / COAST.Fade, 0, 1)
			tile.part.Transparency = 1 - tile.shown
		elseif goal == 0 then
			put(tile)
			self.live[tile] = nil
		end
	end
end

function SeaCoast.destroy(self: any)
	self.gone = true
	for tile in self.live do
		put(tile)
	end
	table.clear(self.live)
	for _, copy in self.marks do
		copy:Destroy()
	end
end

return SeaCoast
]=] },
{ place = "StarterPlayerScripts", name = "SeaHeart", class = "ModuleScript", old = nil, source = [=[
--!strict
-- Purpose: the bright soft heart of what shines below: a glow laid on the water at the very spot where the eye looks through it at a jellyfish or a coral.
-- The water's own grid is far too coarse for a thing of five studs; this is one small picture each, and it lights nothing.
-- Dependencies: SeaConfig.Heart, Sea.open, SeaClear.seen, the glow SeaPaint paints. Client only.
-- Public: new(folder, picture, level) -> hearts; hearts:step(surface, eye, lists, now), hearts:destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local SeaClear = require(shared:WaitForChild("SeaClear"))
local Sea = require(shared:WaitForChild("Sea"))
local HEART, CLEAR = Config.Heart, Config.Clear

type Glow = { at: Attachment, gui: BillboardGui, soft: ImageLabel, core: ImageLabel, colour: Color3? }

local SeaHeart = {}
SeaHeart.__index = SeaHeart

local function label(gui: BillboardGui, picture: Content, share: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint, l.Position, l.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(share, share)
	l.ImageContent = picture
	l.Parent = gui
	return l
end

function SeaHeart.new(folder: Instance, picture: Content, level: number): any
	local holder = Instance.new("Part")
	holder.Name = "Hearts"
	holder.Size, holder.Transparency = Vector3.one, 1
	holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.CastShadow = true, false, false, false, false
	local glows: { Glow } = {}
	for i = 1, HEART.Count[level + 1] do
		local at = Instance.new("Attachment")
		at.Parent = holder
		local gui = Instance.new("BillboardGui")
		gui.LightInfluence, gui.Enabled = 0, false
		local soft, core = label(gui, picture, 1), label(gui, picture, HEART.Core)
		core.ZIndex = 2
		gui.Parent = at
		glows[i] = { at = at, gui = gui, soft = soft, core = core, colour = nil }
	end
	holder.Parent = folder
	return setmetatable({ holder = holder, glows = glows }, SeaHeart)
end

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- 0 where a hull lies between the eye and the water, 1 a little beside it.
local function besideShips(ships: { any }?, x: number, z: number, half: number): number
	local free = 1
	for _, ship in ships or {} do
		local s, c = math.sin(ship.yaw), math.cos(ship.yaw)
		local dx, dz = x - ship.x, z - ship.z
		local along, side = (dx * s + dz * c) / (ship.length / 2 + half), (dx * c - dz * s) / (ship.beam / 2 + half)
		free = math.min(free, ease((along ^ 4 + side * side - 1) / HEART.Beside))
	end
	return free
end

-- lists = by owner: { x, y, z, radius, colour: Color3, strength, core: boolean? } each. The first come are shown.
function SeaHeart.step(self: any, surface: any, eye: Vector3, lists: { [any]: { any } }, now: number)
	local still, night, grey, open = surface.still, surface.night, surface.air.grey, if next(lists) then Sea.open(eye.X, eye.Z, now) else 0
	local glows: { Glow } = self.glows
	local used = 0
	for _, list in lists do
		for i, s in list do
			if used == #glows then
				break
			end
			local to = Vector3.new(s.x, s.y, s.z) - eye
			local far = to.Magnitude
			local steep = -to.Y / far -- how steeply the eye looks down on it
			if steep <= CLEAR.Flat or eye.Y <= still or s.y >= still or far > HEART.Range then
				continue
			end
			local share = (eye.Y - still) / (eye.Y - s.y) -- of the way to it, where the line of sight meets the water
			local seen = ease((steep - CLEAR.Flat) / (CLEAR.Steep - CLEAR.Flat)) * SeaClear.seen(still - s.y, "light", night, grey, open) * (HEART.Day + (1 - HEART.Day) * night) * ease((HEART.Range - far) / HEART.Fade)
			local size = s.radius * 2 * share * (1 + HEART.Pulse * math.sin(now * HEART.Beat + i * 2))
			local power = seen * s.strength * besideShips(surface.ships, eye.X + to.X * share, eye.Z + to.Z * share, size / 2)
			if power < 0.02 then
				continue
			end
			used += 1
			local g = glows[used]
			-- it stands upright before the eye: drawn nearer by so much that its lower edge stays out of the water, and smaller by as much
			local reach = far * share
			local pull = math.min(size / 2 * math.sqrt(1 - steep * steep) / steep + HEART.Lift, reach * HEART.Pull)
			size *= (reach - pull) / reach
			g.at.WorldPosition = eye + to * ((reach - pull) / far)
			g.gui.Size = UDim2.fromScale(size, size) -- studs
			if g.colour ~= s.colour then
				g.colour = s.colour
				g.soft.ImageColor3 = s.colour
				g.core.ImageColor3 = s.colour:Lerp(Color3.new(1, 1, 1), HEART.Pale)
			end
			g.soft.ImageTransparency = 1 - HEART.Soft * power
			g.core.ImageTransparency = if s.core then 1 - HEART.Bright * power else 1
			g.gui.Enabled = true
		end
	end
	for i = used + 1, #glows do
		if glows[i].gui.Enabled then
			glows[i].gui.Enabled = false
		end
	end
end

function SeaHeart.destroy(self: any)
	self.holder:Destroy()
	table.clear(self.glows)
end

return SeaHeart
]=] },
{ place = "StarterPlayerScripts", name = "SeaRender", class = "ModuleScript", old = 367411194, source = [=[
--!strict
--!optimize 2
--!native
-- Purpose: puts SeaSurface's numbers on the screen: clear water round the camera, four closed meshes further out, foam lace, flat far sea.
-- Dependencies: SeaSurface, SeaFar, SeaLight, SeaClear, SeaField, SeaConfig, SeaClock, SeaPaint, SeaMesh, ElysiumTheme.Sea, QualityService, AssetService's editable meshes.
-- Public: start() -> boolean, stop(), step(dt), stats(), useShips(client), raise(fn?), shine(fn?), at(x, z), below(owner, spots), hearts(owner, list). One step a frame; every ring is worked out in slices.

local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Sea = require(shared:WaitForChild("Sea"))
local SeaClock = require(shared:WaitForChild("SeaClock"))
local SeaSurface = require(shared:WaitForChild("SeaSurface"))
local SeaChurn = require(shared:WaitForChild("SeaChurn"))
local SeaFar = require(shared:WaitForChild("SeaFar"))
local Field = require(shared:WaitForChild("SeaField"))
local SeaLight = require(shared:WaitForChild("SeaLight"))
local SeaClear = require(shared:WaitForChild("SeaClear"))
local QualityService = require(shared:WaitForChild("QualityService"))
local Theme = require(shared:WaitForChild("ElysiumTheme")) :: any
local SeaPaint = require((script.Parent :: any):WaitForChild("SeaPaint"))
local SeaMesh = require((script.Parent :: any):WaitForChild("SeaMesh"))
local SeaCollar = require((script.Parent :: any):WaitForChild("SeaCollar"))
local SeaSpray = require((script.Parent :: any):WaitForChild("SeaSpray"))
local SeaGlint = require((script.Parent :: any):WaitForChild("SeaGlint"))
local SeaPools = require((script.Parent :: any):WaitForChild("SeaPools"))
local SeaCoast = require((script.Parent :: any):WaitForChild("SeaCoast"))
local SeaHeart = require((script.Parent :: any):WaitForChild("SeaHeart"))
local SkySystem = shared:FindFirstChild("SkySystem") and require(shared:WaitForChild("SkySystem")) :: any
local WeatherData = shared:FindFirstChild("WeatherData") and require(shared:WaitForChild("WeatherData")) :: any

local SeaRender = {}
local LOOK, CLEAR = Config.Look, Config.Clear
local REACH = LOOK.Reach
local DARK, FIRE = Config.Dark, Config.Fire
local SUNLESS = Field.Index.sunless
local BOX = 300 -- half the height of a mesh's box; keeps its middle on the part's middle

type Sheet = { mesh: EditableMesh, part: MeshPart, map: { number }, verts: { number }, normals: { number }, colors: { number }, uvs: { number }, uvAt: { Vector2 }, sizes: { number }, ox: number, oz: number, lift: number, tile: number, drop: number, rows: { [number]: Row }, at: { Vector3 } }
type Row = { map: { number }, nIds: { number }, cIds: { number }, nVals: { Vector3 }, cVals: { Color3 }, aVals: { number } }
type Slice = { ring: number, sector: number, a: number, b: number }
-- t0..t1 = the picture on the screen, aim = the moment the next one is worked out for, work = how many of its pieces are done, w0 = when that began
type Ring = { a: number, b: number, period: number, t0: number, t1: number, aim: number, w0: number, work: number, turn: number, parts: { Slice }, skip: { [number]: boolean } }

local folder: Folder?
local surface: any
local sheets: { Sheet } = {}
local foam: Sheet?
local rings: { Ring } = {}
type Flat = { part: Part, tile: SeaFar.Tile }
local flats: { Flat } = {} -- the far sea, fixed in the world
local skirt: { { part: Part, x: number, z: number } } = {} -- the flat pieces that travel with the waves
local flatAt = 0 -- how far the tide has got in the list
local tones: any = nil
local swellLook: Content? = nil
local hours: { any } = {}
local from: { Vector3 }, to: { Vector3 } = {}, {}
local shown: { Vector3 } = {}
local upFrom: { number }, upTo: { number } = {}, {} -- the part of from and to that raise added
local glide = { 1, 1 } -- how far the two finest rings are on their way from the one picture to the next
local pressed: { [number]: Vector3 } = {} -- where a corner under a hull would stand without the hull
local connections: { RBXScriptConnection } = {}
local images: { any } = {}
local lastCost = 0
local ships: any = nil
local wave: ((number, number) -> number)? = nil -- what raise and shine were given; a change of quality builds a new surface
local firelight: ((number, number, number, number, number, number) -> (number, number))? = nil
local neon = false -- true while the sea shines by itself, in the pitch black
local lives: { [any]: { any } } = {} -- who swims below, by owner
local floor: { { part: Part, x: number, z: number } } = {} -- the dark behind the clear water
local shining: { [any]: { any } } = {} -- what has a bright heart below, by owner
local collars: any, spray: any, glints: any, hearts: any, pools: any, coast: any = nil, nil, nil, nil, nil, nil

local function rgb(c: Color3): { number }
	return { c.R, c.G, c.B }
end

local function palette(): any
	local out: any = { foam = rgb(Theme.Sea.foam), sand = rgb(Theme.Sea.sand), light = rgb(Theme.Sea.light), coral = rgb(Theme.Sea.coral), living = { rgb(Theme.Sea.Glow[1]), rgb(Theme.Sea.Glow[2]) } }
	for _, region in Config.Regions do
		local tone = Theme.Sea[region.id]
		out[region.id] = { deep = rgb(tone.deep), mid = rgb(tone.mid), shallow = rgb(tone.shallow), glow = rgb(tone.glow) }
	end
	return out
end

---------------------------------------------------------------- building
local function picture(pixels: buffer): EditableImage?
	local side = math.floor(math.sqrt(buffer.len(pixels) / 4) + 0.5) -- each picture has its own size
	local size = Vector2.new(side, side)
	local image = AssetService:CreateEditableImage({ Size = size })
	if image then
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
		table.insert(images, image)
	end
	return image
end

-- keep(x, z) chooses the triangles by their middle, given in studs from the grid's middle.
-- drop > 0 is for the clear water. The engine draws see-through parts by the distance of their middles, so this one's middle hangs far below:
-- foam, spray and collars come after it. Inside one mesh it keeps our order: far triangles first, so that a near wave covers a far one.
local function sheet(ox: number, oz: number, tile: number, lift: number, drop: number, dress: (MeshPart) -> (), keep: (number, number) -> boolean): Sheet?
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil -- the device's memory for editable meshes is spent
	end
	local s = surface
	local mine: { [number]: number } = {}
	local out: Sheet = { mesh = mesh, part = nil :: any, map = {}, verts = {}, normals = {}, colors = {}, uvs = {}, uvAt = {}, sizes = {}, ox = ox, oz = oz, lift = lift, tile = tile, drop = drop, rows = {}, at = {} }
	local function corner(i: number): number
		local n = mine[i]
		if not n then
			n = #out.map + 1
			mine[i] = n
			out.map[n] = i
			out.verts[n] = mesh:AddVertex(Vector3.new(s.gx[i] - ox, 0, s.gz[i] - oz))
			out.normals[n] = mesh:AddNormal(Vector3.yAxis)
			out.colors[n] = mesh:AddColor(Color3.new(1, 1, 1), 1)
		end
		return n
	end
	-- a corner between two rings has a place in the picture for each of them
	local spots: { [number]: number } = {}
	local function uv(i: number, size: number): number
		local key = i * 16 + size
		local n = spots[key]
		if not n then
			n = #out.uvs + 1
			spots[key] = n
			out.uvAt[n] = Vector2.new(s.gx[i], s.gz[i]) / (tile * 2 ^ size)
			out.sizes[n] = tile * 2 ^ size
			out.uvs[n] = mesh:AddUV(out.uvAt[n])
		end
		return out.uvs[n]
	end
	local function face(a: number, b: number, c: number): number
		local id = mesh:AddTriangle(out.verts[a], out.verts[b], out.verts[c])
		mesh:SetFaceNormals(id, { out.normals[a], out.normals[b], out.normals[c] })
		mesh:SetFaceColors(id, { out.colors[a], out.colors[b], out.colors[c] })
		return id
	end
	local chosen: { { k: number, away: number } } = {}
	for k = 1, #s.tris, 3 do
		local a, b, c = s.tris[k], s.tris[k + 1], s.tris[k + 2]
		local x, z = (s.gx[a] + s.gx[b] + s.gx[c]) / 3, (s.gz[a] + s.gz[b] + s.gz[c]) / 3
		if keep(x, z) then
			table.insert(chosen, { k = k, away = x * x + z * z })
		end
	end
	if drop > 0 then
		table.sort(chosen, function(p, q)
			return if p.away == q.away then p.k < q.k else p.away > q.away
		end)
	end
	for _, one in chosen do
		local a, b, c = s.tris[one.k], s.tris[one.k + 1], s.tris[one.k + 2]
		local id = face(corner(a), corner(b), corner(c))
		-- the finest corner tells which ring the triangle belongs to
		local size = math.max(math.min(s.level[a], s.level[b], s.level[c]) - LOOK.CoarseFrom + 1, 0)
		mesh:SetFaceUVs(id, { uv(a, size), uv(b, size), uv(c, size) })
	end
	if #out.map == 0 then
		mesh:Destroy()
		return nil
	end
	-- two specks far above and below hold the box around the waves
	for _, y in { -BOX - drop, BOX + drop } do
		local v = { mesh:AddVertex(Vector3.new(0, y, 0)), mesh:AddVertex(Vector3.new(0.01, y, 0)), mesh:AddVertex(Vector3.new(0, y, 0.01)) }
		mesh:AddTriangle(v[1], v[2], v[3])
	end
	local fixed, part = SeaMesh.finish(mesh, out)
	if not fixed or not part then
		return nil
	end
	out.mesh = fixed
	part.DoubleSided = true
	part.Material = Enum.Material.SmoothPlastic
	dress(part)
	part.Parent = folder
	out.part = part
	return out
end

local function flat(): Part
	local p = Instance.new("Part")
	p.Name = "Far"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = LOOK.Shine
	p.Size = Vector3.new(LOOK.Tile, LOOK.FarDeep, LOOK.Tile)
	return p
end

-- Long swell and cloud shade on a flat piece, so that the sea goes on moving away to the horizon.
local function flatWithSwell(): Part
	local p = flat()
	if swellLook then
		local texture = Instance.new("Texture")
		texture.Face = Enum.NormalId.Top
		texture.StudsPerTileU, texture.StudsPerTileV = LOOK.SwellTile, LOOK.SwellTile
		texture.ColorMapContent = swellLook
		texture.Parent = p
	end
	return p
end

local function lay(p: Part, tile: SeaFar.Tile, y: number)
	p.CFrame = CFrame.new(tile.x, y - LOOK.FarDeep / 2, tile.z)
end

local function buildFar()
	for _, tile in SeaFar.tiles(tones) do
		local p = flatWithSwell()
		p.Color = Color3.new(tile.r, tile.g, tile.b)
		table.insert(flats, { part = p, tile = tile })
	end
	for _, at in SeaFar.skirt() do
		table.insert(skirt, { part = flatWithSwell(), x = at[1], z = at[2] })
	end
end

-- A flat piece's colour, black where the sea is.
local function farColour(tile: SeaFar.Tile, y: number): Color3
	local r, g, b = SeaFar.colour(tile, y, surface.air, surface.eye)
	local left = surface.left
	return Color3.new(r * left[1], g * left[2], b * left[3])
end

-- The tide in the fixed pieces, a few of them at a time.
local function sinkFar(now: number, share: number)
	for _ = 1, math.min(math.ceil(#flats * share), #flats) do
		flatAt = flatAt % #flats + 1
		local f = flats[flatAt]
		local y = SeaFar.level(f.tile, now) - LOOK.FarStep
		lay(f.part, f.tile, y)
		f.part.Color = farColour(f.tile, y)
	end
end

-- After the waves moved: which fixed pieces make room, and where the travelling ones lie.
local function placeFar(now: number)
	local cx, cz = surface.cx, surface.cz
	for _, f in flats do
		local parent = if SeaFar.under(f.tile, cx, cz) then nil else folder
		if f.part.Parent ~= parent then
			f.part.Parent = parent
		end
	end
	for _, s in skirt do
		local tile = SeaFar.tile(cx + s.x, cz + s.z, tones)
		if tile then
			local y = SeaFar.level(tile, now)
			s.part.Color = farColour(tile, y)
			lay(s.part, tile, y)
		end
		s.part.Parent = if tile then folder else nil
	end
end

---------------------------------------------------------------- moving
-- Hands the surface the light of this moment and the place of the eye.
local function lightUp()
	local eye = workspace.CurrentCamera.CFrame.Position
	local sun = Lighting:GetSunDirection()
	if sun.Y < -0.08 then
		sun = Lighting:GetMoonDirection()
	end
	-- a storm that hangs over one place only (the whirlpool) greys the water as well as the weather of all does
	local here = if WeatherData and WeatherData.regionShare then WeatherData.regionShare(eye.X, eye.Z) else 0
	local grey = math.max(math.clamp((Sea.rough(SeaClock.now()) - 1) / 0.5, 0, 1), here) * Config.Light.Grey
	surface.air = SeaLight.air(hours, Lighting.ClockTime, sun.X, sun.Y, sun.Z, grey)
	surface.air.wet = if WeatherData then math.clamp(WeatherData.current().Rain or 0, 0, 1) else 0
	surface.eye = { eye.X, eye.Y, eye.Z }
	-- under the roof of ash no light falls: the sea is painted black, and only fire and lanterns (shine) show it
	if Config.SunlessOurs then
		local share = math.clamp((Sea.place(eye.X, eye.Z).weights[SUNLESS] - DARK.From) / (DARK.Full - DARK.From), 0, 1)
		local dark = share * share * (3 - 2 * share)
		surface.dark = dark
		for c = 1, 3 do
			surface.left[c] = 1 + (DARK.Left[c] - 1) * dark
		end
		surface.air.road *= 1 - dark
	end
	local side: Vector3? = if SkySystem and SkySystem.rainSide then SkySystem.rainSide() else nil
	if side then
		surface.air.rain, surface.air.rainTone = { side.X, side.Z }, rgb(Theme.Sea.rain)
	end
	surface.night, surface.still = SeaClear.night(Lighting.ClockTime), Sea.level(eye.X, eye.Z, SeaClock.now())
end

local function vectors(into: { Vector3 }, a: number, b: number)
	local X, Y, Z = surface.x, surface.y, surface.z
	for i = a, b do
		into[i] = Vector3.new(X[i], Y[i], Z[i])
	end
	table.move(surface.up, a, b, a, if into == from then upFrom else upTo)
end

-- The dark behind the clear water, in the deep colour of this sea. Under water the divers' own fog takes over.
local function placeFloor(eye: Vector3)
	local dry = eye.Y > surface.still - 2
	local under, left = surface.under, surface.left
	for _, f in floor do
		f.part.CFrame = CFrame.new(surface.cx + f.x, CLEAR.Floor, surface.cz + f.z)
		f.part.Transparency = if dry then 0 else 1
		f.part.Color = Color3.new(under[1] * left[1] * LOOK.StrokeTone, under[2] * left[2] * LOOK.StrokeTone, under[3] * left[3] * LOOK.StrokeTone)
	end
end

-- A painted colour is multiplied by the engine's own light, which is almost nothing in the pitch black. There the sea is Neon: shown exactly as painted.
-- It changes over where the paint is black already; two shares, so that a ship on the border does not switch it to and fro.
local function shineItself()
	local now = surface.dark > (if neon then DARK.Neon[1] else DARK.Neon[2])
	if now == neon then
		return
	end
	neon = now
	local material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	for _, target in sheets do
		target.part.Material = material
	end
	if foam then
		foam.part.Material = material
	end
end

-- which corners of a sheet belong to one ring: looked up once, with room for their values
local function rowOf(target: Sheet, a: number, b: number): Row
	local key = a * 100000 + b
	local row = target.rows[key]
	if not row then
		row = { map = {}, nIds = {}, cIds = {}, nVals = {}, cVals = {}, aVals = {} }
		for n, i in target.map do
			if i >= a and i <= b then
				table.insert(row.map, i)
				table.insert(row.nIds, target.normals[n])
				table.insert(row.cIds, target.colors[n])
			end
		end
		target.rows[key] = row
	end
	return row
end
local function paint(target: Sheet, a: number, b: number, lace: boolean)
	local s = surface
	local row = rowOf(target, a, b)
	local nIds, nVals, cIds, cVals, aVals = row.nIds, row.nVals, row.cIds, row.cVals, row.aVals
	local NX, NY, NZ, R, G, B, A = s.nx, s.ny, s.nz, s.r, s.g, s.b, s.alpha
	local left, L, flare = s.left, FIRE.Light, s.flare
	local lit = s.shine ~= nil or s.dark > 0
	local foamTone, lightTone = Theme.Sea.foam, Theme.Sea.light
	local gain = LOOK.FoamGain * (1 + Config.Light.FoamLift * (if s.air then s.air.grey else 0))
	for k, i in row.map do
		nVals[k] = Vector3.new(NX[i], NY[i], NZ[i])
		if lace then
			local m = s.light[i]
			local c = if m > 0 then foamTone:Lerp(lightTone, m) else foamTone
			if lit then
				local f = flare[i]
				c = Color3.new(math.min(c.R * (left[1] + L[1] * f), 1), math.min(c.G * (left[2] + L[2] * f), 1), math.min(c.B * (left[3] + L[3] * f), 1))
			end
			cVals[k] = c
			aVals[k] = math.clamp((s.foam[i] - LOOK.FoamFrom) * gain, 0, 0.95)
		else
			cVals[k], aVals[k] = Color3.new(R[i], G[i], B[i]), A[i]
		end
	end
	if #row.map > 0 then
		target.mesh:BatchSetValues(nIds, nVals)
		target.mesh:BatchSetValues(cIds, cVals)
		if lace or target.drop > 0 then
			target.mesh:BatchSetValues(cIds, aVals)
		end
	end
end

local function paintAll(a: number, b: number)
	for _, target in sheets do
		paint(target, a, b, false)
	end
	if foam then
		paint(foam, a, b, true)
	end
end

local function put(target: Sheet)
	local values = target.at -- the same list every frame
	local shift = Vector3.new(surface.cx + target.ox, -target.lift - target.drop, surface.cz + target.oz)
	for n, i in target.map do
		values[n] = shown[i] - shift
	end
	target.mesh:BatchSetValues(target.verts, values)
end

-- The pictures lie on the sea, not on the grid: when the grid jumps, their corners move on by as much.
local function slidePicture(target: Sheet)
	local wrap = target.tile * 2 ^ math.max(LOOK.Rings - LOOK.CoarseFrom + 1, 0) -- the largest repeat, a multiple of all others
	local x, z = surface.cx % wrap, surface.cz % wrap
	local values = table.create(#target.uvs)
	for n, at in target.uvAt do
		values[n] = at + Vector2.new(x, z) / target.sizes[n]
	end
	target.mesh:BatchSetValues(target.uvs, values)
end

local function placeParts(now: number)
	for _, target in sheets do
		target.part.CFrame = CFrame.new(surface.cx + target.ox, -target.drop, surface.cz + target.oz)
		slidePicture(target)
	end
	if foam then
		foam.part.CFrame = CFrame.new(surface.cx + foam.ox, 0, surface.cz + foam.oz)
		slidePicture(foam)
	end
	placeFar(now)
end

-- PACE: the sea's work is spread evenly. A slow frame never brings more of it; the waves are then worked out less often and glide further.
local PACE = { Most = 0.0036, Least = 0.0022, Slow = 1 / 53, Fast = 1 / 58, Up = 0.6, Down = 0.04, Top = 2.4, Early = 1.2, Glide = 1.2, Rest = 4 }
local pace, frameTime = 1, 1 / 60
local function begin(ring: Ring, now: number)
	ring.t0, ring.t1 = now, now + ring.period * pace
	ring.aim, ring.w0, ring.work = ring.t1 + ring.period * pace, now, 0
	ring.turn += 1
end

-- Works out and shows every ring at once: at the start and after the sea was hidden.
local function whole(now: number)
	surface:follow(workspace.CurrentCamera.CFrame.X, workspace.CurrentCamera.CFrame.Z)
	placeParts(now)
	for _, ring in rings do
		surface:move(now, ring.a, ring.b)
		surface:slope(ring.a, ring.b)
		vectors(from, ring.a, ring.b)
		vectors(to, ring.a, ring.b)
		paintAll(ring.a, ring.b)
		begin(ring, now)
	end
end

-- The same after a jump (a gate, a way between two places, waking up), a little every frame (sea_jump). The old water stays where it was until then.
local JUMP, SLICE = 100, 0.003 -- studs at once that count as a jump; seconds of work a frame
local catching: thread? = nil
local function catchUp()
	local began = os.clock()
	local function rest()
		if os.clock() - began > SLICE then
			coroutine.yield()
			began = os.clock()
		end
	end
	surface:follow(workspace.CurrentCamera.CFrame.X, workspace.CurrentCamera.CFrame.Z, rest)
	for _, ring in rings do
		for a = ring.a, ring.b, 48 do
			surface:move(SeaClock.now(), a, math.min(a + 47, ring.b))
			rest()
		end
		surface:slope(ring.a, ring.b)
		rest()
		vectors(from, ring.a, ring.b)
		vectors(to, ring.a, ring.b)
		paintAll(ring.a, ring.b)
		rest()
	end
	-- nobody sees the old water any more, so its pieces may move one by one
	for _, target in if foam then { foam, table.unpack(sheets) } else sheets do
		target.part.CFrame = CFrame.new(surface.cx + target.ox, -target.drop, surface.cz + target.oz)
		slidePicture(target)
		rest()
	end
	placeFar(SeaClock.now())
	coroutine.yield()
	local now = SeaClock.now()
	for _, ring in rings do
		begin(ring, now)
	end
end

-- true while the water is still being worked out
local function behind(now: number): boolean
	local at = workspace.CurrentCamera.CFrame.Position
	if not catching then
		local jumped = math.max(math.abs(at.X - surface.cx), math.abs(at.Z - surface.cz)) > JUMP
		if not jumped and folder and folder.Parent == workspace then
			return false
		end
		catching = coroutine.create(catchUp)
	end
	local ok, why = coroutine.resume(catching :: thread)
	if not ok then
		warn("SeaRender: catching up failed:", why)
		whole(now)
	elseif coroutine.status(catching :: thread) ~= "dead" then
		return true
	end
	catching = nil
	if folder then
		folder.Parent = workspace
	end
	return false
end

local PAINTED = { "r", "g", "b", "alpha", "foam", "light", "nx", "ny", "nz", "flare", "up" } -- what a corner shows, carried along when the grid jumps
local function recentre(now: number): boolean
	local cx, cz, cell = surface.cx, surface.cz, surface.cell
	local ids, old = table.clone(surface.ids), {}
	if not surface:follow(workspace.CurrentCamera.CFrame.X, workspace.CurrentCamera.CFrame.Z) then
		return false
	end
	-- corners that stand on the same spot of the sea keep their motion; only new ones are worked out
	for i, id in ids do
		old[id] = i
	end
	local a, b = table.clone(from), table.clone(to)
	local ua, ub = table.clone(upFrom), table.clone(upTo)
	-- the four old corners round a new spot, and how far it lies between them: so much of the work of a jump is saved that nobody feels it
	local function between(i: number): (number?, number, number, number, number, number)
		local px, pz = surface.cx + surface.gx[i], surface.cz + surface.gz[i]
		for l = surface.level[i], LOOK.Rings do
			local c = cell * 2 ^ (l - 1)
			local x0, z0 = math.floor((px - cx) / c) * c + cx, math.floor((pz - cz) / c) * c + cz
			local p, q = old[surface:idAt(x0, z0)], old[surface:idAt(x0 + c, z0)]
			local r, t = old[surface:idAt(x0, z0 + c)], old[surface:idAt(x0 + c, z0 + c)]
			if p and q and r and t and math.min(a[p].Y, a[q].Y, a[r].Y, a[t].Y, b[p].Y, b[q].Y, b[r].Y, b[t].Y) > Config.Shore.Sunk + 5 then
				return p, q, r, t, (px - x0) / c, (pz - z0) / c
			end
		end
		return nil, 0, 0, 0, 0, 0
	end
	local same: { number }, mixed, new = table.create(surface.count, 0), {}, {}
	local nowIds, level, X, Y, Z = surface.ids, surface.level, surface.x, surface.y, surface.z
	for i = 1, surface.count do
		local j = old[nowIds[i]]
		if j and level[j] <= level[i] and a[j] then
			same[i], from[i], to[i], upFrom[i], upTo[i] = j, a[j], b[j], ua[j], ub[j]
		else
			local p, q, r, t, u, v = between(i)
			if p then
				from[i], to[i] = a[p]:Lerp(a[q], u):Lerp(a[r]:Lerp(a[t], u), v), b[p]:Lerp(b[q], u):Lerp(b[r]:Lerp(b[t], u), v)
				local w1, w2, w3, w4 = (1 - u) * (1 - v), u * (1 - v), (1 - u) * v, u * v
				upFrom[i], upTo[i] = ua[p] * w1 + ua[q] * w2 + ua[r] * w3 + ua[t] * w4, ub[p] * w1 + ub[q] * w2 + ub[r] * w3 + ub[t] * w4
				table.insert(mixed, { i, p, q, r, t, w1, w2, w3, w4 })
			else
				table.insert(new, i)
			end
		end
	end
	for _, name in PAINTED do
		local list = surface[name]
		local was_ = table.clone(list)
		for i, j in same do
			if j > 0 then
				list[i] = was_[j]
			end
		end
		for _, m in mixed do
			list[m[1]] = was_[m[2]] * m[6] + was_[m[3]] * m[7] + was_[m[4]] * m[8] + was_[m[5]] * m[9]
		end
	end
	-- the slopes at the edge of a ring also read the corners of its neighbour, which may be worked out later
	for i, at in to do
		X[i], Y[i], Z[i] = at.X, at.Y, at.Z
	end
	for _, i in new do
		surface:move(now, i, i)
		local v = Vector3.new(X[i], Y[i], Z[i])
		from[i], to[i] = v, v
		surface:shade(i, i)
	end
	for _, ring in rings do
		paintAll(ring.a, ring.b)
		ring.work, ring.w0, ring.turn = 0, now, -1 -- the next picture looks after every corner
	end
	placeParts(now)
	return true
end

local function hidden(): boolean
	local player = game:GetService("Players").LocalPlayer
	return workspace.CurrentCamera.CFrame.Z > LOOK.HideZ or (player and player:GetAttribute("InCave") == true)
end

-- The sailing thread's client hands over its list: { x, z, yaw, speed, length, beam, slam, dig, leanX, leanZ } per ship.
-- press(x, z, y) -> y, if she has one, puts the drawn corners near her where her own water needs them, instead of the plain oval under her deck.
-- lean = how much her deck rises per stud towards +X and +Z; without it she counts as level.
function SeaRender.useShips(client: any)
	ships = client
end

-- How much higher the drawn water stands at a rest place close to the camera (the wave a bow pushes up); nil = nobody pushes. Called for some thousand corners a frame: keep it cheap.
function SeaRender.raise(fn: ((number, number) -> number)?)
	wave = fn
	if surface then
		surface.raise = fn
	end
end

-- Firelight on the water: fn(x, y, z, nx, ny, nz) -> water, foam, the strength of a red light (SeaConfig.Fire.Light) on a corner, 0 to about 2.6; nil = no fire anywhere, and nothing is asked.
-- Asked once for every corner whenever its ring is painted (12 times a second at the camera, twice at the rim), so let the strength change slowly.
function SeaRender.shine(fn: ((number, number, number, number, number, number) -> (number, number))?)
	firelight = fn
	if surface then
		surface.shine = fn
		if not fn then
			for i = 1, surface.count do
				surface.flare[i] = 0
			end
		end
	end
end

-- The water as it is drawn this frame over a place, straight between its corners: height (as if no hull pressed it down and nobody raised it), rest place, colour with the dark behind the clear water mixed in.
-- nil outside the two finest rings and while the sea catches up after a jump. The colour still wants the water's own picture over it (its mean tone is LOOK.StrokeTone). Makes no tables: a thousand calls a frame are fine.
function SeaRender.at(x: number, z: number): (number?, number, number, number, number, number)
	local s = surface
	if not s or not shown[1] or catching then
		return nil, 0, 0, 0, 0, 0
	end
	local cx, cz = s.cx, s.cz
	local rx, rz = x - cx, z - cz
	local a: number?, b: number, d: number, wa: number, wb: number = nil, 0, 0, 0, 0
	local y = 0
	for _ = 1, 8 do -- the waves push corners aside: look for the rest place that is drawn here
		a, b, d, wa, wb = s:find(rx, rz)
		if not a then
			return nil, 0, 0, 0, 0, 0
		end
		local p, q, r, wd = pressed[a] or shown[a], pressed[b] or shown[b], pressed[d] or shown[d], 1 - wa - wb
		y = p.Y * wa + q.Y * wb + r.Y * wd
		local ex, ez = x - (p.X * wa + q.X * wb + r.X * wd), z - (p.Z * wa + q.Z * wb + r.Z * wd)
		if ex * ex + ez * ez < 1e-4 then
			break
		end
		rx += ex
		rz += ez
	end
	local i = a :: number
	local wd = 1 - wa - wb
	local ka, kb, kd = glide[s.level[i]], glide[s.level[b]], glide[s.level[d]]
	y -= (upFrom[i] + (upTo[i] - upFrom[i]) * ka) * wa + (upFrom[b] + (upTo[b] - upFrom[b]) * kb) * wb + (upFrom[d] + (upTo[d] - upFrom[d]) * kd) * wd
	local R, G, B, A, under, left = s.r, s.g, s.b, s.alpha, s.under, s.left
	local clear = 1 - (A[i] * wa + A[b] * wb + A[d] * wd)
	return y, rx + cx, rz + cz,
		R[i] * A[i] * wa + R[b] * A[b] * wb + R[d] * A[d] * wd + under[1] * left[1] * clear,
		G[i] * A[i] * wa + G[b] * A[b] * wb + G[d] * A[d] * wd + under[2] * left[2] * clear,
		B[i] * A[i] * wa + B[b] * A[b] * wb + B[d] * A[d] * wd + under[3] * left[3] * clear
end

-- What swims or glows below, seen from afar: { x, y, z, radius, colour, strength, light } each, colour as Color3 or "#RRGGBB".
-- to = { x, z, radius } makes it long, from the one point to the other: a few of these draw the outline of a whole animal.
-- light = true adds its shine to the water; without it the water takes on the colour, for a dark body.
-- Near the camera the water is clear and shows the thing itself. nil takes the owner's list away.
function SeaRender.below(owner: any, spots: { any }?)
	if not spots or #spots == 0 then
		lives[owner] = nil
		return
	end
	local list = table.create(#spots)
	for i, s in spots do
		local colour = if type(s.colour) == "string" then Color3.fromHex(s.colour) else s.colour
		list[i] = { x = s.x, y = s.y, z = s.z, radius = s.radius, colour = rgb(colour), strength = s.strength, light = s.light == true, to = s.to }
	end
	lives[owner] = list
end

-- The bright hearts of small things that shine below (jellyfish, the foot of a coral): { x, y, z, radius, colour: Color3, strength, core } each, core = true for a pale middle.
-- The list stays the owner's: change its numbers as they move, no need to hand it over again. nil takes it away. Nearest first: only SeaConfig.Heart.Count are shown.
function SeaRender.hearts(owner: any, list: { any }?)
	shining[owner] = list
end

local function gather()
	local all = surface.below
	table.clear(all)
	for _, spots in lives do
		for _, s in spots do
			if #all < CLEAR.Spots then
				table.insert(all, s)
			end
		end
	end
end

-- No wave may stand on a deck: inside a ship the water stays under the boards. The hull hides the rest.
local function emptyHulls(now: number)
	table.clear(pressed)
	local wakes = ships and ships.Wakes
	if not wakes then
		return
	end
	local last = rings[math.min(2, #rings)].b
	for _, ship in wakes do
		local dx, dz = ship.x - surface.cx, ship.z - surface.cz
		if dx * dx + dz * dz < 160000 then
			local top = Sea.height(ship.x, ship.z, now) + ship.beam * LOOK.DeckShare
			local leanX, leanZ = ship.leanX or 0, ship.leanZ or 0
			local ax, az = -math.sin(ship.yaw), -math.cos(ship.yaw) -- the bow looks along -Z
			local long, wide = ship.length * 0.46, ship.beam * 0.5
			local press, near = ship.press, (ship.length * 0.5 + LOOK.PressFrom) ^ 2
			for i = 1, last do
				local v = shown[i]
				if press then
					if (v.X - ship.x) ^ 2 + (v.Z - ship.z) ^ 2 < near then
						local y = press(v.X, v.Z, v.Y)
						if y ~= v.Y then
							pressed[i] = pressed[i] or v
							shown[i] = Vector3.new(v.X, y, v.Z)
						end
					end
					continue
				end
				local px, pz = v.X - ship.x, v.Z - ship.z
				local deck = top + px * leanX + pz * leanZ
				if v.Y > deck then
					local along = (px * ax + pz * az) / long
					local side = (px * az - pz * ax) / wide
					if along * along * along * along + side * side < 1 then
						pressed[i] = pressed[i] or v
						shown[i] = Vector3.new(v.X, deck, v.Z)
					end
				end
			end
		end
	end
end

-- The waves only move as often as they can be seen: every frame at the shore, 15 times a second further off, not at all deep inland (sea_rest).
local REST = { Asleep = 1400, Far = 450, FarStep = 1 / 15, Look = 0.5, Mouth = 60 } -- studs to the nearest sea, studs, seconds, seconds between looks
local nearest, looked, owed = 0, 0, 0
local function lookForSea()
	if os.clock() - looked < REST.Look then return end
	looked = os.clock()
	local at, best, cell = workspace.CurrentCamera.CFrame.Position, math.huge, REST.Asleep / 8
	for i = -8, 8 do
		for j = -8, 8 do
			if Field.shore(at.X + i * cell, at.Z + j * cell) > 0 then best = math.min(best, math.sqrt(i * i + j * j) * cell) end
		end
	end
	-- deep inside a mine the sea can only be a strip beyond a way out: the slower pace is enough
	local cave = game:GetService("Players").LocalPlayer:GetAttribute("InCave")
	local mines = cave and workspace:FindFirstChild("Mines")
	local mine = mines and mines:FindFirstChild(cave :: string)
	local mouth = mine and mine:GetAttribute("Origin")
	if typeof(mouth) == "CFrame" and (mouth.Position - at).Magnitude > REST.Mouth then best = math.max(best, REST.Far + 1) end
	nearest = best
end

-- The places under the grid's next stand, a little every frame before it gets there.
local AHEAD = { Seconds = 1.1, Slice = 0.0012 }
local was: Vector3? = nil
local going, aheadX, aheadZ, preparing = Vector3.zero, math.huge, math.huge, nil :: thread?
local function lookAhead(dt: number)
	local at = workspace.CurrentCamera.CFrame.Position
	if was and dt > 0 then
		local v = (at - was) / dt
		going = if v.Magnitude < 400 then going:Lerp(v, math.min(dt * 3, 1)) else Vector3.zero
	end
	was = at
	if preparing then
		local stop = os.clock() + AHEAD.Slice
		local ok, why = coroutine.resume(preparing :: thread, stop)
		if not ok then
			warn("SeaRender: looking ahead failed:", why)
		end
		if not ok or coroutine.status(preparing :: thread) == "dead" then
			preparing = nil
		end
		return
	end
	local next_ = at + going * AHEAD.Seconds
	local step = surface.step
	local nx, nz = math.floor(next_.X / step + 0.5) * step, math.floor(next_.Z / step + 0.5) * step
	if (nx ~= surface.cx or nz ~= surface.cz) and (nx ~= aheadX or nz ~= aheadZ) then
		aheadX, aheadZ = nx, nz
		local mine = surface
		preparing = coroutine.create(function(stop: number)
			mine:ahead(nx, nz, function()
				if os.clock() > stop then
					stop = coroutine.yield()
				end
			end)
		end)
	end
end

function SeaRender.step(dt: number)
	if not surface or not folder then
		return
	end
	if hidden() then
		folder.Parent, catching = nil, nil
		return
	end
	local clock = os.clock()
	local now = SeaClock.now()
	frameTime += (math.min(dt, 0.1) - frameTime) * 0.06
	if frameTime > PACE.Slow then
		pace = math.min(pace + dt * PACE.Up, PACE.Top)
	elseif frameTime < PACE.Fast then
		pace = math.max(pace - dt * PACE.Down, 1)
	end
	lookForSea()
	if coast then
		coast:step(dt, workspace.CurrentCamera.CFrame.Position) -- before the rests below: it has to clear away on land too
	end
	owed += dt
	if nearest > REST.Asleep then
		if folder.Parent ~= workspace then folder.Parent = workspace end
		lightUp()
		sinkFar(now, dt / LOOK.FarTurn)
		return
	elseif nearest > REST.Far and owed < REST.FarStep and not catching then
		return
	end
	dt, owed = math.min(owed, 0.1), 0
	lightUp()
	gather()
	if behind(now) then
		return
	end
	shineItself()
	lookAhead(dt)
	local jumped = recentre(now)
	placeFloor(workspace.CurrentCamera.CFrame.Position)
	surface.ships = if ships then ships.Wakes else nil
	surface.churn:step(now, surface.ships)
	local look = workspace.CurrentCamera.CFrame.LookVector
	local heading = math.atan2(look.X, -look.Z) / (2 * math.pi) * 8
	local port = workspace.CurrentCamera.ViewportSize
	local wide = math.atan(math.tan(math.rad(workspace.CurrentCamera.FieldOfView / 2)) * port.X / math.max(port.Y, 1)) / (2 * math.pi) * 8 + 0.9
	local level = math.abs(look.Y) < 0.6 -- looking steeply down one sees the water all round
	local until_ = os.clock() + (if jumped then 0 elseif frameTime > PACE.Slow then PACE.Least else PACE.Most)
	for l, ring in rings do
		local parts = ring.parts
		local units = #parts * 2
		local due = math.ceil(units * (now - ring.w0) / math.max(ring.t1 - ring.w0, ring.period * 0.6) * PACE.Early)
		while ring.work < math.min(due, units) and os.clock() < until_ do
			local n = ring.work
			ring.work += 1
			local part = parts[n % #parts + 1]
			if n < #parts then
				local away = math.abs((part.sector - heading + 4) % 8 - 4)
				-- what lies behind the eye is only looked after now and then
				ring.skip[n + 1] = ring.turn >= 0 and level and away > wide and (ring.turn + part.sector) % PACE.Rest ~= 0
				if not ring.skip[n + 1] then
					surface:move(ring.aim, part.a, part.b)
				end
			elseif not ring.skip[n % #parts + 1] then
				surface:slope(part.a, part.b)
				paintAll(part.a, part.b)
			end
		end
		if now >= ring.t1 and ring.work >= units then
			local k = math.clamp((now - ring.t0) / (ring.t1 - ring.t0), 0, PACE.Glide)
			for i = ring.a, ring.b do
				from[i] = from[i]:Lerp(to[i], k)
				upFrom[i] += (upTo[i] - upFrom[i]) * k
			end
			for n, part in parts do
				if not ring.skip[n] then
					vectors(to, part.a, part.b)
				end
			end
			local period = ring.period * pace
			ring.t0, ring.t1 = now, math.max(ring.aim, now + period * 0.6)
			ring.aim, ring.w0, ring.work = ring.t1 + period, now, 0
			ring.turn += 1
		end
		local k = math.clamp((now - ring.t0) / (ring.t1 - ring.t0), 0, PACE.Glide)
		glide[l] = k
		for i = ring.a, ring.b do
			shown[i] = from[i]:Lerp(to[i], k)
		end
	end
	emptyHulls(now)
	for _, target in sheets do
		put(target)
	end
	if foam then
		put(foam)
	end
	local eye = workspace.CurrentCamera.CFrame.Position
	if collars then
		collars:step(now, dt, eye, surface.ships)
	end
	if spray then
		spray:step(dt, surface, eye, now)
	end
	if glints then
		glints:step(dt, surface, eye, now)
	end
	if hearts then
		hearts:step(surface, eye, shining, now)
	end
	if pools then
		pools:step(dt, surface, eye, now)
	end
	sinkFar(now, dt / LOOK.FarTurn)
	lastCost += (os.clock() - clock - lastCost) * 0.05
end

---------------------------------------------------------------- start and stop
local function clear()
	if collars then
		collars:destroy()
	end
	if spray then
		spray:destroy()
	end
	if glints then
		glints:destroy()
	end
	if hearts then
		hearts:destroy()
	end
	if pools then
		pools:destroy()
	end
	if coast then
		coast:destroy()
	end
	collars, spray, glints, hearts, pools, coast = nil, nil, nil, nil, nil, nil
	catching, preparing, aheadX, aheadZ = nil, nil, math.huge, math.huge
	for _, target in sheets do
		target.part:Destroy()
		target.mesh:Destroy()
	end
	if foam then
		foam.part:Destroy()
		foam.mesh:Destroy()
		foam = nil
	end
	for _, f in flats do
		f.part:Destroy()
	end
	for _, s in skirt do
		s.part:Destroy()
	end
	for _, f in floor do
		f.part:Destroy()
	end
	table.clear(floor)
	table.clear(sheets)
	table.clear(flats)
	table.clear(skirt)
	flatAt = 0
	table.clear(rings)
	surface, neon = nil, false
end

local strokes: EditableImage?, laceLook: Content?, glowLook: Content?
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

local function build(level: number): boolean
	clear()
	local n = LOOK.Cells[level]
	tones = tones or palette()
	if #hours == 0 then
		for _, h in Theme.Sea.Sky do
			table.insert(hours, { hour = h.hour, toward = rgb(h.toward), away = rgb(h.away), high = rgb(h.high), sun = rgb(h.sun), road = h.road })
		end
	end
	surface = SeaSurface.new({ n = n, cell = REACH / 2 ^ (LOOK.Rings - 1) / (n / 2), levels = LOOK.Rings }, tones)
	surface.churn, surface.raise, surface.shine = SeaChurn.new(), wave, firelight
	surface.ground = function(x: number, z: number): number?
		local hit = workspace:Raycast(Vector3.new(x, 30, z), Vector3.new(0, -90, 0), rays)
		return hit and hit.Position.Y
	end
	for i = 1, LOOK.Rings do
		rings[i] = { a = surface.first[i], b = surface.first[i + 1] - 1, period = 1 / LOOK.Rate[level][i], t0 = 0, t1 = 1, aim = 2, w0 = 0, work = 0, turn = i, parts = {}, skip = {} }
	end
	for _, part in surface.parts do
		table.insert(rings[part.ring].parts, part)
	end
	local window = REACH / 2 ^ (LOOK.Rings - CLEAR.Rings[level])
	surface.window = window
	local function water(part: MeshPart)
		part.Name = "Water"
		part.Reflectance = LOOK.Shine
		if strokes then
			part.TextureContent = Content.fromObject(strokes)
		end
	end
	local function inside(x: number, z: number): boolean
		return math.max(math.abs(x), math.abs(z)) < window
	end
	local near = sheet(0, 0, LOOK.StrokeTile, 0, CLEAR.Drop, function(part)
		water(part)
		part.Name = "ClearWater"
		part.Transparency = LOOK.FoamClear
	end, inside)
	if not near then
		clear()
		return false
	end
	table.insert(sheets, near)
	for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local made = sheet(q[1] * REACH / 2, q[2] * REACH / 2, LOOK.StrokeTile, 0, 0, water, function(x, z)
			return x * q[1] > 0 and z * q[2] > 0 and not inside(x, z)
		end)
		if not made then
			clear()
			return false
		end
		table.insert(sheets, made)
		local dark = flat()
		dark.Name, dark.Reflectance, dark.Size = "Deep", 0, Vector3.new(REACH, 1, REACH)
		dark.Parent = folder
		table.insert(floor, { part = dark, x = q[1] * REACH / 2, z = q[2] * REACH / 2 })
	end
	if laceLook then
		local half = REACH / 2 ^ (LOOK.Rings - LOOK.Foam[level])
		foam = sheet(0, 0, LOOK.LaceTile, 0.12, 0, function(part)
			part.Name = "Foam"
			part.TextureContent = laceLook
			part.Transparency = LOOK.FoamClear
		end, function(x, z)
			return math.max(math.abs(x), math.abs(z)) < half
		end)
	end
	if laceLook and folder then
		collars = SeaCollar.new(folder, laceLook, level)
	end
	if folder then
		spray = SeaSpray.new(folder, level)
		glints = SeaGlint.new(folder, level)
		hearts = glowLook and SeaHeart.new(folder, glowLook, level)
		pools = SeaPools.new(folder, tones, rays)
		coast = SeaCoast.new(folder, level)
	end
	lightUp()
	buildFar()
	sinkFar(SeaClock.now(), 1)
	whole(SeaClock.now())
	return true
end

function SeaRender.start(): boolean
	if folder then
		return true
	end
	SeaClock.start()
	folder = Instance.new("Folder")
	folder.Name = "ClientSea"
	folder.Parent = workspace
	rays.FilterDescendantsInstances = { folder }
	strokes = picture(SeaPaint.ripples(LOOK.Texture, 11, LOOK.StrokeTone, LOOK.StrokeDepth))
	-- A SurfaceAppearance would ignore the corners' colour and alpha; a plain texture is multiplied by both.
	local lace = picture(SeaPaint.lace(LOOK.Texture, 23))
	laceLook = lace and Content.fromObject(lace)
	local swell = picture(SeaPaint.swell(LOOK.Swell, 37, LOOK.SwellDark))
	swellLook = swell and Content.fromObject(swell)
	local glow = picture(SeaPaint.glow(Config.Heart.Texture))
	glowLook = glow and Content.fromObject(glow)
	if not build(QualityService.GetLevel()) then
		SeaRender.stop()
		return false
	end
	table.insert(connections, QualityService.OnChanged(function(level)
		build(level)
	end))
	return true
end

function SeaRender.stop()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	clear()
	for _, image in images do
		image:Destroy()
	end
	table.clear(images)
	if folder then
		folder:Destroy()
		folder = nil
	end
	strokes, laceLook, swellLook, glowLook = nil, nil, nil, nil
end

function SeaRender.stats(): { [string]: number }
	return { ms = lastCost * 1000, corners = if surface then surface.count else 0, triangles = if surface then #surface.tris / 3 else 0, pace = pace, sheets = #sheets, tiles = #flats + #skirt }
end

return SeaRender
]=] },
{ place = "StarterPlayerScripts", name = "SeaClient", class = "LocalScript", old = 189592932, source = [=[
--!strict
-- Purpose: starts the drawn sea, swimming and the tide's warning on this client.
-- Dependencies: SeaRender, SeaSwim, Sea, ElysiumUI (toast), the server's SeaTurns attribute. Installed as StarterPlayerScripts.SeaClient.
-- Public: none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local here = script.Parent :: any
local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Sea = require(shared:WaitForChild("Sea"))
local SeaClock = require(shared:WaitForChild("SeaClock"))
local SeaRender = require(here:WaitForChild("SeaRender"))
local SeaSwim = require(here:WaitForChild("SeaSwim"))
local UI = require(shared:WaitForChild("ElysiumUI")) :: any

SeaClock.start()
SeaSwim.start()
if not SeaRender.start() then
	warn("SeaClient: this device cannot draw the moving sea")
end
-- ships leave wakes and keep their decks dry, once the sailing system is in the place
local function board(ships: Instance)
	SeaRender.useShips((require :: any)(ships:WaitForChild("ShipClient")))
end
local ships = ReplicatedStorage:FindFirstChild("Ships")
if ships then
	task.spawn(board, ships)
end
RunService:BindToRenderStep("ElysiumSea", Enum.RenderPriority.Camera.Value + 1, function(dt)
	SeaRender.step(dt)
	SeaSwim.step(dt)
end)

-- Only those who stand on the bared reef are told; everybody else hears nothing.
local function warnReef()
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local ends = ReplicatedStorage:GetAttribute("SeaTurns")
	if not root or not root:IsA("BasePart") or type(ends) ~= "number" then
		return
	end
	local p = root.Position
	local left = math.floor(ends - SeaClock.now() + 0.5)
	if left > 0 and Sea.shore(p.X, p.Z) > Config.Bared.From and p.Y < Config.Bared.Below + 4 then
		UI.toast("SeaTurns", "The sea is coming back", ("The water turns in %d seconds. Make for the green land."):format(left), "warn")
	end
end
ReplicatedStorage:GetAttributeChangedSignal("SeaTurns"):Connect(warnReef)
]=] },
}
local LANDMARKS = { "rib1__bone", "rib2__bone", "rib3__bone", "vert__bone", "hall__army_stone", "hall__slate", "hall__plain", "titan__bone", "titan__plain", "skull__bone", "skull__plain" }
-- Shared by update_sea_playtest.lua and its undo (pasted in by build.py). UNDO is set by build.py.
-- Replaces only the sea's own scripts; SeaSwim (the diving thread's) and everybody else's scripts stay as they are.
local SP = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local PLACES = { ReplicatedStorage = game:GetService("ReplicatedStorage"), ServerScriptService = game:GetService("ServerScriptService"), StarterPlayerScripts = SP }
local STORE = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local KEEP, MARKS, TAG = "SeaBefore_1jan", "CoastLandmarks", "CoastLandmark"
local log = {}

local function plain(text)
	return (string.gsub(string.gsub(text, "\r\n", "\n"), "%s+$", ""))
end
local function sum(text)
	text = plain(text)
	local n = #text
	for i = 1, #text do
		n = (n * 31 + string.byte(text, i)) % 1000000007
	end
	return n
end

if UNDO then
	local kept = STORE:FindFirstChild(KEEP)
	assert(kept, "Nothing was changed: there is no " .. KEEP .. " in ServerStorage.")
	for _, m in MODULES do
		local now, old = PLACES[m.place]:FindFirstChild(m.name), kept:FindFirstChild(m.name)
		if old then
			if now then
				now:Destroy()
			end
			old.Parent = PLACES[m.place]
			if old:IsA("BaseScript") then
				old.Enabled = true
			end
		elseif now and now:GetAttribute("ElysiumSea") then
			now:Destroy()
		end
	end
	kept:Destroy()
	local marks = PLACES.ReplicatedStorage:FindFirstChild(MARKS)
	if marks then
		marks:Destroy()
	end
	for _, part in CollectionService:GetTagged(TAG) do
		part:SetAttribute("Landmark", nil)
		part:RemoveTag(TAG)
	end
	table.insert(log, "the sea is as it was before")
else
	-- 1. every script must be the one this update was made from, or already the new one
	local strange, todo = {}, {}
	for _, m in MODULES do
		local s = PLACES[m.place]:FindFirstChild(m.name)
		if not s then
			table.insert(todo, m)
			if m.old then
				table.insert(strange, m.name .. " is missing")
			end
		elseif plain(s.Source) ~= plain(m.source) then
			table.insert(todo, m)
			if not m.old or sum(s.Source) ~= m.old then
				table.insert(strange, m.name .. " was changed by somebody")
			end
		end
	end
	if #strange > 0 then
		error("Nothing was changed. Take these into the sea's own version first:\n" .. table.concat(strange, "\n"))
	end
	-- 2. the old ones go to ServerStorage, switched off
	local kept = STORE:FindFirstChild(KEEP) or Instance.new("Folder")
	kept.Name, kept.Parent = KEEP, STORE
	for _, m in todo do
		local old = PLACES[m.place]:FindFirstChild(m.name)
		if old then
			if old:IsA("BaseScript") then
				old.Enabled = false
			end
			old.Parent = kept
		end
		local s = Instance.new(m.class)
		s.Name, s.Source = m.name, m.source
		s:SetAttribute("ElysiumSea", true)
		s.Parent = PLACES[m.place]
	end
	table.insert(log, #todo .. " sea scripts are new, the old ones lie in ServerStorage." .. KEEP)
	-- 3. copies of Siren's End's great bones, for when the real ones are let go
	local marks = PLACES.ReplicatedStorage:FindFirstChild(MARKS) or Instance.new("Folder")
	marks.Name, marks.Parent = MARKS, PLACES.ReplicatedStorage
	marks:ClearAllChildren()
	local map = workspace:FindFirstChild("ElysiumMap")
	local town = map and map:FindFirstChild("SirensEndNew")
	local n = 0
	for _, part in if town then town:GetDescendants() else {} do
		if part:IsA("MeshPart") then
			for _, name in LANDMARKS do
				if part.Name == name then
					n += 1
					part:SetAttribute("Landmark", n)
					local copy = part:Clone()
					copy:ClearAllChildren()
					local skin = part:FindFirstChildOfClass("SurfaceAppearance")
					if skin then
						skin:Clone().Parent = copy
					end
					copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery, copy.CastShadow = true, false, false, false, false
					copy.Parent = marks
					part:AddTag(TAG)
					break
				end
			end
		end
	end
	table.insert(log, n .. " landmarks of Siren's End copied")
end
print("[ElysiumSea]\n" .. table.concat(log, "\n"))
return table.concat(log, "\n")

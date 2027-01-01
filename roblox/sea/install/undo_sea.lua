-- Built by roblox/sea/install/build.py. Takes the sea out again.
-- Command bar, Edit mode, on a COPY of the place. Safe to run twice.
local UNDO = true
local MODULES = {
{ place = "ReplicatedStorage", name = "SeaConfig", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaBedData", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaShoreData", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaPoolData", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaField", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaWhirl", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaBeast", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "Sea", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaStrokes", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaClock", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaFloat", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaLight", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaClear", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaFar", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaChurn", class = "ModuleScript", source = [=[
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
{ place = "ReplicatedStorage", name = "SeaSurface", class = "ModuleScript", source = [=[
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
{ place = "ServerScriptService", name = "SeaService", class = "ModuleScript", source = [=[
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
{ place = "ServerScriptService", name = "SeaFinds", class = "ModuleScript", source = [=[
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
{ place = "ServerScriptService", name = "SeaServer", class = "Script", source = [=[
--!strict
-- Purpose: starts the sea on the server and answers the F2 menu.
-- Dependencies: SeaService, SeaFinds. Installed as ServerScriptService.SeaServer.
-- Public: ServerStorage.SeaAdmin (BindableFunction): op, player, argument -> ok, message.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local SeaService = require(here:WaitForChild("SeaService"))
local SeaFinds = require(here:WaitForChild("SeaFinds"))
local SeaClock = require((ReplicatedStorage :: any):WaitForChild("SeaClock"))
local Config = require((ReplicatedStorage :: any):WaitForChild("SeaConfig"))

SeaFinds.start()
SeaService.start()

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
{ place = "StarterPlayerScripts", name = "SeaPaint", class = "ModuleScript", source = [=[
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
{ place = "StarterPlayerScripts", name = "SeaMesh", class = "ModuleScript", source = [=[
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
{ place = "StarterPlayerScripts", name = "SeaCollar", class = "ModuleScript", source = [=[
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
{ place = "StarterPlayerScripts", name = "SeaSpray", class = "ModuleScript", source = [=[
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
{ place = "StarterPlayerScripts", name = "SeaGlint", class = "ModuleScript", source = [=[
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
{ place = "StarterPlayerScripts", name = "SeaPools", class = "ModuleScript", source = [=[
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
{ place = "StarterPlayerScripts", name = "SeaHeart", class = "ModuleScript", source = [=[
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
{ place = "StarterPlayerScripts", name = "SeaRender", class = "ModuleScript", source = [=[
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
local collars: any, spray: any, glints: any, hearts: any, pools: any = nil, nil, nil, nil, nil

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
	collars, spray, glints, hearts, pools = nil, nil, nil, nil, nil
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
{ place = "StarterPlayerScripts", name = "SeaSwim", class = "ModuleScript", source = [=[
--!strict
-- Purpose: lets your own character swim in the waves, be carried by the current, and see the sea from below.
-- Dependencies: Sea, SeaClock, SeaConfig, ElysiumTheme.Sea. The character's owner moves it, as Roblox does for walking.
-- Public: start(), step(dt), isSwimming() -> boolean. Character attribute "SeaSwim" is true while afloat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local shared = ReplicatedStorage :: any
local Sea = require(shared:WaitForChild("Sea"))
local SeaClock = require(shared:WaitForChild("SeaClock"))
local Config = require(shared:WaitForChild("SeaConfig"))
local Theme = require(shared:WaitForChild("ElysiumTheme")) :: any
local SWIM = Config.Swim

local SeaSwim = {}

local player = Players.LocalPlayer
local swimming = false
local move: LinearVelocity?, hold: Attachment?
local tint: ColorCorrectionEffect?

local OFF = { Enum.HumanoidStateType.Freefall, Enum.HumanoidStateType.Running, Enum.HumanoidStateType.GettingUp, Enum.HumanoidStateType.Landed, Enum.HumanoidStateType.Jumping }

local function set(human: Humanoid, root: BasePart, on: boolean)
	if on == swimming then
		return
	end
	swimming = on
	for _, state in OFF do
		human:SetStateEnabled(state, not on)
	end
	if on then
		human:ChangeState(Enum.HumanoidStateType.Swimming)
		local at = Instance.new("Attachment")
		at.Name = "SeaSwim"
		at.Parent = root
		local force = Instance.new("LinearVelocity")
		force.Name = "SeaSwim"
		force.Attachment0 = at
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.MaxForce = root.AssemblyMass * workspace.Gravity * 3
		force.Parent = root
		move, hold = force, at
	else
		if move then
			move:Destroy()
		end
		if hold then
			hold:Destroy()
		end
		move, hold = nil, nil
		human:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	if human.Parent then
		human.Parent:SetAttribute("SeaSwim", on)
	end
end

local function under(depth: number)
	if depth <= 0 then
		if tint then
			tint:Destroy()
			tint = nil
		end
		return
	end
	if not tint then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "SeaUnder"
		made.Parent = Lighting
		tint = made
	end
	local k = math.clamp(0.4 + depth / 40, 0, 1)
	tint.TintColor = Color3.new(1, 1, 1):Lerp(Theme.Sea.Under.Tint, k)
	tint.Saturation = -SWIM.Tint * k
	tint.Brightness = -0.12 * k
end

function SeaSwim.isSwimming(): boolean
	return swimming
end

function SeaSwim.step(_: number)
	local now = SeaClock.now()
	local eye = workspace.CurrentCamera.CFrame.Position
	under(if Sea.covers(eye.X, eye.Z) and eye.Y < Config.Look.Reach then Sea.height(eye.X, eye.Z, now) - eye.Y else 0)

	local char = player.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	local root = human and human.RootPart
	if not human or not root or human.Health <= 0 or human.Sit or root.Anchored then
		if human and root and swimming then
			set(human, root, false)
		end
		return
	end
	local p = root.Position
	if not Sea.covers(p.X, p.Z) then
		set(human, root, false)
		return
	end
	local y = Sea.height(p.X, p.Z, now)
	local feet = p.Y - root.Size.Y / 2 - human.HipHeight
	local deep = y - feet
	set(human, root, if swimming then deep > SWIM.Leave else deep > SWIM.Enter)
	local force = move
	if not swimming or not force then
		return
	end
	if human:GetState() ~= Enum.HumanoidStateType.Swimming then
		human:ChangeState(Enum.HumanoidStateType.Swimming)
	end
	local cx, cz = Sea.current(p.X, p.Z, now)
	local want = human.MoveDirection * SWIM.Speed
	-- look down and swim forward to dive; let go, or press jump, and the sea lifts you
	local look = workspace.CurrentCamera.CFrame.LookVector
	local forward = human.MoveDirection:Dot(Vector3.new(look.X, 0, look.Z))
	local rise = (y - SWIM.Float - p.Y) * SWIM.Pull
	local up = math.clamp(rise, -SWIM.Dive, SWIM.Dive * 1.6)
	if forward > 0.3 and look.Y < -0.35 then
		up = look.Y * SWIM.Dive
	elseif p.Y < y - 5 and not UserInputService:IsKeyDown(Enum.KeyCode.Space) and human.MoveDirection.Magnitude > 0.1 then
		up = math.max(look.Y, 0) * SWIM.Dive
	end
	force.VectorVelocity = Vector3.new(want.X + cx * SWIM.Drag, up, want.Z + cz * SWIM.Drag)
end

function SeaSwim.start()
	player.CharacterAdded:Connect(function()
		swimming, move, hold = false, nil, nil
	end)
end

return SeaSwim
]=] },
{ place = "StarterPlayerScripts", name = "SeaClient", class = "LocalScript", source = [=[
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
local PATCHES = {
{ place = "ServerScriptService", name = "AdminServer", label = "F2 menu, server side", how = "before", find = [=[
local lastCall = {}]=], put = [=[
-- [ElysiumSea] tide, finds, disturbances and beaches go through the sea's own service
handlers.Sea = function(player, op, arg)
	local hook = ServerStorage:FindFirstChild("SeaAdmin")
	if not hook then return { ok = false, msg = "The sea is not installed." } end
	local ok, msg = hook:Invoke(op, player, arg)
	return { ok = ok, msg = msg }
end

]=] },
{ place = "StarterPlayerScripts", name = "AdminClient", label = "F2 menu, rows", how = "after", find = [=[
	row(tl, "Loot bag", nil,]=], put = [=[
	-- [ElysiumSea] the tide, what the sea leaves behind, disturbances and the tidal beaches
	do
		local function seaRow(order, title, caption, op, picks)
			local buttons = {}
			for _, p in ipairs(picks) do
				table.insert(buttons, { text = p[2], width = p[3] or 80, onClick = function() call("Sea", op, p[1]) end })
			end
			row(tl, title, nil, caption, buttons, order)
		end
		seaRow(60, "Tide", "SETS THE HOUR, THE SEA FOLLOWS", "tide", { { "low", "Low" }, { "flood", "Rising" }, { "high", "High" }, { "ebb", "Falling" } })
		local seaConfig = game:GetService("ReplicatedStorage"):FindFirstChild("SeaConfig")
		local sea = seaConfig and require(seaConfig)
		if sea then
			local order = 61
			for _, kind in ipairs(sea.Finds.Kinds) do
				seaRow(order, "Sea find: " .. kind.name, "LIES ON THE GROUND AHEAD OF YOU", "find", { { kind.id, "Spawn" } })
				order += 1
			end
			for _, beach in ipairs(sea.Beaches) do
				seaRow(order, "Beach: " .. beach.name, "TAKES YOU THERE", "beach", { { beach.id, "Go" } })
				order += 1
			end
			seaRow(order, "Stir the sea", "500 STUDS AHEAD OF YOU, 40 SECONDS", "disturb", { { "swell", "Swell" }, { "hollow", "Whirl" }, { "hush", "Hush" } })
		end
	end
]=] },
{ place = "ReplicatedStorage", name = "ItemData", label = "coral and pearl", how = "after", find = [=[
local Items = {]=], put = [=[
	-- [ElysiumSea] what the sea leaves on the reef at low water
	SeaCoral = {
		name = "Reef Coral", kind = "material", rarity = "common", stack = 20,
		icon = "roll", weight = 0.4, iconColor = Color3.fromHex("#c98f86"),
		caption = "Material",
		desc = "A rose-grey branch, broken off by the last big wave. It was alive this morning.",
	},
	SeaPearl = {
		name = "Tide Pearl", kind = "material", rarity = "rare", stack = 10,
		icon = "coin", weight = 0.1, iconColor = Color3.fromHex("#f0eae0"),
		caption = "Material",
		desc = "Clams close on whatever hurts them and make it smooth. Sailors of Siren's End throw every tenth one back.",
	},
]=] },
{ place = "ReplicatedStorage", name = "WaterSystem", label = "no wading shelf in the open sea", how = "before", find = [=[
	local S = Q.Spacing
	local key = floor(p.X / S + 0.5)]=], put = [=[
	if seaCovers(p.X, p.Z) then -- [ElysiumSea] the new sea carries its own swimmers
		if shelf then
			shelf.Parent = nil
		end
		return
	end
]=] },
{ place = "ReplicatedStorage", name = "WaterSystem", label = "asks the new sea", how = "before", find = [=[
local shelf
local function updateWading]=], put = [=[
local function seaCovers(x, z) -- [ElysiumSea] open sea: rivers, falls and the Sunless Sea stay with this module
	local sea = game:GetService("ReplicatedStorage"):FindFirstChild("Sea")
	return sea ~= nil and require(sea).covers(x, z)
end
]=] },
{ place = "ReplicatedStorage", name = "HorseGait", label = "legs paddle in the sea", how = "after", find = [=[
	local pos = root.Position - Vector3.new(0, 0.6 * size, 0)]=], put = [=[
	if SeaFloat.wet(pos) then return true end -- [ElysiumSea]
]=] },
{ place = "ReplicatedStorage", name = "HorseGait", label = "asks the new sea", how = "before", find = [=[
local function inWater(root, size)]=], put = [=[
local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]
]=] },
{ place = "StarterPlayerScripts", name = "MountClient", label = "horses float", how = "after", find = [=[
	local ws = ride.speed]=], put = [=[
	SeaFloat.horse(hh, hroot) -- [ElysiumSea] lifts the horse in deep water; it then swims at the pace below
]=] },
{ place = "StarterPlayerScripts", name = "MountClient", label = "asks the new sea", how = "before", find = [=[
local function steer(]=], put = [=[
local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]
]=] },
{ place = "ServerScriptService", name = "CraftWorld", label = "nothing grows under the high-water line", how = "after", find = [=[
	if hit.Material == Enum.Material.Water then return nil end]=], put = [=[
	if SeaFloat.drowned(hit.Position) then return nil end -- [ElysiumSea]
]=] },
{ place = "ServerScriptService", name = "CraftWorld", label = "asks the new sea", how = "before", find = [=[
local function dropTo(x, z, fromY)]=], put = [=[
local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]
]=] },
{ place = "ServerScriptService", name = "HuntingService", label = "no game under the high-water line", how = "after", find = [=[
	if hit.Material == Enum.Material.Water then return nil end]=], put = [=[
	if SeaFloat.drowned(hit.Position) then return nil end -- [ElysiumSea]
]=] },
{ place = "ServerScriptService", name = "HuntingService", label = "asks the new sea", how = "before", find = [=[
local function dropTo(x, z)]=], put = [=[
local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]
]=] },
{ place = "ReplicatedStorage", name = "WeatherFX", label = "no puddles under the sea", how = "replace", find = [=[
hit.Normal.Y > 0.97 and math.abs(hit.Position.Y - feetY) < 12 and hit.Material ~= Enum.Material.Water then]=], put = [=[
hit.Normal.Y > 0.97 and math.abs(hit.Position.Y - feetY) < 12 and hit.Material ~= Enum.Material.Water and not SeaFloat.wet(hit.Position) then -- [ElysiumSea]]=] },
{ place = "ReplicatedStorage", name = "GroundMist", label = "mist lies on the water, not on the sea floor", how = "replace", find = [=[
			local y = hit.Position.Y]=], put = [=[
			local y = SeaFloat.surface(x, z, hit.Position.Y) -- [ElysiumSea]]=] },
{ place = "ReplicatedStorage", name = "GroundMist", label = "the sea counts as water", how = "replace", find = [=[
			local onWater = hit.Material == Enum.Material.Water or waterNear(hit.Position)]=], put = [=[
			local onWater = hit.Material == Enum.Material.Water or y > hit.Position.Y or waterNear(hit.Position) -- [ElysiumSea]]=] },
{ place = "ReplicatedStorage", name = "WeatherFX", label = "asks the new sea", how = "before", find = [=[
local FX = {}]=], put = [=[
local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]
]=] },
{ place = "ReplicatedStorage", name = "GroundMist", label = "asks the new sea", how = "before", find = [=[
local GroundMist = {}]=], put = [=[
local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]
]=] },
{ place = "ReplicatedStorage", name = "ElysiumTheme", label = "the sea's colours", how = "before", find = [=[

return UI]=], put = [=[

-- [ElysiumSea] the sea's colours by region (SeaConfig.Regions ids): the deep, the shelf, the shallows, light through a crest
UI.Sea = {
	orchard = { deep = hex("#1A3C4B"), mid = hex("#2A6A74"), shallow = hex("#86AFA6"), glow = hex("#43B3A8") },
	storm = { deep = hex("#1E2D3A"), mid = hex("#33505A"), shallow = hex("#778B88"), glow = hex("#5CB2AA") },
	north = { deep = hex("#17343A"), mid = hex("#285554"), shallow = hex("#7C9F98"), glow = hex("#4CBBA2") },
	reefs = { deep = hex("#1D5266"), mid = hex("#2B7884"), shallow = hex("#A2DCC6"), glow = hex("#5CD8C6") },
	south = { deep = hex("#17253C"), mid = hex("#2A3C5C"), shallow = hex("#75829F"), glow = hex("#4E96BE") },
	cradle = { deep = hex("#3A5560"), mid = hex("#6F9196"), shallow = hex("#B9C9B6"), glow = hex("#A9C6BB") },
	bay = { deep = hex("#3A5A60"), mid = hex("#5F8A8C"), shallow = hex("#AEBFAE"), glow = hex("#9CC0B2") },
	sunless = { deep = hex("#20303C"), mid = hex("#3A4F58"), shallow = hex("#7A8A88"), glow = hex("#6A8890") },
	foam = UI.Strike.SeaFoam, sand = hex("#8A7C66"), light = hex("#BFE9F0"), coral = hex("#23424A"), rain = hex("#7C848E"),
	-- the sky as the water mirrors it, by the hour (the mist look's haze, a little greyer): low beside the sun, low away from it, overhead; road = strength of the sun's road
	Sky = {
		{ hour = 0, toward = hex("#5A6C94"), away = hex("#3E4C78"), high = hex("#222B52"), sun = hex("#B4C8F0"), road = 0.18 },
		{ hour = 5.5, toward = hex("#8C86A8"), away = hex("#56628E"), high = hex("#36427A"), sun = hex("#D8C8D8"), road = 0.3 },
		{ hour = 7.2, toward = hex("#ECDEC8"), away = hex("#7688C4"), high = hex("#7C82B8"), sun = hex("#FFEBCE"), road = 1 },
		{ hour = 11, toward = hex("#F0E6D2"), away = hex("#9CA0C4"), high = hex("#7EA6BE"), sun = hex("#FFEED4"), road = 0.7 },
		{ hour = 16, toward = hex("#FAE0BA"), away = hex("#9288B8"), high = hex("#7A9CB8"), sun = hex("#FFEBCE"), road = 1 },
		{ hour = 17.9, toward = hex("#F6B28C"), away = hex("#7A68A4"), high = hex("#565C94"), sun = hex("#FFCB94"), road = 1.35 },
		{ hour = 19.2, toward = hex("#8E86A4"), away = hex("#56628E"), high = hex("#36427A"), sun = hex("#CEC4DC"), road = 0.3 },
	},
	Glow = { hex("#3FE0C8"), hex("#7A80FF") }, -- the living light of the reefs at night: two colours in patches
	Under = { Tint = hex("#5C8C94"), Fog = hex("#2B5560") },
	Finds = {
		Wood = hex("#5D4B3C"), Metal = hex("#6E6A5E"), Gold = hex("#C9A14A"),
		Coral = hex("#C98F86"), Shell = hex("#B8AE9C"), Pearl = hex("#F0EAE0"),
	},
}
]=] },
}
-- Shared by install_sea.lua and undo_sea.lua (pasted in by build.py). UNDO is set by build.py.
local RS = game:GetService("ReplicatedStorage")
local SP = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local PLACES = { ReplicatedStorage = RS, ServerScriptService = game:GetService("ServerScriptService"), StarterPlayerScripts = SP }
local log = {}

-- 1. check every line we hang on to before anything changes
local missing = {}
for _, p in PATCHES do
	local s = PLACES[p.place]:FindFirstChild(p.name)
	local src = s and s.Source or ""
	local done = string.find(src, p.put, 1, true) ~= nil
	if not done and not UNDO then
		local a, b = string.find(src, p.find, 1, true)
		if not a then
			table.insert(missing, p.name .. ": " .. p.label)
		elseif string.find(src, p.find, b + 1, true) then
			table.insert(missing, p.name .. ": found twice: " .. p.label)
		end
	end
end
if #missing > 0 then
	error("Nothing was changed. These scripts look different from what the installer knows:\n" .. table.concat(missing, "\n"))
end

-- 2. scripts of the sea itself
for _, m in MODULES do
	local parent = PLACES[m.place]
	local s = parent:FindFirstChild(m.name)
	if UNDO then
		if s and s:GetAttribute("ElysiumSea") then
			s:Destroy()
		end
	else
		if s and s.ClassName ~= m.class then
			s:Destroy()
			s = nil
		end
		s = s or Instance.new(m.class)
		s.Name = m.name
		s.Source = m.source
		s:SetAttribute("ElysiumSea", true)
		s.Parent = parent
	end
end
table.insert(log, (UNDO and "removed " or "installed ") .. #MODULES .. " sea scripts")

-- 3. the few lines in other systems' scripts
for i = 1, #PATCHES do
	local p = PATCHES[UNDO and #PATCHES + 1 - i or i]
	local s = PLACES[p.place]:FindFirstChild(p.name)
	local src = s and s.Source or ""
	local a, b = string.find(src, p.put, 1, true)
	if UNDO then
		if a then
			s.Source = string.sub(src, 1, a - 1) .. (p.how == "replace" and p.find or "") .. string.sub(src, b + 1)
			table.insert(log, "taken out: " .. p.name .. ", " .. p.label)
		end
	elseif not a then
		a, b = string.find(src, p.find, 1, true)
		if p.how == "before" then
			s.Source = string.sub(src, 1, a - 1) .. p.put .. string.sub(src, a)
		elseif p.how == "after" then
			local line = string.find(src, "\n", b, true) or #src
			s.Source = string.sub(src, 1, line) .. p.put .. string.sub(src, line + 1)
		else
			s.Source = string.sub(src, 1, a - 1) .. p.put .. string.sub(src, b + 1)
		end
		table.insert(log, "changed: " .. p.name .. ", " .. p.label)
	end
end

-- 4. the old Terrain water leaves the open sea (rivers, lakes, the Sunless Sea and the city copies keep theirs)
local folder = Instance.new("Folder")
for _, m in MODULES do -- fresh copies: the command bar remembers old ones
	if m.place == "ReplicatedStorage" then
		local c = Instance.new("ModuleScript")
		c.Name, c.Source, c.Parent = m.name, m.source, folder
	end
end
local Sea = require(folder.Sea)
local T = workspace.Terrain
local WATER, AIR = Enum.Material.Water, Enum.Material.Air
local FROM, TO, BLOCK, CELL = Vector3.new(-19456, 0, -14848), Vector3.new(19456, 0, 21504), 256, 32
local blocks, cells = 0, 0
local function swap(x, z, size)
	-- top of the old sheet is 0; on the way back only what lies under it is filled
	local region = Region3.new(Vector3.new(x, -64, z), Vector3.new(x + size, UNDO and 0 or 4, z + size))
	T:ReplaceMaterial(region, 4, UNDO and AIR or WATER, UNDO and WATER or AIR)
end
local function riverAbove(x, z, size)
	local mats = T:ReadVoxels(Region3.new(Vector3.new(x, 4, z), Vector3.new(x + size, 44, z + size)), 4)
	for i = 1, mats.Size.X do
		for j = 1, mats.Size.Y do
			for k = 1, mats.Size.Z do
				if mats[i][j][k] == WATER then
					return true
				end
			end
		end
	end
	return false
end
local clock = os.clock()
for x = FROM.X, TO.X - BLOCK, BLOCK do
	for z = FROM.Z, TO.Z - BLOCK, BLOCK do
		local mid = BLOCK / 2
		if Sea.shore(x + mid, z + mid) > 300 and Sea.covers(x, z) and Sea.covers(x + BLOCK, z) and Sea.covers(x, z + BLOCK) and Sea.covers(x + BLOCK, z + BLOCK) then
			swap(x, z, BLOCK)
			blocks += 1
		else
			for cx = x, x + BLOCK - CELL, CELL do
				for cz = z, z + BLOCK - CELL, CELL do
					if Sea.covers(cx + CELL / 2, cz + CELL / 2) and not riverAbove(cx, cz, CELL) then
						swap(cx, cz, CELL)
						cells += 1
					end
				end
			end
		end
		if os.clock() - clock > 0.5 then
			task.wait()
			clock = os.clock()
		end
	end
end
folder:Destroy()
table.insert(log, ("Terrain water %s: %d large blocks, %d small ones"):format(UNDO and "put back" or "taken out", blocks, cells))
print("[ElysiumSea]\n" .. table.concat(log, "\n"))
return table.concat(log, "\n")

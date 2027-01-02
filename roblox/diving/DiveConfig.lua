--!strict
-- Purpose: every number of swimming and diving: breath, cold, pressure, weight, strokes, light, gear (data only).
-- Dependencies: none (plain numbers, so server, client and the offline tests read the same table).
-- Public: the table below. Lengths in studs, times in seconds, speeds in studs/s. Colours are in ElysiumTheme.Dive.

local Config = {}

-- Four waters, by depth under the still water. from = where it begins; sight = how far you see at noon; clear = share of it before the water begins to thicken; light = share of daylight left; eyes = the faint light by which eyes used to the dark still make out shapes.
Config.Bands = {
	{ id = "green", name = "The Green", from = 0, sight = 180, clear = 0.07, light = 1, eyes = 0 },
	{ id = "blue", name = "The Blue", from = 30, sight = 135, clear = 0.07, light = 0.62, eyes = 0.1 },
	{ id = "dim", name = "The Dim", from = 90, sight = 105, clear = 0.1, light = 0.26, eyes = 0.45 },
	{ id = "black", name = "The Black", from = 160, sight = 85, clear = 0.16, light = 0.05, eyes = 0.9 },
}

Config.Breath = {
	Full = 55, PerVigor = 0.6, Most = 110, -- seconds with quiet lungs
	Refill = 4.5, RefillByShip = 3, -- seconds from empty to full with the head in the air
	Idle = 0.75, Swim = 1, Strong = 2.1, -- how fast it runs, by what the body does
	Kick = 3.5, -- one burst of speed costs this many seconds
	Tumbled = 9, Struck = 5, -- a breaking wave, a bite or a blow
	Low = 0.3, Last = 0.12, -- shares at which the diver is warned
	Turn = { Share = 1.25, Spare = 4, Health = 0.3 }, -- told to turn back while there is still this much more than the way up needs, and so many seconds besides; and while the deep has left at least this share of health
	Drown = 0.09, -- share of full health lost each second with no breath left
}

-- A body can go this deep. Past it the chest is squeezed: breath runs faster, then it hurts.
Config.Pressure = { Limit = 70, Breath = 28, HurtFrom = 45, Hurt = 0.035 } -- every Breath studs too deep double the use of breath

-- Cold climbs from 0 to 1. Seconds from warm to frozen at the surface by day; deeper and by night it goes faster.
Config.Cold = {
	Seconds = { orchard = 420, storm = 260, north = 110, reefs = 900, south = 320, cradle = 380, bay = 700, under = 210, core = 150 },
	Depth = 110, Night = 1.35, -- twice as fast this deep
	Warm = 70, -- seconds on land from frozen to warm
	Numb = 0.55, NumbBreath = 0.7, NumbSpeed = 0.82, -- from here on lungs and arms are weaker, fully so at 1
	Hurt = 0.012,
}

-- What a body weighs in the water. Close to the surface it rises, deeper it sinks, as every free diver knows.
Config.Weight = {
	Rise = 1.4, Even = 38, Sink = 0.7, -- drift up at the surface, none at Even, down below it: whoever lets go hangs where they are
	ArmourFrom = 20, ArmourFull = 40, Armour = 7, -- GearArmor as AnimConfig.Loco.Load reads it: full plate pulls down this fast
	PackFrom = 0.5, Pack = 5.5, -- share of the carry limit at which the pack begins to pull, and how hard a full one does
	Slow = 0.3, -- share of speed a fully laden body loses
	Swum = 0.3, -- share of that drift left while the body swims
	Stone = 21, -- with a diving stone in the arms
}

-- The sack that hangs from the right hand of one who sinks under a load (DiveSack). The pose of sinking needs it: without a load a body in plate only treads on the way down.
Config.Sack = {
	From = 0.5, -- share of the carry limit, as Weight.PackFrom: from here on the pack pulls
	Fall = 3, Still = 5, -- others are seen sinking when they fall this fast and hardly swim (studs a second)
	Rope = 0.6, Trail = 0.09, TrailMost = 0.6, Follow = 5, Fade = 0.25, -- studs; how far it trails for each stud a second; how quickly it follows; seconds it takes to come and go
}

Config.Move = {
	Enter = 4.2, Leave = 3.4, -- depth at which feet lose the ground, and find it again (as SeaConfig.Swim)
	Float = 1.1, FloatBreast = 0.65, FloatLying = 0.64, CrawlLie = 1.27, -- the middle rides this far under the surface: upright, in the breaststroke, lying in the crawl; how far the crawl lies forward (radians): head and shoulders out, hips and legs under
	Gulp = 0.6, -- a mouth less far under than this still gets its breath between the strokes
	Head = 1.7, -- the mouth is this far above the middle of the root
	Surface = 13, Crawl = 19, Under = 16, Strong = 23, Kick = 32, KickEvery = 1.1,
	Thrust = 4.6, Drag = 2, -- how fast the speed follows, with and without a stroke: letting go means gliding
	Pulse = 0.08, -- how much of the speed comes and goes with each stroke
	RideMost = 45, -- the swell lifts and lowers a swimmer no faster than this
	Slip = 0.4, -- at the surface the look must go down this far (0..1) before the body follows it under; less only looks
	Pull = 6, Plunge = 16, -- spring to the surface; first push of a duck dive
	FastMost = 24, FastIdle = 3, Brake = 12, -- a plunge is braked down to these speeds
	Belly = 1.9, -- the middle of the body stays this far off the ground
	Leap = 17, LeapMost = 34, LeapUp = 1.25, -- rising faster than this out of the water becomes a leap
	Take = { Hand = 1, Front = 0.9, Back = { 2.3, 2.8 }, Up = { 1.7, 2.6 }, Lie = { 1.0, 0.75 }, Side = 0.7, Near = 6, Brake = 0.45, Lift = 0.7, Hold = 1 }, -- lifting a find, always from the same arm's length, so that only a hand goes near it: Hand = where it is held above its foot unless DiveSites.Kinds says otherwise; Front = radians from straight before its opening; Brake = seconds it looks ahead so as not to drift into it; how far the middle of the body stays behind and above it and how it lies (from upright, radians), at the find and with it held up; Side = the right hand, not the head, is over it; Near = where it slows down; Lift, Hold = seconds
	Eye = { Up = 1.6, Trail = 0.05, Most = 1.3, Follow = 5 }, -- the camera looks at a point this far over the middle of the body, however the body lies; it trails behind by so many seconds of its speed, Most studs at the most
	Shore = 0.35, -- seconds the water must stay shallow before the feet are down for good: one trough is no beach
	Turn = 7, TurnTop = 9, -- how fast the body follows where it is going
	Current = 1, CurrentFades = 50, CurrentLeast = 0.12, -- the sea's stream weakens with depth
	Cycle = { tread = 0.62, breast = 0.72, crawl = 1.02, under = 0.7, strong = 1.15 }, -- strokes a second
}

-- A crest that stands over a swimmer at the surface rolls them under. Below Under it only passes overhead.
Config.Wave = { Height = 13, Steep = 0.34, Under = 12, Seconds = 1.7, Down = 15, Push = 24, Again = 5 }

-- Climbing out: onto a deck, a quay, a rock.
-- How long it takes and how it looks: WaterEdge.CFG. Feel = where the edge of a leaning rock is felt for, Room = how far the body comes over it.
Config.Climb = { Reach = 5, High = 11, ShipSpeed = 12, ShipReach = 14, Feel = { 0.1, 0.45, 0.8, 1.1 }, Room = 2.4 }
-- A sprint off an edge into water this deep: arms ahead, in one line, and up again. High and speed: WaterEdge.CFG.
Config.Flat = { Deep = 6, Seconds = 0.62, Drag = 0.9, Rise = 10, Turn = 7.5, From = 0.05 }

-- The oil lamp burns amber under water until the oil is gone (Theme.Dive.Lamp and LampCast, like the ships' ShipConfig.LampCast): red light under water looks like blood.
Config.Lamp = { Oil = 150, Range = 46, Brightness = 2.6, Seen = 260 } -- seconds a flask lasts; Seen = how far beasts notice it

-- Kit works from the pack; the best of each kind counts.
Config.Kit = {
	DiversHook = { pry = 0.4 }, -- share of the time a sealed thing needs
	SaltDrakeSkins = { press = 60, cold = 0.65 }, -- deeper before it hurts; cold comes slower
	DeepSkins = { press = 125, cold = 0.45 },
}
Config.Use = {
	GooseGrease = { cold = 0.5, seconds = 600 },
	Lungwort = { breath = 25, seconds = 300 }, -- longer breath for a while
	AirBladder = { gives = 20 }, -- seconds of breath, once
}

-- A lift bladder carries a find to the surface, where anyone may take it.
Config.Lift = { Rise = 9, Stays = 420, Most = 40, Reach = 9 }

-- Things to take at a site. They come back with the tide: high water after every second low water.
Config.Finds = { Reach = 9, Hold = 0.6, Slack = 5, Tides = 2 }

-- "I will not take more than is given": this many finds a dive are given. Each one more, and the sea notices.
Config.Given = { Finds = 4, Pull = 1.6, Cold = 1.25 } -- pull down in studs/s and faster cold, for every find past it

-- The reef eel: it waits in its hole, shows itself, then strikes. It flinches from a lamp.
Config.Eel = { Sees = 17, Shows = 0.75, Arrives = 0.2167, Reach = 12.2, Least = 5.5, Wide = 2.4, Bite = 0.11, Again = 7, Drawn = 170, Fine = { [0] = 20, 35, 55, 70 } } -- it warns for Shows seconds, its mouth is there Arrives later; Wide = studs from the line of its strike that are still bitten; Fine = the full mesh is drawn nearer than this, by quality level

-- Finds and beasts exist while a diver is this near the edge of a site, and Quiet seconds longer.
Config.Awake = { Reach = 260, Quiet = 60 }

-- Places a leviathan holds. Nothing shuts them: whoever goes in is heard, and in the end she comes. Answered, she lets that crew pass; slain, the place is quiet for everybody.
-- How much she has heard goes from 0 to 1. A share a second: Swim, Strong (strong strokes), Lamp (a lamp that burns, on top); Still and Out take away; Take and Hoard at once, for every find.
Config.Guard = {
	Pass = 7200, Open = 2400, Inside = 0.85, -- seconds; the share of a place's radius she listens to
	Swim = 1 / 75, Strong = 1 / 26, Lamp = 1 / 90, Still = 1 / 35, Out = 1 / 12, Take = 0.14, Hoard = 0.4,
	Stirs = 0.4, Turns = 0.75, -- from here she is said to listen, and to come
	Warns = 2.6, Aims = 0.9, Wide = 13, -- seconds from the last warning to the blow; so long before it she has chosen the spot; studs around it that are struck
	Bite = 0.6, Shove = 46, ShoveSeconds = 1.3, After = 0.5, -- share of full health; studs/s outward; what she still remembers afterwards
}

-- Names given back need water this deep.
Config.Names = { Depth = 30 }

-- Blows under water are slower; nobody fights while keeping their head up.
Config.Fight = { Rate = 0.72, Rise = 11, Tip = 1.1, Speed = 0.45, After = 0.35 } -- a blow: how quickly the body comes upright for it, how far it tips after the look (radians), what is left of the stroke, how long it stays so

-- What a drowned body carried sinks no farther than this below it.
Config.Loot = { Sinks = 60 }

-- The server's step and what a client may claim.
Config.Net = { Step = 0.2, Tell = 0.5, Burst = 6, PerSecond = 4, Pack = 2, Ashore = 2.5, NearShip = 80, LeapSpeed = 21, Leapt = 4 } -- Pack = seconds between looks into the pack; Ashore = seconds dry before a dive is over; whoever climbed at LeapSpeed at most Leapt seconds before the water meant to go in

-- Underwater look by quality level 0..3: motes, light shafts, bubbles a second.
-- The ground of the open sea (DiveFloor). Cells = facets along a tile by quality level 0..3.
Config.Floor = {
	Tile = 56, Cells = { [0] = 2, 3, 4, 4 }, Thick = 2, Under = 0.8, -- it lies Under studs below ground that was really built
	Ashore = 3, Linger = 1.5, -- seen from the air where less water than this stands; seconds it stays after the last reason
	Past = 15, Reach = { 95, 200 }, Slack = 12, Keep = 60, -- studs beyond what the water lets you see; least and most; how far that may wander before the plan is made anew; how far behind a tile is kept
	First = 9, Rush = 4, Turns = 6, Rest = 400, -- until so many tiles lie, so many are laid in a frame (then one); shown or put away in a frame; frames on land until all of it is given back
	Lot = { 25000, 19500 }, -- the F2 menu's spots by lot: within so many studs of the middle of the world, east and west, north and south
	Skin = { sand = "WD_sand", silt = "WD_silt", grit = "WD_grit" }, Stony = { storm = true, north = true }, Gain = 1.2, -- the painted ground (MaterialVariants; without them it is plain sand); seas with a stony ground; the paint takes a little light, so the colour beneath gives it back
	Dusk = { 95, 135 }, Wander = 260, -- the ground loses its colour between these depths; how ragged the border between two seas is
}
-- What stands on it (DiveStrew). Share = of the small things by quality level: the large ones always stand.
Config.Strew = {
	Share = { [0] = 0.35, 0.6, 0.85, 1 }, Step = 14, Keep = 30, Each = 3, Turns = 6, Spare = 600, Beside = 75, Apart = 12, Near = 58, Fade = 0.7, -- Near = how far off pebbles and shells are seen; Fade = seconds in which they come and go
	Less = 0, Growth = { coral_warm = true, coral_plum = true, fan_warm = true, fan_gold = true }, -- Less 0 .. 1 = the lower setting: up to half of the small things and of this growth stays away
	Glints = { -- the small lights that what lives in the dark carries: x, y, z, width on its own model (open-sea/glints.py); colours ElysiumTheme.Dive.Glint
		tubes_amber = { { 3.27, 9.06, 2.88, 0.85 }, { 0.07, 7.54, -0.67, 0.92 }, { 1.50, 7.37, -1.95, 0.49 }, { -2.78, 6.98, 0.75, 0.76 }, { -0.37, 6.47, 2.33, 0.92 }, { -4.46, 5.04, -1.66, 0.67 }, { 2.11, 4.80, -4.72, 0.57 } },
		tubes_sea = { { -1.61, 11.55, -2.33, 0.59 }, { 0.85, 7.66, 2.05, 0.53 }, { 4.03, 6.09, -1.44, 0.88 }, { 2.16, 5.64, -2.59, 0.69 }, { -1.28, 5.48, -3.98, 0.94 }, { 2.37, 5.39, 4.82, 0.92 }, { 1.48, 4.63, -4.89, 0.74 } },
		lilies = { { 3.53, 24.93, 1.40, 0.72 }, { -0.67, 20.77, -3.53, 0.63 }, { 9.06, 17.66, -3.13, 0.58 }, { 4.06, 11.38, 5.15, 0.44 } },
	},
	-- a part called Rock wears the rock of the coast it lies before, as the cliffs on land do (world-surfaces/rock-v3; the cliffs at Siren's End wear the sea rock, all others the pass rock)
	Rock = { orchard = "WS_rock_pass_a", bay = "WS_rock_pass_a", cradle = "WS_rock_sea_a", storm = "WS_rock_sea_a", north = "WS_rock_pass_a", reefs = "WS_rock_sea_b", south = "WS_rock_mine_a", sunless = "WS_rock_sea_a" },
	Hard = { rocks_a = true, rocks_b = true, rocks_dark = true, outcrop_a = true, outcrop_b = true, pillars_tall = true, pillars_low = true, terrace = true, steps = true, cottage = true, press = true, great_stones = true, longship = true, gondola = true, logs = true, reef_tower = true, reef_arch = true, wreck = true }, -- the rest lets you swim through
}

-- Who lives on that ground (DiveCrawl). shy = studs at which a diver is too near; stroll, flee = how far; slow, fast = studs a second; rest = least, and up to so much more.
Config.Crawl = {
	Range = 85, Step = 10, Most = { [0] = 4, 8, 14, 20 },
	Kinds = {
		crab = { shy = 13, stroll = 5, flee = 12, slow = 2.6, fast = 9, rest = { 1.5, 5 } },
		flatfish = { shy = 10, flee = 24, fast = 13, high = 2.6, stroll = 0, rest = { 6, 6 } },
		clam = { shy = 11, close = 16, open = 0.9, rest = { 0, 0 } },
	},
}

Config.Look = {
	Motes = { [0] = 0, 14, 30, 46 }, Shafts = { [0] = 0, 2, 3, 4 }, Patches = { [0] = 0, 1, 2, 3 }, Bubbles = { [0] = 3, 6, 10, 14 },
	EyesRange = 60, EyesNight = 0.35, -- how far that faint light reaches; how much of it is added by night in every water
	Below = 120, Lowest = -1500, -- how far the eye sees in the black seas under the ground; under this height nothing of the upper sea is drawn
	Range = 320, -- finds, weed and eels are only drawn this near
	LightUpTo = 1, -- quality levels 0 to this one stand the light version of a place (<model>_Low), where there is one
	Shade = 0.3, ShadeGoes = 1.4, -- how much darker it gets as a leviathan comes for the diver, seconds until that is gone
	Fade = 0.35, -- seconds for the eye to change between air and water
}

-- Fish and jellyfish by quality level 0..3. Fish = most pieces in all, Each = in one school (a piece is one mesh of eight fish; Trail = seconds from the first fish of a school to its last), Lights = jellyfish that light their surroundings.
Config.Life = {
	Cell = 62, Range = { [0] = 110, 150, 200, 240 }, Near = 120, Above = 70, -- beyond Near they are moved every fourth frame; Above = the eye may be this high over the sea
	Fish = { [0] = 18, 48, 90, 130 }, Each = { [0] = 6, 9, 13, 16 }, Trail = 5, Jellies = { [0] = 4, 8, 14, 20 }, Lights = { [0] = 0, 1, 3, 5 }, LightRange = 70, Glows = 6, GlowWide = 40, Shine = 0.95, -- Glows = the strongest groups of shining corals, handed to the sea, which paints their light (GlowWide studs) into the water above them
	FootWide = 13, FootDown = 3, FootShine = 0.8, BellHeart = 3.4, -- the sea's bright soft hearts: one low on each group of corals, one in every jellyfish (times its radius)
	Bells = 2, BellWide = 18, BellShine = 0.6, -- so many of the largest jellyfish over a reef carry a light of their own (the sea takes eight from divers)
	Rides = -45, Least = 18, -- what lives above Rides goes down with the tide; with less water than Least over the ground nothing swims there
	Shallow = -20, Deepest = 90, Shy = 15, Push = 11, -- they part before a diver this near, by so much
	Schools = 0.66, SchoolsReef = 0.95, LitSchools = 0.14, Blooms = 0.16, BloomsReef = 0.35, BloomsNight = 0.34, LitNight = 0.8, MiddleReef = 0.1, -- shares of the squares
	High = 0.22, Middle = 0.36, Piece = 0.72, Night = -112, -- Piece = size of eight fish together; what lives under Night carries its own light more often
	Kinds = { -- of each sea: who swims high, who keeps to the ground. Flat = like a coin, slim = like a needle
		orchard = { { way = "ring", shape = Vector3.new(0.85, 1.35, 0.85), tone = "straw" }, { way = "dart", shape = Vector3.new(0.9, 0.8, 1), tone = "olive", size = 0.8 } },
		storm = { { way = "stream", shape = Vector3.new(0.7, 0.6, 1.45), tone = "steel", trail = 2.6 }, { way = "hang", shape = Vector3.new(1, 1.5, 0.75), tone = "slate", size = 1.2 } },
		sunless = { { way = "stream", shape = Vector3.new(0.7, 0.6, 1.45), tone = "steel", trail = 2.6 }, { way = "hang", shape = Vector3.new(1, 1.5, 0.75), tone = "slate", size = 1.2 } },
		north = { { way = "hang", shape = Vector3.new(0.8, 1, 1.15), tone = "ice", size = 1.3 }, { way = "hug", shape = Vector3.new(1, 0.7, 1.1), tone = "stone" } },
		reefs = { { way = "ring", shape = Vector3.new(0.9, 1.5, 0.8), tone = "amber", size = 0.85 }, { way = "hug", shape = Vector3.new(0.9, 1.3, 0.8), tone = "coral", size = 0.5 } },
		south = { { way = "dart", shape = Vector3.new(0.8, 0.9, 1.1), tone = "gold" }, { way = "hang", shape = Vector3.new(0.9, 1.6, 0.7), tone = "umber" } },
		cradle = { { way = "stream", shape = Vector3.new(0.85, 0.9, 1.1), tone = "sand", trail = 2 }, { way = "hug", shape = Vector3.new(1, 0.7, 1), tone = "umber" } },
		bay = { { way = "ring", shape = Vector3.new(0.8, 0.8, 1), tone = "silver", size = 0.8 }, { way = "hug", shape = Vector3.new(1.1, 0.6, 1), tone = "stone" } },
		night = { { way = "stream", shape = Vector3.new(0.6, 0.5, 1.6), tone = "slate", trail = 2.2 }, { way = "hang", shape = Vector3.new(0.9, 1.3, 0.8), tone = "slate" } },
	},
}

-- Turtles, rays and sea bass, by quality level 0..3. One square of Cell studs holds one or none; Sites = what always lives at a dive site.
Config.Beasts = {
	Cell = 185, Share = 0.85, Apart = 90, Range = { [0] = 130, 190, 250, 300 }, Most = { [0] = 1, 3, 5, 7 }, Near = 130, -- Apart = studs from a site's edge without strays; beyond Near they are moved every third frame
	Roof = 38, Foot = 1.06, Above = { 0.62, 0.42 }, Top = 3, -- over a site they keep this high over its floor; share of its radius on which they go round its foot, or above it; the back stays Top under the still water
	Shy = 13, Push = 9, -- they make room for a diver this near, by so much
	Kinds = { -- under = from, to under the surface; over = over the ground; needs = depth of ground; stroke = seconds; glide = share of it spent gliding; wave = how far the front of the wing goes ahead of its back; bob = studs, speed
		turtle = { speed = 4.6, size = { 0.75, 1.15 }, under = { 13, 30 }, needs = 26, clear = 3, stroke = 3.6, strokes = 6, glide = 0.42, bob = { 5, 0.09 }, bank = 0.12 },
		ray = { speed = 6.2, size = { 1, 1.7 }, under = { 18, 46 }, needs = 42, clear = 5, stroke = 5.2, wave = 0.16, bob = { 4, 0.13 }, bank = 0.2 },
		bass = { speed = 3, size = { 0.8, 1.35 }, under = { 20, 40 }, over = { 5, 11 }, needs = 30, clear = 3, stroke = 2.6, bob = { 1.2, 0.21 }, bank = 0.03 },
	},
	Regions = { reefs = { "turtle", "ray", "turtle", "bass" }, orchard = { "bass", "turtle", "ray" }, bay = { "turtle", "bass" }, south = { "ray", "bass" }, cradle = { "bass", "ray" }, storm = { "ray", "bass" } }, -- the north is too cold for all three
	Sites = { street = { "turtle" }, barge = { "bass", "turtle" }, gardens = { "turtle", "ray", "bass", "turtle" }, jaeger = { "bass", "ray" }, press = { "bass", "bass" }, toll = { "ray" }, offering = { "ray", "ray" } },
	Pieces = { -- written by model/life.py: size and middle of every piece as Studio sees it, and the point it turns about
		TurtleBody = { size = Vector3.new(3.785, 1.8, 6.7), middle = Vector3.new(0, 0.4, -0.15), hinge = Vector3.new(0, 0, 0) },
		TurtleFlipper = { size = Vector3.new(3.3, 0.313, 2.59), middle = Vector3.new(2.8, 0.013, -0.325), hinge = Vector3.new(1.2, 0, -1.1) },
		RayBody = { size = Vector3.new(2.5, 0.975, 11.431), middle = Vector3.new(0, 0.132, 2.485), hinge = Vector3.new(0, 0, 0) },
		RayInner = { size = Vector3.new(2.4, 0.48, 3.75), middle = Vector3.new(2.05, 0.06, -0.125), hinge = Vector3.new(0.95, 0, 0) },
		RayOuter = { size = Vector3.new(3.05, 0.176, 2.42), middle = Vector3.new(4.625, 0.052, 0.57), hinge = Vector3.new(3.18, 0.03, 0.3) },
		BassFront = { size = Vector3.new(3.24, 3.781, 4.463), middle = Vector3.new(0, 0.231, -1.432), hinge = Vector3.new(0, 0, 0.2) },
		BassMiddle = { size = Vector3.new(1.82, 3.423, 2.77), middle = Vector3.new(0, 0.208, 0.985), hinge = Vector3.new(0, 0, 0.2) },
		BassTail = { size = Vector3.new(0.92, 2.4, 2.48), middle = Vector3.new(0, 0, 2.94), hinge = Vector3.new(0, 0, 2.1) },
		TurtleFlipperL = { size = Vector3.new(3.3, 0.313, 2.59), middle = Vector3.new(-2.8, 0.013, -0.325), hinge = Vector3.new(-1.2, 0, -1.1) },
		RayInnerL = { size = Vector3.new(2.4, 0.48, 3.75), middle = Vector3.new(-2.05, 0.06, -0.125), hinge = Vector3.new(-0.95, 0, 0) },
		RayOuterL = { size = Vector3.new(3.05, 0.176, 2.42), middle = Vector3.new(-4.625, 0.052, 0.57), hinge = Vector3.new(-3.18, 0.03, 0.3) },
	},
}

return Config

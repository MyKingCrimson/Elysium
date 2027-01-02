-- Elysium: Diving installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[DivingInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.Diving', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the folder of the diving system; requiring it gives the tables other systems read.
-- Dependencies: its children DiveConfig, DiveGround, DiveItems, DiveSites, DivePlaces, SeaAnimalMoves.
-- Public: .Config, .Items, .Sites, .Places, .Animals (kind -> movement), .Ground (the open sea's land and its pieces).
return {
	Config = require(script:WaitForChild("DiveConfig")), Items = require(script:WaitForChild("DiveItems")), Sites = require(script:WaitForChild("DiveSites")),
	Places = require(script:WaitForChild("DivePlaces")), Animals = require(script:WaitForChild("SeaAnimalMoves")),
	Ground = require(script:WaitForChild("DiveGround")),
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveConfig', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveGround', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the land under the sea: hills, ridges, shelves and a few deliberate drops, laid over the sea's own coarse bed so that a diver has ground in sight almost everywhere; and what stands on it.
-- Dependencies: none (plain numbers: server, client, tests and the drawings read the same land).
-- Public: y(x, z, bed) -> height of the ground; way(x, z) -> 1 in a ships' channel; drop(x, z) -> 0..1, inside one of the deep drops; G (the numbers); scene(i, j, land) -> the large things of a square of Scene studs, strewn(i, j, land, near) -> the small ones of a square of Small studs, fine(i, j, land) -> pebbles and shells of a square of Fine studs (lists of Thing); crawler(i, j, land) -> who lives on the ground of a square of Crawl studs; flow(x, z) -> which way the weed is pulled; Wide (studs each piece fills).
-- The sea's bed itself is never changed: ships, waves and leviathans go on reading Sea.bed.

local Ground = {}

Ground.G = {
	From = 34, Full = 95, -- studs of water: shallower than From is the shore's own ground (harbours, beaches); from Full on the land is all ours
	Knee = 40, Rise = 58, Ease = 90, -- depth 40 stays 40; the plain at 320 comes up to Knee + Rise
	Hill = { 560, 34 }, Ridge = { 290, 22 }, Knoll = { 104, 11 }, -- studs across, studs high
	Top = 42, Soft = 14, -- no summit comes nearer to the still water than this (ships); how softly it is rounded off
	Drop = { 2100, 0.34, 0.385 }, -- studs across; the noise at which the brink begins and ends: about a tenth of the sea, and its edge breaks off within some sixty studs
	Deep = { { 7077, 13775 }, { -6500, 14100 }, { -23200, -17600 } }, DeepFrom = 320, DeepTo = 900, -- places that lie deeper than the new land (H, N, Q): round them the sea keeps its depth
	Whirl = { 9770, 2260, 950, 1500 }, -- the great whirlpool: nothing of ours near it
	Ways = { { -8700, -6950, 6200, 6500 } }, WayEdge = 120, -- channels dug for ships (x from, to, z from, to): the ground is the sea's own there and nothing stands up from it. Hearthholm's bar
}
local G = Ground.G
local noise, exp, max, min, abs, clamp, sqrt = math.noise, math.exp, math.max, math.min, math.abs, math.clamp, math.sqrt

local function smooth(from: number, to: number, v: number): number
	local t = clamp((v - from) / (to - from), 0, 1)
	return t * t * (3 - 2 * t)
end

function Ground.drop(x: number, z: number): number
	local most = smooth(G.Drop[2], G.Drop[3], noise(x / G.Drop[1] + 3.7, z / G.Drop[1] - 8.2, 2.3))
	for _, at in G.Deep do
		local dx, dz = x - at[1], z - at[2]
		local r2 = dx * dx + dz * dz
		if r2 < G.DeepTo * G.DeepTo then
			most = max(most, 1 - smooth(G.DeepFrom, G.DeepTo, sqrt(r2)))
		end
	end
	return most
end

function Ground.way(x: number, z: number): number -- 1 in a ships' channel, 0 from WayEdge studs beside it
	local most = 0
	for _, w in G.Ways do
		local dx, dz = max(w[1] - x, x - w[2], 0), max(w[3] - z, z - w[4], 0)
		most = max(most, 1 - smooth(0, G.WayEdge, sqrt(dx * dx + dz * dz)))
	end
	return most
end

function Ground.y(x: number, z: number, bed: number): number
	local d = -bed
	if d <= G.From then
		return bed
	end
	local own = smooth(G.From, G.Full, d) * (1 - Ground.way(x, z))
	if own == 0 then
		return bed
	end
	local wx, wz = x - G.Whirl[1], z - G.Whirl[2]
	local w2 = wx * wx + wz * wz
	if w2 < G.Whirl[4] * G.Whirl[4] then
		own *= smooth(G.Whirl[3], G.Whirl[4], sqrt(w2))
		if own == 0 then
			return bed
		end
	end
	local knoll = noise(x / G.Knoll[1], z / G.Knoll[1], 5.1) * G.Knoll[2] * 1.6
	-- a hill, and over it a crest with two flanks
	local bendX = x + noise(x / 400, z / 400, 9.3) * 120
	local hill = noise(x / G.Hill[1] - 4.4, z / G.Hill[1] + 1.9, 1.7) * G.Hill[2] * 1.7
	local crest = (0.62 - 2.4 * abs(noise(bendX / G.Ridge[1], z / G.Ridge[1], 3.3))) * G.Ridge[2]
	local plain = if d < G.Knee then d else G.Knee + G.Rise * (1 - exp((G.Knee - d) / G.Ease))
	local deep = plain - (hill + crest + knoll)
	local over = G.Top + G.Soft - deep -- rounded off before it comes too near the keels
	if over > 0 then
		deep = G.Top + G.Soft * exp(-over / G.Soft)
	end
	local drop = Ground.drop(x, z)
	if drop > 0 then
		deep += (max(d - knoll * 1.5 - hill * 0.3, deep) - deep) * drop
	end
	return -(d + (deep - d) * own)
end

---------------------------------------------------------------------- what stands on it: the same squares hold the same things for everybody

export type Land = { floor: (number, number) -> number, region: (number, number) -> string, free: (number, number) -> boolean } -- free = no built place here
export type Thing = { kind: string, x: number, y: number, z: number, yaw: number, size: number, lean: number, gx: number, gz: number, tone: number?, build: { number }?, down: number? }
Ground.Scene, Ground.Small, Ground.Fine, Ground.Lit, Ground.Dark = 150, 27, 11, 112, 135 -- studs; Fine = the squares of what is only seen close by; plants that need light end at Lit, what shines by itself begins at Dark
Ground.Wide = { rocks_a = 6, rocks_b = 11, rocks_dark = 7, outcrop_a = 17, outcrop_b = 17, pillars_tall = 17, pillars_low = 16, terrace = 19, steps = 8, tree = 8, grass = 5, kelp = 7, coral_warm = 9, coral_plum = 9, fan_warm = 7, fan_gold = 7, reef_tower = 13, reef_arch = 27, stars = 6, jars = 7, anchor = 11, anchor_bronze = 11, traps = 7, net = 16, lilies = 8, wreck = 25, ribs = 20, bones = 33, tubes_amber = 5, tubes_sea = 5, drift = 10, ripples = 11, mounds = 7, gravel = 8, pebbles = 3, shells = 2.5, tuft = 2, crab = 2, flatfish = 3, clam = 2.5,
	longship = 28, logs = 16, cottage = 17, great_stones = 20, gondola = 14, tree_dead = 8, tree_picked = 9, press = 9 }

local function hash(a: number, b: number, c: number): number
	return (math.sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453) % 1
end
Ground.hash = hash

-- A scene is a handful of pieces that belong together: piece, where it stands (across the slope, up the slope), turned by, size. turned nil = any way.
type Part = { any }
local vines: { Part }, n = {}, 0
for row = -1, 1 do
	for k = -1, 1 do
		n += 1
		vines[n] = if k == 0 and row ~= 0 then { "steps", 3 * row, row * 25 - 3, 0, 1 } else { "terrace", k * 31 + row * 3, row * 25, 0, 1 }
	end
end
table.insert(vines, { "tree", 50, 12, nil, 1 })
local SCENES: { [string]: { Part } } = {
	vineyard = vines,
	orchard = { { "tree", 0, 0, nil, 1.15 }, { "tree", 27, 9, nil, 0.9 }, { "tree", -24, 14, nil, 1 }, { "tree", 8, 34, nil, 1.1 }, { "tree", -14, -25, nil, 0.85 }, { "jars", 12, -14, nil, 1 }, { "rocks_a", 40, -20, nil, 1 } },
	pillars = { { "pillars_tall", 0, 0, nil, 1 }, { "pillars_tall", 31, 13, nil, 0.8 }, { "pillars_tall", -25, 27, nil, 1.15 }, { "pillars_low", 20, -23, nil, 1 }, { "pillars_low", -14, -29, nil, 0.9 }, { "rocks_dark", -38, -6, nil, 1 }, { "pillars_tall", 56, -14, nil, 0.55 }, { "pillars_tall", 4, 54, nil, 0.95 }, { "pillars_low", -52, 30, nil, 1.1 }, { "pillars_tall", -58, 4, nil, 0.7 } },
	gate = { { "pillars_tall", -29, 0, nil, 1.1 }, { "pillars_tall", 29, 4, nil, 1 }, { "ribs", 0, 2, 0.2, 1.15 }, { "pillars_low", 4, -34, nil, 1 }, { "pillars_low", -6, 34, nil, 0.9 } },
	shelves = { { "outcrop_a", 0, 0, nil, 1.1 }, { "outcrop_a", 34, 14, nil, 0.8 }, { "outcrop_a", -30, 20, nil, 1.3 }, { "rocks_b", 12, -28, nil, 1 }, { "kelp", -18, -14, nil, 1 }, { "kelp", 20, 31, nil, 1.1 } },
	steppes = { { "outcrop_b", 0, 0, nil, 1.2 }, { "outcrop_b", 33, 8, nil, 0.9 }, { "outcrop_b", -34, 12, nil, 1.05 }, { "jars", 14, -24, nil, 1.1 }, { "jars", -16, -22, nil, 0.9 }, { "fan_gold", 28, -18, nil, 1 } },
	reef = { { "reef_tower", -6, 6, nil, 1 }, { "reef_tower", 24, 20, nil, 1.15 }, { "reef_tower", -30, 22, nil, 0.8 } }, -- the corals round them are the bank's: see strewn
	arch = { { "reef_arch", 0, 0, 0, 1.1 }, { "reef_tower", 42, 12, nil, 0.9 } },
	anchors = { { "anchor", 0, 0, nil, 1 }, { "anchor", 27, 16, nil, 1.25 }, { "anchor", -29, 9, nil, 0.9 }, { "anchor", 6, 36, nil, 1.1 }, { "anchor_bronze", -18, -27, nil, 1.35 }, { "rocks_a", 24, -18, nil, 1 } },
	nets = { { "net", -18, 0, 0, 1 }, { "net", 20, 7, -0.25, 1 }, { "net", 2, 32, 0.15, 1 }, { "traps", 2, -14, nil, 1.1 }, { "traps", -28, 20, nil, 1 }, { "anchor", 34, -18, nil, 0.7 } },
	quay = { { "traps", -12, 4, nil, 1.2 }, { "traps", 9, -9, nil, 1 }, { "anchor", 20, 12, nil, 0.8 }, { "jars", -4, 19, nil, 1 }, { "jars", -26, -12, nil, 0.9 }, { "rocks_a", -34, 18, nil, 0.9 }, { "ribs", 34, -24, nil, 0.8 } },
	wreck = { { "wreck", 0, 0, nil, 1.15 }, { "rocks_b", 33, 15, nil, 0.9 }, { "anchor", -31, -10, nil, 0.8 }, { "jars", 15, -25, nil, 0.9 } },
	longship = { { "longship", 0, 0, nil, 1.1 }, { "rocks_b", 36, 15, nil, 0.9 }, { "anchor", -33, -12, nil, 0.7 }, { "logs", -3, -22, 1.05, 0.95 } },
	gondola = { { "gondola", 0, 0, nil, 1.1 }, { "jars", 17, -9, nil, 1 }, { "rocks_a", -24, 10, nil, 1 } },
	logs = { { "logs", 0, 0, nil, 1.1 }, { "logs", 26, 20, nil, 0.85 }, { "rocks_a", -26, 12, nil, 1 }, { "kelp", 10, -20, nil, 1 } },
	farm = { { "cottage", 0, 0, 0, 1.1 }, { "press", 24, -6, nil, 1 }, { "tree_picked", 33, 14, nil, 1.1 }, { "tree_dead", -28, 14, nil, 0.95 }, { "tree_dead", 36, -22, nil, 0.85 }, { "jars", 12, -18, nil, 0.9 }, { "rocks_dark", -24, -18, nil, 0.8 } },
	deadorchard = { { "tree_picked", 0, 0, nil, 1.15 }, { "tree_dead", 26, 3, nil, 0.95 }, { "tree_dead", -26, -3, nil, 1 }, { "tree_dead", 2, 27, nil, 1.05 }, { "tree_dead", 28, 30, nil, 0.9 }, { "tree_dead", -24, 25, nil, 1.1 }, { "tubes_sea", 12, -15, nil, 1 }, { "lilies", -38, 8, nil, 0.9 } }, -- planted in rows, once
	stones = { { "great_stones", 0, 0, 0, 1.1 }, { "great_stones", 42, 12, nil, 0.7 }, { "jars", -26, -14, nil, 1 }, { "fan_gold", 20, -24, nil, 1 }, { "rocks_a", -32, 16, nil, 1 } },
	keel = { { "ribs", 0, 0, nil, 1.2 }, { "rocks_dark", 28, 12, nil, 1.1 }, { "anchor", -28, -8, nil, 1 }, { "rocks_dark", -18, 20, nil, 0.9 } },
	bones = { { "bones", 0, 0, nil, 1.1 }, { "stars", 10, -15, nil, 1 }, { "rocks_b", -32, 22, nil, 1 } },
	moraine = { { "rocks_b", 0, 0, nil, 1.7 }, { "rocks_b", 32, 10, nil, 1.1 }, { "rocks_a", -23, -10, nil, 1.3 }, { "rocks_b", -28, 24, nil, 1.35 }, { "stars", 16, -17, nil, 1 }, { "outcrop_a", 12, 38, nil, 1 } },
	lights = { { "tubes_amber", 0, 0, nil, 1.5 }, { "tubes_sea", 15, 9, nil, 1.2 }, { "tubes_amber", -17, 14, nil, 1 }, { "lilies", 26, -8, nil, 1.1 }, { "lilies", -28, -7, nil, 1.3 }, { "rocks_dark", 6, 24, nil, 1.2 } },
}
-- What a region's ground is made of. scenes = the large groups; green = what grows in the thickets; bare = what lies between them.
local KINDS: { [string]: { scenes: { string }, green: { string }, bare: { string }, full: number, finds: number } } = {
	-- what lies in a sea fell from the land and the ships above it (sourcebook, Book VII and IX); wine = round the River of Wine's mouth only
	wine = { scenes = { "vineyard", "vineyard", "gondola", "shelves", "wreck" }, green = { "grass", "kelp", "grass", "grass", "fan_gold" }, bare = { "rocks_a", "jars", "grass", "stars" }, full = 0.9, finds = 0.5 },
	orchard = { scenes = { "shelves", "orchard", "logs", "shelves", "wreck" }, green = { "grass", "kelp", "grass", "grass", "fan_gold" }, bare = { "rocks_a", "jars", "grass", "stars" }, full = 0.86, finds = 0.4 },
	storm = { scenes = { "pillars", "gate", "pillars", "keel", "logs" }, green = { "kelp", "rocks_dark", "grass", "coral_plum" }, bare = { "rocks_dark", "pillars_low", "stars" }, full = 0.9, finds = 0.4 }, -- ships of iron and oak that sailed without leave; pine from the river ports
	north = { scenes = { "moraine", "longship", "bones", "logs", "moraine" }, green = { "kelp", "rocks_a", "tubes_sea", "grass" }, bare = { "stars", "rocks_a", "rocks_b" }, full = 0.84, finds = 0.5 }, -- Dalbry's longships, Axholm's timber
	reefs = { scenes = { "reef", "arch", "reef", "reef", "longship" }, green = { "grass", "fan_warm", "kelp", "grass" }, bare = { "stars", "stars", "rocks_a", "grass" }, full = 0.94, finds = 0.4 }, -- Onsrun's white oak
	south = { scenes = { "stones", "steppes", "stones", "bones" }, green = { "fan_gold", "grass", "coral_plum", "tubes_amber" }, bare = { "jars", "rocks_a", "stars" }, full = 0.86, finds = 0.4 }, -- the builders before the ash
	cradle = { scenes = { "anchors", "bones", "shelves", "anchors" }, green = { "grass", "kelp", "fan_gold", "grass" }, bare = { "rocks_a", "jars", "stars" }, full = 0.86, finds = 0.5 }, -- Siren's End lives on bones
	bay = { scenes = { "nets", "nets", "logs", "orchard" }, green = { "grass", "grass", "kelp" }, bare = { "traps", "rocks_a", "stars" }, full = 0.8, finds = 0.4 },
	sunless = { scenes = { "farm", "deadorchard", "lights", "farm", "deadorchard", "bones" }, green = { "tubes_sea", "rocks_dark", "lilies" }, bare = { "rocks_dark", "stars", "jars" }, full = 0.9, finds = 0.5 }, -- the East Orchard, drowned a hundred years ago
}
KINDS.harbour = { scenes = { "quay", "quay", "wreck" }, green = { "grass", "grass", "kelp" }, bare = { "traps", "jars", "traps", "stars", "rocks_a" }, full = 0.95, finds = 0.4 } -- under a town's keels: what sailors drop and lose; nothing here stands tall
local WINE = { -9800, 2600, 3400 } -- the River of Wine's mouth and how far its drowned vineyards reach
local FINDS = { wreck = true, bones = true, longship = true, gondola = true }
local HARBOURS = { { -5983, 5214, 620 }, { 4660, -3450, 620 } } -- Hearthholm, Siren's End: x, z, reach
-- Below the brink: almost nothing, and what there is stands alone.
local DROP = { scenes = { "bones", "bones" }, green = { "rocks_dark" }, bare = { "rocks_dark", "lilies" }, full = 0.25, finds = 0.6 }
local NIGHT = { scenes = { "lights", "bones", "lights", "wreck" }, green = { "tubes_sea", "lilies", "tubes_amber", "tubes_sea" }, bare = { "tubes_amber", "rocks_dark", "stars", "lilies", "tubes_sea" }, full = 0.86, finds = 0.5 }
local NEEDS = { longship = 50, logs = 28, cottage = 40, great_stones = 38, gondola = 44, tree_dead = 44, tree_picked = 46, press = 34, terrace = 32, steps = 32, tree = 42, kelp = 46, reef_tower = 72, reef_arch = 70, net = 46, pillars_tall = 66, pillars_low = 28, wreck = 58, anchor = 46, anchor_bronze = 46, lilies = 52, outcrop_a = 46, outcrop_b = 46, ribs = 36, bones = 40, rocks_b = 30, rocks_dark = 24, fan_warm = 24, fan_gold = 24, coral_warm = 20, coral_plum = 20, tubes_amber = 28, tubes_sea = 28, traps = 24, jars = 20, rocks_a = 16 } -- studs of water over the ground before it may stand there (anything else: 9): its own height and 20 over it: nothing breaks the surface, nothing hard reaches a keel
local PLANT = { grass = true, kelp = true, tree = true, terrace = false }

-- The skin of each sea's ground: what lies everywhere (wide), and what is only seen close by (fine).
type Skin = { wide: { string }, fine: { string } }
-- (the first pebbles and shells read as flat shards in the game: out until they have better models)
local SKINS: { [string]: Skin } = {
	orchard = { wide = { "drift", "mounds" }, fine = { "tuft", "tuft", "stars" } },
	storm = { wide = { "drift", "gravel" }, fine = { "stars", "tuft" } },
	sunless = { wide = { "mounds", "drift" }, fine = { "tuft", "tuft", "stars" } },
	north = { wide = { "drift", "gravel", "mounds" }, fine = { "tuft", "tuft", "stars" } },
	reefs = { wide = { "drift" }, fine = { "tuft", "tuft", "stars" } },
	south = { wide = { "drift", "drift", "mounds" }, fine = { "tuft", "tuft", "stars" } },
	cradle = { wide = { "drift", "mounds" }, fine = { "tuft", "tuft", "stars" } },
	bay = { wide = { "mounds", "drift" }, fine = { "tuft", "tuft", "stars" } },
}
local BLACK: Skin = { wide = { "mounds", "mounds", "drift" }, fine = { "stars" } } -- mud
Ground.Tinted = { drift = true, ripples = true, mounds = true, gravel = true } -- these take the colour of the ground they lie on
local LIES = { drift = true, ripples = true, mounds = true, gravel = true, pebbles = true, shells = true, tuft = true, stars = true, crab = true, flatfish = true, clam = true } -- follows the slope
Ground.Lies = LIES
local HEAP = { great_stones = 0.9, tree_dead = 0.9, tree_picked = 0.55, press = 0.6, rocks_a = 1.3, rocks_b = 1.25, rocks_dark = 1.3, outcrop_a = 1.2, outcrop_b = 1.2, pillars_tall = 1.1, pillars_low = 1.1, steps = 0.9, reef_tower = 1.35, coral_warm = 1.1, coral_plum = 1.1, fan_warm = 0.9, fan_gold = 0.9, jars = 1.25, anchor = 0.9, anchor_bronze = 0.9, traps = 1.2, ribs = 0.8, tubes_amber = 1.4, tubes_sea = 1.4, tree = 0.9 } -- sand heaped against it, times its own width
local FEET = { bones = { { -12, 5, 10 }, { 9, -6, 10 }, { 24, 3, 9 }, { -26, 0, 8 } }, reef_arch = { { -25, 0, 14 }, { 25, 0, 14 } }, net = { { -15, 0, 5 }, { 0, -3.5, 5 }, { 15, 1, 5 } },
	longship = { { -17, 6, 10 }, { -3, 8, 9 }, { 13, -7, 11 }, { -6, -8, 10 }, { 26, -2, 11 } }, wreck = { { -13, 8, 9 }, { 13, -8, 10 } }, gondola = { { -10, 3, 6.5 }, { 4, 5, 6 }, { 10, -4, 5 }, { -6, -5.5, 5 } }, logs = { { -10, 6, 7 }, { 9, -6, 7 } }, cottage = { { -11, -8, 9 }, { 11, 7, 9 }, { -12, 8, 7 } } } -- where a thing with feet stands: x, z, width of the heap
local LEAN = { anchor = 0.12, anchor_bronze = 0.12, tubes_amber = 0.3, tubes_sea = 0.3, lilies = 0.16, pillars_tall = 0.07, pillars_low = 0.1, traps = 0.2, reef_tower = 0.06, tree = 0.1, tree_dead = 0.1, gondola = 0.12 } -- at most so far out of the upright
local BENDS = { orchard = 0.14, storm = 0.5, reefs = 0.16, north = 0.3, bay = 0.1 } -- how far the current lays the weed over

-- Corals and sea fans are never twice the same: most wear a plain soft colour of their sea (tone = which of ElysiumTheme.Dive.Growth, as a share 0..1) instead of their picture, and each has its own build (broad, high, deep).
local GROWTH = { coral_warm = 0.5, coral_plum = 0.5, fan_warm = 0.85, fan_gold = 1 }
local BUILDS = {
	fan = { { 1, 1, 1 }, { 1.2, 1.05, 0.3 }, { 1.1, 1.2, 0.35 }, { 0.75, 1.35, 0.75 }, { 1.3, 0.55, 1.25 } }, -- a bush, two flat fans, a whip, a low cushion
	coral = { { 1, 1, 1 }, { 0.8, 1.45, 0.8 }, { 1.3, 0.7, 1.2 } },
}
Ground.Growth = GROWTH

-- A reef is banks: many corals of one kind side by side, tall in the middle, low at the rim, with lanes of sand between.
local BANK = { Across = 78, Along = 132, Bend = 60, Share = 0.27, Ring = 52, Lane = 50, Gap = 0.055, From = 0.42, Core = 0.74, Rim = 0.56, Patch = 40, Same = 0.74 } -- studs across and along a bank; how much of the ground they take; how far a bank reaches round the towers of a scene; how far apart the lanes lie and how wide they are; from which value corals stand, where the tall ones begin and the low rim ends; one kind a patch of so many studs, and this share of it
local BANKS = { "coral_warm", "coral_plum", "coral_warm", "fan_warm", "coral_plum" }
function Ground.bank(x: number, z: number): number -- 0 sand .. 1 the middle of a bank
	local bend = noise(x / 170, z / 170, 15.5) * BANK.Bend
	local v = noise((x + bend) / BANK.Across, (z + bend) / BANK.Along, 17.3) * 1.5 + BANK.Share
	local s = Ground.Scene
	local i, j = math.floor(x / s), math.floor(z / s)
	local own = KINDS.reefs
	if hash(i, j, 4) <= own.full then
		local name = own.scenes[1 + math.floor(hash(i, j, 5) * #own.scenes)]
		if name ~= "longship" then
			local cx, cz = (i + 0.3 + 0.4 * hash(i, j, 1)) * s, (j + 0.3 + 0.4 * hash(i, j, 2)) * s
			v = max(v, 1.15 * (1 - sqrt((x - cx) ^ 2 + (z - cz) ^ 2) / BANK.Ring))
		end
	end
	return clamp(v, 0, 1) * smooth(BANK.Gap * 0.4, BANK.Gap * 1.6, abs(noise(x / BANK.Lane, z / BANK.Lane, 19.1)))
end
local function grow(t: Thing)
	local plain = GROWTH[t.kind]
	if plain then
		if hash(t.x, t.z, 21) < plain then
			local near = hash(math.floor(t.x / 42), math.floor(t.z / 42), 22) -- neighbours often share a colour
			t.tone = if hash(t.x, t.z, 23) < 0.55 then near else hash(t.x, t.z, 24)
		end
		local list = if string.sub(t.kind, 1, 3) == "fan" then BUILDS.fan else BUILDS.coral
		local b = list[1 + math.floor(hash(t.x, t.z, 25) * #list)]
		t.build = { b[1] * (0.86 + 0.28 * hash(t.x, t.z, 26)), b[2] * (0.84 + 0.32 * hash(t.x, t.z, 27)), b[3] * (0.86 + 0.28 * hash(t.x, t.z, 28)) }
	end
end

function Ground.flow(x: number, z: number): number -- which way the weed is pulled
	return noise(x / 1400, z / 1400, 6.6) * 5
end

local function kindAt(land: Land, x: number, z: number, skins: any, night: any): any
	return if night then BLACK else skins[land.region(x, z)] or skins.orchard
end

local function deepOf(y: number, chance: number): boolean -- dark ground? between Lit and Dark both kinds mix
	return -y > Ground.Lit + (Ground.Dark - Ground.Lit) * chance
end

local function kindOf(land: Land, x: number, z: number)
	for _, h in HARBOURS do
		if (x - h[1]) ^ 2 + (z - h[2]) ^ 2 < h[3] * h[3] then
			return KINDS.harbour
		end
	end
	local region = land.region(x, z)
	if region == "orchard" and (x - WINE[1]) ^ 2 + (z - WINE[2]) ^ 2 < WINE[3] * WINE[3] then
		return KINDS.wine
	end
	return KINDS[region] or KINDS.orchard
end

local function put(list: { Thing }, land: Land, kind: string, x: number, z: number, yaw: number, size: number, down: number?, lean: number?): Thing
	local gx, gz = (land.floor(x + 5, z) - land.floor(x - 5, z)) / 10, (land.floor(x, z + 5) - land.floor(x, z - 5)) / 10
	local t = { kind = kind, x = x, y = land.floor(x, z) - (down or 0), z = z, yaw = yaw, size = size, lean = lean or 0, gx = gx, gz = gz }
	table.insert(list, t)
	return t
end

-- A heap is stiff and the ground bends away under it: it goes down until its rim is in the sand all round, or there is no dark gap under its edge.
local RIM = { Out = 11, Skirt = 0.9, Most = 2.6 } -- studs at size 1: how far out the rim lies, how deep it reaches by itself, how far down the heap may go
local function bed(t: Thing, land: Land): boolean
	local r, gap = RIM.Out * t.size, 0
	for k = 0, 7 do
		local dx, dz = r * math.cos(k * math.pi / 4), r * math.sin(k * math.pi / 4)
		gap = max(gap, t.y + t.gx * dx + t.gz * dz - land.floor(t.x + dx, t.z + dz))
	end
	t.down = max(gap - RIM.Skirt * t.size, 0)
	return t.down :: number <= RIM.Most * t.size
end

local function set(list: { Thing }, land: Land, kind: string, x: number, z: number, yaw: number, size: number, close: boolean?): Thing? -- close = it stands among others, without a heap of its own
	local y = land.floor(x, z)
	if -y < (NEEDS[kind] or 9) * size or not land.free(x, z) or PLANT[kind] and -y > Ground.Dark or not LIES[kind] and Ground.way(x, z) > 0 then
		return nil
	end
	local steep = not close and (HEAP[kind] or FEET[kind])
	-- it stands as deep in the slope as its lower side needs
	local r = Ground.Wide[kind] * size * 0.55
	local low = min(land.floor(x + r, z), land.floor(x - r, z), land.floor(x, z + r), land.floor(x, z - r))
	if y - low > r * 1.3 then
		return nil -- on a wall nothing stands
	end
	local lean = (LEAN[kind] or 0) * (hash(x, z, 3) * 2 - 1)
	if kind == "anchor" or kind == "anchor_bronze" then -- it has fallen over, or at least half: upright they look like crosses on graves
		lean = LEAN[kind] * (if lean < 0 then -1 else 1) * (0.7 + 0.3 * hash(x, z, 7))
	end
	if PLANT[kind] and kind ~= "tree" then
		yaw, lean = Ground.flow(x, z) + (hash(x, z, 4) - 0.5) * 0.7, (BENDS[land.region(x, z)] or 0.14) * (0.8 + 0.4 * hash(x, z, 5))
	end
	local t = put(list, land, kind, x, z, yaw, size, if LIES[kind] then 0 else min((y - low) * 0.8, 5) + 0.35 * size, lean)
	grow(t)
	if steep then
		for _, foot in FEET[kind] or { { 0, 0, Ground.Wide[kind] * (HEAP[kind] or 1) } } do
			local c, sn = math.cos(yaw), math.sin(yaw)
			local heap = put(list, land, "drift", x + (foot[1] * c + foot[2] * sn) * size, z + (foot[2] * c - foot[1] * sn) * size, hash(x, z, 6) * 6.28, min(foot[3] * size / 10 * 1.15, 1.7))
			if not bed(heap, land) then
				heap.size *= 0.6
				if not bed(heap, land) then
					table.remove(list)
				end
			end
		end
	end
	return t
end

-- One square of a reef's bank: nine places, each with its coral.
local function banks(list: { Thing }, i: number, j: number, land: Land, near: { Thing })
	local s = Ground.Small
	for k = 0, 8 do
		local px, pz = (i + (k % 3 + 0.5 + 0.7 * (hash(i, j, 160 + k) - 0.5)) / 3) * s, (j + (math.floor(k / 3) + 0.5 + 0.7 * (hash(i, j, 170 + k) - 0.5)) / 3) * s
		local b = Ground.bank(px, pz)
		if b < BANK.From or not land.free(px, pz) then
			continue
		end
		local p, q = math.floor(px / BANK.Patch), math.floor(pz / BANK.Patch)
		local kind = BANKS[1 + math.floor((if hash(i, j, 180 + k) < BANK.Same then hash(p, q, 151) else hash(i, j, 190 + k)) * #BANKS)]
		local h = hash(i, j, 200 + k)
		local size = if b > BANK.Core then 1.15 + 0.75 * h elseif b > BANK.Rim then 0.8 + 0.5 * h else 0.5 + 0.35 * h
		local room = true
		for _, t in near do
			local r = Ground.Wide[t.kind] * t.size * (if t.kind == "reef_arch" then 0.75 else 0.5) + Ground.Wide[kind] * size * 0.3
			if (t.x - px) ^ 2 + (t.z - pz) ^ 2 < r * r then
				room = false
				break
			end
		end
		if room then
			local t = set(list, land, kind, px, pz, hash(i, j, 210 + k) * 6.28, size, true)
			if t and t.build then
				local own = t.build :: { number }
				if b > BANK.Core then -- tall in the middle
					own[2] *= 1.25
				elseif b <= BANK.Rim then -- low plates at the rim: they lean out over the sand
					local gx, gz = Ground.bank(px + 4, pz) - b, Ground.bank(px, pz + 4) - b
					own[1], own[2], own[3] = own[1] * 1.35, math.min(own[2], 1) * 0.75, own[3] * 1.35
					t.yaw, t.lean = math.atan2(-gx, -gz), 0.12 + 0.2 * h
				end
			end
		end
	end
end

-- bank(x, z) is also asked by the fish that live among the corals.
function Ground.scene(i: number, j: number, land: Land): { Thing }
	local list: { Thing } = {}
	local s = Ground.Scene
	local x, z = (i + 0.3 + 0.4 * hash(i, j, 1)) * s, (j + 0.3 + 0.4 * hash(i, j, 2)) * s
	local y = land.floor(x, z)
	if y > -24 or not land.free(x, z) then
		return list
	end
	local own = if Ground.drop(x, z) > 0.5 then DROP elseif deepOf(y, hash(i, j, 3)) and land.region(x, z) ~= "sunless" then NIGHT else kindOf(land, x, z)
	if hash(i, j, 4) > own.full then
		return list
	end
	local name = own.scenes[1 + math.floor(hash(i, j, 5) * #own.scenes)]
	if FINDS[name] and hash(i, j, 7) > own.finds then -- a ship or a whale is a find, not a stone
		name = own.scenes[1]
	end
	local parts = SCENES[name]
	-- it lies along the slope: walls and rows follow the ground's own lines
	local gx, gz = land.floor(x + 14, z) - land.floor(x - 14, z), land.floor(x, z + 14) - land.floor(x, z - 14)
	local turn = if gx * gx + gz * gz > 4 then math.atan2(gx, gz) else hash(i, j, 6) * 2 * math.pi
	local c, sn = math.cos(turn), math.sin(turn)
	for k, part in parts do
		local px, pz = x + part[2] * c + part[3] * sn, z - part[2] * sn + part[3] * c
		set(list, land, part[1], px, pz, turn + (part[4] or hash(i, j, 10 + k) * 2 * math.pi), part[5] * (0.92 + 0.16 * hash(i, j, 30 + k)))
	end
	return list
end

-- near = the large things round here (scene of this square and its neighbours): the small ones leave them room.
function Ground.strewn(i: number, j: number, land: Land, near: { Thing }): { Thing }
	local list: { Thing } = {}
	local s = Ground.Small
	local x, z = (i + 0.15 + 0.7 * hash(i, j, 41)) * s, (j + 0.15 + 0.7 * hash(i, j, 42)) * s
	local y = land.floor(x, z)
	if y > -9 or not land.free(x, z) then
		return list
	end
	local own = if Ground.drop(x, z) > 0.5 then DROP elseif deepOf(y, hash(i, j, 43)) then NIGHT else kindOf(land, x, z)
	if own == KINDS.reefs then
		banks(list, i, j, land, near)
	end
	local among = #list > 0
	local thick = noise(x / 130, z / 130, 12.6) + 0.5 -- thickets and clearings
	local h = hash(i, j, 44)
	local from = if thick > 0.5 then own.green else own.bare
	local most = if thick > 0.62 then 3 elseif thick > 0.5 then 2 elseif h < 0.62 then 1 else 0
	local main = from[1 + math.floor(hash(math.floor(x / 70), math.floor(z / 70), 45) * #from)] -- neighbours are of one kind, as plants are
	for k = 1, if among then 0 else most do
		local kind = if k == 1 or hash(i, j, 50 + k) < 0.5 then main else from[1 + math.floor(hash(i, j, 60 + k) * #from)]
		local px, pz = x + (hash(i, j, 70 + k) - 0.5) * 20, z + (hash(i, j, 80 + k) - 0.5) * 20
		local size = 0.7 + 0.75 * hash(i, j, 90 + k) ^ 1.6
		local room = true
		for _, t in near do
			local r = (Ground.Wide[t.kind] * t.size + Ground.Wide[kind] * size) * 0.85
			if (t.x - px) ^ 2 + (t.z - pz) ^ 2 < r * r then
				room = false
				break
			end
		end
		for _, t in list do
			local r = (Ground.Wide[t.kind] * t.size + Ground.Wide[kind] * size) * 0.6
			if (t.x - px) ^ 2 + (t.z - pz) ^ 2 < r * r then
				room = false
				break
			end
		end
		if room then
			set(list, land, kind, px, pz, hash(i, j, 100 + k) * 2 * math.pi, size)
		end
	end
	local skin = kindAt(land, x, z, SKINS, deepOf(y, hash(i, j, 43)))
	for k = 1, 2 do -- the ground is never just a plane
		if not among and hash(i, j, 110 + k) < 0.55 then
			local px, pz = (i + hash(i, j, 112 + k)) * s, (j + hash(i, j, 114 + k)) * s
			if land.free(px, pz) and land.floor(px, pz) < -9 then
				local kind = skin.wide[1 + math.floor(hash(i, j, 116 + k) * #skin.wide)]
				local yaw = if kind == "ripples" then Ground.flow(px, pz) + 1.57 + (hash(i, j, 118 + k) - 0.5) * 0.5 else hash(i, j, 118 + k) * 6.28
				local size = 0.7 + 0.8 * hash(i, j, 120 + k)
				local r, mid = Ground.Wide[kind] * size * 0.9, land.floor(px, pz)
				local bent = max(abs((land.floor(px + r, pz) + land.floor(px - r, pz)) / 2 - mid), abs((land.floor(px, pz + r) + land.floor(px, pz - r)) / 2 - mid))
				if bent < 0.9 then -- a stiff piece lies badly on a crest or in a fold
					put(list, land, kind, px, pz, yaw, size)
				elseif bent < 3 then
					put(list, land, kind, px, pz, yaw, size * 0.5)
				end
			end
		end
	end
	return list
end

-- Short weed and small starfish: only round the diver's own feet.
function Ground.fine(i: number, j: number, land: Land): { Thing }
	local list: { Thing } = {}
	local s = Ground.Fine
	local x, z = (i + hash(i, j, 131)) * s, (j + hash(i, j, 132)) * s
	local y = land.floor(x, z)
	if y > -7 or not land.free(x, z) then
		return list
	end
	local skin = kindAt(land, x, z, SKINS, deepOf(y, hash(i, j, 133)))
	local kind = skin.fine[1 + math.floor(hash(i, j, 134) * #skin.fine)]
	local size = 0.7 + 0.9 * hash(i, j, 136)
	if hash(i, j, 137) < (if kind == "stars" then 0.35 else 0.7) then -- bare sand between them
		put(list, land, kind, x, z, hash(i, j, 135) * 6.28, if kind == "stars" then size * 0.3 else size)
	end
	return list
end

-- What lives on the ground itself: crabs that run, flatfish that start up. One in most squares of Crawl studs.
Ground.Crawl = 30
function Ground.crawler(i: number, j: number, land: Land): Thing?
	local s = Ground.Crawl
	local x, z = (i + 0.1 + 0.8 * hash(i, j, 141)) * s, (j + 0.1 + 0.8 * hash(i, j, 142)) * s
	local y = land.floor(x, z)
	if hash(i, j, 143) > 0.72 or y > -9 or not land.free(x, z) then
		return nil
	end
	local h, region = hash(i, j, 144), land.region(x, z)
	-- (no giant clams until they have a better model: this one reads as folded strips)
	local kind = if region == "storm" or region == "sunless" or h > 0.55 then "crab" else "flatfish"
	if h > 0.85 then
		return nil
	end
	return put({}, land, kind, x, z, hash(i, j, 145) * 6.28, 0.7 + 0.7 * hash(i, j, 146))
end

return Ground
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveRules', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what the water does to a body: breath, cold, pressure, weight, the measure of what is given. Pure numbers, no instances.
-- Dependencies: DiveConfig.
-- Public: way(state, env) and pain(state, env) = what the way up costs in breath and in health; new(vigor), step(state, env, dt) -> harm (share of full health lost), band(depth) -> index, share; limit(kit), kit(counts) -> Kit,
--   drift(depth, load, armour, extra) -> studs/s, tumbled(state), struck(state), heard(heed, inside, safe, effort, lamp, dt) -> heed, kick(state) -> boolean, full(state),
--   way(state, env) -> breath the way up to the air costs from here.

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local B, P, C, W, G = Config.Breath, Config.Pressure, Config.Cold, Config.Weight, Config.Guard

export type Kit = { press: number, cold: number, pry: number }
export type Env = {
	under: boolean, -- the mouth is under water
	wet: boolean, -- any of the body is
	depth: number, -- under the still water
	effort: number, -- 0 still, 1 swimming, 2 strong strokes
	region: string, night: boolean, byShip: boolean,
	kit: Kit,
	breath: number, cold: number, press: number, -- the goddess's boons, 1 = unchanged
	extra: number, -- finds taken past what is given
}
export type State = {
	breath: number, vigor: number, cold: number,
	greased: number, wort: number, -- seconds left
	hardy: number?, -- [ElysiumCards] a card slows the cold down
	squeezed: number, -- studs too deep
	still: number?, -- [ElysiumJobPerks] a perk makes still lungs use less
	lungs: number?, -- [ElysiumAbilities] a card makes the breath last longer
}

local Rules = {}

function Rules.new(vigor: number): State
	return { breath = math.min(B.Most, B.Full + vigor * B.PerVigor), vigor = vigor, cold = 0, greased = 0, wort = 0, squeezed = 0 }
end

local function numb(s: State): number
	return math.clamp((s.cold - C.Numb) / (1 - C.Numb), 0, 1)
end

function Rules.full(s: State): number
	local most = math.min(B.Most, B.Full + s.vigor * B.PerVigor) * (s.lungs or 1) -- [ElysiumAbilities]
	if s.wort > 0 then
		most += Config.Use.Lungwort.breath
	end
	return most * (1 + (C.NumbBreath - 1) * numb(s))
end

function Rules.speed(s: State): number
	return 1 + (C.NumbSpeed - 1) * numb(s)
end

-- Which water this is, and how far into it, 0..1.
function Rules.band(depth: number): (number, number)
	local bands = Config.Bands
	for i = #bands, 1, -1 do
		if depth >= bands[i].from then
			local after = bands[i + 1]
			return i, if after then (depth - bands[i].from) / (after.from - bands[i].from) else 1
		end
	end
	return 1, 0
end

-- The best of what the pack holds.
function Rules.kit(has: (string) -> boolean): Kit
	local kit = { press = 0, cold = 1, pry = 1 }
	for id, gives in Config.Kit :: { [string]: any } do
		if has(id) then
			kit.press = math.max(kit.press, gives.press or 0)
			kit.cold = math.min(kit.cold, gives.cold or 1)
			kit.pry = math.min(kit.pry, gives.pry or 1)
		end
	end
	return kit
end

function Rules.limit(kit: Kit, boon: number): number
	return (P.Limit + kit.press) / boon
end

function Rules.step(s: State, env: Env, dt: number): number
	local harm = 0
	s.greased, s.wort = math.max(0, s.greased - dt), math.max(0, s.wort - dt)

	if env.wet then
		local seconds = (C.Seconds :: { [string]: number })[env.region] or 400
		local rate = (1 + math.max(0, env.depth) / C.Depth) / seconds * env.kit.cold * env.cold * (s.hardy or 1) -- [ElysiumCards]
		rate *= if env.night then C.Night else 1
		rate *= if s.greased > 0 then Config.Use.GooseGrease.cold else 1
		rate *= Config.Given.Cold ^ env.extra
		s.cold = math.min(1, s.cold + rate * dt)
		if s.cold >= 1 then
			harm += C.Hurt * dt
		end
	else
		s.cold = math.max(0, s.cold - dt / C.Warm)
	end

	local full = Rules.full(s)
	s.squeezed = if env.under then math.max(0, env.depth - Rules.limit(env.kit, env.press)) else 0
	if env.under then
		local rate = if env.effort >= 2 then B.Strong elseif env.effort >= 1 then B.Swim else B.Idle * (s.still or 1) -- [ElysiumJobPerks]
		rate *= env.breath * 2 ^ (s.squeezed / P.Breath)
		s.breath = math.min(s.breath, full) - rate * dt
		if s.breath <= 0 then
			s.breath = 0
			harm += B.Drown * dt
		end
		if s.squeezed > P.HurtFrom then
			harm += P.Hurt * dt
		end
	else
		s.breath = math.min(full, s.breath + full / (if env.byShip then B.RefillByShip else B.Refill) * dt)
	end
	return harm
end

-- What the straight way up costs, in seconds of breath, with quiet strokes. Deep down that is far more than the clock says, because every breath is shorter there.
function Rules.way(s: State, env: Env): number
	local limit, speed = Rules.limit(env.kit, env.press), Config.Move.Under * Rules.speed(s)
	local near = math.min(env.depth, limit)
	local squeezed = env.depth - near
	local deep = if squeezed > 0 then P.Breath / math.log(2) * (2 ^ (squeezed / P.Breath) - 1) else 0
	return (near + deep) / speed * B.Swim * env.breath
end

-- What the straight way up still costs a crushed chest, as a share of full health.
function Rules.pain(s: State, env: Env): number
	local over = env.depth - Rules.limit(env.kit, env.press) - P.HurtFrom
	return math.max(0, over) / (Config.Move.Under * Rules.speed(s)) * P.Hurt
end

-- Falling (below 0) or rising of a body that does nothing.
function Rules.drift(depth: number, load: number, armour: number, extra: number): number
	local up = if depth < W.Even then W.Rise * (1 - depth / W.Even) else -W.Sink * math.min(1, (depth - W.Even) / W.Even)
	up -= W.Armour * math.clamp((armour - W.ArmourFrom) / (W.ArmourFull - W.ArmourFrom), 0, 1)
	up -= W.Pack * math.clamp((load - W.PackFrom) / (1 - W.PackFrom), 0, 1.5)
	return up - Config.Given.Pull * extra
end

-- Share of speed left under that weight.
function Rules.burden(load: number, armour: number): number
	local a = math.clamp((armour - W.ArmourFrom) / (W.ArmourFull - W.ArmourFrom), 0, 1)
	local p = math.clamp((load - W.PackFrom) / (1 - W.PackFrom), 0, 1)
	return 1 - W.Slow * math.max(a, p)
end

function Rules.tumbled(s: State)
	s.breath = math.max(0, s.breath - B.Tumbled)
end

-- How much the leviathan of a place has heard, after dt more. inside = in the place she holds; safe = in air under a roof, where she can't reach.
function Rules.heard(heed: number, inside: boolean, safe: boolean, effort: number, lamp: boolean, dt: number): number
	local rate = if not inside then -G.Out elseif safe or effort <= 0 then -G.Still elseif effort >= 2 then G.Strong else G.Swim
	if inside and lamp and not safe then
		rate += G.Lamp
	end
	return math.clamp(heed + rate * dt, 0, 1)
end

function Rules.struck(s: State)
	s.breath = math.max(0, s.breath - B.Struck)
end

function Rules.kick(s: State): boolean
	if s.breath <= B.Kick then
		return false
	end
	s.breath -= B.Kick
	return true
end

return Rules
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveMove', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a swimmer moves: strokes that push and let go, gliding, sinking, duck dives, waves that roll you, the leap out. Pure numbers.
-- Dependencies: DiveConfig, DiveRules (drift, burden).
-- Public: new(), step(state, input, env, dt) -> vx, vy, vz (what the body's speed becomes); facing(from, find, yaw, front?), take(state, input, from, find, yaw, lift) (sets the input so that the hands come to a find and the body keeps away); state.mode, .phase, .pitch, .yaw, .roll for the pose.

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local Rules = require((script.Parent :: any):WaitForChild("DiveRules")) :: any
local M, V = Config.Move, Config.Wave

export type Input = {
	x: number, y: number, z: number, -- where the player wants to go, world space, length 0..1; y from the look and the keys
	strong: boolean, kick: boolean, down: boolean,
	strike: number?, tip: number?, -- a blow under water: the yaw it goes to, and how far the look is raised (radians)
	take: number?, lift: number?, -- both hands at a find: the way the body faces meanwhile; how far it is lifted
}
export type Env = {
	y: number, -- the middle of the body
	surface: number, level: number, -- the water here now, and without its waves
	slope: number, slopeX: number, slopeZ: number, -- how steep the water stands, and which way it falls
	cx: number, cz: number, -- the sea's stream
	hx: number, hz: number, -- thrown by a leviathan's blow: no stroke beats it
	floor: number, -- the ground below
	load: number, armour: number, extra: number, speed: number, stone: boolean,
}
-- tread, breast, crawl at the surface; under, strong, glide, sink below it; tumble; leap for one step on the way out
export type State = {
	mode: string, vx: number, vy: number, vz: number, phase: number, pitch: number, yaw: number, roll: number,
	tumble: number, again: number, kick: number, kicked: number, out: boolean, plunge: number, time: number,
	was: number?, rise: number, riding: boolean, -- where the water stood a step ago, and how fast it climbs or falls under the swimmer
}

local Move = {}

function Move.new(): State
	return {
		mode = "tread", vx = 0, vy = 0, vz = 0, phase = 0, pitch = 0, yaw = 0, roll = 0,
		tumble = 0, again = 0, kick = 0, kicked = 0, out = false, plunge = 0, time = 0, rise = 0, riding = false,
	}
end

local function toward(v: number, want: number, rate: number, dt: number): number
	return v + (want - v) * (1 - math.exp(-rate * dt))
end

local function turn(v: number, want: number, rate: number, dt: number): number
	local d = (want - v + math.pi) % (2 * math.pi) - math.pi
	return v + d * (1 - math.exp(-rate * dt))
end

-- The way to face a find, settled once: whoever is right over it keeps their own. front = the way it opens: nobody reaches through a lid.
function Move.facing(from: Vector3, find: Vector3, yaw: number, front: Vector3?): number
	local dx, dz = find.X - from.X, find.Z - from.Z
	local own = if dx * dx + dz * dz > 0.8 then math.atan2(-dx, -dz) else yaw
	if front then
		local before = math.atan2(front.X, front.Z)
		return before + math.clamp((own - before + math.pi) % (2 * math.pi) - math.pi, -M.Take.Front, M.Take.Front)
	end
	return own
end

-- Never feet first and never too close: the body hangs an arm's length behind and above the find, head over the rim, and comes upright as it lifts it (lift 0..1).
function Move.take(s: State, input: Input, from: Vector3, find: Vector3, yaw: number, lift: number)
	local T = M.Take
	local back, up = T.Back[1] + (T.Back[2] - T.Back[1]) * lift, T.Up[1] + (T.Up[2] - T.Up[1]) * lift
	local sn, c = math.sin(yaw), math.cos(yaw)
	local x, y, z = find.X + sn * back - c * T.Side - from.X - s.vx * T.Brake, find.Y + up - from.Y - s.vy * T.Brake, find.Z + c * back + sn * T.Side - from.Z - s.vz * T.Brake
	local far = math.sqrt(x * x + y * y + z * z)
	local k = math.min(1, far / T.Near) / math.max(far, 0.1)
	input.x, input.y, input.z, input.take, input.lift = x * k, y * k, z * k, yaw, lift
	input.strong, input.kick, input.down = false, false, false
end

-- A stroke pushes for part of its cycle: strongest where legs snap shut (breast, under), twice a cycle in the crawl.
local function pulse(mode: string, phase: number): number
	local a = phase * 2 * math.pi
	if mode == "crawl" then
		return math.cos(a * 2)
	elseif mode == "strong" then
		return math.sin(a * 2)
	end
	return math.cos(a - 5.4)
end

function Move.step(s: State, input: Input, env: Env, dt: number): (number, number, number)
	s.time += dt
	s.again, s.kick = math.max(0, s.again - dt), math.max(0, s.kick - dt)
	s.kicked, s.plunge = math.max(0, s.kicked - dt), math.max(0, s.plunge - dt)
	s.out = false

	local depth = env.level - env.y
	local below = env.surface - env.y -- the middle of the body under the moving water
	local rose = s.rise
	s.rise = if s.was and dt > 0 then math.clamp((env.surface - s.was) / dt, -M.RideMost, M.RideMost) else 0
	s.was = env.surface
	local wants = math.sqrt(input.x * input.x + input.y * input.y + input.z * input.z)
	local flat = math.sqrt(input.x * input.x + input.z * input.z)
	-- at the surface until the body means to leave it; back at it only when it has nearly come up: never to and fro between the two
	local top = s.plunge <= 0 and (if s.riding then below < M.Float + 2.2 else below < M.Float + 0.6 and input.y > -0.05)

	-- a crest over the head: rolled under, unless the diver went below it in time
	if s.again <= 0 and below < V.Under and below > -3 and env.surface - env.level > V.Height and env.slope > V.Steep then
		s.tumble, s.again = V.Seconds, V.Again
	end
	if s.tumble > 0 then
		s.tumble -= dt
		s.mode, s.riding = "tumble", false
		local k = s.tumble / V.Seconds
		s.vx = toward(s.vx, env.slopeX * V.Push, 5, dt)
		s.vz = toward(s.vz, env.slopeZ * V.Push, 5, dt)
		s.vy = toward(s.vy, if k > 0.45 then -V.Down else 3, 5, dt)
		s.pitch += dt * 9 * k
		s.roll += dt * 5 * k
		return s.vx + env.hx, s.vy, s.vz + env.hz
	end

	local slow = env.speed * Rules.burden(env.load, env.armour)
	local drift = Rules.drift(math.max(0, depth), env.load, env.armour, env.extra)
	local mode: string
	if top then
		if input.y < -M.Slip and not input.down then -- it follows the look under, without a jolt
			s.vy = math.min(s.vy, 0)
			top, mode = false, "under"
		elseif input.down then -- the duck dive: fold at the hips and go
			s.plunge = 0.55
			s.vy = -M.Plunge * 0.55
			top, mode = false, "under"
		else
			mode = if flat < 0.15 then "tread" elseif input.strong then "crawl" else "breast"
		end
	else
		mode = if wants < 0.15 then (if drift < -3 or env.stone then "sink" else "glide") elseif input.strong then "strong" else "under"
	end
	if input.take and not top then
		mode = "take"
	elseif input.strike and not top and not env.stone then
		mode = "fight"
	end
	s.mode = mode

	if input.kick and s.kick <= 0 and not top and wants > 0.15 then
		s.kick, s.kicked = M.KickEvery, 0.4
		local k = M.Kick * slow / wants
		s.vx, s.vy, s.vz = input.x * k, input.y * k, input.z * k
	end

	local cycle = (M.Cycle :: { [string]: number })[mode] or 0.35
	s.phase = (s.phase + cycle * (if mode == "tread" then 1 else 0.75 + 0.25 * slow) * dt) % 1

	local fade = math.max(M.CurrentLeast, 1 - math.max(0, depth) / M.CurrentFades) * M.Current
	local cx, cz = env.cx * fade, env.cz * fade
	if top then
		local speed = (if mode == "crawl" then M.Crawl else M.Surface) * slow * (1 + M.Pulse * 0.5 * pulse(mode, s.phase))
		s.vx = toward(s.vx, input.x * speed + cx, M.Thrust, dt)
		s.vz = toward(s.vz, input.z * speed + cz, M.Thrust, dt)
		if s.vy - s.rise > M.Leap and below < M.Float + 0.6 then
			s.vy = math.min(M.LeapMost, s.vy * M.LeapUp)
			s.out, s.mode = true, "leap"
			return s.vx + env.hx, s.vy, s.vz + env.hz
		end
		-- too heavy to float: the swimmer has to work, and sinks without it
		local heavy = math.max(0, -drift - 3)
		local sit = (if mode == "crawl" then M.FloatLying elseif mode == "breast" then M.FloatBreast else M.Float) + (if flat > 0.15 then 0.25 else 0.6) * math.min(heavy, 5)
		local lift = math.clamp((below - sit) * M.Pull, -9, 12) - (if flat < 0.15 then heavy * 0.6 else 0)
		-- the swell carries the swimmer: only what comes on top of its own speed has to be swum
		local own = if s.riding then s.vy - rose else s.vy - s.rise
		s.vy = (if own > M.Leap then own else toward(own, lift, 9, dt)) + s.rise
	else
		local speed = (if mode == "strong" then M.Strong else M.Under) * slow * (1 + M.Pulse * pulse(mode, s.phase)) * (if mode == "fight" then Config.Fight.Speed else 1)
		local rate = if wants > 0.15 then M.Thrust else M.Drag
		if s.kicked > 0 then
			rate = 0.6 -- the burst carries on by itself
		end
		local fall = if env.stone then -Config.Weight.Stone else drift
		s.vx = toward(s.vx, input.x * speed + cx, rate, dt)
		s.vz = toward(s.vz, input.z * speed + cz, rate, dt)
		s.vy = toward(s.vy, input.y * speed + fall * (if wants > 0.15 then Config.Weight.Swum else 1), rate, dt)
		if s.plunge > 0 then
			s.vy = math.min(s.vy, -M.Plunge * 0.6)
		end
	end
	s.riding = top
	-- water stops a falling body within a few lengths; a stroke or a stone may still go this fast
	local free = if wants > 0.15 or env.stone or s.plunge > 0 then M.FastMost else M.FastIdle
	if math.abs(s.vy) > free and s.kicked <= 0 and not top then
		s.vy = toward(s.vy, if s.vy > 0 then free else -free, M.Brake, dt)
	end
	local room = env.y - env.floor - M.Belly
	if room < 0 or s.vy < 0 and -s.vy * dt * 6 > room then
		s.vy = math.max(s.vy, -room * 6) -- the ground comes up softly, and lifts whoever is in it
	end

	-- the body lies along its way: 0 upright, a quarter turn lying forward, more with the head down
	local vx, vz = s.vx - cx, s.vz - cz
	local going = math.sqrt(vx * vx + vz * vz)
	local before = s.yaw
	if mode == "take" then
		s.yaw = turn(s.yaw, input.take :: number, M.Turn * 0.6, dt)
	elseif mode == "fight" then
		s.yaw = turn(s.yaw, input.strike :: number, Config.Fight.Rise, dt)
	elseif flat > 0.15 or (going > 2.5 and not top) then
		local tx, tz = if flat > 0.15 then input.x else vx, if flat > 0.15 then input.z else vz
		s.yaw = turn(s.yaw, math.atan2(-tx, -tz), if top then M.TurnTop else M.Turn, dt)
	end
	local lie: number
	if mode == "take" then
		lie = M.Take.Lie[1] + (M.Take.Lie[2] - M.Take.Lie[1]) * (input.lift or 0)
	elseif mode == "fight" then
		lie = math.clamp(-(input.tip or 0), -Config.Fight.Tip, Config.Fight.Tip) -- the blow goes where the look goes
	elseif mode == "tread" then
		lie = 0.1
	elseif mode == "crawl" then
		lie = M.CrawlLie
	elseif mode == "breast" then
		lie = 1.18 + 0.14 * math.sin(s.phase * 2 * math.pi)
	elseif mode == "sink" then
		lie = if env.stone then 2.75 else 0.2
	elseif s.plunge > 0 then
		lie = 2.7
	elseif mode == "glide" and going < 3 and math.abs(s.vy) < 6 then
		lie = 0.35
	else
		lie = math.pi / 2 - math.atan2(s.vy, math.max(going, 0.01))
	end
	s.pitch = turn(s.pitch, lie, if mode == "fight" then Config.Fight.Rise elseif s.plunge > 0 then 6.5 else 4.2, dt)
	local bank = ((s.yaw - before + math.pi) % (2 * math.pi) - math.pi) / math.max(dt, 1e-4)
	s.roll = turn(s.roll, if top then 0 else math.clamp(bank * 0.16, -0.5, 0.5), 4, dt)
	return s.vx + env.hx, s.vy, s.vz + env.hz
end

return Move
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.SwimPose', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the whole body in the water: treading, breaststroke, crawl, dolphin kick, glide, sinking, rolled by a wave, hauling out.
-- Dependencies: none. The root itself is tilted by DiveClient; these angles are the body's own (degrees, WeaponAnims order).
-- Public: new(), update(state, dt, input) -> pose { [joint] = { x, y, z } }. The table is reused every frame.

export type Input = {
	mode: string, phase: number, speed: number, -- DiveMove's state
	turn: number, -- how hard the body is turning, -1..1
	given: { [string]: Angles }?, -- somebody else's pose, taken as it is and only eased in: WaterEdge's climb and flat dive
	strain: number, -- 0 calm, 1 out of breath
	blow: number?, -- fighting: seconds since this blow began to cut, negative while it winds up (without it the legs only answer the first one)
	armed: boolean?, stone: boolean?,
	lift: number?, -- mode take: 0 both hands at the find, 1 it is held up before the face
}
export type Angles = { number }
export type State = { pose: { [string]: Angles }, want: { [string]: Angles }, time: number, seed: number, mode: string, since: number, phase: number, half: number }

local SwimPose = {}
local TAU = math.pi * 2
local JOINTS = { "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }

function SwimPose.new(): State
	local pose, want = {}, {}
	for _, j in JOINTS do
		pose[j], want[j] = { 0, 0, 0 }, { 0, 0, 0 }
	end
	return { pose = pose, want = want, time = 0, seed = math.random() * 40, mode = "", since = 0, phase = 0, half = 0 }
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Reads a row of keys { time, value } on a closed cycle, eased between them.
local function cycle(keys: { Angles }, u: number): number
	u %= 1
	local n = #keys
	for i = 1, n do
		local a = keys[i]
		local b = keys[i % n + 1]
		local to = if i == n then b[1] + 1 else b[1]
		local at = if i == n and u < keys[1][1] then u + 1 else u
		if at >= a[1] and at <= to then
			return a[2] + (b[2] - a[2]) * smooth((at - a[1]) / math.max(1e-4, to - a[1]))
		end
	end
	return keys[n][2]
end

local function set(w: { [string]: Angles }, j: string, x: number, y: number, z: number)
	local a = w[j]
	a[1], a[2], a[3] = x, y, z
end

-- both sides alike; the left mirrors turn and spread
local function pair(w: { [string]: Angles }, j: string, x: number, y: number, z: number)
	set(w, "R" .. j, x, y, z)
	set(w, "L" .. j, x, -y, -z)
end

-- No two sides of a body do quite the same: the left hand a breath behind the right, and which of them leads drifts from stroke to stroke.
local function uneven(t: number): number
	return 0.014 + 0.012 * math.sin(t * 0.61)
end

-- Breaststroke. Glide long, pull wide, hands under the chin, shoot forward as the legs snap shut.
local ARM_X = { { 0, 176 }, { 0.3, 174 }, { 0.44, 150 }, { 0.58, 84 }, { 0.68, 58 }, { 0.8, 104 }, { 0.92, 168 } }
local ARM_Z = { { 0, -4 }, { 0.3, -2 }, { 0.44, 42 }, { 0.58, 58 }, { 0.68, 12 }, { 0.8, -8 }, { 0.92, -6 } }
local ELBOW = { { 0, 4 }, { 0.3, 6 }, { 0.44, 24 }, { 0.58, 74 }, { 0.68, 124 }, { 0.8, 96 }, { 0.92, 18 } }
local HIP_X = { { 0, -6 }, { 0.5, -8 }, { 0.68, 38 }, { 0.78, 50 }, { 0.88, 18 }, { 0.96, -4 } }
local HIP_Z = { { 0, 2 }, { 0.5, 4 }, { 0.68, 20 }, { 0.78, 34 }, { 0.88, 36 }, { 0.96, 6 } }
local KNEE = { { 0, -5 }, { 0.5, -8 }, { 0.68, -98 }, { 0.78, -112 }, { 0.88, -34 }, { 0.96, -4 } }
local FOOT = { { 0, -52 }, { 0.5, -44 }, { 0.7, 4 }, { 0.82, 18 }, { 0.92, -30 } }

local function breast(w: { [string]: Angles }, u: number, t: number)
	local lift = cycle({ { 0, 0 }, { 0.36, 0 }, { 0.6, 1 }, { 0.72, 0.8 }, { 0.9, 0 } }, u)
	local late = uneven(t)
	set(w, "R", -5 * lift + 5 * cycle({ { 0, 0.4 }, { 0.3, 0 }, { 0.8, 0 }, { 0.92, 1 } }, u), 2 * math.sin(t * 0.8), 2.5 * math.sin(t * 0.53))
	set(w, "W", 10 + lift * 19, 3 * math.sin(t * 0.53), 0)
	set(w, "N", 32 + lift * 13, 5 * math.sin(t * 0.41), 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		local v = u - (i - 1) * late
		set(w, side .. "S", cycle(ARM_X, v), 0, s * cycle(ARM_Z, v))
		set(w, side .. "E", cycle(ELBOW, v), 0, 0)
		set(w, side .. "W", 6 + 10 * lift, 0, 0)
		local q = v - 0.01 * i
		set(w, side .. "H", cycle(HIP_X, q), 0, s * cycle(HIP_Z, q))
		set(w, side .. "K", cycle(KNEE, q), 0, 0)
		set(w, side .. "A", cycle(FOOT, q - 0.015), 0, 0)
	end
end

-- Under water nobody has to come up for the head: both hands pull all the way down to the thighs, the body slides on with the arms at its sides,
-- then the hands creep up along the belly and shoot forward as the legs snap shut. Two pushes, two long slides (it lasts two beats of DiveMove), and a wave through the back after each.
local LONG_X = { { 0, 178 }, { 0.2, 176 }, { 0.3, 148 }, { 0.39, 96 }, { 0.47, 46 }, { 0.55, 6 }, { 0.68, 0 }, { 0.78, 34 }, { 0.86, 112 }, { 0.95, 174 } }
local LONG_Z = { { 0, -4 }, { 0.2, -2 }, { 0.3, 38 }, { 0.39, 54 }, { 0.47, 30 }, { 0.55, 8 }, { 0.68, 9 }, { 0.78, -2 }, { 0.86, -9 }, { 0.95, -5 } }
local LONG_E = { { 0, 3 }, { 0.2, 6 }, { 0.3, 26 }, { 0.39, 78 }, { 0.47, 62 }, { 0.55, 12 }, { 0.68, 8 }, { 0.78, 108 }, { 0.86, 104 }, { 0.95, 12 } }
local LONG_HIP = { { 0, -7 }, { 0.2, -2 }, { 0.42, -12 }, { 0.54, 13 }, { 0.64, -6 }, { 0.8, 62 }, { 0.87, 40 }, { 0.94, -9 } }
local LONG_OUT = { { 0, 1 }, { 0.64, 3 }, { 0.79, 36 }, { 0.87, 54 }, { 0.945, 1 } } -- the knees open, the feet are thrown wide, then both snap together
local LONG_KNEE = { { 0, -5 }, { 0.2, -10 }, { 0.4, -14 }, { 0.5, -40 }, { 0.6, -6 }, { 0.68, -24 }, { 0.8, -128 }, { 0.87, -36 }, { 0.94, -14 }, { 0.98, -3 } }
local LONG_FOOT = { { 0, -56 }, { 0.5, -34 }, { 0.6, -58 }, { 0.72, -20 }, { 0.8, 22 }, { 0.92, 16 }, { 0.985, -62 } } -- the feet push until the legs are shut, then flick out last
local HIPS = { { 0, 9 }, { 0.18, -2 }, { 0.38, -14 }, { 0.54, 11 }, { 0.68, -3 }, { 0.82, -12 }, { 0.93, 15 } }
local CHEST = { { 0.02, -7 }, { 0.2, 2 }, { 0.36, 9 }, { 0.5, 2 }, { 0.6, -5 }, { 0.72, 5 }, { 0.84, 7 }, { 0.95, -6 } }
local HEAD = { { 0.02, 9 }, { 0.2, 15 }, { 0.38, 31 }, { 0.55, 20 }, { 0.7, 24 }, { 0.86, 26 }, { 0.96, 6 } }

local function long(w: { [string]: Angles }, u: number, t: number)
	local late, sway = uneven(t), math.sin(t * 0.47)
	set(w, "R", cycle(HIPS, u), 3 * math.sin(t * 0.7), 2.5 * sway)
	set(w, "W", cycle(CHEST, u), 4 * sway, 0)
	set(w, "N", cycle(HEAD, u), 7 * math.sin(t * 0.39), 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		local v = u - (i - 1) * late
		set(w, side .. "S", cycle(LONG_X, v) + (if i == 1 then 0 else 3 * sway), 0, s * cycle(LONG_Z, v))
		set(w, side .. "E", cycle(LONG_E, v), 0, 0)
		set(w, side .. "W", 14 * cycle({ { 0.24, 0 }, { 0.4, 1 }, { 0.56, -1 }, { 0.72, 0 } }, v), 0, 0)
		local q = u - (2 - i) * late -- the legs start with the other side
		set(w, side .. "H", cycle(LONG_HIP, q), 0, s * cycle(LONG_OUT, q))
		set(w, side .. "K", cycle(LONG_KNEE, q), 0, 0)
		set(w, side .. "A", cycle(LONG_FOOT, q), 0, 0)
	end
end

-- Front crawl: one arm pulls under the body while the other comes over the water, the chest rolls with them.
local function crawlArm(w: { [string]: Angles }, side: string, u: number)
	u %= 1
	-- 0 the hand enters ahead, 0.55 it leaves at the hip, then over the water, elbow high
	local pull = u < 0.55
	local k = if pull then smooth(u / 0.55) else smooth((u - 0.55) / 0.45)
	local x = if pull then 176 - 196 * k else -20 - 164 * k
	local arch = math.sin(math.pi * k)
	local out = if pull then 6 + 10 * arch else 12 + 30 * arch
	local bend = if pull then 8 + 52 * arch else 14 + 84 * arch
	local s = if side == "R" then 1 else -1
	set(w, side .. "S", x, 0, out * s)
	set(w, side .. "E", bend, 0, 0)
	set(w, side .. "W", if pull then 4 else 14 * arch, 0, 0)
end

local function flutter(w: { [string]: Angles }, u: number, most: number)
	for i, side in { "R", "L" } do
		local a = u * TAU * 3 + (i - 1) * math.pi
		set(w, side .. "H", most * math.sin(a) - 7, 0, if i == 1 then 3 else -3) -- (a little back: the feet stay near the surface behind the lower hips)
		set(w, side .. "K", -8 - most * 0.9 * (1 + math.sin(a - 1.1)) * 0.5, 0, 0)
		set(w, side .. "A", -42 + 12 * math.sin(a - 1.6), 0, 0)
	end
end

-- Dolphin: a wave runs from the hands through chest and hips to the feet, each a breath later than the last.
local function dolphin(w: { [string]: Angles }, u: number, t: number)
	local a = u * TAU * 2
	local own = math.sin(t * 0.9)
	set(w, "R", 27 * math.sin(a), 3 * own, 0)
	set(w, "W", -38 * math.sin(a + 0.8), -3 * own, 0)
	set(w, "N", 18 + 20 * math.sin(a + 0.4), 0, 0)
	for i, side in { "R", "L" } do
		local s, late = (if i == 1 then 1 else -1), (i - 1) * 0.16
		set(w, side .. "S", 172 + 20 * math.sin(a + 1.6 - late), 0, -5 * s)
		set(w, side .. "E", 9 + 8 * math.sin(a + 0.8 - late), 0, 0)
		set(w, side .. "W", 16 * math.sin(a + 1 - late), 0, 0)
		set(w, side .. "H", 12 + 46 * math.sin(a - 0.8 - late), 0, 2.5 * s)
		set(w, side .. "K", -44 - 42 * math.sin(a - 1.9 - late), 0, 0)
		set(w, side .. "A", -42 + 26 * math.sin(a - 2.5 - late), 0, 0)
	end
end

local function tread(w: { [string]: Angles }, u: number, t: number, strain: number)
	local a = u * TAU
	local hands = 1 + strain * 0.5
	-- the hips turn with the legs, the chest against them, the head stays with what it looks at
	local twist = math.sin(a - 0.4)
	set(w, "R", -7 + 3 * math.sin(a * 2), 7 * twist, 3.5 * math.sin(t * 0.9) + 2 * math.cos(a))
	set(w, "W", 4 - 3 * math.sin(a * 2 - 0.7), -10 * twist + 5 * math.sin(t * 0.7), -2 * math.cos(a))
	set(w, "N", 9 + strain * 14, 3 * twist + 12 * math.sin(t * 0.43), 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		-- the hands draw flat eights just under the surface, a little out of step with each other
		set(w, side .. "S", 46 + 10 * math.sin(a * 2 + i), 0, s * (46 + 24 * hands * math.sin(a + i * 0.35)))
		set(w, side .. "E", 48 - 20 * math.sin(a + i * 0.35 + 0.5), 0, 0)
		set(w, side .. "W", 0, 0, s * 22 * math.cos(a + i * 0.35))
		-- eggbeater: one leg round while the other opens
		local b = a + (i - 1) * math.pi
		set(w, side .. "H", 42 + 20 * math.sin(b), 0, s * (20 + 13 * math.cos(b)))
		set(w, side .. "K", -72 - 32 * math.sin(b - 0.9), 0, 0)
		set(w, side .. "A", -18 + 22 * math.sin(b - 1.4), 0, 0)
	end
end

-- Hanging in the water, or sliding on after a stroke.
local function glide(w: { [string]: Angles }, t: number, speed: number)
	local k = math.clamp(speed / 10, 0, 1) -- fast: stretched out; slow: loose
	local breathe = math.sin(t * 1.1)
	local wave = math.sin(t * 1.9)
	set(w, "R", -4 * (1 - k), 0, 1.5 * wave * (1 - k))
	set(w, "W", 5 + 2 * breathe, 0, 0)
	set(w, "N", 8 + 14 * k + 2 * breathe, 8 * math.sin(t * 0.37) * (1 - k), 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		local own = math.sin(t * 1.3 + i * 1.7)
		set(w, side .. "S", 40 + (158 - 40) * k + 7 * own * (1 - k), 0, s * (44 - 36 * k + 6 * own * (1 - k)))
		set(w, side .. "E", 34 - 24 * k + 8 * own * (1 - k), 0, 0)
		set(w, side .. "W", -8 * own * (1 - k), 0, 0)
		set(w, side .. "H", (16 + 8 * i) * (1 - k) - 5 * k + 5 * own, 0, s * 7)
		set(w, side .. "K", -(38 + 8 * own) * (1 - k) - 9 - 6 * own * k, 0, 0)
		set(w, side .. "A", -34 - 10 * k, 0, 0)
	end
end

local LEAN = 24 -- degrees the load pulls the body over
local function sink(w: { [string]: Angles }, t: number, stone: boolean)
	local own = math.sin(t * 1.4)
	set(w, "R", 0, 0, 2 * own)
	set(w, "W", if stone then -4 else 4, 0, 0)
	set(w, "N", if stone then 24 else -10, 0, 0)
	if stone then -- arms round the stone, legs trailing above
		pair(w, "S", 112, 0, -8)
		pair(w, "E", 62, 0, 0)
		pair(w, "W", 0, 0, 0)
		pair(w, "H", -6 + 5 * own, 0, 3)
		pair(w, "K", -12 - 6 * own, 0, 0)
		pair(w, "A", -40, 0, 0)
	else -- the load hangs from the right hand and drags that side down: the body lies crooked over it, the left arm hauls at the water, the legs kick hard and get nowhere
		local a = t * 3
		local haul = math.sin(a + 0.5 * math.sin(a)) -- up slowly with a hanging hand, down quicker with a flat one
		local lag, jerk = math.sin(a - 0.9), math.sin(a - 0.5)
		set(w, "R", 10 + 7 * jerk, 12 + 8 * lag, -LEAN - 6 * jerk)
		set(w, "W", 13 - 9 * haul, -16 - 9 * lag, -13 + 9 * haul)
		set(w, "N", -20 + 7 * lag, 20 + 7 * math.sin(a * 0.5), 14 + 5 * haul)
		set(w, "RS", 14 + 6 * lag, 0, 6 + LEAN * 0.8 + 4 * jerk) -- straight down, whatever the body does
		set(w, "RE", 5 + 3 * jerk, 0, 0)
		set(w, "RW", 0, 0, 0)
		set(w, "LS", 106 + 58 * haul, 0, -46 - 22 * math.sin(a - 0.5))
		set(w, "LE", 38 - 32 * lag, 0, 0)
		set(w, "LW", -30 * lag, 0, 0)
		for i, side in { "R", "L" } do
			local s, b = (if i == 1 then 1 else -1), a + (i - 1) * math.pi
			set(w, side .. "H", 34 + 38 * math.sin(b), 0, s * (8 + 5 * math.cos(b)))
			set(w, side .. "K", -58 - 38 * math.sin(b - 0.9), 0, 0)
			set(w, side .. "A", -26 + 24 * math.sin(b - 1.5), 0, 0)
		end
	end
end

local function take(w: { [string]: Angles }, t: number, lift: number)
	local k = smooth(lift)
	local feel = math.sin(t * 2.3) * (1 - k)
	set(w, "R", 0, 0, 0)
	set(w, "W", -6, 16 - 10 * k, 0)
	set(w, "N", 10 - 8 * k, -10 + 10 * k, 0)
	set(w, "RS", 104 - 14 * k + 4 * feel, 0, -10)
	set(w, "RE", 4 + 34 * k - 4 * feel, 0, 0)
	set(w, "RW", 8, 0, 8 * feel)
	set(w, "LS", 88 - 40 * k, 0, -8 - 14 * k)
	set(w, "LE", 20, 0, 0)
	set(w, "LW", -16, 0, 0)
	for i, side in { "R", "L" } do
		local own = math.sin(t * 1.7 + i * 2.6)
		set(w, side .. "H", 4 + 11 * own, 0, if i == 1 then 9 else -9)
		set(w, side .. "K", -30 - 14 * math.sin(t * 1.7 + i * 2.6 - 1), 0, 0)
		set(w, side .. "A", -40, 0, 0)
	end
end

-- A blow under water: there is no ground to push from, so the legs give the push. They draw up while the weapon winds up, snap apart as it goes, and
-- drift back until the next. Arms and chest are the weapon's (CombatClient). blow: see Input.
local DRAW, SNAP, BACK, LEAD = 0.3, 0.16, 0.7, 0.07 -- seconds; LEAD = the legs go before the blade
local function fight(w: { [string]: Angles }, t: number, blow: number)
	local since = blow + LEAD
	local drawn = smooth((since + DRAW) / DRAW)
	local out = smooth(since / SNAP)
	local rest = smooth((since - SNAP) / BACK)
	set(w, "R", -6 * drawn + 15 * out - 9 * rest, 0, 0)
	set(w, "W", 0, 0, 0)
	set(w, "N", 0, 0, 0)
	pair(w, "S", 30, 0, 16)
	pair(w, "E", 40, 0, 0)
	pair(w, "W", 0, 0, 0)
	for i, side in { "R", "L" } do
		local s, own = (if i == 1 then 1 else -1), math.sin(t * 2.6 + i * math.pi)
		-- hip and knee: hanging, drawn up, snapped apart (the one behind goes back, the one ahead forward), drifting
		local h0, h1, h2, h3 = table.unpack(if i == 1 then { 6, 28, -30, -6 } else { 22, 74, 30, 40 })
		local k0, k1, k2, k3 = table.unpack(if i == 1 then { -30, -92, -14, -34 } else { -44, -108, -30, -60 })
		set(w, side .. "H", h0 + (h1 - h0) * drawn + (h2 - h1) * out + (h3 - h2) * rest + 7 * own * rest, 0, s * (9 + 5 * drawn))
		set(w, side .. "K", k0 + (k1 - k0) * drawn + (k2 - k1) * out + (k3 - k2) * rest - 9 * math.sin(t * 2.6 + i * math.pi - 1) * rest, 0, 0)
		set(w, side .. "A", -30 + 24 * drawn - 40 * out + 16 * rest, 0, 0)
	end
end

local function tumble(w: { [string]: Angles }, t: number)
	set(w, "R", 0, 0, 0)
	set(w, "W", -26, 14 * math.sin(t * 7), 0)
	set(w, "N", -18, 0, 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		local f = math.sin(t * 9 + i * 2.1)
		set(w, side .. "S", 74 + 46 * f, 0, s * (38 + 26 * f))
		set(w, side .. "E", 66 - 28 * f, 0, 0)
		set(w, side .. "W", 0, 0, 0)
		set(w, side .. "H", 58 + 26 * math.sin(t * 8 + i * 2.6), 0, s * 10)
		set(w, side .. "K", -84 + 24 * f, 0, 0)
		set(w, side .. "A", -20, 0, 0)
	end
end

-- how quickly the body goes over into each way of moving
local EASE = { tread = 7, breast = 12, crawl = 20, under = 12, strong = 14, glide = 4.5, sink = 4.5, tumble = 13, leap = 9, edge = 22, take = 7, fight = 20 }

function SwimPose.update(s: State, dt: number, input: Input): { [string]: Angles }
	s.time += dt
	local w, t, u = s.want, s.time + s.seed, input.phase
	local mode = if input.given then "edge" else input.mode
	if mode ~= s.mode then
		s.mode, s.since = mode, 0
	end
	s.since += dt
	if input.phase < s.phase - 0.5 then
		s.half = 0.5 - s.half
	end
	s.phase = input.phase
	if input.given then
		for _, j in JOINTS do
			local g = input.given[j]
			set(w, j, g[1], g[2], g[3])
		end
	elseif mode == "tread" then
		tread(w, u, t, input.strain)
	elseif mode == "breast" then
		breast(w, u, t)
	elseif mode == "crawl" then
		crawlArm(w, "R", u)
		crawlArm(w, "L", u + 0.5)
		flutter(w, u, 12)
		local roll = math.sin(u * TAU + 0.5)
		set(w, "R", 0, 24 * roll, 3 * math.cos(u * TAU + 0.5))
		set(w, "W", 7, 12 * math.sin(u * TAU + 0.9), -4 * math.cos(u * TAU + 0.5)) -- (the shoulders lead the hips)
		-- the face turns out to breathe every other stroke of the right arm
		local breath = math.max(0, math.sin(u * TAU - 2.4)) ^ 2
		set(w, "N", 22, -30 * roll - 34 * breath, 0)
	elseif mode == "under" then
		long(w, s.half + u / 2, t) -- DiveMove pushes once a beat: first the arms' push, then the legs'
	elseif mode == "strong" then
		dolphin(w, u, t)
	elseif mode == "sink" then
		sink(w, t, input.stone == true)
	elseif mode == "take" then
		take(w, t, input.lift or 0)
	elseif mode == "fight" then
		fight(w, t, input.blow or s.since - DRAW)
	elseif mode == "tumble" then
		tumble(w, t)
	else
		glide(w, t, input.speed)
	end
	if mode ~= "edge" and mode ~= "tumble" and mode ~= "fight" then
		-- the body bends into a turn, chest and hips after the head
		local bend = input.turn
		w.W[2] += bend * 20
		w.W[3] -= bend * 12
		w.N[2] += bend * 24
		if mode == "under" or mode == "strong" or mode == "glide" then -- both hands steer into it, the legs swing out behind
			w.R[2] -= bend * 7
			w.R[3] += bend * 6
			for _, side in { "R", "L" } do
				w[side .. "S"][3] -= bend * 13
				w[side .. "H"][3] += bend * 11
			end
		end
		if input.strain > 0 then -- no air left: shoulders up, jerks through the chest
			local jerk = math.max(0, math.sin(t * 7.3)) ^ 6 * input.strain
			w.W[1] -= 12 * jerk
			w.N[1] -= 10 * jerk
			w.RE[1] += 14 * jerk
			w.LE[1] += 14 * jerk
		end
	end
	-- the crawl's arm goes round past the shoulder: take the short way, or it would swing back through the body
	local k = 1 - math.exp(-(EASE :: { [string]: number })[mode] * dt * math.min(1, 0.35 + s.since * 1.6))
	for _, j in JOINTS do
		local p, a = s.pose[j], w[j]
		for i = 1, 3 do
			local d = (a[i] - p[i] + 180) % 360 - 180
			p[i] = p[i] + d * k
		end
	end
	return s.pose
end

return SwimPose
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveSack', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the sack a laden diver drags down: hangs on a rope from the right hand, points straight down and trails a little behind the hand.
-- Dependencies: DiveConfig.Sack, ElysiumTheme.Dive. Client only.
-- Public: start(), hang(char, wanted, dt) (each frame a body is posed), drop(char).
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local S = Config.Sack

type Hung = { sack: BasePart, rope: BasePart, sackWeld: Weld, ropeWeld: Weld, size: Vector3, shown: number, trail: Vector3, last: Vector3 }

local Sack = {}
local hung: { [Model]: Hung } = {}
local pattern: BasePart? = nil

-- radius and height of its outline from the bottom to the frilled mouth; the neck (NECK) is where the rope is tied
local OUTLINE = { { 0.42, -0.98 }, { 0.66, -0.72 }, { 0.72, -0.4 }, { 0.6, -0.02 }, { 0.36, 0.3 }, { 0.14, 0.5 }, { 0.24, 0.72 } }
local BOTTOM, NECK, SIDES = -1.02, 0.5, 12

local function build(): BasePart?
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil
	end
	local tone = mesh:AddColor(Theme.Dive.Finds.Rust, 1)
	local function face(a: number, b: number, c: number)
		mesh:SetFaceColors(mesh:AddTriangle(a, b, c), { tone, tone, tone })
	end
	local rings: { { number } } = {}
	for r, o in OUTLINE do
		rings[r] = {}
		for i = 1, SIDES do
			local a = i / SIDES * 2 * math.pi
			local lump = o[1] * (1 + 0.07 * math.sin(5 * a + o[2] * 4) + 0.06 * math.sin(3 * a - o[2] * 7)) -- full of hard things
			rings[r][i] = mesh:AddVertex(Vector3.new(math.cos(a) * lump, o[2], math.sin(a) * lump * 0.86))
		end
	end
	local foot = mesh:AddVertex(Vector3.new(0, BOTTOM, 0))
	for i = 1, SIDES do
		local j = i % SIDES + 1
		face(foot, rings[1][i], rings[1][j])
		for r = 1, #rings - 1 do
			face(rings[r][i], rings[r + 1][i], rings[r + 1][j])
			face(rings[r][i], rings[r + 1][j], rings[r][j])
		end
	end
	-- a finished mesh of fixed size only costs the memory it uses
	local slimmed, slim = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(mesh), { FixedSize = true })
	if slimmed and slim then
		mesh:Destroy()
		mesh = slim
	end
	local ok, made = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not ok then
		warn("DiveSack: no sack:", made)
		return nil
	end
	local part = made :: MeshPart
	part.DoubleSided, part.Material = true, Enum.Material.Fabric
	return part
end

local function loose(p: BasePart, name: string)
	p.Name, p.Anchored, p.Massless = name, false, true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
end

local function weld(hand: BasePart, p: BasePart): Weld
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.Parent = hand, p, p
	return w
end

local function tie(char: Model, hand: BasePart): Hung?
	if not pattern then
		return nil
	end
	for old in hung do -- bodies that are gone took their sack with them
		if not old.Parent then
			hung[old] = nil
		end
	end
	local sack = pattern:Clone()
	loose(sack, "DiveSack")
	local rope = Instance.new("Part")
	loose(rope, "Rope")
	rope.Size, rope.Color, rope.Material = Vector3.new(0.09, S.Rope, 0.09), Theme.Dive.Bladder, Enum.Material.Fabric
	rope.Parent = sack
	local h: Hung = { sack = sack, rope = rope, sackWeld = weld(hand, sack), ropeWeld = weld(hand, rope), size = sack.Size, shown = 0, trail = Vector3.zero, last = hand.Position }
	sack.Parent = char
	hung[char] = h
	return h
end

function Sack.drop(char: Model)
	local h = hung[char]
	hung[char] = nil
	if h then
		h.sack:Destroy()
	end
end

function Sack.hang(char: Model, wanted: boolean, dt: number)
	local h = hung[char]
	if not h and not wanted then
		return
	end
	local hand = char:FindFirstChild("RightHand")
	if not (hand and hand:IsA("BasePart")) or h and not h.sack.Parent then
		Sack.drop(char)
		return
	end
	h = h or tie(char, hand)
	if not h then
		return
	end
	h.shown = math.clamp(h.shown + (if wanted then dt else -dt) / S.Fade, 0, 1)
	if h.shown <= 0 then
		Sack.drop(char)
		return
	end
	local at = hand.Position
	local speed = (at - h.last) / math.max(dt, 1e-3)
	h.last = at
	local drag = Vector3.new(-speed.X, 0, -speed.Z) * S.Trail
	if drag.Magnitude > S.TrailMost then
		drag = drag.Unit * S.TrailMost
	end
	h.trail = h.trail:Lerp(drag, 1 - math.exp(-S.Follow * dt))
	-- down = where it points, seen from the hand; the hand turns, the sack does not
	local down = (h.trail - Vector3.yAxis).Unit
	local side = down:Cross(Vector3.zAxis).Unit
	local turn = hand.CFrame.Rotation:Inverse() * CFrame.fromMatrix(Vector3.zero, side, -down)
	local palm = CFrame.new(0, -0.12, 0) * turn
	local k = h.shown
	h.rope.Size = Vector3.new(0.09, S.Rope * k, 0.09)
	h.ropeWeld.C0 = palm * CFrame.new(0, -S.Rope * k / 2, 0)
	h.sack.Size = h.size * k
	h.sackWeld.C0 = palm * CFrame.new(0, -S.Rope * k - (h.size.Y / 2 - (0.72 - NECK)) * k, 0)
end

function Sack.start()
	task.spawn(function()
		pattern = build()
	end)
end

return Sack
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveEdge', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: your own body between water and ground: hauling out over an edge (a moving deck too), standing up out of the crawl, the flat dive from a run. Asks WaterEdge how, and shows it.
-- Dependencies: WaterEdge, WeaponAnims (armTo, legTo; without them hands and foot are only posed), DiveConfig.Climb. Called by DiveClient, which owns the triggers and the driver.
-- Public: ledge(root, surface, yaw, rays) -> Ledge?, climb(root, human, ledge, move, go), step(dt, go) -> Shape?, settle(pitch, roll), air(dt, far?, down, over), lying(), dive(velocity), diving(), sink(dt, below) -> velocity, lie, over?; pose() -> pose?, plant(dt, root, joints, loco, wet), clear()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local WaterEdge = require(ReplicatedStorage:WaitForChild("WaterEdge")) :: any
local CLIMB, FLAT = Config.Climb, Config.Flat

local Edge = {}

export type Ledge = { lip: Vector3, over: BasePart?, room: number, ground: number }
type Haul = { c: any, over: BasePart?, from: CFrame?, moved: CFrame, room: number, ahead: Vector3, run: number }

local haul: Haul? -- the climb that is going on
local shape: any -- where it has the body, hands and foot now, in the world
local stepping = false -- the first stride of this climb has begun
local rest: { pitch: number, roll: number, t: number }? -- the lying that is left after the water has let go
local lie = 0 -- how far the body lies forward in the air, on its way into a flat dive
local dive: { t: number, v: Vector3 }? -- the flat dive's glide under the surface

local anims: any = nil
local function hands(): any
	if anims == nil then
		local m = ReplicatedStorage:FindFirstChild("WeaponAnims")
		local a = m and (require :: any)(m)
		anims = if a and a.armTo and a.legTo then a else false
	end
	return anims
end

function Edge.clear()
	haul, shape, rest, dive, lie, stepping = nil, nil, nil, nil, 0, false
end

---------------------------------------------------------------------- hauling out

-- The edge straight ahead, how far beyond it the body has room, and the ground it will stand on.
function Edge.ledge(root: BasePart, surface: number, yaw: number, rays: RaycastParams): Ledge?
	local ahead = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local wall = workspace:Raycast(Vector3.new(root.Position.X, surface + 0.5, root.Position.Z), ahead * CLIMB.Reach, rays)
	if not wall or math.abs(wall.Normal.Y) > 0.6 then
		return nil
	end
	local function down(far: number): RaycastResult?
		local hit = workspace:Raycast(wall.Position + ahead * far + Vector3.new(0, CLIMB.High, 0), Vector3.new(0, -CLIMB.High - 1, 0), rays)
		return if hit and hit.Normal.Y >= 0.6 and hit.Distance >= 4 then hit else nil
	end
	local top = down(1.4)
	if not top then
		return nil
	end
	-- a rock leans back: the edge is where the ground on top begins
	local lip = top.Position
	for _, far in CLIMB.Feel do
		local hit = down(far)
		if hit and math.abs(hit.Position.Y - top.Position.Y) < 0.5 then
			lip = hit.Position - ahead * CLIMB.Feel[1]
			break
		end
	end
	local block = workspace:Raycast(lip + Vector3.new(0, 2.2, 0) - ahead * 0.3, ahead * (CLIMB.Room + 1.2), rays)
	local room = if block then math.max(0.5, block.Distance - 1.2) else CLIMB.Room
	local ground = workspace:Raycast(lip + ahead * math.min(room, 2.3) + Vector3.new(0, 2.5, 0), Vector3.new(0, -4, 0), rays)
	local on = top.Instance
	return { lip = lip, over = if on and on:IsA("BasePart") then on else nil, room = room, ground = if ground then ground.Position.Y else lip.Y }
end

function Edge.climb(root: BasePart, human: Humanoid, l: Ledge, move: { yaw: number, pitch: number }, go: number)
	Edge.clear()
	local stand = human.HipHeight + root.Size.Y / 2 + l.ground - l.lip.Y
	haul = {
		c = WaterEdge.climb(root.Position, l.lip, move.yaw, stand, move.pitch), over = l.over, from = l.over and l.over.CFrame:Inverse(), moved = CFrame.identity,
		room = l.room, ahead = Vector3.new(-math.sin(move.yaw), 0, -math.cos(move.yaw)), run = go,
	}
end

-- go: 0..1, how much the player wants to go on forward. The climb is worked out where the edge stood at its start; what the deck has done since is laid over it.
function Edge.step(dt: number, go: number): any
	local h = haul
	if not h then
		return nil
	end
	h.run += (go - h.run) * (1 - math.exp(-8 * dt))
	local s = WaterEdge.step(h.c, dt, h.run)
	local far = (s.root.Position - h.c.lip):Dot(h.ahead) - h.room
	if far > 0 then -- something stands behind the edge
		s.root += h.ahead * -far
		s.speed = 0
	end
	if h.over and h.from and h.over.Parent then
		h.moved = h.over.CFrame * h.from
	end
	local m = h.moved
	s.root, s.handR, s.handL, s.footR = m * s.root, m * s.handR, m * s.handL, m * s.footR
	s.way, s.lean = m:VectorToWorldSpace(h.ahead), math.asin(math.clamp(s.root.UpVector:Dot(h.ahead), -1, 1))
	shape = s
	return s
end

---------------------------------------------------------------------- lying that is left, and lying that begins

-- The root stands upright from one frame to the next; what the eye sees gets up after it.
function Edge.settle(pitch: number, roll: number)
	Edge.clear()
	if pitch > 0.12 then
		rest = { pitch = pitch, roll = roll, t = 0 }
	end
end

-- In the air towards deep water at a run: far = studs the body still falls, down and over = studs/s. Without them the lying goes again.
function Edge.air(dt: number, far: number?, down: number, over: number)
	local want = 0
	if far then
		local g = workspace.Gravity
		local w, pitch = WaterEdge.flat((-down + math.sqrt(math.max(0, down * down + 2 * g * math.max(far, 0)))) / g, down, over)
		want = if w > 0.01 then pitch else 0
	end
	lie += (want - lie) * (1 - math.exp(-16 * dt))
	if lie < 0.01 then
		lie = 0
	end
end

function Edge.lying(): number
	return lie
end

function Edge.dive(v: Vector3)
	dive = { t = 0, v = v }
end

function Edge.diving(): boolean
	return dive ~= nil
end

-- Through the water in one line: the fall turns into a rise, the way over it is only slowly lost. -> velocity, how far it lies, is it over?
function Edge.sink(dt: number, below: number): (Vector3, number, boolean)
	local d = dive :: { t: number, v: Vector3 }
	d.t += dt
	local k, y = math.exp(-FLAT.Drag * dt), d.v.Y
	y += (FLAT.Rise - y) * (1 - math.exp(-FLAT.Turn * dt))
	d.v = Vector3.new(d.v.X * k, y, d.v.Z * k)
	lie += (math.pi / 2 - math.atan2(y, math.sqrt(d.v.X * d.v.X + d.v.Z * d.v.Z)) - lie) * (1 - math.exp(-16 * dt))
	local v, lying, over = d.v, lie, d.t > FLAT.Seconds or below < 0.7 and y > 0
	if over then
		dive, lie = nil, 0
	end
	return v, lying, over
end

---------------------------------------------------------------------- what is seen

-- nil: nothing of this is going on. SwimPose eases it in and out.
function Edge.pose(): any
	return if haul and shape then shape.pose elseif lie > 0.05 or dive then WaterEdge.FLAT else nil
end

local function ends(joint: any): (CFrame, CFrame)
	if joint:IsA("Motor6D") then
		return joint.C0, joint.C1
	end
	return joint.Attachment0.CFrame, joint.Attachment1.CFrame
end
local function after(base: CFrame, joint: any): CFrame
	local c0, c1 = ends(joint)
	return base * c0 * joint.Transform * c1:Inverse()
end

-- Once a frame, after every joint of your own body has its pose. wet: the root itself lies as the body does.
function Edge.plant(dt: number, root: BasePart, joints: { [string]: any }, loco: any, wet: boolean)
	local tilt: CFrame? = nil
	local r = rest
	if r then
		r.t += dt
		local left = WaterEdge.stand(r.t)
		if left <= 0 then
			rest = nil
		else
			tilt = CFrame.Angles(-r.pitch * left, 0, 0) * CFrame.Angles(0, r.roll * left, 0)
		end
	elseif not wet and lie > 0 then
		tilt = CFrame.Angles(-lie, 0, 0)
	end
	if not joints.R then
		return
	end
	if tilt then -- about the middle of the body, as the root lay in the water
		local c0 = ends(joints.R)
		joints.R.Transform = c0:Inverse() * tilt * c0 * joints.R.Transform
	end
	local s, h = shape, haul
	if not s or not h then
		return
	end
	if s.speed > 0 and not stepping then
		stepping = true
		if loco then
			loco.phase = math.pi -- the stride goes on with the foot that comes over the edge next
		end
	end
	local ik = hands()
	if not ik or not joints.W then
		return
	end
	local hips = after(root.CFrame, joints.R)
	if s.hands > 0.01 then
		local chest = after(hips, joints.W)
		for _, right in { true, false } do
			local up, low = joints[if right then "RS" else "LS"], joints[if right then "RE" else "LE"]
			local a, b
			if up and low then
				a, b = ik.armTo(root.Parent, right, if right then s.handR else s.handL, chest)
			end
			if a and b then
				up.Transform, low.Transform = up.Transform:Lerp(a, s.hands), low.Transform:Lerp(b, s.hands)
			end
		end
	end
	if s.foot > 0.01 and joints.RH and joints.RK then
		local a, b = ik.legTo(root.Parent, true, s.footR, hips, 0.15)
		if a and b then
			joints.RH.Transform, joints.RK.Transform = joints.RH.Transform:Lerp(a, s.foot), joints.RK.Transform:Lerp(b, s.foot)
		end
	end
end

return Edge
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DivePlaces', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the seventeen places under the sea: where each lies, its water, lamps, falling sand, fish, animals, and the path of the camera that films it (data only, written by game-places/out_luau.py).
-- Dependencies: none. The meshes are ReplicatedStorage.DivePlaces.Place_<letter>.
-- Public: .List, .ById (letter), .on() -> are its models in the game, .near(x, z, reach) -> Place?, .floor(x, z, bed) -> y (the ground under a place, a little lower than its own)

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

export type Place = any
local Places = {}
Places.Radius, Places.Edge, Places.Film, Places.Mid = 125, 120, 13, 5.5 -- studs a place fills, studs until the sea's own bed; seconds a place is filmed; the second at which everything stands as in the picture
Places.List = {
	{
		id = "A", name = "The Drowned Street", x = -10340, y = -34, z = -1180, yaw = 0.35, sink = 1.62, site = "street",
		water = { near = 54, far = 120, tones = { hex("#dcdcae"), hex("#a5b890"), hex("#648872"), hex("#3f635b") }, light = 0.8, sun = 2.9, sunTone = hex("#fff3d8"), shaft = hex("#fff6c4"), shafts = 9, mote = hex("#fff7cf") },
		fish = { { at = Vector3.new(6, 24, -34), n = 42, spread = Vector3.new(9, 2.4, 4), back = hex("#e9b35a"), belly = hex("#b06a2a"), long = 1.5, yaw = 2.9 }, { at = Vector3.new(-22, 24, -14), n = 20, spread = Vector3.new(5, 1.6, 3), back = hex("#e9b35a"), belly = hex("#b06a2a"), long = 1.3, yaw = 0 } },
		animals = { { kind = "cobbleshark", at = CFrame.new(1, 0.9, 13, 0.78801, 0, -0.61566, 0, 1, 0, 0.61566, 0, 0.78801), size = 1, drift = Vector3.new(0, 0, 0), road = { Vector3.new(-39.3, 12, 58.6), Vector3.new(-48.7, 12.2, 50.2), Vector3.new(-48.4, 11.6, 37.4), Vector3.new(-38.1, 9.9, 28.6), Vector3.new(-27.4, 7.4, 24.9), Vector3.new(-19.2, 4.8, 19.7), Vector3.new(-7.8, 3.2, 13.1), Vector3.new(5.5, 3.2, 14.8), Vector3.new(11.4, 4.7, 26.2), Vector3.new(9, 7, 38.4), Vector3.new(7.3, 9.3, 47.6), Vector3.new(7.5, 10.9, 58.6), Vector3.new(1.8, 11.5, 70.6), Vector3.new(-10.9, 11.5, 74.4), Vector3.new(-22.2, 11.4, 69), Vector3.new(-29.8, 11.6, 62.8) } } },
		film = { from = Vector3.new(23.884, 18, 54.075), to = Vector3.new(-0.705, 13.735, 44.022), look = Vector3.new(0, 8.5, -10), view = 41.112, swim = Vector3.new(4, 15, 9), drift = Vector3.new(-4.648, -0.73, 1.692) },
	},
	{
		id = "B", name = "The Wine Barge", x = -9842, y = -58, z = 2895, yaw = -0.7, sink = 2.366, site = "barge",
		water = { near = 60, far = 112, tones = { hex("#ccb8ae"), hex("#988a99"), hex("#5a5873"), hex("#2c3049") }, light = 0.72, sun = 2.5, sunTone = hex("#ffe2b8"), mist = { tone = hex("#4d3f63"), high = 4.6, strong = 0.72 }, shaft = hex("#ffe6bd"), shafts = 8, mote = hex("#ffe6bd") },
		lamps = { { Vector3.new(26.847, 13.72, 2.148), hex("#ffc06a"), 19, 0.6 } }, -- where, tone, reach, strength
		fish = { { at = Vector3.new(24, 31, -6), n = 26, spread = Vector3.new(7, 2, 3), back = hex("#f0c890"), belly = hex("#a06a6a"), long = 1.4, yaw = 3 } },
		animals = { { kind = "kraken", at = CFrame.new(-15, 21, 3, 0.96863, -0.13613, -0.20791, 0.13917, 0.99027, 0, 0.20589, -0.02894, 0.97815), size = 1, drift = Vector3.new(-2.345, -0.118, -0.498), road = { Vector3.new(46.4, 23.4, 88.8), Vector3.new(35.4, 21.4, 99.2), Vector3.new(20.3, 20.6, 112.1), Vector3.new(-2.5, 20.5, 111.2), Vector3.new(-19.4, 20.3, 92.6), Vector3.new(-24.4, 19.6, 71.6), Vector3.new(-29.7, 18.6, 55), Vector3.new(-38.6, 18.1, 34.2), Vector3.new(-35.5, 18.8, 11.7), Vector3.new(-14.8, 21.2, 4.2), Vector3.new(7.9, 24.7, 13.6), Vector3.new(23.9, 28.3, 22.8), Vector3.new(42.8, 30.6, 26.5), Vector3.new(65.7, 30.9, 38.6), Vector3.new(74.7, 29.2, 61.7), Vector3.new(63, 26.3, 80.2) } } },
		film = { from = Vector3.new(12.986, 24, 64.666), to = Vector3.new(-9.654, 19.921, 50.756), look = Vector3.new(0, 15, -8), view = 40.493, swim = Vector3.new(9, 27, 12), drift = Vector3.new(-5.876, -0.627, 1.036) },
	},
	{
		id = "C", name = "The Pearl Gardens", x = 14420, y = -62, z = -7180, yaw = 0, sink = 2.137, site = "gardens",
		water = { near = 62, far = 132, tones = { hex("#c3e4d9"), hex("#7dbab2"), hex("#437f85"), hex("#21505b") }, light = 0.72, sun = 2, sunTone = hex("#fffbe8"), shaft = hex("#ffffff"), shafts = 9, mote = hex("#ffffff") },
		lamps = { { Vector3.new(-18.121, 3.7, 33.592), hex("#fff2dc"), 9.02, 0.6 }, { Vector3.new(-2.38, 2.43, 13.137), hex("#fff2dc"), 9.02, 0.6 }, { Vector3.new(62.271, 3.2, -9.183), hex("#fff2dc"), 9.02, 0.6 }, { Vector3.new(-11.593, 2.742, -25.339), hex("#fff2dc"), 9.02, 0.6 }, { Vector3.new(57.847, 3.126, -26.636), hex("#fff2dc"), 9.02, 0.6 }, { Vector3.new(12.673, 3.59, -45.543), hex("#fff2dc"), 9.02, 0.6 }, { Vector3.new(-14.649, 2.412, 0.002), hex("#fff2dc"), 5.94, 0.6 }, { Vector3.new(79.383, 2.229, -44.401), hex("#fff2dc"), 5.94, 0.6 }, { Vector3.new(-80.862, 2.316, -62.164), hex("#fff2dc"), 5.94, 0.6 }, { Vector3.new(-15.857, 2.283, -65.808), hex("#fff2dc"), 5.94, 0.6 }, { Vector3.new(49.25, 3.059, -64.111), hex("#fff2dc"), 5.94, 0.6 }, { Vector3.new(48.3, 1.931, 18.629), hex("#fff2dc"), 3.74, 0.6 }, { Vector3.new(36.751, 2.437, 1.112), hex("#fff2dc"), 3.74, 0.6 }, { Vector3.new(-51.65, 2.359, -11.54), hex("#fff2dc"), 3.74, 0.6 }, { Vector3.new(-63.525, 2.575, -30.11), hex("#fff2dc"), 3.74, 0.6 }, { Vector3.new(-63.107, 2.673, -45.049), hex("#fff2dc"), 3.74, 0.6 }, { Vector3.new(105.007, 1.609, -64.45), hex("#fff2dc"), 3.74, 0.6 } }, -- where, tone, reach, strength
		fish = { { at = Vector3.new(-24, 33, -30), n = 46, spread = Vector3.new(10, 2.6, 4), back = hex("#ffd36a"), belly = hex("#d98a3a"), long = 1.5, yaw = 0 }, { at = Vector3.new(30, 38, -36), n = 32, spread = Vector3.new(8, 2.2, 4), back = hex("#ff9d62"), belly = hex("#c25a30"), long = 1.5, yaw = 3.1 } },
		animals = { { kind = "ray", at = CFrame.new(5, 14, 4, 0.8808, -0.26116, -0.39496, 0.06976, 0.8966, -0.4373, 0.46833, 0.35762, 0.80794), size = 1, drift = Vector3.new(5.296, 0.147, 2.816), road = { Vector3.new(-52.5, 14.1, 54.3), Vector3.new(-69, 15.8, 43.6), Vector3.new(-90.4, 19.5, 36.4), Vector3.new(-110.7, 24.4, 17.3), Vector3.new(-110.2, 28.9, -11.9), Vector3.new(-89.5, 31.2, -31.9), Vector3.new(-68.8, 30.3, -40.4), Vector3.new(-53.6, 26.6, -53.4), Vector3.new(-31.7, 21.5, -68.9), Vector3.new(-5.3, 17, -65.5), Vector3.new(7.8, 14.2, -40.5), Vector3.new(6, 13.5, -13.6), Vector3.new(5.2, 14.1, 7.6), Vector3.new(6.7, 14.6, 33.1), Vector3.new(-5.1, 14.6, 58.7), Vector3.new(-30.2, 14.1, 65.7) } } },
		film = { from = Vector3.new(16, 30, 60), to = Vector3.new(-7.2, 24.253, 47.294), look = Vector3.new(0, 11, -14), view = 41.112, swim = Vector3.new(-20, 16, 8), drift = Vector3.new(5.607, -0.627, -2.041) },
	},
	{
		id = "D", name = "The Broken Jaeger", x = 6120, y = -89, z = -3890, yaw = 0.5, sink = 2.275, site = "jaeger",
		water = { near = 62, far = 112, tones = { hex("#ada083"), hex("#7a6f58"), hex("#46443a"), hex("#222722") }, light = 0.72, sun = 2.3, sunTone = hex("#ffe6bd"), shaft = hex("#f1d9a8"), shafts = 5, mote = hex("#e8d9bb") },
		lamps = { { Vector3.new(-3, 5.7, -20), hex("#ff9a3c"), 14.08, 0.75 }, { Vector3.new(-22, 5.5, 6), hex("#ff9a3c"), 13.2, 0.75 }, { Vector3.new(16, 5.3, 9), hex("#ff9a3c"), 12.32, 0.75 }, { Vector3.new(-44, 5.3, -8), hex("#ff9a3c"), 12.32, 0.75 }, { Vector3.new(34, 5.1, -4), hex("#ff9a3c"), 11.44, 0.75 } }, -- where, tone, reach, strength
		animals = { { kind = "saltdrake", at = CFrame.new(3, 13, 9, 0.9541, -0.11715, -0.27564, 0.12187, 0.99255, 0, 0.27358, -0.03359, 0.96126), size = 1, drift = Vector3.new(0, 0, 0), road = { Vector3.new(-60.9, 24.1, 62.8), Vector3.new(-46.8, 20.1, 47.9), Vector3.new(-34.6, 16.1, 39.8), Vector3.new(-27.1, 13.2, 27.5), Vector3.new(-13.5, 12.3, 14), Vector3.new(5.4, 13, 14.4), Vector3.new(17.2, 14.3, 29.6), Vector3.new(20.9, 15.5, 46.1), Vector3.new(26.1, 16.1, 60.1), Vector3.new(30.6, 16.4, 77.7), Vector3.new(22.9, 17.1, 94.6), Vector3.new(4.8, 19, 99.2), Vector3.new(-11, 21.8, 94.7), Vector3.new(-24.2, 24.8, 93.9), Vector3.new(-42.9, 26.7, 94.5), Vector3.new(-60.3, 26.6, 83.3) } } },
		film = { from = Vector3.new(23.945, 20, 75.329), to = Vector3.new(1.904, 16.615, 60.453), look = Vector3.new(15, 14.5, -10), view = 42.406, swim = Vector3.new(-17, 26.5, 10), drift = Vector3.new(5.93, -0.377, 0.833) },
	},
	{
		id = "E", name = "The Drowned Press", x = -15500, y = -136, z = -3700, yaw = 0.2, sink = 3.2, site = "press",
		water = { near = 60, far = 92, tones = { hex("#527c60"), hex("#254f40"), hex("#0f302b"), hex("#061a1a") }, light = 0.7, sun = 1.7, sunTone = hex("#d6f0d0"), shaft = hex("#d8f58a"), shafts = 7, mote = hex("#e6ffb0") },
		lamps = { { Vector3.new(0, 7.2, -20), hex("#b6e85a"), 20.9, 0.34 }, { Vector3.new(-21, 6, -20), hex("#b6e85a"), 18.7, 0.34 }, { Vector3.new(21, 6, -20), hex("#b6e85a"), 18.7, 0.34 }, { Vector3.new(-20.5, 1.6, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(-15.75, 1.6, -22.6), hex("#9bd04a"), 3.4, 0.5 }, { Vector3.new(-24.3, 3.7, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(-19.55, 3.7, -22.6), hex("#55b07a"), 3.4, 0.5 }, { Vector3.new(-28.1, 5.8, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(-24.3, 5.8, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(-16.7, 5.8, -22.6), hex("#55b07a"), 3.4, 0.5 }, { Vector3.new(-25.25, 10, -22.6), hex("#9bd04a"), 3.4, 0.5 }, { Vector3.new(-24.3, 10, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(-15.75, 10, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(-17.65, 12.1, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(-15.75, 12.1, -22.6), hex("#55b07a"), 3.4, 0.5 }, { Vector3.new(5.2, 1.6, -22.6), hex("#9bd04a"), 3.4, 0.5 }, { Vector3.new(-8.1, 3.7, -22.6), hex("#e0d860"), 3.4, 0.5 }, { Vector3.new(-4.3, 3.7, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(1.4, 3.7, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(-7.15, 5.8, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(-4.3, 5.8, -22.6), hex("#e0d860"), 3.4, 0.5 }, { Vector3.new(-2.4, 5.8, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(4.25, 5.8, -22.6), hex("#e0d860"), 3.4, 0.5 }, { Vector3.new(7.1, 10, -22.6), hex("#9bd04a"), 3.4, 0.5 }, { Vector3.new(-6.2, 12.1, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(-4.3, 12.1, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(2.35, 12.1, -22.6), hex("#e0d860"), 3.4, 0.5 }, { Vector3.new(3.3, 12.1, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(7.1, 12.1, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(-4.3, 14.2, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(0.45, 14.2, -22.6), hex("#1f8f74"), 3.4, 0.5 }, { Vector3.new(25.3, 3.7, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(25.3, 5.8, -22.6), hex("#e0d860"), 3.4, 0.5 }, { Vector3.new(26.25, 5.8, -22.6), hex("#3fae62"), 3.4, 0.5 }, { Vector3.new(20.55, 7.9, -22.6), hex("#55b07a"), 3.4, 0.5 }, { Vector3.new(18.65, 10, -22.6), hex("#3fae62"), 3.4, 0.5 } }, -- where, tone, reach, strength
		fish = { { at = Vector3.new(-16, 35, 2), n = 36, spread = Vector3.new(8, 2, 4), back = hex("#d6d25a"), belly = hex("#7f8f35"), long = 1.4, yaw = 0 } },
		animals = { { kind = "caskbreaker", at = CFrame.new(-9, 4.6, 17, 0.96126, 0, -0.27564, 0, 1, 0, 0.27564, 0, 0.96126), size = 1.25, drift = Vector3.new(1.538, 0, 0.441), road = { Vector3.new(27.3, 19.6, 91.4), Vector3.new(10.8, 18, 93.5), Vector3.new(-2.8, 15.6, 91), Vector3.new(-15.8, 13.4, 91.3), Vector3.new(-32, 11.9, 88.6), Vector3.new(-42.9, 11.3, 75.7), Vector3.new(-40.7, 11, 59.2), Vector3.new(-32.2, 10.4, 47.4), Vector3.new(-26.1, 9.3, 36.6), Vector3.new(-18.4, 8.1, 23.3), Vector3.new(-3.3, 7.5, 16.4), Vector3.new(12.1, 8.3, 23.8), Vector3.new(19.9, 10.7, 38), Vector3.new(25.2, 14.1, 49.4), Vector3.new(33.7, 17.4, 61.4), Vector3.new(37.2, 19.5, 78.1) } } },
		film = { from = Vector3.new(17.998, 19, 61.778), to = Vector3.new(-5.38, 15.91, 49.102), look = Vector3.new(1, 15.5, -10), view = 41.112, swim = Vector3.new(16, 15, 12), drift = Vector3.new(-5.775, -0.502, -1.547) },
	},
	{
		id = "F", name = "The Toll Fleet", x = -18893, y = -112, z = -4500, yaw = 1.2, sink = 2.605, site = "toll",
		water = { near = 62, far = 98, tones = { hex("#5d6484"), hex("#393f5f"), hex("#1f243e"), hex("#0d1023") }, light = 0.85, sun = 1.95, sunTone = hex("#d6dcff"), shaft = hex("#c8c6ec"), shafts = 6, mote = hex("#f7f3c0") },
		lamps = { { Vector3.new(-46, 10.4, -14), hex("#f4f0a6"), 9.1, 0.14 }, { Vector3.new(42, 9.6, -6), hex("#f4f0a6"), 8.4, 0.14 }, { Vector3.new(-30, 9.2, 10), hex("#f4f0a6"), 8.05, 0.14 }, { Vector3.new(34, 8, 12), hex("#f4f0a6"), 7, 0.14 }, { Vector3.new(8, 5.6, 14), hex("#f4f0a6"), 4.9, 0.14 }, { Vector3.new(-12, 4.8, 22), hex("#f4f0a6"), 4.2, 0.14 }, { Vector3.new(20, 4.4, 24), hex("#f4f0a6"), 3.85, 0.14 }, { Vector3.new(-27.634, 15.161, 11.826), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-25.998, 14.677, 11.137), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-30.635, 13.564, 16.223), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-30.676, 14.381, 15.073), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-30.502, 15.73, 11.995), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-32.354, 14.873, 10.758), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-27.291, 15.567, 11.533), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-27.174, 14.859, 13.616), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-30.225, 14.814, 6.793), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-31.671, 15.468, 7.55), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-35.035, 14.445, 7.551), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-36.026, 13.922, 7.049), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(37.839, 12.56, 14.793), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(38.868, 12.372, 13.772), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(38.089, 11.941, 15.852), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(37.637, 11.706, 16.53), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(34.749, 12.6, 8.329), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(36.76, 11.966, 7.901), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(38.584, 12.45, 12.794), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(37.815, 12.89, 12.316), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(31.08, 11.892, 7.505), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(31.134, 12.22, 8.271), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(33.695, 13.382, 8.478), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(34.163, 12.779, 7.063), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-10.384, 8.497, 21.866), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-9.499, 8.082, 22.052), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-9.511, 8.021, 21.507), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-10.667, 8.336, 22.045), hex("#f4f0a6"), 1.3, 0.22 }, { Vector3.new(-9.938, 7.875, 23.219), hex("#f4f0a6"), 1.3, 0.22 } }, -- where, tone, reach, strength
		animals = { { kind = "thresher", at = CFrame.new(-4, 24, 10, 0.97576, -0.06823, -0.20791, 0.06976, 0.99756, 0, 0.20741, -0.0145, 0.97815), size = 1, drift = Vector3.new(6.356, 0.159, 1.351), road = { Vector3.new(48.2, 31.4, 46), Vector3.new(57.8, 34.1, 70.9), Vector3.new(31.7, 35.2, 90), Vector3.new(-7, 34.4, 91.2), Vector3.new(-34.1, 32.1, 87.4), Vector3.new(-59.2, 29.3, 91), Vector3.new(-93.2, 27.1, 91.3), Vector3.new(-117.1, 26, 75.8), Vector3.new(-114.4, 25.6, 53.2), Vector3.new(-100.2, 25.6, 35.1), Vector3.new(-89.7, 25.1, 17.5), Vector3.new(-71.4, 24.3, -1.8), Vector3.new(-38.3, 23.6, -8.7), Vector3.new(-9.7, 23.6, 3.9), Vector3.new(3.9, 25.1, 21), Vector3.new(20.9, 28, 31.5) } } },
		film = { from = Vector3.new(16, 20, 64), to = Vector3.new(-7.2, 17.176, 51.001), look = Vector3.new(0, 18, -10), view = 41.112, swim = Vector3.new(22, 13, 14), drift = Vector3.new(-5.178, 0.502, -2.989) },
	},
	{
		id = "G", name = "The White Grave", x = -998, y = -66, z = -14825, yaw = -0.3, sink = 2.378, site = "grave",
		water = { near = 60, far = 118, tones = { hex("#e9f2f0"), hex("#b9d2d1"), hex("#7ba3a8"), hex("#456f7b") }, light = 0.85, sun = 2.2, sunTone = hex("#fffdf2"), shaft = hex("#ffffff"), shafts = 5, mote = hex("#ffffff") },
		lamps = { { Vector3.new(24, 52, -6), hex("#fff4dc"), 30, 0.65 } }, -- where, tone, reach, strength
		animals = { { kind = "seal", at = CFrame.new(-17, 17, 14, 0.98786, 0.06908, -0.13917, -0.06976, 0.99756, 0, 0.13883, 0.00971, 0.99027), size = 1, drift = Vector3.new(4.455, -0.11, 0.626), road = { Vector3.new(-17.6, 15.2, 70.8), Vector3.new(-23.5, 18.7, 88.6), Vector3.new(-42.4, 21.9, 92.2), Vector3.new(-60.6, 23.9, 80), Vector3.new(-71.8, 24.6, 67.3), Vector3.new(-85.7, 24.9, 59.1), Vector3.new(-102.2, 25.4, 45.2), Vector3.new(-105.2, 26.5, 26), Vector3.new(-90.5, 27.9, 14.9), Vector3.new(-73.3, 28.4, 13.3), Vector3.new(-61.3, 27.1, 8.8), Vector3.new(-45.2, 23.8, 1.1), Vector3.new(-24.4, 19.3, 5.5), Vector3.new(-13.9, 15, 24), Vector3.new(-17.3, 12.6, 41.9), Vector3.new(-20.1, 12.8, 54.5) } }, { kind = "seal", at = CFrame.new(27, 31, -4, -0.84459, 0.41193, -0.34202, 0.43837, 0.89879, 0, 0.30741, -0.14993, -0.93969), size = 0.92, drift = Vector3.new(-5.558, 1.01, 2.023), road = { Vector3.new(70.1, 21.1, 53.4), Vector3.new(61, 21.9, 59.3), Vector3.new(50.4, 24.9, 68.8), Vector3.new(34.2, 29, 71.5), Vector3.new(21.7, 32.9, 60.2), Vector3.new(20, 35.4, 44), Vector3.new(21.2, 35.8, 31.8), Vector3.new(18.7, 34.4, 19.4), Vector3.new(20, 32.3, 3.8), Vector3.new(32.1, 30.4, -5.4), Vector3.new(47.8, 29.4, -1.9), Vector3.new(59.2, 28.9, 5.9), Vector3.new(70.6, 28.1, 10.8), Vector3.new(84.3, 26.7, 18.7), Vector3.new(90.6, 24.4, 33.7), Vector3.new(82.8, 22.2, 47.2) } } },
		film = { from = Vector3.new(16, 20, 64), to = Vector3.new(-7.2, 17.876, 51.03), look = Vector3.new(0, 22, -10), view = 43.779, swim = Vector3.new(15, 19, 14), drift = Vector3.new(-5.033, 1.492, -2.906) },
	},
	{
		id = "H", name = "The Offering Floor", x = 7077, y = -178, z = 13775, yaw = 0, sink = 2.629, site = "offering",
		water = { near = 62, far = 96, tones = { hex("#153c3a"), hex("#0c2828"), hex("#061817"), hex("#030c0c") }, light = 0.95, sun = 1.25, sunTone = hex("#bfe8d8"), shaft = hex("#4fa08e"), shafts = 5, mote = hex("#ffe7a0") },
		lamps = { { Vector3.new(0, 35.9, -31), hex("#5fe0b0"), 17, 0.8 }, { Vector3.new(15.228, 10.687, 14.238), hex("#ffc25a"), 7, 0.8 }, { Vector3.new(6.021, 2.457, 5.83), hex("#ffd07a"), 4.672, 0.62 }, { Vector3.new(37.38, 1.632, 20.902), hex("#ffd07a"), 4.647, 0.62 }, { Vector3.new(-39.11, 2.305, 20.805), hex("#ffb347"), 4.634, 0.62 }, { Vector3.new(4.462, 2.351, 4.431), hex("#ffb347"), 4.626, 0.62 }, { Vector3.new(-32.918, 1.14, 10.547), hex("#ffb347"), 4.473, 0.62 }, { Vector3.new(-18.887, 0.837, 7.046), hex("#6fe0b4"), 4.435, 0.62 }, { Vector3.new(14.156, 2.124, 15.5), hex("#ffb347"), 4.416, 0.62 }, { Vector3.new(10.861, 2.359, 11.896), hex("#ffb347"), 4.4, 0.62 }, { Vector3.new(31.77, 1.802, 18.389), hex("#6fe0b4"), 4.398, 0.62 }, { Vector3.new(-41.288, 1.672, 14.413), hex("#ffb347"), 4.397, 0.62 }, { Vector3.new(-17.447, 0.723, 4.418), hex("#ffb347"), 4.393, 0.62 }, { Vector3.new(-26.712, 0.661, 6.392), hex("#ffb347"), 4.388, 0.62 }, { Vector3.new(-44.678, 2.521, 30.543), hex("#6fe0b4"), 4.338, 0.62 }, { Vector3.new(-44.253, 2.468, 27.833), hex("#6fe0b4"), 4.336, 0.62 }, { Vector3.new(-40.055, 0.888, -0.553), hex("#ffd07a"), 4.305, 0.62 }, { Vector3.new(18.602, 3.238, 0.438), hex("#6fe0b4"), 4.289, 0.62 }, { Vector3.new(-10.554, 1.156, 6.624), hex("#ffd07a"), 4.287, 0.62 }, { Vector3.new(1.245, 1.908, 15.586), hex("#ffb347"), 4.28, 0.62 }, { Vector3.new(43.97, 1.468, 24.279), hex("#ffd07a"), 4.268, 0.62 }, { Vector3.new(37.8, 2.785, 7.47), hex("#ffb347"), 4.266, 0.62 }, { Vector3.new(-4.319, 1.536, 5.321), hex("#ffb347"), 4.239, 0.62 }, { Vector3.new(37.573, 2.108, 15.224), hex("#ffb347"), 4.236, 0.62 }, { Vector3.new(-15.039, 1.379, 12.689), hex("#ffb347"), 4.205, 0.62 }, { Vector3.new(-7.051, 1.34, 6.192), hex("#ffd07a"), 4.186, 0.62 }, { Vector3.new(-1.888, 1.737, 11.406), hex("#6fe0b4"), 4.048, 0.62 }, { Vector3.new(18.079, 2.063, 15.397), hex("#ffd07a"), 4.027, 0.62 }, { Vector3.new(11.561, 2.625, 6.327), hex("#ffd07a"), 4.021, 0.62 }, { Vector3.new(15.508, 2.68, 8.528), hex("#ffd07a"), 4.012, 0.62 }, { Vector3.new(-29.869, 1.001, 10.938), hex("#ffd07a"), 3.997, 0.62 }, { Vector3.new(-34.007, 1.661, 16.46), hex("#ffb347"), 3.889, 0.62 }, { Vector3.new(7.449, 25.371, 12.814), hex("#ffc25a"), 4, 0.6 }, { Vector3.new(31.05, 0.623, 27.778), hex("#ffd07a"), 3.867, 0.62 }, { Vector3.new(29.776, 1.093, 22.823), hex("#ffb347"), 3.865, 0.62 }, { Vector3.new(-30.099, 1.601, 16.145), hex("#ffb347"), 3.86, 0.62 } }, -- where, tone, reach, strength
		animals = { { kind = "viper", at = CFrame.new(1, 17, 11, 0.9697, 0.03386, -0.24192, -0.0349, 0.99939, 0, 0.24177, 0.00844, 0.9703), size = 1, drift = Vector3.new(4.366, -0.055, 1.089), road = { Vector3.new(55.1, 18.2, 82.9), Vector3.new(34.5, 17.9, 92.6), Vector3.new(10.6, 17.8, 93.9), Vector3.new(-3.6, 17.5, 81.5), Vector3.new(-5.6, 16.9, 64.9), Vector3.new(-8.1, 16.3, 50.3), Vector3.new(-11.2, 16.1, 31.7), Vector3.new(1, 17, 10.9), Vector3.new(28.2, 18.8, 2.9), Vector3.new(51.2, 21.2, 10.8), Vector3.new(64.7, 23.3, 19.1), Vector3.new(83.7, 24.4, 20.3), Vector3.new(108, 24.2, 26.8), Vector3.new(115.6, 22.8, 45.9), Vector3.new(98.2, 20.9, 65.2), Vector3.new(73.9, 19.2, 75.2) } } },
		film = { from = Vector3.new(16, 20, 64), to = Vector3.new(-7.2, 17.263, 51.003), look = Vector3.new(0, 18.5, -10), view = 41.112, swim = Vector3.new(-22, 9.5, 16), drift = Vector3.new(5.864, -0.251, -1.246) },
	},
	{
		id = "I", open = true, name = "Open water", x = -19500, y = -52, z = 5200, yaw = 0.3, sink = 56.873,
		water = { near = 56, far = 130, tones = { hex("#d8ecca"), hex("#93bfa6"), hex("#4f8a84"), hex("#27555c") }, light = 1.1, sun = 3.2, sunTone = hex("#fbffe6"), shaft = hex("#fbffe0"), shafts = 12, mote = hex("#ffffff") },
		fish = { { at = Vector3.new(-34, 22, -10), n = 60, spread = Vector3.new(10, 4, 5), back = hex("#e8dca0"), belly = hex("#8aa08a"), long = 1.5, yaw = 0.2 }, { at = Vector3.new(0, 0, 0), with = 1, n = 48, spread = Vector3.new(15, 7.5, 7), back = hex("#e8dca0"), belly = hex("#8aa08a"), long = 1.3, yaw = 0 } },
		animals = { { kind = "whale", at = CFrame.new(-2, 16, -2, 0.9384, -0.0011, -0.34554, 0.05234, 0.98891, 0.13898, 0.34155, -0.14851, 0.92806), size = 1, drift = Vector3.new(3.758, 0.073, 1.368), road = { Vector3.new(111, 7.5, 96.2), Vector3.new(86.8, 9.1, 113.8), Vector3.new(56.1, 10.1, 104.3), Vector3.new(35.4, 10.6, 85.2), Vector3.new(15.2, 11.1, 73.1), Vector3.new(-10.9, 12.2, 56.5), Vector3.new(-23, 14, 26.5), Vector3.new(-6.6, 15.9, 0.5), Vector3.new(20.6, 17, -8.8), Vector3.new(40.1, 16.6, -16.9), Vector3.new(61.5, 14.3, -33.5), Vector3.new(93.4, 11, -37.8), Vector3.new(117.2, 7.6, -14.8), Vector3.new(117.9, 5.3, 17.8), Vector3.new(111.8, 4.8, 41.4), Vector3.new(114.4, 5.7, 65.3) } }, { kind = "whale", at = CFrame.new(38, 28, -62, 0.91132, -0.06373, -0.40674, 0.06976, 0.99756, 0, 0.40575, -0.02837, 0.91355), size = 0.95, drift = Vector3.new(3.653, 0.098, 1.626), road = { Vector3.new(-99.4, 36.9, -71.3), Vector3.new(-94.2, 36.4, -95), Vector3.new(-71.5, 34.7, -110.2), Vector3.new(-46.6, 32.4, -112.8), Vector3.new(-29.1, 30.4, -110.9), Vector3.new(-14.5, 29.2, -113), Vector3.new(6.8, 28.9, -116.5), Vector3.new(32.9, 28.9, -111), Vector3.new(49.3, 28.8, -92.1), Vector3.new(44.1, 28.4, -68.4), Vector3.new(21.4, 27.9, -53.2), Vector3.new(-3.6, 27.8, -50.5), Vector3.new(-21, 28.7, -52.5), Vector3.new(-35.6, 30.8, -50.4), Vector3.new(-56.9, 33.4, -46.9), Vector3.new(-83, 35.7, -52.4) } }, { kind = "whale", at = CFrame.new(-66, 24, -96, 0.95048, -0.03319, -0.30902, 0.0349, 0.99939, 0, 0.30883, -0.01078, 0.95106), size = 1, drift = Vector3.new(3.804, 0.049, 1.236), road = { Vector3.new(-35.6, 4.5, -41.6), Vector3.new(-33.5, 8.4, -21.7), Vector3.new(-44, 13.4, -1.7), Vector3.new(-66, 17.8, 4.4), Vector3.new(-86.1, 20, -7.2), Vector3.new(-95.3, 19.5, -25.6), Vector3.new(-98.8, 16.8, -39.6), Vector3.new(-104.7, 13.2, -50.9), Vector3.new(-111.3, 10.2, -66.2), Vector3.new(-109.9, 8.4, -85.5), Vector3.new(-96.7, 7.8, -101.4), Vector3.new(-76, 7.3, -106.8), Vector3.new(-56.2, 6.4, -99.6), Vector3.new(-44.3, 4.7, -84.1), Vector3.new(-41.1, 3.1, -68), Vector3.new(-40, 2.7, -55.3) } }, { kind = "whale", at = CFrame.new(-25, 3, 3, 0.956, -0.10048, -0.27564, 0.10453, 0.99452, 0, 0.27413, -0.02881, 0.96126), size = 0.42, drift = Vector3.new(3.842, 0.147, 1.102), road = { Vector3.new(-37.6, -4.2, 89.5), Vector3.new(-57.9, -2.1, 95.5), Vector3.new(-76, -1.1, 83.7), Vector3.new(-81.2, -1.1, 58.9), Vector3.new(-72.3, -1.6, 35.2), Vector3.new(-57.5, -1.9, 21.4), Vector3.new(-44.8, -1.9, 15.1), Vector3.new(-34.9, -1.8, 8.2), Vector3.new(-22.1, -2.1, -2.1), Vector3.new(-2.8, -3.4, -8.2), Vector3.new(16.8, -5.6, 1.1), Vector3.new(24.2, -8.2, 25.3), Vector3.new(14.6, -10.1, 50), Vector3.new(-2.7, -10.6, 62.8), Vector3.new(-15.9, -9.4, 67.3), Vector3.new(-24.6, -7, 75.8) } } },
		film = { from = Vector3.new(19.981, 11, 71.22), to = Vector3.new(-3.823, 8.948, 59.401), look = Vector3.new(0, 14, -10), view = 41.112, swim = Vector3.new(25, 8, 20), drift = Vector3.new(-5.936, 0.876, 0) },
	},
	{
		id = "J", name = "The Drowned Terraces", x = -11050, y = -62, z = 1100, yaw = 0.2, sink = 1.989,
		water = { near = 58, far = 125, tones = { hex("#dfe0b4"), hex("#a6bf98"), hex("#648f7a"), hex("#3a6358") }, light = 0.8, sun = 2.9, sunTone = hex("#fff3d8"), shaft = hex("#fff6c4"), shafts = 9, mote = hex("#fff7cf") },
		fish = { { at = Vector3.new(24, 31, -22), n = 60, spread = Vector3.new(12, 3, 6), back = hex("#d9d0a0"), belly = hex("#8d9568"), long = 1.5, yaw = 2.9 }, { at = Vector3.new(-34, 42, -40), n = 36, spread = Vector3.new(8, 2.4, 5), back = hex("#d9d0a0"), belly = hex("#8d9568"), long = 1.4, yaw = 0.2 } },
		animals = { { kind = "cobbleshark", at = CFrame.new(8, 1.4, 17, -0.92718, 0, 0.37461, 0, 1, 0, -0.37461, 0, -0.92718), size = 0.9, drift = Vector3.new(0, 0, 0), road = { Vector3.new(29.6, 3.8, 51.4), Vector3.new(26.1, 4.1, 60.7), Vector3.new(21.5, 4.3, 72.2), Vector3.new(8.8, 4.4, 78.8), Vector3.new(-6, 4.6, 74), Vector3.new(-15.2, 5.1, 64.2), Vector3.new(-23.4, 5.8, 57.2), Vector3.new(-35.6, 6.3, 49), Vector3.new(-42.1, 6.5, 35.5), Vector3.new(-33.4, 6.2, 24.2), Vector3.new(-17.1, 5.4, 22.3), Vector3.new(-5, 4.4, 23.2), Vector3.new(6, 3.5, 19.9), Vector3.new(21.9, 3.1, 18.4), Vector3.new(35, 3.1, 27.1), Vector3.new(35.7, 3.4, 40.9) } } },
		film = { from = Vector3.new(9.889, 22, 63.882), to = Vector3.new(-11.625, 18.152, 48.271), look = Vector3.new(3, 8, -14), view = 41.112, swim = Vector3.new(-12, 18, 7), drift = Vector3.new(5.594, -0.752, 2.036) },
	},
	{
		id = "K", name = "The Storm Pillars", x = -19000, y = -120, z = -8000, yaw = 0.6, sink = 4.2,
		water = { near = 60, far = 112, tones = { hex("#7a819c"), hex("#4b5170"), hex("#282d48"), hex("#121629") }, light = 0.85, sun = 2, sunTone = hex("#d6dcff"), shaft = hex("#c8c6ec"), shafts = 7, mote = hex("#e8e6d0") },
		animals = { { kind = "thresher", at = CFrame.new(-9, 17, 6, 0.94585, -0.09941, -0.30902, 0.10453, 0.99452, 0, 0.30732, -0.0323, 0.95106), size = 1, drift = Vector3.new(3.089, 0.119, 1.004), road = { Vector3.new(-9.1, 9.8, 79.4), Vector3.new(-23, 10.1, 80.7), Vector3.new(-39.5, 11.7, 75.6), Vector3.new(-46.3, 13.6, 59.5), Vector3.new(-39.1, 15.2, 43.1), Vector3.new(-29.2, 16, 32.3), Vector3.new(-22.3, 16.4, 20.4), Vector3.new(-11.3, 16.9, 7.4), Vector3.new(5.3, 17.9, 5.5), Vector3.new(17.2, 19.4, 17.9), Vector3.new(21.6, 20.7, 32.4), Vector3.new(27.9, 21, 43.2), Vector3.new(36.6, 19.8, 57.8), Vector3.new(35.1, 17.1, 76.4), Vector3.new(19.7, 13.9, 85.9), Vector3.new(2.8, 11.1, 82.8) } }, { kind = "thresher", at = CFrame.new(20, 49, -52, -0.9374, -0.06555, -0.34202, -0.06976, 0.99756, 0, 0.34119, 0.02386, -0.93969), size = 0.8, drift = Vector3.new(-4.58, -0.119, 1.667), road = { Vector3.new(24.9, 50, -54.6), Vector3.new(16, 48.8, -48.7), Vector3.new(7.3, 50.2, -38.9), Vector3.new(-7.3, 53.5, -33.3), Vector3.new(-20.9, 57.4, -41.3), Vector3.new(-24.9, 60.6, -56.3), Vector3.new(-24.8, 62.3, -68.4), Vector3.new(-28.5, 62.5, -79.7), Vector3.new(-29.7, 62, -94.9), Vector3.new(-19.6, 61.6, -106), Vector3.new(-4, 61.7, -104.8), Vector3.new(7.7, 62.1, -97.9), Vector3.new(18.4, 61.7, -94.5), Vector3.new(32.6, 60, -89.9), Vector3.new(41.9, 56.9, -77), Vector3.new(37, 53.1, -62.5) } } },
		film = { from = Vector3.new(19, 17, 66), to = Vector3.new(-4.2, 15.023, 53.04), look = Vector3.new(3, 20, -10), view = 41.112, swim = Vector3.new(12, 27, 14), drift = Vector3.new(-3.435, 0.377, -4.905) },
	},
	{
		id = "L", open = true, name = "The Ploughed Floor", x = -6800, y = -51, z = -14800, yaw = 0, sink = 6.741,
		water = { near = 60, far = 120, tones = { hex("#d9e6e4"), hex("#9db8bd"), hex("#5b808a"), hex("#2d4f5b") }, light = 0.8, sun = 2.3, sunTone = hex("#fffdf2"), shaft = hex("#ffffff"), shafts = 6, mote = hex("#ffffff") },
		fish = { { at = Vector3.new(24, 30, -12), n = 70, spread = Vector3.new(9, 4, 5), back = hex("#eef2ea"), belly = hex("#8fa6a8"), long = 1.3, yaw = 2.8 } },
		animals = { { kind = "seal", at = CFrame.new(-15, 19, 12, 0.96985, -0.17101, -0.17365, 0.17365, 0.98481, 0, 0.17101, -0.03015, 0.98481), size = 1, drift = Vector3.new(5.898, 0.37, 1.04), road = { Vector3.new(-8, 3.6, 69.3), Vector3.new(-22, 4.1, 66), Vector3.new(-42.9, 7.2, 61.6), Vector3.new(-58.1, 11.6, 47.2), Vector3.new(-52.9, 15.8, 30.8), Vector3.new(-35.6, 18.5, 22.7), Vector3.new(-22.3, 19.3, 17.6), Vector3.new(-10.4, 18.7, 8.8), Vector3.new(8.4, 17.9, 4.4), Vector3.new(26.4, 17.4, 13.4), Vector3.new(33.1, 17.5, 28.9), Vector3.new(35.7, 17.5, 41.5), Vector3.new(42.8, 16.2, 55), Vector3.new(44.5, 13.4, 72.3), Vector3.new(29.3, 9.5, 82.7), Vector3.new(7.2, 5.7, 78.3) } }, { kind = "seal", at = CFrame.new(4, 31, -16, 0.87811, 0.09229, -0.46947, -0.10453, 0.99452, 0, 0.4669, 0.04907, 0.88295), size = 0.75, drift = Vector3.new(0, 0, 0), road = { Vector3.new(22.7, 33.6, 9.7), Vector3.new(15.6, 34.1, 23.2), Vector3.new(12.5, 35.2, 35.5), Vector3.new(7.9, 36.9, 51.8), Vector3.new(-7.5, 38.7, 62.3), Vector3.new(-25.2, 39.7, 56.4), Vector3.new(-34.2, 38.9, 42.6), Vector3.new(-41.6, 36.1, 34.4), Vector3.new(-56.4, 32, 27.2), Vector3.new(-67.1, 28, 11.4), Vector3.new(-58.5, 25.4, -5.1), Vector3.new(-38.5, 25.1, -9.8), Vector3.new(-23.1, 26.6, -8.2), Vector3.new(-10.6, 29.1, -12.2), Vector3.new(7.2, 31.5, -15.9), Vector3.new(22.2, 33, -7.1) } } },
		film = { from = Vector3.new(17.999, 18, 63.784), to = Vector3.new(-5.375, 15.702, 51.117), look = Vector3.new(1, 19, -10), view = 42.406, swim = Vector3.new(21, 14, 16), drift = Vector3.new(-4.888, 0.627, -3.423) },
	},
	{
		id = "M", name = "The Reef Towers", x = 16600, y = -88, z = -1500, yaw = -0.4, sink = 42.328,
		water = { near = 58, far = 130, tones = { hex("#c6e6da"), hex("#78b7b2"), hex("#3c7f89"), hex("#1a4858") }, light = 0.8, sun = 2.4, sunTone = hex("#fffbe8"), shaft = hex("#ffffff"), shafts = 10, mote = hex("#ffffff") },
		fish = { { at = Vector3.new(4, 22, -16), n = 80, spread = Vector3.new(14, 5, 6), back = hex("#f3e3a8"), belly = hex("#c79a58"), long = 1.5, yaw = 0.3 }, { at = Vector3.new(34, 56, -30), n = 50, spread = Vector3.new(9, 3, 6), back = hex("#dfeade"), belly = hex("#7ea6a4"), long = 1.4, yaw = 3 } },
		animals = { { kind = "ray", at = CFrame.new(-8, 31, -2, 0.90465, -0.28158, -0.31986, 0.13917, 0.90465, -0.40278, 0.40278, 0.31986, 0.85759), size = 0.9, drift = Vector3.new(0, 0, 0), road = { Vector3.new(59.3, 37.2, 57.6), Vector3.new(47.8, 35.5, 64.7), Vector3.new(38.7, 34.3, 74.8), Vector3.new(23.4, 33.8, 82.4), Vector3.new(5.2, 33.4, 76.7), Vector3.new(-4.7, 32.7, 61.3), Vector3.new(-8.6, 31.4, 47.7), Vector3.new(-16.2, 29.9, 35), Vector3.new(-22.1, 29, 17.6), Vector3.new(-13.2, 29.2, 3.2), Vector3.new(6.6, 31, 2.7), Vector3.new(23.1, 33.9, 10.4), Vector3.new(36, 37, 14), Vector3.new(53.9, 39.2, 16.4), Vector3.new(70.8, 39.8, 28.4), Vector3.new(71.8, 38.9, 46) } }, { kind = "ray", at = CFrame.new(17, 12, -34, -0.93454, 0.02468, -0.35499, -0.10453, 0.93454, 0.34015, 0.34015, 0.35499, -0.87079), size = 0.8, drift = Vector3.new(-2.817, -0.11, 1.025), road = { Vector3.new(-8.6, 6.3, -18.6), Vector3.new(-12.5, 6.4, -23.1), Vector3.new(-14.7, 7.4, -28.9), Vector3.new(-14.4, 8.9, -35.4), Vector3.new(-11.3, 10.4, -41.2), Vector3.new(-6.2, 11.3, -45.1), Vector3.new(0, 11.7, -46.8), Vector3.new(6.1, 11.6, -46.2), Vector3.new(11.6, 11.5, -43.4), Vector3.new(15.5, 11.6, -38.6), Vector3.new(17.2, 11.8, -32.7), Vector3.new(16.8, 11.9, -26.4), Vector3.new(14, 11.4, -20.5), Vector3.new(9.1, 10.3, -16.2), Vector3.new(2.8, 8.8, -14.5), Vector3.new(-3.4, 7.2, -15.4) } } },
		film = { from = Vector3.new(17.999, 20, 65.789), to = Vector3.new(-5.37, 17.342, 53.1), look = Vector3.new(1, 19, -10), view = 41.749, swim = Vector3.new(9, 14, 10), drift = Vector3.new(-3.405, -0.876, -4.862) },
	},
	{
		id = "N", name = "The Sandfalls", x = -6500, y = -140, z = 14100, yaw = 0, sink = 3.999,
		water = { near = 62, far = 104, tones = { hex("#2c5b55"), hex("#173a38"), hex("#0b2324"), hex("#041113") }, light = 0.95, sun = 1.9, sunTone = hex("#d6ecd8"), shaft = hex("#7fc0ac"), shafts = 6, mote = hex("#ecdca8") },
		lamps = { { Vector3.new(-9.5, 24, -13), hex("#ffb347"), 7, 0.8 }, { Vector3.new(-6.534, 7.784, -5.409), hex("#b9a676"), 13.606, 0.216 }, { Vector3.new(-4.71, 3.057, -5.409), hex("#b9a676"), 13.04, 0.216 }, { Vector3.new(-19.097, 5.994, -5.409), hex("#b9a676"), 12.966, 0.216 }, { Vector3.new(-13.457, 5.075, -5.409), hex("#b9a676"), 11.298, 0.216 }, { Vector3.new(-19.955, 8.779, -5.409), hex("#b9a676"), 11.188, 0.216 }, { Vector3.new(-15, 1.9, 8), hex("#ffb347"), 4, 0.6 }, { Vector3.new(7, 1.9, -2), hex("#ffb347"), 4, 0.6 }, { Vector3.new(30, 1.9, -8), hex("#ffb347"), 4, 0.6 }, { Vector3.new(-34, 1.9, -4), hex("#ffb347"), 4, 0.6 }, { Vector3.new(45.538, 6.958, -18.705), hex("#b9a676"), 10.521, 0.216 }, { Vector3.new(-9.649, 8.572, -5.409), hex("#b9a676"), 10.074, 0.216 }, { Vector3.new(49.669, 4.166, -18.705), hex("#b9a676"), 9.944, 0.216 }, { Vector3.new(-10.52, 4.928, -5.409), hex("#b9a676"), 9.899, 0.216 }, { Vector3.new(-19.556, 3.708, -5.409), hex("#b9a676"), 9.712, 0.216 }, { Vector3.new(-9.734, 4.226, -5.409), hex("#b9a676"), 9.476, 0.216 }, { Vector3.new(-38.821, 3.447, -7.378), hex("#b9a676"), 9.192, 0.216 }, { Vector3.new(-36.475, 5.663, -7.378), hex("#b9a676"), 9.092, 0.216 }, { Vector3.new(51.53, 2.973, -18.705), hex("#b9a676"), 9.057, 0.216 }, { Vector3.new(50.727, 2.586, -18.705), hex("#b9a676"), 8.367, 0.216 }, { Vector3.new(57.95, 5.63, -18.705), hex("#b9a676"), 8.292, 0.216 }, { Vector3.new(-34.876, 2.581, -7.378), hex("#b9a676"), 8.033, 0.216 }, { Vector3.new(-37.475, 3.989, -7.378), hex("#b9a676"), 7.645, 0.216 }, { Vector3.new(-34.689, 2.711, -7.378), hex("#b9a676"), 7.412, 0.216 }, { Vector3.new(14.556, 2.52, -22.251), hex("#b9a676"), 7.343, 0.216 }, { Vector3.new(53.06, 2.828, -18.705), hex("#b9a676"), 7.191, 0.216 }, { Vector3.new(52.782, 4.225, -18.705), hex("#b9a676"), 7.109, 0.216 }, { Vector3.new(13.497, 4.872, -22.251), hex("#b9a676"), 6.614, 0.216 }, { Vector3.new(53.277, 3.104, -18.705), hex("#b9a676"), 6.599, 0.216 }, { Vector3.new(-39.648, 5.526, -7.378), hex("#b9a676"), 6.476, 0.216 }, { Vector3.new(47.856, 7.6, -18.705), hex("#b9a676"), 6.447, 0.216 }, { Vector3.new(14.372, 2.301, -22.251), hex("#b9a676"), 6.398, 0.216 }, { Vector3.new(-39.377, 6.015, -7.378), hex("#b9a676"), 6.295, 0.216 }, { Vector3.new(-40.546, 4.898, -7.378), hex("#b9a676"), 6.26, 0.216 }, { Vector3.new(13.563, 4.93, -22.251), hex("#b9a676"), 5.985, 0.216 }, { Vector3.new(-37.171, 2.787, -7.378), hex("#b9a676"), 5.919, 0.216 } }, -- where, tone, reach, strength
		sand = { { Vector3.new(-44.347, 22.5, -18.653), Vector3.new(-43.913, 2.187, -13.853), 0.839, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(-40.585, 22.5, -18.653), Vector3.new(-40.237, 0.8, -13.853), 1.787, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(-46.021, 41.5, -40.654), Vector3.new(-45.587, 21.965, -35.854), 0.823, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(-42.504, 41.5, -40.654), Vector3.new(-42.156, 21.8, -35.854), 1.696, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(-46.826, 61.5, -65.747), Vector3.new(-46.391, 45.924, -60.947), 0.653, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(-44.076, 61.5, -65.747), Vector3.new(-43.728, 40.8, -60.947), 1.377, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(-47.564, 79.5, -72.57), Vector3.new(-47.13, 64.372, -67.77), 0.664, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(-45.621, 79.5, -72.57), Vector3.new(-45.273, 60.8, -67.77), 1.209, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(-15.886, 22.5, -19.872), Vector3.new(-16.268, 3.885, -15.072), 1.435, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(-11.378, 22.5, -19.872), Vector3.new(-11.792, 0.8, -15.072), 2.473, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(-5.984, 22.5, -19.872), Vector3.new(-6.051, 5.609, -15.072), 1.415, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(-13.42, 41.5, -46.178), Vector3.new(-13.802, 23.253, -41.378), 1.274, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(-9.785, 41.5, -46.178), Vector3.new(-10.199, 21.8, -41.378), 2.47, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(-4.508, 41.5, -46.178), Vector3.new(-4.574, 26.941, -41.378), 0.981, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(-12.389, 61.5, -56.373), Vector3.new(-12.77, 43.322, -51.573), 1.103, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(-8.766, 61.5, -56.373), Vector3.new(-9.18, 40.8, -51.573), 1.781, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(-4.467, 61.5, -56.373), Vector3.new(-4.533, 41.998, -51.573), 1.13, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(-11.806, 79.5, -68.671), Vector3.new(-12.188, 65.477, -63.871), 0.941, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(-7.926, 79.5, -68.671), Vector3.new(-8.34, 60.8, -63.871), 1.905, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(-4.874, 79.5, -68.671), Vector3.new(-4.941, 60.949, -63.871), 0.894, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(13.055, 22.5, -32.506), Vector3.new(13.504, 4.34, -27.706), 0.762, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(16.439, 22.5, -32.506), Vector3.new(16.625, 0.8, -27.706), 1.301, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(11.206, 41.5, -43.928), Vector3.new(11.655, 24.995, -39.128), 0.607, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(14.146, 41.5, -43.928), Vector3.new(14.332, 21.8, -39.128), 1.121, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(9.851, 61.5, -47.411), Vector3.new(10.301, 42.242, -42.611), 0.487, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(12.052, 61.5, -47.411), Vector3.new(12.237, 40.8, -42.611), 0.971, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(8.229, 79.5, -67.848), Vector3.new(8.678, 62.901, -63.048), 0.55, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(9.85, 79.5, -67.848), Vector3.new(10.035, 60.8, -63.048), 1.103, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(49.481, 22.5, -31.765), Vector3.new(49.104, 5.633, -26.965), 1.016, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(52.682, 22.5, -31.765), Vector3.new(52.692, 0.8, -26.965), 2.322, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(57.543, 22.5, -31.765), Vector3.new(57.931, 5.601, -26.965), 1.205, hex("#84774f"), hex("#cfbf8e"), 0.92 }, { Vector3.new(51.438, 41.5, -32.305), Vector3.new(51.061, 24.057, -27.505), 0.832, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(54.776, 41.5, -32.305), Vector3.new(54.786, 21.8, -27.505), 1.816, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(58.655, 41.5, -32.305), Vector3.new(59.043, 25.138, -27.505), 0.84, hex("#84774f"), hex("#cfbf8e"), 0.791 }, { Vector3.new(53.14, 61.5, -56.662), Vector3.new(52.763, 45.828, -51.862), 0.888, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(56.768, 61.5, -56.662), Vector3.new(56.778, 40.8, -51.862), 1.944, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(59.512, 61.5, -56.662), Vector3.new(59.9, 44.651, -51.862), 0.746, hex("#84774f"), hex("#cfbf8e"), 0.607 }, { Vector3.new(55.655, 79.5, -77.817), Vector3.new(55.278, 62.626, -73.017), 0.871, hex("#84774f"), hex("#cfbf8e"), 0.46 }, { Vector3.new(59.085, 79.5, -77.817), Vector3.new(59.095, 60.8, -73.017), 1.343, hex("#84774f"), hex("#cfbf8e"), 0.46 } }, -- from, to, width, dark, light, strength
		animals = { { kind = "viper", at = CFrame.new(12, 22, 6, -0.9374, -0.06555, 0.34202, -0.06976, 0.99756, 0, -0.34119, -0.02386, -0.93969), size = 0.95, drift = Vector3.new(-4.227, -0.11, -1.539), road = { Vector3.new(70.7, 28.2, 58), Vector3.new(73.4, 32.8, 78.2), Vector3.new(61.5, 36.9, 96.9), Vector3.new(36, 38.7, 98.8), Vector3.new(14.5, 37.3, 86), Vector3.new(0.2, 33.2, 74.8), Vector3.new(-18.5, 27.9, 67.2), Vector3.new(-38, 23.3, 52.1), Vector3.new(-39.6, 20.6, 30.8), Vector3.new(-21.7, 20.2, 16.9), Vector3.new(-1.6, 21.1, 11.6), Vector3.new(14.8, 22.2, 4.4), Vector3.new(36.3, 22.6, -2.3), Vector3.new(60, 22.5, 4.6), Vector3.new(70.8, 22.9, 24.1), Vector3.new(69.4, 24.6, 42.5) } } },
		film = { from = Vector3.new(15.999, 20, 62.216), to = Vector3.new(-7.024, 17.702, 48.923), look = Vector3.new(1, 21, -12), view = 41.749, swim = Vector3.new(-25, 15, 15), drift = Vector3.new(5.946, 0.502, 0.625) },
	},
	{
		id = "O", name = "The Anchor Field", x = 5000, y = -78, z = -2150, yaw = 0.4, sink = 3.934,
		water = { near = 60, far = 116, tones = { hex("#cfc09a"), hex("#968a68"), hex("#585a48"), hex("#2c352f") }, light = 0.78, sun = 2.7, sunTone = hex("#ffedc8"), shaft = hex("#fff0c8"), shafts = 7, mote = hex("#f4e6c0") },
		fish = { { at = Vector3.new(24, 30, -14), n = 46, spread = Vector3.new(10, 3, 4), back = hex("#ecd9a6"), belly = hex("#a08a5a"), long = 1.5, yaw = 3 } },
		animals = { { kind = "saltdrake", at = CFrame.new(12, 6, 13, -0.97576, -0.06823, 0.20791, -0.06976, 0.99756, 0, -0.20741, -0.0145, -0.97815), size = 0.85, drift = Vector3.new(0, 0, 0), road = { Vector3.new(34, 1.6, 76), Vector3.new(21.8, 0.4, 79.6), Vector3.new(9.1, 0.8, 88.4), Vector3.new(-9.1, 2.4, 93.1), Vector3.new(-22.4, 4.6, 82.9), Vector3.new(-21.6, 6.6, 65.2), Vector3.new(-15.6, 7.8, 51.3), Vector3.new(-13.7, 8.2, 38.5), Vector3.new(-9.2, 8.1, 22.3), Vector3.new(5.3, 8.1, 11.5), Vector3.new(21.8, 8.3, 14.9), Vector3.new(32.2, 8.8, 24.6), Vector3.new(42.4, 8.8, 30.8), Vector3.new(56.2, 8, 38.8), Vector3.new(61.9, 6.2, 54.8), Vector3.new(51, 3.8, 70.2) } } },
		film = { from = Vector3.new(13.994, 20, 64.432), to = Vector3.new(-8.846, 16.737, 50.813), look = Vector3.new(0, 15.5, -10), view = 41.112, swim = Vector3.new(-21, 22, 12), drift = Vector3.new(5.862, -0.752, 1.034) },
	},
	{
		id = "P", name = "The Net Rows", x = 2300, y = -33.5, z = -4450, yaw = 0, sink = 2.225,
		water = { near = 58, far = 118, tones = { hex("#d8e2c2"), hex("#a5bf9f"), hex("#6b8f7b"), hex("#456a5d") }, light = 0.85, sun = 2.7, sunTone = hex("#fff8dc"), shaft = hex("#fffbd8"), shafts = 11, mote = hex("#fffbe0") },
		fish = { { at = Vector3.new(-26, 18, -30), n = 110, spread = Vector3.new(9, 5, 5), back = hex("#eef0dc"), belly = hex("#94a694"), long = 1.5, yaw = 0.2 }, { at = Vector3.new(6, 21, 2), n = 44, spread = Vector3.new(7, 2.4, 3), back = hex("#eef0dc"), belly = hex("#94a694"), long = 1.4, yaw = 3 } },
		animals = {  },
		film = { from = Vector3.new(16, 17, 62), to = Vector3.new(-7.2, 14, 49), look = Vector3.new(0, 14, -10), view = 41.112, swim = Vector3.new(14, 16, 12), drift = Vector3.new(-5.764, -0.627, -1.544) },
	},
	{
		id = "Q", name = "The Black Plain", x = -23200, y = -318, z = -17600, yaw = 0.2, sink = 8.89,
		water = { near = 56, far = 170, tones = { hex("#1c3346"), hex("#102132"), hex("#081320"), hex("#030810") }, light = 0.9, sun = 1.5, sunTone = hex("#c2dcf0"), mote = hex("#fff0c0") },
		lamps = { { Vector3.new(0, 74, -104), hex("#3c6480"), 130, 0.55 }, { Vector3.new(-26, 24, 2), hex("#ffe9a8"), 12, 0.22 }, { Vector3.new(42, 20, 2), hex("#ffe9a8"), 10, 0.18 } }, -- where, tone, reach, strength
		animals = { { kind = "kraken", at = CFrame.new(21, 25, -4, -0.97522, 0.17196, -0.13917, 0.17365, 0.98481, 0, 0.13706, -0.02417, -0.99027), size = 0.82, drift = Vector3.new(1.581, -0.099, -0.222), road = { Vector3.new(21.3, 31.4, 61.5), Vector3.new(3.5, 30.6, 51), Vector3.new(3.8, 28.8, 25.2), Vector3.new(17.1, 25.9, 1.9), Vector3.new(26.1, 23, -15.6), Vector3.new(32.4, 21.2, -40.5), Vector3.new(50.6, 21.5, -67.9), Vector3.new(76, 24, -73), Vector3.new(89.5, 27.8, -51.8), Vector3.new(91, 31.7, -28.5), Vector3.new(97.3, 34.3, -14.5), Vector3.new(107.4, 35.1, 3.9), Vector3.new(103.5, 34.5, 31), Vector3.new(82.9, 33.2, 49.9), Vector3.new(61, 32.1, 54.3), Vector3.new(42.6, 31.6, 57.5) } } },
		film = { from = Vector3.new(15.994, 20, 64.432), to = Vector3.new(-6.847, 17.701, 50.829), look = Vector3.new(2, 21, -10), view = 41.749, swim = Vector3.new(0, 16, 13), drift = Vector3.new(-5.775, 0.502, 1.547) },
	},
} :: { Place }

Places.ById = {} :: { [string]: Place }
for _, place in Places.List do
	place.cf = CFrame.new(place.x, place.y, place.z) * CFrame.Angles(0, place.yaw, 0)
	Places.ById[place.id] = place
end

-- Are the models in the game? Until they are, the older dive sites stand.
local ready = false
function Places.on(): boolean
	ready = ready or game:GetService("ReplicatedStorage"):FindFirstChild("DivePlaces") ~= nil
	return ready
end

function Places.near(x: number, z: number, reach: number): Place?
	local r = Places.Radius + reach
	for _, place in Places.List do
		if (x - place.x) ^ 2 + (z - place.z) ^ 2 < r * r then
			return place
		end
	end
	return nil
end

function Places.floor(x: number, z: number, bed: number): number
	local place = Places.near(x, z, Places.Edge)
	if not place then
		return bed
	end
	local far = math.sqrt((x - place.x) ^ 2 + (z - place.z) ^ 2)
	local k = math.clamp((Places.Radius + Places.Edge - far) / Places.Edge, 0, 1)
	k = k * k * (3 - 2 * k)
	return bed + (place.y - place.sink - bed) * k
end

return Places
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DivePlaceFinds', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what can be taken in each of the new places under the sea, where an eel waits and where air is caught (data only, written by game-places/lay_finds.py from the models themselves).
-- Dependencies: none.
-- Public: [letter of DivePlaces] = { finds, eels, air, ground }, in the place's own space: y above its middle, as its model has it.
--   ground = its height every 8 studs, a letter each (byte - 80 studs; "!" = nothing there), 30 to a row from x -116, rows from z 43 backwards.

local function f(kind: string, x: number, y: number, z: number): any
	return { kind = kind, x = x, y = y, z = z }
end

return {
	A = {
		ground = "!RRRSTSQQQRRRQPPQRRQPQRSSRRRS!!RRRSSSQQQRRQPPPRRRQQQRSSRRRS!!SRRSSRQQQRRQPPPQRRQQQRSSRRRS!!SSRRRRRRRRQQQPPQQRQRRRRRRRSS!!SSSRRRRRRQQQQPPQPQRRRRRRSSSS!!TTSRQRRSRQPQQPPPPQRSRRQRSSSS!!TTSRQQRSRQPQQPPPPQRRRRQRSSSS!!SSSRRRRRRQQQQPPQQQRRRRRRRSSS!!RSRRSRRQRRQQQPPPRQQQRRRRRRSS!!RRRSSRRQQRRRQPPQRRQQQRSSRRRS!!RRRSSSQQQRRRQPPQRRQQQRSSRRRS!!RRRSSRRQQRRQQPPQQRQQQRSSRRRS!!SSSRRRRRRQQQQPPQQQRRRRRRSRSS!!SSSRRRRRRQPQQPPQQQRRRRQRSSSS!!TTSRQRSSRQPQQPPPPQRSRQQRSSSS!!TSSRRRRSRQQQQPPPPQRSRRQRSSSS!!SSSRRRRRRQQQPPPQQQQRRRRRRSSS!!RRRSSRRQQRRQPPPQRRQQQRSSRRRS!!RRRSSSQQQRRRPPPQRRQPQRSSRRRS!!RRRSSSRQQRRRQPPQRRQQQRSSRQRS!!SRRSSRRQQRRQQPQQRRQQRRSRRRSS!!SSSRRRRRRQQQQPPQQQQRRRRRRSSS!!STSRRRRSRQPPQPPPPQRRRRQRSTSS!",
		finds = { f("amphorae", -13, 1.37, -8), f("amphorae", 13, 0.33, -72), f("iron", 12, 0.74, 14), f("silver", -46, 1.36, -48), f("clam", 56, 1.69, -34), f("chest", 46, 1, -92), f("name", 4, 0, -113) },
		eels = { { x = -44, y = 1.95, z = -20, yaw = 1.57 } },
		air = {},
	},
	B = {
		ground = "QQQQQQQPPQQQQQQQPPPQQQQQQQPPPQQRRRQQPPPPQRRRQQPOPQQRRRQPOPPPQRRRQQPPPPQRRRQPPOPPRRRRQPOOPQQQQQQQPPQQQQQQQPQPQQQQQQQQPPQQQPPPQQQRRQQPPPQQRRRQQPPPQQRQQQQPOPPQRRRQQPOOPQRRRQPPOPQRRRRQQPPPPQRRRQPPPPQQRRRQPPOPQQRRRQQQQPQQQQQQQQQQQSRRQQQPPQQQQQQQQQRRQQPPPQQQRRQPPPPQQQQQQPPPPQQRRRQQPOPPQRRRQPPOPPRRRRQPOOPPQRRRQQPPPPQRRRQQPOPQQRRRQPPPPQQQQQQQQQPQQQQQQQQQPQQQQQQQQQQQQPPPPQRRQQQPPPQQRRQQQPPPQQRRQQPPOPPQRRRQPPOPPQRRRQPPOPQQRRRQQPPPPQRRRQPPPPPQRRRQQPPPQQRRRQQQQQQQQQQQQQQQQQQQQQQQPQQQQQQQQRRRQQPPPQQRRQQQPPPQQRRQQPPPPQQRSRQPPOPPQRRRQPOOPPRRRRQPPOPPQRRRQQPPPPQRRRQPPPPQQRRRQQPPPQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQPPPPQQQRRQQPPPPQRRRQPPPPQQRRRQQPOOPQRRRQPPOPQQRRRQPPOPPRRRRQQPPPPQRRRQQPPPPQQRRQPPOPPQRRRQ",
		finds = { f("amphorae", -18, -0.46, 4), f("amphorae", 15, 1.67, 11), f("amphorae", -15, 17.73, -20), f("cask", 3, 0.73, 13), f("oak", -38, 0.69, -34), f("iron", 50, 0.39, -14), f("bell", 6, 12.83, -13), f("name", 52, 0.09, 8) },
		eels = { { x = -22, y = 2.66, z = -32, yaw = 0 } },
		air = {},
	},
	C = {
		ground = "QQQQQRRRQQQQQQQQRRRRQQQQQQQQRRPPPPPQQQPPPPPPPPQQQQPPPPPPPQQQQQQQRRRRQRQQQQQRRRRRQQQQQQQRRRPPPPPQQQQPPSPPPPQRSQQPPPPPPQQQQQQQQRRRRQQQQQQRRRRRQQQQQQQRRRPPPPPQQQQRQPPPPQQQQQQQPPPPPQQQPPPQQQQQQRRQPPQQQQQSRQPPPQQQQRPPPPQQQQQPPPPQQPQQQQPPPPPPPQQQPPPPQQQQQPPPPRPQRRQQQPPPPPQQQQPPPQQQQRTRPPPPQRQQQQQQRPPPQQQQPPPPPQQQQPPPPPPQQQQQQQPPPPPQQQQPQQQRQRRQQQQQRRRRQRRQQPQQQQQRPPPPPQQQPPPPPPPPQQQQPPPPPPPQQQQQQQRRRRRQQQQQQRRRRRRQQQQQRRRRPPPPPQQQPPPPPPPPQQQQPPPOPPPPQQPPPPPPQQPPPPOPPPQQQPPPPPPPPQQQPOPPPPQPPPPPOPPPPQQPPPPOOPPPPQPOPPPPPPPPPOOPPPPQPPPPOOPPPPQPOPPPPPQQPPPOOPPPPQQPPPPOPPPPQQOPPPPQQQPPPOOOPPPQQPPPOOPPPPQQOOPPPPQPPPPPOPPPPQQQPPPPPPPPQQPOPPPQQPPPPOOPPPQPQPPPPOPPPPPQOOPPPPQQPPPPOPPPPQQPPPOOPPPPQQ",
		finds = { f("clam", 16, 2.06, -8), f("clam", -25.25, -0.62, -16.3), f("clam", 47, -0.15, -17), f("clam", -6.5, 0.28, -22), f("clam", 6, 0.24, 19), f("red", -54, 0.49, -20), f("red", 36, 1.5, 24), f("red", 74, -0.11, -30), f("dark_clam", -72, 0.55, -90), f("dark_clam", 72, -0.69, -92), f("hoard", 8, 0.32, -94), f("name", 34, 0.3, -94) },
		eels = { { x = 24, y = 1.01, z = -30, yaw = 3.14 }, { x = -62, y = 0.71, z = -18, yaw = 3.14 } },
		air = {},
	},
	D = {
		ground = "PPOOPPQQRRRRQPPOOPPQQRRRQQQPPOPPPOPPQQRRRQQPPPPPPQQRRRQQPPPOQPPPPPQQRQQQQQPPPPQQQRQQQQPPPPQQQQQQQQQQQQQQQQQQQQQQPQQQQQQQQQQQQQQPPPPPQQQRRRQQPPPPPPQQQRQRRRRQQPPOPPQQRRRRQQPPOOPQQRRRQRRRRQQPPPPPQQRRRRQQPPPPPPQRRRQQQQQQQQPQQPQQQRTQQQQPPPPQQQQQQQQPQQQQQQQQQQQQQQQQQQQQQQQQPPQPPPPPQQRRRQQQPPPPPQQQQRQQPPPPPPOOPPQRRRRQQPPOOPPQQRRRRQPPOOPPPPPPQQRRRRQPPPPPPQQRRRQQQPPOQPPPPPQQQQQQQQPPPPQQQQQQQQQPPPQQQQQQQQPPPQQQQQQQQQPQQPQQQQQQQQRRQQQPPPPPQQQRRRQQPPPPPPQQRRQRRRRQQPOOOPPQRRRRQQPPOPPQQRRRQRRRRQQPPPPPQQQRRRQQPPOPPPQQRRQQQQQQQPPPPPQQQQQQQQQPPPPQQQQQQQQPPQQQQQQQQQPPPQQQQQQQQQQPPPPPPPPPQQRRRQQQPPPPPQQQRRQQPPPPPPOOPPQQRRRRQPPOOPPQQRRRRQPPPOQPPOPPQQRRRQQPPPPPPQQRRRQQQPPPQPPPQQQQQQQQQQPPPPPQQQQQQQQQPP",
		finds = { f("chest", -0.5, 1.73, -8), f("iron", -31, -0.37, -8), f("cask", 13.5, 1.55, -8), f("cask", 26, 0.48, -22), f("copper", 44, -0.02, -2), f("bell", 62, 0.16, -15), f("oak", -54, 0.57, -20), f("name", 21.5, 1.35, -8), f("name", -18, 0.42, -22) },
		eels = { { x = -10, y = 1.61, z = 3, yaw = 3.14 }, { x = 34, y = 0.61, z = -32, yaw = 0 } },
		air = { { x = 59, y = 15.6, z = -15, r = 4 } },
	},
	E = {
		ground = "!PPQQQPPPPPQQQQPPPPPQQQQPPPPP!!PQQQQPPOPPQRQQPPPPPQQQQPPPPQ!!PQQQQPPPPPQQQQPPPPQQQQQPPPPQ!!PQQQPPPPPPQQQQPPPPPQQQPPPPPQ!!QPPPPQQQQPPPPPQQQQPPPPPQQQQP!!QPOPPQQQQQPPPPQQQQPPOPPQQQQP!!PPPPPPQQQPPPPPQQQQPPPPPQQQQP!!PPPPPPQQQPPPPPQSQQPPPPPQQQQP!!PQQQQPPPPPQQQQPPPPQQQQQPPPPP!!PQQQQPPPPP[[[^^[[[PQQQQPPPPQ!!PQQQQPPPPPQQQQPPPPQQQQPPPPPQ!!PPQPQPPPPPQQQPPPPPQQQQPPPPPP!!PPPPPQQQQPPPPPQQQQPPPPPQQQQP!!PPOPPQQQQQPOPPQQQQPPOPPQQQQP!!QPPPPPQQQPPPPPQQQQPPPPPQQQQP!!QPPPQQQPQPPPPPPQQPPPPPPQQQQP!!PQQQQPPPPQQQQQPPPPQQQQPPPPPQ!!PQQQQPPOPPQQQQPPPPPQQQQPOPPQ!!PQQQQPPPPPQQQQPPPPQQQQQPPPPQ!!PQPPPPPPPPPQPQPPQPPPPQPPQPPP!!QPPPPQQQQPPPPPQQQQPPPPPQQQQP!!QPPPPQQQQQPOPPQQQQPPOPPQQQQP!!QPPPPQQQQQPPPPQQQQPPPPQQQQQP!",
		finds = { f("hoard", 0, 0.21, -20), f("amphorae", -22, 0.78, -20), f("amphorae", 22, 0.1, -20), f("amphorae", -10, -0.52, -2), f("cask", 40, 0.25, -14), f("chest", 8, -0.39, -38), f("dark_clam", -46, 0.96, -8), f("dark_clam", 56, -0.32, 8), f("red", -34, 0.33, 24), f("oak", -42, -0.15, -28), f("name", 14, 1.37, 0), f("name", -14, 1.24, -36) },
		eels = { { x = -40, y = 0.26, z = -20, yaw = 1.57 } },
		air = { { x = 0, y = 16, z = -16, r = 4 } },
	},
	F = {
		ground = "RRRQPOOOPQRRRRQPPOOPQRRRRQQPOORRRQPPOOPQQRRRQPPOOPQQRRRQQPOORRQQQPPPQQQQRQQQPPPPQQRQQQQPPPQQQQQQQQQQQQQQQQQQQQQQQQQQQQQQPPPPQRRRQQPPPPQQRRRQQPPPPPQQRROOPPQRRRQQPOOPPQRRRRQPOOPPQRRROOPPQRRRQQPOOPPQRRRQQPOOPPQRRRPPPQQQQQQPPPPPQQQRRQQPPPPPQQQRQQQQQPPQQQQQQQQQQQQQQQQQQQQQQQRRQQPPPPPQQRRRQPPPPPQQRRRQPPPPRRRQPOOOPQRRRRQPPOOPQQRRRQQOOORRRQPPOPPQQRRRQPPOOPQQRRRQPPOOQRQQPPPPPQQQQQQQPPPPQQQQQQQPPPPPQQQRQQQQQQPQQQQQQQQQPQPQQQQQPOPPQRRRQQPPPPPQQRRQQPPPPPQRRROOPQQRRRRQPOOPPQRRRRQPPQOPQRRROPPPQRRRQQPOOPPQRRRQQPPPPPQRRRPPPQQQQQQQPPPPQQQQQQQQPPPQQQQQQQQQQPPPQQQQQQQQPPPQQQQQQQQQQQRRQQPPOPPQRRRRQPPOPPQQRRRQQPPPRRRQPOOOPQRRRRQPPOOPQQRRRRPPOORRRQPPOPPQRRRRQPPPPPQQRRRQQPOOQQQQQPPPQQQQQQQQPPPPQQQQQQQPPP",
		finds = { f("glass", 16, 2.12, 6), f("glass", -34, -0.41, -2), f("glass", 52, 0.17, 4), f("copper", -10, -0.3, 2), f("copper", 26, 2.26, 0), f("chest", 10, 13.06, -19), f("chest", 62, 12.16, -76), f("silver", -55, 11.87, -68), f("hoard", 4, 0.01, -40), f("name", -6, 13.79, -17), f("name", 60, 1.21, -50) },
		eels = { { x = -44, y = 1.07, z = -30, yaw = 1.57 } },
		air = { { x = -29.5, y = 12.6, z = -22, r = 3.6 } },
	},
	G = {
		ground = "QQRRQPPOPPQQRRQPOOPPQRRQQPOOPPQQQQQPPPPPQQRQQPPPPPQQQQQPPPPPQQQQQQPPPPQQQQQPPPPPQQQQQPPPPPQPPPPQQQQQPPPPPQQQQQPPPPPQQQQQPPPPPQQQQQPPPPPQQRQQPPPPPQQQQQPPOOPQQRRQPPOPPQRRRQPPOPQQRRQQPPOPPQQRRQPPOOPQQRQQPOOPPQRRQQQPPPPQQQQQPPPPPQQQQQPPPPPQQQQQQPPPPQQQQQPQPPPQPPQQQPQPPQQQQPPQQQQPPPPPQQQQQPPPPQQQQQPPPPPPQQRRQPPPPPQQRQQPPOPPQRRQQPPOPPQQRRQPPOPPQQRQQPPOPPQRRQQPOOOPQQRQQPOPPPQQRQQPPPPPQQRQQPOPPPQQQQQQPPPPQQQQQPPPPPQQQQQPPPPPPPPPPQQQPPPPPQPQQQQQPPPPQPQQQQPPPPPQQQQQPPPPPQQQQQPPPPQQQQQQPPOPPQRRRQPPPPPQRRQQPOOPPQRRQQPPOOPQQRRQPPOPPQQRQQPPOPPQRRRQPPOPPQQQQQPPPPPQQQQQPPPPPQQQQQQPPPPQQQQPPPPPPPQQQPQPPPPQQQQQQQQQQPPPPPQQQQQPPPPQQQQQQPPPPPQQRQQPPOOPQQRQQPPPPPQQQQQPPPPPQQRRQPPOPPQQRRQPPOOPQQRQQPPOPP",
		finds = { f("hoard", -8, 0.65, -24), f("oak", -42, 0.36, 14), f("oak", 22, 1.57, -8), f("silver", 14, 1.38, 8), f("silver", -20, 0.42, 20), f("iron", 38, 0.48, 10), f("name", -12, -0.69, -9), f("name", 18, -0.14, -30), f("name", -4, 0.49, -36) },
		eels = {},
		air = { { x = 4, y = 15.5, z = -2, r = 4.5 } },
	},
	H = {
		ground = "QQPPPOPPPQQRQQQPPOOPPPQQRRQQPPQQPPOOOPQQRRRQQPPOOOPPQRRRRQPPQQPPPOPPQQQRRQQPPPPPPPQQRRQQPPQPPPPPPPQQQQQQQQPPQQPPQPQQPPQPPQQQQQQQQPPPPPPQQQQQQQPPPPPPQQPPQRRRQQQPOOOPPQRRRRQQPPOOPPQQPPQQRRQQQPOPQQUURRUQQQPPOOPPQQPPQQQQQQPPPPPPPQQQUQQQPPPPPQQQQQQPPPPPQQQQQQQPPPUPPQQQQQQQQPQQPPOPOPQQRRRQQPPPPPPPQRRRQQPPQQPPOOOPQQRRRQQPPPPOPPQRRRRQPPQQPPPPPQQQQQQQQPPPPPPQRQQQQQPPPPQQQQQQPPPQPPQQQPUQQQQPPPQPPQPPQQQRQQQPPPPPPQQRUQQQPPPPPPQQPPQQRRRQPPOOOPPQRRRRQQPOOOPPQQPPQQRRQQQPPOOPPQQRRQQQPOOOPPQQPPQQQQQQQQPPPPPQQQQQQQPPPPPPQQQQPPPPPPQQQQQQQPPPPPPQQQQQQPQPQQPPOOOPQQRRRQQPPOOOPPQRRRQQPPQQPPOOOPQQRRRQQPPOOOPQQRRRQQPPQQPPPPPPQQQQQQQPPPPPPPQQQQQQPPPPQQQQQQPPPPPPPQQQQQQPPPPPPPQQPPQQRRRQPPPOOPPQQRRRQQPPOOPPQQ",
		finds = { f("toll", 8, 1.11, 10), f("toll", -13, -0.61, 4), f("toll", 28, 1.55, 7), f("idol", 0, 32.4, -33.5), f("hoard", 2, 0.82, -72), f("dark_clam", 70, -0.29, -10), f("dark_clam", -72, 1.23, -8), f("red", 38, 0.84, 20) },
		eels = { { x = -38, y = 1.72, z = -30, yaw = 1.57 } },
		air = { { x = 0, y = 37, z = -33.5, r = 3.4 } },
	},
	J = {
		ground = "!PPPQQPQPQPQPPPPPPPQPPPPPPQPQ!!PPPPPPQPQQQPPPPQQQPPPPPPPQPP!!PPPQQQPPPPPPPQQQPPPPPPQPPPPP!!QQQQQPPPPQQQQQPPPPPQQQQPPPPP!!QQQPPPPQQQQQPPPPPQQPPPQPPQQP!!PPPPPQQQQPPPPQQQQPPPQPPPQQQP!!TTTWWWTWWWUWWWWWVUVWWUWWWUUS!!WWWWWWWWWWWWWWWWWWWWWWWWWWWW!!WWWWWWWWWWWWWXYWWWWWWWWWWWWW!!]]]]]]]]]]]]]]]]]]]]]]]]]]]]!!]]]]]]]]]]]]]]]]]]]]]]]]]]]]!!^___abc__cd_bca_bc`dbda`c_^^!!ddccdddddddccdddddddcddddddd!!ddddddddddddddddddddddddddcd!!jjjjjjjjjjjjjjjjjgjjjjjjjjjj!!jjjjjjjjjjjjjjjjjjjjjjjjjjjj!!jjjjjjjjjjjjjjjmjjjkjkjjjjjj!!ppqqqpqppppppqpppppqpqpppppp!!qqqqpqppppqqpppqqppqpppppppq!!rstvvwwtwwwuvwvvvwwwvvswwurq!!wwwwwwwwwwwwwwwwwwwwwwwwwwww!!wwwwwwwwwwwwwwwwwwwwwwwwwwww!!|}}}}}}}}}}}}}}}}}|}}}}}}}}}!",
		finds = { f("amphorae", -20, 0.34, 5), f("amphorae", 30, 7.06, -17), f("amphorae", -30, 13.29, -39), f("cask", 56, 0.22, 5), f("chest", -44, 32.33, -104), f("silver", 21.3, 32.71, -92.75), f("clam", -96, 6.34, -14), f("oak", 50, 19.35, -61.5), f("name", -4, 7.11, -15), f("name", 84, 13.1, -38) },
		eels = { { x = -24, y = 0.33, z = 24, yaw = 3.14 } },
		air = {},
	},
	K = {
		ground = "PPPOONNNOOPPPPOONNNNOPPPPPONNNPPPOONNNNOOPPPOONNNOOOPPPOONNNPPPOOOOOOOOPPPOOOONOOOPOOOOONNOOOOOOOOOOOOOPQQOQOOOOOOOOOOOONNOOOPPPOOONNOQOPPPOOONNNOOPPPNNNOOPPPPOO[NRSPPPPPOONNNOOPPPNNNOOPPPOONNNNOPQRPPONNNNOOPPPNNOOOOPOOOONOOOPRQPOOOONNOOOPPOOOOOOOOOOOOPPOSPQOOOOOOOOOOOOPPPOONNNOOPPPPOQPNNOOOPPPPOONNPPPOONNNOOPPPPQOPNNOOPPPPPONNNPPPONNNNOOPPPPOOONNNOOPPPOONNNOPOOOONOOOOOPOOOOONOOOOOOOOOONOOOOOOOOOOOOOOOOOQOOOOOOOOOOOONNNOOPPPOONNNOQPPPPPOONNNOOPPPNNNOOPPPPONNNNOPPPPPONNNNOOPPPNNOOOPPPOONNNNOPQRPPOONNNOOPPPOOOOOPOOOOOOOOQOPPPOOOONOOOOOOOOOOOOOOOOOOOOPOOOOOOOOOOOOOOOPPPOONNNOOPPPPOONNNOOPPPPOONNNPPPOONNNOOPPQPOONNNOOOPPPPONNNPPPOONNNOOPPPPOONNNNOPPPPOOONNOOOOOOOOOOOOPOOOOOOOOOOPOOOONO",
		finds = { f("copper", 1.3, -1, -36.75), f("copper", 18.6, 0.78, -43.5), f("glass", -2, -0.79, 38), f("glass", 20, 0.02, -72), f("glass", -11.4, -0.55, -101.5), f("chest", 0.5, -0.91, -53.4), f("iron", 13.25, 2.27, -28.7), f("dark_clam", -5.3, 0.55, -86.75), f("name", -52, -1.36, 30), f("name", 9.3, -0.82, -64.75) },
		eels = {},
		air = {},
	},
	L = {
		ground = "SRRQQQRNPSUNOTRRSMNRQRRSSSSRRQSRRQQQROOSUPMTRRSNMSRRRSSSSRRRRRRRRRRPOTRTMPTRSOMTRRRRRRRRRRRRRRRRRRNSRTNLTRSQMTRRRRRRRRRRRRRSSSSTNRQRSLOTSUNTRRRQQQQRRRQRRSSSSSNSQQSNLUSTNQSRRQQQQRRSQRRSSSSSNPSQQSLOTTOOTRRQQQQRRSRRRRSSSRPNRQQTNLTSSNSRRRQRRRRSRRRRRRRRSNSRRRTLPSTMOSRRRRRRRRRRRRRRRRSPQSSRTNMSRQMTRRSSRRRRSRRQQQRRRSOTSSTOLTQSMPSSSSSRRQSRRQQQQRRSORSSSSKPQQQMTSSSSRRQSRRQQQRORRSOTSRTKNSQSMPTSSSRRRRRRRRRRRRRSOPSRTLMTRRRNSRRRRRRRRRRRRRRRRRRNSRTMMTRRTMPSRRRRRRRRRSSSRRRQROPRTOMTSRSOMSQRRRRQRRSSSSRRRQRQNRSPMUSRRSLSQQRRSQRRSSSSRRRQQRMSSRMSURRSLOQRRRSRRRSSSRRRRRQRNQTUMPVRRSMNSRRRRRRRRRRRRRRRRROOSTMNTRRSOMSRRRRRRRRRRRRRRRRSQNSSOLTRRSPMSRRRRRRRQQQQRRRSSSSNRRSKOSRSRNTSRRQSRRQQQQQRRSSSTORRSMKTRSTNTSRRQ",
		finds = { f("iron", -20.75, 3.05, 12.7), f("silver", -12, -4.03, 20), f("oak", 58, 2.07, 24), f("chest", -19.5, 4.42, -52), f("cask", -70, 2.26, -16), f("dark_clam", 64, 2.27, -30), f("glass", 100, 2.15, -60), f("name", 13.5, -3.45, -72), f("name", -78, 2.13, 20) },
		eels = { { x = -44, y = 3.25, z = 32, yaw = 3.14 } },
		air = {},
	},
	M = {
		ground = "QQRQQPPPPPQQRQQPPPPPQQQQQPPPPPQQRRQPPOOPQQRQQPOOPPQQRQQPOOPQQQQQQPPPPPQQQQQPPPPPQQRQQPPPPPPQQQQPPPQQQQQQPPPQSPQQQQQPPPPPPPPPPQQQQQPPPPPPQRTPPPPPPQQQQQPPOPPQQRRQPIGHIIJJJPPPOPPQRRQQPPOOPQQRQQP9//00113JPOOPPQQRQQPPPPPQQQQQP2)))))*+HPPPPPQQQQQQQQQQPPPPPQ3)))((()IQQQQQPPPPPQQRRQPPOPPQ3*))((((IQQRQQPPOPPQQRRQPPOPPQ4*))(''(HQRRQQPOOPPQQQQQPPPPQP3)))((((HQRQQQPPPPPQPPPPQQQQQP2)()()))IQPQQQQQQQQPPPPPQQRQQP1((())))IPPPPQQQQQQPPOOPQRRQQP1'(()**+IPOOPQQRRQQPPOPPQQRQQP2'(()))*IPPPPPQRQQQQPPPQQQQQQP2()())))IQPQPPQQQQQQQQQQPPPPPP3)))((((HQQQQQPPPPPQQRRQPPOPPQ3*))('')IQRRQQPPOPPQQRRQPPOOPQ4*))(('(HQQRQQPPOPPQQQQQPPPPPQ3)))((((IQQQQQPPPPPQPPPPQQQQQP2((())))HPPPPQQQQQPPPPOPQQRQQP2'(())**IPPOPPQQRQQ",
		finds = { f("red", -6, 0.55, 22), f("red", 44, 0.94, 36), f("red", -64, 0.37, 20), f("clam", 8, -0.21, 30), f("clam", -76, 0.8, -4), f("clam", 76, 0.37, 16), f("dark_clam", 6, -39.29, -60), f("dark_clam", -6, -39.88, -80), f("chest", 2, -39.75, -40), f("silver", 14, -40.86, -34), f("name", -10, -38.81, -30), f("name", 100, -0.46, -44) },
		eels = { { x = -20, y = 1.83, z = 36, yaw = 3.14 } },
		air = {},
	},
	N = {
		ground = "RQQQPPOPPQQQQQQPPOPPPQQQQQPPPORRQQPOOOPPQRRQQPPOOPPQQRQQPPOOQQQQPPPPPQQQRQQPPOPPPQQQQQPPPPQPPQQPPPPPPQQQPPPPPPPQPQPPPPPPPPPPQQQQQPPPPPPQQQQQPPPPPPQQQQOOPPQQRQQPPOOPPQQRQQPPOOPPQQRROOPPQQQQQPPOOPPQQQQQPPPOPPQQRQPPPPQQQQPQQPQPQPQQQQPPPPPPPQQQQQQQPPPPPPQPQQRPPPPPPQQQQQPPPPQRQQPOOPPNNNfNPPPPPPQRRNNQPPOORRRNPOOPPPNNNNQPPOOPNNNNNQPPOOQQNNPPPPPPQQQQQPPPPPNPNQQQPPPPPPPPPPQQQPPPPPPPPPPPPPQPPPQQQP!!bvvvv}vycccccccccdvvxvtcvcc!!!wwvvxvvvvvvvqdwvvvvvvvvvv!!wvvvvvvvzvuvvvv!!vv!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!",
		finds = { f("amphorae", 10, 1.12, -4), f("amphorae", -36, -0.32, 6), f("amphorae", 30, 0.23, -16), f("silver", -10, 0.02, 12), f("chest", 24, -0.1, -20), f("idol", -56, 0.83, -12), f("red", -80, 1.23, -4), f("dark_clam", 72, -0.76, -2), f("name", 50, 0.32, 14), f("name", -20, 0.94, 24) },
		eels = { { x = -70, y = 0.57, z = -18, yaw = 3.14 } },
		air = {},
	},
	O = {
		ground = "QOPPPQPQQQRQRQQQPPOPPOQPRRQRQRPPQPQPQQQRQQRQQPQPPQOQQPRQRQQQPQPQQPQQQQPQQQPQQPQPQQPQPQQPQPQQQQPRPQQPQPQQPQPRQQRPQPPQPQPQQQRQRQQQPQOPQPQPRRQRQRQPQOPOPQQRQRQQQPQOPPOQQQQQRQRQQQOPOOPPRQRQRRPQPPPOPPQQQRRRQQQPPPOPOQQRQRRQQPQPOPPQQPRQRQQRPQPPPOQPQQQQPQPQQPQPQQPQQQQQQPQPPQPQPPQPQPQQPQPRQQQPQQQQPQPQQPQQQQPQPPPPQPQPQRQRQQQPQOPPPQPQQQRQRQPPOPOPQPRQRRQRQQPOPOQPPQQRQRRQQOPPOPPQQQRQRQQQPPPPPOQQQRQRQQPOPOPPPQQRRRRQQPPPPPPQQPRQRRQRPQPPQPQPQRQRQQQQQPPPPQPQQQRQQQQQPQPQQPQPQQPQPQQPQPQPPQPQPQQPQQRQQQPQPPQPQPQQPRQQQPQPQPPQPQQRRQRQQPPQOPPPQQRQRRQRPQPOPOPPRRQRQRQPQOPOPPPQQRRQRQQQOPOPPPQQRQRQQQOPOPPOQQQRQRQRQPQOPPOQPRQRQQQPQOPPOQPQRQRQRQPQPPPOQPQPRQQRPQPPQPQPPQPRQQQPQPQPPQPQPPQPQPQQPQPQQPQPQPPQPQPQQPQPQQ",
		finds = { f("iron", -20, -0.82, -16), f("iron", 20, 0.5, -18), f("iron", 72, 0.42, -52), f("iron", -58.5, 0.46, -46), f("copper", 8, 1.56, 6), f("bell", -14, 1.15, -40), f("oak", 12, 0.89, -70), f("cask", 50, 1.81, -14), f("chest", -60, 0.3, -92), f("name", 6, 0.89, -82), f("name", 44, -0.57, -60) },
		eels = { { x = -44, y = 0.27, z = 8, yaw = 1.57 } },
		air = {},
	},
	P = {
		ground = "RQQQPPPPPQQQRQQPPPPPQQRQQQQPPPRQQQPPPPPQQQQQQPPPPPPQRQQQPPPPQQQQPPPPPQQQQQQPPPPPQQQQQQPPPPQQQQQQQQQQQPQQQQQQQQQQPQQQQQQQPPPQQQQQQPPPQPQQQQQQQPPPPPQQQQPPPPQQRQQPPPPPPQQRQQQPPPPPQQRRPPPQQRQQQQPPPPQQQRRQQPPPPPQQQRPPPQQQQQQQQPPPPQQQQQQPPPPQQQQQQQQQPQPQPQQQQQQQQPPQQQQQQQQQPPQQQQPPPPPQQQQQQQPPPPQQQQQQPPPPRQQQPPPPPQQQRQQPPPPPQQQRQQPPPPQRQQPPPPPQQQQQQPPPPPQQQRQQQPPPQQQQQPPPPQQQQQQPPPPQQQQQQQPPPPPPQQQQQQQQQQQQQQQQQQQQQPQQQQQQPPPPQQQQQQPPPPPQQQQQQPPPPPQQQRPPPPQQRRQQPPPPPQQRQQQPPPPPQQQRPPPQQQQQQQPPPPPQQQQQQPPPPPQQQQQPPQQQQQQPPPPPPQQQQQQPQPPPQQQQQQQQPPPPQQQQQQQQPPPPQQQQQQPPPPQQQQPPPPPQQQQQQPPPPPQQQQQQPPPPRQQQPPOPPQQQQQQPPPPPQQQQQQPPPPRQQQPPPPPQQQQQQPPPPPQQQQQQQPPPQQQQQPPPQQQQQQQPQPPPPQQQQQPQPP",
		finds = { f("cask", -4, 0.35, 6), f("iron", 18, 1.53, -6), f("silver", 28, 0.26, -22), f("amphorae", -44.5, 0.61, -4), f("clam", 50, 0.48, 12), f("chest", -28, 1.27, -46), f("name", 20, -0.15, -44) },
		eels = {},
		air = {},
	},
	Q = {
		ground = "SSRRQQRRSVNLPVSRRQQRRRSSSSSSRRSSRRRRRRSUTLLSURRRRRRSSSSSSSRRSRRRRRRRSSVOKMUSRRRRRRRSSSSSRRRSRSSSSSRRRUNKNUSSSSSRRRRRRRSSRRSSSSSSRRRRTLKPVSSSSSRRRRRRSSRRSSSSSSRRRQSRKKSVTSSRRRQQRRSSRRSSSSSSRRRQRUPKMVTSSRRRRRRRSSRRSSSSSSRRRRRRUOLNVSSRRRRRRRSSRRRRSRSRRRRRRSSUMKOVSRRRRRRRRSSRRRRRRRSSSSSSRTSKJRURSSSSSSRRSSRRRRRRRSSSSSSRUOJLUSSSSSSSRRSSRRRQRRRSSSSSSRRTLJNVSSTSSSRRSRRRRRRRRSSSSSSRRTQKKSTSSSSSRRSRRRRRRRSSSSSSRRRRUNKNVSSSSSRRRSRRRSRSRRRRRRRSSSURKLTTRRRRRSRRSSSSSSRRRRRRRSSSSVLKNURRRRRSRRSSSSSSSRRQRRRSSSSVPKLURRRRSSRRSSSSSSRRRQRRRSSSSUSLKQSRRRSSRRSSSSSSRRRRRRRSSSSTVLJNURRRSSRRRSSSSRRRRRRRRRSRSSVOKLUSRRRSSRRRRRRRRSSSSSRRRRRRTRLLSUSSRRSSRRRRRRRSSSSSSRRRRRRUMLPWSSRRSSRRRQRRSSSSSSSRRRQRRUOLMWTSRR",
		finds = { f("dark_clam", -40, 2.38, 22), f("dark_clam", -42, 2.47, -30), f("dark_clam", 60, 2.03, 14), f("glass", -70, 1.84, -56), f("glass", 34, -6.53, -40), f("chest", 20, -5.37, -28), f("bell", -16, 3.02, -52), f("silver", -13.25, -0.92, 32.7), f("name", 40, -3.55, -68), f("name", -80, 2.39, -20) },
		eels = {},
		air = {},
	},
} :: { [string]: any }
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.SeaAnimalMoves', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how the nine sea animals swim and strike: bones, waves and blows as numbers (data only, written by game-places/out_luau.py from game-animals/motion.py).
-- Dependencies: none. Degrees, seconds, studs; turns about the animal's own axes: pitch about -Z, yaw about Y, roll about X; it faces +X.
-- Public: [kind] = { called, speed, names, parent, joints, chains = { [name] = { first bone, bones } }, axes (bones that turn about their own), swim, fold, act, body, long }

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

return {
	seal = {
		called = "Rime Seal", speed = 9, long = 29.5,
		names = { "root", "fore0", "fore1", "fore2", "fore3", "back0", "back1", "back2", "back3", "back4", "jaw0", "finL0", "finL1", "finR0", "finR1" },
		parent = { 0, 1, 2, 3, 4, 1, 6, 7, 8, 9, 5, 2, 12, 2, 14 }, -- 0 = none
		joints = { v(0, 0, 0), v(1.669, 0.103, 0), v(4.303, 0.603, 0), v(6.316, 1.084, 0), v(7.857, 1.441, 0), v(-1.114, 0, 0), v(-4.361, 0, 0), v(-7.6, 0.1, -0.1), v(-10.84, 0.27, -0.35), v(-13.737, 0.402, -0.653), v(7.516, 0.424, 0), v(0.995, -1.287, -2.009), v(-1, -2.7, -4.07), v(0.995, -1.287, 2.009), v(-1, -2.7, 4.07) },
		chains = { fore = { 2, 4 }, back = { 6, 5 }, jaw = { 11, 1 }, finL = { 12, 2 }, finR = { 14, 2 } },
		swim = { -- chains, axis (1 roll, 2 pitch, 3 yaw), at the root, at the tip, later per bone, period, phase, steady
			{ { "back" }, 2, 2, 9, 0.16, 2.6, 0, 0 },
			{ { "fore" }, 2, 1.5, 2.5, 0.12, 2.6, 0.5, 0 },
			{ { "back" }, 3, 1, 5, 0.2, 4.1, 0.2, 0 },
			{ { "fore" }, 3, 2, 3, 0.15, 6.3, 0, 0 },
			{ { "finL", "finR" }, 1, 16, 14, 0.16, 2.6, 0.1, 0 },
			{ { "finL", "finR" }, 3, 10, 4, 0.16, 2.6, 0.35, 10 },
			{ { "jaw" }, 2, 1.5, 1.5, 0, 5.2, 0, -9 },
		},
		act = { -- chains, axis, share per bone, later per bone, { second, degrees }
			{ { "fore" }, 2, { 1.1, 0.9, -0.7, -1 }, 0.04, { { 0, 0 }, { 0.75, -20 }, { 1.1, -23 }, { 1.32, 7 }, { 1.6, 3 }, { 2.6, 0 } } },
			{ { "fore" }, 3, { 0.6, 1, 1, 0.8 }, 0.03, { { 1.5, 0 }, { 1.68, 11 }, { 1.92, -12 }, { 2.16, 9 }, { 2.42, -5 }, { 2.9, 0 } } },
			{ { "jaw" }, 2, { 1 }, 0, { { 0.3, 0 }, { 1, 12 }, { 1.25, 34 }, { 1.4, 32 }, { 1.5, 3 }, { 2.4, 3 }, { 2.9, 0 } } },
			{ { "back" }, 2, { 1, 1, 1, 1, 1 }, 0.05, { { 0.2, 0 }, { 1, 7 }, { 1.35, -6 }, { 1.9, 2 }, { 2.8, 0 } } },
			{ { "finL" }, 1, { 1, 0.6 }, 0.05, { { 0, 0 }, { 0.495, -16.5 }, { 0.98, -30 }, { 1.22, 24 }, { 1.37, 22.08 }, { 1.67, -18 }, { 2.05, 5.28 }, { 2.4, -5.4 }, { 3.2, 0 } } },
			{ { "finR" }, 1, { 1, 0.6 }, 0.05, { { 0, 0 }, { 0.495, -15.18 }, { 0.98, -27.6 }, { 1.22, 24 }, { 1.37, 22.08 }, { 1.74, -10.8 }, { 2.12, 5.28 }, { 2.47, -3.24 }, { 3.2, 0 } } },
			{ { "finL" }, 3, { 1, 0.6 }, 0.05, { { 0, 0 }, { 0.495, -24.2 }, { 0.98, -44 }, { 1.22, 64 }, { 1.37, 58.88 }, { 1.67, -20 }, { 2.05, 14.08 }, { 2.4, -6 }, { 3.2, 0 } } },
			{ { "finR" }, 3, { 1, 0.6 }, 0.05, { { 0, 0 }, { 0.495, -22.264 }, { 0.98, -40.48 }, { 1.22, 64 }, { 1.37, 58.88 }, { 1.74, -12 }, { 2.12, 14.08 }, { 2.47, -3.6 }, { 3.2, 0 } } },
			{ { "back" }, 2, { 0.4, 0.7, 1, 1.1, 1.2 }, -0.05, { { 0.35, 0 }, { 0.62, 9 }, { 0.9, -7.2 }, { 1.16, 0 } } },
			{ { "back" }, 2, { 0.4, 0.7, 1, 1.2, 1.4 }, 0.05, { { 1.38, 0 }, { 1.61, -7 }, { 1.96, 4.2 }, { 2.31, -2.1 }, { 2.66, 0.84 }, { 3.2, 0 } } },
			{ { "fore" }, 3, { 1, -1.1, -0.9, 1 }, 0.02, { { 0.15, 0 }, { 0.65, 11 }, { 0.96, 15 }, { 1.12, 0 } } },
			{ { "fore" }, 2, { 1.1, 0.9, -0.7, -1 }, 0.02, { { 0.2, 0 }, { 0.7, -7 }, { 0.97, -10 }, { 1.12, 0 } } },
		},
		body = { x = { { 0, 0 }, { 1.05, -2.2 }, { 1.38, 5.5 }, { 2, 6.2 }, { 3.2, 5 } }, roll = { { 1.38, 0 }, { 1.61, -16 }, { 1.96, 9.6 }, { 2.31, -4.8 }, { 2.66, 1.92 }, { 3.2, 0 } } }, -- the whole animal: x forward, z up
	},
	thresher = {
		called = "Storm Thresher", speed = 11, long = 38.71,
		names = { "root", "fore0", "fore1", "fore2", "back0", "back1", "back2", "back3", "back4", "back5", "back6", "back7", "back8", "back9", "jaw0", "finL0", "finL1", "finR0", "finR1" },
		parent = { 0, 1, 2, 3, 1, 5, 6, 7, 8, 9, 10, 11, 12, 13, 4, 2, 16, 2, 18 }, -- 0 = none
		joints = { v(0, 0, 0), v(0.628, 0.1, 0), v(3.098, 0.1, 0), v(5.214, 0.054, 0), v(-1.056, 0.1, -0.001), v(-3.634, 0.152, -0.102), v(-6.482, 0.35, -0.35), v(-9.321, 0.753, -0.801), v(-12.07, 1.7, -1.4), v(-14.8, 2.6, -1.9), v(-17.74, 4.2, -2.4), v(-20.68, 5.9, -2.35), v(-23.62, 7.6, -1.7), v(-26.56, 9, -0.4), v(5.389, -1.326, 0), v(1.976, -1.192, -1.494), v(0.21, -2, -4.136), v(1.976, -1.192, 1.494), v(0.21, -2, 4.136) },
		chains = { fore = { 2, 3 }, back = { 5, 10 }, jaw = { 15, 1 }, finL = { 16, 2 }, finR = { 18, 2 } },
		swim = { -- chains, axis (1 roll, 2 pitch, 3 yaw), at the root, at the tip, later per bone, period, phase, steady
			{ { "back" }, 3, 1.5, 6, 0.17, 2.3, 0, 0 },
			{ { "fore" }, 3, 2, 1.5, 0.1, 2.3, 0.55, 0 },
			{ { "back" }, 2, 0.4, 2, 0.22, 5.3, 0, 0 },
			{ { "finL", "finR" }, 1, 4, 5, 0.2, 3.7, 0, 0 },
			{ { "jaw" }, 2, 1, 1, 0, 4.4, 0, 0 },
		},
		act = { -- chains, axis, share per bone, later per bone, { second, degrees }
			{ { "back" }, 2, { 0.4, 0.6, 0.8, 1, 1, 1.05, 1.1, 1.1, 1.05, 1 }, 0.035, { { 0, 0 }, { 1.05, -5.5 }, { 1.2, -6 }, { 1.55, 13.5 }, { 1.75, 14.5 }, { 2.6, 2 }, { 3.4, 0 } } },
			{ { "back" }, 3, { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 }, 0.05, { { 0, 0 }, { 0.9, 4 }, { 1.3, 2 }, { 1.8, -1 }, { 3, 0 } } },
			{ { "fore" }, 2, { 1, 1, 1 }, 0.04, { { 0.1, 0 }, { 1.1, -4 }, { 1.5, 8 }, { 2.3, 2 }, { 3.2, 0 } } },
			{ { "finL" }, 1, { 1, 0.7 }, 0.05, { { 0, 0 }, { 0.558, -18.7 }, { 1.12, -34 }, { 1.43, 30 }, { 1.58, 27.6 }, { 1.88, -22 }, { 2.26, 6.6 }, { 2.61, -6.6 }, { 3.4, 0 } } },
			{ { "finR" }, 1, { 1, 0.7 }, 0.05, { { 0, 0 }, { 0.558, -17.204 }, { 1.12, -31.28 }, { 1.43, 30 }, { 1.58, 27.6 }, { 1.95, -13.2 }, { 2.33, 6.6 }, { 2.68, -3.96 }, { 3.4, 0 } } },
			{ { "finL" }, 3, { 1, 0.5 }, 0.05, { { 0, 0 }, { 0.558, -11 }, { 1.12, -20 }, { 1.43, 46 }, { 1.58, 42.32 }, { 1.88, -12 }, { 2.26, 10.12 }, { 2.61, -3.6 }, { 3.4, 0 } } },
			{ { "finR" }, 3, { 1, 0.5 }, 0.05, { { 0, 0 }, { 0.558, -10.12 }, { 1.12, -18.4 }, { 1.43, 46 }, { 1.58, 42.32 }, { 1.95, -7.2 }, { 2.33, 10.12 }, { 2.68, -2.16 }, { 3.4, 0 } } },
			{ { "fore" }, 1, { 0.5, 0.3, 0.2 }, -0.03, { { 0.1, 0 }, { 0.85, 40 }, { 1.3, 52 }, { 1.7, 30 }, { 2.1, -14 }, { 2.55, 7 }, { 3, -3 }, { 3.4, 0 } } },
			{ { "fore" }, 3, { 0.6, 1, 1 }, 0.05, { { 1.66, 0 }, { 1.89, 9 }, { 2.24, -5.4 }, { 2.59, 2.7 }, { 2.94, -1.08 }, { 3.4, 0 } } },
			{ { "back" }, 3, { 0.2, 0.4, 0.6, 0.8, 1, 1, 1, 1, 1, 1 }, 0.05, { { 1.7, 0 }, { 1.93, 5 }, { 2.28, -3 }, { 2.63, 1.5 }, { 2.98, -0.6 }, { 3.4, 0 } } },
		},
		body = { yaw = { { 0, 0 }, { 1, 14 }, { 1.5, 2 }, { 3, 0 } }, pitch = { { 0, 0 }, { 1.05, -7 }, { 1.55, 24 }, { 2.1, 20 }, { 3.4, 0 } }, x = { { 0, 0 }, { 1, 1 }, { 1.5, 3 }, { 3.4, 3 } }, roll = { { 1.66, 0 }, { 1.902, -13 }, { 2.272, 7.8 }, { 2.642, -3.9 }, { 3.012, 1.56 }, { 3.4, 0 } } }, -- the whole animal: x forward, z up
	},
	cobbleshark = {
		called = "Cobble Shark", speed = 5, long = 28.579,
		names = { "root", "fore0", "fore1", "fore2", "back0", "back1", "back2", "back3", "back4", "back5", "jaw0", "finL0", "finL1", "finR0", "finR1" },
		parent = { 0, 1, 2, 3, 1, 5, 6, 7, 8, 9, 4, 2, 12, 2, 14 }, -- 0 = none
		joints = { v(0, 0, 0), v(1.074, 0.777, 0.001), v(3.2, 0.849, 0), v(4.93, 1.07, 0), v(-0.687, 0.778, 0.104), v(-3.053, 0.78, 0.4), v(-5.846, 0.836, 0.427), v(-8.599, 0.847, 0.166), v(-11.672, 0.9, -0.595), v(-14.647, 0.95, -1.706), v(4.678, 0.274, 0), v(1.681, 0.5, -2.484), v(1.074, 0.501, -4.433), v(1.681, 0.5, 2.484), v(1.074, 0.501, 4.436) },
		chains = { fore = { 2, 3 }, back = { 5, 6 }, jaw = { 11, 1 }, finL = { 12, 2 }, finR = { 14, 2 } },
		swim = { -- chains, axis (1 roll, 2 pitch, 3 yaw), at the root, at the tip, later per bone, period, phase, steady
			{ { "back" }, 3, 2, 9, 0.2, 2.9, 0, 0 },
			{ { "fore" }, 3, 2.5, 2, 0.12, 2.9, 0.55, 0 },
			{ { "finL", "finR" }, 1, 7, 10, 0.24, 3.4, 0, 0 },
			{ { "fore" }, 2, 0.7, 0.9, 0.2, 5.6, 0, 0 },
			{ { "jaw" }, 2, 1.2, 1.2, 0, 4.6, 0, 0 },
		},
		act = { -- chains, axis, share per bone, later per bone, { second, degrees }
			{ { "fore" }, 2, { 0.6, 1, 1.1 }, 0.04, { { 0, 0 }, { 0.55, 3 }, { 1.05, 4 }, { 1.26, -15 }, { 1.5, -13 }, { 2, -3 }, { 2.9, 0 } } },
			{ { "jaw" }, 2, { 1 }, 0, { { 0.9, 0 }, { 1.22, 42 }, { 1.38, 40 }, { 1.48, 2 }, { 2.6, 0 } } },
			{ { "back" }, 3, { 1, 1, 1, -1, -1, -1 }, 0.03, { { 0, 0 }, { 1.05, 12 }, { 1.35, -6 }, { 2, 2 }, { 2.9, 0 } } },
			{ { "finL" }, 1, { 1, 0.6 }, 0.04, { { 0, 0 }, { 0.486, -20.9 }, { 0.96, -38 }, { 1.18, -4 }, { 1.33, -3.68 }, { 1.63, -26 }, { 2.01, -0.88 }, { 2.36, -7.8 }, { 3.2, 0 } } },
			{ { "finR" }, 1, { 1, 0.6 }, 0.04, { { 0, 0 }, { 0.486, -19.228 }, { 0.96, -34.96 }, { 1.18, -4 }, { 1.33, -3.68 }, { 1.7, -15.6 }, { 2.08, -0.88 }, { 2.43, -4.68 }, { 3.2, 0 } } },
			{ { "finL" }, 3, { 1, 0.5 }, 0.04, { { 0, 0 }, { 0.486, -14.3 }, { 0.96, -26 }, { 1.18, 58 }, { 1.33, 53.36 }, { 1.63, -14 }, { 2.01, 12.76 }, { 2.36, -4.2 }, { 3.2, 0 } } },
			{ { "finR" }, 3, { 1, 0.5 }, 0.04, { { 0, 0 }, { 0.486, -13.156 }, { 0.96, -23.92 }, { 1.18, 58 }, { 1.33, 53.36 }, { 1.7, -8.4 }, { 2.08, 12.76 }, { 2.43, -2.52 }, { 3.2, 0 } } },
			{ { "back" }, 3, { 0.5, 0.8, 1, 1, 0.9, 0.7 }, -0.045, { { 0.33, 0 }, { 0.6, 9 }, { 0.88, -7.2 }, { 1.14, 0 } } },
			{ { "back" }, 3, { 0.3, 0.6, 0.8, 1, 1.1, 1.2 }, 0.045, { { 1.32, 0 }, { 1.526, 8 }, { 1.836, -4.8 }, { 2.146, 2.4 }, { 2.456, -0.96 }, { 3.2, 0 } } },
			{ { "jaw" }, 2, { 1 }, 0, { { 0.25, 0 }, { 0.6, 13 }, { 0.9, 0 } } },
		},
		body = { x = { { 0, 0 }, { 1.05, -1.2 }, { 1.35, 4.5 }, { 1.9, 4.9 }, { 3.2, 4 } }, z = { { 1.05, 0 }, { 1.35, 2.6 }, { 1.8, 2.2 }, { 3, 0 } }, roll = { { 1.32, 0 }, { 1.538, 13 }, { 1.868, -7.8 }, { 2.198, 3.9 }, { 2.528, -1.56 }, { 3.2, 0 } } }, -- the whole animal: x forward, z up
	},
	whale = {
		called = "Dwarf Whale", speed = 7, long = 65.284,
		names = { "root", "fore0", "fore1", "fore2", "back0", "back1", "back2", "back3", "back4", "back5", "back6", "jaw0", "finL0", "finL1", "threadAL0", "threadAL1", "threadAL2", "threadBL0", "threadBL1", "threadBL2", "threadCL0", "threadCL1", "threadCL2", "threadDL0", "threadDL1", "threadDL2", "finR0", "finR1", "threadAR0", "threadAR1", "threadAR2", "threadBR0", "threadBR1", "threadBR2", "threadCR0", "threadCR1", "threadCR2", "threadDR0", "threadDR1", "threadDR2" },
		parent = { 0, 1, 2, 3, 1, 5, 6, 7, 8, 9, 10, 4, 2, 13, 14, 15, 16, 14, 18, 19, 11, 21, 22, 11, 24, 25, 2, 27, 28, 29, 30, 28, 32, 33, 11, 35, 36, 11, 38, 39 }, -- 0 = none
		joints = { v(0, 0, 0), v(0.986, 0.4, 0), v(4.959, 0.5, 0), v(9.324, 0.7, 0), v(-1.967, 0.401, 0), v(-5.89, 0.6, 0), v(-9.825, 0.901, 0), v(-13.81, 1.4, 0), v(-17.81, 1.998, 0), v(-21.31, 2.596, 0), v(-23.81, 3.4, 0), v(8.618, -2.4, 0), v(3.364, -2.698, -4.498), v(2.569, -4.594, -7.592), v(2.966, -7.594, -11.991), v(-0.984, -6.752, -12.52), v(-4.616, -7.371, -11.515), v(-0.394, -7.556, -11.341), v(-3.145, -6.615, -11.862), v(-5.89, -7.338, -10.878), v(-27.61, 6.6, -11.3), v(-31.81, 7.5, -11.9), v(-36.01, 6.7, -11), v(-27.41, 5, -8), v(-30.21, 5.9, -8.6), v(-33.01, 5.1, -7.7), v(3.364, -2.698, 4.498), v(2.569, -4.594, 7.592), v(2.966, -7.594, 11.991), v(-0.984, -6.752, 12.52), v(-4.616, -7.371, 11.515), v(-0.394, -7.556, 11.341), v(-3.145, -6.615, 11.862), v(-5.89, -7.338, 10.878), v(-27.61, 6.6, 11.3), v(-31.81, 7.5, 11.9), v(-36.01, 6.7, 11), v(-27.41, 5, 8), v(-30.21, 5.9, 8.6), v(-33.01, 5.1, 7.7) },
		chains = { fore = { 2, 3 }, back = { 5, 7 }, jaw = { 12, 1 }, finL = { 13, 2 }, threadAL = { 15, 3 }, threadBL = { 18, 3 }, threadCL = { 21, 3 }, threadDL = { 24, 3 }, finR = { 27, 2 }, threadAR = { 29, 3 }, threadBR = { 32, 3 }, threadCR = { 35, 3 }, threadDR = { 38, 3 } },
		swim = { -- chains, axis (1 roll, 2 pitch, 3 yaw), at the root, at the tip, later per bone, period, phase, steady
			{ { "back" }, 2, 1, 7, 0.34, 5.6, 0, 0 },
			{ { "fore" }, 2, 0.8, 1, 0.2, 5.6, 0.5, 0 },
			{ { "back" }, 3, 0.6, 1.2, 0.4, 11.3, 0, 0 },
			{ { "finL", "finR" }, 1, 7, 9, 0.4, 6.7, 0, 0 },
			{ { "finL", "finR" }, 3, 4, 3, 0.3, 8.9, 0, 0 },
			{ { "threadAL", "threadAR", "threadBL", "threadBR", "threadCL", "threadCR", "threadDL", "threadDR" }, 2, 5, 11, 0.5, 4.7, 0, 0 },
			{ { "threadAL", "threadAR", "threadBL", "threadBR", "threadCL", "threadCR", "threadDL", "threadDR" }, 3, 5, 9, 0.55, 6.1, 0.3, 0 },
			{ { "jaw" }, 2, 0.6, 0.6, 0, 8.1, 0, 0 },
		},
		act = { -- chains, axis, share per bone, later per bone, { second, degrees }
			{ { "back" }, 2, { 0.7, 0.9, 1, 1.1, 1.2, 1.2, 1.2 }, 0.1, { { 0, 0 }, { 1.4, 8 }, { 2.1, 9 }, { 2.75, -7 }, { 3.4, -3 }, { 5, 0 } } },
			{ { "fore" }, 2, { 1, 1, 1 }, 0.1, { { 0, 0 }, { 1.6, 4 }, { 2.8, -4 }, { 4.6, 0 } } },
			{ { "finL" }, 1, { 1, 0.8 }, 0.12, { { 0, 0 }, { 1.012, -15.4 }, { 2.13, -28 }, { 2.57, 24 }, { 2.72, 22.08 }, { 3.02, -12 }, { 3.4, 5.28 }, { 3.75, -3.6 }, { 5, 0 } } },
			{ { "finR" }, 1, { 1, 0.8 }, 0.12, { { 0, 0 }, { 1.012, -14.168 }, { 2.13, -25.76 }, { 2.57, 24 }, { 2.72, 22.08 }, { 3.09, -7.2 }, { 3.47, 5.28 }, { 3.82, -2.16 }, { 5, 0 } } },
			{ { "finL" }, 3, { 1, 0.5 }, 0.12, { { 0, 0 }, { 1.012, -11 }, { 2.13, -20 }, { 2.57, 22 }, { 2.72, 20.24 }, { 3.02, -8 }, { 3.4, 4.84 }, { 3.75, -2.4 }, { 5, 0 } } },
			{ { "finR" }, 3, { 1, 0.5 }, 0.12, { { 0, 0 }, { 1.012, -10.12 }, { 2.13, -18.4 }, { 2.57, 22 }, { 2.72, 20.24 }, { 3.09, -4.8 }, { 3.47, 4.84 }, { 3.82, -1.44 }, { 5, 0 } } },
			{ { "fore" }, 3, { 1, 1, 1 }, 0.1, { { 2.93, 0 }, { 3.28, 3 }, { 3.83, -1.8 }, { 4.38, 0.9 }, { 4.93, -0.36 }, { 5, 0 } } },
		},
		body = { pitch = { { 0, 0 }, { 1.8, 15 }, { 2.9, 3 }, { 5, 0 } }, roll = { { 0, 0 }, { 2, 12 }, { 2.95, 8 }, { 3.5, -7 }, { 4.1, 4 }, { 5, 0 } } }, -- the whole animal: x forward, z up
	},
	ray = {
		called = "Pearl Ray", speed = 8, long = 40.329,
		names = { "root", "fore0", "fore1", "back0", "back1", "back2", "back3", "back4", "back5", "back6", "wingL0", "wingL1", "wingL2", "wingL3", "wingR0", "wingR1", "wingR2", "wingR3" },
		parent = { 0, 1, 2, 1, 4, 5, 6, 7, 8, 9, 1, 11, 12, 13, 1, 15, 16, 17 }, -- 0 = none
		joints = { v(0, 0, 0), v(0.828, 0.35, 0), v(3.999, 0.411, 0), v(-1.532, 0.2, 0), v(-4.448, 0.2, 0), v(-8.097, 0.6, -0.4), v(-12.404, 1.4, -1.4), v(-17.36, 2.1, -1.6), v(-22.34, 2.35, -0.6), v(-27.333, 2, 1.4), v(0.31, 0.023, -1.3), v(0.31, 0.259, -3.6), v(0.103, 0.795, -6), v(-0.616, 1.75, -8.6), v(0.31, 0.023, 1.3), v(0.31, 0.259, 3.6), v(0.103, 0.795, 6), v(-0.616, 1.75, 8.6) },
		chains = { fore = { 2, 2 }, back = { 4, 7 }, wingL = { 11, 4 }, wingR = { 15, 4 } },
		swim = { -- chains, axis (1 roll, 2 pitch, 3 yaw), at the root, at the tip, later per bone, period, phase, steady
			{ { "wingL", "wingR" }, 1, 9, 13, 0.19, 3.5, 0, 0 },
			{ { "wingL", "wingR" }, 2, 2, 5, 0.19, 3.5, 0.25, 0 },
			{ { "back" }, 2, 0.8, 2.5, 0.2, 3.5, 0.4, 0 },
			{ { "back" }, 3, 0.8, 3.6, 0.26, 5.9, 0, 0 },
			{ { "fore" }, 2, 1.6, 2.4, 0.1, 3.5, 0.6, 0 },
		},
		act = { -- chains, axis, share per bone, later per bone, { second, degrees }
			{ { "back" }, 2, { 0.6, 1, 1, 1, 0.933, 0.733, 0.5 }, 0.03, { { 0, 0 }, { 0.95, 17 }, { 1.2, 19 }, { 1.42, -5 }, { 1.62, -3 }, { 2.4, 1.5 }, { 3.1, 0 } } },
			{ { "back" }, 3, { 1, 1, 1, 1, 1, 1, 1 }, 0.035, { { 1.3, 0 }, { 1.6, 5 }, { 1.9, -6 }, { 2.3, 3 }, { 3, 0 } } },
			{ { "fore" }, 2, { 1, 1 }, 0.03, { { 0, 0 }, { 1.1, 9 }, { 1.5, -5 }, { 2.6, 0 } } },
			{ { "wingL" }, 1, { 1, 1, 1, 1 }, 0.05, { { 0, 0 }, { 0.558, 8.8 }, { 1.12, 16 }, { 1.34, -17 }, { 1.49, -15.64 }, { 1.79, 7 }, { 2.17, -3.74 }, { 2.52, 2.1 }, { 3.1, 0 } } },
			{ { "wingR" }, 1, { 1, 1, 1, 1 }, 0.05, { { 0, 0 }, { 0.558, 8.096 }, { 1.12, 14.72 }, { 1.34, -17 }, { 1.49, -15.64 }, { 1.86, 4.2 }, { 2.24, -3.74 }, { 2.59, 1.26 }, { 3.1, 0 } } },
			{ { "fore" }, 3, { 1, 1 }, 0.05, { { 1.48, 0 }, { 1.71, 7 }, { 2.06, -4.2 }, { 2.41, 2.1 }, { 2.76, -0.84 }, { 3.1, 0 } } },
		},
		body = { pitch = { { 0, 0 }, { 1.1, 10 }, { 1.5, -9 }, { 2.8, 0 } }, x = { { 0, 0 }, { 1.1, 1 }, { 1.5, -1.5 }, { 2.8, 2 } }, z = { { 0, 0 }, { 1.4, 1.2 }, { 3, 0 } }, roll = { { 1.48, 0 }, { 1.71, 11 }, { 2.06, -6.6 }, { 2.41, 3.3 }, { 2.76, -1.32 }, { 3.1, 0 } } }, -- the whole animal: x forward, z up
	},
	viper = {
		called = "Offering Viper", speed = 7, long = 49.614,
		names = { "root", "fore0", "fore1", "fore2", "back0", "back1", "back2", "back3", "back4", "back5", "back6", "back7", "back8", "back9", "jaw0", "lure0", "lure1", "lure2", "rod0", "rod1", "rod2", "finL0", "finR0", "crest0", "crest1", "crest2", "crest3", "crest4", "keel0", "keel1", "keel2", "keel3", "keel4", "sail0", "rayL0", "edgeL0", "hipL0", "gillL0", "rayR0", "edgeR0", "hipR0", "gillR0", "throat0", "fanU0", "fanD0" },
		parent = { 0, 1, 2, 3, 1, 5, 6, 7, 8, 9, 10, 11, 12, 13, 4, 15, 16, 17, 3, 19, 20, 3, 3, 9, 11, 12, 13, 14, 8, 10, 11, 13, 14, 2, 22, 22, 6, 3, 23, 23, 6, 3, 3, 14, 14 }, -- 0 = none
		joints = { v(0, 0, 0), v(-1.001, -0.007, 0.47), v(1.6, 0.502, 0.316), v(4.202, 0.948, 0), v(-2.618, -0.364, 0.316), v(-5.323, -0.626, -0.223), v(-8.136, -0.7, -1.326), v(-11.02, -0.262, -2.459), v(-13.96, 0.529, -2.88), v(-16.94, 1.319, -2.659), v(-19.929, 1.8, -1.627), v(-22.912, 1.943, -0.011), v(-25.876, 1.671, 1.562), v(-28.806, 1.188, 2.069), v(5.924, -0.301, 0), v(8.637, -3.774, 0.085), v(10.332, -5.635, 0.318), v(12.346, -5.847, 0.106), v(2.6, 2.085, 0.008), v(2.2, 4.008, 0.018), v(3.8, 6.413, -0.187), v(3, -0.268, -0.994), v(3, -0.268, 0.997), v(-15.2, 1.948, -2.818), v(-18.6, 2.484, -2.246), v(-22, 2.622, -0.516), v(-25.4, 2.302, 1.334), v(-29, 1.629, 2.08), v(-12, -1.193, -2.76), v(-16.2, 0.097, -2.757), v(-20.4, 1.018, -1.395), v(-24.6, 1.255, 0.932), v(-29, 0.819, 2.08), v(0.2, 1.6, 0.4), v(2.1, -0.9, -1.9), v(1.6, -0.5, -1.3), v(-4.1, -1.6, -0.5), v(4.5, 0.1, -0.85), v(2.1, -0.9, 1.9), v(1.6, -0.5, 1.3), v(-4.1, -1.6, 0.5), v(4.5, 0.1, 0.85), v(5.4, -0.2, 0), v(-30.4, 0.75, 2.1), v(-30.4, 0.75, 2.1) },
		chains = { fore = { 2, 3 }, back = { 5, 10 }, jaw = { 15, 1 }, lure = { 16, 3 }, rod = { 19, 3 }, finL = { 22, 1 }, finR = { 23, 1 }, crest0 = { 24, 1 }, crest1 = { 25, 1 }, crest2 = { 26, 1 }, crest3 = { 27, 1 }, crest4 = { 28, 1 }, keel0 = { 29, 1 }, keel1 = { 30, 1 }, keel2 = { 31, 1 }, keel3 = { 32, 1 }, keel4 = { 33, 1 }, sail = { 34, 1 }, rayL = { 35, 1 }, edgeL = { 36, 1 }, hipL = { 37, 1 }, gillL = { 38, 1 }, rayR = { 39, 1 }, edgeR = { 40, 1 }, hipR = { 41, 1 }, gillR = { 42, 1 }, throat = { 43, 1 }, fanU = { 44, 1 }, fanD = { 45, 1 } },
		swim = { -- chains, axis (1 roll, 2 pitch, 3 yaw), at the root, at the tip, later per bone, period, phase, steady
			{ { "back" }, 3, 5, 12, 0.24, 3.1, 0, 0 },
			{ { "fore" }, 3, 3, 4, 0.18, 3.1, 0.45, 0 },
			{ { "back" }, 2, 1.2, 2.5, 0.3, 5.7, 0, 0 },
			{ { "jaw" }, 2, 2, 2, 0, 6.2, 0, -9 },
			{ { "lure" }, 2, 5, 9, 0.3, 3.8, 0, 0 },
			{ { "lure" }, 3, 5, 9, 0.3, 5.3, 0, 0 },
			{ { "rod" }, 2, 3, 8, 0.3, 4.3, 0.4, 0 },
			{ { "rod" }, 1, 4, 8, 0.3, 6.1, 0, 0 },
			{ { "finL", "finR" }, 1, 14, 14, 0.1, 2.7, 0, 0 },
		},
		act = { -- chains, axis, share per bone, later per bone, { second, degrees }
			{ { "fore" }, 3, { -1.2, 0.3, 1.1 }, 0.03, { { 0, 0 }, { 0.8, 20 }, { 1.15, 24 }, { 1.38, -4 }, { 1.9, 0 } } },
			{ { "back" }, 3, { 0.8, 1.1, 1, 0.4, -0.6, -1, -0.8, -0.3, 0, 0 }, 0.02, { { 0, 0 }, { 0.8, 15 }, { 1.15, 18 }, { 1.42, -3 }, { 2.4, 0 } } },
			{ { "jaw" }, 2, { 1 }, 0, { { 0.2, 0 }, { 1.1, 8 }, { 1.34, 17 }, { 1.46, -13 }, { 1.9, -11 }, { 2.8, 0 } } },
			{ { "fore" }, 2, { 0.4, 0.8, 1 }, 0.02, { { 0.5, 0 }, { 1.15, -5 }, { 1.36, -16 }, { 1.5, 9 }, { 2.1, 4 }, { 2.9, 0 } } },
			{ { "fore" }, 3, { 0.6, 1, 1 }, 0.03, { { 1.6, 0 }, { 1.8, 10 }, { 2.05, -10 }, { 2.3, 6 }, { 2.8, 0 } } },
			{ { "finL" }, 1, { 1 }, 0, { { 0, 0 }, { 0.522, 36.3 }, { 1.04, 66 }, { 1.3, -30 }, { 1.45, -27.6 }, { 1.75, 48 }, { 2.13, -6.6 }, { 2.48, 14.4 }, { 3.2, 0 } } },
			{ { "finR" }, 1, { 1 }, 0, { { 0, 0 }, { 0.522, 33.396 }, { 1.04, 60.72 }, { 1.3, -30 }, { 1.45, -27.6 }, { 1.82, 28.8 }, { 2.2, -6.6 }, { 2.55, 8.64 }, { 3.2, 0 } } },
			{ { "finL" }, 3, { 1 }, 0, { { 0, 0 }, { 0.522, -31.9 }, { 1.04, -58 }, { 1.3, 40 }, { 1.45, 36.8 }, { 1.75, -40 }, { 2.13, 8.8 }, { 2.48, -12 }, { 3.2, 0 } } },
			{ { "finR" }, 3, { 1 }, 0, { { 0, 0 }, { 0.522, -29.348 }, { 1.04, -53.36 }, { 1.3, 40 }, { 1.45, 36.8 }, { 1.82, -24 }, { 2.2, 8.8 }, { 2.55, -7.2 }, { 3.2, 0 } } },
			{ { "back" }, 3, { 0.9, 1, 0.7, 0.1, -0.6, -1, -1, -0.5, 0.3, 0.9 }, -0.03, { { 0.41, 0 }, { 0.68, 11 }, { 0.96, -8.8 }, { 1.22, 0 } } },
			{ { "back" }, 2, { 0.3, 0.5, 0.7, 0.9, 1, 1, 1, 1, 1, 1 }, 0.05, { { 1.48, 0 }, { 1.698, 5.5 }, { 2.028, -3.3 }, { 2.358, 1.65 }, { 2.688, -0.66 }, { 3.2, 0 } } },
			{ { "lure" }, 2, { 0.5, 1, 1 }, 0.11, { { 0.3, 0 }, { 0.95, 14 }, { 1.4, -32 }, { 1.75, 30 }, { 2.15, -20 }, { 2.6, 9 }, { 3.2, 0 } } },
			{ { "rod" }, 2, { 1, 0.9, 0.8 }, 0.1, { { 0.3, 0 }, { 0.95, 16 }, { 1.38, -44 }, { 1.75, 26 }, { 2.15, -16 }, { 2.6, 7 }, { 3.2, 0 } } },
			{ { "rod" }, 1, { 1, 0.8, 0.6 }, 0.11, { { 1.48, 0 }, { 1.71, 18 }, { 2.06, -10.8 }, { 2.41, 5.4 }, { 2.76, -2.16 }, { 3.2, 0 } } },
			{ { "gillL", "gillR" }, 3, { 1 }, 0, { { 0.2, 0 }, { 0.9, -30 }, { 1.12, -32 }, { 1.3, 6 }, { 1.7, -16 }, { 2.2, -5 }, { 3.2, 0 } } },
			{ { "throat" }, 2, { 1 }, 0, { { 0.2, 0 }, { 0.9, -20 }, { 1.12, -22 }, { 1.3, 4 }, { 1.6, -15 }, { 2.1, -4 }, { 3.2, 0 } } },
			{ { "rayL", "rayR" }, 3, { 1 }, 0, { { 0.1, 0 }, { 0.9, -24 }, { 1.08, -26 }, { 1.3, 16 }, { 1.72, -20 }, { 2.2, 6 }, { 3.2, 0 } } },
			{ { "edgeL", "edgeR" }, 3, { 1 }, 0, { { 0.1, 0 }, { 0.9, 26 }, { 1.08, 28 }, { 1.3, 4 }, { 1.76, 24 }, { 2.3, 4 }, { 3.2, 0 } } },
			{ { "hipL", "hipR" }, 1, { 1 }, 0, { { 0, 0 }, { 0.522, 16.5 }, { 1.04, 30 }, { 1.3, -20 }, { 1.45, -18.4 }, { 1.75, 24 }, { 2.13, -4.4 }, { 2.48, 7.2 }, { 3.2, 0 } } },
			{ { "sail" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.9, -16 }, { 1.1, -18 }, { 1.32, 34 }, { 1.75, -10 }, { 2.2, 4 }, { 3.2, 0 } } },
			{ { "fanU" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.95, -22 }, { 1.3, 24 }, { 1.75, -14 }, { 3.2, 0 } } },
			{ { "fanD" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.95, 22 }, { 1.3, -24 }, { 1.75, 14 }, { 3.2, 0 } } },
			{ { "crest0" }, 1, { 1 }, 0, { { 0.1, 0 }, { 0.75, 26 }, { 1.14, 6 }, { 1.34, 0 }, { 1.62, -34 }, { 2, 20 }, { 2.5, -6 }, { 3.2, 0 } } },
			{ { "crest1" }, 1, { 1 }, 0, { { 0.1, 0 }, { 0.8, -26 }, { 1.14, 6 }, { 1.34, 0 }, { 1.67, -34 }, { 2.05, 20 }, { 2.5, -6 }, { 3.2, 0 } } },
			{ { "crest2" }, 1, { 1 }, 0, { { 0.1, 0 }, { 0.85, 26 }, { 1.14, 6 }, { 1.34, 0 }, { 1.72, -34 }, { 2.1, 20 }, { 2.5, -6 }, { 3.2, 0 } } },
			{ { "crest3" }, 1, { 1 }, 0, { { 0.1, 0 }, { 0.9, -26 }, { 1.14, 6 }, { 1.34, 0 }, { 1.77, -34 }, { 2.15, 20 }, { 2.5, -6 }, { 3.2, 0 } } },
			{ { "crest4" }, 1, { 1 }, 0, { { 0.1, 0 }, { 0.95, 26 }, { 1.14, 6 }, { 1.34, 0 }, { 1.82, -34 }, { 2.2, 20 }, { 2.5, -6 }, { 3.2, 0 } } },
			{ { "keel0" }, 1, { 1 }, 0, { { 0.1, 0 }, { 0.75, -26 }, { 1.14, -6 }, { 1.34, 0 }, { 1.66, 34 }, { 2.05, -20 }, { 2.5, 6 }, { 3.2, 0 } } },
			{ { "keel1" }, 1, { 1 }, 0, { { 0.1, 0 }, { 0.8, 26 }, { 1.14, -6 }, { 1.34, 0 }, { 1.71, 34 }, { 2.1, -20 }, { 2.5, 6 }, { 3.2, 0 } } },
			{ { "keel2" }, 1, { 1 }, 0, { { 0.1, 0 }, { 0.85, -26 }, { 1.14, -6 }, { 1.34, 0 }, { 1.76, 34 }, { 2.15, -20 }, { 2.5, 6 }, { 3.2, 0 } } },
			{ { "keel3" }, 1, { 1 }, 0, { { 0.1, 0 }, { 0.9, 26 }, { 1.14, -6 }, { 1.34, 0 }, { 1.81, 34 }, { 2.2, -20 }, { 2.5, 6 }, { 3.2, 0 } } },
			{ { "keel4" }, 1, { 1 }, 0, { { 0.1, 0 }, { 0.95, -26 }, { 1.14, -6 }, { 1.34, 0 }, { 1.86, 34 }, { 2.25, -20 }, { 2.5, 6 }, { 3.2, 0 } } },
		},
		body = { x = { { 0, 0 }, { 1.12, -2.5 }, { 1.42, 9 }, { 2.1, 10 }, { 3.2, 8 } }, roll = { { 1.48, 0 }, { 1.698, 18 }, { 2.028, -10.8 }, { 2.358, 5.4 }, { 2.688, -2.16 }, { 3.2, 0 } } }, -- the whole animal: x forward, z up
	},
	saltdrake = {
		called = "Salt-drake", speed = 10, long = 41.465,
		names = { "root", "fore0", "fore1", "fore2", "fore3", "back0", "back1", "back2", "back3", "back4", "back5", "back6", "back7", "jaw0", "armL0", "armL1", "armL2", "legL0", "legL1", "legL2", "armR0", "armR1", "armR2", "legR0", "legR1", "legR2" },
		parent = { 0, 1, 2, 3, 4, 1, 6, 7, 8, 9, 10, 11, 12, 5, 2, 15, 16, 6, 18, 19, 2, 21, 22, 6, 24, 25 }, -- 0 = none
		joints = { v(0, 0, 0), v(0.6, 0.198, 0), v(3.2, 0.299, 0), v(5.4, 0.595, 0), v(6.907, 0.982, 0), v(-1.406, 0.198, 0), v(-4.114, 0.299, -0.05), v(-7.387, 0.449, -0.398), v(-11.129, 0.5, -1.004), v(-15.068, 0.5, -1.732), v(-19.361, 0.353, -2.193), v(-23.686, 0.252, -2.021), v(-27.404, 0.1, -1.2), v(6.561, -0.24, 0), v(3, -0.286, -1.825), v(2, -1.267, -3.866), v(0, -2.546, -4.59), v(-3.472, -0.276, -1.605), v(-4.331, -0.842, -3.902), v(-7.127, -2.103, -4.077), v(3, -0.286, 1.825), v(2, -1.267, 3.866), v(0, -2.546, 4.59), v(-3.472, -0.276, 1.606), v(-4.331, -0.842, 3.902), v(-7.127, -2.103, 4.096) },
		chains = { fore = { 2, 4 }, back = { 6, 8 }, jaw = { 14, 1 }, armL = { 15, 3 }, legL = { 18, 3 }, armR = { 21, 3 }, legR = { 24, 3 } },
		swim = { -- chains, axis (1 roll, 2 pitch, 3 yaw), at the root, at the tip, later per bone, period, phase, steady
			{ { "back" }, 3, 2, 10, 0.19, 2.5, 0, 0 },
			{ { "fore" }, 3, 2.2, 2.4, 0.12, 2.5, 0.55, 0 },
			{ { "back" }, 2, 0.4, 1.2, 0.2, 6.3, 0, 0 },
			{ { "fore" }, 2, 0.8, 1.2, 0.2, 5.1, 0, 0 },
			{ { "armL", "legL" }, 3, 4, 5, 0.2, 2.5, 0, 24 },
			{ { "armR", "legR" }, 3, 4, 5, 0.2, 2.5, 0.5, 24 },
			{ { "armL", "legL", "armR", "legR" }, 1, 3, 5, 0.2, 3.9, 0.2, -5 },
			{ { "jaw" }, 2, 1, 1, 0, 4.9, 0, -3 },
		},
		act = { -- chains, axis, share per bone, later per bone, { second, degrees }
			{ { "fore" }, 2, { 1, 0.9, -0.8, -1 }, 0.05, { { 0, 0 }, { 0.8, -17 }, { 1.12, -20 }, { 1.38, 9 }, { 1.7, 3 }, { 2.8, 0 } } },
			{ { "fore" }, 3, { 0.5, 0.9, 1, 1 }, 0.03, { { 1.55, 0 }, { 1.75, 12 }, { 2.02, -13 }, { 2.3, 10 }, { 2.6, -5 }, { 3.1, 0 } } },
			{ { "jaw" }, 2, { 1 }, 0, { { 0.2, 0 }, { 1, 14 }, { 1.3, 30 }, { 1.44, 28 }, { 1.54, 0 }, { 3, 0 } } },
			{ { "back" }, 3, { 1, 1, 1, 1, 1, 1, 1, 1 }, 0.04, { { 0, 0 }, { 1.1, 7 }, { 1.45, -9 }, { 2, 3 }, { 3, 0 } } },
			{ { "armL" }, 3, { 1, 0.4, 0.4 }, 0.04, { { 0, 0 }, { 0.504, -27.5 }, { 1, -50 }, { 1.25, 26 }, { 1.4, 23.92 }, { 1.7, -14 }, { 2.08, 5.72 }, { 2.43, -4.2 }, { 3.4, 0 } } },
			{ { "armR" }, 3, { 1, 0.4, 0.4 }, 0.04, { { 0, 0 }, { 0.504, -25.3 }, { 1, -46 }, { 1.25, 26 }, { 1.4, 23.92 }, { 1.77, -8.4 }, { 2.15, 5.72 }, { 2.5, -2.52 }, { 3.4, 0 } } },
			{ { "armL" }, 1, { 1, 0.5, 0.4 }, 0.04, { { 0, 0 }, { 0.504, -2.2 }, { 1, -4 }, { 1.25, -8 }, { 1.4, -7.36 }, { 1.7, -6 }, { 2.08, -1.76 }, { 2.43, -1.8 }, { 3.4, 0 } } },
			{ { "armR" }, 1, { 1, 0.5, 0.4 }, 0.04, { { 0, 0 }, { 0.504, -2.024 }, { 1, -3.68 }, { 1.25, -8 }, { 1.4, -7.36 }, { 1.77, -3.6 }, { 2.15, -1.76 }, { 2.5, -1.08 }, { 3.4, 0 } } },
			{ { "legL" }, 3, { 1, 0.5, 0.4 }, 0.05, { { 0, 0 }, { 0.504, 11 }, { 1, 20 }, { 1.29, 42 }, { 1.44, 38.64 }, { 1.74, -8 }, { 2.12, 9.24 }, { 2.47, -2.4 }, { 3.4, 0 } } },
			{ { "legR" }, 3, { 1, 0.5, 0.4 }, 0.05, { { 0, 0 }, { 0.504, 10.12 }, { 1, 18.4 }, { 1.29, 42 }, { 1.44, 38.64 }, { 1.81, -4.8 }, { 2.19, 9.24 }, { 2.54, -1.44 }, { 3.4, 0 } } },
			{ { "legL" }, 1, { 1, 0.5, 0.4 }, 0.05, { { 0, 0 }, { 0.504, -11 }, { 1, -20 }, { 1.29, 10 }, { 1.44, 9.2 }, { 1.74, -10 }, { 2.12, 2.2 }, { 2.47, -3 }, { 3.4, 0 } } },
			{ { "legR" }, 1, { 1, 0.5, 0.4 }, 0.05, { { 0, 0 }, { 0.504, -10.12 }, { 1, -18.4 }, { 1.29, 10 }, { 1.44, 9.2 }, { 1.81, -6 }, { 2.19, 2.2 }, { 2.54, -1.8 }, { 3.4, 0 } } },
			{ { "back" }, 3, { 0.6, 0.9, 1, 0.7, 0, -0.6, -1, -1 }, -0.04, { { 0.37, 0 }, { 0.64, 9 }, { 0.92, -7.2 }, { 1.18, 0 } } },
			{ { "back" }, 2, { 0.3, 0.5, 0.7, 0.9, 1, 1.1, 1.2, 1.2 }, 0.05, { { 1.42, 0 }, { 1.65, 5 }, { 2, -3 }, { 2.35, 1.5 }, { 2.7, -0.6 }, { 3.4, 0 } } },
		},
		body = { x = { { 0, 0 }, { 1.1, -2 }, { 1.45, 6 }, { 2.2, 7 }, { 3.4, 6 } }, roll = { { 1.42, 0 }, { 1.656, 12 }, { 2.016, -7.2 }, { 2.376, 3.6 }, { 2.736, -1.44 }, { 3.4, 0 } } }, -- the whole animal: x forward, z up
	},
	caskbreaker = {
		called = "Cask-breaker", speed = 6, long = 27.26,
		names = { "root", "fore0", "fore1", "back0", "back1", "back2", "back3", "back4", "back5", "back6", "back7", "clubL0", "clubL1", "clubL2", "eyeL0", "leg0L0", "leg0L1", "leg1L0", "leg1L1", "leg2L0", "leg2L1", "oar0L0", "oar1L0", "oar2L0", "oar3L0", "oar4L0", "hornL0", "hornL1", "clubR0", "clubR1", "clubR2", "eyeR0", "leg0R0", "leg0R1", "leg1R0", "leg1R1", "leg2R0", "leg2R1", "oar0R0", "oar1R0", "oar2R0", "oar3R0", "oar4R0", "hornR0", "hornR1" },
		parent = { 0, 1, 2, 1, 4, 5, 6, 7, 8, 9, 10, 3, 12, 13, 3, 4, 16, 5, 18, 6, 20, 6, 7, 8, 9, 10, 3, 27, 3, 29, 30, 3, 4, 33, 5, 35, 6, 37, 6, 7, 8, 9, 10, 3, 44 }, -- 0 = none
		joints = { v(0, 0, 0), v(1.012, 0.574, 0), v(2.352, 0.846, 0), v(0.407, 0.48, 0), v(-0.942, 0.449, 0), v(-2.305, 0.383, 0), v(-3.68, 0.281, 0), v(-5.068, 0.14, 0), v(-6.471, -0.04, 0), v(-7.886, -0.255, 0), v(-9.322, -0.497, 0), v(4.033, 0.494, -1.035), v(3.034, -0.657, -1.8), v(4.858, -0.88, -1.845), v(4.94, 1.599, -0.495), v(0.407, -0.136, -1.175), v(0.609, -0.398, -2.436), v(-0.511, -0.143, -1.197), v(-0.306, -0.405, -2.484), v(-1.436, -0.149, -1.217), v(-1.23, -0.41, -2.526), v(-2.679, -0.418, -1.19), v(-4.057, -0.429, -1.217), v(-5.449, -0.447, -1.244), v(-6.855, -0.472, -1.269), v(-8.276, -0.498, -1.299), v(5.433, 1.396, -0.45), v(6.828, 2.16, -1.44), v(4.033, 0.494, 1.035), v(5.022, -0.458, 2.07), v(6.992, 0.228, 2.25), v(4.94, 1.599, 0.495), v(0.407, -0.136, 1.175), v(0.609, -0.398, 2.436), v(-0.511, -0.143, 1.197), v(-0.306, -0.405, 2.484), v(-1.436, -0.149, 1.217), v(-1.23, -0.41, 2.526), v(-2.679, -0.418, 1.19), v(-4.057, -0.429, 1.217), v(-5.449, -0.447, 1.244), v(-6.855, -0.472, 1.269), v(-8.276, -0.498, 1.299), v(5.433, 1.396, 0.45), v(6.828, 2.16, 1.44) },
		chains = { fore = { 2, 2 }, back = { 4, 8 }, clubL = { 12, 3 }, eyeL = { 15, 1 }, leg0L = { 16, 2 }, leg1L = { 18, 2 }, leg2L = { 20, 2 }, oar0L = { 22, 1 }, oar1L = { 23, 1 }, oar2L = { 24, 1 }, oar3L = { 25, 1 }, oar4L = { 26, 1 }, hornL = { 27, 2 }, clubR = { 29, 3 }, eyeR = { 32, 1 }, leg0R = { 33, 2 }, leg1R = { 35, 2 }, leg2R = { 37, 2 }, oar0R = { 39, 1 }, oar1R = { 40, 1 }, oar2R = { 41, 1 }, oar3R = { 42, 1 }, oar4R = { 43, 1 }, hornR = { 44, 2 } },
		swim = { -- chains, axis (1 roll, 2 pitch, 3 yaw), at the root, at the tip, later per bone, period, phase, steady
			{ { "back" }, 2, 1, 3, 0.12, 1.9, 0, 0 },
			{ { "eyeL" }, 3, 14, 14, 0, 3.1, 0, 0 },
			{ { "eyeR" }, 3, 14, 14, 0, 4.3, 0.3, 0 },
			{ { "eyeL", "eyeR" }, 1, 8, 8, 0, 3.7, 0, 0 },
			{ { "hornL", "hornR" }, 3, 5, 5, 0.1, 3.3, 0, 0 },
			{ { "clubR" }, 2, 2, 2, 0.1, 3.6, 0, 0 },
			{ { "clubL" }, 2, 2, 2, 0.1, 3.1, 0, 0 },
			{ { "oar0L", "oar0R" }, 2, 26, 26, 0, 0.95, 0, 0 },
			{ { "oar1L", "oar1R" }, 2, 26, 26, 0, 0.95, -0.13, 0 },
			{ { "oar2L", "oar2R" }, 2, 26, 26, 0, 0.95, -0.26, 0 },
			{ { "oar3L", "oar3R" }, 2, 26, 26, 0, 0.95, -0.39, 0 },
			{ { "oar4L", "oar4R" }, 2, 26, 26, 0, 0.95, -0.52, 0 },
			{ { "leg0L", "leg0R" }, 2, 7, 10, 0.1, 1.7, 0, 0 },
			{ { "leg1L", "leg1R" }, 2, 7, 10, 0.1, 1.7, 0.33, 0 },
			{ { "leg2L", "leg2R" }, 2, 7, 10, 0.1, 1.7, 0.66, 0 },
		},
		act = { -- chains, axis, share per bone, later per bone, { second, degrees }
			{ { "clubR" }, 2, { 1, 0, 0 }, 0, { { 0, 0 }, { 0.9, 3 }, { 1.27, 4 }, { 1.36, -5 }, { 1.8, 2 }, { 2.5, 0 } } },
			{ { "clubL" }, 2, { 1, -0.72, -1.45 }, 0, { { 0.2, 0 }, { 1, 7 }, { 1.27, 9 }, { 1.32, -78 }, { 1.38, -74 }, { 1.8, -50 }, { 2.5, 0 } } },
			{ { "back" }, 2, { 1, 1, 1, 1, 1, 1, 1, 1 }, 0.02, { { 0, 0 }, { 1.05, 4.5 }, { 1.2, -3 }, { 1.7, 1 }, { 2.5, 0 } } },
			{ { "fore" }, 2, { 1, 1 }, 0.02, { { 0, 0 }, { 1.05, -9 }, { 1.2, 6 }, { 2.4, 0 } } },
			{ { "hornL", "hornR" }, 3, { 1, 0.7 }, 0.03, { { 0.2, 0 }, { 0.75, -12 }, { 1, 66 }, { 1.3, 70 }, { 1.6, -10 }, { 1.95, 12 }, { 2.6, 0 } } },
			{ { "hornL", "hornR" }, 2, { 1, 0.5 }, 0.03, { { 0.2, 0 }, { 0.75, -14 }, { 1, 10 }, { 1.3, 8 }, { 1.6, -16 }, { 2, 6 }, { 2.6, 0 } } },
			{ { "back" }, 2, { 0, 0, 0, 0.1, 0.3, 0.7, 1.2, 2 }, 0, { { 0.2, 0 }, { 0.9, 10 }, { 1.08, 12 }, { 1.24, -17 }, { 1.5, 8 }, { 1.8, -5 }, { 2.1, 2 }, { 2.6, 0 } } },
			{ { "back" }, 3, { 0.3, 0.5, 0.7, 0.8, 0.9, 1, 1, 1 }, 0.03, { { 1.36, 0 }, { 1.53, 4 }, { 1.78, -2.4 }, { 2.03, 1.2 }, { 2.28, -0.48 }, { 2.6, 0 } } },
			{ { "oar0L" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.75, -38 }, { 1.02, -44 }, { 1.28, 56 }, { 1.5, -16 }, { 1.9, 12 }, { 2.6, 0 } } },
			{ { "oar0R" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.75, -38 }, { 1.02, -44 }, { 1.28, 56 }, { 1.5, -16 }, { 1.9, 12 }, { 2.6, 0 } } },
			{ { "oar1L" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.7, -38 }, { 1.02, -44 }, { 1.255, 56 }, { 1.5, -19 }, { 1.9, 12 }, { 2.6, 0 } } },
			{ { "oar1R" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.7, -38 }, { 1.02, -44 }, { 1.255, 56 }, { 1.5, -16 }, { 1.9, 12 }, { 2.6, 0 } } },
			{ { "oar2L" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.65, -38 }, { 1.02, -44 }, { 1.23, 56 }, { 1.5, -22 }, { 1.9, 12 }, { 2.6, 0 } } },
			{ { "oar2R" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.65, -38 }, { 1.02, -44 }, { 1.23, 56 }, { 1.5, -16 }, { 1.9, 12 }, { 2.6, 0 } } },
			{ { "oar3L" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.6, -38 }, { 1.02, -44 }, { 1.205, 56 }, { 1.5, -25 }, { 1.9, 12 }, { 2.6, 0 } } },
			{ { "oar3R" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.6, -38 }, { 1.02, -44 }, { 1.205, 56 }, { 1.5, -16 }, { 1.9, 12 }, { 2.6, 0 } } },
			{ { "oar4L" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.55, -38 }, { 1.02, -44 }, { 1.18, 56 }, { 1.5, -28 }, { 1.9, 12 }, { 2.6, 0 } } },
			{ { "oar4R" }, 2, { 1 }, 0, { { 0.1, 0 }, { 0.55, -38 }, { 1.02, -44 }, { 1.18, 56 }, { 1.5, -16 }, { 1.9, 12 }, { 2.6, 0 } } },
			{ { "leg0L" }, 2, { 1, 0.6 }, 0.03, { { 0.1, 0 }, { 0.95, -20 }, { 1.25, 32 }, { 1.6, -9 }, { 2.6, 0 } } },
			{ { "leg0R" }, 2, { 1, 0.6 }, 0.03, { { 0.1, 0 }, { 0.95, -20 }, { 1.25, 32 }, { 1.6, -11.7 }, { 2.6, 0 } } },
			{ { "leg1L" }, 2, { 1, 0.6 }, 0.03, { { 0.1, 0 }, { 0.95, -20 }, { 1.25, 32 }, { 1.6, -9 }, { 2.6, 0 } } },
			{ { "leg1R" }, 2, { 1, 0.6 }, 0.03, { { 0.1, 0 }, { 0.95, -20 }, { 1.25, 32 }, { 1.6, -11.7 }, { 2.6, 0 } } },
			{ { "leg2L" }, 2, { 1, 0.6 }, 0.03, { { 0.1, 0 }, { 0.95, -20 }, { 1.25, 32 }, { 1.6, -9 }, { 2.6, 0 } } },
			{ { "leg2R" }, 2, { 1, 0.6 }, 0.03, { { 0.1, 0 }, { 0.95, -20 }, { 1.25, 32 }, { 1.6, -11.7 }, { 2.6, 0 } } },
		},
		body = { x = { { 0, 0 }, { 1.05, -0.9 }, { 1.2, 1.7 }, { 1.35, 2.3 }, { 1.7, 0.6 }, { 2.6, 0 } }, roll = { { 1.36, 0 }, { 1.53, -12 }, { 1.78, 7.2 }, { 2.03, -3.6 }, { 2.28, 1.44 }, { 2.6, 0 } } }, -- the whole animal: x forward, z up
	},
	kraken = {
		called = "Lesser Kraken", speed = -6, long = 35.937,
		names = { "root", "fore0", "back0", "back1", "back2", "back3", "arm00", "arm01", "arm02", "arm03", "arm04", "arm05", "arm10", "arm11", "arm12", "arm13", "arm14", "arm15", "arm20", "arm21", "arm22", "arm23", "arm24", "arm25", "arm30", "arm31", "arm32", "arm33", "arm34", "arm35", "arm40", "arm41", "arm42", "arm43", "arm44", "arm45", "arm50", "arm51", "arm52", "arm53", "arm54", "arm55", "arm60", "arm61", "arm62", "arm63", "arm64", "arm65", "arm70", "arm71", "arm72", "arm73", "arm74", "arm75", "whipL0", "whipL1", "whipL2", "whipL3", "whipR0", "whipR1", "whipR2", "whipR3" },
		parent = { 0, 1, 1, 3, 4, 5, 2, 7, 8, 9, 10, 11, 2, 13, 14, 15, 16, 17, 2, 19, 20, 21, 22, 23, 2, 25, 26, 27, 28, 29, 2, 31, 32, 33, 34, 35, 2, 37, 38, 39, 40, 41, 2, 43, 44, 45, 46, 47, 2, 49, 50, 51, 52, 53, 2, 55, 56, 57, 2, 59, 60, 61 }, -- 0 = none
		joints = { v(0, 0, 0), v(0.4, -0.1, 0), v(-0.7, 0.25, 0), v(-3.2, 1.35, 0), v(-6.6, 2.9, 0), v(-10, 4.45, 0), v(3.307, -0.23, -0.796), v(5.34, -0.482, -1.337), v(8.213, -0.232, -2.338), v(11.248, 0.779, -3.126), v(13.258, 2.753, -3.295), v(13.107, 5.085, -2.588), v(2.981, -0.77, -1.353), v(5.087, -1.497, -2.286), v(7.766, -2.164, -4.134), v(10.048, -2.948, -6.682), v(10.666, -3.507, -9.426), v(8.908, -3.561, -11.224), v(2.63, -1.534, -1.306), v(4.045, -2.529, -2.147), v(5.747, -4.089, -3.865), v(7.282, -5.361, -6.313), v(7.801, -5.659, -9.044), v(6.825, -4.577, -10.946), v(2.461, -2.074, -0.683), v(4.073, -3.555, -1.168), v(5.833, -6.043, -2.02), v(7.124, -9.12, -2.576), v(6.984, -11.955, -2.458), v(5.102, -13.254, -1.52), v(2.572, -2.074, 0.152), v(4.372, -3.61, 0.182), v(6.411, -6.152, 0.528), v(7.911, -9.279, 0.711), v(7.789, -12.135, 0.629), v(5.674, -13.409, 0.224), v(2.899, -1.534, 0.709), v(4.555, -2.562, 1.14), v(6.718, -4.155, 2.343), v(8.905, -5.457, 4.295), v(10.149, -5.767, 6.791), v(9.673, -4.67, 8.886), v(3.249, -0.77, 0.662), v(5.596, -1.53, 1.002), v(8.736, -2.23, 2.074), v(11.672, -3.044, 3.926), v(13.014, -3.615, 6.409), v(11.755, -3.654, 8.609), v(3.418, -0.23, 0.039), v(5.288, -0.373, 0.06), v(8.089, -0.014, 0.304), v(11.008, 1.098, 0.298), v(12.903, 3.114, -0.053), v(12.68, 5.396, -0.71), v(3.014, -1.236, -1.139), v(6.621, -2.999, -2.931), v(12.192, -0.045, -2.601), v(16.6, -1.78, -3.48), v(3.225, -1.236, 0.447), v(7.176, -2.999, 1.232), v(10.613, -3.555, 3.596), v(14.1, -7.18, 5.52) },
		chains = { fore = { 2, 1 }, back = { 3, 4 }, arm0 = { 7, 6 }, arm1 = { 13, 6 }, arm2 = { 19, 6 }, arm3 = { 25, 6 }, arm4 = { 31, 6 }, arm5 = { 37, 6 }, arm6 = { 43, 6 }, arm7 = { 49, 6 }, whipL = { 55, 4 }, whipR = { 59, 4 } },
		axes = { arm0 = { v(0.9, -0.42, -0.12), v(0.281, 0.347, 0.895), v(0.334, 0.839, -0.431) }, arm1 = { v(0.9, -0.42, -0.12), v(0.435, 0.839, 0.328), v(0.037, 0.347, -0.937) }, arm2 = { v(0.9, -0.42, -0.12), v(0.334, 0.839, -0.431), v(-0.281, -0.347, -0.895) }, arm3 = { v(0.9, -0.42, -0.12), v(0.037, 0.347, -0.937), v(-0.435, -0.839, -0.328) }, arm4 = { v(0.9, -0.42, -0.12), v(-0.281, -0.347, -0.895), v(-0.334, -0.839, 0.431) }, arm5 = { v(0.9, -0.42, -0.12), v(-0.435, -0.839, -0.328), v(-0.037, -0.347, 0.937) }, arm6 = { v(0.9, -0.42, -0.12), v(-0.334, -0.839, 0.431), v(0.281, 0.347, 0.895) }, arm7 = { v(0.9, -0.42, -0.12), v(-0.037, -0.347, 0.937), v(0.435, 0.839, 0.328) }, whipL = { v(0.9, -0.42, -0.12), v(0.416, 0.908, -0.055), v(-0.132, 0, -0.991) }, whipR = { v(0.9, -0.42, -0.12), v(-0.416, -0.908, 0.055), v(0.132, 0, 0.991) } }, -- roll, pitch, yaw
		swim = { -- chains, axis (1 roll, 2 pitch, 3 yaw), at the root, at the tip, later per bone, period, phase, steady
			{ { "arm0" }, 2, 6, 8, 0.17, 3.6, 0, -6 },
			{ { "arm1" }, 2, 6, 8, 0.17, 3.6, 0.03, -6 },
			{ { "arm2" }, 2, 6, 8, 0.17, 3.6, 0.06, -6 },
			{ { "arm3" }, 2, 6, 8, 0.17, 3.6, 0, -6 },
			{ { "arm4" }, 2, 6, 8, 0.17, 3.6, 0.03, -6 },
			{ { "arm5" }, 2, 6, 8, 0.17, 3.6, 0.06, -6 },
			{ { "arm6" }, 2, 6, 8, 0.17, 3.6, 0, -6 },
			{ { "arm7" }, 2, 6, 8, 0.17, 3.6, 0.03, -6 },
			{ { "arm0" }, 3, 2, 8, 0.22, 5.1, 0, 0 },
			{ { "arm1" }, 3, 2, 8, 0.22, 5.47, 0.17, 0 },
			{ { "arm2" }, 3, 2, 8, 0.22, 5.84, 0.34, 0 },
			{ { "arm3" }, 3, 2, 8, 0.22, 6.21, 0.51, 0 },
			{ { "arm4" }, 3, 2, 8, 0.22, 6.58, 0.68, 0 },
			{ { "arm5" }, 3, 2, 8, 0.22, 6.95, 0.85, 0 },
			{ { "arm6" }, 3, 2, 8, 0.22, 7.32, 1.02, 0 },
			{ { "arm7" }, 3, 2, 8, 0.22, 7.69, 1.19, 0 },
			{ { "back" }, 2, 1, 2.5, 0.2, 3.6, 0.5, 0 },
			{ { "back" }, 3, 0.8, 2, 0.3, 7.1, 0, 0 },
			{ { "fore" }, 2, 1, 2, 0.1, 5.3, 0, 0 },
			{ { "whipL" }, 2, 5, 9, 0.25, 4.9, 0, 0 },
			{ { "whipR" }, 2, 5, 9, 0.25, 5.7, 0.4, 0 },
			{ { "whipL", "whipR" }, 3, 5, 9, 0.25, 6.6, 0, 0 },
		},
		fold = { whipL = { 14, -34, 46, 30 }, whipR = { 14, -34, 46, 30 } },
		act = { -- chains, axis, share per bone, later per bone, { second, degrees }
			{ { "arm0" }, 2, { 1, 1, 0.9, 0.5, 0, -0.6 }, 0.05, { { 0, 0 }, { 0.9, 15 }, { 1.25, 17 }, { 1.62, -6 }, { 2, -7 }, { 3.4, 0 } } },
			{ { "arm1" }, 2, { 1, 1, 0.9, 0.5, 0, -0.6 }, 0.05, { { 0, 0 }, { 0.9, 15 }, { 1.25, 17 }, { 1.62, -6 }, { 2, -7 }, { 3.4, 0 } } },
			{ { "arm2" }, 2, { 1, 1, 0.9, 0.5, 0, -0.6 }, 0.05, { { 0, 0 }, { 0.9, 15 }, { 1.25, 17 }, { 1.62, -6 }, { 2, -7 }, { 3.4, 0 } } },
			{ { "arm3" }, 2, { 1, 1, 0.9, 0.5, 0, -0.6 }, 0.05, { { 0, 0 }, { 0.9, 15 }, { 1.25, 17 }, { 1.62, -6 }, { 2, -7 }, { 3.4, 0 } } },
			{ { "arm4" }, 2, { 1, 1, 0.9, 0.5, 0, -0.6 }, 0.05, { { 0, 0 }, { 0.9, 15 }, { 1.25, 17 }, { 1.62, -6 }, { 2, -7 }, { 3.4, 0 } } },
			{ { "arm5" }, 2, { 1, 1, 0.9, 0.5, 0, -0.6 }, 0.05, { { 0, 0 }, { 0.9, 15 }, { 1.25, 17 }, { 1.62, -6 }, { 2, -7 }, { 3.4, 0 } } },
			{ { "arm6" }, 2, { 1, 1, 0.9, 0.5, 0, -0.6 }, 0.05, { { 0, 0 }, { 0.9, 15 }, { 1.25, 17 }, { 1.62, -6 }, { 2, -7 }, { 3.4, 0 } } },
			{ { "arm7" }, 2, { 1, 1, 0.9, 0.5, 0, -0.6 }, 0.05, { { 0, 0 }, { 0.9, 15 }, { 1.25, 17 }, { 1.62, -6 }, { 2, -7 }, { 3.4, 0 } } },
			{ { "whipL" }, 2, { 0.304, -0.739, 1, 0.652 }, 0.02, { { 0.3, 0 }, { 1.15, 12 }, { 1.45, -46 }, { 1.7, -44 }, { 3.2, 0 } } },
			{ { "whipR" }, 2, { 0.304, -0.739, 1, 0.652 }, 0.02, { { 0.4, 0 }, { 1.25, 12 }, { 1.58, -46 }, { 1.85, -44 }, { 3.3, 0 } } },
			{ { "back" }, 2, { 1, 1, 1, 1 }, 0.05, { { 0, 0 }, { 1.2, 4 }, { 1.6, -5 }, { 3, 0 } } },
			{ { "back" }, 2, { 1, 1, 1, 1 }, 0.06, { { 1.58, 0 }, { 1.84, -4.5 }, { 2.24, 2.7 }, { 2.64, -1.35 }, { 3.04, 0.54 }, { 3.6, 0 } } },
			{ { "back" }, 3, { 1, 1, 1, 1 }, 0.06, { { 1.58, 0 }, { 1.84, 5 }, { 2.24, -3 }, { 2.64, 1.5 }, { 3.04, -0.6 }, { 3.6, 0 } } },
		},
		body = { x = { { 0, 0 }, { 1.2, -2 }, { 1.65, 4 }, { 2.3, 4.5 }, { 3.6, 2 } }, roll = { { 1.58, 0 }, { 1.84, 15 }, { 2.24, -9 }, { 2.64, 4.5 }, { 3.04, -1.8 }, { 3.6, 0 } } }, -- the whole animal: x forward, z up
	},
} :: { [string]: any }
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.SeaAnimal', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: one of the nine sea animals as a skinned model whose bones follow the numbers in SeaAnimalMoves: it swims, and it strikes with a second's warning.
-- Dependencies: SeaAnimalMoves; ReplicatedStorage.SeaAnimals (one MeshPart "Sea_<kind>" each, put there by the arranger). Client only.
-- Public: Kinds, seconds(kind) -> length of the blow, turns(kind, t, act?) -> { Vector3 } degrees per bone (roll, pitch, yaw), body(kind, act) -> CFrame, points(kind, turns, tips) -> a line of joints for each chain, blow(kind, act, out) adds the blow's own turns, new(kind, parent, size) -> Animal? { show(self, where, turns) (what SeaAnimalLiving worked out), pose(self, at, t, act?) (the plain swim of SeaAnimalMoves), destroy(self) }.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Moves = require((script.Parent :: any):WaitForChild("SeaAnimalMoves")) :: any

local SeaAnimal = {}
SeaAnimal.Kinds = { "cobbleshark", "kraken", "ray", "saltdrake", "caskbreaker", "thresher", "seal", "viper", "whale" }

type Curve = { x: { number }, y: { number }, m: { number } }
local TAU = 2 * math.pi

-- A smooth line through the keys that never overshoots them (Fritsch and Carlson).
local function curve(keys: { { number } }): Curve
	local n = #keys
	local x, y, m, h, d = {}, {}, {}, {}, {}
	for i, key in keys do
		x[i], y[i] = key[1], key[2]
	end
	for i = 1, n - 1 do
		h[i] = x[i + 1] - x[i]
		d[i] = (y[i + 1] - y[i]) / h[i]
	end
	if n == 2 then
		return { x = x, y = y, m = { d[1], d[1] } }
	end
	local function last(h0: number, h1: number, d0: number, d1: number): number
		local s = ((2 * h0 + h1) * d0 - h0 * d1) / (h0 + h1)
		if s * d0 <= 0 then
			return 0
		elseif d0 * d1 <= 0 and math.abs(s) > 3 * math.abs(d0) then
			return 3 * d0
		end
		return s
	end
	m[1], m[n] = last(h[1], h[2], d[1], d[2]), last(h[n - 1], h[n - 2], d[n - 1], d[n - 2])
	for i = 2, n - 1 do
		if d[i - 1] * d[i] <= 0 then
			m[i] = 0
		else
			local a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
			m[i] = (a + b) / (a / d[i - 1] + b / d[i])
		end
	end
	return { x = x, y = y, m = m }
end

local function at(c: Curve, t: number): number
	local n = #c.x
	if t <= c.x[1] then
		return c.y[1]
	elseif t >= c.x[n] then
		return c.y[n]
	end
	local i = 1
	while t > c.x[i + 1] do
		i += 1
	end
	local h = c.x[i + 1] - c.x[i]
	local u = (t - c.x[i]) / h
	local v = 1 - u
	return c.y[i] * (1 + 2 * u) * v * v + c.m[i] * h * u * v * v + c.y[i + 1] * u * u * (3 - 2 * u) - c.m[i + 1] * h * u * u * v
end

type Kind = { data: any, act: { Curve }, body: { [string]: Curve }, long: number, axes: { { Vector3 } } }
local X, Y, Z = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)
local kinds: { [string]: Kind } = {}

local function kindOf(name: string): Kind
	local k = kinds[name]
	if k then
		return k
	end
	local data = Moves[name]
	assert(data, "no such sea animal: " .. tostring(name))
	local made: Kind = { data = data, act = {}, body = {}, long = 0, axes = {} }
	for i, move in data.act do
		made.act[i] = curve(move[5])
		made.long = math.max(made.long, move[5][#move[5]][1])
	end
	for part, keys in data.body do
		made.body[part] = curve(keys)
		made.long = math.max(made.long, keys[#keys][1])
	end
	for i = 1, #data.names do
		made.axes[i] = { X, -Z, Y }
	end
	for chain, span in data.chains do
		local own = data.axes and data.axes[chain] or if chain:sub(-1) == "R" then { -X, -Z, -Y } else nil -- the right side mirrors the left
		if own then
			for i = span[1], span[1] + span[2] - 1 do
				made.axes[i] = own
			end
		end
	end
	kinds[name] = made
	return made
end

-- how many joints a chain has
function SeaAnimal.joints(name: string, chain: string): number
	return kindOf(name).data.chains[chain][2]
end

function SeaAnimal.seconds(name: string): number
	return kindOf(name).long
end

-- The turns of a blow alone (degrees), on top of whatever `out` holds already.
function SeaAnimal.blow(name: string, act: number, out: { { number } })
	local kind = kindOf(name)
	for i, move in kind.data.act do
		local line = kind.act[i]
		for _, chain in move[1] do
			local first = kind.data.chains[chain][1]
			for k, share in move[3] do
				out[first + k - 1][move[2]] += share * at(line, act - move[4] * (k - 1))
			end
		end
	end
end

-- How far every bone is turned (degrees) at second t of its life; act = seconds into the blow.
function SeaAnimal.turns(name: string, t: number, act: number?): { { number } }
	local kind = kindOf(name)
	local data = kind.data
	local out = {} :: { { number } }
	for i = 1, #data.names do
		out[i] = { 0, 0, 0 }
	end
	local calm = 1 -- in the blow the swimming nearly stops
	if act then
		calm = 1 - 0.7 * math.min(math.clamp(act / 0.6, 0, 1), math.clamp((3.2 - act) / 0.6, 0, 1))
	end
	for _, w in data.swim do
		local axis, root, tip, lag, period, phase, steady = w[2], w[3], w[4], w[5], w[6], w[7], w[8]
		for _, chain in w[1] do
			local span = data.chains[chain]
			local most = math.max(1, span[2] - 1)
			for k = 0, span[2] - 1 do
				local s = t - lag * k
				local beat = s / period + phase + 0.1 * math.sin(TAU * s / (period * 3.7)) -- it hurries and waits
				local swell = 0.78 + 0.22 * math.sin(TAU * s / (period * 4.3) + 1)
				local bone = out[span[1] + k]
				bone[axis] += steady + calm * (root + (tip - root) * k / most) * swell * math.sin(TAU * beat)
			end
		end
	end
	for chain, held in data.fold or {} do
		local first = data.chains[chain][1]
		for k, degrees in held do
			out[first + k - 1][2] += degrees
		end
	end
	if act then
		SeaAnimal.blow(name, act, out)
	end
	return out
end

-- Where the whole body is thrown by the blow.
function SeaAnimal.body(name: string, act: number): CFrame
	local b = kindOf(name).body
	local function of(part: string): number
		return if b[part] then at(b[part], act) else 0
	end
	return CFrame.new(of("x"), of("z"), -of("y")) * CFrame.fromAxisAngle(Y, math.rad(of("yaw"))) * CFrame.fromAxisAngle(-Z, math.rad(of("pitch"))) * CFrame.fromAxisAngle(X, math.rad(of("roll")))
end

local function turned(axes: { Vector3 }, by: { number }): CFrame
	local out = CFrame.identity
	if by[3] ~= 0 then
		out = CFrame.fromAxisAngle(axes[3], math.rad(by[3]))
	end
	if by[2] ~= 0 then
		out *= CFrame.fromAxisAngle(axes[2], math.rad(by[2]))
	end
	if by[1] ~= 0 then
		out *= CFrame.fromAxisAngle(axes[1], math.rad(by[1]))
	end
	return out
end

-- Where the bones of some chains are, seen from the animal's own middle, for these turns. tips = by chain: the points past its last joint, in the animal at rest, that end the line (studs; none: it ends at the joint). What the server asks when a blow lands.
-- riders = points that sit on one joint ({ chain, which joint of it, the point seen from that joint }); they come back under "riders"
function SeaAnimal.points(name: string, by: { { number } }, tips: { [string]: { Vector3 } }, riders: { any }?): { [string]: { Vector3 } }
	local kind = kindOf(name)
	local data = kind.data
	local at, way = {} :: { [number]: Vector3 }, {} :: { [number]: CFrame }
	local function bone(i: number)
		if at[i] then
			return
		end
		local p = data.parent[i]
		if p == 0 then
			at[i], way[i] = data.joints[i], turned(kind.axes[i], by[i])
			return
		end
		bone(p)
		at[i] = at[p] + way[p]:VectorToWorldSpace(data.joints[i] - data.joints[p])
		way[i] = way[p] * turned(kind.axes[i], by[i])
	end
	local out = {}
	for chain, ends in tips do
		local first, n = data.chains[chain][1], data.chains[chain][2]
		local line = {}
		for i = first, first + n - 1 do
			bone(i)
			table.insert(line, at[i])
		end
		for _, past in ends do
			table.insert(line, at[first + n - 1] + way[first + n - 1]:VectorToWorldSpace(past))
		end
		out[chain] = line
	end
	if riders then
		local line = {}
		for _, on in riders do
			local i = data.chains[on[1]][1] + on[2] - 1
			bone(i)
			table.insert(line, at[i] + way[i]:VectorToWorldSpace(on[3]))
		end
		out.riders = line
	end
	return out
end

export type Animal = { kind: string, model: Model, show: (Animal, CFrame, { { number } }) -> (), pose: (Animal, CFrame, number, number?) -> (), destroy: (Animal) -> () }

function SeaAnimal.new(name: string, parent: Instance, size: number?): Animal?
	local store = ReplicatedStorage:FindFirstChild("SeaAnimals")
	local source = store and store:FindFirstChild("Sea_" .. name)
	if not source or not source:IsA("MeshPart") then
		return nil
	end
	local kind = kindOf(name)
	local mesh = source:Clone()
	local model = Instance.new("Model")
	model.Name = "Sea_" .. name
	mesh.Parent = model
	model.PrimaryPart = mesh
	if size and size ~= 1 then
		model:ScaleTo(size)
	end
	-- the bones may rest turned, depending on how the file came in: every turn is made in the animal's own axes
	local rig = mesh:FindFirstChild("Rig", true) :: Bone
	local own = mesh.CFrame * CFrame.Angles(0, math.rad(tonumber(mesh:GetAttribute("Turn")) or 0), 0) -- the arranger saw whether the import turned it round
	local origin = mesh.CFrame:ToObjectSpace(CFrame.new(rig.WorldPosition) * own.Rotation)
	local bones: { [number]: Bone }, rest: { [number]: CFrame }, undo: { [number]: CFrame } = {}, {}, {}
	for i, bone in kind.data.names do
		local b = mesh:FindFirstChild(bone, true) :: Bone?
		if b then -- Studio leaves out a bone that moves nothing (the oars of the cask-breaker)
			bones[i] = b
			rest[i] = own:ToObjectSpace(b.WorldCFrame).Rotation
			undo[i] = rest[i]:Inverse()
		end
	end
	local back = origin:Inverse()
	model.Parent = parent
	local animal = { kind = name, model = model } :: any
	function animal.show(_: any, where: CFrame, by: { { number } })
		for i, b in bones do
			local r = rest[i]
			b.Transform = undo[i] * turned(kind.axes[i], by[i]) * r
		end
		mesh.CFrame = where * back
	end
	function animal.pose(_: any, where: CFrame, t: number, act: number?)
		local by = SeaAnimal.turns(name, t, act)
		if act then
			local thrown = SeaAnimal.body(name, act)
			where *= CFrame.new(thrown.Position * (size or 1)) * thrown.Rotation
		end
		animal:show(where, by)
	end
	function animal.destroy(_: any)
		model:Destroy()
	end
	return (animal :: any) :: Animal
end

return SeaAnimal
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.SeaAnimalWill', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what each of the nine sea animals is like when it is left alone: how it drives itself, how it breathes, looks and rests (data only; its bones and its blow stand in SeaAnimalMoves).
-- Dependencies: none. Degrees, seconds, studs; axis 1 roll, 2 pitch (+ = nose down), 3 yaw (+ = nose to its left).
-- Public: [kind] = { ... }, see `Kind`; Every = what all of them share.

export type Kind = {
	strikes: { string }, -- the limbs of its blow, as in SeaAnimalBlows
	pace: number, -- studs a second on the way, the mean of hurry and rest
	high: number, -- studs from its middle to the top of its back
	air: { number }?, -- it breathes air: seconds from one breath to the next, seconds up (and down), seconds at the surface, studs its back stands out
	hurry: { { number } }, -- how its pace swells and sinks: { seconds, share } each; the shares together stay under 0.9, so it never goes backwards
	rest: { number }?, -- lies still, then goes: { seconds from one start to the next, the least and the most of them it lies still (share), how sharply it starts (1 soft, below 1 sharper), share of its way swum like that }
	body: { axis: number, root: number, tip: number, waves: number, beat: { number }, glide: number, sweep: number? }, -- the wave that drives it: degrees per bone, waves along the body, seconds a beat at work and at rest, share of the wave left when it glides, tail bones later still
	recoil: number, -- the head answers the tail: share of the wave, the other way
	bank: number, -- degrees it leans into a tight bend
	stiff: number, -- how much of a bend in the road the trunk takes (1 = lies wholly on it)
	steer: number?, -- degrees the last bones of the tail turn into a bend
	whip: number?, -- degrees the tail swings out before a bend
	dart: { back: number, curl: number }?, -- startled it goes backwards so many studs, its tail snapped under it by so many degrees a bone
	folded: { [string]: { number } }?, -- limbs held against the body (pitch, degrees per bone) and let go for the blow
	out: { number }?, -- seconds of the blow: they begin to shoot out, are out, begin to fold again, are folded
	stroke: { kind: string, chains: { string }, up: number, twist: number, tuck: number, beat: number, lag: number, bout: number, low: number?, least: number? }?, -- limbs that drive: degrees up and down, twist, held back in the glide, seconds a stroke, later per bone, strokes in a row, how much lower than level the stroke lies, share of it that never stops
	walk: { near: number, stride: number, swing: number, lift: number, feet: { { any } } }?, -- legs that reach for the ground: studs under its middle at which they begin to, studs of a step, degrees they swing fore and back, degrees a foot is lifted; feet = { chain, its place in the round (0..1), studs its foot hangs under the middle with the leg as it grew, studs lower for each degree it is pitched down, share of the swing, degrees its swing lies to the front of the leg as it grew } (all for size 1)
	hold: { { any } }, -- limbs that only steer: { chains, axis, rest, with the glide, with the bend (the inner one more), sway, seconds }
	breath: { chain: string, axis: number, rest: number, open: number, every: number, also: { { any } }? }?, -- also = what breathes with it: { chains, axis, degrees, share of a breath it comes later }
	ripple: { { any } }?, -- fins that run in a wave along their rays: { chains from the front to the back, axis, degrees, seconds a wave, share of a wave later per chain, where in the wave the first begins }
	look: { turn: number, dip: number, quick: number, shy: number, lean: number? }, -- degrees it turns to what it watches, how quickly, and how far off it lets you come before it starts (studs, 0 = never); degrees it leans over to see better
	loose: { chains: { string }, soft: number, weight: number, curl: number, every: number, spread: number? }?, -- threads, lures and arms: pulled along, never swung in step
}

local function two(name: string): { string }
	return { name .. "L", name .. "R" }
end
local function all(names: { string }): { string }
	local out = {}
	for _, n in names do
		table.insert(out, n .. "L")
		table.insert(out, n .. "R")
	end
	return out
end
local arms = {}
for i = 0, 7 do
	table.insert(arms, "arm" .. i)
end

local Will = {}

Will.Every = {
	Steps = 32, -- a picture is worked out in steps no longer than a 32nd of a second, however seldom it is drawn
	Start = 0.5, -- seconds the fright of a shy one lasts
	Steady = 8, -- seconds before its blow in which nothing startles it any more: it strikes from the place the server knows
	Flee = 7, -- studs it is then ahead of its own plan
	See = 62, -- studs at which it looks at whoever swims there
	Under = 1.5, -- studs of water it keeps over its back when the tide goes out
	Twitch = { 3.5, 11 }, -- seconds between two small flicks
	Blow = { Quiet = 0.97, Free = 0.45, Brace = 1.4 }, -- in a blow: how still the striking limb's own swimming gets (it must stand the same for everybody), and the rest of the body; how far fins fold back (times their fold in a glide) when the body is thrown forward by its own length in a second
}

Will.Kinds = {
	-- a shark of the bottom: lies still, smells, then throws itself forward and slides out
	cobbleshark = {
		strikes = { "fore" },
		pace = 3.4, high = 2.3, hurry = { { 13, 0.3 }, { 5.3, 0.15 } }, rest = { 12.5, 0.3, 0.52, 0.55, 0.9 },
		body = { axis = 3, root = 4, tip = 20, waves = 0.95, beat = { 1.3, 4.2 }, glide = 0.2 },
		recoil = 0.55, bank = 9, stiff = 1,
		hold = { { two("fin"), 1, -6, 8, 16, 4, 5.7 }, { two("fin"), 2, 0, 0, 10, 4, 7.9 } },
		breath = { chain = "jaw", axis = 2, rest = 1, open = 5, every = 2.6 },
		look = { turn = 26, dip = 9, quick = 2.2, shy = 0 },
	},
	-- two pulls with both fore flippers, then a long straight slide with them laid along the body; half on its side in a bend, the hind flippers steer
	seal = {
		strikes = { "fore", "jaw" },
		pace = 8.5, high = 2.5, air = { 97, 7, 5, 1.1 }, hurry = { { 11, 0.38 }, { 4.9, 0.34 } },
		body = { axis = 2, root = 1, tip = 8, waves = 0.45, beat = { 1.5, 3.8 }, glide = 0.1 },
		recoil = 0.35, bank = 52, stiff = 1, steer = 16,
		stroke = { kind = "row", chains = two("fin"), up = 25, twist = 24, tuck = 40, beat = 1.25, lag = 0.13, bout = 2, low = 15 },
		hold = {},
		breath = { chain = "jaw", axis = 2, rest = -9, open = 1.5, every = 3.1 },
		look = { turn = 48, dip = 30, quick = 5.5, shy = 20 },
	},
	-- wings in a wave from the shoulder to the tip, down hard and up slowly, then a glide with the tips high
	ray = {
		strikes = { "back" },
		pace = 7, high = 2, hurry = { { 19, 0.14 }, { 8.3, 0.08 } },
		body = { axis = 2, root = 0.4, tip = 2.6, waves = 0.5, beat = { 2.3, 4.6 }, glide = 0.4 },
		recoil = 0.3, bank = 30, stiff = 1,
		stroke = { kind = "wing", chains = two("wing"), up = 17, twist = 9, tuck = -5, beat = 2.4, lag = 0.24, bout = 3 },
		hold = {},
		look = { turn = 12, dip = 10, quick = 1.8, shy = 14 },
	},
	-- stiff in front, all its strength behind: short hard beats that run out into the long tail, then a straight slide
	thresher = {
		strikes = { "back" },
		pace = 10, high = 5.9, hurry = { { 7.3, 0.4 }, { 2.9, 0.34 } },
		body = { axis = 3, root = 2.6, tip = 9, waves = 0.85, beat = { 1.15, 2.6 }, glide = 0.16 },
		recoil = 0.3, bank = 26, stiff = 0.8, whip = 7,
		hold = { { two("fin"), 1, -4, 9, 20, 3, 4.7 }, { two("fin"), 2, 0, 0, 12, 2.5, 6.3 } },
		breath = { chain = "jaw", axis = 2, rest = 0, open = 2.5, every = 1.9 },
		look = { turn = 14, dip = 8, quick = 3, shy = 0 },
	},
	-- a lizard in the sea: legs laid back, the whole trunk winds; when it slows the legs come out and feel for the ground
	saltdrake = {
		strikes = { "fore", "jaw" },
		pace = 8, high = 3.5, hurry = { { 12.3, 0.48 }, { 5.1, 0.3 } },
		body = { axis = 3, root = 4, tip = 18, waves = 1.05, beat = { 1.7, 3.9 }, glide = 0.2 },
		recoil = 0.45, bank = 18, stiff = 1,
		walk = { near = 8.2, stride = 5.8, swing = 25, lift = 17, feet = { { "armL", 0, 4.25, 0.08, 1, 46 }, { "legR", 0.07, 4.05, 0.115, 1, 66 }, { "armR", 0.5, 4.25, 0.08, 1, 46 }, { "legL", 0.57, 4.05, 0.115, 1, 66 } } },
		hold = { { { "armL", "armR" }, 3, 44, -58, 14, 6, 4.3 }, { { "legL", "legR" }, 3, 40, -44, 12, 6, 5.9 }, { { "armL", "armR", "legL", "legR" }, 1, -7, 15, 8, 4, 6.7 } },
		breath = { chain = "jaw", axis = 2, rest = -3, open = 3.5, every = 4.1 },
		look = { turn = 40, dip = 20, quick = 4, shy = 0 },
	},
	-- hangs almost still with a bend in its body, its lamp swinging; then it is somewhere else
	viper = {
		strikes = { "fore", "jaw" },
		pace = 3.6, high = 4, hurry = { { 10.9, 0.3 }, { 3.9, 0.2 } }, rest = { 15, 0.5, 0.7, 0.5, 0.86 },
		body = { axis = 3, root = 3.5, tip = 13, waves = 1.25, beat = { 1, 4.8 }, glide = 0.3 },
		recoil = 0.35, bank = 10, stiff = 1,
		hold = { { two("fin"), 1, 0, 6, 12, 15, 1.15 } },
		breath = { chain = "jaw", axis = 2, rest = -9, open = 5, every = 5.3, also = { { two("gill"), 3, -32, 0.16 }, { { "throat" }, 2, -18, 0.07 } } },
		ripple = { { { "crest0", "crest1", "crest2", "crest3", "crest4" }, 1, 42, 1.5, 0.24, 0 }, { { "keel0", "keel1", "keel2", "keel3", "keel4" }, 1, 42, 1.5, 0.24, 0.22 }, { { "sail", "rayL", "edgeL", "hipL" }, 1, 20, 2.1, 0.17, 0.4 }, { { "rayR", "edgeR", "hipR" }, 1, 20, 2.3, 0.17, 0.75 }, { { "fanU", "fanD" }, 3, 20, 1.5, 0.12, 0.9 } },
		look = { turn = 24, dip = 12, quick = 2.4, shy = 0 },
		loose = { chains = { "lure", "rod" }, soft = 3.4, weight = 2.2, curl = 9, every = 4.4 },
	},
	-- forty tons: one beat in six seconds, a glide of ten; turns on its side to look at a diver; the breath of its throat; threads that follow long after
	whale = {
		strikes = { "back" },
		pace = 6, high = 5.7, air = { 131, 11, 6, 3 }, hurry = { { 23, 0.4 }, { 11.7, 0.26 } },
		body = { axis = 2, root = 4, tip = 9, waves = 0.42, beat = { 4.6, 9 }, glide = 0.18 },
		recoil = 0.35, bank = 12, stiff = 1,
		hold = { { two("fin"), 1, 4, 10, 16, 6, 9.7 }, { two("fin"), 3, 6, -8, 9, 4, 13.1 } },
		breath = { chain = "jaw", axis = 2, rest = 0, open = 3, every = 9 },
		look = { turn = 17, dip = 9, quick = 0.7, shy = 0, lean = 22 },
		loose = { chains = all({ "threadA", "threadB", "threadC", "threadD" }), soft = 1.5, weight = 3.2, curl = 11, every = 7.3 },
	},
	-- swims mantle first in jets: the arms snap together behind it, then open slowly like a hand
	kraken = {
		strikes = { "whipL", "whipR", "arm0", "arm1", "arm2", "arm3", "arm4", "arm5", "arm6", "arm7" },
		pace = 5, high = 5.3, hurry = { { 15.1, 0.25 }, { 6.7, 0.12 } }, rest = { 6.4, 0.06, 0.2, 0.5, 0.8 },
		body = { axis = 2, root = 0.8, tip = 2.4, waves = 0.5, beat = { 3.4, 6 }, glide = 0.5 },
		recoil = 0, bank = 14, stiff = 0.8,
		stroke = { kind = "jet", chains = arms, up = 17, twist = 0, tuck = 0, beat = 3.4, lag = 0.17, bout = 1 },
		hold = {},
		look = { turn = 9, dip = 7, quick = 1.6, shy = 22 },
		loose = { chains = { "whipL", "whipR", table.unpack(arms) }, soft = 2.2, weight = 2, curl = 13, every = 5.1, spread = 1 },
	},
	-- five pairs of oars beat in a wave from the last to the first and never quite stop; the eyes look each its own way; the club lies folded against its chest until it strikes; startled it snaps its tail and is gone, backwards
	caskbreaker = {
		strikes = { "clubL", "clubR" },
		pace = 3.8, high = 2.6, hurry = { { 8.3, 0.52 }, { 3.1, 0.34 } },
		body = { axis = 2, root = 0.8, tip = 3, waves = 0.5, beat = { 1.1, 3.1 }, glide = 0.35 },
		recoil = 0.2, bank = 13, stiff = 1, dart = { back = 13, curl = 15 },
		folded = { clubR = { -40, 20, 150 } }, out = { 1.12, 1.32, 1.9, 3 },
		stroke = { kind = "oars", chains = all({ "oar0", "oar1", "oar2", "oar3", "oar4" }), up = 46, twist = 0, tuck = 12, beat = 0.85, lag = 0, bout = 7, least = 0.5 },
		hold = { { all({ "leg0", "leg1", "leg2" }), 2, 18, -14, 0, 7, 2.3 }, { two("horn"), 3, 0, 0, 7, 7, 2.9 }, { two("club"), 2, 0, 0, 0, 2.5, 3.7 } },
		look = { turn = 20, dip = 12, quick = 6, shy = 15 },
	},
} :: { [string]: Kind }

return Will
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.SeaAnimalLiving', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: moves a sea animal from inside: its tail beats because it wants to go faster, it glides when it has speed, its body lies on the road it swam, limbs and threads follow late, its head turns to what it watches.
-- Dependencies: SeaAnimalWill (temper), SeaAnimalMoves (bones), SeaAnimal (the blow: turns, body). Pure numbers and CFrames, no instances.
-- Public: road(points, closed) -> Road; new(kind, seed, size) -> Life { step(self, road, now, dt, eye?, act?, blow?) -> (CFrame, { { number } }), tow(self, pace?, from?, at?) }; ahead(kind, seed, now) -> studs swum by the shared plan; air(kind, seed, now) -> 0..1 risen to breathe. A road may know the water over it: top(now) -> height of the surface, open = nothing between it and the sky.
--
-- Where an animal is comes from the clock alone, so everybody sees it at the same place. What it does on the way there is worked out:
-- speed and its change say how hard it must push (`drive`), and the push makes the beat.

local here = script.Parent :: any
local Will = require(here:WaitForChild("SeaAnimalWill")) :: any
local Moves = require(here:WaitForChild("SeaAnimalMoves")) :: any

local Living = {}
local TAU = 2 * math.pi
local X, Y, Z = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)
local sin, cos, rad, deg, clamp, floor, exp, abs, min, max = math.sin, math.cos, math.rad, math.deg, math.clamp, math.floor, math.exp, math.abs, math.min, math.max
local EVERY = Will.Every

local function hash(n: number): number
	local v = sin(n * 127.1 + 311.7) * 43758.5453
	return v - floor(v)
end
-- a number that wanders between -1 and 1, about one change a unit of x; never repeats
local function wander(seed: number, x: number): number
	local i = floor(x)
	local f = x - i
	f = f * f * f * (f * (f * 6 - 15) + 10)
	local a, b = hash(seed + i * 1.37), hash(seed + (i + 1) * 1.37)
	return (a + (b - a) * f) * 2 - 1
end
local function soft(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

---------------------------------------------------------------------- the road

export type Road = { top: ((number) -> number)?, open: boolean?, n: number, long: number, closed: boolean, p: { Vector3 }, yaw: { number }, slope: { number } } -- one entry a stud; yaw unwound, in radians, + = to the left

function Living.road(points: { Vector3 }, closed: boolean): Road
	local count = #points
	local function of(i: number): Vector3
		if closed then
			return points[(i - 1) % count + 1]
		end
		return points[clamp(i, 1, count)]
	end
	local fine, far = {}, { 0 }
	for i = 1, if closed then count else count - 1 do
		local a, b, c, d = of(i - 1), of(i), of(i + 1), of(i + 2)
		for k = 0, 15 do
			local u = k / 16
			table.insert(fine, (b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * u * u + (b * 3 - a - c * 3 + d) * u * u * u) * 0.5)
		end
	end
	table.insert(fine, of(if closed then 1 else count))
	for i = 2, #fine do
		far[i] = far[i - 1] + (fine[i] - fine[i - 1]).Magnitude
	end
	local long = far[#far]
	local n = max(8, floor(long + 0.5))
	local road: Road = { n = n, long = long, closed = closed, p = {}, yaw = {}, slope = {} }
	local at = 1
	for i = 0, n do
		local s = long * i / n
		while at < #far - 1 and far[at + 1] < s do
			at += 1
		end
		road.p[i + 1] = fine[at]:Lerp(fine[at + 1], clamp((s - far[at]) / max(far[at + 1] - far[at], 1e-6), 0, 1))
	end
	local last = 0
	for i = 1, n + 1 do
		local a = if i == 1 then (if closed then road.p[n] else road.p[1]) else road.p[i - 1]
		local b = if i == n + 1 then (if closed then road.p[2] else road.p[n + 1]) else road.p[i + 1]
		local way = b - a
		local yaw = math.atan2(-way.Z, way.X)
		if i > 1 then
			yaw += TAU * math.round((last - yaw) / TAU)
		end
		road.yaw[i], last = yaw, yaw
		road.slope[i] = math.atan2(way.Y, math.sqrt(way.X * way.X + way.Z * way.Z))
	end
	return road
end

-- heading and slope s studs along it
local function aim(road: Road, s: number): (number, number)
	local rounds = 0
	if road.closed then
		rounds = floor(s / road.long)
		s -= rounds * road.long
	else
		s = clamp(s, 0, road.long)
	end
	local x = s / road.long * road.n
	local i = min(floor(x), road.n - 1)
	local f = x - i
	local turn = rounds * (road.yaw[road.n + 1] - road.yaw[1])
	return road.yaw[i + 1] + (road.yaw[i + 2] - road.yaw[i + 1]) * f + turn, road.slope[i + 1] + (road.slope[i + 2] - road.slope[i + 1]) * f
end

local function spot(road: Road, s: number): Vector3
	local over = 0
	if road.closed then
		s %= road.long
	else
		over = s - clamp(s, 0, road.long)
		s -= over
	end
	local x = s / road.long * road.n
	local i = min(floor(x), road.n - 1)
	local p = road.p[i + 1]:Lerp(road.p[i + 2], x - i)
	return if over == 0 then p else p + (road.p[if over > 0 then road.n + 1 else 2] - road.p[if over > 0 then road.n else 1]).Unit * over
end

---------------------------------------------------------------------- the animal

-- studs swum since the clock began, the speed now, and how it changes
local function plan(kind: any, seed: number, now: number): (number, number, number)
	local s, v, a = kind.pace * now, kind.pace, 0
	for i, h in kind.hurry do
		local w = TAU / h[1]
		local x = w * now + seed * (1.7 + i)
		s -= kind.pace * h[2] / w * cos(x)
		v += kind.pace * h[2] * sin(x)
		a += kind.pace * h[2] * w * cos(x)
	end
	local r = kind.rest
	if r then -- the same way in the same time, but in starts: u runs from 0 to 1 while it goes
		local long, share = r[1], r[5]
		local x = now / long + hash(seed + 7)
		local n = floor(x)
		local still = r[2] + (r[3] - r[2]) * hash(n * 1.31 + seed)
		local gone, vel, acc = 0, 0, 0
		local u = (x - n - still) / (1 - still)
		if u > 0 then
			local k = r[4]
			local y = u ^ k
			local dy = k * y / u
			local d1 = 30 * y * y * (1 - y) * (1 - y)
			gone = y * y * y * (y * (y * 6 - 15) + 10)
			vel = d1 * dy
			acc = 60 * y * (1 - y) * (1 - 2 * y) * dy * dy + d1 * dy * (k - 1) / u
		end
		local own, rate = kind.pace * share, 1 / (long * (1 - still))
		s = s * (1 - share) + own * long * (n + gone - hash(seed + 7))
		v = v * (1 - share) + own * long * vel * rate
		a = a * (1 - share) + own * long * acc * rate * rate
	end
	return s, v, a
end

function Living.ahead(name: string, seed: number, now: number): number
	return (plan(Will.Kinds[name], seed, now))
end

type Spring = { x: number, v: number }
local function pull(q: Spring, to: number, w: number, z: number, dt: number): number
	q.v += dt * (w * w * (to - q.x) - 2 * z * w * q.v)
	q.x += dt * q.v
	return q.x
end

local Life = {}
Life.__index = Life

function Living.new(name: string, seed: number, size: number?): any
	local data = Moves[name]
	local self = setmetatable({
		name = name, kind = Will.Kinds[name], data = data, seed = seed, size = size or 1, reach = data.long * 0.35 * (size or 1),
		phase = hash(seed) * TAU, row = 0, rowing = 0, drive = 0.5, slide = 0, last = nil :: number?,
		look = { { x = 0, v = 0 }, { x = 0, v = 0 } }, neck = { { x = 0, v = 0 }, { x = 0, v = 0 } }, fright = -100, flee = { x = 0, v = 0 }, near = math.huge, lean = { x = 0, v = 0 },
		struck = {} :: { [string]: boolean }, push = 0, ground = nil :: number?, tall = nil :: number?, steps = 0, gait = 0, fins = 0, twitch = 0, twitchAt = 0, sides = {}, loose = {} :: { [number]: { Spring } }, limb = {} :: { [string]: Spring },
		back = name == "kraken", -- mantle first
		out = {} :: { { number } }, far = {} :: { [string]: { number } },
	}, Life)
	for i = 1, #data.names do
		self.out[i] = { 0, 0, 0 }
	end
	-- the chains that strike, and all that carry them: they stand in a blow as the server knows them
	self.struck = {}
	local carries: { [number]: boolean } = {}
	for _, chain in self.kind.strikes do
		local bone = data.chains[chain][1] + data.chains[chain][2] - 1
		while bone > 0 do
			carries[bone] = true
			bone = data.parent[bone]
		end
	end
	for chain, span in data.chains do
		for k = 0, span[2] - 1 do
			self.struck[chain] = self.struck[chain] or carries[span[1] + k] == true
		end
	end
	-- how far each bone of the trunk lies from the root, in studs
	for _, chain in { "fore", "back" } do
		local span, far = data.chains[chain], {}
		for k = 0, span[2] - 1 do
			far[k + 1] = (data.joints[span[1] + k] * self.size).Magnitude
		end
		self.far[chain] = far
	end
	return self
end

-- On film it keeps another pace, and is at `from` studs of its road at second `at`. Without numbers: its own way again.
function Life.tow(self: any, pace: number?, from: number?, at: number?)
	self.towed = if pace and from and at then { share = pace / self.kind.pace, from = from, zero = (plan(self.kind, self.seed, at)) } else nil
end

function Life.get(self: any, key: string): number
	local q = self.limb[key]
	return if q then q.x else 0
end

function Life.limbOf(self: any, key: string, to: number, w: number, z: number, dt: number): number
	local q = self.limb[key]
	if not q then
		q = { x = to, v = 0 }
		self.limb[key] = q
	end
	return pull(q, to, w, z, dt)
end

-- How far it has come up to breathe: 0 on its road, 1 with its back out of the water. By the clock, the same for everybody.
function Living.air(name: string, seed: number, now: number): number
	local a = Will.Kinds[name].air
	if not a then
		return 0
	end
	local t = (now + hash(seed * 1.7) * a[1]) % a[1]
	return if t < a[2] then soft(t / a[2]) elseif t < a[2] + a[3] then 1 else 1 - soft((t - a[2] - a[3]) / a[2])
end

-- The height of its middle at s studs of the road: never out of the water when the tide falls, except to breathe.
function Life.height(self: any, road: Road, s: number, now: number): number
	local y, top = spot(road, s).Y, (road.top :: any)(now)
	local kind = self.kind
	local most = top - kind.high * self.size - EVERY.Under
	local low = if y < most - 15 then y else most - 3 * math.log(1 + exp((most - y) / 3))
	local up = if road.open then Living.air(self.name, self.seed, now) else 0
	return if up > 0 then low + (top - (kind.high - kind.air[4]) * self.size - low) * up else low
end

-- One small step of time. Everything that has weight is pulled here.
function Life.feel(self: any, road: Road, now: number, dt: number, eye: Vector3?, calm: number)
	local kind = self.kind
	local s, v, a = plan(kind, self.seed, now)
	-- it pushes against the water and for the speed it still wants; while it slows it does nothing
	local need = clamp((a / kind.pace * 1.5 + (v / kind.pace) ^ 2 * 0.55) * 0.9, 0, 1)
	local fear = clamp(1 - (now - self.fright) / (EVERY.Start * 3), 0, 1)
	need = max(need, fear)
	self.drive += (need - self.drive) * (1 - exp(-dt * (if need > self.drive then 3.2 else 1.5)))
	local beat = kind.body.beat
	local long = beat[2] + (beat[1] - beat[2]) * self.drive
	self.phase += dt * TAU / long * (1 + 0.14 * wander(self.seed + 3, now / (long * 1.3)))
	local away = if kind.dart then -kind.dart.back else EVERY.Flee
	pull(self.flee, if now - self.fright < EVERY.Start then away * self.size else 0, if now - self.fright < EVERY.Start then 5 else 0.7, 1, dt)
	local tow = self.towed
	if tow then
		s = tow.from + (s - tow.zero) * tow.share
	end
	self.at, self.speed = s + self.flee.x, v
	self.alive = if kind.rest then clamp(0.12 + v / kind.pace, 0, 1) else 1 -- lying still it only breathes
	-- strokes of the limbs come in rows; a new row begins when it needs speed, and every stroke begun is finished
	local st = kind.stroke
	if st and st.least then -- these never stop
		self.row += dt / (st.beat * (1.5 - 0.6 * self.drive))
		self.slide += ((1 - self.drive) - self.slide) * (1 - exp(-dt * 2.4))
	elseif st then
		if self.rowing > 0 or need > 0.52 then
			if self.rowing <= 0 then
				self.rowing = st.bout + floor(hash(self.seed + floor(now)) * 2)
			end
			local before = floor(self.row)
			self.row += dt / (st.beat * (1.25 - 0.35 * self.drive))
			if floor(self.row) > before then
				self.rowing -= 1
				if self.rowing <= 0 then
					if need > 0.52 then self.rowing = 1 else self.row = floor(self.row) end
				end
			end
		end
		self.slide += ((if self.rowing > 0 then 0 else 1) - self.slide) * (1 - exp(-dt * 2.4))
	else
		self.slide += ((1 - self.drive) - self.slide) * (1 - exp(-dt * 1.6))
	end
	-- what it watches
	local yaw = aim(road, self.at)
	local here_ = spot(road, self.at)
	local turn, dip = wander(self.seed + 11, now / 3.3) * 0.45, wander(self.seed + 17, now / 4.1) * 0.4
	local watched = false
	if eye then
		local to = eye - here_
		local away = to.Magnitude
		if away < EVERY.See and away > 1 then
			local h = math.atan2(-to.Z, to.X) - yaw - (if self.back then math.pi else 0)
			h = (h + math.pi) % TAU - math.pi
			if abs(h) < 1.9 and wander(self.seed + 23, now / 5.7) > -0.45 then -- it looks, looks away, looks again
				turn, dip, watched = clamp(h / rad(kind.look.turn * 1.6), -1, 1), clamp(-math.asin(clamp(to.Y / away, -1, 1)) / 0.9, -1, 1), true
			end
		end
		if kind.look.shy > 0 and away < kind.look.shy + self.reach and away < self.near - dt * 5 and now - self.fright > 6 and (self.due or math.huge) > EVERY.Steady then
			self.fright = now
		end
		self.near = away
	end
	local q = kind.look.quick * (if watched then 1.35 else 1)
	pull(self.look[1], turn * kind.look.turn * calm, q * 1.6, 0.75, dt)
	pull(self.look[2], dip * kind.look.dip * calm, q * 1.6, 0.75, dt)
	pull(self.neck[1], self.look[1].x, q, 0.85, dt)
	pull(self.neck[2], self.look[2].x, q, 0.85, dt)
	local ahead = aim(road, self.at + 5 * self.size)
	local behind = aim(road, self.at - 5 * self.size)
	local bend = clamp((ahead - behind) / 0.55, -1, 1) -- + = to the left
	self.bend = bend
	if kind.whip then -- a moment before a bend the tail swings out on its far side
		local next = clamp((aim(road, self.at + 20 * self.size) - aim(road, self.at + 9 * self.size)) / 0.6, -1, 1)
		self.coming = next
	end
	local seen = if watched and kind.look.lean then kind.look.lean * (if turn > 0 then 1 else -1) else 0
	pull(self.lean, seen - bend * kind.bank * clamp(v / kind.pace, 0.4, 1.3) + 0.25 * kind.bank * wander(self.seed + 29, now / 6), 1.9, 0.8, dt)
	if now > self.twitchAt then
		self.twitchAt = now + EVERY.Twitch[1] + (EVERY.Twitch[2] - EVERY.Twitch[1]) * hash(self.seed + now)
		self.twitch, self.twitchSide = now, if hash(now * 1.3) > 0.5 then "L" else "R"
	end
end

-- The bones and the place of the body. act = seconds into a blow: its own turns come on top, and the rest of the animal goes quiet.
function Life.step(self: any, road: Road, now: number, dt: number, eye: Vector3?, act: number?, blow: any?): (CFrame, { { number } })
	local kind, data, out = self.kind, self.data, self.out
	local quiet = if act then min(soft(act / 0.5), soft((3.4 - act) / 0.9)) else 0
	local calm, free = 1 - EVERY.Blow.Quiet * quiet, 1 - EVERY.Blow.Free * quiet -- of the limb that strikes; of all the rest, which goes on swimming
	-- how hard the blow throws the body forward, in lengths a second: the fins fold back and the threads trail
	self.push = if act and blow then clamp((blow.body(self.name, act + 0.03).X - blow.body(self.name, act - 0.03).X) / 0.06 / data.long, -0.5, 1) else 0
	if not self.last or now - self.last > 1.5 or now < self.last then
		self.last = now - 1.2 -- seen for the first time: a second lived unseen, so that nothing starts from rest
		dt = 1.2
	end
	dt = min(now - (self.last :: number), 1.5)
	local steps = max(1, math.ceil(dt * EVERY.Steps - 0.01))
	for i = 1, steps do
		local h = dt / steps
		local t = (self.last :: number) + h * i
		self:feel(road, t, h, eye, calm)
		self:hang(t, h, calm, free)
	end
	self.last = now
	for i = 1, #out do
		local o = out[i]
		o[1], o[2], o[3] = 0, 0, 0
	end
	local s, size = self.at, self.size
	local yaw, slope = aim(road, s)
	local head, tail = self.far.fore, self.far.back
	local lead = if self.back then -1 else 1 -- which way the nose points along the road

	-- the trunk lies on the road
	local function lie(chain: string, far: { number }, way: number)
		local first, n = data.chains[chain][1], data.chains[chain][2]
		local y0, s0 = yaw, slope
		for k = 1, n do
			local y1, s1 = aim(road, s + way * (far[k] + (far[k + 1] or far[k] * 1.25 + 1)) / 2)
			local b = out[first + k - 1]
			b[3] += deg(y1 - y0) * kind.stiff
			b[2] -= deg(s1 - s0) * kind.stiff * lead
			y0, s0 = y1, s1
		end
	end
	lie("back", tail, -lead)
	lie("fore", head, lead)

	-- the wave that drives it: born behind the head, grows to the tail
	local body = kind.body
	local first, n = data.chains.back[1], data.chains.back[2]
	local effort = (body.glide + (1 - body.glide) * self.drive) * self.alive
	local strength = effort * (0.05 + 0.95 * calm)
	local tailed = if self.struck.back then strength else effort * (0.05 + 0.95 * free)
	for k = 0, n - 1 do
		local u = k / max(1, n - 1)
		local w = self.phase - TAU * body.waves * u
		out[first + k][body.axis] += (body.root + (body.tip - body.root) * u * (0.45 + 0.55 * u)) * tailed * (sin(w) + 0.16 * sin(2 * w + 0.6))
	end
	local steer, whip = (kind.steer or 0) * self.bend, if kind.whip then self:get("whip") else 0
	local curl = if kind.dart then kind.dart.curl * self:get("curl") else 0
	if steer ~= 0 or whip ~= 0 or curl ~= 0 then
		for k = 0, n - 1 do
			local u = k / max(1, n - 1)
			out[first + k][3] += -steer * max(0, u - 0.5) * 2 + whip * u
			out[first + k][2] += curl
		end
	end
	if kind.folded then
		local o = kind.out
		local held = if act then 1 - min(clamp((act - o[1]) / (o[2] - o[1]), 0, 1) ^ 2, 1 - soft((act - o[3]) / (o[4] - o[3]))) else 1
		for name, by in kind.folded do
			for k, degrees in by do
				out[data.chains[name][1] + k - 1][2] += degrees * held
			end
		end
	end
	local f0, fn = data.chains.fore[1], data.chains.fore[2]
	for k = 0, fn - 1 do -- the head holds against it, and turns to what it watches: the last bones first, the neck after
		local u = (k + 1) / fn
		out[f0 + k][body.axis] += body.tip * 0.3 * kind.recoil * strength * sin(self.phase + 2.4 - 0.5 * k)
		out[f0 + k][3] += (self.neck[1].x * (1 - u) + self.look[1].x * u) / fn * 1.1
		out[f0 + k][2] += (self.neck[2].x * (1 - u) + self.look[2].x * u) / fn * 1.1
	end

	-- it walks: the spine bends towards the front foot that stands, the shoulder sinks on it, the tail swings the other way
	local sag, sink = 0, 0
	if kind.walk and self.gait > 0.01 then
		local g = self.gait
		local b0, bn = data.chains.back[1], data.chains.back[2]
		for k = 0, fn - 1 do
			out[f0 + k][3] += g * (if k < fn / 2 then 6 else -5) * cos(TAU * (self.steps - 0.55 - 0.03 * k))
		end
		for k = 0, bn - 1 do
			out[b0 + k][3] -= g * 5.5 * cos(TAU * (self.steps - 0.55 - 0.05 * k))
		end
		sag = -3.5 * g * cos(TAU * (self.steps - 0.55))
		sink = 0.16 * g * size * (1 + cos(2 * TAU * (self.steps - 0.22)))
	end

	-- limbs
	for name, span in data.chains do
		local q = self.sides[name]
		if q then
			for k = 1, span[2] do
				local b, r = out[span[1] + k - 1], q[k]
				b[1] += r[1]
				b[2] += r[2]
				b[3] += r[3]
			end
		end
	end
	if data.fold then
		for chain, held in data.fold do
			for k, degrees in held do
				out[data.chains[chain][1] + k - 1][2] += degrees
			end
		end
	end

	local heave = body.tip * 0.022 * strength * size
	local at = spot(road, s)
	if road.top then
		local y = self:height(road, s, now)
		if abs(y - at.Y) > 0.02 then
			local v = max(self.speed, 2)
			slope = math.atan((self:height(road, s + v * 0.5, now + 0.5) - y) / (v * 0.5))
			slope = clamp(slope, -0.7, 0.7)
			at = Vector3.new(at.X, y, at.Z)
		end
	end
	at -= Vector3.new(0, sink, 0)
	self.tall = at.Y
	local where = CFrame.new(at)
		* CFrame.fromAxisAngle(Y, yaw + (if self.back then math.pi else 0))
		* CFrame.fromAxisAngle(-Z, -slope * lead)
		* CFrame.fromAxisAngle(X, rad(self.lean.x * lead * calm + sag))
	if body.axis == 3 then
		where *= CFrame.new(0, 0, heave * sin(self.phase + 1.2)) * CFrame.fromAxisAngle(Y, rad(body.tip * 0.16 * strength * sin(self.phase + 2.9)))
	else
		where *= CFrame.new(0, heave * 1.6 * sin(self.phase + 1.2), 0) * CFrame.fromAxisAngle(-Z, rad(body.tip * 0.2 * strength * sin(self.phase + 2.9)))
	end
	if act and blow then
		blow.blow(self.name, act, out)
		local thrown = blow.body(self.name, act)
		where *= CFrame.new(thrown.Position * size) * thrown.Rotation
	end
	return where, out
end

-- Limbs, threads, breath: each bone is pulled to where the one before it was a moment ago, so a stroke runs out to the tip and the tip comes last.
function Life.hang(self: any, now: number, dt: number, calm: number, free: number)
	local kind, chains = self.kind, self.data.chains
	local function ease(name: string): number
		return if self.struck[name] then calm else free
	end
	local function hung(name: string, least: number): number -- what sways by itself keeps a share in a blow, but not on a limb that strikes
		return if self.struck[name] then calm else least + (1 - least) * free
	end
	local function bone(name: string, k: number): { number }
		local q = self.sides[name]
		if not q then
			q = {}
			for i = 1, chains[name][2] do
				q[i] = { 0, 0, 0 }
			end
			self.sides[name] = q
		end
		return q[k]
	end
	for name, q in self.sides do
		for _, b in q do
			b[1], b[2], b[3] = 0, 0, 0
		end
	end
	for i, h in kind.hold do
		local axis, rest, glide, bend, sway, every = h[2], h[3], h[4], h[5], h[6], h[7]
		for c, name in h[1] do
			local side = if name:sub(-1) == "R" then -1 else 1
			local own = wander(self.seed + i * 5 + c * 3, now / every * 2)
			local flick = if self.twitchSide == name:sub(-1) and now - self.twitch < 0.45 then 9 * sin(math.pi * (now - self.twitch) / 0.45) else 0
			local to = (rest + glide * self.slide + bend * self.bend * side * (if axis == 1 then 1 else -1) + sway * own) * hung(name, 0.35) + flick
			if not self.struck[name] then
				to += glide * EVERY.Blow.Brace * self.push
			end
			for k = 1, chains[name][2] do
				local x = self:limbOf(name .. axis .. i .. k, to, 5.5 - k, 0.62, dt)
				bone(name, k)[axis] += x * (if k == 1 then 1 else 0.55)
				to = x
			end
		end
	end
	if kind.whip then
		local due = self.coming or 0
		self:limbOf("whip", if abs(due) > 0.45 and abs(self.bend) < 0.6 then -kind.whip * due else 0, 5, 0.45, dt)
	end
	if kind.dart then
		local f = now - self.fright
		self:limbOf("curl", if f < 0.16 then 1 elseif f < 0.3 then -0.3 elseif f < 0.46 then 0.8 else 0, 24, 0.7, dt)
	end
	local walk = kind.walk
	if walk then -- near the ground its legs come down and step: a foot that stands goes back as fast as the ground does, one that is lifted swings to the front
		local over = if self.ground and self.tall then (self.tall - self.ground) / self.size else math.huge
		local share = self:limbOf("walk", if over < walk.near then soft((walk.near - over) / 1.6) else 0, 3, 1, dt) * free
		self.gait = share
		local tilt = -(self.lean.x - 3.5 * share * cos(TAU * (self.steps - 0.55))) * 0.11 -- leaning, one side reaches further down than the other
		self.steps += self.speed * dt / (walk.stride * self.size) * 0.6
		if share > 0.01 then
			for _, foot in walk.feet do
				local u = (self.steps + foot[2]) % 1
				local stands = u < 0.6
				local lifted = if stands then 0 else walk.lift * sin(math.pi * (u - 0.6) / 0.4)
				local along = if stands then 1 - 2 * u / 0.6 else -cos(math.pi * (u - 0.6) / 0.4)
				local down = self:limbOf(foot[1] .. "down", clamp((foot[3] - over + tilt * (if foot[1]:sub(4) == "L" then 1 else -1)) / foot[4], -55, 12) + lifted, 13, 0.9, dt)
				-- the foot stays where it stands while the spine turns over it
				local held = (if foot[1]:sub(1, 3) == "arm" then -6 else 5.5) * cos(TAU * (self.steps - 0.55)) * (if foot[1]:sub(4) == "L" then 1 else -1)
				for k = 1, chains[foot[1]][2] do
					local b = bone(foot[1], k)
					b[1] *= 1 - share
					b[2] += share * (if k == 1 then down elseif k == 2 then -0.5 * lifted else -0.5 * lifted - (if stands then 20 * soft((u - 0.5) / 0.1) else 20 - 34 * soft((u - 0.6) / 0.32) + 14 * soft((u - 0.9) / 0.1))) -- the toes leave last and touch first
					b[3] += ((if k == 1 then held - foot[6] - walk.swing * foot[5] * along else 0) - b[3]) * share
				end
			end
		end
	end
	local st = kind.stroke
	if st then
		local low = st.low or 0
		for c, name in st.chains do
			local nbones = chains[name][2]
			local side = if name:sub(-1) == "R" then 1 else 0
			local going = max(st.least or 0, 1 - self.slide) * ease(name)
			for k = 1, nbones do
				local late = st.lag * (k - 1) / st.beat + (if side == 1 then 0.018 else 0)
				if st.kind == "oars" then
					local pair = tonumber(name:sub(4, 4)) or 0
					late += (4 - pair) * 0.15 + 0.07 * wander(self.seed + 60 + pair, now / 1.7) + 0.1 * self.bend * (if side == 1 then 1 else -1) -- from the last pair to the first, never quite in time; in a bend the two sides part
				elseif st.kind == "jet" then
					late += 0.035 * hash(c * 3.1)
				end
				local u = (self.row - late) % 1
				-- down in the first 40 parts of a hundred, back in the other 60
				local w = if u < 0.4 then cos(math.pi * u / 0.4) else -cos(math.pi * (u - 0.4) / 0.6)
				local b = bone(name, k)
				if st.kind == "wing" then
					local share = 0.55 + 0.45 * (k - 1) / max(1, nbones - 1)
					local tips = -st.tuck * (if k > 1 then 1 else -0.4)
					b[1] += self:limbOf(name .. "s" .. k, (st.up * share * w) * going + tips * (1 - going) * (1 + 0.5 * self.bend * (1 - 2 * side)) + 1.5 * wander(self.seed + k, now / 2.7), 9, 0.7, dt)
					b[2] += self:limbOf(name .. "t" .. k, -st.twist * cos(math.pi * 2 * (u - 0.2)) * going, 8, 0.7, dt)
				elseif st.kind == "row" then
					b[1] += self:limbOf(name .. "s" .. k, ((st.up * w - low) * (if k == 1 then 1 else 0.5)) * going - 9 * (1 - going) + 5 * self.bend * (1 - 2 * side), 11 - 2 * k, 0.66, dt)
					b[3] += self:limbOf(name .. "y" .. k, (10 - 20 * sin(TAU * (u - 0.05))) * going * (if k == 1 then 1 else 0.5) + st.tuck * (1 - going) * (if k == 1 then 1 else 0.25), 9 - 2 * k, 0.8, dt)
					b[2] += self:limbOf(name .. "t" .. k, st.twist * (if u < 0.4 then 1 else -0.6) * going, 9, 0.8, dt)
				elseif st.kind == "oars" then
					b[2] += self:limbOf(name .. "s" .. k, st.up * (0.86 + 0.24 * wander(self.seed + 70 + c, now / 2.3)) * w * going + st.tuck * (1 - going), 26, 0.75, dt)
				else -- jet: shut in a third of the time, open in the rest; at rest half open
					local shut = if u < 0.3 then soft(u / 0.3) else 1 - soft((u - 0.3) / 0.7)
					local share = if k <= 3 then 1 else 0.55
					b[2] += self:limbOf(name .. "s" .. k, (st.up * (0.45 - 1.15 * shut)) * share * going + st.up * 0.28 * share * (1 - going), 5.5, 0.75, dt)
				end
			end
		end
	end
	local loose = kind.loose
	if loose then
		for c, name in loose.chains do
			local side = if name:sub(-1) == "R" then -1 else 1
			local own = self.seed + c * 7.7
			local quick = 0.8 + 0.5 * hash(own)
			local curl = loose.curl * (0.7 + 0.6 * hash(own + 1))
			-- pulled by the bend, the lean and the change of speed of the body it hangs on
			local dy = curl * wander(own, now / loose.every * 2 * quick) - 9 * self.bend * side
			local dp = curl * wander(own + 40, now / loose.every * 2.3 * quick) + 6 * (self.drive - 0.5) - loose.curl * self.push
			for k = 1, chains[name][2] do
				local w = loose.soft * 2 * (1 - 0.07 * k)
				dy = self:limbOf(name .. "ly" .. k, dy, w, 0.5, dt)
				dp = self:limbOf(name .. "lp" .. k, dp, w, 0.5, dt)
				local b = bone(name, k)
				local share = 0.6 + 0.16 * k
				b[3] += dy * share * hung(name, 0.4)
				b[2] += dp * share * hung(name, 0.4)
			end
		end
	end
	if kind.ripple then -- a wave runs along the rays, quicker when it swims, never quite the same height
		self.fins += dt * (0.7 + 0.7 * self.drive)
		for i, r in kind.ripple do
			for k, name in r[1] do
				local high = r[3] * (0.72 + 0.28 * wander(self.seed + 80 + i + 0.35 * k, now / 2.9)) * (0.3 + 0.7 * free)
				bone(name, 1)[r[2]] += high * sin(TAU * (self.fins / r[4] - r[5] * (k - 1) + r[6]))
			end
		end
	end
	local br = kind.breath
	if br then
		local every = br.every * (1.15 - 0.45 * self.drive)
		self.air = (self.air or self.seed) + dt / every * (1 + 0.25 * wander(self.seed + 51, now / 7))
		local u = self.air % 1
		local function drawn(v: number): number
			return if v < 0.35 then soft(v / 0.35) else 1 - soft((v - 0.35) / 0.5)
		end
		local open = drawn(u)
		bone(br.chain, 1)[br.axis] += br.rest + br.open * open * ease(br.chain)
		for _, more in br.also or {} do
			for _, name in more[1] do
				bone(name, 1)[more[2]] += more[3] * drawn((u - more[4]) % 1) * (0.75 + 0.35 * self.drive) * ease(name)
			end
		end
	end
	if self.name == "caskbreaker" then -- each eye on its own stalk: they jump, and rest
		for c, name in { "eyeL", "eyeR" } do
			local n = floor(now / (0.9 + 0.5 * c) + hash(self.seed + c))
			local b = bone(name, 1)
			b[3] += self:limbOf(name .. "y", 30 * (hash(n * 3.3 + c * 17) - 0.5) * 1.7, 15, 0.7, dt)
			b[1] += self:limbOf(name .. "r", 22 * (hash(n * 5.1 + c * 29) - 0.5) * 1.5, 13, 0.7, dt)
		end
	end
end

return Living
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.SeaAnimalBlows', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: when the sea animals of a place strike, with what, and whom it touches: an unseen hitbox along the very limb that is seen, on only while it lands. The same clock for everybody.
-- Dependencies: Sea (the tide), DivePlaces, SeaAnimal, SeaAnimalLiving. No instances; the server asks `touch`, the client `seed` and `act`.
-- Public: Kinds, seed(place, i), act(i, seed, now, kind?) -> seconds into its blow (negative: until the next; none while it comes up to breathe), road(place, i), touch(place, i, from, to, bodies) -> { index of whoever was struck }.

local here = script.Parent :: any
local Sea = require(game:GetService("ReplicatedStorage"):WaitForChild("Sea")) :: any
local Places = require(here:WaitForChild("DivePlaces")) :: any
local SeaAnimal = require(here:WaitForChild("SeaAnimal")) :: any
local Living = require(here:WaitForChild("SeaAnimalLiving")) :: any

local Blows = {}

Blows.Every = { 38, 64 } -- seconds between two blows of one animal
Blows.Body = { Half = 1.7, Wide = 0.75 } -- a swimmer: half the line from hips to head, half their width; a hand's breadth of room for lag
Blows.Looks = 1 / 120 -- seconds between two looks inside one blow: a tail is quick

local v = Vector3.new
-- from, to = the seconds in which it lands; line = the chains that strike and the points past their last joint; wide = half as thick as it looks; harm = share of full health
Blows.Kinds = {
	cobbleshark = { from = 1.08, to = 1.34, line = { fore = { v(2.4, 0, 3.4), v(2.4, 0, -3.4) } }, wide = 1.7, harm = 0.24, wound = "bite" },
	seal = { from = 1.1, to = 1.4, line = { fore = { v(3.4, -0.3, 0) }, jaw = { v(3.3, -0.9, 0) } }, wide = 1.5, harm = 0.12, wound = "bite" },
	ray = { from = 1.24, to = 1.5, line = { back = { v(-5.5, -1, 0.7) } }, wide = 0.7, harm = 0.16, wound = "pierce" },
	thresher = { from = 1.24, to = 1.68, line = { back = { v(-3.5, 1.2, 2) } }, wide = 1, harm = 0.2, wound = "cut" },
	saltdrake = { from = 1.12, to = 1.44, line = { fore = { v(3.2, -0.2, 0) }, jaw = { v(3.2, -0.3, 0) } }, wide = 1.7, harm = 0.2, wound = "bite" },
	viper = { from = 1.16, to = 1.5, line = { fore = { v(5, 0, 0) }, jaw = { v(5.6, -1.5, 0) } }, wide = 1.5, harm = 0.24, wound = "bite" },
	whale = { from = 2.25, to = 2.95, line = { back = { v(-2.5, 0.5, 9.5), v(-2.5, 0.5, -9.5) } }, wide = 1.9, harm = 0.22, wound = "blunt" },
	caskbreaker = { from = 1.1, to = 1.38, line = { clubL = { v(0.1, 1.9, 0.1) }, clubR = { v(5, -1.3, -0.2) } }, wide = 1.3, harm = 0.3, wound = "blunt" },
	kraken = { from = 1.24, to = 1.6, line = { whipL = { v(4.2, -1.6, -0.3) }, whipR = { v(4.2, -1.6, -0.7) }, arm0 = {}, arm1 = {}, arm2 = {}, arm3 = {}, arm4 = {}, arm5 = {}, arm6 = {}, arm7 = {} }, wide = 0.9, harm = 0.18, wound = "blunt" },
} :: { [string]: any }

function Blows.seed(place: any, i: number): number
	return i * 7.3 + place.id:byte() * 1.9
end

function Blows.act(i: number, seed: number, now: number, kind: string?): number
	local v = math.sin(i * 12.9898 + seed * 78.233) * 43758.5453
	local again = Blows.Every[1] + (Blows.Every[2] - Blows.Every[1]) * (v - math.floor(v))
	local t = (now + seed * 11) % again
	t = if t > again / 2 then t - again else t
	if kind and t > 0 and t < 6 and Living.air(kind, seed, now - t) + Living.air(kind, seed, now - t + 5) > 0 then
		return -again / 2
	end
	return t
end

local roads: { [any]: any } = {} -- by the place's own record of the animal: one for each that somebody ever came near
function Blows.road(place: any, i: number): any
	local data = place.animals[i]
	local road = roads[data]
	if not road then
		local points = {}
		for k, p in data.road do
			points[k] = place.cf * p
		end
		road = Living.road(points, true)
		road.open = place.open
		road.top = function(now: number): number
			return Sea.level(place.x, place.z, now)
		end
		roads[data] = road
	end
	return road
end

-- how far two short lines are apart
local function apart(a: Vector3, b: Vector3, c: Vector3, d: Vector3): number
	local u, v, w = b - a, d - c, a - c
	local uu, uv, vv, uw, vw = u:Dot(u), u:Dot(v), v:Dot(v), u:Dot(w), v:Dot(w)
	local den = uu * vv - uv * uv
	local s = if den > 1e-6 then math.clamp((uv * vw - vv * uw) / den, 0, 1) else 0
	local t = if vv > 1e-6 then math.clamp((uv * s + vw) / vv, 0, 1) else 0
	s = if uu > 1e-6 then math.clamp((uv * t - uw) / uu, 0, 1) else 0
	return (w + u * s - v * t).Magnitude
end

-- Who was touched between two moments? bodies = { { at = middle, up = way from hips to head } }. nil while it is not landing.
function Blows.touch(place: any, i: number, from: number, to: number, bodies: { { at: Vector3, up: Vector3 } }): { number }?
	local data = place.animals[i]
	local hit, seed = Blows.Kinds[data.kind], Blows.seed(place, i)
	local last = Blows.act(i, seed, to, data.kind)
	local first = last - (to - from)
	if last < hit.from or first > hit.to then
		return nil
	end
	local road = Blows.road(place, i)
	local life = Living.new(data.kind, seed, data.size)
	local struck: { [number]: boolean } = {}
	local body, out = Blows.Body, {}
	for act = math.max(first, hit.from), math.min(last, hit.to) + 1e-6, Blows.Looks do
		local where, turns = life:step(road, to - (last - act), 0, nil, act, SeaAnimal)
		for _, line in SeaAnimal.points(data.kind, turns, hit.line) do
			for k = math.max(2, #line - 5), #line do -- its striking end, not the trunk it grows from
				local a, b = where * (line[k - 1] * data.size), where * (line[k] * data.size)
				for n, one in bodies do
					if not struck[n] and apart(a, b, one.at - one.up * body.Half, one.at + one.up * body.Half) < hit.wide * data.size + body.Wide then
						struck[n] = true
						table.insert(out, n)
					end
				end
			end
		end
	end
	return out
end

return Blows
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.SeaAnimalWater', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the water answers a sea animal near the eye: a wall of sand where it launches, swarms of small air, swirls that roll off tail and fins, the punch's ring, the kraken's dark cloud, lures that light the specks, eyes that give the lamp back, spout and rings where a back breaks the surface.
-- Dependencies: SeaAnimal (where its bones are), SeaAnimalBlows (when which limb strikes), SeaAnimalLiving (when it breathes), Sea, ElysiumTheme.Dive, QualityService. Client only.
-- Public: new(kind, size, parent) -> w; w:step(life, where, turns, now, act, seed, open, ground, tone, lit, eye); w:destroy(); Kinds, Near, Most (animals at once by quality level).
--
-- Everything follows from what the body does this moment (its push, its blow, how near the ground it is); nothing here decides anything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local SeaAnimal = require(here:WaitForChild("SeaAnimal")) :: any
local Blows = require(here:WaitForChild("SeaAnimalBlows")) :: any
local Living = require(here:WaitForChild("SeaAnimalLiving")) :: any
local Will = require(here:WaitForChild("SeaAnimalWill")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local Water = {}
local v = Vector3.new
local SOFT = "rbxasset://textures/particles/smoke_main.dds"

-- painted pictures take the soft drop's place once they are uploaded: one air bubble, one swirl of turned water, one ring. Their ids stand as attributes of the same names on ReplicatedStorage.SeaAnimals (studio_pictures.lua writes them)
Water.Bubble, Water.Swirl, Water.Ring = SOFT, SOFT, SOFT
Water.Near, Water.Gone = 120, 140 -- studs from the eye at which the water round an animal is drawn; at which that ends
Water.Most = { [0] = 1, 2, 4, 6 }
local LOOK = {
	Share = { [0] = 0.35, 0.6, 1, 1.3 }, -- of every number of specks and puffs
	Wake = 26, WakeFrom = 0.3, -- specks a second behind a full push; from which push on
	Silt = 15, SiltUp = 11, -- puffs a second over the ground; studs over it at which a passing body still stirs it (times its size)
	Lead = 0.24, -- seconds before its limb lands at which the body launches: there the ground bursts up
	Wall = 15, Grit = 30, -- puffs at each of three points under the body, and grains and torn weed, thrown up by a launch on the ground
	Lift = 15, -- studs over the ground at which a launch still tears it up (times its size)
	Bead = 120, Big = 7, Froth = 20, -- of a blow with burst = 1: small silver air, large bubbles, pale torn water
	Roll = 2.4, -- studs a tip sweeps sideways (times its size) for each swirl that rolls off it
	Pale = 0.36, -- share of light in stirred ground: it hangs in the water and catches more of it than the floor it came from
	Half = 30, -- studs (times its size) from the eye beyond which it is worked out every second picture
	Breath = { 7, 0.7 }, -- seconds from one string of bubbles to the next, and how long it lasts
	Shine = { 62, 0.28 }, -- studs at which an eye still gives the lamp back; the size of the spark
	Rings = 1.1, -- seconds between rings round a back that lies at the surface
}

-- Points past the last joint of its neck, in the animal at rest (x ahead, y up, z to its right): mouth or nostrils, one eye (the other mirrors it; on = the joint it sits on, when that is not the neck's last one, and the other side's chain).
-- air = it lets go strings of bubbles; silt = how much ground it stirs; burst = how much air its blow tears loose; cone = also from its shoulders; punch = the limb whose blow is a knock: ring and splinters; ink = it hides in a cloud; hole = where it breathes out at the surface.
-- tips = { chain, joint, point seen from it } whose sweep rolls swirls off; feet = the same for what it steps with; lures = lights that show the specks; drags = its tail draws a cloud along the ground; specks = how much hanging stuff it carries with it; roll = how large its swirls are.
Water.Kinds = {
	cobbleshark = { mouth = v(3.4, -0.5, 0), eye = v(1.4, 1.12, 2.13), on = { "fore", 2 }, silt = 1.5, burst = 0.45, tips = { { "back", 6, v(-4, 0, 0) } } },
	seal = { mouth = v(3.5, -0.4, 0), eye = v(1.21, 0.46, 1.21), air = 12, silt = 0.3, burst = 0.85, cone = true, hole = v(3.2, 0.3, 0), tips = { { "back", 5, v(-3.6, 0, 0) }, { "finL", 2, v(-2.4, -0.6, 0) }, { "finR", 2, v(-2.4, -0.6, 0) } } },
	ray = { mouth = v(3.3, -0.2, 0), eye = v(4.5, 0.93, 0.78), on = { "wingR", 1, "wingL" }, silt = 1.1, roll = 1.25, burst = 0.4, tips = { { "wingL", 4, v(-2.4, 1, -3) }, { "wingR", 4, v(-2.4, 0.6, 3) }, { "back", 7, v(-5, -1, 0.7) } } },
	thresher = { mouth = v(3.3, -0.3, 0), eye = v(1.2, 0.39, 1.5), silt = 0.4, burst = 1.3, tips = { { "back", 10, v(-3, 0.9, 1.4) }, { "back", 7, v(0, 0, 0) } } },
	saltdrake = { mouth = v(3.2, 0.1, 0), eye = v(1.15, 0.56, 1.72), air = 12, silt = 1.4, burst = 0.5, drags = true, tips = { { "back", 8, v(-3.4, 0, 0.6) } },
		feet = { { "armL", 3, v(-3.2, -1.5, -0.6) }, { "armR", 3, v(-3.2, -1.5, 0.6) }, { "legL", 3, v(-4.8, -1.7, 0) }, { "legR", 3, v(-4.8, -1.7, 0) } } },
	viper = { mouth = v(5, -0.6, 0), eye = v(3.28, 0.96, 1.45), silt = 0.4, burst = 0.35, lures = { { "lure", 3, v(3, 0.4, -0.5) }, { "rod", 3, v(3, 1.9, 0) } }, tips = { { "back", 10, v(-4, 0, 0) } } },
	whale = { mouth = v(13, -1.5, 0), eye = v(-0.61, 1.23, 5.81), on = { "jaw", 1 }, air = 22, silt = 0.8, burst = 1, hole = v(0.6, 5, 0), specks = 2.6, roll = 1.9, tips = { { "back", 7, v(-2.5, 1.5, 8) }, { "back", 7, v(-2.5, 1.5, -8) }, { "finL", 2, v(-4, -1.5, -2) } } },
	caskbreaker = { mouth = v(2.6, 0, 0), silt = 1.3, burst = 1, punch = "clubR", tips = { { "back", 8, v(-4, 0, 0) } } },
	kraken = { mouth = v(1, -1.2, 0), eye = v(1.86, -0.17, 2.33), on = { "back", 1 }, silt = 0.5, burst = 0.5, ink = 24, tips = { { "whipL", 4, v(4, -1.5, 0) }, { "whipR", 4, v(4, -1.5, 0) }, { "arm0", 6, v(0, 0, 0) } } },
} :: { [string]: any }

local spread = 0 -- how far each speck's own size may lie from the line, as a share of it: no two bubbles are alike
local function key(...: number): NumberSequence
	local list, all = {}, { ... }
	for i = 1, #all, 2 do
		table.insert(list, NumberSequenceKeypoint.new(all[i], all[i + 1], all[i + 1] * spread))
	end
	return NumberSequence.new(list)
end

local function uneven(share: number, ...: number): NumberSequence
	spread = share
	local s = key(...)
	spread = 0
	return s
end

local Self = {}
Self.__index = Self

function Water.new(kind: string, size: number, parent: Instance): any
	local store = ReplicatedStorage:FindFirstChild("SeaAnimals")
	for _, name in { "Bubble", "Swirl", "Ring" } do
		local id = store and store:GetAttribute(name)
		if type(id) == "string" then
			Water[name] = id
		end
	end
	local own = Water.Kinds[kind]
	local holder = Instance.new("Part")
	holder.Name, holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.CastShadow = "SeaAnimalWater", true, false, false, false, false
	holder.Transparency, holder.Size, holder.CFrame = 1, Vector3.one, CFrame.new()
	local w = setmetatable({ kind = kind, own = own, size = size, holder = holder, eyes = {}, stands = {}, swept = {}, feet = {}, last = nil :: number?, acted = nil :: number?, fright = nil :: number?, ring = 0, rate = {}, many = 0 }, Self)
	local function point(): Attachment
		local a = Instance.new("Attachment")
		a.Parent = holder
		return a
	end
	local function puff(at: Attachment, color: Color3, sizes: NumberSequence, clear: NumberSequence, life: { number }, speed: { number }, wide: number, picture: string): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = picture -- the engine's own picture is a star: that is glitter, not water
		e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-14, 14)
		e.Color, e.Size, e.Transparency = ColorSequence.new(color), sizes, clear
		e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(life[1], life[2]), NumberRange.new(speed[1], speed[2]), Vector2.new(wide, wide)
		e.LightInfluence, e.LightEmission, e.Rate = 0.9, 0, 0
		e.Parent = at
		return e
	end
	local D = Theme.Dive
	w.mouth, w.tail, w.ground, w.tip, w.heart = point(), point(), point(), point(), point()
	-- air: a torn swarm of small silver, and a few large ones that wobble as they rise
	local function bead(at: Attachment, speed: { number }, life: { number }, wide: number): ParticleEmitter
		local e = puff(at, D.Bubble, uneven(0.7, 0, 0.1 * size, 0.25, 0.2 * size, 1, 0.1 * size), key(0, 0.05, 0.7, 0.25, 1, 1), life, speed, wide, SOFT)
		e.LightEmission, e.Acceleration, e.Drag = 0.25, v(0, 6, 0), 3.4
		return e
	end
	local function large(at: Attachment, speed: { number }): ParticleEmitter
		local e = puff(at, D.Bubble, uneven(0.6, 0, 0.25 * size, 0.3, 0.55 * size, 1, 0.75 * size), key(0, 0.15, 0.75, 0.35, 1, 1), { 1.2, 2.6 }, speed, 180, Water.Bubble)
		e.Acceleration, e.Drag, e.Rotation, e.RotSpeed = v(0, 7, 0), 2.6, NumberRange.new(-12, 12), NumberRange.new(-20, 20) -- it lies flat as it rises
		e.Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, -0.4, 0.3), NumberSequenceKeypoint.new(0.25, -0.7, 0.3), NumberSequenceKeypoint.new(0.5, -0.25, 0.3), NumberSequenceKeypoint.new(0.75, -0.75, 0.3), NumberSequenceKeypoint.new(1, -0.5, 0.3) })
		return e
	end
	w.air, w.airBig = bead(w.mouth, { 1, 4 }, { 1.6, 3.2 }, 32), large(w.mouth, { 0.5, 2 })
	w.burst, w.burstBig = bead(w.tip, { 2, 15 }, { 0.6, 2.2 }, 180), large(w.tip, { 2, 8 })
	w.froth = puff(w.tip, D.Bubble, key(0, 1.1 * size, 0.3, 3.2 * size, 1, 5.5 * size), key(0, 0.25, 0.3, 0.5, 1, 1), { 0.5, 1.3 }, { 2, 8 }, 180, SOFT)
	w.froth.Drag = 3
	if own.cone then
		w.side = point()
		w.sideAir = bead(w.side, { 2, 9 }, { 0.6, 1.8 }, 180)
		w.sideFroth = puff(w.side, D.Bubble, key(0, 1.4 * size, 1, 6 * size), key(0, 0.3, 0.3, 0.55, 1, 1), { 0.5, 1.3 }, { 1, 5 }, 180, SOFT)
	end
	-- specks that were hanging still and are dragged along
	w.wake = puff(w.tail, D.Mote, key(0, 0.1, 0.3, 0.26, 1, 0.1), key(0, 1, 0.15, 0.2, 1, 1), { 0.9, 2.6 }, { 1, 5 * (own.specks or 1) }, 180, SOFT)
	w.wake.Drag = 1.4
	local thick = if own.drags then 1.5 else 1 -- a tail drawn along the ground: fewer puffs, but broad and close ones
	w.silt = puff(w.ground, D.Floor.orchard, key(0, 1.4 * size * thick, 0.3, 4.4 * size * thick, 1, 8 * size * thick), key(0, 1, 0.08, 0.2 / thick ^ 4, 0.45, 0.5 / thick ^ 1.5, 1, 1), { 2.8, 5.2 }, { 2, 7 }, 62, SOFT)
	w.silt.EmissionDirection, w.silt.Drag, w.silt.Acceleration = Enum.NormalId.Top, 2.2, v(0, -0.35, 0)
	-- the launch: three points under the body burst up, grains and torn weed fly, a dark trough stays
	for i = 1, 3 do
		local at = point()
		w.stands[i] = at
		local e = puff(at, D.Floor.orchard, uneven(0.3, 0, 2 * size, 0.18, 6 * size, 1, 11 * size), key(0, 0.25, 0.1, 0.02, 0.45, 0.35, 1, 1), { 2.4, 5 }, { 8, 34 * size ^ 0.5 }, 42, SOFT)
		e.EmissionDirection, e.Drag, e.Acceleration = Enum.NormalId.Top, 2.9, v(0, -2.2, 0)
		w["wall" .. i] = e
	end
	if own.feet then
		w.foot = point()
		w.tread = puff(w.foot, D.Floor.orchard, uneven(0.3, 0, 1.2 * size, 0.2, 3.8 * size, 1, 6.5 * size), key(0, 0.1, 0.1, 0, 0.5, 0.25, 1, 1), { 1.2, 2.1 }, { 2, 8 }, 60, SOFT)
		w.tread.EmissionDirection, w.tread.Drag, w.tread.Acceleration = Enum.NormalId.Top, 2.8, v(0, -0.8, 0)
	end
	w.grit = puff(w.stands[2], D.Weed[2], uneven(0.7, 0, 0.22 * size, 1, 0.18 * size), key(0, 0.1, 0.8, 0.2, 1, 1), { 0.9, 2.4 }, { 9, 30 * size ^ 0.5 }, 52, SOFT)
	w.grit.EmissionDirection, w.grit.Drag, w.grit.Acceleration = Enum.NormalId.Top, 1.5, v(0, -11, 0)
	w.trough = puff(w.stands[2], D.Ink, key(0, 7 * size, 1, 9 * size), key(0, 1, 0.1, 0.5, 0.6, 0.62, 1, 1), { 8, 8 }, { 0.01, 0.01 }, 0, SOFT)
	w.trough.Orientation, w.trough.EmissionDirection = Enum.ParticleOrientation.VelocityPerpendicular, Enum.NormalId.Top
	if own.punch then -- the knock: a flash of torn water, a ring pushed out round the fist, splinters
		w.shock = puff(w.tip, D.Bubble, key(0, 1.5 * size, 0.4, 5 * size, 1, 7 * size), key(0, 0.05, 0.4, 0.55, 1, 1), { 0.22, 0.3 }, { 0.1, 0.1 }, 0, SOFT)
		w.ringOut = puff(w.tip, D.Bubble, key(0, 2 * size, 0.3, 10 * size, 1, 16 * size), key(0, 0, 0.4, 0.35, 1, 1), { 0.55, 0.55 }, { 0.05, 0.05 }, 0, Water.Ring)
		w.ringOut.Orientation, w.ringOut.EmissionDirection = Enum.ParticleOrientation.VelocityPerpendicular, Enum.NormalId.Front
		w.chips = puff(w.tip, D.Bladder, uneven(0.6, 0, 0.42 * size, 1, 0.34 * size), key(0, 0, 0.8, 0.1, 1, 1), { 1, 2.4 }, { 8, 24 }, 180, SOFT)
		w.chips.Drag, w.chips.Acceleration = 2, v(0, -5, 0)
	end
	-- swirls: short, broad, turning, no two alike; one point and one emitter for each tip
	for i in own.tips or {} do
		local at = point()
		local wide = size * (own.roll or 1)
		local e = puff(at, D.Bubble, uneven(0.35, 0, 2 * wide, 0.35, 4.6 * wide, 1, 7 * wide), key(0, 1, 0.1, 0.15, 0.5, 0.45, 1, 1), { 0.9, 2 }, { 0.3, 2 }, 180, Water.Swirl)
		e.RotSpeed, e.Drag = NumberRange.new(60, 190), 1.2
		w["swirl" .. i], w["swirlAt" .. i] = e, at
		w["froths" .. i] = bead(at, { 1, 8 }, { 0.6, 1.5 }, 180)
	end
	for i in own.lures or {} do
		local at = point()
		local e = puff(at, D.Lamp, uneven(0.5, 0, 0.24, 1, 0.16), key(0, 1, 0.2, 0.05, 0.7, 0.3, 1, 1), { 2, 4.5 }, { 0.6, 3 }, 180, SOFT)
		e.Drag, e.LightEmission, e.LightInfluence, e.Acceleration = 1, 1, 0, v(0, 0.1, 0)
		w["lit" .. i], w["litAt" .. i] = e, at
	end
	if own.ink then
		w.ink = puff(w.heart, D.Ink, key(0, 2 * size, 0.2, 8 * size, 1, 15 * size), key(0, 0.25, 0.25, 0.08, 0.6, 0.4, 1, 1), { 4.5, 8 }, { 4, 17 }, 180, SOFT)
		w.ink.Drag, w.ink.LightInfluence = 2.4, 0.6
	end
	if own.hole then
		local high = if kind == "whale" then { 24, 40 } else { 7, 12 }
		w.blow = puff(w.mouth, Theme.Sea.foam, uneven(0.3, 0, 0.9 * size, 0.5, 3.4 * size, 1, 6.5 * size), key(0, 0.2, 0.45, 0.45, 1, 1), { 1, 2.1 }, high, 8, SOFT)
		w.blow.EmissionDirection, w.blow.Acceleration, w.blow.Drag = Enum.NormalId.Top, v(0, -11, 0), 1.3
		w.drops = puff(w.mouth, Theme.Sea.foam, uneven(0.5, 0, 0.22 * size, 1, 0.16 * size), key(0, 0.05, 0.8, 0.2, 1, 1), { 1.1, 2 }, high, 13, SOFT)
		w.drops.EmissionDirection, w.drops.Acceleration, w.drops.Drag = Enum.NormalId.Top, v(0, -26, 0), 0.5
		w.rings = puff(w.heart, Theme.Sea.foam, key(0, 16 * size, 1, 46 * size), key(0, 1, 0.12, 0.25, 0.5, 0.5, 1, 1), { 4.2, 4.2 }, { 0.01, 0.01 }, 0, Water.Ring)
		w.rings.Orientation, w.rings.EmissionDirection = Enum.ParticleOrientation.VelocityPerpendicular, Enum.NormalId.Top
	end
	if own.eye then
		for i = 1, 2 do
			local spark = Instance.new("Part")
			spark.Name, spark.Shape, spark.Material, spark.Color = "Eye", Enum.PartType.Ball, Enum.Material.Neon, D.Eyes
			spark.Anchored, spark.CanCollide, spark.CanTouch, spark.CanQuery, spark.CastShadow, spark.Transparency = true, false, false, false, false, 1
			spark.Size = Vector3.one * LOOK.Shine[2] * size
			spark.Parent = holder
			w.eyes[i] = spark
		end
	end
	-- the points asked of the body every picture: made once
	local past = { own.mouth, own.hole or own.mouth }
	w.riders = {}
	local function ride(list: { any }?, name: string)
		w[name] = #w.riders
		for _, on in list or {} do
			table.insert(w.riders, on)
		end
	end
	if own.eye then
		local on = own.on or { "fore", SeaAnimal.joints(kind, "fore") }
		ride({ { on[1], on[2], own.eye }, { on[3] or on[1], on[2], v(own.eye.X, own.eye.Y, -own.eye.Z) } }, "eyesFrom")
	end
	ride(own.tips, "tipsFrom")
	ride(own.feet, "feetFrom")
	ride(own.lures, "luresFrom")
	w.calm = { fore = past, back = {} }
	w.fierce = { fore = past, back = {} }
	for chain, ends in Blows.Kinds[kind].line do
		if chain ~= "fore" then
			w.fierce[chain] = ends
		end
	end
	holder.Parent = parent
	return w
end

-- an emitter's rate is only written when it changes: every write goes to the engine
local function flow(w: any, name: string, rate: number)
	rate = math.round(rate)
	if w.rate[name] ~= rate then
		w.rate[name] = rate
		w[name].Rate = rate
	end
end

local function throw(e: ParticleEmitter, n: number, share: number)
	local many = math.floor(n * share + 0.5)
	if many > 0 then
		e:Emit(many)
	end
end

-- the ground bursts up: a wall of it from three points, grains and torn weed, a dark trough left behind
local function burstUp(w: any, hard: number, share: number)
	for i = 1, 3 do
		throw(w["wall" .. i], LOOK.Wall * hard, math.min(share, 1))
	end
	throw(w.grit, LOOK.Grit * hard, if share < 0.5 then 0 else share)
	if hard > 0.3 then
		w.trough:Emit(1)
	end
end

function Self.step(w: any, life: any, where: CFrame, turns: { { number } }, now: number, act: number?, seed: number, open: boolean?, ground: number?, tone: Color3?, lit: boolean, eye: Vector3)
	local own, size, hit = w.own, w.size, Blows.Kinds[w.kind]
	local striking = act ~= nil and act > hit.from - 0.06 and act < hit.to + 0.05
	w.odd = not w.odd
	if w.odd and not striking and not w.acted and (eye - where.Position).Magnitude > LOOK.Half * size then
		return -- further off and only swimming: every second picture is enough
	end
	local level = Quality.GetLevel()
	local share = LOOK.Share[level]
	local since = math.min(now - (w.last or now), 0.2)
	w.last = now
	local lines = SeaAnimal.points(w.kind, turns, if striking then w.fierce else w.calm, w.riders)
	local function world(p: Vector3): Vector3
		return where * (p * size)
	end
	local fore, back, riders = lines.fore, lines.back, lines.riders
	local n = #fore
	local mouth, tail = world(fore[n - 1]), world(back[#back - (if striking and hit.line.back then #hit.line.back else 0)])
	local up = Will.Kinds[w.kind].high * size
	local heart = where.Position
	w.tail.WorldPosition, w.heart.WorldPosition = tail, heart

	-- behind a push
	local push = math.max(life.drive, if act then 0.9 * math.clamp(1 - math.abs(act - hit.from) / 0.8, 0, 1) else 0)
	flow(w, "wake", if level > 0 then LOOK.Wake * (own.specks or 1) * share * size * math.clamp((push - LOOK.WakeFrom) / (1 - LOOK.WakeFrom), 0, 1) else 0)

	-- swirls roll off whatever sweeps sideways through the water
	for i in own.tips or {} do
		local at = world(riders[w.tipsFrom + i])
		local was = w.swept[i]
		w["swirlAt" .. i].WorldPosition = at
		if not was then
			was = { at = at, far = 0 }
			w.swept[i] = was
		end
		local move = at - was.at
		was.at = at
		local ahead = where.RightVector
		was.far += math.min((move - ahead * move:Dot(ahead)).Magnitude, 6 * size)
		if was.far > LOOK.Roll * size * (own.roll or 1) / math.max(share, 0.5) / (if striking then 1.5 else 1) then
			was.far = 0
			if since > 0 and since < 0.2 then
				w["swirl" .. i]:Emit(1)
				throw(w["froths" .. i], if striking then 5 else 2, share)
			end
		end
	end
	for i in own.lures or {} do
		w["litAt" .. i].WorldPosition = world(riders[w.luresFrom + i])
		flow(w, "lit" .. i, 24 * share)
	end

	-- the ground under it: stirred by whoever pushes close over it
	local stir, near = 0, 0
	if ground then
		local low = math.min(tail.Y, heart.Y - up * 0.6)
		local close = 1 - math.clamp((low - ground) / (LOOK.SiltUp * size), 0, 1)
		stir = close ^ 0.6 * own.silt
		near = 1 - math.clamp((low - ground) / (LOOK.Lift * size), 0, 1)
		local under = if own.drags then tail else (tail + heart) / 2
		w.ground.WorldPosition = v(under.X, ground + 0.4, under.Z)
		for i, at in w.stands do
			local p = heart:Lerp(tail, (i - 1) / 2)
			at.WorldPosition = v(p.X, ground + 0.3, p.Z)
		end
		for i in own.feet or {} do -- a foot that has come down lifts a puff
			local at = world(riders[w.feetFrom + i])
			local was = w.feet[i]
			if not was then
				was = { y = at.Y, down = false }
				w.feet[i] = was
			end
			local down = at.Y < was.y - 0.002
			if was.down and not down and at.Y - ground < LOOK.SiltUp * size and (level > 1 or i <= 2 and (level == 1 or not act)) then -- at the two lowest levels only the front feet
				w.foot.WorldPosition = v(at.X, ground + 0.3, at.Z)
				w.tread:Emit(if level == 3 then 2 else 1) -- one soft cloud a foot
			end
			was.y, was.down = at.Y, down
		end
		if tone and w.tone ~= tone then
			w.tone = tone
			local pale = ColorSequence.new(tone:Lerp(Theme.Dive.Bubble, LOOK.Pale + (if own.drags then 0.3 else 0)))
			w.silt.Color, w.wall1.Color, w.wall2.Color, w.wall3.Color = pale, pale, ColorSequence.new(tone:Lerp(Theme.Dive.Ink, 0.12)), pale -- the middle one darker: a cloud has a shaded side
			if w.tread then
				w.tread.Color = pale
			end
			w.trough.Color = ColorSequence.new(tone:Lerp(Theme.Dive.Ink, 0.55))
		end
	end
	flow(w, "silt", LOOK.Silt * share * (if level == 0 then 0.4 elseif not own.drags then 1 elseif act then 0.2 else 0.5) * stir * math.clamp(push * 1.4 - (if own.drags and level > 0 then -0.05 else 0.3), 0, 1))

	-- the launch: the ground it pushes off from bursts up under and behind it, never before its jaws
	local launched = act ~= nil and act > hit.from - LOOK.Lead
	if launched and not w.launched and near > 0 and (act :: number) < hit.to then
		burstUp(w, near * math.min(own.silt + 0.3, 1.3), share)
	end
	w.launched = launched

	-- its blow: what the limb tears loose
	w.acted = striking
	if striking then
		local chain = lines[own.punch or "none"] -- any point that strikes: the jaws, or the end of a limb
		for name in hit.line do
			if not chain and name ~= "fore" and name ~= "jaw" and lines[name] and #hit.line[name] > 0 then
				chain = lines[name]
				break
			end
		end
		local tip = if chain then world(chain[#chain]) else mouth
		if (tip - heart).Magnitude > 0.1 then
			w.tip.WorldCFrame = CFrame.lookAt(tip, tip + (tip - (w.tipWas or heart)) + where.RightVector * 0.01)
		end
		w.tipWas = tip
		if own.cone then
			w.side.WorldPosition = world(fore[1])
		end
		w.torn = (w.torn or 0) + own.burst * share * since / (hit.to - hit.from)
		local part = w.torn
		if part > 0.06 then
			w.torn = 0
			throw(w.burst, LOOK.Bead * part, 1)
			w.many += LOOK.Big * part
			if w.many >= 1 then
				throw(w.burstBig, w.many, 1)
				w.many = 0
			end
			throw(w.froth, LOOK.Froth * part, 1)
			if own.cone then
				throw(w.sideAir, if level > 0 then LOOK.Bead * 0.8 * part else 0, 1)
				throw(w.sideFroth, LOOK.Froth * part, 1)
			end
		end
		if own.punch and not w.shocked and (act :: number) > hit.from * 0.45 + hit.to * 0.55 then
			w.shocked = true
			w.shock:Emit(2)
			w.ringOut:Emit(1)
			throw(w.burst, 45, share)
			throw(w.chips, 16, share)
		end
	else
		w.shocked, w.tipWas, w.torn = false, nil, 0
	end

	-- startled: a start throws up the ground; the kraken leaves a cloud where it was
	if w.fright and life.fright ~= w.fright then
		burstUp(w, near * math.min(own.silt, 1.2) * 0.7, share)
		if w.ink then
			throw(w.ink, own.ink, math.max(share, 0.6))
		end
	end
	w.fright = life.fright

	-- breath
	local risen = if open then Living.air(w.kind, seed, now) else 0
	local hole = world(fore[n])
	if own.air then
		local u = (now + seed * 3.1) % LOOK.Breath[1]
		local out = if risen < 0.5 and u < LOOK.Breath[2] * (1 + push) then own.air * share else 0
		flow(w, "air", out * 2)
		flow(w, "airBig", out / 5)
	end
	w.mouth.WorldPosition = if risen > 0.9 then hole else mouth
	if own.hole then
		local top = Sea.height(heart.X, heart.Z, now)
		if risen >= 1 and (w.risen or 1) < 1 then
			w.spout = now + 0.75
		end
		local out = if w.spout and now < w.spout then math.max(share, 0.6) else 0
		flow(w, "blow", 44 * out)
		flow(w, "drops", 90 * out)
		if heart.Y + up > top and now > w.ring then
			w.ring = now + LOOK.Rings
			w.heart.WorldPosition = v(heart.X, top + 0.15, heart.Z)
			w.rings:Emit(1)
		end
	end
	w.risen = risen

	-- its eyes give the light of your own lamp back, when they look your way
	for i, spark in w.eyes do
		if not lit then
			if spark.Transparency ~= 1 then
				spark.Transparency = 1
			end
			continue
		end
		local at = world(riders[w.eyesFrom + i])
		local to = eye - at
		local far = to.Magnitude
		local out = where:VectorToWorldSpace(v(0.55, 0.1, if i == 1 then 0.83 else -0.83))
		local bright = if far < LOOK.Shine[1] then math.clamp(out:Dot(to / math.max(far, 0.1)) * 1.6, 0, 1) * (1 - far / LOOK.Shine[1]) ^ 0.5 else 0
		local clear = 1 - math.floor(bright * 8 + 0.5) / 8 * 0.85
		if spark.Transparency ~= clear then
			spark.Transparency = clear
		end
		if clear < 1 then
			spark.CFrame = CFrame.new(at + out * 0.1 * size)
		end
	end
end

function Self.destroy(w: any)
	w.holder:Destroy()
end

return Water
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DivePlace', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: brings a place under the sea to life while a diver is near: its meshes, lamps, falling sand, fish, animals and the storm's flash; and says what its water looks like.
-- Dependencies: DivePlaces, SeaAnimal, SeaAnimalLiving, SeaAnimalBlows (when each strikes), SeaAnimalWater (what the water does round them), Sea, ElysiumTheme.Dive.Floor, QualityService; ReplicatedStorage.DivePlaces (Models Place_A .. Place_Q, put there by the arranger). Client only.
-- Public: start(parent), step(dt, now, eye, under), water(x, z) -> water?, share (0..1), standing(id) -> model?, all() -> what stands, bodies() -> { { at, wide } } (the animals in sight: they stand in the light), script(id, act) (the film: act = seconds into the picture, nil ends it), guest(kind, at) (one animal for the F2 menu), count() -> parts.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Places = require(here:WaitForChild("DivePlaces")) :: any
local SeaAnimal = require(here:WaitForChild("SeaAnimal")) :: any
local Moves = require(here:WaitForChild("SeaAnimalMoves")) :: any
local Living = require(here:WaitForChild("SeaAnimalLiving")) :: any
local Blows = require(here:WaitForChild("SeaAnimalBlows")) :: any
local Wet = require(here:WaitForChild("SeaAnimalWater")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local Players = game:GetService("Players")
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local Place = {}
local SHOW = {
	Lowest = -1500, -- an eye under this is in the world below
	Range = 170, Fade = 70, -- studs beyond a place's edge at which it is there; at which its water begins
	Lamps = { [0] = 6, 12, 22, 36 }, Lights = { [0] = 0, 2, 4, 6 }, -- soft balls round the lamps; real lights among them
	Fish = { [0] = 24, 60, 110, 170 }, Far = { [0] = 12, 20, 30, 60 }, -- fish in sight; pictures a second for animals beyond Near
	Near = 90, -- studs
	Flash = { 5, 11 }, Day = 0.6, -- how much of a lamp the daylight of a bright place takes: two lights on pale sand burn it white
	Circle = 14, Show = 16, -- a guest's round in studs more than half its length; seconds between its blows
	Guests = 3, Stays = 120, -- animals called by the F2 menu, and for how long
	Mist = { [0] = 1, 2, 4, 6 }, -- soft puffs a second over the ground
}
local GLOW = "rbxasset://textures/particles/smoke_main.dds"

type Fish = { part: BasePart, seed: number }
type Live = {
	place: any, model: Model, spot: { x: number, floor: number, z: number }, wet: Folder, roofs: { BasePart }, under: boolean, animals: { any }, seeds: { number }, shoals: { { data: any, fish: { Fish } } }, tone: Color3, bolts: { BasePart }, flash: PointLight?, nextFlash: number, due: number,
}
local live: { [string]: Live } = {}
local folder: Instance
local asked: number? -- the clock of the last step
local scripted: { id: string, at: number }?
local parts, frames = {} :: { BasePart }, {} :: { CFrame }
local slow = 0
local called = "" -- the menu's last call: kind and number
local guests: { any } = {}

local function hash(a: number, b: number): number
	local v = math.sin(a * 127.1 + b * 311.7) * 43758.5453
	return v - math.floor(v)
end

local function spot(place: any, at: Vector3, holder: Instance): Attachment
	local a = Instance.new("Attachment")
	a.Position = place.cf * at
	a.Parent = holder
	return a
end

---------------------------------------------------------------------- lamps: a soft ball of light round each, a real light on the strongest

local function lamps(place: any, holder: BasePart, level: number)
	for i, l in place.lamps or {} do
		if i > SHOW.Lamps[level] then
			break
		end
		local a = spot(place, l[1], holder)
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.LightEmission, e.LightInfluence, e.LockedToPart = GLOW, 1, 0, true
		e.Color, e.Size = ColorSequence.new(l[2]), NumberSequence.new(l[3] * 1.15)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 1 - 0.34 * l[4]), NumberSequenceKeypoint.new(0.7, 1 - 0.34 * l[4]), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime, e.Rate, e.Speed = NumberRange.new(3), 1, NumberRange.new(0)
		e.Parent = a
		if i <= SHOW.Lights[level] and l[3] > 2 then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows = l[2], math.clamp(l[3] * 2, 8, 40), 1.6 * l[4] * (1 - SHOW.Day * place.water.light), false
			light.Parent = a
		end
	end
end

---------------------------------------------------------------------- sand that falls over an edge: two soft bands, one in the other, and dust where it lands

local function sand(place: any, holder: BasePart, level: number)
	for i, s in place.sand or {} do
		local from, to = spot(place, s[1], holder), spot(place, s[2], holder)
		for k = 1, if level > 0 then 2 else 1 do
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1, b.FaceCamera, b.Segments = from, to, true, 1
			b.Width0, b.Width1 = s[3] * (if k == 1 then 1.7 else 0.8), s[3] * (if k == 1 then 1.0 else 0.35)
			b.Color, b.LightInfluence, b.LightEmission = ColorSequence.new(if k == 1 then s[4] else s[5]), 0.7, 0
			b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 0.95) })
			b.Parent = holder
		end
		if level > 0 then
			local grains = Instance.new("ParticleEmitter")
			local long = (s[1] - s[2]).Magnitude
			grains.Texture, grains.Color, grains.LightInfluence = GLOW, ColorSequence.new(s[5]), 0.8
			grains.Size, grains.Transparency = NumberSequence.new(s[3] * 0.35, s[3] * 0.8), NumberSequence.new(0.55, 1)
			grains.Speed, grains.Lifetime = NumberRange.new(5, 8), NumberRange.new(math.clamp(long / 7, 1, 6))
			grains.EmissionDirection, grains.SpreadAngle, grains.Rate = Enum.NormalId.Bottom, Vector2.new(4, 4), 1.5 + level + i % 2
			grains.Parent = from
		end
	end
end

-- mist that lies on the ground: a few very soft puffs, seldom renewed
local function mist(place: any, holder: BasePart, level: number)
	local m = place.water.mist
	if not m then
		return
	end
	local bank = Instance.new("Part")
	bank.Name, bank.Anchored, bank.CanCollide, bank.CanTouch, bank.CanQuery, bank.Transparency = "Mist", true, false, false, false, 1
	bank.Size, bank.CFrame = Vector3.new(150, 1, 150), place.cf * CFrame.new(0, m.high * 0.7, 0)
	bank.Parent = holder
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color, e.LightInfluence = GLOW, ColorSequence.new(m.tone), 0.4
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	e.Size, e.Squash = NumberSequence.new(m.high * 5), NumberSequence.new(-0.6)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1 - 0.4 * m.strong), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime, e.Rate, e.Speed = NumberRange.new(9, 13), SHOW.Mist[level], NumberRange.new(0.3)
	e.Parent = bank
end

---------------------------------------------------------------------- fish: one small mesh in two tones per shoal

local kept: { [string]: BasePart } = {} -- one mesh for each pair of tones, made once

local function fishMesh(back: Color3, belly: Color3): BasePart?
	local key = tostring(back) .. "|" .. tostring(belly)
	if kept[key] then
		return kept[key]:Clone()
	end
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil
	end
	local b, w = mesh:AddColor(back, 1), mesh:AddColor(belly, 1)
	local function p(x: number, y: number, z: number): number
		return mesh:AddVertex(Vector3.new(x, y, z))
	end
	local nose, up, down, tail, high, low = p(0, 0, -0.5), p(0, 0.2, -0.08), p(0, -0.2, -0.08), p(0, 0, 0.3), p(0, 0.2, 0.52), p(0, -0.2, 0.52)
	for side = -1, 1, 2 do
		local flank = p(0.09 * side, 0, -0.12)
		for _, f in { { nose, up, flank, b }, { up, tail, flank, b }, { nose, flank, down, w }, { flank, tail, down, w } } do
			local id = if side > 0 then mesh:AddTriangle(f[1], f[2], f[3]) else mesh:AddTriangle(f[1], f[3], f[2])
			mesh:SetFaceColors(id, { f[4], f[4], f[4] })
		end
	end
	mesh:SetFaceColors(mesh:AddTriangle(tail, high, low), { b, b, w })
	-- a finished mesh of fixed size only costs the memory it uses; a growing one reserves the largest size, and others go without
	local slimmed, slim = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(mesh), { FixedSize = true })
	if slimmed and slim then
		mesh:Destroy()
		mesh = slim
	end
	local ok, made = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not ok then
		warn("DivePlace: no fish:", made)
		return nil
	end
	local part = made :: MeshPart
	part.Name, part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow, part.DoubleSided = "Fish", true, false, false, false, false, true
	part.Material = Enum.Material.SmoothPlastic
	kept[key] = part
	return part:Clone()
end

local function shoals(l: Live, level: number)
	local left = SHOW.Fish[level]
	for i, data in l.place.fish or {} do
		local n = math.min(data.n, left)
		left -= n
		local one = if n > 0 then fishMesh(data.back, data.belly) else nil
		if one then
			local fish = {}
			for k = 1, n do
				local p = if k == 1 then one else one:Clone()
				p.Size = p.Size * data.long * (0.8 + 0.5 * hash(k, i))
				p.Parent = l.wet
				fish[k] = { part = p, seed = k + i * 100 }
			end
			table.insert(l.shoals, { data = data, fish = fish })
		end
	end
end

-- A shoal goes round its place slowly; each fish keeps its own spot in it and wanders about that.
-- `with` = the animal it keeps to: then it is swept round that body, closer and further, always a little late on its turns.
local function fishAt(l: Live, data: any, seed: number, t: number, now: number): Vector3
	local place = l.place
	local a, b, c = hash(seed, 1) - 0.5, hash(seed, 2) - 0.5, hash(seed, 3) - 0.5
	local host = data.with and l.animals[data.with]
	if host and host.seen then
		local turn = a * 12.6 + t * (0.32 + 0.16 * b) + math.sin(t * 0.43 + seed) * 0.5
		local out = data.spread.Y + data.spread.Z * (c + 0.5) + math.sin(t * 0.9 + seed * 2) * 0.8
		local along = (b * 2 + 0.25 * math.sin(t * 0.37 + seed)) * data.spread.X
		return host.seen * Vector3.new(along, math.sin(turn) * out, math.cos(turn) * out) + host.going * (t - now)
	end
	local round = t * 0.07 + data.yaw
	local way = Vector3.new(math.cos(round) * 9, math.sin(t * 0.21 + data.yaw) * 1.5, math.sin(round) * 7)
	local own = Vector3.new(a * 3 + math.sin(t * 0.5 + seed) * 0.25, b * 3 + math.sin(t * 0.7 + seed * 2) * 0.2, c * 3 + math.cos(t * 0.4 + seed) * 0.25)
	return place.cf * (data.at + way + own * data.spread)
end

---------------------------------------------------------------------- a place comes and goes

local function bring(place: any)
	local store = ReplicatedStorage:FindFirstChild("DivePlaces")
	local source = store and store:FindFirstChild("Place_" .. place.id)
	if not source or not source:IsA("Model") then
		return
	end
	local level = Quality.GetLevel()
	local model = source:Clone()
	model:PivotTo(place.cf)
	local holder = Instance.new("Part") -- lamps and sand hang on it
	holder.Name, holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.Transparency, holder.Size = "Glows", true, false, false, false, 1, Vector3.one
	holder.CFrame = CFrame.new(0, 0, 0)
	-- the glows, the fish and the ice overhead are there only for an eye under water: from above a place is a shape and no more
	local wet = Instance.new("Folder")
	wet.Name = "Wet"
	holder.Parent = wet
	local l: Live = { place = place, model = model, spot = { x = place.x, floor = place.y, z = place.z }, wet = wet, roofs = {}, under = false, animals = {}, seeds = {}, shoals = {}, tone = (Theme.Dive.Floor[Sea.region(place.x, place.z)] or Theme.Dive.Floor.orchard):Lerp(place.water.tones[1], 0.4), bolts = {}, flash = nil, nextFlash = 0, due = 0 }
	for _, p in model:GetChildren() do
		if p:GetAttribute("Flash") then
			table.insert(l.bolts, p :: BasePart)
		elseif p:GetAttribute("Roof") then
			table.insert(l.roofs, p :: BasePart)
			p.Transparency = 1
		end
	end
	if #l.bolts > 0 then
		local a = Instance.new("Attachment")
		a.Position = l.bolts[1].Position
		a.Parent = holder
		local flash = Instance.new("PointLight")
		flash.Range, flash.Brightness, flash.Shadows, flash.Enabled = 60, 5, false, false
		flash.Parent = a
		l.flash = flash
	end
	lamps(place, holder, level)
	sand(place, holder, level)
	mist(place, holder, level)
	model.Parent = folder
	live[place.id] = l
	for i, data in place.animals do
		local animal = SeaAnimal.new(data.kind, model, data.size)
		if animal then
			local seed = Blows.seed(place, i)
			table.insert(l.animals, { index = i, body = animal, data = data, road = Blows.road(place, i), life = Living.new(data.kind, seed, data.size) })
			table.insert(l.seeds, seed)
		end
	end
	task.spawn(shoals, l, level)
end

local dry: (any) -> ()
local function send(id: string)
	local l = live[id]
	live[id] = nil
	for _, a in l.animals do
		dry(a)
		a.body:destroy()
	end
	l.wet:Destroy()
	l.model:Destroy()
end

local function dip(l: Live, under: boolean)
	l.under = under
	l.wet.Parent = if under then l.model else nil
	for _, p in l.roofs do
		p.Transparency = if under then 0 else 1
	end
end

local function flashes(l: Live, now: number)
	if #l.bolts == 0 then
		return
	end
	if now > l.nextFlash + 0.45 then
		l.nextFlash = now + SHOW.Flash[1] + (SHOW.Flash[2] - SHOW.Flash[1]) * hash(math.floor(now), 3)
	end
	local t = now - l.nextFlash
	if scripted and scripted.id == l.place.id then
		t = (scripted.at + 1) % 4.5 - 1 -- on film it can be counted on
	end
	local on = t > 0 and (t < 0.09 or (t > 0.15 and t < 0.42)) -- a short one, then the long one; never faster, for eyes that can't bear flicker
	for _, b in l.bolts do
		b.Transparency = if on then 0 else 1
	end
	if l.flash then
		l.flash.Enabled = on
	end
end

-- On film an animal goes straight, so that it stands in the middle of the picture at the right second.
local function straight(l: Live, a: any): any
	if not a.film then
		local data = a.data
		local at, drift = l.place.cf * data.at, l.place.cf:VectorToWorldSpace(data.drift)
		local way = if drift.Magnitude > 0.1 then drift.Unit else at.RightVector
		a.film = Living.road({ at.Position - way * 60, at.Position - way * 20, at.Position + way * 20, at.Position + way * 60 }, false)
	end
	return a.film
end

-- The water round the animals that are near: made when one comes near, taken away when it has gone.
local bodies: { { at: Vector3, wide: number } } = {}
local wetted = 0
local probe = RaycastParams.new()
probe.FilterType = Enum.RaycastFilterType.Include
local function water(a: any, model: Instance, floor: number?, tone: Color3?, seed: number, open: boolean?, now: number, act: number?, eye: Vector3, where: CFrame, turns: { { number } })
	local size = a.data and a.data.size or 1
	local far = (where.Position - eye).Magnitude
	if far < 160 then
		table.insert(bodies, { at = where.Position, wide = Moves[a.body.kind].long * 0.3 * size })
	end
	if not a.water then
		if far > Wet.Near or wetted >= Wet.Most[Quality.GetLevel()] then
			return
		end
		a.water = Wet.new(a.body.kind, size, folder)
		wetted += 1
	elseif far > Wet.Gone then
		a.water:destroy()
		a.water = nil
		wetted -= 1
		return
	end
	if floor and now > (a.probed or 0) then
		a.probed = now + 0.3
		probe.FilterDescendantsInstances = { model }
		local p = where.Position
		local found = workspace:Raycast(p, Vector3.new(0, -24, 0), probe)
		a.ground = if found then found.Position.Y else floor
		a.life.ground = a.ground -- legs reach for it
	end
	local char = Players.LocalPlayer.Character
	local lamp = char and char:GetAttribute("DiveLamp")
	a.water:step(a.life, where, turns, now, act, seed, open, a.ground, tone, type(lamp) == "number" and lamp > now, eye)
end

function dry(a: any)
	if a.water then
		a.water:destroy()
		a.water = nil
		wetted -= 1
	end
end

function Place.bodies(): { { at: Vector3, wide: number } }
	return bodies
end

local function animals(l: Live, now: number, eye: Vector3, under: boolean)
	local film = if scripted and scripted.id == l.place.id then scripted.at else nil
	local every = 0
	local far = (Vector3.new(l.place.x, l.place.y, l.place.z) - eye).Magnitude > SHOW.Near + Places.Radius
	if far and not film then
		if now < l.due then
			return
		end
		every = 1 / SHOW.Far[Quality.GetLevel()]
		l.due = now + every
	end
	for i, a in l.animals do
		local data, seed, life = a.data, l.seeds[i], a.life
		local t, act, road = now, nil :: number?, a.road
		if film then
			if not life.towed then
				life:tow(data.drift.Magnitude, 60, Places.Mid)
			end
			t, road = film, straight(l, a)
			act = film - Places.Mid - 1.2 - (i - 1) * 1.7
		else
			if life.towed then
				life:tow()
			end
			act = Blows.act(a.index, seed, now, data.kind)
			life.due = math.max(0, -(act :: number))
		end
		act = if act and act > 0 and act < SeaAnimal.seconds(data.kind) then act else nil
		local where, turns = life:step(road, t, every, if under and not film then eye else nil, act, SeaAnimal)
		a.body:show(where, turns)
		-- what swims with it follows its middle softly: where that is, and how fast it goes
		local seen, since = a.seen, now - (a.seenAt or now)
		a.seenAt = now
		if seen and since >= 0 and since < 0.5 and (seen.Position - where.Position).Magnitude < 25 then
			if since > 0 then
				local after = seen:Lerp(where, 1 - math.exp(-since * 1.6))
				a.going = a.going:Lerp((after.Position - seen.Position) / since, 1 - math.exp(-since * 3))
				a.seen = after
			end
		else
			a.seen, a.going = where, Vector3.zero
		end
		if under or l.place.open then
			water(a, l.model, l.place.y, l.tone, seed, l.place.open and not film, now, act, eye, where, turns)
		else
			dry(a)
		end
	end
end

function Place.standing(id: string): Model?
	return live[id] and live[id].model
end

function Place.all(): { [string]: { model: Model, spot: any } }
	return live :: any
end

function Place.guest(kind: string, at: Vector3)
	while #guests >= SHOW.Guests do
		local old = table.remove(guests, 1) :: any
		dry(old)
		old.body:destroy()
	end
	local body = SeaAnimal.new(kind, folder, 1)
	if body then
		local now = asked or 0
		local round, points = Moves[kind].long * 0.5 + SHOW.Circle, {} -- it swims past the spot it was called to, round a middle beyond it
		for k = 0, 11 do
			local a = k / 12 * 2 * math.pi
			points[k + 1] = at + Vector3.new(math.cos(a) * round * 1.25, math.sin(a + 1) * 2, math.sin(a) * round - round)
		end
		table.insert(guests, { body = body, road = Living.road(points, true), life = Living.new(kind, #kind, 1), from = now, gone = now + SHOW.Stays })
	end
end

local function stepGuests(now: number, eye: Vector3?)
	for i = #guests, 1, -1 do
		local g = guests[i]
		if now > g.gone then
			dry(g)
			g.body:destroy()
			table.remove(guests, i)
		else
			local t = now - g.from
			local act = t % SHOW.Show - SHOW.Show / 2
			local blow = if act > 0 and act < SeaAnimal.seconds(g.body.kind) then act else nil
			local where, turns = g.life:step(g.road, t, 0, eye, blow, SeaAnimal)
			g.body:show(where, turns)
			water(g, folder, nil, nil, #g.body.kind, false, now, blow, eye or where.Position, where, turns)
		end
	end
end

function Place.script(id: string?, at: number?)
	scripted = if id and at then { id = id, at = at } else nil
end

function Place.water(x: number, z: number): (any, number)
	local place = Places.near(x, z, SHOW.Fade)
	if not place or not live[place.id] then
		return nil, 0
	end
	local far = math.sqrt((x - place.x) ^ 2 + (z - place.z) ^ 2)
	return place.water, math.clamp((Places.Radius + SHOW.Fade - far) / SHOW.Fade, 0, 1)
end

function Place.step(dt: number, now: number, eye: Vector3, under: boolean)
	asked = now
	slow -= dt
	if slow <= 0 then
		slow = 0.5
		for _, place in Places.List do
			local reach = Places.Radius + SHOW.Range
			local near = Places.on() and eye.Y < 60 and eye.Y > SHOW.Lowest and (place.x - eye.X) ^ 2 + (place.z - eye.Z) ^ 2 < reach * reach
			if near and not live[place.id] then
				bring(place)
				break -- one in half a second
			elseif not near and live[place.id] then
				send(place.id)
			end
		end
		local call, at = ReplicatedStorage:GetAttribute("DiveAnimal"), ReplicatedStorage:GetAttribute("DiveAnimalAt")
		if type(call) == "string" and typeof(at) == "Vector3" and call ~= called then
			called = call
			Place.guest(call:match("%a+") :: string, at)
		end
	end
	table.clear(parts)
	table.clear(frames)
	table.clear(bodies)
	stepGuests(now, if under then eye else nil)
	for _, l in live do
		if l.under ~= under then
			dip(l, under)
		end
		if not under then
			animals(l, now, eye, false)
			continue
		end
		flashes(l, now)
		animals(l, now, eye, true)
		for _, shoal in l.shoals do
			for _, f in shoal.fish do
				local a, b = fishAt(l, shoal.data, f.seed, now, now), fishAt(l, shoal.data, f.seed, now + 0.3, now)
				table.insert(parts, f.part)
				table.insert(frames, CFrame.lookAt(a, b) * CFrame.Angles(0, math.sin(now * 9 + f.seed) * 0.16, 0))
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Place.count(): number
	return #parts
end

function Place.start(parent: Instance)
	folder = parent
	Quality.OnChanged(function()
		for id in table.clone(live) do
			send(id) -- comes back at the new level within a second
		end
	end)
end

return Place
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveFilm', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: films the places under the sea: a slow camera, your own character swimming through the picture, the animals' blow in the middle, and how smoothly each place ran.
-- Dependencies: DivePlaces, DivePlace, SwimPose, DiveConfig, ElysiumUI. Client only; the server (DiveService, F2 menu) starts it.
-- Public: start(which, char, root, now, done) ("all" or a letter), running(), step(dt, root) (DiveClient, instead of swimming), pose(dt) -> pose, stop(), results -> { Reading }.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Stats = game:GetService("Stats")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Places = require(here:WaitForChild("DivePlaces")) :: any
local Place = require(here:WaitForChild("DivePlace")) :: any
local Pose = require(here:WaitForChild("SwimPose")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local Film = {}
local FILM = {
	Order = { "A", "Q", "O", "M", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "N", "P" },
	Settle = 2, Patience = 20, -- seconds a place has to stand before the picture opens; the longest it is waited for
	Fade = 0.5, Name = 3.2, -- seconds
	Lie = 1.36, -- how far the swimmer leans forward from upright (radians)
	Weave = 1.7, Pace = 0.85, Rise = 0.45, -- the way through the picture is no straight line: studs to either side, turns of that (radians a second), studs up and down
	Bend = 0.35, Bank = 0.42, -- the turning (radians a second) that bends the body fully; how far it then rolls (radians)
}

export type Reading = { id: string, name: string, fps: number, slow: number, worst: number, parts: number, memory: number, came: boolean }
Film.results = {} :: { Reading }

type Run = {
	list: { string }, at: number, t: number, waited: number, ready: boolean, loading: boolean, times: { number }, came: boolean,
	cover: Frame, title: TextLabel, gui: ScreenGui, hidden: { ScreenGui }, view: number, kind: Enum.CameraType, root: BasePart, home: CFrame, anchored: boolean, char: Model, lamp: any, arms: { BasePart },
}
local run: Run?
local pose, phase = Pose.new(), 0
local poseInput = { mode = "breast", phase = 0, speed = 6, turn = 0, strain = 0, stone = false }
local ended: (() -> ())? = nil

local function place(r: Run): any
	return Places.ById[r.list[r.at]]
end

local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end

function Film.running(): boolean
	return run ~= nil
end

function Film.stop()
	local r = run
	if not r then
		return
	end
	run = nil
	RunService:UnbindFromRenderStep("DiveFilm")
	Place.script(nil)
	r.gui:Destroy()
	for _, part in r.arms do
		part.LocalTransparencyModifier = 0
	end
	for _, gui in r.hidden do
		gui.Enabled = true
	end
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
	local camera = workspace.CurrentCamera
	camera.CameraType, camera.FieldOfView = r.kind, r.view
	if r.root.Parent then
		r.root.CFrame, r.root.Anchored = r.home, r.anchored
		r.char:SetAttribute("DiveLamp", r.lamp)
	end
	if ended then
		ended()
	end
end

local function report(r: Run)
	local p = place(r)
	local n, sum = #r.times, 0
	for _, t in r.times do
		sum += t
	end
	table.sort(r.times)
	local reading: Reading = {
		id = p.id, name = p.name, came = r.came,
		fps = n / math.max(sum, 1e-3), slow = 1000 * r.times[math.max(1, math.ceil(n * 0.99))], worst = 1000 * r.times[n],
		parts = Place.count(), memory = Stats:GetTotalMemoryUsageMb(),
	}
	table.insert(Film.results, reading)
	print(("[DiveFilm] %s %-22s %5.1f fps   slowest hundredth %5.1f ms   longest %5.1f ms   %d fish   %d MB%s"):format(
		reading.id, reading.name, reading.fps, reading.slow, reading.worst, reading.parts, reading.memory, if r.came then "" else "   ITS MODEL NEVER CAME"))
end

-- The camera, once a frame after every other camera script.
local function shoot(dt: number)
	local r = run
	if not r then
		return
	end
	local p = place(r)
	local f, camera = p.film, workspace.CurrentCamera
	local k = math.clamp(r.t / Places.Film, 0, 1)
	k += (smooth(k) - k) * 0.6 -- it starts and ends softly and drifts evenly between
	camera.CameraType, camera.FieldOfView = Enum.CameraType.Scriptable, f.view
	camera.CFrame = CFrame.lookAt(p.cf * f.from:Lerp(f.to, k), p.cf * f.look)
	if r.ready then
		table.insert(r.times, dt)
	end
	for _, part in r.arms do
		part.LocalTransparencyModifier = 1
	end
	local open = if r.ready then math.clamp(math.min(r.t, Places.Film - r.t) / FILM.Fade, 0, 1) else 0
	r.cover.BackgroundTransparency = open
	r.title.TextTransparency = 1 - open * math.clamp((FILM.Name - r.t) / FILM.Fade, 0, 1)
end

-- Is everything of this place there, with its pictures loaded?
local function waitFor(r: Run, dt: number)
	r.waited += dt
	local model = Place.standing(place(r).id)
	if model and not r.loading then
		r.loading = true
		local of = r.at
		task.spawn(function()
			pcall(ContentProvider.PreloadAsync, ContentProvider, { model })
			if run == r and r.at == of then
				r.came, r.waited = true, 0
			end
		end)
	end
	if r.came and r.waited > FILM.Settle or r.waited > FILM.Patience then
		r.ready, r.t = true, 0
		r.title.Text = place(r).name
	end
end

local function nextPlace(r: Run)
	report(r)
	r.at += 1
	r.t, r.waited, r.ready, r.loading, r.came = 0, 0, false, false, false
	table.clear(r.times)
	if r.at > #r.list then
		print(("[DiveFilm] done: %d places at %.1f o'clock"):format(#r.list, game:GetService("Lighting").ClockTime))
		Film.stop()
	end
end

function Film.step(dt: number, root: BasePart)
	local r = run
	if not r then
		return
	end
	if root ~= r.root then -- a new body: the old one is gone
		Film.stop()
		return
	end
	if r.ready then
		r.t += dt
		if r.t >= Places.Film then
			nextPlace(r)
			if not run then
				return
			end
		end
	else
		waitFor(r, dt)
	end
	local p = place(r)
	Place.script(p.id, r.t)
	local f = p.film
	local way = p.cf:VectorToWorldSpace(f.drift)
	local flat = math.sqrt(way.X * way.X + way.Z * way.Z)
	-- each stroke drives the body on and lets it slide, as in DiveMove; it weaves a little, leans into the bend and points where it goes
	local stroke = Config.Move.Pulse * math.sin(phase * 2 * math.pi - 5.4) / (2 * math.pi * Config.Move.Cycle.under) -- seconds ahead of an even pace
	local a = (r.t - Places.Mid) * FILM.Pace
	local side = Vector3.new(-way.Z, 0, way.X) / math.max(flat, 0.1)
	local speed = math.max(flat, 0.1)
	local slope = FILM.Weave * FILM.Pace * math.cos(a) / speed
	local at = p.cf * (f.swim + f.drift * (r.t - Places.Mid + stroke)) + side * FILM.Weave * math.sin(a) + Vector3.new(0, FILM.Rise * math.sin(a * 1.6), 0)
	local yaw = math.atan2(-way.X, -way.Z) - math.atan(slope)
	local bend = math.clamp(FILM.Weave * FILM.Pace * FILM.Pace * math.sin(a) / (speed * (1 + slope * slope)) / FILM.Bend, -1, 1)
	local rise = math.atan2(way.Y + FILM.Rise * FILM.Pace * 1.6 * math.cos(a * 1.6), speed)
	root.CFrame = CFrame.new(at) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(rise - FILM.Lie, 0, 0) * CFrame.Angles(0, bend * FILM.Bank, 0)
	phase = (phase + Config.Move.Cycle.under * dt) % 1
	poseInput.speed, poseInput.turn = way.Magnitude, bend
end

function Film.pose(dt: number): any
	poseInput.mode, poseInput.phase = "under", phase
	return Pose.update(pose, dt, poseInput)
end

-- done = told when the last place is filmed or the film is broken off
function Film.start(which: string, char: Model, root: BasePart, now: number, done: () -> ())
	Film.stop()
	if not Places.on() then
		warn("DiveFilm: ReplicatedStorage.DivePlaces is not there; run the arranger first")
		done()
		return
	end
	local list = if Places.ById[which] then { which } else table.clone(FILM.Order)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.IgnoreGuiInset, gui.ResetOnSpawn = "DiveFilm", 900, true, false
	local cover = Instance.new("Frame")
	cover.Size, cover.BackgroundColor3, cover.BorderSizePixel = UDim2.fromScale(1, 1), Color3.new(0, 0, 0), 0
	cover.Parent = gui
	local title = UI.text("Title", "", { Parent = gui, Position = UDim2.fromScale(0.04, 0.88), Size = UDim2.fromScale(0.6, 0.06), TextXAlignment = Enum.TextXAlignment.Left, TextTransparency = 1 })
	local hidden = {}
	local own = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, one in own:GetChildren() do
		if one:IsA("ScreenGui") and one.Enabled and one.Name ~= "DiveVeil" then
			one.Enabled = false
			table.insert(hidden, one)
		end
	end
	gui.Parent = own
	local arms = {} -- no drawn sword in the picture
	for _, name in { "EquippedWeapon", "OffHandWeapon" } do
		local held = char:FindFirstChild(name)
		for _, part in if held then held:GetDescendants() else {} do
			if part:IsA("BasePart") then
				table.insert(arms, part)
			end
		end
	end
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)
	local camera = workspace.CurrentCamera
	run = {
		list = list, at = 1, t = 0, waited = 0, ready = false, loading = false, times = {}, came = false, cover = cover, title = title, gui = gui, hidden = hidden,
		view = camera.FieldOfView, kind = camera.CameraType, root = root, home = root.CFrame, anchored = root.Anchored,
		char = char, lamp = char:GetAttribute("DiveLamp"), arms = arms,
	}
	root.Anchored = true -- on this screen only: for the server the body stays where it was, so no breath, cold or beast touches it
	char:SetAttribute("DiveLamp", now + #list * (Places.Film + FILM.Patience)) -- the diver's lamp burns all through
	ended = done
	table.clear(Film.results)
	RunService:BindToRenderStep("DiveFilm", Enum.RenderPriority.Last.Value, shoot)
end

return Film
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.InnerWater', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: picks the water somebody has to do with: the sea under the sky, one of the seas under the ground (Sea.at), or the water that stands inside a mine, all said in the words of Sea, so that the strokes, breath, cold and pressure are the same everywhere.
-- Dependencies: Sea; Mines.Data.<Site>.water; workspace.Mines.<Site> and the two copies in workspace.Passages.<Site> (attributes Origin, Water<n> = where basin n stands now, set by MineWorks); player attribute InCave.
-- Public: into(player?, position?) chooses the water for the calls that follow (nothing = the sea); pool() -> surface? (a mine's); below() -> "under" | "core"? (a sea under the ground); wet(player, position) -> surface?;
--   covers (false as well in a dry mine), height, level, depth, bed, current, region as in Sea.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any

local CFG = {
	Edge = 1, -- studs round a cell of the water's grid that still count as in it: the rock stands a little inside the grid
	Under = 3, -- and this far under its floor
	Over = 14, -- this high above the water it is known already: whoever falls in is caught at the surface
	Below = -1500, -- under this height the sea under the sky ends
	Rung = 3.2, -- studs: whoever is this near a ladder that hangs in the water climbs it and doesn't swim
	Region = "bay", -- still, sheltered water: how fast the cold climbs
}

local Inner = {}
local top: number?, floor = nil, 0
local sea, dry = Sea, false -- the open water that was chosen; whether there is none here
local data: { [string]: any } = {}
local bounds: { [any]: { number } } = {}

local function dataOf(site: string): any
	local found = data[site]
	if found == nil then
		local home = ReplicatedStorage:FindFirstChild("Mines")
		local all = home and home:FindFirstChild("Data")
		local m = all and all:FindFirstChild(site)
		found = m and (require :: any)(m) or false
		data[site] = found
	end
	return found
end

-- the box round all the water of one place, so that most questions end after six comparisons
local function rim(d: any): { number }
	local r = bounds[d]
	if not r then
		r = { math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge }
		for _, basin in d.water do
			local b = basin.boxes
			for i = 1, #b, 6 do
				for axis = 0, 2 do
					r[axis + 1] = math.min(r[axis + 1], b[i + axis])
					r[axis + 4] = math.max(r[axis + 4], b[i + axis] + b[i + axis + 3])
				end
			end
		end
		bounds[d] = r
	end
	return r
end

-- the surface and the floor of the water in one standing model at this place; the third is true for whoever is at a ladder of it
local function look(site: string, model: Instance?, p: Vector3): (number?, number, boolean?)
	local origin = model and model:GetAttribute("Origin")
	local d = typeof(origin) == "CFrame" and dataOf(site)
	if not model or not d or not d.water or #d.water == 0 then return nil, 0 end
	local q = (origin :: CFrame):PointToObjectSpace(p)
	local e, r = CFG.Edge, rim(d)
	if q.X < r[1] - e or q.X > r[4] + e or q.Z < r[3] - e or q.Z > r[6] + e or q.Y < r[2] - CFG.Under or q.Y > r[5] + CFG.Over then return nil, 0 end
	local rungs = model:FindFirstChild("Ladders")
	for _, t in rungs and rungs:GetChildren() or {} do
		local at = (t :: BasePart).Position
		if (t :: BasePart).CanCollide and p.Y > at.Y - (t :: BasePart).Size.Y / 2 - 1 and (p.X - at.X) ^ 2 + (p.Z - at.Z) ^ 2 < CFG.Rung ^ 2 then return nil, 0, true end
	end
	for n, basin in d.water do
		local now = model:GetAttribute("Water" .. n)
		local level = if type(now) == "number" then now else basin.level
		if q.Y > level + CFG.Over or type(basin.dry) == "number" and level <= basin.dry + 0.5 then continue end
		local b, low, high, inside = basin.boxes, math.huge, -math.huge, false
		for i = 1, #b, 6 do
			if q.X > b[i] - e and q.X < b[i] + b[i + 3] + e and q.Z > b[i + 2] - e and q.Z < b[i + 2] + b[i + 5] + e then
				local from, to = b[i + 1], b[i + 1] + b[i + 4]
				if from < level then
					low, high = math.min(low, from), math.max(high, to)
					inside = inside or q.Y > from - CFG.Under and q.Y < to + e
				end
			end
		end
		-- in the water, or over an open pool of it; a dry hall under or beside the water is neither
		if inside or high >= level - 0.5 and high > -math.huge and q.Y >= level then
			local y = (origin :: CFrame).Y
			return level + y, low + y
		end
	end
	return nil, 0
end

-- The mine the player is in, then the ways between the mines: each of those stands twice, and its first steps still count as the mine behind it
-- (InCave also comes up to half a second late), so the place itself says which water it is.
local function find(player: Player, p: Vector3): (number?, number)
	local site = player:GetAttribute("InCave")
	local all = workspace:FindFirstChild("Mines")
	if type(site) == "string" then
		local y, low, climbs = look(site, all and all:FindFirstChild(site), p)
		if y or climbs then return y, low end
	end
	local ways = workspace:FindFirstChild("Passages")
	for _, way in ways and ways:GetChildren() or {} do
		for _, copy in way:GetChildren() do
			local y, low, climbs = look(way.Name, copy, p)
			if y or climbs then return y, low end
		end
	end
	return nil, 0
end

function Inner.into(player: Player?, p: Vector3?)
	top, sea, dry = nil, Sea, false
	if not p then return end
	local cave = player and player:GetAttribute("InCave")
	if player and cave then
		top, floor = find(player, p)
		if top then return end
	end
	if p.Y > CFG.Below then
		dry = cave ~= nil
	elseif Sea.at then
		sea = Sea.at(p.Y)
		dry = type(cave) == "string" and cave ~= "Below" -- in a mine as deep as that
	else
		dry = true -- an older sea knows nothing of the waters below: there the engine's own swimming stands
	end
end

function Inner.below(): string? return if top == nil and sea ~= Sea then sea.id else nil end

function Inner.pool(): number? return top end

function Inner.wet(player: Player, p: Vector3): number?
	local y = find(player, p)
	return y and p.Y < y and y or nil
end

function Inner.covers(x: number, z: number): boolean return top ~= nil or not dry and sea.covers(x, z) end
function Inner.height(x: number, z: number, now: number): number return top or sea.height(x, z, now) end
function Inner.level(x: number, z: number, now: number): number return top or sea.level(x, z, now) end
function Inner.depth(x: number, z: number, now: number): number return if top then top - floor else sea.depth(x, z, now) end
function Inner.bed(x: number, z: number): number return if top then floor else sea.bed(x, z) end
function Inner.region(x: number, z: number): string return if top then CFG.Region else sea.region(x, z) end
function Inner.current(x: number, z: number, now: number): (number, number)
	if top then return 0, 0 end
	return sea.current(x, z, now)
end

return Inner
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveSites', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the eight dive sites: where they lie, who holds them, what stands there, what can be taken, where air is caught and where eels wait (data only).
-- Dependencies: DiveConfig, DiveGround (the land of the open sea), DivePlaces (the ground under the new places), DivePlaceFinds (what lies in them). Heights follow Sea.bed, so the sea's own numbers stay true. The site models are built from this same list (diving/model/).
-- Public: .Sites, .ById, .Kinds (finds), .near(x, z, reach) -> Site?, .place(site, x, z) -> world x, z; .floor(x, z, bed) -> y; .ground(x, z, bed) -> y (the same, but with the hills and terraces of the new places); .inside(site, x, z) -> boolean (does the leviathan of a held place hear you there?); .air(site, x, y, z) -> boolean

export type Find = { kind: string, x: number, y: number, z: number } -- studs from the middle of the site; y above its floor
export type Site = {
	id: string, name: string, line: string?, region: string?,
	x: number, z: number, yaw: number, floor: number, radius: number,
	guard: string?, -- the leviathan that comes for whoever is heard there, until she lets go or is slain (LeviathanData ids)
	laid: boolean?, -- one of the new places: heights are counted from its own middle, not from the levelled ground
	model: string, finds: { Find }, air: { { x: number, y: number, z: number, r: number } }, eels: { { x: number, y: number, z: number, yaw: number } },
	glow: { { x: number, y: number, z: number, tint: number } }?, -- where the reef's living light is strongest (tint of ElysiumTheme.Dive.Life.Glow); printed by model/build.py
}

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local Places = require((script.Parent :: any):WaitForChild("DivePlaces")) :: any
local Ground = require((script.Parent :: any):WaitForChild("DiveGround")) :: any
local Laid = require((script.Parent :: any):WaitForChild("DivePlaceFinds")) :: any

local Sites = {}
Sites.Edge = 120 -- studs over which the levelled ground runs out into the sea's own

-- hold = seconds to work it loose; sealed = a diver's hook helps; hand = where a hand takes it, in the model's own space (front = it opens towards its -Z); items = id, least, most, chance
Sites.Kinds = {
	amphorae = { name = "Amphorae", hold = 0.8, items = { { "DrownedAmphora", 1, 3, 1 } } },
	iron = { name = "Ship's iron", hold = 1.4, sealed = true, items = { { "OldShipIron", 3, 7, 1 } } },
	oak = { name = "Black timber", hold = 1.6, sealed = true, items = { { "BogOak", 2, 4, 1 } } },
	copper = { name = "Copper plates", hold = 1.6, sealed = true, items = { { "CopperSheathing", 2, 5, 1 } } },
	cask = { name = "Sealed cask", hold = 1, items = { { "SealedCask", 1, 1, 1 } } },
	bell = { name = "Ship's bell", hold = 3, sealed = true, items = { { "ShipsBell", 1, 1, 1 } } },
	chest = { name = "Drowned chest", hand = { 0, 1.95, 0, front = true }, hold = 2.6, sealed = true, items = { { "PathCoin", 10, 26, 1 }, { "OldHackSilver", 1, 4, 0.7 }, { "BoneScrimshaw", 1, 1, 0.35 }, { "SeaPearl", 1, 2, 0.3 } } },
	silver = { name = "Hack-silver", hold = 0.6, items = { { "OldHackSilver", 2, 6, 1 } } },
	red = { name = "Red coral", hold = 1.1, items = { { "RedCoral", 1, 3, 1 } } },
	clam = { name = "Giant clam", hand = { 0, 2.1, -0.7, front = true }, hold = 1.8, sealed = true, items = { { "SeaPearl", 1, 2, 1 }, { "BlackPearl", 1, 1, 0.22 } } },
	dark_clam = { name = "Black clam", hand = { 0, 2.1, -0.7, front = true }, hold = 2.2, sealed = true, items = { { "BlackPearl", 1, 2, 1 }, { "AbyssalPearl", 1, 1, 0.04 } } },
	glass = { name = "Storm-glass", hold = 1.2, items = { { "StormGlass", 1, 2, 1 } } },
	toll = { name = "Tolled coins", hold = 1, robbed = true, items = { { "TollCoin", 4, 12, 1 } } },
	idol = { name = "Lapis votive", hand = { 0, 2, 0 }, hold = 3.5, robbed = true, items = { { "LapisIdol", 1, 1, 1 } } },
	hoard = { name = "What she kept", hand = { 0, 1.9, 0 }, hold = 4, sealed = true, items = { { "PathCoin", 40, 90, 1 }, { "OldHackSilver", 3, 8, 1 }, { "BlackPearl", 1, 2, 0.7 }, { "StormGlass", 1, 2, 0.5 }, { "LapisIdol", 1, 1, 0.12 }, { "AbyssalPearl", 1, 1, 0.12 } } }, -- only where a leviathan holds the place
	name = { name = "A sailor's name", hold = 0.8, given = true, items = { { "DrownedName", 1, 1, 1 } } }, -- given: never counts as taking
} :: { [string]: { name: string, hold: number, hand: any?, sealed: boolean?, robbed: boolean?, given: boolean?, items: { { any } } } }

local function f(kind: string, x: number, y: number, z: number): Find
	return { kind = kind, x = x, y = y, z = z }
end

Sites.Sites = {
	{ -- at the lowest water it falls dry for a while and can be walked: the place to learn
		id = "street", name = "The Drowned Street", line = "Doors on both sides, all of them open.", region = "orchard",
		x = -10340, z = -1180, yaw = 0.35, floor = -22, radius = 120, model = "Street",
		finds = { f("amphorae", -14, 0, 22), f("amphorae", 17, 0, -30), f("iron", 12, 0, 44), f("chest", -22, 0, -46), f("silver", 21, 0, 8), f("clam", -4, 0, 66), f("name", -20, 0, 4) },
		air = {}, eels = { { x = 24, y = 0.2, z = -14, yaw = 1.6 } },
	},
	{
		id = "barge", name = "The Wine Barge", line = "She went down full. Nobody drank.", region = "orchard",
		x = -9842, z = 2895, yaw = -0.7, floor = -45, radius = 110, model = "Barge",
		finds = { f("amphorae", 0, 0.6, 6), f("amphorae", -8, 0, 16), f("amphorae", 12, 0, -10), f("oak", 5, 0.9, 24), f("iron", -10, 0, -22), f("bell", 2, 5, -30), f("name", 9, 0, 34) },
		air = { { x = 0, y = 7, z = 14, r = 5 } }, eels = { { x = -13, y = 0.2, z = 2, yaw = -1.6 } },
	},
	{
		id = "gardens", name = "The Pearl Gardens", line = "The merfolk count them. They will not say why.", guard = "Labbu", region = "reefs",
		x = 14420, z = -7180, yaw = 0, floor = -62, radius = 150, model = "Gardens",
		finds = { f("clam", 18, 0, 12), f("clam", -26, 0, 30), f("clam", 44, 0, -34), f("clam", -52, 0, -18), f("red", 30, 0, 47), f("red", -19, 0, -52), f("red", 57, 0, 2), f("dark_clam", -70, 0, -60), f("hoard", 4, 0, -14) },
		glow = { { x = -52, y = 11, z = -63, tint = 1 }, { x = 79, y = 9, z = 48, tint = 1 }, { x = 16, y = 12, z = 60, tint = 2 }, { x = 51, y = 9, z = 80, tint = 1 }, { x = 46, y = 10, z = 36, tint = 1 }, { x = -41, y = 10, z = 46, tint = 2 }, { x = 77, y = 20, z = -52, tint = 1 }, { x = 51, y = 4, z = -12, tint = 1 }, { x = 54, y = 4, z = -56, tint = 1 }, { x = -41, y = 3, z = -4, tint = 2 }, { x = -35, y = 2, z = -89, tint = 2 }, { x = -80, y = 3, z = -7, tint = 1 } },
		air = {}, eels = { { x = 40, y = 0.2, z = 52, yaw = 2.4 }, { x = -46, y = 0.2, z = -30, yaw = -0.8 } },
	},
	{
		id = "jaeger", name = "The Broken Jaeger", line = "Siren's End buries its ships loudly. Not this one.", region = "cradle",
		x = 6120, z = -3890, yaw = 0.5, floor = -89, radius = 150, model = "Jaeger",
		finds = { f("chest", 2, 1, 27), f("iron", -16, 0, 8), f("cask", 7, 2, -12), f("cask", -11, 0, 36), f("copper", 14, 0, 18), f("bell", 0, 1.5, -34), f("oak", -6, 1, -26), f("name", 4, 1, 34), f("name", -20, 0, -16) },
		air = { { x = 1, y = 13, z = 31, r = 5 } }, eels = { { x = 15, y = 0.2, z = -4, yaw = 1.5 }, { x = -17, y = 0.2, z = 25, yaw = -1.7 } },
	},
	{ -- the walking island crossed it once, and lies on it when she is not walking
		id = "press", name = "The Drowned Press", line = "Kishar walked over it once. The cellars held.", guard = "Kishar", region = "orchard",
		x = -15500, z = -3700, yaw = 0.2, floor = -136, radius = 160, model = "Press",
		finds = { f("hoard", 0, -1, -6), f("amphorae", -18, 0, 12), f("amphorae", -22, 0, 18), f("amphorae", 16, 0, 26), f("cask", 24, 0, -14), f("chest", 30, 0, 8), f("dark_clam", -46, 0, -40), f("red", -34, 0, 36), f("oak", 12, 0, -34), f("name", 6, 0, 16), f("name", -10, 0, -28) },
		air = { { x = 0, y = 9, z = -18, r = 6 } }, eels = { { x = -28, y = 0.2, z = -8, yaw = -1.2 } },
	},
	{ -- at full ebb the stream here is stronger than a swimmer
		id = "toll", name = "The Toll Fleet", line = "Three captains would not pay StormWall. The storm collected.", guard = "Lotan", region = "storm",
		x = -18893, z = -4500, yaw = 1.2, floor = -112, radius = 180, model = "TollFleet",
		finds = { f("glass", 26, 0, 10), f("glass", -34, 0, -22), f("glass", 6, 0, 58), f("copper", 40, 2, -30), f("copper", -48, 0.1, 26), f("chest", 52, 1, -8), f("chest", -20, 0, 44), f("silver", 8, 0, -48), f("name", 44, 1, 2), f("hoard", 14, 0, 4) },
		air = { { x = -44, y = 9, z = 30, r = 5 } }, eels = { { x = 30, y = 0.2, z = -26, yaw = 0.4 } },
	},
	{
		id = "grave", name = "The White Grave", line = "The cold kept them. Knock on the ice and they look up.", guard = "Shaqum", region = "north",
		x = -998, z = -14825, yaw = -0.3, floor = -79, radius = 130, model = "Grave",
		finds = { f("oak", -8, -0.1, 12), f("oak", 6, 0, -20), f("silver", 1, -1.4, 4), f("silver", -3, -1.2, -8), f("hoard", 0, -0.2, 30), f("iron", 12, 0, 20), f("name", -5, 1, 18), f("name", 4, 1, 22), f("name", -2, 0, -28) },
		air = {}, eels = {},
	},
	{ -- the coin, the fish and the name of twelve hundred years of sailors
		id = "offering", name = "The Offering Floor", line = "Everything here was given.", guard = "Nuru", region = "south",
		x = 7077, z = 13775, yaw = 0, floor = -178, radius = 170, model = "Offering",
		finds = { f("toll", 0, 1, 0), f("toll", 22, 1, 26), f("toll", -28, 1, 18), f("toll", -16, -0.3, -34), f("idol", 0, 6, -62), f("hoard", 30, 0, -40), f("dark_clam", 58, 0, 34), f("dark_clam", -64, 0, -12), f("red", 40, 8, -44) },
		air = { { x = 0, y = 17, z = -58, r = 7 } }, eels = {},
	},
} :: { Site }

Sites.ById = {} :: { [string]: Site }
for _, site in Sites.Sites do
	Sites.ById[site.id] = site
end

-- Once the new places stand in the game, finds, eels and air lie as their models have them, and the nine that never were a site become one.
local settled = false
local function settle()
	settled = true
	for _, place in Places.List do
		local has = Laid[place.id]
		if has then
			local site = place.site and Sites.ById[place.site]
			if not site then
				site = { id = place.id, name = place.name, x = place.x, z = place.z, yaw = place.yaw, floor = 0, radius = 0, model = "", finds = {}, air = {}, eels = {} } :: Site
				Sites.ById[place.id] = site
				table.insert(Sites.Sites, site)
			end
			site.laid, site.floor, site.radius = true, place.y, Places.Radius
			site.finds, site.eels, site.air = has.finds, has.eels, has.air
		end
	end
end

function Sites.near(x: number, z: number, reach: number): Site?
	if not settled and Places.on() then
		settle()
	end
	for _, site in Sites.Sites do
		local r = site.radius + reach
		if (x - site.x) ^ 2 + (z - site.z) ^ 2 < r * r then
			return site
		end
	end
	return nil
end

-- A place given in the site's own space, in the world.
function Sites.place(site: Site, x: number, z: number): (number, number)
	local c, s = math.cos(site.yaw), math.sin(site.yaw)
	return site.x + x * c + z * s, site.z - x * s + z * c
end

-- The sea floor there: the sea's own bed, levelled where a site stands, so that wreck, finds and sand meet.
-- A place of the new kind keeps its own fish, animals and plants: what the open sea sows stays away from it.
function Sites.kept(x: number, z: number, reach: number): boolean
	return Places.on() and Places.near(x, z, reach) ~= nil
end

function Sites.floor(x: number, z: number, bed: number): number
	bed = Ground.y(x, z, bed)
	if Places.on() and Places.near(x, z, Places.Edge) then
		return Places.floor(x, z, bed)
	end
	local site = Sites.near(x, z, Sites.Edge)
	if not site then
		return bed
	end
	local far = math.sqrt((x - site.x) ^ 2 + (z - site.z) ^ 2)
	local k = math.clamp((site.radius + Sites.Edge - far) / (Sites.Edge + site.radius * 0.3), 0, 1)
	k = k * k * (3 - 2 * k)
	return bed + (site.floor - bed) * k
end

local GRID = { Cell = 8, Wide = 30, Deep = 23, X = -120, Z = 47, Zero = 80 } -- how game-places/lay_finds.py wrote it
function Sites.ground(x: number, z: number, bed: number): number
	local place = Places.on() and Places.near(x, z, 0)
	local map = place and Laid[place.id]
	if place and map then
		local c, s, dx, dz = math.cos(place.yaw), math.sin(place.yaw), x - place.x, z - place.z
		local i, j = math.floor((dx * c - dz * s - GRID.X) / GRID.Cell), math.floor((GRID.Z - dx * s - dz * c) / GRID.Cell)
		if i >= 0 and i < GRID.Wide and j >= 0 and j < GRID.Deep then
			local letter = string.byte(map.ground, j * GRID.Wide + i + 1)
			if letter > 33 then
				return place.y + letter - GRID.Zero
			end
		end
	end
	return Sites.floor(x, z, bed)
end

-- Is this inside the part of a held place that its leviathan listens to?
function Sites.inside(site: Site, x: number, z: number): boolean
	local r = site.radius * Config.Guard.Inside
	return (x - site.x) ^ 2 + (z - site.z) ^ 2 < r * r
end

-- Air caught under a deck or a vault: a mouth inside it breathes.
function Sites.air(site: Site, x: number, y: number, z: number): boolean
	for _, pocket in site.air do
		local px, pz = Sites.place(site, pocket.x, pocket.z)
		if (x - px) ^ 2 + (y - site.floor - pocket.y) ^ 2 + (z - pz) ^ 2 < pocket.r * pocket.r then
			return true
		end
	end
	return false
end

return Sites
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveItems', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what a diver finds and what a diver wears, in ItemData's shape, with crafting recipes and guide values.
-- Dependencies: none. ItemData merges .Items (patch marker [ElysiumDiving]), so pack, F2 menu, market and GiveItem see them.
-- Public: .Items { [id] = def }, .Finds { [id] = true } (what a lift bladder may carry), .Value { [id] = gold }, .Recipes (RecipeConfig.Crafting rows),
--   .Opens { [id] = { { id, least, most } } }.

local M = {}
M.Items = {} :: { [string]: any }
M.Finds = {} :: { [string]: boolean }
M.Value = {} :: { [string]: number }

local function find(id: string, name: string, rarity: string, icon: string, color: string, weight: number, value: number, stack: number, desc: string)
	M.Items[id] = { name = name, kind = "material", rarity = rarity, stack = stack, weight = weight, icon = icon, iconColor = Color3.fromHex(color), caption = "From the seabed", desc = desc }
	M.Finds[id], M.Value[id] = true, value
end
-- BogOak, CopperSheathing and ShipsBell are the names the ships' upgrades ask for.
find("OldShipIron", "Old Ship Iron", "common", "bar", "#6B5A4E", 2.5, 14, 20, "Nails and knees from a drowned hull. The rust is only skin deep. It smelts like any other iron.")
find("BogOak", "Black Bog-oak", "uncommon", "bar", "#2B2622", 4, 38, 20, "Ship's oak that lay so long in the dark it turned black and hard as horn. Shipwrights ask for it by name.")
find("CopperSheathing", "Copper Sheathing", "uncommon", "bar", "#6F9A86", 3, 32, 20, "Green plates from below a waterline. Worms do not like the taste.")
find("ShipsBell", "Ship's Bell", "rare", "charm", "#8A7A52", 14, 420, 1, "The name on it is still readable. Somewhere a harbour stopped ringing back.")
find("SealedCask", "Sealed Oil Cask", "uncommon", "bag", "#5D4B3C", 12, 90, 3, "Dwarf whale oil, still tight after all these years. Open it on dry ground.")
find("DrownedAmphora", "Drowned Amphora", "common", "flask", "#A2745A", 5, 45, 5, "Orchard clay with the stopper waxed in. Something moves inside when you tilt it.")
find("RedCoral", "Red Coral", "uncommon", "horn", "#8E3B3A", 0.6, 60, 20, "It grows a finger's width in a lifetime, and only where the light is almost gone.")
find("BlackPearl", "Black Pearl", "rare", "gem", "#3E4650", 0.1, 380, 10, "Clams below the light make these. Hold it to a lamp and there is green in it.")
find("StormGlass", "Storm-glass", "rare", "gem", "#8FB4C6", 1, 260, 10, "Lightning went into the sand here and stayed. It hums before bad weather.")
find("OldHackSilver", "Drowned Hack-silver", "uncommon", "coin", "#A9ABA6", 1.5, 110, 20, "Arm rings and coins chopped up for their weight. Nobody asked the silver whose it was.")
find("BoneScrimshaw", "Sailor's Scrimshaw", "rare", "bone", "#C9BFA6", 0.8, 210, 5, "A dwarf whale's tooth, carved on a long watch: a door, a table, a plate set for one.")
find("TollCoin", "Tolled Coin", "rare", "coin", "#B9A36A", 0.2, 150, 50, "Given to the sea with a fish and a name. It was never yours.")
find("LapisIdol", "Lapis Votive", "legendary", "charm", "#2F4F86", 3, 1900, 1, "A small blue figure with its hands folded. Its eyes are shell, and they are very patient.")
find("AbyssalPearl", "Pearl of the Black Water", "legendary", "gem", "#CFE3EA", 0.2, 2600, 1, "It gives a little cold light of its own. It is brighter on the ebb.")

-- "I will return your dead to your waters with proper words."
M.Items.DrownedName = {
	name = "Name of the Drowned", kind = "quest", rarity = "rare", stack = 10, weight = 0.1, icon = "charm", iconColor = Color3.fromHex("#9AA7A2"), caption = "A sailor's name-tag",
	desc = "A bone tag with a name cut into it. Say the words over deep water and let it go. Or sell it; there are people who buy names.",
}
M.Value.DrownedName = 160

local function gear(id: string, name: string, kind: string, rarity: string, icon: string, color: string, weight: number, value: number, stack: number, caption: string, desc: string)
	M.Items[id] = { name = name, kind = kind, rarity = rarity, stack = stack, weight = weight, icon = icon, iconColor = Color3.fromHex(color), caption = caption, desc = desc, dive = if kind == "consumable" then id else nil }
	M.Value[id] = value
end
gear("DivingStone", "Diving Stone", "consumable", "common", "ore", "#77736A", 4, 12, 5, "Diver's kit", "Flat, smooth, with a hole for the rope. Take it in your arms and you are at the bottom before you have used a breath. It stays there.")
gear("DiversLamp", "Diver's Lamp", "consumable", "uncommon", "flask", "#7A1F1A", 3, 140, 1, "Diver's kit · burns Dwarf Whale Oil", "Whale oil burns dark red under water and does not go out until it is gone. Eels hate it. Larger things are drawn to it.")
gear("DiversHook", "Diver's Hook", "material", "uncommon", "pick", "#6E6A5E", 2.5, 90, 1, "Diver's kit · carried", "Short, flat and mean. What the sea has sealed opens in less than half the time.")
gear("LiftBladder", "Lift Bladder", "consumable", "common", "bag", "#A38B6A", 0.6, 25, 10, "Diver's kit", "Tie it to the heaviest thing you found and let go. It rises to the surface and bobs there for whoever gets to it first.")
gear("AirBladder", "Air Bladder", "consumable", "uncommon", "bag", "#B79F7C", 0.6, 45, 5, "Diver's kit", "A goat's bladder full of morning air. One long breath, twenty seconds, tastes of goat.")
gear("GooseGrease", "Goose Grease", "consumable", "common", "flask", "#D8CFA8", 0.4, 18, 10, "Diver's kit", "Rubbed on thick. The cold needs twice as long to find you. So do your friends.")
gear("Lungwort", "Lungwort Tea", "consumable", "uncommon", "flask", "#6E8C6A", 0.4, 40, 10, "Diver's kit", "Bitter and grey-green. For five minutes the chest feels one size larger.")
gear("SaltDrakeSkins", "Salt-drake Skins", "material", "rare", "hide", "#3F5358", 6, 900, 1, "Diver's kit · carried, worn in the water", "Cut from the medium beasts of the Cradle and sewn with sinew. Sixty studs deeper before the sea begins to lean on you.")
gear("DeepSkins", "Deepwalker's Skins", "material", "legendary", "hide", "#22303A", 8, 4800, 1, "Diver's kit · carried, worn in the water", "Drake skin over black coral rings, as the divers of the deep-water clergy wear. The Black lets you in. It does not promise to let you out.")

M.Opens = {
	SealedCask = { { "WhaleOil", 6, 10 } },
	DrownedAmphora = { { "PathCoin", 1, 4 }, { "SeaPearl", 0, 1 } },
}
M.Items.SealedCask.dive, M.Items.DrownedAmphora.dive, M.Items.DrownedName.dive = "Open", "Open", "Name"

local COMPONENT = function(item: string) return { { type = "component", item = item } } end
M.Recipes = {
	{ output = "DivingStone", level = 1, xp = 8, category = "Diving", materials = { { "Comp_ClothWrap", 1 } }, unlock = { { type = "starter" } } },
	{ output = "GooseGrease", qty = 2, level = 4, xp = 16, category = "Diving", materials = { { "WhaleOil", 1 }, { "Comp_ClothWrap", 1 } }, unlock = { { type = "starter" } } },
	{ output = "LiftBladder", qty = 2, level = 6, xp = 22, category = "Diving", materials = { { "Comp_LeatherStrap", 1 }, { "Comp_ClothWrap", 1 } }, unlock = COMPONENT("Comp_LeatherStrap") },
	{ output = "AirBladder", level = 10, xp = 34, category = "Diving", materials = { { "Comp_LeatherStrap", 2 } }, unlock = COMPONENT("Comp_LeatherStrap") },
	{ output = "DiversHook", level = 12, xp = 44, category = "Diving", materials = { { "OldShipIron", 4 }, { "Comp_LeatherStrap", 1 } }, unlock = COMPONENT("OldShipIron") },
	{ output = "DiversLamp", level = 16, xp = 58, category = "Diving", materials = { { "CopperSheathing", 2 }, { "WhaleOil", 1 }, { "Comp_LeatherStrap", 1 } }, unlock = COMPONENT("CopperSheathing") },
	{ output = "Lungwort", qty = 2, level = 18, xp = 60, category = "Diving", materials = { { "SeaCoral", 2 }, { "Comp_ClothWrap", 1 } }, unlock = COMPONENT("SeaCoral") },
	{ output = "SaltDrakeSkins", level = 30, xp = 140, category = "Diving", materials = { { "Comp_LeatherStrap", 8 }, { "RedCoral", 4 }, { "WhaleOil", 4 } }, unlock = COMPONENT("RedCoral") },
	{ output = "DeepSkins", level = 55, xp = 420, category = "Diving", materials = { { "SaltDrakeSkins", 1 }, { "BlackPearl", 6 }, { "StormGlass", 3 }, { "RedCoral", 10 } }, unlock = COMPONENT("BlackPearl") },
}
-- old iron is straightened and forged into bars like any other
table.insert(M.Recipes, { output = "Bar_Iron", level = 8, xp = 20, category = "Diving", materials = { { "OldShipIron", 2 } }, unlock = COMPONENT("OldShipIron") })
for _, row in M.Recipes do
	(row :: any).graded = false -- a stone is a stone: kit has no grades, so its id stays the same in every pack
end

return M
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveLook', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what the eye sees and the ear hears below the surface: fog that closes, colour that goes, light from above, motes, muffled sound.
-- Dependencies: DivePlace (a place's own water), DiveConfig, DiveRules (band), ElysiumTheme.Dive, QualityService, Sea. Client only. Takes the sky's Atmosphere away while the eye is under, because plain fog can close and air cannot.
-- Public: start(), step(dt, under, depth, now), light() -> 0..1 share of daylight at the eye, shadow(seconds) (a leviathan comes).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Rules = require(here:WaitForChild("DiveRules")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local roof = ReplicatedStorage:WaitForChild("AshRoof", 5)
local AshRoof = (if roof then require(roof) else { light = 0 }) :: any -- [ElysiumAshRoof] the ash thread's; a place without it has no ash
local Place = require(here:WaitForChild("DivePlace")) :: any
local Players = game:GetService("Players")
local LOOK, BANDS = Config.Look, Config.Bands

local Look = {}
local WALL = { Sides = 8, Radius = 400, High = 1100, Over = 6, Thick = 20 } -- its top stands this far over the water, whatever the depth; nobody sees further than 230 studs, and the closer it stands the more land it hides
local SHAFT = { Length = 90, Most = 170, Wide = 15, Foot = 0.35, Spread = 60, Again = 17, Soft = 4, Pulse = 0.35, Layers = 6, Strong = 0.2, Steps = 500 } -- a shaft is several strips, one inside the other: so its sides fade without a picture. Wide at the waves, Foot = the share of that at its lower end; it lives about Again seconds, comes and goes in Soft, and breathes at Pulse
local PATCH = { Up = 30, Lean = Vector3.new(16, -90, 9).Unit, Angle = 26, Range = 60, Strong = 2.6, Deep = 75, Cut = 0.75, Drift = 0.9, Turn = 0.1 } -- where a shaft comes down it lies as a soft patch of sun on sand, backs and divers: its lamp hangs Up studs over the eye; gone at Deep studs; a large body takes up to Cut of the shaft it swims into; studs a second the shafts wander; seconds between two looks at one lamp: a light that moves makes the engine light its whole surroundings anew
local ROOF = { Up = 9, Wide = 2040, Pale = 0.3 } -- a plate over the waves: studs above the water, its width, and how much paler than the fog it is. Without it the sky stands in every clear spot of the surface

local VEIL = { Bright = 0.26, Dark = 0.34, Full = 1, Level = 2.2, Turn = 0.5, Tall = 2.4, Most = 0.65 } -- the water in the picture: how strongly its brightest tone lies over what is above the eye's own height and its darkest over what is below; share of its far distance at which nothing is seen; which of its four tones stands straight ahead, and how far (radians) the look turns for the next one; the sheet's height in pictures, and how far of one it slides as the look goes up and down: so the light stays above, whichever way one looks
-- The open sea has such water too, by region (ElysiumTheme.Dive.Water): from NightFrom to NightFull studs its tones go over into those of the deep. Dark, Tint = the veil's lower half and the whole picture's tint there, against a place; Soft = seconds to the next region's water.
local OPEN = { NightFrom = 50, NightFull = 140, Dark = 0.6, Tint = 0.45, Soft = 2.5, Every = 0.2, Shaft = 1.5, ShaftLeast = 0.5, ShaftGoes = { 110, 165 }, Far = 2.1, Eyes = 1.3 } -- Shaft = how much stronger the shafts stand than at a place, and the least of their light until they go between those depths; every other one stands Far times as far off; each sea has its own share of them (rays). Eyes = the faint light round a diver down there, so that the ground at hand is a little lighter than the rest

local shown = 0 -- 0 air, 1 water
local light = 1
local shade = { at = -math.huge, long = 1 } -- a leviathan going over: when it is there, how long it takes to come
local air: Atmosphere?
local kept: { fogEnd: number, fogStart: number, fogColor: Color3 }?
local colour: ColorCorrectionEffect?
local muffle: EqualizerSoundEffect?
local walls, stands, wallAt = {} :: { BasePart }, {} :: { CFrame }, {} :: { CFrame }
local roof: Part?
local motes: ParticleEmitter?
local eyes: PointLight? -- so faint that it only gives shapes back
local nest: Part? -- an unseen part at the eye that carries motes and shafts
local veil: { gui: ScreenGui, sheet: Frame, line: UIGradient }?
local ownWater: any, ownShare = nil, 0 -- the place whose water this is
local painted: { Color3 | number }? = nil -- what the veil and the motes were last set to
type Water = { tones: { Color3 }, shaft: Color3, mote: Color3, dark: number, rays: number, deep: number } -- deep = 0 in the light .. 1 where the day ends
local open: Water? = nil -- the water of the open sea at the eye, as it is now
local openFor, openLast = 0, 0 -- seconds since it was last worked out; when the eye was last under water
local shafts: { { sun: SpotLight?, lamp: Attachment?, turn: number, strong: number, tone: Color3?, cut: number, from: number, strips: { Beam }, a: Attachment, b: Attachment, x: number, z: number, at: number } } = {}

-- Walls around the eye and a plate below: beyond the fog the sky must not show. Plain blocks, not one round mesh:
-- the engine leaves out what stands behind a block, and that is the whole land with all its forests.
local function buildWalls()
	local wide = 2 * WALL.Radius * math.tan(math.pi / WALL.Sides) + WALL.Thick
	for i = 1, WALL.Sides + 1 do
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = "DiveWall", true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		if i <= WALL.Sides then
			p.Size = Vector3.new(wide, WALL.High, WALL.Thick)
			stands[i] = CFrame.Angles(0, i / WALL.Sides * math.pi * 2, 0) * CFrame.new(0, WALL.Over - WALL.High / 2, -WALL.Radius)
		else
			p.Size = Vector3.new(2 * WALL.Radius, WALL.Thick, 2 * WALL.Radius)
			stands[i] = CFrame.new(0, WALL.Over - WALL.High, 0)
		end
		walls[i], wallAt[i] = p, stands[i]
	end
end

-- In the seas under the ground there is no sky and no sun to take away: only their mist gives way to the water's own colour, and comes back.
local mist: { from: number, to: number, tone: Color3 }?
local function sink(tone: Color3?)
	if tone then
		mist = mist or { from = Lighting.FogStart, to = Lighting.FogEnd, tone = Lighting.FogColor }
		Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = 0, LOOK.Below, tone
	elseif mist then
		Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = mist.from, mist.to, mist.tone
		mist = nil
	end
end

local function dive()
	local found = Lighting:FindFirstChildOfClass("Atmosphere")
	if found then
		air = found
		found.Parent = nil
	end
	kept = { fogEnd = Lighting.FogEnd, fogStart = Lighting.FogStart, fogColor = Lighting.FogColor }
	for _, p in walls do
		p.Parent = workspace
	end
	if roof then
		roof.Parent = workspace
	end
	if nest then
		nest.Parent = workspace
	end
	if motes then
		motes.Rate = LOOK.Motes[Quality.GetLevel()]
	end
end

local function surface()
	if air then
		air.Parent = Lighting
		air = nil
	end
	if kept then
		Lighting.FogEnd, Lighting.FogStart, Lighting.FogColor = kept.fogEnd, kept.fogStart, kept.fogColor
		kept = nil
	end
	for _, p in walls do
		p.Parent = nil
	end
	if roof then
		roof.Parent = nil
	end
	if nest then
		nest.Parent = nil
	end
end

local function mix(depth: number, key: string): Color3
	local i, share = Rules.band(depth)
	local a, b = Theme.Dive.Bands[i], Theme.Dive.Bands[math.min(i + 1, #BANDS)]
	return a[key]:Lerp(b[key], share)
end

local function number(depth: number, key: string): number
	local i, share = Rules.band(depth)
	local a, b = BANDS[i], BANDS[math.min(i + 1, #BANDS)]
	return a[key] + (b[key] - a[key]) * share
end

-- how much of the shaft's light a body near the eye takes away
local function cutBy(top: Vector3): number
	local most = 0
	for _, b in Place.bodies() do
		local to = b.at - top
		local along = to:Dot(PATCH.Lean)
		if along > 0 then
			most = math.max(most, math.clamp(1.6 - (to - PATCH.Lean * along).Magnitude / b.wide, 0, 1) * math.min(b.wide / 9, 1))
		end
	end
	return most * PATCH.Cut
end

local function stepShafts(eye: Vector3, now: number, day: number, tone: Color3, dt: number)
	for i, s in shafts do
		if now > s.at or (Vector3.new(s.x, eye.Y, s.z) - eye).Magnitude > SHAFT.Spread * 1.6 * (if i % 2 == 0 then OPEN.Far else 1) then
			local a, r = math.random() * math.pi * 2, (14 + math.random() * SHAFT.Spread) * (if i % 2 == 0 then OPEN.Far else 1)
			s.x, s.z, s.from, s.at = eye.X + math.cos(a) * r, eye.Z + math.sin(a) * r, now, now + SHAFT.Again * (0.6 + math.random() * 0.8)
		end
		s.x += PATCH.Drift * dt * math.sin(i * 2.4)
		s.z += PATCH.Drift * dt * math.cos(i * 2.4)
		local top = Sea.height(s.x, s.z, now)
		s.a.WorldPosition = Vector3.new(s.x, top, s.z)
		local long = math.clamp(top - eye.Y + 40, SHAFT.Length, SHAFT.Most) -- as deep as the diver, and a little deeper
		s.b.WorldPosition = Vector3.new(s.x + 16 * long / SHAFT.Length, top - long, s.z + 9 * long / SHAFT.Length)
		local life = math.clamp(math.min(s.at - now, now - s.from) / SHAFT.Soft, 0, 1) * (0.7 + 0.3 * math.sin(now * SHAFT.Pulse + i * 2))
		s.cut += (cutBy(Vector3.new(s.x, top, s.z)) - s.cut) * math.min(1, dt * 4)
		life *= 1 - s.cut
		if s.sun and s.lamp and now >= s.turn then
			s.turn = now + PATCH.Turn * (0.8 + i * 0.07) -- never all lamps in the same picture
			local deep = top - eye.Y
			local high = math.min(top, eye.Y + PATCH.Up)
			local at = Vector3.new(s.x, top, s.z) + PATCH.Lean * ((top - high) / -PATCH.Lean.Y)
			s.lamp.WorldCFrame = CFrame.lookAt(at, at + PATCH.Lean)
			s.sun.Brightness = PATCH.Strong * life * day * math.clamp(1 - deep / PATCH.Deep, 0, 1)
			s.sun.Color = tone
		end
		local strong = math.floor(SHAFT.Strong / SHAFT.Layers * life * day * SHAFT.Steps + 0.5) / SHAFT.Steps
		if strong ~= s.strong or tone ~= s.tone then -- only what changed: every strip is made anew by the engine when its light is set
			s.strong, s.tone = strong, tone
			local own = ColorSequence.new(tone)
			local fade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - strong), NumberSequenceKeypoint.new(0.4, 1 - strong * 0.55), NumberSequenceKeypoint.new(1, 1) })
			for _, strip in s.strips do
				strip.Color, strip.Transparency = own, fade
			end
		end
	end
end

-- The open sea's own water here: its region's, darker with the depth. It goes over slowly, so that no border between two seas is seen.
local function openWater(region: string, depth: number, sun: number, dt: number): Water
	local own, deep = Theme.Dive.Water[region] or Theme.Dive.Water.orchard, Theme.Dive.Water.deep
	openFor += dt
	local was = if os.clock() - openLast < 2 then open else nil -- whoever goes in anew sees this sea's water at once
	openLast = os.clock()
	if was and openFor < OPEN.Every then
		return was
	end
	local k = math.clamp((depth - OPEN.NightFrom) / (OPEN.NightFull - OPEN.NightFrom), 0, 1)
	local day, go = 1 - 0.55 * (1 - sun) * (1 - k), -- night takes nothing from water the day never reached
		if was then 1 - math.exp(-openFor / OPEN.Soft * 3) else 1
	local function to(a: Color3, b: Color3, old: Color3?): Color3
		local c = Color3.new(0, 0, 0):Lerp(a:Lerp(b, k), day)
		return if old then old:Lerp(c, go) else c
	end
	local tones = {}
	for i = 1, 4 do
		tones[i] = to(own.tones[i], deep.tones[i], was and was.tones[i])
	end
	local new = { tones = tones, shaft = to(own.shaft, deep.shaft, was and was.shaft), mote = own.mote:Lerp(deep.mote, k), dark = OPEN.Dark, rays = if was then was.rays + (own.rays - was.rays) * go else own.rays, deep = k }
	open, openFor = new, 0
	return new
end

-- Bright above, dark below, laid over the picture: fog itself knows only one colour at a time. The sheet slides with the look.
local function stepVeil(water: Water?, share: number)
	local v = veil
	if not v then
		return
	end
	v.gui.Enabled = water ~= nil and share > 0
	if not water then
		return
	end
	local camera = workspace.CurrentCamera
	local slide = math.clamp(math.tan(math.asin(math.clamp(camera.CFrame.LookVector.Y, -0.98, 0.98))) / (2 * math.tan(math.rad(camera.FieldOfView) / 2)), -VEIL.Most, VEIL.Most)
	v.sheet.Position = UDim2.fromScale(0, (1 - VEIL.Tall) / 2 + slide)
	local new: { Color3 | number } = { water.tones[1], water.tones[4], water.mote, water.dark, math.floor(share * 20 + 0.5) / 20 }
	local old, far = painted, 0
	if old then
		for i = 1, 3 do
			local a, b = old[i] :: Color3, new[i] :: Color3
			far = math.max(far, math.abs(a.R - b.R), math.abs(a.G - b.G), math.abs(a.B - b.B))
		end
		if far < 0.006 and math.abs(old[4] :: number - new[4] :: number) < 0.02 and old[5] == new[5] then
			return
		end
	end
	painted = new
	if motes then
		motes.Color = ColorSequence.new(water.mote)
	end
	local bright, dark = VEIL.Bright * share, VEIL.Dark * share * water.dark
	local function at(y: number): number -- a height in the picture, as a share of the sheet
		return (y + (VEIL.Tall - 1) / 2) / VEIL.Tall
	end
	v.line.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, water.tones[1]), ColorSequenceKeypoint.new(at(0.45), water.tones[1]), ColorSequenceKeypoint.new(at(0.6), water.tones[4]), ColorSequenceKeypoint.new(1, water.tones[4]) })
	v.line.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - math.min(bright * 2, 0.6)), NumberSequenceKeypoint.new(at(0), 1 - bright), NumberSequenceKeypoint.new(at(0.47), 1), NumberSequenceKeypoint.new(at(0.6), 1), NumberSequenceKeypoint.new(at(1), 1 - dark), NumberSequenceKeypoint.new(1, 1 - dark) })
end

local function toneAhead(place: { tones: { Color3 } }): Color3
	local pitch = math.asin(math.clamp(workspace.CurrentCamera.CFrame.LookVector.Y, -1, 1))
	local at = math.clamp(VEIL.Level - pitch / VEIL.Turn, 1, 4)
	local i = math.min(3, math.floor(at))
	return place.tones[i]:Lerp(place.tones[i + 1], at - i)
end

-- Something larger than the place passes between the eye and the light: darker until it is there, light again behind it.
function Look.shadow(seconds: number)
	shade.at, shade.long = os.clock() + seconds, seconds
end

local function shaded(): number
	local left = shade.at - os.clock()
	local k = if left > 0 then 1 - left / shade.long else 1 + left / LOOK.ShadeGoes
	k = math.clamp(k, 0, 1)
	return k * k * LOOK.Shade
end

function Look.light(): number
	return light
end

-- The drawn sea only needs to move as far as a diver sees: SeaRender reads how many studs that is, and does the whole sea again when it is gone.
local drawn: Instance? -- kept: a cave takes it out of the world while it still has to be told
local told: number?
local function tellSea(sight: number?)
	sight = sight and math.ceil(sight / 10) * 10
	local found = workspace:FindFirstChild("ClientSea")
	if sight == told and (not sight or not found or found == drawn) then
		return
	end
	drawn, told = found or drawn, sight
	if drawn then
		drawn:SetAttribute("Diver", sight)
	end
end

function Look.step(dt: number, under: boolean, depth: number, now: number, inner: boolean?, tone: Color3?) -- inner: water under the ground, which keeps its own dark; in a mine only the colour and the sound change, in a sea down there the mist takes its tone as well
	sink(if under then tone else nil)
	local before = shown
	shown = math.clamp(shown + (if under then dt else -dt) / LOOK.Fade, 0, 1)
	if under and not kept and not inner then
		dive()
	elseif (not under or inner) and kept then
		surface() -- the eye is out: the sky at once, the colour fades
	end
	if colour then
		colour.Enabled = shown > 0
	end
	if shown == 0 then
		if before > 0 and muffle then
			muffle.Enabled = false
		end
		return
	end
	local eye = workspace.CurrentCamera.CFrame.Position
	if inner then
		ownWater, ownShare = nil, 0
	else
		ownWater, ownShare = Place.water(eye.X, eye.Z)
	end
	local hour = Lighting.ClockTime
	local sun = math.clamp(math.min(hour - 5.5, 18.5 - hour) / 1.5, 0.12, 1)
	sun += (0.12 - sun) * AshRoof.light -- [ElysiumAshRoof] under the ash the water is as dark as at night
	light = number(depth, "light") * sun
	if colour then
		local k = shown
		colour.TintColor = Color3.new(1, 1, 1):Lerp(mix(depth, "tint"), k)
		colour.Saturation = 0.04 * k
		-- darkest in the middle waters: at the bottom the picture is dark already, and any more would leave nothing to see
		local left = number(depth, "light")
		colour.Brightness = -0.2 * (1 - left) * left * k
		colour.Contrast = 0.08 * math.min(1, left * 2) * k
		-- the models of a place are painted in its own water already, and the open sea's water has its own tones
		colour.TintColor = colour.TintColor:Lerp(Color3.new(1, 1, 1), if inner then 0 else math.max(ownShare, 1 - OPEN.Tint))
		colour.Brightness *= 1 - ownShare
		colour.Contrast *= 1 - ownShare
		colour.Brightness -= shaded() * k
	end
	if muffle then
		muffle.Enabled = true
		muffle.HighGain, muffle.MidGain, muffle.LowGain = -34 * shown, -12 * shown, 3 * shown
	end
	if not under or inner then
		stepVeil(nil, 0)
		tellSea(nil)
		return
	end
	local water = openWater((Sea.region(eye.X, eye.Z)), depth, sun, dt)
	local fog = toneAhead(water)
	if ownWater then -- a place's water stands in the sea's
		local tones, night = {}, 0.3 + 0.7 * sun -- a lamp-lit place stays readable by night
		for i = 1, 4 do
			tones[i] = water.tones[i]:Lerp(ownWater.tones[i], ownShare)
		end
		stepVeil({ tones = tones, shaft = water.shaft, mote = water.mote:Lerp(ownWater.mote, ownShare), dark = water.dark + (1 - water.dark) * ownShare, rays = water.rays, deep = water.deep }, 1)
		fog = fog:Lerp(Color3.new(0, 0, 0):Lerp(toneAhead(ownWater), night), ownShare)
	else
		stepVeil(water, 1)
	end
	local sight = number(depth, "sight") * (0.7 + 0.3 * sun)
	local from = sight * number(depth, "clear")
	if ownWater then
		from += (ownWater.near * 0.75 - from) * ownShare -- the first of the three steps in which the painted water closes begins well before its middle
		sight += (ownWater.near + ownWater.far * VEIL.Full - sight) * ownShare
	end
	sight *= game:GetService("Players").LocalPlayer:GetAttribute("SharpGlass") or 1 -- [ElysiumJobPerks]
	Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = fog, from, sight
	tellSea(sight)
	local top = CFrame.new(eye.X, eye.Y + depth, eye.Z)
	for i, p in walls do
		p.Color, wallAt[i] = fog, top * stands[i]
	end
	workspace:BulkMoveTo(walls, wallAt, Enum.BulkMoveMode.FireCFrameChanged)
	if roof then
		roof.Color = fog:Lerp(Theme.Dive.Mote, ROOF.Pale * light)
		roof.CFrame = CFrame.new(eye.X, eye.Y + depth + ROOF.Up, eye.Z)
	end
	if nest then
		nest.CFrame = CFrame.new(eye)
		if eyes then
			eyes.Brightness = number(depth, "eyes") + LOOK.EyesNight * (1 - sun) + OPEN.Eyes * water.deep * (1 - ownShare)
		end
		local beam = water.shaft
		local day = math.max(number(depth, "light"), OPEN.ShaftLeast) * sun * OPEN.Shaft * water.rays * math.clamp((OPEN.ShaftGoes[2] - depth) / (OPEN.ShaftGoes[2] - OPEN.ShaftGoes[1]), 0, 1)
		if ownWater then
			day += ((if ownWater.shaft then ownWater.light * sun else 0) - day) * ownShare
			beam = beam:Lerp(ownWater.shaft or beam, ownShare)
		end
		stepShafts(eye, now, day, beam, dt)
	end
end

local function build(level: number)
	for _, s in shafts do
		for _, strip in s.strips do
			strip:Destroy()
		end
		if s.lamp then
			s.lamp:Destroy()
		end
		s.a:Destroy()
		s.b:Destroy()
	end
	table.clear(shafts)
	if not nest then
		return
	end
	for i = 1, LOOK.Shafts[level] do
		local a, b, strips = Instance.new("Attachment"), Instance.new("Attachment"), {}
		a.Parent, b.Parent = nest, nest
		for n = 1, SHAFT.Layers do
			local beam, share = Instance.new("Beam"), ((n - 0.5) / SHAFT.Layers) ^ 0.8
			beam.Attachment0, beam.Attachment1, beam.FaceCamera = a, b, true
			local wide = SHAFT.Wide * (0.7 + i % 3 * 0.35) * share
			beam.Width0, beam.Width1, beam.LightEmission, beam.LightInfluence, beam.Segments = wide, wide * SHAFT.Foot, 0.6, 0, 1
			beam.Transparency = NumberSequence.new(1)
			beam.Parent = nest
			strips[n] = beam
		end
		local lamp, spot = nil, nil
		if i <= LOOK.Patches[level] then
			lamp, spot = Instance.new("Attachment"), Instance.new("SpotLight")
			spot.Angle, spot.Range, spot.Brightness, spot.Shadows, spot.Face = PATCH.Angle, PATCH.Range, 0, false, Enum.NormalId.Front
			lamp.Parent, spot.Parent = nest, lamp
		end
		shafts[i] = { sun = spot, lamp = lamp, turn = 0, strong = -1, tone = nil, cut = 0, from = 0, strips = strips, a = a, b = b, x = 0, z = 0, at = 0 }
	end
	if motes then
		motes.Rate = LOOK.Motes[level]
	end
end

function Look.start()
	local c = Instance.new("ColorCorrectionEffect")
	c.Name, c.Enabled, c.Parent = "DiveColour", false, Lighting
	colour = c
	local e = Instance.new("EqualizerSoundEffect")
	e.Name, e.Enabled, e.Parent = "DiveMuffle", false, SoundService
	muffle = e
	local n = Instance.new("Part")
	n.Name, n.Anchored, n.CanCollide, n.CanTouch, n.CanQuery, n.Transparency = "DiveEye", true, false, false, false, 1
	n.Size = Vector3.new(70, 40, 70)
	nest = n
	local p = Instance.new("ParticleEmitter")
	p.Color, p.LightEmission, p.LightInfluence = ColorSequence.new(Theme.Dive.Mote), 0.2, 0.6
	p.Size = NumberSequence.new(0.09, 0.05)
	p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 1) })
	p.Lifetime, p.Speed, p.SpreadAngle = NumberRange.new(5, 9), NumberRange.new(0.2, 0.8), Vector2.new(180, 180)
	p.Shape, p.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	p.Parent = n
	motes = p
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = Theme.Dive.Eyes, LOOK.EyesRange, 0, false
	l.Parent = n
	eyes = l
	local plate = Instance.new("Part")
	plate.Name, plate.Anchored, plate.CanCollide, plate.CanTouch, plate.CanQuery, plate.CastShadow = "DiveRoof", true, false, false, false, false
	plate.Size, plate.Material = Vector3.new(ROOF.Wide, 1, ROOF.Wide), Enum.Material.Neon -- Neon: the sun must not shade it
	roof = plate
	local g = Instance.new("ScreenGui")
	g.Name, g.DisplayOrder, g.IgnoreGuiInset, g.ResetOnSpawn, g.Enabled = "DiveVeil", -50, true, false, false
	local f = Instance.new("Frame")
	f.Size, f.Position, f.BackgroundColor3, f.BorderSizePixel = UDim2.fromScale(1, VEIL.Tall), UDim2.fromScale(0, (1 - VEIL.Tall) / 2), Color3.new(1, 1, 1), 0
	local line = Instance.new("UIGradient")
	line.Rotation = 90
	line.Parent = f
	f.Parent = g
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	veil = { gui = g, sheet = f, line = line }
	build(Quality.GetLevel())
	Quality.OnChanged(build)
	buildWalls()
end

return Look
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveLife', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: life in the sea that is only looked at: schools of fish and jellyfish that carry their own light, seen by divers and from a ship above.
-- Dependencies: DiveConfig.Life, DiveGround.bank, DiveSites, DivePlaces, ElysiumTheme.Dive.Life, QualityService, Sea, SeaClear.tone and SeaRender.below (optional: what a ship sees of it); ReplicatedStorage.DiveMeshes (Fish, JellyBell, JellyArms1..3). Client only.
-- Public: step(dt, now, under), count() -> fish, jellies; fromAbove(colour, shines, x, y, z, under, now) -> the colour a ship sees; maths: beat(t, seed) -> draws together 0..1, pushed on; swim(school, k, t) -> position; hash(a, b), ride(y, bed, level); home(i, j) -> what lives in a square of the sea.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Ground = require(here:WaitForChild("DiveGround")) :: any
local Places = require(here:WaitForChild("DivePlaces")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local LIFE = Config.Life

local Life = {}

export type School = { x: number, y: number, z: number, wide: number, round: number, turn: number, seed: number, size: number, light: boolean, kind: Kind, rise: { number }? }
-- way = how they go: ring (a mill round one spot), stream (a long ribbon that passes), hug (low over the ground, up and down with it), hang (a still column), dart (rushes and rests). shape = times the plain fish; tone = of Theme.Dive.Life.Shoals
export type Kind = { way: string, shape: Vector3, tone: string, size: number?, trail: number? }
export type Jelly = { x: number, y: number, z: number, r: number, seed: number, tint: number }
type Home = { school: School?, jellies: { Jelly }, bed: number } -- heights are those of high water; bed = the ground there

local function hash(a: number, b: number): number
	return (math.sin(a * 127.1 + b * 311.7) * 43758.5453) % 1
end

Life.hash = hash

---------------------------------------------------------------------- where they live: the same squares hold the same life for everybody

function Life.home(i: number, j: number): Home
	local cell = LIFE.Cell
	local x, z = (i + 0.2 + 0.6 * hash(i, j)) * cell, (j + 0.2 + 0.6 * hash(j + 5, i)) * cell
	local home: Home = { jellies = {}, bed = -math.huge }
	if not Sea.covers(x, z) or Sites.kept(x, z, 20) or Places.on() and Places.near(x, z, 45) then -- a built place has its own fish
		return home
	end
	local bed = Sites.floor(x, z, Sea.bed(x, z))
	if bed > LIFE.Shallow then
		return home
	end
	home.bed = bed
	local reef = Sea.region(x, z) == "reefs"
	local h = hash(i + 3, j + 9)
	if h < (if reef then LIFE.SchoolsReef else LIFE.Schools) then
		local wide = 7 + 5 * hash(j, i + 2)
		-- some just under the surface, where a ship sees them; the rest where a diver is
		local where = hash(i, j + 4)
		local y = if where < LIFE.High then -(14 + 12 * hash(i + 1, j)) elseif where < LIFE.High + (if reef or bed < LIFE.Night then LIFE.MiddleReef else LIFE.Middle) then bed + 25 + 14 * hash(i + 1, j) else bed + 10 + 12 * hash(i + 1, j)
		local deep = bed < LIFE.Night and y < LIFE.Night
		local own = if deep then LIFE.Kinds.night else LIFE.Kinds[Sea.region(x, z)] or LIFE.Kinds.orchard
		local kind: Kind = own[if y > bed + 23 then 1 else 2]
		local rise: { number }? = nil
		local round = 14 + 10 * hash(j + 2, i)
		if kind.way == "hug" then -- the ground under their round, asked once
			if reef then -- among the corals: over the thickest of nine spots in this square
				local most, mx, mz = Ground.bank(x, z), x, z
				for k = 1, 8 do
					local px, pz = x + math.cos(k * 2.4) * k * 3.2, z + math.sin(k * 2.4) * k * 3.2
					local b = Ground.bank(px, pz)
					if b > most then
						most, mx, mz = b, px, pz
					end
				end
				x, z = mx, mz
				bed = Sites.floor(x, z, Sea.bed(x, z))
				round *= 0.55
			end
			local r = round
			local heights: { number } = {}
			rise = heights
			for k = 1, 8 do
				local a = (k - 1) * math.pi / 4
				local px, pz = x + math.cos(a) * r, z + math.sin(a) * r
				heights[k] = Sites.floor(px, pz, Sea.bed(px, pz)) - bed
			end
			y = bed + (if reef then 8.5 else 6.5)
			wide *= 0.7
		end
		home.school = {
			kind = kind, rise = rise,
			x = x, y = math.max(math.min(y, -14), bed + 6), z = z, wide = wide, round = round,
			turn = (0.2 + 0.12 * h) * (if hash(i, j + 8) < 0.5 then -1 else 1), seed = hash(i + 11, j) * 100, size = 0.6 + 0.6 * hash(i, j + 1), light = hash(j + 6, i) < (if deep then LIFE.LitNight else LIFE.LitSchools),
		}
	end
	local n = if hash(i + 21, j) < (if reef then LIFE.BloomsReef elseif bed < LIFE.Night then LIFE.BloomsNight else LIFE.Blooms) then 3 + math.floor(4 * hash(i, j + 21)) else 0 -- one large, the others small, close together
	for k = 1, n do
		local a, b, c = hash(i + k, j + 31), hash(j + k, i + 37), hash(i + k * 3, j + k)
		local r = if reef then (if k == 1 then 4.5 + 2.5 * a else 2.6 + 1.4 * c) elseif k == 1 then 3 + 3 * a else 0.9 + 1.8 * c * a
		local down = if reef then math.max(10 + 16 * b, 6.5 + r) else math.max(LIFE.Deepest * (0.12 + 0.88 * b), 13 + r) -- on a reef a ship sees them; everywhere the top stays in the water while they rise and sink
		if bed < LIFE.Night and k > 1 then -- in the dark all but the largest hang low, where a diver meets them
			down = -bed - 11 - r - 22 * b
		end
		table.insert(home.jellies, { x = x + (a - 0.5) * 38, y = math.max(bed + 9, -down), z = z + (c - 0.5) * 38, r = r, seed = (a + b + c) * 50, tint = if reef or bed < LIFE.Night then 1 + k % 2 else 1 + math.floor(h * 2.999) })
	end
	return home
end

function Life.tone(s: School): Color3
	return s.kind and Theme.Dive.Life.Shoals[s.kind.tone] or Theme.Dive.Life.Fish
end

-- What swims high goes down with the tide; what lives deep stays. At ebb there may be no water left for either.
function Life.ride(y: number, bed: number, level: number): number
	return if y > LIFE.Rides then math.max(y + math.min(0, level), bed + 6) else y
end

---------------------------------------------------------------------- how they move

-- A bell draws together quickly and opens slowly. The push is spent within the beat, so it goes on in soft steps.
function Life.beat(t: number, seed: number): (number, number)
	local x = t / (3.2 + seed % 1.6) + seed
	local n = math.floor(x)
	local p = x - n
	local together = if p < 0.28 then math.sin(p / 0.28 * math.pi / 2) else math.cos((p - 0.28) / 0.72 * math.pi / 2) ^ 1.4
	return together, n + 1 - (1 - p) ^ 2.4
end

-- It climbs beat by beat, tires, and sinks back: a slow round that never ends.
local function drift(j: Jelly, t: number): Vector3
	local _, gone = Life.beat(t, j.seed)
	local a = gone * 0.11 + j.seed
	return Vector3.new(j.x + math.cos(a) * 9 + math.sin(t * 0.21 + j.seed) * 0.8, j.y + math.sin(a * 0.7) * 4.5, j.z + math.sin(a) * 9 + math.cos(t * 0.19 + j.seed) * 0.8)
end

function Life.swim(s: School, k: number, t: number): Vector3
	local a, b, c = hash(k, s.seed), hash(s.seed, k), hash(k + 7, s.seed + 3)
	local way = s.kind and s.kind.way or "ring"
	local u = t - a * LIFE.Trail * (s.kind and s.kind.trail or 1) -- each follows the same way a little later than the one before it
	local w = s.turn * u + s.seed
	local v = u * 0.9 + c * 6.28
	if way == "stream" then -- one long ribbon on a wide bent road
		w = s.turn * 0.55 * u + s.seed
		local r = s.round * 2.3 * (1 + 0.22 * math.sin(w * 2.3))
		return Vector3.new(s.x + math.cos(w) * r + (b - 0.5) * s.wide * 0.8, s.y + math.sin(w * 1.7) * 4 + (c - 0.5) * s.wide * 0.45 + math.sin(v) * 0.3, s.z + math.sin(w) * r + (b - 0.5) * s.wide * 0.8)
	elseif way == "hug" then
		local at = (w / (2 * math.pi)) % 1 * 8
		local k0 = math.floor(at)
		local rise = s.rise
		local y = if rise then rise[k0 % 8 + 1] * (1 - at + k0) + rise[(k0 + 1) % 8 + 1] * (at - k0) else 0
		return Vector3.new(s.x + math.cos(w) * s.round + (b - 0.5) * s.wide * 1.7, s.y - 3 + y + c * 3.4 + math.sin(v) * 0.3, s.z + math.sin(w) * s.round + (a - 0.5) * s.wide * 1.7)
	elseif way == "hang" then
		w = s.turn * 0.4 * t + s.seed + a * 6.28
		local r = s.wide * (0.35 + 0.75 * b)
		return Vector3.new(s.x + math.cos(w) * r, s.y + (c - 0.5) * s.wide * 1.9 + math.sin(t * 0.3 + c * 9) * 0.5, s.z + math.sin(w) * r)
	elseif way == "dart" then -- three seconds of rest, then a rush
		local beat = s.turn * u * 1.3
		w = beat - 0.92 * math.sin(beat * 6) / 6 + s.seed
	end
	return Vector3.new(
		s.x + math.cos(w) * s.round + (b - 0.5) * s.wide * 1.6 + math.sin(v) * 0.8,
		s.y + math.sin(u * 0.4 + s.seed) * 2.4 + (c - 0.5) * s.wide * 0.7 + math.sin(v * 1.3) * 0.4,
		s.z + math.sin(w) * s.round + (a - 0.5) * s.wide * 1.6 + math.cos(v) * 0.8
	)
end

---------------------------------------------------------------------- drawing: parts from a store, moved together

type ShownSchool = { kind: "school", s: School, parts: { BasePart } }
type ShownJelly = { kind: "jelly", j: Jelly, parts: { BasePart } }
type Shown = { [string]: { school: ShownSchool?, jellies: { ShownJelly }, home: Home, high: { number }, placed: boolean? } } -- high = the heights at high water, the school first

local shown: Shown = {}
local spare: { [string]: { BasePart } } = {}
local fish, jellies = 0, 0
local folder: Folder? = nil
local clear: any = nil

-- Until the models are uploaded a round body stands in for each piece: how much of the piece's size it fills. A slim fish, a bell, a thin arm.
local PLAIN = { Fish = Vector3.new(0.22, 0.36, 0.62), JellyBell = Vector3.one, JellyArms = Vector3.new(0.3, 1.1, 0.3) }

local function part(name: string, size: Vector3): BasePart
	local kept = spare[name] and table.remove(spare[name])
	if kept then
		kept.Parent = folder
		return kept
	end
	local meshes = ReplicatedStorage:FindFirstChild("DiveMeshes")
	local source = meshes and meshes:FindFirstChild(name)
	local p: BasePart
	if source and source:IsA("BasePart") then
		p = source:Clone()
	else
		p = Instance.new("Part")
		p.Size = size
		local round = Instance.new("SpecialMesh")
		round.MeshType, round.Scale = Enum.MeshType.Sphere, PLAIN[name] or PLAIN.JellyArms
		round.Parent = p
	end
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = folder
	return p
end

local function store(p: BasePart)
	p.Parent = nil
	spare[p.Name] = spare[p.Name] or {}
	table.insert(spare[p.Name], p)
end

local function putAway(key: string)
	local home = shown[key]
	shown[key] = nil
	if home.school then
		for _, p in home.school.parts do
			store(p)
		end
		fish -= #home.school.parts
	end
	for _, j in home.jellies do
		for _, p in j.parts do
			store(p)
		end
		jellies -= 1
	end
end

-- A bell is three, one in the other: a dark rim, a bright middle. What shines by itself has no shade, so one alone looks flat.
local HEARTS = { { wide = 0.76, up = 0.29 }, { wide = 0.5, up = 0.36 } }
local BRIGHT = Color3.new(0.62, 1, 1)
local function jellyTone(own: Color3, k: number): Color3
	if k == 1 then
		return own:Lerp(Theme.Dive.Life.Deep, 0.58)
	elseif k <= 4 then
		return own:Lerp(Theme.Dive.Life.Deep, 0.12 * (k - 1) - 0.02)
	end
	return if k == 5 then own:Lerp(Theme.Dive.Life.Deep, 0.3) else own:Lerp(BRIGHT, 0.45)
end

local function bringOut(key: string, home: Home, level: number)
	local made: { school: ShownSchool?, jellies: { ShownJelly }, home: Home, high: { number }, placed: boolean? } = { jellies = {}, home = home, high = {} }
	made.high[1] = if home.school then home.school.y else 0
	for k, j in home.jellies do
		made.high[k + 1] = j.y
	end
	local s = home.school
	if s then
		local n = math.min(LIFE.Each[level], LIFE.Fish[level] - fish)
		if n >= 5 then
			local parts = table.create(n)
			for k = 1, n do
				local p = part("Fish", Vector3.new(2.4, 1.7, 3.7)) -- eight slim fish in one mesh
				p.Size = Vector3.new(4.6, 3.2, 7) * LIFE.Piece * (s.kind and s.kind.shape or Vector3.one) * (s.size * (s.kind and s.kind.size or 1) * (0.75 + 0.5 * hash(k, s.seed)))
				p.Material = if s.light then Enum.Material.Neon else Enum.Material.SmoothPlastic
				p.Color = if s.light then Life.tone(s):Lerp(Theme.Dive.Life.Glow[1], 0.55) else Life.tone(s)
				parts[k] = p
			end
			fish += n
			made.school = { kind = "school", s = s, parts = parts }
		end
	end
	for _, j in home.jellies do
		if jellies >= LIFE.Jellies[level] then
			break
		end
		local parts = { part("JellyBell", Vector3.new(2, 1, 2)) }
		for k = 1, 3 do
			parts[k + 1] = part("JellyArms" .. k, Vector3.new(1.2, 0.9, 1.2))
		end
		for k = 5, 6 do
			parts[k] = part("JellyBell", Vector3.new(2, 1, 2))
		end
		for k, p in parts do
			p.Material = Enum.Material.Neon
			p.Color = jellyTone(Theme.Dive.Life.Glow[j.tint], k)
		end
		jellies += 1
		table.insert(made.jellies, { kind = "jelly", j = j, parts = parts } :: ShownJelly)
	end
	shown[key] = made
end

local places: { BasePart }, frames: { CFrame } = {}, {}
local function move(p: BasePart, cf: CFrame)
	table.insert(places, p)
	table.insert(frames, cf)
end

local function drawSchool(d: ShownSchool, eye: Vector3, now: number, under: boolean)
	for k, p in d.parts do
		local at, next_ = Life.swim(d.s, k, now), Life.swim(d.s, k, now + 0.12)
		if under then -- it parts before a diver
			local away = at - eye
			local far = away.Magnitude
			if far < LIFE.Shy and far > 0.1 then
				local push = away * ((1 - far / LIFE.Shy) ^ 1.6 * LIFE.Push / far)
				at += push
				next_ += push
			end
		end
		move(p, CFrame.lookAt(at, next_) * CFrame.Angles(0, math.sin(now * 11 + k) * 0.07, 0))
	end
end

local function drawJelly(d: ShownJelly, now: number)
	local j = d.j
	local at = drift(j, now)
	local together = Life.beat(now, j.seed)
	local on = drift(j, now + 0.4) - drift(j, now - 0.4)
	local up = Vector3.new(on.X * 0.35, 2.4, on.Z * 0.35).Unit
	local turn = CFrame.lookAt(Vector3.zero, up:Cross(Vector3.new(0, 0, 1)), up)
	local r = j.r * (1 - 0.26 * together)
	local high = j.r * (1 + 0.22 * together)
	d.parts[1].Size = Vector3.new(r * 2, high, r * 2)
	move(d.parts[1], turn + at)
	for k, heart in HEARTS do
		local p = d.parts[k + 4]
		p.Size = Vector3.new(r * 2 * heart.wide, high * 0.6, r * 2 * heart.wide)
		move(p, turn + (at + up * (high * heart.up)))
	end
	for k = 1, 3 do -- the arms follow late, each piece later than the one above it
		local then_ = now - k * 0.32
		local drawn = Life.beat(then_, j.seed)
		local wide = j.r * (1.5 - 0.22 * k) * (1 - 0.24 * drawn)
		local long = j.r * 1.05
		d.parts[k + 1].Size = Vector3.new(wide, long, wide)
		move(d.parts[k + 1], CFrame.new(drift(j, then_) - up * (long * (k - 0.35))) * turn * CFrame.Angles(math.sin(now * 0.9 + k + j.seed) * 0.05 * k, 0, math.cos(now * 0.8 + k + j.seed) * 0.05 * k))
	end
end

-- From above, a thing takes on the water's colour the deeper it lies, by the sea's own rule: tinted, then a dark shape, then only water.
-- Under water the fog does this by itself.
function Life.fromAbove(own: Color3, shines: boolean, x: number, y: number, z: number, under: boolean, now: number): Color3
	if not clear then
		local found = ReplicatedStorage:FindFirstChild("SeaClear")
		clear = found and (require :: any)(found) or false
	end
	if under or not clear then
		return own
	end
	local sea = Theme.Sea[Sea.region(x, z)] or Theme.Sea.orchard
	return clear.tone(own, sea.deep, math.max(0, Sea.level(x, z, now) - y), shines, clear.night(Lighting.ClockTime), 0, Sea.open(x, z, now))
end

type Heart = { x: number, y: number, z: number, radius: number, colour: Color3, strength: number, core: boolean, j: Jelly?, far: number }
local hearts: { Heart } = {} -- the sea keeps this very list; only its numbers change from frame to frame
local laid = false
local render: any = nil

local function sea(): any
	if not render then -- asked again until it is there: what the game sends may arrive late
		local scripts = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerScripts")
		local found = scripts and scripts:FindFirstChild("SeaRender")
		render = found and (require :: any)(found) or false
	end
	return render
end

-- A heart follows its jellyfish, a little above the middle of the bell.
local function follow(h: Heart, now: number)
	if h.j then
		local at = drift(h.j, now)
		h.x, h.y, h.z = at.X, at.Y + 0.3 * h.j.r, at.Z
	end
end

-- The sea shows as many as the quality level allows, the first ones first: the corals, then the nearest jellyfish; on the two low levels simply the nearest.
local function layHearts(feet: { Heart }, bells: { Jelly }, glow: { Color3 }, now: number, eye: Vector3)
	for _, j in bells do
		table.insert(feet, { x = 0, y = 0, z = 0, radius = LIFE.BellHeart * j.r, colour = glow[1 + j.tint % 2], strength = 1, core = true, j = j, far = 0 })
	end
	local mixed = Quality.GetLevel() <= 1
	for _, h in feet do
		follow(h, now)
		h.far = (Vector3.new(h.x, h.y, h.z) - eye).Magnitude + (if h.core and not mixed then 1e4 else 0)
	end
	table.sort(feet, function(a, b)
		return a.far < b.far
	end)
	hearts = feet
	if #feet > 0 or laid then
		sea().hearts("dive", if #feet > 0 then feet else nil)
		laid = #feet > 0
	end
end

-- What shines deeper down is handed to the sea, which paints it into its own colours: a soft glow without edges.
local handed = false
local function tone(under: boolean, now: number, eye: Vector3)
	local night, still = if clear then clear.night(Lighting.ClockTime) else 0, Sea.level(eye.X, eye.Z, now)
	local spots = {}
	local glow = if under then Theme.Dive.Life.Glow else Theme.Sea.Glow or Theme.Dive.Life.Glow -- the violet of the divers turns red over dark water
	local function shine(x: number, y: number, z: number, radius: number, own: Color3, most: number)
		if not under then
			table.insert(spots, { x = x, y = y, z = z, radius = radius, colour = own, strength = (0.25 + 0.75 * night) * math.clamp(1.2 - (still - y) / 160, 0, 1) * most, light = true })
		end
	end
	local bells: { Jelly }, feet: { Heart } = {}, {}
	local bright = clear and sea() and sea().hearts ~= nil -- an older sea has only the broad shine
	for key, home in shown do
		if key ~= "asked" then -- down with the tide, and away where the sand falls dry
			local x, z = if home.school then home.school.s.x else home.jellies[1] and home.jellies[1].j.x, if home.school then home.school.s.z else home.jellies[1] and home.jellies[1].j.z
			if x and z then
				local water = Sea.level(x, z, now)
				if water - home.home.bed < LIFE.Least then
					putAway(key)
					continue
				end
				if home.school then
					home.school.s.y = Life.ride(home.high[1], home.home.bed, water)
				end
				for k, d in home.jellies do
					d.j.y = Life.ride(home.high[k + 1], home.home.bed, water)
				end
			end
		end
		local s = home.school
		if s then
			local own = if s.s.light then Life.tone(s.s):Lerp(glow[1], 0.55) else Life.tone(s.s)
			local c = Life.fromAbove(own, s.s.light, s.s.x, s.s.y, s.s.z, under, now)
			for _, p in s.parts do
				p.Color = c
			end
		end
		for _, d in home.jellies do
			local own = glow[if under then d.j.tint else 1 + d.j.tint % 2] -- from a ship a rose shine looks like blood in the water
			table.insert(bells, d.j)
			for k, p in d.parts do
				p.Color = Life.fromAbove(jellyTone(own, k), true, d.j.x, d.j.y, d.j.z, under, now)
			end
		end
	end
	local site = Sites.near(eye.X, eye.Z, LIFE.Near)
	if site and site.glow and not Sites.kept(site.x, site.z, 0) then
		for i = 1, math.min(LIFE.Glows, #site.glow) do -- a light without a source looks wrong: few of them, each exactly on its own corals
			local g = site.glow[i]
			local x, z = Sites.place(site, g.x, g.z)
			shine(x, site.floor + g.y, z, LIFE.GlowWide, glow[g.tint], LIFE.Shine)
			table.insert(feet, { x = x, y = site.floor + g.y - LIFE.FootDown, z = z, radius = LIFE.FootWide, colour = glow[g.tint], strength = LIFE.FootShine, core = false, far = 0 })
		end
		-- without the hearts the two largest jellyfish carry a small light of their own
		table.sort(bells, function(a, b)
			return a.r > b.r
		end)
		for i = 1, if bright then 0 else math.min(LIFE.Bells, #bells) do
			local at = drift(bells[i], now)
			shine(at.X, at.Y, at.Z, LIFE.BellWide, glow[1 + bells[i].tint % 2], LIFE.BellShine)
		end
	end
	if clear and (handed or #spots > 0) then
		if sea() then
			sea().below("dive", if #spots > 0 then spots else nil)
		end
		handed = #spots > 0
	end
	if bright then
		layHearts(if under then {} else feet, if under then {} else bells, glow, now, eye)
	end
end

-- A few soft lights on stone and water, where a bell or a glowing coral is nearest to the eye; they move from one to the next.
type Lit = { at: Vector3, r: number, tint: number }
local lit: { { part: BasePart, light: PointLight } } = {}
local function lamps(eye: Vector3, level: number)
	local near: { Lit } = {}
	local function offer(at: Vector3, r: number, tint: number)
		if (at - eye).Magnitude < LIFE.LightRange then
			table.insert(near, { at = at, r = r, tint = tint })
		end
	end
	for _, home in shown do
		for _, d in home.jellies do
			offer(d.parts[1].Position, 9 + d.j.r * 4, d.j.tint)
		end
	end
	local site = Sites.near(eye.X, eye.Z, LIFE.LightRange)
	if site and site.glow and not Sites.kept(site.x, site.z, 0) then
		for _, g in site.glow do
			local x, z = Sites.place(site, g.x, g.z)
			offer(Vector3.new(x, site.floor + g.y + 2, z), 20, g.tint)
		end
	end
	table.sort(near, function(a, b)
		return (a.at - eye).Magnitude < (b.at - eye).Magnitude
	end)
	for n = 1, math.max(#lit, LIFE.Lights[level]) do
		local want = if n <= LIFE.Lights[level] then near[n] else nil
		local have = lit[n]
		if want and not have then
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Transparency, p.Size = true, false, false, false, false, 1, Vector3.one
			local l = Instance.new("PointLight")
			l.Shadows, l.Brightness = false, 1.1
			l.Parent, p.Parent = p, folder
			have = { part = p, light = l }
			lit[n] = have
		end
		if have then
			have.light.Enabled = want ~= nil
			if want then
				have.part.CFrame = CFrame.new(want.at)
				have.light.Range, have.light.Color = want.r, Theme.Dive.Life.Glow[want.tint]
			end
		end
	end
end

function Life.count(): (number, number)
	return fish, jellies
end

function Life.clear()
	for key in shown do
		putAway(key)
	end
end

local slow, frame, level = 0, 0, -1
local made: any = nil
function Life.step(dt: number, now: number, under: boolean)
	local eye = workspace.CurrentCamera.CFrame.Position
	slow -= dt
	if slow <= 0 then
		slow = 0.5
		if not folder then
			local f = Instance.new("Folder")
			f.Name, f.Parent = "DiveLife", workspace
			folder = f
		end
		local cell, range = LIFE.Cell, LIFE.Range[Quality.GetLevel()]
		if level ~= Quality.GetLevel() then
			Life.clear()
			level = Quality.GetLevel()
		end
		local wet = Sea.covers(eye.X, eye.Z) and eye.Y < LIFE.Above
		for key in shown do
			local i, j = key:match("^(-?%d+):(-?%d+)$")
			if not i then
				continue -- the one the F2 menu asked for
			end
			local dx, dz = ((tonumber(i) :: number) + 0.5) * cell - eye.X, ((tonumber(j) :: number) + 0.5) * cell - eye.Z
			if not wet or dx * dx + dz * dz > (range + cell * 0.8) ^ 2 then
				putAway(key)
			end
		end
		if wet then
			local ci, cj, reach = math.floor(eye.X / cell), math.floor(eye.Z / cell), math.ceil(range / cell)
			for ring = 0, reach do -- the nearest squares first: they get what the quality level allows
				for i = -ring, ring do
					for j = -ring, ring do
						local dx, dz = (ci + i + 0.5) * cell - eye.X, (cj + j + 0.5) * cell - eye.Z
						local key = (ci + i) .. ":" .. (cj + j)
						if math.max(math.abs(i), math.abs(j)) == ring and dx * dx + dz * dz < range * range and not shown[key] then
							local home = Life.home(ci + i, cj + j)
							if Sea.level((ci + i + 0.5) * cell, (cj + j + 0.5) * cell, now) - home.bed >= LIFE.Least + 1 then
								bringOut(key, home, level)
							end
						end
					end
				end
			end
		end
		local asked = ReplicatedStorage:GetAttribute("DiveLifeAt") -- the F2 menu: a school and jellyfish before you
		if asked ~= made then
			made = asked
			if shown.asked then
				putAway("asked")
			end
			if typeof(asked) == "Vector3" then
				local at: Vector3 = asked
				local y = at.Y - 6
				bringOut("asked", {
					bed = -math.huge,
					school = { x = at.X, y = y + 4, z = at.Z, wide = 9, round = 15, turn = 0.28, seed = 8, size = 1, light = true },
					jellies = { { x = at.X + 9, y = y, z = at.Z, r = 3, seed = 3, tint = 1 }, { x = at.X - 8, y = y + 3, z = at.Z + 6, r = 2, seed = 9, tint = 2 }, { x = at.X, y = y - 3, z = at.Z - 9, r = 4.4, seed = 21, tint = 3 } },
				}, level)
			end
		end
		tone(under, now, eye)
		lamps(eye, level)
	end
	if next(shown) == nil then
		return
	end
	for _, h in hearts do
		follow(h, now)
	end
	frame += 1
	table.clear(places)
	table.clear(frames)
	local n = 0
	for _, home in shown do
		n += 1
		local first = not home.placed -- a part from the store still stands where it was used last
		home.placed = true
		local s = home.school
		if s then
			local far = (Vector3.new(s.s.x, s.s.y, s.s.z) - eye).Magnitude > LIFE.Near
			if first or not far or (frame + n) % 4 == 0 then
				drawSchool(s, eye, now, under)
			end
		end
		for _, d in home.jellies do
			local far = (Vector3.new(d.j.x, d.j.y, d.j.z) - eye).Magnitude > LIFE.Near
			if first or not far or (frame + n) % 4 == 0 then
				drawJelly(d, now)
			end
		end
	end
	if #places > 0 then
		workspace:BulkMoveTo(places, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Life
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveBeasts', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the large quiet animals of the sea: turtles that row and glide, rays on slow wings, heavy sea bass over the ground. They are only looked at.
-- Dependencies: DiveConfig.Beasts, DiveSites, DiveLife (hash, ride, fromAbove), QualityService, Sea; ReplicatedStorage.DiveMeshes (the pieces named in Beasts.Pieces; without them nothing is drawn). Client only, nothing is sent.
-- Public: step(dt, now, under) once a frame, count(), clear(); maths: home(i, j) -> beast or nil, around(site) -> beasts, path(beast, t) -> position at high water, pieces(kind, t, seed, gait) -> { { name, CFrame } }.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Life = require(here:WaitForChild("DiveLife")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local BEASTS = Config.Beasts
local PIECES = BEASTS.Pieces
local hash = Life.hash

local Beasts = {}

export type Beast = { kind: string, x: number, y: number, z: number, round: number, turn: number, seed: number, size: number, bed: number }

---------------------------------------------------------------------- where they live: the same for everybody

local function new(kind: string, x: number, y: number, z: number, round: number, a: number, b: number, bed: number): Beast
	local k = BEASTS.Kinds[kind]
	return {
		kind = kind, x = x, y = y, z = z, round = round, turn = k.speed / round * (if a < 0.5 then -1 else 1), seed = (a + b) * 50,
		size = k.size[1] + (k.size[2] - k.size[1]) * b, bed = bed,
	}
end

local function height(kind: string, bed: number, h: number): number
	local k = BEASTS.Kinds[kind]
	return if k.over then bed + k.over[1] + (k.over[2] - k.over[1]) * h else math.max(-(k.under[1] + (k.under[2] - k.under[1]) * h), bed + k.clear)
end

-- One square of the open sea holds one of them or none.
function Beasts.home(i: number, j: number): Beast?
	local cell = BEASTS.Cell
	local x, z = (i + 0.3 + 0.4 * hash(i + 2, j)) * cell, (j + 0.3 + 0.4 * hash(j, i + 6)) * cell
	if hash(i + 13, j + 5) > BEASTS.Share or not Sea.covers(x, z) or Sites.near(x, z, BEASTS.Apart) or Sites.kept(x, z, BEASTS.Apart) then
		return nil
	end
	local kinds = BEASTS.Regions[Sea.region(x, z)]
	local bed = Sites.floor(x, z, Sea.bed(x, z))
	if not kinds then
		return nil
	end
	local kind = kinds[1 + math.floor(hash(i, j + 17) * #kinds * 0.999)]
	if bed > -BEASTS.Kinds[kind].needs then
		return nil
	end
	local round = 38 + 22 * hash(j + 3, i)
	return new(kind, x, height(kind, bed, hash(i + 9, j)), z, round, hash(i, j + 23), hash(j + 19, i), bed)
end

-- What lives at a dive site: the swimmers of the open water circle over it, the bass round its foot, so that none goes through a wall.
function Beasts.around(site: any): { Beast }
	local list: { Beast } = {}
	if Sites.kept(site.x, site.z, 0) then
		return list
	end
	for n, kind in BEASTS.Sites[site.id] or {} do
		local over = BEASTS.Kinds[kind].over ~= nil
		local deep = -site.floor > BEASTS.Roof + BEASTS.Kinds[kind].under[1]
		local round = site.radius * (if over or not deep then BEASTS.Foot else BEASTS.Above[1 + n % #BEASTS.Above])
		local h = hash(n, site.radius + site.x)
		local y = if over then height(kind, site.floor, h) elseif deep then math.max(math.min(site.floor + BEASTS.Roof + 14 * h, -BEASTS.Kinds[kind].under[1]), site.floor + BEASTS.Roof) else height(kind, site.floor, h)
		table.insert(list, new(kind, site.x, y, site.z, round, hash(n + 4, site.x), (n * 0.37 + h) % 1, site.floor))
	end
	return list
end

---------------------------------------------------------------------- how they move

-- A wide round that is never quite the same twice; the turtle climbs for air now and then.
function Beasts.path(b: Beast, t: number): Vector3
	local w = b.turn * t + b.seed
	local r = b.round * (1 + 0.08 * math.sin(w * 0.37 + b.seed) + 0.04 * math.sin(w * 1.7))
	local k = BEASTS.Kinds[b.kind]
	return Vector3.new(b.x + math.cos(w) * r, b.y + math.sin(t * k.bob[2] + b.seed) * k.bob[1], b.z + math.sin(w) * r)
end

local function piece(out: { { any } }, name: string, frame: CFrame, turn: CFrame?): CFrame
	local p = PIECES[name]
	local moved = if turn then frame * CFrame.new(p.hinge) * turn * CFrame.new(-p.hinge) else frame
	table.insert(out, { name, moved * CFrame.new(p.middle) })
	return moved
end

local ANGLES = CFrame.Angles
local MOVE: { [string]: ({ { any } }, number, number, number) -> () } = {}

-- One stroke, then a glide with the wings a little lifted; after a few strokes a longer glide. In a hurry it hardly glides.
function MOVE.turtle(out, t, seed, gait)
	local k = BEASTS.Kinds.turtle
	local p = t / k.stroke + seed
	local rows = math.clamp(math.sin(p * 2 * math.pi / k.strokes) * 2.2 + 0.9 + gait * 2, 0, 1)
	local x = math.min(p % 1 / (1 - k.glide * (1 - 0.6 * math.clamp(gait, 0, 1))), 1)
	local e = math.sin(x * math.pi) ^ 2 * rows -- nothing turns while it glides
	local a = x * x * (3 - 2 * x) * 2 * math.pi
	local flap, twist, sweep = 0.12 + 0.62 * math.sin(a) * rows, 0.38 * math.cos(a) * e, 0.14 * math.cos(a) * e
	local body = ANGLES(0.05 * math.sin(a) * rows, 0, 0.03 * math.sin(p * 1.9))
	piece(out, "TurtleBody", body)
	piece(out, "TurtleFlipper", body, ANGLES(0, sweep, flap) * ANGLES(-twist, 0, 0))
	piece(out, "TurtleFlipperL", body, ANGLES(0, -sweep, -flap) * ANGLES(-twist, 0, 0))
end

-- A slow wave runs through the wings: outward, the tip after the root, and from front to back, the front edge ahead of the hind one.
function MOVE.ray(out, t, seed, gait)
	local k = BEASTS.Kinds.ray
	local a = (t / k.stroke + seed) * 2 * math.pi
	local much = 0.72 + 0.28 * math.sin(a * 0.13 + seed) + gait * 0.3
	local root, tip = 0.06 + 0.30 * much * math.sin(a), 0.05 + 0.46 * much * math.sin(a - 1.05)
	local near, far = k.wave * 0.45 * much * math.cos(a), k.wave * much * math.cos(a - 1.05)
	local body = CFrame.new(0, -0.22 * much * math.sin(a), 0) * ANGLES(0.05 * much * math.cos(a), 0, 0)
	piece(out, "RayBody", body)
	piece(out, "RayOuter", piece(out, "RayInner", body, ANGLES(near, 0, root)), ANGLES(far, 0, tip))
	piece(out, "RayOuterL", piece(out, "RayInnerL", body, ANGLES(near, 0, -root)), ANGLES(far, 0, -tip))
end

-- A heavy body: the head hardly moves, the tail does the work.
function MOVE.bass(out, t, seed, gait)
	local a = (t / BEASTS.Kinds.bass.stroke + seed) * 2 * math.pi
	local much = 0.75 + 0.25 * math.sin(a * 0.17) + gait
	local front = piece(out, "BassFront", ANGLES(0, 0.05 * much * math.sin(a), 0.03 * math.sin(a * 0.4)))
	local middle = piece(out, "BassMiddle", front, ANGLES(0, 0.13 * much * math.sin(a - 0.8), 0))
	piece(out, "BassTail", middle, ANGLES(0, 0.30 * much * math.sin(a - 1.7), 0))
end

-- Where every piece of an animal is, in studs of the model, seen from its middle. gait = 0 at ease, 1 hurrying away.
function Beasts.pieces(kind: string, t: number, seed: number, gait: number): { { any } }
	local out = {}
	MOVE[kind](out, t, seed, gait)
	return out
end

---------------------------------------------------------------------- drawing

type Shown = { b: Beast, parts: { BasePart }, off: Vector3, gait: number, beat: number, far: number, placed: boolean }
local shown: { [string]: Shown } = {}
local spare: { [string]: { BasePart } } = {}
local folder: Folder? = nil
local living = 0

local function part(name: string, size: number): BasePart?
	local kept = spare[name] and table.remove(spare[name])
	if not kept then
		local meshes = ReplicatedStorage:FindFirstChild("DiveMeshes")
		local source = meshes and meshes:FindFirstChild(name)
		if not source or not source:IsA("BasePart") then
			return nil
		end
		local p = source:Clone()
		p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = name, true, false, false, false, false
		kept = p
	end
	local p = kept :: BasePart
	p.Size = PIECES[name].size * size
	p.Parent = folder
	return p
end

local function putAway(key: string)
	local s = shown[key]
	shown[key] = nil
	living -= 1
	for _, p in s.parts do
		p.Parent = nil
		spare[p.Name] = spare[p.Name] or {}
		table.insert(spare[p.Name], p)
	end
end

local function bringOut(key: string, b: Beast, most: number)
	if living >= most then
		return
	end
	local parts: { BasePart } = {}
	for _, one in Beasts.pieces(b.kind, 0, b.seed, 0) do
		local p = part(one[1], b.size)
		if not p then
			for _, had in parts do
				had:Destroy()
			end
			return -- its models are not uploaded yet
		end
		table.insert(parts, p)
	end
	living += 1
	shown[key] = { b = b, parts = parts, off = Vector3.zero, gait = 0, beat = 0, far = 0, placed = false }
end

function Beasts.count(): number
	return living
end

function Beasts.clear()
	for key in shown do
		putAway(key)
	end
end

local moving: { BasePart }, places: { CFrame } = {}, {}

local function where(b: Beast, t: number, now: number): Vector3
	local at = Beasts.path(b, t)
	local k = BEASTS.Kinds[b.kind]
	local ground = Sites.floor(at.X, at.Z, Sea.bed(at.X, at.Z)) + k.clear * b.size
	local top = Sea.level(at.X, at.Z, now) - BEASTS.Top * b.size
	return Vector3.new(at.X, math.min(math.max(if k.over then at.Y else Life.ride(at.Y, b.bed, Sea.level(at.X, at.Z, now)), ground), top), at.Z)
end

local function draw(s: Shown, dt: number, now: number, swimmer: Vector3?)
	local b = s.b
	local at, on = where(b, now, now), where(b, now + 0.6, now)
	-- it keeps its distance from a diver, without haste
	local want, hurry = Vector3.zero, 0
	if swimmer then
		local away = at - swimmer
		local near = 1 - away.Magnitude / (BEASTS.Shy + 4 * b.size)
		if near > 0 then
			want, hurry = Vector3.new(away.X, math.max(0, away.Y) * 0.5, away.Z).Unit * BEASTS.Push * near, near
		end
	end
	local ease = 1 - math.exp(-dt * 1.1)
	local before = s.off
	s.off += (want - s.off) * ease
	s.gait += (hurry - s.gait) * ease
	s.beat += dt * (1 + 0.9 * s.gait) -- the strokes quicken without a jump
	at += s.off
	local way = on - at + s.off + (s.off - before) / math.max(dt, 1e-3) * 0.6
	if way.Magnitude < 0.05 then
		way = Vector3.new(0, 0, -1)
	end
	way = Vector3.new(way.X, math.clamp(way.Y, -0.5 * math.sqrt(way.X * way.X + way.Z * way.Z) - 0.01, 0.5 * math.sqrt(way.X * way.X + way.Z * way.Z) + 0.01), way.Z)
	local k = BEASTS.Kinds[b.kind]
	local frame = CFrame.lookAt(at, at + way) * ANGLES(0, 0, k.bank * (if b.turn > 0 then -1 else 1))
	for n, one in Beasts.pieces(b.kind, s.beat + b.seed, b.seed, s.gait) do
		local c = one[2] :: CFrame
		table.insert(moving, s.parts[n])
		table.insert(places, frame * (c.Rotation + c.Position * b.size))
	end
end

local WHITE = Color3.new(1, 1, 1) -- the colours sit in the corners of the models
local slow, frame, level, asked = 0, 0, -1, nil :: any

local function look(now: number, under: boolean, eye: Vector3)
	if not folder then
		local f = Instance.new("Folder")
		f.Name, f.Parent = "DiveBeasts", workspace
		folder = f
	end
	if level ~= Quality.GetLevel() then
		Beasts.clear()
		level = Quality.GetLevel()
	end
	local most, range = BEASTS.Most[level], BEASTS.Range[level]
	local wet = Sea.covers(eye.X, eye.Z) and eye.Y < Config.Life.Above
	for key, s in shown do
		local at = where(s.b, now, now)
		s.far = (at - eye).Magnitude
		local shallow = Sea.level(at.X, at.Z, now) - s.b.bed < BEASTS.Kinds[s.b.kind].clear * s.b.size + BEASTS.Top * s.b.size + 4
		if not wet or shallow or s.far > range + 30 then
			putAway(key)
		else
			local c = Life.fromAbove(WHITE, false, at.X, at.Y, at.Z, under, now)
			for _, p in s.parts do
				p.Color = c
			end
		end
	end
	local wanted = ReplicatedStorage:GetAttribute("DiveBeastAt") -- the F2 menu: { kind } @ place
	if wanted ~= asked then
		asked = wanted
		if shown.asked then
			putAway("asked")
		end
		local kind = ReplicatedStorage:GetAttribute("DiveBeast")
		if typeof(wanted) == "Vector3" and type(kind) == "string" and BEASTS.Kinds[kind] then
			local at: Vector3 = wanted
			bringOut("asked", { kind = kind, x = at.X, y = at.Y, z = at.Z, round = 16, turn = BEASTS.Kinds[kind].speed / 16, seed = 3, size = 1, bed = -math.huge }, math.huge)
		end
	end
	if not wet then
		return
	end
	local function offer(key: string, b: Beast)
		if not shown[key] and (where(b, now, now) - eye).Magnitude < range then
			bringOut(key, b, most)
		end
	end
	for _, site in Sites.Sites do
		if (site.x - eye.X) ^ 2 + (site.z - eye.Z) ^ 2 < (site.radius * 1.2 + range) ^ 2 then
			for n, b in Beasts.around(site) do
				offer(site.id .. n, b)
			end
		end
	end
	local ci, cj = math.floor(eye.X / BEASTS.Cell), math.floor(eye.Z / BEASTS.Cell)
	for i = ci - 2, ci + 2 do
		for j = cj - 2, cj + 2 do
			local b = Beasts.home(i, j)
			if b then
				offer(i .. ":" .. j, b)
			end
		end
	end
end

-- Your own diver: every client makes its animals shy of its own player only, so nothing has to be sent.
local function diver(under: boolean): Vector3?
	local body = under and Players.LocalPlayer.Character
	local root = body and body:FindFirstChild("HumanoidRootPart")
	return if root then (root :: BasePart).Position else nil
end

function Beasts.step(dt: number, now: number, under: boolean)
	local eye = workspace.CurrentCamera.CFrame.Position
	slow -= dt
	if slow <= 0 then
		slow = 0.5
		look(now, under, eye)
	end
	if living == 0 then
		return
	end
	frame += 1
	local swimmer = diver(under)
	table.clear(moving)
	table.clear(places)
	for _, s in shown do
		if s.far < BEASTS.Near or not s.placed or frame % 3 == 0 then
			draw(s, if s.far < BEASTS.Near or not s.placed then dt else dt * 3, now, swimmer)
			s.placed = true
		end
	end
	if #moving > 0 then
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Beasts
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveEel', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: draws the reef eel (a moray): its skinned mesh stands in the middle of its burrow and moves by MorayMotion; the server says only when, where to and how far it strikes.
-- Dependencies: MorayMotion, MorayRig (animation thread), DiveConfig.Eel, QualityService; ReplicatedStorage.DiveMeshes.Moray and .Moray_Mid (MeshParts with bones). Client only.
-- Public: new(burrow, folder) -> eel; step(eel, dt, now, eye, lampNear) ; drop(eel). The burrow is the server's part "DiveEel" with the attributes Warned, Aim, Reach.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Motion = require(ReplicatedStorage:WaitForChild("MorayMotion")) :: any
local Rig = require(ReplicatedStorage:WaitForChild("MorayRig")) :: any
local EEL = Config.Eel
local LASTS = Motion.Strike.frames / 60

local DiveEel = {}

export type Eel = { burrow: BasePart, folder: Instance, state: any, name: string?, mesh: MeshPart?, bones: { [string]: Bone }, wait: number }

function DiveEel.new(burrow: BasePart, folder: Instance): Eel
	return { burrow = burrow, folder = folder, state = Motion.new(Rig.Parts, burrow.Position.X + burrow.Position.Z), bones = {}, wait = 0 }
end

function DiveEel.drop(e: Eel)
	if e.mesh then
		e.mesh:Destroy()
	end
	e.mesh, e.name = nil, nil
	table.clear(e.bones)
end

-- The nearer mesh or the lighter one. The models may not be there yet: then nothing is drawn, and the bite's warning on the HUD still tells.
local function choose(e: Eel, far: number)
	local near = far < EEL.Fine[Quality.GetLevel()] * (if e.name == "Moray" then 1.1 else 1)
	local name = if near then "Moray" else "Moray_Mid"
	if name == e.name then
		return
	end
	local meshes = ReplicatedStorage:FindFirstChild("DiveMeshes")
	local source = meshes and meshes:FindFirstChild(name)
	if not source or not source:IsA("MeshPart") then
		return
	end
	DiveEel.drop(e)
	local mesh = source:Clone()
	mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery = true, false, false, false
	for _, bone in mesh:GetDescendants() do
		if bone:IsA("Bone") then
			e.bones[bone.Name] = bone
		end
	end
	local root = e.bones.Root
	-- upright, its Root in the middle of the opening; this part is never turned, the movement turns by itself
	mesh.CFrame = CFrame.new(e.burrow.Position) * (if root then root.CFrame:Inverse() else CFrame.new())
	mesh.Parent = e.folder
	e.mesh, e.name = mesh, name
end

function DiveEel.step(e: Eel, dt: number, now: number, eye: Vector3, nearest: Vector3?, lamp: boolean)
	local far = (e.burrow.Position - eye).Magnitude
	if far > EEL.Drawn then
		if e.mesh then
			DiveEel.drop(e)
		end
		return
	end
	e.wait -= dt
	if e.wait <= 0 then
		e.wait = 0.5
		choose(e, far)
	end
	if not e.mesh then
		return
	end
	local warned = e.burrow:GetAttribute("Warned")
	local since: number? = if type(warned) == "number" and warned > 0 then now - warned else nil
	if since and (since < 0 or since > LASTS) then
		since = nil
	end
	local pose = Motion.update(e.state, dt, {
		since = since, aim = e.burrow:GetAttribute("Aim"), reach = e.burrow:GetAttribute("Reach"),
		look = nearest and nearest - e.burrow.Position, lamp = lamp,
	})
	for name, turn in pose do
		local bone = e.bones[name]
		if bone then
			bone.Transform = turn
		end
	end
end

return DiveEel
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveFloor', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the ground a diver sees and touches, anywhere in the sea: plain wedges in tiles round the eye, two to a triangle, taken from a pool. No editable mesh, so no device can refuse it.
-- Dependencies: DiveConfig.Floor, DiveGround, DiveSites, ElysiumTheme.Dive.Land, QualityService, Sea. Client only.
-- Public: start(parent), step(eye, shown, reach) (each frame; one tile is laid or a few are shown), shade(x, y, z, up, i) -> the colour of the ground and the name of its painted picture, y(x, z) -> the height of the facets, clear(), count() -> tiles laid, tiles shown, tiles still missing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Ground = require(here:WaitForChild("DiveGround")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local FLOOR = Config.Floor

local Floor = {}
type Tile = { model: Model, wedges: { WedgePart }, used: number, i: number, j: number, shown: boolean }
local parent: Instance
local tiles: { [string]: Tile } = {}
local spare: { Tile } = {}
local queue: { { i: number, j: number, far: number } } = {}
local cells, atI, atJ, atReach = 4, 1e9, 1e9, 0
local laid, visible, idle = 0, 0, 0
local painted = game:GetService("MaterialService"):FindFirstChild(FLOOR.Skin.sand) ~= nil

local function wedge(model: Model): WedgePart
	local p = Instance.new("WedgePart")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, true, false, true, false
	p.Material, p.TopSurface, p.BottomSurface = Enum.Material.Sand, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- the colour of one facet, and the picture it wears: even, as if cut from one stone; steep ones darker, and grey where no daylight comes
local function shade(x: number, y: number, z: number, up: number, i: number): (Color3, string)
	local wander = FLOOR.Wander -- the border between two seas is a ragged one
	local region = Sea.region(x + math.noise(x / 90, z / 90, 3.1) * wander, z + math.noise(x / 90, z / 90, 8.4) * wander)
	local light = Theme.Dive.Land[region] or Theme.Dive.Land.orchard
	local tone = math.clamp(0.5 + 0.035 * (Ground.hash(x, z, i) - 0.5) + 0.3 * math.noise(x / 150, z / 150, 4.2) - 0.38 * math.clamp((0.93 - up) * 4, 0, 1), 0, 0.999) * (#light - 1)
	local k = math.floor(tone)
	local own = light[k + 1]:Lerp(light[k + 2], tone - k)
	local dark = math.clamp((-y - FLOOR.Dusk[1]) / (FLOOR.Dusk[2] - FLOOR.Dusk[1]), 0, 1)
	if dark > 0 then
		local night = Theme.Dive.Land.night
		own = own:Lerp(night[k + 1]:Lerp(night[k + 2], tone - k), dark)
	end
	if painted then
		own = Color3.new(math.min(own.R * FLOOR.Gain, 1), math.min(own.G * FLOOR.Gain, 1), math.min(own.B * FLOOR.Gain, 1))
	end
	return own, if region == "sunless" or dark > 0.5 then FLOOR.Skin.silt elseif FLOOR.Stony[region] then FLOOR.Skin.grit else FLOOR.Skin.sand
end

Floor.shade = shade

local THICK = FLOOR.Thick
local function facet(t: Tile, a: Vector3, b: Vector3, c: Vector3, i: number)
	local ab, ac, bc = b - a, c - a, c - b
	local ab2, ac2, bc2 = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if ab2 > ac2 and ab2 > bc2 then
		a, c = c, a
	elseif ac2 > bc2 and ac2 > ab2 then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up, back = bc:Cross(right).Unit, bc.Unit
	local high = math.abs(ab:Dot(up))
	local sink = right * (if right.Y > 0 then -THICK / 2 else THICK / 2) -- the top face runs through the corners, so that no gap opens between two facets
	local mid = (a + b + c) / 3
	local color, skin = shade(mid.X, mid.Y, mid.Z, math.abs(right.Y), i)
	local model = t.model
	local n = t.used
	for k = 1, 2 do
		local p = t.wedges[n + k]
		if not p then
			p = wedge(model)
			t.wedges[n + k] = p
		end
		p.Color = color
		if p.MaterialVariant ~= skin then
			p.MaterialVariant = skin
		end
		if k == 1 then
			p.Size = Vector3.new(THICK, high, math.abs(ab:Dot(back)))
			p.CFrame = CFrame.fromMatrix((a + b) / 2 + sink, right, up, back)
		else
			p.Size = Vector3.new(THICK, high, math.abs(ac:Dot(back)))
			p.CFrame = CFrame.fromMatrix((a + c) / 2 + sink, -right, up, -back)
		end
	end
	t.used = n + 2
end

local corners: { Vector3 } = {}
local function corner(x: number, z: number): number
	return Sites.floor(x, z, Sea.bed(x, z)) - FLOOR.Under
end

-- The height of the facets themselves: between two corners they run straight where the land bends, so what lies flat on the ground has to ask for this.
local heights: { [string]: number } = {}
local many = 0
local function high(a: number, b: number, step: number): number
	local key = a .. "," .. b
	local y = heights[key]
	if not y then
		if many > 3000 then
			table.clear(heights)
			many = 0
		end
		y = corner(a * step, b * step)
		heights[key] = y
		many += 1
	end
	return y
end
function Floor.y(x: number, z: number): number
	local step = FLOOR.Tile / cells
	local a, b = math.floor(x / step), math.floor(z / step)
	local u, v = x / step - a, z / step - b
	local right, down = high(a + 1, b, step), high(a, b + 1, step)
	if u + v <= 1 then
		local o = high(a, b, step)
		return o + (right - o) * u + (down - o) * v
	end
	local o = high(a + 1, b + 1, step)
	return o + (down - o) * (1 - u) + (right - o) * (1 - v)
end

local function lay(i: number, j: number)
	local t = table.remove(spare)
	if not t then
		local model = Instance.new("Model")
		model.Name = "DiveFloor"
		t = { model = model, wedges = {}, used = 0, i = i, j = j, shown = false }
	end
	local tile = t :: Tile
	tile.i, tile.j, tile.used = i, j, 0
	local step, n = FLOOR.Tile / cells, cells + 1
	for b = 0, cells do
		for a = 0, cells do
			local x, z = i * FLOOR.Tile + a * step, j * FLOOR.Tile + b * step
			corners[b * n + a + 1] = Vector3.new(x, corner(x, z), z)
		end
	end
	for b = 0, cells - 1 do
		for a = 1, cells do
			local k = b * n + a
			facet(tile, corners[k], corners[k + n], corners[k + 1], 1)
			facet(tile, corners[k + 1], corners[k + n], corners[k + n + 1], 2)
		end
	end
	tiles[i .. "," .. j] = tile
	laid += 1
end

local function show(t: Tile, on: boolean)
	if t.shown ~= on then
		t.shown = on
		t.model.Parent = if on then parent else nil
		visible += if on then 1 else -1
	end
end

local function away(i: number, j: number, eye: Vector3): number -- studs from the eye to the nearest edge of a tile
	local s = FLOOR.Tile
	local dx, dz = math.max(i * s - eye.X, eye.X - (i + 1) * s, 0), math.max(j * s - eye.Z, eye.Z - (j + 1) * s, 0)
	return math.sqrt(dx * dx + dz * dz)
end

local function plan(eye: Vector3, reach: number)
	for key, t in tiles do
		if away(t.i, t.j, eye) > reach + FLOOR.Keep then
			show(t, false)
			tiles[key] = nil
			laid -= 1
			table.insert(spare, t)
		end
	end
	table.clear(queue)
	local r = math.ceil(reach / FLOOR.Tile)
	for j = atJ - r, atJ + r do
		for i = atI - r, atI + r do
			local far = away(i, j, eye)
			if far <= reach and not tiles[i .. "," .. j] then
				table.insert(queue, { i = i, j = j, far = far })
			end
		end
	end
	table.sort(queue, function(a, b)
		return a.far > b.far
	end) -- the nearest is taken from the end
end

function Floor.clear()
	for key, t in tiles do
		t.model:Destroy()
		tiles[key] = nil
	end
	for _, t in spare do
		t.model:Destroy()
	end
	table.clear(spare)
	table.clear(queue)
	laid, visible, atI = 0, 0, 1e9
end

function Floor.step(eye: Vector3, shown: boolean, reach: number)
	if not shown then
		if visible > 0 then
			local n = 0
			for _, t in tiles do
				if t.shown then
					show(t, false)
					n += 1
					if n >= FLOOR.Turns then
						break
					end
				end
			end
		elseif laid + #spare > 0 then
			idle += 1
			if idle > FLOOR.Rest then -- whoever goes ashore needs none of it
				Floor.clear()
			end
		end
		return
	end
	idle = 0
	local i, j = math.floor(eye.X / FLOOR.Tile), math.floor(eye.Z / FLOOR.Tile)
	if i ~= atI or j ~= atJ or math.abs(reach - atReach) > FLOOR.Slack then
		atI, atJ, atReach = i, j, reach
		plan(eye, reach + FLOOR.Slack)
	end
	local most = if laid - #queue < FLOOR.First then FLOOR.Rush else 1 -- who falls in from the air must not wait for the ground under them
	for _ = 1, most do
		local next_ = table.remove(queue)
		if not next_ then
			break
		end
		lay(next_.i, next_.j)
	end
	if visible < laid then
		local n = 0
		for _, t in tiles do
			if not t.shown then
				show(t, true)
				n += 1
				if n >= FLOOR.Turns then
					break
				end
			end
		end
	end
end

function Floor.count(): (number, number, number)
	return laid, visible, #queue
end

function Floor.start(under: Instance)
	parent = under
	cells = FLOOR.Cells[Quality.GetLevel()]
	Quality.OnChanged(function(level: number)
		if FLOOR.Cells[level] ~= cells then
			Floor.clear()
			table.clear(heights)
			many = 0
			cells = FLOOR.Cells[level]
		end
	end)
end

return Floor
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveStrew', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what stands on the open sea's ground round a diver: reefs, pillars, vineyards, wrecks, kelp. The same things in the same places for everybody (DiveGround), from a pool.
-- Dependencies: DiveConfig.Strew, DiveGround, DiveSites, QualityService, Sea; ReplicatedStorage.DiveModels.Sea_<kind> (a Model or MeshPart, pivot on the ground). Without those models nothing stands there and the plain weed grows on. Client only.
-- Public: start(parent), on() -> boolean, step(eye, shown, reach, dt) (each frame), count() -> pieces standing, squares still missing; asked(who) -> the piece the F2 menu wants; land (what DiveGround asks for); for DiveCrawl: lend(thing) -> piece?, move(piece, at, size, tall), lose(piece).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Ground = require(here:WaitForChild("DiveGround")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local Floor = require(here:WaitForChild("DiveFloor")) :: any
local STREW = Config.Strew

local Strew = {}
type Piece = { kind: string, key: string, parts: { BasePart }, root: PVInstance }
type Layer = "b" | "s" | "f" -- big, small, fine
type Square = { i: number, j: number, size: number, pieces: { Piece }, layer: Layer }
local parent: Instance
local sources: { [string]: PVInstance } = {}
local base: { [string]: { { size: Vector3, at: CFrame } } } = {}
local ready = false
local pool: { [string]: { Piece } } = {}
local squares: { [string]: Square } = {}
local scenes: { [string]: { any } } = {}
local queue: { { i: number, j: number, layer: Layer, far: number } } = {}
local fading: { [Piece]: number } = {} -- what is only seen close by comes and goes softly: 0 unseen .. 1 there; below 0 it is going
local atX, atZ, atReach = 1e9, 1e9, 0
local standing, held = 0, 0

local land = {
	floor = function(x: number, z: number): number
		return Sites.floor(x, z, Sea.bed(x, z)) - Config.Floor.Under
	end,
	region = function(x: number, z: number): string
		return (Sea.region(x, z))
	end,
	free = function(x: number, z: number): boolean
		return Sea.covers(x, z) and not Sites.kept(x, z, STREW.Apart) and not Sites.near(x, z, 0)
	end,
}
Strew.land = land

local function partsOf(root: PVInstance): { BasePart }
	if root:IsA("BasePart") then
		return { root }
	end
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

-- What lives in the dark carries small lights: put on a copy of the model, so that nothing has to be uploaded for them.
local function withGlints(kind: string, model: PVInstance): PVInstance
	local spots, colour = STREW.Glints[kind], Theme.Dive.Glint and Theme.Dive.Glint[kind]
	if not spots or not colour or not model:IsA("Model") then
		return model
	end
	local copy = model:Clone()
	local pivot = copy:GetPivot()
	for _, s in spots do
		local p = Instance.new("Part")
		p.Name, p.Shape, p.Material, p.Color = "Glint", Enum.PartType.Ball, Enum.Material.Neon, colour
		p.Size, p.CFrame = Vector3.one * s[4], pivot * CFrame.new(s[1], s[2], s[3])
		p:SetAttribute("Soft", true)
		p.Parent = copy
	end
	return copy
end

function Strew.on(): boolean
	if ready then
		return true
	end
	local models = ReplicatedStorage:FindFirstChild("DiveModels")
	if not models or not models:FindFirstChild("Sea_rocks_a") then
		return false
	end
	for kind in Ground.Wide do
		local m = models:FindFirstChild("Sea_" .. kind)
		if m then
			local source = withGlints(kind, m :: PVInstance)
			sources[kind], base[kind], pool[kind] = source, {}, {}
			local pivot = source:GetPivot()
			for k, p in partsOf(source) do
				base[kind][k] = { size = p.Size, at = pivot:ToObjectSpace(p.CFrame) }
			end
		end
	end
	ready = true
	return true
end

local function stand(t: any): Piece?
	local source = sources[t.kind]
	if not source then
		return nil
	end
	local key = if t.tone then t.kind .. "*" else t.kind -- those without their picture wait apart: changing it would load it anew
	if not pool[key] then
		pool[key] = {}
	end
	local piece = table.remove(pool[key])
	if piece then
		held -= 1
	else
		local root = source:Clone() :: PVInstance
		piece = { kind = t.kind, key = key, parts = partsOf(root), root = root }
		local hard = STREW.Hard[t.kind] == true
		for _, p in (piece :: Piece).parts do
			local firm = hard and p:GetAttribute("Soft") ~= true -- weed and small growth on a hard thing let you through
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, firm, false, firm, false
			if t.tone and p:IsA("MeshPart") and p.TextureID ~= "" then
				p.TextureID, p.Name = "", "Growth"
				p.Material, p.MaterialVariant = Enum.Material.Sand, Config.Floor.Skin.sand
			end
		end
	end
	local own = piece :: Piece
	local at = CFrame.Angles(0, t.yaw, 0)
	local y = t.y
	if Ground.Lies[t.kind] then -- it lies on the slope, and on the facet that is drawn there, not on the land's own curve: otherwise it hangs over the sand
		y = Floor.y(t.x, t.z) - (t.down or 0)
		local gx, gz = (Floor.y(t.x + 2, t.z) - Floor.y(t.x - 2, t.z)) / 4, (Floor.y(t.x, t.z + 2) - Floor.y(t.x, t.z - 2)) / 4
		at = CFrame.fromMatrix(Vector3.zero, Vector3.new(1, gx, 0).Unit, Vector3.new(-gx, 1, -gz).Unit) * at
	else
		at *= CFrame.Angles(t.lean, 0, 0)
	end
	at += Vector3.new(t.x, y, t.z)
	local tint: Color3?, skin: string? = nil, nil
	if Ground.Tinted[t.kind] then
		tint, skin = Floor.shade(t.x, t.y, t.z, 1, 1)
	end
	local stone = STREW.Rock[land.region(t.x, t.z)] or STREW.Rock.orchard
	local build = if t.build then Vector3.new(t.build[1], t.build[2], t.build[3]) * t.size else Vector3.one * t.size
	local growth: Color3? = nil
	if t.tone then
		local tones = Theme.Dive.Growth[land.region(t.x, t.z)] or Theme.Dive.Growth.orchard
		growth = tones[1 + math.floor(t.tone * #tones)]
	end
	for k, p in own.parts do
		local b = base[t.kind][k]
		if t.build then -- the parts stand in quarter turns, so their own sides are the piece's
			local r, u, l = b.at.RightVector, b.at.UpVector, b.at.LookVector
			p.Size = b.size * Vector3.new(math.abs(r:Dot(build)), math.abs(u:Dot(build)), math.abs(l:Dot(build)))
		else
			p.Size = b.size * t.size
		end
		p.CFrame = at * (b.at.Rotation + b.at.Position * build)
		if growth and p.Name == "Growth" then
			p.Color = growth
		end
		if tint then
			p.Color, p.MaterialVariant = tint, skin :: string
		elseif p.Name == "Rock" and p.MaterialVariant ~= stone then
			p.MaterialVariant = stone
		end
	end
	own.root.Parent = parent
	standing += 1
	return own
end

local function lose(p: Piece)
	if fading[p] then
		fading[p] = nil
		for _, part in p.parts do
			part.Transparency = 0
		end
	end
	p.root.Parent = nil
	standing -= 1
	if held < STREW.Spare then
		held += 1
		table.insert(pool[p.key], p)
	else
		p.root:Destroy()
	end
end

local function drop(key: string, s: Square)
	squares[key] = nil
	for _, p in s.pieces do
		if s.layer == "f" then
			fading[p] = -(fading[p] or 1)
		else
			lose(p)
		end
	end
end

local function fade(dt: number)
	for p, k in fading do
		k += dt / STREW.Fade
		if k >= 1 or k >= 0 and k - dt / STREW.Fade < 0 then
			if k < 1 then -- it was going, and is gone
				lose(p)
				continue
			end
			k = 1
		end
		fading[p] = if k < 1 then k else nil
		for _, part in p.parts do
			part.Transparency = 1 - math.abs(k)
		end
	end
end

Strew.lend, Strew.lose = stand, lose
function Strew.move(p: Piece, at: CFrame, size: number, tall: number)
	for k, part in p.parts do
		local b = base[p.kind][k]
		if tall < 0.995 or part.Size.Y ~= b.size.Y * size then
			part.Size = Vector3.new(b.size.X, b.size.Y * tall, b.size.Z) * size
		end
		part.CFrame = at * (b.at.Rotation + b.at.Position * Vector3.new(1, tall, 1) * size)
	end
end

local function scene(i: number, j: number): { any }
	local key = i .. "," .. j
	local list = scenes[key]
	if not list then
		list = Ground.scene(i, j, land)
		scenes[key] = list
	end
	return list
end

local near: { any } = {}
local SIZE: { [Layer]: number } = { b = Ground.Scene, s = Ground.Small, f = Ground.Fine }
local less = 0 -- 0 .. 1: thinner corals and small things, where they cost too much (attribute SeaFloorLess on ReplicatedStorage, else Config.Strew.Less)
local function fill(i: number, j: number, layer: Layer)
	local big = layer == "b"
	local s: Square = { i = i, j = j, size = SIZE[layer], pieces = {}, layer = layer }
	local list
	if big then
		list = scene(i, j)
	elseif layer == "f" then
		list = Ground.fine(i, j, land)
	else
		table.clear(near)
		local x, z = (i + 0.5) * Ground.Small, (j + 0.5) * Ground.Small
		local ci, cj = math.floor(x / Ground.Scene), math.floor(z / Ground.Scene)
		for b = cj - 1, cj + 1 do
			for a = ci - 1, ci + 1 do
				for _, t in scene(a, b) do
					if (t.x - x) ^ 2 + (t.z - z) ^ 2 < STREW.Beside * STREW.Beside then
						table.insert(near, t)
					end
				end
			end
		end
		list = Ground.strewn(i, j, land, near)
	end
	local share = STREW.Share[Quality.GetLevel()] * (1 - 0.5 * less)
	for k, t in list do
		if big and (less == 0 or not STREW.Growth[t.kind] or Ground.hash(i, j, 200 + k) > 0.5 * less) or not big and Ground.hash(i, j, 200 + k) < share then
			local p = stand(t)
			if p then
				table.insert(s.pieces, p)
				if layer == "f" then
					fading[p] = 0.01
					for _, part in p.parts do
						part.Transparency = 1
					end
				end
			end
		end
	end
	squares[layer .. i .. "," .. j] = s
end

local function away(i: number, j: number, size: number, eye: Vector3): number
	return math.sqrt(((i + 0.5) * size - eye.X) ^ 2 + ((j + 0.5) * size - eye.Z) ^ 2) - size * 0.7
end

local function plan(eye: Vector3, reach: number)
	for key, s in squares do
		if away(s.i, s.j, s.size, eye) > (if s.layer == "f" then STREW.Near + STREW.Step else reach + STREW.Keep) then
			drop(key, s)
		end
	end
	for key in scenes do -- only the ground round here is remembered
		local i, j = string.match(key, "^(-?%d+),(-?%d+)$")
		if away(tonumber(i) :: number, tonumber(j) :: number, Ground.Scene, eye) > reach + Ground.Scene * 3 then
			scenes[key] = nil
		end
	end
	table.clear(queue)
	for layer: Layer, size in SIZE do
		local range = if layer == "f" then STREW.Near else reach
		local ci, cj, r = math.floor(eye.X / size), math.floor(eye.Z / size), math.ceil(range / size) + 1
		for j = cj - r, cj + r do
			for i = ci - r, ci + r do
				local far = away(i, j, size, eye)
				if far < range and not squares[layer .. i .. "," .. j] then
					table.insert(queue, { i = i, j = j, layer = layer, far = far })
				end
			end
		end
	end
	table.sort(queue, function(a, b)
		return a.far > b.far
	end)
end

-- The F2 menu asks for one piece ahead of you: "kind:number" in DiveSeaPiece, the place in DiveSeaPieceAt. -> what to stand, if that is new
local heard: { [string]: string } = {}
function Strew.asked(who: string): any?
	local call, at = ReplicatedStorage:GetAttribute("DiveSeaPiece"), ReplicatedStorage:GetAttribute("DiveSeaPieceAt")
	if not call or not at or heard[who] == call then
		return nil
	end
	heard[who] = call
	local f = land.floor
	return { kind = string.match(call, "^[%w_]+"), x = at.X, y = f(at.X, at.Z), z = at.Z, yaw = 0, size = 1, lean = 0, gx = (f(at.X + 5, at.Z) - f(at.X - 5, at.Z)) / 10, gz = (f(at.X, at.Z + 5) - f(at.X, at.Z - 5)) / 10 }
end

local shownPiece: Piece? = nil
function Strew.step(eye: Vector3, shown: boolean, reach: number, dt: number)
	if not Strew.on() then
		return
	end
	fade(dt)
	local want = math.clamp(tonumber(ReplicatedStorage:GetAttribute("SeaFloorLess")) or STREW.Less, 0, 1)
	if want ~= less then
		less = want
		for key, s in squares do
			drop(key, s)
		end
		atX = 1e9
	end
	local t = Strew.asked("strew")
	if t and not Config.Crawl.Kinds[t.kind] then
		if shownPiece then
			lose(shownPiece :: Piece)
		end
		shownPiece = stand(t)
	end
	if not shown then
		local n = 0
		for key, s in squares do
			drop(key, s)
			n += 1
			if n >= STREW.Turns then
				break
			end
		end
		atX = 1e9
		return
	end
	if (eye.X - atX) ^ 2 + (eye.Z - atZ) ^ 2 > STREW.Step * STREW.Step or math.abs(reach - atReach) > STREW.Step then
		atX, atZ, atReach = eye.X, eye.Z, reach
		plan(eye, reach + STREW.Step)
	end
	for _ = 1, STREW.Each do
		local next_ = table.remove(queue)
		if not next_ then
			break
		end
		fill(next_.i, next_.j, next_.layer)
	end
end

function Strew.count(): (number, number)
	return standing, #queue
end

function Strew.start(under: Instance)
	parent = under
	Quality.OnChanged(function()
		for key, s in squares do
			drop(key, s)
		end
		atX = 1e9
	end)
end

return Strew
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveCrawl', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what lives on the open sea's ground: crabs that run sideways, flatfish that start up, shells that close. Looked at only; every client moves its own, shy of its own diver.
-- Dependencies: DiveConfig.Crawl, DiveGround (who lives where), DiveFloor (the height of its facets), DiveStrew (the models and the land), QualityService. Client only.
-- Public: step(dt, now, eye, shown, diver?) each frame, count() -> how many; maths: new(thing) -> Crawler, move(c, dt, now, diver?, floor) -> CFrame, squash.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Ground = require(here:WaitForChild("DiveGround")) :: any
local Floor = require(here:WaitForChild("DiveFloor")) :: any
local Strew = require(here:WaitForChild("DiveStrew")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local CRAWL = Config.Crawl

local Crawl = {}
export type Crawler = { kind: string, x: number, z: number, hx: number, hz: number, y: number, yaw: number, size: number, seed: number, up: Vector3, lift: number, run: number, rest: number, dx: number, dz: number, shut: number, pace: number }

function Crawl.new(t: any): Crawler
	local seed = Ground.hash(t.x, t.z, 9)
	return { kind = t.kind, x = t.x, z = t.z, hx = t.x, hz = t.z, y = t.y, yaw = t.yaw, size = t.size, seed = seed, up = Vector3.new(-t.gx, 1, -t.gz).Unit, lift = 0, run = 0, rest = 1 + 4 * seed, dx = 0, dz = 0, shut = 0, pace = 0 }
end

local function settle(c: Crawler, floor: (number, number) -> number)
	local y = floor(c.x, c.z)
	c.y, c.up = y, Vector3.new(y - floor(c.x + 2, c.z), 2, y - floor(c.x, c.z + 2)).Unit
end

-- It sets off: away from the diver if one is near, otherwise wherever, and never far from home.
local function off(c: Crawler, far: number, pace: number, diver: Vector3?, scared: boolean)
	local ax, az
	if scared and diver then
		ax, az = c.x - diver.X, c.z - diver.Z
	else
		local a = (c.seed * 977 + c.x * 3.1 + c.z * 1.7) % 6.28
		ax, az = math.cos(a) + (c.hx - c.x) / 9, math.sin(a) + (c.hz - c.z) / 9
	end
	local n = math.max(math.sqrt(ax * ax + az * az), 1e-3)
	c.dx, c.dz, c.run, c.pace = ax / n, az / n, far / pace, pace
end

function Crawl.move(c: Crawler, dt: number, now: number, diver: Vector3?, floor: (number, number) -> number): (CFrame, number)
	local near = 1e9
	if diver then
		near = (Vector3.new(c.x, c.y, c.z) - diver).Magnitude
	end
	local k = CRAWL.Kinds[c.kind]
	if c.kind == "clam" then
		c.shut += ((if near < k.shy then 1 else 0) - c.shut) * (1 - math.exp(-dt * (if near < k.shy then k.close else k.open)))
	elseif c.run > 0 then
		local go = math.min(dt, c.run)
		c.run -= go
		local ease = math.min(1, c.run * 3 + 0.25) -- it brakes at the end
		c.x += c.dx * c.pace * ease * go
		c.z += c.dz * c.pace * ease * go
		settle(c, floor)
		if c.run <= 0 then
			c.rest = k.rest[1] + k.rest[2] * ((c.seed * 31 + now) % 1)
		end
	else
		c.rest -= dt
		if near < k.shy then
			off(c, k.flee, k.fast, diver, true)
		elseif c.rest <= 0 and k.slow then
			off(c, k.stroll, k.slow, nil, false)
		end
	end
	local moving = c.run > 0
	local bob = 0
	if c.kind == "flatfish" then -- up off the sand in a cloud's height, and down again into it
		c.lift += ((if moving and c.run > 0.5 then k.high else 0) - c.lift) * (1 - math.exp(-dt * 3.5))
		bob = if moving then math.sin(now * 13 + c.seed * 9) * 0.22 else 0
		if moving then
			c.yaw = math.atan2(-c.dz, c.dx) -- the model looks along +X
		end
	elseif moving then -- a crab runs sideways and quivers as it runs
		local wanted = math.atan2(-c.dz, c.dx) + math.pi / 2
		c.yaw += (math.atan2(math.sin(wanted - c.yaw), math.cos(wanted - c.yaw))) * (1 - math.exp(-dt * 12))
		bob = math.abs(math.sin(now * 21 + c.seed * 9)) * 0.14
	end
	local up = if c.lift > 0.3 then c.up:Lerp(Vector3.yAxis, 0.5).Unit else c.up
	local front = Vector3.new(math.cos(c.yaw), 0, -math.sin(c.yaw))
	local right = (front - up * front:Dot(up)).Unit
	local roll = if c.kind == "flatfish" and moving then CFrame.Angles(0, math.sin(now * 13 + c.seed * 9) * 0.12, math.sin(now * 13 + c.seed * 9 - 1) * 0.1) else CFrame.identity
	return CFrame.fromMatrix(Vector3.new(c.x, c.y + c.lift + bob * c.size, c.z), right, up) * roll, c.shut
end

local living: { [string]: { c: Crawler, piece: any } } = {}
local atX, atZ, frame, shyOf = 1e9, 1e9, 0, 0
local n = 0
local floor = Floor.y

local function plan(eye: Vector3)
	local s, range = Ground.Crawl, CRAWL.Range
	for key, one in living do
		if (one.c.x - eye.X) ^ 2 + (one.c.z - eye.Z) ^ 2 > (range + 25) ^ 2 then
			Strew.lose(one.piece)
			living[key] = nil
			n -= 1
		end
	end
	local ci, cj, r = math.floor(eye.X / s), math.floor(eye.Z / s), math.ceil(range / s)
	for ring = 0, r do
		for i = ci - ring, ci + ring do
			for j = cj - ring, cj + ring do
				local key = i .. "," .. j
				if math.max(math.abs(i - ci), math.abs(j - cj)) == ring and not living[key] and n < CRAWL.Most[Quality.GetLevel()] then
					local t = Ground.crawler(i, j, Strew.land)
					if t and (t.x - eye.X) ^ 2 + (t.z - eye.Z) ^ 2 < range * range then
						local piece = Strew.lend(t)
						if piece then
							living[key] = { c = Crawl.new(t), piece = piece }
							n += 1
						end
					end
				end
			end
		end
	end
end

function Crawl.step(dt: number, now: number, eye: Vector3, shown: boolean, diver: Vector3?)
	if not shown or not Strew.on() then
		if n > 0 then
			for key, one in living do
				Strew.lose(one.piece)
				living[key] = nil
			end
			n, atX = 0, 1e9
		end
		return
	end
	if (eye.X - atX) ^ 2 + (eye.Z - atZ) ^ 2 > CRAWL.Step * CRAWL.Step then
		atX, atZ = eye.X, eye.Z
		plan(eye)
	end
	local t = Strew.asked("crawl")
	if t and CRAWL.Kinds[t.kind] and not living.admin then
		local piece = Strew.lend(t)
		if piece then
			living.admin = { c = Crawl.new(t), piece = piece }
			n += 1
		end
	end
	frame += 1
	shyOf += dt
	if frame % 2 == 0 then -- every other frame is enough for anything this small
		for _, one in living do
			local at, shut = Crawl.move(one.c, shyOf, now, diver, floor)
			Strew.move(one.piece, at, one.c.size, 1 - 0.45 * shut)
		end
		shyOf = 0
	end
end

function Crawl.count(): number
	return n
end

return Crawl
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveScene', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the things a diver sees: the sea floor, the sites' models, weed, lamps, bubbles, eels, fish and jellyfish (through DiveEel and DiveLife), lift bladders, splashes.
-- Dependencies: DiveSites, DiveFloor, DiveStrew, DiveEel, DiveLife, DiveConfig, ElysiumTheme.Dive, QualityService, Sea; ReplicatedStorage.DiveModels (one Model per site.model, pivot on the floor in its middle; <model>_Low is the light one), ShipClient.Wakes. Client only.
-- Public: start(), step(dt, now, under), splash(position, strength), shipNear(position) -> boolean, kit(kit) (shortens holds with a diver's hook).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local Eel = require(here:WaitForChild("DiveEel")) :: any
local Floor = require(here:WaitForChild("DiveFloor")) :: any
local Strew = require(here:WaitForChild("DiveStrew")) :: any
local Crawl = require(here:WaitForChild("DiveCrawl")) :: any
local Life = require(here:WaitForChild("DiveLife")) :: any
local Beasts = require(here:WaitForChild("DiveBeasts")) :: any
local Place = require(here:WaitForChild("DivePlace")) :: any
local LOOK, EEL, LIFT = Config.Look, Config.Eel, Config.Lift

local Scene = {}
local FLOOR = Config.Floor
local WEED = { Max = { [0] = 0, 20, 45, 80 }, Cell = 22, Range = 110, Deepest = -130 }

local folder: Folder
local pry = 1

local function dark(size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.Color, p.Material = size, color, material or Enum.Material.Slate
	return p
end

local function bed(x: number, z: number): number
	return Sites.floor(x, z, Sea.bed(x, z))
end

---------------------------------------------------------------------- the ground and what stands on it

local lastSeen, reach = -1e9, 0
-- From a ship the sand would shine brown through the sea. It is there for who swims, and for whoever walks where the tide has gone out.
local function stepGround(eye: Vector3, under: boolean, now: number, dt: number)
	local char = Players.LocalPlayer.Character
	if under or char and char:GetAttribute("Swim") or Sea.level(eye.X, eye.Z, now) - bed(eye.X, eye.Z) < FLOOR.Ashore then
		lastSeen = now
	end
	local shown = now - lastSeen < FLOOR.Linger
	reach = math.clamp((if under then Lighting.FogEnd else 0) + FLOOR.Past, FLOOR.Reach[1], FLOOR.Reach[2]) -- as far as the water lets anybody see: nothing appears out of nowhere
	Floor.step(eye, shown, reach)
	Strew.step(eye, shown, reach, dt)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	Crawl.step(dt, now, eye, shown, if root then (root :: BasePart).Position else nil)
end

---------------------------------------------------------------------- weed: the same plants in the same places for everybody

type Plant = { parts: { Part }, x: number, y: number, z: number, tall: number, seed: number }
local plants: { [string]: Plant } = {}
local spare: { { Part } } = {}
local planted = 0

local function hash(i: number, j: number): number
	return (math.sin(i * 127.1 + j * 311.7) * 43758.5453) % 1
end

local function plant(i: number, j: number): Plant?
	local h = hash(i, j)
	if h < 0.55 then
		return nil
	end
	local x, z = (i + hash(j, i)) * WEED.Cell, (j + hash(i + 7, j)) * WEED.Cell
	local y = bed(x, z)
	if y > -9 or y < WEED.Deepest or Sites.kept(x, z, 0) then
		return nil
	end
	local parts = table.remove(spare)
	if not parts then
		parts = {}
		for _ = 1, 3 do
			local p = Instance.new("WedgePart")
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Material = true, false, false, false, false, Enum.Material.Fabric
			table.insert(parts :: any, p)
		end
	end
	local made: Plant = { parts = parts :: any, x = x, y = y, z = z, tall = math.min(6 + h * 16, -y - 5), seed = h * 40 }
	for k, p in made.parts do
		p.Color = Theme.Dive.Weed[k]
		p.Size = Vector3.new(0.16, made.tall * (0.6 + 0.2 * k), 1.1)
		p.Parent = folder
	end
	return made
end

local function drop(key: string, p: Plant)
	plants[key] = nil
	planted -= 1
	for _, part in p.parts do
		part.Parent = nil
	end
	table.insert(spare, p.parts)
end

local function stepWeed(eye: Vector3, now: number)
	local most = WEED.Max[Quality.GetLevel()]
	for key, p in plants do
		if (p.x - eye.X) ^ 2 + (p.z - eye.Z) ^ 2 > (WEED.Range + 30) ^ 2 or planted > most then
			drop(key, p)
		end
	end
	-- a few squares looked at each time, round and round
	local reach = math.floor(WEED.Range / WEED.Cell)
	local ci, cj = math.floor(eye.X / WEED.Cell), math.floor(eye.Z / WEED.Cell)
	for n = 1, 6 do
		if planted >= most then
			break
		end
		local i, j = ci + math.random(-reach, reach), cj + math.random(-reach, reach)
		local key = i .. ":" .. j
		if not plants[key] then
			local made = plant(i, j)
			if made then
				plants[key] = made
				planted += 1
			end
		end
	end
	for _, p in plants do
		for k, part in p.parts do
			local a = p.seed + k * 2.1
			local bend = 0.16 + 0.1 * math.sin(now * 0.8 + a)
			part.CFrame = CFrame.new(p.x + math.cos(a) * 0.8, p.y - 0.4, p.z + math.sin(a) * 0.8) * CFrame.Angles(bend, a, 0.08 * math.sin(now * 0.6 + a)) * CFrame.new(0, part.Size.Y / 2, 0)
		end
	end
end

---------------------------------------------------------------------- the sites' models

local standing: { [string]: Model } = {}

-- From above a place is only hinted at: its colours are drawn towards the water's own (Roblox puts no fog inside the sea).
-- What lies there to be taken doesn't show at all: that is what the dive is for.
type Shade = { set: (Color3) -> (), own: Color3, glows: boolean, y: number }
local shades: { [Model]: { list: { Shade }, last: Color3? } } = {}

local function shadesOf(model: Model): { Shade }
	local list: { Shade } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local p: BasePart = d
			table.insert(list, { set = function(c)
				p.Color = c
			end, own = p.Color, glows = p.Material == Enum.Material.Neon, y = p.Position.Y })
		elseif d:IsA("SurfaceAppearance") then
			local s = d :: any
			table.insert(list, { set = function(c)
				s.Color = c
			end, own = s.Color, glows = false, y = (d.Parent :: BasePart).Position.Y })
		end
	end
	return list
end

local function shadeSites(under: boolean, now: number)
	for model in shades do
		if not model.Parent then
			shades[model] = nil
		end
	end
	local function shade(model: Model, site: any) -- site: x, floor, z
		local s = shades[model]
		if not s then
			s = { list = shadesOf(model), last = nil }
			shades[model] = s
		end
		local probe = Life.fromAbove(Color3.new(1, 1, 1), false, site.x, site.floor + 6, site.z, under, now)
		local last = s.last
		if not last or math.abs(probe.R - last.R) + math.abs(probe.G - last.G) + math.abs(probe.B - last.B) > 0.01 then -- tide, hour or eye have changed it
			s.last = probe
			for _, one in s.list do
				one.set(Life.fromAbove(one.own, one.glows, site.x, one.y, site.z, under, now))
			end
		end
	end
	for _, site in Sites.Sites do
		local model = standing[site.id]
		if model then
			shade(model, site)
		end
	end
	for _, l in Place.all() do
		shade(l.model, l.spot)
	end
end

local covered = false
local function cover(child: Instance)
	if child:IsA("Model") and child:GetAttribute("DiveFind") then
		for _, p in child:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = if covered then 1 else 0
			end
		end
	end
end

-- another quality level may want the other version of a place: put all away, the next look brings the right one
local function changeSites()
	for id, model in standing do
		standing[id] = nil
		shades[model] = nil
		model:Destroy()
	end
end

local function stepSites(eye: Vector3)
	local models = ReplicatedStorage:FindFirstChild("DiveModels")
	if not models then
		return
	end
	for _, site in Sites.Sites do
		local near = eye.Y > LOOK.Lowest and not Sites.kept(site.x, site.z, 0) and (site.x - eye.X) ^ 2 + (site.z - eye.Z) ^ 2 < (site.radius + LOOK.Range) ^ 2
		local model = standing[site.id]
		if near and not model then
			local light = Quality.GetLevel() <= LOOK.LightUpTo and models:FindFirstChild(site.model .. "_Low")
			local source = light or models:FindFirstChild(site.model)
			if source and source:IsA("Model") then
				local copy = source:Clone()
				copy.Name = site.model
				copy:PivotTo(CFrame.new(site.x, site.floor, site.z) * CFrame.Angles(0, site.yaw, 0))
				copy.Parent = folder
				standing[site.id] = copy
			end
		elseif model and not near then
			standing[site.id] = nil
			shades[model] = nil
			model:Destroy()
		end
	end
end

---------------------------------------------------------------------- lamps and bubbles on swimmers

type Dress = { bubbles: ParticleEmitter, mouth: Attachment, lamp: Part?, light: PointLight? }
local dressed: { [Model]: Dress } = {}

local function undress(char: Model)
	local d = dressed[char]
	dressed[char] = nil
	if d then
		d.mouth:Destroy()
		if d.lamp then
			d.lamp:Destroy()
		end
	end
end

local function dress(char: Model): Dress?
	local head = char:FindFirstChild("Head")
	if not head then
		return nil
	end
	local mouth = Instance.new("Attachment")
	mouth.Name, mouth.Position = "DiveMouth", Vector3.new(0, -0.3, -0.6)
	mouth.Parent = head
	local e = Instance.new("ParticleEmitter")
	e.Color, e.LightEmission = ColorSequence.new(Theme.Dive.Bubble), 0.3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 0.3) })
	e.Transparency = NumberSequence.new(0.35, 0.8)
	e.Lifetime, e.Speed, e.Acceleration, e.SpreadAngle = NumberRange.new(1.6, 2.8), NumberRange.new(1, 2.5), Vector3.new(0, 7, 0), Vector2.new(24, 24)
	e.Enabled = false
	e.Parent = mouth
	local d: Dress = { bubbles = e, mouth = mouth }
	dressed[char] = d
	return d
end

local function stepSwimmers(eye: Vector3, now: number)
	local level = Quality.GetLevel()
	for char in dressed do
		if not char.Parent or char:GetAttribute("SeaSwim") ~= true and not char:GetAttribute("DiveLamp") then
			undress(char)
		end
	end
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char.PrimaryPart
		if char and root and (char:GetAttribute("SeaSwim") == true or char:GetAttribute("DiveLamp")) and (root.Position - eye).Magnitude < LOOK.Range then
			local d = dressed[char] or dress(char)
			if d then
				-- a breath let go every few seconds, more with a hard stroke
				local under = if player:GetAttribute("InCave") and player:GetAttribute("InCave") ~= "Below" then char:GetAttribute("Swim") == "under" else d.mouth.WorldPosition.Y < (if Sea.at then Sea.at(root.Position.Y) else Sea).height(root.Position.X, root.Position.Z, now) -- [ElysiumMines] in a mine the server's word
				local beat = (now * 0.35 + #player.Name * 0.31) % 1 < 0.22
				d.bubbles.Rate = LOOK.Bubbles[level]
				d.bubbles.Enabled = under and beat
				local lit = char:GetAttribute("DiveLamp")
				local hand = char:FindFirstChild("LeftHand")
				if type(lit) == "number" and lit > now and hand and hand:IsA("BasePart") then
					if not d.lamp then
						local lamp = dark(Vector3.new(0.42, 0.55, 0.42), Theme.Dive.Lamp, Enum.Material.Neon)
						lamp.Name, lamp.Anchored, lamp.Massless = "DiveLamp", false, true
						local light = Instance.new("PointLight")
						light.Color, light.Range, light.Brightness, light.Shadows = Theme.Dive.LampCast, Config.Lamp.Range, Config.Lamp.Brightness, false
						light.Parent = lamp
						local weld = Instance.new("Weld")
						weld.Part0, weld.Part1, weld.C0 = hand, lamp, CFrame.new(0, -0.9, 0)
						weld.Parent = lamp
						for _, up in { 0.34, -0.34 } do -- its iron cap and foot
							local iron, hold = dark(Vector3.new(0.6, 0.14, 0.6), Theme.Dive.Iron, Enum.Material.Metal), Instance.new("Weld")
							iron.Anchored, iron.Massless = false, true
							hold.Part0, hold.Part1, hold.C0 = lamp, iron, CFrame.new(0, up, 0)
							hold.Parent, iron.Parent = iron, lamp
						end
						lamp.Parent = folder
						d.lamp, d.light = lamp, light
					end
					local left = math.clamp((lit - now) / 12, 0, 1);
					(d.light :: PointLight).Brightness = Config.Lamp.Brightness * (0.35 + 0.65 * left) * (0.94 + 0.06 * math.sin(now * 5.3))
				elseif d.lamp then
					d.lamp:Destroy()
					d.lamp, d.light = nil, nil
				end
			end
		end
	end
end

---------------------------------------------------------------------- eels, lifts, finds: the server's parts, drawn here

local eels: { [Instance]: any } = {}

-- What an eel sees: the nearest swimmer, and whether a lamp shines on it.
local function stepEel(e: any, dt: number, now: number, eye: Vector3)
	local hole = (e.burrow :: BasePart).Position
	local nearest: Vector3?, best, lamp = nil, EEL.Sees * 1.6, false
	for char, d in dressed do
		local root = char.PrimaryPart
		local far = root and (root.Position - hole).Magnitude or math.huge
		if root and far < best then
			nearest, best = root.Position, far
		end
		if d.lamp and far < EEL.Sees then
			lamp = true
		end
	end
	Eel.step(e, dt, now, eye, nearest, lamp)
end

local function came(child: Instance)
	cover(child)
	if not child:IsA("BasePart") then
		if child:IsA("Model") and child:GetAttribute("DiveFind") then
			local prompt = child:FindFirstChildWhichIsA("ProximityPrompt", true)
			local kind = Sites.Kinds[child:GetAttribute("DiveFind")]
			if prompt and kind then
				prompt.HoldDuration = kind.hold * (if kind.sealed then pry else 1)
			end
		end
		return
	end
	if child.Name ~= "DiveEel" then
		return
	end
	eels[child] = Eel.new(child, folder)
end

local function went(child: Instance)
	local e = eels[child]
	if e then
		eels[child] = nil
		Eel.drop(e)
	end
end

local function stepLifts(finds: Instance, now: number)
	for _, part in finds:GetChildren() do
		if part.Name == "DiveLift" and part:IsA("BasePart") then
			local y0, t0 = part:GetAttribute("Y0"), part:GetAttribute("T0")
			if type(y0) == "number" and type(t0) == "number" then
				local p = part.Position
				part.CFrame = CFrame.new(p.X, math.min(Sea.height(p.X, p.Z, now), y0 + (now - t0) * LIFT.Rise), p.Z) * CFrame.Angles(0.1 * math.sin(now), now * 0.3, 0)
			end
		end
	end
end

function Scene.kit(kit: any)
	if kit.pry == pry then
		return
	end
	pry = kit.pry
	local finds = workspace:FindFirstChild("DiveFinds")
	if finds then
		for _, child in finds:GetChildren() do
			if child:IsA("Model") then
				came(child)
			end
		end
	end
end

---------------------------------------------------------------------- splashes, ships

local splashPart: Part, splashDrops: ParticleEmitter, splashRing: ParticleEmitter

function Scene.splash(at: Vector3, strength: number)
	splashPart.CFrame = CFrame.new(at)
	local level = Quality.GetLevel()
	splashDrops.Speed = NumberRange.new(8 + 14 * strength, 14 + 26 * strength)
	splashDrops:Emit(math.floor((6 + 34 * strength) * (0.4 + 0.2 * level)))
	splashRing:Emit(1)
end

local function buildSplash()
	splashPart = dark(Vector3.new(3, 0.2, 3), Theme.Sea.foam)
	splashPart.Name, splashPart.Transparency = "DiveSplash", 1
	splashPart.Parent = folder
	local function emitter(size: NumberSequence, life: NumberRange): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Color, e.Size, e.Lifetime, e.Rate = ColorSequence.new(Theme.Sea.foam), size, life, 0
		e.Transparency = NumberSequence.new(0.2, 1)
		e.EmissionDirection = Enum.NormalId.Top
		e.Parent = splashPart
		return e
	end
	splashDrops = emitter(NumberSequence.new(0.35, 0.12), NumberRange.new(0.5, 1.1))
	splashDrops.Acceleration, splashDrops.SpreadAngle = Vector3.new(0, -60, 0), Vector2.new(38, 38)
	splashRing = emitter(NumberSequence.new(2, 11), NumberRange.new(1.4, 1.4))
	splashRing.Orientation, splashRing.Speed = Enum.ParticleOrientation.VelocityPerpendicular, NumberRange.new(0.01)
end

local wakes: any
function Scene.shipNear(at: Vector3): boolean
	if not wakes then
		local ships = ReplicatedStorage:FindFirstChild("Ships")
		local client = ships and ships:FindFirstChild("ShipClient")
		wakes = client and (require :: any)(client).Wakes or false
	end
	for _, w in wakes or {} do
		local reach = w.length / 2 + Config.Climb.ShipReach
		if (w.x - at.X) ^ 2 + (w.z - at.Z) ^ 2 < reach * reach then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------- frame

local slow = 0
function Scene.step(dt: number, now: number, under: boolean)
	local eye = workspace.CurrentCamera.CFrame.Position
	local finds = workspace:FindFirstChild("DiveFinds")
	slow -= dt
	local often = slow <= 0
	if often then
		slow = 0.5
		stepSites(eye)
		shadeSites(under, now)
	end
	if finds and covered == under then
		covered = not under
		for _, child in finds:GetChildren() do
			cover(child)
		end
	end
	stepSwimmers(eye, now)
	if finds then
		stepLifts(finds, now)
	end
	Place.step(dt, now, eye, under) -- also on land: that is where a place is put away
	if Players.LocalPlayer:GetAttribute("InCave") or not Sea.covers(eye.X, eye.Z) or eye.Y > 60 or eye.Y < LOOK.Lowest then -- nobody sees the sea from inside a mine
		Floor.step(eye, false, 0)
		Strew.step(eye, false, 0, dt)
		Crawl.step(dt, now, eye, false)
		return
	end
	stepGround(eye, under, now, dt)
	Life.step(dt, now, under)
	Beasts.step(dt, now, under)
	if under then
		if not Strew.on() then -- until the real plants are there
			stepWeed(eye, now)
		end
		for _, e in eels do
			stepEel(e, dt, now, eye)
		end
	end
end

function Scene.start()
	folder = Instance.new("Folder")
	folder.Name = "DiveScene"
	folder.Parent = workspace
	buildSplash()
	Place.start(folder)
	Quality.OnChanged(changeSites)
	workspace:SetAttribute("SeaFloor", true) -- the sea's own code then builds no second floor
	Floor.start(folder)
	Strew.start(folder)
	task.spawn(function()
		local finds = workspace:WaitForChild("DiveFinds")
		finds.ChildAdded:Connect(function(child)
			task.defer(came, child)
		end)
		finds.ChildRemoved:Connect(went)
		for _, child in finds:GetChildren() do
			came(child)
		end
	end)
end

return Scene
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveHud', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the diver's screen: breath, which water this is and how deep, cold, what the sea has given; one line of warning; touch buttons.
-- Dependencies: DiveConfig, DiveRules (band, limit), ElysiumUI, ElysiumTheme.Dive. Client only; hidden on land.
-- Public: start({ up, down, strong, kick }), step(dt, view), warn(text).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Rules = require(here:WaitForChild("DiveRules")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local DIVE = UI.Theme.Dive

local Hud = {}
local WIDTH, BOTTOM = 380, 250
local PLATE = 0.35 -- lighter than the theme's own plate: the sea stays in sight
local STEP = 0.1 -- the numbers change ten times a second at most

local gui: ScreenGui
local breath: any, cold: any
local waterName: TextLabel, depthText: TextLabel, line: TextLabel, given: TextLabel
local buttons: Frame
local linePlate: Frame -- under the warning, so that it is read against any water
local wait, said, saidUntil = 0, "", 0
local low = false

local function set(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

function Hud.warn(text: string)
	said, saidUntil = text, os.clock() + 3
end

-- The one thing the diver must know now.
local function warning(v: any): string
	if os.clock() < saidUntil then
		return said
	elseif v.held and v.heed >= Config.Guard.Turns then
		return ("%s has heard you. Lie still, or get out."):format(v.held)
	elseif v.under and v.breath <= 0 then
		return "Up. Now."
	elseif v.turn then
		return if v.broken then "Turn back now. The deep is breaking your ribs." elseif v.squeezed > 0 then "Turn back now. You are too deep for these lungs." else "Turn back now. This breath only just reaches the air."
	elseif v.squeezed > Config.Pressure.HurtFrom then
		return "Your ribs are giving way."
	elseif v.under and v.breath < v.full * Config.Breath.Low then
		return "Your chest is burning."
	elseif v.held and v.heed >= Config.Guard.Stirs then
		return ("%s is listening. She hears strokes, light, and taking."):format(v.held)
	elseif v.squeezed > 0 then
		return "The sea leans on you. Every breath is shorter here."
	elseif v.cold >= 1 then
		return "You have stopped shivering."
	elseif v.cold > Config.Cold.Numb then
		return "You can't feel your hands."
	end
	return ""
end

function Hud.step(dt: number, v: any)
	local show = v.swimming or (v.rules ~= nil and v.breath < v.full * 0.98)
	if gui.Enabled ~= show then
		gui.Enabled = show
	end
	if not show then
		return
	end
	wait -= dt
	if wait > 0 then
		return
	end
	wait = STEP
	local share = v.breath / math.max(v.full, 1)
	breath.set(share)
	local isLow = v.turn or v.under and share < Config.Breath.Low
	if isLow ~= low then
		low = isLow
		breath.fill.BackgroundColor3 = if low then DIVE.Low else DIVE.Breath
	end
	cold.set(v.cold)
	cold.frame.Visible = v.cold > 0.02
	set(waterName, Config.Bands[(Rules.band(v.depth))].name)
	set(depthText, tostring(math.floor(v.depth + 0.5)))
	set(line, warning(v))
	linePlate.Visible = line.Text ~= ""
	linePlate.BackgroundTransparency = if v.turn then PLATE * (0.5 + 0.5 * math.cos(os.clock() * 6)) else PLATE -- the one that saves a life beats like a heart
	local left = Config.Given.Finds - v.taken
	set(given, if v.taken == 0 then "" elseif left > 0 then ("%d more is given"):format(left) elseif left == 0 then "No more is given" else ("%d more than was given"):format(-left))
	buttons.Visible = UI.isTouch() and v.swimming
end

local function touch(text: string, y: number, x: number, down: (boolean) -> ())
	local b = UI.button(text, nil, { Size = UDim2.fromOffset(104, 72), Position = UDim2.new(1, x, 1, y), AnchorPoint = Vector2.new(1, 1), Parent = buttons })
	b.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			down(true)
		end
	end)
	b.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			down(false)
		end
	end)
end

function Hud.start(on: { up: (boolean) -> (), down: (boolean) -> (), strong: () -> (), kick: () -> () })
	local root, screen = UI.screen("Dive", 4)
	gui = screen
	gui.Enabled = false
	local box = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -BOTTOM), Size = UDim2.fromOffset(WIDTH, 92), Parent = root })
	-- a dark plate, so the words stand out against bright water and pale sand
	UI.new("Frame", { BackgroundColor3 = UI.Theme.Color.HudPlate, BackgroundTransparency = PLATE, Position = UDim2.fromOffset(-12, -6), Size = UDim2.new(1, 24, 0, 60), ZIndex = 0, Parent = box })
	linePlate = UI.new("Frame", { BackgroundColor3 = UI.Theme.Color.HudPlate, BackgroundTransparency = PLATE, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -8), Size = UDim2.fromOffset(WIDTH + 40, 30), Visible = false, ZIndex = 0, Parent = box })
	line = UI.text("Prose", "", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.fromOffset(WIDTH + 200, 30), TextXAlignment = Enum.TextXAlignment.Center, Parent = box })
	waterName = UI.text("HudLabel", "", { Size = UDim2.new(0.6, 0, 0, 22), Parent = box })
	depthText = UI.text("HudValue", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.4, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Right, Parent = box })
	breath = UI.bar(DIVE.Breath, 10, { Position = UDim2.fromOffset(0, 28), Parent = box })
	cold = UI.bar(DIVE.Cold, 4, { Position = UDim2.fromOffset(0, 43), Parent = box })
	cold.set(0)
	given = UI.text("Small", "", { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, Parent = box })
	for _, label in { line, waterName, depthText, given } do
		UI.halo(label)
	end
	buttons = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = root })
	touch("Up", -330, -40, on.up)
	touch("Down", -250, -40, on.down)
	touch("Strong", -330, -154, function(pressed)
		if pressed then
			on.strong()
		end
	end)
	touch("Kick", -250, -154, function(pressed)
		if pressed then
			on.kick()
		end
	end)
end

return Hud
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Diving.DiveClient', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: your own body in the water: reads keys, pad and touch, asks DiveMove how to move, drives the root; and the swimming pose of every swimmer.
-- Dependencies: DiveMove, DiveRules, SwimPose, DiveSack, DiveEdge, WaterEdge, DiveSites, DiveLook, DiveScene, DiveHud, DiveFilm, Sea, SeaClock, Parkour.Local, DiveRemote. Called by the sea's SeaClient.
-- Public: start(), step(dt), isSwimming(), reaching() -> hands at a find?, pose(char, root, dt) -> pose? (CombatClient, for Locomotion), plant(char, root, joints, loco, dt) (CombatClient, last of all), view (what the screen parts read).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Rules = require(here:WaitForChild("DiveRules")) :: any
local Move = require(here:WaitForChild("DiveMove")) :: any
local Pose = require(here:WaitForChild("SwimPose")) :: any
local Sack = require(here:WaitForChild("DiveSack")) :: any
local Edge = require(here:WaitForChild("DiveEdge")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Look = require(here:WaitForChild("DiveLook")) :: any
local Scene = require(here:WaitForChild("DiveScene")) :: any
local Hud = require(here:WaitForChild("DiveHud")) :: any
local Film = require(here:WaitForChild("DiveFilm")) :: any
local Sea = require(here:WaitForChild("InnerWater")) :: any -- the sea, one of the seas under the ground, or the water inside a mine
local SeaClock = require(ReplicatedStorage:WaitForChild("SeaClock")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local EDGE = (require(ReplicatedStorage:WaitForChild("WaterEdge")) :: any).CFG
local M, FLAT, GUARD = Config.Move, Config.Flat, Config.Guard

local Client = {}

export type View = {
	swimming: boolean, under: boolean, depth: number, breath: number, full: number, cold: number, squeezed: number,
	taken: number, turn: boolean, broken: boolean, byShip: boolean, held: string?, heed: number, rules: any, mode: string,
}
local view: View = { swimming = false, under = false, depth = 0, breath = 1, full = 1, cold = 0, squeezed = 0, taken = 0, turn = false, broken = false, byShip = false, held = nil, heed = 0, rules = nil, mode = "tread" }
Client.view = view

local player = Players.LocalPlayer
local remote: RemoteEvent
local rules: any = Rules.new(0)
local ruleEnv = { under = false, wet = false, depth = 0, effort = 0, region = "", night = false, byShip = false, kit = Rules.kit(function() return false end), breath = 1, cold = 1, press = 1, extra = 0 }
local move: any = Move.new()
local input = { x = 0, y = 0, z = 0, strong = false, kick = false, down = false, take = nil :: number?, lift = nil :: number? }
local taking: { at: Vector3, yaw: number, got: number? }? -- the find under the diver's hands; got = seconds since it came loose
local env = { y = 0, surface = 0, level = 0, slope = 0, slopeX = 0, slopeZ = 0, cx = 0, cz = 0, hx = 0, hz = 0, floor = -1e3, load = 0, armour = 0, extra = 0, speed = 1, stone = false }

local driver: { force: LinearVelocity, turn: AlignOrientation, at: Attachment, human: Humanoid, root: BasePart }?
local climbing = false
local kickAsked, jumpAsked = false, false
local strongLatch = false -- pad and touch switch it, keys hold it
local rested = 0 -- after a leap the water does not take the body back at once
local touched = { up = false, down = false }
local slow = 0
local shallow = 0 -- seconds the feet could have stood
local trail = Vector3.zero -- how far the eye hangs behind the body
local thrown = { x = 0, z = 0, at = -math.huge }

local OFF = { Enum.HumanoidStateType.Freefall, Enum.HumanoidStateType.Running, Enum.HumanoidStateType.GettingUp, Enum.HumanoidStateType.Landed, Enum.HumanoidStateType.Jumping, Enum.HumanoidStateType.Swimming }

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

local function parkour(): any
	local m = ReplicatedStorage:FindFirstChild("Parkour")
	local p = m and (require :: any)(m)
	return p and p.Local
end

local function hold(on: boolean)
	local p = parkour()
	if p and p.hold then
		p.hold(on, "swim")
	end
end

---------------------------------------------------------------------- into the water and out of it

local function leave(launch: Vector3?)
	local d = driver
	if not d then
		return
	end
	driver, climbing, taking = nil, false, nil
	d.force:Destroy()
	d.turn:Destroy()
	d.at:Destroy()
	view.swimming = false
	if d.human.Sit or d.human.Health <= 0 then
		Edge.clear()
	else
		Edge.settle(move.pitch, move.roll)
	end
	if not d.human.Parent then
		return
	end
	for _, state in OFF do
		d.human:SetStateEnabled(state, true)
	end
	d.human.AutoRotate = true
	d.human.CameraOffset = Vector3.zero
	d.human.Parent:SetAttribute("SeaSwim", nil)
	d.root.CFrame = CFrame.new(d.root.Position) * CFrame.Angles(0, move.yaw, 0)
	d.root.AssemblyAngularVelocity = Vector3.zero
	d.human:ChangeState(if launch then Enum.HumanoidStateType.Freefall else Enum.HumanoidStateType.GettingUp)
	hold(false)
	if launch then
		local p = parkour()
		if p and p.launch then
			p.launch(launch, nil, 0.3)
		else
			d.root.AssemblyLinearVelocity = launch
		end
	end
end

local function enter(human: Humanoid, root: BasePart, surface: number)
	hold(true)
	for _, state in OFF do
		human:SetStateEnabled(state, false)
	end
	human.AutoRotate = false
	human:ChangeState(Enum.HumanoidStateType.Physics)
	local at = Instance.new("Attachment")
	at.Name = "Swim"
	at.Parent = root
	local force = Instance.new("LinearVelocity")
	force.Name, force.Attachment0, force.RelativeTo = "Swim", at, Enum.ActuatorRelativeTo.World
	force.MaxForce = root.AssemblyMass * workspace.Gravity * 6
	force.VectorVelocity = root.AssemblyLinearVelocity -- it goes in at the speed it came with
	force.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Name, turn.Mode, turn.Attachment0 = "Swim", Enum.OrientationAlignmentMode.OneAttachment, at
	turn.Responsiveness, turn.MaxTorque, turn.CFrame = 45, math.huge, root.CFrame.Rotation
	turn.Parent = root
	driver = { force = force, turn = turn, at = at, human = human, root = root }
	move = Move.new()
	local v = root.AssemblyLinearVelocity
	local _, yaw = root.CFrame:ToOrientation()
	move.yaw, move.vx, move.vy, move.vz = yaw, v.X, v.Y, v.Z
	local lie = Edge.lying()
	if lie <= FLAT.From then
		Edge.clear()
	end
	if lie > FLAT.From then
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-lie, 0, 0) -- it lay in the air already, only the root did not
		move.pitch = lie
		Edge.dive(v)
	elseif v.Y < -26 then
		-- from a height the body goes in head first and carries on down
		move.plunge, move.pitch = 0.2, 2.4
		local p = parkour()
		if p and p.dip then
			p.dip(-v.Y)
		end
	end
	Scene.splash(Vector3.new(root.Position.X, surface, root.Position.Z), math.clamp(-v.Y / 40, 0.15, 1))
	view.swimming, shallow, trail = true, 0, Vector3.zero
	if human.Parent then
		human.Parent:SetAttribute("SeaSwim", true)
	end
end

-- Roblox hangs the camera on a point over the root that turns with it: a body that lies down, rolls or dives would swing the whole picture.
-- Undone here: the eye's point stays straight above the middle of the body and only trails a little behind its way.
local function steady(human: Humanoid, root: BasePart, v: Vector3, dt: number)
	local E = M.Eye
	local want = v * -E.Trail
	if want.Magnitude > E.Most then
		want = want.Unit * E.Most
	end
	trail = trail:Lerp(want, 1 - math.exp(-E.Follow * dt))
	local own = if human.RigType ~= Enum.HumanoidRigType.R15 then 1.5 elseif human.AutomaticScalingEnabled then 1.5 + (root.Size.Y - 2) / 2 else 2 -- (as the PlayerModule's BaseCamera has it)
	human.CameraOffset = root.CFrame:VectorToObjectSpace(Vector3.new(0, E.Up, 0) + trail) - Vector3.new(0, own, 0)
end

---------------------------------------------------------------------- hands and keys

local BLOW = { windup = true, active = true, recovery = true }
local struck: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Is this one in the middle of a blow, or just out of it? (between two blows the body does not lie down again)
local function striking(char: Model): boolean
	local now = os.clock()
	if BLOW[char:GetAttribute("CombatPhase") :: any] then
		struck[char] = now
	end
	return now - (struck[char] or -math.huge) < Config.Fight.After
end

-- Seconds since the blow began to cut, negative while it winds up; nil between two blows.
local function blowOf(s: any, char: Model, dt: number): number?
	local phase = char:GetAttribute("CombatPhase")
	if phase == "windup" then
		s.wind = if s.blowing == "windup" then s.wind + dt else 0
		s.cut = 0
	elseif phase == "active" or phase == "recovery" then
		s.cut = (s.cut or 0) + dt
	end
	s.blowing = phase
	return if phase == "windup" then math.min(s.wind - 0.3, -0.07) elseif phase == "active" or phase == "recovery" then s.cut else nil
end

local function readInput(char: Model, human: Humanoid, near: boolean)
	local dir = human.MoveDirection
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local function key(code: Enum.KeyCode): boolean
		return not typing and UserInputService:IsKeyDown(code)
	end
	local function pad(code: Enum.KeyCode): boolean
		return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, code)
	end
	local up = key(Enum.KeyCode.Space) or pad(Enum.KeyCode.ButtonA) or touched.up
	local down = key(Enum.KeyCode.C) or pad(Enum.KeyCode.ButtonB) or touched.down
	if dir.Magnitude < 0.1 then
		strongLatch = false
	end
	input.strong = key(Enum.KeyCode.LeftControl) or strongLatch
	input.down = down
	-- forward goes where you look, sideways stays level
	local look = workspace.CurrentCamera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = if flat.Magnitude > 0.01 then dir:Dot(flat.Unit) else 0
	local y = look.Y * forward
	local top = move.riding or near
	if top and y > -M.Slip then
		y = 0
	end
	local side = dir * math.sqrt(math.max(0, 1 - y * y))
	y += (if up and not top then 1 else 0) - (if down then 1 else 0)
	local v = Vector3.new(side.X, y, side.Z)
	if v.Magnitude > 1 then
		v = v.Unit
	end
	input.x, input.y, input.z = v.X, v.Y, v.Z
	input.kick, kickAsked = kickAsked, false
	-- a blow goes where you look, not to where the body happens to lie
	if striking(char) then
		input.strike, input.tip = math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
	else
		input.strike = nil
	end
end

---------------------------------------------------------------------- hands at a find

local function reachFor(prompt: ProximityPrompt)
	local d, finds = driver, workspace:FindFirstChild("DiveFinds")
	if not d or not finds or not prompt:IsDescendantOf(finds) then
		return
	end
	local model = prompt:FindFirstAncestorOfClass("Model")
	local kind = model and Sites.Kinds[model:GetAttribute("DiveFind")]
	if model and kind then
		local pivot, hand = model:GetPivot(), kind.hand or { 0, M.Take.Hand, 0 }
		local at = pivot * Vector3.new(hand[1], hand[2], hand[3])
		taking = { at = at, yaw = Move.facing(d.root.Position, at, move.yaw, if hand.front then pivot.LookVector else nil) }
	end
end

-- The body holds still while the hands work and shows for a moment what they brought up. Whoever swims on is let go at once.
local function stepTaking(dt: number, from: Vector3)
	input.take, input.lift = nil, nil
	local t = taking
	if not t then
		return
	end
	if t.got then
		t.got += dt
	end
	local lift = math.clamp((t.got or 0) / M.Take.Lift, 0, 1)
	if input.x * input.x + input.y * input.y + input.z * input.z > 0.02 or input.kick or (t.got or 0) > M.Take.Lift + M.Take.Hold then
		taking = nil
		return
	end
	Move.take(move, input, from, t.at, t.yaw, lift)
end

---------------------------------------------------------------------- hauling out

-- How much the player wants to go on over the edge: 0..1.
local function onward(human: Humanoid): number
	return math.clamp(human.MoveDirection:Dot(Vector3.new(-math.sin(move.yaw), 0, -math.cos(move.yaw))) * 1.5, 0, 1)
end

local function stepClimb(dt: number)
	local d = driver
	if not d then
		return
	end
	local s = Edge.step(dt, onward(d.human))
	local v = s.way * s.speed
	d.root.CFrame = s.root + v * -dt -- (the step of the physics still to come brings it there)
	d.force.VectorVelocity = v
	d.root.AssemblyLinearVelocity = v
	steady(d.human, d.root, Vector3.zero, dt)
	if s.done then
		move.yaw, move.pitch, move.roll = math.atan2(-s.way.X, -s.way.Z), s.lean, 0
		leave()
		d.root.AssemblyLinearVelocity = v
	end
end

---------------------------------------------------------------------- in from a run

-- Off an edge at a sprint, deep water ahead: the body stretches out before it is in.
local function stepAir(dt: number, human: Humanoid, root: BasePart)
	local v = root.AssemblyLinearVelocity
	local over = math.sqrt(v.X * v.X + v.Z * v.Z)
	local high = root.Position.Y - 0.5 - env.surface
	local far: number? = nil
	if over > EDGE.FlatSpeed and high > 0 and high < EDGE.FlatHigh and rested <= 0 and env.surface - env.floor > FLAT.Deep and human.FloorMaterial == Enum.Material.Air then
		local p = parkour()
		if not (p and p.state) and not workspace:Raycast(root.Position, Vector3.new(0, -high - 1, 0), rays) then -- (no quay and no deck below)
			far = high
		end
	end
	Edge.air(dt, far, -v.Y, over)
end

local function stepDive(dt: number)
	local d = driver :: any
	local v, lie, over = Edge.sink(dt, env.surface - d.root.Position.Y)
	d.force.VectorVelocity = v
	d.turn.CFrame = CFrame.Angles(0, move.yaw, 0) * CFrame.Angles(-lie, 0, 0)
	steady(d.human, d.root, v, dt)
	if over then
		move.pitch, move.vx, move.vy, move.vz = lie, v.X, v.Y, v.Z
	end
end

---------------------------------------------------------------------- the frame

-- [ElysiumNoFlash] Under water the whole sky goes and a wall of fog comes. An eye on the waterline got that with every wave: the sun, the trees and the water blinked.
-- So the eye keeps to one side: over the water while the swimmer's mouth is out of it, under it while it is not. Who turns the view far up or down goes across once and stays there.
-- Over = studs kept from the water; Turn = studs the eye must hang below (above) a swimmer's body to go across, and where it comes back; Wade = the same for everybody else, in studs across the water;
-- Slack = studs across before the water counts as the other side; Most = studs the eye is moved at most; Ease = per second.
local EYE = { Over = 0.6, Turn = { 5, 3.5 }, Wade = { 3, -1.5 }, Slack = 0.3, Most = 9, Ease = 12 }
local drowned, lift, crossed = false, 0, false
local function across(dt: number, water: number, p: Vector3): boolean
	local camera = workspace.CurrentCamera
	local own, want = camera.CameraType == Enum.CameraType.Custom, 0
	if own then
		local home = if view.under then -1 else 1
		local high = if driver then (p.Y - driver.root.Position.Y) * home else (p.Y - water) * home
		local edge = if driver then EYE.Turn else EYE.Wade
		if crossed then
			crossed = high < -edge[2]
		else
			crossed = high < -edge[1] and (p.Y - water) * home < 0
		end
		local side = if crossed then -home else home
		want = math.min(math.max(EYE.Over - (p.Y - water) * side, 0), EYE.Most) * side
		if math.abs(p.Y - water) > 1e4 then want = 0 end -- no water here
	end
	lift += (want - lift) * (1 - math.exp(-dt * EYE.Ease))
	if own and math.abs(lift) > 0.01 then
		camera.CFrame += Vector3.new(0, lift, 0)
		p += Vector3.new(0, lift, 0)
	end
	drowned = water - p.Y > (if drowned then -EYE.Slack else EYE.Slack)
	return drowned
end

local function eye(dt: number, now: number)
	local p = workspace.CurrentCamera.CFrame.Position
	local under, depth = false, 0
	Sea.into(player, p)
	local pool = Sea.pool() -- [ElysiumMines]
	if pool then
		Look.step(dt, across(dt, pool, p), math.max(0, pool - p.Y), now, true)
		Scene.step(dt, now, false)
		return
	end
	local below = Sea.below()
	if below then
		if Sea.covers(p.X, p.Z) then
			depth = Sea.level(p.X, p.Z, now) - p.Y
			under = across(dt, Sea.height(p.X, p.Z, now), p)
		end
		local own = Theme.Sea[below]
		Look.step(dt, under, math.max(0, depth), now, true, own and own.deep)
		Scene.step(dt, now, false)
		return
	end
	if Sea.covers(p.X, p.Z) then
		depth = Sea.level(p.X, p.Z, now) - p.Y
		local site = Sites.near(p.X, p.Z, 0)
		under = across(dt, Sea.height(p.X, p.Z, now), p) and not (site ~= nil and Sites.air(site, p.X, p.Y, p.Z))
	end
	if not Sea.covers(p.X, p.Z) then across(dt, -1e5, p) end -- over land: let go of the eye
	Look.step(dt, under, math.max(0, depth), now)
	Scene.step(dt, now, under)
end

local function heldBy(site: any, now: number): string?
	if not site or not site.guard then
		return nil
	end
	local all, mine = ReplicatedStorage:GetAttribute("DiveOpen_" .. site.guard), player:GetAttribute("DivePass_" .. site.guard)
	if (type(all) == "number" and all > now) or (type(mine) == "number" and mine > now) then
		return nil
	end
	return site.guard
end

-- Her blow has gone by: the water throws whoever it struck outward, over and over.
local function throw(x: number, z: number)
	local d = driver
	if not d then
		return
	end
	local away = (d.root.Position - Vector3.new(x, d.root.Position.Y, z))
	local to = if away.Magnitude > 1 then away.Unit * GUARD.Shove else Vector3.new(GUARD.Shove, 0, 0)
	thrown.x, thrown.z, thrown.at = to.X, to.Z, SeaClock.now()
	move.tumble = GUARD.ShoveSeconds
end

local function groundAt(x: number, z: number): number
	local bed = Sea.bed(x, z)
	return if Sea.pool() then bed else Sites.floor(x, z, bed)
end

local function water(p: Vector3, now: number)
	local x, z = p.X, p.Z
	if not Sea.below() then -- hills rise quickly under who swims over them: asked every frame
		env.floor = groundAt(x, z)
	end
	env.y = p.Y
	env.surface = Sea.height(x, z, now)
	-- how steep the water stands, over a body's length each way
	local sx = (Sea.height(x + 6, z, now) - Sea.height(x - 6, z, now)) / 12
	local sz = (Sea.height(x, z + 6, now) - Sea.height(x, z - 6, now)) / 12
	env.slope = math.sqrt(sx * sx + sz * sz)
	local k = 1 / math.max(env.slope, 1e-3)
	env.slopeX, env.slopeZ = -sx * k, -sz * k
end

local lastAt, FAR = Vector3.zero, 40 -- where the body was a frame ago; nobody swims this far in one

local function siteNear(p: Vector3, reach: number): any -- a mine may lie under a sunken place, whose air and floor are not its own
	return if Sea.pool() or Sea.below() then nil else Sites.near(p.X, p.Z, reach)
end

local function slowWater(p: Vector3, now: number, char: Model)
	env.level = Sea.level(p.X, p.Z, now)
	env.cx, env.cz = Sea.current(p.X, p.Z, now)
	if Sea.below() then -- what is known of the ground down there is coarse: the islands themselves are asked
		rays.FilterDescendantsInstances = { char }
		local ground = workspace:Raycast(p, Vector3.new(0, -60, 0), rays)
		env.floor = math.max(Sea.bed(p.X, p.Z), if ground then ground.Position.Y else -math.huge)
	else
		env.floor = groundAt(p.X, p.Z)
	end
	env.load = tonumber(char:GetAttribute("CarryShare")) or 0
	env.armour = player:GetAttribute("CardSwimInIron") and 0 or tonumber(char:GetAttribute("GearArmor")) or 0 -- [ElysiumJobPerks]
	env.stone = char:GetAttribute("DiveStone") == true
	ruleEnv.region = Sea.region(p.X, p.Z)
	local hour = game:GetService("Lighting").ClockTime
	ruleEnv.night = not Sea.below() and (hour < 6 or hour > 18.5)
end

local function feel(dt: number, p: Vector3, up: Vector3, wet: boolean)
	local site = siteNear(p, 80)
	local mouth = p + up * M.Head
	ruleEnv.wet = wet
	ruleEnv.under = wet and mouth.Y < env.surface - M.Gulp and not (site and Sites.air(site, mouth.X, mouth.Y, mouth.Z))
	ruleEnv.depth = if wet then math.max(0, env.level - p.Y) else 0
	ruleEnv.effort = if not wet then 0 elseif move.mode == "strong" or move.mode == "crawl" then 2 elseif move.mode == "under" or move.mode == "breast" then 1 else 0
	ruleEnv.extra = math.max(0, view.taken - Config.Given.Finds)
	Rules.step(rules, ruleEnv, dt) -- the server's own step decides; this one only keeps the bar moving between its words
	view.under, view.depth, view.breath, view.full = ruleEnv.under, ruleEnv.depth, rules.breath, Rules.full(rules)
	view.cold, view.squeezed, view.mode, view.byShip, view.rules = rules.cold, rules.squeezed, move.mode, ruleEnv.byShip, rules
	local spare = Config.Breath.Turn
	local need = Rules.way(rules, ruleEnv) * spare.Share + spare.Spare
	local out = rules.breath < need * (if view.turn then 1.15 else 1) and rules.breath < view.full * 0.98 -- once said it stays until there is clearly enough again
	local human = driver and driver.human
	view.broken = human ~= nil and rules.squeezed > Config.Pressure.HurtFrom and human.Health / math.max(human.MaxHealth, 1) < Rules.pain(rules, ruleEnv) * spare.Share + spare.Health
	view.turn = ruleEnv.under and (out or view.broken)
	env.speed, env.extra = Rules.speed(rules), ruleEnv.extra
end

function Client.isSwimming(): boolean
	return driver ~= nil
end

function Client.reaching(): boolean
	return taking ~= nil
end

function Client.step(dt: number)
	local now = SeaClock.now()
	eye(dt, now)
	rested = math.max(0, rested - dt)
	local char = player.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	local root = human and human.RootPart
	if Film.running() then
		if root and human and human.Health > 0 then
			Film.step(dt, root)
		else
			Film.stop()
		end
		return
	end
	if not char or not human or not root or human.Health <= 0 or human.Sit or root.Anchored then
		leave()
		Edge.clear()
		Hud.step(dt, view)
		return
	end
	if climbing then
		stepClimb(dt)
		return
	end
	local p = root.Position
	Sea.into(player, p)
	if not Sea.covers(p.X, p.Z) then -- [ElysiumMines] false in a dry mine as well
		leave()
		Edge.air(dt, nil, 0, 0)
		feel(dt, p, Vector3.yAxis, false)
		Hud.step(dt, view)
		return
	end
	water(p, now)
	slow -= dt
	if slow <= 0 or (p - lastAt).Magnitude > FAR then -- carried to the other copy of a way: its depth and floor at once, or the chest feels a thousand studs for a moment
		slow = 0.2
		slowWater(p, now, char)
		rays.FilterDescendantsInstances = { char }
	end
	lastAt = p
	if not driver then
		local feet = p.Y - root.Size.Y / 2 - human.HipHeight
		local sunk = env.surface - feet > M.Enter
		if not sunk and Sea.pool() and human:GetState() == Enum.HumanoidStateType.Swimming then -- the still water of a mine carries a body higher than the sea: here it counts how deep the water is
			local under = workspace:Raycast(p, Vector3.new(0, -9, 0), rays)
			sunk = not under or env.surface - under.Position.Y > M.Enter + 0.5
		end
		if sunk then -- over a stone just under the surface the feet must be given time to find it, or the water takes the body back at once, for ever
			local stone = workspace:Raycast(p, Vector3.new(0, -9, 0), rays)
			if stone and env.surface - stone.Position.Y < M.Leave then sunk = false end
		end
		if rested <= 0 and sunk and p.Y < env.surface + 1 then
			enter(human, root, env.surface)
		else
			stepAir(dt, human, root)
		end
		feel(dt, p, Vector3.yAxis, false)
		Hud.step(dt, view)
		jumpAsked = false
		return
	end
	local d = driver :: any
	local ground = workspace:Raycast(p, Vector3.new(0, -9, 0), rays)
	if ground then
		env.floor = math.max(env.floor, ground.Position.Y)
	end
	shallow = if ground and env.surface - ground.Position.Y < M.Leave then shallow + dt else 0
	if shallow > M.Shore or shallow > 0 and env.level - env.floor < M.Leave then
		shallow = 0
		leave()
		return
	end
	if human:GetState() ~= Enum.HumanoidStateType.Physics then
		human:ChangeState(Enum.HumanoidStateType.Physics)
	end

	if Edge.diving() then
		stepDive(dt)
		jumpAsked, kickAsked = false, false
		feel(dt, p, root.CFrame.UpVector, true)
		Hud.step(dt, view)
		return
	end

	local top = env.surface - p.Y < M.Float + 2.2
	local site = siteNear(p, 80)
	view.held = heldBy(site, now)
	local left = math.max(0, 1 - (now - thrown.at) / GUARD.ShoveSeconds)
	env.hx, env.hz = thrown.x * left, thrown.z * left
	readInput(char, human, env.surface - p.Y < M.Float + 0.6)
	stepTaking(dt, p)
	if jumpAsked then
		jumpAsked = false
		if env.stone then
			remote:FireServer("stone")
			env.stone = false
		elseif top then
			local ledge = Edge.ledge(root, env.surface, move.yaw, rays)
			if ledge then
				Edge.climb(root, human, ledge, move, onward(human))
				climbing = true
				return
			elseif Scene.shipNear(p) then
				leave()
				rested = 0.4
				remote:FireServer("board")
				return
			end
		end
	end
	if input.kick and not top and move.kick <= 0 then
		if Rules.kick(rules) then
			remote:FireServer("kick")
		else
			input.kick = false
		end
	end
	local tumbling = move.tumble > 0
	local vx, vy, vz = Move.step(move, input, env, dt)
	if move.tumble > 0 and not tumbling then
		Rules.tumbled(rules)
		remote:FireServer("tumble")
		Scene.splash(Vector3.new(p.X, env.surface, p.Z), 1)
	end
	if move.out then
		rested = 0.35
		Scene.splash(Vector3.new(p.X, env.surface, p.Z), 0.8)
		leave(Vector3.new(vx, vy, vz))
		feel(dt, p, Vector3.yAxis, false)
		return
	end
	d.force.VectorVelocity = Vector3.new(vx, vy, vz)
	d.turn.CFrame = CFrame.Angles(0, move.yaw, 0) * CFrame.Angles(-move.pitch, 0, 0) * CFrame.Angles(0, move.roll, 0)
	steady(human, root, Vector3.new(vx, vy, vz), dt)
	feel(dt, p, root.CFrame.UpVector, true)
	Hud.step(dt, view)
end

---------------------------------------------------------------------- how a swimmer looks, yours and everybody else's

type Seen = { pose: any, phase: number, turn: number, yaw: number, mode: string, at: number }
local seen: { [Model]: Seen } = setmetatable({}, { __mode = "k" }) :: any
local poseInput = { mode = "tread", phase = 0, speed = 0, turn = 0, strain = 0, stone = false, given = nil :: any, lift = nil :: number? }

-- Others only send where their body is and how it lies: the stroke is read from that.
local function guess(root: BasePart, surface: number, stone: boolean): string
	local v = root.AssemblyLinearVelocity
	local flat = math.sqrt(v.X * v.X + v.Z * v.Z)
	if surface - root.Position.Y < M.Float + 2.2 then
		return if flat < 3 then "tread" elseif flat > (M.Surface + M.Crawl) / 2 then "crawl" else "breast"
	end
	if stone then
		return "sink"
	end
	if v.Y < -Config.Sack.Fall and flat < Config.Sack.Still then
		return "sink"
	end
	local speed = v.Magnitude
	return if speed < 4 then "glide" elseif speed > (M.Under + M.Strong) / 2 then "strong" else "under"
end

function Client.pose(char: Model, root: BasePart, dt: number): any
	local own = char == player.Character
	if own and Film.running() then
		Sack.drop(char)
		return Film.pose(dt)
	end
	local given = own and Edge.pose() or nil -- at the edge of the water WaterEdge has the word
	if own and not driver and not given or not own and char:GetAttribute("SeaSwim") ~= true then -- your own body needs no word from the server
		Sack.hang(char, false, dt)
		return nil
	end
	local s = seen[char]
	if not s then
		s = { pose = Pose.new(), phase = 0, turn = 0, yaw = 0, mode = "tread", at = 0 }
		seen[char] = s
	end
	local speed = root.AssemblyLinearVelocity.Magnitude
	if own then
		s.mode, s.phase = move.mode, move.phase
		poseInput.given, poseInput.lift = given, input.lift
		poseInput.strain = if view.under then math.clamp(1 - view.breath / view.full / Config.Breath.Low, 0, 1) else 0
	else
		s.at -= dt
		if s.at <= 0 then -- a few times a second: strokes do not flicker
			s.at = 0.25
			s.mode = guess(root, Sea.height(root.Position.X, root.Position.Z, SeaClock.now()), char:GetAttribute("DiveStone") == true)
		end
		if char:GetAttribute("Swim") == "under" and striking(char) then
			s.mode, s.at = "fight", 0
		end
		s.phase = (s.phase + ((M.Cycle :: any)[s.mode] or 0.35) * dt) % 1
		poseInput.given, poseInput.strain, poseInput.lift = nil, 0, nil
	end
	local _, yaw = root.CFrame:ToOrientation()
	local rate = ((yaw - s.yaw + math.pi) % (2 * math.pi) - math.pi) / math.max(dt, 1e-3)
	s.yaw = yaw
	s.turn += (math.clamp(rate / 2.5, -1, 1) - s.turn) * (1 - math.exp(-5 * dt))
	local stone = char:GetAttribute("DiveStone") == true
	local falling = s.mode == "sink" and not stone and not given
	local laden = falling and (tonumber(char:GetAttribute("CarryShare")) or 0) > Config.Sack.From
	Sack.hang(char, laden, dt)
	poseInput.mode = if falling and not laden then "tread" else s.mode -- plate alone pulls no arm down
	poseInput.phase, poseInput.speed, poseInput.turn, poseInput.stone = s.phase, speed, s.turn, stone
	poseInput.blow = if s.mode == "fight" then blowOf(s, char, dt) else nil
	return Pose.update(s.pose, dt, poseInput)
end

-- After every joint has its pose: hands on the edge, the foot over it, and the lying that the root no longer shows. Your own body only.
function Client.plant(char: Model, root: BasePart, joints: { [string]: any }, loco: any, dt: number)
	if char == player.Character and not Film.running() then
		Edge.plant(dt, root, joints, loco, driver ~= nil)
	end
end

---------------------------------------------------------------------- start

local function film(which: string)
	local char = player.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	local root = human and human.RootPart
	if char and human and root and not human.Sit and human.Health > 0 then
		leave()
		hold(true)
		Film.start(which, char, root, SeaClock.now(), function()
			remote:FireServer("filmed")
			hold(false)
		end)
	end
end

local function heard(what: string, a: any, ...: any)
	if what == "state" then
		rules.breath, rules.cold, rules.greased, rules.wort, rules.vigor = a.breath, a.cold, a.greased, a.wort, a.vigor
		rules.lungs = a.lungs -- [ElysiumAbilities]
		rules.hardy = a.hardy -- [ElysiumCards]
		rules.still = a.still -- [ElysiumJobPerks]
		ruleEnv.kit, ruleEnv.byShip = a.kit, a.byShip
		ruleEnv.breath, ruleEnv.cold, ruleEnv.press = a.boons[1], a.boons[2], a.boons[3]
		view.taken, view.heed = a.taken, a.heed
		Scene.kit(a.kit)
	elseif what == "film" then
		film(a)
	elseif what == "comes" then
		local seconds = ...
		Hud.warn(("%s comes. Swim!"):format(a))
		Look.shadow(seconds or GUARD.Warns)
	elseif what == "thrown" then
		throw(a, (...))
	elseif what == "bite" then
		Hud.warn("It let go. This time.")
	end
end

function Client.start()
	remote = ReplicatedStorage:WaitForChild("DiveRemote") :: RemoteEvent
	remote.OnClientEvent:Connect(heard)
	Look.start()
	Scene.start()
	Sack.start()
	Hud.start({
		up = function(on: boolean)
			touched.up = on
			jumpAsked = jumpAsked or on
		end,
		down = function(on: boolean)
			touched.down = on
		end,
		strong = function()
			strongLatch = not strongLatch
		end,
		kick = function()
			kickAsked = true
		end,
	})
	UserInputService.InputBegan:Connect(function(key, processed)
		if Film.running() and (key.KeyCode == Enum.KeyCode.Backspace or key.KeyCode == Enum.KeyCode.ButtonB or key.UserInputType == Enum.UserInputType.Touch) then
			Film.stop()
			return
		end
		if processed or not driver then
			return
		end
		local code = key.KeyCode
		if code == Enum.KeyCode.Q or code == Enum.KeyCode.ButtonX and view.under then
			kickAsked = true
		elseif code == Enum.KeyCode.Space or code == Enum.KeyCode.ButtonA then
			jumpAsked = true -- while the body is held Space comes as a key, not as JumpRequest
		elseif code == Enum.KeyCode.ButtonL3 then
			strongLatch = not strongLatch
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(reachFor)
	ProximityPromptService.PromptTriggered:Connect(function()
		if taking then
			taking.got = taking.got or 0
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function()
		task.defer(function() -- a finished hold ends too: what it brought up is still shown
			if taking and not taking.got then
				taking = nil
			end
		end)
	end)
	player.CharacterRemoving:Connect(function()
		driver, climbing, taking = nil, false, nil
		Edge.clear()
		view.swimming, view.under, view.taken = false, false, 0
		hold(false)
	end)
end

return Client
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.MorayMotion', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how the Moray moves: looking out of its burrow, rising to warn, striking, sliding back, shrinking from a lamp. Maths only.
-- Dependencies: MotionMath, StrikeFlow, BoneRig.
-- Public: MorayMotion.new(parts, seed) -> state; update(state, dt, input) -> pose; Strike (its frames, 60 a second).
--
-- The axes are those of the middle of its opening, upright and never turned: the body turns by itself towards `aim` and `look`.
-- pose: name -> CFrame about the joint, axes as at rest: exactly a Bone's Transform. Put the mesh's Root bone in the middle of the opening.
-- What shows of the body lies along one curve from the opening to the snout; the rest hangs straight down under the ground. So nothing
-- stretches: as the snout goes out, the body is drawn after it out of the burrow.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any
local FLOW = require(script.Parent:WaitForChild("StrikeFlow")) :: any
local RIG = require(script.Parent:WaitForChild("BoneRig")) :: any

export type Input = {
	since: number?, -- seconds since its warning began; nil or past the end: at rest
	aim: Vector3?, -- where it strikes: a direction from the opening, kept from the start of the warning
	reach: number?, -- studs from the opening to whom it strikes
	look: Vector3?, -- the nearest diver, from the opening
	lamp: boolean?, -- a lamp shines on it
}

local CFG = {
	Snout = 14, -- studs from the tail's end to the snout
	Longest = 13.1, Far = 12.2, Least = 5.5, -- studs of it that ever leave the burrow; and it strikes no farther and no shorter than this
	Points = 24, -- of the curve
	Low = 1.35, Near = { 7, 0.35 }, -- studs over the ground its snout strikes at least; and nearer than so many studs, higher by so much a stud: it cannot bend that tight
	-- shapes: where the snout is, how the body leaves the opening, and how it comes to the head (the longer, the farther it runs that way)
	Rest = { snout = Vector3.new(0, 2.9, -3.6), from = Vector3.new(0, 6, 0), to = Vector3.new(0, -1.2, -4.2) },
	Coil = { snout = Vector3.new(0, 5.2, -1.5), from = Vector3.new(0, 8.5, -9), to = 10 }, -- `to`: along the aim
	Across = 0.6, -- studs that S also goes to the side, so it shows from the front
	Strike = { from = Vector3.new(0, 11, 0), to = 8 },
	Hide = 0.6, -- studs its snout is under the ground when it hides from a lamp
	Slow = { 0.9, 0.7, 0.8 }, -- studs its head goes forward, up and down on its own at rest, over many seconds; and how much its snout sinks and lifts with it
	Sink = { 0.06, 0.45 }, -- sometimes it sinks back: times a second, and how much of that time it does not
	Sunk = { snout = Vector3.new(0, 1.75, -1.9), from = Vector3.new(0, 2.6, 0.3), to = Vector3.new(0, 1, -2.8) }, -- then its nose leans over the edge, the eyes above the sand
	Breath = 3.4, Gape = { 0.04, 0.27 }, -- seconds a breath; radians the jaw is open, out and in: a moray breathes through its mouth
	Sway = { 0.5, 0.11, 0.16, 0.17 }, -- studs and swings a second: to the side, then up and down
	Wander = { 0.35, 0.07 }, -- radians and turns a second it looks about when nobody is there
	Turn = { 2.2, 10 }, -- how fast it turns after a diver, and to its aim
	Shy = { 16, 2.4 }, -- how fast it goes in from a lamp, and comes out again
	Wave = { 0.22, 0.85, 1.5 }, -- a slow bend that runs along what shows: studs, radians a stud, radians a second
	Shake = { 1.15, 27, 1.5, 0.45 }, -- after the bite, two hard shakes: studs, frames, frames a bend takes to run a stud down the body, and how much weaker the second is
	Bunch = { 0.75, 2.6, 1.7 }, -- as the bite stops it, the body runs up behind the head: studs its neck lifts, studs behind the head, studs long
	Nod = { Head = 0.16, Body11 = 0.09, Body10 = 0.05 }, -- the share of the jaw's opening that skull and neck tip back
	Soft = 5, -- so many joints behind the head share a sharp bend
	Shut = { 45, 3, 0.2 }, -- from a lamp its mouth snaps shut first and stays shut until it is out again: how fast, how slowly it opens, and how far it must have shut before it goes
}

-- frames: warning up to `strike`, the jaws close at `hit`, back in its burrow at `frames`
local MorayMotion = { Strike = { strike = 45, hit = 58, frames = 146 } }
local STRIKE = MorayMotion.Strike

-- frame, how far it is drawn up, how far it is out, radians the jaw is open
local KEYS = {
	{ 0, 0, 0, 0.09 }, { 20, 0.74, 0, 0.24 }, { 36, 1, 0, 0.56 }, { 45, 1.1, 0, 0.66 }, { 49, 0.92, 0.13, 0.8 }, { 54, 0.24, 0.76, 0.86 }, { 57, 0, 0.99, 0.62 },
	{ 59, 0, 1.05, 0.02 }, { 62, 0, 1.08, 0 }, { 68, 0, 0.99, 0 }, { 84, 0.02, 0.97, 0 }, { 93, 0.2, 0.55, 0 }, { 104, 0.24, 0.36, 0.03 }, { 126, 0.1, 0.09, 0.1 }, { 146, 0, 0, 0.09 },
}

local pi, sin, cos = math.pi, math.sin, math.cos
local UP = Vector3.yAxis

type Curve = { at: { Vector3 }, along: { number } } -- points, and studs along the curve to each
export type State = { rig: any, chain: { string }, along: { number }, t: number, yaw: number?, home: number, spin: { x: number, v: number }, shy: { x: number, v: number }, shut: { x: number, v: number }, curve: Curve }

function MorayMotion.new(parts: { [string]: any }, seed: number?): State
	local chain, along = {}, {}
	local name: string? = "Head"
	while name and name ~= "Root" do
		table.insert(chain, 1, name :: string)
		table.insert(along, 1, CFG.Snout + parts[name :: string].pivot.Z) -- studs behind the snout
		name = parts[name :: string].parent
	end
	return {
		rig = RIG.new(parts), chain = chain, along = along, t = 60 * MM.chance(seed or 1), yaw = nil, home = 0, spin = { x = 0, v = 0 }, shy = { x = 0, v = 0 }, shut = { x = 0, v = 0 },
		curve = { at = table.create(CFG.Points + 1, Vector3.zero), along = table.create(CFG.Points + 1, 0) },
	}
end

-- The curve from the opening to the snout; returns its length.
local function draw(curve: Curve, snout: Vector3, from: Vector3, to: Vector3): number
	local at, along, n = curve.at, curve.along, CFG.Points
	at[1], along[1] = Vector3.zero, 0
	for i = 1, n do
		local u = i / n
		local uu, uuu = u * u, u * u * u
		at[i + 1] = from * (uuu - 2 * uu + u) + snout * (3 * uu - 2 * uuu) + to * (uuu - uu)
		along[i + 1] = along[i] + (at[i + 1] - at[i]).Magnitude
	end
	return along[n + 1]
end

-- The point so many studs along it; before its start it hangs straight down, and past its end it goes straight on.
local function point(curve: Curve, s: number, ahead: Vector3): Vector3
	if s <= 0 then return Vector3.new(0, s, 0) end
	local over = s - curve.along[CFG.Points + 1]
	if over >= 0 then return curve.at[CFG.Points + 1] + ahead * over end
	local along, i = curve.along, 1
	while i < CFG.Points and along[i + 1] < s do i += 1 end
	return curve.at[i]:Lerp(curve.at[i + 1], (s - along[i]) / math.max(along[i + 1] - along[i], 1e-6))
end

local function yawOf(way: Vector3): number return math.atan2(-way.X, -way.Z) end

-- Turns towards `goal` the short way round.
local function turn(state: State, goal: number, speed: number, dt: number): number
	local yaw = state.yaw or goal
	local spin = state.spin
	spin.x = yaw
	yaw = MM.follow(spin, yaw + (goal - yaw + pi) % (2 * pi) - pi, speed, dt)
	state.yaw = yaw
	return yaw
end

function MorayMotion.update(state: State, dt: number, input: Input): { [string]: CFrame }
	state.t += dt
	local t, rig = state.t, state.rig
	local frame = if input.since then input.since * 60 else -1
	local busy = frame >= 0 and frame < STRIKE.frames
	local flat = if busy then input.aim else input.look
	if flat and flat.X ^ 2 + flat.Z ^ 2 < 0.04 then flat = nil end -- straight above it: it keeps its way
	if flat then state.home = yawOf(flat) end
	local goal = state.home + (if flat then 0 else CFG.Wander[1] * sin(t * CFG.Wander[2] * 2 * pi))
	local yaw = turn(state, goal, if busy then CFG.Turn[2] else CFG.Turn[1], dt)
	local shut = MM.follow(state.shut, if input.lamp or state.shy.x > 0.12 then 1 else 0, if input.lamp then CFG.Shut[1] else CFG.Shut[2], dt)
	local flees = input.lamp and shut > 1 - CFG.Shut[3]
	local shy = MM.follow(state.shy, if flees then 1 elseif input.lamp then state.shy.x else 0, if input.lamp then CFG.Shy[1] else CFG.Shy[2], dt)

	-- how much of each shape it has now
	local coil, out = 0, 0
	local breath = 0.5 - 0.5 * cos(t * 2 * pi / CFG.Breath)
	local gape = CFG.Gape[1] + (CFG.Gape[2] - CFG.Gape[1]) * breath
	local aim = Vector3.new(0, 0, -1)
	if busy then
		coil, out = FLOW.at(KEYS, frame, 2), FLOW.at(KEYS, frame, 3)
		local calm = MM.smooth(math.clamp(math.min(frame / 20, (STRIKE.frames - frame) / 16), 0, 1))
		gape += (FLOW.at(KEYS, frame, 4) - gape) * calm
		local way = (input.aim or aim)
		aim = Vector3.new(0, way.Y, -math.sqrt(way.X ^ 2 + way.Z ^ 2)).Unit -- in the plane it has turned to
	end
	gape *= 1 - shut
	local rest = 1 - coil - out
	local hit = aim * math.clamp(input.reach or CFG.Far, CFG.Least, CFG.Far)
	hit = Vector3.new(0, math.max(hit.Y, CFG.Low + math.max(CFG.Near[1] - hit.Magnitude, 0) * CFG.Near[2]), hit.Z)
	local snout = CFG.Rest.snout * rest + CFG.Coil.snout * coil + hit * out
	local from = CFG.Rest.from * rest + CFG.Coil.from * coil + CFG.Strike.from * out
	local to = CFG.Rest.to * rest + aim * (CFG.Coil.to * coil + CFG.Strike.to * out)

	-- alive: it is never twice in the same place
	local easy = math.max(rest, 0) * 0.8 + 0.2
	local idle = math.max(rest, 0) ^ 2
	local slow = sin(t * 0.37) * 0.6 + sin(t * 0.23 + 2) * 0.4
	local lift = sin(t * 0.29 + 1) * 0.6 + sin(t * 0.47) * 0.4
	snout += Vector3.new(CFG.Sway[1] * sin(t * CFG.Sway[2] * 2 * pi) * easy, CFG.Sway[3] * sin(t * CFG.Sway[4] * 2 * pi + 1) * easy + CFG.Slow[2] * lift * idle, CFG.Slow[1] * slow * idle)
	to += Vector3.new(0, CFG.Slow[3] * 2 * sin(t * 0.41 + 0.6) * idle, 0)
	local sunk = MM.smooth(math.clamp((sin(t * CFG.Sink[1] * 2 * pi) - CFG.Sink[2]) / (1 - CFG.Sink[2]) * 1.6, 0, 1)) * idle
	snout, from, to = snout:Lerp(CFG.Sunk.snout, sunk), from:Lerp(CFG.Sunk.from, sunk), to:Lerp(CFG.Sunk.to, sunk)

	-- the head is one stiff piece at the end of the curve
	local curve, head = state.curve, state.along[#state.along]
	local ahead = to.Unit
	local neck = snout - ahead * head
	local long = draw(curve, neck, from, to)
	if long + head > CFG.Longest then -- it cannot come farther out
		neck *= (CFG.Longest - head) / long
		long = draw(curve, neck, from, to)
	end
	local after = if busy then frame - STRIKE.hit else -1
	local bunch = if after > 0 then CFG.Bunch[1] * MM.pulse(after, 5, 14) else 0
	local function aside(s: number): number -- how far the body is to the side, so many studs along it; nothing at the opening
		local x = CFG.Wave[1] * sin(s * CFG.Wave[2] - t * CFG.Wave[3]) * easy
		local shaken = (after - 2 - math.max(long + head - s, 0) * CFG.Shake[3]) / CFG.Shake[2]
		if shaken > 0 and shaken < 1 then x += CFG.Shake[1] * sin(shaken * 4 * pi) * (1 - CFG.Shake[4] * shaken) * math.min(shaken * 8, (1 - shaken) * 4, 1) end
		return x * MM.smooth(math.min(s / 7, 1)) - CFG.Across * coil * sin(math.clamp(s / math.max(long, 1), 0, 1) * 2 * pi)
	end
	for i, p in curve.at do
		local s = curve.along[i]
		local up = bunch * math.exp(-((long - CFG.Bunch[2] - s) / CFG.Bunch[3]) ^ 2) * math.min(s / 3, 1)
		curve.at[i] = p + Vector3.new(aside(s), up, 0)
	end
	ahead = (ahead * head + Vector3.new(aside(long + head) - aside(long), 0, 0)).Unit

	-- from a lamp it slides back the way it came out
	long += head
	long -= shy * (long + CFG.Hide)

	-- the bones along the curve; the skin keeps its back on the outside of the bend, so nothing twists
	local chain, along = state.chain, state.along
	local count = #chain
	local way, held = UP, CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, Vector3.zAxis, -UP)
	local around = CFrame.Angles(0, yaw, 0)
	local here = point(curve, long - CFG.Snout, ahead)
	local turns: { CFrame } = table.create(count)
	local root = held
	local spot, drift, weight = point(curve, long - along[1], ahead), Vector3.zero, 0
	local ways = table.create(count)
	for k = 1, count do
		local a, b = point(curve, long - along[k], ahead), point(curve, if k < count then long - along[k + 1] else long, ahead)
		ways[k] = if (b - a).Magnitude > 1e-4 then (b - a).Unit else UP
	end
	for _ = 1, 2 do -- no joint of the throat takes a bend alone
		local before = ways[count - CFG.Soft]
		for k = count - CFG.Soft + 1, count - 1 do
			local this = ways[k]
			ways[k] = (before + this * 2 + ways[k + 1]).Unit
			before = this
		end
	end
	for k = 1, count do
		local start = long - along[k]
		local a = point(curve, start, ahead)
		local new = ways[k]
		-- a rigid piece is a little shorter than the bend it spans: what adds up is taken back where the body leaves the opening
		local w = math.max(1 - math.abs(start) / 1.6, 0)
		drift += (a - spot) * w
		weight += w
		spot += new * ((if k < count then along[k] - along[k + 1] else along[k]))
		held = MM.align(way, new) * held
		way = new
		turns[k] = held
	end
	if weight > 0 then drift /= weight end
	RIG.place(rig, "Root", CFrame.new(around * (here + drift)) * around * root)
	for k, name in chain do
		RIG.stand(rig, name, around * turns[k] * CFrame.Angles(gape * (CFG.Nod[name] or 0), 0, 0))
	end
	RIG.place(rig, "Jaw", CFrame.Angles(-gape, 0, 0))
	return rig.pose
end

return MorayMotion
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.MorayRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the pieces of the Moray: what each hangs on, its pivot and its middle, in studs, at rest.
-- Dependencies: none. Made by tools/keeper/rig.py from diving/models/moray/Moray.json; do not edit.
-- Public: MorayRig.Parts (what MorayMotion.new takes).
return {
	Parts = {
		Body1 = { parent = "Root", pivot = Vector3.new(0, 0, -0.62), centre = Vector3.new(0.0001, 0.0336, -0.8094) },
		Body10 = { parent = "Body9", pivot = Vector3.new(0, 0, -10.52), centre = Vector3.new(0.0008, 0.0804, -11.054) },
		Body11 = { parent = "Body10", pivot = Vector3.new(0, 0, -11.62), centre = Vector3.new(-0, 0.0414, -11.7531) },
		Body2 = { parent = "Body1", pivot = Vector3.new(0, 0, -1.72), centre = Vector3.new(0.0007, 0.0532, -2.2703) },
		Body3 = { parent = "Body2", pivot = Vector3.new(0, 0, -2.82), centre = Vector3.new(-0.0008, 0.0612, -3.3697) },
		Body4 = { parent = "Body3", pivot = Vector3.new(0, 0, -3.92), centre = Vector3.new(0.0008, 0.0697, -4.4694) },
		Body5 = { parent = "Body4", pivot = Vector3.new(0, 0, -5.02), centre = Vector3.new(-0.0009, 0.1039, -5.5631) },
		Body6 = { parent = "Body5", pivot = Vector3.new(0, 0, -6.12), centre = Vector3.new(0.0009, 0.118, -6.6696) },
		Body7 = { parent = "Body6", pivot = Vector3.new(0, 0, -7.22), centre = Vector3.new(-0.0008, 0.1207, -7.7701) },
		Body8 = { parent = "Body7", pivot = Vector3.new(0, 0, -8.32), centre = Vector3.new(0.0008, 0.1219, -8.8702) },
		Body9 = { parent = "Body8", pivot = Vector3.new(0, 0, -9.42), centre = Vector3.new(-0.0007, 0.1166, -9.9695) },
		Head = { parent = "Body11", pivot = Vector3.new(0, 0.06, -12.12), centre = Vector3.new(0.0003, 0.0969, -13.1336) },
		Jaw = { parent = "Head", pivot = Vector3.new(0, -0.13, -12.42), centre = Vector3.new(0, -0.2489, -13.1067) },
		Root = { pivot = Vector3.new(0, 0, 0), centre = Vector3.new(0, 0, 0) },
	} :: { [string]: { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3?, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3?, shut: Vector3?, axis: Vector3?, open: number?, at: Vector3? } },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.WaterEdge', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a body goes from water to ground and back: hauling out over an edge, the first steps out of the crawl, wading, the flat dive. Pure maths, no instances.
-- Dependencies: none. DiveClient moves the root by it and plants hands and feet with WeaponAnims.armTo / legTo; Locomotion reads `Wade`.
-- Public: WaterEdge.climb(from, lip, yaw, stand, pitch) -> Climb; .step(c, dt, run) -> Shape; .seconds(rise) -> number;
--   .wade(depth, cost?) -> Wade; .flat(t, down) -> (weight, pitch); .FLAT, .stand(t) -> (lying, fade); .CFG

local WaterEdge = {}

WaterEdge.CFG = {
	Low = 2.4, -- an edge no higher than this over the root's own water line is taken in one go, without hanging
	Seconds = 0.8, SecondsLow = 0.62, -- from the first hand to the first step
	Grip = 2.4, GripSeconds = 0.17, -- a higher wall: studs and time between two grips
	Run = 15, -- studs/s the body leaves the edge with when the player goes on forward
	Hands = 0.72, HandIn = 0.28, FootIn = 1.0, FootSide = 0.42, Ankle = 0.42, -- studs: hands apart and behind the edge, the foot behind the edge, beside the middle, its ankle over the ground
	StandSeconds = 0.42, -- from lying in the crawl to running on the ground
	WadeFrom = 0.7, WadeFull = 3.4, WadeSlow = 0.4, -- studs of water over the ground; share of the speed the deepest wading costs (the server applies it: DiveService sets WadeMul; ReplicatedStorage attribute WadeSlow overrides it, 0 = off)
	FlatSpeed = 13, FlatFrom = 0.34, FlatHigh = 9, -- a sprint into the water becomes a flat dive: studs/s, seconds before the water, highest fall
}
local C = WaterEdge.CFG

export type Climb = { lip: Vector3, yaw: number, stand: number, t: number, wall: number, long: number, low: boolean, fromUp: number, fromBack: number, fromSide: number, pitch: number, speed: number }
export type Shape = {
	root: CFrame, speed: number, done: boolean,
	handR: Vector3, handL: Vector3, hands: number, -- world places of the palms, and how much of the arms belongs to them
	footR: Vector3, foot: number, -- the first foot over the edge
	pose: { [string]: { number } },
}
export type Wade = { deep: number, lift: number, slow: number }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- up, back (studs from the edge to the middle of the body), lean (degrees), and the angles of the pose. The body never stands still between two of them.
type Key = { number }
local NAMES = { "up", "back", "lean", "W", "N", "RH", "RK", "LH", "LK", "RA", "LA" }
local KEYS: { Key } = {
	--  u,    up,   back, lean,  W,   N,   RH,   RK,   LH,   LK,  RA,  LA
	{ 0.00, -2.95, 1.45, 14, 6, 26, 12, -18, -6, -26, -30, -30 }, -- the last kick, both hands go up
	{ 0.18, -2.45, 1.15, 4, 10, 30, 4, -30, 10, -40, -30, -30 }, -- hanging
	{ 0.42, -0.35, 1.05, 10, -8, 16, 26, -58, -4, -22, -25, -30 }, -- pulled up to the chest
	{ 0.60, 1.20, 0.74, 34, -16, 30, 84, -104, -14, -14, 5, -35 }, -- arms straight, one knee comes over
	{ 0.78, 1.95, -0.42, 32, -14, 26, 98, -96, -26, -34, 0, -30 }, -- up on that foot
	{ 1.00, 2.70, -2.35, 25, -4, 4, -6, -22, 62, -88, 0, -10 }, -- it pushes off, the other knee swings through
}
local function track(row: number, u: number): number
	local n = #KEYS
	local i = 1
	while i < n - 1 and u > KEYS[i + 1][1] do i += 1 end
	local a, b = KEYS[i], KEYS[i + 1]
	local function slope(k: number): number
		local p, q = KEYS[math.max(1, k - 1)], KEYS[math.min(n, k + 1)]
		return (q[row] - p[row]) / (q[1] - p[1])
	end
	local h = b[1] - a[1]
	local x = math.clamp((u - a[1]) / h, 0, 1)
	local x2, x3 = x * x, x * x * x
	return (2 * x3 - 3 * x2 + 1) * a[row] + (x3 - 2 * x2 + x) * h * slope(i) + (3 * x2 - 2 * x3) * b[row] + (x3 - x2) * h * slope(i + 1)
end

-- from: the middle of the body now. lip: the point of the edge straight ahead. stand: a standing root over its ground. pitch: how far the body still lies forward (radians).
function WaterEdge.climb(from: Vector3, lip: Vector3, yaw: number, stand: number, pitch: number): Climb
	local s, c = math.sin(yaw), math.cos(yaw)
	local dx, dz = from.X - lip.X, from.Z - lip.Z
	local up = from.Y - lip.Y
	local low = -up <= C.Low + 1.1
	local wall = if low then 0 else -up + KEYS[1][2] -- all the way up to hanging: a wall just too high for one go must not be jumped
	local long = (if low then C.SecondsLow else C.Seconds)
	return { lip = lip, yaw = yaw, stand = stand, t = 0, wall = wall / C.Grip * C.GripSeconds, long = long, low = low,
		fromUp = up, fromBack = dx * s + dz * c, fromSide = dx * c - dz * s, pitch = pitch, speed = 0 }
end

function WaterEdge.seconds(c: Climb): number
	return c.wall + c.long
end

-- run: 0..1, how much the player wants to go on forward. In a moving ship's own space pass everything in that space and turn the answer to the world.
function WaterEdge.step(c: Climb, dt: number, run: number): Shape
	c.t += dt
	local first = if c.low then 0.2 else 0
	local w = if c.wall > 0 then math.min(1, c.t / c.wall) else 1
	local u = first + (1 - first) * math.clamp((c.t - c.wall) / c.long, 0, 1)
	local v: { [string]: number } = {}
	for i, name in NAMES do v[name] = track(i + 1, u) end
	-- the end fits the body: its own height, and a stop instead of a stride when nobody wants to run
	local late = smooth((u - 0.6) / 0.4)
	v.up += (c.stand - 3) * late
	local still = (1 - math.clamp(run, 0, 1)) * late
	v.back += 0.95 * still
	v.lean *= 1 - 0.8 * still
	v.LH, v.LK, v.RH, v.RK = v.LH * (1 - 0.8 * still), v.LK * (1 - 0.8 * still), v.RH, v.RK
	-- out of the water: from wherever the swimmer was
	local join = smooth(c.t / (if c.wall > 0 then c.wall else 0.3 * c.long))
	local startUp = KEYS[1][2]
	if c.wall > 0 and w < 1 then
		v.up = c.fromUp + (startUp - c.fromUp) * w
	else
		v.up = v.up + ((if c.wall > 0 then startUp else c.fromUp) - v.up) * (if c.wall > 0 then 0 else 1 - join)
	end
	v.back += (c.fromBack - v.back) * (1 - join)
	local side = c.fromSide * (1 - join)
	local lean = math.rad(v.lean) + (c.pitch - math.rad(v.lean)) * (1 - smooth(c.t / 0.24))
	local s, cs = math.sin(c.yaw), math.cos(c.yaw)
	local function place(x: number, up: number, back: number): Vector3
		return c.lip + Vector3.new(x * cs + back * s, up, -x * s + back * cs)
	end
	-- the palms on the edge; on a high wall each goes ahead of the other, grip over grip
	local function palm(sg: number): Vector3
		local y, back = 0.12, -C.HandIn
		if c.wall > 0 and w < 1 then
			local k = c.t / C.GripSeconds * 0.5 + (if sg > 0 then 0 else 0.5)
			local f = k % 1
			local reach = 2.9 - (if f < 0.3 then smooth(f / 0.3) * -2.2 + 2.2 else (f - 0.3) / 0.7 * 2.2)
			y = math.min(0.12, v.up + reach + 0.6)
			if y < 0 then back = 0.12 end
		end
		return place(C.Hands * sg, y, back)
	end
	c.speed = C.Run * run * smooth((u - 0.55) / 0.45)
	local on = smooth(c.t / 0.11) * (1 - smooth((u - 0.7) / 0.16))
	local trail = smooth((u - 0.66) / 0.3) -- the arms let go one after the other and are running already
	local pose = {
		R = { 0, 0, 0 }, W = { v.W, 0, 0 }, N = { v.N, 0, 0 },
		RS = { 60 - 105 * trail, 0, 12 }, LS = { 60 - 5 * trail, 0, -12 }, RE = { 30 + 45 * trail, 0, 0 }, LE = { 30 + 50 * trail, 0, 0 }, RW = { 0, 0, 0 }, LW = { 0, 0, 0 },
		RH = { v.RH, 0, 5 }, RK = { v.RK, 0, 0 }, LH = { v.LH, 0, -5 }, LK = { v.LK, 0, 0 }, RA = { v.RA, 0, 0 }, LA = { v.LA, 0, 0 },
	}
	return {
		root = CFrame.new(place(side, v.up, v.back)) * CFrame.Angles(0, c.yaw, 0) * CFrame.Angles(-lean, 0, 0),
		speed = c.speed, done = u >= 1,
		handR = palm(1), handL = palm(-1), hands = on,
		footR = place(C.FootSide, C.Ankle, -C.FootIn), foot = smooth((u - 0.54) / 0.1) * (1 - smooth((u - 0.9) / 0.1)),
		pose = pose,
	}
end

-- Feet find the ground under a crawl: how much of the lying is left, and how much of the swimmer's pose still shows, t seconds later.
function WaterEdge.stand(t: number): (number, number)
	return 1 - smooth(t / C.StandSeconds), 1 - smooth((t - 0.06) / (C.StandSeconds * 0.9))
end

-- Walking and running in water this deep (over the ground): `deep` 0..1, `lift` 0..1 how far the knees come out of it (only while that is possible), `slow` the share of the speed that is left (cost: what the deepest takes).
function WaterEdge.wade(depth: number, cost: number?): Wade
	local deep = math.clamp((depth - C.WadeFrom) / (C.WadeFull - C.WadeFrom), 0, 1)
	local lift = smooth(depth / 0.9) * (1 - smooth((depth - 1.6) / 1.2))
	return { deep = deep, lift = lift, slow = 1 - (cost or C.WadeSlow) * smooth(deep) }
end

-- A sprint into deep water: arms ahead, body in one line. t: seconds until the water (negative: in it), down: studs/s it falls, over: studs/s it goes forward.
WaterEdge.FLAT = {
	R = { 0, 0, 0 }, W = { 8, 0, 0 }, N = { -30, 0, 0 }, RS = { 184, 0, -13 }, LS = { 184, 0, 13 }, RE = { 4, 0, 0 }, LE = { 4, 0, 0 }, RW = { 0, 0, 0 }, LW = { 0, 0, 0 },
	RH = { -8, 0, 1 }, LH = { -8, 0, -1 }, RK = { -5, 0, 0 }, LK = { -9, 0, 0 }, RA = { -45, 0, 0 }, LA = { -45, 0, 0 },
}
function WaterEdge.flat(t: number, down: number, over: number): (number, number)
	local w = smooth(1 - t / C.FlatFrom)
	return w, (math.pi / 2 + math.atan2(math.max(down, 0), math.max(over, 1)) * 0.75) * w
end

return WaterEdge
]=] })
table.insert(NEW, { path = 'ServerScriptService.DiveService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: owns every swimmer on the server: breath, cold, pressure, harm, the finds of the dive sites, diver's kit, lift bladders, eels, names given back, places a leviathan holds.
-- Dependencies: Sea, SeaClock, SeaService (SeaServer), GameServer's hooks; ShipService, SeaFavourService and LeviathanService when present.
-- Public: init({ current, notify, carry }), start(), handles(def), use(player, list, index) (GameServer.useItem), state(player), sink(position) (LootService),
--   admin(op, player, arg) -> { ok, msg }. Character attributes: SeaSwim, Swim ("top" | "under"), SeaDive (went in with a leap), CarryShare, DiveLamp (server time it goes out), DiveStone. Player attribute DivePass_<Leviathan>,
--   ReplicatedStorage attribute DiveOpen_<Leviathan>: server time until which she leaves that player alone in her place, or for everybody.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local set = ReplicatedStorage:WaitForChild("Diving")
local Config = require(set:WaitForChild("DiveConfig")) :: any
local Ground = require(set:WaitForChild("DiveGround")) :: any
local Rules = require(set:WaitForChild("DiveRules")) :: any
local Sites = require(set:WaitForChild("DiveSites")) :: any
local Places = require(set:WaitForChild("DivePlaces")) :: any
local Moves = require(set:WaitForChild("SeaAnimalMoves")) :: any
local Blows = require(set:WaitForChild("SeaAnimalBlows")) :: any
local Items = require(set:WaitForChild("DiveItems")) :: any
local job = game:GetService("ServerScriptService"):FindFirstChild("SailingJob") -- [ElysiumJobPerks]
local SAILING = if job then require(job) :: any else setmetatable({}, { __index = function() return function() return nil end end }) :: any
local Sea = require(set:WaitForChild("InnerWater")) :: any -- the sea, one of the seas under the ground, or the water inside a mine
local SeaClock = require(ReplicatedStorage:WaitForChild("SeaClock")) :: any
local SeaConfig = require(ReplicatedStorage:WaitForChild("SeaConfig")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local NET, MOVE, LIFT, EEL, GUARD = Config.Net, Config.Move, Config.Lift, Config.Eel, Config.Guard
local Limbs = require(ServerScriptService:WaitForChild("LimbService")) :: any -- [ElysiumLimbWounds]

local Service = {}

type Host = { current: (Player) -> any, notify: (Player, string) -> (), carry: (any) -> (number, number) }
type Diver = {
	char: Model, root: BasePart, human: Humanoid, rules: any, env: any,
	pool: boolean, -- in the water of a mine, or of a sea under the ground: no sunken places, no eels, no lifts there
	under: boolean, wet: boolean, depth: number, region: string,
	stone: boolean, lamp: number, taken: number, dry: number, packAt: number, tellAt: number, lureAt: number, leapt: number,
	last: Vector3, tokens: number, holding: { [any]: number },
	heed: number, blow: { at: number, spot: Vector3?, site: any }?, -- what the leviathan of the place has heard; her blow on its way
	spared: number?, -- while a film is made (F2) the water does no harm until then
}
type Eel = { x: number, y: number, z: number, part: BasePart, at: number, ready: number, aim: Vector3, reach: number }
type Awake = { site: any, seen: number, finds: { [number]: Model }, eels: { Eel } }
type Lift = { part: BasePart, x: number, z: number, y0: number, t0: number, id: string, count: number }

local host: Host?
local remote: RemoteEvent?
local folder: Folder
local divers: { [Player]: Diver } = {}
local awake: { [string]: Awake } = {}
local spent: { [string]: number } = {} -- "site:index" -> low waters left until it is there again
local lifts: { Lift } = {}
Service.spent = spent -- [ElysiumJobPerks] what the wrecks still hold
local raise: (Diver, string, number) -> ()
local rng = Random.new()
local owed = 0
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

---------------------------------------------------------------------- neighbours that may be missing

local cache: { [string]: any } = {}
local function neighbour(name: string): any
	local found = cache[name]
	if not found then -- asked again: its owner may start later
		local m = ServerScriptService:FindFirstChild(name)
		found = m and (require :: any)(m) or false
		cache[name] = found
	end
	return found or nil
end

local function neighbourShared(name: string): any
	local found = cache[name]
	if found == nil then
		local m = ReplicatedStorage:FindFirstChild(name)
		if not m then
			return nil
		end
		found = (require :: any)(m)
		cache[name] = found
	end
	return found
end

local function say(player: Player, text: string)
	if host then
		host.notify(player, text)
	end
end

local function hook(name: string, ...: any): any
	local fn = ServerStorage:FindFirstChild(name)
	if not fn then
		return nil
	end
	local ok, got = pcall((fn :: any).Invoke, fn, ...)
	if not ok then
		warn("DiveService: " .. name .. " failed: " .. tostring(got))
		return nil
	end
	return got
end

local function deed(player: Player, name: string): number
	local favour = neighbour("SeaFavourService")
	return if favour then favour.deed(player, name) else 0
end

local function boons(player: Player): { [string]: number }
	local favour = neighbour("SeaFavourService")
	return if favour then favour.get(player) else {}
end

local function isNight(): boolean
	local hour = game:GetService("Lighting").ClockTime
	return hour < 6 or hour > 18.5
end

local function floorAt(x: number, z: number): number
	return if Sea.pool() or Sea.below() then Sea.bed(x, z) else Sites.ground(x, z, Sea.bed(x, z))
end

-- What the heights of a site are counted from, there.
local function baseOf(site: any, x: number, z: number): number
	return if site.laid then site.floor else floorAt(x, z)
end

---------------------------------------------------------------------- one swimmer

-- a pass that was saved with the character
local function readPasses(player: Player)
	local favour = neighbour("SeaFavourService")
	if not favour or not favour.pass then
		return
	end
	for _, site in Sites.Sites do
		if site.guard then
			local left = favour.pass(player, site.guard)
			if type(left) == "number" and left > 0 then
				player:SetAttribute("DivePass_" .. site.guard, SeaClock.now() + left)
			end
		end
	end
end

local function follow(player: Player): Diver?
	local char = player.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not human or not root or human.Health <= 0 then
		divers[player] = nil
		return nil
	end
	local d = divers[player]
	if d and d.char == char then
		return d
	end
	local c = host and host.current(player)
	if not c then
		return nil
	end
	local vigor = c.attributes and tonumber(c.attributes.Vigor) or 0
	local made: Diver = {
		char = char, root = root :: BasePart, human = human, rules = Rules.new(vigor),
		env = { under = false, wet = false, depth = 0, effort = 0, region = "", night = false, byShip = false, kit = Rules.kit(function() return false end), breath = 1, cold = 1, press = 1, extra = 0 },
		pool = false, under = false, wet = false, depth = 0, region = "", stone = false, lamp = 0, taken = 0, dry = 0, packAt = 0, tellAt = 0, lureAt = 0, leapt = -math.huge,
		last = (root :: BasePart).Position, tokens = NET.Burst, holding = {}, heed = 0,
	}
	made.rules.hardy = char:GetAttribute("ColdMul") -- [ElysiumCards]
	made.rules.lungs = char:GetAttribute("LungsMul") -- [ElysiumAbilities]
	made.rules.still = SAILING.still(player) -- [ElysiumJobPerks]
	made.rules.breath = Rules.full(made.rules)
	divers[player] = made
	readPasses(player)
	return made
end

local function lookInPack(player: Player, d: Diver)
	local c = host and host.current(player)
	if not c or not host then
		return
	end
	local has: { [string]: boolean } = {}
	for _, list in { c.inv.bag, c.inv.bar } do
		for _, slot in list do
			if slot then
				has[slot.id] = true
			end
		end
	end
	d.env.kit = Rules.kit(function(id) return has[id] == true end)
	local gives = boons(player)
	d.env.breath, d.env.cold, d.env.press = gives.breath or 1, gives.cold or 1, (gives.press or 1) * (SAILING.depth(player) or 1) -- [ElysiumJobPerks]
	d.rules.still = SAILING.still(player)
	SAILING.atSea(player, d.root.Position.X, d.root.Position.Z)
	local load, capacity = host.carry(c)
	local share = math.floor(load / math.max(capacity, 1) * 20 + 0.5) / 20
	if d.char:GetAttribute("CarryShare") ~= share then
		d.char:SetAttribute("CarryShare", share)
	end
end

local function extra(d: Diver): number
	return math.max(0, d.taken - Config.Given.Finds)
end

local function tell(player: Player, d: Diver)
	d.tellAt = os.clock() + NET.Tell
	if remote then
		d.rules.hardy = d.char:GetAttribute("ColdMul") -- [ElysiumCards]
		local s = d.rules
		s.lungs = d.char:GetAttribute("LungsMul") -- [ElysiumAbilities]
		remote:FireClient(player, "state", {
			lungs = s.lungs, still = s.still,
			hardy = s.hardy, -- [ElysiumCards]
			breath = s.breath, cold = s.cold, greased = s.greased, wort = s.wort, vigor = s.vigor,
			kit = d.env.kit, boons = { d.env.breath, d.env.cold, d.env.press }, taken = d.taken, byShip = d.env.byShip, heed = d.heed,
		})
	end
end

local function attribute(char: Model, name: string, value: any)
	if char:GetAttribute(name) ~= value then
		char:SetAttribute(name, value)
	end
end

local function leaveWater(d: Diver)
	attribute(d.char, "SeaSwim", nil)
	attribute(d.char, "SeaDive", nil)
	attribute(d.char, "Swim", nil)
	d.stone = false
	attribute(d.char, "DiveStone", nil)
end

local function lampOf(d: Diver, now: number)
	if d.lamp > 0 and now >= d.lamp then
		d.lamp = 0
		attribute(d.char, "DiveLamp", nil)
	end
	-- what lives in the deep sees a red light from far off
	if d.lamp > 0 and d.under and not d.pool and d.depth > Config.Bands[2].from and now >= d.lureAt then
		d.lureAt = now + 10
		local beasts = neighbour("LeviathanService")
		if beasts and beasts.lure then
			beasts.lure(d.root.Position.X, d.root.Position.Z, 12, Config.Lamp.Seen)
		end
	end
end

local function swim(player: Player, dt: number, now: number)
	local d = follow(player)
	if not d then
		return
	end
	d.tokens = math.min(NET.Burst, d.tokens + NET.PerSecond * dt)
	local p = d.root.Position
	local moved = (p - d.last).Magnitude / dt
	if math.max(d.root.AssemblyLinearVelocity.Y, (p.Y - d.last.Y) / dt) > NET.LeapSpeed then
		d.leapt = now -- a leap is shorter than two looks here, so the way it climbed counts too
	end
	d.last = p
	local surface = -math.huge
	Sea.into(player, p)
	local pool = Sea.pool() -- [ElysiumMines]
	local below = Sea.below() ~= nil -- [ElysiumBelow]
	d.pool = pool ~= nil or below
	if pool and not d.human.Sit then
		surface = pool
	elseif not d.human.Sit and p.Y < SeaConfig.Look.Reach and Sea.covers(p.X, p.Z) then -- [ElysiumBelow] false in a dry mine
		surface = Sea.height(p.X, p.Z, now)
	end
	local feet = p.Y - d.root.Size.Y / 2 - d.human.HipHeight
	local deep = surface - feet
	-- lying in the water the feet are not under the middle: the depth of the middle counts once afloat
	local afloat = deep > MOVE.Enter
	if d.wet or not afloat and p.Y < surface + 0.5 then -- whoever dropped in upright rides at the surface before the next look, and is never seen this deep
		rays.FilterDescendantsInstances = { d.char }
		local ground = workspace:Raycast(p, Vector3.new(0, -9, 0), rays)
		local floor = math.max(floorAt(p.X, p.Z), if ground then ground.Position.Y else -math.huge)
		afloat = p.Y < surface + 3 and surface - floor > (if d.wet then MOVE.Leave else MOVE.Enter)
	end
	local ships = neighbour("ShipService")
	if afloat and ships and ships.riderAt(player) then
		afloat = false
	end
	-- wading: the deeper, the slower (CombatServer reads WadeMul); in steps, so that a wave does not send a word every look
	local cost = ReplicatedStorage:GetAttribute("WadeSlow")
	local edge = neighbourShared("WaterEdge") -- comes with the movement installer
	local left = if edge and not afloat and not d.human.Sit and feet < surface and not (ships and ships.riderAt(player)) then edge.wade(deep, if type(cost) == "number" then cost else nil).slow else 1
	attribute(d.char, "WadeMul", if left < 0.975 then math.round(left * 20) / 20 else nil)

	local s, env = d.rules, d.env
	if not afloat then
		if d.wet then
			d.wet, d.under = false, false
			leaveWater(d)
			tell(player, d)
		end
		d.dry += dt
		if d.dry > NET.Ashore then
			d.taken = 0
		end
		if s.cold > 0 or s.breath < Rules.full(s) then
			env.under, env.wet, env.depth, env.byShip = false, false, 0, false
			Rules.step(s, env, dt)
			if os.clock() >= d.tellAt then
				tell(player, d)
			end
		end
		lampOf(d, now)
		return
	end

	if not d.wet then
		d.wet, d.packAt = true, 0
		attribute(d.char, "SeaDive", if now - d.leapt < NET.Leapt then true else nil) -- first, so that a crew hears of a dive and not of a man overboard
		attribute(d.char, "SeaSwim", true)
		attribute(d.char, "Sprinting", false)
	end
	d.dry = 0
	if os.clock() >= d.packAt then
		d.packAt = os.clock() + NET.Pack
		lookInPack(player, d)
	end
	local mouth = p + d.root.CFrame.UpVector * MOVE.Head
	local site = if d.pool then nil else Sites.near(p.X, p.Z, 0) -- a mine may lie under a sunken place
	d.under = mouth.Y < surface - MOVE.Gulp and not (site and Sites.air(site, mouth.X, mouth.Y, mouth.Z))
	d.depth = math.max(0, Sea.level(p.X, p.Z, now) - p.Y)
	d.region = Sea.region(p.X, p.Z)
	env.under, env.wet, env.depth, env.region = d.under, true, d.depth, d.region
	env.night, env.extra = isNight() and not below, extra(d)
	env.byShip = not d.under and ships ~= nil and #ships.near(p.X, p.Z, NET.NearShip, p.Y) > 0
	env.effort = if moved > (MOVE.Under + MOVE.Strong) / 2 and not d.stone then 2 elseif moved > 4 then 1 else 0
	attribute(d.char, "Swim", if d.under then "under" else "top")
	if d.stone and (d.depth < 3 and not d.under or p.Y - floorAt(p.X, p.Z) < 4) then
		d.stone = false -- it stays on the floor
		attribute(d.char, "DiveStone", nil)
	end
	local harm = Rules.step(s, env, dt)
	if harm > 0 and os.clock() > (d.spared or 0) then
		d.human.Health -= harm * d.human.MaxHealth
	end
	lampOf(d, now)
	if os.clock() >= d.tellAt then
		tell(player, d)
	end
end

---------------------------------------------------------------------- finds, and who keeps them

-- Is she still there for them? Not for a crew she let go, and for nobody once she is slain.
local function held(player: Player?, site: any): boolean
	if not site.guard then
		return false
	end
	local now = SeaClock.now()
	local all, mine = ReplicatedStorage:GetAttribute("DiveOpen_" .. site.guard), player and player:GetAttribute("DivePass_" .. site.guard)
	return not (type(all) == "number" and all > now) and not (type(mine) == "number" and mine > now)
end

local function siteOf(kindId: string): any
	for _, site in Sites.Sites do
		if site.guard and site.guard:lower() == tostring(kindId):lower() then
			return site
		end
	end
	return nil
end

local function letPass(player: Player, kindId: string, seconds: number)
	local favour = neighbour("SeaFavourService")
	if favour and favour.pass then
		favour.pass(player, kindId, seconds) -- kept with the character
	end
	player:SetAttribute("DivePass_" .. kindId, SeaClock.now() + seconds)
end

-- She circles her place while nothing hunts her (the leviathans draw that); gone while it stands open.
local function circle(site: any, on: boolean)
	local beasts = neighbour("LeviathanService")
	if beasts and beasts.guard then
		if on then
			beasts.guard(site.guard, site.x, site.z, site.radius)
		else
			beasts.guard(site.guard)
		end
	end
end

local function onSlain(record: any)
	local site = siteOf(record.kind)
	if site then
		ReplicatedStorage:SetAttribute("DiveOpen_" .. site.guard, SeaClock.now() + Config.Guard.Open)
		circle(site, false)
		task.delay(Config.Guard.Open, function()
			if held(nil, site) then -- not slain a second time meanwhile
				circle(site, true)
			end
		end)
		for _, player in Players:GetPlayers() do
			say(player, ("%s is dead. Nothing listens at %s any more."):format(record.kind, site.name))
		end
	end
end

local function onEnded(kindId: string, how: string, player: Player?, _: number?, _: number?, aboard: { Player }?)
	local site = siteOf(kindId)
	if how ~= "letgo" or not site then
		return
	end
	local crew = aboard or {}
	if player and not table.find(crew, player) then
		crew = table.clone(crew)
		table.insert(crew, player)
	end
	for _, who in crew do
		letPass(who, site.guard, Config.Guard.Pass)
		say(who, ("%s lets you be at %s."):format(kindId, site.name))
	end
end

-- She hears whoever swims, takes and carries a light in her place, and forgets whoever lies still. When she has heard enough she comes: a warning, a spot she has chosen, the blow.
local function listen(player: Player, d: Diver, dt: number, now: number)
	local p = d.root.Position
	local site = d.wet and not d.pool and Sites.near(p.X, p.Z, 0) or nil
	local beasts = neighbour("LeviathanService")
	local there = site ~= nil and site.guard ~= nil and beasts ~= nil and Sites.inside(site, p.X, p.Z) and held(player, site) and os.clock() > (d.spared or 0)
	local mouth = p + d.root.CFrame.UpVector * MOVE.Head
	local safe = site ~= nil and Sites.air(site, mouth.X, mouth.Y, mouth.Z)
	local full = d.heed >= 1 -- a find just taken may have been the last straw
	d.heed = Rules.heard(d.heed, there, safe, d.env.effort, d.lamp > 0, dt)
	local b = d.blow
	if not b then
		if there and not safe and (full or d.heed >= 1) then
			d.blow = { at = now + GUARD.Warns, site = site }
			if remote then
				remote:FireClient(player, "comes", (site :: any).guard, GUARD.Warns)
			end
			if beasts.strike then -- the leviathans draw her on her way
				beasts.strike((site :: any).guard, p, now + GUARD.Warns)
			end
		end
		return
	end
	if not b.spot and now >= b.at - GUARD.Aims then
		b.spot = p
	end
	if now < b.at then
		return
	end
	d.blow, d.heed = nil, GUARD.After
	local spot = b.spot or p
	for who, o in divers do
		local at = o.root.Position
		local head = at + o.root.CFrame.UpVector * MOVE.Head
		if o.wet and (at - spot).Magnitude < GUARD.Wide and os.clock() > (o.spared or 0) and held(who, b.site) and not Sites.air(b.site, head.X, head.Y, head.Z) then
			o.human.Health -= GUARD.Bite * o.human.MaxHealth
			Rules.struck(o.rules)
			tell(who, o)
			if remote then
				remote:FireClient(who, "thrown", b.site.x, b.site.z)
			end
		end
	end
end

local LOOKS: { [string]: { { any } } } = {
	-- size, offset, colour key, shape; the first carries the prompt. Meshes of the same name in ReplicatedStorage.DiveMeshes replace them.
	amphorae = { { Vector3.new(3.4, 1.5, 1.5), Vector3.new(0, 0.6, 0), "Clay", "Cylinder" }, { Vector3.new(3, 1.3, 1.3), Vector3.new(0.6, 0.5, 1.7), "Clay", "Cylinder" } },
	iron = { { Vector3.new(3.2, 0.5, 0.5), Vector3.new(0, 0.3, 0), "Rust", "Block" }, { Vector3.new(0.5, 0.5, 2.4), Vector3.new(0.6, 0.6, 0.4), "Rust", "Block" } },
	oak = { { Vector3.new(6, 0.8, 1), Vector3.new(0, 0.4, 0), "Oak", "Block" }, { Vector3.new(4.5, 0.7, 0.9), Vector3.new(0.4, 0.9, 0.9), "Oak", "Block" } },
	copper = { { Vector3.new(2.6, 0.2, 2), Vector3.new(0, 0.3, 0), "Copper", "Block" }, { Vector3.new(2.2, 0.2, 1.8), Vector3.new(0.5, 0.6, 0.3), "Copper", "Block" } },
	cask = { { Vector3.new(2.8, 2.1, 2.1), Vector3.new(0, 0.8, 0), "Oak", "Cylinder" } },
	bell = { { Vector3.new(1.9, 1.9, 1.9), Vector3.new(0, 1, 0), "Bronze", "Ball" } },
	chest = { { Vector3.new(3.4, 1.8, 2.1), Vector3.new(0, 0.7, 0), "Oak", "Block" }, { Vector3.new(0.4, 1.9, 2.2), Vector3.new(0.9, 0.7, 0), "Rust", "Block" } },
	silver = { { Vector3.new(1.4, 0.3, 1.2), Vector3.new(0, 0.2, 0), "Silver", "Block" } },
	red = { { Vector3.new(0.5, 3, 0.5), Vector3.new(0, 1.4, 0), "Red", "Block" }, { Vector3.new(0.4, 2.2, 0.4), Vector3.new(0.8, 1.1, 0.2), "Red", "Block" }, { Vector3.new(0.4, 1.8, 0.4), Vector3.new(-0.7, 0.9, 0.4), "Red", "Block" } },
	clam = { { Vector3.new(4, 1.2, 3), Vector3.new(0, 0.5, 0), "Shell", "Block" }, { Vector3.new(4, 0.9, 3), Vector3.new(0, 1.6, -0.7), "Shell", "Block" } },
	dark_clam = { { Vector3.new(4.6, 1.4, 3.4), Vector3.new(0, 0.6, 0), "DarkShell", "Block" }, { Vector3.new(4.6, 1, 3.4), Vector3.new(0, 1.8, -0.7), "DarkShell", "Block" } },
	glass = { { Vector3.new(0.5, 3.6, 0.5), Vector3.new(0, 1.6, 0), "Glass", "Block" }, { Vector3.new(0.4, 2.2, 0.4), Vector3.new(0.6, 1, 0.3), "Glass", "Block" } },
	toll = { { Vector3.new(2.4, 0.5, 2.4), Vector3.new(0, 0.2, 0), "Silver", "Block" } },
	idol = { { Vector3.new(1, 2.6, 0.9), Vector3.new(0, 1.3, 0), "Lapis", "Block" } },
	hoard = { { Vector3.new(4.4, 1.6, 3.6), Vector3.new(0, 0.5, 0), "Silver", "Block" }, { Vector3.new(3, 1.7, 2), Vector3.new(0.8, 1, -0.6), "Oak", "Block" } },
	name = { { Vector3.new(0.7, 0.15, 1.1), Vector3.new(0, 0.15, 0), "Bone", "Block" } },
}

local function plain(size: Vector3, at: CFrame, color: Color3, shape: string, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, at, color, Enum.Material.Slate
	p.Shape = (Enum.PartType :: any)[shape]
	p.Parent = parent
	return p
end

local function look(kindId: string, at: CFrame): Model
	local meshes = ReplicatedStorage:FindFirstChild("DiveMeshes")
	local made = meshes and meshes:FindFirstChild(kindId)
	if made and made:IsA("Model") and made.PrimaryPart then
		local copy = made:Clone()
		copy:PivotTo(at)
		return copy
	end
	local model = Instance.new("Model")
	for i, spec in LOOKS[kindId] do
		local p = plain(spec[1], at * CFrame.new(spec[2]), Theme.Dive.Finds[spec[3]], spec[4], model)
		if i == 1 then
			model.PrimaryPart = p
		end
	end
	return model
end

-- true when at least one thing went into the pack
local function hand(player: Player, items: { { any } }, all: boolean?): boolean
	local took = false
	for _, item in items do
		if all or rng:NextNumber() <= (item[4] or 1) then
			local count = rng:NextInteger(item[2], item[3])
			if count > 0 then
				local left = hook("GiveItem", player, item[1], count)
				took = took or (type(left) == "number" and left < count)
			end
		end
	end
	return took
end

local function take(player: Player, a: Awake, index: number, kindId: string)
	local d, model = divers[player], a.finds[index]
	if not d or not model or d.human.Health <= 0 then
		return
	end
	local kind = Sites.Kinds[kindId]
	if (d.root.Position - model:GetPivot().Position).Magnitude > Config.Finds.Reach + Config.Finds.Slack then
		return
	end
	local need = kind.hold * (if kind.sealed then d.env.kit.pry else 1)
	local began = d.holding[model]
	d.holding[model] = nil
	if not began or os.clock() - began < need * 0.8 - 0.1 then
		return
	end
	a.finds[index] = nil -- claimed before anything can yield: nobody gets it twice
	-- [ElysiumJobPerks] Lift Bag: what is heavy goes up by itself, the rest into the pack
	local sent = #lifts < LIFT.Most and d.under and SAILING.bag(player, kind, d.char:GetAttribute("CarryShare"))
	if sent then
		for _, item in kind.items do
			if rng:NextNumber() <= (item[4] or 1) then
				local count = rng:NextInteger(item[2], item[3])
				if count > 0 and Items.Finds[item[1]] and #lifts < LIFT.Most then
					raise(d, item[1], count)
				elseif count > 0 then
					hand(player, { { item[1], count, count, 1 } })
				end
			end
		end
	end
	local pearls = SAILING.pearls(player, kindId)
	if not sent and not hand(player, kind.items) then
		a.finds[index] = model
		say(player, "Your pack is full. A lift bladder would take something up.")
		return
	end
	if pearls then hand(player, pearls) end
	SAILING.found(player, a.site) -- [ElysiumJobPerks]
	model:Destroy()
	spent[a.site.id .. ":" .. index] = Config.Finds.Tides
	if a.site.guard and held(player, a.site) then
		d.heed = math.min(1, d.heed + (if kindId == "hoard" then GUARD.Hoard else GUARD.Take))
	end
	if kind.robbed then
		deed(player, "offering_robbed")
		say(player, "The water goes still.")
	end
	if not kind.given then
		d.taken += 1
		if extra(d) == 1 then
			say(player, "More than is given. The sea has begun to count.")
		end
	end
	tell(player, d)
end

local function lay(a: Awake, index: number, find: any)
	local site = a.site
	local x, z = Sites.place(site, find.x, find.z)
	local at = CFrame.new(x, baseOf(site, x, z) + find.y, z) * CFrame.Angles(0.08, site.yaw + index * 2.1, 0.12)
	local model = look(find.kind, at)
	local kind = Sites.Kinds[find.kind]
	model.Name = kind.name
	model:SetAttribute("DiveFind", find.kind)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = if kind.sealed then "Pry loose" elseif kind.robbed then "Take what was given" else "Take"
	prompt.ObjectText = kind.name
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = kind.hold, Config.Finds.Reach, false
	prompt.Parent = model.PrimaryPart
	prompt.PromptButtonHoldBegan:Connect(function(player) -- both go with the model
		local d = divers[player]
		if d then
			d.holding[model] = os.clock()
		end
	end)
	prompt.Triggered:Connect(function(player)
		take(player, a, index, find.kind)
	end)
	a.finds[index] = model
	model.Parent = folder
end

---------------------------------------------------------------------- eels

local function lampAt(hole: Vector3): boolean
	for _, d in divers do
		if d.lamp > 0 and (d.root.Position - hole).Magnitude < EEL.Sees then
			return true
		end
	end
	return false
end

local function eelStep(a: Awake, eel: Eel, now: number)
	local hole = Vector3.new(eel.x, eel.y, eel.z)
	if eel.at > 0 then
		if now < eel.at then -- at = the moment its mouth arrives
			return
		end
		eel.at = 0
		eel.ready = now + EEL.Again
		if lampAt(hole) then
			return -- the light drove it in while it still warned
		end
		-- whoever is on the line of its strike when the mouth arrives
		for player, d in divers do
			local to = d.root.Position - hole
			local along = math.clamp(to:Dot(eel.aim), 0, eel.reach + 1)
			if d.wet and (to - eel.aim * along).Magnitude < EEL.Wide then
				d.human.Health -= EEL.Bite * d.human.MaxHealth
				Limbs.hit(d.char, nil, { Damage = EEL.Bite * 100, Wound = "bite" }) -- [ElysiumLimbWounds] the teeth show, nothing more
				Rules.struck(d.rules)
				tell(player, d)
				if remote then
					remote:FireClient(player, "bite", eel.x, eel.y, eel.z)
				end
			end
		end
		return
	end
	if now < eel.ready then
		return
	end
	if lampAt(hole) then
		return
	end
	for _, d in divers do
		local to = d.root.Position - hole
		local far = to.Magnitude
		if d.wet and far < EEL.Sees and far > 0.5 then
			eel.at, eel.aim, eel.reach = now + EEL.Shows + EEL.Arrives, to.Unit, math.clamp(far, EEL.Least, EEL.Reach)
			eel.part:SetAttribute("Aim", eel.aim)
			eel.part:SetAttribute("Reach", eel.reach)
			eel.part:SetAttribute("Warned", now) -- clients draw warning, strike and sliding back from this moment
			return
		end
	end
end

local function burrow(a: Awake, x: number, z: number, out: Vector3, up: number)
	local y = baseOf(a.site, x, z) + up
	local part = plain(Vector3.one, CFrame.new(x, y, z), Theme.Dive.Finds.DarkShell, "Block", folder)
	part.Name, part.Transparency = "DiveEel", 1
	table.insert(a.eels, { x = x, y = y, z = z, part = part, at = 0, ready = 0, aim = out, reach = EEL.Least })
end

local function wake(site: any): Awake
	local a: Awake = { site = site, seen = os.clock(), finds = {}, eels = {} }
	awake[site.id] = a
	for index, find in site.finds do
		if not spent[site.id .. ":" .. index] then
			lay(a, index, find)
		end
	end
	for _, spot in site.eels do
		local x, z = Sites.place(site, spot.x, spot.z)
		burrow(a, x, z, CFrame.Angles(0, site.yaw + spot.yaw, 0).LookVector, spot.y)
	end
	return a
end

local function sleep(a: Awake)
	awake[a.site.id] = nil
	for _, model in a.finds do
		model:Destroy()
	end
	for _, eel in a.eels do
		eel.part:Destroy()
	end
end

-- The sea animals of the sunken places strike by the clock. Whoever is where the limb goes in that moment is struck, once a blow.
local struck: { [string]: { [Player]: boolean } } = {}
local looked: number? -- when blows were last looked at
local function blows(now: number)
	local before = math.max(looked or now, now - 1)
	looked = now
	if not Places.on() or now <= before then
		return
	end
	local near: { [any]: { Player } } = {}
	for player, d in divers do
		local p = d.root.Position
		local place = d.wet and not d.pool and d.human.Health > 0 and Places.near(p.X, p.Z, 0)
		if place then
			near[place] = near[place] or {}
			table.insert(near[place], player)
		end
	end
	for place, who in near do
		for i, data in place.animals do
			local bodies = {}
			for n, player in who do
				local root = (divers[player] :: any).root
				bodies[n] = { at = root.Position, up = root.CFrame.UpVector }
			end
			local touched = Blows.touch(place, i, before, now, bodies)
			local key = place.id .. i
			if not touched then
				struck[key] = nil
				continue
			end
			local once = struck[key] or {}
			struck[key] = once
			for _, n in touched do
				local player = who[n]
				local d = divers[player]
				if d and not once[player] then
					once[player] = true
					local hit = Blows.Kinds[data.kind]
					d.human.Health -= hit.harm * d.human.MaxHealth
					Limbs.hit(d.char, nil, { Damage = hit.harm * 100, Wound = hit.wound })
					Rules.struck(d.rules)
					tell(player, d)
					if remote then
						local p = d.root.Position
						remote:FireClient(player, "bite", p.X, p.Y, p.Z)
					end
				end
			end
		end
	end
end

local function sites(now: number)
	for _, d in divers do
		if d.wet or d.root.Position.Y < SeaConfig.Look.Reach then
			local site = Sites.near(d.root.Position.X, d.root.Position.Z, Config.Awake.Reach)
			if site then
				(awake[site.id] or wake(site)).seen = os.clock()
			end
		end
	end
	for _, a in awake do
		if os.clock() - a.seen > Config.Awake.Quiet then
			sleep(a)
		else
			for _, eel in a.eels do
				eelStep(a, eel, now)
			end
		end
	end
end

-- The tide lays new things where the old ones were taken, never before somebody's eyes.
local function turn(state: string)
	if state ~= "low" then
		return
	end
	for key, left in spent do
		if left > 1 then
			spent[key] = left - 1
		elseif not awake[key:match("^[^:]+") :: string] then
			spent[key] = nil
		end
	end
end

---------------------------------------------------------------------- lift bladders

local function liftY(l: Lift, now: number): number
	return math.min(Sea.height(l.x, l.z, now), l.y0 + (now - l.t0) * LIFT.Rise)
end

local function endLift(l: Lift)
	local i = table.find(lifts, l)
	if i then
		table.remove(lifts, i)
	end
	l.part:Destroy()
end

-- [ElysiumJobPerks] ties a bladder to something and lets go
function raise(d: Diver, id: string, count: number)
	local p, now = d.root.Position, SeaClock.now()
	local part = plain(Vector3.new(2.4, 2.4, 2.4), CFrame.new(p), Theme.Dive.Bladder, "Ball", folder)
	part.Name = "DiveLift"
	local l: Lift = { part = part, x = p.X, z = p.Z, y0 = p.Y, t0 = now, id = id, count = count }
	part:SetAttribute("Y0", p.Y)
	part:SetAttribute("T0", now)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Take", ("%s x%d"):format(Items.Items[id].name, count)
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = Config.Finds.Hold, LIFT.Reach, false
	prompt.Parent = part
	prompt.Triggered:Connect(function(who) -- goes with the part
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if l.count <= 0 or not root or ((root :: BasePart).Position - part.Position).Magnitude > LIFT.Reach + 8 then
			return
		end
		local had = l.count
		l.count = 0
		local left = hook("GiveItem", who, id, had)
		l.count = if type(left) == "number" then left else had
		if l.count <= 0 then
			endLift(l)
		end
	end)
	table.insert(lifts, l)
end

local function liftUp(player: Player, d: Diver): (boolean, string?)
	local c = host and host.current(player)
	if not c or not d.under then
		return false, "It needs water to rise through."
	end
	if #lifts >= LIFT.Most then
		return false, "The sea carries enough already."
	end
	local best, worth = nil, 0
	for _, slot in c.inv.bag do
		if slot and Items.Finds[slot.id] then
			local v = (Items.Items[slot.id].weight or 0) * slot.count
			if v > worth then
				best, worth = slot, v
			end
		end
	end
	if not best then
		return false, "You carry nothing the sea gave you."
	end
	local id, count = best.id, best.count
	count = hook("TakeItem", player, id, count) or 0
	if count <= 0 then
		return false, "You carry nothing the sea gave you."
	end
	raise(d, id, count)
	return true, nil
end

local function liftsStep(now: number)
	for i = #lifts, 1, -1 do
		local l = lifts[i]
		if now - l.t0 > LIFT.Stays then
			endLift(l)
		else
			l.part.CFrame = CFrame.new(l.x, liftY(l, now), l.z)
		end
	end
end

---------------------------------------------------------------------- the diver's kit

type Use = (Player, Diver) -> (boolean, string?) -- true = one is used up
local USES: { [string]: Use } = {}

function USES.DivingStone(_, d)
	if not d.wet or d.depth > Config.Bands[2].from then
		return false, "Take it in your arms at the surface."
	end
	d.stone = true
	attribute(d.char, "DiveStone", true)
	return true, nil
end

function USES.DiversLamp(player, d)
	if d.lamp > 0 then
		d.lamp = 0
		attribute(d.char, "DiveLamp", nil)
		return false, "You close the lamp. The rest of the oil is lost."
	end
	if (hook("TakeItem", player, "WhaleOil", 1) or 0) < 1 then
		return false, "The lamp is dry. It burns dwarf whale oil."
	end
	d.lamp = SeaClock.now() + Config.Lamp.Oil
	attribute(d.char, "DiveLamp", d.lamp)
	return false, nil
end

function USES.GooseGrease(_, d)
	d.rules.greased = Config.Use.GooseGrease.seconds
	return true, "You smell like a holiday."
end

function USES.Lungwort(_, d)
	d.rules.wort = Config.Use.Lungwort.seconds
	return true, nil
end

function USES.AirBladder(_, d)
	if not d.under then
		return false, "Keep it for when you need it."
	end
	d.rules.breath = math.min(Rules.full(d.rules), d.rules.breath + Config.Use.AirBladder.gives)
	return true, nil
end

function USES.LiftBladder(player, d)
	return liftUp(player, d)
end

function USES.Name(player, d)
	local p = d.root.Position
	if d.pool or not Sea.covers(p.X, p.Z) or Sea.depth(p.X, p.Z, SeaClock.now()) < Config.Names.Depth then
		return false, "Not here. Deep water, and the proper words."
	end
	local got = deed(player, "name_returned")
	return true, if got > 0 then "I return your dead to your waters. The water takes the name, gently." else "The water takes the name. She has heard you enough for now."
end

function Service.handles(def: any): boolean
	return type(def) == "table" and type(def.dive) == "string"
end

function Service.use(player: Player, list: any, index: number)
	local d, slot = follow(player), list[index]
	local def = slot and Items.Items[slot.id]
	if not d or not def then
		return
	end
	local id = slot.id
	if def.dive == "Open" then
		if d.wet then
			say(player, "Open it on dry ground.")
		elseif (hook("TakeItem", player, id, 1) or 0) == 1 and not hand(player, Items.Opens[id], true) then
			say(player, if id == "DrownedAmphora" then "Sea water, and one disappointed crab." else "Your pack is full.")
			if id == "SealedCask" then
				hook("GiveItem", player, id, 1)
			end
		end
		return
	end
	local used, why = USES[def.dive](player, d)
	if used then
		hook("TakeItem", player, id, 1)
	end
	if why then
		say(player, why)
	end
	tell(player, d)
end

---------------------------------------------------------------------- what a client may ask

local ASKS: { [string]: (Player, Diver) -> () } = {}

function ASKS.kick(player, d)
	if d.under and not Rules.kick(d.rules) then
		tell(player, d)
	end
end

function ASKS.tumble(player, d)
	local p = d.root.Position
	if d.wet and Sea.height(p.X, p.Z, SeaClock.now()) - Sea.level(p.X, p.Z, SeaClock.now()) > Config.Wave.Height * 0.5 then
		Rules.tumbled(d.rules)
		tell(player, d)
	end
end

function ASKS.stone(_, d) -- let go of it
	d.stone = false
	attribute(d.char, "DiveStone", nil)
end

function ASKS.filmed(_, d)
	d.spared = nil
end
function ASKS.board(player, d)
	local ships = neighbour("ShipService")
	if not ships or not ships.board then
		return
	end
	local p = d.root.Position
	local best, near = nil, 90
	for _, s in ships.near(p.X, p.Z, 160, p.Y) do
		local _, _, z = ships.toShip(s.id, p.X, p.Y, p.Z)
		local x = ships.toShip(s.id, p.X, p.Y, p.Z)
		local far = math.abs(x) + math.abs(z) * 0.2
		if far < near then
			best, near = { id = s.id, side = if x < 0 then -1 else 1 }, far
		end
	end
	if best then
		local ok, why = ships.board(player, best.id, best.side)
		if not ok then
			say(player, if why == "too fast" then "She is moving too fast to catch." else "Swim closer to her side.")
		end
	end
end

local function asked(player: Player, what: unknown)
	local d = divers[player]
	local fn = type(what) == "string" and ASKS[what :: string]
	if d and fn and d.tokens >= 1 then
		d.tokens -= 1
		fn(player, d)
	end
end

---------------------------------------------------------------------- others

function Service.state(player: Player): Diver?
	return divers[player]
end

-- Where a drowned pack comes to rest (LootService finds no floor under open water).
function Service.sink(position: Vector3): Vector3
	Sea.into(nil, position)
	local open = Sea.covers(position.X, position.Z)
	local floor = if open then floorAt(position.X, position.Z) else 0
	Sea.into()
	if not open then
		return position
	end
	local y = math.max(floor + 1, position.Y - Config.Loot.Sinks)
	return Vector3.new(position.X, math.min(y, position.Y), position.Z)
end

local ADMIN: { [string]: (Player, Diver, any) -> string } = {}
function ADMIN.site(_, d, id)
	local site = Sites.ById[id]
	if not site then
		return "No such place."
	end
	d.char:PivotTo(CFrame.new(site.x, Sea.height(site.x, site.z, SeaClock.now()) - 1, site.z))
	return site.name .. " lies below you."
end
function ADMIN.floor(_, d, id)
	local site = Sites.ById[id]
	if not site then
		return "No such place."
	end
	local x, z = Sites.place(site, 0, site.radius * 0.5)
	d.char:PivotTo(CFrame.new(x, site.floor + 10, z))
	d.rules.breath = Rules.full(d.rules)
	d.tellAt = 0
	return if -site.floor > Rules.limit(d.env.kit, d.env.press) + Config.Pressure.Breath then ("%s is %d studs down. Bare lungs last seconds here: take the Diver's kit first."):format(site.name, -site.floor) else "You stand before " .. site.name .. "."
end
function ADMIN.finds()
	table.clear(spent)
	for _, a in awake do
		sleep(a)
	end
	return "Every find lies in its place again."
end
function ADMIN.find(_, d, kindId)
	if not Sites.Kinds[kindId] then
		return "No such find."
	end
	local a: Awake = awake.admin or { site = { id = "admin", yaw = 0 }, seen = 0, finds = {}, eels = {} }
	awake.admin = a
	a.seen = os.clock() + 600
	local p = d.root.Position + d.root.CFrame.LookVector * 7
	local index = #a.finds + 1
	lay({ site = { id = "admin", x = p.X, z = p.Z, yaw = 0 }, seen = 0, finds = a.finds, eels = {} }, index, { kind = kindId, x = 0, y = p.Y - floorAt(p.X, p.Z) - 2, z = 0 })
	return Sites.Kinds[kindId].name .. " lies ahead of you."
end
function ADMIN.eel(_, d)
	local a: Awake = awake.admin or { site = { id = "admin", yaw = 0 }, seen = 0, finds = {}, eels = {} }
	awake.admin = a
	a.seen = os.clock() + 600
	local p = d.root.Position + d.root.CFrame.LookVector * 11
	burrow(a, p.X, p.Z, -d.root.CFrame.LookVector, 0.2)
	return "An eel has its burrow ahead of you."
end
function ADMIN.life(_, d)
	ReplicatedStorage:SetAttribute("DiveLifeAt", d.root.Position + d.root.CFrame.LookVector * 26)
	return "A school and three jellyfish live ahead of you."
end
function ADMIN.beast(_, d, kind)
	if type(kind) ~= "string" or not Config.Beasts.Kinds[kind] then
		return "No such animal."
	end
	ReplicatedStorage:SetAttribute("DiveBeast", kind)
	ReplicatedStorage:SetAttribute("DiveBeastAt", d.root.Position + d.root.CFrame.LookVector * 30)
	return "It goes round ahead of you, if its model is in the game."
end
function ADMIN.place(_, d, id)
	local place = Places.ById[id]
	if not place then
		return "No such place."
	end
	d.char:PivotTo(CFrame.new(place.cf * (place.film.swim + Vector3.new(0, 6, 0))))
	d.rules.breath = Rules.full(d.rules)
	d.tellAt = 0
	return if Places.on() then ("%s, %d studs down."):format(place.name, -place.y) else place.name .. ": its model is not in the game yet."
end
local calls = 0
function ADMIN.sea(_, d, region)
	local half = Config.Floor.Lot
	for _ = 1, 4000 do -- any spot of that sea with water to dive in; no list, no favourites
		local x, z = (math.random() * 2 - 1) * half[1], (math.random() * 2 - 1) * half[2]
		if Sea.covers(x, z) and Sea.region(x, z) == region and not Sites.kept(x, z, 12) then
			local floor = Sites.floor(x, z, Sea.bed(x, z))
			if floor < -40 then
				d.char:PivotTo(CFrame.new(x, floor + 12, z))
				d.rules.breath = Rules.full(d.rules)
				d.tellAt = 0
				local name = region
				for _, r in SeaConfig.Regions do
					name = if r.id == region then r.name else name
				end
				return ("%s, a spot by lot: %d, %d. %d studs down."):format(name, x, z, -floor)
			end
		end
	end
	return "No such sea."
end
function ADMIN.piece(_, d, kind)
	if type(kind) ~= "string" or not Ground.Wide[kind] then
		return "No such piece."
	end
	calls += 1
	ReplicatedStorage:SetAttribute("DiveSeaPieceAt", d.root.Position + d.root.CFrame.LookVector * (Ground.Wide[kind] + 12))
	ReplicatedStorage:SetAttribute("DiveSeaPiece", kind .. ":" .. calls)
	return "It stands on the ground ahead of you, if its model is in the game."
end
function ADMIN.animal(_, d, kind)
	if type(kind) ~= "string" or not Moves[kind] then
		return "No such animal."
	end
	calls += 1
	ReplicatedStorage:SetAttribute("DiveAnimalAt", d.root.Position + d.root.CFrame.LookVector * 32)
	ReplicatedStorage:SetAttribute("DiveAnimal", kind .. calls)
	return "It swims ahead of you for two minutes and strikes now and then, if its model is in the game."
end
function ADMIN.film(player, d, which)
	if which ~= "all" and not Places.ById[which] then
		return "No such place."
	end
	d.spared = os.clock() + 60 + #Places.List * (Places.Film + 20)
	if remote then
		remote:FireClient(player, "film", which)
	end
	return "Filming. Backspace breaks it off; the frame rates stand in the output."
end
function ADMIN.guard(player, _, args)
	local kind = type(args) == "table" and args.kind
	if type(kind) ~= "string" or not siteOf(kind) then
		return "No such guard."
	end
	if args.how == "slain" then
		onSlain({ kind = kind })
	elseif args.how == "letgo" then
		onEnded(kind, "letgo", player)
	else
		ReplicatedStorage:SetAttribute("DiveOpen_" .. kind, nil)
		circle(siteOf(kind), true)
		player:SetAttribute("DivePass_" .. kind, nil)
		return kind .. " listens at her place again."
	end
	return siteOf(kind).name .. " is quiet."
end
function ADMIN.heed(player, d, share)
	local site = Sites.near(d.root.Position.X, d.root.Position.Z, 0)
	if not site or not site.guard or not held(player, site) then
		return "No leviathan listens here."
	end
	d.heed = math.clamp(tonumber(share) or 1, 0, 1)
	return if d.heed >= 1 then site.guard .. " comes for you." else "She has heard half of you."
end
function ADMIN.breath(_, d, share)
	d.rules.breath = Rules.full(d.rules) * math.clamp(tonumber(share) or 1, 0, 1)
	return "Breath set."
end
function ADMIN.cold(_, d, share)
	d.rules.cold = math.clamp(tonumber(share) or 0, 0, 1)
	return "Cold set."
end
function ADMIN.kit(player)
	for _, item in { { "DiversLamp", 1 }, { "WhaleOil", 6 }, { "DiversHook", 1 }, { "SaltDrakeSkins", 1 }, { "DivingStone", 5 }, { "LiftBladder", 5 }, { "AirBladder", 3 }, { "GooseGrease", 3 }, { "Lungwort", 3 } } do
		hook("GiveItem", player, item[1], item[2])
	end
	return "Diver's kit in your pack."
end

function Service.admin(op: string, player: Player, arg: any): any
	local d, run = follow(player), ADMIN[op]
	if not d or not run then
		return { ok = false, msg = if run then "You have no character." else "Unknown diving tool." }
	end
	local msg = run(player, d, arg)
	tell(player, d)
	return { ok = true, msg = msg }
end

function Service.init(h: Host)
	host = h
end

function Service.start()
	folder = Instance.new("Folder")
	folder.Name = "DiveFinds"
	folder.Parent = workspace
	local r = Instance.new("RemoteEvent")
	r.Name = "DiveRemote"
	r.Parent = ReplicatedStorage
	remote = r
	r.OnServerEvent:Connect(asked)
	local admin = Instance.new("BindableFunction")
	admin.Name = "DiveAdmin"
	admin.OnInvoke = Service.admin
	admin.Parent = ServerStorage
	Players.PlayerRemoving:Connect(function(player)
		divers[player] = nil
	end)
	local tides = neighbour("SeaService")
	if tides then
		tides.DryChanged:Connect(turn)
	end
	local beasts = neighbour("LeviathanService")
	if beasts then
		beasts.Ended:Connect(onEnded)
		beasts.Slain:Connect(onSlain)
		for _, site in Sites.Sites do
			if site.guard then
				circle(site, true)
			end
		end
	end
	RunService.Heartbeat:Connect(function(dt) -- smooth: ok runs as long as the server
		owed += dt
		if owed < NET.Step then
			return
		end
		local step = math.min(owed, 1)
		owed = 0
		local now = SeaClock.now()
		for _, player in Players:GetPlayers() do
			swim(player, step, now)
			Sea.into() -- what follows asks for the sea
			local d = divers[player]
			if d then
				listen(player, d, step, now)
			end
		end
		sites(now)
		blows(now)
		liftsStep(now)
	end)
end

return Service
]=] })
table.insert(NEW, { path = 'ServerScriptService.DiveServer', class = 'Script', source = [=[
--!strict
-- Purpose: starts swimming and diving on the server.
-- Dependencies: ServerScriptService.DiveService (GameServer hands it the character functions).
-- Public: none.
require(game:GetService("ServerScriptService"):WaitForChild("DiveService")).start()
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.SeaSwim', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the sea's swimming, handed over to Diving.DiveClient; keeps the name and calls SeaClient knows.
-- Dependencies: ReplicatedStorage.Diving.
-- Public: start(), step(dt), isSwimming() -> boolean. Character attribute "SeaSwim" is true while afloat.
return (require :: any)(game:GetService("ReplicatedStorage"):WaitForChild("Diving"):WaitForChild("DiveClient"))
]=] })
table.insert(PATCHES, { path = 'ReplicatedStorage.ElysiumTheme', hunks = { { [=[
-- The world tone as a function:]=], [=[
-- [ElysiumDiving] the four waters: fog = what the eye loses itself in, tint = what the water does to colour, shaft = light from above
UI.Dive = {
	Bands = {
		{ fog = hex("#3F9A97"), tint = hex("#C6E4DC"), shaft = hex("#CFEDE4") },
		{ fog = hex("#1F6C84"), tint = hex("#9CC6CE"), shaft = hex("#A6D0D8") },
		{ fog = hex("#1F5676"), tint = hex("#7F9FB0"), shaft = hex("#7FA6B8") },
		{ fog = hex("#20425C"), tint = hex("#7E97A8"), shaft = hex("#4F6E84") },
	},
	Water = { -- the open sea, by region: four tones from the light above to the dark below, its shafts of light, what drifts in it, rays = how strongly those shafts show; deep = where the day ends, in every sea
		orchard = { tones = { hex("#dfe0b4"), hex("#a6bf98"), hex("#648f7a"), hex("#3a6358") }, shaft = hex("#fff6c4"), mote = hex("#fff7cf"), rays = 0.7 },
		reefs = { tones = { hex("#c6e6da"), hex("#78b7b2"), hex("#3c7f89"), hex("#1a4858") }, shaft = hex("#ffffff"), mote = hex("#ffffff"), rays = 1 },
		storm = { tones = { hex("#8a91ac"), hex("#585f80"), hex("#323852"), hex("#181d33") }, shaft = hex("#c8c6ec"), mote = hex("#e8e6d0"), rays = 0.45 },
		north = { tones = { hex("#d9e6e4"), hex("#9db8bd"), hex("#5b808a"), hex("#2d4f5b") }, shaft = hex("#ffffff"), mote = hex("#ffffff"), rays = 0.3 },
		south = { tones = { hex("#5f9c8f"), hex("#2f6660"), hex("#173f3e"), hex("#0a2222") }, shaft = hex("#a8d8c0"), mote = hex("#e6ffb0"), rays = 0.6 },
		cradle = { tones = { hex("#cfc09a"), hex("#968a68"), hex("#585a48"), hex("#2c352f") }, shaft = hex("#fff0c8"), mote = hex("#e8d9bb"), rays = 0.6 },
		sunless = { tones = { hex("#39505a"), hex("#22363f"), hex("#12222a"), hex("#080f14") }, shaft = hex("#9fb4bc"), mote = hex("#f7f3c0"), rays = 0.3 },
		bay = { tones = { hex("#d8e2c2"), hex("#a5bf9f"), hex("#6b8f7b"), hex("#456a5d") }, shaft = hex("#fffbd8"), mote = hex("#fff7cf"), rays = 0.7 },
		deep = { tones = { hex("#1c3346"), hex("#102132"), hex("#081320"), hex("#030810") }, shaft = hex("#4F6E84"), mote = hex("#ffe7a0"), rays = 0.3 },
	},
	Glint = { tubes_amber = hex("#FFC27A"), tubes_sea = hex("#9CF5E2"), lilies = hex("#F4E3B4") }, -- small lights on what grows in the dark
	Growth = { -- corals and sea fans, by region: soft, as if seen through milk
		orchard = { hex("#D3BC8E"), hex("#ABB996"), hex("#DFD6C1"), hex("#C39780"), hex("#A499B2") },
		reefs = { hex("#D5A8A7"), hex("#E1B89E"), hex("#B0A2C3"), hex("#A1C4B8"), hex("#E1D6C1"), hex("#8FA8C1"), hex("#C88A97") },
		storm = { hex("#9997B2"), hex("#B9B1C4"), hex("#8EA2AD"), hex("#C4BAB0") },
		north = { hex("#D5DCD9"), hex("#B3C6CB"), hex("#C8B7C0"), hex("#DDD3BB") },
		south = { hex("#8FB29F"), hex("#BBBB89"), hex("#7D999C"), hex("#C8A889") },
		cradle = { hex("#CDB896"), hex("#AFA18C"), hex("#BB9688"), hex("#DAD1BB") },
		bay = { hex("#D3C29F"), hex("#ADBE9F"), hex("#DFD8C4"), hex("#C1A496") },
		sunless = { hex("#9BA7A8"), hex("#A59BAA"), hex("#B7B2A5") },
	},
	Breath = hex("#BFE9F0"), Low = hex("#C98F86"), Cold = hex("#8FB4C6"),
	Lamp = hex("#FFB45E"), Iron = hex("#2C2926"), LampCast = hex("#FF8F45"), Eyes = hex("#9CC6D8"), Glass = hex("#5A1512"), Bladder = hex("#A38B6A"), Bubble = hex("#D8F0F0"), Mote = hex("#A9C6BB"), Ink = hex("#10141B"),
	Life = { Glow = { hex("#63F0DD"), hex("#A98CFF"), hex("#FF86A8") }, Fish = hex("#B9CDCA"), Shoals = { straw = hex("#D9C98C"), olive = hex("#8D9568"), steel = hex("#AEB6CC"), slate = hex("#6A7090"), ice = hex("#E3EBE6"), stone = hex("#8FA09C"), amber = hex("#EDB26A"), coral = hex("#D9805A"), gold = hex("#DDB65E"), umber = hex("#8F7A4A"), sand = hex("#DCC796"), silver = hex("#D6DED2") }, Deep = hex("#12303F") }, -- cold or the reef's own colours, never gold
	Weed = { hex("#4A5638"), hex("#5B5A34"), hex("#3B4A3C") },
	Floor = { orchard = hex("#7C7660"), storm = hex("#4D5558"), north = hex("#7E8C8C"), reefs = hex("#B0A98E"), south = hex("#54566A"), cradle = hex("#75766A"), bay = hex("#77786A") },
	Land = { -- the open sea's ground, from shadow to light; night = where no daylight comes
		orchard = { hex("#6F6C4C"), hex("#918D65"), hex("#B4AE86"), hex("#D6CDA6") }, storm = { hex("#2C2F42"), hex("#484D64"), hex("#6B7088"), hex("#9A9FB2") }, sunless = { hex("#2B3236"), hex("#454D50"), hex("#666D6C"), hex("#8E9289") },
		north = { hex("#5A6B70"), hex("#82979A"), hex("#ABBCB8"), hex("#DBE4DC") }, reefs = { hex("#83795E"), hex("#ACA07E"), hex("#CFC4A0"), hex("#EBE2C0") }, south = { hex("#4A4A34"), hex("#77704A"), hex("#A89A66"), hex("#D6C68E") },
		cradle = { hex("#5C5244"), hex("#837459"), hex("#AA9A79"), hex("#CFC1A1") }, bay = { hex("#55583A"), hex("#7F8258"), hex("#A9A87E"), hex("#CFCAA4") }, night = { hex("#22303A"), hex("#364650"), hex("#566870"), hex("#7F9294") },
	},
	Finds = {
		Clay = hex("#A2745A"), Rust = hex("#6B5A4E"), Oak = hex("#3A3029"), Copper = hex("#6F9A86"), Bronze = hex("#8A7A52"), Silver = hex("#A9ABA6"),
		Red = hex("#8E3B3A"), Shell = hex("#B8AE9C"), DarkShell = hex("#3C4148"), Glass = hex("#8FB4C6"), Lapis = hex("#2F4F86"), Bone = hex("#C9BFA6"),
	},
}

-- The world tone as a function:]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ItemData', hunks = { { [=[

-- What a new Ringbearer starts with.]=], [=[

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

-- What a new Ringbearer starts with.]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
	{
		name = "World",
]=], [=[
	{ -- [ElysiumDiving]
		name = "Swimming and diving",
		{ text = "Swim where you look", kb = { K.W, K.A, K.S, K.D }, pad = { "Left stick" } },
		{ text = "Up; out of the water at a ledge or a ship's side", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Down: a duck dive from the surface", kb = { K.C }, pad = { K.ButtonB } },
		{ text = "Strong strokes, which use breath", kb = { K.LeftControl }, pad = { K.ButtonL3 } },
		{ text = "Kick: one burst of speed", kb = { K.Q }, pad = { K.ButtonX } },
	}, -- [ElysiumDiving] end
	{
		name = "World",
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Locomotion', hunks = { { [=[
	-- parkour: the pose of the move takes the whole body, eased in and out ----------
]=], [=[
	-- [ElysiumDiving] in the water the whole body swims; the root itself is tilted by DiveClient
	local sw = type(opts) == "table" and opts.swim or nil
	st.swW = math.clamp((st.swW or 0) + (sw and dt / 0.22 or -dt / 0.3), 0, 1)
	if sw then st.swPose = sw end
	if st.swW > 0 and st.swPose then
		local w = smooth(st.swW)
		toward(pose, st.swPose, w)
		dashDrop *= 1 - w
		full = math.max(full, w)
	end -- [ElysiumDiving] end

	-- parkour: the pose of the move takes the whole body, eased in and out ----------
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.RecipeConfig', hunks = { { [=[
R.SmithingCategoryOrder = {]=], [=[
-- [ElysiumDiving] diver's kit (ReplicatedStorage.Diving.DiveItems)
do
	local set = game:GetService("ReplicatedStorage"):WaitForChild("Diving", 5)
	if set then
		for _, row in ipairs(require(set:WaitForChild("DiveItems")).Recipes) do table.insert(R.Crafting, row) end
		table.insert(R.CraftingCategoryOrder, "Diving")
	end
end -- [ElysiumDiving] end
R.SmithingCategoryOrder = {]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.CraftData', hunks = { { [=[
function D.extend(ext) table.insert(D.extensions, ext) end
]=], [=[
function D.extend(ext) table.insert(D.extensions, ext) end
-- [ElysiumDiving] what divers bring up is sold on the market
do
	local set = game:GetService("ReplicatedStorage"):WaitForChild("Diving", 5)
	if set then
		local dive = require(set:WaitForChild("DiveItems"))
		D.extend({ guide = function(id) return dive.Value[id] end, category = function(id) return dive.Value[id] and "material" or nil end })
	end
end -- [ElysiumDiving] end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.Recipes', hunks = { { [=[
for _, e in ipairs(R.Crafting) do gradedBase[e.output] = true end]=], [=[
for _, e in ipairs(R.Crafting) do if e.graded ~= false then gradedBase[e.output] = true end end -- [ElysiumDiving] a row may say it is not graded]=] }, { [=[
outputQty = e.qty or 1, graded = true,]=], [=[
outputQty = e.qty or 1, graded = e.graded ~= false, -- [ElysiumDiving]]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
WaitForChild("StyleService")).init({ current = current, notify = notify })
]=], [=[
WaitForChild("StyleService")).init({ current = current, notify = notify })
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
]=] }, { [=[
	if EQUIP.handles(def) then EQUIP.use(player, list, i) return end -- [ElysiumEquip]
]=], [=[
	if EQUIP.handles(def) then EQUIP.use(player, list, i) return end -- [ElysiumEquip]
	if DIVE.handles(def) then DIVE.use(player, list, i) return end -- [ElysiumDiving]
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.LootService', hunks = { { [=[
	local spot = hit and hit.Position or position
]=], [=[
	local spot = hit and hit.Position or position
	if not hit then -- [ElysiumDiving] open water has no floor to hit: a drowned pack sinks to the sea bed, or as far as it goes
		local dive = game:GetService("ServerScriptService"):FindFirstChild("DiveService")
		if dive then spot = (require(dive) :: any).sink(position) end
	end -- [ElysiumDiving] end
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CombatServer', hunks = { { [=[
	local top = 2.2
]=], [=[
	local top = 2.2
	if target.char:GetAttribute("Swim") then -- [ElysiumDiving] a swimmer is met where the body lies
		local up = target.root.CFrame.UpVector
		return pos - up * 2.7 * s, pos + up * top * s, 1.0 * s + 0.35
	end -- [ElysiumDiving] end
]=] }, { [=[
	if not f.player then return 0 end
	local late = ]=], [=[
	if not f.player or f.char:GetAttribute("Swim") then return 0 end -- [ElysiumDiving] nobody falls in the water
	local late = ]=] }, { [=[
function attack(f, kind)
]=], [=[
function attack(f, kind)
	local swim = f.char:GetAttribute("Swim") -- [ElysiumDiving] "top": both arms keep the head up; "under": light blows only, slower
	if swim and (swim == "top" or kind ~= "Light") then return false end -- [ElysiumDiving] end
]=] }, { [=[
		if inAir and set.Air then
]=], [=[
		if not swim and inAir and set.Air then -- [ElysiumDiving]
]=] }, { [=[
		elseif t <= (f.dashAttackUntil or 0) or (f.sprinting and flatSpeed(f) >= ACFG.Input.SprintAttackSpeed) then
]=], [=[
		elseif not swim and (t <= (f.dashAttackUntil or 0) or (f.sprinting and flatSpeed(f) >= ACFG.Input.SprintAttackSpeed)) then -- [ElysiumDiving]
]=] }, { [=[
	rate = math.clamp(rate, 0.6, range and move.f[1] / range.startup[1] or 1.25)
]=], [=[
	rate = math.clamp(rate, 0.6, range and move.f[1] / range.startup[1] or 1.25)
	if swim then rate *= 0.72 end -- [ElysiumDiving] DiveConfig.Fight.Rate
]=] }, { [=[
function dodge(f, fwd, side)
]=], [=[
function dodge(f, fwd, side)
	if f.char:GetAttribute("Swim") then return false end -- [ElysiumDiving] the water has its own burst
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
-- Test hook: ServerStorage.AdminDebug]=], [=[
-- [ElysiumDiving] dive sites, finds, breath and the leviathans' hold on their places
handlers.Dive = function(player, op, args)
	local hook = ServerStorage:FindFirstChild("DiveAdmin")
	if not hook then return { ok = false, msg = "Diving is not installed." } end
	if type(op) ~= "string" then return { ok = false, msg = "Unknown diving tool." } end
	return hook:Invoke(op, player, args)
end -- [ElysiumDiving] end

-- Test hook: ServerStorage.AdminDebug]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
	end -- [ElysiumLore] end
]=], [=[
	end -- [ElysiumLore] end
	-- [ElysiumDiving] every site of DiveSites and every kind of find is listed here by itself
	local okDive, dives = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("Diving")) end)
	if okDive and dives then
		local dt = addTab("Diving", 11)
		local dl = scroller(dt, { Size = UDim2.fromScale(1, 1) })
		row(dl, "Diver's kit", nil, "LAMP, OIL, HOOK, SKINS, STONES, BLADDERS, GREASE, LUNGWORT", { { text = "Give", variant = "primary", onClick = function() call("Dive", "kit") end } }, 1)
		row(dl, "Breath", nil, "SET YOUR BREATH", { { text = "Full", width = 70, onClick = function() call("Dive", "breath", 1) end }, { text = "Low", width = 70, onClick = function() call("Dive", "breath", 0.2) end } }, 2)
		row(dl, "Cold", nil, "SET HOW COLD YOU ARE", { { text = "Warm", width = 70, onClick = function() call("Dive", "cold", 0) end }, { text = "Numb", width = 70, onClick = function() call("Dive", "cold", 0.8) end } }, 3)
		row(dl, "Finds", nil, "EVERY FIND BACK IN ITS PLACE", { { text = "Renew", onClick = function() call("Dive", "finds") end } }, 4)
		row(dl, "Moray", nil, "A BURROW AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "eel") end } }, 5)
		row(dl, "Glowing fish and jellyfish", nil, "A SCHOOL AND THREE JELLYFISH AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "life") end } }, 6)
		local beasts = {}
		for kind in pairs(dives.Config.Beasts.Kinds) do table.insert(beasts, { text = kind:sub(1, 1):upper() .. kind:sub(2), width = 70, onClick = function() call("Dive", "beast", kind) end }) end
		table.sort(beasts, function(a, b) return a.text < b.text end)
		row(dl, "Large sea animals", nil, "ONE GOES ROUND AHEAD OF YOU", beasts, 7)
		row(dl, "The leviathan of a held place", nil, "SHE HEARS YOU · GO TO A PLACE THAT IS HELD FIRST", { { text = "Listens", width = 80, onClick = function() call("Dive", "heed", 0.5) end }, { text = "Comes", width = 70, onClick = function() call("Dive", "heed", 1) end } }, 9)
		local films = { { text = "All, 5 min", width = 90, onClick = function() call("Dive", "film", "all") end } }
		row(dl, "Film the places under the sea", nil, "13 SECONDS EACH · FRAME RATES IN THE OUTPUT · BACKSPACE STOPS", films, 8)
		for i, place in ipairs(dives.Places.List) do
			row(dl, place.name, nil, ("PLACE %s · %d STUDS DOWN"):format(place.id, -place.y), {
				{ text = "Go", width = 56, onClick = function() call("Dive", "place", place.id) end },
				{ text = "Film", width = 64, onClick = function() call("Dive", "film", place.id) end },
			}, 100 + i)
		end
		local swimmers = {}
		for kind, moves in pairs(dives.Animals) do table.insert(swimmers, { kind, moves.called }) end
		table.sort(swimmers, function(a, b) return a[2] < b[2] end)
		for i, s in ipairs(swimmers) do
			row(dl, s[2], nil, "SEA ANIMAL · SWIMS AND STRIKES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "animal", s[1]) end } }, 130 + i)
		end
		for i, site in ipairs(dives.Sites.Sites) do
			local buttons = {
				{ text = "Above", width = 70, onClick = function() call("Dive", "site", site.id) end },
				{ text = "Floor", width = 70, onClick = function() call("Dive", "floor", site.id) end },
			}
			if site.guard then
				table.insert(buttons, { text = "Slain", width = 64, onClick = function() call("Dive", "guard", { kind = site.guard, how = "slain" }) end })
				table.insert(buttons, { text = "Let go", width = 70, onClick = function() call("Dive", "guard", { kind = site.guard, how = "letgo" }) end })
				table.insert(buttons, { text = "Hold", width = 64, onClick = function() call("Dive", "guard", { kind = site.guard, how = "hold" }) end })
			end
			row(dl, site.name, nil, ("%d STUDS DOWN%s"):format(-site.floor, site.guard and (" · HELD BY " .. string.upper(site.guard)) or ""), buttons, 10 + i)
		end
		local kinds = {}
		for id in pairs(dives.Sites.Kinds) do table.insert(kinds, id) end
		table.sort(kinds)
		for i, id in ipairs(kinds) do
			row(dl, "Dive find: " .. dives.Sites.Kinds[id].name, nil, "LIES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "find", id) end } }, 40 + i)
		end
		for i, id in ipairs({ "orchard", "storm", "north", "reefs", "south", "cradle", "bay", "sunless" }) do
			row(dl, "Open sea: " .. id, nil, "ANY SPOT OF THAT SEA, BY LOT", { { text = "Go", width = 56, onClick = function() call("Dive", "sea", id) end } }, 160 + i)
		end
		local pieces = {}
		for id in pairs(dives.Ground and dives.Ground.Wide or {}) do table.insert(pieces, id) end
		table.sort(pieces)
		for i, id in ipairs(pieces) do
			row(dl, "Sea floor: " .. id:gsub("_", " "), nil, "STANDS OR LIVES ON THE GROUND AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "piece", id) end } }, 170 + i)
		end
	end -- [ElysiumDiving] end
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
local PARKOUR = ReplicatedStorage:FindFirstChild("Parkour") and require(ReplicatedStorage.Parkour) -- optional: momentum moves
]=], [=[
local PARKOUR = ReplicatedStorage:FindFirstChild("Parkour") and require(ReplicatedStorage.Parkour) -- optional: momentum moves
local DIVE = ReplicatedStorage:FindFirstChild("Diving") and require(ReplicatedStorage.Diving:WaitForChild("DiveClient")) -- [ElysiumDiving] how swimmers look
]=] }, { [=[
		local moveW = 1 - r.fullW
]=], [=[
		local moveW = 1 - r.fullW
		-- [ElysiumDiving] a blow under water: the swimming body gives arms and chest back to the weapon, the legs only for a kick
		r.waterW = math.clamp((r.waterW or 0) + (r.locoOpts.swim and r.play and not riding and dt / 0.12 or -dt / 0.2), 0, 1)
		local dryW = r.waterW * r.waterW * (3 - 2 * r.waterW) -- [ElysiumDiving] end
]=] }, { [=[
				local cw = mp and r.legW * combatW or 1
]=], [=[
				local cw = mp and r.legW * (src and LEG_BLOWS[src] and math.max(combatW, dryW) or combatW) or 1 -- [ElysiumDiving]
]=] }, { [=[
				local cw = combatW
]=], [=[
				local cw = math.max(combatW, dryW) -- [ElysiumDiving]
]=] }, { [=[
((riding and key == "R") and 1 or upperMove)
]=], [=[
((riding and key == "R") and 1 or upperMove) * (1 - dryW) -- [ElysiumDiving]
]=] }, { [=[
 and (weights.full or 0) < 0.5
]=], [=[
 and ((weights.full or 0) < 0.5 or dryW > 0.5) -- [ElysiumDiving]
]=] }, { [=[
		if LOCO.skirt then LOCO.skirt(char, r.joints, dt) end]=], [=[
		if DIVE and DIVE.plant and root then DIVE.plant(char, root, r.joints, r.loco, dt) end -- [ElysiumDiving]
		if LOCO.skirt then LOCO.skirt(char, r.joints, dt) end]=] }, { [=[
char:GetAttribute("Parkour") opts.lean = char:GetAttribute("TraverseLean")
]=], [=[
char:GetAttribute("Parkour") opts.lean = char:GetAttribute("TraverseLean")
			opts.swim = DIVE and DIVE.pose(char, root, dt) or nil -- [ElysiumDiving]
]=] } } })
local WAS = { { 'ReplicatedStorage.ElysiumTheme', [=[
	Region = { reefs = hex("#5FB0AE"), storm = hex("#51707A"), north = hex("#5C8F8E"), south = hex("#46598A"), cradle = hex("#6F9196") }, -- pulls the fog a little towards the sea it is in
]=], [=[
	Water = { -- the open sea, by region: four tones from the light above to the dark below, its shafts of light, what drifts in it, rays = how strongly those shafts show; deep = where the day ends, in every sea
		orchard = { tones = { hex("#dfe0b4"), hex("#a6bf98"), hex("#648f7a"), hex("#3a6358") }, shaft = hex("#fff6c4"), mote = hex("#fff7cf"), rays = 0.7 },
		reefs = { tones = { hex("#c6e6da"), hex("#78b7b2"), hex("#3c7f89"), hex("#1a4858") }, shaft = hex("#ffffff"), mote = hex("#ffffff"), rays = 1 },
		storm = { tones = { hex("#8a91ac"), hex("#585f80"), hex("#323852"), hex("#181d33") }, shaft = hex("#c8c6ec"), mote = hex("#e8e6d0"), rays = 0.45 },
		north = { tones = { hex("#d9e6e4"), hex("#9db8bd"), hex("#5b808a"), hex("#2d4f5b") }, shaft = hex("#ffffff"), mote = hex("#ffffff"), rays = 0.3 },
		south = { tones = { hex("#5f9c8f"), hex("#2f6660"), hex("#173f3e"), hex("#0a2222") }, shaft = hex("#a8d8c0"), mote = hex("#e6ffb0"), rays = 0.6 },
		cradle = { tones = { hex("#cfc09a"), hex("#968a68"), hex("#585a48"), hex("#2c352f") }, shaft = hex("#fff0c8"), mote = hex("#e8d9bb"), rays = 0.6 },
		sunless = { tones = { hex("#39505a"), hex("#22363f"), hex("#12222a"), hex("#080f14") }, shaft = hex("#9fb4bc"), mote = hex("#f7f3c0"), rays = 0.3 },
		bay = { tones = { hex("#d8e2c2"), hex("#a5bf9f"), hex("#6b8f7b"), hex("#456a5d") }, shaft = hex("#fffbd8"), mote = hex("#fff7cf"), rays = 0.7 },
		deep = { tones = { hex("#1c3346"), hex("#102132"), hex("#081320"), hex("#030810") }, shaft = hex("#4F6E84"), mote = hex("#ffe7a0"), rays = 0.3 },
	},
	Glint = { tubes_amber = hex("#FFC27A"), tubes_sea = hex("#9CF5E2"), lilies = hex("#F4E3B4") }, -- small lights on what grows in the dark
	Growth = { -- corals and sea fans, by region: soft, as if seen through milk
		orchard = { hex("#D3BC8E"), hex("#ABB996"), hex("#DFD6C1"), hex("#C39780"), hex("#A499B2") },
		reefs = { hex("#D5A8A7"), hex("#E1B89E"), hex("#B0A2C3"), hex("#A1C4B8"), hex("#E1D6C1"), hex("#8FA8C1"), hex("#C88A97") },
		storm = { hex("#9997B2"), hex("#B9B1C4"), hex("#8EA2AD"), hex("#C4BAB0") },
		north = { hex("#D5DCD9"), hex("#B3C6CB"), hex("#C8B7C0"), hex("#DDD3BB") },
		south = { hex("#8FB29F"), hex("#BBBB89"), hex("#7D999C"), hex("#C8A889") },
		cradle = { hex("#CDB896"), hex("#AFA18C"), hex("#BB9688"), hex("#DAD1BB") },
		bay = { hex("#D3C29F"), hex("#ADBE9F"), hex("#DFD8C4"), hex("#C1A496") },
		sunless = { hex("#9BA7A8"), hex("#A59BAA"), hex("#B7B2A5") },
	},
]=] }, { 'ReplicatedStorage.ElysiumTheme', [=[
	Life = { Glow = { hex("#63F0DD"), hex("#A98CFF"), hex("#FF86A8") }, Fish = hex("#B9CDCA"), Deep = hex("#12303F") }, -- cold or the reef's own colours, never gold
]=], [=[
	Life = { Glow = { hex("#63F0DD"), hex("#A98CFF"), hex("#FF86A8") }, Fish = hex("#B9CDCA"), Shoals = { straw = hex("#D9C98C"), olive = hex("#8D9568"), steel = hex("#AEB6CC"), slate = hex("#6A7090"), ice = hex("#E3EBE6"), stone = hex("#8FA09C"), amber = hex("#EDB26A"), coral = hex("#D9805A"), gold = hex("#DDB65E"), umber = hex("#8F7A4A"), sand = hex("#DCC796"), silver = hex("#D6DED2") }, Deep = hex("#12303F") }, -- cold or the reef's own colours, never gold
]=] }, { 'ReplicatedStorage.ElysiumTheme', [=[
	Floor = { orchard = hex("#7C7660"), storm = hex("#4D5558"), north = hex("#7E8C8C"), reefs = hex("#B0A98E"), south = hex("#54566A"), cradle = hex("#75766A"), bay = hex("#77786A") },
	Finds = {]=], [=[
	Floor = { orchard = hex("#7C7660"), storm = hex("#4D5558"), north = hex("#7E8C8C"), reefs = hex("#B0A98E"), south = hex("#54566A"), cradle = hex("#75766A"), bay = hex("#77786A") },
	Land = { -- the open sea's ground, from shadow to light; night = where no daylight comes
		orchard = { hex("#6F6C4C"), hex("#918D65"), hex("#B4AE86"), hex("#D6CDA6") }, storm = { hex("#2C2F42"), hex("#484D64"), hex("#6B7088"), hex("#9A9FB2") }, sunless = { hex("#2B3236"), hex("#454D50"), hex("#666D6C"), hex("#8E9289") },
		north = { hex("#5A6B70"), hex("#82979A"), hex("#ABBCB8"), hex("#DBE4DC") }, reefs = { hex("#83795E"), hex("#ACA07E"), hex("#CFC4A0"), hex("#EBE2C0") }, south = { hex("#4A4A34"), hex("#77704A"), hex("#A89A66"), hex("#D6C68E") },
		cradle = { hex("#5C5244"), hex("#837459"), hex("#AA9A79"), hex("#CFC1A1") }, bay = { hex("#55583A"), hex("#7F8258"), hex("#A9A87E"), hex("#CFCAA4") }, night = { hex("#22303A"), hex("#364650"), hex("#566870"), hex("#7F9294") },
	},
	Finds = {]=] }, { 'StarterPlayer.StarterPlayerScripts.AdminClient', [=[
"Dive find: " .. dives.Sites.Kinds[id].name, nil, "LIES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "find", id) end } }, 40 + i)
		end
	end -- [ElysiumDiving] end
]=], [=[
"Dive find: " .. dives.Sites.Kinds[id].name, nil, "LIES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "find", id) end } }, 40 + i)
		end
		for i, id in ipairs({ "orchard", "storm", "north", "reefs", "south", "cradle", "bay", "sunless" }) do
			row(dl, "Open sea: " .. id, nil, "ANY SPOT OF THAT SEA, BY LOT", { { text = "Go", width = 56, onClick = function() call("Dive", "sea", id) end } }, 160 + i)
		end
		local pieces = {}
		for id in pairs(dives.Ground and dives.Ground.Wide or {}) do table.insert(pieces, id) end
		table.sort(pieces)
		for i, id in ipairs(pieces) do
			row(dl, "Sea floor: " .. id:gsub("_", " "), nil, "STANDS OR LIVES ON THE GROUND AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "piece", id) end } }, 170 + i)
		end
	end -- [ElysiumDiving] end
]=] }, { 'ReplicatedStorage.ElysiumTheme', [=[
Mote = hex("#A9C6BB"),
]=], [=[
Mote = hex("#A9C6BB"), Ink = hex("#10141B"),
]=] }, { 'StarterPlayer.StarterPlayerScripts.AdminClient', [=[
		row(dl, "Glowing fish and jellyfish", nil, "A SCHOOL AND THREE JELLYFISH AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "life") end } }, 6)
		local beasts = {}
		for kind in pairs(dives.Config.Beasts.Kinds) do table.insert(beasts, { text = kind:sub(1, 1):upper() .. kind:sub(2), width = 70, onClick = function() call("Dive", "beast", kind) end }) end
		table.sort(beasts, function(a, b) return a.text < b.text end)
		row(dl, "Large sea animals", nil, "ONE GOES ROUND AHEAD OF YOU", beasts, 7)
		local films = { { text = "All, 5 min", width = 90, onClick = function() call("Dive", "film", "all") end } }
		row(dl, "Film the places under the sea", nil, "13 SECONDS EACH · FRAME RATES IN THE OUTPUT · BACKSPACE STOPS", films, 8)
		for i, place in ipairs(dives.Places.List) do
			row(dl, place.name, nil, ("PLACE %s · %d STUDS DOWN"):format(place.id, -place.y), {
				{ text = "Go", width = 56, onClick = function() call("Dive", "place", place.id) end },
				{ text = "Film", width = 64, onClick = function() call("Dive", "film", place.id) end },
			}, 100 + i)
		end
		local swimmers = {}
		for kind, moves in pairs(dives.Animals) do table.insert(swimmers, { kind, moves.called }) end
		table.sort(swimmers, function(a, b) return a[2] < b[2] end)
		for i, s in ipairs(swimmers) do
			row(dl, s[2], nil, "SEA ANIMAL · SWIMS AND STRIKES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "animal", s[1]) end } }, 130 + i)
		end
]=], [=[
		row(dl, "Glowing fish and jellyfish", nil, "A SCHOOL AND THREE JELLYFISH AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "life") end } }, 6)
		local beasts = {}
		for kind in pairs(dives.Config.Beasts.Kinds) do table.insert(beasts, { text = kind:sub(1, 1):upper() .. kind:sub(2), width = 70, onClick = function() call("Dive", "beast", kind) end }) end
		table.sort(beasts, function(a, b) return a.text < b.text end)
		row(dl, "Large sea animals", nil, "ONE GOES ROUND AHEAD OF YOU", beasts, 7)
		row(dl, "The leviathan of a held place", nil, "SHE HEARS YOU · GO TO A PLACE THAT IS HELD FIRST", { { text = "Listens", width = 80, onClick = function() call("Dive", "heed", 0.5) end }, { text = "Comes", width = 70, onClick = function() call("Dive", "heed", 1) end } }, 9)
		local films = { { text = "All, 5 min", width = 90, onClick = function() call("Dive", "film", "all") end } }
		row(dl, "Film the places under the sea", nil, "13 SECONDS EACH · FRAME RATES IN THE OUTPUT · BACKSPACE STOPS", films, 8)
		for i, place in ipairs(dives.Places.List) do
			row(dl, place.name, nil, ("PLACE %s · %d STUDS DOWN"):format(place.id, -place.y), {
				{ text = "Go", width = 56, onClick = function() call("Dive", "place", place.id) end },
				{ text = "Film", width = 64, onClick = function() call("Dive", "film", place.id) end },
			}, 100 + i)
		end
		local swimmers = {}
		for kind, moves in pairs(dives.Animals) do table.insert(swimmers, { kind, moves.called }) end
		table.sort(swimmers, function(a, b) return a[2] < b[2] end)
		for i, s in ipairs(swimmers) do
			row(dl, s[2], nil, "SEA ANIMAL · SWIMS AND STRIKES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "animal", s[1]) end } }, 130 + i)
		end
]=] }, { 'StarterPlayer.StarterPlayerScripts.AdminClient', [=[
		row(dl, "Glowing fish and jellyfish", nil, "A SCHOOL AND THREE JELLYFISH AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "life") end } }, 6)
		local beasts = {}
		for kind in pairs(dives.Config.Beasts.Kinds) do table.insert(beasts, { text = kind:sub(1, 1):upper() .. kind:sub(2), width = 70, onClick = function() call("Dive", "beast", kind) end }) end
		table.sort(beasts, function(a, b) return a.text < b.text end)
		row(dl, "Large sea animals", nil, "ONE GOES ROUND AHEAD OF YOU", beasts, 7)
]=], [=[
		row(dl, "Glowing fish and jellyfish", nil, "A SCHOOL AND THREE JELLYFISH AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "life") end } }, 6)
		local beasts = {}
		for kind in pairs(dives.Config.Beasts.Kinds) do table.insert(beasts, { text = kind:sub(1, 1):upper() .. kind:sub(2), width = 70, onClick = function() call("Dive", "beast", kind) end }) end
		table.sort(beasts, function(a, b) return a.text < b.text end)
		row(dl, "Large sea animals", nil, "ONE GOES ROUND AHEAD OF YOU", beasts, 7)
		row(dl, "The leviathan of a held place", nil, "SHE HEARS YOU · GO TO A PLACE THAT IS HELD FIRST", { { text = "Listens", width = 80, onClick = function() call("Dive", "heed", 0.5) end }, { text = "Comes", width = 70, onClick = function() call("Dive", "heed", 1) end } }, 9)
		local films = { { text = "All, 5 min", width = 90, onClick = function() call("Dive", "film", "all") end } }
		row(dl, "Film the places under the sea", nil, "13 SECONDS EACH · FRAME RATES IN THE OUTPUT · BACKSPACE STOPS", films, 8)
		for i, place in ipairs(dives.Places.List) do
			row(dl, place.name, nil, ("PLACE %s · %d STUDS DOWN"):format(place.id, -place.y), {
				{ text = "Go", width = 56, onClick = function() call("Dive", "place", place.id) end },
				{ text = "Film", width = 64, onClick = function() call("Dive", "film", place.id) end },
			}, 100 + i)
		end
		local swimmers = {}
		for kind, moves in pairs(dives.Animals) do table.insert(swimmers, { kind, moves.called }) end
		table.sort(swimmers, function(a, b) return a[2] < b[2] end)
		for i, s in ipairs(swimmers) do
			row(dl, s[2], nil, "SEA ANIMAL · SWIMS AND STRIKES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "animal", s[1]) end } }, 130 + i)
		end
]=] }, { 'StarterPlayer.StarterPlayerScripts.AdminClient', [=[
		row(dl, "Glowing fish and jellyfish", nil, "A SCHOOL AND THREE JELLYFISH AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "life") end } }, 6)
]=], [=[
		row(dl, "Glowing fish and jellyfish", nil, "A SCHOOL AND THREE JELLYFISH AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "life") end } }, 6)
		local beasts = {}
		for kind in pairs(dives.Config.Beasts.Kinds) do table.insert(beasts, { text = kind:sub(1, 1):upper() .. kind:sub(2), width = 70, onClick = function() call("Dive", "beast", kind) end }) end
		table.sort(beasts, function(a, b) return a.text < b.text end)
		row(dl, "Large sea animals", nil, "ONE GOES ROUND AHEAD OF YOU", beasts, 7)
		row(dl, "The leviathan of a held place", nil, "SHE HEARS YOU · GO TO A PLACE THAT IS HELD FIRST", { { text = "Listens", width = 80, onClick = function() call("Dive", "heed", 0.5) end }, { text = "Comes", width = 70, onClick = function() call("Dive", "heed", 1) end } }, 9)
		local films = { { text = "All, 5 min", width = 90, onClick = function() call("Dive", "film", "all") end } }
		row(dl, "Film the places under the sea", nil, "13 SECONDS EACH · FRAME RATES IN THE OUTPUT · BACKSPACE STOPS", films, 8)
		for i, place in ipairs(dives.Places.List) do
			row(dl, place.name, nil, ("PLACE %s · %d STUDS DOWN"):format(place.id, -place.y), {
				{ text = "Go", width = 56, onClick = function() call("Dive", "place", place.id) end },
				{ text = "Film", width = 64, onClick = function() call("Dive", "film", place.id) end },
			}, 100 + i)
		end
		local swimmers = {}
		for kind, moves in pairs(dives.Animals) do table.insert(swimmers, { kind, moves.called }) end
		table.sort(swimmers, function(a, b) return a[2] < b[2] end)
		for i, s in ipairs(swimmers) do
			row(dl, s[2], nil, "SEA ANIMAL · SWIMS AND STRIKES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "animal", s[1]) end } }, 130 + i)
		end
]=] }, { 'ReplicatedStorage.ElysiumTheme', [=[
fog = hex("#143A5A"), tint = hex("#6E93A6")]=], [=[
fog = hex("#1F5676"), tint = hex("#7F9FB0")]=] }, { 'ReplicatedStorage.ElysiumTheme', [=[
fog = hex("#080F26"), tint = hex("#4C6478")]=], [=[
fog = hex("#20425C"), tint = hex("#7E97A8")]=] }, { 'ReplicatedStorage.ElysiumTheme', [=[
LampCast = hex("#FF8F45"), Glass]=], [=[
LampCast = hex("#FF8F45"), Eyes = hex("#9CC6D8"), Glass]=] }, { 'ReplicatedStorage.ElysiumTheme', [=[
Lamp = hex("#A3231A"), LampCast]=], [=[
Lamp = hex("#FFB45E"), Iron = hex("#2C2926"), LampCast]=] } }

-- What a hunk adds beside its anchor. Other threads write between the two, so a piece is known by itself and not by its neighbour.
local MARK = "[ElysiumDiving]"
local function own(a, r)
	local piece = r
	if #r > #a and r:sub(1, #a) == a then piece = r:sub(#a + 1) elseif #r > #a and r:sub(-#a) == a then piece = r:sub(1, #r - #a) end
	return string.find(piece, MARK, 1, true) and piece or r
end
-- a piece that another thread has rewritten since: from its first line to its end mark
local function rewritten(src, piece)
	for _, first in ipairs({ [=[
	if target.char:GetAttribute("Swim") then -- [ElysiumDiving] a swimmer is met where the body lies
]=] }) do
		local at = piece:sub(1, #first) == first and string.find(src, first, 1, true)
		local _, last = string.find(src, MARK .. " end\n", at or 1, true)
		if at and last then return at, last end
	end
	return nil
end
-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for _, w in ipairs(WAS) do -- an earlier install of this set: its old lines first
		local at = w[1] == p.path and not string.find(src, w[3], 1, true) and string.find(src, w[2], 1, true)
		if at then
			src = src:sub(1, at - 1) .. w[3] .. src:sub(at + #w[2])
			applied += 1
		end
	end
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		local piece = own(a, r)
		local there = string.find(src, piece, 1, true)
		while there do -- earlier installs wrote the same piece again when another thread's lines had come between: one stays
			local again = string.find(src, piece, there + #piece, true)
			if not again then break end
			src = src:sub(1, again - 1) .. src:sub(again + #piece)
			applied += 1
		end
		if not there and rewritten(src, piece) then
			log(("hunk %d stands in another thread's form, kept: %s"):format(i, p.path))
		elseif not there then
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
local first = not ServerStorage:FindFirstChild("DivingInstallBackup")
local backup = ServerStorage:FindFirstChild("DivingInstallBackup") or Instance.new("Folder")
backup.Name = "DivingInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
if first then -- what stood in the place of a new script comes back with the undo
	for _, n in ipairs(NEW) do
		local was = find(n.path)
		if was then
			local copy = was:Clone()
			copy.Name = n.path
			if copy:IsA("BaseScript") then copy.Disabled = true end
			copy.Parent = backup
		end
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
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
local rv = ServerStorage:FindFirstChild("DivingInstallReport") or Instance.new("StringValue")
rv.Name = "DivingInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[DivingInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


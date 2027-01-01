--!strict
-- Purpose: every number of burning whale oil: how it spreads, burns, drifts, hurts, and how much of it a screen may draw.
-- Dependencies: none (the whirlpool's own numbers come from SeaConfig.Whirls).
-- Public: tables Patch, Limits, Harm, Net, Look, Sheets, Lure. Lengths in studs, times in seconds.

local Config = {}

-- One cask on the water.
Config.Patch = {
	Radius = 75, Long = 1.85, -- half its width; from a moving ship it lies this much longer along her course
	Spread = 5, From = 0.15, -- seconds until it lies full, share of it at the first moment
	Burn = 180, Fade = 40, MostBurn = 360, -- how long one cask burns, the last part in which it shrinks and sinks, and the most that refuelling can give
	Grow = 0.3, MostSize = 1.45, -- n casks in one patch make it n ^ Grow wide, never wider than MostSize
	Blots = 7, BlotAt = 0.62, Blot = 0.52, Main = 1.3, -- pools it consists of: one in the middle, the rest at this share of the radius, each this share wide; the middle one, and the first and last of a wake, are Main times as wide
	Edge = 0.18, -- share of a pool's radius over which the fire's strength rises from nothing
	Gone = 70, -- this near to a whirlpool's middle the throat has swallowed a pool
	Flare = 1.6, FlareFor = 2.8, -- the first seconds after the oil has caught: flames this much taller
}

-- The sheet of oil itself, the same for the eye and for the harm: a dark film first, then the fire runs over it from the cask outwards, tears it into islands, and it goes out from its edges.
Config.Sheet = {
	Full = 2.05, Long = 1.45, -- how far the film reaches, in the patch's radius; how much farther along the ship's course
	Bay = { 150, 46 }, Bays = 0.46, Tongue = { 74, 13 }, Tongues = 0.34, -- its ragged edge, drawn out along her course: length and breadth of the bays and tongues in studs, and how deep they cut, as shares of its reach
	Edge = 0.08, Safe = 0.1, -- share of its reach over which the harm rises from the edge; so near to an edge the fire is seen but does not hurt yet
	Heart = 0.34, HeartEdge = 0.22, Thin = 0.35, -- the tall fire stands inside this share of the reach; outside it the film burns low, and hurts by this share
	Ignite = 1.4, Front = 125, FrontWide = 24, FrontRagged = 60, -- seconds until the cask's fire takes the oil; studs a second the front runs; studs over which the fire rises behind it; how uneven it runs, in studs
	Grow = 2.4, Low = 0.3, LightGrow = 0.9, -- seconds a flame needs to stand up after the front has passed, its size at the front; seconds in which its light sweeps up
	TearFrom = 3, TearFor = 26, Tear = { 92, 24 }, TearFirst = 0.35, Tears = 1, TearWide = 4.5, -- it tears open: from when, how long that takes, how long and broad the pieces are, how far it is torn from the start and in the end, how thin the gaps are (more is thinner)
	Reach = 2.6, -- nothing of it lies farther from the middle than this share of the pools' own reach
}

Config.Limits = {
	World = 48, Ship = 6, Near = 16, NearReach = 2400, -- patches alive in the world, of one ship, and in one part of the sea
	Merge = 45, -- a cask that bursts this near to a patch's middle feeds it instead of making a new one
	Every = 2, -- seconds between two casks of one ship
	Amount = 4, -- most casks in one spill
	Half = 64000, -- the sea is known this far out
}

-- What the server does to whoever is in it.
Config.Harm = {
	Tick = 0.5, Swimmer = 9, -- health a second in full fire
	Above = 14, Below = 10, -- studs over and under the water in which the flames burn a body
	Points = 5, -- places along a hull that are tested, stem to stern
	HullReach = 160, -- half the longest hull and some room: ships farther from the oil are not looked at
	Under = 4, -- studs a second from which a ship counts as under way, and lays her oil along her course
	Admin = 160, -- how far before the admin a test cask bursts
}

Config.Net = { Folder = "OilFires", Prefix = "p" }

-- What one screen draws, for quality 0 to 3.
Config.Look = {
	Flames = { 4, 8, 14, 24 }, -- full flames near the eye, beside the one pillar every patch has
	Each = { 2, 4, 7, 11 }, AheadFrom = 40, AheadWide = 1.4, AheadDeep = 0.55, AheadOff = 0.4, -- flames one fire gets before the next has its turn; what counts as in view: studs past the picture's edge, share of its width, depth as a share of the flame's width, how free of ships
	Pillars = { 8, 10, 12, 12 }, -- patches that get their pillar; the rest are flares
	Flares = 24, -- glows seen from afar
	Marks = { 90, 270, 400, 520 }, -- streaks of burning oil on the water: solid shapes in one mesh, no see-through layer
	Opens = { 4, 6, 10, 14 }, -- streaks for which the sea is asked in one frame
	Lamps = { 1, 1, 2, 3 },
	Area = { 0.55, 0.85, 1.3, 1.7 }, -- all flames and glows together, in full screens; the limits are 0.7, 1, 1.5 and 2, the rest is room for a fast turn of the camera
	Pillared = 0.8, OnePillar = 0.24, OneWall = 0.11, Halos = 0.3, Ease = 0.35, -- share of it the pillars may take together, most of it for a single flame, share for all glows together: one close to the eye is drawn smaller; seconds in which the common size follows
	FlameIn = 800, FlameOut = 950, -- a patch gets full flames inside the first, loses them outside the second
	FarRead = 600, FarTurn = 4, -- farther off than this a patch is worked out anew only every so many frames and drifts in between
	MarkReach = 2600, MarkPatches = 10,
	Rank = 0.25, Fade = 0.45, -- seconds between two choices of what is shown, seconds a flame needs to come or go
	EyeNear = 0.25, EyeFull = 0.75, EyeLeast = 60, -- a flame less deep in the picture than this share of its width would fill the screen and is not drawn, from the second share on it is whole; reckoned with this width at least
	Bob = { 1, 4 }, -- every how many frames a flame near by and one far off takes its height from the water
	NearBob = 500,
	Sheets = { 3, 3, 4, 5 }, Spokes = { 22, 32, 46, 60 }, Rings = { 5, 7, 9, 12 }, SheetTurn = 0.25, SheetNear = 200, SheetOpen = 1500, SheetGreat = 5000, SheetReach = 1100, -- patches near the eye whose film of oil is drawn, corners round it and from the middle out; seconds between two sums of one sheet, spread evenly over the frames, between them it glides; farther off than this the pause grows to twice as long; farther than this from the shore the whole sheet shares what the sea knows of the place (Great: on a coast where the great wave comes in); how far off it is still drawn
	SheetLift = 0.22, SheetRise = 0.0012, SheetSunk = 1.6, SheetFire = 0.16, SheetBright = 0.05, SheetInner = 0.9, SheetMend = { 1, 0.9, 0.8, 0.7 }, SheetRim = 0.045, SheetJag = 0.45, SheetTile = 105, -- studs over the water, more by this share of the distance; where the oil has torn it dives this deep and the sea closes over it; how far in from its torn edge the drawn fire is whole, so that it dies into black oil and not on a straight line; Bright: so far in it already shines in full, so that all that hurts is seen; Inner: where the last ring of corners but one stands, as a share of the film's reach; Mend: how far the torn places are closed for the eye, because between the corners of a coarse net a narrow tear would put out fire that hurts; Rim: this much of the thinnest oil is burnt away once the fire has passed; Jag: how far a corner may stand from its even place, as a share of the way to the next, so that no edge is straight; studs one picture covers
	Licks = { 16, 44, 100, 180 }, LickLife = { 0.6, 1.1 }, LickSize = { 12, 34 }, LickHeat = 0.25, LickTries = 5, LickWays = 4, LickRoom = 16, LickSquash = 0.5, -- low flames alive on all the films together (particles), seconds each lives, half its picture's size in studs, how hot the film must be under it, corners tried for one, emitters they take turns on, studs a hull keeps free of them, how much wider or narrower than its picture one may be
	Lantern = 85, -- how far a ship's own lantern shows the dark oil beside her
	Embers = { 1, 2, 3, 4 }, EmberRate = { 8, 12, 14, 20 }, EmberLife = { 1.6, 3.6 }, EmberUp = 34, EmberWind = 26, EmberReach = 700, -- fires that throw sparks, sparks a second each, seconds they live, studs a second up and with the wind
	Tall = 1.5, Line = 1.12, LineTall = { 2.0, 3.7 }, Steep = 0.72, Great = 3, Wall = 3.3, Small = 1.7, LowTall = 0.17, Foot = 0.06, TiltMost = 0.6, Sink = 0.55, Sunk = 0.3, HullRoom = 0.45, HideReach = 900, HideLow = 0.3, HideSoft = 0.12, Toward = 0.3, TowardMost = 60, TowardShare = 0.4, -- Tall: a flame near by against its picture; Line and LineTall: the long wall over a whole patch, over its seen length and the radius; Steep: a flame is never taller than this share of its width; Great: seats that hold a big flame; Wall, Small: widths of a big one in the heart and a low one on the thin film as shares of the patch's radius, LowTall: height of a low one as a share of its width; Tilt: steepest foot; Sink: seconds in which a flame sinks into its patch, Sunk: its size then; Hull and Hide: room round a hull, how far ships are kept in sight, how low a flame before one gets, how softly; how deep a flame stands in the water; how far it is moved to the eye, as a share of its width, at most so many studs and such a share of the way, so that no wave cuts its foot
	Glow = 5.5, GlowMin = 0.05, GlowClear = 0.62, GlowOut = 0.45, -- the flare: width as a share of the radius, least width as a share of the distance, its transparency by night, and how it thins close by
	-- what the sea paints into its own corners: how strongly a fire shines on the water, how far, how much of it comes from the slope that faces it; how much of it the dark water and the white foam take; Burn, BurnFoam = the glow of water with burning oil on it, BurnPath = the broken path of light from the nearest PathFires fires to the eye, half as strong after PathFade studs; Dark = share of it left beside the camera, all of it between BurnFrom and BurnTo studs, HullFree = studs round a hull that has pushed the oil aside; Swap = studs over which the farthest of them fades for the next; Path = the broken path of light from the nearest PathFires fires to the eye, half as strong after PathFade studs; Dark = share of it left beside the camera, growing to all of it between DarkFrom and DarkTo studs, so that the water round your own ship stays black
	Shine = { Fires = { 5, 7, 9, 12 }, Swap = 150, Power = 1.5, Wide = 1.1, Reach = 1500, Slope = 0.55, Full = 0.75, Water = 1.5, Path = 0.75, PathFires = 3, PathFade = 700, Foam = 2.6, Burn = 0.8, BurnFoam = 1.6, BurnDark = 0.55, BurnFrom = 60, BurnTo = 340, HullFree = 30, Dark = 0.24, DarkFrom = 120, DarkTo = 1000 },
	LampRange = 120, LampUp = 40, LampPower = 24, LampEye = 35, LampReach = 520, -- engine's longest light; LampEye: studs it stands nearer to the eye than the fire, so that the side of a hull you see is lit
	FillAt = 60, FillEye = 0.4, FillUp = 40, FillPower = 34, -- the lamp that stands between what the camera looks at (your ship) and the nearest fires, so that hull and sails are lit from the right side however far the fire; FillEye = how much of its way goes to the eye instead, so that the sides you see are the lit ones
	Flicker = 0.10, FlickerRate = 2.1,
	Mark = { -- the burning oil itself: solid slivers with black water between them
		Each = 14, Slots = 32, Hot = 0.12, Oil = 0.28, -- streaks one patch gets, room for them in a key, share of the pale ones, of the red ones; the rest are glints of its light on the black water
		HotOut = 0.5, OilOut = 0.98, -- how far from a pool's middle they lie, in its radius
		GlintFrom = 110, GlintTo = 800, GlintSide = 1.15, GlintLife = { 1.2, 2.6 }, GlintLeast = 0.03, GlintFull = 0.1, -- a glint opens somewhere before the eye, between these distances and this share of the picture's width; seconds it lasts; light the water must get there, light at which it is whole
		OilLong = { 16, 62 }, OilWide = 0.075, GlintLong = { 5, 24 }, GlintWide = 0.06, Most = 0.15, PathWide = 1.5, PathElse = 0.05, PathShare = 0.85, PathNear = 0.6, Wide = 0.0045, Slim = 0.22, Twin = 2.6, Bend = 1.7, EdgeFrom = 0.94, EdgeTo = 1.2, EdgeStep = 0.02, -- half length in studs, half width as a share of it; never longer than Most of the distance to the eye, PathWide: width of the path of light before a fire in its radius, PathElse: glints outside of it, PathShare: share of them that are looked for in it, PathNear: how wide it still is at the eye, so that they do not bunch there; never thinner than Wide of it, and Slim of that when it points at the eye; every streak is a pair, Twin of its widths apart, bent aside by Bend of its widths; EdgeFrom, EdgeTo: the red ones are threads torn off the film's edge and lie between these shares of its reach; EdgeStep: the reach is asked again when the patch has grown by this share
		Lift = 0.4, Layers = 12, Apart = 0.07, Rise = 0.004, -- studs over the water, heights they are spread over so that none fight for one place, and more by this share of the distance, because the drawn sea is coarser far off
		EyeNear = 45, HullFree = 6, GapMost = 1.2, Past = 1.25, -- gone this near to the eye, whole at twice that; studs a hull keeps free; seconds at most between two questions to the sea, how far one answer may be drawn on
	},
}

-- The pictures: columns and rows, width and height of one frame in pixels, frames, frames a second, height over width on the water. soft = from this quality on one picture melts into the next (two layers); image2, image3 = the frames that follow on the first sheet's; film = the burning oil on the water, a tile. image 0 = not uploaded yet, a plain glow stands in.
Config.Sheets = {
	great = { image = 0, image2 = 0, image3 = 0, cols = 2, rows = 4, w = 512, h = 256, frames = 24, rate = 9, tall = 0.5, soft = 2 },
	film = { image = 0 },
	lick = { image = 0, image2 = 0, up = 0.80, pull = 8 }, -- sixteen moments of a low flame, 4 x 4, played by the particles themselves; image2: the same with other flames, the emitters take them in turn; up: how far their middle stands over the water, in half their size; pull: studs nearer to the eye, so that no wave cuts their feet
	glow = { image = 0 },
}

return Config

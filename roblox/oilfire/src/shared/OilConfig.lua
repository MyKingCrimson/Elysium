--!strict
-- Purpose: every number of burning whale oil: how it spreads, burns, drifts, hurts, and how much of it a screen may draw.
-- Dependencies: none (the whirlpool's own numbers come from SeaConfig.Whirls).
-- Public: tables Patch, Limits, Harm, Net, Look, Sheets, Lure. Lengths in studs, times in seconds.

local Config = {}

-- One cask on the water.
Config.Patch = {
	Radius = 75, Long = 1.85, -- half its width; from a moving ship it lies this much longer along her course
	Spread = 7, From = 0.15, -- seconds until it lies full, share of it at the first moment
	Burn = 180, Fade = 40, MostBurn = 360, -- how long one cask burns, the last part in which it shrinks and sinks, and the most that refuelling can give
	Grow = 0.3, MostSize = 1.45, -- n casks in one patch make it n ^ Grow wide, never wider than MostSize
	Blots = 7, BlotAt = 0.62, Blot = 0.52, Main = 1.3, -- pools it consists of: one in the middle, the rest at this share of the radius, each this share wide; the middle one, and the first and last of a wake, are Main times as wide
	Edge = 0.18, -- share of a pool's radius over which the fire's strength rises from nothing
	Gone = 70, -- this near to a whirlpool's middle the throat has swallowed a pool
	Flare = 1.6, FlareFor = 2.8, -- the first seconds after the oil has caught: flames this much taller
}

-- The sheet of oil itself, the same for the eye and for the harm: a dark film first, then the fire runs over it from the cask outwards, tears it into islands, and it goes out from its edges.
Config.Sheet = {
	Full = 0.95, -- how far it reaches, in the patch's radius
	Bay = 62, Bays = 0.44, Tongue = 21, Tongues = 0.26, -- its ragged edge: size of the bays and tongues in studs, and how deep they cut, as shares of its reach
	Edge = 0.10, -- share of its reach over which the fire rises from the edge
	Ignite = 1.6, Front = 32, FrontWide = 18, FrontRagged = 26, -- seconds until the cask's fire takes the oil; studs a second the front runs; studs over which the fire rises behind it; how uneven it runs, in studs
	Grow = 3.2, Low = 0.3, -- seconds a flame needs to stand up after the front has passed, its size at the front
	TearFrom = 14, TearFor = 30, Tear = 46, Tears = 0.95, TearWide = 7, -- it tears open: from when, how long that takes, how far the gaps lie apart, how deep they cut, how thin they are (more is thinner)
	Reach = 1.25, -- nothing of it lies farther from the middle than this share of the pools' own reach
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
	Each = { 2, 3, 5, 5 }, AheadFrom = 40, AheadWide = 1.4, AheadDeep = 0.55, AheadOff = 0.4, -- flames one fire gets before the next has its turn; what counts as in view: studs past the picture's edge, share of its width, depth as a share of the flame's width, how free of ships
	Pillars = { 8, 10, 12, 12 }, -- patches that get their pillar; the rest are flares
	Flares = 24, -- glows seen from afar
	Marks = { 150, 270, 400, 520 }, -- streaks of burning oil on the water: solid shapes in one mesh, no see-through layer
	Opens = { 4, 6, 10, 14 }, -- streaks for which the sea is asked in one frame
	Lamps = { 1, 1, 2, 3 },
	Area = { 0.55, 0.85, 1.3, 1.7 }, -- all flames and glows together, in full screens; the limits are 0.7, 1, 1.5 and 2, the rest is room for a fast turn of the camera
	Pillared = 0.8, OnePillar = 0.24, OneWall = 0.11, Halos = 0.3, Ease = 0.35, -- share of it the pillars may take together, most of it for a single flame, share for all glows together: one close to the eye is drawn smaller; seconds in which the common size follows
	FlameIn = 800, FlameOut = 950, -- a patch gets full flames inside the first, loses them outside the second
	MarkReach = 2600, MarkPatches = 10,
	Rank = 0.25, Fade = 0.45, -- seconds between two choices of what is shown, seconds a flame needs to come or go
	EyeNear = 0.25, EyeFull = 0.75, EyeLeast = 60, -- a flame less deep in the picture than this share of its width would fill the screen and is not drawn, from the second share on it is whole; reckoned with this width at least
	Bob = { 1, 4 }, -- every how many frames a flame near by and one far off takes its height from the water
	NearBob = 500,
	Sheets = { 2, 3, 4, 5 }, Spokes = { 16, 20, 24, 30 }, Rings = { 4, 5, 6, 8 }, SheetTurn = 0.25, SheetReach = 1100, -- patches near the eye whose film of oil is drawn, corners round it and from the middle out; seconds between two sums of one sheet, between them it glides; how far off it is still drawn
	SheetLift = 0.22, SheetRise = 0.0012, SheetSunk = 1.6, SheetTile = 105, -- studs over the water, more by this share of the distance; where the oil has torn it dives this deep and the sea closes over it; studs one picture covers
	Embers = { 1, 2, 3, 4 }, EmberRate = { 12, 24, 42, 64 }, EmberLife = { 1.6, 3.6 }, EmberUp = 34, EmberWind = 26, EmberReach = 700, -- fires that throw sparks, sparks a second each, seconds they live, studs a second up and with the wind
	Tall = 1.5, Line = 1.12, LineTall = { 2.0, 3.7 }, Steep = 0.72, Great = 6, Wall = 2.5, Small = 1.5, Foot = 0.06, TiltMost = 0.6, Sink = 0.55, Sunk = 0.3, HullRoom = 0.45, HideReach = 900, HideLow = 0.3, HideSoft = 0.12, Toward = 0.3, TowardMost = 60, TowardShare = 0.4, -- Tall: a flame near by against its picture; Line and LineTall: the long wall over a whole patch, over its seen length and the radius; Steep: a flame is never taller than this share of its width; Great: seats that hold a big flame; Wall, Small: widths of a big and a small one as shares of the patch's radius; Tilt: steepest foot; Sink: seconds in which a flame sinks into its patch, Sunk: its size then; Hull and Hide: room round a hull, how far ships are kept in sight, how low a flame before one gets, how softly; how deep a flame stands in the water; how far it is moved to the eye, as a share of its width, at most so many studs and such a share of the way, so that no wave cuts its foot
	Glow = 5.5, GlowMin = 0.05, GlowClear = 0.62, GlowOut = 0.45, -- the flare: width as a share of the radius, least width as a share of the distance, its transparency by night, and how it thins close by
	-- what the sea paints into its own corners: how strongly a fire shines on the water, how far, how much of it comes from the slope that faces it; how much of it the dark water and the white foam take; Burn, BurnFoam = the glow of water with burning oil on it, BurnDark = share of it left beside the camera, all of it between BurnFrom and BurnTo studs, HullFree = studs round a hull that has pushed the oil aside; Swap = studs over which the farthest of them fades for the next; Dark = share of it left beside the camera, growing to all of it between DarkFrom and DarkTo studs, so that the water round your own ship stays black
	Shine = { Fires = { 5, 7, 9, 12 }, Swap = 150, Power = 1.5, Wide = 1.1, Reach = 1500, Slope = 0.55, Full = 0.75, Water = 1.0, Foam = 2.6, Burn = 0.8, BurnFoam = 1.6, BurnDark = 0.55, BurnFrom = 60, BurnTo = 340, HullFree = 30, Dark = 0.1, DarkFrom = 120, DarkTo = 1000 },
	LampRange = 120, LampUp = 34, LampPower = 5, LampReach = 520, -- engine's longest light
	FillAt = 60, FillEye = 0.6, FillUp = 34, FillPower = 14, -- the lamp that stands between what the camera looks at (your ship) and the nearest fires, so that hull and sails are lit from the right side however far the fire; FillEye = how much of its way goes to the eye instead, so that the sides you see are the lit ones
	Flicker = 0.10, FlickerRate = 2.1,
	Mark = { -- the burning oil itself: solid slivers with black water between them
		Each = 30, Slots = 32, Hot = 0.12, Oil = 0.28, -- streaks one patch gets, room for them in a key, share of the pale ones, of the red ones; the rest are glints of its light on the black water
		HotOut = 0.5, OilOut = 0.98, -- how far from a pool's middle they lie, in its radius
		GlintFrom = 150, GlintTo = 900, GlintSide = 1.15, GlintLife = { 1.2, 2.6 }, GlintLeast = 0.03, GlintFull = 0.1, -- a glint opens somewhere before the eye, between these distances and this share of the picture's width; seconds it lasts; light the water must get there, light at which it is whole
		OilLong = { 16, 62 }, OilWide = 0.075, GlintLong = { 10, 44 }, GlintWide = 0.05, Most = 0.15, PathWide = 1.5, PathElse = 0.12, Wide = 0.0045, Slim = 0.22, Twin = 2.6, -- half length in studs, half width as a share of it; never longer than Most of the distance to the eye, PathWide: width of the path of light before a fire in its radius, PathElse: glints outside of it; never thinner than Wide of it, and Slim of that when it points at the eye; every streak is a pair, Twin of its widths apart
		Lift = 0.4, Layers = 12, Apart = 0.07, Rise = 0.004, -- studs over the water, heights they are spread over so that none fight for one place, and more by this share of the distance, because the drawn sea is coarser far off
		EyeNear = 45, HullFree = 6, GapMost = 1.2, Past = 1.25, -- gone this near to the eye, whole at twice that; studs a hull keeps free; seconds at most between two questions to the sea, how far one answer may be drawn on
	},
}

-- The pictures: columns and rows, width and height of one frame in pixels, frames, frames a second, height over width on the water. soft = from this quality on one picture melts into the next (two layers); image2, image3 = the frames that follow on the first sheet's; film = the burning oil on the water, a tile. image 0 = not uploaded yet, a plain glow stands in.
Config.Sheets = {
	great = { image = 0, image2 = 0, image3 = 0, cols = 2, rows = 4, w = 512, h = 256, frames = 24, rate = 9, tall = 0.5, soft = 2 },
	film = { image = 0 },
	glow = { image = 0 },
}

return Config

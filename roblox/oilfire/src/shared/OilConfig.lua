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
	Flare = 1.6, FlareFor = 2.2, -- the first seconds after the cask bursts: flames this much taller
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
	Marks = { 80, 160, 280, 420 }, -- strokes of burning oil on the water: solid shapes in one mesh, no see-through layer
	Opens = { 2, 3, 5, 7 }, -- strokes laid anew in one frame at most
	Lamps = { 1, 1, 2, 3 },
	Area = { 0.55, 0.85, 1.3, 1.7 }, -- all flames and glows together, in full screens; the limits are 0.7, 1, 1.5 and 2, the rest is room for a fast turn of the camera
	Pillared = 0.8, OnePillar = 0.24, OneWall = 0.11, Halos = 0.3, Ease = 0.35, -- share of it the pillars may take together, most of it for a single flame, share for all glows together: one close to the eye is drawn smaller; seconds in which the common size follows
	FlameIn = 800, FlameOut = 950, -- a patch gets full flames inside the first, loses them outside the second
	MarkReach = 2600, MarkPatches = 10,
	Rank = 0.25, Fade = 0.45, -- seconds between two choices of what is shown, seconds a flame needs to come or go
	EyeNear = 0.25, EyeFull = 0.75, EyeLeast = 60, -- a flame less deep in the picture than this share of its width would fill the screen and is not drawn, from the second share on it is whole; reckoned with this width at least
	Bob = { 1, 4 }, -- every how many frames a flame near by and one far off takes its height from the water
	NearBob = 500,
	Line = 1.12, LineTall = { 2.0, 3.7 }, Wall = 2.9, Small = 1.6, Foot = 0.06, TiltMost = 0.6, Sink = 0.55, Sunk = 0.3, HullRoom = 0.45, HideReach = 900, HideLow = 0.3, HideSoft = 0.12, Toward = 0.3, TowardMost = 60, TowardShare = 0.4, -- Line and LineTall: the long wall over a whole patch, over its seen length and the radius; Wall, Small: widths as shares of the pool's radius; Tilt: steepest foot; Sink: seconds in which a flame sinks into its patch, Sunk: its size then; Hull and Hide: room round a hull, how far ships are kept in sight, how low a flame before one gets, how softly; how deep a flame stands in the water; how far it is moved to the eye, as a share of its width, at most so many studs and such a share of the way, so that no wave cuts its foot
	Glow = 5.5, GlowMin = 0.05, GlowClear = 0.62, GlowOut = 0.45, -- the flare: width as a share of the radius, least width as a share of the distance, its transparency by night, and how it thins close by
	-- what the sea paints into its own corners: how strongly a fire shines on the water, how far, how much of it comes from the slope that faces it; how much of it the dark water and the white foam take; Burn, BurnFoam = the burning oil itself, Torn = how ragged it is, TornLong, TornWide = its streaks along and across the stream, BurnDark = share of it left beside the camera, where a broad red floor would hide the water, all of it between BurnFrom and BurnTo studs; the light on the water is broken into glints: studs across one, how many round a whirlpool, studs along one elsewhere, light left between them, light in them, how sparse they are, how fast they change, Hold = how much of a pool stays black between them, HullFree = studs round a hull that has pushed the oil aside; Swap = studs over which the farthest of them fades for the next; Dark = share of it left beside the camera, growing to all of it between DarkFrom and DarkTo studs, so that the water round your own ship stays black
	Shine = { Fires = { 5, 7, 9, 12 }, Swap = 150, Power = 1.5, Wide = 1.1, Reach = 1500, Slope = 0.55, Full = 0.75, Water = 1.0, Foam = 2.6, Burn = 3.2, BurnFoam = 1.2, Torn = 3.4, TornLong = 120, TornWide = 13, Hold = 1.0, BurnDark = 0.55, BurnFrom = 60, BurnTo = 340, GlintWide = 15, GlintRound = 6, GlintLong = 130, GlintLow = 0.12, GlintHigh = 6, GlintHold = 0, GlintDrift = 0.25, HullFree = 30, Dark = 0.25, DarkFrom = 90, DarkTo = 750 },
	LampRange = 120, LampUp = 34, LampPower = 5, LampReach = 520, -- engine's longest light
	FillAt = 60, FillEye = 0.6, FillUp = 34, FillPower = 8, -- the lamp that stands between what the camera looks at (your ship) and the nearest fires, so that hull and sails are lit from the right side however far the fire; FillEye = how much of its way goes to the eye instead, so that the sides you see are the lit ones
	Flicker = 0.10, FlickerRate = 2.1,
	Mark = {
		Oil = 0.65, -- share of the strokes that are burning oil inside a pool; the rest draw its burning edge
		Life = { 0.6, 1.15 }, Lift = 0.4, Rise = 0.004, -- seconds; studs over the water, and more by this share of the distance, because the drawn sea is coarser far off
		OilLong = { 5, 20 }, OilWide = 0.13, RimLong = { 6, 15 }, RimWide = 0.12, Most = 0.07, Wide = 0.0034, -- a stroke is never longer than Most of its distance to the eye, never thinner than Wide of it
		Tries = 4, Seen = 0.62, EyeNear = 170, -- places tried to find one in view, cosine of half the view's width, no stroke nearer to the eye than this: close by they would read as sparks, and the flames show the edge there
	},
}

-- The pictures: columns and rows, width and height of one frame in pixels, frames, frames a second, height over width on the water. image 0 = not uploaded yet, a plain glow stands in.
Config.Sheets = {
	pillar = { image = 0, cols = 5, rows = 10, w = 204, h = 102, frames = 48, rate = 15, tall = 0.5 },
	wall = { image = 0, cols = 6, rows = 8, w = 170, h = 128, frames = 48, rate = 17, tall = 0.75 },
	glow = { image = 0 },
}

return Config

-- Elysium: Ringbearers — client sky: binary suns, phased moon, lighting, clouds
-- Dependencies: WorldTime, WeatherData, ElysiumTheme (Theme.Sky holds every colour), StarSky, FogService.
-- Also starts and steps HorizonRing (the far land painted round the camera, playtest point 17).
-- API: Sky.start(), Sky.stop(), Sky.flash(strength), Sky.directions(), Sky.setQuality(0..3), Sky.cloudLook(), Sky.moonlight(), Sky.giantBehind(at, width, height), Sky.landBehind(at, width, height), Sky.cloudBehind(at, width, height), Sky.rainSide(),
--   Sky.setContribution(name, t) (adds fog through FogService; city gates use it),
--   Sky.visibility(key) (how open the middle of a sky disc is, for LensFX), Sky.setCloudCover(test, near) (CloudCards' cover test and its cards near a direction).
-- Put this ModuleScript in ReplicatedStorage, named "SkySystem".
-- Started by StarterPlayerScripts.WorldClient. Client only.
--
-- What it does every frame
--   * Reads the shared clock (WorldTime) and weather (WeatherData) and writes
--     Lighting.ClockTime. The game clock runs unevenly (long day, short night);
--     Lighting.ClockTime is nudged so the real Roblox sun touches the horizon
--     exactly at 06:00 and 18:00 game time, whatever the latitude does.
--   * Red giant: the real Roblox sun (light and shadows). Its disc is drawn
--     large in screen space on the sun's direction, as a living star painted
--     by SkyPainter (boiling face, a crown of fire, soft shafts):
--     paper-warm when high; below ~8 degrees the lower limb runs into wine and
--     a flat haze band lies along the horizon. Its light is warm and low in
--     saturation. Without EditableImage, plain round discs are drawn instead.
--   * Blue dwarf: a visual-only sky disc, a small white-blue sun with its own
--     swirling face (not a star), its glow half the giant's.
--     It rises CFG.BlueDwarf.Lead game minutes before the red giant and sets
--     the same time after it, on a slightly tilted orbit. While it is up alone
--     the world takes a cool blue tint ("blue hour").
--   * Moon: larger than normal, four phases (crescent, half, gibbous, full),
--     painted by SkyPainter (seas, craters in relief, a splash of rays, tide
--     earthshine) on an EditableImage. Night brightness rises with the phase. If
--     EditableImage is not allowed it falls back to the Sky moon, swapping
--     Sky.MoonTextureId from CFG.Moon.Textures if you upload phase textures.
--   * Weather: cloud cover, cloud colour, brightness, grey wash. How thick the
--     fog is comes from FogService (weather, dawn dew, fog zones); this module
--     adds its night and season shading, the look-up thinning and the colours.
--   * Seasons (WorldTime.state().season): each has its skybox and its own
--     light, haze and saturation (Theme.Sky.Seasons), blended in over the
--     first part of the season.
--   * Stars (StarSky): field, named figures and the two Garden Planets on
--     a sphere that turns with the night and a quarter turn per season, so each
--     season has its own midnight figures. This module turns the sphere and says
--     how strongly it shows; shooting stars cross now and then, many on the
--     first night of a season.
--   * Looking up thins the haze (CFG.LookUp), so fog lies on the land, not in the sky.
--   * Lightning flashes the sky through SkySystem.flash.
--
-- Cities and other places with their own light set
--   Lighting:SetAttribute("SkyOverride", true) on the client; this module then
--   leaves Lighting, Atmosphere and the clock alone until it is cleared.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime"))
local WeatherData = require(ReplicatedStorage:WaitForChild("WeatherData"))
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local StarSky = require(ReplicatedStorage:WaitForChild("StarSky"))
local NightClouds = require(ReplicatedStorage:WaitForChild("NightClouds"))
local FogService = require(ReplicatedStorage:WaitForChild("FogService"))
local PlaceLook = require(ReplicatedStorage:WaitForChild("PlaceLook")) -- a region may have its own sky
local SkyOutline = require(ReplicatedStorage:WaitForChild("SkyOutline"))
local SkyDisc = require(ReplicatedStorage:WaitForChild("SkyDisc"))
local SkyPainter = require(ReplicatedStorage:WaitForChild("SkyPainter"))
local HorizonRing = require(ReplicatedStorage:WaitForChild("HorizonRing"))
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService"))
local WindField = require(ReplicatedStorage:WaitForChild("WindField"))

local Sky = {}

local CFG = {
	-- What hides the suns, the moon, stars and shooting stars: the world in front of them.
	-- Each disc's hard part is cut at the outline of the world: rays find the edge (SkyOutline: a few
	-- columns first, then more only where the edge runs, so a tower's side is exact to a pixel or two)
	-- and strips are laid along it. The wide soft glow fades with the share of the disc left open.
	Occlusion = {
		Distance = 16000, -- studs a ray reaches: far mountains hide a setting sun too
		SeeThrough = 0.6, -- a part at least this transparent (glass, haze boxes, hidden map clouds) does not hide the sky
		PassThrough = 3, -- see-through parts a ray may cross before it gives up
		Step = 0.05, -- studs a ray restarts beyond a see-through part
		Grid = 0.7, -- the quick check: 9 rays, the corner ones at this share of the box's half width ...
		Near = 0.3, -- ... and the four between them at this share: the disc's own rim
		GlowPower = 1.5, -- the open share is raised to this before it dims the glow: a half-hidden sun's glare drops fast
		PerFrame = 1, -- discs re-measured each frame (the one measured longest ago first)
		MaxAge = 0.5, -- seconds after which a still disc is measured again (the world streams in and out)
		Settle = 0.1, -- seconds after which an edge measured on the move is measured finely, once the camera rests
		Moved = 0.2, -- studs the camera moves before a disc is due again
		Turned = 0.05, -- degrees a disc moves across the sky before it is due again
		-- per quality level 0..3, see SkyOutline.Quality: a careful look twice a second while the camera
		-- rests, a quicker one, as it is asked for many times a second, while it moves
		Still = {
			[0] = { Columns = 5, Rows = 5, Fine = 3, Rays = 72 },
			{ Columns = 7, Rows = 5, Fine = 2, Rays = 96 },
			{ Columns = 9, Rows = 7, Fine = 1.5, Rays = 130 },
			{ Columns = 9, Rows = 7, Fine = 1.5, Rays = 160 },
		},
		Moving = {
			[0] = { Columns = 5, Rows = 3, Fine = 3, Rays = 48 },
			{ Columns = 5, Rows = 3, Fine = 2, Rays = 58 },
			{ Columns = 7, Rows = 4, Fine = 2, Rays = 72 },
			{ Columns = 7, Rows = 4, Fine = 2, Rays = 82 },
		},
		StripShare = { [0] = 0.4, 0.6, 0.8, 1 }, -- of a disc's strips, per quality level
		CloudHide = 0.85, -- how much of a star, a shooting star or a sun's wide glow a cloud card in front of it hides at full opacity
		MeteorTries = 6, -- start points tried before a shooting star is skipped (each must see open sky)
		MeteorFade = 20, -- per second: how fast a shooting star goes out behind a roof
		Leaves = { From = 0.2, To = 0.5, Left = 0.04, Ease = 6 }, -- crowns let a few rays slip through: as leaves take this share of a disc's rays, what is left of it fades to `Left`
		Ignore = { "ClientGrass", "ClientWeather", "ClientMist" }, -- workspace folders that never hide the sky
	},
	ShadowSoftness = 0.45, -- red giant: softer shadows than a normal sun
	SpecularBase = 0.3, -- Lighting.EnvironmentSpecularScale when dry
	SpecularWet = 0.65, -- added when the ground is soaked (wet sheen)
	DiffuseBase = 0.6,
	StarCount = 3000, -- Sky.StarCount on a clear moonless night
	RedGiant = {
		AngularSize = 11, -- degrees across the disc
		SkySunAngularSize = 12, -- Sky.SunAngularSize: the Roblox sun stays hidden under the drawn disc (26 stood out as a white halo)
		Brightness = 1.6,
		Strips = 96, -- strips it can be cut into on High (an uncovered disc shows as one); a long hillside needs them all, or its edge is a stair
		-- screen discs cannot add light, so a wine-red disc on a bright pink dusk read as a dark hole
		-- (seen in Play, Dec 17): the core is kept at least this much brighter (luminance 0..1) than the sky's horizon
		Lift = 0.12,
		High = { 0.1, 0.5 }, -- look.Y between which it turns from the red low sun to the sun of the day: red until about 7, full day from 8
		MaxLift = { 0.72, 0.95 }, -- never asked brighter than this, { low, high in the sky }: at .95 a pale dawn burnt the face out to white, and it read as an eye (VFX critic, Dec 24)
		Hold = 0.35, -- power on what fog leaves of the low sun (1 for the sun of the day): half see-through, a pale sky washed its red out
		Clip = 0.6, -- share of the drawn frame cut at the skyline: the disc and its two inner glows
		-- the painted look: layers bottom to top, Size in disc diameters. Tint names a colour in
		-- Theme.Sky.RedGiant.Painted ({dusk, day} pairs, of Alpha too, follow the sun's height); Weight "high"
		-- shows with height, "low" below ~8 degrees; Squash flattens with the low sun; Lift keeps
		-- the core brighter than the horizon (see Lift above). Layers no wider than Clip x Scale
		-- are cut at the skyline, the rest fade with the open share.
		Painted = {
			Scale = 4.4, -- frame size in disc diameters
			Clip = 0.78, -- the shafts and everything inside them are cut at the skyline
			Layers = {
				{ Image = "SunBloom", Size = 8, Tint = "Haze", Alpha = 0.4, Weight = "low", SquashY = 0.13 },
				{ Image = "SunBloom", Size = 9, Tint = { "DuskGlow", "DayHot" }, Alpha = { 0.14, 0.2 } }, -- a wide weak warmth in the sky around it
				{ Image = "SunBloom", Size = 3, Tint = { "DuskGlow", "DayGlow" }, Alpha = { 0.5, 0.75 } }, -- narrow warm corona
				{ Image = "SunRays", Size = 3.4, Tint = { "DuskHot", "DayHot" }, Alpha = 0.12 },
				{ Image = "SunCrown", Size = 2, Tint = { "DuskFlare", "DayFlare" }, Alpha = { 0.55, 0.8 }, Squash = true },
				{ Image = "SunDusk", Size = 1, Alpha = 1, Squash = true },
				{ Image = "SunDay", Size = 1, Alpha = 1, Weight = "high", Squash = true },
				{ Image = "SunLimb", Size = 1, Tint = "Wine", Alpha = 0.35, Weight = "low", Squash = true },
				{ Image = "SunBloom", Size = 1.1, Tint = { "DuskHot", "DayHot" }, Alpha = { 0.3, 0.5 }, Lift = true, Squash = true },
			},
		},
	},
	BlueDwarf = {
		AngularSize = 2.2, -- owner, Dec 17: a bit bigger, a small sun (was 1.3)
		Lead = 42, -- game minutes it rises before / sets after the red giant: with Tilt, a close pair all day, never touching
		Tilt = 9.5, -- degrees its orbit is tilted from the red giant's: close beside it, just clear of the rim (owner, Dec 17: "bring the blue sun closer")
		Brightness = 4,
		Hold = 0.4, -- power on its fade in cloud and haze: half see-through over an orange dusk its blue mixed to grey (VFX critic, Dec 23)
		Strips = 28,
		Clip = 0.45,
		-- glow capped at half the giant's (VFX critic, v4), disc 0.2 of the giant's
		Painted = {
			Scale = 6,
			Clip = 0.34, -- the crown and the face are cut at the skyline
			Layers = {
				{ Image = "DwarfBloom", Size = 6, Tint = "Glow", Alpha = 0.35 },
				{ Image = "DwarfBloom", Size = 2.6, Tint = "Halo", Alpha = 0.6 }, -- its own small cool halo: two suns, not one with a spot
				{ Image = "DwarfRays", Size = 4.5, Tint = "Rays", Alpha = 0.11 },
				{ Image = "DwarfCrown", Size = 2, Tint = "Ring", Alpha = 0.8 },
				{ Image = "DwarfFace", Size = 1, Alpha = 1 },
				{ Image = "SunBloom", Size = 1, Tint = "Hot", Alpha = 0.55 },
			},
		},
	},
	Moon = {
		AngularSize = 7, -- billboard moon, degrees
		SkyAngularSize = 24, -- Sky.MoonAngularSize when the Sky moon is used (default 11)
		Textures = {}, -- optional Sky.MoonTextureId per phase {crescent, half, gibbous, full}
		LitFraction = { 0.22, 0.5, 0.78, 1 }, -- share of the disc lit per phase
		Soft = 0.9, -- share of the disc from which its edge runs out into the glow
		Resolution = 256, -- painted a few rows per frame (Paint.Budget)
		Brightness = 1.4,
		RimWidth = 0.06, -- plain gilt rim on the full moon without EditableImage, as a share of the disc
		Gilt = { Image = "MoonGilt", Size = 1.39, Tint = "GiltRim", Alpha = 0.6 }, -- the full moon's soft gilt glow (Size x its Disc = the moon)
		Strips = 64, -- the moon, its rim and its halo are all cut at the skyline
		-- painted look: a soft bloom halo, stronger with the phase (no hard outer ring)
		Halo = { Image = "MoonHalo", Size = 2.2, Tint = "Halo", Alpha = 0.22 },
		HaloPhase = { 0.08, 0.22 }, -- halo opacity at crescent .. full
		Seed = 5,
		Craters = 90,
		-- pale moonlight in the air round it: one flat card in the world, so whatever stands nearer than
		-- Distance (towers, trees) is dark against it without any ray
		Glow = { Image = "MoonAir", Distance = 1500, Angle = 52, Alpha = { 0.08, 0.3 } }, -- degrees across; opacity at crescent .. full
	},
	-- The moving clouds in front of the suns and the moon (SkyDisc): the body turns see-through where the
	-- cloud is, so the cloud in the world shows there (owner, Dec 23: the sun sits behind the clouds).
	Veil = {
		Budget = 0.0007, -- seconds of this work per frame, for all bodies together
		Rate = 20, -- times a second at most a body follows the clouds; they cross a sun in half a minute or so
		Dense = 1.8, -- power on what shines through: a sun is far brighter than the sky beside it
		-- pixels of the sharp face, of the wide aura and of the cloud's outline, per quality level 0..3
		Face = { [0] = 96, 128, 160, 192 },
		Aura = { [0] = 48, 64, 96, 96 },
		Grid = { [0] = 32, 40, 56, 64 },
		Small = 0.5, -- the blue sun needs this share of them
	},
	-- Painted sky bodies (SkyPainter, sky-bodies v5): pictures painted on the client into
	-- EditableImages, a few rows per frame; identical pictures are painted once and shared.
	Paint = {
		Budget = 0.002, -- seconds of painting per frame until every picture is done (~1.5 s at start)
		LowSun = { 0.02, 0.14 }, -- red giant height (look.Y): the wine hour fades out between these (~1..8 degrees)
		Squash = 0.86, -- the low giant's face, flattened by the thick air
		Images = {
			SunBloom = { Kind = "bloom", Size = 128, Power = 1.8 },
			SunRays = { Kind = "rays", Size = 256, Count = 10, Seed = 5, Wide = 1.7 },
			SunCrown = { Kind = "crown", Size = 320, Disc = 0.5, Arches = 3, Seed = 11 },
			SunDay = { Kind = "face", Size = 320, Seed = 7, Cells = 0.62, Scale = 1.7, Spots = 0.55, Centre = Theme.Sky.RedGiant.Painted.DayCentre, Edge = Theme.Sky.RedGiant.Painted.DayEdge, Rim = Theme.Sky.RedGiant.Painted.DayRim },
			SunDusk = { Kind = "face", Soft = 0.8, Size = 320, Seed = 7, Cells = 0.62, Scale = 1.7, Spots = 0.55, Centre = Theme.Sky.RedGiant.Painted.DuskCentre, Edge = Theme.Sky.RedGiant.Painted.DuskEdge, Rim = Theme.Sky.RedGiant.Painted.DuskRim },
			SunLimb = { Kind = "limb", Size = 128 },
			DwarfBloom = { Kind = "bloom", Size = 128, Power = 2.2 },
			DwarfRays = { Kind = "rays", Size = 256, Count = 8, Seed = 9, Wide = 1.7 },
			DwarfCrown = { Kind = "crown", Size = 128, Disc = 0.5, Arches = 0, Seed = 4 },
			DwarfFace = { Kind = "face", Size = 128, Seed = 21, Cells = 0.7, Scale = 3, Centre = Theme.Sky.BlueDwarf.Painted.Centre, Edge = Theme.Sky.BlueDwarf.Painted.Edge, Rim = Theme.Sky.BlueDwarf.Painted.Rim },
			MoonHalo = { Kind = "bloom", Size = 128, Power = 2.2 },
			MoonAir = { Kind = "corona", Size = 256, Ring = 0.6, Wide = 0.13, Share = 0.26 },
			StarCore = { Kind = "star", Size = 16, Core = 0.35 },
			StarWorld = { Kind = "star", Size = 32, Core = 0.72 },
			StarGlow = { Kind = "starGlow", Size = 64 },
			StarPoints = { Kind = "starPoints", Size = 128 },
			MoonGilt = { Kind = "crown", Size = 128, Disc = 0.72, Arches = 0, Wild = 0, Skin = 0.08, Seed = 3 },
		},
	},
	-- Density, Haze, Offset and StartDistance come from FogService (its Looks);
	-- the sun's glare in the haze stays with the sky.
	Atmosphere = { Glare = 0.14, NightGlare = 0.12 }, -- Glare: low, or a white halo buries the red giant (in-game photos, Dec 17); NightGlare: share of Glare kept at night (it lies over whatever stands in front of the moon: at 0.3 a mist on the castle's tower, VFX critic, Dec 23)
	-- Looking up thins the air, so the fog lies on the land and not in the sky.
	LookUp = { From = 0.02, To = 0.5, Haze = 0.25, Density = 0.7, Speed = 3 }, -- look.Y range; multipliers when looking fully up
	-- Shooting stars: a streak now and then on a clear night, many on the first night of a season.
	Meteors = {
		PerMinute = 2, -- on an ordinary clear night
		ShowerPerMinute = 14, -- on the first night of each season
		Pool = 3, -- most streaks alive at once
		Duration = { 0.45, 0.9 }, -- seconds
		Travel = { 10, 22 }, -- degrees of sky crossed
		Trail = 5, -- degrees of tail
		Width = 2, -- pixels on a 1080-high screen
		Head = 12, -- the glow at its head, in streak widths
		MinHeight = 0.25, -- direction.Y below which none start
		Cone = 55, -- degrees from the view direction in which they appear
	},
	-- The painted sky turns slowly about the vertical, so its clouds drift.
	-- Painted skies (Theme.Sky.Skies), one per weather and time of day plus the
	-- event skies. Roblox cannot blend two skyboxes, so a change is hidden by a
	-- short veil of haze: Rise, Hold and Fall in seconds; Haze is what the
	-- Atmosphere's haze reaches at the peak. Haze alone flattens the sky and
	-- leaves the land clear (seen in Studio), so the veil adds no fog density.
	-- Times: the slot that starts at each hour.
	-- Roblox blacks out the skybox as its own sun sinks (full at sun height 0.18,
	-- black at -0.08, measured). The painted dusk and night skies must stay
	-- visible, so the engine's sun is never let below MinSunY: near the horizon
	-- it waits at that height, and at night it stands in for the moon. The discs
	-- the player sees are drawn by this module at the true positions. FlipAt is
	-- the true sun height at which the light changes from sun to moon; the light
	-- fades out within FlipDip of it so no shadow is seen to jump.
	SkyLit = { MinSunY = 0.2, FlipAt = -0.1, FlipDip = 0.06 },
	SkySet = {
		Veil = { Rise = 5, Hold = 1.2, Fall = 6, Haze = 10 },
		Times = { { 5, "Dawn" }, { 8, "Day" }, { 17, "Dusk" }, { 20, "Night" } },
		StormTint = 0.88, -- the same under a painted storm, for the far land too: in pale fog the mountains shone brighter than the sky
		StormLand = { 0.5, 0.66 }, -- the storm's far land and the haze over it, as shares of that colour: mountains stand dark against the sky
		HazeTint = 0.65, -- how far the fog takes the painted sky's own horizon colour
		HazeSpeed = 0.4, -- how fast (per second) the fog colour follows a new sky
		SwapHazeSpeed = 4, -- the same under the full veil: the old sky's colour has to be gone from the hills before the veil lifts
		PreloadTimeout = 8, -- seconds to wait for the next sky's images before swapping anyway
		BlueHourFrom = 0.5, -- how alone the blue dwarf must be (0..1) for its sky
		Events = { BlueHour = { Clear = true, Cloudy = true }, FullMoon = { Clear = true } }, -- weathers an event sky replaces
		-- A painted sky already shows the weather, so the engine's own cloud deck,
		-- haze and greying step back or they bury the picture (seen in Studio:
		-- cover 0.94 and saturation -0.49 turned the rain skies flat grey).
		Painted = {
			CloudCover = 0.34, -- most the moving engine clouds may cover
			CloudTint = 0.6, -- how far those clouds take the painted sky's haze colour
			WeatherGrey = 0.35, -- share of a weather's desaturation that still applies
			EngineClouds = false, -- the engine's cloud layer; off, because CloudCards draws the moving clouds
		},
	},
	-- lightning's light: safe for people sensitive to flashing (never more than PerSecond brightenings in any second)
	Flash = { PerSecond = 3, Window = 1.05, Fade = 0.3, Most = 1.5, Reduced = 0.33 }, -- Window: the second PerSecond counts in, with a frame or two to spare; Fade: seconds from full to dark; Reduced: share under the player's reduced-motion setting
	SkyTint = 0.4, -- share of the painted sky's haze colour in the outdoor light under a fully grey weather
	GreyDesaturate = 0.28, -- saturation a fully grey weather takes off the grade
	SkyDrift = { DegreesPerMinute = 0.6, Step = 0.02, North = -math.pi / 2 }, -- Step: smallest turn (degrees) worth writing; North: from the world's -Z to the painting's (measured on photos, Dec 24)
	SeasonBlend = 0.25, -- share of a season over which its look fades in
	Stars = {
		MoonDim = 0.35, -- share of star light lost under a full moon
	},
	-- map's cloud parts (workspace.ElysiumMap.Sky.Clouds) follow the weather
	-- the map's own blocky cloud parts: hidden on this client (not removed) while CloudCards draws the clouds
	MapClouds = { Path = { "ElysiumMap", "Sky", "Clouds" }, Hidden = true },
	-- The far land beyond streaming (HorizonRing): tinted here each frame by the hour's light and the fog.
	Horizon = {
		Enabled = true,
		DayLight = 0.85, -- how far the far land's tint goes from the outdoor ambient towards white by day
		Haze = { 0.85, 1 }, -- haze opacity over the far land: clear .. thickest fog
		Quantise = 64, -- tint steps per channel (the panels are only touched when the step changes)
		NightLight = 0.3, -- by night the far land is lit like the moonlit ground in front, not black
		NightFog = 0.7, -- by night the haze over it turns this far to Theme.Sky.Horizon.NightFog
		NightHaze = 0.8, -- haze opacity by night at least this
		SideHaze = 0.8, -- how far a painted sunset's own warm and cool haze tints the far land on its two sides
	},
}
Sky.CFG = CFG

-- Every colour of the sky comes from the design system (Theme.Sky).
local LOOK = Theme.Sky
local KEYS = LOOK.Keys

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function lerp(a, b, t) return a + (b - a) * t end
-- colour rounded to CFG.Horizon.Quantise steps, so slow drifts touch instances rarely
local function quantise(c)
	local q = CFG.Horizon.Quantise
	return Color3.new(math.floor(c.R * q + 0.5) / q, math.floor(c.G * q + 0.5) / q, math.floor(c.B * q + 0.5) / q)
end
local function smoothstep(e0, e1, x)
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end
local function grey(c)
	local l = c.R * 0.3 + c.G * 0.59 + c.B * 0.11
	return Color3.new(l, l, l)
end

local function blendPalette(a, b, t)
	local o = {}
	for k, v in pairs(a) do
		local w = b[k]
		if typeof(v) == "Color3" then o[k] = v:Lerp(w, t) else o[k] = lerp(v, w, t) end
	end
	return o
end

local function nightPalette(moonLight)
	return blendPalette(LOOK.NightDark, LOOK.NightFull, moonLight)
end

local function paletteAt(h, moonLight)
	local night = nightPalette(moonLight)
	for i = 1, #KEYS - 1 do
		local a, b = KEYS[i], KEYS[i + 1]
		if h >= a[1] and h <= b[1] then
			local pa = a[2] == "N" and night or a[2]
			local pb = b[2] == "N" and night or b[2]
			return blendPalette(pa, pb, (h - a[1]) / (b[1] - a[1]))
		end
	end
	return night
end

---------------------------------------------------------------------------
-- Sun path: measured once from Roblox's own sun so the billboards line up
---------------------------------------------------------------------------
local SAMPLES = 96 -- every 15 minutes of Lighting.ClockTime
local sunTable = {}
local riseClock, setClock = 6, 18
local tiltAxis = Vector3.xAxis -- the line between the rising and setting points

-- The suns' lower day path (Dec 31): 40 degrees at noon instead of 67, so everything has a lit and a dark side and a long
-- shadow all day. At the horizon and by night nothing changes: the moon and the stars keep the old path.
-- Client attribute Lighting.LowSun, 1 = on (default), 0 = the high suns of before.
local LOW_LATITUDE = 50
local lowTable = {}
local baseLatitude = Lighting.GeographicLatitude
local function lowSun() return Lighting:GetAttribute("LowSun") ~= 0 end
local function dayLatitude(c)
	local share = math.clamp(((c % 24) - riseClock) / (setClock - riseClock), 0, 1)
	return baseLatitude + (LOW_LATITUDE - baseLatitude) * math.sin(math.pi * share)
end

local function analyticSun(c)
	-- fallback model: east = +X, south = +Z, up = +Y
	local H = math.rad((c - 12) * 15)
	local L = math.rad(Lighting.GeographicLatitude)
	return Vector3.new(-math.sin(H), math.cos(H) * math.cos(L), math.cos(H) * math.sin(L)).Unit
end

local function measureSun()
	local saved = Lighting.ClockTime
	local varied = false
	baseLatitude = Lighting.GeographicLatitude
	for i = 0, SAMPLES do
		Lighting.ClockTime = (i / SAMPLES * 24) % 24
		sunTable[i] = Lighting:GetSunDirection()
		if i > 0 and (sunTable[i] - sunTable[0]).Magnitude > 0.05 then varied = true end
	end
	Lighting.ClockTime = saved
	if not varied then
		for i = 0, SAMPLES do sunTable[i] = analyticSun(i / SAMPLES * 24) end
		warn("[Sky] GetSunDirection did not change with ClockTime; using the built-in sun model")
	end
	-- find where the sun crosses the horizon
	for i = 0, SAMPLES - 1 do
		local a, b = sunTable[i], sunTable[i + 1]
		if a.Y < 0 and b.Y >= 0 then
			riseClock = (i + a.Y / (a.Y - b.Y)) / SAMPLES * 24
		elseif a.Y >= 0 and b.Y < 0 then
			setClock = (i + a.Y / (a.Y - b.Y)) / SAMPLES * 24
		end
	end
	for i = 0, SAMPLES do
		local c = i / SAMPLES * 24
		lowTable[i] = sunTable[i]
		if varied and c > riseClock and c < setClock then
			Lighting.GeographicLatitude = dayLatitude(c)
			Lighting.ClockTime = c
			lowTable[i] = Lighting:GetSunDirection()
		end
	end
	Lighting.GeographicLatitude = baseLatitude
	Lighting.ClockTime = saved
	local riseDir = sunTable[math.floor(riseClock / 24 * SAMPLES + 0.5) % SAMPLES]
	local setDir = sunTable[math.floor(setClock / 24 * SAMPLES + 0.5) % SAMPLES]
	local axis = Vector3.new(riseDir.X - setDir.X, 0, riseDir.Z - setDir.Z)
	if axis.Magnitude > 0.1 then tiltAxis = axis.Unit end
	local east = riseDir.X > 0.3
	print(("[Sky] Roblox sun rises at %.2f and sets at %.2f (ClockTime); rises towards %s %s"):format(
		riseClock, setClock, tostring(Vector3.new(math.floor(riseDir.X * 100) / 100, 0, math.floor(riseDir.Z * 100) / 100)),
		east and "(+X = east, as the map expects)" or "(NOT +X: check world east)"))
	Sky.measured = { rise = riseClock, set = setClock, risesEast = east }
end

local litMorning, litEvening = 7, 17 -- first and last ClockTime with the sun at MinSunY
local lowMorning, lowEvening = 7, 17 -- the same on the lower path

local function measureLitClocks()
	local minY = CFG.SkyLit.MinSunY
	local noon = (riseClock + setClock) / 2
	for i = 0, SAMPLES * 4 do
		local c = riseClock + (noon - riseClock) * i / (SAMPLES * 4)
		local f = (c % 24) / 24 * SAMPLES
		local k = math.floor(f)
		if sunTable[k]:Lerp(sunTable[math.min(k + 1, SAMPLES)], f - k).Unit.Y >= minY then
			litMorning, litEvening = c, setClock - (c - riseClock)
			return
		end
	end
	litMorning, litEvening = noon, noon
end

local function sunDirAt(c)
	local f = (c % 24) / 24 * SAMPLES
	local i = math.floor(f)
	local a, b = sunTable[i], sunTable[math.min(i + 1, SAMPLES)]
	return a:Lerp(b, f - i).Unit
end

-- where the suns stand by day; sunDirAt stays the path of the moon and the stars
local function dayDirAt(c)
	if not lowSun() then return sunDirAt(c) end
	local f = (c % 24) / 24 * SAMPLES
	local i = math.floor(f)
	return lowTable[i]:Lerp(lowTable[math.min(i + 1, SAMPLES)], f - i).Unit
end
local function measureLowClocks()
	lowMorning, lowEvening = litMorning, litEvening
	local noon = (riseClock + setClock) / 2
	for i = 0, SAMPLES * 4 do
		local c = riseClock + (noon - riseClock) * i / (SAMPLES * 4)
		local f = (c % 24) / 24 * SAMPLES
		local k = math.floor(f)
		if lowTable[k]:Lerp(lowTable[math.min(k + 1, SAMPLES)], f - k).Unit.Y >= CFG.SkyLit.MinSunY then
			lowMorning, lowEvening = c, setClock - (c - riseClock)
			return
		end
	end
end

-- A sky clock (where a body truly is) -> the nearest clock at which that
-- body is at least MinSunY high.
local function litClock(c)
	c %= 24
	if sunDirAt(c).Y >= CFG.SkyLit.MinSunY then return c end
	local noon = (riseClock + setClock) / 2
	return ((c - noon) % 24 > 12) and litMorning or litEvening
end

-- True sun clock -> the ClockTime given to the engine, and 0..1 how much
-- direct light survives the sun-to-moon change.
local function engineClock(c)
	local y = dayDirAt(c).Y
	local L = CFG.SkyLit
	local dip = smoothstep(0, L.FlipDip, math.abs(y - L.FlipAt))
	if y >= L.FlipAt then
		if not lowSun() then return litClock(c), dip, y >= L.MinSunY end
		return if y >= L.MinSunY then c % 24 elseif (c - (riseClock + setClock) / 2) % 24 > 12 then lowMorning else lowEvening, dip, y >= L.MinSunY, true
	end
	return litClock(c + 12), dip, false
end

-- Game clock -> Lighting.ClockTime, so the sun is on the horizon at 06:00 and 18:00.
local function sunClockFor(g)
	local ds, de = WorldTime.CFG.DayStart, WorldTime.CFG.DayEnd
	local since = (g - ds) % 24
	local dayLen = de - ds
	if since < dayLen then
		return (riseClock + since / dayLen * (setClock - riseClock)) % 24
	end
	local nightReal = riseClock + 24 - setClock
	return (setClock + (since - dayLen) / (24 - dayLen) * nightReal) % 24
end

-- The blue dwarf's day runs from DayStart - Lead to DayEnd + Lead. Map its
-- clock onto the red giant's path, then tilt the orbit about the line between
-- the rising and setting points (which leaves those points where they are).
local function blueDirAt(g)
	local ds, de = WorldTime.CFG.DayStart, WorldTime.CFG.DayEnd
	local lead = CFG.BlueDwarf.Lead / 60
	local bs, be = ds - lead, de + lead
	local since = (g - bs) % 24
	local dayLen = be - bs
	local eq
	if since < dayLen then
		eq = ds + since / dayLen * (de - ds)
	else
		eq = de + (since - dayLen) / (24 - dayLen) * (24 - (de - ds))
	end
	local dir = dayDirAt(sunClockFor(eq))
	return (CFrame.fromAxisAngle(tiltAxis, math.rad(CFG.BlueDwarf.Tilt)) * dir).Unit
end

---------------------------------------------------------------------------
-- Sky discs
-- Drawn in screen space (a ScreenGui behind all other UI) at the projected
-- direction of each body. 3D billboards out at sky distance get swallowed by
-- the Atmosphere (they turned into dark grey discs in testing); screen-space
-- discs are never fogged, but nothing hides them either. So rays measure the
-- world in front: each disc's hard part lies in vertical strips that show only
-- the stretch the rays find open (a sun half behind a hill is cut at the
-- hill's line), and the soft outer glow fades with the share left open. A
-- cloud card in front dims the whole disc (CloudCards hands over its test
-- through Sky.setCloudCover).
---------------------------------------------------------------------------
local OCC = CFG.Occlusion
local bodies = {}
local bodyOrder = {} -- every disc, for the measuring turn
local bodyKeys = { red = "RedGiant", blue = "BlueDwarf", moon = "Moon" } -- Sky.directions() names
local screen -- the ScreenGui
local occParams = RaycastParams.new()
occParams.FilterType = Enum.RaycastFilterType.Exclude
occParams.IgnoreWater = true
occParams.CollisionGroup = "SkyRay" -- sees the crowns of group SkyShade too, which no other ray in the game meets
local occQuality = 2 -- index of OCC.Still and OCC.Moving
local moonDirNow, moonOnClouds, nightOnClouds = Vector3.yAxis, 0, 0 -- for the cloud cards
local coverTest = nil -- function(origin, direction): 0..1, set by CloudCards
local cloudsNear = nil -- function(origin, direction, angle): the cards there, set by CloudCards
local cosTurned = math.cos(math.rad(OCC.Turned))

local TREES = { Leaves = true, LeafCloud = true, Crown = true, Trunk = true, ArchTree = true, RingTree = true } -- part names
local asked, leafy = 0, 0 -- rays since a disc's measuring began, and those that ended in a crown

-- Is the sky in this direction behind the world? See-through parts (glass,
-- the hidden map clouds, invisible zone boxes) are crossed, not counted.
local function skyBlocked(origin, dir)
	-- the painted far land is no ray target; it answers from its own skyline
	if CFG.Horizon.Enabled and HorizonRing.blocked(dir) then return true end
	local reach = OCC.Distance
	for _ = 1, OCC.PassThrough do
		local hit = workspace:Raycast(origin, dir * reach, occParams)
		if not hit then return false end
		local part = hit.Instance
		-- a tree of a drawn clump is hidden here (modifier 1) because the clump stands in its place: it still shades
		local tree = TREES[part.Name] or part.CollisionGroup == "SkyShade"
		local clear = 1 - (1 - part.Transparency) * (if tree then 1 else 1 - part.LocalTransparencyModifier)
		if clear < OCC.SeeThrough then
			if tree then leafy += 1 end
			return true
		end
		local moved = hit.Distance + OCC.Step
		reach -= moved
		if reach <= 0 then return false end
		origin += dir * moved
	end
	return true
end

-- How much of the sky in this direction a cloud card covers, 0..1.
local function cloudCover(origin, dir)
	return if coverTest then coverTest(origin, dir) else 0
end

-- The same for the clouds painted into the sky itself: 0..1 from NightClouds, turned with the painting.
local paintedMap: string? = nil -- of the sky that is up now
local paintedTurn = 0 -- radians the painting has turned (SkyDrift)
local rainNow: Vector3? = nil -- the way to the painted storm's veil of rain
local giantsNow: { { number } }? = nil -- the lone giant clouds painted into it
local function paintedCover(dir)
	local map = paintedMap
	if not map or dir.Y < 0 then return 0 end
	local row = math.floor(math.deg(math.asin(math.min(dir.Y, 1))) / NightClouds.Top * NightClouds.H)
	if row >= NightClouds.H then return 0 end
	local turn = (math.atan2(dir.X, -dir.Z) + paintedTurn + CFG.SkyDrift.North) / (2 * math.pi) % 1
	local at = row * NightClouds.W + math.min(math.floor(turn * NightClouds.W), NightClouds.W - 1) + 1
	return (string.byte(map, at) - NightClouds.First) / (NightClouds.Levels - 1)
end

-- For the suns and the moon: the same with soft steps between the points of the map, for a direction of any length.
local function paintedVeil(x, y, z)
	local map = paintedMap
	if not map then return 0 end -- just under the horizon the lowest row goes on: a sun's glow reaches down there
	local W, H = NightClouds.W, NightClouds.H
	local v = math.max(math.deg(math.atan2(y, math.sqrt(x * x + z * z))) / NightClouds.Top * H - 0.5, 0)
	if v >= H - 1 then return 0 end
	local u = ((math.atan2(x, -z) + paintedTurn + CFG.SkyDrift.North) / (2 * math.pi) % 1) * W - 0.5
	local iu, iv = math.floor(u), math.floor(v)
	local fu, fv = u - iu, v - iv
	local a, b = iv * W + iu % W + 1, iv * W + (iu + 1) % W + 1
	local a0, b0, a1, b1 = string.byte(map, a), string.byte(map, b), string.byte(map, a + W), string.byte(map, b + W)
	return ((a0 + (b0 - a0) * fu) * (1 - fv) + (a1 + (b1 - a1) * fu) * fv - NightClouds.First) / (NightClouds.Levels - 1)
end

local function starCover(origin, dir)
	return 1 - (1 - paintedCover(dir)) * (1 - cloudCover(origin, dir))
end

local function makeBody(name, deg, scale, brightness)
	local gui = Instance.new("Frame")
	gui.Name = name
	gui.BackgroundTransparency = 1
	gui.BorderSizePixel = 0
	gui.Visible = false
	local b = {
		name = name,
		gui = gui,
		layers = {},
		stale = false, -- its layers changed since they were last laid into its pictures
		veiledAt = -math.huge, -- os.clock() of the last look at the clouds
		scale = scale,
		deg = deg,
		brightness = brightness,
		px = 0, -- frame size in pixels
		share = 1, -- measured share of the disc left open
		shareShown = 1, -- eased, for the glow
		middle = 1, -- how open the disc's middle and rim are, for the lens flares: 0 once the middle is covered
		cover = 0, -- cloud card cover in front, 0..1
		leaves = 0, -- how much tree crowns are in the way, 0..1 (measured) ...
		veil = 0, -- ... and eased, as it is drawn
		pending = 0, -- pictures still being painted (hidden until 0)
		measured = -math.huge, -- os.clock() of the last measure
	}
	bodies[name] = b
	table.insert(bodyOrder, b)
	return b
end

local function discFrame(frac, color, transparency, parent)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(frac, frac)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = parent
	return f
end

-- What an uncovered disc shows: its whole box, in one strip.
local WHOLE = { from = 0, to = 1, top = 0, bottom = 1 }

-- The part of a disc cut at the skyline: a box of `frac` of the frame, in
-- at most `count` vertical strips. Each strip clips its own copy of the box's content,
-- slid so the copies line up into one picture.
local function addClip(b, frac, count)
	local box = Instance.new("Frame")
	box.Name = "Skyline"
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.Parent = b.gui
	local strips = table.create(count)
	for i = 1, count do
		local strip = Instance.new("Frame")
		strip.BackgroundTransparency = 1
		strip.BorderSizePixel = 0
		strip.ClipsDescendants = true
		strip.Visible = false -- until layoutClip lays it
		strip.Parent = box
		local inner = Instance.new("Frame")
		inner.BackgroundTransparency = 1
		inner.BorderSizePixel = 0
		inner.Parent = strip
		strips[i] = { frame = strip, inner = inner }
	end
	b.clip = { frac = frac, box = box, strips = strips, runs = { WHOLE }, runSize = 1, used = 0, size = 0, offset = 0 }
end

-- A soft disc of the given share of the body's frame. Inside the clip box when
-- it fits there (the skyline cuts it), otherwise a glow that fades.
local function addLayer(b, frac, color, transparency)
	local l = { frames = {}, base = transparency, glow = true, image = false, weight = 1 }
	if b.clip and frac <= b.clip.frac + 1e-6 then
		l.glow = false
		for _, strip in ipairs(b.clip.strips) do
			table.insert(l.frames, discFrame(frac / b.clip.frac, color, transparency, strip.inner))
		end
	else
		l.frames[1] = discFrame(frac, color, transparency, b.gui)
	end
	table.insert(b.layers, l)
	return l
end

local function luminance(c)
	return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
end

-- The shade's settings (Theme.Sky.Shade) at this hour.
local function shadeAt(h)
	local S = LOOK.Shade
	for i = 1, #S.Hours - 1 do
		local a, b = S.Hours[i], S.Hours[i + 1]
		if h >= a[1] and h <= b[1] then
			return if a[2] == b[2] then S[a[2]] else blendPalette(S[a[2]], S[b[2]], (h - a[1]) / (b[1] - a[1]))
		end
	end
	return S.Night
end

-- A tint made as bright as the given colour.
local function asBright(tint, color)
	local l = luminance(color) / math.max(luminance(tint), 0.05)
	return Color3.new(math.min(1, tint.R * l), math.min(1, tint.G * l), math.min(1, tint.B * l))
end

-- The same colour, brightened until its luminance reaches `want`; when a channel tops
-- out, the rest of the light comes from a step towards white.
local function atLeast(c, want)
	local l = luminance(c)
	if l >= want then return c end
	local f = want / math.max(l, 0.01)
	local out = Color3.new(math.min(1, c.R * f), math.min(1, c.G * f), math.min(1, c.B * f))
	local short = want - luminance(out)
	if short > 0 then
		out = out:Lerp(Color3.new(1, 1, 1), math.clamp(short / (1 - luminance(out)), 0, 1))
	end
	return out
end

local function setLayerColor(l, color)
	for _, f in ipairs(l.frames) do
		f.BackgroundColor3 = color
	end
end

-- A picture of the given share of the frame inside the clip box (the moon).
local function addClipImage(b, frac)
	b.images = {}
	for _, strip in ipairs(b.clip.strips) do
		local img = Instance.new("ImageLabel")
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Position = UDim2.fromScale(0.5, 0.5)
		img.Size = UDim2.fromScale(frac / b.clip.frac, frac / b.clip.frac)
		img.BackgroundTransparency = 1
		img.ZIndex = #b.layers + 1 -- over the gilt behind it
		img.Parent = strip.inner
		table.insert(b.images, img)
	end
end

---------------------------------------------------------------------------
-- Painted pictures (SkyPainter -> EditableImage), shared by name
---------------------------------------------------------------------------
local paintOk = nil -- EditableImage allowed here? probed once
local painted = {} -- [name] = { job, image, content, waiting = { {labels, body} } }
local paintQueue = {} -- entries still painting, oldest first

local function canPaint()
	if paintOk == nil then
		local ok, err = pcall(function()
			local probe = AssetService:CreateEditableImage({ Size = Vector2.new(4, 4) })
			assert(probe, "no EditableImage")
			probe:Destroy()
		end)
		paintOk = ok
		if not ok then
			warn("[Sky] EditableImage unavailable, the suns use plain discs and the moon the Sky moon: " .. tostring(err))
		end
	end
	return paintOk
end

-- Show picture `name` on these labels (now, or once painted). A body waiting on it stays hidden.
local function useImage(name, labels, body, spec)
	local entry = painted[name]
	if not entry then
		spec = spec or CFG.Paint.Images[name]
		entry = { job = SkyPainter.job(spec.Kind, spec.Size, spec), waiting = {} }
		painted[name] = entry
		table.insert(paintQueue, entry)
	end
	if entry.content then
		for _, label in ipairs(labels) do label.ImageContent = entry.content end
		return
	end
	table.insert(entry.waiting, { labels = labels, body = body })
	if body then body.pending += 1 end
end

local function finishImage(entry)
	local job = entry.job
	entry.job = nil
	entry.pixels, entry.size = job.buffer, job.size -- SkyDisc lays the bodies from them
	local ok, img = pcall(function()
		local e = AssetService:CreateEditableImage({ Size = Vector2.new(job.size, job.size) })
		assert(e, "no EditableImage")
		e:WritePixelsBuffer(Vector2.zero, Vector2.new(job.size, job.size), job.buffer)
		return e
	end)
	if ok then
		entry.image = img
		entry.content = Content.fromObject(img)
	else
		warn("[Sky] could not make a sky picture (" .. job.kind .. "): " .. tostring(img))
	end
	for _, w in ipairs(entry.waiting) do
		if entry.content then
			for _, label in ipairs(w.labels) do label.ImageContent = entry.content end
		end
		if w.body then
			w.body.pending -= 1
			w.body.stale = true
			w.body.lastFade = nil
		end
	end
	table.clear(entry.waiting)
end

-- Paint for at most CFG.Paint.Budget seconds this frame.
local function pumpPainter()
	if #paintQueue == 0 then return end
	local deadline = os.clock() + CFG.Paint.Budget
	while paintQueue[1] do
		if not SkyPainter.step(paintQueue[1].job, deadline) then return end
		finishImage(table.remove(paintQueue, 1))
		if os.clock() > deadline then return end
	end
end

local function clearPainted()
	for _, entry in pairs(painted) do
		if entry.image then entry.image:Destroy() end
	end
	table.clear(painted)
	table.clear(paintQueue)
end

local function imageLabel(size, parent, z)
	local img = Instance.new("ImageLabel")
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromScale(size, size)
	img.BackgroundTransparency = 1
	img.ImageTransparency = 1
	img.ZIndex = z
	img.Parent = parent
	return img
end

-- One painted layer (spec from CFG.*.Painted.Layers). Inside the clip box when it fits.
local function addImageLayer(b, spec)
	local frac = spec.Size / b.scale
	local l = { frames = {}, base = 1 - (if type(spec.Alpha) == "table" then spec.Alpha[2] else spec.Alpha), glow = true, image = true, weight = 1, spec = spec, size = frac }
	local z = #b.layers + 1
	if b.clip and frac <= b.clip.frac + 1e-6 then
		-- laid into the body's two pictures, see layDisc
		l.glow, l.cut, l.r, l.g, l.b, l.squash = false, true, 1, 1, 1, 1
		b.stale = true
	else
		l.frames[1] = imageLabel(frac, b.gui, z)
	end
	if spec.SquashY then
		for _, f in ipairs(l.frames) do f.Size = UDim2.fromScale(l.size, l.size * spec.SquashY) end
	end
	l.picture = spec.Image
	if spec.Image then useImage(spec.Image, l.frames, b) end
	table.insert(b.layers, l)
	return l
end

-- A painted body: its glows, then its clip box, then the layers cut at the skyline.
local function buildPainted(b, look, count)
	local P = look.Painted
	for _, spec in ipairs(P.Layers) do
		if not b.clip and spec.Size / b.scale <= P.Clip + 1e-6 then
			addClip(b, P.Clip, count)
			b.clip.box.ZIndex = #b.layers + 1
		end
		addImageLayer(b, spec)
	end
end

-- Tints, weights and the low sun's squash of a painted body. high 0..1 (sun height),
-- low 0..1 (the wine hour), skyLight = the horizon's luminance (for Lift).
local function paintedLook(b, high, low, skyLight)
	local pal = b.palette
	local squash = lerp(1, CFG.Paint.Squash, low)
	for _, l in ipairs(b.layers) do
		local spec = l.spec
		if spec then
			if type(spec.Alpha) == "table" then l.base = 1 - lerp(spec.Alpha[1], spec.Alpha[2], high) end
			l.weight = if spec.Weight == "high" then high elseif spec.Weight == "low" then low else 1
			if spec.Tint then
				local c = if type(spec.Tint) == "table" then pal[spec.Tint[1]]:Lerp(pal[spec.Tint[2]], high) else pal[spec.Tint]
				if spec.Lift then c = atLeast(c, math.min(lerp(CFG.RedGiant.MaxLift[1], CFG.RedGiant.MaxLift[2], high), skyLight + CFG.RedGiant.Lift)) end
				l.r, l.g, l.b = c.R, c.G, c.B
				for _, f in ipairs(l.frames) do f.ImageColor3 = c end
			end
			if spec.Squash then
				l.squash = squash
				local size = UDim2.fromScale(l.size, l.size * squash)
				for _, f in ipairs(l.frames) do f.Size = size end
			end
		end
	end
	b.lastFade = nil
	b.stale = true
end

---------------------------------------------------------------------------
-- The body as two pictures with the moving clouds cut out of them (SkyDisc)
---------------------------------------------------------------------------
-- Makes the pictures for this quality level and shows them in every strip.
local function buildDisc(b)
	local V, q = CFG.Veil, occQuality
	local share = if b.name == "BlueDwarf" then V.Small else 1
	local box = b.clip.frac * b.scale
	local disc = SkyDisc.new({ Box = box, Face = V.Face[q] * share, Aura = V.Aura[q] * share, Grid = V.Grid[q] * share, Dense = V.Dense })
	local images = {}
	for i, pic in ipairs({ disc.aura, disc.face }) do
		local ok, img = pcall(function()
			return assert(AssetService:CreateEditableImage({ Size = Vector2.new(pic.n, pic.n) }), "no EditableImage")
		end)
		if not ok then
			warn("[Sky] could not make a sky body's picture: " .. tostring(img))
			for _, made in ipairs(images) do made:Destroy() end
			return
		end
		images[i] = img
	end
	if b.discImages then
		for _, img in ipairs(b.discImages) do img:Destroy() end
	end
	if not b.discLayers then
		b.discLayers = {}
		for i, pic in ipairs({ disc.aura, disc.face }) do
			local l = { frames = {}, base = 0, glow = false, image = true, weight = 1 }
			for _, strip in ipairs(b.clip.strips) do
				table.insert(l.frames, imageLabel(pic.span / box, strip.inner, i))
			end
			b.discLayers[i] = l
			table.insert(b.layers, l)
		end
	end
	for i, l in ipairs(b.discLayers) do
		local content = Content.fromObject(images[i])
		for _, f in ipairs(l.frames) do f.ImageContent = content end
	end
	b.disc, b.discImages = disc, images
	b.stale, b.lastFade = true, nil
end

-- Hands the body's layers over as they look now.
local function layDisc(b)
	local layers = {}
	for _, l in ipairs(b.layers) do
		local entry = l.cut and painted[l.picture]
		if entry and entry.pixels then
			table.insert(layers, {
				pixels = entry.pixels, n = entry.size, size = l.spec.Size,
				r = l.r, g = l.g, b = l.b, alpha = (1 - l.base) * l.weight, squash = l.squash,
			})
		end
	end
	b.stale = false
	SkyDisc.compose(b.disc, layers)
end

local discTurn = 0
local function stepDiscs(cam, now)
	local V = CFG.Veil
	local deadline = os.clock() + V.Budget
	local cf = cam.CFrame
	for _ = 1, #bodyOrder do
		discTurn = discTurn % #bodyOrder + 1
		local b = bodyOrder[discTurn]
		local disc = b.disc
		if disc then
			if b.stale and b.pending == 0 then layDisc(b) end
			if not disc.busy and b.inView and b.shown and now - b.veiledAt > 1 / V.Rate then
				b.veiledAt = now
				local radius = b.deg / cam.FieldOfView * math.tan(math.rad(cam.FieldOfView / 2))
				local clouds = if cloudsNear then cloudsNear(cf.Position, b.dir, math.atan(radius * disc.spec.Box * math.sqrt(2))) else {}
				SkyDisc.veil(disc, { dir = b.dir, right = cf.RightVector, up = cf.UpVector, look = cf.LookVector, radius = radius, painted = if paintedMap then paintedVeil else nil }, clouds)
			end
			if SkyDisc.step(disc, deadline) then
				for i, pic in ipairs({ disc.aura, disc.face }) do
					b.discImages[i]:WritePixelsBuffer(Vector2.zero, Vector2.new(pic.n, pic.n), pic.shown)
				end
			end
			if os.clock() > deadline then return end
		end
	end
end

-- Strips along the outline, in whole pixels, so neighbouring strips meet without a seam.
-- The runs were measured in a box `runSize` wide; an uncovered or covered disc uses 1 or 0 strips.
local function layoutClip(b)
	local clip = b.clip
	local size = clip.size
	local k = size / clip.runSize
	local used = 0
	for _, run in ipairs(clip.runs) do
		local x0, x1 = math.floor(run.from * k + 0.5), math.floor(run.to * k + 0.5)
		local y0, y1 = math.floor(run.top * k + 0.5), math.floor(run.bottom * k + 0.5)
		if y1 > y0 and x1 > x0 then
			used += 1
			local strip = clip.strips[used]
			strip.frame.Visible = true
			strip.frame.Position = UDim2.fromOffset(x0, y0)
			strip.frame.Size = UDim2.fromOffset(x1 - x0, y1 - y0)
			strip.inner.Position = UDim2.fromOffset(-x0, -y0)
			strip.inner.Size = UDim2.fromOffset(size, size)
		end
	end
	for i = used + 1, clip.used do
		clip.strips[i].frame.Visible = false
	end
	if used > clip.used then b.lastFade = nil end -- strips that were hidden missed the last fade
	clip.used = used
end

local function setFade(b, visible)
	-- visible 0..1; the cut part fades with it, the glow also with the open share
	local behind = 1 - OCC.CloudHide * b.cover
	if not b.disc then visible *= behind end -- a plain disc fades as a whole, the pictures have the cloud cut out
	visible *= 1 - (1 - OCC.Leaves.Left) * b.veil
	if (if b.disc then not b.disc.composed else b.pending > 0) then visible = 0 end -- its pictures are still being painted
	local glow = visible * b.shareShown ^ OCC.GlowPower * (if b.disc then behind else 1)
	if b.lastFade and math.abs(b.lastFade - visible) < 0.004 and math.abs(b.lastGlow - glow) < 0.004 then return end
	b.lastFade, b.lastGlow = visible, glow
	for _, l in ipairs(b.layers) do
		if l.cut then continue end
		local t = 1 - (1 - l.base) * (if l.glow then glow else visible) * l.weight
		for i = 1, if l.glow then 1 else b.clip.used do -- hidden strips are left alone
			local f = l.frames[i]
			if l.image then f.ImageTransparency = t else f.BackgroundTransparency = t end
		end
	end
	if b.images then
		for i = 1, b.clip.used do
			b.images[i].ImageTransparency = 1 - visible
		end
	end
	b.shown = visible > 0.01
end

local function openAt(cam, origin, x, y)
	asked += 1
	return not skyBlocked(origin, cam:ViewportPointToRay(x, y).Direction)
end

-- Measure one disc: a quick 9-ray check, and its outline only when it is partly hidden
-- (or was a moment ago: the corona may still touch a wall the quick rays miss).
local function measureBody(b, cam, now)
	local origin = cam.CFrame.Position
	local moving = b.camAt ~= nil and (origin - b.camAt).Magnitude > OCC.Moved
	local clip = b.clip
	local size = clip.size
	local half = size / 2
	local cx, cy = b.boxLeft + half, b.boxTop + half
	local open, near, centre = 0, 0, false
	asked, leafy = 0, 0
	for gy = -1, 1 do
		for gx = -1, 1 do
			local corner = gx ~= 0 and gy ~= 0
			local r = half * (if corner then OCC.Grid else OCC.Near)
			if not openAt(cam, origin, cx + gx * r, cy + gy * r) then continue end
			open += 1
			if gx == 0 and gy == 0 then centre = true elseif not corner then near += 1 end
		end
	end
	b.middle = if centre then near / 4 else 0
	if (open == 9 or open == 0) and not b.partly then
		clip.runs, clip.runSize = if open == 9 then { WHOLE } else {}, 1
		b.share = open / 9
	else
		local left, top = b.boxLeft, b.boxTop
		local look = (if moving then OCC.Moving else OCC.Still)[occQuality]
		local columns = SkyOutline.measure(function(x, y)
			return openAt(cam, origin, left + x, top + y)
		end, size, look)
		clip.runs, b.share = SkyOutline.strips(columns, size, math.ceil(#clip.strips * OCC.StripShare[occQuality]))
		clip.runSize = size
		b.partly = b.share > 0 and b.share < 1
	end
	layoutClip(b)
	b.leaves = math.clamp((leafy / asked - OCC.Leaves.From) / (OCC.Leaves.To - OCC.Leaves.From), 0, 1)
	b.rough = moving and b.partly
	b.measured, b.camAt, b.dirAt = now, origin, b.dir
end

-- Re-measure the discs that are due, the one measured longest ago first.
local function measureBodies(cam, now)
	local origin = cam.CFrame.Position
	for _ = 1, OCC.PerFrame do
		local pick
		for _, b in ipairs(bodyOrder) do
			if b.inView and b.shown and (not pick or b.measured < pick.measured) then
				local due = now - b.measured > (if b.rough then OCC.Settle else OCC.MaxAge)
					or (origin - b.camAt).Magnitude > OCC.Moved
					or b.dir:Dot(b.dirAt) < cosTurned
				if due then pick = b end
			end
		end
		if not pick then return end
		measureBody(pick, cam, now)
	end
end

local function placeBody(b, cam, dir, dt)
	local camPos = cam.CFrame.Position
	local vp = cam.ViewportSize
	local pt = cam:WorldToViewportPoint(camPos + dir * 1000)
	local px = math.floor(vp.Y * (b.deg * b.scale) / cam.FieldOfView + 0.5)
	local margin = px / 2
	local inView = pt.Z > 0 and pt.X > -margin and pt.X < vp.X + margin and pt.Y > -margin and pt.Y < vp.Y + margin
	b.dir, b.inView = dir, inView
	-- whole pixels: the strips inside line up only on a whole-pixel frame
	local left, top = math.floor(pt.X - px / 2 + 0.5), math.floor(pt.Y - px / 2 + 0.5)
	b.gui.Position = UDim2.fromOffset(left, top)
	local clip = b.clip
	if px ~= b.px then
		b.px = px
		b.gui.Size = UDim2.fromOffset(px, px)
		clip.size = math.floor(px * clip.frac + 0.5)
		clip.offset = math.floor((px - clip.size) / 2)
		clip.box.Position = UDim2.fromOffset(clip.offset, clip.offset)
		clip.box.Size = UDim2.fromOffset(clip.size, clip.size)
		layoutClip(b)
	end
	b.boxLeft, b.boxTop = left + clip.offset, top + clip.offset
	b.cover = if b.disc then b.disc.cover elseif inView then cloudCover(camPos, dir) else 0
	b.shareShown += (b.share - b.shareShown) * math.min(1, dt * 10)
	b.veil += (b.leaves - b.veil) * math.min(1, dt * OCC.Leaves.Ease)
	b.gui.Visible = inView and b.shown ~= false and (b.share > 0 or b.shareShown > 0.01)
end

---------------------------------------------------------------------------
-- The stars' sphere (drawn by StarSky) turns about the same pole as the suns:
-- the hour, minus the red giant's place in the year.
---------------------------------------------------------------------------
local poleP, poleE1, poleE2 = Vector3.yAxis, Vector3.xAxis, Vector3.zAxis
local noonClock = 12

local function measurePole()
	local a, b, c = sunTable[0], sunTable[SAMPLES // 3], sunTable[2 * SAMPLES // 3]
	local p = (b - a):Cross(c - b)
	if p.Magnitude < 1e-4 then return end
	p = p.Unit
	if p.Y < 0 then p = -p end
	noonClock = (riseClock + setClock) / 2
	local n = sunDirAt(noonClock)
	local e1 = n - p * n:Dot(p)
	if e1.Magnitude < 1e-4 then return end
	e1 = e1.Unit
	local e2 = p:Cross(e1)
	if sunDirAt(noonClock + 1):Dot(e2) < 0 then e2 = -e2 end -- the way the sky turns
	poleP, poleE1, poleE2 = p, e1, e2
end

local function stepStars(cam, dt, level, st)
	StarSky.step(cam, dt, {
		level = level,
		year = st.yearFraction,
		turn = (Lighting.ClockTime - noonClock) / 24 * 2 * math.pi - st.yearFraction * 2 * math.pi,
		pole = poleP, east = poleE2, noon = poleE1,
		sun = dayDirAt(sunClockFor(st.clock)),
	})
end

---------------------------------------------------------------------------
-- Shooting stars: pooled streaks, client only, at night under a clear sky
---------------------------------------------------------------------------
local meteors = {} -- pool: { head, tail, t, dur, from, to, live }
local meteorRng = Random.new()
local meteorWait = 0

local function buildMeteors()
	for i = 1, CFG.Meteors.Pool do
		local tail = Instance.new("Frame")
		tail.Name = "Meteor" .. i
		tail.AnchorPoint = Vector2.new(0.5, 0.5)
		tail.BackgroundColor3 = LOOK.Stars.Color
		tail.BorderSizePixel = 0
		tail.Visible = false
		-- the streak thins out behind its head
		local thin = Instance.new("UIGradient")
		thin.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.75), NumberSequenceKeypoint.new(1, 0) })
		thin.Parent = tail
		tail.Parent = screen
		local head = Instance.new("ImageLabel")
		head.Name = "Meteor" .. i .. "Head"
		head.AnchorPoint = Vector2.new(0.5, 0.5)
		head.BackgroundTransparency = 1
		head.ImageColor3 = LOOK.Stars.Color
		head.Visible = false
		head.Parent = screen
		if canPaint() then useImage("StarGlow", { head }) end
		meteors[i] = { live = false, head = head, tail = tail }
	end
end

-- A shooting star starts near where the player looks, above the land, and
-- only where its whole path (start, middle, end) is open sky: it falls behind
-- hills and roofs, never across them.
local function launchMeteor(cam)
	local M = CFG.Meteors
	local m
	for _, c in ipairs(meteors) do
		if not c.live then m = c break end
	end
	if not m then return end
	local camPos, look = cam.CFrame.Position, cam.CFrame.LookVector
	local spread = math.rad(M.Cone)
	for _ = 1, OCC.MeteorTries do
		local from = (CFrame.lookAt(Vector3.zero, look) * CFrame.Angles(meteorRng:NextNumber(-spread, spread) * 0.6, meteorRng:NextNumber(-spread, spread), 0)).LookVector
		if from.Y > M.MinHeight then
			-- travel along the sky, more down than up
			local side = from:Cross(Vector3.yAxis)
			if side.Magnitude < 0.01 then side = Vector3.xAxis end
			local dirOnSky = (side.Unit * meteorRng:NextNumber(-1, 1) + from:Cross(side.Unit) * meteorRng:NextNumber(-0.2, 1)).Unit
			local travel = math.rad(meteorRng:NextNumber(M.Travel[1], M.Travel[2]))
			local axis = from:Cross(dirOnSky).Unit
			local mid = CFrame.fromAxisAngle(axis, travel / 2) * from
			local to = CFrame.fromAxisAngle(axis, travel) * from
			if not (skyBlocked(camPos, from) or skyBlocked(camPos, mid) or skyBlocked(camPos, to)) then
				m.from = from
				m.axis = axis
				m.travel = travel
				m.t = 0
				m.dur = meteorRng:NextNumber(M.Duration[1], M.Duration[2])
				m.seenHead, m.seenTail = 1, 1
				m.live = true
				return
			end
		end
	end
end

-- How open the sky is in this direction for a shooting star: 0 behind the world, less behind a cloud card.
local function meteorSight(camPos, dir)
	if skyBlocked(camPos, dir) then return 0 end
	return 1 - OCC.CloudHide * cloudCover(camPos, dir)
end

-- The streak from a (its end) to b (its head).
local function drawStreak(m, cam, a, b, alpha, width)
	local camPos = cam.CFrame.Position
	local p = cam:WorldToViewportPoint(camPos + a * 1000)
	local q = cam:WorldToViewportPoint(camPos + b * 1000)
	local show = p.Z > 0 and q.Z > 0 and alpha > 0.01
	m.tail.Visible, m.head.Visible = show, show
	if not show then return end
	local dx, dy = q.X - p.X, q.Y - p.Y
	m.tail.Position = UDim2.fromOffset((p.X + q.X) / 2, (p.Y + q.Y) / 2)
	m.tail.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), width)
	m.tail.Rotation = math.deg(math.atan2(dy, dx))
	m.tail.BackgroundTransparency = 1 - alpha
	local glow = width * CFG.Meteors.Head
	m.head.Position = UDim2.fromOffset(q.X, q.Y)
	m.head.Size = UDim2.fromOffset(glow, glow)
	m.head.ImageTransparency = 1 - alpha
end

-- level: star visibility 0..1; shower: true on the first night of a season.
local function stepMeteors(cam, dt, level, shower)
	local M = CFG.Meteors
	if level > 0.5 then
		meteorWait -= dt
		if meteorWait <= 0 then
			local perMinute = shower and M.ShowerPerMinute or M.PerMinute
			-- exponential gaps give an irregular, natural rhythm
			meteorWait = -math.log(1 - meteorRng:NextNumber(0, 0.999)) * 60 / perMinute
			launchMeteor(cam)
		end
	end
	local width = M.Width * cam.ViewportSize.Y / 1080
	local trail = math.rad(M.Trail)
	local camPos = cam.CFrame.Position
	local ease = math.min(1, dt * OCC.MeteorFade)
	for _, m in ipairs(meteors) do
		if m.live then
			m.t += dt
			local u = m.t / m.dur
			if u >= 1 or level < 0.02 then
				m.live = false
				m.head.Visible = false
				m.tail.Visible = false
			else
				local ang = m.travel * u
				local head = CFrame.fromAxisAngle(m.axis, ang) * m.from
				local tail = CFrame.fromAxisAngle(m.axis, math.max(0, ang - trail)) * m.from
				local fade = level * math.sin(u * math.pi) ^ 0.6 -- in, then out
				-- the player moves while it falls: two rays a frame keep it behind what now stands in front
				m.seenHead += (meteorSight(camPos, head) - m.seenHead) * ease
				m.seenTail += (meteorSight(camPos, tail) - m.seenTail) * ease
				drawStreak(m, cam, tail, head, fade * m.seenHead * (0.4 + 0.6 * m.seenTail), width)
			end
		end
	end
end

-- 0 (weakest device) .. 3
function Sky.setQuality(level)
	local q = math.clamp(math.floor(level), 0, 3)
	StarSky.setQuality(q)
	local changed = q ~= occQuality
	occQuality = q
	if changed then
		for _, b in ipairs(bodyOrder) do
			if b.disc then buildDisc(b) end
		end
	end
	HorizonRing.setQuality(q)
end

---------------------------------------------------------------------------
-- Seasons
---------------------------------------------------------------------------
local seasonNow = 0
local function seasonLook(st)
	local list = LOOK.Seasons
	local cur = list[st.season]
	local prev = list[(st.season - 2) % #list + 1]
	local t = smoothstep(0, CFG.SeasonBlend, st.seasonProgress)
	return {
		Bright = lerp(prev.Bright, cur.Bright, t),
		Density = lerp(prev.Density, cur.Density, t),
		Haze = lerp(prev.Haze, cur.Haze, t),
		Saturation = lerp(prev.Saturation, cur.Saturation, t),
		Stars = lerp(prev.Stars, cur.Stars, t),
	}
end

---------------------------------------------------------------------------
-- Map cloud parts
---------------------------------------------------------------------------
local mapClouds = {}
local mapCloudGrey = -1
local function scanMapClouds()
	local node = workspace
	for _, n in ipairs(CFG.MapClouds.Path) do
		node = node and node:FindFirstChild(n)
	end
	local before = #mapClouds
	table.clear(mapClouds)
	if node then
		for _, p in ipairs(node:GetDescendants()) do
			if p:IsA("BasePart") then
				table.insert(mapClouds, p)
				p.LocalTransparencyModifier = CFG.MapClouds.Hidden and 1 or 0
			end
		end
	end
	if #mapClouds ~= before then mapCloudGrey = -1 end -- recolour newly streamed clouds
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local flashLevel = 0
local flashTimes: { number } = {} -- when the last few flashes came (at most PerSecond)
local lookUp = 0 -- 0 looking level .. 1 looking up, smoothed
local skyDrift = 0 -- degrees the skybox is turned
local skyNow: string? = nil -- name of the painted sky on show
local boxNow: any = nil -- its pictures and colours (Theme.Sky)
local swap = nil -- the change under way: { name, box, ready, t, stage }
local hazeNow: Color3? = nil -- the painted sky's horizon colour, eased
-- what CloudCards reads: the weather's cloud cover, the sky's cloud colour, the sky-change veil
local cardCover, cardColour, cardVeil = 0, nil :: Color3?, 0
local started = false
local skyObj, atmo, clouds, grade
local lastPhase = 0
local folder

-- Lightning: brief flash, 0..1 (several flashes stack, capped; one too many within a second is dropped).
function Sky.flash(strength)
	local F, t = CFG.Flash, os.clock()
	if #flashTimes >= F.PerSecond then
		if t - flashTimes[1] < F.Window then return end
		table.remove(flashTimes, 1)
	end
	table.insert(flashTimes, t)
	if GuiService.ReducedMotionEnabled then strength *= F.Reduced end
	flashLevel = math.min(F.Most, flashLevel + strength)
end

-- Other systems add fog (a city's air) through FogService; kept here because callers such as
-- the city gates look for it on the sky.
function Sky.setContribution(name, t)
	FogService.setContribution(name, t)
end

-- For CloudCards: cloud cover 0..1, the current painted sky's cloud colour
-- (nil without painted skies), and how closed the sky-change veil is (0..1).
function Sky.cloudLook(): (number, Color3?, number)
	return cardCover, cardColour, cardVeil
end

-- For CloudCards: where the moon stands, how strongly it lights the clouds (0..1, 0 by day) and how much it is night (0..1).
function Sky.moonlight(): (Vector3, number, number)
	return moonDirNow, moonOnClouds, nightOnClouds
end

-- For CloudCards: how much of a card (its middle `at` from the camera, its width and height in studs) lies over a
-- giant cloud of the painted sky, 0..1 of its width. A small cloud in front of a giant makes the giant small.
function Sky.giantBehind(at: Vector3, width: number, height: number): number
	local giants = giantsNow
	if not giants then return 0 end
	local flat = math.sqrt(at.X * at.X + at.Z * at.Z)
	local bottom = math.deg(math.atan2(at.Y - height / 2, flat))
	local half = math.deg(math.atan2(width / 2, flat))
	local middle = math.deg(math.atan2(at.X, -at.Z) + paintedTurn + CFG.SkyDrift.North)
	local most = 0
	for _, g in ipairs(giants) do
		if bottom < g[3] then
			local apart = math.abs((middle - g[1] + 180) % 360 - 180)
			most = math.max(most, math.clamp((g[2] + half - apart) / (2 * half), 0, 1))
		end
	end
	return most
end

-- For CloudCards: how much painted cloud a card has behind it, 0..1.
local CLOUD_POINTS = { { -0.3, 0 }, { 0, 0 }, { 0.3, 0 }, { 0, 0.25 }, { 0, -0.25 } } -- shares of its width and height
function Sky.cloudBehind(at: Vector3, width: number, height: number): number
	if not paintedMap then return 0 end
	local side = Vector3.new(-at.Z, 0, at.X).Unit
	local sum = 0
	for _, p in ipairs(CLOUD_POINTS) do
		local to = at + side * (p[1] * width)
		sum += paintedVeil(to.X, to.Y + p[2] * height, to.Z)
	end
	return sum / #CLOUD_POINTS
end

-- Where the painted storm's veil of rain hangs: a unit vector on the ground from the camera to its middle (it is about
-- 100 degrees wide, densest in its middle 60), nil without one. The sea raises the haze on its far waves there.
function Sky.rainSide(): Vector3?
	return rainNow
end

-- For CloudCards: how much of a card's lower half has far land behind it, 0..1. A cloud in front of a mountain takes its
-- size away, and one that passes through the horizon's panels is cut off in a straight line.
local LAND_POINTS = { { -0.4, -0.35 }, { 0, -0.35 }, { 0.4, -0.35 }, { -0.25, -0.05 }, { 0.25, -0.05 } } -- shares of its width and height
function Sky.landBehind(at: Vector3, width: number, height: number): number
	if not CFG.Horizon.Enabled then return 0 end
	local side = Vector3.new(-at.Z, 0, at.X).Unit
	local hit = 0
	for _, p in ipairs(LAND_POINTS) do
		if HorizonRing.blocked((at + side * (p[1] * width) + Vector3.new(0, p[2] * height, 0)).Unit) then hit += 1 end
	end
	return hit / #LAND_POINTS
end

-- For CloudCards: a function(origin, direction) giving how much of the sky that way a
-- cloud card covers (0..1), so the suns, moon, stars and shooting stars sit behind the
-- clouds. nil takes it away.
function Sky.setCloudCover(test, near)
	coverTest, cloudsNear = test, near
end

-- How strongly a sky disc ("red", "blue", "moon") can dazzle the player, 0..1: how open its
-- middle is, times what the cloud cards let through. 0 once a wall covers the middle (a corona
-- beside a tower throws no flare onto it) and while the weather hides the disc.
-- nil while the disc is off screen or not measured lately (callers then use their own ray).
function Sky.visibility(key: string): number?
	local b = bodies[bodyKeys[key] or key]
	if not b or not b.inView then return nil end
	if b.shown == false then return 0 end
	if not b.shown or os.clock() - b.measured > 2 * OCC.MaxAge then return nil end
	return b.middle * (1 - OCC.CloudHide * b.cover) * (1 - b.veil)
end

function Sky.directions()
	local st = WorldTime.state()
	return {
		red = dayDirAt(sunClockFor(st.clock)),
		blue = blueDirAt(st.clock),
		moon = sunDirAt(sunClockFor(st.clock) + 12),
	}
end

local function ensureObjects()
	skyObj = Lighting:FindFirstChildOfClass("Sky")
	if not skyObj then
		skyObj = Instance.new("Sky")
		skyObj.Parent = Lighting
	end
	atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Parent = workspace.Terrain
	end
	grade = Lighting:FindFirstChild("SkyGrade")
	if not grade then
		grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "SkyGrade"
		grade.Parent = Lighting
	end
end

---------------------------------------------------------------------------
-- Painted skies: which one fits, and the veiled swap
---------------------------------------------------------------------------
local function paintedSkies()
	return LOOK.Skies and next(LOOK.Skies) ~= nil
end

local function timeSlot(hour)
	local times = CFG.SkySet.Times
	local name = times[#times][2]
	for _, t in ipairs(times) do
		if hour >= t[1] then name = t[2] end
	end
	return name
end

-- The pictures of a sky: the mist and awe look's own where it has one and the look is on.
local function skyBox(name)
	local on = Lighting:GetAttribute("MistSky")
	if on == nil then on = LOOK.MistSkyOn else on = on ~= 0 end
	return on and LOOK.MistSkies and LOOK.MistSkies[name] or LOOK.Skies[name]
end

local function wantedSky(st, w, blueAlone)
	local events = CFG.SkySet.Events
	if blueAlone > CFG.SkySet.BlueHourFrom and events.BlueHour[w.name] then return "BlueHour" end
	local slot = timeSlot(st.clock)
	if slot == "Night" and st.fullMoon and events.FullMoon[w.name] then return "FullMoon" end
	local own = PlaceLook.sky(workspace.CurrentCamera.CFrame.Position, st.clock, w.name)
	if own then return own end
	return w.name .. slot
end

local function setFaces(box)
	skyObj.SkyboxLf, skyObj.SkyboxBk, skyObj.SkyboxRt, skyObj.SkyboxFt = box.Lf, box.Bk, box.Rt, box.Ft
	skyObj.SkyboxUp, skyObj.SkyboxDn = box.Up, box.Dn or LOOK.SkyDown or box.Up
end

local function beginSwap(name)
	local box = skyBox(name)
	if not box then return false end
	local this = { name = name, box = box, ready = false, t = 0, stage = "load" }
	swap = this
	-- the next sky is in memory before the veil rises, so the swap never pops
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ box.Lf, box.Bk, box.Rt, box.Ft, box.Up })
		end)
		this.ready = true
	end)
	return true
end

-- Runs the swap; returns how thick the veil is, 0..1.
local function stepSwap(dt, want)
	if not swap then
		local box = skyBox(want)
		if want == skyNow and (box == nil or box == boxNow) then return 0 end
		if skyNow == nil then
			-- the first sky of the session needs no veil
			if box then setFaces(box) end
			skyNow, boxNow = want, box
		elseif not beginSwap(want) then
			skyNow = want
		end
		return 0
	end
	local V = CFG.SkySet.Veil
	swap.t += dt
	if swap.stage == "load" then
		if swap.ready or swap.t > CFG.SkySet.PreloadTimeout then swap.stage, swap.t = "rise", 0 end
		return 0
	elseif swap.stage == "rise" then
		if swap.t < V.Rise then return smoothstep(0, 1, swap.t / V.Rise) end
		setFaces(swap.box)
		skyNow, boxNow = swap.name, swap.box
		swap.stage, swap.t = "hold", 0
		return 1
	elseif swap.stage == "hold" then
		if swap.t >= V.Hold then swap.stage, swap.t = "fall", 0 end
		return 1
	end
	if swap.t >= V.Fall then
		swap = nil
		return 0
	end
	return 1 - smoothstep(0, 1, swap.t / V.Fall)
end

-- The season's skybox, used only while no painted skies are installed.
local function applySeasonSkybox(season)
	if paintedSkies() then return end
	local box = LOOK.Skyboxes[LOOK.Seasons[season].Skybox]
	if not box or box.Up == "" then return end
	-- a set with one Side image (a plain gradient) uses it on all four sides
	local side = box.Side
	skyObj.SkyboxLf, skyObj.SkyboxBk, skyObj.SkyboxRt, skyObj.SkyboxFt = box.Lf or side, box.Bk or side, box.Rt or side, box.Ft or side
	skyObj.SkyboxUp, skyObj.SkyboxDn = box.Up, box.Dn or box.Down
end

local moonGlow -- { part, gui, label, alpha at this phase, shown }

local function buildBodies()
	screen = Instance.new("ScreenGui")
	screen.Name = "SkyBodies"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = -100 -- behind every other interface
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	folder = screen
	-- first, so the suns and the moon draw over the stars
	StarSky.start(screen, { useImage = if canPaint() then useImage else nil, blocked = skyBlocked, cover = starCover })
	buildMeteors()

	local paint = canPaint()
	local R, B = CFG.RedGiant, CFG.BlueDwarf
	local r = makeBody("RedGiant", R.AngularSize, if paint then R.Painted.Scale else 3.2, R.Brightness)
	if paint then
		r.palette = LOOK.RedGiant.Painted
		buildPainted(r, R, R.Strips)
	else
		addLayer(r, 1, LOOK.RedGiant.Glow, 0.93) -- wide halo
		addClip(r, R.Clip, R.Strips)
		addLayer(r, 0.6, LOOK.RedGiant.Glow, 0.8)
		addLayer(r, 0.42, LOOK.RedGiant.Glow, 0.55)
		r.core = addLayer(r, 1 / 3.2, LOOK.RedGiant.Core, 0)
	end
	r.gui.Parent = screen

	local b = makeBody("BlueDwarf", B.AngularSize, if paint then B.Painted.Scale else 8, B.Brightness)
	if paint then
		b.palette = LOOK.BlueDwarf.Painted
		buildPainted(b, B, B.Strips)
		paintedLook(b, 1, 0, 0)
	else
		addLayer(b, 1, LOOK.BlueDwarf.Glow, 0.9)
		addClip(b, B.Clip, B.Strips)
		addLayer(b, 0.45, LOOK.BlueDwarf.Glow, 0.7)
		addLayer(b, 0.24, LOOK.BlueDwarf.Glow, 0.35)
		addLayer(b, 1 / 8, LOOK.BlueDwarf.Core, 0)
	end
	b.gui.Parent = screen

	local m = makeBody("Moon", CFG.Moon.AngularSize, 2.2, CFG.Moon.Brightness)
	addClip(m, 1, CFG.Moon.Strips) -- all of it: the halo lay like mist over the tower in front (VFX critic, Dec 23)
	if paint then
		m.palette = LOOK.Moon
		m.halo = addImageLayer(m, CFG.Moon.Halo)
	else
		addLayer(m, 1, LOOK.Moon.Halo, 0.94)
		m.halo = m.layers[1]
	end
	-- the full moon's gilt: a soft gold glow standing off the edge, behind the moon
	local rimFrac = if paint then CFG.Moon.Gilt.Size / m.scale else (1 + CFG.Moon.RimWidth) / m.scale
	if paint then
		m.rim = addImageLayer(m, CFG.Moon.Gilt)
		paintedLook(m, 1, 0, 0)
	else
		addLayer(m, rimFrac, LOOK.Moon.GiltRim, 1)
		m.rim = m.layers[2]
	end
	if paint then
		m.face = addImageLayer(m, { Size = 1, Alpha = 1 }) -- its picture comes with the phase
		for _, body in ipairs(bodyOrder) do buildDisc(body) end
	else
		addClipImage(m, 1 / m.scale)
	end
	m.gui.Parent = screen
end

local function buildMoonGlow()
	local spec = CFG.Moon.Glow
	local part = Instance.new("Part")
	part.Name = "ClientMoonGlow"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	local gui = Instance.new("BillboardGui")
	local across = 2 * spec.Distance * math.tan(math.rad(spec.Angle / 2))
	gui.Size = UDim2.fromScale(across, across) -- scale is studs here
	gui.LightInfluence = 0
	gui.Enabled = false
	gui.Parent = part
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.ImageColor3 = LOOK.Moon.Glow
	label.ImageTransparency = 1
	label.Parent = gui
	useImage(spec.Image, { label })
	part.Parent = workspace
	moonGlow = { part = part, gui = gui, label = label, alpha = 0, shown = 0 }
end

-- level: how much of the moon the weather and the hour leave, 0..1
local function stepMoonGlow(cam, moonDir, level)
	if not moonGlow then return end
	local alpha = math.floor(moonGlow.alpha * level * 200 + 0.5) / 200 -- steps too small to see, so the label is seldom written
	if alpha ~= moonGlow.shown then
		moonGlow.shown = alpha
		moonGlow.label.ImageTransparency = 1 - alpha
		moonGlow.gui.Enabled = alpha > 0
	end
	if alpha > 0 then moonGlow.part.CFrame = CFrame.new(cam.CFrame.Position + moonDir * CFG.Moon.Glow.Distance) end
end

local function applyMoonPhase(phase)
	local m = bodies.Moon
	if canPaint() then
		local spec = {
			Kind = "moon",
			Size = CFG.Moon.Resolution,
			Soft = CFG.Moon.Soft,
			Lit = CFG.Moon.LitFraction[phase] or 1,
			Tint = LOOK.Moon.Tint,
			Sea = LOOK.Moon.Sea,
			Craters = CFG.Moon.Craters,
			Earth = LOOK.Moon.Earthshine,
			Seed = CFG.Moon.Seed,
		}
		-- the old face stays until the new one is painted; the very first time the moon waits for it
		m.face.picture = "Moon" .. phase
		useImage(m.face.picture, {}, m, spec)
		skyObj.MoonAngularSize = 0 -- the billboard replaces it
	else
		for _, label in ipairs(m.images) do
			label.Visible = false
		end
		skyObj.MoonAngularSize = CFG.Moon.SkyAngularSize
		local id = CFG.Moon.Textures[phase]
		if id and id ~= "" then skyObj.MoonTextureId = id end
	end
	-- the halo grows with the phase
	local haloAlpha = if m.halo.image then lerp(CFG.Moon.HaloPhase[1], CFG.Moon.HaloPhase[2], (phase - 1) / 3) else 0.02 + 0.06 * (phase / 4)
	m.halo.base = 1 - haloAlpha
	m.rim.base = if phase ~= 4 then 1 elseif m.rim.image then 1 - CFG.Moon.Gilt.Alpha else 0 -- gold touches the sky on the full moon only
	m.lastFade = nil
	m.stale = true
	if moonGlow then moonGlow.alpha = lerp(CFG.Moon.Glow.Alpha[1], CFG.Moon.Glow.Alpha[2], (phase - 1) / 3) end
end

---------------------------------------------------------------------------
-- Per frame
---------------------------------------------------------------------------
local function step(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local st = WorldTime.state()
	local w = WeatherData.current()
	local override = Lighting:GetAttribute("SkyOverride") == true
	local trueClk = sunClockFor(st.clock)
	local engineClk, lightDip, engineTrue, lowPath = engineClock(trueClk)

	if not override then
		Lighting.ClockTime = engineClk
		local lat = if lowPath then dayLatitude(engineClk) else baseLatitude
		if math.abs(Lighting.GeographicLatitude - lat) > 0.01 then Lighting.GeographicLatitude = lat end
	end
	local redDir = dayDirAt(trueClk)
	local high = math.floor(smoothstep(CFG.RedGiant.High[1], CFG.RedGiant.High[2], redDir.Y) * 50 + 0.5) / 50
	-- Roblox's own sun disc only shows while it is where the red giant truly is, and never behind the low sun:
	-- it burnt white through the red face wherever fog or a cloud made that see-through (VFX critic, Dec 24)
	local sunSize = if engineTrue then CFG.RedGiant.SkySunAngularSize * high else 0
	if skyObj.SunAngularSize ~= sunSize then skyObj.SunAngularSize = sunSize end

	-- directions
	local blueDir = blueDirAt(st.clock)
	local moonDir = sunDirAt(trueClk + 12) -- the moon rides the sun's arc, half a day behind
	local landLight = if redDir.Y > CFG.SkyLit.FlipAt then redDir else moonDir -- what the far land is lit by
	local redUp = smoothstep(-0.03, 0.05, redDir.Y)
	local blueUp = smoothstep(-0.02, 0.05, blueDir.Y)
	local blueAlone = blueUp * (1 - redUp)

	-- moon phase
	if st.phase ~= lastPhase then
		lastPhase = st.phase
		applyMoonPhase(st.phase)
	end

	-- fog: how thick, from FogService (weather, dawn dew, fog zones)
	local fog = FogService.atmosphere()

	-- bodies
	local clearing = 1 - 0.85 * fog.Thick
	local visible = w.Sun * clearing
	local r = bodies.RedGiant
	placeBody(r, cam, redDir, dt)
	local skyLight = if hazeNow then math.floor(luminance(hazeNow) * 50 + 0.5) / 50 else 0
	local low = math.floor((1 - smoothstep(CFG.Paint.LowSun[1], CFG.Paint.LowSun[2], redDir.Y)) * 50 + 0.5) / 50
	if r.palette then
		if high ~= r.high or skyLight ~= r.skyLight or low ~= r.low then
			r.high, r.skyLight, r.low = high, skyLight, low
			paintedLook(r, high, low, skyLight)
		end
	elseif high ~= r.high or skyLight ~= r.skyLight then
		r.high, r.skyLight = high, skyLight
		local core = LOOK.RedGiant.HorizonCore:Lerp(LOOK.RedGiant.Core, high)
		setLayerColor(r.core, atLeast(core, math.min(lerp(CFG.RedGiant.MaxLift[1], CFG.RedGiant.MaxLift[2], high), skyLight + CFG.RedGiant.Lift)))
		local glow = LOOK.RedGiant.HorizonGlow:Lerp(LOOK.RedGiant.Glow, high)
		for i = 1, 3 do setLayerColor(r.layers[i], glow) end
	end
	local b = bodies.BlueDwarf
	placeBody(b, cam, blueDir, dt)
	local m = bodies.Moon
	placeBody(m, cam, moonDir, dt)
	measureBodies(cam, os.clock())
	pumpPainter()
	stepDiscs(cam, os.clock())
	setFade(r, w.Sun * clearing ^ lerp(CFG.RedGiant.Hold, 1, high) * smoothstep(-0.08, 0.02, redDir.Y))
	setFade(b, visible ^ CFG.BlueDwarf.Hold * smoothstep(-0.05, 0.01, blueDir.Y))
	local dayGlow = math.max(redUp, blueUp * 0.6)
	setFade(m, visible * smoothstep(-0.06, 0.03, moonDir.Y) * (1 - 0.75 * dayGlow))
	local moonNight = visible * smoothstep(-0.12, 0.1, moonDir.Y) * (1 - dayGlow) -- by night only
	stepMoonGlow(cam, moonDir, moonNight)
	moonDirNow, moonOnClouds, nightOnClouds = moonDir, moonNight * CFG.Moon.LitFraction[st.phase], 1 - dayGlow

	-- seasons and stars
	if st.season ~= seasonNow then
		seasonNow = st.season
		applySeasonSkybox(st.season)
	end
	local season = seasonLook(st)
	local veil = paintedSkies() and stepSwap(dt, wantedSky(st, w, blueAlone)) or 0
	-- from server time, so every player sees the same sky
	local drift = (workspace:GetServerTimeNow() * CFG.SkyDrift.DegreesPerMinute / 60) % 360
	local sunAt = boxNow and boxNow.SunAt
	if sunAt then -- a painted sunset has a warm side and a dawn its open place for the suns: it stays under the red sun and does not drift
		drift = (sunAt - math.deg(math.atan2(redDir.X, -redDir.Z) + CFG.SkyDrift.North)) % 360
	end
	local rainAt = boxNow and boxNow.RainAt
	rainNow = nil
	if rainAt then -- a painted storm has one veil of rain: it stays to the right of the way the wind blows
		local wx, wz = WindField.direction()
		rainNow = Vector3.new(-wz, 0, wx)
		drift = (rainAt - math.deg(math.atan2(-wz, -wx) + CFG.SkyDrift.North)) % 360
	end
	if math.abs(drift - skyDrift) > CFG.SkyDrift.Step then
		skyDrift = drift
		skyObj.SkyboxOrientation = Vector3.new(0, drift, 0)
		paintedTurn = math.rad(drift)
	end
	local misty = if skyNow and LOOK.MistSkies and boxNow == LOOK.MistSkies[skyNow] then "Mist" .. skyNow else skyNow
	paintedMap = if skyNow then NightClouds.Skies[misty] or NightClouds.Skies[skyNow] else nil
	giantsNow = if misty then NightClouds.Giants[misty] else nil
	local nightLevel = smoothstep(0.03, 0.16, -redDir.Y) * (1 - 0.7 * blueUp)
	local starLevel = visible * nightLevel * (1 - CFG.Stars.MoonDim * st.moonLight)
	stepStars(cam, dt, starLevel, st)
	stepMeteors(cam, dt, visible * nightLevel, st.seasonProgress < 1 / WorldTime.CFG.SeasonCycles)

	flashLevel = math.max(0, flashLevel - dt / CFG.Flash.Fade)
	if override then
		-- a city sets its own light: tint the far land from what it set
		if CFG.Horizon.Enabled then
			HorizonRing.step(cam, quantise(Lighting.OutdoorAmbient:Lerp(Color3.new(1, 1, 1), CFG.Horizon.DayLight * 0.5)), quantise(atmo.Color), CFG.Horizon.Haze[1], landLight)
		end
		return
	end

	-- lighting palette
	local p = paletteAt(st.clock, st.moonLight)
	local day = smoothstep(-0.05, 0.25, redDir.Y)
	local bright = p.Bright * season.Bright * lerp(1, w.Light, 0.4 + 0.6 * day)
	local amb, out, shift = p.Amb, p.Out, p.Shift
	-- blue hour
	local bh = blueAlone * LOOK.BlueHour.Strength
	if bh > 0.001 then
		amb = amb:Lerp(LOOK.BlueHour.Tint, bh * 0.6)
		out = out:Lerp(LOOK.BlueHour.Tint, bh)
		shift = shift:Lerp(LOOK.BlueHour.Tint, bh)
	end
	-- weather washes colour towards grey
	out = out:Lerp(grey(out), w.Grey)
	-- and lets the closed sky colour what stands under it (a storm dusk's castle was a flat grey against the red)
	if hazeNow then
		out = out:Lerp(asBright(hazeNow, out), CFG.SkyTint * w.Grey)
	end
	shift = shift:Lerp(grey(shift), w.Grey)
	-- cooler, lighter shade
	local shadeStrength = math.clamp(tonumber(Lighting:GetAttribute("ShadeStrength")) or LOOK.Shade.Strength, 0, 2)
	local shadeContrast = 0
	if shadeStrength > 0 then
		local s = shadeAt(st.clock)
		out = out:Lerp(asBright(s.Tint, out), math.min(1, s.Open * shadeStrength))
		amb = amb:Lerp(asBright(s.Tint, amb), math.min(1, s.Cool * shadeStrength))
		local lift = 1 + (s.Lift - 1) * shadeStrength
		-- Roblox lights the open land with Ambient too where it is the stronger one: keep it below
		amb = Color3.new(math.min(amb.R * lift, out.R), math.min(amb.G * lift, out.G), math.min(amb.B * lift, out.B))
		shadeContrast = s.Contrast * shadeStrength
	end
	-- lightning
	if flashLevel > 0 then
		local f = math.min(1, flashLevel)
		amb = amb:Lerp(LOOK.Lightning.Ambient, f * 0.8)
		out = out:Lerp(LOOK.Lightning.Outdoor, f * 0.8)
	end
	Lighting.Brightness = bright * lightDip
	Lighting.Ambient = amb
	Lighting.OutdoorAmbient = out
	Lighting.ColorShift_Top = shift
	Lighting.ExposureCompensation = p.Exp + flashLevel * 0.9
	Lighting.ShadowSoftness = CFG.ShadowSoftness + w.Grey * 0.4
	Lighting.EnvironmentSpecularScale = CFG.SpecularBase + CFG.SpecularWet * w.wet
	Lighting.EnvironmentDiffuseScale = CFG.DiffuseBase

	-- atmosphere
	local A = CFG.Atmosphere
	local U = CFG.LookUp
	lookUp += (smoothstep(U.From, U.To, cam.CFrame.LookVector.Y) - lookUp) * math.min(1, dt * U.Speed)
	-- the veil must also close the sky overhead, so it undoes the look-up thinning
	local V = CFG.SkySet.Veil
	local up = lookUp * (1 - veil)
	-- the palette (thinner at night, so the stars show) and the season shade the fog's look
	atmo.Density = math.clamp((fog.Density + p.Dens + season.Density) * lerp(1, U.Density, lookUp), 0, 1)
	local painted = paintedSkies() and CFG.SkySet.Painted or nil
	local haze = math.clamp((fog.Haze + p.Haze + season.Haze) * lerp(1, U.Haze, up), 0, 10)
	atmo.Haze = lerp(haze, V.Haze, veil)
	atmo.Offset = fog.Offset
	if FogService.hasStartDistance() then
		(atmo :: any).StartDistance = fog.StartDistance
	end
	atmo.Glare = math.max(0, A.Glare * lerp(A.NightGlare, 1, day) * (1 - w.Grey) * (1 - fog.Thick))
	local ac = p.AtmoCol:Lerp(grey(p.AtmoCol), w.Grey * 0.8)
	if bh > 0.001 then ac = ac:Lerp(LOOK.BlueHour.Tint, bh * 0.5) end
	local box = boxNow
	if box and box.Haze then
		-- the fog meets the painted horizon in its own colour, so land and sky join
		hazeNow = (hazeNow or box.Haze):Lerp(box.Haze, math.min(1, dt * lerp(CFG.SkySet.HazeSpeed, CFG.SkySet.SwapHazeSpeed, veil)))
		ac = ac:Lerp(hazeNow, CFG.SkySet.HazeTint)
	end
	ac = ac:Lerp(fog.Color, fog.Tint)
	local stormTint = if rainNow and hazeNow then CFG.SkySet.StormTint * (1 - 0.7 * math.min(1, flashLevel)) else 0 -- lightning shows the land
	if hazeNow then ac = ac:Lerp(hazeNow, stormTint) end
	atmo.Color = ac
	atmo.Decay = p.Decay:Lerp(grey(p.Decay), w.Grey * 0.8)
	if CFG.Horizon.Enabled then
		local H = CFG.Horizon
		local night = 1 - day
		local landTint = out:Lerp(Color3.new(1, 1, 1), H.DayLight * day + H.NightLight * night)
		local hazeTint = ac:Lerp(LOOK.Horizon.NightFog, H.NightFog * night)
		if hazeNow then
			local S = CFG.SkySet.StormLand
			landTint = landTint:Lerp(Color3.new(hazeNow.R * S[1], hazeNow.G * S[1], hazeNow.B * S[1]), stormTint)
			hazeTint = hazeTint:Lerp(Color3.new(hazeNow.R * S[2], hazeNow.G * S[2], hazeNow.B * S[2]), stormTint)
		end
		local opacity = math.max(lerp(H.Haze[1], H.Haze[2], fog.Thick), H.NightHaze * night)
		local sides = nil
		if box and box.HazeSun and sunAt then -- a sunset: the far land is warm under the suns and cool away from them
			local share = H.SideHaze * (1 - veil) * (1 - H.NightFog * night)
			sides = {
				sun = math.atan2(redDir.X, -redDir.Z),
				toward = quantise(hazeTint:Lerp(box.HazeSun, share)),
				away = quantise(hazeTint:Lerp(box.HazeAway, share)),
			}
		end
		HorizonRing.step(cam, quantise(landTint), quantise(hazeTint), opacity, landLight, sides)
	end

	-- clouds and stars
	clouds.Enabled = not painted or painted.EngineClouds
	clouds.Cover = painted and math.min(w.Cover, painted.CloudCover) or w.Cover
	cardCover, cardColour, cardVeil = w.Cover, box and box.Cloud or nil, veil
	clouds.Density = w.Density
	local cloudCol = LOOK.Clouds.Fair:Lerp(LOOK.Clouds.Storm, w.CloudGrey)
	if painted and hazeNow then cloudCol = cloudCol:Lerp(hazeNow, painted.CloudTint) end
	clouds.Color = cloudCol
	skyObj.StarCount = math.floor(CFG.StarCount * season.Stars * (1 - w.Cover * 0.9) * (1 - 0.55 * st.moonLight))

	-- grade: the old-book wash, tinted by the hour (wine at dusk); storms
	-- desaturate further, wet ground is a little darker and richer
	local G = LOOK.Grade
	grade.Saturation = G.Saturation + p.Sat + season.Saturation - CFG.GreyDesaturate * w.Grey * (painted and painted.WeatherGrey or 1) + 0.08 * w.wet
	grade.Brightness = -0.03 * w.wet
	grade.Contrast = G.Contrast + 0.04 * w.wet + shadeContrast
	grade.TintColor = p.Tint

	if math.abs(w.CloudGrey - mapCloudGrey) > 0.03 then
		mapCloudGrey = w.CloudGrey
		local col = LOOK.Clouds.MapFair:Lerp(LOOK.Clouds.MapStorm, w.CloudGrey)
		for _, part in ipairs(mapClouds) do
			if part.Parent then part.Color = col end
		end
	end
end

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------
local filterConns = {}
local function refreshSkyFilter()
	local list = {}
	for _, name in ipairs(CFG.Occlusion.Ignore) do
		local f = workspace:FindFirstChild(name)
		if f then table.insert(list, f) end
	end
	occParams.FilterDescendantsInstances = list
end

function Sky.start()
	if started then return end
	started = true
	ensureObjects()
	measureSun()
	measureLitClocks()
	measureLowClocks()
	measurePole()
	skyObj.SunAngularSize = CFG.RedGiant.SkySunAngularSize
	skyObj.CelestialBodiesShown = true
	buildBodies()
	if canPaint() then buildMoonGlow() end
	if CFG.Horizon.Enabled then HorizonRing.start() end
	scanMapClouds()
	task.spawn(function()
		while started do
			task.wait(10)
			scanMapClouds()
		end
	end)
	-- the sky is hidden by the world and by people (your own body too, seen from behind; in
	-- first person it is see-through and skyBlocked crosses it), not by grass, rain or mist
	refreshSkyFilter()
	Sky.setQuality(QualityService.GetLevel())
	table.insert(filterConns, QualityService.OnChanged(Sky.setQuality))
	for _, signal in ipairs({ workspace.ChildAdded, workspace.ChildRemoved }) do
		table.insert(filterConns, signal:Connect(function(child)
			if table.find(CFG.Occlusion.Ignore, child.Name) then refreshSkyFilter() end
		end))
	end
	RunService:BindToRenderStep("ElysiumSky", Enum.RenderPriority.Camera.Value + 2, step)
end

function Sky.stop()
	if not started then return end
	started = false
	RunService:UnbindFromRenderStep("ElysiumSky")
	HorizonRing.stop()
	for _, c in ipairs(filterConns) do c:Disconnect() end
	table.clear(filterConns)
	if folder then folder:Destroy() end
	if moonGlow then moonGlow.part:Destroy() end
	moonGlow = nil
	table.clear(bodies)
	StarSky.stop()
	table.clear(meteors)
	for _, b in ipairs(bodyOrder) do
		for _, img in ipairs(b.discImages or {}) do img:Destroy() end
	end
	table.clear(bodyOrder)
	clearPainted()
	lastPhase = 0
	seasonNow = 0
	skyNow, boxNow, swap, hazeNow, rainNow = nil, nil, nil, nil, nil
end

return Sky

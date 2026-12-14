-- Elysium: Ringbearers — client sky: binary suns, phased moon, lighting, clouds
-- Dependencies: WorldTime, WeatherData, ElysiumTheme (Theme.Sky holds every colour), ConstellationData.
-- API: Sky.start(), Sky.stop(), Sky.setContribution(name, t), Sky.flash(strength), Sky.directions(), Sky.setQuality(0..3), Sky.cloudLook().
-- Put this ModuleScript in ReplicatedStorage, named "SkySystem".
-- Started by StarterPlayerScripts.WorldClient. Client only.
--
-- What it does every frame
--   * Reads the shared clock (WorldTime) and weather (WeatherData) and writes
--     Lighting.ClockTime. The game clock runs unevenly (long day, short night);
--     Lighting.ClockTime is nudged so the real Roblox sun touches the horizon
--     exactly at 06:00 and 18:00 game time, whatever the latitude does.
--   * Red giant: the real Roblox sun (light and shadows). Its disc is drawn
--     large by a screen-space disc on the sun's direction: paper-warm when
--     high, wine red when low. Its light is warm and low in saturation.
--   * Blue dwarf: a visual-only sky disc, small and very bright blue-white.
--     It rises CFG.BlueDwarf.Lead game minutes before the red giant and sets
--     the same time after it, on a slightly tilted orbit. While it is up alone
--     the world takes a cool blue tint ("blue hour").
--   * Moon: larger than normal, four phases (crescent, half, gibbous, full),
--     drawn on an EditableImage. Night brightness rises with the phase. If
--     EditableImage is not allowed it falls back to the Sky moon, swapping
--     Sky.MoonTextureId from CFG.Moon.Textures if you upload phase textures.
--   * Weather: cloud cover, cloud colour, brightness, grey wash, atmosphere.
--   * Seasons (WorldTime.state().season): each has its skybox and its own
--     light, haze and saturation (Theme.Sky.Seasons), blended in over the
--     first part of the season.
--   * Constellations (ConstellationData): star figures on a sphere that turns
--     with the night and a quarter turn per season, so each season has its own
--     midnight figures. Drawn only at night, only those in view. Stars
--     twinkle; shooting stars cross now and then, many on the first night
--     of a season.
--   * Looking up thins the haze (CFG.LookUp), so fog lies on the land, not in the sky.
--   * Other systems add to the atmosphere with SkySystem.setContribution
--     (DawnFog does) and flash the sky with SkySystem.flash (lightning).
--
-- Cities and other places with their own light set
--   Lighting:SetAttribute("SkyOverride", true) on the client; this module then
--   leaves Lighting, Atmosphere and the clock alone until it is cleared.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime"))
local WeatherData = require(ReplicatedStorage:WaitForChild("WeatherData"))
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local ConstellationData = require(ReplicatedStorage:WaitForChild("ConstellationData"))

local Sky = {}

local CFG = {
	BodyDistance = 3000, -- studs a hill or building can hide a sky disc from
	ShadowSoftness = 0.45, -- red giant: softer shadows than a normal sun
	SpecularBase = 0.3, -- Lighting.EnvironmentSpecularScale when dry
	SpecularWet = 0.65, -- added when the ground is soaked (wet sheen)
	DiffuseBase = 0.6,
	StarCount = 3000, -- Sky.StarCount on a clear moonless night
	RedGiant = {
		AngularSize = 11, -- degrees across the disc
		SkySunAngularSize = 26, -- Sky.SunAngularSize (the Roblox sun under the billboard)
		Brightness = 1.6,
	},
	BlueDwarf = {
		AngularSize = 1.3,
		Lead = 20, -- game minutes it rises before / sets after the red giant
		Tilt = 7, -- degrees its orbit is tilted from the red giant's
		Brightness = 4,
	},
	Moon = {
		AngularSize = 7, -- billboard moon, degrees
		SkyAngularSize = 24, -- Sky.MoonAngularSize when the Sky moon is used (default 11)
		Textures = {}, -- optional Sky.MoonTextureId per phase {crescent, half, gibbous, full}
		LitFraction = { 0.22, 0.5, 0.78, 1 }, -- share of the disc lit per phase
		Resolution = 128,
		Brightness = 1.4,
		RimWidth = 0.06, -- gilt rim on the full moon, as a share of the disc
	},
	-- Thinner than the map thread's 0.34 / 0.3 / 1.6 at the owner's wish (Dec 13), so the skybox shows;
	-- the far map (simplified at range by the engine) is a little less hidden.
	-- A clear day is clear: this is the fair-weather floor. Heavy fog comes only
	-- from the weather (WeatherData Atmo/Haze per state) and the dawn fog.
	Atmosphere = { Density = 0.16, Offset = 0.18, Haze = 0.15, Glare = 0.25 },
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
		HazeTint = 0.65, -- how far the fog takes the painted sky's own horizon colour
		HazeSpeed = 0.4, -- how fast (per second) the fog colour follows a new sky
		PreloadTimeout = 8, -- seconds to wait for the next sky's images before swapping anyway
		BlueHourFrom = 0.5, -- how alone the blue dwarf must be (0..1) for its sky
		Events = { BlueHour = { Clear = true, Cloudy = true }, FullMoon = { Clear = true } }, -- weathers an event sky replaces
		-- A painted sky already shows the weather, so the engine's own cloud deck,
		-- haze and greying step back or they bury the picture (seen in Studio:
		-- cover 0.94 and saturation -0.49 turned the rain skies flat grey).
		Painted = {
			CloudCover = 0.34, -- most the moving engine clouds may cover
			CloudTint = 0.6, -- how far those clouds take the painted sky's haze colour
			WeatherHaze = 0.25, -- share of a weather's haze that still applies
			WeatherGrey = 0.35, -- share of a weather's desaturation that still applies
			EngineClouds = false, -- the engine's cloud layer; off, because CloudCards draws the moving clouds
		},
	},
	GreyDesaturate = 0.28, -- saturation a fully grey weather takes off the grade
	SkyDrift = { DegreesPerMinute = 0.6, Step = 0.02 }, -- Step: smallest turn (degrees) worth writing
	SeasonBlend = 0.25, -- share of a season over which its look fades in
	Stars = {
		SizePx = { [0] = 2, 2, 3, 4.5 }, -- star size 0 (field) to 3 in pixels on a 1080-high screen
		Alpha = { [0] = 0.5, 0.55, 0.8, 1 }, -- opacity per star size
		LineAlpha = 0.16, -- the figure's lines are far fainter than its stars
		LineWidth = 1,
		HorizonFade = { 0.03, 0.16 }, -- direction.Y from which a star fades in
		MoonDim = 0.35, -- share of star light lost under a full moon
		ViewMargin = 30, -- degrees added to the view cone when culling a figure
		Twinkle = 0.5, -- share of a star's light that comes and goes
		TwinkleRate = { 0.5, 2.4 }, -- radians per second, each star its own
		FieldCount = 380, -- nameless small stars between the figures (the engine's own stars do not show through the atmosphere)
		FieldSeed = 11,
		FieldSectors = 24, -- the field is culled in this many patches of sky
		-- per quality level 0..3: figure lines drawn, occlusion rays per frame, stars twinkle
		Quality = {
			[0] = { Lines = false, Rays = 2, Twinkle = false },
			{ Lines = false, Rays = 3, Twinkle = true },
			{ Lines = true, Rays = 5, Twinkle = true },
			{ Lines = true, Rays = 8, Twinkle = true },
		},
	},
	-- map's cloud parts (workspace.ElysiumMap.Sky.Clouds) follow the weather
	-- the map's own blocky cloud parts: hidden on this client (not removed) while CloudCards draws the clouds
	MapClouds = { Path = { "ElysiumMap", "Sky", "Clouds" }, Hidden = true },
}
Sky.CFG = CFG

-- Every colour of the sky comes from the design system (Theme.Sky).
local LOOK = Theme.Sky
local KEYS = LOOK.Keys

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function lerp(a, b, t) return a + (b - a) * t end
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

local function analyticSun(c)
	-- fallback model: east = +X, south = +Z, up = +Y
	local H = math.rad((c - 12) * 15)
	local L = math.rad(Lighting.GeographicLatitude)
	return Vector3.new(-math.sin(H), math.cos(H) * math.cos(L), math.cos(H) * math.sin(L)).Unit
end

local function measureSun()
	local saved = Lighting.ClockTime
	local varied = false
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
	local y = sunDirAt(c).Y
	local L = CFG.SkyLit
	local dip = smoothstep(0, L.FlipDip, math.abs(y - L.FlipAt))
	if y >= L.FlipAt then return litClock(c), dip, y >= L.MinSunY end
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
	local dir = sunDirAt(sunClockFor(eq))
	return (CFrame.fromAxisAngle(tiltAxis, math.rad(CFG.BlueDwarf.Tilt)) * dir).Unit
end

---------------------------------------------------------------------------
-- Sky discs
-- Drawn in screen space (a ScreenGui behind all other UI) at the projected
-- direction of each body. 3D billboards out at sky distance get swallowed by
-- the Atmosphere (they turned into dark grey discs in testing); screen-space
-- discs are never fogged. A ray towards each body hides it behind hills and
-- buildings, with a short fade so it doesn't pop.
---------------------------------------------------------------------------
local bodies = {}
local screen -- the ScreenGui
local occParams = RaycastParams.new()
occParams.FilterType = Enum.RaycastFilterType.Exclude
occParams.IgnoreWater = true

local function makeBody(name, deg, scale, brightness)
	local gui = Instance.new("Frame")
	gui.Name = name
	gui.AnchorPoint = Vector2.new(0.5, 0.5)
	gui.BackgroundTransparency = 1
	gui.BorderSizePixel = 0
	gui.Visible = false
	local b = { gui = gui, layers = {}, scale = scale, deg = deg, occ = 1, brightness = brightness }
	bodies[name] = b
	return b
end

-- A soft disc: a circle of the given fraction of the body's frame.
local function addLayer(b, frac, color, transparency)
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
	f.Parent = b.gui
	table.insert(b.layers, { frame = f, base = transparency })
	return f
end

local function setFade(b, visible)
	-- visible 0..1; layers fade towards fully transparent
	visible *= b.occ
	if b.lastFade and math.abs(b.lastFade - visible) < 0.004 then return end
	b.lastFade = visible
	for _, l in ipairs(b.layers) do
		l.frame.BackgroundTransparency = 1 - (1 - l.base) * visible
	end
	if b.image then
		b.image.ImageTransparency = 1 - visible
	end
	b.shown = visible > 0.01
end

local function placeBody(b, cam, dir, dt)
	local camPos = cam.CFrame.Position
	local vp = cam.ViewportSize
	local pt = cam:WorldToViewportPoint(camPos + dir * 1000)
	local px = vp.Y * (b.deg * b.scale) / cam.FieldOfView
	local margin = px / 2
	local inView = pt.Z > 0 and pt.X > -margin and pt.X < vp.X + margin and pt.Y > -margin and pt.Y < vp.Y + margin
	-- hidden behind the world?
	local target = 1
	if inView and b.shown ~= false then
		local hit = workspace:Raycast(camPos, dir * CFG.BodyDistance, occParams)
		if hit then target = 0 end
	end
	b.occ += (target - b.occ) * math.min(1, dt * 10)
	b.gui.Position = UDim2.fromOffset(pt.X, pt.Y)
	b.gui.Size = UDim2.fromOffset(px, px)
	b.gui.Visible = inView and b.shown ~= false and b.occ > 0.01
end

---------------------------------------------------------------------------
-- Constellations
-- Each star has a fixed place on a sphere that turns about the same pole as
-- the suns. A figure whose Season is S stands opposite the red giant in the
-- middle of season S, so it is highest at midnight then.
---------------------------------------------------------------------------
local figures = {} -- { gui, centre = {a, s, b}, radius, stars = {...}, lines = {...}, visible }
local starList = {} -- every star, for the staggered occlusion rays
local starLayer
local poleP, poleE1, poleE2 = Vector3.yAxis, Vector3.xAxis, Vector3.zAxis
local noonClock = 12
local starQuality = CFG.Stars.Quality[2]
local rayCursor = 0
local twinkleRng = Random.new(5)
local starClock = 0

-- (ra, dec) in radians -> coefficients on the turning frame
local function celestial(ra, dec)
	local cd = math.cos(dec)
	return { a = cd * math.cos(ra), s = math.sin(dec), b = cd * math.sin(ra) }
end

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

local function buildStars()
	starLayer = Instance.new("Frame")
	starLayer.Name = "Stars"
	starLayer.Size = UDim2.fromScale(1, 1)
	starLayer.BackgroundTransparency = 1
	starLayer.Visible = false
	starLayer.Parent = screen
	for _, def in ipairs(ConstellationData.List) do
		local gui = Instance.new("Frame")
		gui.Name = def.Name
		gui.Size = UDim2.fromScale(1, 1)
		gui.BackgroundTransparency = 1
		gui.Visible = false
		gui.Parent = starLayer
		-- season S is opposite the red giant at mid-season; 0 = round the pole
		local ra0 = def.Season == 0 and 0 or math.rad((def.Season - 0.5) * 90 + 180)
		local dec0 = math.rad(def.Dec)
		local fig = { gui = gui, centre = celestial(ra0, dec0), radius = 0, stars = {}, lines = {}, visible = false }
		local cosDec = math.max(0.05, math.cos(dec0))
		for _, s in ipairs(def.Stars) do
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.BackgroundColor3 = LOOK.Stars.Color
			f.BackgroundTransparency = 1
			f.BorderSizePixel = 0
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = f
			f.Parent = gui
			local star = celestial(ra0 + math.rad(s[1]) / cosDec, math.clamp(dec0 + math.rad(s[2]), -1.55, 1.55))
			star.frame = f
			star.size = s[3]
			star.occ = 1
			star.occTarget = 1
			star.alpha = 0
			star.dir = Vector3.yAxis
			star.fig = fig
			star.rate = twinkleRng:NextNumber(CFG.Stars.TwinkleRate[1], CFG.Stars.TwinkleRate[2])
			star.ph = twinkleRng:NextNumber(0, 6.28)
			table.insert(fig.stars, star)
			table.insert(starList, star)
			fig.radius = math.max(fig.radius, math.sqrt(s[1] * s[1] + s[2] * s[2]))
		end
		for _, l in ipairs(def.Lines) do
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.BackgroundColor3 = LOOK.Stars.Line
			f.BackgroundTransparency = 1
			f.BorderSizePixel = 0
			f.ZIndex = 0
			f.Parent = gui
			table.insert(fig.lines, { frame = f, from = fig.stars[l[1]], to = fig.stars[l[2]] })
		end
		table.insert(figures, fig)
	end
end

-- Nameless field stars, grouped into patches of sky so they cull like figures.
local function buildField()
	local S = CFG.Stars
	local rng = Random.new(S.FieldSeed)
	local sectors = {}
	for i = 1, S.FieldSectors do
		-- evenly spread centres (a golden-angle spiral over the sphere)
		local y = 1 - (i - 0.5) / S.FieldSectors * 2
		local ra = i * 2.39996
		local gui = Instance.new("Frame")
		gui.Name = "Field" .. i
		gui.Size = UDim2.fromScale(1, 1)
		gui.BackgroundTransparency = 1
		gui.Visible = false
		gui.Parent = starLayer
		local fig = { gui = gui, centre = celestial(ra, math.asin(y)), radius = 0, stars = {}, lines = {}, visible = false }
		sectors[i] = fig
		table.insert(figures, fig)
	end
	for _ = 1, S.FieldCount do
		local dec = math.asin(rng:NextNumber(-1, 1))
		local star = celestial(rng:NextNumber(0, 2 * math.pi), dec)
		local best, bestDot = sectors[1], -2
		for _, fig in ipairs(sectors) do
			local c = fig.centre
			local d = c.a * star.a + c.s * star.s + c.b * star.b
			if d > bestDot then best, bestDot = fig, d end
		end
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BackgroundColor3 = LOOK.Stars.Color
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Parent = best.gui
		star.frame = f
		star.size = rng:NextNumber() < 0.8 and 0 or 1
		star.occ, star.occTarget, star.alpha, star.dir, star.fig = 1, 1, 0, Vector3.yAxis, best
		star.rate = rng:NextNumber(S.TwinkleRate[1], S.TwinkleRate[2])
		star.ph = rng:NextNumber(0, 6.28)
		table.insert(best.stars, star)
		table.insert(starList, star)
		best.radius = math.max(best.radius, math.deg(math.acos(math.clamp(bestDot, -1, 1))))
	end
end

local function hideStars()
	if starLayer and starLayer.Visible then starLayer.Visible = false end
end

-- One staggered batch of rays: is the star behind a hill or a wall?
local function probeStars(camPos)
	local n = #starList
	local left, tries = starQuality.Rays, 0
	while left > 0 and tries < n do
		rayCursor = rayCursor % n + 1
		tries += 1
		local star = starList[rayCursor]
		if star.fig.visible and star.onScreen then
			star.occTarget = workspace:Raycast(camPos, star.dir * CFG.BodyDistance, occParams) and 0 or 1
			left -= 1
		end
	end
end

-- level: overall star visibility 0..1 (night, weather, moon).
local function stepStars(cam, dt, level, yearFraction)
	if level < 0.02 or #figures == 0 then
		hideStars()
		return
	end
	starLayer.Visible = true
	local S = CFG.Stars
	local camCF = cam.CFrame
	local camPos, look = camCF.Position, camCF.LookVector
	local vp = cam.ViewportSize
	local pxScale = vp.Y / 1080
	local halfDiag = math.deg(math.atan(math.tan(math.rad(cam.FieldOfView / 2)) * math.sqrt(1 + (vp.X / vp.Y) ^ 2)))
	-- the sphere's turn: the hour, minus the red giant's place in the year
	local phi = (Lighting.ClockTime - noonClock) / 24 * 2 * math.pi - yearFraction * 2 * math.pi
	local c, s = math.cos(phi), math.sin(phi)
	local U = poleE1 * c + poleE2 * s
	local V = poleE2 * c - poleE1 * s
	local k = math.min(1, dt * 8)
	starClock += dt
	local twinkle = starQuality.Twinkle and S.Twinkle or 0
	for _, fig in ipairs(figures) do
		local ce = fig.centre
		local centre = U * ce.a + V * ce.b + poleP * ce.s
		local limit = math.cos(math.rad(math.min(179, halfDiag + fig.radius + 2)))
		local show = centre.Y > -math.sin(math.rad(fig.radius)) and centre:Dot(look) > limit
		if show ~= fig.visible then
			fig.visible = show
			fig.gui.Visible = show
		end
		if show then
			for _, star in ipairs(fig.stars) do
				local dir = U * star.a + V * star.b + poleP * star.s
				star.dir = dir
				local pt = cam:WorldToViewportPoint(camPos + dir * 1000)
				star.onScreen = pt.Z > 0 and pt.X > 0 and pt.X < vp.X and pt.Y > 0 and pt.Y < vp.Y
				star.x, star.y, star.front = pt.X, pt.Y, pt.Z > 0
				star.occ += (star.occTarget - star.occ) * k
				local a = star.front and level * S.Alpha[star.size] * star.occ * smoothstep(S.HorizonFade[1], S.HorizonFade[2], dir.Y) or 0
				star.steady = a
				if twinkle > 0 and a > 0 then
					a *= 1 - twinkle * (0.5 + 0.5 * math.sin(starClock * star.rate + star.ph))
				end
				if math.abs(a - star.alpha) > 0.01 or (a == 0) ~= (star.alpha == 0) then
					star.alpha = a
					star.frame.BackgroundTransparency = 1 - a
				end
				local px = S.SizePx[star.size] * pxScale
				star.frame.Position = UDim2.fromOffset(pt.X, pt.Y)
				star.frame.Size = UDim2.fromOffset(px, px)
			end
			for _, line in ipairs(fig.lines) do
				local p, q = line.from, line.to
				local a = starQuality.Lines and p.front and q.front and math.min(p.steady, q.steady) * S.LineAlpha / S.Alpha[1] or 0
				a = math.floor(a * 100 + 0.5) / 100
				if a ~= line.alpha then
					line.alpha = a
					line.frame.BackgroundTransparency = 1 - math.min(1, a)
				end
				if a > 0 then
					local dx, dy = q.x - p.x, q.y - p.y
					line.frame.Position = UDim2.fromOffset((p.x + q.x) / 2, (p.y + q.y) / 2)
					line.frame.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), S.LineWidth)
					line.frame.Rotation = math.deg(math.atan2(dy, dx))
				end
			end
		end
	end
	probeStars(camPos)
end

---------------------------------------------------------------------------
-- Shooting stars: pooled streaks, client only, at night under a clear sky
---------------------------------------------------------------------------
local meteors = {} -- pool: { head, tail, t, dur, from, to, live }
local meteorRng = Random.new()
local meteorWait = 0

local function buildMeteors()
	for i = 1, CFG.Meteors.Pool do
		local m = { live = false }
		for _, part in ipairs({ "tail", "head" }) do
			local f = Instance.new("Frame")
			f.Name = "Meteor" .. i .. part
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.BackgroundColor3 = LOOK.Stars.Color
			f.BackgroundTransparency = 1
			f.BorderSizePixel = 0
			f.Visible = false
			f.Parent = starLayer
			m[part] = f
		end
		meteors[i] = m
	end
end

local function launchMeteor(look)
	local M = CFG.Meteors
	local m
	for _, c in ipairs(meteors) do
		if not c.live then m = c break end
	end
	if not m then return end
	-- a start point near where the player looks, above the land
	local from
	for _ = 1, 6 do
		local spread = math.rad(M.Cone)
		local d = (CFrame.lookAt(Vector3.zero, look) * CFrame.Angles(meteorRng:NextNumber(-spread, spread) * 0.6, meteorRng:NextNumber(-spread, spread), 0)).LookVector
		if d.Y > M.MinHeight then from = d break end
	end
	if not from then return end
	-- travel along the sky, more down than up
	local side = from:Cross(Vector3.yAxis)
	if side.Magnitude < 0.01 then side = Vector3.xAxis end
	local dirOnSky = (side.Unit * meteorRng:NextNumber(-1, 1) + from:Cross(side.Unit) * meteorRng:NextNumber(-0.2, 1)).Unit
	local travel = math.rad(meteorRng:NextNumber(M.Travel[1], M.Travel[2]))
	m.from = from
	m.axis = from:Cross(dirOnSky).Unit
	m.travel = travel
	m.t = 0
	m.dur = meteorRng:NextNumber(M.Duration[1], M.Duration[2])
	m.live = true
end

local function drawStreak(frame, cam, a, b, alpha, width)
	local camPos = cam.CFrame.Position
	local p = cam:WorldToViewportPoint(camPos + a * 1000)
	local q = cam:WorldToViewportPoint(camPos + b * 1000)
	if p.Z <= 0 or q.Z <= 0 or alpha <= 0.01 then
		frame.Visible = false
		return
	end
	local dx, dy = q.X - p.X, q.Y - p.Y
	frame.Position = UDim2.fromOffset((p.X + q.X) / 2, (p.Y + q.Y) / 2)
	frame.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), width)
	frame.Rotation = math.deg(math.atan2(dy, dx))
	frame.BackgroundTransparency = 1 - alpha
	frame.Visible = true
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
			launchMeteor(cam.CFrame.LookVector)
		end
	end
	local width = M.Width * cam.ViewportSize.Y / 1080
	local trail = math.rad(M.Trail)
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
				local mid = CFrame.fromAxisAngle(m.axis, math.max(0, ang - trail * 0.4)) * m.from
				local tail = CFrame.fromAxisAngle(m.axis, math.max(0, ang - trail)) * m.from
				local fade = level * math.sin(u * math.pi) ^ 0.6 -- in, then out
				drawStreak(m.head, cam, mid, head, fade, width)
				drawStreak(m.tail, cam, tail, mid, fade * 0.35, width)
			end
		end
	end
end

-- 0 (weakest device) .. 3. Level 0 still shows every star, without the lines.
function Sky.setQuality(level)
	starQuality = CFG.Stars.Quality[math.clamp(math.floor(level), 0, 3)]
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
-- Moon images
---------------------------------------------------------------------------
local moonImages = {} -- [phase] = EditableImage
local moonOk = true

local function moonPixels(phase)
	local n = CFG.Moon.Resolution
	local k = CFG.Moon.LitFraction[phase] or 1
	local a = math.acos(math.clamp(1 - 2 * k, -1, 1))
	local lx, lz = math.sin(a), -math.cos(a)
	local buf = buffer.create(n * n * 4)
	local tint = LOOK.Moon.Tint
	for py = 0, n - 1 do
		for px = 0, n - 1 do
			local x = (px + 0.5) / n * 2 - 1
			local y = (py + 0.5) / n * 2 - 1
			local r2 = x * x + y * y
			local o = (py * n + px) * 4
			if r2 < 1 then
				local z = math.sqrt(1 - r2)
				local lit = smoothstep(-0.06, 0.08, x * lx + z * lz)
				-- maria (dark seas) and craters
				local mar = math.noise(x * 1.6 + 3.1, y * 1.6 - 1.7, 0.3)
				local cr = math.noise(x * 7.5, y * 7.5, 2.2)
				local alb = 0.86 - math.max(0, mar) * 0.42 - math.max(0, cr - 0.25) * 0.5
				local limb = 0.78 + 0.22 * z -- slightly darker at the rim
				local v = alb * limb
				local edge = math.clamp((1 - math.sqrt(r2)) * n * 0.5, 0, 1)
				local bright = lit * v + (1 - lit) * 0.05 -- faint earthshine
				buffer.writeu8(buf, o, math.floor(math.clamp(tint.R * bright, 0, 1) * 255))
				buffer.writeu8(buf, o + 1, math.floor(math.clamp(tint.G * bright, 0, 1) * 255))
				buffer.writeu8(buf, o + 2, math.floor(math.clamp(tint.B * bright, 0, 1) * 255))
				buffer.writeu8(buf, o + 3, math.floor(edge * (0.55 + 0.45 * lit) * 255))
			else
				buffer.writeu8(buf, o + 3, 0)
			end
		end
	end
	return buf
end

local function moonImage(phase)
	if moonImages[phase] then return moonImages[phase] end
	if not moonOk then return nil end
	local ok, img = pcall(function()
		local n = CFG.Moon.Resolution
		local e = AssetService:CreateEditableImage({ Size = Vector2.new(n, n) })
		e:WritePixelsBuffer(Vector2.zero, Vector2.new(n, n), moonPixels(phase))
		return e
	end)
	if not ok or not img then
		moonOk = false
		warn("[Sky] EditableImage unavailable, using the Sky moon instead: " .. tostring(img))
		return nil
	end
	moonImages[phase] = img
	return img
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
local contributions = {} -- [name] = { Density, Haze, Offset, Color, Glare }
local flashLevel = 0
local lookUp = 0 -- 0 looking level .. 1 looking up, smoothed
local skyDrift = 0 -- degrees the skybox is turned
local skyNow: string? = nil -- name of the painted sky on show
local swap = nil -- the change under way: { name, box, ready, t, stage }
local hazeNow: Color3? = nil -- the painted sky's horizon colour, eased
-- what CloudCards reads: the weather's cloud cover, the sky's cloud colour, the sky-change veil
local cardCover, cardColour, cardVeil = 0, nil :: Color3?, 0
local started = false
local skyObj, atmo, clouds, grade
local lastPhase = 0
local folder

function Sky.setContribution(name, t)
	contributions[name] = t
end

-- Lightning: brief flash, 0..1 (several flashes stack, capped).
function Sky.flash(strength)
	flashLevel = math.min(1.5, flashLevel + strength)
end

-- For CloudCards: cloud cover 0..1, the current painted sky's cloud colour
-- (nil without painted skies), and how closed the sky-change veil is (0..1).
function Sky.cloudLook(): (number, Color3?, number)
	return cardCover, cardColour, cardVeil
end

function Sky.directions()
	local st = WorldTime.state()
	return {
		red = sunDirAt(sunClockFor(st.clock)),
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

local function wantedSky(st, w, blueAlone)
	local events = CFG.SkySet.Events
	if blueAlone > CFG.SkySet.BlueHourFrom and events.BlueHour[w.name] then return "BlueHour" end
	local slot = timeSlot(st.clock)
	if slot == "Night" and st.fullMoon and events.FullMoon[w.name] then return "FullMoon" end
	return w.name .. slot
end

local function setFaces(box)
	skyObj.SkyboxLf, skyObj.SkyboxBk, skyObj.SkyboxRt, skyObj.SkyboxFt = box.Lf, box.Bk, box.Rt, box.Ft
	skyObj.SkyboxUp, skyObj.SkyboxDn = box.Up, box.Dn or LOOK.SkyDown or box.Up
end

local function beginSwap(name)
	local box = LOOK.Skies[name]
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
		if want == skyNow then return 0 end
		if skyNow == nil then
			-- the first sky of the session needs no veil
			local box = LOOK.Skies[want]
			if box then setFaces(box) end
			skyNow = want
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
		skyNow = swap.name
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

local function buildBodies()
	screen = Instance.new("ScreenGui")
	screen.Name = "SkyBodies"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = -100 -- behind every other interface
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	folder = screen
	buildStars() -- first, so the suns and the moon draw over the stars
	buildField()
	buildMeteors()

	local r = makeBody("RedGiant", CFG.RedGiant.AngularSize, 3.2, CFG.RedGiant.Brightness)
	addLayer(r, 1, LOOK.RedGiant.Glow, 0.93) -- wide halo
	addLayer(r, 0.6, LOOK.RedGiant.Glow, 0.8)
	addLayer(r, 0.42, LOOK.RedGiant.Glow, 0.55)
	r.core = addLayer(r, 1 / 3.2, LOOK.RedGiant.Core, 0)
	r.gui.Parent = screen

	local b = makeBody("BlueDwarf", CFG.BlueDwarf.AngularSize, 8, CFG.BlueDwarf.Brightness)
	addLayer(b, 1, LOOK.BlueDwarf.Glow, 0.9)
	addLayer(b, 0.45, LOOK.BlueDwarf.Glow, 0.7)
	addLayer(b, 0.24, LOOK.BlueDwarf.Glow, 0.35)
	addLayer(b, 1 / 8, LOOK.BlueDwarf.Core, 0)
	b.gui.Parent = screen

	local m = makeBody("Moon", CFG.Moon.AngularSize, 2.2, CFG.Moon.Brightness)
	addLayer(m, 1, LOOK.Moon.Halo, 0.94)
	m.halo = m.layers[1]
	-- the full moon's gilt rim: a gold disc just wider than the moon, behind it
	addLayer(m, (1 + CFG.Moon.RimWidth) / 2.2, LOOK.Moon.GiltRim, 1)
	m.rim = m.layers[2]
	local img = Instance.new("ImageLabel")
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromScale(1 / 2.2, 1 / 2.2)
	img.BackgroundTransparency = 1
	img.Parent = m.gui
	m.image = img
	m.gui.Parent = screen
end

local function applyMoonPhase(phase)
	local m = bodies.Moon
	local img = moonImage(phase)
	if img then
		m.image.ImageContent = Content.fromObject(img)
		skyObj.MoonAngularSize = 0 -- the billboard replaces it
	else
		m.image.Visible = false
		skyObj.MoonAngularSize = CFG.Moon.SkyAngularSize
		local id = CFG.Moon.Textures[phase]
		if id and id ~= "" then skyObj.MoonTextureId = id end
	end
	-- the halo grows with the phase
	m.halo.base = 1 - (0.02 + 0.06 * (phase / 4))
	m.rim.base = phase == 4 and 0 or 1 -- gold touches the sky on the full moon only
	m.lastFade = nil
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
	local engineClk, lightDip, engineTrue = engineClock(trueClk)

	if not override then
		Lighting.ClockTime = engineClk
	end
	-- Roblox's own sun disc only shows while it is where the red giant truly is
	local sunSize = engineTrue and CFG.RedGiant.SkySunAngularSize or 0
	if skyObj.SunAngularSize ~= sunSize then skyObj.SunAngularSize = sunSize end

	-- directions
	local redDir = sunDirAt(trueClk)
	local blueDir = blueDirAt(st.clock)
	local moonDir = sunDirAt(trueClk + 12) -- the moon rides the sun's arc, half a day behind
	local redUp = smoothstep(-0.03, 0.05, redDir.Y)
	local blueUp = smoothstep(-0.02, 0.05, blueDir.Y)
	local blueAlone = blueUp * (1 - redUp)

	-- moon phase
	if st.phase ~= lastPhase then
		lastPhase = st.phase
		applyMoonPhase(st.phase)
	end

	-- atmosphere contributions (dawn fog etc.)
	local addDensity, addHaze, addOffset, addGlare = 0, 0, 0, 0
	local fogColor, fogWeight = nil, 0
	for _, c in pairs(contributions) do
		addDensity += c.Density or 0
		addHaze += c.Haze or 0
		addOffset += c.Offset or 0
		addGlare += c.Glare or 0
		if c.Color and (c.Weight or 0) > fogWeight then
			fogColor, fogWeight = c.Color, c.Weight
		end
	end

	-- bodies
	local visible = w.Sun * (1 - math.clamp(addDensity * 1.4, 0, 0.85))
	local r = bodies.RedGiant
	placeBody(r, cam, redDir, dt)
	local high = math.floor(smoothstep(0, 0.35, redDir.Y) * 50 + 0.5) / 50
	if high ~= r.high then
		r.high = high
		r.core.BackgroundColor3 = LOOK.RedGiant.HorizonCore:Lerp(LOOK.RedGiant.Core, high)
		local glow = LOOK.RedGiant.HorizonGlow:Lerp(LOOK.RedGiant.Glow, high)
		for i = 1, 3 do r.layers[i].frame.BackgroundColor3 = glow end
	end
	setFade(r, visible * smoothstep(-0.08, 0.02, redDir.Y))
	local b = bodies.BlueDwarf
	placeBody(b, cam, blueDir, dt)
	setFade(b, visible * smoothstep(-0.05, 0.01, blueDir.Y))
	local m = bodies.Moon
	placeBody(m, cam, moonDir, dt)
	local dayGlow = math.max(redUp, blueUp * 0.6)
	setFade(m, visible * smoothstep(-0.06, 0.03, moonDir.Y) * (1 - 0.75 * dayGlow))

	-- seasons and stars
	if st.season ~= seasonNow then
		seasonNow = st.season
		applySeasonSkybox(st.season)
	end
	local season = seasonLook(st)
	local veil = paintedSkies() and stepSwap(dt, wantedSky(st, w, blueAlone)) or 0
	-- from server time, so every player sees the same sky
	local drift = (workspace:GetServerTimeNow() * CFG.SkyDrift.DegreesPerMinute / 60) % 360
	if math.abs(drift - skyDrift) > CFG.SkyDrift.Step then
		skyDrift = drift
		skyObj.SkyboxOrientation = Vector3.new(0, drift, 0)
	end
	local nightLevel = smoothstep(0.03, 0.16, -redDir.Y) * (1 - 0.7 * blueUp)
	local starLevel = visible * nightLevel * (1 - CFG.Stars.MoonDim * st.moonLight)
	stepStars(cam, dt, starLevel, st.yearFraction)
	stepMeteors(cam, dt, visible * nightLevel, st.seasonProgress < 1 / WorldTime.CFG.SeasonCycles)

	flashLevel = math.max(0, flashLevel - dt * 6)
	if override then return end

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
	shift = shift:Lerp(grey(shift), w.Grey)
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
	atmo.Density = math.clamp((A.Density + p.Dens + season.Density + w.Atmo + addDensity) * lerp(1, U.Density, lookUp), 0, 1)
	local painted = paintedSkies() and CFG.SkySet.Painted or nil
	local weatherHaze = w.Haze * (painted and painted.WeatherHaze or 1)
	local haze = math.clamp((A.Haze + p.Haze + season.Haze + weatherHaze + addHaze) * lerp(1, U.Haze, up), 0, 10)
	atmo.Haze = lerp(haze, V.Haze, veil)
	atmo.Offset = math.clamp(A.Offset + addOffset, 0, 1)
	atmo.Glare = math.max(0, A.Glare * (1 - w.Grey) + addGlare)
	local ac = p.AtmoCol:Lerp(grey(p.AtmoCol), w.Grey * 0.8)
	if bh > 0.001 then ac = ac:Lerp(LOOK.BlueHour.Tint, bh * 0.5) end
	local box = skyNow and LOOK.Skies and LOOK.Skies[skyNow]
	if box and box.Haze then
		-- the fog meets the painted horizon in its own colour, so land and sky join
		hazeNow = (hazeNow or box.Haze):Lerp(box.Haze, math.min(1, dt * CFG.SkySet.HazeSpeed))
		ac = ac:Lerp(hazeNow, CFG.SkySet.HazeTint)
	end
	if fogColor then ac = ac:Lerp(fogColor, math.clamp(fogWeight, 0, 1)) end
	atmo.Color = ac
	atmo.Decay = p.Decay:Lerp(grey(p.Decay), w.Grey * 0.8)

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
	grade.Contrast = G.Contrast + 0.04 * w.wet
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
function Sky.start()
	if started then return end
	started = true
	ensureObjects()
	measureSun()
	measureLitClocks()
	measurePole()
	skyObj.SunAngularSize = CFG.RedGiant.SkySunAngularSize
	skyObj.CelestialBodiesShown = true
	buildBodies()
	scanMapClouds()
	task.spawn(function()
		while started do
			task.wait(10)
			scanMapClouds()
		end
	end)
	-- the sky discs are hidden by the world, not by people, grass, rain or fog
	task.spawn(function()
		while started do
			local list = {}
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr.Character then table.insert(list, plr.Character) end
			end
			for _, n in ipairs({ "ClientGrass", "ClientWeather", "ClientDawnFog" }) do
				local f = workspace:FindFirstChild(n)
				if f then table.insert(list, f) end
			end
			occParams.FilterDescendantsInstances = list
			task.wait(1)
		end
	end)
	RunService:BindToRenderStep("ElysiumSky", Enum.RenderPriority.Camera.Value + 2, step)
end

function Sky.stop()
	if not started then return end
	started = false
	RunService:UnbindFromRenderStep("ElysiumSky")
	if folder then folder:Destroy() end
	table.clear(bodies)
	table.clear(figures)
	table.clear(starList)
	table.clear(meteors)
	starLayer = nil
	lastPhase = 0
	seasonNow = 0
	skyNow, swap, hazeNow = nil, nil, nil
end

return Sky

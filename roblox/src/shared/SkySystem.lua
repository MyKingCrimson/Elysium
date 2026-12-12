-- Elysium: Ringbearers — client sky: binary suns, phased moon, lighting, clouds
-- Put this ModuleScript in ReplicatedStorage, named "SkySystem".
-- Started by StarterPlayerScripts.WorldClient. Client only.
--
-- What it does every frame
--   * Reads the shared clock (WorldTime) and weather (WeatherData) and writes
--     Lighting.ClockTime. The game clock runs unevenly (long day, short night);
--     Lighting.ClockTime is nudged so the real Roblox sun touches the horizon
--     exactly at 06:00 and 18:00 game time, whatever the latitude does.
--   * Red giant: the real Roblox sun (light and shadows). Its disc is drawn
--     large and orange-red by a screen-space disc on the sun's direction.
--     Lighting is warm and a little softer and dimmer than a normal sun.
--   * Blue dwarf: a visual-only sky disc, small and very bright blue-white.
--     It rises CFG.BlueDwarf.Lead game minutes before the red giant and sets
--     the same time after it, on a slightly tilted orbit. While it is up alone
--     the world takes a cool blue tint ("blue hour").
--   * Moon: larger than normal, four phases (crescent, half, gibbous, full),
--     drawn on an EditableImage. Night brightness rises with the phase. If
--     EditableImage is not allowed it falls back to the Sky moon, swapping
--     Sky.MoonTextureId from CFG.Moon.Textures if you upload phase textures.
--   * Weather: cloud cover, cloud colour, brightness, grey wash, atmosphere.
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
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime"))
local WeatherData = require(ReplicatedStorage:WaitForChild("WeatherData"))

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
		Core = Color3.fromRGB(255, 132, 70),
		Glow = Color3.fromRGB(255, 92, 44),
		HorizonCore = Color3.fromRGB(255, 84, 40), -- redder when low
		Brightness = 1.6, -- billboard brightness (bloom)
	},
	BlueDwarf = {
		AngularSize = 1.3,
		Lead = 20, -- game minutes it rises before / sets after the red giant
		Tilt = 7, -- degrees its orbit is tilted from the red giant's
		Core = Color3.fromRGB(236, 246, 255),
		Glow = Color3.fromRGB(140, 186, 255),
		Brightness = 4,
	},
	BlueHour = {
		Tint = Color3.fromRGB(96, 132, 210), -- ambient tint while the blue dwarf is up alone
		Strength = 0.55,
	},
	Moon = {
		AngularSize = 7, -- billboard moon, degrees
		SkyAngularSize = 24, -- Sky.MoonAngularSize when the Sky moon is used (default 11)
		Textures = {}, -- optional Sky.MoonTextureId per phase {crescent, half, gibbous, full}
		LitFraction = { 0.22, 0.5, 0.78, 1 }, -- share of the disc lit per phase
		Resolution = 128,
		Tint = Color3.fromRGB(232, 236, 246),
		Brightness = 1.4,
	},
	-- Night palette at the darkest (crescent) and brightest (full) moon.
	NightDark = {
		Bright = 0.12, Amb = Color3.fromRGB(20, 22, 36), Out = Color3.fromRGB(34, 40, 64),
		Shift = Color3.fromRGB(56, 66, 104), AtmoCol = Color3.fromRGB(34, 40, 62), Decay = Color3.fromRGB(18, 22, 36), Exp = -0.35,
	},
	NightFull = {
		Bright = 0.65, Amb = Color3.fromRGB(46, 52, 76), Out = Color3.fromRGB(92, 104, 144),
		Shift = Color3.fromRGB(150, 170, 220), AtmoCol = Color3.fromRGB(70, 82, 118), Decay = Color3.fromRGB(40, 48, 74), Exp = -0.05,
	},
	Atmosphere = { Density = 0.27, Offset = 0.12, Haze = 1.1, Glare = 0.25 },
	-- map's cloud parts (workspace.ElysiumMap.Sky.Clouds) follow the weather
	MapClouds = { Path = { "ElysiumMap", "Sky", "Clouds" }, White = Color3.fromRGB(250, 250, 252), Storm = Color3.fromRGB(92, 96, 108) },
}
Sky.CFG = CFG

-- Daytime palette keyed by game hour. "N" entries use the moon-scaled night palette.
local KEYS = {
	{ 0, "N" },
	{ 5.2, "N" },
	{ 6.0, { Bright = 0.9, Amb = Color3.fromRGB(78, 58, 62), Out = Color3.fromRGB(150, 98, 92), Shift = Color3.fromRGB(255, 120, 74), AtmoCol = Color3.fromRGB(222, 150, 132), Decay = Color3.fromRGB(150, 86, 92), Exp = 0.05 } },
	{ 7.2, { Bright = 1.7, Amb = Color3.fromRGB(88, 76, 74), Out = Color3.fromRGB(156, 128, 116), Shift = Color3.fromRGB(255, 166, 116), AtmoCol = Color3.fromRGB(216, 188, 168), Decay = Color3.fromRGB(150, 118, 108), Exp = 0.05 } },
	{ 9.0, { Bright = 2.2, Amb = Color3.fromRGB(80, 74, 72), Out = Color3.fromRGB(142, 128, 120), Shift = Color3.fromRGB(255, 198, 162), AtmoCol = Color3.fromRGB(214, 204, 194), Decay = Color3.fromRGB(150, 130, 120), Exp = 0 } },
	{ 15.0, { Bright = 2.2, Amb = Color3.fromRGB(80, 74, 72), Out = Color3.fromRGB(142, 128, 120), Shift = Color3.fromRGB(255, 198, 162), AtmoCol = Color3.fromRGB(214, 204, 194), Decay = Color3.fromRGB(150, 130, 120), Exp = 0 } },
	{ 16.8, { Bright = 1.7, Amb = Color3.fromRGB(88, 74, 70), Out = Color3.fromRGB(158, 124, 108), Shift = Color3.fromRGB(255, 156, 100), AtmoCol = Color3.fromRGB(218, 178, 150), Decay = Color3.fromRGB(150, 110, 96), Exp = 0.05 } },
	{ 18.0, { Bright = 0.85, Amb = Color3.fromRGB(80, 54, 58), Out = Color3.fromRGB(150, 88, 80), Shift = Color3.fromRGB(255, 104, 62), AtmoCol = Color3.fromRGB(224, 132, 110), Decay = Color3.fromRGB(150, 70, 80), Exp = 0.05 } },
	{ 18.9, "N" },
	{ 24, "N" },
}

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
	return blendPalette(CFG.NightDark, CFG.NightFull, moonLight)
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

local function sunDirAt(c)
	local f = (c % 24) / 24 * SAMPLES
	local i = math.floor(f)
	local a, b = sunTable[i], sunTable[math.min(i + 1, SAMPLES)]
	return a:Lerp(b, f - i).Unit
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
	local tint = CFG.Moon.Tint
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
			if p:IsA("BasePart") then table.insert(mapClouds, p) end
		end
	end
	if #mapClouds ~= before then mapCloudGrey = -1 end -- recolour newly streamed clouds
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local contributions = {} -- [name] = { Density, Haze, Offset, Color, Glare }
local flashLevel = 0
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

function Sky.directions()
	local st = WorldTime.state()
	return {
		red = sunDirAt(sunClockFor(st.clock)),
		blue = blueDirAt(st.clock),
		moon = Lighting:GetMoonDirection(),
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

local function buildBodies()
	screen = Instance.new("ScreenGui")
	screen.Name = "SkyBodies"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = -100 -- behind every other interface
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	folder = screen

	local r = makeBody("RedGiant", CFG.RedGiant.AngularSize, 3.2, CFG.RedGiant.Brightness)
	addLayer(r, 1, CFG.RedGiant.Glow, 0.93) -- wide halo
	addLayer(r, 0.6, CFG.RedGiant.Glow, 0.8)
	addLayer(r, 0.42, CFG.RedGiant.Glow, 0.55)
	r.core = addLayer(r, 1 / 3.2, CFG.RedGiant.Core, 0)
	r.gui.Parent = screen

	local b = makeBody("BlueDwarf", CFG.BlueDwarf.AngularSize, 8, CFG.BlueDwarf.Brightness)
	addLayer(b, 1, CFG.BlueDwarf.Glow, 0.9)
	addLayer(b, 0.45, CFG.BlueDwarf.Glow, 0.7)
	addLayer(b, 0.24, CFG.BlueDwarf.Glow, 0.35)
	addLayer(b, 1 / 8, CFG.BlueDwarf.Core, 0)
	b.gui.Parent = screen

	local m = makeBody("Moon", CFG.Moon.AngularSize, 2.2, CFG.Moon.Brightness)
	addLayer(m, 1, Color3.fromRGB(180, 196, 230), 0.94)
	m.halo = m.layers[1]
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

	if not override then
		Lighting.ClockTime = sunClockFor(st.clock)
	end

	-- directions
	local redDir = Lighting:GetSunDirection()
	local blueDir = blueDirAt(st.clock)
	local moonDir = Lighting:GetMoonDirection()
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
	r.core.BackgroundColor3 = CFG.RedGiant.HorizonCore:Lerp(CFG.RedGiant.Core, smoothstep(0, 0.35, redDir.Y))
	setFade(r, visible * smoothstep(-0.08, 0.02, redDir.Y))
	local b = bodies.BlueDwarf
	placeBody(b, cam, blueDir, dt)
	setFade(b, visible * smoothstep(-0.05, 0.01, blueDir.Y))
	local m = bodies.Moon
	placeBody(m, cam, moonDir, dt)
	local dayGlow = math.max(redUp, blueUp * 0.6)
	setFade(m, visible * smoothstep(-0.06, 0.03, moonDir.Y) * (1 - 0.75 * dayGlow))

	flashLevel = math.max(0, flashLevel - dt * 6)
	if override then return end

	-- lighting palette
	local p = paletteAt(st.clock, st.moonLight)
	local day = smoothstep(-0.05, 0.25, redDir.Y)
	local bright = p.Bright * lerp(1, w.Light, 0.4 + 0.6 * day)
	local amb, out, shift = p.Amb, p.Out, p.Shift
	-- blue hour
	local bh = blueAlone * CFG.BlueHour.Strength
	if bh > 0.001 then
		amb = amb:Lerp(CFG.BlueHour.Tint, bh * 0.6)
		out = out:Lerp(CFG.BlueHour.Tint, bh)
		shift = shift:Lerp(CFG.BlueHour.Tint, bh)
	end
	-- weather washes colour towards grey
	out = out:Lerp(grey(out), w.Grey)
	shift = shift:Lerp(grey(shift), w.Grey)
	-- lightning
	if flashLevel > 0 then
		local f = math.min(1, flashLevel)
		amb = amb:Lerp(Color3.fromRGB(210, 220, 255), f * 0.8)
		out = out:Lerp(Color3.fromRGB(230, 236, 255), f * 0.8)
	end
	Lighting.Brightness = bright
	Lighting.Ambient = amb
	Lighting.OutdoorAmbient = out
	Lighting.ColorShift_Top = shift
	Lighting.ExposureCompensation = p.Exp + flashLevel * 0.9
	Lighting.ShadowSoftness = CFG.ShadowSoftness + w.Grey * 0.4
	Lighting.EnvironmentSpecularScale = CFG.SpecularBase + CFG.SpecularWet * w.wet
	Lighting.EnvironmentDiffuseScale = CFG.DiffuseBase

	-- atmosphere
	local A = CFG.Atmosphere
	atmo.Density = math.clamp(A.Density + w.Atmo + addDensity, 0, 1)
	atmo.Haze = math.clamp(A.Haze + w.Haze + addHaze, 0, 10)
	atmo.Offset = math.clamp(A.Offset + addOffset, 0, 1)
	atmo.Glare = math.max(0, A.Glare * (1 - w.Grey) + addGlare)
	local ac = p.AtmoCol:Lerp(grey(p.AtmoCol), w.Grey * 0.8)
	if bh > 0.001 then ac = ac:Lerp(CFG.BlueHour.Tint, bh * 0.5) end
	if fogColor then ac = ac:Lerp(fogColor, math.clamp(fogWeight, 0, 1)) end
	atmo.Color = ac
	atmo.Decay = p.Decay:Lerp(grey(p.Decay), w.Grey * 0.8)

	-- clouds and stars
	clouds.Cover = w.Cover
	clouds.Density = w.Density
	clouds.Color = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(70, 74, 84), w.CloudGrey)
	skyObj.StarCount = math.floor(CFG.StarCount * (1 - w.Cover * 0.9) * (1 - 0.55 * st.moonLight))

	-- grade: storms desaturate, wet ground is a little darker and richer
	grade.Saturation = -0.28 * w.Grey + 0.08 * w.wet
	grade.Brightness = -0.03 * w.wet
	grade.Contrast = 0.04 * w.wet

	if math.abs(w.CloudGrey - mapCloudGrey) > 0.03 then
		mapCloudGrey = w.CloudGrey
		local col = CFG.MapClouds.White:Lerp(CFG.MapClouds.Storm, w.CloudGrey)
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
	lastPhase = 0
end

return Sky

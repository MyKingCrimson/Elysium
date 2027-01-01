--!strict
-- Purpose: the night's stars: a field of many faint and few bright ones in their own colours, a river where they crowd, the named figures and the two Garden Planets.
-- Dependencies: ElysiumTheme (Theme.Sky.Stars), ConstellationData. SkySystem hands in its painter, its sight lines and the turning frame.
-- Public: StarSky.start(parent, host), StarSky.step(cam, dt, view), StarSky.setQuality(0..3), StarSky.stop(), StarSky.CFG.
-- Put this ModuleScript in ReplicatedStorage, named "StarSky". Client only.
--
-- Every star is one picture on the screen, placed where it stands on a sphere that turns about the suns' pole,
-- and hidden by a ray when a hill, a roof or a cloud stands before it. Nothing here lights the sky itself:
-- the night between the stars stays exactly as dark as the painting behind them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local ConstellationData = require(ReplicatedStorage:WaitForChild("ConstellationData")) :: any

export type Host = {
	useImage: ((name: string, labels: { ImageLabel }) -> ())?, -- a picture of CFG.Paint.Images, painted once and shared; nil = plain round dots
	blocked: (origin: Vector3, dir: Vector3) -> boolean, -- the world stands before this piece of sky
	cover: (origin: Vector3, dir: Vector3) -> number, -- a cloud card does, 0..1
}
export type View = {
	level: number, -- 0..1: night, weather and moon together
	year: number, -- 0..1: place in the year
	turn: number, -- radians the sphere has turned
	sun: Vector3?, -- the way to the red giant
	pole: Vector3, east: Vector3, noon: Vector3, -- the frame it turns in: noon = where the red giant stands at midday
}

local CFG = {
	Field = {
		Seed = 11,
		Sectors = 48, -- patches of sky the field is culled in
		Faint = 8, -- the higher, the fewer bright stars among the faint
		SizePx = { 2.9, 6.4 }, -- faintest and brightest nameless star, pixels on a 1080-high screen
		Alpha = { 0.62, 1 },
		Halo = 0.62, -- brightness (0..1) from which a star has a halo
		Patch = 2.4, -- how small the darker patches of the sky are: higher, more and smaller ones
		PatchDepth = 1.6, -- how sharply the patches differ
		PatchLeast = 0.12, -- share of the stars that stays in the darkest patch
	},
	Band = { -- the river of faint stars
		Tilt = 62, -- degrees between the band and the suns' path
		Node = 25, -- degrees along the path where they cross
		Width = 11, -- degrees from its middle to where it thins out
		Crowding = 6, -- how many times closer the stars stand in it
	},
	Figure = {
		-- star size 1..3 of ConstellationData
		SizePx = { 3.4, 4.6, 6 },
		Alpha = { 0.75, 0.95, 1 },
		Rest = 0.10, -- opacity of a figure's lines
		Gaze = 0.34, -- the same while the player looks at it
		GazeAngle = 9, -- degrees from the middle of the view within which a figure counts as looked at
		GazeSpeed = 0.9, -- per second
		LineWidth = 1.2, -- pixels
		LineGap = 1.4, -- how far a line stops short of its stars, in star widths
	},
	Halo = 7, -- a star's halo in star widths
	Rays = 15, -- the eight points of the brightest, in star widths
	-- the two worlds every Ringbearer was born on: they wander, they do not twinkle, and no night is without them
	Gardens = {
		{ Tint = "GardenA", SizePx = 7, Swing = 58, PerYear = 3, Phase = 0.4, Dec = 3 },
		{ Tint = "GardenB", SizePx = 6, Swing = 83, PerYear = 2, Phase = 2.6, Dec = -4 },
	},
	GardenHalo = 6,
	SunGlare = { 9, 24 }, -- degrees from the red giant, while it is up, between which a star comes out of its light: one of the Gardens hung before its rim as a red spark
	HorizonFade = { 0.03, 0.20 }, -- direction.Y between which a star comes out of the haze
	Twinkle = { 0.22, 0.65 }, -- share of a star's light that comes and goes: high up, and low over the land
	TwinkleRate = { 0.7, 3.2 }, -- radians per second, each star its own
	SightEase = 6, -- per second: how fast a star goes out behind a roof
	Behind = { 0.04, 0.3 }, -- cloud cover (0..1) from which a star dims, and from which it is gone: a cloud is see-through, a star behind it is not seen
	Moved = 0.25, -- pixels a star moves before it is placed again
	Fast = 0.00002, -- change of the view (1 - cosine) from which every star is placed each frame; else a third of them
	-- per quality level 0..3
	Quality = {
		[0] = { Field = 300, Lines = false, Rays = 3, Twinkle = false },
		{ Field = 650, Lines = false, Rays = 5, Twinkle = true },
		{ Field = 1200, Lines = true, Rays = 8, Twinkle = true },
		{ Field = 1900, Lines = true, Rays = 12, Twinkle = true },
	} :: { [number]: any },
}

local StarSky = { CFG = CFG }

type Star = {
	a: number, s: number, b: number, -- place on the turning sphere
	label: ImageLabel,
	halo: ImageLabel?, haloSize: number,
	rays: ImageLabel?,
	px: number, alpha: number, haloAlpha: number,
	twinkles: boolean, rate: number, phase: number,
	open: number, openGoal: number,
	x: number, y: number, size: number, shown: number, onScreen: boolean, steady: number,
	dir: Vector3,
}
type Line = { frame: Frame, from: Star, to: Star, alpha: number }
type Group = { gui: Frame, a: number, s: number, b: number, radius: number, stars: { Star }, lines: { Line }, visible: boolean, gaze: number }

local LOOK = Theme.Sky.Stars
local groups: { Group } = {}
local all: { Star } = {}
local gardens: { { star: Star, group: Group, spec: any } } = {}
local layer: Frame? = nil
local host: Host? = nil
local quality = 2
local cursor, tick3, clock = 0, 0, 0
local lastLook, lastUp = Vector3.zero, Vector3.zero

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end
-- (ra, dec) in radians -> shares of the turning frame
local function place(ra: number, dec: number): (number, number, number)
	local c = math.cos(dec)
	return c * math.cos(ra), math.sin(dec), c * math.sin(ra)
end

local function picture(parent: Instance, name: string, tint: Color3, z: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.ImageColor3 = tint
	l.ImageTransparency = 1
	l.ZIndex = z
	l.Parent = parent
	local paint = (host :: Host).useImage
	if paint then
		paint(name, { l })
	else
		l.BackgroundColor3 = tint
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = l
	end
	return l
end

local function fade(l: ImageLabel, alpha: number)
	if (host :: Host).useImage then l.ImageTransparency = 1 - alpha else l.BackgroundTransparency = 1 - alpha end
end

local function newGroup(name: string, a: number, s: number, b: number): Group
	local gui = Instance.new("Frame")
	gui.Name = name
	gui.Size = UDim2.fromScale(1, 1)
	gui.BackgroundTransparency = 1
	gui.Visible = false
	gui.Parent = layer
	local g: Group = { gui = gui, a = a, s = s, b = b, radius = 0, stars = {}, lines = {}, visible = false, gaze = 0 }
	table.insert(groups, g)
	return g
end

-- bright 0..1; glow: halo opacity (0 = none); points: the eight-pointed light of the brightest
local function newStar(g: Group, rng: Random, a: number, s: number, b: number, image: string, tint: Color3, px: number, alpha: number, glow: number, points: number): Star
	if not (host :: Host).useImage then glow, points = 0, 0 end -- only a picture can be soft
	local star: Star = {
		a = a, s = s, b = b,
		label = picture(g.gui, image, tint, 3),
		halo = if glow > 0 then picture(g.gui, "StarGlow", tint, 2) else nil,
		haloSize = CFG.Halo,
		rays = if points > 0 then picture(g.gui, "StarPoints", tint, 2) else nil,
		px = px, alpha = alpha, haloAlpha = glow,
		twinkles = true, rate = rng:NextNumber(CFG.TwinkleRate[1], CFG.TwinkleRate[2]), phase = rng:NextNumber(0, 6.28),
		open = 0, openGoal = 0, -- dark until its first ray, so no star flashes over a roof
		x = -1e4, y = 0, size = 0, shown = 0, onScreen = false, steady = 0,
		dir = Vector3.yAxis,
	}
	table.insert(g.stars, star)
	table.insert(all, star)
	return star
end

local function tintOf(rng: Random): Color3
	local roll = rng:NextNumber()
	for _, t in ipairs(LOOK.Tints) do
		roll -= t.Share
		if roll <= 0 then return t.Color end
	end
	return LOOK.Color
end

-- The river: a great circle, given by the pole it stands square to.
local bandA, bandS, bandB = 0, 1, 0
local function measureBand()
	local tilt, node = math.rad(CFG.Band.Tilt), math.rad(CFG.Band.Node)
	bandA, bandS, bandB = math.sin(tilt) * math.sin(node), math.cos(tilt), -math.sin(tilt) * math.cos(node)
end

local function buildFigures()
	local F = CFG.Figure
	local rng = Random.new(5)
	for _, def in ipairs(ConstellationData.List) do
		-- season S stands opposite the red giant at mid-season; 0 = round the pole
		local ra = if def.Season == 0 then 0 else math.rad((def.Season - 0.5) * 90 + 180)
		local dec = math.rad(def.Dec)
		local g = newGroup(def.Name, place(ra, dec))
		local narrow = math.max(0.05, math.cos(dec))
		local tint = LOOK.Figures[def.Of] or LOOK.Color
		for _, p in ipairs(def.Stars) do
			local a, s, b = place(ra + math.rad(p[1]) / narrow, math.clamp(dec + math.rad(p[2]), -1.55, 1.55))
			local size: number = p[3]
			-- its brightest star carries the god's colour, the rest are the sky's own
			newStar(g, rng, a, s, b, "StarCore", if size == 3 then tint else tintOf(rng), F.SizePx[size], F.Alpha[size], 0.16 + 0.12 * size, if size == 3 then 0.5 else 0)
			g.radius = math.max(g.radius, math.sqrt(p[1] * p[1] + p[2] * p[2]))
		end
		if CFG.Quality[quality].Lines then
			for _, l in ipairs(def.Lines) do
				local f = Instance.new("Frame")
				f.AnchorPoint = Vector2.new(0.5, 0.5)
				f.BackgroundColor3 = LOOK.Line
				f.BackgroundTransparency = 1
				f.BorderSizePixel = 0
				f.Parent = g.gui
				table.insert(g.lines, { frame = f, from = g.stars[l[1]], to = g.stars[l[2]], alpha = 0 })
			end
		end
	end
end

local function buildField()
	local F, B = CFG.Field, CFG.Band
	local rng = Random.new(F.Seed)
	local sectors: { Group } = {}
	for i = 1, F.Sectors do
		-- evenly spread middles (a golden-angle spiral over the sphere)
		sectors[i] = newGroup("Field" .. i, place(i * 2.39996, math.asin(1 - (i - 0.5) / F.Sectors * 2)))
	end
	local function sectorOf(a: number, s: number, b: number): Group
		local best, near = sectors[1], -2
		for _, g in ipairs(sectors) do
			local d = g.a * a + g.s * s + g.b * b
			if d > near then best, near = g, d end
		end
		best.radius = math.max(best.radius, math.deg(math.acos(math.clamp(near, -1, 1))))
		return best
	end

	local width = math.sin(math.rad(B.Width))
	for _ = 1, CFG.Quality[quality].Field do
		local a, s, b = 0, 0, 0
		repeat -- more of them in the band
			a, s, b = place(rng:NextNumber(0, 2 * math.pi), math.asin(rng:NextNumber(-1, 1)))
			local off = (a * bandA + s * bandS + b * bandB) / width
			local patch = math.clamp(0.5 + F.PatchDepth * math.noise(a * F.Patch, s * F.Patch, b * F.Patch), F.PatchLeast, 1)
		until rng:NextNumber() * (1 + B.Crowding) < (1 + B.Crowding * math.exp(-off * off)) * patch
		local bright = rng:NextNumber() ^ F.Faint
		local glow = if bright > F.Halo then 0.14 + 0.2 * bright else 0
		local px = lerp(F.SizePx[1], F.SizePx[2], bright ^ 0.8)
		newStar(sectorOf(a, s, b), rng, a, s, b, "StarCore", tintOf(rng), px, lerp(F.Alpha[1], F.Alpha[2], bright ^ 0.55), glow, 0)
	end
end

local function buildGardens()
	local rng = Random.new(3)
	for i, spec in ipairs(CFG.Gardens) do
		local g = newGroup("Garden" .. i, 1, 0, 0)
		g.radius = 1
		local star = newStar(g, rng, 1, 0, 0, "StarWorld", LOOK[spec.Tint], spec.SizePx, 1, 0.42, 0)
		star.haloSize = CFG.GardenHalo
		star.twinkles = false -- a world, not a star: its light stands still
		table.insert(gardens, { star = star, group = g, spec = spec })
	end
end

local function clear()
	for _, g in ipairs(groups) do g.gui:Destroy() end
	table.clear(groups)
	table.clear(all)
	table.clear(gardens)
	cursor = 0
end

local function build()
	clear()
	measureBand()
	buildField() -- first: the figures and the Gardens lie over it
	buildFigures()
	buildGardens()
end

-- One staggered batch of rays: is the star behind a hill, a wall or a cloud?
local function look(origin: Vector3)
	local h = host :: Host
	local n, left, tries = #all, CFG.Quality[quality].Rays, 0
	while left > 0 and tries < n do
		cursor = cursor % n + 1
		tries += 1
		local star = all[cursor]
		if star.onScreen then
			star.openGoal = if h.blocked(origin, star.dir) then 0 else 1 - smooth(CFG.Behind[1], CFG.Behind[2], h.cover(origin, star.dir))
			left -= 1
		end
	end
end

local function put(l: ImageLabel, x: number, y: number, size: number, resize: boolean)
	l.Position = UDim2.fromOffset(x, y)
	if resize then l.Size = UDim2.fromOffset(size, size) end
end

function StarSky.step(cam: Camera, dt: number, view: View)
	local root = layer
	if not root then return end
	if view.level < 0.02 then
		if root.Visible then root.Visible = false end
		return
	end
	root.Visible = true
	clock += dt
	tick3 = (tick3 + 1) % 3
	local origin = cam.CFrame.Position
	local ahead, right, up = cam.CFrame.LookVector, cam.CFrame.RightVector, cam.CFrame.UpVector
	local vp = cam.ViewportSize
	local cx, cy = vp.X / 2, vp.Y / 2
	local focal = cy / math.tan(math.rad(cam.FieldOfView / 2))
	local unit = vp.Y / 1080
	local halfView = math.atan(math.sqrt(cx * cx + cy * cy) / focal)
	-- while the player turns every star is placed each frame; standing still a third of them is enough
	local moving = 1 - ahead:Dot(lastLook) > CFG.Fast or 1 - up:Dot(lastUp) > CFG.Fast
	lastLook, lastUp = ahead, up
	local c, s = math.cos(view.turn), math.sin(view.turn)
	local U = view.noon * c + view.east * s
	local V = view.east * c - view.noon * s
	local P = view.pole
	local sun = view.sun
	if sun and sun.Y < -0.12 then sun = nil end
	local glareIn, glareOut = math.cos(math.rad(CFG.SunGlare[1])), math.cos(math.rad(CFG.SunGlare[2]))
	local Q = CFG.Quality[quality]
	local F = CFG.Figure
	local ease = math.min(1, dt * CFG.SightEase * (if moving then 1 else 3))
	local gazeCos = math.cos(math.rad(F.GazeAngle))

	for _, g in ipairs(gardens) do
		local spec, star = g.spec, g.star
		local ra = 2 * math.pi * view.year + math.pi + math.rad(spec.Swing) * math.sin(2 * math.pi * view.year * spec.PerYear + spec.Phase)
		star.a, star.s, star.b = place(ra, math.rad(spec.Dec))
		g.group.a, g.group.s, g.group.b = star.a, star.s, star.b
	end

	for _, g in ipairs(groups) do
		local middle = U * g.a + V * g.b + P * g.s
		local reach = math.rad(g.radius)
		local show = middle.Y > -math.sin(math.min(1.5, reach)) and middle:Dot(ahead) > math.cos(math.min(3.1, halfView + reach + 0.03))
		if show ~= g.visible then
			g.visible = show
			g.gui.Visible = show
			if not show then
				for _, star in ipairs(g.stars) do star.onScreen = false end
			end
		end
		if not show then continue end
		if #g.lines > 0 then
			g.gaze = math.clamp(g.gaze + (if middle:Dot(ahead) > gazeCos then dt else -dt) * F.GazeSpeed, 0, 1)
		end
		for i, star in ipairs(g.stars) do
			if not moving and i % 3 ~= tick3 and star.size > 0 then continue end
			local dir = U * star.a + V * star.b + P * star.s
			star.dir = dir
			local z = dir:Dot(ahead)
			local size = star.px * unit
			local x, y, on = 0, 0, false
			if z > 0.05 then
				x, y = cx + dir:Dot(right) / z * focal, cy - dir:Dot(up) / z * focal
				local margin = size / 2
				on = x > -margin and x < vp.X + margin and y > -margin and y < vp.Y + margin
			end
			star.onScreen = on
			star.open += (star.openGoal - star.open) * ease
			local a = 0
			if on then
				a = view.level * star.alpha * star.open * smooth(CFG.HorizonFade[1], CFG.HorizonFade[2], dir.Y)
				if sun then a *= 1 - smooth(glareOut, glareIn, dir:Dot(sun)) end
			end
			star.steady = a
			if star.twinkles and Q.Twinkle and a > 0 then
				local depth = lerp(CFG.Twinkle[2], CFG.Twinkle[1], smooth(0.1, 0.55, dir.Y))
				a *= 1 - depth * (0.5 + 0.5 * math.sin(clock * star.rate + star.phase) * math.cos(clock * star.rate * 0.37 + star.phase * 2))
			end
			if math.abs(a - star.shown) > 0.015 or (a == 0) ~= (star.shown == 0) then
				star.shown = a
				fade(star.label, a)
				if star.halo then fade(star.halo, a * star.haloAlpha) end
				if star.rays then fade(star.rays, a * 0.5) end
			end
			if on then
				local resize = size ~= star.size
				if resize or math.abs(x - star.x) + math.abs(y - star.y) > CFG.Moved then
					star.x, star.y, star.size = x, y, size
					put(star.label, x, y, size, resize)
					if star.halo then put(star.halo, x, y, size * star.haloSize, resize) end
					if star.rays then put(star.rays, x, y, size * CFG.Rays, resize) end
				end
			end
		end
		local lineAlpha = lerp(F.Rest, F.Gaze, smooth(0, 1, g.gaze))
		for _, line in ipairs(g.lines) do
			local p, q = line.from, line.to
			local a = if p.onScreen and q.onScreen then math.floor(math.min(p.steady, q.steady) * lineAlpha * 100 + 0.5) / 100 else 0
			if a ~= line.alpha then
				line.alpha = a
				line.frame.BackgroundTransparency = 1 - a
			end
			if a > 0 then
				local dx, dy = q.x - p.x, q.y - p.y
				local long = math.sqrt(dx * dx + dy * dy)
				line.frame.Position = UDim2.fromOffset((p.x + q.x) / 2, (p.y + q.y) / 2)
				line.frame.Size = UDim2.fromOffset(math.max(0, long - (p.size + q.size) * F.LineGap), F.LineWidth * unit)
				line.frame.Rotation = math.deg(math.atan2(dy, dx))
			end
		end
	end
	look(origin)
end

-- 0 (weakest device) .. 3. Level 0 keeps the figures' stars, the Gardens and the brighter field.
function StarSky.setQuality(level: number)
	local q = math.clamp(math.floor(level), 0, 3)
	if q == quality then return end
	quality = q
	if layer then build() end
end

function StarSky.start(parent: Instance, h: Host)
	if layer then return end
	host = h
	local root = Instance.new("Frame")
	root.Name = "Stars"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.Parent = parent
	layer = root
	build()
end

function StarSky.stop()
	clear()
	if layer then layer:Destroy() end
	layer, host = nil, nil
end

return StarSky

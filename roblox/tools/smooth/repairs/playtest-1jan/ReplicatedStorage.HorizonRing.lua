--!native
--!strict
-- Elysium: Ringbearers — the far land beyond streaming: a ring of panels round the camera painted from the height map.
-- Dependencies: HorizonData (coarse heights), ElysiumTheme (Theme.Sky.Horizon colours). SkySystem starts and steps it.
-- API: HorizonRing.start(), HorizonRing.stop(), HorizonRing.step(cam, landTint, haze, hazeOpacity, toLight, sides), HorizonRing.blocked(dir),
--   HorizonRing.setQuality(0..3), HorizonRing.CFG.
--
-- Real ground streams in only near the player (StreamingTargetRadius), and what Roblox shows
-- beyond is holed stand-in meshes under the fog, so the far mountains (the Asthopholes Colum
-- above all) vanish. This module paints the land from CFG.Start to CFG.Reach studs into one
-- picture as seen from the camera and shows it on flat panels CFG.Radius studs out, moved with
-- the camera every frame. Nearer real ground stands in front of the panels. The picture is
-- repainted when the camera has moved CFG.Repaint studs, a few columns per frame
-- (CFG.Budget), and swapped in when complete; also when the sun has moved on, as the slopes
-- are lit from where it stands. The land is drawn in flat facets, like the real low-poly ground. Land colour and the haze over it are separate
-- pictures, tinted every frame by SkySystem (light of the hour, the sky's haze colour).
-- The panels never block rays (CanQuery off); the sky asks HorizonRing.blocked instead.

local Theme = require(script.Parent:WaitForChild("ElysiumTheme"))
local HorizonData = require(script.Parent:WaitForChild("HorizonData"))
local SeaField = require(script.Parent:WaitForChild("SeaField"))
local AssetService = game:GetService("AssetService")

local HorizonRing = {}

local CFG = {
	Panels = 16, -- flat panels round the camera
	Radius = 1600, -- studs from the camera to a panel's middle (beyond the streamed ground)
	Start = 1000, -- studs: land nearer than this is left to the real ground
	Reach = 42000, -- studs: farthest land painted (the whole continent)
	Step = 20, -- studs: first march step, growing by Growth each step up to MaxStep
	Growth = 1.012,
	MaxStep = 160, -- studs: one height cell, so no ridge is stepped over
	-- degrees the panels cover: a fine band round the skyline and a coarse one below it
	-- (looking down from a peak), stacked in one picture
	Elevation = { High = 20, Split = -4, Low = -35 },
	Repaint = 400, -- studs the camera moves (any way) before the picture is repainted
	Budget = 0.0015, -- seconds of painting per frame
	Sea = { From = 250, Repaint = 900, Budget = 0.0006 }, -- well out at sea everything painted is far away: seldom and in thin slices
	-- aerial haze: 1 - exp(-distance / Reach), thicker in the valleys (Valley share at sea level,
	-- gone Height studs up), so ranges rise out of the mist one behind the other
	Haze = { Reach = 26000, Valley = 3.4, Height = 380 },
	SeaLevel = 0, -- heights at or below this are painted as sea
	-- the ground is drawn in flat facets like the real low-poly ground
	Snow = { Line = 980, Steep = 620, Ragged = 260 }, -- studs; lower on gentle slopes, wavering by Ragged
	Rock = { Slope = 0.13, From = 520 }, -- 1 - normal.Y above which bare rock shows; or this high up
	Basalt = { East = 3200, Feather = 2400 }, -- world X where the Colum turns to black basalt (design system)
	Woods = { From = 40, To = 620, Size = 1500, Share = 0.02 }, -- heights, patch size (studs), noise above this is wood
	Earth = { Size = 900, Share = 0.22 }, -- bare earth patches in the grass
	Vary = 0.09, -- brightness difference between neighbouring facets
	SeaVary = 0.2, -- share of that on open water
	Shade = { Ambient = 0.56, Direct = 0.62, Relief = 1.5 }, -- light on a facet; Relief steepens it for the light only
	Light = { MinHeight = 0.34, Turn = 0.94 }, -- lowest light (look.Y); repainted when it has turned past this cosine
	-- far mountains stand taller and paler than they are, so a range still towers behind a city's walls (sense of scale,
	-- Dec 24). Only what rises above Base grows: hills keep their height and the highest range of a view stands out.
	-- It fades in with distance (From .. From + Feather), so nobody sees a mountain shrink on the way to it; Scale 1 = true height
	Grand = { Scale = 1.5, Base = 260, From = 3600, Feather = 5200, Pale = 0.14, Foot = { 0.82, 180, 780 }, Ends = { 180, 720 }, Lower = 0.45, Wide = 12 }, -- haze added at full growth: Pale up high, Foot[1] at the foot, clearing between these heights
	-- Ends: a range grows only where the land round a peak (Wide cells each way) is this high on average; at its ends it sinks instead (Lower: share of the growth), so it steps down and ends in no wall
	Side = { Step = 0.03 }, -- radians the sun moves before a two-sided haze is turned after it
	Stacks = 2, -- the panels lie in this many rows in the picture (a picture is at most 1024 wide)
	Gap = 2, -- empty rows between them, so one row never bleeds into the next
	-- per QualityService level: columns per panel, rows in the fine band, rows in the coarse band
	Quality = {
		[0] = { Columns = 48, Rows = 160, RowsLow = 32 },
		{ Columns = 64, Rows = 224, RowsLow = 48 },
		{ Columns = 96, Rows = 288, RowsLow = 56 },
		{ Columns = 128, Rows = 352, RowsLow = 64 },
	},
}
HorizonRing.CFG = CFG

local COL = Theme.Sky.Horizon

---------------------------------------------------------------------------
-- Height map
---------------------------------------------------------------------------
local heights: { number } = {}
local lands: { number } = {} -- per cell: index into COL.Lands
local mapW, mapH = HorizonData.Width, HorizonData.Height
local cell = HorizonData.Cell
local x0, z0 = HorizonData.X0, HorizonData.Z0
local DEEP = -320 -- the sea floor outside the map
local summit = 0 -- the highest land there is
local grows: { number } = {} -- per cell: how much of CFG.Grand's growth it takes, -Lower..1

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- The land's height averaged over (2 * reach + 1) cells along rows or columns.
local function averaged(from: { number }, reach: number, step: number, count: number, lines: number, nextLine: number): { number }
	local out = table.create(#from, 0)
	for line = 0, lines - 1 do
		local first = line * nextLine + 1
		local sum = 0
		for k = -reach, reach do sum += from[first + math.clamp(k, 0, count - 1) * step] end
		for k = 0, count - 1 do
			out[first + k * step] = sum / (2 * reach + 1)
			sum += from[first + math.min(k + reach + 1, count - 1) * step] - from[first + math.max(k - reach, 0) * step]
		end
	end
	return out
end

local function decode()
	if #heights > 0 then return end
	local s = string.gsub(HorizonData.Heights, "%s", "")
	local l = string.gsub(HorizonData.Lands, "%s", "")
	local lookup = {}
	for i = 1, #HorizonData.Alphabet do
		lookup[string.byte(HorizonData.Alphabet, i)] = i - 1
	end
	local offset = HorizonData.Offset
	heights = table.create(mapW * mapH)
	lands = table.create(mapW * mapH)
	for i = 1, mapW * mapH do
		local hi, lo = string.byte(s, i * 2 - 1, i * 2)
		heights[i] = lookup[hi] * 64 + lookup[lo] - offset
		lands[i] = lookup[string.byte(l, i)] + 1
		summit = math.max(summit, heights[i])
	end
	local G = CFG.Grand
	local land = table.create(#heights)
	for i, h in heights do land[i] = math.max(h, 0) end
	local wide = averaged(averaged(land, G.Wide, 1, mapW, mapH, mapW), G.Wide, mapW, mapH, mapW, 1)
	grows = table.create(#heights)
	for i, h in wide do grows[i] = smooth(G.Ends[1], G.Ends[2], h) * (1 + G.Lower) - G.Lower end
	summit = math.max(summit, summit + (summit - CFG.Grand.Base) * (CFG.Grand.Scale - 1))
end

-- Which facet lies at world (x, z): the cell's index and its half. The cells' diagonals
-- alternate, so the facets do not all point one way.
local function facetAt(x: number, z: number): (number, number, number, number)
	local gx, gz = (x - x0) / cell, (z - z0) / cell
	if gx < 0 or gz < 0 or gx >= mapW - 1 or gz >= mapH - 1 then return -1, 0, 0, 0 end
	local ix, iz = math.floor(gx), math.floor(gz)
	return iz * mapW + ix + 1, gx - ix, gz - iz, (ix + iz) % 2
end

-- Height at world (x, z) on the flat facets; outside the map the sea floor.
local function heightAt(x: number, z: number): number
	local i, fx, fz, odd = facetAt(x, z)
	if i < 0 then return DEEP end
	local a, b, c, d = heights[i], heights[i + 1], heights[i + mapW], heights[i + mapW + 1]
	if odd == 0 then
		-- diagonal b-c
		if fx + fz < 1 then return a + (b - a) * fx + (c - a) * fz end
		return d + (c - d) * (1 - fx) + (b - d) * (1 - fz)
	end
	-- diagonal a-d
	if fx > fz then return a + (b - a) * fx + (d - b) * fz end
	return a + (d - c) * fx + (c - a) * fz
end

-- Far mountains drawn taller (CFG.Grand), fading in with distance.
local function shownHeight(x: number, z: number, h: number, dist: number): number
	local G = CFG.Grand
	if G.Scale == 1 or h <= G.Base or dist <= G.From then return h end
	local gx, gz = (x - x0) / cell, (z - z0) / cell -- h is over Base, so this is on the map
	local ix, iz = math.floor(gx), math.floor(gz)
	local fx, fz, i = gx - ix, gz - iz, iz * mapW + ix + 1
	local g = (grows[i] * (1 - fx) + grows[i + 1] * fx) * (1 - fz) + (grows[i + mapW] * (1 - fx) + grows[i + mapW + 1] * fx) * fz
	return h + (h - G.Base) * (G.Scale - 1) * g * smooth(G.From, G.From + G.Feather, dist)
end

---------------------------------------------------------------------------
-- Facet colours: worked out when a facet is first seen, kept until the light turns
---------------------------------------------------------------------------
local facets: { [number]: number } = {} -- facet -> r * 65536 + g * 256 + b
local light = Vector3.new(0.5, 0.7, 0.4).Unit

local function mix(r: number, g: number, b: number, c: Color3, k: number): (number, number, number)
	return r + (c.R - r) * k, g + (c.G - g) * k, b + (c.B - b) * k
end

local function paintFacet(i: number, half: number, odd: number): number
	local a, b, c, d = heights[i], heights[i + 1], heights[i + mapW], heights[i + mapW + 1]
	local sx, sz, h -- slope along x and z, mean height
	if odd == 0 then
		if half == 0 then sx, sz, h = b - a, c - a, (a + b + c) / 3 else sx, sz, h = d - c, d - b, (b + c + d) / 3 end
	else
		if half == 0 then sx, sz, h = b - a, d - b, (a + b + d) / 3 else sx, sz, h = d - c, c - a, (a + c + d) / 3 end
	end
	local wx = ((i - 1) % mapW + 0.5) * cell + x0
	local wz = ((i - 1) // mapW + 0.5) * cell + z0
	local len = math.sqrt(sx * sx + cell * cell + sz * sz)
	local steep = 1 - cell / len
	local dice = math.noise(i * 0.731 + half * 5.3, (i % 97) * 0.577, 2.5) -- this facet's own shade

	-- the ground itself
	local land = COL.Lands[lands[i]]
	local r, g, bl = land.Grass.R, land.Grass.G, land.Grass.B
	local E, W = CFG.Earth, CFG.Woods
	if math.noise(wx / E.Size, wz / E.Size, 7.7) + dice * 0.25 > E.Share then
		r, g, bl = mix(r, g, bl, land.Earth, 0.75)
	end
	if h > W.From and h < W.To and math.noise(wx / W.Size, wz / W.Size, 3.1) + dice * 0.2 > W.Share then
		r, g, bl = mix(r, g, bl, COL.Forest, 0.8)
	end
	local R = CFG.Rock
	local rock = math.max(smooth(R.Slope * 0.7, R.Slope * 1.5, steep), smooth(R.From, R.From * 1.7, h + dice * 200))
	if rock > 0 then
		local B = CFG.Basalt
		local black = smooth(B.East - B.Feather, B.East + B.Feather, wx + dice * B.Feather)
		r, g, bl = mix(r, g, bl, COL.Rock:Lerp(COL.Basalt, black), rock)
	end
	local S = CFG.Snow
	local line = S.Line + (steep - 0.12) * S.Steep + math.noise(wx / 1300, wz / 1300, 9.2) * S.Ragged
	r, g, bl = mix(r, g, bl, COL.Snow, smooth(-70, 70, h - line))
	if math.max(a, b, c, d) <= CFG.SeaLevel + 1 then
		r, g, bl = COL.Sea.R, COL.Sea.G, COL.Sea.B
		sx, sz = 0, 0
		dice *= CFG.SeaVary
	end

	-- light: warm where it falls, cool in the shade
	local K = CFG.Shade
	local nx, nz = -sx * K.Relief, -sz * K.Relief
	local n = math.sqrt(nx * nx + cell * cell + nz * nz)
	local lit = math.max(0, (nx * light.X + cell * light.Y + nz * light.Z) / n)
	local shade = (K.Ambient + K.Direct * lit) * (1 + dice * CFG.Vary * 2)
	local cool = 1 - smooth(0.15, 0.75, lit)
	r *= shade * (1 - (1 - COL.Shade.R) * cool)
	g *= shade * (1 - (1 - COL.Shade.G) * cool)
	bl *= shade * (1 - (1 - COL.Shade.B) * cool)
	return math.floor(math.clamp(r, 0, 1) * 255) * 65536 + math.floor(math.clamp(g, 0, 1) * 255) * 256
		+ math.floor(math.clamp(bl, 0, 1) * 255)
end

local seaColour = 0

local function colourAt(x: number, z: number): number
	local i, fx, fz, odd = facetAt(x, z)
	if i < 0 then return seaColour end
	local half = if odd == 0 then (if fx + fz < 1 then 0 else 1) else (if fx > fz then 0 else 1)
	local key = i * 2 + half
	local c = facets[key]
	if not c then
		c = paintFacet(i, half, odd)
		facets[key] = c
	end
	return c
end

---------------------------------------------------------------------------
-- Painting
---------------------------------------------------------------------------
type Paint = {
	origin: Vector3,
	light: Vector3,
	cols: number, -- columns all round
	width: number, -- the picture's width and height
	height: number,
	land: buffer,
	haze: buffer,
	profile: { number }, -- per column: tan of the highest land's elevation
	crest: { number }, -- per column: exact row of the skyline
	col: number, -- next column to paint
}

local quality = CFG.Quality[2]
local halfAngle = math.pi / CFG.Panels
local tanHigh = math.tan(math.rad(CFG.Elevation.High))
local tanSplit = math.tan(math.rad(CFG.Elevation.Split))
local tanLow = math.tan(math.rad(CFG.Elevation.Low))

local function newPaint(origin: Vector3): Paint
	local cols = quality.Columns * CFG.Panels
	local width = cols // CFG.Stacks
	local height = (quality.Rows + quality.RowsLow) * CFG.Stacks + CFG.Gap * (CFG.Stacks - 1)
	local s = COL.Sea
	local shade = CFG.Shade.Ambient + CFG.Shade.Direct * light.Y
	seaColour = math.floor(math.min(1, s.R * shade) * 255) * 65536 + math.floor(math.min(1, s.G * shade) * 255) * 256
		+ math.floor(math.min(1, s.B * shade) * 255)
	return {
		origin = origin,
		light = light,
		cols = cols,
		width = width,
		height = height,
		land = buffer.create(width * height * 4),
		haze = buffer.create(width * height * 4),
		profile = table.create(cols, -math.huge),
		crest = table.create(cols, 0),
		col = 0,
	}
end

-- One pixel column: march outwards, front to back, filling rows from the bottom up. Every
-- row looks up the facet it really sees, and the row a ridge ends in is shared with what
-- lies behind it, so edges are smooth.
local function paintColumn(p: Paint, col: number)
	local panel = col // quality.Columns
	local across = ((col % quality.Columns) + 0.5) / quality.Columns * 2 - 1
	local offset = math.atan(across * math.tan(halfAngle))
	local az = (panel + 0.5) / CFG.Panels * 2 * math.pi - math.pi + offset
	local dx, dz = math.sin(az), -math.cos(az)
	local toPanel = math.cos(offset) -- tan of the elevation on the panel = tan of the view * 1 / this
	local fine, low = quality.Rows, quality.RowsLow
	local rows = fine + low
	local fineScale, lowScale = fine / (tanHigh - tanSplit), low / (tanSplit - tanLow)
	local base = (col // p.width) * (rows + CFG.Gap) * p.width + col % p.width
	local ox, oy, oz = p.origin.X, p.origin.Y, p.origin.Z
	local H, G = CFG.Haze, CFG.Grand

	local left = rows -- rows still free, counted from the top
	local edge = rows :: number -- exact row the land so far ends at
	local edgeColour, edgeHaze = -1, 0 -- what the shared row holds of the nearer land
	local d, step = CFG.Start, CFG.Step
	local d0, h0 = d, math.max(shownHeight(ox + dx * d, oz + dz * d, heightAt(ox + dx * d, oz + dz * d), d), CFG.SeaLevel)
	local top = -math.huge
	while d < CFG.Reach and left > 0 do
		if (summit - oy) / d <= top then break end -- not even the highest peak could show behind this
		local x, z = ox + dx * d, oz + dz * d
		local h = math.max(shownHeight(x, z, heightAt(x, z), d), CFG.SeaLevel)
		local t = (h - oy) / d
		if t > top then
			top = t
			local u = t / toPanel
			local exact = if u >= tanSplit then (tanHigh - u) * fineScale else fine + (tanSplit - u) * lowScale
			exact = math.clamp(exact, 0, rows)
			if exact < edge then
				local rise = if d > d0 then (h - h0) / (d - d0) else 0
				local first = math.floor(exact)
				for y = math.min(left, rows - 1), first, -1 do
					-- where this row's line of sight meets the slope between the last two samples
					local mid = math.clamp(y + 0.5, exact, edge)
					local v = (if mid < fine then tanHigh - mid / fineScale else tanSplit - (mid - fine) / lowScale) * toPanel
					local s = d
					local slope = v - rise
					if d > d0 and math.abs(slope) > 1e-6 then
						s = math.clamp((h0 - oy - rise * d0) / slope, d0, d)
					end
					local rgb = colourAt(ox + dx * s, oz + dz * s)
					local alt = math.max(0, oy + v * s)
					local hz = 1 - math.exp(-s / H.Reach * (1 + (H.Valley - 1) * math.exp(-alt / H.Height)))
					local far = smooth(G.From, G.From + G.Feather, s)
					if far > 0 then hz += (1 - hz) * far * (G.Pale + (G.Foot[1] - G.Pale) * (1 - smooth(G.Foot[2], G.Foot[3], alt))) end
					local r, g, b = rgb // 65536, (rgb // 256) % 256, rgb % 256
					if y == left and edgeColour >= 0 then
						local k = math.clamp(left + 1 - edge, 0, 1) -- the nearer land's share of this row
						r = r + (edgeColour // 65536 - r) * k
						g = g + ((edgeColour // 256) % 256 - g) * k
						b = b + (edgeColour % 256 - b) * k
						hz = hz + (edgeHaze - hz) * k
					end
					local i = (base + y * p.width) * 4
					buffer.writeu32(p.land, i, math.floor(r) + math.floor(g) * 256 + math.floor(b) * 65536 + 0xFF000000)
					buffer.writeu32(p.haze, i, 0x00FFFFFF + math.floor(hz * 255) * 16777216)
					if y == first then
						edgeColour = math.floor(r) * 65536 + math.floor(g) * 256 + math.floor(b)
						edgeHaze = hz
					end
				end
				left, edge = first, exact
			end
		end
		d0, h0 = d, h
		d += step
		step = math.min(CFG.MaxStep, step * CFG.Growth)
	end
	p.profile[col + 1] = top
	p.crest[col + 1] = edge
end

-- The share of row y under a straight line that runs from height a to height b (in rows, counted down).
local function under(y: number, a: number, b: number): number
	if math.abs(a - b) < 0.02 then return math.clamp(y + 1 - (a + b) / 2, 0, 1) end
	local function sum(t: number): number return if t <= 0 then 0 elseif t < 1 then t * t / 2 else t - 0.5 end
	return (sum(y + 1 - math.min(a, b)) - sum(y + 1 - math.max(a, b))) / math.abs(a - b)
end

-- The skyline of one column, softened: the crest runs in a straight line to the next columns'
-- crests, and each row is covered by the share of the column under that line. The land's
-- colour goes on one row past its edge at no opacity, so no dark fringe is blended in.
local function softenCrest(p: Paint, col: number)
	local cols, crest = p.cols, p.crest
	local here = crest[col + 1]
	local rows = quality.Rows + quality.RowsLow
	local before = (here + crest[(col - 1) % cols + 1]) / 2
	local after = (here + crest[(col + 1) % cols + 1]) / 2
	local filled = math.floor(here)
	if filled >= rows then return end
	local first = math.max(0, math.floor(math.min(before, after, here)) - 1)
	local last = math.min(rows - 1, math.floor(math.max(before, after, here)))
	local base = (col // p.width) * (rows + CFG.Gap) * p.width + col % p.width
	local from = (base + filled * p.width) * 4
	local rgb = buffer.readu32(p.land, from) % 16777216
	local haze = buffer.readu8(p.haze, from + 3)
	for y = first, last do
		local cover = (under(y, before, here) + under(y, here, after)) / 2 -- both halves of the column; exact, or a steep flank shows teeth
		local i = (base + y * p.width) * 4
		if y > filled then
			rgb = buffer.readu32(p.land, i) % 16777216
			haze = buffer.readu8(p.haze, i + 3)
		end
		buffer.writeu32(p.land, i, rgb + math.floor(cover * 255) * 16777216)
		buffer.writeu32(p.haze, i, 0x00FFFFFF + math.floor(haze * cover) * 16777216)
	end
end

-- Paint columns until the deadline. True when the picture is complete.
local function paintSome(p: Paint, deadline: number): boolean
	while p.col < p.cols * 2 do -- every column, then every column's crest
		if p.col < p.cols then paintColumn(p, p.col) else softenCrest(p, p.col - p.cols) end
		p.col += 1
		if os.clock() > deadline then return false end
	end
	return true
end

---------------------------------------------------------------------------
-- Panels
---------------------------------------------------------------------------
type Shown = {
	origin: Vector3,
	light: Vector3,
	profile: { number },
	cols: number,
}

local folder: Folder? = nil
local parts: { BasePart } = {}
local landLabels: { { ImageLabel } } = {} -- per panel: fine band, coarse band
local hazeLabels: { { ImageLabel } } = {}
local hazeSides: { { UIGradient } } = {}
local landImage: EditableImage? = nil
local hazeImage: EditableImage? = nil
local painting: Paint? = nil
local shown: Shown? = nil
local cframes: { CFrame } = {}
local started = false
local refused = false -- EditableImage refused: nothing more is painted
local lastTint: Color3?, lastHaze: Color3?, lastOpacity = nil, nil, -1
export type Sides = { sun: number, toward: Color3, away: Color3 } -- the sun's azimuth (radians, 0 = -Z, turning right) and the haze on both sides
local lastSides: Sides? = nil

-- The fine band fills the panel from its top down to Split, the coarse band the rest.
local fineShare = (tanHigh - tanSplit) / (tanHigh - tanLow)

local function panelLabel(gui: SurfaceGui, z: number, fine: boolean): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Position = UDim2.fromScale(0, if fine then 0 else fineShare)
	img.Size = UDim2.fromScale(1, if fine then fineShare else 1 - fineShare)
	img.BackgroundTransparency = 1
	img.ZIndex = z
	img.ResampleMode = Enum.ResamplerMode.Default
	img.Parent = gui
	return img
end

local function buildPanels()
	local f = Instance.new("Folder")
	f.Name = "ClientHorizon"
	local width = 2 * CFG.Radius * math.tan(halfAngle)
	local height = CFG.Radius * (tanHigh - tanLow)
	for i = 1, CFG.Panels do
		local part = Instance.new("Part")
		part.Name = "Horizon" .. i
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.new(width, height, 0.2)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.LightInfluence = 0
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(512, 512 * height / width)
		gui.Adornee = part
		gui.Parent = part
		landLabels[i] = { panelLabel(gui, 1, true), panelLabel(gui, 1, false) }
		hazeLabels[i] = { panelLabel(gui, 2, true), panelLabel(gui, 2, false) }
		hazeSides[i] = {}
		for k, label in hazeLabels[i] do
			local gradient = Instance.new("UIGradient")
			gradient.Enabled = false
			gradient.Parent = label
			hazeSides[i][k] = gradient
		end
		part.Parent = f
		parts[i] = part
	end
	f.Parent = workspace
	folder = f
end

local function makeImages(cols: number, rows: number): boolean
	if landImage then landImage:Destroy() end
	if hazeImage then hazeImage:Destroy() end
	local ok, err = pcall(function()
		landImage = AssetService:CreateEditableImage({ Size = Vector2.new(cols, rows) })
		hazeImage = AssetService:CreateEditableImage({ Size = Vector2.new(cols, rows) })
		assert(landImage and hazeImage, "no EditableImage")
	end)
	if not ok then
		warn("[Horizon] EditableImage unavailable, no horizon ring: " .. tostring(err))
		refused = true
		return false
	end
	local land = Content.fromObject(landImage :: EditableImage)
	local haze = Content.fromObject(hazeImage :: EditableImage)
	for i = 1, CFG.Panels do
		local x = (i - 1) * quality.Columns % cols
		local y = (i - 1) * quality.Columns // cols * (quality.Rows + quality.RowsLow + CFG.Gap)
		for _, set in { { landLabels[i], land }, { hazeLabels[i], haze } } do
			local labels, content = set[1] :: { ImageLabel }, set[2] :: Content
			labels[1].ImageContent = content
			labels[1].ImageRectOffset = Vector2.new(x, y)
			labels[1].ImageRectSize = Vector2.new(quality.Columns, quality.Rows)
			labels[2].ImageContent = content
			labels[2].ImageRectOffset = Vector2.new(x, y + quality.Rows)
			labels[2].ImageRectSize = Vector2.new(quality.Columns, quality.RowsLow)
		end
	end
	return true
end

local function showPaint(p: Paint)
	if not landImage or (landImage :: EditableImage).Size ~= Vector2.new(p.width, p.height) then
		if not makeImages(p.width, p.height) then return end
	end
	local size = Vector2.new(p.width, p.height);
	(landImage :: EditableImage):WritePixelsBuffer(Vector2.zero, size, p.land);
	(hazeImage :: EditableImage):WritePixelsBuffer(Vector2.zero, size, p.haze)
	shown = { origin = p.origin, light = p.light, profile = p.profile, cols = p.cols }
	if folder then folder.Parent = workspace end
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------
function HorizonRing.start()
	if started then return end
	started = true
	decode()
	buildPanels()
	if folder then folder.Parent = nil end -- shown once the first picture is painted
end

function HorizonRing.stop()
	if not started then return end
	started = false
	if folder then folder:Destroy() end
	if landImage then landImage:Destroy() end
	if hazeImage then hazeImage:Destroy() end
	folder, landImage, hazeImage, painting, shown = nil, nil, nil, nil, nil
	table.clear(parts)
	table.clear(landLabels)
	table.clear(hazeLabels)
	table.clear(hazeSides)
	lastTint, lastHaze, lastOpacity, lastSides = nil, nil, -1, nil
end

function HorizonRing.setQuality(level: number)
	local q = CFG.Quality[math.clamp(level, 0, 3)]
	if q == quality then return end
	quality = q
	painting = nil -- the next picture uses the new size
	if shown then shown.origin = Vector3.new(math.huge, 0, 0) end
end

-- A sunset's haze has a warm and a cool side: the panels' haze runs from one into the other round the horizon.
local function paintSides(sides: Sides?)
	local was = lastSides
	if sides == was then return end
	if sides and was and sides.toward == was.toward and sides.away == was.away and math.abs(sides.sun - was.sun) < CFG.Side.Step then return end
	lastSides = sides
	local function at(edge: number): Color3
		local s = sides :: Sides
		local near = (1 + math.cos(edge / CFG.Panels * 2 * math.pi - math.pi - s.sun)) / 2
		return s.away:Lerp(s.toward, near * near * (3 - 2 * near))
	end
	for i, pair in hazeSides do
		for _, gradient in pair do
			gradient.Enabled = sides ~= nil
			if sides then gradient.Color = ColorSequence.new(at(i - 1), at(i)) end
		end
	end
end

-- Every frame from SkySystem: keep the panels on the camera, tint them, paint when due.
-- landTint = the light of the hour on far land; haze = the sky's haze colour; hazeOpacity 0..1;
-- toLight = where the sun (by night the moon) stands: the far slopes are lit from there.
function HorizonRing.step(cam: Camera, landTint: Color3, haze: Color3, hazeOpacity: number, toLight: Vector3?, sides: Sides?)
	if not started or refused then return end
	local pos = cam.CFrame.Position
	local out = pos.Y > -60 and SeaField.shore(pos.X, pos.Z) > CFG.Sea.From
	if not painting then
		local turned = false
		if toLight then
			local want = Vector3.new(toLight.X, math.max(toLight.Y, CFG.Light.MinHeight), toLight.Z).Unit
			turned = not shown or want:Dot(shown.light) < CFG.Light.Turn
			if turned then
				light = want
				table.clear(facets)
			end
		end
		if turned or not shown or (pos - shown.origin).Magnitude > (if out then CFG.Sea.Repaint else CFG.Repaint) then
			painting = newPaint(pos)
		end
	end
	if painting then
		if paintSome(painting, os.clock() + (if out then CFG.Sea.Budget else CFG.Budget)) then
			showPaint(painting)
			painting = nil
		end
	end
	if not shown then return end
	-- panels sit round the camera, level, facing it; the picture's middle row is level
	local mid = CFG.Radius * (tanHigh + tanLow) / 2
	for i, part in parts do
		local az = (i - 0.5) / CFG.Panels * 2 * math.pi - math.pi
		local dir = Vector3.new(math.sin(az), 0, -math.cos(az))
		local at = pos + dir * CFG.Radius + Vector3.new(0, mid, 0)
		cframes[i] = CFrame.lookAt(at, at - dir)
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	paintSides(sides)
	if sides then haze = Color3.new(1, 1, 1) end -- the gradients carry the colour
	if landTint ~= lastTint or haze ~= lastHaze or hazeOpacity ~= lastOpacity then
		lastTint, lastHaze, lastOpacity = landTint, haze, hazeOpacity
		for i = 1, CFG.Panels do
			for k = 1, 2 do
				landLabels[i][k].ImageColor3 = landTint
				hazeLabels[i][k].ImageColor3 = haze
				hazeLabels[i][k].ImageTransparency = 1 - hazeOpacity
			end
		end
	end
end

-- Is the sky in this direction behind the painted far land? (The panels are not ray targets.)
function HorizonRing.blocked(dir: Vector3): boolean
	local s = shown
	if not s then return false end
	local flat = math.sqrt(dir.X * dir.X + dir.Z * dir.Z)
	if flat < 1e-4 then return false end
	local az = math.atan2(dir.X, -dir.Z) + math.pi -- 0 .. 2 pi, panel 1 starts at 0
	local per = 2 * math.pi / CFG.Panels
	local panel = math.floor(az / per) % CFG.Panels
	local within = (az - panel * per) - per / 2
	local across = math.tan(within) / math.tan(halfAngle) -- -1 .. 1 on the panel
	local columns = s.cols // CFG.Panels
	local col = panel * columns + math.clamp(math.floor((across + 1) / 2 * columns), 0, columns - 1)
	return dir.Y / flat < s.profile[col + 1]
end

return HorizonRing

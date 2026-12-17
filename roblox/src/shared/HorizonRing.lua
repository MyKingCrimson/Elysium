--!strict
-- Elysium: Ringbearers — the far land beyond streaming: a ring of panels round the camera painted from the height map.
-- Dependencies: HorizonData (coarse heights), ElysiumTheme (Theme.Sky.Horizon colours). SkySystem starts and steps it.
-- API: HorizonRing.start(), HorizonRing.stop(), HorizonRing.step(cam, light, haze, hazeOpacity), HorizonRing.blocked(dir),
--   HorizonRing.setQuality(0..3), HorizonRing.CFG.
--
-- Real ground streams in only near the player (StreamingTargetRadius), and what Roblox shows
-- beyond is holed stand-in meshes under the fog, so the far mountains (the Asthopholes Colum
-- above all) vanish. This module paints the land from CFG.Start to CFG.Reach studs into one
-- picture as seen from the camera and shows it on flat panels CFG.Radius studs out, moved with
-- the camera every frame. Nearer real ground stands in front of the panels. The picture is
-- repainted when the camera has moved CFG.Repaint studs, a few columns per frame
-- (CFG.Budget), and swapped in when complete. Land colour and the haze over it are separate
-- pictures, tinted every frame by SkySystem (light of the hour, the sky's haze colour).
-- The panels never block rays (CanQuery off); the sky asks HorizonRing.blocked instead.

local Theme = require(script.Parent:WaitForChild("ElysiumTheme"))
local HorizonData = require(script.Parent:WaitForChild("HorizonData"))
local AssetService = game:GetService("AssetService")

local HorizonRing = {}

local CFG = {
	Panels = 16, -- flat panels round the camera
	Radius = 1600, -- studs from the camera to a panel's middle (beyond the streamed ground)
	Start = 1000, -- studs: land nearer than this is left to the real ground
	Reach = 42000, -- studs: farthest land painted (the whole continent)
	Step = 20, -- studs: first march step, growing by Growth each step up to MaxStep
	Growth = 1.015,
	MaxStep = 200, -- studs: one height cell; longer steps jumped peaks into blocks (VFX critic, in-game v1)
	-- degrees the panels cover: a fine band round the skyline and a coarse one below it
	-- (looking down from a peak), stacked in one picture
	Elevation = { High = 20, Split = -4, Low = -35 },
	Repaint = 250, -- studs the camera moves (any way) before the picture is repainted
	Budget = 0.002, -- seconds of painting per frame
	HazeReach = 9000, -- studs: haze over the land is 1 - exp(-distance / HazeReach): a gradient into the range, not a slab
	SeaLevel = 0, -- heights at or below this are painted as sea
	SnowLine = 1250, -- studs; lower on steep ground (SnowSteep)
	SnowSteep = 600,
	SnowBlend = 90, -- studs either side of the snow and basalt lines over which they fade in
	BasaltEast = 4000, -- world X east of which the Colum's rock is black basalt (design system)
	RockSlope = 0.18, -- 1 - normal.Y above which bare rock shows
	ForestBand = { 120, 700 },
	Light = Vector3.new(0.5, 0.7, 0.4), -- fixed top light the shading is baked with
	Shade = { 0.45, 0.65 }, -- ambient + direct share of the baked shading
	-- the far Colum may be drawn taller than it is (design choice; 1 = true height)
	Colum = { Scale = 1, North = -7500, Feather = 2500, From = 6000, FromFeather = 6000, Base = 300 },
	-- per QualityService level: columns per panel, rows in the fine band, rows in the coarse band
	Quality = {
		[0] = { Columns = 32, Rows = 128, RowsLow = 32 },
		{ Columns = 48, Rows = 192, RowsLow = 48 },
		{ Columns = 64, Rows = 256, RowsLow = 64 },
		{ Columns = 64, Rows = 320, RowsLow = 64 },
	},
}
HorizonRing.CFG = CFG

local COL = Theme.Sky.Horizon

---------------------------------------------------------------------------
-- Height map
---------------------------------------------------------------------------
local heights: { number } = {}
local mapW, mapH = HorizonData.Width, HorizonData.Height
local cell = HorizonData.Cell

local function decode()
	if #heights > 0 then return end
	local s = string.gsub(HorizonData.Heights, "%s", "")
	local lookup = {}
	for i = 1, #HorizonData.Alphabet do
		lookup[string.byte(HorizonData.Alphabet, i)] = i - 1
	end
	local offset = HorizonData.Offset
	heights = table.create(mapW * mapH)
	for i = 1, mapW * mapH do
		local hi, lo = string.byte(s, i * 2 - 1, i * 2)
		heights[i] = lookup[hi] * 64 + lookup[lo] - offset
	end
end

-- Bilinear height at world (x, z); outside the map the sea floor.
local function heightAt(x: number, z: number): number
	local gx = (x - HorizonData.X0) / cell
	local gz = (z - HorizonData.Z0) / cell
	if gx < 0 or gz < 0 or gx >= mapW - 1 or gz >= mapH - 1 then return -320 end
	local ix, iz = math.floor(gx), math.floor(gz)
	local fx, fz = gx - ix, gz - iz
	local i = iz * mapW + ix + 1
	local a, b = heights[i], heights[i + 1]
	local c, d = heights[i + mapW], heights[i + mapW + 1]
	return (a + (b - a) * fx) + ((c + (d - c) * fx) - (a + (b - a) * fx)) * fz
end

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- The far Colum drawn taller (CFG.Colum.Scale), fading in with distance and northwards.
local function shownHeight(x: number, z: number, h: number, dist: number): number
	local C = CFG.Colum
	if C.Scale == 1 or h <= C.Base then return h end
	local k = smooth(0, 1, (C.North - z) / C.Feather) * smooth(0, 1, (dist - C.From) / C.FromFeather)
	return h + (h - C.Base) * (C.Scale - 1) * k
end

---------------------------------------------------------------------------
-- Painting
---------------------------------------------------------------------------
type Paint = {
	origin: Vector3,
	cols: number,
	rows: number,
	land: buffer,
	haze: buffer,
	profile: { number }, -- per column: tan of the highest land's elevation
	col: number, -- next column to paint
}

local quality = CFG.Quality[2]
local light = CFG.Light.Unit
local halfAngle = math.pi / CFG.Panels
local tanHigh = math.tan(math.rad(CFG.Elevation.High))
local tanSplit = math.tan(math.rad(CFG.Elevation.Split))
local tanLow = math.tan(math.rad(CFG.Elevation.Low))

local function newPaint(origin: Vector3): Paint
	local cols, rows = quality.Columns * CFG.Panels, quality.Rows + quality.RowsLow
	return {
		origin = origin,
		cols = cols,
		rows = rows,
		land = buffer.create(cols * rows * 4),
		haze = buffer.create(cols * rows * 4),
		profile = table.create(cols, -math.huge),
		col = 0,
	}
end

-- Light and steepness of the ground at (x, z).
local function shading(x: number, z: number, h: number): (number, number)
	local hx = heightAt(x + cell, z) - h
	local hz = heightAt(x, z + cell) - h
	local nx, ny, nz = -hx, cell, -hz
	local len = math.sqrt(nx * nx + ny * ny + nz * nz)
	nx, ny, nz = nx / len, ny / len, nz / len
	return CFG.Shade[1] + CFG.Shade[2] * math.max(0, nx * light.X + ny * light.Y + nz * light.Z), 1 - ny
end

-- Ground colour by height: a row of the picture takes the colour of the height it shows, so
-- snow lines run level across a range instead of in per-column blocks (VFX critic, in-game v1).
local function landColour(x: number, h: number, steep: number): (number, number, number)
	local c: Color3
	if steep > CFG.RockSlope then
		c = COL.Rock
	elseif h > CFG.ForestBand[1] and h < CFG.ForestBand[2] then
		c = COL.Forest
	else
		c = COL.Grass
	end
	local r, g, b = c.R, c.G, c.B
	-- the eastern Colum's black basalt and the snow fade in over bands, not at hard lines
	if x > CFG.BasaltEast then
		local k = smooth(-CFG.SnowBlend, CFG.SnowBlend, h - CFG.ForestBand[2] * 0.7)
		r, g, b = r + (COL.Basalt.R - r) * k, g + (COL.Basalt.G - g) * k, b + (COL.Basalt.B - b) * k
	end
	local snow = smooth(-CFG.SnowBlend, CFG.SnowBlend, h - (CFG.SnowLine - steep * CFG.SnowSteep))
	local s = COL.Snow
	return r + (s.R - r) * snow, g + (s.G - g) * snow, b + (s.B - b) * snow
end

-- One pixel column: march outwards, front to back, filling rows from the bottom up.
local function paintColumn(p: Paint, col: number)
	local panel = col // quality.Columns
	local across = ((col % quality.Columns) + 0.5) / quality.Columns * 2 - 1
	local offset = math.atan(across * math.tan(halfAngle))
	local az = (panel + 0.5) / CFG.Panels * 2 * math.pi - math.pi + offset
	local dx, dz = math.sin(az), -math.cos(az)
	local onPanel = CFG.Radius / math.cos(offset) -- studs to the panel along this column
	local cols = p.cols
	local o = p.origin
	-- the two bands, top to bottom: rows filled so far from the bottom of each (row 0 = band top)
	local fineRows, coarseRows = quality.Rows, quality.RowsLow
	local fineLeft, coarseLeft = fineRows, coarseRows
	local d, step = CFG.Start, CFG.Step
	local top = -math.huge
	-- the land between the last sample and this one: each row is coloured by the height it shows
	-- at this distance (the face of the slope), lit by this sample's light
	local scale = CFG.Radius / onPanel
	local function fill(first: number, last: number, d: number, x: number, h: number, lit: number, steep: number, hz: number, fine: boolean)
		for y = first, last do
			local u
			if fine then
				u = tanHigh - (y + 0.5) / fineRows * (tanHigh - tanSplit)
			else
				u = tanSplit - (y - fineRows + 0.5) / coarseRows * (tanSplit - tanLow)
			end
			local hRow = o.Y + u * scale * d
			-- sea stays sea
			local r, g, b
			if h <= CFG.SeaLevel then
				r, g, b = COL.Sea.R, COL.Sea.G, COL.Sea.B
			else
				r, g, b = landColour(x, hRow, steep)
			end
			local i = (y * cols + col) * 4
			buffer.writeu8(p.land, i, math.min(255, math.floor(r * lit * 255)))
			buffer.writeu8(p.land, i + 1, math.min(255, math.floor(g * lit * 255)))
			buffer.writeu8(p.land, i + 2, math.min(255, math.floor(b * lit * 255)))
			buffer.writeu8(p.land, i + 3, 255)
			buffer.writeu32(p.haze, i, 0x00FFFFFF + hz * 0x1000000)
		end
	end
	local topExact = math.huge -- fine band: exact row of the skyline, for its soft edge
	while d < CFG.Reach and fineLeft > 0 do
		local x, z = o.X + dx * d, o.Z + dz * d
		local h = shownHeight(x, z, heightAt(x, z), d)
		local t = (math.max(h, CFG.SeaLevel) - o.Y) / d
		-- height on the flat panel along this column, in tan units at Radius
		local u = t * onPanel / CFG.Radius
		local fineRow = math.max(0, math.floor((tanHigh - u) / (tanHigh - tanSplit) * fineRows))
		local coarseRow = math.max(0, math.floor((tanSplit - u) / (tanSplit - tanLow) * coarseRows))
		if fineRow < fineLeft or coarseRow < coarseLeft then
			if t > top then top = t end
			local lit, steep = shading(x, z, h)
			local hz = math.floor((1 - math.exp(-d / CFG.HazeReach)) * 255)
			if coarseRow < coarseLeft then
				fill(fineRows + coarseRow, fineRows + coarseLeft - 1, d, x, h, lit, steep, hz, false)
				coarseLeft = coarseRow
			end
			if fineRow < fineLeft then
				fill(fineRow, fineLeft - 1, d, x, h, lit, steep, hz, true)
				fineLeft = fineRow
				topExact = (tanHigh - u) / (tanHigh - tanSplit) * fineRows
			end
		end
		d += step
		step = math.min(CFG.MaxStep, step * CFG.Growth)
	end
	-- the skyline's top pixel is only partly land: soften it by that share
	if fineLeft < fineRows and topExact >= fineLeft then
		local cover = 1 - math.clamp(topExact - fineLeft, 0, 1)
		buffer.writeu8(p.land, (fineLeft * cols + col) * 4 + 3, math.floor(255 * cover))
	end
	p.profile[col + 1] = top
end

-- Paint columns until the deadline. True when the picture is complete.
local function paintSome(p: Paint, deadline: number): boolean
	while p.col < p.cols do
		paintColumn(p, p.col)
		p.col += 1
		if os.clock() > deadline then break end
	end
	return p.col >= p.cols
end

---------------------------------------------------------------------------
-- Panels
---------------------------------------------------------------------------
type Shown = {
	origin: Vector3,
	profile: { number },
	cols: number,
}

local folder: Folder? = nil
local parts: { BasePart } = {}
local landLabels: { { ImageLabel } } = {} -- per panel: fine band, coarse band
local hazeLabels: { { ImageLabel } } = {}
local landImage: EditableImage? = nil
local hazeImage: EditableImage? = nil
local painting: Paint? = nil
local shown: Shown? = nil
local cframes: { CFrame } = {}
local started = false
local refused = false -- EditableImage refused: nothing more is painted
local lastTint: Color3?, lastHaze: Color3?, lastOpacity = nil, nil, -1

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
		local x = (i - 1) * quality.Columns
		for _, set in { { landLabels[i], land }, { hazeLabels[i], haze } } do
			local labels, content = set[1] :: { ImageLabel }, set[2] :: Content
			labels[1].ImageContent = content
			labels[1].ImageRectOffset = Vector2.new(x, 0)
			labels[1].ImageRectSize = Vector2.new(quality.Columns, quality.Rows)
			labels[2].ImageContent = content
			labels[2].ImageRectOffset = Vector2.new(x, quality.Rows)
			labels[2].ImageRectSize = Vector2.new(quality.Columns, rows - quality.Rows)
		end
	end
	return true
end

local function showPaint(p: Paint)
	if not landImage or (landImage :: EditableImage).Size ~= Vector2.new(p.cols, p.rows) then
		if not makeImages(p.cols, p.rows) then return end
	end
	local size = Vector2.new(p.cols, p.rows);
	(landImage :: EditableImage):WritePixelsBuffer(Vector2.zero, size, p.land);
	(hazeImage :: EditableImage):WritePixelsBuffer(Vector2.zero, size, p.haze)
	shown = { origin = p.origin, profile = p.profile, cols = p.cols }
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
end

function HorizonRing.setQuality(level: number)
	local q = CFG.Quality[math.clamp(level, 0, 3)]
	if q == quality then return end
	quality = q
	painting = nil -- the next picture uses the new size
	if shown then shown.origin = Vector3.new(math.huge, 0, 0) end
end

-- Every frame from SkySystem: keep the panels on the camera, tint them, paint when due.
-- landTint = the light of the hour on far land; haze = the sky's haze colour; hazeOpacity 0..1.
function HorizonRing.step(cam: Camera, landTint: Color3, haze: Color3, hazeOpacity: number)
	if not started or refused then return end
	local pos = cam.CFrame.Position
	if not painting and (not shown or (pos - shown.origin).Magnitude > CFG.Repaint) then
		painting = newPaint(pos)
	end
	if painting then
		if paintSome(painting, os.clock() + CFG.Budget) then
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

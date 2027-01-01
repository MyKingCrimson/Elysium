--!strict
-- Purpose: the roof of ash over the Sunless Sea on this screen: its wall from outside, the closed sky within, and the light taken away. Turns the sea's black water on with it.
-- Dependencies: AshRoof, Sea, SeaField, SeaConfig, QualityService, AshNear, AshStainView, ElysiumTheme (AshRoof, Sky.CloudCards). Client only; runs after every script that writes the sky's light.
-- Public: start(), stop(), stats().
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local AshRoof = require(ReplicatedStorage:WaitForChild("AshRoof")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local SeaField = require(ReplicatedStorage:WaitForChild("SeaField")) :: any
local SeaConfig = require(ReplicatedStorage:WaitForChild("SeaConfig")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Near = require(script.Parent:WaitForChild("AshNear")) :: any
local Stain = require(script.Parent:WaitForChild("AshStainView")) :: any
local CFG = AshRoof.Config
local LOOK = Theme.AshRoof
local BLACK = Color3.new(0, 0, 0)
local BIND = "ElysiumAshRoof"
local ORDER = Enum.RenderPriority.Camera.Value + 9 -- sky +2, clouds +3, mist +4 and +6, towns +7
local DAY, DARKEST = 1.6, 0.08 -- the day's light on the bank from the open sky's, and what a night leaves
local LARGEST = 2048 -- studs, the engine's largest part

type Billow = { part: BasePart, wide: number, at: Vector3, out: Vector3, gui: SurfaceGui, label: ImageLabel, line: any, tone: Color3 }

local View = {}
local folder: Folder? = nil
local wall: { { part: BasePart, up: UIGradient, plain: Frame, sides: UIGradient, ends: { Vector3 }, outs: { Vector3 } } } = {}
local billows: { Billow } = {}
local tall = -1 -- share of the bank's height that shows
local hang: { { way: Vector3, slot: number, lift: number, gui: SurfaceGui, label: ImageLabel } } = {}
local dome: { BasePart } = {} -- plain black pieces
local strip: { { across: UIGradient, up: UIGradient, from: Vector3, to: Vector3 } } = {} -- the lowest row, which lets daylight in
local moving, stands, places = {} :: { BasePart }, {} :: { CFrame }, {} :: { CFrame }
local domeUp, wallUp, near = false, false, false
local domeAt = Vector3.new(math.huge, 0, 0)
local shown, clock, closed = -1, 0, 0
local quality = 3
local changed: RBXScriptConnection? = nil
local disc: any = nil -- what hides suns and stars for somebody outside
local seaWas: boolean? = nil

local function piece(name: string, size: Vector3, colour: Color3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Size, p.Color, p.Transparency = size, colour, 1
	return p
end

local function screenOn(part: BasePart, canvas: Vector2): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = canvas
	gui.LightInfluence = 0
	gui.Parent = part
	return gui
end

local function way(angle: number): Vector3
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

local function sheet(gui: GuiBase2d, turned: number): (Frame, UIGradient)
	local frame = Instance.new("Frame")
	frame.Size, frame.BorderSizePixel, frame.BackgroundColor3 = UDim2.fromScale(1, 1), 0, BLACK
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = turned
	gradient.Parent = frame
	frame.Parent = gui
	return frame, gradient
end

local function setUp(part: BasePart, at: Vector3, out: Vector3, order: number): SurfaceGui
	part.CFrame = CFrame.lookAlong(at, out)
	local gui = screenOn(part, Vector2.new(512, 256))
	gui.MaxDistance = 2 * CFG.Wall.See
	gui.ZOffset = order -- which of two lies in front is settled once, so they never change places
	return gui
end

-- The bank stands still in the world: a dark sheet that thins towards its top, and clouds of ash along that top.
local function buildWall(into: Instance)
	local S, W, B = SeaConfig.Sunless, CFG.Wall, CFG.Billow
	local r = S.outer - W.Inside
	local images = Theme.Sky.CloudCards and Theme.Sky.CloudCards.Images or {}
	local middle = Vector3.new(S.x, 0, S.z) -- the open sea's level
	disc = { x = S.x, z = S.z, r = r, top = middle.Y + W.Height * 0.5 }
	local turn = 2 * math.pi / W.Panels
	local wide = 2 * r * math.tan(turn / 2)
	local random = Random.new(W.Panels)
	for i = 1, W.Panels do
		local a = i * turn
		local p = piece("AshWall", Vector3.new(wide, W.Height - W.Foot, 1), BLACK)
		local stand = middle + way(a) * r + Vector3.yAxis * (W.Height + W.Foot) / 2
		-- one fade goes up, the other sideways: a group carries the second
		local group = Instance.new("CanvasGroup")
		group.Size, group.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		local sides = Instance.new("UIGradient")
		sides.Parent = group
		group.Parent = setUp(p, stand, way(a), 0)
		local plain, gradient = sheet(group, 90)
		-- from outside the sheet's left end is the one further round; neighbours share their ends, so no seam shows
		local outs = { way(a + turn / 2), way(a - turn / 2) }
		local long = r / math.cos(turn / 2)
		p.Parent = into
		table.insert(wall, { part = p, up = gradient, plain = plain, sides = sides, ends = { middle + outs[1] * long, middle + outs[2] * long }, outs = outs })
		for row, line in B.Rows do
			if #images == 0 then break end
			local b = a + (row % 2) * turn / 2
			local width = line.Wide * random:NextNumber(0.85, 1.15)
			local card = piece("AshBillow", Vector3.new(width, width * B.Aspect, 1), BLACK)
			-- every second one a step further out, so that neighbours never lie in one plane
			local at = middle + way(b) * (r + line.Out + (i % 2) * 24) + Vector3.yAxis * line.High * random:NextNumber(0.85, 1.15)
			local gui = setUp(card, at, way(b), 1 + line.Out + i % 2)
			gui.Enabled = false
			local label = Instance.new("ImageLabel")
			label.BackgroundTransparency, label.Size = 1, UDim2.fromScale(1, 1)
			label.Image = images[(i * 5 + row * 2 + (i * i) % 3) % #images + 1]
			label.Parent = gui
			card.Parent = into
			table.insert(billows, { part = card, wide = width, at = at, out = way(b), gui = gui, label = label, line = line, tone = LOOK.billow[row] })
		end
	end
end

-- From far off the bank lies low on the horizon and rises as one comes nearer. In steps, so that it is worked out seldom.
local function setTall(share: number)
	local W = CFG.Wall
	share = math.floor(share * W.Tall[4] + 0.5) / W.Tall[4]
	if share == tall then return end
	tall = share
	local foot, keys = -W.Foot / (W.Height - W.Foot), {}
	local function up(k: number): number -- the sheet's own foot lies under water and stays there
		return foot + (1 - foot) * k * share
	end
	if share < 1 then
		table.insert(keys, NumberSequenceKeypoint.new(0, 1))
	end
	for i = #W.Fade, 1, -1 do
		local k = W.Fade[i]
		table.insert(keys, NumberSequenceKeypoint.new(if k[1] == 0 then 1 else 1 - up(k[1]), k[2])) -- a sheet's first end is its top
	end
	for _, w in wall do
		w.up.Transparency = NumberSequence.new(keys)
	end
	for _, b in billows do
		b.part.Size = Vector3.new(b.wide, b.wide * CFG.Billow.Aspect * share, 1)
		b.part.CFrame = CFrame.lookAlong(Vector3.new(b.at.X, b.at.Y * share, b.at.Z), b.out)
	end
end

local function rides(p: BasePart, at: CFrame, into: Instance)
	p.Parent = into
	table.insert(moving, p)
	table.insert(stands, at)
	table.insert(places, at)
end

-- Two rows round the eye and a lid. The rows meet edge to edge and never lie over each other.
local function buildDome(into: Instance)
	local D = CFG.Dome
	local turn = 2 * math.pi / D.Sides
	local wide = 2 * D.Reach * math.tan(turn / 2)
	local top = D.Rim + LARGEST
	for i = 1, D.Sides do
		local a = i * turn
		local out = way(a)
		local low = piece("AshRim", Vector3.new(wide, D.Rim - D.Foot, 1), BLACK)
		rides(low, CFrame.lookAlong(out * D.Reach + Vector3.yAxis * (D.Rim + D.Foot) / 2, -out), into)
		local gui = screenOn(low, Vector2.new(64, 64))
		gui.MaxDistance = 2 * D.Reach
		local _, across = sheet(gui, 0)
		local _, up = sheet(gui, 90)
		table.insert(strip, { across = across, up = up, from = way(a - turn / 2), to = way(a + turn / 2) })
		local high = piece("AshDome", Vector3.new(wide, LARGEST, 1), BLACK)
		rides(high, CFrame.lookAlong(out * D.Reach + Vector3.yAxis * (D.Rim + LARGEST / 2), -out), into)
		table.insert(dome, high)
	end
	local H, images = CFG.Hang, Theme.Sky.CloudCards and Theme.Sky.CloudCards.Images or {}
	local most = if #images > 0 then H.Count[#H.Count] else 0
	for i = 1, most do
		local out = way(i * 2 * math.pi / most)
		local card = piece("AshHang", Vector3.new(H.Wide, H.Wide * H.Aspect, 1), BLACK)
		-- every second one a step nearer, so that neighbours never lie in one plane
		rides(card, CFrame.lookAlong(out * (H.Reach - (i % 2) * 24), -out), into)
		local gui = screenOn(card, Vector2.new(512, 256))
		gui.MaxDistance, gui.ZOffset, gui.Enabled = 2 * H.Reach, 1 + i % 2, false
		local label = Instance.new("ImageLabel")
		label.BackgroundTransparency, label.Size, label.Rotation = 1, UDim2.fromScale(1, 1), H.Turn
		label.Image = images[(i * 5 + (i * i) % 3) % #images + 1]
		label.Parent = gui
		table.insert(hang, { way = out, slot = #stands, lift = ((i * 7) % 5 / 2 - 1) * H.Uneven, gui = gui, label = label })
	end
	local cells = math.ceil(2 * D.Reach / LARGEST)
	for ix = 1, cells do
		for iz = 1, cells do
			local x, z = (ix - (cells + 1) / 2) * LARGEST, (iz - (cells + 1) / 2) * LARGEST
			local lid = piece("AshLid", Vector3.new(LARGEST, 1, LARGEST), BLACK)
			rides(lid, CFrame.new(x, top, z), into)
			table.insert(dome, lid)
		end
	end
end

-- A sheet seen from its side would stand there as an upright line: it goes out before.
local function facing(at: Vector3, out: Vector3, eye: Vector3): number
	local x, z = eye.X - at.X, eye.Z - at.Z
	local edge = CFG.Wall.Edge
	local t = math.clamp((math.abs(x * out.X + z * out.Z) / math.max(math.sqrt(x * x + z * z), 1) - edge[1]) / (edge[2] - edge[1]), 0, 1)
	return t * t * (3 - 2 * t)
end

-- How bright the day is on ash, which takes no light of the world by itself.
local function daylight(): number
	local o = Lighting.OutdoorAmbient
	return math.clamp(math.max(o.R, o.G, o.B) * DAY, DARKEST, 1)
end

local function setWall(seen: number, air: Color3, eye: Vector3)
	local day = daylight()
	local colour = BLACK:Lerp(LOOK.wall, day):Lerp(air, CFG.Wall.Haze)
	for _, w in wall do
		w.sides.Transparency = NumberSequence.new(1 - seen * facing(w.ends[1], w.outs[1], eye), 1 - seen * facing(w.ends[2], w.outs[2], eye))
		w.plain.BackgroundColor3 = colour
	end
	for _, b in billows do
		local on = seen > 0.01 and quality >= b.line.Least
		if b.gui.Enabled ~= on then
			b.gui.Enabled = on
		end
		if on then
			b.label.ImageTransparency = 1 - seen * b.line.Seen * facing(b.at, b.out, eye)
			b.label.ImageColor3 = BLACK:Lerp(b.tone, day):Lerp(air, b.line.Haze)
		end
	end
end

-- The strip of daylight under the roof's edge, on the open side. Sideways each piece fades from the one beside it;
-- upwards a second sheet closes it into the sky above, so neither has a seam.
local function setStrip(eye: Vector3)
	local ahead, sky, light = CFG.Dome.Ahead, AshRoof.sky, AshRoof.light
	local function cover(way: Vector3): number
		return math.max(sky * AshRoof.rim(SeaConfig, eye.X + way.X * ahead, eye.Z + way.Z * ahead), light)
	end
	for _, s in strip do
		local a, b = cover(s.from), cover(s.to)
		s.across.Transparency = NumberSequence.new(1 - a, 1 - b)
		local open = 1 - (a + b) / 2
		local rest = if open > 0.001 then math.min(1, (1 - sky) / open) else 1
		s.up.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, rest), NumberSequenceKeypoint.new(CFG.Dome.Soft, 1), NumberSequenceKeypoint.new(1, 1) })
	end
	-- the hanging ash sinks where little daylight is left, so that the gap narrows to a tear and never ends in an upright line
	local H = CFG.Hang
	local come = math.clamp((sky - H.Sky[1]) / (H.Sky[2] - H.Sky[1]), 0, 1) * (1 - light) * H.Seen
	local every = #hang / H.Count[quality + 1]
	local day = daylight() / math.max(1 - AshRoof.dim(), DARKEST) -- it hangs before the open sky, which the dusk does not reach
	for i, h in hang do
		local open = 1 - cover(h.way)
		local on = come > 0.01 and math.floor(i / every) ~= math.floor((i - 1) / every)
		if h.gui.Enabled ~= on then
			h.gui.Enabled = on
		end
		if on then
			local at = stands[h.slot].Position
			stands[h.slot] = CFrame.lookAlong(Vector3.new(at.X, H.Low + (H.High - H.Low) * open + h.lift, at.Z), -h.way)
			h.label.ImageTransparency, h.label.ImageColor3 = 1 - come, BLACK:Lerp(LOOK.hang, math.min(day, 1) * (H.Lit[1] + H.Lit[2] * open))
			domeAt = Vector3.new(math.huge, 0, 0)
		end
	end
end

local function setDome(on: boolean)
	if domeUp == on or not folder then return end
	domeUp = on
	shown, domeAt = -1, Vector3.new(math.huge, 0, 0)
	for _, p in moving do
		p.Parent = if on then folder else nil
	end
end

local function setWallUp(on: boolean)
	if wallUp == on or not folder then return end
	wallUp = on
	AshRoof.wall = if on then disc else nil
	for _, w in wall do
		w.part.Parent = if on then folder else nil
	end
	for _, b in billows do
		b.part.Parent = if on then folder else nil
	end
end

local function darken()
	local light, sky, dim = AshRoof.light, AshRoof.sky, AshRoof.dim()
	Lighting.Brightness *= 1 - dim
	Lighting.Ambient = Lighting.Ambient:Lerp(LOOK.left, dim)
	Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(LOOK.left, dim)
	Lighting.ColorShift_Top = Lighting.ColorShift_Top:Lerp(BLACK, dim)
	Lighting.ExposureCompensation *= 1 - light
	Lighting.EnvironmentDiffuseScale *= 1 - dim
	Lighting.EnvironmentSpecularScale *= 1 - dim
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Color = air.Color:Lerp(BLACK, sky)
		air.Decay = air.Decay:Lerp(BLACK, sky)
		air.Glare *= 1 - sky
		air.Haze += (CFG.Air.Haze - air.Haze) * sky
		air.Density += (CFG.Air.Density - air.Density) * sky
	end
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	local forced = Lighting:GetAttribute(CFG.Switch)
	AshRoof.measure(Sea, SeaConfig, eye, if type(forced) == "number" then forced else nil)
	local sky = AshRoof.sky
	local wrote = AshRoof.take()
	local S = SeaConfig.Sunless
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	-- the bank and the great cloud go with the sky that closes before them, not with the dusk that comes earlier
	local gone = math.clamp((sky - CFG.Gloom.Sky) / (CFG.Wall.Gone - CFG.Gloom.Sky), 0, 1)
	Stain.step(dt, eye, quality, if forced == 0 or (Sea.at and Sea.at(eye.Y) ~= Sea) then 0 else 1 - gone)
	clock += dt
	local tick = clock >= 1 / CFG.Hz
	if tick then
		clock = 0
		Stain.colours(daylight(), if air then air.Color else BLACK)
		local upper = not Sea.at or Sea.at(eye.Y) == Sea
		local W = CFG.Wall
		local away = math.sqrt((eye.X - S.x) ^ 2 + (eye.Z - S.z) ^ 2) - (S.outer - W.Inside)
		local see = if W.FromFar and Lighting:GetAttribute(CFG.BankSwitch) ~= false then (if Stain.ready() then W.Far[2] else W.See) else W.Near
		setWallUp(upper and away < (if wallUp then see + 200 else see) and sky < 1 and forced ~= 0)
		if wallUp then
			local far = math.clamp((away - W.Far[1]) / (W.Far[2] - W.Far[1]), 0, 1)
			local low = math.clamp((away - W.Tall[1]) / (W.Tall[2] - W.Tall[1]), 0, 1)
			setTall(1 - (1 - W.Tall[3]) * low)
			local left = if Stain.ready() then 0 else W.Far[3]
			-- with the switch off it comes out of the haze instead of standing there at once
			local come = if see < W.See then math.clamp((see - away) / (W.Near - W.Tall[1]), 0, 1) else 1
			setWall((1 - gone) * come * (1 - (1 - left) * far * far * (3 - 2 * far)), if air then air.Color else BLACK, eye)
		end
	end
	if sky > 0 and wrote then
		darken()
	end
	setDome(sky > 0)
	if sky > 0 or near then
		near = sky > 0 -- one step more after the way out, which ends it
		Near.step(dt, eye, quality, eye.Y > Sea.level(eye.X, eye.Z, 0))
	end
	if not domeUp then return end
	if shown < 0 or (tick and (AshRoof.light < 1 or closed < 1)) then
		closed = AshRoof.light
		setStrip(eye)
	end
	if (eye - domeAt).Magnitude > CFG.Dome.Step then
		domeAt = eye
		for i, at in stands do
			places[i] = at + eye
		end
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if shown ~= sky then
		shown = sky
		for _, p in dome do
			p.Transparency = 1 - sky
		end
	end
end

function View.start()
	if folder then return end
	AshRoof.index = SeaField.Index.sunless
	local f = Instance.new("Folder")
	f.Name = "ClientAshRoof"
	buildWall(f)
	buildDome(f)
	Near.start(f)
	Stain.start(f, { x = SeaConfig.Sunless.x, z = SeaConfig.Sunless.z, r = SeaConfig.Sunless.outer - CFG.Wall.Inside })
	f.Parent = workspace
	folder, domeUp, wallUp, tall = f, true, true, -1
	setDome(false)
	setWallUp(false)
	quality = QualityService.GetLevel()
	changed = QualityService.OnChanged(function(level: number)
		quality = level
	end)
	-- black water only ever comes with the black sky
	if SeaConfig.Dark then
		seaWas = SeaConfig.Dark.On
		SeaConfig.Dark.On = true
	end
	RunService:BindToRenderStep(BIND, ORDER, step)
end

function View.stop()
	if not folder then return end
	RunService:UnbindFromRenderStep(BIND)
	Near.stop()
	Stain.stop()
	near = false
	if changed then changed:Disconnect() end
	if SeaConfig.Dark and seaWas ~= nil then SeaConfig.Dark.On = seaWas end
	for _, p in moving do p:Destroy() end
	for _, w in wall do w.part:Destroy() end
	for _, b in billows do b.part:Destroy() end
	for _, list in { moving, wall, billows, dome, strip, hang, stands, places } :: { { any } } do table.clear(list) end
	folder:Destroy()
	folder, AshRoof.wall, AshRoof.gloom, AshRoof.sky, AshRoof.light = nil, nil, 0, 0, 0
end

function View.stats(): { [string]: any }
	return { gloom = AshRoof.gloom, sky = AshRoof.sky, light = AshRoof.light, dome = domeUp, wall = wallUp, parts = #moving + #wall + #billows, near = Near.stats(), stain = Stain.stats() }
end

return View

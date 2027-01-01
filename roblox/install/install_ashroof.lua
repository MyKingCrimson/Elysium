-- Elysium: AshRoof installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[AshRoofInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.AshRoof', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how far under the roof of ash this screen is (0 open sky, 1 pitch black); the sky's own scripts read it, AshRoofView draws it.
-- Dependencies: none (the sea's table and its config are handed in, so that it runs outside Studio too).
-- Public: Config; sky, light (0..1, the sky closes before the light goes); measure(Sea, SeaConfig, eye), closed(), dark(colour), left(), behindWall(origin, direction), rim(SeaConfig, x, z); written / take() (the sky wrote its light in this frame).
local AshRoof = {}

local Config = {
	Switch = "AshRoof", -- Lighting attribute for tests: unset = by place, a number 0..1 = that share everywhere, 0 = off
	Sky = { From = 0.1, Full = 0.85 }, -- weight of the Sunless Sea at the eye between which the sky closes
	Light = { From = 0.45, Full = 0.9 }, -- and the light goes; SeaConfig.Dark wins, so that water and air turn together
	Closed = 0.35, -- above this share suns, moon, stars, flares and lightning are gone
	Air = { Density = 0.22, Haze = 0 }, -- the air under it: thin, so that a fire is seen from far away, and black
	Wall = { -- the bank of ash seen from outside. It stands so far inside that the sky over a ship has closed before she meets it
		Inside = 824, Height = 1700, Foot = -40, Panels = 26, -- studs inside the edge, how high, how deep, how many pieces
		Fade = { { 0, 0 }, { 0.38, 0 }, { 0.48, 0.1 }, { 0.62, 0.5 }, { 0.8, 0.86 }, { 1, 1 } }, -- how clear it is from its foot up to its top
		Haze = 0.05, -- how much of the air's colour lies over it
		Edge = { 0.08, 0.45 }, -- a piece seen from its side goes out between these (sine of the angle it is seen under)
		Far = { 900, 2600, 0.25 }, -- studs between which it sinks into the haze, and what is left of it
		See = 7000, -- and from where on it is not drawn
	},
	Billow = { -- clouds of ash along its top (pictures the game has): width, height of the middle, studs before the bank, share of the air's colour, opacity, from which quality
		Aspect = 0.5,
		Rows = { { Wide = 3000, High = 700, Out = 120, Haze = 0.06, Seen = 0.6, Least = 0 }, { Wide = 3600, High = 980, Out = 60, Haze = 0.12, Seen = 0.42, Least = 1 } },
	},
	Dome = { -- the closed sky, which goes with the eye
		Reach = 4200, Sides = 24, Foot = -600,
		Rim = 620, -- studs above the eye: under this line daylight can still come in from the open side
		Soft = 0.45, -- share of that row over which the sky's edge fades down into it
		Ahead = 900, -- how far that way the edge is looked for
		Step = 6, -- studs the eye moves before the dome follows
	},
	Tones = 16, -- steps from day to black in the painted far land
	Hz = 10, -- colours and the strip of daylight, times a second
}
AshRoof.Config = Config
AshRoof.sky, AshRoof.light = 0, 0
AshRoof.written = false

local BLACK = Color3.new(0, 0, 0)

local function smooth(a: number, b: number, v: number): number
	local t = math.clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Weight of the Sunless Sea at a spot, from its circle alone (the eye's own weight comes from the sea's map).
local function circle(seaConfig: any, x: number, z: number): number
	local s = seaConfig.Sunless
	return 1 - smooth(s.inner, s.outer, math.sqrt((x - s.x) ^ 2 + (z - s.z) ^ 2))
end

-- Both shares for the eye. `forced` = the test switch. Only the upper sea lies under this roof.
function AshRoof.measure(Sea: any, seaConfig: any, eye: Vector3, forced: number?)
	if forced then
		AshRoof.sky, AshRoof.light = math.clamp(forced, 0, 1), math.clamp(forced, 0, 1)
		return
	end
	AshRoof.sky, AshRoof.light = 0, 0
	local s = seaConfig.Sunless
	if (eye.X - s.x) ^ 2 + (eye.Z - s.z) ^ 2 > s.rim ^ 2 or (Sea.at and Sea.at(eye.Y) ~= Sea) then
		return
	end
	local weight = Sea.place(eye.X, eye.Z).weights[AshRoof.index]
	local dark = seaConfig.Dark or Config.Light
	AshRoof.sky = smooth(Config.Sky.From, Config.Sky.Full, weight)
	AshRoof.light = smooth(dark.From, dark.Full, weight)
end
AshRoof.index = 0 -- of the Sunless Sea among the sea's regions, set by AshRoofView

-- How far the sky has closed at a spot near the eye.
function AshRoof.rim(seaConfig: any, x: number, z: number): number
	return smooth(Config.Sky.From, Config.Sky.Full, circle(seaConfig, x, z))
end

function AshRoof.closed(): boolean
	return AshRoof.sky > Config.Closed
end

-- What is left of a colour painted far away (land, haze).
function AshRoof.dark(colour: Color3): Color3
	-- in steps, because the far land is painted anew for every new colour
	local share = math.floor(AshRoof.sky * Config.Tones + 0.5) / Config.Tones
	return if share > 0 then colour:Lerp(BLACK, share) else colour
end

-- What is left of something seen against the sky (clouds, mist), 0..1.
function AshRoof.left(): number
	return 1 - AshRoof.sky
end

-- True once for every frame in which the sky wrote its light; only then may it be darkened, or it would sink frame by frame.
function AshRoof.take(): boolean
	local was = AshRoof.written
	AshRoof.written = false
	return was
end

-- Does the wall of ash stand before this piece of sky? Worked out, because it meets no ray.
AshRoof.wall = nil :: { x: number, z: number, r: number, top: number }?
function AshRoof.behindWall(origin: Vector3, direction: Vector3): boolean
	local w = AshRoof.wall
	if not w then return false end
	local x, z, dx, dz = origin.X - w.x, origin.Z - w.z, direction.X, direction.Z
	local a, c = dx * dx + dz * dz, x * x + z * z - w.r * w.r
	local b = x * dx + z * dz
	local root = b * b - a * c
	if a < 1e-8 or c <= 0 or b >= 0 or root <= 0 then return false end
	return origin.Y + direction.Y * (-b - math.sqrt(root)) / a < w.top
end

return AshRoof
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.AshRoofView', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the roof of ash over the Sunless Sea on this screen: its wall from outside, the closed sky within, and the light taken away. Turns the sea's black water on with it.
-- Dependencies: AshRoof, Sea, SeaField, SeaConfig, QualityService, ElysiumTheme (AshRoof, Sky.CloudCards). Client only; runs after every script that writes the sky's light.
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
local CFG = AshRoof.Config
local LOOK = Theme.AshRoof
local BLACK = Color3.new(0, 0, 0)
local BIND = "ElysiumAshRoof"
local ORDER = Enum.RenderPriority.Camera.Value + 9 -- sky +2, clouds +3, mist +4 and +6, towns +7
local DAY, DARKEST = 1.6, 0.08 -- the day's light on the bank from the open sky's, and what a night leaves
local LARGEST = 2048 -- studs, the engine's largest part

type Billow = { part: BasePart, at: Vector3, out: Vector3, gui: SurfaceGui, label: ImageLabel, line: any, tone: Color3 }

local View = {}
local folder: Folder? = nil
local wall: { { part: BasePart, plain: Frame, sides: UIGradient, ends: { Vector3 }, outs: { Vector3 } } } = {}
local billows: { Billow } = {}
local dome: { BasePart } = {} -- plain black pieces
local strip: { { across: UIGradient, up: UIGradient, from: Vector3, to: Vector3 } } = {} -- the lowest row, which lets daylight in
local moving, stands, places = {} :: { BasePart }, {} :: { CFrame }, {} :: { CFrame }
local domeUp, wallUp = false, false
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
	local middle = Vector3.new(S.x, Sea.height or 0, S.z)
	disc = { x = S.x, z = S.z, r = r, top = middle.Y + W.Height * 0.5 }
	local turn = 2 * math.pi / W.Panels
	local wide = 2 * r * math.tan(turn / 2)
	local random = Random.new(W.Panels)
	local keys = {}
	for i, k in W.Fade do
		keys[#W.Fade + 1 - i] = NumberSequenceKeypoint.new(1 - k[1], k[2]) -- a sheet's first end is its top
	end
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
		gradient.Transparency = NumberSequence.new(keys)
		p.Parent = into
		table.insert(wall, { part = p, plain = plain, sides = sides, ends = { middle + outs[1] * long, middle + outs[2] * long }, outs = outs })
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
			table.insert(billows, { part = card, at = at, out = way(b), gui = gui, label = label, line = line, tone = LOOK.billow[row] })
		end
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

local function setWall(seen: number, air: Color3, eye: Vector3)
	-- sheets and pictures take no light of the world: give them the day's
	local o = Lighting.OutdoorAmbient
	local day = math.clamp(math.max(o.R, o.G, o.B) * DAY, DARKEST, 1)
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
	local light, sky = AshRoof.light, AshRoof.sky
	if light > 0 then
		Lighting.Brightness *= 1 - light
		Lighting.Ambient = Lighting.Ambient:Lerp(LOOK.left, light)
		Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(LOOK.left, light)
		Lighting.ColorShift_Top = Lighting.ColorShift_Top:Lerp(BLACK, light)
		Lighting.ExposureCompensation *= 1 - light
		Lighting.EnvironmentDiffuseScale *= 1 - light
		Lighting.EnvironmentSpecularScale *= 1 - light
	end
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
	clock += dt
	local tick = clock >= 1 / CFG.Hz
	if tick then
		clock = 0
		local upper = not Sea.at or Sea.at(eye.Y) == Sea
		local W = CFG.Wall
		local away = math.sqrt((eye.X - S.x) ^ 2 + (eye.Z - S.z) ^ 2) - (S.outer - W.Inside)
		setWallUp(upper and away < (if wallUp then W.See + 200 else W.See) and sky < 1 and forced ~= 0)
		if wallUp then
			local far = math.clamp((away - W.Far[1]) / (W.Far[2] - W.Far[1]), 0, 1)
			setWall((1 - sky) * (1 - (1 - W.Far[3]) * far * far * (3 - 2 * far)), if air then air.Color else BLACK, eye)
		end
	end
	if sky > 0 and wrote then
		darken()
	end
	setDome(sky > 0)
	if not domeUp then return end
	if (eye - domeAt).Magnitude > CFG.Dome.Step then
		domeAt = eye
		for i, at in stands do
			places[i] = at + eye
		end
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if shown ~= sky then
		if shown < 0 then setStrip(eye) end
		shown = sky
		for _, p in dome do
			p.Transparency = 1 - sky
		end
	end
	if tick and (AshRoof.light < 1 or closed < 1) then
		closed = AshRoof.light
		setStrip(eye)
	end
end

function View.start()
	if folder then return end
	AshRoof.index = SeaField.Index.sunless
	local f = Instance.new("Folder")
	f.Name = "ClientAshRoof"
	buildWall(f)
	buildDome(f)
	f.Parent = workspace
	folder, domeUp, wallUp = f, true, true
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
	if changed then changed:Disconnect() end
	if SeaConfig.Dark and seaWas ~= nil then SeaConfig.Dark.On = seaWas end
	for _, p in moving do p:Destroy() end
	for _, w in wall do w.part:Destroy() end
	for _, b in billows do b.part:Destroy() end
	for _, list in { moving, wall, billows, dome, strip, stands, places } :: { { any } } do table.clear(list) end
	folder:Destroy()
	folder, AshRoof.wall, AshRoof.sky, AshRoof.light = nil, nil, 0, 0
end

function View.stats(): { [string]: any }
	return { sky = AshRoof.sky, light = AshRoof.light, dome = domeUp, wall = wallUp, parts = #moving + #wall + #billows }
end

return View
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.AshRoofClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: starts the roof of ash over the Sunless Sea on this screen.  Dependencies: AshRoofView.  Public: none.
require(script.Parent:WaitForChild("AshRoofView") :: any).start()
]=] })
table.insert(PATCHES, { path = 'ReplicatedStorage.ElysiumTheme', hunks = { { [=[
-- Text drawn straight on the world with no plate (a nameplate, a sign, a
]=], [=[
-- [ElysiumAshRoof] the roof of ash over the Sunless Sea: the bank and its two rows of billows by day, and the little that is left to see by under it
UI.AshRoof = { wall = hex("#090808"), billow = { hex("#161313"), hex("#3B3532") }, left = Color3.new(0.03, 0.04, 0.055) }

-- Text drawn straight on the world with no plate (a nameplate, a sign, a
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.SkySystem', hunks = { { [=[
local HorizonRing = require(ReplicatedStorage:WaitForChild("HorizonRing"))
]=], [=[
local HorizonRing = require(ReplicatedStorage:WaitForChild("HorizonRing"))
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
local function skyBlocked(origin, dir)
]=], [=[
local function skyBlocked(origin, dir)
	if AshRoof.closed() or AshRoof.behindWall(origin, dir) then return true end -- [ElysiumAshRoof]
]=] }, { [=[
function Sky.flash(strength)
]=], [=[
function Sky.flash(strength)
	if AshRoof.closed() then return end -- [ElysiumAshRoof] no light comes through the ash
]=] }, { [=[
	Lighting.Brightness = bright * lightDip
]=], [=[
	Lighting.Brightness = bright * lightDip
	AshRoof.written = true -- [ElysiumAshRoof]
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.HorizonRing', hunks = { { [=[
local SeaField = require(script.Parent:WaitForChild("SeaField"))
]=], [=[
local SeaField = require(script.Parent:WaitForChild("SeaField"))
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	if not started or refused then return end
	local pos = cam.CFrame.Position
]=], [=[
	if not started or refused then return end
	landTint, haze = AshRoof.dark(landTint), AshRoof.dark(haze) -- [ElysiumAshRoof]
	if sides then sides = { sun = sides.sun, toward = AshRoof.dark(sides.toward), away = AshRoof.dark(sides.away) } end
	local pos = cam.CFrame.Position
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.CloudCards', hunks = { { [=[
local WindField = require(ReplicatedStorage:WaitForChild("WindField")) :: any
]=], [=[
local WindField = require(ReplicatedStorage:WaitForChild("WindField")) :: any
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	local hide = 1 - veil * CFG.VeilHide
]=], [=[
	local hide = (1 - veil * CFG.VeilHide) * AshRoof.left() -- [ElysiumAshRoof]
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.WeatherFX', hunks = { { [=[
local WindField = require(ReplicatedStorage:WaitForChild("WindField"))
]=], [=[
local WindField = require(ReplicatedStorage:WaitForChild("WindField"))
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	if flat < CFG.BoltRange then
]=], [=[
	if flat < CFG.BoltRange and not AshRoof.closed() then -- [ElysiumAshRoof] under the ash thunder is only heard
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.GroundMist', hunks = { { [=[
local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]
]=], [=[
local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	amount = math.clamp(a, 0, 1)
]=], [=[
	amount = math.clamp(a, 0, 1) * AshRoof.left() -- [ElysiumAshRoof]
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.MistAwe', hunks = { { [=[
local GroundMist: any = require(ReplicatedStorage:WaitForChild("GroundMist"))
]=], [=[
local GroundMist: any = require(ReplicatedStorage:WaitForChild("GroundMist"))
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	local strength = now.Sheet * amount
]=], [=[
	local strength = now.Sheet * amount * AshRoof.left() -- [ElysiumAshRoof]
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Diving.DiveLook', hunks = { { [=[
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
]=], [=[
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local AshRoof = require(game:GetService("ReplicatedStorage"):WaitForChild("AshRoof")) :: any -- [ElysiumAshRoof]
]=] }, { [=[
	local sun = math.clamp(math.min(hour - 5.5, 18.5 - hour) / 1.5, 0.12, 1)
]=], [=[
	local sun = math.clamp(math.min(hour - 5.5, 18.5 - hour) / 1.5, 0.12, 1)
	sun += (0.12 - sun) * AshRoof.light -- [ElysiumAshRoof] under the ash the water is as dark as at night
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("AshRoofInstallBackup") or Instance.new("Folder")
backup.Name = "AshRoofInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	if s:IsA("LuaSourceContainer") then s.Source = n.source end
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("AshRoofInstallReport") or Instance.new("StringValue")
rv.Name = "AshRoofInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[AshRoofInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


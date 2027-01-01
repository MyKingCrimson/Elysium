--!strict
-- Purpose: faint lens flares for the two suns and a slow eye adaptation (too bright on leaving the dark, too dark on entering it). Client only.
-- Dependencies: ReplicatedStorage.SkySystem (directions, cloudLook, visibility), ElysiumTheme (sun colours).
-- Public: LensFX.start(), .stop(), .setQuality(level), .stats().

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Sky = require(ReplicatedStorage:WaitForChild("SkySystem")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	-- the one number for how loud the flares are (the owner asked for subtle); 0 turns them off
	Strength = 1,
	-- the suns' colours are pulled this far towards white: screen labels cannot add light, so on a bright sky a full colour reads as dirt
	Whiten = 0.55,
	-- one sheet of Grid x Grid cells: glow, ring, hexagon, streak (tools/lensflare/sheet.py). While 0, plain round frames stand in.
	Sheet = 105005807225429, -- LensFlareSheet, uploaded Dec 15 2026
	Grid = 2,
	CellPixels = 256,
	Cell = { glow = { 0, 0 }, ring = { 1, 0 }, hex = { 0, 1 }, streak = { 1, 1 } },
	DisplayOrder = -5, -- under the HUD and every menu
	Tick = 0.1, -- seconds between sight rays (one ray per tick)
	SunRay = 16000, -- studs a sun's sight ray reaches, when SkySystem cannot say (matches its Occlusion.Distance)
	Horizon = { -0.04, 0.10 }, -- a sun's height (y of its direction) where its flare starts and is full
	Facing = { 0.55, 0.9 }, -- how squarely the camera must look at a sun (dot product) for nothing and for all
	CloudDim = 0.75, -- share of the flare a full cloud cover takes away
	Fade = 0.18, -- seconds a flare takes to follow a sun going behind something
	Ghosts = { 0, 2, 4, 6 }, -- ghosts per sun by quality level 0 to 3 (level 0: no flare at all)
	-- sizes are shares of the screen's short side; alpha is the opacity at full strength before Strength
	Suns = {
		red = { size = 0.085, alpha = 1 },
		blue = { size = 0.034, alpha = 0.85 },
	},
	-- a low red sun keeps its own colour: the pale glow of the day laid a white heart over its face (VFX critic, Dec 24)
	Low = { whiten = 0.12, alpha = 0.35 }, -- alpha: share of the glow, the core and the streak that stays; the ghosts keep theirs
	Glow = { size = 4.2, alpha = 0.42 },
	Core = { size = 1.0, alpha = 0.55 },
	Streak = { size = 5.2, thick = 0.1, alpha = 0.7 },
	-- along the line from the sun through the middle of the screen: 0 = at the sun, 1 = the middle, 2 = mirrored
	GhostList = {
		{ at = 1.0, size = 1.1, kind = "ring", alpha = 0.2 },
		{ at = 0.62, size = 0.22, kind = "hex", alpha = 0.26 },
		{ at = 0.35, size = 0.45, kind = "glow", alpha = 0.26 },
		{ at = 1.28, size = 0.32, kind = "hex", alpha = 0.2 },
		{ at = 1.55, size = 0.7, kind = "glow", alpha = 0.18 },
		{ at = 1.9, size = 1.5, kind = "ring", alpha = 0.14 },
	},
	-- A ghost that lands on a wall or a hill fades out there: a column of ghosts over a wall
	-- reads as light coming through it (seen in Play, Dec 17). One ray per ghost every few frames.
	GhostSight = {
		Every = 3, -- frames between two looks of one ghost (ghosts take turns, so about 4 rays a frame)
		Reach = 3000, -- studs a ghost's ray looks for something in front of the sky
		Fade = 0.15, -- seconds a ghost takes to go out or come back
	},
	Eye = {
		MinQuality = 1,
		Name = "EyeAdaptation",
		Gain = 0.22, -- brightness added per unit of light the eye is not used to yet
		Limit = 0.12, -- never brighter or darker than this
		Dim = 0.8, -- darker is a share of the picture (Limit * Dim at most), never a subtraction: that turned shade under trees pitch black
		ToLight = 1.5, -- seconds to get used to more light
		ToDark = 4, -- and to less
		Step = 0.004, -- the effect is only written when it moved this much
		SkyRay = 220, -- studs a ray looks for a roof
		-- five looks at the sky: straight up and four leaning ones
		Looks = { Vector3.new(0, 1, 0), Vector3.new(0.5, 0.87, 0), Vector3.new(-0.5, 0.87, 0), Vector3.new(0, 0.87, 0.5), Vector3.new(0, 0.87, -0.5) },
		NightLight = 0.25, -- how bright the open night is next to the open day (1)
	},
}

type Piece = { label: GuiObject, kind: string, part: string, at: number, size: number, alpha: number, wide: number, open: number, target: number }
type Sun = { key: string, high: number, pieces: { Piece }, seen: number, shown: number, size: number, alpha: number }

local LensFX = {}

local player = Players.LocalPlayer :: Player
local gui: ScreenGui? = nil
local suns: { Sun } = {}
local connection: RBXScriptConnection? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
rayParams.CollisionGroup = "SkyRay"
local quality = 2
local sinceTick = 0
local turn = 0
local eye: ColorCorrectionEffect? = nil
local openSky: { number } = {}
local used = 1 -- the light the eye is used to
local written = 0
local rays = 0
local frame = 0 -- frames drawn, for the ghosts' turns

local function ramp(range: { number }, value: number): number
	return math.clamp((value - range[1]) / (range[2] - range[1]), 0, 1)
end

-- high: 1 for the sun of the day, 0 for the low red one
local function sunColour(key: string, part: string, high: number): Color3
	local white = Color3.new(1, 1, 1)
	if key ~= "red" then return Theme.Sky.BlueDwarf[part]:Lerp(white, CFG.Whiten) end
	local low = Theme.Sky.RedGiant.Painted[if part == "Core" then "DuskHot" else "DuskGlow"]:Lerp(white, CFG.Low.whiten)
	return low:Lerp(Theme.Sky.RedGiant[part]:Lerp(white, CFG.Whiten), high)
end

-- The same turn from the red sun to the sun of the day as its face (SkySystem.CFG.RedGiant.High), in fiftieths.
local function height(key: string, direction: Vector3): number
	if key ~= "red" then return 1 end
	local t = ramp(Sky.CFG.RedGiant.High, direction.Y)
	return math.floor(t * t * (3 - 2 * t) * 50 + 0.5) / 50
end

local function makePiece(parent: Instance, kind: string, colour: Color3): GuiObject
	local label: GuiObject
	if CFG.Sheet ~= 0 then
		local image = Instance.new("ImageLabel")
		image.Image = "rbxassetid://" .. CFG.Sheet
		image.ImageColor3 = colour
		image.ImageRectSize = Vector2.new(CFG.CellPixels, CFG.CellPixels)
		image.ImageRectOffset = Vector2.new(CFG.Cell[kind][1], CFG.Cell[kind][2]) * CFG.CellPixels
		image.BackgroundTransparency = 1
		label = image
	else
		-- stand-in until the sheet is uploaded: a plain round frame (hard edged, so only for a first look)
		local frame = Instance.new("Frame")
		frame.BackgroundColor3 = colour
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
		label = frame
	end
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BorderSizePixel = 0
	label.Active = false
	label.Visible = false
	label.Parent = parent
	return label
end

local function build(level: number): ScreenGui
	local screen = Instance.new("ScreenGui")
	screen.Name = "LensFX"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = CFG.DisplayOrder
	screen.Enabled = false
	for key, look in CFG.Suns :: { [string]: { size: number, alpha: number } } do
		local pieces: { Piece } = {}
		local glow, core = sunColour(key, "Glow", 1), sunColour(key, "Core", 1)
		table.insert(pieces, { label = makePiece(screen, "glow", glow), kind = "glow", part = "Glow", at = 0, size = CFG.Glow.size, alpha = CFG.Glow.alpha, wide = 1, open = 1, target = 1 })
		table.insert(pieces, { label = makePiece(screen, "glow", core), kind = "glow", part = "Core", at = 0, size = CFG.Core.size, alpha = CFG.Core.alpha, wide = 1, open = 1, target = 1 })
		table.insert(pieces, { label = makePiece(screen, "streak", glow), kind = "streak", part = "Glow", at = 0, size = CFG.Streak.size, alpha = CFG.Streak.alpha, wide = CFG.Streak.thick, open = 1, target = 1 })
		for index = 1, math.min(CFG.Ghosts[level + 1] or 0, #CFG.GhostList) do
			local ghost = CFG.GhostList[index]
			table.insert(pieces, { label = makePiece(screen, ghost.kind, if ghost.kind == "glow" then core else glow), kind = ghost.kind, part = if ghost.kind == "glow" then "Core" else "Glow", at = ghost.at, size = ghost.size, alpha = ghost.alpha, wide = 1, open = 1, target = 1 })
		end
		table.insert(suns, { key = key, high = 1, pieces = pieces, seen = 0, shown = 0, size = look.size, alpha = look.alpha })
	end
	screen.Parent = player:WaitForChild("PlayerGui")
	return screen
end

local function setTransparency(label: GuiObject, transparency: number)
	if label:IsA("ImageLabel") then
		label.ImageTransparency = transparency
	else
		label.BackgroundTransparency = transparency
	end
end

local function hide(sun: Sun)
	for _, piece in sun.pieces do
		if piece.label.Visible then piece.label.Visible = false end
	end
end

-- How much of a sun the sky's own measure finds open (the same cut at the skyline the
-- discs get), or nil when it has none (off screen, or an older SkySystem).
local function sharedSight(key: string): number?
	local visibility: any = Sky.visibility
	return if visibility then visibility(key) else nil
end

-- One sight ray per tick: the suns in turn, then the looks at the sky for the eye.
local function look(camera: Camera, directions: { [string]: Vector3 })
	local character = player.Character
	-- your own body hides the suns when the camera is behind it; in first person (head faded out) the camera sits inside it
	local head = if character then character:FindFirstChild("Head") else nil
	local firstPerson = head ~= nil and head:IsA("BasePart") and head.LocalTransparencyModifier > 0.5
	rayParams.FilterDescendantsInstances = if character and firstPerson then { character } else {}
	local from = camera.CFrame.Position
	local flareTurns = if quality > 0 and CFG.Strength > 0 then #suns else 0
	local eyeTurns = if quality >= CFG.Eye.MinQuality then #CFG.Eye.Looks else 0
	if flareTurns + eyeTurns == 0 then return end
	turn = turn % (flareTurns + eyeTurns) + 1
	rays += 1
	if turn <= flareTurns then
		local sun = suns[turn]
		local direction = directions[sun.key]
		sun.seen = sharedSight(sun.key)
			or if direction and not workspace:Raycast(from, direction * CFG.SunRay, rayParams) then 1 else 0
	else
		local index = turn - flareTurns
		openSky[index] = if workspace:Raycast(from, CFG.Eye.Looks[index] * CFG.Eye.SkyRay, rayParams) then 0 else 1
	end
end

local function drawSun(sun: Sun, camera: Camera, direction: Vector3?, dt: number, dim: number)
	local target = 0
	local point: Vector3? = nil
	if direction then
		point = camera:WorldToViewportPoint(camera.CFrame.Position + direction * 1000)
		local facing = camera.CFrame.LookVector:Dot(direction)
		target = sun.seen * ramp(CFG.Horizon, direction.Y) * ramp(CFG.Facing, facing) * dim
	end
	sun.shown += math.clamp(target - sun.shown, -dt / CFG.Fade, dt / CFG.Fade)
	if sun.shown <= 0.01 or not point or point.Z <= 0 then
		hide(sun)
		return
	end
	local view = camera.ViewportSize
	local short = math.min(view.X, view.Y)
	local on = point :: Vector3
	local high = height(sun.key, direction :: Vector3)
	if high ~= sun.high then
		sun.high = high
		for _, piece in sun.pieces do
			local colour = sunColour(sun.key, piece.part, high)
			if piece.label:IsA("ImageLabel") then piece.label.ImageColor3 = colour else piece.label.BackgroundColor3 = colour end
		end
	end
	local calm = CFG.Low.alpha + (1 - CFG.Low.alpha) * high
	local at = Vector2.new(on.X, on.Y)
	local middle = view / 2
	local base = short * sun.size
	local G = CFG.GhostSight
	local from = camera.CFrame.Position
	for index, piece in sun.pieces do
		local spot = at + (middle - at) * piece.at
		if piece.at > 0 then
			-- is there sky behind this ghost, or a wall?
			if (frame + index) % G.Every == 0 then
				rays += 1
				local ray = camera:ViewportPointToRay(spot.X, spot.Y)
				piece.target = if workspace:Raycast(from, ray.Direction * G.Reach, rayParams) then 0 else 1
			end
			piece.open += math.clamp(piece.target - piece.open, -dt / G.Fade, dt / G.Fade)
		end
		local size = base * piece.size
		local label = piece.label
		label.Position = UDim2.fromOffset(spot.X, spot.Y)
		label.Size = UDim2.fromOffset(size, size * piece.wide)
		setTransparency(label, 1 - math.clamp(piece.alpha * (if piece.at == 0 then calm else 1) * sun.alpha * sun.shown * piece.open * CFG.Strength, 0, 1))
		if not label.Visible then label.Visible = true end
	end
end

-- The light around the camera, 0 to 1: how much open sky it has, times how bright that sky is now.
local function lightNow(directions: { [string]: Vector3 }): number
	local open = 0
	for index = 1, #CFG.Eye.Looks do
		open += openSky[index] or 1
	end
	open /= #CFG.Eye.Looks
	local red, blue = directions.red, directions.blue
	local day = math.max(if red then ramp(CFG.Horizon, red.Y) else 0, if blue then ramp(CFG.Horizon, blue.Y) * 0.6 else 0)
	local skyLight = CFG.Eye.NightLight + (1 - CFG.Eye.NightLight) * day
	return open * skyLight
end

local function adapt(dt: number, directions: { [string]: Vector3 })
	local effect = eye
	if not effect then return end
	local light = lightNow(directions)
	local time = if light > used then CFG.Eye.ToLight else CFG.Eye.ToDark
	used += (light - used) * math.min(1, dt / time)
	local wanted = math.clamp((light - used) * CFG.Eye.Gain, -CFG.Eye.Limit, CFG.Eye.Limit)
	if math.abs(wanted - written) < CFG.Eye.Step and not (wanted == 0 and written ~= 0) then return end
	if math.abs(wanted) < CFG.Eye.Step then wanted = 0 end
	written = wanted
	effect.Brightness = math.max(wanted, 0)
	local left = 1 + math.min(wanted, 0) * CFG.Eye.Dim
	effect.TintColor = Color3.new(left, left, left)
	effect.Enabled = wanted ~= 0
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local directions = Sky.directions() :: { [string]: Vector3 }
	sinceTick += dt
	if sinceTick >= CFG.Tick then
		sinceTick = 0
		look(camera, directions)
	end
	if quality >= CFG.Eye.MinQuality then adapt(dt, directions) end
	local screen = gui
	if not screen then return end
	local cover = Sky.cloudLook()
	local dim = 1 - CFG.CloudDim * math.clamp(cover or 0, 0, 1)
	if game:GetService("Players").LocalPlayer:GetAttribute("UnderSea") then dim = 0 end -- no sun under the continent
	local any = false
	frame += 1
	for _, sun in suns do
		sun.seen = sharedSight(sun.key) or sun.seen
		drawSun(sun, camera, directions[sun.key], dt, dim)
		if sun.shown > 0.01 then any = true end
	end
	if screen.Enabled ~= any then screen.Enabled = any end
end

local function tearDown()
	if gui then gui:Destroy() end
	gui = nil
	table.clear(suns)
	if eye then eye:Destroy() end
	eye = nil
	written = 0
end

local function setUp()
	if quality > 0 and CFG.Strength > 0 then gui = build(quality) end
	if quality >= CFG.Eye.MinQuality then
		local effect = Instance.new("ColorCorrectionEffect")
		effect.Name = CFG.Eye.Name
		effect.Enabled = false
		effect.Parent = Lighting
		eye = effect
	end
end

function LensFX.setQuality(level: number)
	local wanted = math.clamp(math.floor(level), 0, 3)
	if wanted == quality and (gui or eye or wanted == 0) then return end
	quality = wanted
	if not connection then return end
	tearDown()
	setUp()
end

function LensFX.start()
	if connection then return end
	local level = player:GetAttribute("Quality")
	if type(level) == "number" then quality = math.clamp(math.floor(level), 0, 3) end
	setUp()
	connection = RunService.PreRender:Connect(step)
end

function LensFX.stop()
	if connection then connection:Disconnect() end
	connection = nil
	tearDown()
end

function LensFX.stats(): { [string]: any }
	local shown = {}
	for _, sun in suns do
		shown[sun.key] = sun.shown
	end
	return { quality = quality, shown = shown, eye = written, used = used, rays = rays }
end

return LensFX

--!strict
-- Purpose: shows the great ash cloud of the Sunless Sea in the sky of every place on the map: painted here, in true direction, larger the nearer one comes, slowly creeping.
-- Dependencies: AshStain (the painter and its Config.Show), AshRoof (stain: what it hides), HorizonRing (where land stands before it), ElysiumTheme.AshRoof (stain, stainFoot, and both by night). Client only.
-- Public: start(parent, place), step(eye, quality, share), colours(day, air, dense), stop(), ready() -> whether there is a picture, stats().
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local AshStain = require(ReplicatedStorage:WaitForChild("AshStain")) :: any
local AshRoof = require(ReplicatedStorage:WaitForChild("AshRoof")) :: any
local HorizonRing = require(ReplicatedStorage:WaitForChild("HorizonRing")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local CFG = AshStain.Config
local SHOW = CFG.Show
local LOOK = Theme.AshRoof
local WIDE, HIGH = SHOW.Pixels[1], SHOW.Pixels[2]
local SPAN = CFG.U[2] - CFG.U[1]
local TALL = CFG.V[2] - CFG.V[1]
local HALF = WIDE / 2 -- of the picture, as it lies in the image
local SEA = math.floor(HIGH * -CFG.V[1] / TALL) -- its lowest rows: the water
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

type Look = { time: number, phase: number, lean: number, night: number, pale: number }
type Picture = { image: EditableImage, labels: { ImageLabel }, bands: { ImageLabel }, seen: number, look: Look? }
type Paint = { into: Picture, out: buffer, x: number, look: Look }

local View = {}
local folder: Folder? = nil
local parent: Instance? = nil
local parts: { BasePart } = {}
local places: { CFrame } = {}
local bands: { { part: BasePart, fades: { UIGradient } } } = {} -- its dirt on the far water
local pictures: { Picture } = {}
local gradients: { UIGradient } = {}
local front = 0 -- which picture is shown; 0 = none yet
local paint: Paint? = nil
local wait = 0
local middle = { x = 0, z = 0, r = 1 }
local up, stands = false, { at = Vector3.new(math.huge, 0, 0), from = Vector3.new(math.huge, 0, 0) }
local lastOnMap: Vector3? = nil
local looked = Vector3.new(math.huge, 0, 0) -- where land was last looked for
local sized = 0 -- width of a piece as last set
local lastSeen, lastTint, lastFoot = -1, WHITE, WHITE
local view = { fx = 1, fz = 0, scale = 1, away = 1, y = 0, half = 1, high = 1, bearing = 0, night = 0, pale = 0 } -- how it stands now, for what it hides

local function smooth(a: number, b: number, v: number): number
	local t = math.clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function newPicture(): Picture?
	local ok, image = pcall(function()
		return assert(AssetService:CreateEditableImage({ Size = Vector2.new(HALF, HIGH * 2) }), "no EditableImage")
	end)
	if not ok then
		warn("[AshStain] EditableImage unavailable, no ash cloud from afar: " .. tostring(image))
		return nil
	end
	return { image = image, labels = {}, bands = {}, seen = 0 }
end

-- One flat piece with both pictures on it; rows = the part of the picture it shows.
local function piece(f: Folder, name: string, i: number, from: number, rows: number, list: string): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Transparency = true, false, false, false, false, 1
	local wide = WIDE / SHOW.Panels
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.MaxDistance = Enum.NormalId.Front, 0, SHOW.See
	gui.SizingMode, gui.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(wide, rows)
	gui.Parent = p
	local x = (i - 1) * wide
	for k, picture in pictures do
		local label = Instance.new("ImageLabel")
		label.BackgroundTransparency, label.ImageTransparency, label.Size, label.ZIndex = 1, 1, UDim2.fromScale(1, 1), k
		label.ImageContent = Content.fromObject(picture.image)
		label.ImageRectOffset, label.ImageRectSize = Vector2.new(x % HALF, x // HALF * HIGH + from), Vector2.new(wide, rows)
		label.Parent = gui
		table.insert((picture :: any)[list], label)
	end
	p.Parent = f
	return p
end

local function build(f: Folder)
	for i = 1, SHOW.Panels do
		local p = piece(f, "AshStain", i, 0, HIGH, "labels")
		local band = { part = piece(f, "AshStainSea", i, HIGH - SEA, SEA, "bands"), fades = {} }
		for _, label in band.part:FindFirstChildOfClass("SurfaceGui"):GetChildren() do
			local fade = Instance.new("UIGradient") -- sideways, so that neighbours meet without a seam
			fade.Parent = label
			table.insert(band.fades, fade)
		end
		bands[i] = band
		for _, label in p:FindFirstChildOfClass("SurfaceGui"):GetChildren() do
			local gradient = Instance.new("UIGradient")
			gradient.Rotation = 90
			gradient.Parent = label
			table.insert(gradients, gradient)
		end
		parts[i], places[i] = p, CFrame.identity
	end
end

-- Is the picture that shows still right for this direction and this hour?
local function stale(look: Look?): boolean
	if not look then return true end
	local turned = (view.bearing - look.phase / SHOW.Phase + math.pi) % (2 * math.pi) - math.pi
	return math.abs(turned) > SHOW.Turn or math.abs(view.night - look.night) > SHOW.Dusk or math.abs(view.pale - look.pale) > SHOW.Pale[2]
end

-- A few columns a frame. The next picture is painted while the last one shows.
local function work(dt: number, quality: number)
	local now = paint
	if not now then
		wait -= dt
		local last = pictures[front]
		if last and (last.seen < 1 or pictures[3 - front].seen > 0) then return end -- still changing
		local every = SHOW.Every[quality + 1]
		if not last or (wait <= 0 and every > 0) or stale(last.look) then
			paint = { into = pictures[front % 2 + 1], out = buffer.create(WIDE * HIGH * 4), x = 0, look = { time = workspace:GetServerTimeNow() % SHOW.Day, phase = view.bearing * SHOW.Phase, lean = math.cos(view.bearing), night = view.night, pale = view.pale } }
		end
		return
	end
	local till = os.clock() + (if front == 0 then SHOW.First else SHOW.Budget)
	repeat
		AshStain.column(now.out, WIDE, HIGH, now.x, now.look)
		now.x += 1
	until now.x >= WIDE or os.clock() > till
	if now.x < WIDE then return end
	now.into.image:WritePixelsBuffer(Vector2.zero, Vector2.new(HALF, HIGH * 2), now.out)
	now.into.look = now.look
	paint, wait = nil, SHOW.Every[quality + 1]
	front = front % 2 + 1
end

-- Where the cloud would be seen from: the towns behind the gates lie off the map, so there it stands as from the gate.
local function spot(eye: Vector3): Vector3
	local M = SHOW.Map
	if math.abs(eye.X) < M and math.abs(eye.Z) < M then
		lastOnMap = eye
		return eye
	end
	local last = lastOnMap
	return if last then Vector3.new(last.X, eye.Y, last.Z) else eye
end

-- Which way the cloud lies, also before there is a picture of it.
local function aim(eye: Vector3): (Vector3, number, number)
	local from = spot(eye)
	local dx, dz = middle.x - from.X, middle.z - from.Z
	view.bearing = math.atan2(dz, dx)
	view.pale = SHOW.Pale[1] * smooth(SHOW.Haze[1], SHOW.Haze[2], math.sqrt(dx * dx + dz * dz))
	return from, dx, dz
end

-- Its dirt lies on the water only where water reaches the horizon.
local function open(i: number): number -- at the seam after piece i
	local sum = 0
	for k = -1, 1 do
		local side = (CFG.U[1] + (i + k * 0.35) * SPAN / SHOW.Panels) * view.half / view.away
		if not HorizonRing.blocked(Vector3.new(view.fx - view.fz * side, SHOW.Band.Above, view.fz + view.fx * side)) then
			sum += 1 / 3
		end
	end
	return sum
end

-- One flat picture standing at the circle's middle, drawn SHOW.Reach studs away at the size it has from here.
local function stand(eye: Vector3)
	local from, dx, dz = aim(eye)
	stands.at, stands.from = eye, from
	local far = math.max(math.sqrt(dx * dx + dz * dz), 1)
	local away = math.max(far, SHOW.Nearest)
	local fx, fz = dx / far, dz / far
	local grow = 1 + SHOW.Grow[3] * smooth(SHOW.Grow[1], SHOW.Grow[2], away)
	local scale = SHOW.Reach / away
	local half, high = middle.r * grow, middle.r / CFG.Aspect * grow
	view.fx, view.fz, view.half, view.high, view.away, view.y = fx, fz, half, high, away, eye.Y
	local wide = half * SPAN / SHOW.Panels * scale
	local size = Vector3.new(wide, high * TALL * scale, 0.2)
	local resize = math.abs(wide - sized) > 0.25 -- studs
	if resize then sized = wide end
	local out = Vector3.new(-fx, 0, -fz)
	local y = eye.Y + (high * (CFG.V[2] + CFG.V[1]) / 2 - eye.Y) * scale
	local near = SHOW.Band.Reach / SHOW.Reach
	local low = -CFG.V[1] * high * scale * near
	local again = (eye - looked).Magnitude > SHOW.Band.Step
	if again then
		looked = eye
		local last = open(0)
		for i, band in bands do
			local next = open(i)
			for _, fade in band.fades do
				fade.Transparency = NumberSequence.new(1 - last, 1 - next)
			end
			last = next
		end
	end
	for i, p in parts do
		local side = (CFG.U[1] * half + (i - 0.5) * half * SPAN / SHOW.Panels) * scale
		places[i] = CFrame.lookAlong(Vector3.new(eye.X + fx * SHOW.Reach - fz * side, y, eye.Z + fz * SHOW.Reach + fx * side), out)
		local band = bands[i]
		band.part.CFrame = CFrame.lookAlong(Vector3.new(eye.X + (fx * SHOW.Reach - fz * side) * near, eye.Y * (1 - scale * near) - low / 2, eye.Z + (fz * SHOW.Reach + fx * side) * near), out)
		if resize then
			p.Size = size
			band.part.Size = Vector3.new(wide * near, low, 0.2)
		end
	end
	workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Does the cloud stand before this piece of sky? Suns, moon and stars ask through AshRoof.behindWall.
local function hides(_: Vector3, direction: Vector3): boolean
	local ahead = direction.X * view.fx + direction.Z * view.fz
	if ahead < 0.05 then return false end
	local side = direction.Z * view.fx - direction.X * view.fz
	return AshStain.covers(side / ahead * view.away / view.half, (view.y + direction.Y / ahead * view.away) / view.high, pictures[front].look)
end

local function setUp(on: boolean)
	if up == on or not folder then return end
	up = on
	folder.Parent = if on then parent else nil
	AshRoof.stain = if on then hides else nil
	stands.at = Vector3.new(math.huge, 0, 0)
	lastSeen = -1
end

-- place = { x, z, r }: the circle it stands over.
function View.start(into: Instance, place: { x: number, z: number, r: number })
	if folder then return end
	local one, two = newPicture(), newPicture()
	if not one or not two then return end
	pictures, parent, middle = { one, two }, into, place
	front, wait, paint = 0, 0, nil
	local f = Instance.new("Folder")
	f.Name = "AshStain"
	build(f)
	folder, up = f, false
end

-- Once a frame. share = how much of it may show here (0 under the roof itself and below the ground).
function View.step(dt: number, eye: Vector3, quality: number, share: number)
	if not folder then return end
	local on = share > 0.01 and Lighting:GetAttribute(SHOW.Switch) ~= false
	if on then
		if front == 0 then aim(eye) end
		work(dt, quality)
	end
	setUp(on and front > 0)
	if not up then return end
	local old = pictures[3 - front]
	local new = pictures[front]
	-- first the new one comes, then the old one goes: where both are, nothing ever thins
	local pace = dt / SHOW.Fade
	if new.seen < 1 then
		new.seen = math.min(new.seen + pace, 1)
		lastSeen = -1
	elseif old.seen > 0 then
		old.seen = math.max(old.seen - pace, 0)
		lastSeen = -1
	end
	if math.abs(lastSeen - share) > 0.004 then
		lastSeen = share
		for _, picture in pictures do
			for _, label in picture.labels do
				label.ImageTransparency = 1 - share * smooth(0, 1, picture.seen)
			end
			for _, label in picture.bands do
				label.ImageTransparency = 1 - share * smooth(0, 1, picture.seen) * SHOW.Band.Seen
			end
		end
	end
	if (eye - stands.at).Magnitude > SHOW.Step then
		stand(eye)
	end
end

local function near(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.01
end

-- day = how bright the day is, air = the haze's colour, both ten times a second from AshRoofView.
function View.colours(day: number, air: Color3)
	view.night = 1 - smooth(SHOW.Night[1], SHOW.Night[2], day)
	if not up then return end
	local H = SHOW.Haze
	local veil = H[3] + (H[4] - H[3]) * smooth(H[1], H[2], view.away)
	local light = BLACK:Lerp(LOOK.stain, day)
	local tint = light:Lerp(LOOK.stainNight, view.night):Lerp(air, veil)
	local foot = light:Lerp(LOOK.stainNightFoot, view.night):Lerp(air, math.min(veil * SHOW.Mist, 1))
	if near(tint, lastTint) and near(foot, lastFoot) then return end
	lastTint, lastFoot = tint, foot
	local colours = ColorSequence.new({ ColorSequenceKeypoint.new(0, tint), ColorSequenceKeypoint.new(SHOW.Foot[1], tint), ColorSequenceKeypoint.new(SHOW.Foot[2], foot), ColorSequenceKeypoint.new(1, foot) })
	for _, g in gradients do
		g.Color = colours
	end
	for _, picture in pictures do
		for _, label in picture.bands do label.ImageColor3 = foot end
	end
end

function View.ready(): boolean
	return front > 0
end

function View.stop()
	if not folder then return end
	setUp(false)
	folder:Destroy()
	for _, picture in pictures do
		for _, list in { picture.labels, picture.bands } do
			for _, label in list do label:Destroy() end
		end
		picture.image:Destroy()
	end
	for _, list in { parts, places, pictures, gradients, bands } :: { { any } } do table.clear(list) end
	folder, parent, paint, lastOnMap, front, sized = nil, nil, nil, nil, 0, 0
	lastTint, lastFoot, looked = WHITE, WHITE, Vector3.new(math.huge, 0, 0)
end

function View.stats(): { [string]: any }
	return { up = up, front = front, painting = paint ~= nil, parts = #parts, away = view.away }
end

return View

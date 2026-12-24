--!strict
-- Purpose: the moving clouds. Flat painted cloud cards that stay round the camera and drift with the wind, in place of the engine's cloud layer.
-- Dependencies: ElysiumTheme (Theme.Sky.CloudCards images), CloudShapes (how solid each image is), WindField (drift), QualityService (how many cards), SkySystem (Sky.cloudLook: cover, colour, veil; Sky.moonlight).
-- Public: CloudCards.start(Sky), CloudCards.stop(), CloudCards.cover(origin, direction),
--   CloudCards.near(origin, direction, angle) (the cards that may cover a sky disc, for SkyDisc), CloudCards.CFG.
-- Put this ModuleScript in ReplicatedStorage, named "CloudCards". Client only; WorldClient starts it after SkySystem.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local WindField = require(ReplicatedStorage:WaitForChild("WindField")) :: any
local CloudShapes = require(ReplicatedStorage:WaitForChild("CloudShapes")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

type Layer = {
	Count: number, -- formations in this layer at full cover and quality
	Height: number, -- studs above the camera
	Near: number, -- cards closer than this (flat distance) are faded out: a flat card seen from below gives itself away
	Far: number, -- half the side of the square the cards wrap in
	Width: { number }, -- card width in studs, smallest and largest
	Speed: number, -- share of the wind this layer moves with
	Opacity: number, -- below 1 the painted sky shows through, so a card sits in the sky and not on it
}

local CFG = {
	FolderName = "ClientClouds",
	StepName = "ElysiumCloudCards",
	Aspect = 0.5, -- card height / width, the shape of the painted images
	Canvas = Vector2.new(512, 256), -- pixels of the card's gui; the image is scaled to it
	Layers = {
		{ Count = 5, Height = 430, Near = 620, Far = 1500, Width = { 620, 900 }, Speed = 1, Opacity = 0.72 },
		{ Count = 7, Height = 560, Near = 900, Far = 2300, Width = { 900, 1400 }, Speed = 0.6, Opacity = 0.55 },
	} :: { Layer },
	Spread = { 0.25, 0.75 }, -- where in its own square of the layer a card may start: keeps the cards apart
	-- a cloud is a formation: one large card with smaller ones set beside, above and below it, so it reads as layers of cloud
	Formation = {
		Followers = { 2, 3 }, -- smaller cards per formation, fewest and most
		Size = { 0.32, 0.56 }, -- follower width as a share of the large card's
		Aside = { 0.28, 0.55 }, -- flat distance from the large card's middle, as a share of its width
		Lift = { -0.11, 0.13 }, -- height above the large card's middle, as a share of its width
		Opacity = { 0.62, 0.92 }, -- follower opacity as a share of the layer's: the fainter ones read as further off
		MinQuality = 1, -- below this level a formation is its large card alone
	},
	Fade = 0.22, -- share of a layer's reach over which a card fades in and out at its edges
	Drift = 3.2, -- studs a card moves per stud of wind: clouds ride faster air than the grass
	MinDrift = 4, -- studs per second the clouds keep in a dead calm, so the sky never stands still
	-- share of the cards shown: Base + PerCover * the weather's cloud cover (0..1), at most 1
	Share = { Base = 0.5, PerCover = 0.9 },
	QualityShare = { [0] = 0.4, [1] = 0.6, [2] = 0.8, [3] = 1 }, -- level 0 still has moving clouds
	FadeSpeed = 0.5, -- per second: how fast a card appears or leaves when the weather changes
	ColourSpeed = 0.4, -- per second: how fast the cards take a new sky's cloud colour
	VeilHide = 1, -- how far the sky-change veil hides the cards (they change colour under it)
	-- moonlight: clouds near the moon grow paler, and each shows a thin lit edge on the side that faces it
	Moon = {
		Reach = { 52, 10 }, -- degrees from the moon: where its light on a card begins, and where it is full
		Pale = 0.3, -- how far a card goes over to the moon's colour under a full moon beside it
		Edge = 0.012, -- how far the lit copy behind a card looks out, as a share of the card's width
		EdgeAlpha = 0.6, -- opacity of that copy as a share of the card's own
		MinQuality = 1, -- below this level the cards only grow paler
	},
	MaxDistance = 6000, -- studs a card's gui is drawn from
	-- cards fainter than this hide nothing: SkySystem asks where the suns, moon and stars are covered
	MinAlpha = 0.02,
}

local CloudCards = { CFG = CFG }

type Shape = { w: number, h: number, map: buffer } -- how solid the painted cloud is, 0..255 a point

type Card = {
	part: Part,
	image: ImageLabel,
	lit: ImageLabel, -- the same picture behind it, moved towards the moon
	shape: Shape,
	layer: Layer,
	x: number, -- offset from the camera, studs
	z: number,
	lift: number, -- studs above the layer's height
	opacity: number, -- share of the layer's opacity
	minQuality: number, -- quality level from which the card is shown
	order: number, -- 0..1: formations with a low order are the first shown
	shown: number, -- 0..1 eased visibility
}

local cards: { Card } = {}
local parts: { BasePart } = {}
local frames: { CFrame } = {}
local folder: Folder? = nil
local qualityConn: RBXScriptConnection? = nil
local started = false
local sky: any = nil
local quality = 3
local colour: Color3? = nil

local shapes: { Shape } = {}
local function shapeOf(i: number): Shape
	local shape = shapes[i]
	if not shape then
		local text: string = CloudShapes.Maps[i]
		local map = buffer.create(#text)
		for k = 1, #text do
			buffer.writeu8(map, k - 1, (string.byte(text, k) - CloudShapes.First) * 255 // (CloudShapes.Levels - 1))
		end
		shape = { w = CloudShapes.W, h = CloudShapes.H, map = map }
		shapes[i] = shape
	end
	return shape
end

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function makeCard(layer: Layer, images: { string }, which: number, parent: Instance, width: number, x: number, z: number): Card
	local part = Instance.new("Part")
	part.Name = "CloudCard"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(width, width * CFG.Aspect, 0.05)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = CFG.Canvas
	gui.LightInfluence = 0 -- the sky's colour lights the card, not the ground's lamps
	gui.MaxDistance = CFG.MaxDistance
	gui.Parent = part
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Image = images[which]
	label.ImageTransparency = 1
	label.ZIndex = 2
	label.Parent = gui
	local lit = label:Clone()
	lit.ZIndex = 1
	lit.ImageColor3 = Theme.Sky.Moon.Glow
	lit.Visible = false
	lit.Parent = gui
	part.Parent = parent
	return {
		part = part,
		image = label,
		lit = lit,
		shape = shapeOf(which),
		layer = layer,
		x = x,
		z = z,
		lift = 0,
		opacity = 1,
		minQuality = 0,
		order = 0,
		shown = 0,
	}
end

local function build()
	local images = Theme.Sky.CloudCards and Theme.Sky.CloudCards.Images or {}
	if #images == 0 then return end
	local f = Instance.new("Folder")
	f.Name = CFG.FolderName
	f.Parent = workspace
	folder = f
	local rng = Random.new(7)
	local n = 0
	for _, layer in ipairs(CFG.Layers) do
		-- one card per square of a grid over the layer: a layer moves as a whole, so cards that start apart stay apart
		local side = math.ceil(math.sqrt(layer.Count))
		local cell = 2 * layer.Far / side
		local squares = table.create(side * side)
		for k = 1, side * side do squares[k] = k - 1 end
		rng:Shuffle(squares)
		for i = 1, layer.Count do
			n += 1
			local col, row = squares[i] % side, squares[i] // side
			local x = -layer.Far + (col + rng:NextNumber(CFG.Spread[1], CFG.Spread[2])) * cell
			local z = -layer.Far + (row + rng:NextNumber(CFG.Spread[1], CFG.Spread[2])) * cell
			local width = rng:NextNumber(layer.Width[1], layer.Width[2])
			local lead = makeCard(layer, images, (n - 1) % #images + 1, f, width, x, z)
			lead.order = rng:NextNumber()
			table.insert(cards, lead)
			table.insert(parts, lead.part)
			local form = CFG.Formation
			for k = 1, rng:NextInteger(form.Followers[1], form.Followers[2]) do
				local angle = rng:NextNumber(0, 2 * math.pi)
				local aside = rng:NextNumber(form.Aside[1], form.Aside[2]) * width
				local card = makeCard(
					layer,
					images,
					(n + k - 1) % #images + 1,
					f,
					width * rng:NextNumber(form.Size[1], form.Size[2]),
					x + math.cos(angle) * aside,
					z + math.sin(angle) * aside
				)
				card.lift = rng:NextNumber(form.Lift[1], form.Lift[2]) * width
				card.opacity = rng:NextNumber(form.Opacity[1], form.Opacity[2])
				card.minQuality = form.MinQuality
				card.order = lead.order
				table.insert(cards, card)
				table.insert(parts, card.part)
			end
		end
	end
	task.spawn(function()
		-- a card whose image is not in yet would show as nothing, then pop in
		local list = {}
		for _, card in ipairs(cards) do table.insert(list, card.image) end
		pcall(function() ContentProvider:PreloadAsync(list) end)
	end)
end

local function wrap(v: number, half: number): number
	return (v + half) % (2 * half) - half
end

-- Moonlight on one card; `at` = the card from the camera, `alpha` = its own opacity.
local function moonlight(card: Card, frame: CFrame, at: Vector3, alpha: number, moon: Vector3, light: number)
	local M = CFG.Moon
	local near = 0
	if light > 0.01 and alpha > CFG.MinAlpha then
		near = light * smooth(-M.Reach[1], -M.Reach[2], -math.deg(math.acos(math.clamp(at.Unit:Dot(moon), -1, 1))))
	end
	if colour then card.image.ImageColor3 = colour:Lerp(Theme.Sky.Moon.Glow, M.Pale * near) end
	local on = near > 0.02 and quality >= M.MinQuality
	if card.lit.Visible ~= on then card.lit.Visible = on end
	if not on then return end
	-- the way to the moon along the card; its front has the part's right on the camera's left
	local to = moon * at.Magnitude - at
	local x, y = -to:Dot(frame.RightVector), to:Dot(frame.UpVector)
	local long = math.max(math.sqrt(x * x + y * y), 1e-3)
	card.lit.Position = UDim2.fromScale(x / long * M.Edge, -y / long * M.Edge / CFG.Aspect)
	card.lit.ImageTransparency = 1 - alpha * M.EdgeAlpha * near
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam or #cards == 0 then return end
	local cover, skyColour, veil = sky.cloudLook()
	if skyColour then
		colour = (colour or skyColour):Lerp(skyColour, math.min(1, dt * CFG.ColourSpeed))
	end
	local dirX, dirZ = WindField.direction()
	local speed = math.max(WindField.mean() * CFG.Drift, CFG.MinDrift)
	local share = math.min(1, CFG.Share.Base + CFG.Share.PerCover * cover) * (CFG.QualityShare[quality] or 1)
	local hide = 1 - veil * CFG.VeilHide
	local origin = cam.CFrame.Position
	local moon, light = sky.moonlight()
	for i, card in ipairs(cards) do
		local layer = card.layer
		card.x = wrap(card.x + dirX * speed * layer.Speed * dt, layer.Far)
		card.z = wrap(card.z + dirZ * speed * layer.Speed * dt, layer.Far)
		local want = (card.order <= share and quality >= card.minQuality) and 1 or 0
		card.shown += (want - card.shown) * math.min(1, dt * CFG.FadeSpeed)
		local flat = math.sqrt(card.x * card.x + card.z * card.z)
		local band = (layer.Far - layer.Near) * CFG.Fade
		local edge = smooth(layer.Near, layer.Near + band, flat) * (1 - smooth(layer.Far - band, layer.Far, flat))
		local alpha = layer.Opacity * card.opacity * card.shown * edge * hide
		card.image.ImageTransparency = 1 - alpha
		local at = Vector3.new(card.x, layer.Height + card.lift, card.z)
		local pos = origin + at
		-- upright and turned to the camera, so the flat side is never seen edge-on
		frames[i] = CFrame.lookAt(pos, Vector3.new(origin.X, pos.Y, origin.Z))
		moonlight(card, frames[i], at, alpha, moon, light)
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- How much of the sky in this direction the cards cover, 0..1 (several cards stack).
function CloudCards.cover(origin: Vector3, direction: Vector3): number
	local clear = 1
	for i, card in ipairs(cards) do
		local alpha = 1 - card.image.ImageTransparency
		local frame = frames[i]
		if frame and alpha > CFG.MinAlpha then
			local normal = frame.LookVector -- the card faces the camera
			local into = direction:Dot(normal)
			if into < -1e-4 then
				local rel = frame.Position - origin
				local along = rel:Dot(normal) / into
				if along > 0 then
					local hit = direction * along - rel
					local size = card.part.Size
					local shape = card.shape
					-- the front of a card, as the camera sees it, has the part's right on the left
					local u = math.floor((0.5 - hit:Dot(frame.RightVector) / size.X) * shape.w)
					local v = math.floor((0.5 - hit:Dot(frame.UpVector) / size.Y) * shape.h)
					if u >= 0 and v >= 0 and u < shape.w and v < shape.h then
						clear *= 1 - alpha * buffer.readu8(shape.map, v * shape.w + u) / 255
					end
				end
			end
		end
	end
	return 1 - clear
end

export type Near = { at: Vector3, right: Vector3, up: Vector3, away: Vector3, width: number, height: number, alpha: number, shape: Shape }

-- The cards that touch a circle of the sky (angle in radians, from its middle), as SkyDisc wants them.
function CloudCards.near(origin: Vector3, direction: Vector3, angle: number): { Near }
	local out: { Near } = {}
	for i, card in ipairs(cards) do
		local alpha = 1 - card.image.ImageTransparency
		local frame = frames[i]
		if frame and alpha > CFG.MinAlpha then
			local rel = frame.Position - origin
			local size = card.part.Size
			local reach = math.atan(math.sqrt(size.X * size.X + size.Y * size.Y) / 2 / rel.Magnitude) + angle
			if rel.Unit:Dot(direction) > math.cos(math.min(reach, math.pi)) then
				table.insert(out, {
					at = rel, right = -frame.RightVector, up = frame.UpVector, away = -frame.LookVector,
					width = size.X, height = size.Y, alpha = alpha, shape = card.shape,
				})
			end
		end
	end
	return out
end

function CloudCards.start(skySystem: any)
	if started then return end
	started = true
	sky = skySystem
	quality = QualityService.GetLevel()
	qualityConn = QualityService.OnChanged(function(level: number)
		quality = level
	end)
	build()
	if sky.setCloudCover then sky.setCloudCover(CloudCards.cover, CloudCards.near) end
	RunService:BindToRenderStep(CFG.StepName, Enum.RenderPriority.Camera.Value + 3, step)
end

function CloudCards.stop()
	if not started then return end
	started = false
	RunService:UnbindFromRenderStep(CFG.StepName)
	if sky and sky.setCloudCover then sky.setCloudCover(nil, nil) end
	if qualityConn then qualityConn:Disconnect() end
	qualityConn = nil
	if folder then folder:Destroy() end
	folder = nil
	table.clear(cards)
	table.clear(parts)
	table.clear(frames)
	colour = nil
end

return CloudCards

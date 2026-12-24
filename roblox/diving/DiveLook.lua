--!strict
-- Purpose: what the eye sees and the ear hears below the surface: fog that closes, colour that goes, light from above, motes, muffled sound.
-- Dependencies: DiveConfig, DiveRules (band), ElysiumTheme.Dive, QualityService, Sea. Client only. Takes the sky's Atmosphere away while the eye is under, because plain fog can close and air cannot.
-- Public: start(), step(dt, under, depth, now), light() -> 0..1 share of daylight at the eye.

local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Rules = require(here:WaitForChild("DiveRules")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local LOOK, BANDS = Config.Look, Config.Bands

local Look = {}
local WALL = { Sides = 24, Radius = 1000, Up = 60, Down = 700 }
local SHAFT = { Length = 90, Width = 20, Spread = 60, Again = 9 }

local shown = 0 -- 0 air, 1 water
local light = 1
local air: Atmosphere?
local kept: { fogEnd: number, fogStart: number, fogColor: Color3 }?
local colour: ColorCorrectionEffect?
local muffle: EqualizerSoundEffect?
local wall: MeshPart?
local motes: ParticleEmitter?
local eyes: PointLight? -- so faint that it only gives shapes back
local nest: Part? -- an unseen part at the eye that carries motes and shafts
local shafts: { { beam: Beam, a: Attachment, b: Attachment, x: number, z: number, at: number } } = {}

-- A drum around the eye, closed below: beyond the fog the sky must not show.
local function drum(): MeshPart?
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil
	end
	local rim: { { number } } = {}
	for i = 1, WALL.Sides do
		local a = i / WALL.Sides * math.pi * 2
		local x, z = math.cos(a) * WALL.Radius, math.sin(a) * WALL.Radius
		rim[i] = { mesh:AddVertex(Vector3.new(x, WALL.Up, z)), mesh:AddVertex(Vector3.new(x, -WALL.Down, z)) }
	end
	local middle = mesh:AddVertex(Vector3.new(0, -WALL.Down, 0))
	for i = 1, WALL.Sides do
		local a, b = rim[i], rim[i % WALL.Sides + 1]
		mesh:AddTriangle(a[1], b[1], a[2])
		mesh:AddTriangle(b[1], b[2], a[2])
		mesh:AddTriangle(a[2], b[2], middle)
	end
	local ok, made = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not ok then
		warn("DiveLook: no wall:", made)
		return nil
	end
	local part = made :: MeshPart
	part.Name, part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = "DiveWall", true, false, false, false, false
	part.DoubleSided, part.Material = true, Enum.Material.SmoothPlastic
	return part
end

local function dive()
	local found = Lighting:FindFirstChildOfClass("Atmosphere")
	if found then
		air = found
		found.Parent = nil
	end
	kept = { fogEnd = Lighting.FogEnd, fogStart = Lighting.FogStart, fogColor = Lighting.FogColor }
	if wall then
		wall.Parent = workspace
	end
	if nest then
		nest.Parent = workspace
	end
	if motes then
		motes.Rate = LOOK.Motes[Quality.GetLevel()]
	end
end

local function surface()
	if air then
		air.Parent = Lighting
		air = nil
	end
	if kept then
		Lighting.FogEnd, Lighting.FogStart, Lighting.FogColor = kept.fogEnd, kept.fogStart, kept.fogColor
		kept = nil
	end
	if wall then
		wall.Parent = nil
	end
	if nest then
		nest.Parent = nil
	end
end

local function mix(depth: number, key: string): Color3
	local i, share = Rules.band(depth)
	local a, b = Theme.Dive.Bands[i], Theme.Dive.Bands[math.min(i + 1, #BANDS)]
	return a[key]:Lerp(b[key], share)
end

local function number(depth: number, key: string): number
	local i, share = Rules.band(depth)
	local a, b = BANDS[i], BANDS[math.min(i + 1, #BANDS)]
	return a[key] + (b[key] - a[key]) * share
end

local function stepShafts(eye: Vector3, now: number, day: number, tone: Color3)
	for i, s in shafts do
		if now > s.at or (Vector3.new(s.x, eye.Y, s.z) - eye).Magnitude > SHAFT.Spread * 1.6 then
			local a, r = math.random() * math.pi * 2, 14 + math.random() * SHAFT.Spread
			s.x, s.z, s.at = eye.X + math.cos(a) * r, eye.Z + math.sin(a) * r, now + SHAFT.Again * (0.6 + math.random() * 0.8)
		end
		local top = Sea.height(s.x, s.z, now)
		s.a.WorldPosition = Vector3.new(s.x, top, s.z)
		s.b.WorldPosition = Vector3.new(s.x + 16, top - SHAFT.Length, s.z + 9)
		local life = math.clamp((s.at - now) / 2, 0, 1) * (0.6 + 0.4 * math.sin(now * 1.3 + i * 2))
		s.beam.Color = ColorSequence.new(tone)
		s.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - 0.15 * life * day), NumberSequenceKeypoint.new(1, 1) })
	end
end

function Look.light(): number
	return light
end

function Look.step(dt: number, under: boolean, depth: number, now: number)
	local before = shown
	shown = math.clamp(shown + (if under then dt else -dt) / LOOK.Fade, 0, 1)
	if under and not kept then
		dive()
	elseif not under and kept then
		surface() -- the eye is out: the sky at once, the colour fades
	end
	if colour then
		colour.Enabled = shown > 0
	end
	if shown == 0 then
		if before > 0 and muffle then
			muffle.Enabled = false
		end
		return
	end
	local hour = Lighting.ClockTime
	local sun = math.clamp(math.min(hour - 5.5, 18.5 - hour) / 1.5, 0.12, 1)
	light = number(depth, "light") * sun
	if colour then
		local k = shown
		colour.TintColor = Color3.new(1, 1, 1):Lerp(mix(depth, "tint"), k)
		colour.Saturation = 0.04 * k
		-- darkest in the middle waters: at the bottom the picture is dark already, and any more would leave nothing to see
		local left = number(depth, "light")
		colour.Brightness = -0.2 * (1 - left) * left * k
		colour.Contrast = 0.08 * math.min(1, left * 2) * k
	end
	if muffle then
		muffle.Enabled = true
		muffle.HighGain, muffle.MidGain, muffle.LowGain = -34 * shown, -12 * shown, 3 * shown
	end
	if not under then
		return
	end
	local eye = workspace.CurrentCamera.CFrame.Position
	local own = Theme.Dive.Region[Sea.region(eye.X, eye.Z)]
	local fog = mix(depth, "fog")
	if own then
		fog = fog:Lerp(own, 0.3 * number(depth, "light"))
	end
	fog = Color3.new(0, 0, 0):Lerp(fog, 1 - 0.75 * (1 - sun) * number(depth, "light")) -- night takes nothing from water the day never reached
	local sight = number(depth, "sight") * (0.7 + 0.3 * sun)
	Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = fog, sight * number(depth, "clear"), sight
	if wall then
		wall.Color = fog
		wall.CFrame = CFrame.new(eye.X, eye.Y + math.min(0, depth - WALL.Up + 6), eye.Z)
	end
	if nest then
		nest.CFrame = CFrame.new(eye)
		if eyes then
			eyes.Brightness = number(depth, "eyes") + LOOK.EyesNight * (1 - sun)
		end
		stepShafts(eye, now, light, mix(depth, "shaft"))
	end
end

local function build(level: number)
	for _, s in shafts do
		s.beam:Destroy()
		s.a:Destroy()
		s.b:Destroy()
	end
	table.clear(shafts)
	if not nest then
		return
	end
	for i = 1, LOOK.Shafts[level] do
		local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		a.Parent, b.Parent = nest, nest
		beam.Attachment0, beam.Attachment1, beam.FaceCamera = a, b, true
		beam.Width0, beam.Width1, beam.LightEmission, beam.LightInfluence, beam.Segments = SHAFT.Width * 0.4, SHAFT.Width * (1 + i % 3 * 0.5), 0.6, 0, 1
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = nest
		shafts[i] = { beam = beam, a = a, b = b, x = 0, z = 0, at = 0 }
	end
	if motes then
		motes.Rate = LOOK.Motes[level]
	end
end

function Look.start()
	local c = Instance.new("ColorCorrectionEffect")
	c.Name, c.Enabled, c.Parent = "DiveColour", false, Lighting
	colour = c
	local e = Instance.new("EqualizerSoundEffect")
	e.Name, e.Enabled, e.Parent = "DiveMuffle", false, SoundService
	muffle = e
	local n = Instance.new("Part")
	n.Name, n.Anchored, n.CanCollide, n.CanTouch, n.CanQuery, n.Transparency = "DiveEye", true, false, false, false, 1
	n.Size = Vector3.new(70, 40, 70)
	nest = n
	local p = Instance.new("ParticleEmitter")
	p.Color, p.LightEmission, p.LightInfluence = ColorSequence.new(Theme.Dive.Mote), 0.2, 0.6
	p.Size = NumberSequence.new(0.09, 0.05)
	p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 1) })
	p.Lifetime, p.Speed, p.SpreadAngle = NumberRange.new(5, 9), NumberRange.new(0.2, 0.8), Vector2.new(180, 180)
	p.Shape, p.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	p.Parent = n
	motes = p
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = Theme.Dive.Eyes, LOOK.EyesRange, 0, false
	l.Parent = n
	eyes = l
	build(Quality.GetLevel())
	Quality.OnChanged(build)
	task.spawn(function()
		wall = drum() -- made once, off the first frame
	end)
end

return Look

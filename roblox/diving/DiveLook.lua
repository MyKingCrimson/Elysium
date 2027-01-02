--!strict
-- Purpose: what the eye sees and the ear hears below the surface: fog that closes, colour that goes, light from above, motes, muffled sound.
-- Dependencies: DivePlace (a place's own water), DiveConfig, DiveRules (band), ElysiumTheme.Dive, QualityService, Sea. Client only. Takes the sky's Atmosphere away while the eye is under, because plain fog can close and air cannot.
-- Public: start(), step(dt, under, depth, now), light() -> 0..1 share of daylight at the eye, shadow(seconds) (a leviathan comes).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Rules = require(here:WaitForChild("DiveRules")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local roof = ReplicatedStorage:WaitForChild("AshRoof", 5)
local AshRoof = (if roof then require(roof) else { light = 0 }) :: any -- [ElysiumAshRoof] the ash thread's; a place without it has no ash
local Place = require(here:WaitForChild("DivePlace")) :: any
local Players = game:GetService("Players")
local LOOK, BANDS = Config.Look, Config.Bands

local Look = {}
local WALL = { Sides = 8, Radius = 400, High = 1100, Over = 6, Thick = 20 } -- its top stands this far over the water, whatever the depth; nobody sees further than 230 studs, and the closer it stands the more land it hides
local SHAFT = { Length = 90, Most = 170, Wide = 15, Foot = 0.35, Spread = 60, Again = 17, Soft = 4, Pulse = 0.35, Layers = 6, Strong = 0.2, Steps = 500 } -- a shaft is several strips, one inside the other: so its sides fade without a picture. Wide at the waves, Foot = the share of that at its lower end; it lives about Again seconds, comes and goes in Soft, and breathes at Pulse
local PATCH = { Up = 30, Lean = Vector3.new(16, -90, 9).Unit, Angle = 26, Range = 60, Strong = 2.6, Deep = 75, Cut = 0.75, Drift = 0.9, Turn = 0.1 } -- where a shaft comes down it lies as a soft patch of sun on sand, backs and divers: its lamp hangs Up studs over the eye; gone at Deep studs; a large body takes up to Cut of the shaft it swims into; studs a second the shafts wander; seconds between two looks at one lamp: a light that moves makes the engine light its whole surroundings anew
local ROOF = { Up = 9, Wide = 2040, Pale = 0.3 } -- a plate over the waves: studs above the water, its width, and how much paler than the fog it is. Without it the sky stands in every clear spot of the surface

local VEIL = { Bright = 0.26, Dark = 0.34, Full = 1, Level = 2.2, Turn = 0.5, Tall = 2.4, Most = 0.65 } -- the water in the picture: how strongly its brightest tone lies over what is above the eye's own height and its darkest over what is below; share of its far distance at which nothing is seen; which of its four tones stands straight ahead, and how far (radians) the look turns for the next one; the sheet's height in pictures, and how far of one it slides as the look goes up and down: so the light stays above, whichever way one looks
-- The open sea has such water too, by region (ElysiumTheme.Dive.Water): from NightFrom to NightFull studs its tones go over into those of the deep. Dark, Tint = the veil's lower half and the whole picture's tint there, against a place; Soft = seconds to the next region's water.
local OPEN = { NightFrom = 50, NightFull = 140, Dark = 0.6, Tint = 0.45, Soft = 2.5, Every = 0.2, Shaft = 1.5, ShaftLeast = 0.5, ShaftGoes = { 110, 165 }, Far = 2.1, Eyes = 1.3 } -- Shaft = how much stronger the shafts stand than at a place, and the least of their light until they go between those depths; every other one stands Far times as far off; each sea has its own share of them (rays). Eyes = the faint light round a diver down there, so that the ground at hand is a little lighter than the rest

local shown = 0 -- 0 air, 1 water
local light = 1
local shade = { at = -math.huge, long = 1 } -- a leviathan going over: when it is there, how long it takes to come
local air: Atmosphere?
local kept: { fogEnd: number, fogStart: number, fogColor: Color3 }?
local colour: ColorCorrectionEffect?
local muffle: EqualizerSoundEffect?
local walls, stands, wallAt = {} :: { BasePart }, {} :: { CFrame }, {} :: { CFrame }
local roof: Part?
local motes: ParticleEmitter?
local eyes: PointLight? -- so faint that it only gives shapes back
local nest: Part? -- an unseen part at the eye that carries motes and shafts
local veil: { gui: ScreenGui, sheet: Frame, line: UIGradient }?
local ownWater: any, ownShare = nil, 0 -- the place whose water this is
local painted: { Color3 | number }? = nil -- what the veil and the motes were last set to
type Water = { tones: { Color3 }, shaft: Color3, mote: Color3, dark: number, rays: number, deep: number } -- deep = 0 in the light .. 1 where the day ends
local open: Water? = nil -- the water of the open sea at the eye, as it is now
local openFor, openLast = 0, 0 -- seconds since it was last worked out; when the eye was last under water
local shafts: { { sun: SpotLight?, lamp: Attachment?, turn: number, strong: number, tone: Color3?, cut: number, from: number, strips: { Beam }, a: Attachment, b: Attachment, x: number, z: number, at: number } } = {}

-- Walls around the eye and a plate below: beyond the fog the sky must not show. Plain blocks, not one round mesh:
-- the engine leaves out what stands behind a block, and that is the whole land with all its forests.
local function buildWalls()
	local wide = 2 * WALL.Radius * math.tan(math.pi / WALL.Sides) + WALL.Thick
	for i = 1, WALL.Sides + 1 do
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = "DiveWall", true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		if i <= WALL.Sides then
			p.Size = Vector3.new(wide, WALL.High, WALL.Thick)
			stands[i] = CFrame.Angles(0, i / WALL.Sides * math.pi * 2, 0) * CFrame.new(0, WALL.Over - WALL.High / 2, -WALL.Radius)
		else
			p.Size = Vector3.new(2 * WALL.Radius, WALL.Thick, 2 * WALL.Radius)
			stands[i] = CFrame.new(0, WALL.Over - WALL.High, 0)
		end
		walls[i], wallAt[i] = p, stands[i]
	end
end

-- In the seas under the ground there is no sky and no sun to take away: only their mist gives way to the water's own colour, and comes back.
local mist: { from: number, to: number, tone: Color3 }?
local function sink(tone: Color3?)
	if tone then
		mist = mist or { from = Lighting.FogStart, to = Lighting.FogEnd, tone = Lighting.FogColor }
		Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = 0, LOOK.Below, tone
	elseif mist then
		Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = mist.from, mist.to, mist.tone
		mist = nil
	end
end

local function dive()
	local found = Lighting:FindFirstChildOfClass("Atmosphere")
	if found then
		air = found
		found.Parent = nil
	end
	kept = { fogEnd = Lighting.FogEnd, fogStart = Lighting.FogStart, fogColor = Lighting.FogColor }
	for _, p in walls do
		p.Parent = workspace
	end
	if roof then
		roof.Parent = workspace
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
	for _, p in walls do
		p.Parent = nil
	end
	if roof then
		roof.Parent = nil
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

-- how much of the shaft's light a body near the eye takes away
local function cutBy(top: Vector3): number
	local most = 0
	for _, b in Place.bodies() do
		local to = b.at - top
		local along = to:Dot(PATCH.Lean)
		if along > 0 then
			most = math.max(most, math.clamp(1.6 - (to - PATCH.Lean * along).Magnitude / b.wide, 0, 1) * math.min(b.wide / 9, 1))
		end
	end
	return most * PATCH.Cut
end

local function stepShafts(eye: Vector3, now: number, day: number, tone: Color3, dt: number)
	for i, s in shafts do
		if now > s.at or (Vector3.new(s.x, eye.Y, s.z) - eye).Magnitude > SHAFT.Spread * 1.6 * (if i % 2 == 0 then OPEN.Far else 1) then
			local a, r = math.random() * math.pi * 2, (14 + math.random() * SHAFT.Spread) * (if i % 2 == 0 then OPEN.Far else 1)
			s.x, s.z, s.from, s.at = eye.X + math.cos(a) * r, eye.Z + math.sin(a) * r, now, now + SHAFT.Again * (0.6 + math.random() * 0.8)
		end
		s.x += PATCH.Drift * dt * math.sin(i * 2.4)
		s.z += PATCH.Drift * dt * math.cos(i * 2.4)
		local top = Sea.height(s.x, s.z, now)
		s.a.WorldPosition = Vector3.new(s.x, top, s.z)
		local long = math.clamp(top - eye.Y + 40, SHAFT.Length, SHAFT.Most) -- as deep as the diver, and a little deeper
		s.b.WorldPosition = Vector3.new(s.x + 16 * long / SHAFT.Length, top - long, s.z + 9 * long / SHAFT.Length)
		local life = math.clamp(math.min(s.at - now, now - s.from) / SHAFT.Soft, 0, 1) * (0.7 + 0.3 * math.sin(now * SHAFT.Pulse + i * 2))
		s.cut += (cutBy(Vector3.new(s.x, top, s.z)) - s.cut) * math.min(1, dt * 4)
		life *= 1 - s.cut
		if s.sun and s.lamp and now >= s.turn then
			s.turn = now + PATCH.Turn * (0.8 + i * 0.07) -- never all lamps in the same picture
			local deep = top - eye.Y
			local high = math.min(top, eye.Y + PATCH.Up)
			local at = Vector3.new(s.x, top, s.z) + PATCH.Lean * ((top - high) / -PATCH.Lean.Y)
			s.lamp.WorldCFrame = CFrame.lookAt(at, at + PATCH.Lean)
			s.sun.Brightness = PATCH.Strong * life * day * math.clamp(1 - deep / PATCH.Deep, 0, 1)
			s.sun.Color = tone
		end
		local strong = math.floor(SHAFT.Strong / SHAFT.Layers * life * day * SHAFT.Steps + 0.5) / SHAFT.Steps
		if strong ~= s.strong or tone ~= s.tone then -- only what changed: every strip is made anew by the engine when its light is set
			s.strong, s.tone = strong, tone
			local own = ColorSequence.new(tone)
			local fade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - strong), NumberSequenceKeypoint.new(0.4, 1 - strong * 0.55), NumberSequenceKeypoint.new(1, 1) })
			for _, strip in s.strips do
				strip.Color, strip.Transparency = own, fade
			end
		end
	end
end

-- The open sea's own water here: its region's, darker with the depth. It goes over slowly, so that no border between two seas is seen.
local function openWater(region: string, depth: number, sun: number, dt: number): Water
	local own, deep = Theme.Dive.Water[region] or Theme.Dive.Water.orchard, Theme.Dive.Water.deep
	openFor += dt
	local was = if os.clock() - openLast < 2 then open else nil -- whoever goes in anew sees this sea's water at once
	openLast = os.clock()
	if was and openFor < OPEN.Every then
		return was
	end
	local k = math.clamp((depth - OPEN.NightFrom) / (OPEN.NightFull - OPEN.NightFrom), 0, 1)
	local day, go = 1 - 0.55 * (1 - sun) * (1 - k), -- night takes nothing from water the day never reached
		if was then 1 - math.exp(-openFor / OPEN.Soft * 3) else 1
	local function to(a: Color3, b: Color3, old: Color3?): Color3
		local c = Color3.new(0, 0, 0):Lerp(a:Lerp(b, k), day)
		return if old then old:Lerp(c, go) else c
	end
	local tones = {}
	for i = 1, 4 do
		tones[i] = to(own.tones[i], deep.tones[i], was and was.tones[i])
	end
	local new = { tones = tones, shaft = to(own.shaft, deep.shaft, was and was.shaft), mote = own.mote:Lerp(deep.mote, k), dark = OPEN.Dark, rays = if was then was.rays + (own.rays - was.rays) * go else own.rays, deep = k }
	open, openFor = new, 0
	return new
end

-- Bright above, dark below, laid over the picture: fog itself knows only one colour at a time. The sheet slides with the look.
local function stepVeil(water: Water?, share: number)
	local v = veil
	if not v then
		return
	end
	v.gui.Enabled = water ~= nil and share > 0
	if not water then
		return
	end
	local camera = workspace.CurrentCamera
	local slide = math.clamp(math.tan(math.asin(math.clamp(camera.CFrame.LookVector.Y, -0.98, 0.98))) / (2 * math.tan(math.rad(camera.FieldOfView) / 2)), -VEIL.Most, VEIL.Most)
	v.sheet.Position = UDim2.fromScale(0, (1 - VEIL.Tall) / 2 + slide)
	local new: { Color3 | number } = { water.tones[1], water.tones[4], water.mote, water.dark, math.floor(share * 20 + 0.5) / 20 }
	local old, far = painted, 0
	if old then
		for i = 1, 3 do
			local a, b = old[i] :: Color3, new[i] :: Color3
			far = math.max(far, math.abs(a.R - b.R), math.abs(a.G - b.G), math.abs(a.B - b.B))
		end
		if far < 0.006 and math.abs(old[4] :: number - new[4] :: number) < 0.02 and old[5] == new[5] then
			return
		end
	end
	painted = new
	if motes then
		motes.Color = ColorSequence.new(water.mote)
	end
	local bright, dark = VEIL.Bright * share, VEIL.Dark * share * water.dark
	local function at(y: number): number -- a height in the picture, as a share of the sheet
		return (y + (VEIL.Tall - 1) / 2) / VEIL.Tall
	end
	v.line.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, water.tones[1]), ColorSequenceKeypoint.new(at(0.45), water.tones[1]), ColorSequenceKeypoint.new(at(0.6), water.tones[4]), ColorSequenceKeypoint.new(1, water.tones[4]) })
	v.line.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - math.min(bright * 2, 0.6)), NumberSequenceKeypoint.new(at(0), 1 - bright), NumberSequenceKeypoint.new(at(0.47), 1), NumberSequenceKeypoint.new(at(0.6), 1), NumberSequenceKeypoint.new(at(1), 1 - dark), NumberSequenceKeypoint.new(1, 1 - dark) })
end

local function toneAhead(place: { tones: { Color3 } }): Color3
	local pitch = math.asin(math.clamp(workspace.CurrentCamera.CFrame.LookVector.Y, -1, 1))
	local at = math.clamp(VEIL.Level - pitch / VEIL.Turn, 1, 4)
	local i = math.min(3, math.floor(at))
	return place.tones[i]:Lerp(place.tones[i + 1], at - i)
end

-- Something larger than the place passes between the eye and the light: darker until it is there, light again behind it.
function Look.shadow(seconds: number)
	shade.at, shade.long = os.clock() + seconds, seconds
end

local function shaded(): number
	local left = shade.at - os.clock()
	local k = if left > 0 then 1 - left / shade.long else 1 + left / LOOK.ShadeGoes
	k = math.clamp(k, 0, 1)
	return k * k * LOOK.Shade
end

function Look.light(): number
	return light
end

-- The drawn sea only needs to move as far as a diver sees: SeaRender reads how many studs that is, and does the whole sea again when it is gone.
local drawn: Instance? -- kept: a cave takes it out of the world while it still has to be told
local told: number?
local function tellSea(sight: number?)
	sight = sight and math.ceil(sight / 10) * 10
	local found = workspace:FindFirstChild("ClientSea")
	if sight == told and (not sight or not found or found == drawn) then
		return
	end
	drawn, told = found or drawn, sight
	if drawn then
		drawn:SetAttribute("Diver", sight)
	end
end

function Look.step(dt: number, under: boolean, depth: number, now: number, inner: boolean?, tone: Color3?) -- inner: water under the ground, which keeps its own dark; in a mine only the colour and the sound change, in a sea down there the mist takes its tone as well
	sink(if under then tone else nil)
	local before = shown
	shown = math.clamp(shown + (if under then dt else -dt) / LOOK.Fade, 0, 1)
	if under and not kept and not inner then
		dive()
	elseif (not under or inner) and kept then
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
	local eye = workspace.CurrentCamera.CFrame.Position
	if inner then
		ownWater, ownShare = nil, 0
	else
		ownWater, ownShare = Place.water(eye.X, eye.Z)
	end
	local hour = Lighting.ClockTime
	local sun = math.clamp(math.min(hour - 5.5, 18.5 - hour) / 1.5, 0.12, 1)
	sun += (0.12 - sun) * AshRoof.light -- [ElysiumAshRoof] under the ash the water is as dark as at night
	light = number(depth, "light") * sun
	if colour then
		local k = shown
		colour.TintColor = Color3.new(1, 1, 1):Lerp(mix(depth, "tint"), k)
		colour.Saturation = 0.04 * k
		-- darkest in the middle waters: at the bottom the picture is dark already, and any more would leave nothing to see
		local left = number(depth, "light")
		colour.Brightness = -0.2 * (1 - left) * left * k
		colour.Contrast = 0.08 * math.min(1, left * 2) * k
		-- the models of a place are painted in its own water already, and the open sea's water has its own tones
		colour.TintColor = colour.TintColor:Lerp(Color3.new(1, 1, 1), if inner then 0 else math.max(ownShare, 1 - OPEN.Tint))
		colour.Brightness *= 1 - ownShare
		colour.Contrast *= 1 - ownShare
		colour.Brightness -= shaded() * k
	end
	if muffle then
		muffle.Enabled = true
		muffle.HighGain, muffle.MidGain, muffle.LowGain = -34 * shown, -12 * shown, 3 * shown
	end
	if not under or inner then
		stepVeil(nil, 0)
		tellSea(nil)
		return
	end
	local water = openWater((Sea.region(eye.X, eye.Z)), depth, sun, dt)
	local fog = toneAhead(water)
	if ownWater then -- a place's water stands in the sea's
		local tones, night = {}, 0.3 + 0.7 * sun -- a lamp-lit place stays readable by night
		for i = 1, 4 do
			tones[i] = water.tones[i]:Lerp(ownWater.tones[i], ownShare)
		end
		stepVeil({ tones = tones, shaft = water.shaft, mote = water.mote:Lerp(ownWater.mote, ownShare), dark = water.dark + (1 - water.dark) * ownShare, rays = water.rays, deep = water.deep }, 1)
		fog = fog:Lerp(Color3.new(0, 0, 0):Lerp(toneAhead(ownWater), night), ownShare)
	else
		stepVeil(water, 1)
	end
	local sight = number(depth, "sight") * (0.7 + 0.3 * sun)
	local from = sight * number(depth, "clear")
	if ownWater then
		from += (ownWater.near * 0.75 - from) * ownShare -- the first of the three steps in which the painted water closes begins well before its middle
		sight += (ownWater.near + ownWater.far * VEIL.Full - sight) * ownShare
	end
	sight *= game:GetService("Players").LocalPlayer:GetAttribute("SharpGlass") or 1 -- [ElysiumJobPerks]
	Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = fog, from, sight
	tellSea(sight)
	local top = CFrame.new(eye.X, eye.Y + depth, eye.Z)
	for i, p in walls do
		p.Color, wallAt[i] = fog, top * stands[i]
	end
	workspace:BulkMoveTo(walls, wallAt, Enum.BulkMoveMode.FireCFrameChanged)
	if roof then
		roof.Color = fog:Lerp(Theme.Dive.Mote, ROOF.Pale * light)
		roof.CFrame = CFrame.new(eye.X, eye.Y + depth + ROOF.Up, eye.Z)
	end
	if nest then
		nest.CFrame = CFrame.new(eye)
		if eyes then
			eyes.Brightness = number(depth, "eyes") + LOOK.EyesNight * (1 - sun) + OPEN.Eyes * water.deep * (1 - ownShare)
		end
		local beam = water.shaft
		local day = math.max(number(depth, "light"), OPEN.ShaftLeast) * sun * OPEN.Shaft * water.rays * math.clamp((OPEN.ShaftGoes[2] - depth) / (OPEN.ShaftGoes[2] - OPEN.ShaftGoes[1]), 0, 1)
		if ownWater then
			day += ((if ownWater.shaft then ownWater.light * sun else 0) - day) * ownShare
			beam = beam:Lerp(ownWater.shaft or beam, ownShare)
		end
		stepShafts(eye, now, day, beam, dt)
	end
end

local function build(level: number)
	for _, s in shafts do
		for _, strip in s.strips do
			strip:Destroy()
		end
		if s.lamp then
			s.lamp:Destroy()
		end
		s.a:Destroy()
		s.b:Destroy()
	end
	table.clear(shafts)
	if not nest then
		return
	end
	for i = 1, LOOK.Shafts[level] do
		local a, b, strips = Instance.new("Attachment"), Instance.new("Attachment"), {}
		a.Parent, b.Parent = nest, nest
		for n = 1, SHAFT.Layers do
			local beam, share = Instance.new("Beam"), ((n - 0.5) / SHAFT.Layers) ^ 0.8
			beam.Attachment0, beam.Attachment1, beam.FaceCamera = a, b, true
			local wide = SHAFT.Wide * (0.7 + i % 3 * 0.35) * share
			beam.Width0, beam.Width1, beam.LightEmission, beam.LightInfluence, beam.Segments = wide, wide * SHAFT.Foot, 0.6, 0, 1
			beam.Transparency = NumberSequence.new(1)
			beam.Parent = nest
			strips[n] = beam
		end
		local lamp, spot = nil, nil
		if i <= LOOK.Patches[level] then
			lamp, spot = Instance.new("Attachment"), Instance.new("SpotLight")
			spot.Angle, spot.Range, spot.Brightness, spot.Shadows, spot.Face = PATCH.Angle, PATCH.Range, 0, false, Enum.NormalId.Front
			lamp.Parent, spot.Parent = nest, lamp
		end
		shafts[i] = { sun = spot, lamp = lamp, turn = 0, strong = -1, tone = nil, cut = 0, from = 0, strips = strips, a = a, b = b, x = 0, z = 0, at = 0 }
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
	local plate = Instance.new("Part")
	plate.Name, plate.Anchored, plate.CanCollide, plate.CanTouch, plate.CanQuery, plate.CastShadow = "DiveRoof", true, false, false, false, false
	plate.Size, plate.Material = Vector3.new(ROOF.Wide, 1, ROOF.Wide), Enum.Material.Neon -- Neon: the sun must not shade it
	roof = plate
	local g = Instance.new("ScreenGui")
	g.Name, g.DisplayOrder, g.IgnoreGuiInset, g.ResetOnSpawn, g.Enabled = "DiveVeil", -50, true, false, false
	local f = Instance.new("Frame")
	f.Size, f.Position, f.BackgroundColor3, f.BorderSizePixel = UDim2.fromScale(1, VEIL.Tall), UDim2.fromScale(0, (1 - VEIL.Tall) / 2), Color3.new(1, 1, 1), 0
	local line = Instance.new("UIGradient")
	line.Rotation = 90
	line.Parent = f
	f.Parent = g
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	veil = { gui = g, sheet = f, line = line }
	build(Quality.GetLevel())
	Quality.OnChanged(build)
	buildWalls()
end

return Look

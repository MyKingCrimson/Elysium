--!strict
-- Purpose: draws a spell's wedge-script sigil round the casting arm on this client: stamped in, released, cracked into clay flakes. Cosmetic only.
-- Dependencies: SpellData.Fx.Sigil (layouts, timings, sheet id), ElysiumTheme (colours), ObjectPool. SpellFX owns the frame loop.
-- Public: ready(layout) -> boolean, new(layout, options) -> Sigil { update(now), release(now, ends, low?), crumble(now), ended(), cleanup() }, landTime(), woundTint(layout, since), threadColours(layout), pooled().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = (require :: any)(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local SpellData = (require :: any)(ReplicatedStorage:WaitForChild("SpellData"))

local CFG = SpellData.Fx.Sigil
local TIME = CFG.Time
local SHEET_PIXELS = 1200 -- canvas of the flat guis; the images set the sharpness, this only sets the rounding

type End = () -> Vector3? -- where a strand lands, asked every frame because bodies move
export type Options = {
	seconds: number, -- how long the cast holds the sigil
	quality: number,
	at: () -> CFrame?, -- the fingertips, looking the way the arm points; nil ends it
	reach: number, -- studs from the shoulder to the fingertips
	wide: number, -- how thick the arm is, corner to corner
	out: number?, -- the side of the frame that faces away from the caster's head: 1 right, -1 left
	parent: Instance,
}
export type Sigil = {
	update: (now: number) -> boolean,
	release: (now: number, ends: { End }, low: { [End]: boolean }?) -> (), -- low = ends on a face: their strands come up from below, not across the eyes
	crumble: (now: number) -> (),
	ended: () -> (number?, number?), -- when it was released, when it began to break
	cleanup: () -> (),
}
type Strand = { part: Part, trail: Trail, goal: End, low: boolean, side: number, hand: number, from: Vector3?, last: Vector3? }
type Hoop = { part: Part, gui: SurfaceGui, label: ImageLabel, def: any, order: number }
type Pulse = { part: Part, label: ImageLabel, goal: End }

local Sigils = {}
local ending = 0 -- seals coming apart in full right now

---------------------------------------------------------------------------
-- Colours, all from the Theme
---------------------------------------------------------------------------
local FOG: Color3 = Theme.Color.Fog
local CRACK = FOG:Lerp(Theme.Color.Bg, CFG.CrackBg)

local function peakOf(lit: Color3): Color3
	return lit:Lerp(Color3.new(1, 1, 1), CFG.PeakWhite) -- the shimmer, the release, the strand heads
end

-- A seal is light, not paint: its guis are brighter than white, and the tint is deepened so that it stays gold there.
local function glowOf(color: Color3): Color3
	return color:Lerp(Color3.new(color.R * color.R, color.G * color.G, color.B * color.B), CFG.Glow.Deepen)
end

local function span(u: number, from: number, to: number): number
	return math.clamp((u - from) / (to - from), 0, 1)
end

local function easeOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

---------------------------------------------------------------------------
-- Pools
---------------------------------------------------------------------------
local function hiddenPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	part.Transparency = 1
	part.Size = Vector3.new(0.05, 0.05, 0.05)
	return part
end

local function billboard(parent: Instance): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Gui"
	gui.LightInfluence = 0
	gui.Brightness = CFG.Glow.Brightness
	gui.ClipsDescendants = false
	gui.ResetOnSpawn = false
	gui.Parent = parent
	return gui
end

-- A flat sheet square to the arm. One gui is enough: it moves to whichever face the viewer looks at.
local function sheet(parent: Instance): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.LightInfluence = 0
	gui.Brightness = CFG.Glow.Brightness
	gui.ClipsDescendants = true
	gui.ResetOnSpawn = false
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(SHEET_PIXELS, SHEET_PIXELS)
	gui.Parent = parent
	return gui
end

local function imageLabel(parent: Instance, name: string, order: number): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.ZIndex = order
	label.Visible = false
	label.Parent = parent
	return label
end

-- One sheet holds the seal and one billboard the mark: every stroke is one cell of the same image.
local MOST_STROKES = 0
for _, layout in CFG.Layouts do
	MOST_STROKES = math.max(MOST_STROKES, #layout.Strokes)
end
local sigilPool = ObjectPool.new(function(): Instance
	local part = hiddenPart("FxSigil")
	local still = Instance.new("Frame")
	still.Name = "Still"
	still.BackgroundTransparency = 1
	still.AnchorPoint = Vector2.new(0.5, 0.5)
	still.Position = UDim2.fromScale(0.5, 0.5)
	still.Size = UDim2.fromScale(1 / CFG.Canvas, 1 / CFG.Canvas)
	still.Parent = sheet(part)
	local turn = Instance.new("Frame")
	turn.Name = "Turn"
	turn.BackgroundTransparency = 1
	turn.Size = UDim2.fromScale(1, 1)
	turn.Parent = still
	imageLabel(turn, "Halo", 0)
	for index = 1, MOST_STROKES do
		imageLabel(turn, "Stroke" .. index, 1)
	end
	imageLabel(turn, "Crack", 2)
	imageLabel(turn, "Flash", 4)
	for quarter = 1, 4 do
		imageLabel(turn, "Quarter" .. quarter, 2)
	end
	imageLabel(still, "Wave", 1)
	return part
end, 6)

-- The mark of the spell's domain, past the fingertips: it always stands upright to the viewer.
local markPool = ObjectPool.new(function(): Instance
	local part = hiddenPart("FxSigilMark")
	local gui = billboard(part)
	imageLabel(gui, "Burst", 3)
	imageLabel(gui, "Frame", 5)
	imageLabel(gui, "Mark", 5)
	imageLabel(gui, "Glint", 6)
	-- gold motes that drift up while the sigil is held
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "Motes"
	motes.Shape = Enum.ParticleEmitterShape.Sphere
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	motes.EmissionDirection = Enum.NormalId.Top
	motes.SpreadAngle = Vector2.new(12, 12)
	motes.Speed = NumberRange.new(0.6, 1)
	motes.Lifetime = NumberRange.new(0.6, 0.9)
	motes.Size = NumberSequence.new(CFG.Motes.Size, 0)
	motes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.1), NumberSequenceKeypoint.new(1, 1) })
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Rate = 0
	motes.Parent = part
	return part
end, 6)

local hoopPool = ObjectPool.new(function(): Instance
	local part = hiddenPart("FxSigilHoop")
	imageLabel(sheet(part), "Ring", 1)
	return part
end, 8)

local pulsePool = ObjectPool.new(function(): Instance
	local part = hiddenPart("FxSigilPulse")
	imageLabel(billboard(part), "Ring", 1)
	return part
end, 10)

-- A strand is a small round head that a short trail follows.
local strandPool = ObjectPool.new(function(): Instance
	local part = hiddenPart("FxStrand")
	local width = CFG.Strands.Width
	part.Shape = Enum.PartType.Ball
	part.Material = Enum.Material.Neon
	part.Size = Vector3.new(width, width, width)
	local top = Instance.new("Attachment")
	top.Name = "Top"
	top.Position = Vector3.new(0, width / 2, 0)
	top.Parent = part
	local low = Instance.new("Attachment")
	low.Name = "Low"
	low.Position = Vector3.new(0, -width / 2, 0)
	low.Parent = part
	local trail = Instance.new("Trail")
	trail.Name = "Tail"
	trail.Attachment0 = top
	trail.Attachment1 = low
	trail.FaceCamera = true
	trail.LightInfluence = 0
	trail.LightEmission = 0
	trail.MinLength = 0.02
	trail.Lifetime = CFG.Strands.Tail
	trail.Transparency = NumberSequence.new(0)
	trail.WidthScale = NumberSequence.new(1, 0.12)
	trail.Enabled = false
	trail.Parent = part
	return part
end, 20)

-- The light the seal throws on its caster, and then on the wounds it closes.
local lampPool = ObjectPool.new(function(): Instance
	local part = hiddenPart("FxSigilLamp")
	local light = Instance.new("PointLight")
	light.Name = "Light"
	light.Shadows = false
	light.Brightness = 0
	light.Parent = part
	return part
end, 4)
local lampsLit = 0

-- Chips of dried clay.
local flakePool = ObjectPool.new(function(): Instance
	local part = Instance.new("WedgePart")
	part.Name = "FxClay"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	part.Material = Enum.Material.SmoothPlastic
	return part
end, 40)

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function showCell(label: ImageLabel, name: string, tint: Color3)
	local cell = CFG.Cells[name]
	label.Image = "rbxassetid://" .. tostring(CFG.Sheet)
	label.ImageRectSize = Vector2.new(CFG.CellSize, CFG.CellSize)
	label.ImageRectOffset = Vector2.new(cell[1], cell[2]) * CFG.CellSize
	label.ImageColor3 = tint
	label.ImageTransparency = 0
end

-- True once the sheet is uploaded and the layout exists; until then SpellFX plays the old look.
function Sigils.ready(layout: string?): boolean
	return layout ~= nil and CFG.Sheet ~= 0 and CFG.Layouts[layout] ~= nil
end

-- Seconds from the release to the strands reaching the wound: marks on the body close on that beat.
function Sigils.landTime(): number
	return TIME.Land
end

-- The colour a closing wound's drawing takes, `since` seconds after the strands land: the spell's own light, cooling to
-- the layout's Settle. Second result: true once it has settled. Above 1 on purpose: the drawing is dark ink and the tint
-- multiplies it.
function Sigils.woundTint(layoutName: string, since: number): (Color3, boolean)
	local rule = CFG.Wound
	local design = CFG.Layouts[layoutName]
	local cooled = span(since, rule.Hot, rule.Cool)
	local base = (Theme.Color[design.Color] :: Color3):Lerp(Theme.Color[design.Settle], cooled)
	local gain = rule.Gain
	return Color3.new(base.R * gain, base.G * gain, base.B * gain), cooled >= 1
end

-- The light of a spell's thread and what it cools to (WoundPieces sews with it).
function Sigils.threadColours(layoutName: string): (Color3?, Color3?)
	local design = CFG.Layouts[layoutName]
	if not design then return nil, nil end
	return Theme.Color[design.Color], Theme.Color[design.Settle]
end

function Sigils.pooled(): number
	return sigilPool:size() + markPool:size() + hoopPool:size() + pulsePool:size() + strandPool:size() + flakePool:size() + lampPool:size()
end

function Sigils.new(layoutName: string, options: Options): Sigil
	local quality = options.quality
	local radius = math.clamp(options.wide / 2 / CFG.Radius.Hole, CFG.Radius.Least, CFG.Radius.Most) -- the arm goes through the ring
	local design = CFG.Layouts[layoutName]
	local THREAD: Color3 = Theme.Color[design.Color]
	local LIT = glowOf(THREAD)
	local PEAK = peakOf(LIT)
	local SIGN = LIT:Lerp(PEAK, CFG.Glow.Signs) -- the script stands out from the ring that carries it
	local CHIP = (Theme.Color[design.Clay] :: Color3):Lerp(FOG, CFG.ClayFog)
	local dim = 1 / CFG.Glow.Brightness
	local CLAY = Color3.new(CHIP.R * dim, CHIP.G * dim, CHIP.B * dim) -- on a gui: dry clay gives no light
	local t0 = os.clock()
	local releasedAt: number? = nil
	local brokenAt: number? = nil -- the moment the clay starts to split (on the release, or when the cast is broken)
	local tip = CFrame.new() -- the fingertips
	local centre = CFrame.new() -- the seal
	local ahead = Vector3.new() -- the mark

	local part = sigilPool:take() :: Part
	local gui = part:FindFirstChild("Gui") :: SurfaceGui
	local still = gui:FindFirstChild("Still") :: Frame
	local turn = still:FindFirstChild("Turn") :: Frame
	local markPart = markPool:take() :: Part
	local markGui = markPart:FindFirstChild("Gui") :: BillboardGui
	local crack = turn:FindFirstChild("Crack") :: ImageLabel
	local burst = markGui:FindFirstChild("Burst") :: ImageLabel
	local flash = turn:FindFirstChild("Flash") :: ImageLabel
	local halo = turn:FindFirstChild("Halo") :: ImageLabel
	local motes = markPart:FindFirstChild("Motes") :: ParticleEmitter
	part.Size = Vector3.new(radius * 2 * CFG.Canvas, radius * 2 * CFG.Canvas, 0.05)
	gui.MaxDistance = SpellData.Fx.MaxDistance
	markPart.Size = Vector3.new(radius * 1.6, radius * 1.6, radius * 1.6) -- what the motes rise from; the part itself is unseen
	markGui.Size = UDim2.fromScale(radius * 2, radius * 2) -- scale on a billboard is studs
	markGui.MaxDistance = SpellData.Fx.MaxDistance
	showCell(crack, "Crack", CRACK)
	showCell(burst, "Burst", PEAK)
	showCell(flash, "Pulse", LIT)
	showCell(halo, "Halo", LIT)
	halo.Size = UDim2.fromScale(CFG.Halo.Size, CFG.Halo.Size)
	motes.Color = ColorSequence.new(PEAK, LIT)
	motes.Rate = CFG.Motes.Rate[quality] or 0
	crack.Size = UDim2.fromScale(CFG.CrackSize, CFG.CrackSize)
	burst.Size = UDim2.fromScale(CFG.BurstSize, CFG.BurstSize)
	for _, label in { halo, crack, burst, flash } do
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Visible = false
	end

	-- the strokes this quality level draws, stamped one after another
	local strokes: { { label: ImageLabel, size: number, at: number, sheen: string?, place: number, x: number, y: number, turn: number } } = {}
	local layout = design.Strokes
	for index = 1, MOST_STROKES do
		local label = turn:FindFirstChild("Stroke" .. index) :: ImageLabel
		local def = layout[index]
		label.Visible = false
		if def and (def.min or 0) <= quality then
			showCell(label, def.cell, LIT)
			label.Position = UDim2.fromScale(0.5 + def.at[1] / 2, 0.5 - def.at[2] / 2)
			label.Rotation = -(def.turn or 0)
			table.insert(strokes, {
				label = label,
				size = def.size / 2,
				at = (index - 1) / #layout * TIME.Draw,
				sheen = def.sheen,
				place = def.place or 0,
				x = def.at[1] / 2,
				y = -def.at[2] / 2,
				turn = -(def.turn or 0),
			})
		end
	end
	local ring = turn:FindFirstChild("Stroke1") :: ImageLabel
	local quarters: { ImageLabel } = {}
	for index = 1, 4 do
		local label = turn:FindFirstChild("Quarter" .. index) :: ImageLabel
		local cell = CFG.Cells[layout[1].cell]
		showCell(label, layout[1].cell, LIT)
		label.ImageRectSize = Vector2.new(CFG.CellSize / 2, CFG.CellSize / 2)
		label.ImageRectOffset = Vector2.new(cell[1] + (index - 1) % 2 / 2, cell[2] + (index - 1) // 2 / 2) * CFG.CellSize
		label.Size = UDim2.fromScale(layout[1].size / 4, layout[1].size / 4)
		label.Visible = false
		quarters[index] = label
	end
	local mark = markGui:FindFirstChild("Mark") :: ImageLabel
	local frame = markGui:FindFirstChild("Frame") :: ImageLabel
	local wave = still:FindFirstChild("Wave") :: ImageLabel
	local glint = markGui:FindFirstChild("Glint") :: ImageLabel
	showCell(mark, design.Centre.cell, LIT)
	if design.Centre.frame then showCell(frame, design.Centre.frame, LIT) end
	showCell(wave, "Pulse", LIT)
	showCell(glint, "Burst", PEAK)
	for _, label in { mark, frame, wave, glint } do
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Rotation = 0
		label.Visible = false
	end
	part.Parent = options.parent
	markPart.Parent = options.parent
	local hoops: { Hoop } = {}
	if quality >= 1 then
		for order, def in CFG.Hoops do
			local hoopPart = hoopPool:take() :: Part
			local hoopGui = hoopPart:FindFirstChild("Gui") :: SurfaceGui
			local label = hoopGui:FindFirstChild("Ring") :: ImageLabel
			hoopGui.MaxDistance = SpellData.Fx.MaxDistance
			showCell(label, layout[1].cell, LIT)
			label.Position = UDim2.fromScale(0.5, 0.5)
			label.Size = UDim2.fromScale(1, 1)
			label.Visible = false
			hoopPart.Parent = options.parent
			table.insert(hoops, { part = hoopPart, gui = hoopGui, label = label, def = def, order = order })
		end
	end

	local lamp: Part? = nil
	local glow: PointLight? = nil
	if quality >= 1 and lampsLit < CFG.Light.Most then
		lampsLit += 1
		local holder = lampPool:take() :: Part
		local light = holder:FindFirstChild("Light") :: PointLight
		light.Color = THREAD
		light.Range = CFG.Light.Range
		light.Brightness = 0
		holder.Parent = options.parent
		lamp, glow = holder, light
	end

	local function faceViewer(flat: Part, sheetGui: SurfaceGui)
		local camera = workspace.CurrentCamera
		local front = camera == nil or (camera.CFrame.Position - flat.Position):Dot(flat.CFrame.LookVector) >= 0
		sheetGui.Face = if front then Enum.NormalId.Front else Enum.NormalId.Back
	end

	-- Everything hangs on the arm: the seal round the wrist, the mark past the fingertips.
	local function hang(at: CFrame)
		tip = at
		centre = at * CFrame.new(0, 0, CFG.SealBack)
		ahead = at * Vector3.new(0, 0, -CFG.Ahead)
		part.CFrame = centre
		markPart.Position = ahead
	end

	-- The hoops close round the arm one after another; the release sends them down it and into the mark.
	local function drawHoops(t: number, sinceBreak: number)
		local rule = CFG.HoopTime
		for _, hoop in hoops do
			local def = hoop.def
			local from = (hoop.order - 1) * rule.Gap
			local late = (#hoops - hoop.order) * rule.Late -- the nearest to the hand goes first
			local go = if releasedAt then span(sinceBreak, late, late + rule.Run) else 0
			hoop.label.Visible = t >= from and go < 1 and sinceBreak < TIME.Shatter
			if not hoop.label.Visible then continue end
			local back = options.reach * (1 - def.At)
			local along = back + (-CFG.Ahead - back) * go * go
			local size = radius * 2 * def.Size * (1 + 0.35 * (1 - easeOut(span(t, from, from + rule.Close)))) * (1 - rule.Shrink * go)
			local lean = math.rad(def.Lean) * (1 - go)
			-- the ring cell overlaps its rim by a tenth, so the part is that much larger than the hoop
			hoop.part.Size = Vector3.new(size * layout[1].size / 2, size * layout[1].size / 2, 0.05)
			hoop.part.CFrame = tip * CFrame.new(0, 0, along) * CFrame.Angles(lean * 0.8, lean, 0)
			hoop.label.Rotation = def.Turn * t
			hoop.label.ImageColor3 = if releasedAt then LIT:Lerp(PEAK, go) else LIT:Lerp(CLAY, span(sinceBreak, 0, TIME.Shatter))
			faceViewer(hoop.part, hoop.gui)
		end
	end

	local grade = quality -- how much of the ending is shown; lowered when many seals break at once
	local counted = false
	local strands: { Strand } = {}
	local pulses: { Pulse } = {}
	local lampEnds: { End } = {}
	local flakes: { BasePart } = {}
	local flakeFrames: { CFrame } = {}
	local flakeFrom: { Vector3 } = {}
	local flakeSpeed: { Vector3 } = {}
	local flakesOut = false

	local function breakUp(now: number)
		if brokenAt then return end
		brokenAt = now
		motes.Rate = 0
		if ending >= CFG.Ending.Full then grade = math.min(grade, 1) end
		if grade >= 2 then
			ending += 1
			counted = true
		end
	end

	local function spawnFlakes()
		flakesOut = true
		local facing = centre.Rotation
		if releasedAt then motes:Emit(CFG.Ending.Dust[grade] or 0) end
		for index = 1, CFG.Flakes.Count[grade] or 0 do
			local angle = index * 2.39996 -- golden angle: evenly scattered, never in rows
			local out = (0.72 + (index % 5) * 0.08) * radius -- off the rim, never over the mark
			local wide = CFG.Flakes.Size * (1 + (index % 3) * 0.3)
			local flake = flakePool:take() :: BasePart
			flake.Size = Vector3.new(0.05, wide, wide * 0.7)
			flake.Color = CHIP
			flake.Transparency = 0
			flakeFrom[index] = centre.Position + facing * Vector3.new(math.cos(angle) * out, math.sin(angle) * out, 0)
			flakeSpeed[index] = facing * Vector3.new(math.cos(angle) * 0.8, 0.6 + (index % 4) * 0.3, 0.4 + (index % 3) * 0.2)
			flakeFrames[index] = CFrame.new(flakeFrom[index])
			flake.CFrame = flakeFrames[index]
			flake.Parent = options.parent
			flakes[index] = flake
		end
	end

	-- A slow shimmer runs round the band, sign after sign, and the mark in the middle breathes with it.
	local function sheenOf(stroke: any, t: number): number
		if quality == 0 or not stroke.sheen then return 0 end
		return math.max(0, math.cos((t / CFG.Shimmer.Turn - stroke.place) * math.pi * 2)) ^ 4
	end

	-- The share of its throw a piece keeps when it flies to `side` of the sheet: little toward the caster's head.
	local function keptOff(side: number): number
		local across = if gui.Face == Enum.NormalId.Front then -side else side -- the front is seen from ahead: mirrored
		return if across * (options.out or 0) < 0 then CFG.Ending.Inward else 1
	end

	local function drawStrokes(t: number, sinceBreak: number)
		local k = sinceBreak - TIME.Shatter -- seconds since it came apart
		-- a released seal keeps its gold to the end and only fades (going paler, it looked like paper); a broken cast dries to clay
		local clay = if releasedAt then 0 else span(sinceBreak, 0, TIME.Shatter)
		local rule = CFG.Ending.Signs
		for index, stroke in strokes do
			local label = stroke.label
			if t < stroke.at then
				label.Visible = false
				continue
			end
			-- stamped like a stylus into clay: full strength in one frame, then pressed home
			local size = stroke.size * (1 + CFG.Press * (1 - span(t, stroke.at, stroke.at + TIME.Press)))
			label.ImageColor3 = (if label == ring then LIT else SIGN):Lerp(PEAK, sheenOf(stroke, t)):Lerp(CLAY, clay)
			if k >= 0 then
				-- the rim's quarters take over from the ring; the signs burn out one after another
				if label == ring or grade < 2 then
					label.Visible = false
					continue
				end
				local out = span(k, rule.First + index * rule.Gap, rule.First + index * rule.Gap + rule.Fade)
				size *= 1 - 0.5 * out
				label.ImageTransparency = out
				if grade >= 3 then
					local away = easeOut(k / 0.55)
					label.Position = UDim2.fromScale(0.5 + stroke.x * (1 + away * rule.Away * keptOff(stroke.x)), 0.5 + stroke.y * (1 + away * rule.Away) + rule.Fall * k * k)
					label.Rotation = stroke.turn + (if index % 2 == 0 then 1 else -1) * away * rule.Turn
				end
			end
			label.Size = UDim2.fromScale(size, size)
			label.Visible = label.ImageTransparency < 1
		end
		crack.Visible = quality >= 1 and sinceBreak >= TIME.Crack and k < 0
		local glow = (if quality >= 1 then CFG.Halo.Strength else 0) * span(t, 0, TIME.Draw) * (1 - span(k, 0, 0.1))
		halo.Visible = glow > 0
		halo.ImageTransparency = 1 - glow
	end

	-- The rim flies apart in its four quarters, behind a ring of light.
	local function drawQuarters(k: number)
		local rule = CFG.Ending.Quarters
		local gone = span(k, rule.From, rule.To)
		local away = easeOut(k / rule.To)
		for index, label in quarters do
			label.Visible = grade >= 1 and k >= 0 and gone < 1
			if not label.Visible then continue end
			local side, down = if index % 2 == 0 then 1 else -1, if index > 2 then 1 else -1
			local rest = layout[1].size / 8 -- a quarter's own centre in the whole ring
			label.Position = UDim2.fromScale(0.5 + side * (rest + away * rule.Away * keptOff(side)), 0.5 + down * (rest + away * rule.Away) + rule.Fall * k * k)
			label.Rotation = side * down * away * rule.Turn
			label.ImageColor3 = if releasedAt then LIT else CLAY
			label.ImageTransparency = gone
		end
		local ringOut = span(k, 0, CFG.Ending.Wave.Time)
		wave.Visible = releasedAt ~= nil and grade >= 2 and k >= 0 and ringOut < 1
		local size = CFG.Ending.Wave.From + (CFG.Ending.Wave.To - CFG.Ending.Wave.From) * easeOut(ringOut)
		wave.Size = UDim2.fromScale(size, size)
		wave.ImageTransparency = CFG.Ending.Wave.Clear + (1 - CFG.Ending.Wave.Clear) * ringOut
	end

	-- The domain's mark: stamped last, left alone when the seal breaks, and the last thing to go.
	local function drawMark(t: number, sinceBreak: number)
		local k = sinceBreak - TIME.Shatter
		local rule = CFG.Ending.Mark
		local size = design.Centre.size / 2 * (1 + CFG.Press * (1 - span(t, TIME.Draw, TIME.Draw + TIME.Press)))
		local breath = if quality == 0 then 0 else 0.35 + 0.3 * math.sin(t * CFG.Shimmer.Breath)
		local tint = LIT:Lerp(PEAK, breath)
		local open = if releasedAt and grade > 0 then easeOut(span(k, 0.05, 0.05 + CFG.Ending.Frame.Time)) else 0
		local frameSize = size * (1 + CFG.Ending.Frame.Open * open)
		local up, gone = 0, 0
		if not releasedAt then
			tint = tint:Lerp(CLAY, span(sinceBreak, 0, TIME.Shatter))
			gone = span(k, 0, rule.Still)
		elseif grade == 0 then
			gone = span(k, 0, rule.Still)
		elseif k > 0 then
			local rise = easeOut(span(k, 0.05, rule.Leave))
			gone = span(k, rule.Leave, rule.Gone)
			up = rule.Rise * rise + rule.Drift * gone
			size *= 1 + rule.Swell * rise
		end
		local frameGone = if releasedAt and grade > 0 then span(k, CFG.Ending.Frame.Fade, CFG.Ending.Frame.Gone) else gone
		frame.Visible = design.Centre.frame ~= nil and t >= TIME.Draw and frameGone < 1
		frame.Size = UDim2.fromScale(frameSize, frameSize)
		frame.Rotation = CFG.Ending.Frame.Turn * open
		frame.ImageColor3 = tint
		frame.ImageTransparency = frameGone
		mark.Visible = t >= TIME.Draw and gone < 1
		mark.Position = UDim2.fromScale(0.5, 0.5 - up)
		mark.Size = UDim2.fromScale(size, size)
		mark.ImageColor3 = tint
		mark.ImageTransparency = gone
		local spark = CFG.Ending.Glint
		local g = (k - rule.Gone + spark.Time / 3) / spark.Time
		glint.Visible = releasedAt ~= nil and grade >= 2 and g > 0 and g < 1
		if glint.Visible then
			local wide = spark.Size * math.sin(g * math.pi)
			glint.Size = UDim2.fromScale(wide, wide)
			glint.Position = UDim2.fromScale(0.5, 0.5 - spark.Above)
		end
	end

	local function drawRelease(r: number)
		burst.Visible = r >= 0 and r < TIME.Burst -- one hard beat, no fade
		local u = span(r, 0, TIME.Flash)
		flash.Visible = r >= 0 and u < 1
		flash.ImageTransparency = u
		local size = CFG.FlashSize * (1 + 0.3 * u)
		flash.Size = UDim2.fromScale(size, size)
	end

	local function moveStrands(r: number)
		local rule = CFG.Strands
		for _, strand in strands do
			local head = strand.part
			local late = math.abs(strand.side) * rule.Stagger
			local u = span(r, late, TIME.Land) ^ 1.3
			local from = strand.from
			if not from then
				-- strands leave the two sides of the mark, as the viewer sees them
				local camera = workspace.CurrentCamera
				local right = if camera then camera.CFrame.RightVector else tip.RightVector
				from = ahead + (right * strand.hand * design.Centre.edge + Vector3.new(0, strand.side * 0.08, 0)) * radius
				strand.from = from
			end
			if u <= 0 or u >= 1 then
				-- landed: the head goes and the tail runs in after it
				head.Transparency = 1
				if u >= 1 then
					head.Position = strand.goal() or strand.last or from
					if r > TIME.Land + 0.03 then strand.trail.Enabled = false end
				end
				continue
			end
			local goal = strand.goal() or strand.last or from
			strand.last = goal
			local lift = math.clamp((goal - from).Magnitude * rule.Lift, 0.3, rule.MostLift)
			local rise = lift * (1 + strand.side * 0.4)
			local middle = (from + goal) / 2 + Vector3.new(0, if strand.low then -rise - math.abs(goal.Y - from.Y) / 2 else rise, 0) + tip.LookVector * lift
			local point = from:Lerp(middle, u):Lerp(middle:Lerp(goal, u), u)
			head.Position = point
			if head.Transparency == 1 then
				-- first frame out: the trail starts here, not where the pool last left it
				strand.trail:Clear()
				strand.trail.Enabled = true
				head.Transparency = 0
			end
		end
	end

	local function drawPulses(r: number)
		local rule = CFG.Pulse
		local u = span(r, TIME.Land, TIME.Land + rule.Time)
		local camera = workspace.CurrentCamera
		for _, pulse in pulses do
			local on = r >= TIME.Land and u < 1
			pulse.label.Visible = on
			if not on then continue end
			local spot = pulse.goal()
			if spot and camera then
				-- a little toward the viewer, so the ring lies over the body and not half inside it
				local toEye = camera.CFrame.Position - spot
				pulse.part.Position = spot + toEye.Unit * math.min(rule.Forward, toEye.Magnitude * 0.5)
			end
			local size = rule.From + (rule.To - rule.From) * easeOut(u)
			pulse.label.Size = UDim2.fromScale(size, size)
			pulse.label.ImageTransparency = u * u
		end
	end

	-- Warm light on the hand, face and chest while the seal hangs; one swell on the wounds as their seams close.
	local function drawLamp(t: number, sinceBreak: number, r: number)
		if not lamp or not glow then return end
		local rule = CFG.Light
		local held = rule.Held * span(t, 0, TIME.Draw)
		if r >= TIME.Land and #lampEnds > 0 then
			local sum, count = Vector3.zero, 0
			for _, goal in lampEnds do
				local spot = goal()
				if spot then
					sum += spot
					count += 1
				end
			end
			if count > 0 then
				local spot = sum / count
				local toTip = tip.Position - spot
				lamp.Position = spot + (if toTip.Magnitude > 0.1 then toTip.Unit * math.min(rule.Off, toTip.Magnitude) else Vector3.zero)
			end
			local u = span(r, TIME.Land, TIME.Land + rule.Time)
			glow.Brightness = rule.Swell * math.sin(u * math.pi) + rule.Held * rule.Dip * (1 - u) ^ 3
			return
		end
		lamp.Position = ahead - Vector3.new(0, rule.Below, 0)
		glow.Brightness = if releasedAt then held * (1 + 0.5 * span(r, 0, 0.06)) * (1 - (1 - rule.Dip) * span(r, 0.12, TIME.Land)) else held * (1 - span(sinceBreak, 0, TIME.Shatter))
	end

	local function moveFlakes(f: number)
		local fade = span(f, CFG.Flakes.Hold, CFG.Flakes.Gone)
		for index, flake in flakes do
			local at = flakeFrom[index] + flakeSpeed[index] * f + Vector3.new(0, -CFG.Flakes.Gravity * f * f, 0)
			local spin = (if index % 2 == 0 then 1 else -1) * (3 + index % 4) * f
			flakeFrames[index] = CFrame.new(at) * CFrame.Angles(spin, spin * 0.7, index)
			flake.Transparency = fade
		end
		if #flakes > 0 then workspace:BulkMoveTo(flakes, flakeFrames, Enum.BulkMoveMode.FireCFrameChanged) end
	end

	local sigil = {} :: Sigil

	function sigil.update(now: number): boolean
		-- it follows the arm until it comes apart; the pieces then fly from where it hung while the arm goes down
		if not brokenAt and now - t0 > options.seconds + TIME.Lost then breakUp(now) end -- the release never came (lost packet)
		local broke = brokenAt
		local sinceBreak = if broke then now - broke else -1
		if sinceBreak < TIME.Shatter then
			local at = options.at()
			if at then hang(at) elseif not broke then return false end
		end
		faceViewer(part, gui)
		drawHoops(now - t0, sinceBreak)
		if sinceBreak < TIME.Shatter then turn.Rotation = CFG.Spin * (now - t0) end
		drawStrokes(now - t0, sinceBreak)
		drawQuarters(sinceBreak - TIME.Shatter)
		drawMark(now - t0, sinceBreak)
		local released = releasedAt
		local r = if released then now - released else -1
		drawRelease(r)
		drawLamp(now - t0, sinceBreak, r)
		if released then
			moveStrands(r)
			drawPulses(r)
		end
		if broke and sinceBreak >= TIME.Shatter then
			if not flakesOut then spawnFlakes() end
			moveFlakes(sinceBreak - TIME.Shatter)
			return sinceBreak < TIME.Shatter + CFG.Flakes.Gone
		end
		return true
	end

	-- The spell lands: a starburst, strands to each end, a ring where they arrive.
	function sigil.release(now: number, ends: { End }, low: { [End]: boolean }?)
		if brokenAt or #ends == 0 then return end
		releasedAt = now
		lampEnds = ends
		breakUp(now)
		t0 = math.min(t0, now - TIME.Draw - TIME.Press) -- a Start that never arrived: the sigil is whole at once
		local at = options.at()
		if at then hang(at) end
		local count = CFG.Strands.Count[quality] or 0
		for index = 1, count do
			local head = strandPool:take() :: Part
			head.Transparency = 1
			head.Position = ahead
			head.Color = THREAD:Lerp(peakOf(THREAD), 0.5)
			local goal = ends[(index - 1) % #ends + 1]
			local tail = head:FindFirstChild("Tail") :: Trail
			tail.Color = ColorSequence.new(THREAD)
			head.Parent = options.parent
			table.insert(strands, {
				part = head,
				trail = tail,
				goal = goal,
				low = low ~= nil and low[goal] == true,
				hand = if index % 2 == 0 then 1 else -1,
				side = if count > 1 then (index - 1) / (count - 1) * 2 - 1 else 0,
			})
		end
		for index = 1, math.min(#ends, CFG.Pulse.Most) do
			local ring = pulsePool:take() :: Part
			local ringGui = ring:FindFirstChild("Gui") :: BillboardGui
			local label = ringGui:FindFirstChild("Ring") :: ImageLabel
			ringGui.Size = UDim2.fromScale(1, 1)
			ringGui.MaxDistance = SpellData.Fx.MaxDistance
			label.Position = UDim2.fromScale(0.5, 0.5)
			label.Rotation = index * 77
			showCell(label, "Pulse", LIT)
			label.Visible = false
			ring.Parent = options.parent
			table.insert(pulses, { part = ring, label = label, goal = ends[index] })
		end
	end

	-- The cast was broken: the clay just splits and falls.
	function sigil.crumble(now: number)
		breakUp(now)
	end

	function sigil.ended(): (number?, number?)
		return releasedAt, brokenAt
	end

	function sigil.cleanup()
		if counted then ending -= 1 end
		counted = false
		motes.Rate = 0
		motes:Clear()
		sigilPool:give(part)
		markPool:give(markPart)
		if lamp and glow then
			lampsLit -= 1
			glow.Brightness = 0
			lampPool:give(lamp)
			lamp, glow = nil, nil
		end
		for _, hoop in hoops do
			hoopPool:give(hoop.part)
		end
		for _, strand in strands do
			strand.trail.Enabled = false
			strand.trail:Clear()
			strandPool:give(strand.part)
		end
		for _, pulse in pulses do
			pulsePool:give(pulse.part)
		end
		for _, flake in flakes do
			flakePool:give(flake)
		end
	end

	return sigil
end

return Sigils

-- Elysium: MendSigil installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[MendSigilInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.SigilFX', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.WoundPieceData', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: shapes of the damage pieces (made by roblox/models/wounds/pieces.py, do not edit): size, middle, bones, where stitches cross.
-- Dependencies: none.
-- Public: WoundPieceData[piece] = { Size, Middle, Bones = { { name, x, y, shut, high } }, Seam = { { x, y, up, down } }, Flap = { x, y, shut } }.
-- Studs for a tear one stud long; x along it, y up, z out. shut = how far a bone moves along y to close the tear there, high = how far the edge stands up.

return {
	TornClothEdge = {
		Size = Vector3.new(1, 0.4675, 0.053), Middle = Vector3.new(0, 0.1266, 0.0265),
		Bones = {
			{ "Rest", 0, 0, 0, 0 },
			{ "U1", -0.41, 0.0407, -0.0206, 0.0255 },
			{ "U2", -0.29, 0.064, -0.0371, 0.0354 },
			{ "U3", -0.17, 0.088, -0.0551, 0.0401 },
			{ "U4", -0.06, 0.1936, -0.1612, 0.0418 },
			{ "U5", 0.05, 0.2807, -0.2476, 0.0419 },
			{ "U6", 0.15, 0.2054, -0.1675, 0.0405 },
			{ "U7", 0.25, 0.0676, -0.0324, 0.0373 },
			{ "U8", 0.4, 0.0457, -0.022, 0.0267 },
			{ "L1", -0.41, -0.0049, 0.025, 0.0255 },
			{ "L2", -0.29, -0.0003, 0.0273, 0.0354 },
			{ "L3", -0.17, -0.0173, 0.0503, 0.0401 },
			{ "L4", -0.06, -0.0112, 0.0437, 0.0418 },
			{ "L5", 0.05, -0.015, 0.0481, 0.0419 },
			{ "L6", 0.15, -0.0163, 0.0543, 0.0405 },
			{ "L7", 0.25, -0.0002, 0.0354, 0.0373 },
			{ "L8", 0.4, 0.0014, 0.0223, 0.0267 },
		},
		Seam = {
			{ -0.44, 0.0168, 0.0131, 0.0197 },
			{ -0.4, 0.021, 0.018, 0.0224 },
			{ -0.36, 0.0237, 0.0255, 0.0234 },
			{ -0.32, 0.0256, 0.0308, 0.037 },
			{ -0.28, 0.0274, 0.0395, 0.0354 },
			{ -0.24, 0.0295, 0.0461, 0.0358 },
			{ -0.2, 0.032, 0.0344, 0.0297 },
			{ -0.16, 0.0331, 0.0662, 0.0553 },
			{ -0.12, 0.0332, 0.0741, 0.037 },
			{ -0.08, 0.0328, 0.1479, 0.0548 },
			{ -0.04, 0.0322, 0.1449, 0.0493 },
			{ 0, 0.0319, 0.247, 0.0535 },
			{ 0.04, 0.0327, 0.2916, 0.0476 },
			{ 0.08, 0.0346, 0.1641, 0.0452 },
			{ 0.12, 0.0367, 0.2019, 0.0518 },
			{ 0.16, 0.0382, 0.1428, 0.0618 },
			{ 0.2, 0.0382, 0.084, 0.0245 },
			{ 0.24, 0.0359, 0.055, 0.038 },
			{ 0.28, 0.0332, 0.0323, 0.0415 },
			{ 0.32, 0.0305, 0.0306, 0.0234 },
			{ 0.36, 0.0274, 0.023, 0.0241 },
			{ 0.4, 0.0236, 0.022, 0.0223 },
			{ 0.44, 0.0189, 0.015, 0.014 },
		},
		Flap = { 0.05, -0.015, 0.0481 },
	},
	TornClothHole = {
		Size = Vector3.new(1, 0.3094, 0.006), Middle = Vector3.new(0, 0.126, 0.007),
		Bones = {
			{ "Rest", 0, 0, 0, 0 },
			{ "U1", -0.41, 0.0407, -0.0206, 0 },
			{ "U2", -0.29, 0.064, -0.0371, 0 },
			{ "U3", -0.17, 0.088, -0.0551, 0 },
			{ "U4", -0.06, 0.1936, -0.1612, 0 },
			{ "U5", 0.05, 0.2807, -0.2476, 0 },
			{ "U6", 0.15, 0.2054, -0.1675, 0 },
			{ "U7", 0.25, 0.0676, -0.0324, 0 },
			{ "U8", 0.4, 0.0457, -0.022, 0 },
			{ "L1", -0.41, -0.0049, 0.025, 0 },
			{ "L2", -0.29, -0.0003, 0.0273, 0 },
			{ "L3", -0.17, -0.0173, 0.0503, 0 },
			{ "L4", -0.06, -0.0112, 0.0437, 0 },
			{ "L5", 0.05, -0.015, 0.0481, 0 },
			{ "L6", 0.15, -0.0163, 0.0543, 0 },
			{ "L7", 0.25, -0.0002, 0.0354, 0 },
			{ "L8", 0.4, 0.0014, 0.0223, 0 },
		},
	},
	TornClothFlap = {
		Size = Vector3.new(0.45, 0.2053, 0.0991), Middle = Vector3.new(0.005, -0.0652, 0.0574),
	},
	TornLeatherEdge = {
		Size = Vector3.new(1, 0.3306, 0.0437), Middle = Vector3.new(0, 0.0913, 0.0218),
		Bones = {
			{ "Rest", 0, 0, 0, 0 },
			{ "U1", -0.41, 0.0281, -0.0191, 0.0219 },
			{ "U2", -0.29, 0.0554, -0.0266, 0.0303 },
			{ "U3", -0.21, 0.0713, -0.035, 0.0333 },
			{ "U4", -0.125, 0.1369, -0.1014, 0.0352 },
			{ "U5", -0.04, 0.1917, -0.1601, 0.0359 },
			{ "U6", 0.055, 0.1503, -0.1187, 0.0359 },
			{ "U7", 0.15, 0.0706, -0.0371, 0.0348 },
			{ "U8", 0.4, 0.0248, -0.0188, 0.0229 },
			{ "L1", -0.41, -0.0044, 0.0135, 0.0219 },
			{ "L2", -0.29, 0.0016, 0.0272, 0.0303 },
			{ "L3", -0.21, 0.0092, 0.0271, 0.0333 },
			{ "L4", -0.125, 0.0006, 0.0348, 0.0352 },
			{ "L5", -0.04, -0.0068, 0.0385, 0.0359 },
			{ "L6", 0.055, -0.0041, 0.0357, 0.0359 },
			{ "L7", 0.15, -0.0034, 0.037, 0.0348 },
			{ "L8", 0.4, -0.0095, 0.0155, 0.0229 },
		},
		Seam = {
			{ -0.44, 0.0045, 0.0128, 0.0108 },
			{ -0.4, 0.0107, 0.0194, 0.0152 },
			{ -0.36, 0.0175, 0.0222, 0.0186 },
			{ -0.32, 0.0243, 0.0299, 0.0206 },
			{ -0.28, 0.0302, 0.0279, 0.0274 },
			{ -0.24, 0.0345, 0.0311, 0.0333 },
			{ -0.2, 0.0366, 0.0524, 0.032 },
			{ -0.16, 0.0366, 0.0777, 0.0364 },
			{ -0.12, 0.0353, 0.1096, 0.0347 },
			{ -0.08, 0.0333, 0.1555, 0.0424 },
			{ -0.04, 0.0316, 0.1601, 0.0385 },
			{ 0, 0.0309, 0.1349, 0.0298 },
			{ 0.04, 0.0313, 0.1297, 0.0405 },
			{ 0.08, 0.0323, 0.1021, 0.0355 },
			{ 0.12, 0.0332, 0.0622, 0.0378 },
			{ 0.16, 0.0336, 0.0416, 0.038 },
			{ 0.2, 0.0329, 0.0321, 0.0368 },
			{ 0.24, 0.0307, 0.0335, 0.027 },
			{ 0.28, 0.0262, 0.033, 0.0289 },
			{ 0.32, 0.0201, 0.0331, 0.0233 },
			{ 0.36, 0.0131, 0.0234, 0.0232 },
			{ 0.4, 0.006, 0.0188, 0.0155 },
			{ 0.44, -0.0003, 0.0124, 0.0107 },
		},
		Flap = { -0.04, -0.0068, 0.0385 },
	},
	TornLeatherHole = {
		Size = Vector3.new(1, 0.2049, 0.006), Middle = Vector3.new(0, 0.0893, 0.007),
		Bones = {
			{ "Rest", 0, 0, 0, 0 },
			{ "U1", -0.41, 0.0281, -0.0191, 0 },
			{ "U2", -0.29, 0.0554, -0.0266, 0 },
			{ "U3", -0.21, 0.0713, -0.035, 0 },
			{ "U4", -0.125, 0.1369, -0.1014, 0 },
			{ "U5", -0.04, 0.1917, -0.1601, 0 },
			{ "U6", 0.055, 0.1503, -0.1187, 0 },
			{ "U7", 0.15, 0.0706, -0.0371, 0 },
			{ "U8", 0.4, 0.0248, -0.0188, 0 },
			{ "L1", -0.41, -0.0044, 0.0135, 0 },
			{ "L2", -0.29, 0.0016, 0.0272, 0 },
			{ "L3", -0.21, 0.0092, 0.0271, 0 },
			{ "L4", -0.125, 0.0006, 0.0348, 0 },
			{ "L5", -0.04, -0.0068, 0.0385, 0 },
			{ "L6", 0.055, -0.0041, 0.0357, 0 },
			{ "L7", 0.15, -0.0034, 0.037, 0 },
			{ "L8", 0.4, -0.0095, 0.0155, 0 },
		},
	},
	TornLeatherFlap = {
		Size = Vector3.new(0.39, 0.1047, 0.052), Middle = Vector3.new(0.025, -0.0333, 0.0322),
	},
	SplitPlateEdge = {
		Size = Vector3.new(1, 0.3352, 0.1697), Middle = Vector3.new(0, 0.0664, 0.0848),
		Bones = {
			{ "Rest", 0, 0, 0, 0 },
			{ "U1", -0.41, 0.0355, -0.0228, 0.0243 },
			{ "U2", -0.29, 0.0557, -0.0399, 0.0337 },
			{ "U3", -0.025, 0.0791, -0.0562, 0.04 },
			{ "U4", 0.0475, 0.1241, -0.1011, 0.0682 },
			{ "U5", 0.12, 0.1321, -0.1089, 0.1692 },
			{ "U6", 0.15, 0.1025, -0.0794, 0.0669 },
			{ "U7", 0.18, 0.0685, -0.0458, 0.0379 },
			{ "U8", 0.4, 0.0347, -0.0237, 0.0254 },
			{ "L1", -0.41, -0.009, 0.0217, 0.0243 },
			{ "L2", -0.29, -0.0163, 0.0321, 0.0337 },
			{ "L3", -0.025, -0.0293, 0.0522, 0.04 },
			{ "L4", 0.0475, -0.028, 0.0511, 0.0399 },
			{ "L5", 0.12, -0.0217, 0.0449, 0.0392 },
			{ "L6", 0.15, -0.0221, 0.0452, 0.0386 },
			{ "L7", 0.18, -0.0145, 0.0372, 0.0379 },
			{ "L8", 0.4, -0.0113, 0.0223, 0.0254 },
		},
		Seam = {
			{ -0.44, 0.0111, 0.0166, 0.0175 },
			{ -0.4, 0.0131, 0.0257, 0.0219 },
			{ -0.36, 0.0144, 0.0309, 0.0315 },
			{ -0.32, 0.0153, 0.0387, 0.0361 },
			{ -0.28, 0.016, 0.0421, 0.0337 },
			{ -0.24, 0.017, 0.051, 0.0393 },
			{ -0.2, 0.0185, 0.0498, 0.0384 },
			{ -0.16, 0.0198, 0.0535, 0.0466 },
			{ -0.12, 0.0211, 0.0513, 0.0426 },
			{ -0.08, 0.0221, 0.0569, 0.0587 },
			{ -0.04, 0.0227, 0.0563, 0.0507 },
			{ 0, 0.0229, 0.0771, 0.0392 },
			{ 0.04, 0.023, 0.1037, 0.0443 },
			{ 0.08, 0.0232, 0.1115, 0.0523 },
			{ 0.12, 0.0232, 0.1089, 0.0449 },
			{ 0.16, 0.023, 0.0769, 0.0411 },
			{ 0.2, 0.0223, 0.0427, 0.0374 },
			{ 0.24, 0.0209, 0.0499, 0.0446 },
			{ 0.28, 0.019, 0.0446, 0.0363 },
			{ 0.32, 0.0166, 0.0381, 0.0335 },
			{ 0.36, 0.0139, 0.032, 0.0275 },
			{ 0.4, 0.011, 0.0237, 0.0223 },
			{ 0.44, 0.008, 0.0163, 0.0158 },
		},
		Flap = { 0.12, -0.0217, 0.0449 },
	},
	PuncturedPlate = {
		Size = Vector3.new(0.7904, 0.7824, 0.1338), Middle = Vector3.new(-0.0036, -0.0048, 0.0679),
	},
	InjuryInkLine = {
		Size = Vector3.new(1, 0.0575, 0.004), Middle = Vector3.new(0, 0.0385, 0.002),
	},
	InjuryInkDot = {
		Size = Vector3.new(0.8953, 0.6076, 0.004), Middle = Vector3.new(0.0595, -0.0242, 0.002),
	},
	GoldStitch = {
		Size = Vector3.new(0.1345, 1.0085, 0.1349), Middle = Vector3.new(0.0355, -0.0001, 0.0805),
	},
	GoldRing = {
		Size = Vector3.new(1.04, 1.04, 0.0346), Middle = Vector3.new(0, 0, 0),
	},
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.WoundPieces', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: damage with real depth on hurt bodies (torn cloth and leather, split plate, a flat ink line on skin) and the golden thread that sews it shut (client).
-- Dependencies: ElysiumTheme, ObjectPool, SpellData (Fx.Mend.Pieces), WoundPieceData, the MeshParts in ReplicatedStorage.WoundPieceMeshes (made by the installer).
-- Public: ready() -> boolean, new(options) -> Wound { place(rel), draw(since?), light(color, settle), hide(amount), cleanup(), parts }, pooled().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = (require :: any)(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local SpellData = (require :: any)(ReplicatedStorage:WaitForChild("SpellData"))
local Data = (require :: any)(ReplicatedStorage:WaitForChild("WoundPieceData"))

local CFG = SpellData.Fx.Mend.Pieces
local TIME = CFG.Time

-- Curve: how the surface under the piece falls away to the sides, for round armour. (offset across, offset up) -> studs further in.
type Curve = (number, number) -> number
export type Options = {
	kind: string, -- a key of CFG.Kinds
	length: number, -- studs along the damage
	host: BasePart, -- what it is welded to
	parent: Instance,
	tint: Color3, -- the worn material's colour
	skin: Color3, -- what shows through the hole
	quality: number,
	turn: number, -- degrees, as placed: only read to follow a Curve
	healing: boolean, -- false = it is only shown open: no thread is taken from the pool
	curve: Curve?,
}
export type Wound = {
	place: (rel: CFrame) -> (),
	draw: (since: number?) -> (), -- seconds since the thread reached it; nil = open
	light: (color: Color3, settle: Color3) -> (), -- a spell heals it: the thread glows in the spell's colour, then cools. Without it the thread is plain
	hide: (amount: number) -> (), -- 0 shown .. 1 hidden on this client, with the body part it sits on (first person)
	cleanup: () -> (),
	parts: number,
}
type Rest = { bone: Bone, x: number, y: number, shut: number, high: number, back: CFrame } -- back: from the piece's axes into the bone's own
type Piece = { part: MeshPart, weld: Weld, name: string, middle: Vector3, rests: { Rest } }

local Wounds = {}
local pools: { [string]: any } = {}
local lampPool: any = nil
local lampsLit = 0
local folder: Instance? = nil

local function ease(u: number): number
	return u * u * (3 - 2 * u)
end

local function span(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

-- Hand sewing is never even: -1 to 1, the same for a stitch every frame.
local function uneven(index: number, salt: number): number
	return math.sin(index * 12.9898 + salt * 78.233)
end

local function lit(key: string | Color3): Color3
	return if type(key) == "string" then Theme.Color[key] else key
end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
-- True once every mesh is in the place; until then the drawn sheets of SpellData stand in.
function Wounds.ready(): boolean
	if folder and folder.Parent then return true end
	local found = ReplicatedStorage:FindFirstChild(CFG.Folder)
	if not found then return false end
	for name in Data do
		if not found:FindFirstChild(name) then return false end
	end
	folder = found
	return true
end

local function poolOf(name: string): any
	local pool = pools[name]
	if not pool then
		pool = ObjectPool.new(function(): Instance
			local part = ((folder :: Instance):FindFirstChild(name) :: MeshPart):Clone()
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			part.CastShadow = false
			local weld = Instance.new("Weld")
			weld.Name = "Hold"
			weld.Parent = part
			return part
		end, CFG.Spare)
		pools[name] = pool
	end
	return pool
end

-- A piece at `scale`. Bones do not follow a part's size by themselves, so their resting places are scaled with it.
-- They keep the rotation they were imported with: the mesh is bound to it.
local function take(name: string, scale: Vector3, options: Options, tint: Color3, material: Enum.Material): Piece
	local data = Data[name]
	local part = poolOf(name):take() :: MeshPart
	part.Size = data.Size * scale
	part.Color = tint
	part.Material = material
	part.Transparency = 0
	local rests: { Rest } = {}
	local template = (folder :: Instance):FindFirstChild(name) :: MeshPart
	for _, entry in data.Bones or {} do
		local bone = part:FindFirstChild(entry[1]) :: Bone?
		local still = template:FindFirstChild(entry[1]) :: Bone?
		if bone and still then
			local turned = still.CFrame.Rotation
			bone.CFrame = CFrame.new((Vector3.new(entry[2], entry[3], 0) - data.Middle) * scale) * turned
			bone.Transform = CFrame.identity
			table.insert(rests, { bone = bone, x = entry[2], y = entry[3], shut = entry[4] * scale.Y, high = entry[5] * scale.Z, back = turned:Inverse() })
		end
	end
	local weld = part:FindFirstChild("Hold") :: Weld
	weld.Part0 = options.host
	weld.Part1 = part
	part.Parent = options.parent
	return { part = part, weld = weld, name = name, middle = data.Middle * scale, rests = rests }
end

local function give(piece: Piece)
	piece.weld.Part0 = nil
	piece.part.LocalTransparencyModifier = 0
	poolOf(piece.name):give(piece.part)
end

---------------------------------------------------------------------------
-- The light at the needle
---------------------------------------------------------------------------
local function takeLamp(options: Options): (Part?, Weld?)
	if options.quality < CFG.LampFrom or lampsLit >= CFG.Lamps then return nil, nil end
	lampPool = lampPool or ObjectPool.new(function(): Instance
		local part = Instance.new("Part")
		part.Name = "Needle"
		part.Shape = Enum.PartType.Ball
		part.Material = Enum.Material.Neon
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		part.Size = Vector3.one * CFG.Needle
		local light = Instance.new("PointLight")
		light.Name = "Light"
		light.Shadows = false
		light.Range = CFG.LampRange
		light.Parent = part
		local weld = Instance.new("Weld")
		weld.Name = "Hold"
		weld.Parent = part
		return part
	end, CFG.Lamps)
	lampsLit += 1
	local part = lampPool:take() :: Part
	local weld = part:FindFirstChild("Hold") :: Weld
	weld.Part0 = options.host
	weld.Part1 = part
	part.Transparency = 1
	part.Parent = options.parent
	return part, weld
end

---------------------------------------------------------------------------
-- One wound
---------------------------------------------------------------------------
-- The seam's place and its open height above and below, at x (shares of the length) along it.
local function seamAt(seam: { { number } }, x: number): (number, number, number)
	for index = 2, #seam do
		local a, b = seam[index - 1], seam[index]
		if x <= b[1] or index == #seam then
			local k = math.clamp((x - a[1]) / (b[1] - a[1]), 0, 1)
			return a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, a[4] + (b[4] - a[4]) * k
		end
	end
	return 0, 0, 0
end

function Wounds.new(options: Options): Wound
	local kind = CFG.Kinds[options.kind]
	local length, quality = options.length, options.quality
	local even = Vector3.one * length
	local turn = math.rad(options.turn)
	local curve: Curve = options.curve or function(): number
		return 0
	end
	-- how far the surface has fallen away under a point of the damage's own plane
	local function fall(x: number, y: number): number
		return -curve(x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn))
	end
	local settle: Color3 = lit(CFG.Settle)
	local color, hot, glows = settle, settle, false -- gold light belongs to Mend: a wound that heals by itself gets the plain thread
	local material: Enum.Material = kind.Material or Enum.Material.SmoothPlastic

	local bent: { Piece } = {} -- pieces with bones: edge and hole
	local edge = if kind.Edge then take(kind.Edge, even, options, options.tint:Lerp(Color3.new(1, 1, 1), kind.Lighten or 0), material) else nil
	if edge then table.insert(bent, edge) end
	if kind.Hole then table.insert(bent, take(kind.Hole, even, options, kind.Inside or options.skin:Lerp(Color3.new(0, 0, 0), CFG.HoleShade), Enum.Material.SmoothPlastic)) end
	local flap = if kind.Flap and quality >= CFG.FlapFrom then take(kind.Flap, even, options, options.tint, material) else nil
	local seam: { { number } }? = if kind.Edge then Data[kind.Edge].Seam else nil
	local flapAt: { number }? = if kind.Edge then Data[kind.Edge].Flap else nil

	-- the flat ink on skin, bare or seen through the hole
	local ink: Piece? = nil
	local inkRel = CFrame.identity
	if kind.Ink and quality >= (if kind.Edge then CFG.FlapFrom else 0) then
		local share: number = kind.InkShare or 1
		ink = take(kind.Ink, Vector3.new(length * share, length * share * (kind.InkTall or 1), 1), options, options.skin:Lerp(lit(CFG.Ink), CFG.InkDark), Enum.Material.SmoothPlastic)
		if kind.Edge and flapAt then inkRel = CFrame.new(flapAt[1] * length, (flapAt[2] + kind.InkUp) * length, CFG.InkLift) * CFrame.Angles(0, 0, math.rad(8)) end
	end

	local stitches: { Piece } = {}
	local count = if options.healing and kind.Stitches then CFG.Stitches[quality] or 0 else 0
	if kind.Stitches then count = math.min(count, math.max(2, math.ceil(length / CFG.StitchGap))) end
	local thin = math.clamp(length / 0.8, 0.55, 1.25) -- a small cut is sewn with a finer thread
	for _ = 1, count do
		local stitch = take("GoldStitch", even, options, color, Enum.Material.SmoothPlastic)
		stitch.part.Transparency = 1
		table.insert(stitches, stitch)
	end
	local ring = if options.healing and kind.Ring then take("GoldRing", even, options, color, Enum.Material.SmoothPlastic) else nil
	if ring then ring.part.Transparency = 1 end
	local lamp: Part?, lampWeld: Weld? = nil, nil

	local base = CFrame.identity
	local wound = { parts = #bent + #stitches + (if flap then 1 else 0) + (if ink then 1 else 0) + (if ring then 1 else 0) } :: any

	local function bend(shut: (x: number) -> number)
		for _, piece in bent do
			for _, rest in piece.rests do
				local k = shut(rest.x)
				local moved = rest.shut * k
				-- a raised edge sinks into the surface as it meets the other one, so a closed seam is a thin line
				rest.bone.Transform = CFrame.new(rest.back * Vector3.new(0, moved, fall(rest.x * length, rest.y * length + moved) - (kind.Sink or CFG.EdgeSink) * rest.high * k))
			end
			if #piece.rests == 0 then
				-- a mesh that came in without bones still closes, all at once
				local data = Data[piece.name]
				piece.part.Size = data.Size * Vector3.new(length, length * math.max(0.04, 1 - shut(0)), length)
			end
		end
	end

	local function fold(shut: number)
		if not flap or not flapAt then return end
		local x, y = flapAt[1] * length, (flapAt[2] + flapAt[3] * shut) * length
		local hinge = CFrame.new(x, y, fall(x, y) + CFG.FlapLift * length * shut) * CFrame.Angles(-CFG.FlapTurn * shut, 0, 0)
		flap.weld.C0 = base * hinge * CFrame.new(flap.middle)
	end

	local function open()
		bend(function(): number
			return 0
		end)
		fold(0)
		for _, piece in bent do
			piece.part.Transparency = 0
		end
		if flap then flap.part.Transparency = 0 end
		if ink then ink.part.Transparency = 0 end
		for _, stitch in stitches do
			stitch.part.Transparency = 1
		end
		if ring then ring.part.Transparency = 1 end
		if lamp then
			lamp.Transparency = 1;
			(lamp:FindFirstChild("Light") :: PointLight).Brightness = 0
		end
	end

	function wound.place(rel: CFrame)
		base = rel
		for _, piece in bent do
			piece.weld.C0 = base * CFrame.new(piece.middle)
		end
		if ink then ink.weld.C0 = base * inkRel * CFrame.new(ink.middle) end
		if ring then ring.weld.C0 = base * CFrame.new(0, 0, CFG.InkLift) end
		fold(0)
	end

	function wound.light(shine: Color3, cooled: Color3)
		if not options.healing or glows then return end
		color, settle, glows = shine, cooled, true
		hot = color:Lerp(Color3.new(1, 1, 1), CFG.HotWhite)
		lamp, lampWeld = takeLamp(options)
		if ring then ring.part.Material = Enum.Material.Neon end
	end

	function wound.draw(since: number?)
		if not since or since < 0 then
			open()
			return
		end
		local front = -0.65 + 1.3 * ease(span(since, TIME.Shut[1], TIME.Shut[2])) -- runs along the seam from one end to the other
		local function shut(x: number): number
			return ease(span(front - x, -0.025, 0.21))
		end
		bend(shut)
		if flapAt then fold(shut(flapAt[1])) end
		local gone = span(since, TIME.Gone[1], TIME.Gone[2])
		for index, piece in bent do
			-- the layer behind goes as soon as the seam is shut, or a speck of it shows between the edges
			piece.part.Transparency = if index == 2 then span(since, TIME.HoleGone[1], TIME.HoleGone[2]) else gone
		end
		if flap then flap.part.Transparency = span(since, TIME.FlapGone[1], TIME.FlapGone[2]) end
		if ink then
			local closed = span(since, TIME.Shut[1], TIME.Shut[2])
			if kind.Edge then
				ink.part.Transparency = span(since, 0, TIME.Shut[2] / 2)
			else
				-- bare skin: the line pales into a faint scar, then nothing
				ink.part.Color = options.skin:Lerp(lit(CFG.Ink), CFG.InkDark * (1 - closed)):Lerp(Color3.new(1, 1, 1), CFG.Scar * closed)
				ink.part.Transparency = 0.45 * closed + 0.55 * span(since, TIME.Sink[1], TIME.Sink[2])
			end
		end

		local cooled, sunk = span(since, TIME.Cool[1], TIME.Cool[2]), ease(span(since, TIME.Sink[1], TIME.Sink[2]))
		local flash = math.max(0, 1 - math.abs(since - TIME.Flash) / TIME.FlashWide)
		-- it cools from the pale peak: straight from gold to verdigris would pass through olive
		local shade = color:Lerp(hot, if since > TIME.Flash then 1 else math.max(flash, 0.3 * (1 - span(since, 0.5, TIME.Flash)))):Lerp(settle, cooled)
		local head = 1 - (1 - span(since, 0, TIME.Run)) ^ 3
		local tipX, tipY = 0, 0
		for index, stitch in stitches do
			local at = (index - 0.5) / count
			local x = (at - 0.5) * CFG.StitchSpread
			local y, up, down = 0, kind.Reach or 0.05, kind.Reach or 0.05
			if seam then y, up, down = seamAt(seam, x) end
			local k = shut(x)
			local top, bottom = up * (1 - k) + CFG.StitchOver, down * (1 - k) + CFG.StitchOver
			local tall = (top + bottom) * length * (1 + CFG.StitchVary * uneven(index, 1))
			local middle = (y + (top - bottom) / 2) * length
			if head * count >= index - 1 then tipX, tipY = x * length, middle + tall * (0.5 - (head * count - index + 1)) * (if index % 2 == 0 then -1 else 1) end
			local laid = span(head * count, index - 1, index)
			local part = stitch.part
			part.Transparency = if laid <= 0 then 1 else sunk
			if laid > 0 and sunk < 1 then
				local size = Data.GoldStitch.Size
				-- it grows over the gap behind the needle, stands loose, then lies tight on the closed seam
				local proud = (0.35 + 0.65 * (1 - k)) * (1 - 0.7 * sunk)
				local high = math.max(size.Z * tall * proud, CFG.StitchThick)
				part.Size = Vector3.new(CFG.StitchWide * thin, size.Y * tall * laid, high)
				part.Color = shade
				part.Material = if glows and cooled < 0.6 then Enum.Material.Neon else Enum.Material.SmoothPlastic
				stitch.weld.C0 = base * CFrame.new(x * length, middle, fall(x * length, middle) + high / 2 - CFG.SinkDeep * sunk) * CFrame.Angles(0, 0, -math.rad(CFG.StitchLean * (1 + uneven(index, 2))))
			end
		end

		if ring then
			-- drawn together over a bruise: the dark goes with it
			local pull = ease(span(since, TIME.Ring[1], TIME.Ring[2]))
			local wide = length * math.max(0.06, 1.1 * (1 - pull))
			local size = Data.GoldRing.Size
			ring.part.Size = Vector3.new(size.X * wide, size.Y * wide, size.Z * length * 0.5)
			ring.part.Color = shade
			ring.part.Transparency = 1 - span(since, 0, 0.12) * (1 - span(since, TIME.Ring[2] - 0.1, TIME.Ring[2] + 0.05))
		end

		if lamp and lampWeld then
			local sewing = since < TIME.Run and #stitches > 0
			lamp.Color = hot
			lamp.Transparency = if sewing then CFG.NeedleSoft else 1
			lampWeld.C0 = base * CFrame.new(tipX, tipY, fall(tipX, tipY) + CFG.NeedleUp)
			local light = lamp:FindFirstChild("Light") :: PointLight
			light.Color = color
			-- one soft swell as it closes, no flicker
			light.Brightness = CFG.LampLight * (span(since, 0, 0.1) * (1 - span(since, TIME.Flash - 0.05, TIME.Flash + 0.3)) * 0.5 + flash * 0.5)
		end
	end

	function wound.hide(amount: number)
		for _, list in { bent, stitches } do
			for _, piece in list do
				piece.part.LocalTransparencyModifier = amount
			end
		end
		for _, piece in { flap or false, ink or false, ring or false } do
			if piece then piece.part.LocalTransparencyModifier = amount end
		end
	end

	function wound.cleanup()
		for _, piece in bent do
			give(piece)
		end
		for _, stitch in stitches do
			give(stitch)
		end
		if flap then give(flap) end
		if ink then give(ink) end
		if ring then give(ring) end
		if lamp and lampWeld then
			lampWeld.Part0 = nil
			lampPool:give(lamp)
			lampsLit -= 1
			lamp = nil
		end
		table.clear(bent)
		table.clear(stitches)
		flap, ink, ring = nil, nil, nil
	end

	return wound
end

function Wounds.pooled(): number
	local total = if lampPool then lampPool:size() else 0
	for _, pool in pools do
		total += pool:size()
	end
	return total
end

return Wounds
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.MendBody', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how the bodies move in a healing cast: the caster behind the seal, the healed player as the wounds close. Keys made by roblox/tools/animlab/mend.luau.
-- Dependencies: none. Angles are WeaponAnims degrees; seconds from the start of the cast (release 0.9, thread lands 1.2).
-- Public: MendBody.caster(t, right) -> (cast pose, weight, added pose, drop), MendBody.healed(t) -> (added pose, drop), MendBody.Release, .Hold, .Over.

type Pose = { [string]: { number } }
type Key = { [string]: any }

local KEYS: { [string]: { Key } } = {
	Caster = { -- t, joints added to the stance; LS/LE/LW are absolute, weight Hold; Drop in studs
		{ t = 0.00, R = { 0, 0, 0 }, W = { 0, 0, 0 }, N = { 0, 0, 0 }, RS = { 0, 0, 0 }, RE = { 0, 0, 0 }, LS = { 117.0, 0, -0.0 }, Hold = 0, Drop = 0.00 }, -- arm 27.0 deg up, -0.0 aside
		{ t = 0.14, R = { -2, -4, 0 }, W = { -5, -12, 0 }, N = { 2, 13, 0 }, RS = { -14, 0, 14 }, RE = { 14, 0, 0 }, LS = { 124.0, 0, -27.7 }, Hold = 1, Drop = 0.14 }, -- arm 27.0 deg up, 12 aside
		{ t = 0.55, R = { 0, -3, 0 }, W = { 4, -9, 0 }, N = { 6, 10, 0 }, RS = { -24, 0, 20 }, RE = { 26, 0, 0 }, LS = { 113.0, 0, -23.8 }, Hold = 1, Drop = 0.03 }, -- arm 27.0 deg up, 12 aside
		{ t = 0.84, R = { 1, -4, 0 }, W = { 6, -11, 0 }, N = { 5, 12, 0 }, RS = { -28, 0, 22 }, RE = { 30, 0, 0 }, LS = { 110.0, 0, -26.8 }, Hold = 1, Drop = 0.00 }, -- arm 27.0 deg up, 12 aside
		{ t = 0.94, R = { -4, -7, 0 }, W = { -9, -17, 0 }, N = { 6, 20, 0 }, RS = { -36, 0, 26 }, RE = { 18, 0, 0 }, LS = { 130.1, 0, -35.2 }, Hold = 1, Drop = 0.20 }, -- arm 27.0 deg up, 12 aside
		{ t = 1.20, R = { -3, -6, 0 }, W = { -6, -14, 0 }, N = { 5, 17, 0 }, RS = { -30, 0, 22 }, RE = { 20, 0, 0 }, LS = { 126.1, 0, -31.5 }, Hold = 1, Drop = 0.16 }, -- arm 27.0 deg up, 12 aside
		{ t = 1.65, R = { -2, -4, 0 }, W = { -4, -8, 0 }, N = { 2, 10, 0 }, RS = { -18, 0, 16 }, RE = { 16, 0, 0 }, LS = { 123.0, 0, -23.8 }, Hold = 1, Drop = 0.12 }, -- arm 27.0 deg up, 12 aside
		{ t = 2.00, R = { -2, 0, 0 }, W = { -8, 2, 0 }, N = { -10, -2, 0 }, RS = { -6, 0, 8 }, RE = { 8, 0, 0 }, LS = { 127.0, 0, 1.9 }, Hold = 0, Drop = 0.10 }, -- arm 27.0 deg up, -0.0 aside
		{ t = 2.35, R = { 0, 0, 0 }, W = { 0, 0, 0 }, N = { 0, 0, 0 }, RS = { 0, 0, 0 }, RE = { 0, 0, 0 }, LS = { 117.0, 0, -0.0 }, Hold = 0, Drop = 0.00 }, -- arm 27.0 deg up, -0.0 aside
	},
	Healed = { -- t, everything added to the stance; Drop in studs
		{ t = 1.10, W = { 0, 0, 0 }, N = { 0, 0, 0 }, RS = { 0, 0, 0 }, LS = { 0, 0, 0 }, RE = { 0, 0, 0 }, LE = { 0, 0, 0 }, Drop = 0 },
		{ t = 1.20, W = { -5, 0, 0 }, N = { -8, 0, 0 }, RS = { 8, 0, -4 }, LS = { 8, 0, 4 }, RE = { 14, 0, 0 }, LE = { 14, 0, 0 }, Drop = 0.10 }, -- the strands land
		{ t = 1.42, W = { 8, 0, 0 }, N = { 12, 0, 0 }, RS = { -14, 0, 12 }, LS = { -14, 0, -12 }, RE = { 8, 0, 0 }, LE = { 8, 0, 0 }, Drop = 0 }, -- a breath, chest open
		{ t = 1.75, W = { 4, 0, 0 }, N = { 3, 0, 0 }, RS = { -8, 0, 8 }, LS = { -8, 0, -8 }, RE = { 10, 0, 0 }, LE = { 10, 0, 0 }, Drop = 0.05 }, -- held while the stitches run
		{ t = 2.08, W = { -4, 0, 0 }, N = { -5, 0, 0 }, RS = { 2, 0, 3 }, LS = { 2, 0, -3 }, RE = { 8, 0, 0 }, LE = { 8, 0, 0 }, Drop = 0.11 }, -- breath let go
		{ t = 2.32, W = { 5, 0, 0 }, N = { 6, 0, 0 }, RS = { -9, 0, 7 }, LS = { -9, 0, -7 }, RE = { 0, 0, 0 }, LE = { 0, 0, 0 }, Drop = 0 }, -- the last wound shuts: up to full height
		{ t = 2.75, W = { 0, 0, 0 }, N = { 0, 0, 0 }, RS = { 0, 0, 0 }, LS = { 0, 0, 0 }, RE = { 0, 0, 0 }, LE = { 0, 0, 0 }, Drop = 0 },
	},
}

local Body = {
	Release = 0.9,
	Hold = 0.86, -- a longer cast waits here
	Over = 2.35, -- the caster is back at rest
	HealedFrom = 1.1,
	HealedOver = 2.75,
}

local CAST = { "R", "W", "N", "LS" } -- replace what the body did
local ADDED = { "RS", "RE" } -- on top of it
local HEALED = { "W", "N", "RS", "LS", "RE", "LE" }
local STILL = { 0, 0, 0 }
local OTHER = { RS = "LS", RE = "LE", RW = "LW", LS = "RS", LE = "RE", LW = "RW" }

local function between(list: { Key }, t: number): (Key, Key, number)
	if t <= list[1].t then return list[1], list[1], 0 end
	for index = 2, #list do
		if t <= list[index].t then
			local a, b = list[index - 1], list[index]
			local q = (t - a.t) / (b.t - a.t)
			return a, b, q * q * (3 - 2 * q)
		end
	end
	return list[#list], list[#list], 0
end

local function blend(a: { number }, b: { number }, q: number): { number }
	return { a[1] + (b[1] - a[1]) * q, a[2] + (b[2] - a[2]) * q, a[3] + (b[3] - a[3]) * q }
end

-- The same movement with the arms swapped.
local function mirrored(pose: Pose): Pose
	local out: Pose = {}
	for key, v in pose do
		out[OTHER[key] or key] = { v[1], -v[2], -v[3] }
	end
	return out
end

-- right = the right arm casts (the left is broken).
function Body.caster(t: number, right: boolean): (Pose, number, Pose, number)
	local a, b, q = between(KEYS.Caster, t)
	local cast: Pose = { LE = STILL, LW = STILL }
	local added: Pose = {}
	for _, key in CAST do
		cast[key] = blend(a[key], b[key], q)
	end
	for _, key in ADDED do
		added[key] = blend(a[key], b[key], q)
	end
	if right then cast, added = mirrored(cast), mirrored(added) end
	return cast, a.Hold + (b.Hold - a.Hold) * q, added, a.Drop + (b.Drop - a.Drop) * q
end

function Body.healed(t: number): (Pose, number)
	local a, b, q = between(KEYS.Healed, t)
	local added: Pose = {}
	for _, key in HEALED do
		added[key] = blend(a[key], b[key], q)
	end
	return added, a.Drop + (b.Drop - a.Drop) * q
end

return Body
]=] })
table.insert(PATCHES, { path = 'ReplicatedStorage.SpellData', hunks = { { [=[
-- Purpose: every spell's rules and the look of its effect, as data (no logic). First spell: Mend (healing).
-- Dependencies: none (colours are named keys of ElysiumTheme.Color, resolved by SpellFX).
-- Public: the table below. Server rules are read by MagicService, Fx tables by SpellFX, Input by MagicClient.
]=], [=[
-- Purpose: every spell's rules and the look of its effect, as data (no logic). First spell: Mend (healing).
-- Dependencies: none (colours are named keys of ElysiumTheme.Color, resolved by SpellFX and SigilFX).
-- Public: the table below. Server rules are read by MagicService, Fx tables by SpellFX, Input by MagicClient.
]=] }, { [=[
	wear: string?,
}
]=], [=[
	wear: string?,
	-- pieces with real depth (WoundPieces): piece = a key of Mend.Pieces.Kinds, long = studs, healing = only while it heals; flat = a drawing they replace
	piece: string?, long: number?, healing: boolean?, flat: boolean?,
	host: string?, -- the body part it lies on, when that is not one of the region's own
}
]=] }, { [=[
--                       wearer's blood on top, never tinted, so a hurt fighter reads as hurt in any armour
-- skin entries:  { drawing, variant, studs wide, across, up (studs), turn, drip }   drip = blood runs from the lower lip
-- worn entries:  { drawing, variant, share of a torso's width, across, up (shares), turn, tinted }   untinted = blood
---------------------------------------------------------------------------
local ANATOMY_SPOTS = { -- face, across, up (shares of the face), part, face width in studs (skin sizes are given in studs)
	Head = { "Front", 0.08, 0.3, 1, 1.2 }, Eyes = { "Front", -0.19, 0.08, 1, 1.2 }, Torso = { "Front", -0.15, 0.05, 1, 2 },
	Core = { "Front", 0.12, 0, 1, 2 }, Arm = { "Front", 0, 0, 1, 1 }, Leg = { "Front", 0, 0, 1, 1 },
}
]=], [=[
--                       wearer's blood on top, never tinted, so a hurt fighter reads as hurt in any armour
-- skin entries:  { drawing, variant, studs wide, across, up (studs), turn, drip, piece }   drip = blood runs from the lower lip, piece = instead of PIECE_SKIN's
-- worn entries:  { drawing, variant, share of a torso's width, across, up (shares), turn, tinted }   untinted = blood
---------------------------------------------------------------------------
local ANATOMY_SPOTS = { -- face, across, up (shares of the face), part, face width in studs (skin sizes are given in studs), body part it lies on instead of the region's own (a belt covers the whole LowerTorso, so a gut wound shows on the belly)
	Head = { "Front", 0.08, 0.3, 1, 1.2 }, Eyes = { "Front", -0.19, 0.08, 1, 1.2 }, Torso = { "Front", -0.15, 0.05, 1, 2 },
	Core = { "Front", 0.14, -0.3, 1, 2, "UpperTorso" }, Arm = { "Front", 0, 0, 1, 1 }, Leg = { "Front", 0, 0, 1, 1 },
}
]=] }, { [=[

local function anatomy(group: string, skin: { { any } }, worn: { [string]: { { any } } }): Recipe
	local spot = ANATOMY_SPOTS[group]
]=], [=[

-- Damage with real depth (WoundPieces, approved by the owner Dec 22): these take the place of the flat drawings below once
-- their meshes are in the place. Until then the drawings show as before.
-- worn: material -> cause -> what is built for tiers 1..3 { kind, studs long on a torso }; what is missing keeps its drawing
local PIECE_WORN = {
	cloth = { cut = { { "Cloth", 0.6 }, { "Cloth", 1.05 }, { "Cloth", 1.3 } }, pierce = { { "Cloth", 0.32 }, { "Cloth", 0.42 }, { "Cloth", 0.55 } } },
	leather = { cut = { { "Leather", 0.6 }, { "Leather", 1.05 }, { "Leather", 1.3 } }, pierce = { { "Leather", 0.32 }, { "Leather", 0.42 }, { "Leather", 0.55 } } },
	plate = { cut = { nil :: any, { "Plate", 1 }, { "Plate", 1.25 } }, pierce = { nil :: any, { "PlateHole", 0.34 }, { "PlateHole", 0.46 } } },
	mail = { cut = { nil :: any, { "Mail", 0.9 }, { "Mail", 1.15 } }, pierce = { nil :: any, { "Mail", 0.36 }, { "Mail", 0.48 } } },
}
-- how damage lies on each region: share of its torso length, degrees
local PIECE_FIT = { Head = { 0.55, 14 }, Eyes = { 0.4, 10 }, Torso = { 1, 24 }, Core = { 0.55, -8 }, Arm = { 0.6, -30 }, Leg = { 0.62, 26 } }
-- skin drawings that become a flat ink line or dot: { kind, length as a share of the drawing's width }
local PIECE_SKIN: { [string]: { any } } = { Nick = { "Line", 0.7 }, Lac = { "Line", 0.85 }, Split = { "Line", 0.7 }, Skull = { "Line", 0.8 }, Slit = { "Dot", 0.28 }, Open = { "Line", 0.8 } }
-- skin drawings a ring of light draws together as they heal
local PIECE_RING = { Bruise = true, BlackEye = true, Egg = true, Ribs = true, Flank = true, Swollen = true, Closed = true }

local function anatomy(group: string, skin: { { any } }, worn: { [string]: { { any } } }, cause: string, tier: number): Recipe
	local spot = ANATOMY_SPOTS[group]
]=] }, { [=[
	for material, list in worn do
		for index, w in list do
]=], [=[
	for material, list in worn do
		local built = PIECE_WORN[material] and PIECE_WORN[material][cause] and PIECE_WORN[material][cause][tier]
		if built then
			local lie = PIECE_FIT[group]
			mark(marks, { face = face, at = { x, y }, size = { 1 }, turn = lie[2], shade = "Skin", piece = built[1], long = built[2] * lie[1], t = T_WORN, part = part,
				wear = material, square = true })
		end
		for index, w in list do
]=] }, { [=[
				draw = w[1], variant = w[2], single = true, tint = if blood then nil else "worn", layer = index - 1, t = if blood then T_BLOOD else T_WORN,
				part = part, wear = material, square = true, min = if blood and w[1] == "Soak" then 2 else 0 })
		end
]=], [=[
				draw = w[1], variant = w[2], single = true, tint = if blood then nil else "worn", layer = index - 1, t = if blood then T_BLOOD else T_WORN,
				part = part, wear = material, square = true, min = if blood and w[1] == "Soak" then 2 else 0, flat = blood or built ~= nil })
		end
]=] }, { [=[
		local at = { x + k[4] / studs, y + k[5] / studs }
		mark(marks, { face = face, at = at, size = { size }, turn = k[6], shade = "Skin", draw = k[1], variant = k[2], single = SINGLE[k[1]],
			layer = 3 + index, t = T_WOUND, part = part, on = if CLOSED[k[1]] then "bare" else "open", square = true })
		if k[7] then
]=], [=[
		local at = { x + k[4] / studs, y + k[5] / studs }
		local built = k[8] or PIECE_SKIN[k[1]]
		if built then
			mark(marks, { face = face, at = at, size = { 1 }, turn = k[6], shade = "Skin", piece = built[1], long = math.min(k[3], studs) * built[2], t = T_WOUND, part = part,
				on = "bare", square = true })
		elseif PIECE_RING[k[1]] then
			mark(marks, { face = face, at = at, size = { 1 }, shade = "Skin", piece = "Ring", long = math.min(k[3], studs) * 0.8, t = T_WOUND, part = part, on = "bare", square = true,
				min = 1, healing = true })
		end
		mark(marks, { face = face, at = at, size = { size }, turn = k[6], shade = "Skin", draw = k[1], variant = k[2], single = SINGLE[k[1]],
			layer = 3 + index, t = T_WOUND, part = part, on = if CLOSED[k[1]] then "bare" else "open", square = true, flat = built ~= nil })
		if k[7] then
]=] }, { [=[
					shade = "Skin", draw = "Drip", variant = (index + run) % 3 + 1, single = true, hang = true, layer = 6 + run, t = T_BLOOD, part = part,
					on = "bare", square = true, min = 1 }) -- fabric does not drip: runs show on bare skin only
			end
		end
	end
	return { Time = 1.6, Marks = marks }
end
]=], [=[
					shade = "Skin", draw = "Drip", variant = (index + run) % 3 + 1, single = true, hang = true, layer = 6 + run, t = T_BLOOD, part = part,
					on = "bare", square = true, min = 1, flat = true }) -- fabric does not drip: runs show on bare skin only
			end
		end
	end
	for _, made in marks do
		made.host = spot[6]
	end
	return { Time = 2.4, Marks = marks } -- the thread needs 1.7 s after it lands (CloseAt)
end
]=] }, { [=[

-- the skin drawings by region group, cause and tier (wounds-v4 chart)
]=], [=[

-- A stab in the face is one thin slanted line on a cheek: dots above the eyes read as a second pair of eyebrows. The one of
-- the Head and the one of the Eyes lie at different heights and slants, so that together they never make a pair.
local FACE_STAB = { "Line", 0.85 }

-- the skin drawings by region group, cause and tier (wounds-v4 chart)
]=] }, { [=[
		cut = { { { "Nick", 1, 0.55, 0, 0, -12 } }, { { "Lac", 2, 0.5, 0, 0, -10, true } }, { { "Skull", 1, 0.62, 0, 0, -8, true } } },
		pierce = { { { "Slit", 1, 0.18, 0, 0, 30 } }, { { "Slit", 1, 0.34, 0, 0, 30, true } }, { { "Skull", 2, 0.62, 0, 0, 30, true } } },
		blunt = { { { "Egg", 1, 0.5, 0, 0, 0 } }, { { "Egg", 1, 0.5, 0, 0, 0 }, { "Split", 1, 0.4, 0, 0, -6, true } }, { { "Skull", 3, 0.66, 0, 0, 0, true } } },
]=], [=[
		cut = { { { "Nick", 1, 0.55, 0, 0, -12 } }, { { "Lac", 2, 0.5, 0, 0, -10, true } }, { { "Skull", 1, 0.62, 0, 0, -8, true } } },
		pierce = { { { "Slit", 1, 0.18, 0.2, -0.64, -32, false, FACE_STAB } }, { { "Slit", 1, 0.34, 0.2, -0.64, -32, true, FACE_STAB } }, { { "Skull", 2, 0.62, 0, 0, 30, true } } },
		blunt = { { { "Egg", 1, 0.5, 0, 0, 0 } }, { { "Egg", 1, 0.5, 0, 0, 0 }, { "Split", 1, 0.4, 0, 0, -6, true } }, { { "Skull", 3, 0.66, 0, 0, 0, true } } },
]=] }, { [=[
		cut = { { { "Nick", 1, 0.5, 0, 0.15, -8 } }, { { "BlackEye", 1, 0.48, 0, 0, 0 }, { "Lac", 2, 0.3, 0, 0.15, -8, true } }, { { "Swollen", 1, 0.55, 0, 0.02, 0 } } },
		pierce = { { { "Slit", 1, 0.14, 0.05, 0.16, 20 } }, { { "BlackEye", 1, 0.48, 0, 0, 0 }, { "Slit", 1, 0.22, 0.05, 0.16, 20, true } }, { { "Swollen", 1, 0.55, 0, 0.02, 0 } } },
		blunt = { { { "BlackEye", 1, 0.48, 0, 0, 0 } }, { { "BlackEye", 2, 0.5, 0, 0, 0 }, { "Split", 1, 0.24, 0, 0.17, 0, true } }, { { "Swollen", 1, 0.55, 0, 0.02, 0 } } },
]=], [=[
		cut = { { { "Nick", 1, 0.5, 0, 0.15, -8 } }, { { "BlackEye", 1, 0.48, 0, 0, 0 }, { "Lac", 2, 0.3, 0, 0.15, -8, true } }, { { "Swollen", 1, 0.55, 0, 0.02, 0 } } },
		pierce = { { { "Slit", 1, 0.14, -0.1, -0.2, 58, false, FACE_STAB } }, { { "BlackEye", 1, 0.48, 0, 0, 0 }, { "Slit", 1, 0.22, -0.1, -0.2, 58, true, FACE_STAB } }, { { "Swollen", 1, 0.55, 0, 0.02, 0 } } },
		blunt = { { { "BlackEye", 1, 0.48, 0, 0, 0 } }, { { "BlackEye", 2, 0.5, 0, 0, 0 }, { "Split", 1, 0.24, 0, 0.17, 0, true } }, { { "Swollen", 1, 0.55, 0, 0.02, 0 } } },
]=] }, { [=[
			for tier, skin in tiers do
				byKey[cause .. tier] = anatomy(group, skin, WORN[cause][tier])
			end
]=], [=[
			for tier, skin in tiers do
				byKey[cause .. tier] = anatomy(group, skin, WORN[cause][tier], cause, tier)
			end
]=] }, { [=[
	-- maps (InjurySheet<N>_n / _r) wait for the PBR cards.
	Sheets = { 75559387983694, 77843934621131, 136346363578823, 87304621428924, 80978553325741, 79570692131571, 119083019224869, 85729940060808 },
]=], [=[
	-- maps (InjurySheet<N>_n / _r) wait for the PBR cards.
	-- Damage with real depth (WoundPieces). Shapes come from WoundPieceData; lengths below are shares of the damage's own length unless they say studs.
	Pieces = {
		Folder = "WoundPieceMeshes", -- in ReplicatedStorage (not the module WoundPieces): one MeshPart per entry of WoundPieceData, built by the installer; without it the drawings stand in
		-- Edge = the raised border (Sink = share of its height it goes down when shut; more on armour, whose damage sits off the surface), Hole = the layer seen through it (Inside = its colour, else the skin's), Lighten = torn metal is brighter, Ink = the flat mark on skin (Share of the length, Up from the lower edge)
		-- Material: none = SmoothPlastic. Fabric and Leather are painted over in this game (their own brown shows through any tint)
		Kinds = {
			Cloth = { Edge = "TornClothEdge", Hole = "TornClothHole", Flap = "TornClothFlap", Ink = "InjuryInkLine", InkShare = 0.32, InkUp = 0.1, Stitches = true },
			Leather = { Edge = "TornLeatherEdge", Sink = 1.4, Hole = "TornLeatherHole", Flap = "TornLeatherFlap", Ink = "InjuryInkLine", InkShare = 0.3, InkUp = 0.07, Stitches = true },
			-- burst rings show the dark padding under them, not skin
			Mail = { Edge = "TornLeatherEdge", Sink = 1.4, Hole = "TornLeatherHole", Inside = Color3.fromRGB(30, 27, 28), Stitches = true },
			Plate = { Edge = "SplitPlateEdge", Sink = 1.35, Material = Enum.Material.Metal, Lighten = 0.25, Stitches = true },
			PlateHole = { Edge = "PuncturedPlate", Material = Enum.Material.Metal, Lighten = 0.25, Stitches = true, Reach = 0.3 },
			Line = { Ink = "InjuryInkLine", Stitches = true, Reach = 0.035 },
			Dot = { Ink = "InjuryInkDot", Stitches = true, Reach = 0.25 },
			Ring = { Ring = true },
		} :: { [string]: any },
		Time = { -- seconds after the thread lands
			Run = 0.42, Shut = { 0.12, 0.62 }, Flash = 0.68, FlashWide = 0.12, Cool = { 0.72, 0.98 }, Sink = { 1.15, 1.7 }, Gone = { 0.85, 1.25 }, HoleGone = { 0.5, 0.64 }, FlapGone = { 0.5, 0.75 }, Ring = { 0.05, 0.85 },
		},
		Settle = "Verdigris", HotWhite = 0.25,
		Ink = Color3.fromRGB(38, 24, 28), InkDark = 0.85, InkLift = 0.014, Scar = 0.22, HoleShade = 0.15, EdgeSink = 0.85,
		Stitches = { [0] = 3, 5, 6, 8 }, StitchGap = 0.1, StitchSpread = 0.84, StitchOver = 0.07, StitchThick = 0.021, StitchWide = 0.082, StitchLean = 10, StitchVary = 0.15, -- Gap, Thick and Wide in studs: short damage gets fewer
		SinkDeep = 0.03, -- studs
		FlapFrom = 1, FlapTurn = 2.9, FlapLift = 0.08, -- Turn in radians
		Lamps = 6, LampFrom = 2, LampRange = 4, LampLight = 0.3, Needle = 0.035, NeedleSoft = 0.35, NeedleUp = 0.07, -- lights alive at once on this client, all without shadows; studs
		Lift = 0.012, -- studs off the surface
		CoverLeast = 0.35, -- half width a worn piece needs, as a share of the damage's length, to be what is torn
		Overlaid = { Steps = 3, Under = 0.06, Hang = { UpperTorso = "Head" } }, -- Hang = pieces of another body part that hang over this one (the cape of a hood); points looked at each side of the middle of a tear for a strap on top; studs a piece may lie below the torn one and still count
		DrawnShade = 0.28, -- drawn garments and painted armour are darker than their tint (the drawing has its own shading): torn edges on them are taken this far to black
		CurveRound = 6, -- how square armour meshes are across: 2 = a round tube, more = a flat front with rounded sides (fitted to the blocky bodies)
		CurveMost = 0.95, -- how near the side of a curved piece damage still follows it (share of its half width)
		Flip = { Core = true, RightArm = true, LeftLeg = true }, -- regions whose split metal lies the other way round, so that neighbours do not show one outline twice; not for pieces with a Flap, which would hang upward
		Low = { Head = true, Eyes = true }, -- regions that strands reach from below
		Spare = 24, -- unused copies kept of each piece
	},
	Sheets = { 75559387983694, 77843934621131, 136346363578823, 87304621428924, 80978553325741, 79570692131571, 119083019224869, 85729940060808 },
]=] }, { [=[
		Gap = 0.025, -- studs a mark sits off a piece (0.01 z-fought with the piece at a distance: the flicker)
		BurrLighten = 0.55, -- a rent's burr is the piece's own colour, this much lighter
]=], [=[
		Gap = 0.025, -- studs a mark sits off a piece (0.01 z-fought with the piece at a distance: the flicker)
		WornLighten = 0.1, -- dents, scrapes and scuffs drawn on a piece: its own colour, this much lighter
		WornCool = Color3.new(0.9, 0.99, 1), -- those drawings are a little warm (measured on steel); this takes them back to grey
		BurrLighten = 0.55, -- a rent's burr is the piece's own colour, this much lighter
]=] }, { [=[
	Strike = { [0] = 0, 3, 6, 9 }, -- flecks thrown when an injury lands, by quality level
	HoldAt = 0.1, -- share of a recipe at which an injury is shown while it lasts (cuts open, bruise dark, cracks dark)
]=], [=[
	Strike = { [0] = 0, 3, 6, 9 }, -- flecks thrown when an injury lands, by quality level
	CloseAt = 0.25, -- share of a recipe at which stitches appear (T_WOUND); a Mend sigil lands its strands on it
	HoldAt = 0.1, -- share of a recipe at which an injury is shown while it lasts (cuts open, bruise dark, cracks dark)
]=] }, { [=[
	Anatomy = anatomyAll(),
}
]=], [=[
	Anatomy = anatomyAll(),
	Spots = ANATOMY_SPOTS, -- where each group's injury sits: the strands of a Mend land there
	-- Damage does not run across a strap, a buckle or another layer: when something lies on top of its place it moves to the first of
	-- these that is free (shares of the face, from its own place), else to the one with the least on it. Regions left out stay put.
	Clear = {
		Torso = { { 0, 0 }, { 0, -0.2 }, { 0.32, -0.18 }, { 0.36, 0.06 }, { -0.08, 0.16 }, { 0.32, 0.2 } },
		Core = { { 0, 0 }, { 0, 0.1 }, { -0.3, 0 }, { 0.12, 0.04 }, { -0.42, 0.06 } },
	} :: { [string]: { { number } } },
}
]=] }, { [=[
		},
		Heal = {
			Color = "Verdigris",
]=], [=[
		},
		-- Wedge-script sigils (SigilFX): a spell's look names a layout here and draws that instead of its charge orb and
		-- burst. All strokes are cells of one white sheet (roblox/tools/mend_sigil/paint.py), tinted from the Theme.
		Sigil = {
			Sheet = 106314385578885, -- image id of roblox/assets/vfx/MendSigilSheet.png; 0 = not uploaded, the look falls back to its orb and ring
			CellSize = 256,
			Cells = { -- column, row
				SignKU3 = { 0, 0 }, SignZI = { 1, 0 }, SignTI = { 2, 0 }, SignLA = { 3, 0 }, SignME = { 0, 1 }, SignA = { 1, 1 }, SignZU = { 2, 1 }, SignSHU = { 3, 1 },
				Ring = { 0, 2 }, Holy = { 1, 2 }, Crack = { 2, 2 }, Burst = { 3, 2 }, Star = { 0, 3 }, Halo = { 1, 3 }, Pulse = { 2, 3 }, Mote = { 3, 3 },
			},
			-- It is worn on the casting arm (owner, Dec 21): the seal round the wrist, two smaller hoops up the arm, the mark past the fingertips.
			Radius = { Least = 1, Most = 1.4, Hole = 0.64 }, -- studs; Hole = the ring's opening as a share of its radius, made wide enough for the arm
			Canvas = 2.4, -- the seal's sheet as a share of its width: room for the pieces to fly in
			SealBack = 0, -- studs behind the fingertips: small as it is, it clears the hand there and stays off the face
			Ahead = 0.4, -- the mark, studs past the fingertips: further out it slides over the rim when seen from the side
			-- At = share of the arm from the shoulder, Size = share of the seal, Lean = degrees, Turn = degrees per second. On the release they run down the arm into the mark.
			Hoops = { { At = 0.36, Size = 0.63, Lean = 9, Turn = 29 }, { At = 0.6, Size = 0.72, Lean = -8, Turn = -29 } },
			HoopTime = { Gap = 0.07, Close = 0.12, Run = 0.16, Late = 0.04, Shrink = 0.45 },
			-- The body behind it moves by MendBody: the left arm holds the seal, since the right may hold a weapon, unless the left is broken.
			-- Seconds: Raise for a cast seen late, Drop from a broken cast. StillBelow = studs per second at which only the arm still takes the pose.
			Arm = { Raise = 0.14, Drop = 0.2, StillBelow = 8 },
			Offset = Vector3.new(-1.2, 0.8, -1.6), -- the fingertips of a body without hands, from its root
			Spin = 8, -- degrees per second
			Press = 0.15, -- how much larger a stroke is on the frame it is stamped
			Glow = { Brightness = 2.3, Deepen = 0.85, Signs = 0.25 }, -- how far above white its guis shine, how much deeper the tint is made for it, how much hotter the signs are than the ring
			-- light it throws, without shadows: Held on the caster from Below studs under the mark, so a pale face does not burn out (down to its share Dip while the strands fly), one Swell on the wounds as they close (Time seconds, Off studs in front of them); Most alive at once on this client
			Light = { Range = 9, Held = 1.1, Below = 0.6, Dip = 0.5, Swell = 2.2, Time = 0.7, Off = 1.4, Most = 4 },
			PeakWhite = 0.3, -- how far the shimmer and the release go from lit gold toward white
			ClayFog = 0.35, -- shares toward another Theme colour: dry clay toward Fog, cracks toward Bg
			CrackBg = 0.4,
			CrackSize = 1.1, -- shares of the sigil's width; the cracks sit on the ring's own scale
			BurstSize = 0.75,
			FlashSize = 1.1,
			Time = { -- seconds; Draw from the start of the cast, Lost past its end, the others from the release or the break
				Draw = 0.27,
				Press = 0.06,
				Lost = 0.5,
				Burst = 0.06,
				Flash = 0.12,
				Crack = 0.08,
				Shatter = 0.3, -- the seal comes apart
				Land = 0.3, -- strands reach the wound; SpellFX closes the marks on this beat
			},
			Strands = { Count = { [0] = 0, 3, 5, 5 }, Width = 0.09, Tail = 0.15, Stagger = 0.02, Lift = 0.18, MostLift = 2.5 },
			-- How it goes (owner, Dec 21: "in a more distinct way"), counted from the shatter. The rim flies apart in its four quarters,
			-- the signs burn out one by one, and the domain's mark rises alone and leaves a glint. Decoration only: the heal has landed.
			Ending = {
				Full = 4, -- seals that may end in full at once on this client; the rest end as at quality level 1
				Inward = 0.15, -- share of their throw the pieces keep on the side of the caster's head
				Quarters = { Away = 0.23, Turn = 32, Fall = 0.46, From = 0.3, To = 0.6 }, -- shares of the diameter, degrees, fade seconds
				Signs = { Away = 0.75, Turn = 70, Fall = 0.38, First = 0.18, Gap = 0.035, Fade = 0.16 }, -- thrown at level 3, burn in place at 2
				Mark = { Rise = 0.15, Swell = 0.6, Drift = 0.1, Leave = 0.4, Gone = 0.65, Still = 0.25 }, -- what stands inside the frame rises alone; Still = fade seconds at level 0 and for a broken cast
				Frame = { Open = 0.9, Turn = 46, Time = 0.35, Fade = 0.15, Gone = 0.4 }, -- its frame opens outward and is gone
				Wave = { From = 1.1, To = 1.6, Time = 0.22, Clear = 0.35 },
				Glint = { Size = 0.55, Time = 0.18, Above = 0.25 },
				Dust = { [0] = 0, 0, 8, 22 },
			},
			Pulse = { From = 0.4, To = 0.8, Time = 0.2, Forward = 0.9, Most = 5 }, -- ring card studs
			Halo = { Size = 1.45, Strength = 0.85 },
			Shimmer = { Turn = 0.75, Breath = 7 }, -- seconds for the light to run round the signs; the star's own pace
			Motes = { Rate = { [0] = 0, 6, 11, 17 }, Size = 0.14 },
			Wound = { Gain = 2.5, Hot = 0.1, Cool = 0.4 }, -- stitches: tint strength (ink is dark), and the seconds after landing between which they cool to Settle
			Flakes = { Count = { [0] = 0, 0, 10, 20 }, Size = 0.13, Gravity = 6, Hold = 0.5, Gone = 0.9 },
			-- One seal per spell, all of it data. Color, Clay and Settle are Theme.Color keys: the light it is drawn in, what it dries to,
			-- what a wound it closes cools to. Gold is for Mend and holy magic only (owner, Dec 21); other schools take their lore colour.
			-- Centre: the mark of the spell's domain, upright while the ring turns (owner, Dec 21). Frame Holy = a diamond of four
			-- wedges (from the sign SILIM: whole, well), cell Star = the god-star inside it. edge = share of the radius where the strands leave its sides.
			-- Strokes (the ring first, it is what breaks into quarters): at = share of the radius from the centre, turn = degrees, size = share of the radius, sheen = how the shimmer lights it, min = lowest quality level; stamped in this order
			Layouts = {
				Mend = { Color = "CastGold", Clay = "Gold", Settle = "Verdigris", Centre = { frame = "Holy", cell = "Star", size = 1.05, edge = 0.46 }, Strokes = { -- holy, breath, life (two signs), divine power, healer (two signs), hand
					{ cell = "Ring", at = { 0, 0 }, size = 2.2 },
					{ cell = "SignKU3", at = { 0.000, 0.692 }, turn = 0, size = 0.36, sheen = "run", place = 0 },
					{ cell = "SignZI", at = { 0.489, 0.489 }, turn = -45, size = 0.42, sheen = "run", place = 0.125, min = 1 },
					{ cell = "SignTI", at = { 0.692, 0.000 }, turn = -90, size = 0.42, sheen = "run", place = 0.25, min = 1 },
					{ cell = "SignLA", at = { 0.489, -0.489 }, turn = -135, size = 0.42, sheen = "run", place = 0.375 },
					{ cell = "SignME", at = { 0.000, -0.692 }, turn = -180, size = 0.42, sheen = "run", place = 0.5, min = 1 },
					{ cell = "SignA", at = { -0.489, -0.489 }, turn = -225, size = 0.42, sheen = "run", place = 0.625 },
					{ cell = "SignZU", at = { -0.692, 0.000 }, turn = -270, size = 0.42, sheen = "run", place = 0.75, min = 1 },
					{ cell = "SignSHU", at = { -0.489, 0.489 }, turn = -315, size = 0.42, sheen = "run", place = 0.875, min = 1 },
				} },
			},
		},
		Heal = {
			Sigil = "Mend", -- layout in Sigil.Layouts; everything below down to GrassImpulse is the look without it
			Color = "Verdigris",
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.SpellFX', hunks = { { [=[
-- Purpose: draws spell effects on this client (healing charge and release, limbs knitting back). Cosmetic only.
-- Dependencies: SpellData (looks), ElysiumTheme (colours), ObjectPool, LimbData (region parts); GrassSystem (optional).
-- Public: start(), stop(), heal(target, look?), regrow(character, regionId, delay?), mend(character, regionId, severity, delay?, from?) -> seconds?, hold(character, regionId, look, seed?) -> drop?, strike(character, regionId, kind), armourReport(character) -> lines, setInjuriesShown(on), holdShare(), stats() -> { active, pooled }.
]=], [=[
-- Purpose: draws spell effects on this client (healing charge and release, limbs knitting back). Cosmetic only.
-- Dependencies: SpellData (looks), ElysiumTheme (colours), ObjectPool, SigilFX (wedge-script sigils), CharacterLayers (the casting arm), LimbData (region parts); GrassSystem (optional).
-- Public: start(), stop(), heal(target, look?), regrow(character, regionId, delay?), mend(character, regionId, severity, delay?, from?) -> seconds?, hold(character, regionId, look, seed?) -> drop?, strike(character, regionId, kind), armourReport(character) -> lines, setInjuriesShown(on), holdShare(), stats() -> { active, pooled }.
]=] }, { [=[
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local LimbData = (require :: any)(ReplicatedStorage:WaitForChild("LimbData"))

]=], [=[
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local SigilFX = require(ReplicatedStorage:WaitForChild("SigilFX"))
local MendBody = require(ReplicatedStorage:WaitForChild("MendBody"))
local WoundPieces = require(ReplicatedStorage:WaitForChild("WoundPieces"))
local Layers = (require :: any)(ReplicatedStorage:WaitForChild("CharacterLayers"))
local LimbData = (require :: any)(ReplicatedStorage:WaitForChild("LimbData"))
local RaceBodies = (require :: any)(ReplicatedStorage:WaitForChild("RaceBodies"))

]=] }, { [=[
local charges: { [Model]: Effect } = {}
local hidden: { [BasePart]: number } = {} -- limb parts hidden by a regrow, with the transparency to give back
]=], [=[
local charges: { [Model]: Effect } = {}
local sigils: { [Model]: SigilFX.Sigil } = {} -- the sigil each caster is holding
local landing: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- when a sigil's strands reach a body (os.clock)
local landed: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any -- and which layout sent them
local hidden: { [BasePart]: number } = {} -- limb parts hidden by a regrow, with the transparency to give back
]=] }, { [=[

local function giveMark(part: Part)
	if part.Name == "FxCard" then
]=], [=[

local function giveMark(part: BasePart)
	if part.Name == "FxCard" then
]=] }, { [=[
	if effect then finishEffect(effect) end
end
]=], [=[
	if effect then finishEffect(effect) end
end

---------------------------------------------------------------------------
-- Healing: the wedge-script sigil (SigilFX), in place of the orb, ring and burst
---------------------------------------------------------------------------
-- The arm a caster holds the sigil on: its side, its upper arm and hand. Nil for a body without them.
local function castingArm(caster: Model): (string?, BasePart?, BasePart?)
	for _, side in if caster:GetAttribute("LimbBroken_LeftArm") == true then { "Right", "Left" } else { "Left", "Right" } do
		local upper, hand = caster:FindFirstChild(side .. "UpperArm"), caster:FindFirstChild(side .. "Hand")
		if upper and hand and upper:IsA("BasePart") and hand:IsA("BasePart") then return side, upper, hand end
	end
	return nil, nil, nil
end

-- The shoulder and the fingertips.
local function armEnds(upper: BasePart, hand: BasePart): (Vector3, Vector3)
	return upper.CFrame * Vector3.new(0, upper.Size.Y / 2, 0), hand.CFrame * Vector3.new(0, -hand.Size.Y / 2, 0)
end

-- How far a body is standing still and free to take a pose: 1 at rest, 0 at a run, in the saddle or in the middle of a swing.
local function stillness(character: Model): number
	local root = rootOf(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Sit or humanoid.SeatPart or character:GetAttribute("Traverse") then return 0 end
	local state = character:GetAttribute("CombatState")
	if state == "windup" or state == "recovery" or state == "downed" then return 0 end
	local v = root.AssemblyLinearVelocity
	return 1 - math.clamp(Vector2.new(v.X, v.Z).Magnitude / (CFG :: any).Sigil.Arm.StillBelow, 0, 1)
end

-- The healed player feels the thread land: a flinch, a breath while the wounds are sewn, then full height (MendBody).
local function moveHealed(target: Model, released: number)
	local effect: Effect
	effect = {
		update = function(now: number): boolean
			local t = MendBody.Release + now - released
			if t >= MendBody.HealedOver or not target.Parent then return false end
			local added, drop = MendBody.healed(t)
			local still = stillness(target)
			for _, angles in added do
				for axis = 1, 3 do angles[axis] *= still end
			end
			Layers.move(target, effect, added, drop * still)
			return true
		end,
		cleanup = function()
			Layers.move(target, effect, nil)
		end,
	}
	run(effect)
end

local function openSigil(caster: Model, seconds: number, layout: string): SigilFX.Sigil?
	local root = rootOf(caster)
	if not root or tooFar(root.Position) then return nil end
	local old = charges[caster]
	if old then finishEffect(old) end
	local rule = (CFG :: any).Sigil
	local arm = rule.Arm
	local side, upper, hand = castingArm(caster)
	local reach, wide = 2, 0
	if upper and hand then
		local shoulder, tip = armEnds(upper, hand)
		reach = (tip - shoulder).Magnitude
		wide = Vector2.new(hand.Size.X, hand.Size.Z).Magnitude
	end
	local sigil = SigilFX.new(layout, {
		seconds = seconds,
		quality = level(),
		parent = fxFolder(),
		reach = reach,
		wide = wide,
		out = if side == "Right" then 1 else -1,
		at = function(): CFrame?
			local liveRoot = rootOf(caster)
			if not liveRoot or not caster.Parent then return nil end
			if not upper or not hand or not upper.Parent or not hand.Parent then return liveRoot.CFrame * CFrame.new(rule.Offset) end
			local shoulder, tip = armEnds(upper, hand)
			local back = shoulder - tip
			if back.Magnitude < 0.05 then return liveRoot.CFrame * CFrame.new(rule.Offset) end
			back = back.Unit
			-- upright as the body stands; an arm straight out to the side takes the hand's own turn instead
			local right = liveRoot.CFrame.RightVector
			if math.abs(right:Dot(back)) > 0.95 then right = hand.CFrame.LookVector end
			right = (right - back * right:Dot(back)).Unit
			return CFrame.fromMatrix(tip, right, back:Cross(right), back)
		end,
	})
	local layer = Layers.get(caster)
	local t0 = os.clock()
	local from = layer.castW or 0 -- a second cast right after the first: the arm is still up
	local rightArm = side == "Right"
	local effect: Effect
	-- The whole body stands behind the cast (MendBody): the arm comes up as the hoops close, the body gives on the release and settles once
	-- the seal is gone. The arm is held whatever the legs do; hips, chest and head only take the pose while the body stands. CombatClient applies it.
	local function moveArm(now: number)
		layer = Layers.get(caster) -- ConditionClient may have cleared it
		if not side or (layer.castBy ~= nil and layer.castBy ~= effect) then return end
		layer.castBy = effect
		local released, broken = sigil.ended()
		local t = if released then MendBody.Release + now - released else math.min((now - t0) * MendBody.Release / math.max(seconds, 0.1), MendBody.Hold)
		local pose, weight, added, drop = MendBody.caster(t, rightArm)
		-- a cast seen only from its release still raises the arm instead of snapping it up; a second cast finds it already up
		if seconds <= 0 then weight *= math.max(from, 1 - (1 - math.clamp((now - t0) / arm.Raise, 0, 1)) ^ 3) end
		if not released then weight = math.max(weight, from) end
		local share = 1
		if broken and not released then share = 1 - math.clamp((now - broken) / arm.Drop, 0, 1) end
		local still = stillness(caster) * share
		for _, angles in added do
			for axis = 1, 3 do angles[axis] *= still end
		end
		layer.cast = pose
		layer.castW = weight * share
		layer.castK = { R = still, W = still, N = still }
		Layers.move(caster, effect, added, drop * still)
	end
	effect = {
		update = function(now: number): boolean
			moveArm(now)
			return sigil.update(now)
		end,
		cleanup = function()
			if layer.castBy == effect then
				layer.castBy, layer.cast, layer.castW, layer.castK = nil, nil, 0, nil
			end
			Layers.move(caster, effect, nil)
			if charges[caster] == effect then
				charges[caster] = nil
				sigils[caster] = nil
			end
			sigil.cleanup()
		end,
	}
	layer.castBy = effect -- the newest cast has the arm
	charges[caster] = effect
	sigils[caster] = sigil
	run(effect)
	return sigil
end

-- How far a body's skin lies inside its part's box at `spot` (from the part's middle) on the side `out` points to: some bodies have a waist (RaceBodies).
local function sunkAt(host: BasePart, out: Vector3, spot: Vector3): number
	if not RaceBodies.sunk or math.abs(out.Y) > 0.5 then return 0 end -- a place saved before the shaped bodies went in has no such function
	if math.abs(out.Z) > 0.5 then return RaceBodies.sunk(host, if out.Z < 0 then "Front" else "Back", spot.X / host.Size.X, spot.Y / host.Size.Y) end
	return RaceBodies.sunk(host, if out.X < 0 then "Left" else "Right", spot.Z / host.Size.Z, spot.Y / host.Size.Y)
end

-- A region's own name for what all arms and all legs share (SpellData: Anatomy, Spots, Clear).
local function groupOf(regionId: string): string
	return if string.find(regionId, "Arm") then "Arm" elseif string.find(regionId, "Leg") then "Leg" else regionId
end

-- The place on a body where a region's injury is shown, as it moves; nil once the part is gone.
local function regionSpot(character: Model, regionId: string): (() -> Vector3?)?
	local names = LimbData.Parts[regionId]
	local spot = (CFG :: any).Mend.Spots[groupOf(regionId)]
	local host = names and character:FindFirstChild(spot and spot[6] or names[1])
	if not host or not host:IsA("BasePart") then return nil end
	local x, y = if spot then spot[2] else 0, if spot then spot[3] else 0
	return function(): Vector3?
		if not host.Parent then return nil end
		local size = host.Size
		local at = Vector3.new(x * size.X, y * size.Y, -size.Z / 2)
		return host.CFrame * (at + Vector3.new(0, 0, sunkAt(host, Vector3.new(0, 0, -1), at)))
	end
end

-- The spell lands: strands run to every region that got better, or to the chest when only health came back.
local function releaseSigil(caster: Model, target: Model, layout: string, mask: unknown)
	local sigil = sigils[caster] or openSigil(caster, 0, layout) -- no Start seen: it appears whole
	if not sigil then return end
	local ends: { () -> Vector3? } = {}
	local low: { [() -> Vector3?]: boolean } = {}
	if type(mask) == "number" then
		for index, regionId in LimbData.Regions do
			local spot = if bit32.extract(mask, (index - 1) * 2, 2) > 0 then regionSpot(target, regionId) else nil
			if spot then
				table.insert(ends, spot)
				low[spot] = (CFG :: any).Mend.Pieces.Low[regionId]
			end
		end
	end
	if #ends == 0 then
		local chest = regionSpot(target, "Torso")
		if chest then table.insert(ends, chest) end
	end
	local now = os.clock()
	sigil.release(now, ends, low)
	landing[target] = now + SigilFX.landTime()
	landed[target] = layout
	if target ~= caster then moveHealed(target, now) end
	-- it now plays out by itself; a new cast may start its own
	charges[caster] = nil
	sigils[caster] = nil
end
]=] }, { [=[

type LiveMark = { part: Part, host: BasePart, axes: { Vector3 }, def: any, alpha: number, shade: Color3, shadeTo: Color3?, cover: number?, dx: number, dy: number, dturn: number, cardW: number?, measure: BasePart?, weld: Weld? }

]=], [=[

type LiveMark = { part: Part, host: BasePart, axes: { Vector3 }, def: any, alpha: number, shade: Color3, shadeTo: Color3?, cover: number?, dx: number, dy: number, dturn: number, cardW: number?, measure: BasePart?, sunk: number?, weld: Weld?, wound: WoundPieces.Wound?, hiding: RBXScriptConnection? }

]=] }, { [=[
	if weld then weld:Destroy() end
end
]=], [=[
	if weld then weld:Destroy() end
end

-- The camera hides a player's own body in first person; a mark goes and comes back with the part it lies on.
local function followHiding(live: LiveMark)
	local host = live.host
	local function follow()
		local amount = host.LocalTransparencyModifier
		if live.wound then
			live.wound.hide(amount)
			return
		end
		live.part.LocalTransparencyModifier = amount
		for _, child in live.part:GetChildren() do
			if child:IsA("Decal") then child.LocalTransparencyModifier = amount end
		end
	end
	live.hiding = host:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(follow)
	if host.LocalTransparencyModifier > 0 then follow() end
end

local function dropMark(live: LiveMark)
	if live.hiding then live.hiding:Disconnect() end
	if live.wound then
		live.wound.cleanup()
		return
	end
	detach(live.part)
	live.part.LocalTransparencyModifier = 0
	for _, child in live.part:GetChildren() do
		if child:IsA("Decal") then child.LocalTransparencyModifier = 0 end
	end
	giveMark(live.part)
end
]=] }, { [=[

-- A drawn mark: fresh while it lasts, the closing drawing between t[2] and t[3], the healed one fading out by t[4].
]=], [=[

-- Where a mark of the anatomical recipes lies on its body part, `lift` studs off the surface: flat on a face, carried round the curve of a round head.
local function seat(live: LiveMark, lift: number): (Vector3, Vector3, Vector3, Vector3)
	local def, host = live.def, live.host
	local across, up, out = live.axes[2], live.axes[3], live.axes[1]
	local size = (live.measure or host).Size
	local faceW, faceH = math.abs(across:Dot(size)), math.abs(up:Dot(size))
	local x, y = (def.at[1] + live.dx) * faceW, (def.at[2] + live.dy) * faceH
	local round = MEND.Round[host.Name]
	if round and not live.cover and math.abs(out.Y) < 0.5 then
		-- a round head: the mark is laid flat against the curve there, not held on a plane in front of the face
		local radius = math.abs(out:Dot(size)) / 2 * round
		local angle = math.asin(math.clamp(x / radius, -MEND.RoundLimit, MEND.RoundLimit))
		local outAt = out * math.cos(angle) + across * math.sin(angle)
		across = across * math.cos(angle) - out * math.sin(angle)
		return outAt * (radius + lift) + up * y, across, up, outAt
	end
	local spot = across * x + up * y
	local sunk = live.sunk
	if not sunk then
		sunk = if live.cover then 0 else sunkAt(host, out, spot)
		if sunk > 0 and not def.piece then
			-- a drawing is a flat card: it goes no deeper than the shallowest point under it, or a corner would be buried
			local half = def.size[1] * faceW / 2
			for _, side in { across * half, across * -half, up * half, up * -half } do
				sunk = math.min(sunk, sunkAt(host, out, spot + side))
			end
		end
		live.sunk = sunk
	end
	return out * ((live.cover or math.abs(out:Dot(size)) / 2) - sunk + lift) + spot, across, up, out
end

-- Damage with real depth: seated once, then it moves by itself (WoundPieces).
local function drawWound(live: LiveMark, u: number, time: number)
	local since = (u - MEND.CloseAt) * time;
	(live.wound :: WoundPieces.Wound).draw(if since >= 0 then since else nil)
end

-- A drawn mark: fresh while it lasts, the closing drawing between t[2] and t[3], the healed one fading out by t[4].
]=] }, { [=[
	end
	local across, up, out = live.axes[2], live.axes[3], live.axes[1]
	local size = (live.measure or host).Size
	local faceW, faceH = math.abs(across:Dot(size)), math.abs(up:Dot(size))
	local depth = live.cover or math.abs(out:Dot(size)) / 2
	local w = def.size[1] * faceW
	local fade = MEND.Drawn.Fade
]=], [=[
	end
	local w = def.size[1] * math.abs(live.axes[2]:Dot((live.measure or host).Size))
	local fade = MEND.Drawn.Fade
]=] }, { [=[
	end
	local lift = depth + MEND.Drawn.Lift * (1 + (def.layer or 0))
	local spot = out * lift + across * ((def.at[1] + live.dx) * faceW) + up * ((def.at[2] + live.dy) * faceH)
	if live.cardW ~= w then
]=], [=[
	end
	if live.cardW ~= w then
]=] }, { [=[
	end
	local round = MEND.Round[host.Name]
	if round and not live.cover and math.abs(out.Y) < 0.5 then
		-- a round head: the card is carried round the curve and laid flat against it there, not held on a plane in front of the face
		local radius = math.abs(out:Dot(size)) / 2 * round
		local angle = math.asin(math.clamp((def.at[1] + live.dx) * faceW / radius, -MEND.RoundLimit, MEND.RoundLimit))
		local outAt = out * math.cos(angle) + across * math.sin(angle)
		across = across * math.cos(angle) - out * math.sin(angle)
		out = outAt
		spot = out * (radius + MEND.Drawn.Lift * (1 + (def.layer or 0))) + up * ((def.at[2] + live.dy) * faceH)
	end
	if def.hang then
]=], [=[
	end
	local spot, across, up, out = seat(live, MEND.Drawn.Lift * (1 + (def.layer or 0)))
	if def.hang then
]=] }, { [=[

-- How far a box reaches from its centre along a direction, both given in the host's space.
]=], [=[

-- How far a worn mesh still stands out at `share` (-1 to 1) of its half width across, as a share of its depth.
local function bulge(share: number, round: number): number
	return math.max(0, 1 - math.abs(share) ^ round) ^ (1 / round)
end

-- How far a box reaches from its centre along a direction, both given in the host's space.
]=] }, { [=[
	local over: BasePart? = nil
	for _, piece in pieces do
]=], [=[
	local over: BasePart? = nil
	-- a buckle or a stud under a long tear says nothing about what is torn: only pieces about as wide as the damage count, if there are any
	local least = if def.long then def.long * MEND.Pieces.CoverLeast else 0
	local wide = false
	for _, piece in pieces do
]=] }, { [=[
					local side = offset:Dot(across) / math.max(reach(rel, piece.Size, across), 1e-3)
					top = rel.Position:Dot(out) + reach(rel, piece.Size, out) * math.sqrt(math.max(0, 1 - side * side))
				else
]=], [=[
					local side = offset:Dot(across) / math.max(reach(rel, piece.Size, across), 1e-3)
					top = rel.Position:Dot(out) + reach(rel, piece.Size, out) * bulge(side, if def.piece then MEND.Pieces.CurveRound else 2)
				else
]=] }, { [=[
				end
				if top > surface and (not best or top > best) then
					best = top
					over = piece
				end
]=], [=[
				end
				local fits = reach(rel, piece.Size, across) >= least
				if top > surface and (not best or (fits and not wide) or (fits == wide and top > best)) then
					best = top
					over = piece
					wide = fits
				end
]=] }, { [=[
	return if best then best + MEND.Armour.Gap else nil, over
end
]=], [=[
	return if best then best + MEND.Armour.Gap else nil, over
end

-- What colour a worn piece shows: painted meshes say it themselves, for their own Color only tints the painting.
local function pieceColor(piece: BasePart): Color3
	local told = piece:GetAttribute("ArmorColor")
	return if typeof(told) == "Color3" then told:Lerp(Color3.new(0, 0, 0), MEND.Pieces.DrawnShade) else piece.Color
end
]=] }, { [=[

-- severity: a number (1 bruised .. 5 battered, the old looks) or an anatomical key "<cause><tier>" (cut1 .. blunt3)
local function recipeFor(regionId: string, severity: number | string): any
	local key = if LIMB_REGIONS[regionId] then (if string.find(regionId, "Arm") then "Arm" else "Leg") else regionId
	if type(severity) == "string" then
]=], [=[

-- How much of a tear's length has something else lying on the piece it is in, 0 to 1. Pieces are read as the boxes they are, turned as they are.
local function overlaid(host: BasePart, axes: { Vector3 }, def: any, pieces: { BasePart }, over: { BasePart }, vary: Vector3): number
	local top, torn = coverAt(host, axes, def, pieces, vary)
	if not top or not torn then return 0 end
	local out, across, up = axes[1], axes[2], axes[3]
	local spot = across * ((def.at[1] + vary.X) * math.abs(across:Dot(host.Size))) + up * ((def.at[2] + vary.Y) * math.abs(up:Dot(host.Size)))
	local turn = math.rad((def.turn or 0) + vary.Z)
	local along = across * math.cos(turn) + up * math.sin(turn)
	local rule = MEND.Pieces.Overlaid
	local hits = 0
	for step = -rule.Steps, rule.Steps do
		local at = spot + along * (step / rule.Steps * def.long / 2)
		for _, piece in over do
			if piece == torn or piece.Transparency >= 1 then continue end
			local rel = host.CFrame:ToObjectSpace(piece.CFrame)
			if rel.Position:Dot(out) + reach(rel, piece.Size, out) < top - rule.Under then continue end -- it lies below what is torn
			-- straight through the piece's own middle, so that only its outline counts and not its height
			local inside = rel:PointToObjectSpace(at + out * (rel.Position - at):Dot(out))
			if math.abs(inside.X) <= piece.Size.X / 2 and math.abs(inside.Y) <= piece.Size.Y / 2 and math.abs(inside.Z) <= piece.Size.Z / 2 then
				hits += 1
				break
			end
		end
	end
	return hits / (rule.Steps * 2 + 1)
end

-- The shift that takes an injury off straps and buckles and out from under other layers (SpellData: Clear); its own when nothing is in the way.
local function clearOf(character: Model, regionId: string, recipe: any, armour: { [string]: { BasePart } }, vary: Vector3): Vector3
	local places = MEND.Clear[groupOf(regionId)]
	local names = LimbData.Parts[regionId]
	if not places or not names or not WoundPieces.ready() then return vary end
	local best, least = vary, math.huge
	local all: { [string]: { BasePart } } = {}
	for hostName, hanging in MEND.Pieces.Overlaid.Hang do
		if armour[hostName] and armour[hanging] then all[hostName] = table.move(armour[hanging], 1, #armour[hanging], #armour[hostName] + 1, table.clone(armour[hostName])) end
	end
	for _, place in places do
		local moved = vary + Vector3.new(place[1], place[2], 0)
		local most = 0
		for _, def in recipe.Marks do
			local hostName = def.host or names[math.min(def.part or 1, #names)]
			local pieces, axes = armour[hostName], FACES[def.face]
			local host = character:FindFirstChild(hostName)
			if def.wear and def.piece and pieces and axes and host and host:IsA("BasePart") then
				local _, torn = coverAt(host, axes, def, pieces, moved)
				if torn and materialOf(torn) == def.wear then most = math.max(most, overlaid(host, axes, def, pieces, all[hostName] or pieces, moved)) end
			end
		end
		if most < least then best, least = moved, most end
		if most == 0 then break end
	end
	return best
end

-- Where each held injury was put, so that it is healed on the same spot although hoods and straps have moved since. Goes with the character.
local settled: { [Model]: { [string]: { seed: number?, shift: Vector3 } } } = setmetatable({}, { __mode = "k" }) :: any

local function settle(character: Model, regionId: string, seed: number?, shift: Vector3)
	local list = settled[character] or {}
	settled[character] = list
	list[regionId] = { seed = seed, shift = shift }
end

local function settledShift(character: Model, regionId: string, seed: number?): Vector3?
	local was = settled[character] and settled[character][regionId]
	return if was and seed and was.seed == seed then was.shift else nil
end

-- severity: a number (1 bruised .. 5 battered, the old looks) or an anatomical key "<cause><tier>" (cut1 .. blunt3)
local function recipeFor(regionId: string, severity: number | string): any
	local key = groupOf(regionId)
	if type(severity) == "string" then
]=] }, { [=[
-- Takes a block from the pool and dresses it as this mark on this character, or nil when its part is missing.
local function makeMark(character: Model, regionId: string, def: any, armour: { [string]: { BasePart } }, vary: Vector3): LiveMark?
	local names = LimbData.Parts[regionId]
	local side = LimbData.Side[regionId] or 0
	local hostName = names[math.min(def.part or 1, #names)]
	-- a body part can be stood in for by a shell that is what you actually see (the races' drawn head)
	local shell = MEND.Shells[hostName]
	local host = (shell and character:FindFirstChild(shell)) or character:FindFirstChild(hostName)
	-- a shell's own Size is not what is seen (the races' head shell is a 2 x 1 x 1 part with a mesh, measured in Play): marks are laid out by the size of the part it stands in for
]=], [=[
-- Takes a block from the pool and dresses it as this mark on this character, or nil when its part is missing.
-- healing: the piece will be sewn shut now, so it takes its thread with it (WoundPieces).
local function makeMark(character: Model, regionId: string, def: any, armour: { [string]: { BasePart } }, vary: Vector3, healing: boolean): LiveMark?
	-- the flat drawings that pieces with real depth replace, and the pieces themselves while their meshes are not in the place
	local built = WoundPieces.ready()
	if (def.flat and built) or (def.piece and not built) or (def.healing and not healing) then return nil end
	local names = LimbData.Parts[regionId]
	local side = LimbData.Side[regionId] or 0
	local hostName = def.host or names[math.min(def.part or 1, #names)]
	-- a body part can be stood in for by a shell that is what you actually see (the races' drawn head)
	local shell = MEND.Shells[hostName]
	local host = (shell and character:FindFirstChild(shell, true)) or character:FindFirstChild(hostName)
	-- a shell's own Size is not what is seen (the races' head shell is a 2 x 1 x 1 part with a mesh, measured in Play): marks are laid out by the size of the part it stands in for
]=] }, { [=[
	if def.blocks and ready then return nil end
	if def.draw then
]=], [=[
	if def.blocks and ready then return nil end
	if def.piece then
		local live: LiveMark = { part = nil :: any, host = host, axes = axes, def = def, alpha = 0, shade = host.Color, cover = cover, measure = measure, dx = vary.X, dy = vary.Y, dturn = vary.Z }
		-- seat's axes are left-handed (across x up points into the body). A mesh in such a frame is inside out, so a piece
		-- lies along -across, and its turn is counted the other way to lie as the drawn marks do.
		local rule = MEND.Pieces
		local over = rule.Flip[regionId] and rule.Kinds[def.piece].Edge and not rule.Kinds[def.piece].Flap
		local turn = -((def.turn or 0) + live.dturn) + (if over then 180 else 0)
		local curve -- its x runs along the piece's own right, which is -across
		if cover and piece and piece:IsA("MeshPart") then
			-- a curved piece falls away to the sides (the same curve coverAt reads): the damage follows it down
			local rel = host.CFrame:ToObjectSpace(piece.CFrame)
			local wide, deep = math.max(reach(rel, piece.Size, axes[2]), 1e-3), reach(rel, piece.Size, axes[1])
			local x0 = (def.at[1] + live.dx) * math.abs(axes[2]:Dot((measure or host).Size)) - rel.Position:Dot(axes[2])
			local function top(x: number): number
				return deep * bulge(math.clamp(x / wide, -MEND.Pieces.CurveMost, MEND.Pieces.CurveMost), MEND.Pieces.CurveRound)
			end
			curve = function(x: number): number
				return top(x0) - top(x0 - x)
			end
		elseif not cover and not MEND.Round[host.Name] then
			-- the bare body itself may fall away under a long tear
			local size = (measure or host).Size
			local middle = axes[2] * ((def.at[1] + live.dx) * math.abs(axes[2]:Dot(size))) + axes[3] * ((def.at[2] + live.dy) * math.abs(axes[3]:Dot(size)))
			local deep = sunkAt(host, axes[1], middle)
			curve = function(x: number, y: number): number
				return sunkAt(host, axes[1], middle - axes[2] * x + axes[3] * y) - deep
			end
		end
		local wound = WoundPieces.new({ kind = def.piece, length = def.long, host = host, parent = fxFolder(),
			tint = if garment then garment:Lerp(Color3.new(0, 0, 0), MEND.Pieces.DrawnShade) elseif piece then pieceColor(piece) else host.Color, skin = host.Color,
			quality = level(), turn = turn, healing = healing, curve = curve })
		local spot, across, top, out = seat(live, MEND.Pieces.Lift)
		wound.place(CFrame.fromMatrix(spot, -across, top, out) * CFrame.Angles(0, 0, math.rad(turn)))
		wound.draw(nil)
		live.wound = wound
		return live
	end
	if def.draw then
]=] }, { [=[
		elseif def.tint == "worn" and piece then
			tint = piece.Color:Lerp(Color3.new(1, 1, 1), MEND.Armour.BurrLighten)
		elseif def.tint == "worn" and garment then
]=], [=[
		elseif def.tint == "worn" and piece then
			local own, cool = pieceColor(piece):Lerp(Color3.new(1, 1, 1), MEND.Armour.WornLighten), MEND.Armour.WornCool
			tint = Color3.new(own.R * cool.R, own.G * cool.G, own.B * cool.B)
		elseif def.tint == "worn" and garment then
]=] }, { [=[
	local shown = false

]=], [=[
	local shown = false
	local held = from or 0

	-- Marks that were worn wait for the strands of a Mend, so the stitches appear as the strands arrive. The release and
	-- the healed limbs reach this client in either order, so this is asked every frame.
	local function awaitStrands(now: number)
		local land = landing[character]
		if not from or not land or now > land then return end
		t0 = land - MEND.CloseAt * recipe.Time
	end

	-- Stitches laid by a sigil wear the spell's colour as the strands arrive, then cool to the one its layout names.
	local settled = false
	local function tintMarks(now: number)
		local land = landing[character]
		if settled or not from or not land or now < land or now > land + recipe.Time then return end
		local tint, done = SigilFX.woundTint(landed[character], now - land)
		settled = done
		for _, mark in live do
			if mark.def.draw and not mark.def.single then (mark.part:FindFirstChild("Closing") :: Texture).Color3 = tint end
		end
	end

	-- The thread of a wound a spell closes glows in the spell's light.
	local lightened = false
	local function lightThread(now: number)
		local land = landing[character]
		if lightened or not land or now > land + recipe.Time then return end
		local shine, cool = SigilFX.threadColours(landed[character])
		if not shine or not cool then return end
		lightened = true
		for _, mark in live do
			if mark.wound then mark.wound.light(shine, cool) end
		end
	end

]=] }, { [=[
		local armour = armourOf(character)
		local vary = varyOf(regionId, seed)
		for _, def in recipe.Marks do
			if (def.min or 0) <= quality and marksAlive < MEND.MaxMarks then
				local mark = makeMark(character, regionId, def, armour, vary)
				if mark then
					marksAlive += 1
					attach(mark)
					table.insert(live, mark)
]=], [=[
		local armour = armourOf(character)
		local vary = settledShift(character, regionId, seed) or clearOf(character, regionId, recipe, armour, varyOf(regionId, seed))
		for _, def in recipe.Marks do
			if (def.min or 0) <= quality and marksAlive < MEND.MaxMarks then
				local mark = makeMark(character, regionId, def, armour, vary, true)
				if mark then
					marksAlive += 1
					if not mark.wound then attach(mark) end
					followHiding(mark)
					table.insert(live, mark)
]=] }, { [=[
			if not character.Parent then return false end
			local u = (now - t0) / recipe.Time
			if u < 0 then return true end
			if u >= 1 then return false end
			if not shown then show() end
			for _, mark in live do
				drawMark(mark, u)
			end
			return true
]=], [=[
			if not character.Parent then return false end
			awaitStrands(now)
			local u = math.max((now - t0) / recipe.Time, held)
			if now < t0 and held == 0 then return true end
			if u >= 1 then return false end
			if not shown then show() end
			lightThread(now)
			for _, mark in live do
				if mark.wound then drawWound(mark, u, recipe.Time) else drawMark(mark, u) end
			end
			tintMarks(now)
			return true
]=] }, { [=[
			for _, mark in live do
				detach(mark.part)
				giveMark(mark.part)
			end
]=], [=[
			for _, mark in live do
				dropMark(mark)
			end
]=] }, { [=[
	local at = MEND.HoldAt
	local parts: { Part } = {}
	local armour = armourOf(character)
	local vary = varyOf(regionId, seed)
	for _, def in recipe.Marks do
		if (def.min or 0) <= quality and def.t[1] <= at and at < def.t[3] and heldAlive < (MEND.MaxHeld[quality] or 0) then
			local mark = makeMark(character, regionId, def, armour, vary)
			if mark then
				drawMark(mark, at)
				attach(mark)
				heldAlive += 1
				table.insert(parts, mark.part)
			end
]=], [=[
	local at = MEND.HoldAt
	local marks: { LiveMark } = {}
	local armour = armourOf(character)
	local vary = clearOf(character, regionId, recipe, armour, varyOf(regionId, seed))
	settle(character, regionId, seed, vary)
	for _, def in recipe.Marks do
		if (def.min or 0) <= quality and def.t[1] <= at and at < def.t[3] and heldAlive < (MEND.MaxHeld[quality] or 0) then
			local mark = makeMark(character, regionId, def, armour, vary, false)
			if mark then
				if not mark.wound then
					drawMark(mark, at)
					attach(mark)
				end
				followHiding(mark)
				heldAlive += 1
				table.insert(marks, mark)
			end
]=] }, { [=[
	end
	if #parts == 0 then return nil end
	local gone = false
]=], [=[
	end
	if #marks == 0 then return nil end
	local gone = false
]=] }, { [=[
		gone = true
		heldAlive -= #parts
		for _, part in parts do
			detach(part)
			giveMark(part)
		end
]=], [=[
		gone = true
		heldAlive -= #marks
		for _, mark in marks do
			dropMark(mark)
		end
]=] }, { [=[
	if not spell or type(look) ~= "table" then return end
	if phase == "Start" then
		startCharge(caster, spell.Cast, look)
	elseif phase == "Cancel" then
		endCharge(caster)
	elseif phase == "Release" then
		endCharge(caster)
		local aim = if typeof(target) == "Instance" and target:IsA("Model") then target else caster
		Fx.heal(aim, look)
		if type(mask) == "number" and mask > 0 then
]=], [=[
	if not spell or type(look) ~= "table" then return end
	local layout: string? = if SigilFX.ready(look.Sigil) then look.Sigil else nil
	if phase == "Start" then
		if layout then openSigil(caster, spell.Cast, layout) else startCharge(caster, spell.Cast, look) end
	elseif phase == "Cancel" then
		local sigil = sigils[caster]
		if sigil then sigil.crumble(os.clock()) else endCharge(caster) end
	elseif phase == "Release" then
		local aim = if typeof(target) == "Instance" and target:IsA("Model") then target else caster
		if layout then
			releaseSigil(caster, aim, layout, mask)
			local aimRoot = rootOf(aim)
			if aimRoot and not tooFar(aimRoot.Position) then grassImpulse(groundUnder(aim, aimRoot), look) end
		else
			endCharge(caster)
			Fx.heal(aim, look)
		end
		if type(mask) == "number" and mask > 0 then
]=] }, { [=[
			local order = 0
			for index, regionId in LimbData.Regions do
]=], [=[
			local order = 0
			local lands = if layout then SigilFX.landTime() else 0 -- limbs start to knit as the strands arrive
			for index, regionId in LimbData.Regions do
]=] }, { [=[
				if severity > 0 then
					if severity == 3 then Fx.regrow(aim, regionId, order * REGROW.Stagger) end
					if not injuriesShown and (severity < 3 or not LIMB_REGIONS[regionId]) then Fx.mend(aim, regionId, severity, order * MEND.Stagger) end
					order += 1
]=], [=[
				if severity > 0 then
					if severity == 3 then Fx.regrow(aim, regionId, lands + order * REGROW.Stagger) end
					if not injuriesShown and (severity < 3 or not LIMB_REGIONS[regionId]) then Fx.mend(aim, regionId, severity, lands + order * MEND.Stagger) end
					order += 1
]=] }, { [=[
function Fx.stats(): { active: number, pooled: number }
	local pooled = blockPool:size() + leafPool:size() + ringPool:size() + kitPool:size() + pillarPool:size() + highlightPool:size()
	return { active = #active, pooled = pooled }
]=], [=[
function Fx.stats(): { active: number, pooled: number }
	local pooled = blockPool:size() + leafPool:size() + ringPool:size() + kitPool:size() + pillarPool:size() + highlightPool:size() + SigilFX.pooled() + WoundPieces.pooled()
	return { active = #active, pooled = pooled }
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ElysiumTheme', hunks = { { [=[
	Gold = hex("#C2A059"), -- hope. Rule 3: gold is earned
	OnWine = hex("#14110F"), -- text on a wine fill
]=], [=[
	Gold = hex("#C2A059"), -- hope. Rule 3: gold is earned
	CastGold = hex("#FFD275"), -- magic being cast (owner, Dec 21: "ethereal gold"): Gold's hue lit from inside; effects only, not UI
	OnWine = hex("#14110F"), -- text on a wine fill
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ItemModels', hunks = { { [=[
					d:SetAttribute("ArmorStyle", look.style) -- InjuryFX picks a tear or a rent by it
					d:SetAttribute("BodyPart", entry.part.Name)
]=], [=[
					d:SetAttribute("ArmorStyle", look.style) -- InjuryFX picks a tear or a rent by it
					d:SetAttribute("ArmorColor", look.color) -- a painted mesh keeps its own Color white: damage on it takes this one
					d:SetAttribute("BodyPart", entry.part.Name)
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.CharacterLayers', hunks = { { [=[
--   drop      studs the whole body sinks (buckling knees)
-- Angles use the WeaponAnims convention (degrees, parent space).
]=], [=[
--   drop      studs the whole body sinks (buckling knees)
--   cast      the arm a caster holds a sigil on (SpellFX): s.cast[key] = {x, y, z}, s.castW = weight,
--             s.castK[key] = share of that weight for one joint (default 1)
--   moves     whole-body movements other effects add, each under its own owner: L.move(char, owner, add, drop); nil add ends it.
--             Kept apart from add and drop, which ConditionClient rebuilds every frame
-- Angles use the WeaponAnims convention (degrees, parent space).
]=] }, { [=[

local function clampA(v)
]=], [=[

-- A movement laid on top of everything else, by one owner (any table or string). add = { [key] = {x, y, z} } or nil to end it.
function L.move(char, owner, add, drop)
	local s = L.get(char)
	s.moves = s.moves or {}
	s.moves[owner] = add and { add = add, drop = drop or 0 } or nil
	if next(s.moves) == nil then s.moves = nil end
end

-- True while a spell holds the character's arm up: two-handed weapons then let the left hand go.
function L.casting(char)
	local s = states[char]
	return s ~= nil and (s.castW or 0) > 0.1
end

local function clampA(v)
]=] }, { [=[
	end
	if key == "R" and s.drop ~= 0 then
		cf = ANIM.offset(joint, Vector3.new(0, -s.drop, 0)) * cf
	end
]=], [=[
	end
	-- [ElysiumMendSigil] the arm that casts, held out through its sigil
	local held = s.cast and s.cast[key]
	if held and s.castW and s.castW > 0.001 then
		cf = cf:Lerp(ANIM.toJoint(joint, held), math.min(s.castW, 1) * (s.castK and s.castK[key] or 1))
	end
	local drop = s.drop
	if s.moves then
		for _, move in pairs(s.moves) do
			local more = move.add[key]
			if more and (more[1] ~= 0 or more[2] ~= 0 or more[3] ~= 0) then
				cf = ANIM.toJoint(joint, clampA(more)) * cf
			end
			drop += move.drop
		end
	end
	if key == "R" and drop ~= 0 then
		cf = ANIM.offset(joint, Vector3.new(0, -drop, 0)) * cf
	end
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
		local p = r.play
		local wantIK = w and w.LeftHand and not riding and r.carryW < 0.5 and not relaxed
			and not (p and ((p.move and p.move.lhFree) or p.clip.full)) and (weights.full or 0) < 0.5
]=], [=[
		local p = r.play
		local wantIK = w and w.LeftHand and not riding and r.carryW < 0.5 and not relaxed and not LAYERS.casting(char)
			and not (p and ((p.move and p.move.lhFree) or p.clip.full)) and (weights.full or 0) < 0.5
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
local backup = ServerStorage:FindFirstChild("MendSigilInstallBackup") or Instance.new("Folder")
backup.Name = "MendSigilInstallBackup"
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
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("MendSigilInstallReport") or Instance.new("StringValue")
rv.Name = "MendSigilInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[MendSigilInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")


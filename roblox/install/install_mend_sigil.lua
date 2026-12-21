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
-- Public: ready(layout) -> boolean, new(layout, options) -> Sigil { update(now), release(now, ends), crumble(now), ended(), cleanup() }, landTime(), woundTint(layout, since), pooled().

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
	parent: Instance,
}
export type Sigil = {
	update: (now: number) -> boolean,
	release: (now: number, ends: { End }) -> (),
	crumble: (now: number) -> (),
	ended: () -> (number?, number?), -- when it was released, when it began to break
	cleanup: () -> (),
}
type Strand = { part: Part, trail: Trail, goal: End, side: number, hand: number, from: Vector3?, last: Vector3? }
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
	gui.Brightness = 1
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

function Sigils.pooled(): number
	return sigilPool:size() + markPool:size() + hoopPool:size() + pulsePool:size() + strandPool:size() + flakePool:size()
end

function Sigils.new(layoutName: string, options: Options): Sigil
	local quality = options.quality
	local radius = math.clamp(options.wide / 2 / CFG.Radius.Hole, CFG.Radius.Least, CFG.Radius.Most) -- the arm goes through the ring
	local design = CFG.Layouts[layoutName]
	local LIT: Color3 = Theme.Color[design.Color]
	local PEAK = peakOf(LIT)
	local CLAY = (Theme.Color[design.Clay] :: Color3):Lerp(FOG, CFG.ClayFog)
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
	showCell(flash, "Pulse", PEAK)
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
	showCell(wave, "Pulse", PEAK)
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
			flake.Color = CLAY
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

	local function drawStrokes(t: number, sinceBreak: number)
		local k = sinceBreak - TIME.Shatter -- seconds since it came apart
		-- a released seal glows hotter until it breaks; a broken cast dries to clay instead
		local heat = if releasedAt then span(sinceBreak, 0.06, TIME.Shatter) else 0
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
			label.ImageColor3 = LIT:Lerp(PEAK, math.max(sheenOf(stroke, t), heat)):Lerp(CLAY, clay)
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
					label.Position = UDim2.fromScale(0.5 + stroke.x * (1 + away * rule.Away), 0.5 + stroke.y * (1 + away * rule.Away) + rule.Fall * k * k)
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
			local reach = layout[1].size / 8 + away * rule.Away
			local side, down = if index % 2 == 0 then 1 else -1, if index > 2 then 1 else -1
			label.Position = UDim2.fromScale(0.5 + side * reach, 0.5 + down * reach + rule.Fall * k * k)
			label.Rotation = side * down * away * rule.Turn
			label.ImageColor3 = (if releasedAt then PEAK:Lerp(LIT, span(k, 0, 0.12)) else CLAY):Lerp(CLAY, span(k, 0.15, 0.45))
			label.ImageTransparency = gone
		end
		local ringOut = span(k, 0, CFG.Ending.Wave.Time)
		wave.Visible = releasedAt ~= nil and grade >= 2 and k >= 0 and ringOut < 1
		local size = CFG.Ending.Wave.From + (CFG.Ending.Wave.To - CFG.Ending.Wave.From) * easeOut(ringOut)
		wave.Size = UDim2.fromScale(size, size)
		wave.ImageTransparency = 0.1 + 0.9 * ringOut
	end

	-- The domain's mark: stamped last, left alone when the seal breaks, and the last thing to go.
	local function drawMark(t: number, sinceBreak: number)
		local k = sinceBreak - TIME.Shatter
		local rule = CFG.Ending.Mark
		local size = design.Centre.size / 2 * (1 + CFG.Press * (1 - span(t, TIME.Draw, TIME.Draw + TIME.Press)))
		local breath = if quality == 0 then 0 else 0.35 + 0.3 * math.sin(t * CFG.Shimmer.Breath)
		local tint = LIT:Lerp(PEAK, if releasedAt then math.max(breath, span(sinceBreak, 0.06, TIME.Shatter)) else breath)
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
			local middle = (from + goal) / 2 + Vector3.new(0, lift * (1 + strand.side * 0.4), 0) + tip.LookVector * lift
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
	function sigil.release(now: number, ends: { End })
		if brokenAt or #ends == 0 then return end
		releasedAt = now
		breakUp(now)
		t0 = math.min(t0, now - TIME.Draw - TIME.Press) -- a Start that never arrived: the sigil is whole at once
		local at = options.at()
		if at then hang(at) end
		local count = CFG.Strands.Count[quality] or 0
		for index = 1, count do
			local head = strandPool:take() :: Part
			head.Transparency = 1
			head.Position = ahead
			head.Color = LIT:Lerp(PEAK, 0.5)
			local tail = head:FindFirstChild("Tail") :: Trail
			tail.Color = ColorSequence.new(LIT)
			head.Parent = options.parent
			table.insert(strands, {
				part = head,
				trail = tail,
				goal = ends[(index - 1) % #ends + 1],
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
table.insert(PATCHES, { path = 'ReplicatedStorage.SpellData', hunks = { { [=[
-- Purpose: every spell's rules and the look of its effect, as data (no logic). First spell: Mend (healing).
-- Dependencies: none (colours are named keys of ElysiumTheme.Color, resolved by SpellFX).
-- Public: the table below. Server rules are read by MagicService, Fx tables by SpellFX, Input by MagicClient.
]=], [=[
-- Purpose: every spell's rules and the look of its effect, as data (no logic). First spell: Mend (healing).
-- Dependencies: none (colours are named keys of ElysiumTheme.Color, resolved by SpellFX and SigilFX).
-- Public: the table below. Server rules are read by MagicService, Fx tables by SpellFX, Input by MagicClient.
]=] }, { [=[
	Strike = { [0] = 0, 3, 6, 9 }, -- flecks thrown when an injury lands, by quality level
	HoldAt = 0.1, -- share of a recipe at which an injury is shown while it lasts (cuts open, bruise dark, cracks dark)
]=], [=[
	Strike = { [0] = 0, 3, 6, 9 }, -- flecks thrown when an injury lands, by quality level
	CloseAt = 0.25, -- share of a recipe at which stitches appear (T_WOUND); a Mend sigil lands its strands on it
	HoldAt = 0.1, -- share of a recipe at which an injury is shown while it lasts (cuts open, bruise dark, cracks dark)
]=] }, { [=[
		},
		Heal = {
			Color = "Verdigris",
]=], [=[
		},
		-- Wedge-script sigils (SigilFX): a spell's look names a layout here and draws that instead of its charge orb and
		-- burst. All strokes are cells of one white sheet (roblox/tools/mend_sigil/paint.py), tinted from the Theme.
		Sigil = {
			Sheet = 0, -- image id of roblox/assets/vfx/MendSigilSheet.png; 0 = not uploaded, the look falls back to its orb and ring
			CellSize = 256,
			Cells = { -- column, row
				SignKU3 = { 0, 0 }, SignZI = { 1, 0 }, SignTI = { 2, 0 }, SignLA = { 3, 0 }, SignME = { 0, 1 }, SignA = { 1, 1 }, SignZU = { 2, 1 }, SignSHU = { 3, 1 },
				Ring = { 0, 2 }, Holy = { 1, 2 }, Crack = { 2, 2 }, Burst = { 3, 2 }, Star = { 0, 3 }, Halo = { 1, 3 }, Pulse = { 2, 3 }, Mote = { 3, 3 },
			},
			-- It is worn on the casting arm (owner, Dec 21): the seal round the wrist, two smaller hoops up the arm, the mark past the fingertips.
			Radius = { Least = 1.2, Most = 1.7, Hole = 0.53 }, -- studs; Hole = the ring's opening as a share of its radius, made wide enough for the arm
			Canvas = 2.4, -- the seal's sheet as a share of its width: room for the pieces to fly in
			SealBack = 0.32, -- studs behind the fingertips
			Ahead = 0.75, -- the mark, studs past the fingertips
			-- At = share of the arm from the shoulder, Size = share of the seal, Lean = degrees, Turn = degrees per second. On the release they run down the arm into the mark.
			Hoops = { { At = 0.36, Size = 0.63, Lean = 9, Turn = 29 }, { At = 0.6, Size = 0.72, Lean = -8, Turn = -29 } },
			HoopTime = { Gap = 0.07, Close = 0.12, Run = 0.16, Late = 0.04, Shrink = 0.45 },
			-- The arm that holds it, WeaponAnims angles; the left, since the right may hold a weapon, unless the left is broken. Seconds: Stay counts from
			-- the release, Drop from a broken cast.
			Arm = {
				Left = { LS = { 118, 28, 0 }, LE = { 5, 0, 0 }, LW = { 0, 0, 0 } },
				Right = { RS = { 118, -28, 0 }, RE = { 5, 0, 0 }, RW = { 0, 0, 0 } },
				Kick = 7, KickTime = 0.3, Raise = 0.14, Stay = 0.75, Lower = 0.35, Drop = 0.2,
			},
			Offset = Vector3.new(-1.2, 0.8, -1.6), -- the fingertips of a body without hands, from its root
			Spin = 8, -- degrees per second
			Press = 0.15, -- how much larger a stroke is on the frame it is stamped
			PeakWhite = 0.55, -- how far the shimmer and the release go from lit gold toward white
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
				Quarters = { Away = 0.23, Turn = 32, Fall = 0.46, From = 0.3, To = 0.6 }, -- shares of the diameter, degrees, fade seconds
				Signs = { Away = 0.75, Turn = 70, Fall = 0.38, First = 0.18, Gap = 0.035, Fade = 0.16 }, -- thrown at level 3, burn in place at 2
				Mark = { Rise = 0.15, Swell = 0.6, Drift = 0.1, Leave = 0.4, Gone = 0.65, Still = 0.25 }, -- what stands inside the frame rises alone; Still = fade seconds at level 0 and for a broken cast
				Frame = { Open = 0.9, Turn = 46, Time = 0.35, Fade = 0.15, Gone = 0.4 }, -- its frame opens outward and is gone
				Wave = { From = 1.1, To = 1.95, Time = 0.28 },
				Glint = { Size = 0.55, Time = 0.18, Above = 0.25 },
				Dust = { [0] = 0, 0, 8, 22 },
			},
			Pulse = { From = 0.6, To = 1.35, Time = 0.2, Forward = 0.9, Most = 5 }, -- ring card studs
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
local Layers = (require :: any)(ReplicatedStorage:WaitForChild("CharacterLayers"))
local LimbData = (require :: any)(ReplicatedStorage:WaitForChild("LimbData"))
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
	local pose = if side then table.clone(arm[side]) else nil
	local shoulderKey = if side == "Left" then "LS" else "RS"
	local effect: Effect
	-- The arm comes up as the hoops close, jolts on the release and goes down once the seal is gone. CombatClient applies it.
	local function moveArm(now: number)
		layer = Layers.get(caster) -- ConditionClient may have cleared it
		if not pose or (layer.castBy ~= nil and layer.castBy ~= effect) then return end
		layer.castBy = effect
		layer.cast = pose
		local up = math.max(from, 1 - (1 - math.clamp((now - t0) / arm.Raise, 0, 1)) ^ 3)
		local released, broken = sigil.ended()
		if released then
			local since = now - released
			local rest = arm[side :: string][shoulderKey]
			pose[shoulderKey] = { rest[1] + arm.Kick * (1 - math.clamp(since / arm.KickTime, 0, 1)), rest[2], rest[3] }
			up *= 1 - math.clamp((since - arm.Stay) / arm.Lower, 0, 1)
		elseif broken then
			up *= 1 - math.clamp((now - broken) / arm.Drop, 0, 1)
		end
		layer.castW = up
	end
	effect = {
		update = function(now: number): boolean
			moveArm(now)
			return sigil.update(now)
		end,
		cleanup = function()
			if layer.castBy == effect then
				layer.castBy, layer.cast, layer.castW = nil, nil, 0
			end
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

-- The front of the body part a region sits on, as it moves; nil once the part is gone.
local function regionSpot(character: Model, regionId: string): (() -> Vector3?)?
	local names = LimbData.Parts[regionId]
	local host = names and character:FindFirstChild(names[1])
	if not host or not host:IsA("BasePart") then return nil end
	return function(): Vector3?
		return if host.Parent then host.Position + host.CFrame.LookVector * (host.Size.Z / 2) else nil
	end
end

-- The spell lands: strands run to every region that got better, or to the chest when only health came back.
local function releaseSigil(caster: Model, target: Model, layout: string, mask: unknown)
	local sigil = sigils[caster] or openSigil(caster, 0, layout) -- no Start seen: it appears whole
	if not sigil then return end
	local ends: { () -> Vector3? } = {}
	if type(mask) == "number" then
		for index, regionId in LimbData.Regions do
			local spot = if bit32.extract(mask, (index - 1) * 2, 2) > 0 then regionSpot(target, regionId) else nil
			if spot then table.insert(ends, spot) end
		end
	end
	if #ends == 0 then
		local chest = regionSpot(target, "Torso")
		if chest then table.insert(ends, chest) end
	end
	local now = os.clock()
	sigil.release(now, ends)
	landing[target] = now + SigilFX.landTime()
	landed[target] = layout
	-- it now plays out by itself; a new cast may start its own
	charges[caster] = nil
	sigils[caster] = nil
end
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

]=] }, { [=[
			if not character.Parent then return false end
			local u = (now - t0) / recipe.Time
			if u < 0 then return true end
			if u >= 1 then return false end
]=], [=[
			if not character.Parent then return false end
			awaitStrands(now)
			local u = math.max((now - t0) / recipe.Time, held)
			if now < t0 and held == 0 then return true end
			if u >= 1 then return false end
]=] }, { [=[
				drawMark(mark, u)
			end
			return true
		end,
]=], [=[
				drawMark(mark, u)
			end
			tintMarks(now)
			return true
		end,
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
	local pooled = blockPool:size() + leafPool:size() + ringPool:size() + kitPool:size() + pillarPool:size() + highlightPool:size() + SigilFX.pooled()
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
table.insert(PATCHES, { path = 'ReplicatedStorage.CharacterLayers', hunks = { { [=[
--   drop      studs the whole body sinks (buckling knees)
-- Angles use the WeaponAnims convention (degrees, parent space).
]=], [=[
--   drop      studs the whole body sinks (buckling knees)
--   cast      the arm a caster holds a sigil on (SpellFX): s.cast[key] = {x, y, z}, s.castW = weight
-- Angles use the WeaponAnims convention (degrees, parent space).
]=] }, { [=[

local function clampA(v)
]=], [=[

-- True while a spell holds the character's arm up: two-handed weapons then let the left hand go.
function L.casting(char)
	local s = states[char]
	return s ~= nil and (s.castW or 0) > 0.1
end

local function clampA(v)
]=] }, { [=[
	end
	if key == "R" and s.drop ~= 0 then
]=], [=[
	end
	-- [ElysiumMendSigil] the arm that casts, held out through its sigil
	local held = s.cast and s.cast[key]
	if held and s.castW and s.castW > 0.001 then
		cf = cf:Lerp(ANIM.toJoint(joint, held), math.min(s.castW, 1))
	end
	if key == "R" and s.drop ~= 0 then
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


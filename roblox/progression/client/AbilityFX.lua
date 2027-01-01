--!strict
-- Purpose: draws abilities on this client: the seal that fills while a spell is charged, the sign that says how to answer it, where it lands, and what lies on the ground or on a fighter. Cosmetic only.
-- Dependencies: AbilityDeck (school, answer), ProgressionConfig (times), ElysiumTheme through ElysiumUI (colours), ObjectPool, QualityService. Pictures: none, everything is drawn from thin frames.
-- Public API: charge(d), sign(d), land(d), drop(d), zone(d), quake(d), crawl(d), spark(d), blink(d), parried(d), tether(d), smoke(d), decoy(d), unzone(d), line(char, reach, seconds), watch(char) -> stop, stats(), stop().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Folder = ReplicatedStorage:WaitForChild("Progression")
local Deck = require(Folder:WaitForChild("AbilityDeck")) :: any
local C = require(Folder:WaitForChild("ProgressionConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

type Data = { [string]: any }
type Effect = { key: any, kind: string, step: (number) -> boolean, done: () -> (), data: Data? }
type Glyph = { part: any, gui: any, fill: any, still: any, moving: any, kind: string, on: any? }

local CAST = C.Abilities.Cast
local CFG = {
	Range = 130, -- studs from the camera; further away nothing is drawn
	Most = 40, -- effects at once; the oldest goes first
	Segments = { [0] = 12, 18, 26, 32 }, -- how many strokes make a ring, by quality level
	Wedges = { [0] = 0, 6, 8, 8 },
	Sparks = { [0] = 0, 8, 16, 26 },
	SealSize = 3.4, BlowSize = 2.1, TargetSize = 4.2, MarkSize = 1.1, -- studs
	SealAhead = 1.8, SealUp = 0.9,
	Middle = 1.5, Spikes = 10, -- the school's symbol against its drawing below; spikes round a sign that can only be dodged
	Faint = 0.55, Fill = 0.86, -- how see-through the small wedges and the ground of a spot are
	Closing = 1.9, -- how much wider the closing ring starts
	Stroke = 0.026, Fine = 0.016, -- as a share of the sign
	BoltSpeed = 85, BoltShare = 0.75, BoltSize = 0.55, -- studs a second; at most this share of the sign's time is flight
	Fade = 0.22, Pulse = 0.35, Lift = 0.3, Grass = 1, Step = 2, Hump = 1.5, Look = 0.15, -- a ground sign: studs over a floor, over open land with grass on it, a step that still counts as ground, the most a hump lifts it, seconds between two looks
	FadedSeal = 0.8, FadedBody = 0.6, Tether = 0.14, -- what Look Twice sees through; studs
	Canvas = 512,
}
local Col, Strike = UI.Color, UI.Strike
local WHITE: Color3 = Strike.Cut
local SCHOOL: { [string]: Color3 } = {
	Fire = Strike.Fire, Storm = Strike.StormGlow, Sea = Strike.Sea, Holy = Col.CastGold, Blood = Strike.BloodEdge:Lerp(Col.Ink, 0.25), Nature = Col.Verdigris,
	Death = Col.Alarm:Lerp(Col.Wax, 0.5):Lerp(Col.Bg, 0.12), -- rust, much duller than fire
	Force = Col.InkSoft, Ash = Col.Tide:Lerp(Col.Ink, 0.5), -- a cold pale grey-blue
}
-- the middle of a seal, in wedge strokes: { x, y, x2, y2 } from -1 to 1
local MIDDLE: { [string]: { { number } } } = {
	Fire = { { 0, 0.3, 0, -0.35 }, { -0.2, 0.3, -0.1, -0.1 }, { 0.2, 0.3, 0.1, -0.1 } },
	Storm = { { 0.12, -0.35, -0.12, 0 }, { -0.12, 0, 0.12, 0 }, { 0.12, 0, -0.12, 0.35 } },
	Sea = { { -0.32, 0.1, -0.1, -0.1 }, { -0.1, -0.1, 0.1, 0.1 }, { 0.1, 0.1, 0.32, -0.1 } },
	Holy = { { 0, -0.34, 0.24, 0 }, { 0.24, 0, 0, 0.34 }, { 0, 0.34, -0.24, 0 }, { -0.24, 0, 0, -0.34 } },
	Blood = { { -0.24, -0.25, 0, 0.1 }, { 0.24, -0.25, 0, 0.1 }, { 0, 0.1, 0, 0.35 } },
	Nature = { { 0, 0.35, 0, -0.3 }, { 0, 0, -0.25, -0.22 }, { 0, 0, 0.25, -0.22 } },
	Death = { { -0.22, 0.32, -0.22, -0.28 }, { 0.22, 0.32, 0.22, -0.28 }, { -0.3, -0.28, 0.3, -0.28 } },
	Force = { { -0.3, 0, 0.3, 0 }, { 0.1, -0.18, 0.3, 0 }, { 0.1, 0.18, 0.3, 0 } },
	Ash = { { -0.34, 0.26, 0, -0.26 }, { 0, -0.26, 0.34, 0.26 }, { -0.16, 0.26, 0.16, 0.26 } },
}
-- what lies on a fighter and can be seen by everyone: attribute -> colour and strokes over the head
local MARKS: { [string]: { color: Color3, lines: { { number } }, count: boolean? } } = {
	Named = { color = Col.Alarm, lines = { { -0.8, -0.8, 0, 0 }, { 0.8, -0.8, 0, 0 }, { 0, 0, 0, 0.9 } } },
	WeakPoint = { color = Col.Alarm, lines = { { -0.7, 0, -0.2, 0 }, { 0.7, 0, 0.2, 0 }, { 0, -0.7, 0, -0.2 }, { 0, 0.7, 0, 0.2 } } },
	Signs = { color = Col.InkSoft, lines = { { -0.8, -0.4, -0.8, 0.4 }, { -0.4, -0.4, -0.4, 0.4 }, { 0, -0.4, 0, 0.4 }, { 0.4, -0.4, 0.4, 0.4 }, { 0.8, -0.4, 0.8, 0.4 } }, count = true }, -- Ring of Signs: one stroke for each
	BloodMark = { color = Strike.BloodEdge, lines = MIDDLE.Blood },
	Bud = { color = Col.Verdigris, lines = MIDDLE.Nature },
	Stubborn = { color = Col.Wine, lines = { { -0.7, 0, 0.7, 0 }, { 0, -0.7, 0, 0.7 } } },
	Mirror = { color = Col.InkSoft, lines = { { 0.7, -0.4, -0.5, -0.4 }, { -0.7, 0.4, 0.5, 0.4 } } },
	Borrowed = { color = SCHOOL.Death, lines = { { -0.5, -0.8, 0.5, 0.8 }, { 0.5, -0.8, -0.5, 0.8 }, { -0.5, -0.8, 0.5, -0.8 }, { -0.5, 0.8, 0.5, 0.8 } } },
}

local FX = {}
local effects: { Effect } = {}
local loop: RBXScriptConnection? = nil
local holder = Instance.new("Folder")
holder.Name = "AbilityFX"
holder.Parent = workspace

local function quality(): number return QualityService.GetLevel() end
local function rootOf(char: any): any return typeof(char) == "Instance" and char.Parent and char:FindFirstChild("HumanoidRootPart") or nil end
local function near(at: Vector3): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - at).Magnitude <= CFG.Range
end
-- a card that acts like an ability (CardDeeds) has no entry in the deck: it is drawn plainly, without a seal
local PLAIN = { group = "Card", magic = false, answer = "P" }
local function defOf(id: string): any return Deck.ById[id] or PLAIN end
local function colorOf(id: string): Color3
	local def = Deck.ById[id]
	return def and SCHOOL[def.group] or WHITE
end
local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return f.Magnitude > 0.01 and f.Unit or Vector3.new(0, 0, -1)
end

---------------------------------------------------------------------------
-- The frame loop: runs only while something is drawn
---------------------------------------------------------------------------
local function finish(i: number)
	local e = table.remove(effects, i)
	if e then e.done() end
end
local function frame()
	local t = os.clock()
	for i = #effects, 1, -1 do
		local e = effects[i]
		if e and not e.step(t) then finish(i) end
	end
	if #effects == 0 and loop then
		loop:Disconnect()
		loop = nil
	end
end
local function add(kind: string, key: any, step: (number) -> boolean, done: () -> (), data: Data?): Effect
	local e: Effect = { kind = kind, key = key, step = step, done = done, data = data }
	table.insert(effects, e)
	if #effects > CFG.Most then finish(1) end
	if not loop then loop = RunService.RenderStepped:Connect(frame) end
	return e
end
local function clear(kind: string, key: any)
	for i = #effects, 1, -1 do
		local e = effects[i]
		if e and e.kind == kind and e.key == key then finish(i) end
	end
end

---------------------------------------------------------------------------
-- Glyphs: signs drawn from thin frames, facing the camera or flat on the ground
---------------------------------------------------------------------------
local function canvas(parent: any): any
	return UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = parent })
end
local function newGlyph(flatOne: boolean): Glyph
	local part = Instance.new("Part")
	part.Name = flatOne and "GroundSign" or "Sign"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency, part.Size = 1, Vector3.new(0.1, 0.1, 0.1)
	local gui: any = Instance.new(flatOne and "SurfaceGui" or "BillboardGui")
	gui.LightInfluence, gui.Brightness, gui.MaxDistance = 0, 1.6, CFG.Range
	gui.ClipsDescendants = false
	if flatOne then
		gui.Face, gui.SizingMode, gui.CanvasSize = Enum.NormalId.Top, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(CFG.Canvas, CFG.Canvas)
	end
	gui.Adornee, gui.Parent = part, part
	local fill = canvas(gui)
	fill.Name = "Round"
	fill.Size, fill.BackgroundTransparency, fill.Visible = UDim2.fromScale(0.96, 0.96), CFG.Fill, false
	UI.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = fill })
	return { part = part, gui = gui, fill = fill, still = canvas(gui), moving = canvas(gui), kind = flatOne and "flat" or "board" }
end
local spare: { [string]: { Glyph } } = { flat = {}, board = {} }
local strokes = ObjectPool.new(function(): Instance
	return UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0 })
end, 600)

local function takeGlyph(kind: string, size: number): Glyph
	local g = table.remove(spare[kind]) or newGlyph(kind == "flat")
	if kind == "board" then g.gui.Size = UDim2.fromScale(size, size) else g.part.Size = Vector3.new(size, 0.05, size) end
	g.moving.Size, g.fill.Visible = UDim2.fromScale(1, 1), false
	g.part.Parent = holder
	return g
end
local function wipe(parent: any) for _, s in ipairs(parent:GetChildren()) do strokes:give(s) end end
local function giveGlyph(g: Glyph)
	wipe(g.still)
	wipe(g.moving)
	g.part.Parent, g.on = nil, nil
	if #spare[g.kind] < 16 then table.insert(spare[g.kind], g) else g.part:Destroy() end
end
-- one stroke between two points; the sign's own square goes from -1 to 1
local function stroke(parent: any, x: number, y: number, x2: number, y2: number, thick: number, color: Color3): any
	local s = strokes:take() :: any
	local dx, dy = x2 - x, y2 - y
	s.Position = UDim2.fromScale(0.5 + (x + x2) / 4, 0.5 + (y + y2) / 4)
	s.Size = UDim2.fromScale(math.sqrt(dx * dx + dy * dy) / 2 + thick * 0.35, thick)
	s.Rotation = math.deg(math.atan2(dy, dx))
	s.BackgroundColor3, s.BackgroundTransparency = color, 0
	s.Parent = parent
	return s
end
-- a wedge pressed into clay: a broad head and a thin tail; on the lowest levels one plain stroke
local function wedge(parent: any, x: number, y: number, x2: number, y2: number, color: Color3, share: number?, clear: number?)
	local thick, see = CFG.Stroke * (share or 1), clear or 0
	if quality() < 2 then
		stroke(parent, x, y, x2, y2, thick * 1.4, color).BackgroundTransparency = see
		return
	end
	local hx, hy = x + (x2 - x) * 0.3, y + (y2 - y) * 0.3
	stroke(parent, x, y, hx, hy, thick * 2.6, color).BackgroundTransparency = see
	stroke(parent, hx, hy, x + (x2 - x) * 0.6, y + (y2 - y) * 0.6, thick * 1.5, color).BackgroundTransparency = see
	stroke(parent, x + (x2 - x) * 0.6, y + (y2 - y) * 0.6, x2, y2, thick * 0.7, color).BackgroundTransparency = see
end
local function arc(parent: any, radius: number, from: number, to: number, count: number, thick: number, color: Color3, skip: number?)
	for i = 1, count do
		if not skip or i % skip ~= 0 then
			local a, b = from + (to - from) * (i - 1) / count, from + (to - from) * i / count
			stroke(parent, math.sin(a) * radius, -math.cos(a) * radius, math.sin(b) * radius, -math.cos(b) * radius, thick, color)
		end
	end
end
local function ring(parent: any, radius: number, thick: number, color: Color3, skip: number?)
	local n = CFG.Segments[quality()]
	arc(parent, radius, 0, math.pi * 2, skip and 24 or n, thick, color, skip)
end
local function fade(parent: any, to: number) for _, s in ipairs(parent:GetChildren()) do (s :: any).BackgroundTransparency = to end end

-- How to answer it is told by the outline alone, on a fighter and on the ground, always in the school's own colour:
--   P (and N) a whole ring: parry or block. R a ring with one arrowhead outside, turned back at the caster: a parry sends it back.
--   G four thick pieces with wide gaps: it goes through a guard. D no ring, spikes outward: only a dodge helps.
-- A shape on the ground ends exactly where the blow ends, so there the spikes and the arrowhead lie inside.
local function spikes(parent: any, count: number, from: number, to: number, a: number, b: number, thick: number, color: Color3)
	for i = 1, count do
		local at = a + (b - a) * (i - 0.5) / count
		local x, y, mid = math.sin(at), -math.cos(at), from + (to - from) * 0.55
		stroke(parent, x * from, y * from, x * mid, y * mid, thick * 2.6, color)
		stroke(parent, x * mid, y * mid, x * to, y * to, thick * 1.2, color)
	end
end
local function pieces(parent: any, r: number, a: number, b: number, count: number, thick: number, color: Color3)
	local part = (b - a) / count
	for i = 1, count do
		local mid = a + part * (i - 0.5)
		arc(parent, r, mid - part * 0.28, mid + part * 0.28, 4, thick * 2.4, color)
	end
end
local function arrow(parent: any, x: number, y: number, size: number, thick: number, color: Color3) -- its tip points down, to the caster
	stroke(parent, x - size, y - size * 0.75, x, y, thick * 3.4, color)
	stroke(parent, x + size, y - size * 0.75, x, y, thick * 3.4, color)
end
-- bare: the closing copy of an outline, without the arrowhead
local function outline(parent: any, answer: string, thick: number, color: Color3, onGround: boolean?, bare: boolean?)
	local r = onGround and 0.97 or 0.86
	if answer == "G" then
		pieces(parent, r, 0, math.pi * 2, 4, thick, color)
	elseif answer == "D" then
		spikes(parent, CFG.Spikes, onGround and 0.5 or 0.74, onGround and 0.97 or 1.18, 0, math.pi * 2, onGround and thick * 0.6 or thick, color)
	else
		ring(parent, r, thick, color)
		if answer == "R" and not bare then arrow(parent, 0, onGround and 0.86 or 1.62, onGround and 0.2 or 0.55, thick, color) end
	end
end

local function seal(parent: any, id: string, color: Color3)
	local def = defOf(id)
	for _, l in ipairs(MIDDLE[def.group] or {}) do wedge(parent, l[1] * CFG.Middle, l[2] * CFG.Middle, l[3] * CFG.Middle, l[4] * CFG.Middle, color, 1.3) end
	local n = CFG.Wedges[quality()]
	for i = 1, n do -- wedges round the middle, one long, one short
		local a = (i - 0.5) / n * math.pi * 2
		local from, to = 0.6, i % 2 == 0 and 0.76 or 0.71
		wedge(parent, math.sin(a) * to, -math.cos(a) * to, math.sin(a) * from, -math.cos(a) * from, color, 0.6, CFG.Faint)
	end
end
-- in front of the caster's chest, at the side of the casting hand
local function sealAt(root: any): Vector3
	local cf = root.CFrame
	return cf.Position + cf.LookVector * CFG.SealAhead + cf.RightVector * 0.7 + Vector3.new(0, CFG.SealUp, 0)
end

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
rays.RespectCanCollide = true
local UP = Vector3.new(0, 1, 0)
local function floorAt(at: Vector3, char: any, more: number): (Vector3?, boolean)
	rays.FilterDescendantsInstances = { holder, char or holder }
	local hit = workspace:Raycast(at + UP * (3 + more), UP * -(16 + 2 * more), rays)
	if not hit then return nil, false end
	return hit.Position, hit.Instance:FindFirstAncestor("Ground") ~= nil -- the land of the map; roads and floors are other parts
end
-- How the ground lies under a sign: its middle, its upward direction, and how high a sign must float so that no hump of it sticks through.
local function under(at: Vector3, dir: Vector3, long: number, wide: number, char: any): (Vector3, Vector3)
	local hit, grass = floorAt(at, char, 0)
	local middle = hit or at - Vector3.new(0, 2.8, 0)
	local side = dir:Cross(UP)
	-- a ledge or a roof beside it is not this ground: there the middle's own height counts
	local steep = CFG.Step + 0.5 * math.max(long, wide)
	local function height(x: number, y: number): number
		local p = floorAt(middle + dir * y * long + side * x * wide, char, steep)
		return p and math.abs(p.Y - middle.Y) <= steep and p.Y - middle.Y or 0
	end
	local ahead, behind, right, left = height(0, 0.9), height(0, -0.9), height(0.9, 0), height(-0.9, 0)
	local up = (side * wide * 1.8 + UP * (right - left)):Cross(dir * long * 1.8 + UP * (ahead - behind)).Unit
	if up.Y < 0 then up = -up end
	-- the plane through the middle of the four; what stands above it lifts the sign
	local along, across = (ahead + behind) / 2, (right + left) / 2
	local base = (along + across) / 2
	local lift = math.max(-base, along - base, across - base, 0)
	for _, c in ipairs({ { 0.5, 0.5 }, { -0.5, 0.5 }, { 0.5, -0.5 }, { -0.5, -0.5 } }) do
		lift = math.max(lift, height(c[1], c[2]) - base - (right - left) / 1.8 * c[1] - (ahead - behind) / 1.8 * c[2])
	end
	return middle + UP * (base + math.min(lift, CFG.Hump) + (grass and CFG.Grass or CFG.Lift)), up
end
-- Flat on the ground, the top of its canvas pointing where dir points. The top of a SurfaceGui on a part's upper face lies towards the
-- part's -X, so the part's X runs along dir and its Z across. A sign that moves with its caster looks at the ground again now and then.
local function lay(g: Glyph, at: Vector3, dir: Vector3, char: any)
	local t = os.clock()
	local on = g.on
	if not on or t - on.t >= CFG.Look or (on.dir - dir).Magnitude > 0.05 then
		local spot, up = under(at, dir, g.part.Size.X / 2, g.part.Size.Z / 2, char)
		on = { t = t, dir = dir, up = up, high = spot.Y, x = at.X, z = at.Z }
		g.on = on
	end
	local o = on :: any
	local up = o.up :: Vector3
	local spot = Vector3.new(at.X, o.high - (up.X * (at.X - o.x) + up.Z * (at.Z - o.z)) / up.Y, at.Z)
	g.part.CFrame = CFrame.lookAt(spot, spot + dir:Cross(up), up)
end

---------------------------------------------------------------------------
-- Small things that fly off
---------------------------------------------------------------------------
local bursts = ObjectPool.new(function(): Instance
	local p = Instance.new("Part")
	p.Name = "Burst"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency, p.Size = 1, Vector3.new(0.2, 0.2, 0.2)
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Enabled, e.Rate = "Sparks", false, 0
	e.LightEmission, e.LightInfluence = 0.7, 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime, e.Speed = NumberRange.new(0.25, 0.5), NumberRange.new(5, 12)
	e.SpreadAngle, e.Drag, e.Acceleration = Vector2.new(180, 180), 4, Vector3.new(0, -8, 0)
	e.Parent = p
	return p
end, 12)
local function burst(at: Vector3, color: Color3, share: number?)
	local n = math.floor(CFG.Sparks[quality()] * (share or 1))
	if n <= 0 or not near(at) then return end
	local p = bursts:take() :: any
	p.CFrame, p.Parent = CFrame.new(at), holder
	p.Sparks.Color = ColorSequence.new(color)
	p.Sparks:Emit(n)
	local ends = os.clock() + 0.6
	add("burst", nil, function(t) return t < ends end, function() bursts:give(p) end)
end
-- a ring that runs outward over the ground: the one thing every hit shows, also on the lowest level
local function pulse(at: Vector3, radius: number, color: Color3, char: any?, seconds: number?)
	if not near(at) then return end
	local g = takeGlyph("flat", radius * 2)
	ring(g.moving, 0.96, math.min(0.06, 0.5 / radius), color)
	lay(g, at, Vector3.new(0, 0, -1), char)
	local t0, time = os.clock(), seconds or CFG.Pulse
	add("pulse", nil, function(t)
		local u = (t - t0) / time
		if u >= 1 then return false end
		local e = 1 - (1 - u) * (1 - u)
		g.moving.Size = UDim2.fromScale(0.25 + 0.75 * e, 0.25 + 0.75 * e)
		fade(g.moving, u * u)
		return true
	end, function() giveGlyph(g) end)
end

local bolts = ObjectPool.new(function(): Instance
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Material = "Bolt", Enum.PartType.Ball, Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size = Vector3.one * CFG.BoltSize
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, CFG.BoltSize / 2, 0), Vector3.new(0, -CFG.BoltSize / 2, 0)
	a.Parent, b.Parent = p, p
	local trail = Instance.new("Trail")
	trail.Name, trail.Attachment0, trail.Attachment1 = "Trail", a, b
	trail.Lifetime, trail.LightEmission, trail.LightInfluence, trail.FaceCamera = 0.18, 0.7, 0, true
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = p
	return p
end, 12)
-- leaves the hand so that it arrives when the sign ends: what you see is what you parry
local function fly(from: any, target: any, id: string, ends: number, seconds: number)
	local a, b = rootOf(from), rootOf(target)
	if not (a and b) then return end
	local time = math.clamp((a.Position - b.Position).Magnitude / CFG.BoltSpeed, 0.12, math.max(0.12, seconds * CFG.BoltShare))
	local p: any, start: Vector3? = nil, nil
	local color = colorOf(id)
	add("bolt", from, function(t)
		if t < ends - time then return true end
		local to = rootOf(target)
		if t >= ends or not to then return false end
		if not p then
			local r = rootOf(from)
			if not r then return false end
			start = sealAt(r)
			p = bolts:take()
			p.Color, p.Trail.Color = color, ColorSequence.new(color)
			p.CFrame, p.Parent = CFrame.new(start :: Vector3), holder
			p.Trail:Clear()
		end
		local u = 1 - (ends - t) / time
		p.CFrame = CFrame.lookAt((start :: Vector3):Lerp(to.Position, u), to.Position)
		return true
	end, function() if p then bolts:give(p) end end)
end

---------------------------------------------------------------------------
-- Charging: the ring draws itself, stroke by stroke, and is whole when the spell is full
---------------------------------------------------------------------------
function FX.charge(d: Data)
	local root = rootOf(d.char)
	if not root or not near(root.Position) then return end
	clear("charge", d.char)
	local color = colorOf(d.id)
	local g = takeGlyph("board", CFG.SealSize)
	seal(g.still, d.id, color)
	outline(g.moving, defOf(d.id).answer, CFG.Stroke, color)
	local parts = g.moving:GetChildren()
	local t0 = os.clock() - (d.held or 0)
	local most = CAST.Full + CAST.HoldFor + 1.5
	add("charge", d.char, function(t)
		local r = rootOf(d.char)
		if not r or t - t0 > most then return false end
		g.part.CFrame = CFrame.new(sealAt(r))
		local u = math.clamp((t - t0) / CAST.Full, 0, 1)
		for i, s in ipairs(parts) do (s :: any).BackgroundTransparency = d.faded and CFG.FadedSeal or u * #parts >= i and 0 or 0.85 end -- faded: Look Twice sees that this seal lies
		-- whole: it breathes a little, so that the caster feels the moment without looking
		local size = u >= 1 and 1 + 0.03 * math.sin((t - t0) * 9) or 0.8 + 0.2 * u
		g.moving.Size = UDim2.fromScale(size, size)
		return true
	end, function() giveGlyph(g) end)
end
function FX.drop(d: Data)
	local root = rootOf(d.char)
	clear("charge", d.char)
	clear("sign", d.char)
	clear("bolt", d.char)
	if not root or not near(root.Position) then return end
	burst(sealAt(root), Col.Fog, 0.5) -- it flakes off like clay
end

---------------------------------------------------------------------------
-- The sign: how to answer, where, and when
---------------------------------------------------------------------------
local function closing(d: Data, on: any, size: number, color: Color3, ends: number, seconds: number, withSeal: boolean)
	local g = takeGlyph("board", size)
	if withSeal then seal(g.still, d.id, color) end
	outline(g.still, d.answer, CFG.Stroke, color)
	outline(g.moving, d.answer, CFG.Fine, color, false, true)
	add("sign", d.char, function(t)
		local r = rootOf(on)
		if not r or t >= ends then return false end
		g.part.CFrame = CFrame.new(on == d.target and r.Position or sealAt(r))
		local s = 1 + (CFG.Closing - 1) * math.clamp((ends - t) / seconds, 0, 1)
		g.moving.Size = UDim2.fromScale(s, s)
		return true
	end, function() giveGlyph(g) end)
end
-- the ground it will hit, in the same outlines. From the caster outward the inner line reaches the edge as it lands; a spot is filled faintly and closes to its middle.
local function ground(d: Data, color: Color3, ends: number, seconds: number)
	local shape = d.shape
	local size = shape == "line" and 1 or (d.r or d.long or 6) * 2
	if shape == "cone" then size = (d.long or d.r) * 2 end
	local g = takeGlyph("flat", size)
	local mark, answer = color, d.answer
	local thin = math.min(0.05, 0.22 / size * 2)
	if shape == "line" then
		g.part.Size = Vector3.new(d.long, 0.05, d.r)
		local side = math.min(0.2, 0.2 / d.r)
		local function bar(x: number, y: number, w: number, h: number)
			local s = strokes:take() :: any
			s.Rotation, s.Position, s.Size = 0, UDim2.fromScale(x, y), UDim2.fromScale(w, h)
			s.BackgroundColor3, s.BackgroundTransparency, s.Parent = mark, 0.1, g.still
		end
		for _, x in ipairs({ -1, 1 }) do
			if answer == "D" then -- teeth along both sides, pointing out
				local count = math.max(4, math.floor(d.long / 1.4))
				local long, thick = 0.34, math.min(0.5 / count, 0.4 / d.long)
				for i = 1, count do
					bar(0.5 + x * (0.5 - long * 0.75), (i - 0.5) / count, long / 2, thick * 1.8)
					bar(0.5 + x * (0.5 - long * 0.25), (i - 0.5) / count, long / 2, thick * 0.8)
				end
			elseif answer == "G" then
				for i = 1, 3 do bar(0.5 + x * (0.5 - side), (i - 0.5) / 3, side * 2, 0.19) end
			else
				bar(0.5 + x * (0.5 - side / 2), 0.5, side, 1)
			end
		end
		if answer == "R" then -- the arrowhead at the caster's end, as steps because a long face stretches slanted strokes
			for i = 0, 2 do bar(0.5, 1 - (0.35 + i * 0.35) / d.long, 0.12 + i * 0.16, 0.3 / d.long) end
		end
		local front = strokes:take() :: any
		front.Rotation, front.Size, front.BackgroundColor3, front.BackgroundTransparency, front.Parent = 0, UDim2.fromScale(1, 0.2 / d.long), mark, 0, g.moving
	elseif shape == "cone" then
		local half = math.acos(math.clamp(d.arc or 0.5, -1, 1))
		for _, p in ipairs({ g.still, g.moving }) do
			if answer == "D" then
				spikes(p, math.max(4, math.floor(half * 5)), 0.55, 0.97, -half, half, thin * 0.6, mark)
			elseif answer == "G" then
				pieces(p, 0.95, -half, half, 3, thin, mark)
			else
				arc(p, 0.97, -half, half, math.max(6, math.floor(CFG.Segments[quality()] / 2)), thin, mark)
			end
		end
		if answer == "R" then arrow(g.still, 0, -0.28, 0.14, thin, mark) end
		for _, s in ipairs({ -1, 1 }) do stroke(g.still, 0, 0, math.sin(half) * s * 0.97, -math.cos(half) * 0.97, thin, mark) end
	else
		outline(g.still, answer, thin, mark, true)
		outline(g.moving, answer, thin * 0.7, mark, true, true)
		if shape == "spot" then g.fill.BackgroundColor3, g.fill.Visible = mark, true end
	end
	add("sign", d.char, function(t)
		if t >= ends then return false end
		local r = rootOf(d.char)
		local at, dir = d.at, d.dir or Vector3.new(0, 0, -1)
		if not at then
			if not r then return false end
			at = r.Position
			if not defOf(d.id).magic then dir = flat(r.CFrame.LookVector) end
			if shape == "line" then at += flat(dir) * d.long / 2 end
		end
		lay(g, at, flat(dir), d.char)
		local u = 1 - math.clamp((ends - t) / seconds, 0, 1)
		if shape == "line" then
			local front = g.moving:GetChildren()[1] :: any
			if front then front.Position = UDim2.fromScale(0.5, 1 - u) end
		else
			local wide = math.max(0.02, shape == "spot" and 1 - u or u)
			g.moving.Size = UDim2.fromScale(wide, wide)
		end
		return true
	end, function() giveGlyph(g) end)
end

function FX.sign(d: Data)
	local root = rootOf(d.char)
	local def = defOf(d.id)
	if not root or not near(d.at or root.Position) then return end
	if not d.back then clear("charge", d.char) end
	local color = colorOf(d.id)
	local now = os.clock()
	local function one(ends: number, seconds: number, first: boolean)
		if d.target then
			closing(d, d.target, CFG.TargetSize, color, ends, seconds, false)
			if def.magic or d.fly then fly(d.char, d.target, d.id, ends, seconds) end
		elseif d.at or d.shape == "around" or d.shape == "cone" or d.shape == "line" then
			if d.r then ground(d, color, ends, seconds) end
		end
		if first and (def.magic or not d.target) then closing({ char = d.char, id = d.id, answer = d.answer }, d.char, def.magic and CFG.SealSize or CFG.BlowSize, color, ends, seconds, def.magic) end
	end
	one(now + d.time, d.time, true)
	-- each later blow of the same ability gets a closing ring of its own
	for i = 2, d.n or 1 do
		local gap = d.gap or 0.2
		local starts = now + d.time + (i - 2) * gap
		local key = d.char
		add("sign", key, function(t)
			if t < starts then return true end
			one(starts + gap, gap, false)
			return false
		end, function() end)
	end
end

function FX.land(d: Data)
	local root = rootOf(d.char)
	if not root then return end
	local color = colorOf(d.id)
	local target = rootOf(d.target)
	if target then
		pulse(target.Position, 3, color, d.target)
		burst(target.Position, color)
	elseif d.at then
		pulse(d.at, d.r or 4, color, nil)
		burst(d.at + Vector3.new(0, 1, 0), color)
	elseif d.shape == "around" then
		pulse(root.Position, d.r or 6, color, d.char)
		burst(root.Position, color)
	elseif d.shape == "line" or d.shape == "cone" then
		local dir = flat(d.dir or root.CFrame.LookVector)
		for i = 1, quality() + 1 do burst(root.Position + dir * (d.long or 6) * i / (quality() + 1), color, 0.5) end
		pulse(root.Position + dir * (d.long or 6) * 0.6, math.min(4, (d.long or 6) / 2), color, d.char)
	end
end

---------------------------------------------------------------------------
-- Things that stay on the ground
---------------------------------------------------------------------------
function FX.zone(d: Data)
	local color = colorOf(d.id)
	local wide = d.width
	local g = takeGlyph("flat", d.radius * 2)
	local thin = math.min(0.05, 0.3 / d.radius)
	if wide then
		g.part.Size = Vector3.new(math.max(1, d.radius), 0.05, wide)
		local s = strokes:take() :: any
		s.Rotation, s.Position, s.Size = 0, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 0.5)
		s.BackgroundColor3, s.BackgroundTransparency, s.Parent = color, 0.2, g.still
	else
		ring(g.still, 0.96, thin, color)
		ring(g.moving, 0.88, thin * 0.6, color)
	end
	local t0 = os.clock()
	local data: Data = { at = d.at, id = d.id }
	local laid: Vector3? = nil
	add("zone", d.id, function(t)
		if t - t0 >= d.time then return false end
		local on = d.on and rootOf(d.on)
		if d.on and not on then return false end
		local at = on and on.Position or data.at
		-- it is laid down anew only when it has moved
		if not laid or (laid - at).Magnitude > 0.2 then
			laid = at
			lay(g, at, flat(d.dir or Vector3.new(0, 0, -1)), d.on)
		end
		local left = d.time - (t - t0)
		if left < CFG.Fade then fade(g.still, 1 - left / CFG.Fade) end
		if not wide then
			local s = 0.94 + 0.06 * math.sin((t - t0) * 3)
			g.moving.Size = UDim2.fromScale(s, s)
		end
		return true
	end, function() giveGlyph(g) end, data)
end
-- a blow that struck the ground (Let It Fall)
function FX.quake(d: Data)
	local color = colorOf(d.id)
	pulse(d.at, d.r, color, nil)
	burst(d.at, color)
end
function FX.crawl(d: Data)
	local best, far = nil, 9
	for _, e in ipairs(effects) do
		if e.kind == "zone" and e.key == d.id and e.data and e.data.at then
			local off = (e.data.at - d.at).Magnitude
			if off < far then best, far = e, off end
		end
	end
	if best and best.data then best.data.at = d.at end
	if quality() >= 1 then burst(d.at, colorOf(d.id), 0.2) end
end

-- a zone that ended before its time (Good Snare)
function FX.unzone(d: Data)
	for i = #effects, 1, -1 do
		local e = effects[i]
		if e and e.kind == "zone" and e.key == d.id and e.data and e.data.at and (e.data.at - d.at).Magnitude < 1 then finish(i) end
	end
	burst(d.at, colorOf(d.id))
end
-- a line between two fighters: a hook, a line of light
function FX.tether(d: Data)
	local a, b = rootOf(d.char), rootOf(d.target)
	if not (a and b) or not near(a.Position) then return end
	clear("tether", d.char)
	local from, to, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	from.Parent, to.Parent = a, b
	beam.Attachment0, beam.Attachment1, beam.Color, beam.LightEmission = from, to, ColorSequence.new(WHITE), 0.6
	beam.Width0, beam.Width1, beam.FaceCamera, beam.Transparency = CFG.Tether, CFG.Tether, true, NumberSequence.new(0.25)
	beam.Parent = a
	local ends = os.clock() + d.time
	add("tether", d.char, function(t) return t < ends and rootOf(d.char) ~= nil and rootOf(d.target) ~= nil end, function()
		beam:Destroy()
		from:Destroy()
		to:Destroy()
	end)
end
-- Smoke Flower: a low cloud, thinner on a low quality level, never gone
function FX.smoke(d: Data)
	if not near(d.at) then return end
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = true, false, false, false, false, 1
	p.Size, p.CFrame = Vector3.new(d.radius * 1.4, 3, d.radius * 1.4), CFrame.new(d.at)
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color, e.Rate = "rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(Col.Fog), 8 * (1 + quality())
	e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(0.9, 1.4), NumberRange.new(0.5, 1.5), Vector2.new(180, 180)
	e.Size, e.Transparency = NumberSequence.new(3, 5), NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Parent, p.Parent = p, holder
	local ends = os.clock() + d.time
	add("smoke", d.char, function(t)
		if t >= ends then e.Enabled = false end
		return t < ends + 1.4
	end, function() p:Destroy() end)
end
-- The Cloak Stays: a copy of the body, standing as it stood. faded: Look Twice knows better
function FX.decoy(d: Data)
	local root = rootOf(d.char)
	if not root or not near(root.Position) then return end
	local char = d.char
	local was = char.Archivable
	char.Archivable = true
	local copy = char:Clone()
	char.Archivable = was
	if not copy then return end
	-- the copy of a body forgets its pose, so every part is put where the real one is now
	local now, then_ = char:GetDescendants(), copy:GetDescendants()
	local same = #now == #then_
	for i, x in ipairs(then_) do
		local o = same and now[i] or nil
		if x:IsA("BasePart") then
			x.Anchored, x.CanCollide, x.CanQuery, x.CanTouch, x.LocalTransparencyModifier = true, false, false, false, d.faded and CFG.FadedBody or 0
			if o and o:IsA("BasePart") then x.CFrame = o.CFrame end
		elseif x:IsA("Bone") and o and o:IsA("Bone") then
			x.Transform = o.Transform
		end
	end
	for _, x in ipairs(then_) do
		if x:IsA("LuaSourceContainer") or x:IsA("JointInstance") or x:IsA("Sound") or x:IsA("Animator") then x:Destroy() end
	end
	local hum = copy:FindFirstChildOfClass("Humanoid")
	if hum then hum.RequiresNeck, hum.BreakJointsOnDeath, hum.EvaluateStateMachine = false, false, false end
	copy.Name, copy.Parent = "Decoy", holder
	local ends = os.clock() + d.time
	add("decoy", d.char, function(t) return t < ends end, function() copy:Destroy() end)
end
function FX.spark(d: Data)
	local r = rootOf(d.target)
	local at = d.at or r and r.Position
	if at then burst(at, colorOf(d.id), d.n and math.clamp(d.n / 4, 0.3, 1) or 0.6) end
end
function FX.blink(d: Data)
	pulse(d.from, 3, Col.InkSoft, d.char)
	pulse(d.to, 3, Col.InkSoft, d.char)
	burst(d.from, Col.InkSoft, 0.6)
end
function FX.parried(d: Data)
	local r = rootOf(d.by)
	if not r then return end
	clear("bolt", d.char)
	pulse(r.Position, 4, WHITE, d.by, 0.25)
	burst(r.Position + r.CFrame.LookVector * 1.5, colorOf(d.id), 0.7)
end

-- "Where It Will Be": a thin line along the way an attack is going to take
function FX.line(char: any, reach: number, seconds: number)
	local root = rootOf(char)
	if not root or not near(root.Position) then return end
	clear("line", char)
	local g = takeGlyph("flat", 1)
	g.part.Size = Vector3.new(reach, 0.05, 0.35)
	local s = strokes:take() :: any
	s.Rotation, s.Position, s.Size, s.BackgroundColor3, s.BackgroundTransparency, s.Parent = 0, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), Col.Alarm, 0.25, g.still
	local ends = os.clock() + seconds
	add("line", char, function(t)
		local r = rootOf(char)
		if not r or t >= ends then return false end
		local dir = flat(r.CFrame.LookVector)
		lay(g, r.Position + dir * reach / 2, dir, char)
		return true
	end, function() giveGlyph(g) end)
end

---------------------------------------------------------------------------
-- What lies on a fighter: a small mark over the head
---------------------------------------------------------------------------
function FX.watch(char: any): () -> ()
	local shown: { [string]: Glyph } = {}
	local links: { RBXScriptConnection } = {}
	local function refresh(name: string)
		local look = MARKS[name]
		local me = Players.LocalPlayer and Players.LocalPlayer.Character
		local on = char:GetAttribute(name) ~= nil and not (me and me:GetAttribute("Colourless") and me ~= char)
		if look.count and shown[name] then
			local g = shown[name]
			shown[name] = nil
			g.gui.Adornee, g.gui.StudsOffsetWorldSpace = g.part, Vector3.zero
			giveGlyph(g)
		end
		if on and not shown[name] then
			local head = char:FindFirstChild("Head")
			if not head then return end
			local g = takeGlyph("board", CFG.MarkSize)
			local most = look.count and tonumber(char:GetAttribute(name)) or #look.lines
			for i, l in ipairs(look.lines) do if i > most then break end stroke(g.still, l[1], l[2], l[3], l[4], 0.12, look.color) end
			g.gui.Adornee, g.gui.StudsOffsetWorldSpace = head, Vector3.new(0, 1.9, 0)
			shown[name] = g
		elseif not on and shown[name] then
			local g = shown[name]
			shown[name] = nil
			g.gui.Adornee, g.gui.StudsOffsetWorldSpace = g.part, Vector3.zero
			giveGlyph(g)
		end
	end
	for name in pairs(MARKS) do
		table.insert(links, char:GetAttributeChangedSignal(name):Connect(function() refresh(name) end))
		refresh(name)
	end
	return function()
		for _, l in ipairs(links) do l:Disconnect() end
		for name, g in pairs(shown) do
			shown[name] = nil
			g.gui.Adornee, g.gui.StudsOffsetWorldSpace = g.part, Vector3.zero
			giveGlyph(g)
		end
	end
end

function FX.stats(): { active: number, spare: number, strokes: number }
	return { active = #effects, spare = #spare.flat + #spare.board, strokes = strokes:size() }
end
function FX.stop()
	for i = #effects, 1, -1 do finish(i) end
	if loop then loop:Disconnect() loop = nil end
end

return FX

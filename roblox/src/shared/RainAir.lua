--!strict
-- Purpose: rain in the air: large blurred drops before the eye, thousands of fine streaks in three depths, squalls that sweep across the land and sea, rain glowing round lamps.
-- Dependencies: RainMesh (shapes), WindField, FogService, QualityService, ElysiumTheme.Sky. Client only.
-- Public: start(folder), step(dt, eye, rain 0..1, flash 0..1), stop(), here() -> 0..1 how hard it rains at the eye, fall() -> Vector3 a drop's flight, open(x, y, z) -> boolean, squall(x, z) -> 0..1, setRays(params), ready(), CFG.
-- One part holds hundreds of drops. The parts stand in a lattice that falls with the rain; what leaves below comes in above, faded out before it jumps.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FogService = require(ReplicatedStorage:WaitForChild("FogService")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local RainMesh = require(ReplicatedStorage:WaitForChild("RainMesh")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local WindField = require(ReplicatedStorage:WaitForChild("WindField")) :: any

local RainAir = {}

local CFG = {
	Fall = { 58, 112 }, -- studs a second: a drizzle, a downpour
	Lean = 0.8, LocalLean = 1, -- share of the wind a drop takes; the second where a place has a wind of its own (the whirlpool)
	Turn = 0.35, -- seconds a drop takes to answer a change in the wind
	-- Hollow: from this quality level on the large ones stay away from the eye, where their drops would look like beams; smaller ones fall there
	-- depths: mesh, its size (Scale x 24 studs), boxes along each side, from which quality level, how strong, the least rain that shows it
	Depths = {
		{ Kind = "Near", Box = 11, Scale = 1, Side = 2, Level = 2, Alpha = 0.13, From = 0.45 },
		{ Kind = "Fine", Box = 24, Scale = 0.8, Side = 3, Level = 2, Alpha = 0.8, From = 0 },
		{ Kind = "Fine", Box = 24, Scale = 1.9, Side = 3, Level = 0, Alpha = 0.72, From = 0, Hollow = 2 },
		{ Kind = "Fine", Box = 24, Scale = 4.6, Side = 3, Level = 1, Alpha = 0.5, From = 0.35, Hollow = 1 },
		{ Kind = "Hard", Box = 24, Scale = 1.3, Side = 3, Level = 2, Alpha = 0.9, From = 1.1 }, -- only a downpour fills this one
	},
	Weak = "Thin", -- used in place of Fine at quality level 0 and 1
	Step = 0.03, -- a part's transparency is only written when it changes by this much
	-- squalls: the rain is never even. Cells of thicker rain wander with the wind; far ones are seen as grey curtains, near ones drench you
	Squall = {
		Seed = 5, Cell = 430, Chance = 0.62, Radius = { 90, 200 }, Speed = 0.85, -- Speed: share of the wind
		Between = 0.8, -- rain left between two squalls, in a storm
		Even = 0.75, -- the same in quiet rain (rain below Calm has no squalls to speak of)
		Calm = 0.5,
		Curtains = { [0] = 2, 4, 7, 10 }, Near = 130, Far = 900, Tall = { 230, 340 }, Wide = 2.1, Alpha = 0.8, Sink = 40, Dark = 0.38, -- Dark: darker than the sky behind it, paler than the sea
	},
	-- sheets: in a gust the rain comes in flying curtains, dozens of studs wide, that pass in a second
	Sheets = { Most = { [0] = 2, 5, 9, 14 }, From = 0.55, Reach = { 42, 120 }, Wide = { 0.8, 1.5 }, Tall = 1.15, Life = { 1, 1.6 }, Fade = 0.36, Sink = 0.45, Alpha = 0.22, Ground = 14, Near = 0.5, Ahead = 1.1 }, -- Wide, Tall: per stud of distance; Fade: seconds to come and to go; Near: share left where the eye is this close (Ground) over a floor or a deck
	Gust = { Every = 2.6, Share = 0.28 }, -- a pulse in the rain, and how much of it
	Fog = { Density = 0.5, Haze = 2.8, Weight = 0.7, From = 0.4 }, -- the horizon drowns in the rain
	Flash = { Alpha = 0.9, Tone = 0.8 }, -- lightning behind the rain: how much stronger and paler it shows
	-- cover: a drop box under a roof is not drawn
	Cover = { Cell = 8, High = 90, Rays = { [0] = 2, 3, 5, 8 }, Keep = 1.6, Fade = 0.3, Flat = 0.25, Most = 900 },
	Lamps = { Tag = "RainLamp", Most = { [0] = 0, 1, 3, 5 }, Range = 170, Radius = 8, Period = 0.34, Alpha = 0.95, Look = 0.7, Halo = 15, Glow = 0.4 },
	PerFrame = 6, -- parts made in one frame
}
RainAir.CFG = CFG

type Box = { part: BasePart, depth: number, i: number, j: number, k: number, shown: number, cover: number }
type Curtain = { part: BasePart, shown: number, cell: number } -- cell: the squall it stands for, 0 = free
type Sheet = { part: BasePart, at: Vector3, size: Vector3, t: number, life: number, alpha: number, shown: number }
type Light = { a: BasePart, b: BasePart, halo: BasePart, lamp: any, turnA: number, turnB: number, wasA: number, wasB: number }

local floor, sqrt, abs, max, min, cos, sin = math.floor, math.sqrt, math.abs, math.max, math.min, math.cos, math.sin
local clamp = math.clamp
local TAU = 2 * math.pi

local folder: Instance? = nil
local boxes: { Box } = {}
local curtains: { Curtain } = {}
local sheets: { Sheet } = {}
local lights: { Light } = {}
local moved: { BasePart }, frames: { CFrame } = {}, {}
local flow = Vector3.zero -- how far the rain has fallen and blown since the start
local drift = Vector3.zero -- how far the squalls have wandered
local flight = Vector3.new(0, -100, 0)
local amount, hereNow, clock = 0, 0, 0
local generation = 0
local built = false
local rays: RaycastParams? = nil
local roofs: { [number]: { top: number, at: number } } = {}
local roofCount, roofTurn = 0, 0
local overEye = -math.huge -- height of the roof over the eye
local fogOn, fogShown = false, 0
local lampsAt = 0
local connection: RBXScriptConnection? = nil

local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function hash(a: number, b: number, k: number): number
	local v = sin(a * 127.1 + b * 269.5 + k * 311.7 + CFG.Squall.Seed) * 43758.5453
	return v - floor(v)
end

---------------------------------------------------------------- squalls

-- The squall of cell (cx, cz) of the wandering pattern: its middle in the world, radius and strength; nil = none there.
local function squallOf(cx: number, cz: number): (number?, number, number, number)
	local S = CFG.Squall
	if hash(cx, cz, 1) > S.Chance then
		return nil, 0, 0, 0
	end
	local x = (cx + 0.2 + 0.6 * hash(cx, cz, 2)) * S.Cell + drift.X
	local z = (cz + 0.2 + 0.6 * hash(cx, cz, 3)) * S.Cell + drift.Z
	return x, z, S.Radius[1] + (S.Radius[2] - S.Radius[1]) * hash(cx, cz, 4), 0.55 + 0.45 * hash(cx, cz, 5)
end

-- How deep this spot lies in a squall, 0..1.
function RainAir.squall(x: number, z: number): number
	local S = CFG.Squall
	local cx, cz = floor((x - drift.X) / S.Cell), floor((z - drift.Z) / S.Cell)
	local most = 0
	for i = cx - 1, cx + 1 do
		for j = cz - 1, cz + 1 do
			local sx, sz, r, strong = squallOf(i, j)
			if sx then
				local d = sqrt((x - sx) ^ 2 + (z - sz) ^ 2)
				most = max(most, strong * smooth((r * 1.35 - d) / r))
			end
		end
	end
	return most
end

-- How hard it rains at a spot, 0..1.
local function thick(x: number, z: number): number
	local S, G = CFG.Squall, CFG.Gust
	local wild = smooth((amount - S.Calm) / (1 - S.Calm))
	local between = S.Even + (S.Between - S.Even) * wild
	local pulse = 1 - G.Share * wild * clamp(0.5 + math.noise(clock / G.Every, x / 260, z / 260), 0, 1)
	return amount * (between + (1 - between) * RainAir.squall(x, z)) * pulse
end

function RainAir.here(): number
	return hereNow
end

function RainAir.fall(): Vector3
	return flight
end

---------------------------------------------------------------- roofs

function RainAir.setRays(params: RaycastParams)
	rays = params
end

local function roofKey(x: number, z: number): number
	return (floor(x / CFG.Cover.Cell) + 65536) * 262144 + floor(z / CFG.Cover.Cell) + 65536
end

-- Whether rain falls freely at this spot, by what was last seen above it.
function RainAir.open(x: number, y: number, z: number): boolean
	local r = roofs[roofKey(x, z)]
	return y > if r then r.top else overEye -- not looked at yet: as it is over the eye
end

-- Looks a few spots a frame for what stands above them.
local function lookUp(eye: Vector3, level: number)
	local C = CFG.Cover
	if not rays then
		return
	end
	if roofCount > C.Most then
		table.clear(roofs)
		roofCount = 0
	end
	local back = flight / flight.Y -- up along the rain
	for _ = 1, C.Rays[level] do
		roofTurn += 1
		local b = boxes[(roofTurn - roofTurn // 3) % max(#boxes, 1) + 1]
		if not b then
			return
		end
		local p = b.part.CFrame.Position
		local far = abs(p.X - eye.X) + abs(p.Z - eye.Z) > 60
		if roofTurn % 3 == 0 or far then
			p = eye -- over the eye most often of all
		end
		local key = roofKey(p.X, p.Z)
		local seen = roofs[key]
		if seen and clock - seen.at < C.Keep then
			continue
		end
		local hit = workspace:Raycast(Vector3.new(p.X, eye.Y, p.Z) + back * C.High, back * -(C.High - 1), rays)
		local top = -math.huge
		if hit and hit.Normal.Y > C.Flat and hit.Position.Y > eye.Y + 1 then
			top = hit.Position.Y
		end
		if not seen then
			roofCount += 1
		end
		roofs[key] = { top = top, at = clock }
	end
	local above = roofs[roofKey(eye.X, eye.Z)]
	if above then
		overEye = above.top
	end
end

---------------------------------------------------------------- making the parts

local function piece(kind: string): BasePart?
	local p = RainMesh.part(kind)
	if p then
		p.Parent = folder
	end
	return p
end

local function clear()
	generation += 1
	built = false
	for _, b in boxes do
		b.part:Destroy()
	end
	for _, c in curtains do
		c.part:Destroy()
	end
	for _, l in lights do
		l.a:Destroy()
		l.b:Destroy()
		l.halo:Destroy()
	end
	for _, q in sheets do
		q.part:Destroy()
	end
	table.clear(sheets)
	table.clear(boxes)
	table.clear(curtains)
	table.clear(lights)
end

local function build()
	clear()
	local mine = generation
	local level = QualityService.GetLevel()
	task.spawn(function()
		if not RainMesh.ready() then
			return
		end
		local made = 0
		-- false: another build has begun, or this device has no room for the mesh
		local function add(kind: string, keep: (BasePart) -> ()): boolean
			if mine ~= generation then
				return false
			end
			local p = piece(kind)
			if mine ~= generation then
				if p then
					p:Destroy()
				end
				return false
			end
			if p then
				keep(p)
			end
			made += 1
			if made % CFG.PerFrame == 0 then
				task.wait()
			end
			return p ~= nil
		end
		-- the middle depth first: it is the one every level has
		for _, n in { 3, 2, 4, 1, 5 } do
			local d = CFG.Depths[n]
			if level < d.Level then
				continue
			end
			local kind = if d.Kind == "Fine" and level <= 1 then CFG.Weak else d.Kind
			for i = 0, d.Side - 1 do
				for j = 0, d.Side - 1 do
					for k = 0, d.Side - 1 do
						if not add(kind, function(p)
							p.Size *= d.Scale
							table.insert(boxes, { part = p, depth = n, i = i, j = j, k = k, shown = 0, cover = 1 })
						end) then
							return
						end
					end
				end
			end
		end
		built = true
		for _ = 1, CFG.Squall.Curtains[level] do
			if not add("Veil", function(p)
				p.Color = (Theme.Sky.Rain.Drop :: Color3):Lerp(Color3.new(), CFG.Squall.Dark)
				table.insert(curtains, { part = p, shown = 0, cell = 0 })
			end) then
				return
			end
		end
		for _ = 1, CFG.Sheets.Most[level] do
			if not add("Veil", function(p)
				table.insert(sheets, { part = p, at = Vector3.zero, size = Vector3.one, t = 1, life = 0, alpha = 0, shown = 0 })
			end) then
				return
			end
		end
		for _ = 1, CFG.Lamps.Most[level] do
			local set: { BasePart } = {}
			for n, kind in { "Lamp", "Lamp", "Halo" } do
				if not add(kind, function(p)
					p.Material, p.Color = Enum.Material.Neon, Theme.Sky.Rain.Lamp or Color3.fromRGB(255, 176, 92)
					p.Size *= if kind == "Halo" then CFG.Lamps.Halo else CFG.Lamps.Radius
					set[n] = p
				end) then
					for _, p in set do
						p:Destroy()
					end
					return
				end
			end
			table.insert(lights, { a = set[1], b = set[2], halo = set[3], lamp = nil, turnA = 0, turnB = 0, wasA = 1, wasB = 1 })
		end
	end)
end

---------------------------------------------------------------- every frame

local function show(b: { part: BasePart, shown: number }, alpha: number)
	alpha = clamp(alpha, 0, 0.98)
	if abs(alpha - b.shown) > CFG.Step or (alpha == 0) ~= (b.shown == 0) then
		b.shown = alpha
		b.part.Transparency = 1 - alpha
	end
end

-- Upright along the drop's flight.
local function along(at: Vector3, way: Vector3?): CFrame
	local up = -(way or flight).Unit
	local side = up:Cross(Vector3.zAxis).Unit
	return CFrame.fromMatrix(at, side, up)
end

local function stepBoxes(dt: number, eye: Vector3, flash: number)
	local stand = along(Vector3.zero)
	local light = 1 + CFG.Flash.Alpha * flash
	local turning = WindField.localShare(eye.X, eye.Z) > 0
	local level = QualityService.GetLevel()
	for _, b in boxes do
		local d = CFG.Depths[b.depth]
		local c = d.Box * d.Scale
		local side = c * d.Side
		-- its place in a lattice that falls with the rain, brought back round the eye
		local x = (b.i * c + flow.X - eye.X) % side - side / 2
		local y = (b.k * c + flow.Y - eye.Y) % side - side / 2
		local z = (b.j * c + flow.Z - eye.Z) % side - side / 2
		local half = side / 2
		local edge = min(half - abs(x), half - abs(y), half - abs(z)) / (c * 0.45)
		local at = eye + Vector3.new(x, y, z)
		local alpha = 0
		if edge > 0 and amount > 0 then
			local strong = if d.Scale > 3 then thick(at.X, at.Z) else hereNow
			alpha = d.Alpha * smooth(edge) * smooth((strong - d.From * 0.5) / (1 - d.From * 0.5) * 1.5) * light
			if d.Scale < 3 then
				-- under a roof it fades, never switches; one that has just come in round the edge may start as it is
				local soon = at + flight * CFG.Cover.Fade -- so that it is gone when it gets there
				local free = if RainAir.open(at.X, at.Y, at.Z) and RainAir.open(soon.X, soon.Y, soon.Z) then 1 else 0
				b.cover = if edge < 0.2 then free else b.cover + clamp(free - b.cover, -dt / CFG.Cover.Fade, dt / CFG.Cover.Fade)
				alpha *= b.cover
			end
			if d.Hollow and level >= d.Hollow then
				alpha *= smooth((sqrt(x * x + y * y + z * z) / c - 0.55) / 0.4)
			end
		end
		show(b, alpha)
		if b.shown > 0 then
			table.insert(moved, b.part)
			if turning and d.Scale > 3 then -- far off the rain slants as the wind blows there: round the whirlpool it bends
				local wind: Vector3 = WindField.vector(at.X, at.Z)
				table.insert(frames, along(at, Vector3.new(wind.X * CFG.LocalLean, flight.Y, wind.Z * CFG.LocalLean)))
			else
				table.insert(frames, stand + at)
			end
		end
	end
end

local function stepCurtains(eye: Vector3, flash: number)
	local S = CFG.Squall
	local kept: { [Curtain]: boolean } = {}
	local wild = smooth((amount - 0.25) / 0.5)
	if #curtains > 0 and wild > 0 then
		local cx, cz = floor((eye.X - drift.X) / S.Cell), floor((eye.Z - drift.Z) / S.Cell)
		local reach = math.ceil(S.Far / S.Cell)
		local found = {}
		for i = cx - reach, cx + reach do
			for j = cz - reach, cz + reach do
				local x, z, r, strong = squallOf(i, j)
				if x then
					local d = sqrt((x - eye.X) ^ 2 + (z - eye.Z) ^ 2)
					if d < S.Far and d > S.Near then
						table.insert(found, { d = d, x = x, z = z, r = r, strong = strong, key = hash(i, j, 6), cell = (i + 65536) * 262144 + j + 65536 })
					end
				end
			end
		end
		table.sort(found, function(a, b)
			return a.d < b.d
		end)
		local lean = Vector3.new(-flight.X / flight.Y, 0, -flight.Z / flight.Y)
		local last = found[#curtains + 1] -- the first one there is no curtain for: those before it fade towards its distance
		local limit = if last then last.d else S.Far
		-- a curtain stays with its squall as long as that is among the nearest; the rest take new ones
		local of: { [number]: Curtain } = {}
		for _, c in curtains do
			of[c.cell] = c
		end
		local free = 1
		for k = 1, min(#curtains, #found) do
			local held = of[found[k].cell]
			if held then
				kept[held] = true
			end
		end
		for k = 1, min(#curtains, #found) do
			local f = found[k]
			local held = of[f.cell]
			if not held then
				while kept[curtains[free]] do
					free += 1
				end
				held = curtains[free]
				kept[held] = true
				held.cell = f.cell
			end
			local c = held :: Curtain
			local near = smooth((f.d - S.Near) / (S.Near * 1.2))
			local far = smooth((limit - f.d) / (limit * 0.25))
			show(c, S.Alpha * f.strong * wild * near * far * (1 + CFG.Flash.Alpha * flash))
			if c.shown > 0 then
				local tall = S.Tall[1] + (S.Tall[2] - S.Tall[1]) * f.key
				local low = min(eye.Y, 0) - S.Sink
				tall -= low -- from down a whirlpool too it hangs from the clouds
				local size = Vector3.new(f.r * S.Wide, tall, 0.05)
				if (c.part.Size - size).Magnitude > 1 then
					c.part.Size = size
				end
				local foot = Vector3.new(f.x, low, f.z)
				local up = (Vector3.yAxis - lean * 0.6).Unit
				local back = Vector3.new(eye.X - f.x, 0, eye.Z - f.z).Unit
				table.insert(moved, c.part)
				table.insert(frames, CFrame.fromMatrix(foot + up * (tall / 2), up:Cross(back).Unit, up))
			end
		end
	end
	for _, c in curtains do
		if not kept[c] then
			c.cell = 0
			show(c, 0)
		end
	end
end

local function stepSheets(dt: number, eye: Vector3, flash: number)
	local S = CFG.Sheets
	local wild = smooth((hereNow - S.From) / (1 - S.From))
	local look = workspace.CurrentCamera.CFrame.LookVector
	for _, q in sheets do
		q.t += dt
		if q.t >= q.life then
			if wild <= 0 then
				show(q, 0)
				continue
			end
			local turn = math.atan2(look.Z, look.X) + (math.random() * 2 - 1) * S.Ahead
			local far = S.Reach[1] + (S.Reach[2] - S.Reach[1]) * math.random()
			q.t, q.life = 0, S.Life[1] + (S.Life[2] - S.Life[1]) * math.random()
			q.at = eye + Vector3.new(cos(turn) * far, far * (0.35 * math.random() + look.Y * 0.8), sin(turn) * far) - flight * (q.life * 0.5 * S.Sink)
			q.size = Vector3.new(far * (S.Wide[1] + (S.Wide[2] - S.Wide[1]) * math.random()), far * S.Tall, 0.05)
			q.alpha = S.Alpha * (0.5 + 0.5 * math.random())
			if rays then
				-- nothing solid may cut it with a straight edge: no sheet behind or through a wall, weak ones over a floor
				if workspace:Raycast(eye, (q.at - eye) * 1.15, rays) then
					q.alpha = 0
				elseif workspace:Raycast(eye, Vector3.yAxis * -S.Ground, rays) then
					q.alpha *= S.Near
				end
			end
			show(q, 0)
			q.part.Size = q.size
		end
		local u = q.t / q.life
		q.at += Vector3.new(flight.X, flight.Y * S.Sink, flight.Z) * dt
		show(q, q.alpha * wild * smooth(q.t / S.Fade) * smooth((q.life - q.t) / S.Fade) * (1 + CFG.Flash.Alpha * flash))
		if q.shown > 0 then
			local up = -flight.Unit
			local side = up:Cross(eye - q.at)
			if side.Magnitude > 0.1 then
				table.insert(moved, q.part)
				table.insert(frames, CFrame.fromMatrix(q.at, side.Unit, up))
			end
		end
	end
end

local function lampAt(lamp: any): Vector3
	return if lamp:IsA("Attachment") then lamp.WorldPosition else lamp.Position
end

local function stepLamps(eye: Vector3)
	local L = CFG.Lamps
	if #lights == 0 then
		return
	end
	if clock > lampsAt then
		lampsAt = clock + L.Look
		local near = {}
		if amount > 0 then
			for _, lamp in CollectionService:GetTagged(L.Tag) do
				if lamp:IsA("BasePart") or lamp:IsA("Attachment") then
					local d = (lampAt(lamp) - eye).Magnitude
					if d < L.Range then
						table.insert(near, { lamp = lamp, d = d })
					end
				end
			end
			table.sort(near, function(a, b)
				return a.d < b.d
			end)
		end
		for k, l in lights do
			l.lamp = if near[k] then near[k].lamp else nil
		end
	end
	-- two showers take turns: each falls a little way, fading in and out, and starts again turned another way
	for k, l in lights do
		local lamp = l.lamp
		if lamp and hereNow > 0 then
			local at = lampAt(lamp)
			local to = eye - at
			l.halo.Transparency = 1 - L.Glow * smooth(hereNow * 1.6) * smooth((L.Range - to.Magnitude) / (L.Range * 0.3)) * smooth(to.Magnitude / 6)
			table.insert(moved, l.halo)
			table.insert(frames, CFrame.lookAt(at + to.Unit * 1.2, eye))
		elseif l.halo.Transparency < 1 then
			l.halo.Transparency = 1
		end
		for half, p in { l.a, l.b } do
			local u = (clock / L.Period + half / 2 + k * 0.37) % 1
			local was = if half == 1 then l.wasA else l.wasB
			if u < was then
				local turn = math.random() * TAU
				if half == 1 then
					l.turnA = turn
				else
					l.turnB = turn
				end
			end
			if half == 1 then
				l.wasA = u
			else
				l.wasB = u
			end
			if lamp and hereNow > 0 then
				local fade = (1 - abs(2 * u - 1)) * smooth(((lampAt(lamp) - eye).Magnitude - L.Range) / (L.Range * -0.3))
				p.Transparency = 1 - min(L.Alpha * fade * smooth(hereNow * 1.6), 0.98)
				local turn = if half == 1 then l.turnA else l.turnB
				table.insert(moved, p)
				table.insert(frames, along(lampAt(lamp) + flight * ((u - 0.5) * L.Period * 0.3)) * CFrame.Angles(0, turn, 0))
			elseif p.Transparency < 1 then
				p.Transparency = 1
			end
		end
	end
end

local function stepFog()
	local F = CFG.Fog
	local want = smooth((hereNow - F.From) / (1 - F.From))
	if want > 0.02 then
		if fogOn and abs(want - fogShown) < 0.04 then
			return
		end
		fogOn, fogShown = true, want
		FogService.setContribution("Rain", { Density = F.Density, Haze = F.Haze, Weight = F.Weight * want })
	elseif fogOn then
		fogOn = false
		FogService.setContribution("Rain", nil)
	end
end

-- rain = the weather's own 0..1; flash = how bright lightning stands in the sky right now
function RainAir.step(dt: number, eye: Vector3, rain: number, flash: number)
	clock += dt
	amount = rain
	local wind: Vector3 = WindField.vector(eye.X, eye.Z)
	local lean = CFG.Lean + (CFG.LocalLean - CFG.Lean) * WindField.localShare(eye.X, eye.Z)
	local want = Vector3.new(wind.X * lean, -(CFG.Fall[1] + (CFG.Fall[2] - CFG.Fall[1]) * rain), wind.Z * lean)
	flight = flight:Lerp(want, 1 - math.exp(-dt / CFG.Turn))
	flow += flight * dt
	drift += Vector3.new(wind.X, 0, wind.Z) * (CFG.Squall.Speed * dt)
	hereNow = if rain > 0 then thick(eye.X, eye.Z) else 0
	if not folder then
		return
	end
	if rain > 0 and #boxes > 0 then
		lookUp(eye, QualityService.GetLevel())
	end
	table.clear(moved)
	table.clear(frames)
	stepBoxes(dt, eye, flash)
	stepCurtains(eye, flash)
	stepSheets(dt, eye, flash)
	stepLamps(eye)
	stepFog()
	if #moved > 0 then
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- true once the drawn rain stands; until then, and where it is refused, plain drops fall (WeatherFX).
function RainAir.ready(): boolean
	return built
end

function RainAir.start(into: Instance)
	if folder then
		return
	end
	folder = into
	build()
	connection = QualityService.OnChanged(build)
end

function RainAir.stop()
	clear()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if fogOn then
		FogService.setContribution("Rain", nil)
		fogOn = false
	end
	table.clear(roofs)
	roofCount, folder = 0, nil
end

return RainAir

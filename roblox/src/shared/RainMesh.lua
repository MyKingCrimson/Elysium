--!strict
-- Purpose: the shapes rain is drawn with: one painted picture and a few small meshes that hold many drops each, so that moving one part moves hundreds of drops.
-- Dependencies: ElysiumTheme.Sky.Rain, AssetService (EditableMesh, EditableImage). Client only.
-- Public: ready() -> boolean, part(kind) -> MeshPart?, free(), KINDS; pure: shape(kind), paint(rest?), SIZE.
-- A real drop shows as a fine soft streak that is brighter than what is behind it only where that is dark; hence soft edges and low alpha everywhere.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local RainMesh = {}

local SIZE = { 512, 256 }
RainMesh.SIZE = SIZE
-- where each drawing lies in the picture: x0, y0, x1, y1 in pixels
local SPOT = {
	Fine = { 0, 0, 32, 128 }, Soft = { 32, 0, 64, 128 }, Halo = { 0, 128, 64, 192 }, Ring = { 64, 128, 128, 192 },
Fleck = { 64, 0, 128, 64 }, Crown1 = { 128, 0, 192, 64 }, Crown2 = { 64, 64, 128, 128 }, Crown3 = { 128, 64, 192, 128 },
	Runs = { 192, 0, 256, 256 }, Veil = { 256, 0, 512, 256 },
}

local CFG = {
	RowsAFrame = 12, -- rows of the picture painted before the next frame
	Fine = { Seed = 11, Box = 24, Drops = 340, Long = { 1.4, 2.8 }, Wide = { 0.055, 0.1 }, Alpha = { 0.4, 1 } },
	Thin = { Seed = 12, Box = 24, Drops = 150, Long = { 1.5, 2.7 }, Wide = { 0.09, 0.14 }, Alpha = { 0.5, 1 } }, -- Fine for weaker devices
	Hard = { Seed = 17, Box = 24, Drops = 900, Long = { 1.6, 3.2 }, Wide = { 0.05, 0.09 }, Alpha = { 0.3, 0.9 } }, -- what a downpour adds
	Near = { Seed = 13, Box = 11, Drops = 11, Long = { 0.8, 1.5 }, Wide = { 0.08, 0.18 }, Alpha = { 0.4, 1 } }, -- large blurred drops before the eye
	Lamp = { Seed = 14, Radius = 1, Drops = 130, Long = { 0.14, 0.32 }, Wide = { 0.012, 0.022 }, Fade = 1.1 }, -- fades from its middle outward
	-- splashes: three sizes, most only a dull fleck, few bright. Share, height, width, strength. Clumps: they strike in handfuls
	Sizes = {
		{ Share = 0.7, Tall = { 0.08, 0.16 }, Wide = { 0.18, 0.36 }, Alpha = { 0.3, 0.6 }, Draw = { "Fleck" } },
		{ Share = 0.24, Tall = { 0.13, 0.25 }, Wide = { 0.32, 0.58 }, Alpha = { 0.5, 0.85 }, Draw = { "Crown1", "Crown2" } },
		{ Share = 0.06, Tall = { 0.22, 0.38 }, Wide = { 0.42, 0.68 }, Alpha = { 0.7, 0.95 }, Draw = { "Crown3" } },
	},
	Lean = 0.4, -- how far a splash leans with the wind, as a share of its height
	Land = { Seed = 15, Across = 12, Drops = 210, Clumps = 26, Flat = { 0.16, 0.42 }, FlatAs = "Halo", FlatAlpha = { 0.12, 0.35 } },
	Water = { Seed = 16, Across = 12, Drops = 80, Clumps = 11, Flat = { 0.4, 0.95 }, FlatAs = "Ring", FlatAlpha = { 0.03, 0.12 } }, -- on the sea: faint rings
}
RainMesh.CFG = CFG
RainMesh.KINDS = { "Fine", "Thin", "Hard", "Near", "Lamp", "Land", "Water", "Runs", "Veil", "Halo" }

export type Shape = { at: { Vector3 }, uv: { Vector2 }, alpha: { number }, faces: { { number } }, size: Vector3 } -- size: of the part, its middle at 0, 0, 0

local clamp = math.clamp
local floor, sqrt, exp, cos, sin, abs, max, min = math.floor, math.sqrt, math.exp, math.cos, math.sin, math.abs, math.max, math.min
local TAU = 2 * math.pi

---------------------------------------------------------------- the picture

local function bump(x: number): number -- soft at both ends, 1 in the middle
	return exp(-x * x * 4.5)
end

local function ease(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local PAINT: { [string]: (number, number) -> number } = {
	-- a drop in flight: it trembles as it falls, so the streak is beaded, not an even line
	Fine = function(u, v)
		local bead = 0.72 + 0.28 * math.noise(v * 9, 3.1) + 0.2 * math.noise(v * 23, 7.7)
		return bump((u - 0.5) * 2.4) * ease(0, 0.3, v) * ease(1, 0.75, v) * bead
	end,
	Soft = function(u, v)
		local x = abs(u - 0.5) * 2
		return (0.55 * bump(x * 1.5) + 0.45 * ease(0.75, 0.6, x) * ease(0.35, 0.6, x)) * ease(0, 0.35, v) * ease(1, 0.65, v) -- out of focus: brighter rim
	end,
	Halo = function(u, v) -- light in wet air, and the pale spot a drop leaves
		local r = sqrt((u - 0.5) ^ 2 + (v - 0.5) ^ 2) * 2
		return max(1 - r, 0) ^ 2.2
	end,
	Ring = function(u, v)
		local x, y = (u - 0.5) * 2, (v - 0.5) * 2
		local r = sqrt(x * x + y * y)
		return min(1, bump((r - 0.78) / 0.12) + 0.45 * bump((r - 0.45) / 0.1)) * ease(1, 0.94, r)
	end,
	-- water running over boards and stone: thin threads that wander, part and meet
	Runs = function(u, v)
		local a = 0
		for k = 0, 8 do
			local x = (k + 0.5) / 9 + 0.07 * math.noise(v * 2.6, k * 5.3) + 0.035 * math.noise(v * 8, k * 3.7) + 0.012 * math.noise(v * 23, k * 6.1)
			local fed = ease(-0.1, 0.35, math.noise(v * 3.7, k * 9.1)) -- it breaks off and starts again
			local d = (u - x) / (0.013 + 0.012 * fed)
			a = max(a, (bump(d) + 0.3 * bump((d - 1.6) / 0.6)) * fed * (0.65 + 0.35 * math.noise(v * 31, k * 2.3) * 2))
		end
		return a * ease(0, 0.18, v) * ease(1, 0.82, v) * ease(0, 0.06, u) * ease(1, 0.94, u)
	end,
	-- a squall seen from afar: strands of falling rain, denser at the top, torn at the sides, running out below
	Veil = function(u, v)
		local x = u + v * 0.06
		local strands = 0.5 + 0.34 * math.noise(x * 9, v * 0.5, 1.5) + 0.26 * math.noise(x * 26, v * 0.9, 4.5) + 0.16 * math.noise(x * 61, v * 1.6, 8.5)
		local edge = 0.2 + 0.09 * math.noise(v * 3, 11.3)
		return math.clamp(strands * 1.15, 0, 1) * ease(0, edge, u) * ease(1, 1 - edge, u) * ease(0, 0.22, v) * ease(1, 0.72, v)
	end,
}

PAINT.Fleck = function(u, v) -- a low smear of broken water, hardly a shape
	local x, y = (u - 0.5) * 2, 1 - v
	local ragged = 0.75 + 0.5 * math.noise(u * 7, v * 3, 2.7)
	return clamp(bump(x / 0.75) * ease(0.85, 0.1, y) * ragged, 0, 1) * ease(1, 0.9, abs(x))
end
-- A crown seen from the side: a low torn wall of water, open at the top, its rim uneven and higher to the lee; beads fly off the rim.
for k, look in { { 0.5, 0.5 }, { 0.62, 0.35 }, { 0.85, 0.8 } } do -- height of the rim, how torn it is
	PAINT["Crown" .. k] = function(u, v)
		local x, y = (u - 0.5) * 2, 1 - v
		local out = 0.42 + 0.42 * y -- the wall opens as it rises
		local torn = math.noise(x * 5.3, k * 7.1) * look[2] + 0.45 * math.noise(x * 13, k * 3.3) * look[2]
		local rim = look[1] * (0.7 + 0.22 * x + torn)
		local side = abs(x) / out
		local wall = ease(1.12, 0.9, side) * (0.4 + 0.6 * ease(0.45, 0.95, side)) -- thin in the middle, thick at its edges
		local a = wall * ease(rim + 0.05, rim - 0.1, y) * (0.55 + 0.45 * ease(rim - 0.3, rim, y))
		for n = 1, 4 do
			local bx = (n - 2.6) * 0.42 + 0.13 * sin(n * 5.7 + k)
			local by = rim * 0.6 + look[1] * (0.55 + 0.25 * sin(n * 3.1 + k * 2))
			a = max(a, 0.75 * bump(sqrt((x - bx) ^ 2 + (y - by) ^ 2) / 0.065))
		end
		return clamp(a, 0, 1) * ease(1, 0.88, abs(x)) * ease(1, 0.92, y)
	end
end

-- The whole picture: white, the drawings in its alpha. rest() is called every few rows, so that the work can be spread over frames.
function RainMesh.paint(rest: (() -> ())?): buffer
	local w, h = SIZE[1], SIZE[2]
	local b = buffer.create(w * h * 4)
	buffer.fill(b, 0, 255)
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			buffer.writeu8(b, (y * w + x) * 4 + 3, 0)
		end
	end
	for name, s in SPOT do
		local f = PAINT[name]
		for y = s[2], s[4] - 1 do
			for x = s[1], s[3] - 1 do
				local a = f((x - s[1] + 0.5) / (s[3] - s[1]), (y - s[2] + 0.5) / (s[4] - s[2]))
				buffer.writeu8(b, (y * w + x) * 4 + 3, floor(math.clamp(a, 0, 1) * 255 + 0.5))
			end
			if rest and y % CFG.RowsAFrame == 0 then
				rest()
			end
		end
	end
	return b
end

---------------------------------------------------------------- the shapes

local function maker(): (Shape, (string, Vector3, Vector3, Vector3, number | { number }) -> ())
	local s: Shape = { at = {}, uv = {}, alpha = {}, faces = {}, size = Vector3.one }
	-- a sheet round `mid`: `side` to its right edge, `up` to its top
	return s, function(spot, mid, side, up, alpha)
		local n, r = #s.at, SPOT[spot]
		for k, c in { { -1, 1 }, { 1, 1 }, { 1, -1 }, { -1, -1 } } do
			s.at[n + k] = mid + side * c[1] + up * c[2]
			s.uv[n + k] = Vector2.new((if c[1] < 0 then r[1] + 1 else r[3] - 1) / SIZE[1], (if c[2] > 0 then r[2] + 1 else r[4] - 1) / SIZE[2])
			s.alpha[n + k] = if type(alpha) == "table" then alpha[k] else alpha
		end
		table.insert(s.faces, { n + 1, n + 2, n + 3 })
		table.insert(s.faces, { n + 1, n + 3, n + 4 })
	end
end

-- Two specks in opposite corners: a part is as large as its mesh and centred on it, so they keep the drawing where it was meant.
local function boxed(s: Shape, size: Vector3): Shape
	s.size = size
	for _, k in { -0.5, 0.5 } do
		local n = #s.at
		for q = 1, 3 do
			s.at[n + q] = size * k + Vector3.new(if q == 2 then -0.001 * k else 0, if q == 3 then -0.001 * k else 0, 0)
			s.uv[n + q], s.alpha[n + q] = Vector2.zero, 0
		end
		table.insert(s.faces, { n + 1, n + 2, n + 3 })
	end
	return s
end

local function between(rng: Random, r: { number }): number
	return rng:NextNumber(r[1], r[2])
end

-- Drops all through a box, each turned its own way round the line it falls along (the part's own up).
local function shower(c: any, spot: string): Shape
	local rng = Random.new(c.Seed)
	local s, sheet = maker()
	for _ = 1, c.Drops do
		local a, half = rng:NextNumber(0, TAU), c.Box / 2
		local mid = Vector3.new(rng:NextNumber(-half, half), rng:NextNumber(-half, half), rng:NextNumber(-half, half))
		sheet(spot, mid, Vector3.new(cos(a), 0, sin(a)) * (between(rng, c.Wide) / 2), Vector3.yAxis * (between(rng, c.Long) / 2), between(rng, c.Alpha))
	end
	return boxed(s, Vector3.one * (c.Box + c.Long[2]))
end

local function splashes(c: any): Shape
	local rng = Random.new(c.Seed)
	local s, sheet = maker()
	local half = c.Across / 2
	local clumps = {}
	for n = 1, c.Clumps do
		local a, r = rng:NextNumber(0, TAU), half * sqrt(rng:NextNumber())
		clumps[n] = { x = cos(a) * r, z = sin(a) * r, wide = rng:NextNumber(0.4, 1.5) }
	end
	for _ = 1, c.Drops do
		local from = clumps[rng:NextInteger(1, #clumps)]
		local a, r = rng:NextNumber(0, TAU), from.wide * rng:NextNumber()
		local at = Vector3.new(clamp(from.x + cos(a) * r, -half, half), 0, clamp(from.z + sin(a) * r, -half, half))
		local pick, size = rng:NextNumber(), CFG.Sizes[1]
		for _, q in CFG.Sizes do
			size = q
			pick -= q.Share
			if pick <= 0 then
				break
			end
		end
		local alpha = between(rng, size.Alpha)
		local flat = between(rng, c.Flat) / 2
		sheet(c.FlatAs, at, Vector3.xAxis * flat, Vector3.zAxis * -flat, between(rng, c.FlatAlpha))
		local tall, wide, turn = between(rng, size.Tall) / 2, between(rng, size.Wide) / 2, rng:NextNumber(-1.1, 1.1)
		-- the part's own x points where the wind blows: every splash leans that way
		local up = Vector3.new(tall * CFG.Lean, tall, 0)
		sheet(size.Draw[rng:NextInteger(1, #size.Draw)], at + up, Vector3.new(cos(turn), 0, sin(turn)) * wide, up, alpha)
	end
	return boxed(s, Vector3.new(c.Across + 2, 1.1, c.Across + 2))
end

function RainMesh.shape(kind: string): Shape
	local c = (CFG :: any)[kind]
	if kind == "Near" then
		return shower(c, "Soft")
	elseif kind == "Fine" or kind == "Thin" or kind == "Hard" then
		return shower(c, "Fine")
	elseif kind == "Land" or kind == "Water" then
		return splashes(c)
	end
	local s, sheet = maker()
	if kind == "Lamp" then
		local rng = Random.new(c.Seed)
		for _ = 1, c.Drops do
			local a, y = rng:NextNumber(0, TAU), rng:NextNumber(-1, 1)
			local r = sqrt(rng:NextNumber()) * sqrt(1 - y * y)
			local turn = rng:NextNumber(0, TAU)
			sheet("Fine", Vector3.new(cos(a) * r, y, sin(a) * r) * c.Radius, Vector3.new(cos(turn), 0, sin(turn)) * (between(rng, c.Wide) / 2),
				Vector3.yAxis * (between(rng, c.Long) / 2), max(1 - sqrt(r * r + y * y), 0) ^ c.Fade)
		end
		return boxed(s, Vector3.one * (2 * c.Radius + c.Long[2]))
	elseif kind == "Runs" then
		sheet("Runs", Vector3.zero, Vector3.xAxis * 0.5, Vector3.zAxis * -0.5, 1) -- 1 x 1 stud, lying flat, running towards its back
		return boxed(s, Vector3.new(1, 0.05, 1))
	else
		sheet(kind, Vector3.zero, Vector3.xAxis * 0.5, Vector3.yAxis * 0.5, 1) -- 1 x 1 stud, upright
		return boxed(s, Vector3.new(1, 1, 0.05))
	end
end

---------------------------------------------------------------- in the engine

local picture: any = nil
local look: any = nil
local meshes: { [string]: { mesh: any, part: MeshPart } } = {}
local refused: { [string]: boolean } = {}
local painting = false

-- Paints the picture; takes some frames, so call it from a thread of its own. false = refused here: plain drops fall instead (WeatherFX).
function RainMesh.ready(): boolean
	while painting do
		task.wait() -- somebody else has asked for it a moment ago
	end
	if look then
		return true
	elseif refused.picture then
		return false
	end
	local size = Vector2.new(SIZE[1], SIZE[2])
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = size })
	end)
	if not ok or not image then
		refused.picture = true
		warn("[Rain] no picture could be painted, plain drops fall instead: " .. tostring(image))
		return false
	end
	painting = true
	local pixels = RainMesh.paint(task.wait)
	painting = false
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	picture, look = image, Content.fromObject(image)
	return true
end

local function build(kind: string): boolean
	local s = RainMesh.shape(kind)
	local colour = Theme.Sky.Rain.Drop
	local ok, err = pcall(function()
		local mesh = AssetService:CreateEditableMesh()
		assert(mesh, "no memory for another mesh")
		local verts, uvs, colours = {}, {}, {}
		local up = mesh:AddNormal(Vector3.yAxis) -- lit from above on both sides, like water in the air
		for i, at in s.at do
			verts[i], uvs[i], colours[i] = mesh:AddVertex(at), mesh:AddUV(s.uv[i]), mesh:AddColor(colour, s.alpha[i])
		end
		for _, f in s.faces do
			local id = mesh:AddTriangle(verts[f[1]], verts[f[2]], verts[f[3]])
			mesh:SetFaceNormals(id, { up, up, up })
			mesh:SetFaceUVs(id, { uvs[f[1]], uvs[f[2]], uvs[f[3]] })
			mesh:SetFaceColors(id, { colours[f[1]], colours[f[2]], colours[f[3]] })
		end
		local fixed = AssetService:CreateEditableMeshAsync(Content.fromObject(mesh), { FixedSize = true })
		mesh:Destroy()
		local part = AssetService:CreateMeshPartAsync(Content.fromObject(fixed), { CollisionFidelity = Enum.CollisionFidelity.Box })
		part.Name, part.TextureContent, part.DoubleSided = "Rain" .. kind, look, true
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		part.Material, part.Color, part.Transparency = Enum.Material.SmoothPlastic, colour, 1
		if meshes[kind] then -- another thread was quicker
			part:Destroy()
			fixed:Destroy()
			return
		end
		meshes[kind] = { mesh = fixed, part = part }
	end)
	if not ok then
		warn("[Rain] " .. kind .. " could not be made: " .. tostring(err))
	end
	return ok
end

-- A new part of that kind (they all share one mesh). May wait: call it from a thread of its own. nil = refused on this device.
function RainMesh.part(kind: string): MeshPart?
	if refused[kind] or not RainMesh.ready() then
		return nil
	end
	if not meshes[kind] and not build(kind) then
		refused[kind] = true
		return nil
	end
	local p = meshes[kind].part:Clone()
	p.Name = "Rain" .. kind
	return p
end

function RainMesh.free()
	for _, m in meshes do
		m.part:Destroy()
		m.mesh:Destroy()
	end
	table.clear(meshes)
	table.clear(refused)
	if picture then
		picture:Destroy()
	end
	picture, look = nil, nil
end

return RainMesh

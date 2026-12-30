--!strict
-- Purpose: the large quiet animals of the sea: turtles that row and glide, rays on slow wings, heavy sea bass over the ground. They are only looked at.
-- Dependencies: DiveConfig.Beasts, DiveSites, DiveLife (hash, ride, fromAbove), QualityService, Sea; ReplicatedStorage.DiveMeshes (the pieces named in Beasts.Pieces; without them nothing is drawn). Client only, nothing is sent.
-- Public: step(dt, now, under) once a frame, count(), clear(); maths: home(i, j) -> beast or nil, around(site) -> beasts, path(beast, t) -> position at high water, pieces(kind, t, seed, gait) -> { { name, CFrame } }.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Life = require(here:WaitForChild("DiveLife")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local BEASTS = Config.Beasts
local PIECES = BEASTS.Pieces
local hash = Life.hash

local Beasts = {}

export type Beast = { kind: string, x: number, y: number, z: number, round: number, turn: number, seed: number, size: number, bed: number }

---------------------------------------------------------------------- where they live: the same for everybody

local function new(kind: string, x: number, y: number, z: number, round: number, a: number, b: number, bed: number): Beast
	local k = BEASTS.Kinds[kind]
	return {
		kind = kind, x = x, y = y, z = z, round = round, turn = k.speed / round * (if a < 0.5 then -1 else 1), seed = (a + b) * 50,
		size = k.size[1] + (k.size[2] - k.size[1]) * b, bed = bed,
	}
end

local function height(kind: string, bed: number, h: number): number
	local k = BEASTS.Kinds[kind]
	return if k.over then bed + k.over[1] + (k.over[2] - k.over[1]) * h else math.max(-(k.under[1] + (k.under[2] - k.under[1]) * h), bed + k.clear)
end

-- One square of the open sea holds one of them or none.
function Beasts.home(i: number, j: number): Beast?
	local cell = BEASTS.Cell
	local x, z = (i + 0.3 + 0.4 * hash(i + 2, j)) * cell, (j + 0.3 + 0.4 * hash(j, i + 6)) * cell
	if hash(i + 13, j + 5) > BEASTS.Share or not Sea.covers(x, z) or Sites.near(x, z, BEASTS.Apart) or Sites.kept(x, z, BEASTS.Apart) then
		return nil
	end
	local kinds = BEASTS.Regions[Sea.region(x, z)]
	local bed = Sites.floor(x, z, Sea.bed(x, z))
	if not kinds then
		return nil
	end
	local kind = kinds[1 + math.floor(hash(i, j + 17) * #kinds * 0.999)]
	if bed > -BEASTS.Kinds[kind].needs then
		return nil
	end
	local round = 38 + 22 * hash(j + 3, i)
	return new(kind, x, height(kind, bed, hash(i + 9, j)), z, round, hash(i, j + 23), hash(j + 19, i), bed)
end

-- What lives at a dive site: the swimmers of the open water circle over it, the bass round its foot, so that none goes through a wall.
function Beasts.around(site: any): { Beast }
	local list: { Beast } = {}
	if Sites.kept(site.x, site.z, 0) then
		return list
	end
	for n, kind in BEASTS.Sites[site.id] or {} do
		local over = BEASTS.Kinds[kind].over ~= nil
		local deep = -site.floor > BEASTS.Roof + BEASTS.Kinds[kind].under[1]
		local round = site.radius * (if over or not deep then BEASTS.Foot else BEASTS.Above[1 + n % #BEASTS.Above])
		local h = hash(n, site.radius + site.x)
		local y = if over then height(kind, site.floor, h) elseif deep then math.max(math.min(site.floor + BEASTS.Roof + 14 * h, -BEASTS.Kinds[kind].under[1]), site.floor + BEASTS.Roof) else height(kind, site.floor, h)
		table.insert(list, new(kind, site.x, y, site.z, round, hash(n + 4, site.x), (n * 0.37 + h) % 1, site.floor))
	end
	return list
end

---------------------------------------------------------------------- how they move

-- A wide round that is never quite the same twice; the turtle climbs for air now and then.
function Beasts.path(b: Beast, t: number): Vector3
	local w = b.turn * t + b.seed
	local r = b.round * (1 + 0.08 * math.sin(w * 0.37 + b.seed) + 0.04 * math.sin(w * 1.7))
	local k = BEASTS.Kinds[b.kind]
	return Vector3.new(b.x + math.cos(w) * r, b.y + math.sin(t * k.bob[2] + b.seed) * k.bob[1], b.z + math.sin(w) * r)
end

local function piece(out: { { any } }, name: string, frame: CFrame, turn: CFrame?): CFrame
	local p = PIECES[name]
	local moved = if turn then frame * CFrame.new(p.hinge) * turn * CFrame.new(-p.hinge) else frame
	table.insert(out, { name, moved * CFrame.new(p.middle) })
	return moved
end

local ANGLES = CFrame.Angles
local MOVE: { [string]: ({ { any } }, number, number, number) -> () } = {}

-- One stroke, then a glide with the wings a little lifted; after a few strokes a longer glide. In a hurry it hardly glides.
function MOVE.turtle(out, t, seed, gait)
	local k = BEASTS.Kinds.turtle
	local p = t / k.stroke + seed
	local rows = math.clamp(math.sin(p * 2 * math.pi / k.strokes) * 2.2 + 0.9 + gait * 2, 0, 1)
	local x = math.min(p % 1 / (1 - k.glide * (1 - 0.6 * math.clamp(gait, 0, 1))), 1)
	local e = math.sin(x * math.pi) ^ 2 * rows -- nothing turns while it glides
	local a = x * x * (3 - 2 * x) * 2 * math.pi
	local flap, twist, sweep = 0.12 + 0.62 * math.sin(a) * rows, 0.38 * math.cos(a) * e, 0.14 * math.cos(a) * e
	local body = ANGLES(0.05 * math.sin(a) * rows, 0, 0.03 * math.sin(p * 1.9))
	piece(out, "TurtleBody", body)
	piece(out, "TurtleFlipper", body, ANGLES(0, sweep, flap) * ANGLES(-twist, 0, 0))
	piece(out, "TurtleFlipperL", body, ANGLES(0, -sweep, -flap) * ANGLES(-twist, 0, 0))
end

-- A slow wave runs through the wings: outward, the tip after the root, and from front to back, the front edge ahead of the hind one.
function MOVE.ray(out, t, seed, gait)
	local k = BEASTS.Kinds.ray
	local a = (t / k.stroke + seed) * 2 * math.pi
	local much = 0.72 + 0.28 * math.sin(a * 0.13 + seed) + gait * 0.3
	local root, tip = 0.06 + 0.30 * much * math.sin(a), 0.05 + 0.46 * much * math.sin(a - 1.05)
	local near, far = k.wave * 0.45 * much * math.cos(a), k.wave * much * math.cos(a - 1.05)
	local body = CFrame.new(0, -0.22 * much * math.sin(a), 0) * ANGLES(0.05 * much * math.cos(a), 0, 0)
	piece(out, "RayBody", body)
	piece(out, "RayOuter", piece(out, "RayInner", body, ANGLES(near, 0, root)), ANGLES(far, 0, tip))
	piece(out, "RayOuterL", piece(out, "RayInnerL", body, ANGLES(near, 0, -root)), ANGLES(far, 0, -tip))
end

-- A heavy body: the head hardly moves, the tail does the work.
function MOVE.bass(out, t, seed, gait)
	local a = (t / BEASTS.Kinds.bass.stroke + seed) * 2 * math.pi
	local much = 0.75 + 0.25 * math.sin(a * 0.17) + gait
	local front = piece(out, "BassFront", ANGLES(0, 0.05 * much * math.sin(a), 0.03 * math.sin(a * 0.4)))
	local middle = piece(out, "BassMiddle", front, ANGLES(0, 0.13 * much * math.sin(a - 0.8), 0))
	piece(out, "BassTail", middle, ANGLES(0, 0.30 * much * math.sin(a - 1.7), 0))
end

-- Where every piece of an animal is, in studs of the model, seen from its middle. gait = 0 at ease, 1 hurrying away.
function Beasts.pieces(kind: string, t: number, seed: number, gait: number): { { any } }
	local out = {}
	MOVE[kind](out, t, seed, gait)
	return out
end

---------------------------------------------------------------------- drawing

type Shown = { b: Beast, parts: { BasePart }, off: Vector3, gait: number, beat: number, far: number, placed: boolean }
local shown: { [string]: Shown } = {}
local spare: { [string]: { BasePart } } = {}
local folder: Folder? = nil
local living = 0

local function part(name: string, size: number): BasePart?
	local kept = spare[name] and table.remove(spare[name])
	if not kept then
		local meshes = ReplicatedStorage:FindFirstChild("DiveMeshes")
		local source = meshes and meshes:FindFirstChild(name)
		if not source or not source:IsA("BasePart") then
			return nil
		end
		local p = source:Clone()
		p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = name, true, false, false, false, false
		kept = p
	end
	local p = kept :: BasePart
	p.Size = PIECES[name].size * size
	p.Parent = folder
	return p
end

local function putAway(key: string)
	local s = shown[key]
	shown[key] = nil
	living -= 1
	for _, p in s.parts do
		p.Parent = nil
		spare[p.Name] = spare[p.Name] or {}
		table.insert(spare[p.Name], p)
	end
end

local function bringOut(key: string, b: Beast, most: number)
	if living >= most then
		return
	end
	local parts: { BasePart } = {}
	for _, one in Beasts.pieces(b.kind, 0, b.seed, 0) do
		local p = part(one[1], b.size)
		if not p then
			for _, had in parts do
				had:Destroy()
			end
			return -- its models are not uploaded yet
		end
		table.insert(parts, p)
	end
	living += 1
	shown[key] = { b = b, parts = parts, off = Vector3.zero, gait = 0, beat = 0, far = 0, placed = false }
end

function Beasts.count(): number
	return living
end

function Beasts.clear()
	for key in shown do
		putAway(key)
	end
end

local moving: { BasePart }, places: { CFrame } = {}, {}

local function where(b: Beast, t: number, now: number): Vector3
	local at = Beasts.path(b, t)
	local k = BEASTS.Kinds[b.kind]
	local ground = Sites.floor(at.X, at.Z, Sea.bed(at.X, at.Z)) + k.clear * b.size
	local top = Sea.level(at.X, at.Z, now) - BEASTS.Top * b.size
	return Vector3.new(at.X, math.min(math.max(if k.over then at.Y else Life.ride(at.Y, b.bed, Sea.level(at.X, at.Z, now)), ground), top), at.Z)
end

local function draw(s: Shown, dt: number, now: number, swimmer: Vector3?)
	local b = s.b
	local at, on = where(b, now, now), where(b, now + 0.6, now)
	-- it keeps its distance from a diver, without haste
	local want, hurry = Vector3.zero, 0
	if swimmer then
		local away = at - swimmer
		local near = 1 - away.Magnitude / (BEASTS.Shy + 4 * b.size)
		if near > 0 then
			want, hurry = Vector3.new(away.X, math.max(0, away.Y) * 0.5, away.Z).Unit * BEASTS.Push * near, near
		end
	end
	local ease = 1 - math.exp(-dt * 1.1)
	local before = s.off
	s.off += (want - s.off) * ease
	s.gait += (hurry - s.gait) * ease
	s.beat += dt * (1 + 0.9 * s.gait) -- the strokes quicken without a jump
	at += s.off
	local way = on - at + s.off + (s.off - before) / math.max(dt, 1e-3) * 0.6
	if way.Magnitude < 0.05 then
		way = Vector3.new(0, 0, -1)
	end
	way = Vector3.new(way.X, math.clamp(way.Y, -0.5 * math.sqrt(way.X * way.X + way.Z * way.Z) - 0.01, 0.5 * math.sqrt(way.X * way.X + way.Z * way.Z) + 0.01), way.Z)
	local k = BEASTS.Kinds[b.kind]
	local frame = CFrame.lookAt(at, at + way) * ANGLES(0, 0, k.bank * (if b.turn > 0 then -1 else 1))
	for n, one in Beasts.pieces(b.kind, s.beat + b.seed, b.seed, s.gait) do
		local c = one[2] :: CFrame
		table.insert(moving, s.parts[n])
		table.insert(places, frame * (c.Rotation + c.Position * b.size))
	end
end

local WHITE = Color3.new(1, 1, 1) -- the colours sit in the corners of the models
local slow, frame, level, asked = 0, 0, -1, nil :: any

local function look(now: number, under: boolean, eye: Vector3)
	if not folder then
		local f = Instance.new("Folder")
		f.Name, f.Parent = "DiveBeasts", workspace
		folder = f
	end
	if level ~= Quality.GetLevel() then
		Beasts.clear()
		level = Quality.GetLevel()
	end
	local most, range = BEASTS.Most[level], BEASTS.Range[level]
	local wet = Sea.covers(eye.X, eye.Z) and eye.Y < Config.Life.Above
	for key, s in shown do
		local at = where(s.b, now, now)
		s.far = (at - eye).Magnitude
		local shallow = Sea.level(at.X, at.Z, now) - s.b.bed < BEASTS.Kinds[s.b.kind].clear * s.b.size + BEASTS.Top * s.b.size + 4
		if not wet or shallow or s.far > range + 30 then
			putAway(key)
		else
			local c = Life.fromAbove(WHITE, false, at.X, at.Y, at.Z, under, now)
			for _, p in s.parts do
				p.Color = c
			end
		end
	end
	local wanted = ReplicatedStorage:GetAttribute("DiveBeastAt") -- the F2 menu: { kind } @ place
	if wanted ~= asked then
		asked = wanted
		if shown.asked then
			putAway("asked")
		end
		local kind = ReplicatedStorage:GetAttribute("DiveBeast")
		if typeof(wanted) == "Vector3" and type(kind) == "string" and BEASTS.Kinds[kind] then
			local at: Vector3 = wanted
			bringOut("asked", { kind = kind, x = at.X, y = at.Y, z = at.Z, round = 16, turn = BEASTS.Kinds[kind].speed / 16, seed = 3, size = 1, bed = -math.huge }, math.huge)
		end
	end
	if not wet then
		return
	end
	local function offer(key: string, b: Beast)
		if not shown[key] and (where(b, now, now) - eye).Magnitude < range then
			bringOut(key, b, most)
		end
	end
	for _, site in Sites.Sites do
		if (site.x - eye.X) ^ 2 + (site.z - eye.Z) ^ 2 < (site.radius * 1.2 + range) ^ 2 then
			for n, b in Beasts.around(site) do
				offer(site.id .. n, b)
			end
		end
	end
	local ci, cj = math.floor(eye.X / BEASTS.Cell), math.floor(eye.Z / BEASTS.Cell)
	for i = ci - 2, ci + 2 do
		for j = cj - 2, cj + 2 do
			local b = Beasts.home(i, j)
			if b then
				offer(i .. ":" .. j, b)
			end
		end
	end
end

-- Your own diver: every client makes its animals shy of its own player only, so nothing has to be sent.
local function diver(under: boolean): Vector3?
	local body = under and Players.LocalPlayer.Character
	local root = body and body:FindFirstChild("HumanoidRootPart")
	return if root then (root :: BasePart).Position else nil
end

function Beasts.step(dt: number, now: number, under: boolean)
	local eye = workspace.CurrentCamera.CFrame.Position
	slow -= dt
	if slow <= 0 then
		slow = 0.5
		look(now, under, eye)
	end
	if living == 0 then
		return
	end
	frame += 1
	local swimmer = diver(under)
	table.clear(moving)
	table.clear(places)
	for _, s in shown do
		if s.far < BEASTS.Near or not s.placed or frame % 3 == 0 then
			draw(s, if s.far < BEASTS.Near or not s.placed then dt else dt * 3, now, swimmer)
			s.placed = true
		end
	end
	if #moving > 0 then
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Beasts

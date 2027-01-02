--!strict
-- Purpose: what stands on the open sea's ground round a diver: reefs, pillars, vineyards, wrecks, kelp. The same things in the same places for everybody (DiveGround), from a pool.
-- Dependencies: DiveConfig.Strew, DiveGround, DiveSites, QualityService, Sea; ReplicatedStorage.DiveModels.Sea_<kind> (a Model or MeshPart, pivot on the ground). Without those models nothing stands there and the plain weed grows on. Client only.
-- Public: start(parent), on() -> boolean, step(eye, shown, reach) (each frame), count() -> pieces standing, squares still missing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Ground = require(here:WaitForChild("DiveGround")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local STREW = Config.Strew

local Strew = {}
type Piece = { kind: string, parts: { BasePart }, root: PVInstance }
type Square = { i: number, j: number, size: number, pieces: { Piece } }
local parent: Instance
local sources: { [string]: PVInstance } = {}
local base: { [string]: { { size: Vector3, at: CFrame } } } = {}
local ready = false
local pool: { [string]: { Piece } } = {}
local squares: { [string]: Square } = {}
local scenes: { [string]: { any } } = {}
local queue: { { i: number, j: number, big: boolean, far: number } } = {}
local atX, atZ, atReach = 1e9, 1e9, 0
local standing, held = 0, 0

local land = {
	floor = function(x: number, z: number): number
		return Sites.floor(x, z, Sea.bed(x, z)) - Config.Floor.Under
	end,
	region = function(x: number, z: number): string
		return (Sea.region(x, z))
	end,
	free = function(x: number, z: number): boolean
		return Sea.covers(x, z) and not Sites.kept(x, z, STREW.Apart) and not Sites.near(x, z, 0)
	end,
}
Strew.land = land

local function partsOf(root: PVInstance): { BasePart }
	if root:IsA("BasePart") then
		return { root }
	end
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

function Strew.on(): boolean
	if ready then
		return true
	end
	local models = ReplicatedStorage:FindFirstChild("DiveModels")
	if not models or not models:FindFirstChild("Sea_rocks_a") then
		return false
	end
	for kind in Ground.Wide do
		local m = models:FindFirstChild("Sea_" .. kind)
		if m then
			sources[kind], base[kind], pool[kind] = m :: PVInstance, {}, {}
			local pivot = (m :: PVInstance):GetPivot()
			for k, p in partsOf(m :: PVInstance) do
				base[kind][k] = { size = p.Size, at = pivot:ToObjectSpace(p.CFrame) }
			end
		end
	end
	ready = true
	return true
end

local function stand(t: any): Piece?
	local source = sources[t.kind]
	if not source then
		return nil
	end
	local piece = table.remove(pool[t.kind])
	if piece then
		held -= 1
	else
		local root = source:Clone() :: PVInstance
		piece = { kind = t.kind, parts = partsOf(root), root = root }
		local hard = STREW.Hard[t.kind] == true
		for _, p in (piece :: Piece).parts do
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, hard, false, hard, false
		end
	end
	local own = piece :: Piece
	local at = CFrame.new(t.x, t.y, t.z) * CFrame.Angles(0, t.yaw, 0)
	for k, p in own.parts do
		local b = base[t.kind][k]
		p.Size = b.size * t.size
		p.CFrame = at * (b.at.Rotation + b.at.Position * t.size)
	end
	own.root.Parent = parent
	standing += 1
	return own
end

local function drop(key: string, s: Square)
	squares[key] = nil
	for _, p in s.pieces do
		p.root.Parent = nil
		standing -= 1
		if held < STREW.Spare then
			held += 1
			table.insert(pool[p.kind], p)
		else
			p.root:Destroy()
		end
	end
end

local function scene(i: number, j: number): { any }
	local key = i .. "," .. j
	local list = scenes[key]
	if not list then
		list = Ground.scene(i, j, land)
		scenes[key] = list
	end
	return list
end

local near: { any } = {}
local function fill(i: number, j: number, big: boolean)
	local s: Square = { i = i, j = j, size = if big then Ground.Scene else Ground.Small, pieces = {} }
	local list
	if big then
		list = scene(i, j)
	else
		table.clear(near)
		local x, z = (i + 0.5) * Ground.Small, (j + 0.5) * Ground.Small
		local ci, cj = math.floor(x / Ground.Scene), math.floor(z / Ground.Scene)
		for b = cj - 1, cj + 1 do
			for a = ci - 1, ci + 1 do
				for _, t in scene(a, b) do
					if (t.x - x) ^ 2 + (t.z - z) ^ 2 < STREW.Beside * STREW.Beside then
						table.insert(near, t)
					end
				end
			end
		end
		list = Ground.strewn(i, j, land, near)
	end
	local share = STREW.Share[Quality.GetLevel()]
	for k, t in list do
		if big or Ground.hash(i, j, 200 + k) < share then
			local p = stand(t)
			if p then
				table.insert(s.pieces, p)
			end
		end
	end
	squares[(if big then "b" else "s") .. i .. "," .. j] = s
end

local function away(i: number, j: number, size: number, eye: Vector3): number
	return math.sqrt(((i + 0.5) * size - eye.X) ^ 2 + ((j + 0.5) * size - eye.Z) ^ 2) - size * 0.7
end

local function plan(eye: Vector3, reach: number)
	for key, s in squares do
		if away(s.i, s.j, s.size, eye) > reach + STREW.Keep then
			drop(key, s)
		end
	end
	for key in scenes do -- only the ground round here is remembered
		local i, j = string.match(key, "^(-?%d+),(-?%d+)$")
		if away(tonumber(i) :: number, tonumber(j) :: number, Ground.Scene, eye) > reach + Ground.Scene * 3 then
			scenes[key] = nil
		end
	end
	table.clear(queue)
	for _, big in { true, false } do
		local size = if big then Ground.Scene else Ground.Small
		local ci, cj, r = math.floor(eye.X / size), math.floor(eye.Z / size), math.ceil(reach / size) + 1
		for j = cj - r, cj + r do
			for i = ci - r, ci + r do
				local far = away(i, j, size, eye)
				if far < reach and not squares[(if big then "b" else "s") .. i .. "," .. j] then
					table.insert(queue, { i = i, j = j, big = big, far = far })
				end
			end
		end
	end
	table.sort(queue, function(a, b)
		return a.far > b.far
	end)
end

function Strew.step(eye: Vector3, shown: boolean, reach: number)
	if not Strew.on() then
		return
	end
	if not shown then
		local n = 0
		for key, s in squares do
			drop(key, s)
			n += 1
			if n >= STREW.Turns then
				break
			end
		end
		atX = 1e9
		return
	end
	if (eye.X - atX) ^ 2 + (eye.Z - atZ) ^ 2 > STREW.Step * STREW.Step or math.abs(reach - atReach) > STREW.Step then
		atX, atZ, atReach = eye.X, eye.Z, reach
		plan(eye, reach + STREW.Step)
	end
	for _ = 1, STREW.Each do
		local next_ = table.remove(queue)
		if not next_ then
			break
		end
		fill(next_.i, next_.j, next_.big)
	end
end

function Strew.count(): (number, number)
	return standing, #queue
end

function Strew.start(under: Instance)
	parent = under
	Quality.OnChanged(function()
		for key, s in squares do
			drop(key, s)
		end
		atX = 1e9
	end)
end

return Strew

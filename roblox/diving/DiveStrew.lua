--!strict
-- Purpose: what stands on the open sea's ground round a diver: reefs, pillars, vineyards, wrecks, kelp. The same things in the same places for everybody (DiveGround), from a pool.
-- Dependencies: DiveConfig.Strew, DiveGround, DiveSites, QualityService, Sea; ReplicatedStorage.DiveModels.Sea_<kind> (a Model or MeshPart, pivot on the ground). Without those models nothing stands there and the plain weed grows on. Client only.
-- Public: start(parent), on() -> boolean, step(eye, shown, reach, dt) (each frame), count() -> pieces standing, squares still missing; asked(who) -> the piece the F2 menu wants; land (what DiveGround asks for); for DiveCrawl: lend(thing) -> piece?, move(piece, at, size, tall), lose(piece).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Ground = require(here:WaitForChild("DiveGround")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local Floor = require(here:WaitForChild("DiveFloor")) :: any
local STREW = Config.Strew

local Strew = {}
type Piece = { kind: string, key: string, parts: { BasePart }, root: PVInstance }
type Layer = "b" | "s" | "f" -- big, small, fine
type Square = { i: number, j: number, size: number, pieces: { Piece }, layer: Layer }
local parent: Instance
local sources: { [string]: PVInstance } = {}
local base: { [string]: { { size: Vector3, at: CFrame } } } = {}
local ready = false
local pool: { [string]: { Piece } } = {}
local squares: { [string]: Square } = {}
local scenes: { [string]: { any } } = {}
local queue: { { i: number, j: number, layer: Layer, far: number } } = {}
local fading: { [Piece]: number } = {} -- what is only seen close by comes and goes softly: 0 unseen .. 1 there; below 0 it is going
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

-- What lives in the dark carries small lights: put on a copy of the model, so that nothing has to be uploaded for them.
local function withGlints(kind: string, model: PVInstance): PVInstance
	local spots, colour = STREW.Glints[kind], Theme.Dive.Glint and Theme.Dive.Glint[kind]
	if not spots or not colour or not model:IsA("Model") then
		return model
	end
	local copy = model:Clone()
	local pivot = copy:GetPivot()
	for _, s in spots do
		local p = Instance.new("Part")
		p.Name, p.Shape, p.Material, p.Color = "Glint", Enum.PartType.Ball, Enum.Material.Neon, colour
		p.Size, p.CFrame = Vector3.one * s[4], pivot * CFrame.new(s[1], s[2], s[3])
		p:SetAttribute("Soft", true)
		p.Parent = copy
	end
	return copy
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
			local source = withGlints(kind, m :: PVInstance)
			sources[kind], base[kind], pool[kind] = source, {}, {}
			local pivot = source:GetPivot()
			for k, p in partsOf(source) do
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
	local key = if t.tone then t.kind .. "*" else t.kind -- those without their picture wait apart: changing it would load it anew
	if not pool[key] then
		pool[key] = {}
	end
	local piece = table.remove(pool[key])
	if piece then
		held -= 1
	else
		local root = source:Clone() :: PVInstance
		piece = { kind = t.kind, key = key, parts = partsOf(root), root = root }
		local hard = STREW.Hard[t.kind] == true
		for _, p in (piece :: Piece).parts do
			local firm = hard and p:GetAttribute("Soft") ~= true -- weed and small growth on a hard thing let you through
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, firm, false, firm, false
			if t.tone and p:IsA("MeshPart") and p.TextureID ~= "" then
				p.TextureID, p.Name = "", "Growth"
				p.Material, p.MaterialVariant = Enum.Material.Sand, Config.Floor.Skin.sand
			end
		end
	end
	local own = piece :: Piece
	local at = CFrame.Angles(0, t.yaw, 0)
	local y = t.y
	if Ground.Lies[t.kind] then -- it lies on the slope, and on the facet that is drawn there, not on the land's own curve: otherwise it hangs over the sand
		y = Floor.y(t.x, t.z) - (t.down or 0)
		local gx, gz = (Floor.y(t.x + 2, t.z) - Floor.y(t.x - 2, t.z)) / 4, (Floor.y(t.x, t.z + 2) - Floor.y(t.x, t.z - 2)) / 4
		at = CFrame.fromMatrix(Vector3.zero, Vector3.new(1, gx, 0).Unit, Vector3.new(-gx, 1, -gz).Unit) * at
	else
		at *= CFrame.Angles(t.lean, 0, 0)
	end
	at += Vector3.new(t.x, y, t.z)
	local tint: Color3?, skin: string? = nil, nil
	if Ground.Tinted[t.kind] then
		tint, skin = Floor.shade(t.x, t.y, t.z, 1, 1)
	end
	local stone = STREW.Rock[land.region(t.x, t.z)] or STREW.Rock.orchard
	local build = if t.build then Vector3.new(t.build[1], t.build[2], t.build[3]) * t.size else Vector3.one * t.size
	local growth: Color3? = nil
	if t.tone then
		local tones = Theme.Dive.Growth[land.region(t.x, t.z)] or Theme.Dive.Growth.orchard
		growth = tones[1 + math.floor(t.tone * #tones)]
	end
	for k, p in own.parts do
		local b = base[t.kind][k]
		if t.build then -- the parts stand in quarter turns, so their own sides are the piece's
			local r, u, l = b.at.RightVector, b.at.UpVector, b.at.LookVector
			p.Size = b.size * Vector3.new(math.abs(r:Dot(build)), math.abs(u:Dot(build)), math.abs(l:Dot(build)))
		else
			p.Size = b.size * t.size
		end
		p.CFrame = at * (b.at.Rotation + b.at.Position * build)
		if growth and p.Name == "Growth" then
			p.Color = growth
		end
		if tint then
			p.Color, p.MaterialVariant = tint, skin :: string
		elseif p.Name == "Rock" and p.MaterialVariant ~= stone then
			p.MaterialVariant = stone
		end
	end
	own.root.Parent = parent
	standing += 1
	return own
end

local function lose(p: Piece)
	if fading[p] then
		fading[p] = nil
		for _, part in p.parts do
			part.Transparency = 0
		end
	end
	p.root.Parent = nil
	standing -= 1
	if held < STREW.Spare then
		held += 1
		table.insert(pool[p.key], p)
	else
		p.root:Destroy()
	end
end

local function drop(key: string, s: Square)
	squares[key] = nil
	for _, p in s.pieces do
		if s.layer == "f" then
			fading[p] = -(fading[p] or 1)
		else
			lose(p)
		end
	end
end

local function fade(dt: number)
	for p, k in fading do
		k += dt / STREW.Fade
		if k >= 1 or k >= 0 and k - dt / STREW.Fade < 0 then
			if k < 1 then -- it was going, and is gone
				lose(p)
				continue
			end
			k = 1
		end
		fading[p] = if k < 1 then k else nil
		for _, part in p.parts do
			part.Transparency = 1 - math.abs(k)
		end
	end
end

Strew.lend, Strew.lose = stand, lose
function Strew.move(p: Piece, at: CFrame, size: number, tall: number)
	for k, part in p.parts do
		local b = base[p.kind][k]
		if tall < 0.995 or part.Size.Y ~= b.size.Y * size then
			part.Size = Vector3.new(b.size.X, b.size.Y * tall, b.size.Z) * size
		end
		part.CFrame = at * (b.at.Rotation + b.at.Position * Vector3.new(1, tall, 1) * size)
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
local SIZE: { [Layer]: number } = { b = Ground.Scene, s = Ground.Small, f = Ground.Fine }
local less = 0 -- 0 .. 1: thinner corals and small things, where they cost too much (attribute SeaFloorLess on ReplicatedStorage, else Config.Strew.Less)
local function fill(i: number, j: number, layer: Layer)
	local big = layer == "b"
	local s: Square = { i = i, j = j, size = SIZE[layer], pieces = {}, layer = layer }
	local list
	if big then
		list = scene(i, j)
	elseif layer == "f" then
		list = Ground.fine(i, j, land)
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
	local share = STREW.Share[Quality.GetLevel()] * (1 - 0.5 * less)
	for k, t in list do
		if big and (less == 0 or not STREW.Growth[t.kind] or Ground.hash(i, j, 200 + k) > 0.5 * less) or not big and Ground.hash(i, j, 200 + k) < share then
			local p = stand(t)
			if p then
				table.insert(s.pieces, p)
				if layer == "f" then
					fading[p] = 0.01
					for _, part in p.parts do
						part.Transparency = 1
					end
				end
			end
		end
	end
	squares[layer .. i .. "," .. j] = s
end

local function away(i: number, j: number, size: number, eye: Vector3): number
	return math.sqrt(((i + 0.5) * size - eye.X) ^ 2 + ((j + 0.5) * size - eye.Z) ^ 2) - size * 0.7
end

local function plan(eye: Vector3, reach: number)
	for key, s in squares do
		if away(s.i, s.j, s.size, eye) > (if s.layer == "f" then STREW.Near + STREW.Step else reach + STREW.Keep) then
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
	for layer: Layer, size in SIZE do
		local range = if layer == "f" then STREW.Near else reach
		local ci, cj, r = math.floor(eye.X / size), math.floor(eye.Z / size), math.ceil(range / size) + 1
		for j = cj - r, cj + r do
			for i = ci - r, ci + r do
				local far = away(i, j, size, eye)
				if far < range and not squares[layer .. i .. "," .. j] then
					table.insert(queue, { i = i, j = j, layer = layer, far = far })
				end
			end
		end
	end
	table.sort(queue, function(a, b)
		return a.far > b.far
	end)
end

-- The F2 menu asks for one piece ahead of you: "kind:number" in DiveSeaPiece, the place in DiveSeaPieceAt. -> what to stand, if that is new
local heard: { [string]: string } = {}
function Strew.asked(who: string): any?
	local call, at = ReplicatedStorage:GetAttribute("DiveSeaPiece"), ReplicatedStorage:GetAttribute("DiveSeaPieceAt")
	if not call or not at or heard[who] == call then
		return nil
	end
	heard[who] = call
	local f = land.floor
	return { kind = string.match(call, "^[%w_]+"), x = at.X, y = f(at.X, at.Z), z = at.Z, yaw = 0, size = 1, lean = 0, gx = (f(at.X + 5, at.Z) - f(at.X - 5, at.Z)) / 10, gz = (f(at.X, at.Z + 5) - f(at.X, at.Z - 5)) / 10 }
end

local shownPiece: Piece? = nil
function Strew.step(eye: Vector3, shown: boolean, reach: number, dt: number)
	if not Strew.on() then
		return
	end
	fade(dt)
	local want = math.clamp(tonumber(ReplicatedStorage:GetAttribute("SeaFloorLess")) or STREW.Less, 0, 1)
	if want ~= less then
		less = want
		for key, s in squares do
			drop(key, s)
		end
		atX = 1e9
	end
	local t = Strew.asked("strew")
	if t and not Config.Crawl.Kinds[t.kind] then
		if shownPiece then
			lose(shownPiece :: Piece)
		end
		shownPiece = stand(t)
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
		fill(next_.i, next_.j, next_.layer)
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

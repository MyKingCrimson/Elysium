--!strict
-- Purpose: one of the nine sea animals as a skinned model whose bones follow the numbers in SeaAnimalMoves: it swims, and it strikes with a second's warning.
-- Dependencies: SeaAnimalMoves; ReplicatedStorage.SeaAnimals (one MeshPart "Sea_<kind>" each, put there by the arranger). Client only.
-- Public: Kinds, seconds(kind) -> length of the blow, turns(kind, t, act?) -> { Vector3 } degrees per bone (roll, pitch, yaw), body(kind, act) -> CFrame, points(kind, turns, tips) -> a line of joints for each chain, blow(kind, act, out) adds the blow's own turns, new(kind, parent, size) -> Animal? { show(self, where, turns) (what SeaAnimalLiving worked out), pose(self, at, t, act?) (the plain swim of SeaAnimalMoves), destroy(self) }.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Moves = require((script.Parent :: any):WaitForChild("SeaAnimalMoves")) :: any

local SeaAnimal = {}
SeaAnimal.Kinds = { "cobbleshark", "kraken", "ray", "saltdrake", "caskbreaker", "thresher", "seal", "viper", "whale" }

type Curve = { x: { number }, y: { number }, m: { number } }
local TAU = 2 * math.pi

-- A smooth line through the keys that never overshoots them (Fritsch and Carlson).
local function curve(keys: { { number } }): Curve
	local n = #keys
	local x, y, m, h, d = {}, {}, {}, {}, {}
	for i, key in keys do
		x[i], y[i] = key[1], key[2]
	end
	for i = 1, n - 1 do
		h[i] = x[i + 1] - x[i]
		d[i] = (y[i + 1] - y[i]) / h[i]
	end
	if n == 2 then
		return { x = x, y = y, m = { d[1], d[1] } }
	end
	local function last(h0: number, h1: number, d0: number, d1: number): number
		local s = ((2 * h0 + h1) * d0 - h0 * d1) / (h0 + h1)
		if s * d0 <= 0 then
			return 0
		elseif d0 * d1 <= 0 and math.abs(s) > 3 * math.abs(d0) then
			return 3 * d0
		end
		return s
	end
	m[1], m[n] = last(h[1], h[2], d[1], d[2]), last(h[n - 1], h[n - 2], d[n - 1], d[n - 2])
	for i = 2, n - 1 do
		if d[i - 1] * d[i] <= 0 then
			m[i] = 0
		else
			local a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
			m[i] = (a + b) / (a / d[i - 1] + b / d[i])
		end
	end
	return { x = x, y = y, m = m }
end

local function at(c: Curve, t: number): number
	local n = #c.x
	if t <= c.x[1] then
		return c.y[1]
	elseif t >= c.x[n] then
		return c.y[n]
	end
	local i = 1
	while t > c.x[i + 1] do
		i += 1
	end
	local h = c.x[i + 1] - c.x[i]
	local u = (t - c.x[i]) / h
	local v = 1 - u
	return c.y[i] * (1 + 2 * u) * v * v + c.m[i] * h * u * v * v + c.y[i + 1] * u * u * (3 - 2 * u) - c.m[i + 1] * h * u * u * v
end

type Kind = { data: any, act: { Curve }, body: { [string]: Curve }, long: number, axes: { { Vector3 } } }
local X, Y, Z = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)
local kinds: { [string]: Kind } = {}

local function kindOf(name: string): Kind
	local k = kinds[name]
	if k then
		return k
	end
	local data = Moves[name]
	assert(data, "no such sea animal: " .. tostring(name))
	local made: Kind = { data = data, act = {}, body = {}, long = 0, axes = {} }
	for i, move in data.act do
		made.act[i] = curve(move[5])
		made.long = math.max(made.long, move[5][#move[5]][1])
	end
	for part, keys in data.body do
		made.body[part] = curve(keys)
		made.long = math.max(made.long, keys[#keys][1])
	end
	for i = 1, #data.names do
		made.axes[i] = { X, -Z, Y }
	end
	for chain, span in data.chains do
		local own = data.axes and data.axes[chain] or if chain:sub(-1) == "R" then { -X, -Z, -Y } else nil -- the right side mirrors the left
		if own then
			for i = span[1], span[1] + span[2] - 1 do
				made.axes[i] = own
			end
		end
	end
	kinds[name] = made
	return made
end

-- how many joints a chain has
function SeaAnimal.joints(name: string, chain: string): number
	return kindOf(name).data.chains[chain][2]
end

function SeaAnimal.seconds(name: string): number
	return kindOf(name).long
end

-- The turns of a blow alone (degrees), on top of whatever `out` holds already.
function SeaAnimal.blow(name: string, act: number, out: { { number } })
	local kind = kindOf(name)
	for i, move in kind.data.act do
		local line = kind.act[i]
		for _, chain in move[1] do
			local first = kind.data.chains[chain][1]
			for k, share in move[3] do
				out[first + k - 1][move[2]] += share * at(line, act - move[4] * (k - 1))
			end
		end
	end
end

-- How far every bone is turned (degrees) at second t of its life; act = seconds into the blow.
function SeaAnimal.turns(name: string, t: number, act: number?): { { number } }
	local kind = kindOf(name)
	local data = kind.data
	local out = {} :: { { number } }
	for i = 1, #data.names do
		out[i] = { 0, 0, 0 }
	end
	local calm = 1 -- in the blow the swimming nearly stops
	if act then
		calm = 1 - 0.7 * math.min(math.clamp(act / 0.6, 0, 1), math.clamp((3.2 - act) / 0.6, 0, 1))
	end
	for _, w in data.swim do
		local axis, root, tip, lag, period, phase, steady = w[2], w[3], w[4], w[5], w[6], w[7], w[8]
		for _, chain in w[1] do
			local span = data.chains[chain]
			local most = math.max(1, span[2] - 1)
			for k = 0, span[2] - 1 do
				local s = t - lag * k
				local beat = s / period + phase + 0.1 * math.sin(TAU * s / (period * 3.7)) -- it hurries and waits
				local swell = 0.78 + 0.22 * math.sin(TAU * s / (period * 4.3) + 1)
				local bone = out[span[1] + k]
				bone[axis] += steady + calm * (root + (tip - root) * k / most) * swell * math.sin(TAU * beat)
			end
		end
	end
	for chain, held in data.fold or {} do
		local first = data.chains[chain][1]
		for k, degrees in held do
			out[first + k - 1][2] += degrees
		end
	end
	if act then
		SeaAnimal.blow(name, act, out)
	end
	return out
end

-- Where the whole body is thrown by the blow.
function SeaAnimal.body(name: string, act: number): CFrame
	local b = kindOf(name).body
	local function of(part: string): number
		return if b[part] then at(b[part], act) else 0
	end
	return CFrame.new(of("x"), of("z"), -of("y")) * CFrame.fromAxisAngle(Y, math.rad(of("yaw"))) * CFrame.fromAxisAngle(-Z, math.rad(of("pitch"))) * CFrame.fromAxisAngle(X, math.rad(of("roll")))
end

local function turned(axes: { Vector3 }, by: { number }): CFrame
	local out = CFrame.identity
	if by[3] ~= 0 then
		out = CFrame.fromAxisAngle(axes[3], math.rad(by[3]))
	end
	if by[2] ~= 0 then
		out *= CFrame.fromAxisAngle(axes[2], math.rad(by[2]))
	end
	if by[1] ~= 0 then
		out *= CFrame.fromAxisAngle(axes[1], math.rad(by[1]))
	end
	return out
end

-- Where the bones of some chains are, seen from the animal's own middle, for these turns. tips = by chain: the points past its last joint, in the animal at rest, that end the line (studs; none: it ends at the joint). What the server asks when a blow lands.
-- riders = points that sit on one joint ({ chain, which joint of it, the point seen from that joint }); they come back under "riders"
function SeaAnimal.points(name: string, by: { { number } }, tips: { [string]: { Vector3 } }, riders: { any }?): { [string]: { Vector3 } }
	local kind = kindOf(name)
	local data = kind.data
	local at, way = {} :: { [number]: Vector3 }, {} :: { [number]: CFrame }
	local function bone(i: number)
		if at[i] then
			return
		end
		local p = data.parent[i]
		if p == 0 then
			at[i], way[i] = data.joints[i], turned(kind.axes[i], by[i])
			return
		end
		bone(p)
		at[i] = at[p] + way[p]:VectorToWorldSpace(data.joints[i] - data.joints[p])
		way[i] = way[p] * turned(kind.axes[i], by[i])
	end
	local out = {}
	for chain, ends in tips do
		local first, n = data.chains[chain][1], data.chains[chain][2]
		local line = {}
		for i = first, first + n - 1 do
			bone(i)
			table.insert(line, at[i])
		end
		for _, past in ends do
			table.insert(line, at[first + n - 1] + way[first + n - 1]:VectorToWorldSpace(past))
		end
		out[chain] = line
	end
	if riders then
		local line = {}
		for _, on in riders do
			local i = data.chains[on[1]][1] + on[2] - 1
			bone(i)
			table.insert(line, at[i] + way[i]:VectorToWorldSpace(on[3]))
		end
		out.riders = line
	end
	return out
end

export type Animal = { kind: string, model: Model, show: (Animal, CFrame, { { number } }) -> (), pose: (Animal, CFrame, number, number?) -> (), destroy: (Animal) -> () }

function SeaAnimal.new(name: string, parent: Instance, size: number?): Animal?
	local store = ReplicatedStorage:FindFirstChild("SeaAnimals")
	local source = store and store:FindFirstChild("Sea_" .. name)
	if not source or not source:IsA("MeshPart") then
		return nil
	end
	local kind = kindOf(name)
	local mesh = source:Clone()
	local model = Instance.new("Model")
	model.Name = "Sea_" .. name
	mesh.Parent = model
	model.PrimaryPart = mesh
	if size and size ~= 1 then
		model:ScaleTo(size)
	end
	-- the bones may rest turned, depending on how the file came in: every turn is made in the animal's own axes
	local rig = mesh:FindFirstChild("Rig", true) :: Bone
	local own = mesh.CFrame * CFrame.Angles(0, math.rad(tonumber(mesh:GetAttribute("Turn")) or 0), 0) -- the arranger saw whether the import turned it round
	local origin = mesh.CFrame:ToObjectSpace(CFrame.new(rig.WorldPosition) * own.Rotation)
	local bones: { [number]: Bone }, rest: { [number]: CFrame }, undo: { [number]: CFrame } = {}, {}, {}
	for i, bone in kind.data.names do
		local b = mesh:FindFirstChild(bone, true) :: Bone?
		if b then -- Studio leaves out a bone that moves nothing (the oars of the cask-breaker)
			bones[i] = b
			rest[i] = own:ToObjectSpace(b.WorldCFrame).Rotation
			undo[i] = rest[i]:Inverse()
		end
	end
	local back = origin:Inverse()
	model.Parent = parent
	local animal = { kind = name, model = model } :: any
	function animal.show(_: any, where: CFrame, by: { { number } })
		for i, b in bones do
			local r = rest[i]
			b.Transform = undo[i] * turned(kind.axes[i], by[i]) * r
		end
		mesh.CFrame = where * back
	end
	function animal.pose(_: any, where: CFrame, t: number, act: number?)
		local by = SeaAnimal.turns(name, t, act)
		if act then
			local thrown = SeaAnimal.body(name, act)
			where *= CFrame.new(thrown.Position * (size or 1)) * thrown.Rotation
		end
		animal:show(where, by)
	end
	function animal.destroy(_: any)
		model:Destroy()
	end
	return (animal :: any) :: Animal
end

return SeaAnimal

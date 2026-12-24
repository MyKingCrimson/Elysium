--!strict
-- Purpose: shows every creature of CreatureData this player can see: works out its pose, places its meshes, for its distance and the quality level. Looks only.
-- Dependencies: CreatureData, CreaturePoses, CreatureMeshes, CreatureDust, QualityService, the tag Creature and the attributes CreatureService sets.
-- Public: none.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local POSES = require(ReplicatedStorage:WaitForChild("CreaturePoses")) :: any
local MESHES = require(ReplicatedStorage:WaitForChild("CreatureMeshes")) :: any
local DUST = require(ReplicatedStorage:WaitForChild("CreatureDust")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local VIEW = DATA.View
local FADE = 1.2 -- seconds a dead one takes to go, at the end of its Remains (CreatureData: fades)
local SEED = 0.05 -- how large what will break out of a creature lies in it, against its true size

type Body = {
	model: Model, root: BasePart, hum: Humanoid, looks: any, meshes: any, state: any, own: { [string]: any }, lift: number, height: number,
	remains: number, fades: number, wide: number, prey: Model?, waited: number, died: number?, ground: (at: Vector3, up: number) -> RaycastResult?,
}
local bodies: { [Model]: Body } = {}

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
local rayAge = math.huge

-- Characters and creatures are no ground. The list is only made anew now and then.
local function refreshRays()
	local skip: { Instance } = {}
	local creatures = workspace:FindFirstChild("Creatures")
	if creatures then table.insert(skip, creatures) end
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(skip, player.Character) end
	end
	rays.FilterDescendantsInstances = skip
end

local function ground(at: Vector3, up: number): RaycastResult?
	return workspace:Raycast(at + Vector3.new(0, up, 0), Vector3.new(0, -up - 24, 0), rays)
end

local function drop(inst: Instance)
	local body = bodies[inst :: Model]
	if not body then return end
	bodies[inst :: Model] = nil
	MESHES.drop(body.meshes)
	if body.looks.drop then body.looks.drop(body) end
end

local function update(body: Body, dt: number, now: number, dist: number)
	local model = body.model
	local prey = model:FindFirstChild("Prey")
	local char = if prey and prey:IsA("ObjectValue") then prey.Value else nil
	body.prey = if char and char:IsA("Model") then char else nil
	local since = math.max(0, now - ((model:GetAttribute("At") or now) :: number))
	local pose, origin, shapes, dark, fade, event = body.looks.update(body, dt, since)
	if event == "Round" then DUST.round(body.root.CFrame * CFrame.new(0, -body.lift, 0), body.wide * 0.8) end
	if event == "Stamp" and origin then DUST.ring(origin * CFrame.new(0, -body.height, -DATA.Ring.Ahead)) end
	if shapes then MESHES.shape(body.meshes, shapes) end
	MESHES.pose(body.meshes, pose)
	if origin then MESHES.place(body.meshes, body.root, origin) end
	if dark then MESHES.tint(body.meshes, dark) end
	if fade then
		MESHES.fade(body.meshes, fade)
	elseif body.hum.Health <= 0 then
		body.died = body.died or now
		MESHES.fade(body.meshes, math.clamp((now - (body.died :: number) - DATA.Service.Remains - body.remains + body.fades) / body.fades, 0, 1))
	end
	if body.looks.show then body.looks.show(body, dt, now, dist, body.meshes.dark, body.meshes.faded) end
end

-- What will break out of this one lies in it already, tiny and still: the engine loads a texture only for what it draws, and preloading doesn't help,
-- so without this the child would stand there white for a second. It goes with the model.
local function sow(def: any, inst: Model, root: BasePart)
	local child = def.own and def.own.Child and DATA.Kinds[def.own.Child]
	local templates = ReplicatedStorage:FindFirstChild("Creatures")
	local template = child and templates and templates:FindFirstChild(child.body)
	if not template then return end
	for _, piece in template:GetDescendants() do
		if not piece:IsA("MeshPart") or piece:GetAttribute("Detail") ~= "Near" then continue end
		local seed = piece:Clone()
		for _, inner in seed:GetChildren() do
			if not inner:IsA("SurfaceAppearance") then inner:Destroy() end
		end
		seed.Name, seed.Size, seed.CFrame = "Seed", piece.Size * SEED, root.CFrame
		seed.Anchored, seed.CanCollide, seed.CanTouch, seed.CanQuery, seed.CastShadow, seed.Transparency = true, false, false, false, false, 0
		seed.Parent = inst
	end
end

local function add(inst: Instance)
	if not inst:IsA("Model") or bodies[inst] then return end
	local def = DATA.Kinds[inst:GetAttribute("Kind")]
	local looks = def and POSES[inst:GetAttribute("Kind")]
	if not looks then return end
	local root = inst:WaitForChild("HumanoidRootPart", 20)
	local hum = inst:WaitForChild("Humanoid", 20)
	local skin = inst:WaitForChild(def.body, 20)
	if not (root and root:IsA("BasePart") and hum and hum:IsA("Humanoid") and skin and skin:IsA("Model")) then return end
	if bodies[inst] or not inst:IsDescendantOf(workspace) then return end
	local body: Body = {
		model = inst, root = root, hum = hum, looks = looks, meshes = MESHES.new(skin, looks.Parts, def.glow),
		state = looks.new((inst:GetAttribute("Seed") or 1) :: number), own = {}, lift = def.float + def.root.Y / 2, height = def.height or 0, remains = def.remains or 0, fades = def.fades or FADE, wide = def.wide or 8,
		prey = nil, waited = math.random() / VIEW.FarHz, died = nil, ground = ground,
	}
	bodies[inst] = body
	update(body, 1 / 60, workspace:GetServerTimeNow(), 0) -- at once, however far: until then all its shapes would show
	sow(def, inst, root)
end

local function step(dt: number)
	if next(bodies) == nil then return end
	local camera = workspace.CurrentCamera
	if not camera then return end
	rayAge += dt
	if rayAge > 1 then
		rayAge = 0
		refreshRays()
	end
	local eye, now = camera.CFrame, workspace:GetServerTimeNow()
	local nearHz = VIEW.NearHz[QualityService.GetLevel()] or 240
	for _, body in bodies do
		body.waited += dt
		local at = body.root.Position
		local dist = (at - eye.Position).Magnitude
		if dist > VIEW.Far then continue end
		local behind = dist > math.max(VIEW.Behind, body.wide) and (at - eye.Position):Dot(eye.LookVector) < -body.wide
		if behind and body.model:GetAttribute("Mode") ~= "strike" then continue end -- what its blow sends out reaches into view
		-- a little early rather than a frame late
		if body.waited < 1 / (if dist < VIEW.Near then nearHz else VIEW.FarHz) - 0.004 then continue end
		local passed = math.min(body.waited, 0.25)
		body.waited = 0
		MESHES.choose(body.meshes, dist)
		update(body, passed, now, dist)
	end
end

CollectionService:GetInstanceAddedSignal("Creature"):Connect(add)
CollectionService:GetInstanceRemovedSignal("Creature"):Connect(drop)
for _, inst in CollectionService:GetTagged("Creature") do task.spawn(add, inst) end
RunService.PreAnimation:Connect(step) -- before the engine takes the bones over

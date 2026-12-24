--!strict
-- Purpose: the one place that knows when a foot meets the ground on this client, and the dust it throws up.
-- Dependencies: ObjectPool, QualityService; WorldTouch if the grass is in. Client only, looks only.
-- Public: Footfall.fire(char, side, position, kind, strength); Footfall.On(fn) -> disconnect; Footfall.stats() -> { fired, puffs }.
--   kind: "step" | "push" | "land" | "skid" | "slide"; side: 1 right, -1 left; strength 0..1; position: on the ground.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService"))

local CFG = {
	-- grains per event at full strength, how far they spread, how big; steps below `from` strength raise nothing
	Kinds = {
		step = { grains = 3, from = 0.7, speed = 2, size = 0.7, up = 0.4 },
		push = { grains = 3, from = 0.7, speed = 3.5, size = 0.6, up = 0.5 },
		land = { grains = 14, from = 0.3, speed = 7, size = 1.1, up = 0.25 },
		skid = { grains = 9, from = 0.2, speed = 6, size = 1, up = 0.4 },
		slide = { grains = 4, from = 0, speed = 4, size = 0.9, up = 0.6 },
	},
	-- how much loose stuff lies on a ground (1 = dry earth); what is not named: 0.35
	Loose = {
		Ground = 1, Sand = 1.2, Mud = 0.35, Snow = 1.1, Grass = 0.3, LeafyGrass = 0.3, Rock = 0.5, Slate = 0.4, Basalt = 0.5,
		Sandstone = 0.7, Limestone = 0.6, Pavement = 0.4, Cobblestone = 0.45, Concrete = 0.35, Salt = 1, Glacier = 0.3, Ice = 0.25,
		Wood = 0.15, WoodPlanks = 0.15, Fabric = 0, Glass = 0, Metal = 0, Water = 0, Neon = 0, ForceField = 0,
	},
	Life = 0.55, -- seconds a puff lasts
	-- per quality level: how far from the camera, share of the grains, puffs alive at once
	Quality = {
		[0] = { far = 35, share = 0.35, live = 6 },
		[1] = { far = 55, share = 0.6, live = 12 },
		[2] = { far = 80, share = 1, live = 20 },
		[3] = { far = 110, share = 1, live = 28 },
	},
	SlideTouch = 0.2, -- seconds between two brushes of a slide through the grass
}

local Footfall = {}
type Listener = (char: Model, side: number, position: Vector3, kind: string, strength: number) -> ()
local listeners: { [number]: Listener } = {}
local nextId, live, fired, puffs = 0, 0, 0, 0
local lastTouch: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local pool = ObjectPool.new(function(): Instance
	local a = Instance.new("Attachment")
	a.Name = "FootDust"
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Enabled, e.Rate = false, 0
	e.Lifetime = NumberRange.new(CFG.Life * 0.6, CFG.Life)
	e.Drag, e.Acceleration = 6, Vector3.new(0, 1.2, 0)
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-60, 60)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(0.35, 0.8), NumberSequenceKeypoint.new(1, 1) })
	e.LightInfluence = 1
	e.Parent = a
	return a
end, 28)

local function groundColor(hit: RaycastResult): Color3
	if hit.Instance:IsA("Terrain") then
		local ok, c = pcall(function() return (hit.Instance :: Terrain):GetMaterialColor(hit.Material) end)
		return if ok then c else Color3.new(0.5, 0.45, 0.4)
	end
	return hit.Instance.Color
end

local function dust(char: Model, position: Vector3, kind: string, strength: number)
	local def = CFG.Kinds[kind]
	local q = CFG.Quality[QualityService.GetLevel()]
	if not def or strength < def.from or live >= q.live then return end
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - position).Magnitude > q.far then return end
	params.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(position + Vector3.new(0, 1, 0), Vector3.new(0, -3, 0), params)
	if not hit then return end
	local loose = CFG.Loose[hit.Material.Name] or 0.35
	local grains = math.floor(def.grains * loose * strength * q.share + 0.5)
	if grains < 1 then return end
	local a = pool:take() :: Attachment
	local e = a:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
	-- dust is the ground itself, a little paler
	e.Color = ColorSequence.new(groundColor(hit):Lerp(Color3.new(0.8, 0.77, 0.72), 0.35))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, def.size * 0.35), NumberSequenceKeypoint.new(1, def.size * (0.9 + strength * 0.5)) })
	e.Speed = NumberRange.new(def.speed * 0.4, def.speed * (0.6 + 0.4 * strength))
	e.SpreadAngle = Vector2.new(180 * (1 - def.up), 180 * (1 - def.up))
	a.Parent = workspace.Terrain
	a.WorldPosition = hit.Position + hit.Normal * 0.15
	e:Emit(grains)
	live += 1
	puffs += 1
	task.delay(CFG.Life + 0.1, function()
		live -= 1
		pool:give(a)
	end)
end

-- a slide lays the grass down along its way; everything else on foot bends it by itself
local function brush(char: Model, position: Vector3)
	local now = os.clock()
	if now - (lastTouch[char] or 0) < CFG.SlideTouch then return end
	lastTouch[char] = now
	local module = ReplicatedStorage:FindFirstChild("WorldTouch")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not module or not root then return end
	local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	if v.Magnitude < 1 then return end
	(require(module) :: any).send("Wind", position, { Size = 1.5, Strength = 0.4, Direction = v.Unit, Length = 8 })
end

function Footfall.fire(char: Model, side: number, position: Vector3, kind: string, strength: number)
	fired += 1
	dust(char, position, kind, strength)
	if kind == "slide" then brush(char, position) end
	for _, fn in listeners do
		task.spawn(fn, char, side, position, kind, strength)
	end
end

function Footfall.On(fn: Listener): () -> ()
	nextId += 1
	local id = nextId
	listeners[id] = fn
	return function() listeners[id] = nil end
end

function Footfall.stats(): { fired: number, puffs: number }
	return { fired = fired, puffs = puffs }
end

return Footfall

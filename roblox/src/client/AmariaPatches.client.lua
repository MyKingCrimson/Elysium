--!strict
-- Purpose: draws the still wine-red lines on the ground where one of Amaria's corrupted fell, or at their door, and lets them burn away. Looks only.
-- Dependencies: AmariaLife (sizes, colours), ObjectPool, QualityService, the tag AmariaPatch with the attributes AmariaPlaces sets (Radius, BurnAt).
-- Public: none. The same spot looks the same to everybody: every length follows from where it lies.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CFG = (require(ReplicatedStorage:WaitForChild("AmariaLife")) :: any).CFG.Patch
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local LOOK = 0.5 -- seconds between two looks at which spots are near
local PIECE = 2.3 -- studs: a line follows the ground in pieces this long
local LOW, HIGH = 0.03, 0.06 -- studs over the ground: the pale edge, and the line on it
local HAIR = { [0] = false, true, true, true } -- per quality level: with the pale edge, or the line alone

type Stroke = { part: BasePart, along: number, long: number, colour: Color3, cf: CFrame }
type Spot = { part: BasePart, strokes: { Stroke }?, burnt: boolean }
local spots: { [Instance]: Spot } = {}
local rays = RaycastParams.new()
rays.FilterType, rays.IgnoreWater = Enum.RaycastFilterType.Exclude, true

local pool = POOL.new(function(): Instance
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Material = "AmariaLine", true, Enum.Material.Fabric
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	return p
end, 240)

local function clear(spot: Spot)
	for _, stroke in spot.strokes or {} do pool:give(stroke.part) end
	spot.strokes = nil
end

local function ground(at: Vector3): Vector3?
	local hit = workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), rays)
	return hit and hit.Position
end

local function stroke(spot: Spot, from: Vector3, to: Vector3, wide: number, over: number, colour: Color3, along: number)
	local part = pool:take() :: BasePart
	local long = (to - from).Magnitude
	part.Size, part.Color = Vector3.new(wide, 0.02, long + 0.04), colour
	part.CFrame = CFrame.lookAt((from + to) / 2, to) * CFrame.new(0, over, 0)
	part.Parent = workspace
	table.insert(spot.strokes :: { Stroke }, { part = part, along = along, long = long, colour = colour, cf = part.CFrame })
end

-- Straight lines beside each other, each one a little shorter or longer than the round they fill.
local function draw(spot: Spot)
	local at, radius = spot.part.Position, (spot.part:GetAttribute("Radius") :: number?) or CFG.Radius
	local chance = Random.new(math.floor(at.X * 7 + at.Z * 13))
	local yaw = CFrame.new(at) * CFrame.Angles(0, chance:NextNumber(0, math.pi), 0)
	local hair = HAIR[QualityService.GetLevel()]
	local ignore: { Instance } = {}
	for _, name in { "Creatures", "Loot" } do
		local folder = workspace:FindFirstChild(name)
		if folder then table.insert(ignore, folder) end
	end
	rays.FilterDescendantsInstances = ignore
	spot.strokes = {}
	local most = math.floor(radius / CFG.Gap)
	for line = -most, most do
		local x = line * CFG.Gap
		local half = math.sqrt(math.max(radius * radius - x * x, 1))
		local z0, z1 = -half * chance:NextNumber(0.72, 1.06), half * chance:NextNumber(0.72, 1.06)
		local count = math.max(1, math.ceil((z1 - z0) / PIECE))
		local last: Vector3? = nil
		for i = 0, count do
			local z = z0 + (z1 - z0) * i / count
			local here = ground(yaw * Vector3.new(x, 0, z))
			if last and here and math.abs(here.Y - last.Y) < 1.5 then -- over an edge the line breaks off
				local along = (z / radius + 1) / 2
				if hair then stroke(spot, last, here, CFG.Edge, LOW, CFG.Linen, along) end
				stroke(spot, last, here, CFG.Wide, HIGH, CFG.Wine, along)
			end
			last = here
		end
	end
	if #(spot.strokes :: { Stroke }) == 0 then spot.strokes = nil end -- its ground has not streamed in: again at the next look
end

-- They go like a thread on the embers: each piece turns to ash, thins out and is gone, from one side to the other.
local function burning(spot: Spot, seconds: number)
	local all = (seconds / CFG.Burn)
	for _, s in spot.strokes or {} do
		local t = math.clamp((all - s.along * 0.6) / 0.4, 0, 1)
		s.part.Color = s.colour:Lerp(CFG.Ash, math.min(t * 2, 1))
		s.part.Size = Vector3.new(math.max(s.part.Size.X * (if t > 0.5 then 0.9 else 1), 0.01), 0.02, s.long * (1 - t) + 0.01)
	end
	if all >= 1 then
		clear(spot)
		spot.burnt = true
	end
end

local function add(inst: Instance)
	if inst:IsA("BasePart") and not spots[inst] then spots[inst] = { part = inst, burnt = false } end
end

CollectionService:GetInstanceAddedSignal("AmariaPatch"):Connect(add)
CollectionService:GetInstanceRemovedSignal("AmariaPatch"):Connect(function(inst)
	local spot = spots[inst]
	if spot then clear(spot) end
	spots[inst] = nil
end)
for _, inst in CollectionService:GetTagged("AmariaPatch") do add(inst) end

local waited = 0
RunService.Heartbeat:Connect(function(dt: number)
	waited += dt
	local look = waited >= LOOK
	if look then waited = 0 end
	local camera = workspace.CurrentCamera
	for _, spot in spots do
		local burnAt = spot.part:GetAttribute("BurnAt") :: number?
		if burnAt and spot.strokes then burning(spot, workspace:GetServerTimeNow() - burnAt) end
		if not look or spot.burnt or not camera then continue end
		local far = (spot.part.Position - camera.CFrame.Position).Magnitude
		if spot.strokes and far > CFG.Draw * 1.1 then clear(spot) elseif not spot.strokes and not burnAt and far < CFG.Draw then draw(spot) end
	end
end)

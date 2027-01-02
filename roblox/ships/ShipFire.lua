--!strict
-- Purpose: a burning or broken ship seen from afar: low dark flames and smoke that leans and thins away with the wind.
-- Dependencies: ObjectPool, ElysiumTheme, ShipConfig. Client only.
-- Public: ShipFire.show(id, hullId, cf, burning, wounded, wind, distance), .seat(id, x, y, z), .drop(id), .frame(now), .setQuality(level).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local C = Theme.Color

local CFG = {
	Range = 1400, -- studs from the camera
	Most = 6, -- ships that smoke at once
	Life = { Smoke = 6.5, Flame = 0.9 }, -- seconds
	SmokeRate = { [0] = 4, 7, 11, 16 }, -- by quality; at 0 a thin plume still says "she burns"
	FlameRate = { [0] = 6, 10, 16, 24 },
	Wounded = 0.45, -- share of the smoke when nothing burns any more
	Wind = 15, -- studs/s2 on the smoke at wind strength 1; drag turns it into a steady lean
	Size = 0.4, -- widest puff as a share of the hull's length
}

local ShipFire = {}
local quality = 2
local folder = Instance.new("Folder")
folder.Name = "ShipFire"
local seats: { [number]: any } = {}
local places: { [number]: Vector3 } = {} -- where the last burning bolt struck, in ship space
local fading: { { part: Instance, till: number } } = {}
local count = 0

local function key(t: number, v: number): NumberSequenceKeypoint
	return NumberSequenceKeypoint.new(t, v)
end

local pool = ObjectPool.new(function(): Instance
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = "Fire", Vector3.new(7, 1, 9), 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name, smoke.Texture, smoke.Enabled = "Smoke", "rbxasset://textures/particles/smoke_main.dds", false
	-- dark and close over the deck, wide, pale and nearly gone at the top
	smoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C.Abyss), ColorSequenceKeypoint.new(0.25, C.Bg),
		ColorSequenceKeypoint.new(0.6, C.Fog), ColorSequenceKeypoint.new(1, C.InkFaint),
	})
	smoke.Transparency = NumberSequence.new({ key(0, 0.55), key(0.08, 0.22), key(0.35, 0.5), key(0.7, 0.84), key(1, 1) })
	smoke.Lifetime = NumberRange.new(CFG.Life.Smoke * 0.7, CFG.Life.Smoke)
	smoke.Speed, smoke.SpreadAngle = NumberRange.new(13, 18), Vector2.new(9, 9)
	smoke.Rotation, smoke.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-14, 14)
	smoke.Drag, smoke.LightInfluence, smoke.EmissionDirection = 0.9, 1, Enum.NormalId.Top
	smoke.Parent = p
	local flame = Instance.new("ParticleEmitter")
	flame.Name, flame.Texture, flame.Enabled = "Flame", "rbxasset://textures/particles/fire_main.dds", false
	-- whale oil burns dark red (the book), not yellow
	flame.Color = ColorSequence.new(C.Alarm, C.WineSoft)
	flame.Transparency = NumberSequence.new({ key(0, 0.6), key(0.2, 0.15), key(1, 1) })
	flame.Lifetime = NumberRange.new(CFG.Life.Flame * 0.6, CFG.Life.Flame)
	flame.Speed, flame.SpreadAngle = NumberRange.new(6, 11), Vector2.new(12, 12)
	flame.Rotation = NumberRange.new(-20, 20)
	flame.LightEmission, flame.LightInfluence, flame.ZOffset, flame.EmissionDirection = 0.5, 0, 1, Enum.NormalId.Top
	flame.Parent = p
	return p
end, CFG.Most)

local function build(hullId: string): any
	local part = pool:take() :: BasePart
	local smoke, flame = part:FindFirstChild("Smoke") :: ParticleEmitter, part:FindFirstChild("Flame") :: ParticleEmitter
	local wide = ShipConfig.hull(hullId).length * CFG.Size
	smoke.Size = NumberSequence.new({ key(0, wide * 0.2), key(0.3, wide * 0.55), key(1, wide) })
	flame.Size = NumberSequence.new({ key(0, wide * 0.1), key(0.3, wide * 0.15), key(1, wide * 0.03) })
	folder.Parent = workspace
	part.Parent = folder
	return { part = part, smoke = smoke, flame = flame, shown = "" }
end

function ShipFire.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
	for _, s in seats do
		s.shown = ""
	end
end

-- A burning bolt struck here (ship space): that is where she burns.
function ShipFire.seat(id: number, x: number, y: number, z: number)
	places[id] = Vector3.new(x * 0.6, y, z) -- a little inboard
end

local function put(id: number)
	local s = seats[id]
	if not s then
		return
	end
	seats[id] = nil
	count -= 1
	s.smoke.Enabled, s.flame.Enabled = false, false
	-- what is in the air already drifts off before the emitter goes back
	table.insert(fading, { part = s.part, till = workspace:GetServerTimeNow() + CFG.Life.Smoke })
end

-- Call for a drawn ship when it moves. wind: { x, z, strength }.
function ShipFire.show(id: number, hullId: string, cf: CFrame, burning: boolean, wounded: boolean, wind: any, distance: number)
	if not (burning or wounded) or distance > CFG.Range then
		put(id)
		return
	end
	local s = seats[id]
	if not s then
		if count >= CFG.Most then
			return
		end
		s = build(hullId)
		seats[id] = s
		count += 1
	end
	local hull = ShipConfig.hull(hullId)
	local at = places[id] or Vector3.new(0, 0, hull.length * 0.1)
	-- upright however the deck leans: smoke rises from the sea's up, not the ship's
	s.part.CFrame = CFrame.new(cf * Vector3.new(at.X, hull.deck + 0.5, at.Z))
	local state = (burning and "b" or "w") .. quality
	if s.shown ~= state then
		s.shown = state
		s.smoke.Rate = CFG.SmokeRate[quality] * (burning and 1 or CFG.Wounded)
		s.flame.Rate = CFG.FlameRate[quality]
		s.smoke.Enabled, s.flame.Enabled = true, burning
	end
	local push = CFG.Wind * wind.strength
	if s.windX ~= wind.x or s.windZ ~= wind.z or s.push ~= push then
		s.windX, s.windZ, s.push = wind.x, wind.z, push
		s.smoke.Acceleration = Vector3.new(wind.x * push, 1.5, wind.z * push)
		s.flame.Acceleration = Vector3.new(wind.x * push * 0.7, 6, wind.z * push * 0.7)
	end
end

function ShipFire.drop(id: number)
	put(id)
	places[id] = nil
end

function ShipFire.frame(now: number)
	for i = #fading, 1, -1 do
		if now > fading[i].till then
			pool:give(fading[i].part)
			table.remove(fading, i)
		end
	end
end

return ShipFire

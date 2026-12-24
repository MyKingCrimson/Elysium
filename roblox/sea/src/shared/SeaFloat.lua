--!strict
-- Purpose: answers the older systems' question "is this water?" now that the open sea is no longer Terrain water.
-- Dependencies: Sea, SeaClock (client side for the moving height), SeaConfig.Swim.
-- Public: drowned(p) (under today's high water), wet(p) (under water now), surface(x, z, ground) -> y, horse(human, root) -> boolean

local here = script.Parent :: any
local Sea = require(here:WaitForChild("Sea"))
local SeaClock = require(here:WaitForChild("SeaClock"))
local Config = require(here:WaitForChild("SeaConfig"))
local HORSE = Config.Swim.Horse

local SeaFloat = {}

-- Ground the sea covers at high water. World builders must not put land things there.
function SeaFloat.drowned(p: Vector3): boolean
	return p.Y < HORSE.HighWater and Sea.covers(p.X, p.Z)
end

function SeaFloat.wet(p: Vector3): boolean
	return p.Y < HORSE.Highest and Sea.covers(p.X, p.Z) and p.Y < Sea.height(p.X, p.Z, SeaClock.now())
end

-- What lies on top at x, z: the ground, or the still water over it.
function SeaFloat.surface(x: number, z: number, ground: number): number
	if ground > HORSE.HighWater or not Sea.covers(x, z) then
		return ground
	end
	return math.max(ground, Sea.level(x, z, SeaClock.now()))
end

local STATES = { Enum.HumanoidStateType.Freefall, Enum.HumanoidStateType.Running, Enum.HumanoidStateType.GettingUp, Enum.HumanoidStateType.Landed }
local afloat: { [Humanoid]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function set(human: Humanoid, on: boolean)
	if (afloat[human] == true) == on then
		return
	end
	afloat[human] = if on then true else nil
	for _, state in STATES do
		human:SetStateEnabled(state, not on)
	end
	human:ChangeState(if on then Enum.HumanoidStateType.Swimming else Enum.HumanoidStateType.GettingUp)
end

-- Called by the rider's client each frame while riding. Lifts the horse until its back is above the water.
function SeaFloat.horse(human: Humanoid, root: BasePart): boolean
	local p = root.Position
	local hip = human.HipHeight + root.Size.Y / 2
	if p.Y - hip > HORSE.Highest or not Sea.covers(p.X, p.Z) then
		set(human, false)
		return false
	end
	local y = Sea.height(p.X, p.Z, SeaClock.now())
	local deep = y - (p.Y - hip)
	set(human, deep > hip * (if afloat[human] then HORSE.Leave else HORSE.Enter))
	if not afloat[human] then
		return false
	end
	local up = math.clamp((y - root.Size.Y * HORSE.Sunk - p.Y) * HORSE.Pull, -HORSE.Sink, HORSE.Rise)
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X, up, v.Z)
	return true
end

return SeaFloat

--!strict
-- Purpose: the strands of "to be seen" on this client: when they land, each stops a little before whoever it strikes, wherever they stand, and points at them; never into them, never round them.
-- Dependencies: AmariaData (Strands, Ring, Near), AmariaRig. Looks only: what wounds is AmariaReach, on the server.
-- Public: new(who) -> strands; strands:aim(own, pose, place, prey, seconds?, dt) bends `pose` (seconds: into its blow, nil when it does not strike; own: a free table of this creature).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("AmariaData")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("AmariaRig")) :: any

local CFG = {
	Room = 1.6, Side = 0.9, -- studs from the middle of whoever it is to a tip: in front of them, and how much more beside their shoulders
	Close = 5.5, Away = 10, -- studs: nearer than Close they come round from the sides, from Away on they stand in a half ring
	Least = 1.5, Wide = 65, -- it follows nobody nearer than this (studs) or farther to its side (degrees)
	Follow = 16, Let = 9, -- how fast the ring goes with whoever it is, and how fast it lets go
	Feet = 3, High = 3, -- studs from a player's root part to the ground; how much higher or lower than itself they may stand
	Press = 1.5, -- studs to that side from which on they do
	Up = 0.35, -- how much the strands bend upwards while they bend outwards
}

type Strand = { names: { string }, rests: { Vector3 }, steps: { Vector3 }, long: number, side: number, ring: { number }, near: { number } }

local AmariaStrands = {}
AmariaStrands.__index = AmariaStrands

-- The shortest turn from one way to another (both of length 1).
local function turn(from: Vector3, to: Vector3): CFrame
	local axis = from:Cross(to)
	local w = 1 + from:Dot(to)
	if w < 1e-4 then return CFrame.fromAxisAngle(if math.abs(from.Y) < 0.9 then from:Cross(Vector3.yAxis).Unit else Vector3.xAxis, math.pi) end
	return CFrame.new(0, 0, 0, axis.X, axis.Y, axis.Z, w)
end

function AmariaStrands.new(who: string): any
	local rig, list = RIG[who], {} :: { Strand }
	for i, ring in DATA.Ring do
		local names = { `Pull{i}_1`, `Pull{i}_2`, `Pull{i}_3` }
		if not rig[names[1]] then continue end
		local steps, rests, long = {}, {}, 0
		for k, name in names do
			steps[k] = (if k < 3 then rig[names[k + 1]].pivot else rig[name].tip) - rig[name].pivot
			rests[k] = steps[k].Unit
			long += steps[k].Magnitude
		end
		table.insert(list, { names = names, rests = rests, steps = steps, long = long, side = if i % 2 == 1 then -1 else 1, ring = ring, near = DATA.Near[i] })
	end
	return setmetatable({ rig = rig, strands = list, info = DATA.Strands[who] }, AmariaStrands)
end

-- Where a bone is, seen from the ground under the creature.
local function where(rig: any, pose: { [string]: CFrame }, name: string): CFrame
	local bone = rig[name]
	local own = pose[name] or CFrame.identity
	if not bone.parent then return CFrame.new(bone.pivot) * own end
	return where(rig, pose, bone.parent) * CFrame.new(bone.pivot - rig[bone.parent].pivot) * own
end

-- Where the tip belongs: `at` is the ground under whoever it is, seen from the creature.
local function goal(strand: Strand, at: Vector3, flip: number): Vector3
	local flat = Vector3.new(at.X, 0, at.Z)
	local far = math.clamp((flat.Magnitude - CFG.Close) / (CFG.Away - CFG.Close), 0, 1)
	local ring, near = strand.ring, strand.near
	local angle = flip * math.rad(near[1] + (ring[1] - near[1]) * far)
	local back = -flat.Unit
	local side = Vector3.new(-back.Z, 0, back.X)
	return at + (back * math.cos(angle) + side * math.sin(angle)) * (CFG.Room + CFG.Side * math.abs(math.sin(angle))) + Vector3.yAxis * (near[2] + (ring[2] - near[2]) * far)
end

-- Three stretches from the root of the strand to the goal, bent evenly outwards, as the movement itself was made.
local function reach(strand: Strand, pose: { [string]: CFrame }, chest: CFrame, root: Vector3, to: Vector3, flip: number, weight: number)
	local way = to - root
	local long = math.max(way.Magnitude, 0.01)
	local ahead = way / long
	local bend = math.acos(math.clamp((3 * math.min(long, strand.long * 0.998) / strand.long - 1) / 2, -0.3, 1))
	local out = Vector3.new(strand.side * flip, CFG.Up, 0)
	out = (out - ahead * out:Dot(ahead)).Unit
	local before = chest.Rotation
	for k, name in strand.names do
		local angle = (2 - k) * bend
		local now = turn(before:VectorToWorldSpace(strand.rests[k]), ahead * math.cos(angle) + out * math.sin(angle)) * before
		local was = pose[name] or CFrame.identity
		pose[name] = was:Lerp(before:Inverse() * now + was.Position, weight)
		before = now
	end
end

function AmariaStrands.aim(self: any, own: any, pose: { [string]: CFrame }, place: CFrame, prey: Model?, seconds: number?, dt: number)
	local at = self.info.at
	if not seconds or seconds < at[1] or seconds > at[4] then
		own.ring, own.held = nil, 0
		return
	end
	local root = prey and prey:FindFirstChild("HumanoidRootPart") :: BasePart?
	local found = false
	if root then
		local spot = place:PointToObjectSpace(root.Position) - Vector3.yAxis * CFG.Feet
		spot = Vector3.new(spot.X, math.clamp(spot.Y, -CFG.High, CFG.High), spot.Z)
		local flat = Vector3.new(spot.X, 0, spot.Z).Magnitude
		if flat > CFG.Least and flat < self.info.far and math.deg(math.abs(math.atan2(spot.X, -spot.Z))) < CFG.Wide then
			found = true
			-- one strand alone goes past them on the side they do not stand on, also when they press against the shoulder it grows from
			if not own.ring then own.flip = if #self.strands == 1 and spot.X * self.strands[1].side > CFG.Press then -1 else 1 end
			own.ring = if own.ring then own.ring:Lerp(spot, 1 - math.exp(-CFG.Follow * dt)) else spot
		end
	end
	-- whoever gets away from it is let go: the strands come down on the empty place, as the movement has them
	own.held = if found and seconds < at[2] then 1 else math.clamp((own.held or 0) + (if found then CFG.Let else -CFG.Let) * dt, 0, 1)
	if not own.ring or own.held <= 0 then return end
	local u = math.clamp((seconds - at[1]) / (at[2] - at[1]), 0, 1) * math.clamp((at[4] - seconds) / (at[4] - at[3]), 0, 1) * own.held
	u = u * u * (3 - 2 * u)
	if u <= 0 then return end
	local chest = where(self.rig, pose, "Chest")
	local middle = self.rig.Chest.pivot
	for _, strand in self.strands do
		local first = strand.names[1]
		local from = (chest * CFrame.new(self.rig[first].pivot - middle) * (pose[first] or CFrame.identity)).Position
		reach(strand, pose, chest, from, goal(strand, own.ring, own.flip), own.flip, u)
	end
end

return AmariaStrands

--!strict
-- Purpose: the bones of a creature that is moved by code: puts each where its parent carries it, and keeps the springs its parts follow.
-- Dependencies: MotionMath.
-- Public: new(parts) -> rig; place, stand, tilt (one bone); soft, swung (a named value that follows); bounded; carry (how far a bone has gone from rest); hold (a chain whose end stays put).
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any

local BoneRig = {}

-- pivot: studs from the root, at rest; every bone rests unrotated.
export type Part = { parent: string?, pivot: Vector3, centre: Vector3, hinge: Vector3? }
export type Rig = {
	parts: { [string]: Part },
	pose: { [string]: CFrame }, -- how each bone is turned from rest: exactly a Bone's Transform
	world: { [string]: CFrame }, -- where it then is, in the axes of the root
	offsets: { [string]: Vector3 }, seated: { [string]: CFrame }, -- from the parent's pivot to its own
	springs: { [string]: { x: number, v: number } },
	limbs: { [string]: any },
}

local STAY = CFrame.new()
BoneRig.Stay = STAY -- "as at rest", for place

function BoneRig.new(parts: { [string]: Part }): Rig
	local rig: Rig = { parts = parts, pose = {}, world = {}, offsets = {}, seated = {}, springs = {}, limbs = {} }
	for name, part in parts do
		rig.pose[name] = STAY
		if part.parent then
			rig.offsets[name] = part.pivot - parts[part.parent].pivot
			rig.seated[name] = CFrame.new(rig.offsets[name])
		end
	end
	return rig
end

local function spring(rig: Rig, name: string, goal: number): any
	local s = rig.springs[name]
	if not s then
		s = { x = goal, v = 0 }
		rig.springs[name] = s
	end
	return s
end

-- A named value that comes after `goal`, without a jerk.
function BoneRig.soft(rig: Rig, name: string, goal: number, speed: number, dt: number): number
	local s = spring(rig, name, goal)
	if math.abs(s.x - goal) < 1e-4 and math.abs(s.v) < 1e-3 then -- it is there: what only it moves need not be worked out
		s.x, s.v = goal, 0
		return goal
	end
	return MM.follow(s, goal, speed, dt)
end

-- The same, but it swings past and comes back (damp below 1): what hangs or drags behind.
function BoneRig.swung(rig: Rig, name: string, goal: number, speed: number, damp: number, dt: number): number
	local s = spring(rig, name, goal)
	for _ = 1, if dt > 0.03 then 3 else 1 do
		local h = if dt > 0.03 then dt / 3 else dt
		s.v += (speed * speed * (goal - s.x) - 2 * damp * speed * s.v) * h
		s.x += s.v * h
	end
	return s.x
end

-- No more than `most` either way, and softly: near it, it only comes closer.
function BoneRig.bounded(x: number, most: number): number
	return x / math.sqrt(1 + (x / most) ^ 2)
end

-- Puts a bone where its parent carries it, turned by `turn` (its own Transform), and keeps where that is.
function BoneRig.place(rig: Rig, name: string, turn: CFrame)
	local part = rig.parts[name]
	if not part then return end
	local up = part.parent
	local base = if up then rig.world[up] * rig.seated[name] else CFrame.new(part.pivot)
	rig.pose[name] = turn
	rig.world[name] = if turn == STAY then base else base * turn
end

-- The same for a bone that carries nothing (skin, folds, plates, tips): nobody asks where it is, and there are over a hundred.
function BoneRig.tilt(rig: Rig, name: string, turn: CFrame)
	if rig.parts[name] then rig.pose[name] = turn end
end

-- The same as place, but `turn` is how it must stand in the axes of the root.
function BoneRig.stand(rig: Rig, name: string, turn: CFrame)
	local up = (rig.parts[name] :: Part).parent :: string
	BoneRig.place(rig, name, rig.world[up]:ToObjectSpace(turn).Rotation)
end

-- Where a bone's skin has gone from rest: times a point at rest (from the root), that is where the point is now.
function BoneRig.carry(rig: Rig, name: string): CFrame
	return rig.world[name] * CFrame.new(-rig.parts[name].pivot)
end

-- A chain whose end stays put: `first` starts at its joint, `second` halfway, and `last` is at `to`, turned as `way`.
-- `knee` turns the side it bends to; it only matters where the limb is nearly straight along it.
-- `taut`: the share of its length from which it straightens more and more slowly; `give`, 0 to 1: how much of that, so the limb never snaps tight.
function BoneRig.hold(rig: Rig, names: { string }, first: number, second: number, last: number, to: Vector3, way: CFrame, roll: number, knee: CFrame?, taut: number?, give: number?)
	local parts = rig.parts
	local up = parts[names[first]].parent :: string
	local held = rig.world[up]
	local from = held * rig.offsets[names[first]]
	local limb = rig.limbs[names[first]]
	if not limb then
		limb = MM.limb(parts[names[first]].pivot, parts[names[second]].pivot, parts[names[last]].pivot)
		rig.limbs[names[first]] = limb
	end
	if taut then
		local far, tight = (to - from).Magnitude, limb.l1 + limb.l2
		local easy = taut * tight
		if far > easy then
			local room = tight - easy
			local short = easy + room * (1 - math.exp((easy - far) / room))
			to = to:Lerp(from + (to - from) * (short / far), give or 1)
		end
	end
	local one, two = MM.bend(limb, from, to, if knee then held.Rotation * knee else held, roll)
	for k, name in names do
		if k == last then BoneRig.stand(rig, name, way) elseif k == second then BoneRig.stand(rig, name, two) elseif k == first then BoneRig.stand(rig, name, one)
		else BoneRig.place(rig, name, STAY) end -- as the piece before it
	end
end

return BoneRig

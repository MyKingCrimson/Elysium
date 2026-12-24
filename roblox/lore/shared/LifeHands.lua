--!strict
-- Purpose: work whose tool has its own path (LifeCraft): the tool goes where the work needs it, and both arms are closed round it on a
--   body of any size, so no hand ever slips off a saw or a pole.
-- Dependencies: ReplicatedStorage.WeaponAnims (joints and their signs).
-- Public API: clock(act, since, left?) -> seconds in the round, which round, whether at work: only whole rounds, so nobody walks off in the middle of one;
--   an act with waits = { at, long = { seconds, .. } } stays at that moment a little longer, another time each round;
--   at(act, t) -> Moment (shared table: read it at once); reach(model, pose, drop, root, spot, moment, w): turns the arms of the pose
--   to the grips; place(part, model, spot, at): a prop where the work has it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Anims = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any

local M = {}

export type Moment = { go: Vector3, R: Vector3?, L: Vector3?, tools: { CFrame }, turned: number }

local function uneven(act: any, since: number, left: number?): (number, number, boolean)
	local waits = act.waits.long
	local span = #waits * act.every
	for _, wait in ipairs(waits) do
		span += wait
	end
	local n = math.floor(since / span) * #waits
	local rest = since % span
	for i, wait in ipairs(waits) do
		local long = act.every + wait
		if rest < long or i == #waits then
			if left and long - rest > left then
				return 0, n, false
			end
			return if rest > act.waits.at then math.max(act.waits.at, rest - wait) else rest, n, true
		end
		rest -= long
		n += 1
	end
	return 0, n, false
end

function M.clock(act: any, since: number, left: number?): (number, number, boolean)
	if act.waits then
		return uneven(act, since, left)
	end
	local rounds = math.min(if left then math.floor((since + left) / act.every) else math.huge, act.rounds or math.huge)
	local n = math.floor(since / act.every)
	if n >= rounds then
		return 0, rounds, false -- the time that is left is too short for another one: they stand ready
	end
	return since - n * act.every, n, true
end

local moment: Moment = { go = Vector3.zero, R = nil, L = nil, tools = {}, turned = 0 }
function M.at(act: any, t: number): Moment
	local keys = act.keys
	local lo, hi = 1, #keys - 1
	while lo < hi do -- the last key that is not after t
		local mid = math.ceil((lo + hi) / 2)
		if keys[mid].at <= t then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local a, b = keys[lo], keys[lo + 1]
	local u = math.clamp((t - a.at) / (b.at - a.at), 0, 1)
	moment.go = a.go:Lerp(b.go, u)
	moment.R = a.R and a.R:Lerp(b.R, u)
	moment.L = a.L and a.L:Lerp(b.L, u)
	for i, cf in ipairs(a.tools) do
		moment.tools[i] = cf:Lerp(b.tools[i], u)
	end
	moment.turned = a.turned + (b.turned - a.turned) * u
	return moment
end

type Pivots = { inParent: CFrame, inPart: CFrame }
local function pivots(model: Model, key: string): (Pivots?, Instance?)
	local name = Anims.Joints[key]
	local part = model:FindFirstChild(name[1])
	local joint = part and part:FindFirstChild(name[2]) :: any
	if not joint then
		return nil, nil
	end
	if joint:IsA("Motor6D") then
		return { inParent = joint.C0, inPart = joint.C1 }, joint
	elseif joint.Attachment0 and joint.Attachment1 then
		return { inParent = joint.Attachment0.CFrame, inPart = joint.Attachment1.CFrame }, joint
	end
	return nil, nil
end

local function angle(y: number, z: number): number -- in the arm's own plane: 0 hangs down, positive reaches forward
	return math.atan2(-z, -y)
end

local function arm(model: Model, pose: any, side: string, torso: CFrame, target: Vector3, w: number)
	local shoulder, elbow, wrist = pivots(model, side .. "S"), pivots(model, side .. "E"), pivots(model, side .. "W")
	if not (shoulder and elbow and wrist) then
		return
	end
	local upper = elbow.inParent.Position - shoulder.inPart.Position
	local lower = wrist.inParent.Position - wrist.inPart.Position - elbow.inPart.Position -- to the middle of the hand
	local to = torso:PointToObjectSpace(target) - shoulder.inParent.Position
	local out = upper.X + lower.X
	local base = pose[side .. "S"] or { 0, 0, 0 }
	local depth = math.sqrt(math.max(to.X * to.X + to.Z * to.Z - out * out, 0))
	if base[1] >= -5 then
		depth = -depth -- in front of the shoulder, unless the work swings the arm back
	end
	local l1, l2 = math.sqrt(upper.Y * upper.Y + upper.Z * upper.Z), math.sqrt(lower.Y * lower.Y + lower.Z * lower.Z)
	local d = math.clamp(math.sqrt(to.Y * to.Y + depth * depth), math.abs(l1 - l2) + 0.05, l1 + l2 - 0.01)
	local along = angle(to.Y, depth)
	local first = along - math.acos(math.clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1))
	local second = along + math.acos(math.clamp((l2 * l2 + d * d - l1 * l1) / (2 * l2 * d), -1, 1))
	local lift = first - angle(upper.Y, upper.Z)
	local bend = second - angle(lower.Y, lower.Z) - lift
	local turn = math.deg(math.atan2(to.X, to.Z) - math.atan2(out, depth))
	turn = (turn + 180) % 360 - 180
	local e = pose[side .. "E"] or { 0, 0, 0 }
	pose[side .. "S"] = { base[1] + (math.deg(lift) - base[1]) * w, base[2] + (turn - base[2]) * w, base[3] * (1 - w) }
	pose[side .. "E"] = { e[1] + (math.deg(bend) - e[1]) * w, e[2] * (1 - w), e[3] * (1 - w) }
end

local function moved(pivot: Pivots, joint: Instance, angles: { number }?): CFrame
	return pivot.inParent * (if angles then Anims.toJoint(joint, angles) else CFrame.identity) * pivot.inPart:Inverse()
end

function M.reach(model: Model, pose: any, drop: number, root: CFrame, spot: CFrame, now: Moment, w: number)
	local hips, hipsJoint = pivots(model, "R")
	local waist, waistJoint = pivots(model, "W")
	if not (hips and waist and hipsJoint and waistJoint) then
		return
	end
	local torso = root * CFrame.new(0, -drop, 0) * moved(hips, hipsJoint, pose.R) * moved(waist, waistJoint, pose.W)
	if now.R then
		arm(model, pose, "R", torso, spot * now.R, w)
	end
	if now.L then
		arm(model, pose, "L", torso, spot * now.L, w)
	end
end

function M.place(part: BasePart, spot: CFrame, at: CFrame)
	local weld = part:FindFirstChildOfClass("Weld")
	local on = weld and weld.Part0
	if weld and on then
		weld.C0 = on.CFrame:ToObjectSpace(spot * at)
	end
end

return M

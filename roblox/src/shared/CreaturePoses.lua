--!strict
-- Purpose: how each creature of CreatureData looks at a moment on this client: from what the server says it does to its pose, its place and its shape.
-- Dependencies: the creatures' motion and rig modules, MotionMath, CreatureData.
-- Public: CreaturePoses[mind] = { Parts, new(seed) -> state, update(body, dt, since) -> pose, origin?, shapes? }.
--
-- body (CreatureClient): model, root, state, own (a free table), prey (character?), ground(at, up) -> RaycastResult?. since: seconds since its mode began, by the server's clock.
-- origin: where the point is that the model was made about; shapes: which of its shapes show.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local MM = require(ReplicatedStorage:WaitForChild("MotionMath")) :: any
local CLINGER = require(ReplicatedStorage:WaitForChild("ClingerMotion")) :: any
local CLINGER_RIG = require(ReplicatedStorage:WaitForChild("ClingerRig")) :: any

local CreaturePoses: { [string]: any } = {}

---------------------------------------------------------------------------
-- The Clinger
---------------------------------------------------------------------------
local LEAP = CLINGER.Leap
local OWN = DATA.Kinds.Clinger.own
local CFG = {
	Feel = 0.95, Rays = 15, -- studs before and behind its middle where the ground is felt, times a second
	Roll = 26, -- radians a second the ball turns as it is thrown
	Ease = 14, -- how fast it settles on the ground again
}
local BODY, ROLLED = { Body = true }, { Rolled = true }
local FED_BODY, FED_ROLLED = { FedBody = true }, { FedRolled = true }

local Clinger = { Parts = CLINGER_RIG.Parts }

function Clinger.new(seed: number): any
	return CLINGER.new(CLINGER_RIG.Parts, seed)
end

local function attribute(body: any, name: string): CFrame?
	local v = body.model:GetAttribute(name)
	return if typeof(v) == "CFrame" then v else nil
end

-- Where it stands, upright on the ground, and the ground before and behind it.
local function standing(body: any, dt: number): (CFrame, any)
	local own, root = body.own, body.root
	local look = root.CFrame.LookVector
	local ahead = Vector3.new(look.X, 0, look.Z)
	ahead = if ahead.Magnitude > 0.01 then ahead.Unit else Vector3.new(0, 0, -1)
	local at = root.Position
	own.felt = (own.felt or 1) + dt
	if own.felt >= 1 / CFG.Rays then
		own.felt = 0
		local heights, base = {}, body.lift
		for i = -1, 1 do
			local hit = body.ground(at + ahead * (i * CFG.Feel), 1.2)
			heights[i + 2] = if hit then hit.Position.Y - at.Y else -base
		end
		own.heights = heights
	end
	local h, ease = own.heights, 1 - math.exp(-CFG.Ease * dt)
	own.soft = own.soft or table.clone(h)
	for i = 1, 3 do own.soft[i] += (h[i] - own.soft[i]) * ease end
	local s = own.soft
	local origin = CFrame.lookAt(Vector3.zero, ahead) + at + Vector3.new(0, s[2], 0)
	local back, front = s[1] - s[2], s[3] - s[2]
	return origin, function(far: number): CFrame
		local rise = (if far > 0 then front else -back) / CFG.Feel
		return CFrame.new(0, rise * far, -far) * CFrame.Angles(math.atan(rise), 0, 0)
	end
end

local function part(char: Model?, name: string): BasePart?
	local found = char and char:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

function Clinger.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame, any)
	local own, state, model = body.own, body.state, body.model
	local mode = model:GetAttribute("Mode")
	local fed = model:GetAttribute("Fed") == true
	local dead = body.hum.Health <= 0
	local chest, hips, head = part(body.prey, "UpperTorso"), part(body.prey, "LowerTorso"), part(body.prey, "Head")
	local input: any = { fed = fed }
	local origin: CFrame
	if mode == "riding" and chest and hips then
		local back, ground = CLINGER.onBack(chest.CFrame, hips.CFrame, OWN.Low)
		origin = back
		-- it touched them a little before it was all the way there: the leap plays on to its end
		local leapt = if own.leapt then own.leapt + since else math.huge
		if leapt < LEAP.Land then
			local near = MM.smooth(math.clamp(since / math.max(LEAP.Land - own.leapt, 0.01), 0, 1))
			origin = CLINGER.leap(own.from, own.to:Lerp(back, near), leapt)
		end
		if own.mode ~= "riding" then CLINGER.carry(state, CFrame.identity, chest.CFrame) end
		input.on, input.ground = chest.CFrame, ground
		input.mode = if leapt < LEAP.Settled then "leaping" elseif since < OWN.Hold then "holding" else "feeding"
		input.since = leapt
		if head then input.head = origin:ToObjectSpace(head.CFrame) end
	elseif mode == "leaping" and attribute(body, "From") then
		local from = attribute(body, "From") :: CFrame
		local to = attribute(body, "To")
		if not to and chest and hips then to = (CLINGER.onBack(chest.CFrame, hips.CFrame, OWN.Low)) end
		own.from, own.to, own.leapt = from, to or from, since
		origin = CLINGER.leap(from, to or from, since)
		input.mode, input.since = "leaping", since
	elseif (mode == "thrown" or dead) and attribute(body, "From") and attribute(body, "To") then
		local from, to = attribute(body, "From") :: CFrame, attribute(body, "To") :: CFrame
		local span = (model:GetAttribute("Span") or 0.5) :: number
		local u = math.clamp(since / math.max(span, 0.01), 0, 1)
		origin = CLINGER.fall(from, to, u)
		own.turned = (own.turned or 0) + CFG.Roll * (1 - u) * (1 - u) * dt
		input.curl, input.spin = true, own.turned
	else
		local ground
		origin, ground = standing(body, dt)
		input.ground = ground
		if mode == "dazed" or mode == "rolling" then
			local last = own.last or origin
			local gone = last:PointToObjectSpace(origin.Position)
			own.turned = (own.turned or 0) + gone.Z / (if fed then CLINGER.Radius.Fed else CLINGER.Radius.Thin)
			input.curl, input.spin = true, own.turned
		elseif mode == "alert" then
			input.mode = "alert"
		else
			own.turned = 0
		end
	end
	if own.mode == "riding" and mode ~= "riding" and own.on then CLINGER.carry(state, own.on, CFrame.identity) end
	if head and input.mode ~= "holding" and input.mode ~= "feeding" then input.look = origin:PointToObjectSpace(head.Position) end
	if mode ~= "leaping" and mode ~= "riding" then own.leapt = nil end
	own.mode, own.last, own.on = mode, origin, input.on
	input.root = origin
	local pose, ball, full = CLINGER.update(state, dt, input)
	local shapes = if ball > 0 then (if full > 0 then FED_ROLLED else ROLLED) else (if full > 0 then FED_BODY else BODY)
	return pose, origin, shapes
end

CreaturePoses.Clinger = Clinger

return CreaturePoses

-- A stand-in for the drake that breathes: only what BreathFX reads of him. Used by the test and by the viewer.
local M, DATA = ...
local vec, CFrame, new = M.vec, M.CFrame, M.new
local ws = M.env.workspace

-- the mouth t seconds into a breath: fire sweeps from 21 degrees left to 36 right low over the ground, cold stays and falls from high up
local function mouthAt(kind, t)
	if kind == "fire" then
		local k = math.clamp(t / 2.1, 0, 1)
		local yaw = math.rad(-21 + 57 * k * k * (3 - 2 * k))
		return CFrame.lookAt(vec(0, 4 + 4 * k, 0), vec(math.cos(yaw), 4 + 4 * k - math.tan(math.rad(9 + 4 * k)), math.sin(yaw)))
	end
	local yaw, pitch = math.rad(10), math.rad(38)
	return CFrame.lookAt(vec(0, 17, 0), vec(math.cos(yaw), 17 - math.tan(pitch), math.sin(yaw)))
end

return function(clock)
	local model = new("Model")
	model.Name = "Drake"
	new("Humanoid").Parent = model
	local head = new("Part")
	head.Name = "HumanoidRootPart"
	head.Parent = model
	local mouth = new("Attachment")
	mouth.Name = DATA.Mouth
	mouth.Parent = head
	mouth.WorldCFrame = mouthAt("fire", 0)
	model.Parent = ws
	model:AddTag(DATA.Tag)
	local A = DATA.Attributes
	local kind, began, length = "fire", 0, 0
	return {
		model = model, mouth = mouth,
		breathe = function(what)
			kind, began, length = what, clock(), if what == "fire" then 2.1 else 1.95
			mouth.WorldCFrame = mouthAt(kind, 0)
			model:SetAttribute(A.Kind, kind)
			model:SetAttribute(A.Reach, 45)
			model:SetAttribute(A.Width, if kind == "fire" then 6 else 8)
			model:SetAttribute(A.End, ws:GetServerTimeNow() + length)
			model:SetAttribute(A.Start, ws:GetServerTimeNow())
		end,
		stop = function() model:SetAttribute(A.End, ws:GetServerTimeNow()) end,
		move = function() if not mouth.d.dead then mouth.WorldCFrame = mouthAt(kind, clock() - began) end end,
	}
end

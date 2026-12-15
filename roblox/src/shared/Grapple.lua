--!strict
-- Purpose: the rope grappling hook. The local player throws it, is reeled in on a swinging rope and lets go with the momentum; every nearby rope is drawn.
-- Dependencies: ReplicatedStorage.TraverseData, TraverseLocal, ObjectPool, ElysiumTheme. TraverseService checks each throw (item, range, sight, cooldown).
-- Public: Grapple.start(), .stop(), .stats().

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Data = require(ReplicatedStorage:WaitForChild("TraverseData"))
local Local = require(ReplicatedStorage:WaitForChild("TraverseLocal"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local GRAPPLE, NET = Data.Grapple, Data.Net
local ROPE = GRAPPLE.Rope
local UP = Vector3.yAxis
local ACTION = "Grapple"
local PRESS_GAP = 0.3 -- seconds between throws the client even asks for
local SLACK_FLYING, SLACK_TAUT = 0.35, 0.03 -- how far the rope hangs below the straight line, as a share of its length

local Grapple = {}

type Throw = { part: BasePart, point: Vector3, startedAt: number, flyTime: number, length: number, reeling: boolean }
type Rope = { kit: Part, hand: BasePart, point: Vector3, startedAt: number, flyTime: number, taut: boolean }

local player = Players.LocalPlayer :: Player
local connections: { RBXScriptConnection } = {}
local stepConnection: RBXScriptConnection? = nil
local drawConnection: RBXScriptConnection? = nil
local throw: Throw? = nil
local ropes: { [Model]: Rope } = {}
local ropeCount = 0
local lastPress = 0
local thrown = 0
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
aimParams.RespectCanCollide = true

-- One rope: an unseen anchored part that carries both ends and the beam between them.
local ropePool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "GrappleRope"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	local near = Instance.new("Attachment")
	near.Name = "Near"
	near.Parent = part
	local far = Instance.new("Attachment")
	far.Name = "Far"
	far.Parent = part
	local beam = Instance.new("Beam")
	beam.Name = "Line"
	beam.Attachment0 = near
	beam.Attachment1 = far
	beam.FaceCamera = true
	beam.Segments = ROPE.Segments
	beam.Width0 = ROPE.Width
	beam.Width1 = ROPE.Width
	beam.Color = ColorSequence.new(Theme.Color.InkSoft :: Color3)
	beam.LightInfluence = 1
	beam.Transparency = NumberSequence.new(0)
	beam.Parent = part
	return part
end, 8)

local function ropeFolder(): Instance
	local folder = workspace:FindFirstChild("ClientRopes")
	if folder then return folder end
	local made = Instance.new("Folder")
	made.Name = "ClientRopes"
	made.Parent = workspace
	return made
end

local function handOf(character: Model): BasePart?
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("HumanoidRootPart")
	return if hand and hand:IsA("BasePart") then hand else nil
end

local function drawRope(rope: Rope, now: number)
	local kit = rope.kit
	local near = kit:FindFirstChild("Near") :: Attachment
	local far = kit:FindFirstChild("Far") :: Attachment
	local beam = kit:FindFirstChild("Line") :: Beam
	local from = rope.hand.Position
	local flown = if rope.flyTime > 0 then math.clamp((now - rope.startedAt) / rope.flyTime, 0, 1) else 1
	local tip = from:Lerp(rope.point, flown)
	local span = tip - from
	local length = span.Magnitude
	if length < 0.05 then
		beam.Enabled = false
		return
	end
	local dir = span / length
	local slack = if rope.taut and flown >= 1 then SLACK_TAUT else SLACK_FLYING * (1 - flown * 0.5)
	-- the beam bends towards each end's right vector, so both are tipped below the line to make the rope hang
	near.WorldCFrame = CFrame.lookAlong(from, (dir - UP * slack).Unit) * CFrame.Angles(0, math.rad(90), 0)
	far.WorldCFrame = CFrame.lookAlong(tip, (dir + UP * slack).Unit) * CFrame.Angles(0, math.rad(90), 0)
	beam.CurveSize0 = length / 3
	beam.CurveSize1 = length / 3
	beam.Enabled = true
end

local function drawAll()
	local now = os.clock()
	for character, rope in ropes do
		if rope.hand.Parent and character.Parent then drawRope(rope, now) end
	end
end

local function removeRope(character: Model)
	local rope = ropes[character]
	if not rope then return end
	ropes[character] = nil
	ropeCount -= 1
	ropePool:give(rope.kit)
	if ropeCount <= 0 and drawConnection then
		drawConnection:Disconnect()
		drawConnection = nil
	end
end

local function addRope(character: Model, point: Vector3, flyTime: number): Rope?
	removeRope(character)
	local hand = handOf(character)
	if not hand then return nil end
	local kit = ropePool:take() :: Part
	kit.CFrame = CFrame.new(point)
	kit.Parent = ropeFolder()
	local rope: Rope = { kit = kit, hand = hand, point = point, startedAt = os.clock(), flyTime = flyTime, taut = false }
	ropes[character] = rope
	ropeCount += 1
	if not drawConnection then drawConnection = RunService.PreRender:Connect(drawAll) end
	return rope
end

-- Other players: a rope while their character says it is reeling and they are near enough to see.
local function watchOther(character: Instance)
	if not character:IsA("Model") or character == player.Character then return end
	local function refresh()
		local at = character:GetAttribute(NET.Point)
		local camera = workspace.CurrentCamera
		local point = if typeof(at) == "Vector3" then at :: Vector3 else nil
		if point and camera and character:GetAttribute(NET.Attribute) == "reel" and (camera.CFrame.Position - point).Magnitude <= ROPE.Range then
			if not ropes[character] then
				local hand = handOf(character)
				local distance = if hand then (hand.Position - point).Magnitude else 0
				local rope = addRope(character, point, distance / GRAPPLE.RopeSpeed)
				if rope then rope.taut = true end
			end
		else
			removeRope(character)
		end
	end
	local connection = character:GetAttributeChangedSignal(NET.Attribute):Connect(refresh)
	local gone: RBXScriptConnection
	gone = CollectionService:GetInstanceRemovedSignal(NET.Tag):Connect(function(instance)
		if instance ~= character then return end
		connection:Disconnect()
		gone:Disconnect()
		removeRope(character)
	end)
	refresh()
end

local function finish(velocity: Vector3?)
	local t = throw
	if not t then return end
	throw = nil
	if stepConnection then
		stepConnection:Disconnect()
		stepConnection = nil
	end
	local character = player.Character
	if character then removeRope(character) end
	Local.send(nil)
	Local.release(velocity)
end

local function leaveVelocity(root: BasePart, lift: number): Vector3
	local velocity = root.AssemblyLinearVelocity * GRAPPLE.ReleaseBoost + UP * lift
	if velocity.Magnitude > GRAPPLE.MaxSpeed then velocity = velocity.Unit * GRAPPLE.MaxSpeed end
	return velocity
end

local function step(dt: number)
	local t = throw
	local character, root, humanoid = Local.body()
	if not t then return end
	if not character or not root or not humanoid or not t.part.Parent then
		finish(nil)
		return
	end
	local now = os.clock()
	local elapsed = now - t.startedAt
	if elapsed < t.flyTime then return end
	local to = t.point - root.Position
	local distance = to.Magnitude
	if not t.reeling then
		t.reeling = true
		t.length = distance
		local rope = ropes[character]
		if rope then rope.taut = true end
		-- feet on the ground grip it: leave the ground first
		if humanoid.FloorMaterial ~= Enum.Material.Air then humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
	if distance <= GRAPPLE.Arrive then
		finish(leaveVelocity(root, GRAPPLE.ArriveHop))
		return
	end
	if elapsed > GRAPPLE.MaxTime then
		finish(leaveVelocity(root, 0))
		return
	end
	local dir = to / distance
	t.length = math.max(GRAPPLE.MinLength, math.min(t.length, distance) - GRAPPLE.ReelSpeed * dt)
	local velocity = root.AssemblyLinearVelocity
	if distance > t.length then
		-- the rope is taut: the body comes in at least as fast as the rope is stretched, and the reel pulls on top
		local inward = velocity:Dot(dir)
		local needed = math.min(GRAPPLE.MaxSpeed, (distance - t.length) * GRAPPLE.Tighten)
		if inward < needed then velocity += dir * (needed - inward) end
		velocity += dir * (GRAPPLE.ReelPull * dt)
	end
	local _, right = Local.moveInput()
	local camera = workspace.CurrentCamera
	if camera and right ~= 0 then velocity += camera.CFrame.RightVector * (GRAPPLE.Steer * right * dt) end
	if velocity.Magnitude > GRAPPLE.MaxSpeed then velocity = velocity.Unit * GRAPPLE.MaxSpeed end
	root.AssemblyLinearVelocity = velocity
end

-- Where the hook would bite: a marked point near the aim first, else whatever solid thing the camera looks at.
local function aim(character: Model, root: BasePart): (BasePart?, Vector3?)
	local camera = workspace.CurrentCamera
	if not camera then return nil, nil end
	local origin, look = camera.CFrame.Position, camera.CFrame.LookVector
	aimParams.FilterDescendantsInstances = { character, ropeFolder() }
	local best: BasePart? = nil
	local bestOff = GRAPPLE.AimSnap
	for _, part in CollectionService:GetTagged(GRAPPLE.PointTag) do
		if part:IsA("BasePart") and part:IsDescendantOf(workspace) then
			local distance = (part.Position - root.Position).Magnitude
			if distance <= GRAPPLE.Range and distance >= GRAPPLE.MinRange then
				local off = 1 - (part.Position - origin).Unit:Dot(look)
				if off < bestOff then
					local hit = workspace:Raycast(root.Position, part.Position - root.Position, aimParams)
					if not hit or hit.Instance == part then
						best, bestOff = part, off
					end
				end
			end
		end
	end
	if best then return best, best.Position end
	local reach = GRAPPLE.Range + (origin - root.Position).Magnitude
	local hit = workspace:Raycast(origin, look * reach, aimParams)
	if not hit or not hit.Instance:IsA("BasePart") or CollectionService:HasTag(hit.Instance, GRAPPLE.NeverTag) then return nil, nil end
	local distance = (hit.Position - root.Position).Magnitude
	if distance > GRAPPLE.Range or distance < GRAPPLE.MinRange then return nil, nil end
	return hit.Instance, hit.Position
end

local function tryThrow()
	local now = os.clock()
	if now - lastPress < PRESS_GAP then return end
	lastPress = now
	local readyAt = player:GetAttribute("CD_Grapple")
	if typeof(readyAt) == "number" and readyAt > workspace:GetServerTimeNow() then return end
	local character, root = Local.body()
	if not character or not root then return end
	local part, point = aim(character, root)
	if not part or not point or not Local.take("rope") then return end
	local flyTime = (point - root.Position).Magnitude / GRAPPLE.RopeSpeed
	throw = { part = part, point = point, startedAt = now, flyTime = flyTime, length = 0, reeling = false }
	thrown += 1
	addRope(character, point, flyTime)
	Local.send("reel", part, point)
	if not stepConnection then stepConnection = RunService.Heartbeat:Connect(step) end
end

local function letGo()
	local t = throw
	local _, root = Local.body()
	if not t then return end
	finish(if root and t.reeling then leaveVelocity(root, GRAPPLE.ReleaseUp) else nil)
end

function Grapple.start()
	if #connections > 0 then return end
	ContextActionService:BindAction(ACTION, function(_, state: Enum.UserInputState): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
		if throw then letGo() else tryThrow() end
		return Enum.ContextActionResult.Sink
	end, true, GRAPPLE.Key, GRAPPLE.Pad)
	ContextActionService:SetTitle(ACTION, "Hook")
	table.insert(connections, UserInputService.JumpRequest:Connect(function()
		local t = throw
		if t and t.reeling then letGo() end
	end))
	table.insert(connections, CollectionService:GetInstanceAddedSignal(NET.Tag):Connect(watchOther))
	for _, character in CollectionService:GetTagged(NET.Tag) do watchOther(character) end
	Local.onRefuse(function()
		if throw then finish(nil) end
	end)
end

function Grapple.stop()
	if throw then finish(nil) end
	ContextActionService:UnbindAction(ACTION)
	for _, connection in connections do connection:Disconnect() end
	table.clear(connections)
	for character in ropes do removeRope(character) end
end

function Grapple.stats(): { [string]: any }
	return { ropes = ropeCount, thrown = thrown, active = throw ~= nil }
end

return Grapple

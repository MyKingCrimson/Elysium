--!strict
-- Purpose: the local player catches flat bars tagged "SwingPole" in the air, swings on them, lets go with the momentum, hangs, or climbs on top.
-- Dependencies: ReplicatedStorage.TraverseData, TraverseLocal. Runs on the player's own client; TraverseService checks each state.
-- Public: PoleSwing.start(), .stop(), .stats().

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Data = require(ReplicatedStorage:WaitForChild("TraverseData"))
local Local = require(ReplicatedStorage:WaitForChild("TraverseLocal"))

local POLE, NET = Data.Pole, Data.Net
local UP = Vector3.yAxis
local JUMP_GAP = 0.22 -- one held jump press fires many requests; they count once
local CATCH_GRACE = 0.25 -- the jump that carried you to the bar does not also let go of it

local PoleSwing = {}

type Swing = {
	root: BasePart,
	pole: BasePart,
	pivot: Vector3,
	down: Vector3,
	side: Vector3,
	theta: number,
	omega: number,
	face: number,
	lean: number,
	mode: string,
	since: number,
	pullFrom: Vector3?,
	pullAt: number,
}

local connections: { RBXScriptConnection } = {}
local stepConnection: RBXScriptConnection? = nil
local swing: Swing? = nil
local nearby: { BasePart } = {}
local searchedAt = 0
local lockedPole: BasePart? = nil
local lockedUntil = 0
local lastJump = 0
local caught = 0
local others: { [Model]: boolean } = {}
local DROP_ACTION = "PoleDrop"
local dropAction: (string, Enum.UserInputState, InputObject) -> Enum.ContextActionResult

-- The centre line of a flat bar: direction and half length, or nil for a post.
local function barAxis(part: BasePart): (Vector3?, number)
	local size = part.Size
	local axis, half = part.CFrame.RightVector, size.X / 2
	if size.Y >= size.X and size.Y >= size.Z then
		axis, half = part.CFrame.UpVector, size.Y / 2
	elseif size.Z >= size.X then
		axis, half = part.CFrame.LookVector, size.Z / 2
	end
	if math.abs(axis.Y) > POLE.MaxTilt then return nil, 0 end
	return axis, half
end

local function tangentOf(s: Swing): Vector3
	return s.side * math.cos(s.theta) - s.down * math.sin(s.theta)
end

local function armOf(s: Swing): Vector3
	return s.down * math.cos(s.theta) + s.side * math.sin(s.theta)
end

local function setHeld(root: BasePart, humanoid: Humanoid, on: boolean)
	local position, turn = Local.holders(root)
	position.Responsiveness = POLE.Follow
	turn.Responsiveness = POLE.Turn
	position.Enabled = on
	turn.Enabled = on
	humanoid.AutoRotate = not on
	humanoid:ChangeState(if on then Enum.HumanoidStateType.Physics else Enum.HumanoidStateType.Freefall)
end

local function finish(velocity: Vector3?, stand: boolean?)
	local s = swing
	if not s then return end
	swing = nil
	ContextActionService:UnbindAction(DROP_ACTION)
	lockedPole, lockedUntil = s.pole, os.clock() + POLE.SameBarLock
	-- the body that was swinging, which after a respawn is no longer the current one
	local root = s.root
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local position, turn = Local.holders(root)
		position.Enabled = false
		turn.Enabled = false
		humanoid.AutoRotate = true
		if humanoid.Health > 0 then
			humanoid:ChangeState(if stand then Enum.HumanoidStateType.GettingUp else Enum.HumanoidStateType.Freefall)
		end
	end
	Local.send(nil)
	Local.release(velocity)
end

local function catch(pole: BasePart, axis: Vector3, pivot: Vector3, root: BasePart, humanoid: Humanoid)
	if not Local.take("pole") then return end
	local down = -UP + axis * UP:Dot(axis)
	down = down.Unit
	local side = axis:Cross(down)
	local arm = root.Position - pivot
	local theta = math.atan2(arm:Dot(side), arm:Dot(down))
	local velocity = root.AssemblyLinearVelocity
	local s: Swing = { root = root, pole = pole, pivot = pivot, down = down, side = side, theta = theta, omega = 0, face = 1, lean = 0,
		mode = "swing", since = os.clock(), pullFrom = nil, pullAt = 0 }
	s.omega = math.clamp(velocity:Dot(tangentOf(s)) / POLE.Arm * POLE.StartBoost, -POLE.MaxSpin, POLE.MaxSpin)
	local heading = velocity:Dot(side)
	if math.abs(heading) < 2 then heading = root.CFrame.LookVector:Dot(side) end
	s.face = if heading < 0 then -1 else 1
	swing = s
	caught += 1
	setHeld(root, humanoid, true)
	-- letting go without a push: a key, a pad button and a touch button, only while on a bar
	ContextActionService:BindAction(DROP_ACTION, dropAction, true, POLE.DropKey, POLE.DropPad)
	ContextActionService:SetTitle(DROP_ACTION, "Drop")
	Local.send("swing", pole)
end

-- Looks for a bar the hands can reach; only called while falling.
local function seek(root: BasePart, humanoid: Humanoid, now: number)
	if now - searchedAt >= 1 / POLE.SearchRate then
		searchedAt = now
		table.clear(nearby)
		for _, part in CollectionService:GetTagged(POLE.Tag) do
			if part:IsA("BasePart") and part.Anchored and part:IsDescendantOf(workspace) and (part.Position - root.Position).Magnitude <= POLE.Search + part.Size.Magnitude / 2 then
				table.insert(nearby, part)
			end
		end
	end
	local hands = root.Position + UP * POLE.HandsUp
	for _, part in nearby do
		if part.Parent and not (part == lockedPole and now < lockedUntil) then
			local axis, half = barAxis(part)
			if axis then
				local pivot = part.Position + axis * math.clamp((hands - part.Position):Dot(axis), -half, half)
				if (pivot - hands).Magnitude <= POLE.Reach then
					catch(part, axis, pivot, root, humanoid)
					return
				end
			end
		end
	end
end

local function stepSwing(s: Swing, root: BasePart, humanoid: Humanoid, dt: number)
	if not s.pole.Parent then
		finish(root.AssemblyLinearVelocity)
		return
	end
	local position, turn = Local.holders(root)
	if s.mode == "pullup" then
		local from = s.pullFrom or root.Position
		local u = math.clamp((os.clock() - s.pullAt) / POLE.PullTime, 0, 1)
		local eased = u * u * (3 - 2 * u)
		local top = s.pivot + UP * POLE.StandUp
		-- up first, then over: the body rises past the bar before it moves onto it
		local lift = math.min(1, eased * 1.6)
		-- and out round it: straight up from a hang the head meets the bar (seen in Play), so the path bows backwards
		local out = -s.side * s.face * (math.sqrt(math.sin(math.pi * u)) * POLE.PullOut)
		position.Position = Vector3.new(from.X + (top.X - from.X) * eased, from.Y + (top.Y - from.Y) * lift, from.Z + (top.Z - from.Z) * eased) + out
		turn.CFrame = CFrame.lookAlong(Vector3.zero, s.side * s.face, UP)
		if u >= 1 then finish(Vector3.zero, true) end
		return
	end
	-- holding forward feeds the swing whichever way it is going, holding back brakes it; from rest, forward starts it
	local forward = humanoid.MoveDirection:Dot(s.side) * s.face
	local way = if math.abs(s.omega) > POLE.PumpFrom then math.sign(s.omega) else s.face
	local pull = -(workspace.Gravity * POLE.Gravity / POLE.Arm) * math.sin(s.theta) - POLE.Damp * s.omega + POLE.Pump * forward * way * math.cos(s.theta)
	s.omega = math.clamp(s.omega + pull * dt, -POLE.MaxSpin, POLE.MaxSpin)
	s.theta += s.omega * dt
	local arm = armOf(s)
	position.Position = s.pivot + arm * POLE.Arm
	-- the root stays upright and only faces along the swing: the pose leans the body by the swing angle (Locomotion, "Traverse")
	turn.CFrame = CFrame.lookAlong(Vector3.zero, s.side * s.face, UP)
	local lean = math.atan2(math.sin(s.theta), math.cos(s.theta)) * s.face
	if math.abs(lean - s.lean) >= NET.LeanStep then
		s.lean = lean
		local body = root.Parent
		if body then body:SetAttribute(NET.Lean, lean) end
	end
	local still = math.abs(s.omega) < POLE.HangSpin and math.abs(math.sin(s.theta)) < POLE.HangAngle and math.cos(s.theta) > 0
	local moving = math.abs(s.omega) > POLE.HangSpin * 1.6 or math.abs(math.sin(s.theta)) > POLE.HangAngle * 1.6
	if s.mode == "swing" and still then
		s.mode = "hang"
		Local.send("hang", s.pole)
	elseif s.mode == "hang" and moving then
		s.mode = "swing"
		Local.send("swing", s.pole)
	end
end

-- Other players on a bar: their swing angle, from where the body is under the hands. Local only, never sent.
local function leanOthers()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	for character in others do
		local at = character:GetAttribute(NET.Point)
		local root = character:FindFirstChild("HumanoidRootPart")
		if character:GetAttribute(NET.Attribute) == "swing" and typeof(at) == "Vector3" and root and root:IsA("BasePart")
			and (root.Position - eye).Magnitude <= NET.LeanRange then
			local offset = root.Position - (at :: Vector3)
			local forward = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			local lean = if forward.Magnitude > 0.01 then math.atan2(offset:Dot(forward.Unit), -offset.Y) else 0
			local was = character:GetAttribute(NET.Lean)
			if type(was) ~= "number" or math.abs(was - lean) >= NET.LeanStep then character:SetAttribute(NET.Lean, lean) end
		end
	end
end

local function step(dt: number)
	if next(others) ~= nil then leanOthers() end
	local _, root, humanoid = Local.body()
	local s = swing
	if not root or not humanoid or (s and s.root ~= root) then
		if s then finish(nil) end
		return
	end
	if s then
		stepSwing(s, root, humanoid, math.min(dt, 1 / 20))
	elseif Local.owner == nil and humanoid:GetState() == Enum.HumanoidStateType.Freefall and Local.able(humanoid) then
		seek(root, humanoid, os.clock())
	end
end

local function releaseVelocity(s: Swing, boost: number, lift: number): Vector3
	local velocity = tangentOf(s) * (POLE.Arm * s.omega * boost) + UP * lift
	if velocity.Magnitude > POLE.MaxRelease then velocity = velocity.Unit * POLE.MaxRelease end
	return velocity
end

local function onJump()
	local s = swing
	local now = os.clock()
	if not s or now - lastJump < JUMP_GAP then return end
	lastJump = now
	if now - s.since < CATCH_GRACE or s.mode == "pullup" then return end
	if s.mode == "hang" then
		local _, root = Local.body()
		s.mode, s.pullAt, s.pullFrom = "pullup", now, if root then root.Position else nil
		Local.send("perch", s.pole)
		return
	end
	finish(releaseVelocity(s, POLE.ReleaseBoost, POLE.ReleaseUp))
end

local function onDrop(_: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
	local s = swing
	if state ~= Enum.UserInputState.Begin or not s or s.mode == "pullup" then return Enum.ContextActionResult.Pass end
	finish(releaseVelocity(s, 1, 0))
	return Enum.ContextActionResult.Sink
end

dropAction = onDrop

function PoleSwing.start()
	if stepConnection then return end
	stepConnection = RunService.Heartbeat:Connect(step)
	table.insert(connections, UserInputService.JumpRequest:Connect(onJump))
	local function watch(character: Instance)
		if character:IsA("Model") and character ~= Players.LocalPlayer.Character then others[character] = true end
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(NET.Tag):Connect(watch))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(NET.Tag):Connect(function(character)
		if character:IsA("Model") then others[character] = nil end
	end))
	for _, character in CollectionService:GetTagged(NET.Tag) do watch(character) end
	Local.onRefuse(function()
		local s = swing
		if s then finish(releaseVelocity(s, 1, 0)) end
	end)
end

function PoleSwing.stop()
	if swing then finish(nil) end
	if stepConnection then stepConnection:Disconnect() end
	stepConnection = nil
	for _, connection in connections do connection:Disconnect() end
	table.clear(connections)
	table.clear(nearby)
	table.clear(others)
end

function PoleSwing.stats(): { [string]: any }
	local s = swing
	return { mode = if s then s.mode else nil, nearby = #nearby, caught = caught }
end

return PoleSwing

--!strict
-- Purpose: lets your own character swim in the waves, be carried by the current, and see the sea from below.
-- Dependencies: Sea, SeaClock, SeaConfig, ElysiumTheme.Sea. The character's owner moves it, as Roblox does for walking.
-- Public: start(), step(dt), isSwimming() -> boolean. Character attribute "SeaSwim" is true while afloat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local shared = ReplicatedStorage :: any
local Sea = require(shared:WaitForChild("Sea"))
local SeaClock = require(shared:WaitForChild("SeaClock"))
local Config = require(shared:WaitForChild("SeaConfig"))
local Theme = require(shared:WaitForChild("ElysiumTheme")) :: any
local SWIM = Config.Swim

local SeaSwim = {}

local player = Players.LocalPlayer
local swimming = false
local move: LinearVelocity?, hold: Attachment?
local tint: ColorCorrectionEffect?

local OFF = { Enum.HumanoidStateType.Freefall, Enum.HumanoidStateType.Running, Enum.HumanoidStateType.GettingUp, Enum.HumanoidStateType.Landed, Enum.HumanoidStateType.Jumping }

local function set(human: Humanoid, root: BasePart, on: boolean)
	if on == swimming then
		return
	end
	swimming = on
	for _, state in OFF do
		human:SetStateEnabled(state, not on)
	end
	if on then
		human:ChangeState(Enum.HumanoidStateType.Swimming)
		local at = Instance.new("Attachment")
		at.Name = "SeaSwim"
		at.Parent = root
		local force = Instance.new("LinearVelocity")
		force.Name = "SeaSwim"
		force.Attachment0 = at
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.MaxForce = root.AssemblyMass * workspace.Gravity * 3
		force.Parent = root
		move, hold = force, at
	else
		if move then
			move:Destroy()
		end
		if hold then
			hold:Destroy()
		end
		move, hold = nil, nil
		human:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	if human.Parent then
		human.Parent:SetAttribute("SeaSwim", on)
	end
end

local function under(depth: number)
	if depth <= 0 then
		if tint then
			tint:Destroy()
			tint = nil
		end
		return
	end
	if not tint then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "SeaUnder"
		made.Parent = Lighting
		tint = made
	end
	local k = math.clamp(0.4 + depth / 40, 0, 1)
	tint.TintColor = Color3.new(1, 1, 1):Lerp(Theme.Sea.Under.Tint, k)
	tint.Saturation = -SWIM.Tint * k
	tint.Brightness = -0.12 * k
end

function SeaSwim.isSwimming(): boolean
	return swimming
end

function SeaSwim.step(_: number)
	local now = SeaClock.now()
	local eye = workspace.CurrentCamera.CFrame.Position
	local above = Sea.at(eye.Y)
	under(if above.covers(eye.X, eye.Z) then above.height(eye.X, eye.Z, now) - eye.Y else 0)

	local char = player.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	local root = human and human.RootPart
	if not human or not root or human.Health <= 0 or human.Sit or root.Anchored then
		if human and root and swimming then
			set(human, root, false)
		end
		return
	end
	local p = root.Position
	local water = Sea.at(p.Y)
	if not water.covers(p.X, p.Z) then
		set(human, root, false)
		return
	end
	local y = water.height(p.X, p.Z, now)
	local feet = p.Y - root.Size.Y / 2 - human.HipHeight
	local deep = y - feet
	set(human, root, if swimming then deep > SWIM.Leave else deep > SWIM.Enter)
	local force = move
	if not swimming or not force then
		return
	end
	if human:GetState() ~= Enum.HumanoidStateType.Swimming then
		human:ChangeState(Enum.HumanoidStateType.Swimming)
	end
	local cx, cz = water.current(p.X, p.Z, now)
	local want = human.MoveDirection * SWIM.Speed
	-- look down and swim forward to dive; let go, or press jump, and the sea lifts you
	local look = workspace.CurrentCamera.CFrame.LookVector
	local forward = human.MoveDirection:Dot(Vector3.new(look.X, 0, look.Z))
	local rise = (y - SWIM.Float - p.Y) * SWIM.Pull
	local up = math.clamp(rise, -SWIM.Dive, SWIM.Dive * 1.6)
	if forward > 0.3 and look.Y < -0.35 then
		up = look.Y * SWIM.Dive
	elseif p.Y < y - 5 and not UserInputService:IsKeyDown(Enum.KeyCode.Space) and human.MoveDirection.Magnitude > 0.1 then
		up = math.max(look.Y, 0) * SWIM.Dive
	end
	force.VectorVelocity = Vector3.new(want.X + cx * SWIM.Drag, up, want.Z + cz * SWIM.Drag)
end

function SeaSwim.start()
	player.CharacterAdded:Connect(function()
		swimming, move, hold = false, nil, nil
	end)
end

return SeaSwim

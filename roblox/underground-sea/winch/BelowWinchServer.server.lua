--!strict
-- Purpose: decides when the cargo floor of the winch hall goes up or down; every screen then moves it by the same clock (BelowWinch).
-- Dependencies: ReplicatedStorage.BelowWinch, workspace.Below.Below_WinchHall (install/16). Public: ServerStorage.BelowWinchHook:Invoke() sends it off (F2).
local RS = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local W = require(RS:WaitForChild("BelowWinch")) :: any
local C = W.CONFIG

local hall = workspace:WaitForChild("Below"):WaitForChild("Below_WinchHall", 30)
if not hall then return end
local moves = hall:WaitForChild("Moves") :: Model
local root = moves.PrimaryPart :: BasePart
local bar = hall:WaitForChild("Bar") :: BasePart -- across the open side of the hole while the floor is away
local home = root.CFrame.Rotation + Vector3.new(root.Position.X, 0, root.Position.Z)
local busy = false

local function rest(up: boolean)
	root.CFrame = home + Vector3.new(0, C.Sea + (if up then C.Top else C.Bottom) - root.Size.Y / 2, 0)
end
local function shut(closed: boolean)
	local at = bar:GetAttribute("Shut") :: CFrame
	bar.CanCollide = closed
	TweenService:Create(bar, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { CFrame = if closed then at else at + Vector3.new(0, 9, 0) }):Play()
end

moves:SetAttribute("Go", 1)
rest(true)
shut(false)

local function go(): boolean
	if busy then return false end
	busy = true
	local up = not W.up(moves)
	if not up then shut(true) end
	local start = workspace:GetServerTimeNow() + C.Wait
	moves:SetAttribute("Go", if up then start else -start)
	task.delay(C.Wait + C.Time, function()
		rest(up)
		if up then shut(false) end
		task.wait(0.5)
		busy = false
	end)
	return true
end

local function brake(holder: Instance, text: (boolean) -> string)
	local p = Instance.new("ProximityPrompt")
	p.ObjectText, p.ActionText = "The winch", text(true)
	p.KeyboardKeyCode, p.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
	p.MaxActivationDistance, p.RequiresLineOfSight, p.HoldDuration = C.Reach, false, 0.4
	p.Parent = holder
	p.Triggered:Connect(function(player)
		local char = player.Character
		local human = char and char:FindFirstChildOfClass("Humanoid")
		if human and human.Health > 0 then go() end
	end)
	moves:GetAttributeChangedSignal("Go"):Connect(function()
		p.ActionText = text(W.up(moves))
		p.Enabled = false
		task.delay(C.Wait + C.Time + 0.6, function() p.Enabled = true end)
	end)
end
brake(hall:WaitForChild("BrakeTop"), function(up) return if up then "Let the floor down" else "Bring the floor up" end)
brake(hall:WaitForChild("BrakeStage"), function(up) return if up then "Call the floor down" else "Send the floor up" end)
brake(moves:WaitForChild("Brake"), function(up) return if up then "Ride down" else "Ride up" end)

local hook = ServerStorage:FindFirstChild("BelowWinchHook") or Instance.new("BindableFunction")
hook.Name, hook.Parent = "BelowWinchHook", ServerStorage
hook.OnInvoke = function()
	local ok = go()
	return { ok = ok, msg = if ok then "The floor sets off" else "It is under way already" }
end

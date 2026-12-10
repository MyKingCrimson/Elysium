-- Elysium: Ringbearers — Milestone 1 combat prototype (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts.
-- Controls: Left click = light attack (chain of 4)   R = heavy attack
--           Right click = feint (early in a light wind-up)
--           F (hold) = block, tap just before a hit = parry
--           Q = dodge (in the direction you are moving)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("CombatRemote")

local DODGE_SPEED = 55
local DODGE_TIME = 0.22

---------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "CombatHUD"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.AnchorPoint = Vector2.new(0.5, 1)
frame.Position = UDim2.new(0.5, 0, 1, -24)
frame.Size = UDim2.fromOffset(320, 64)
frame.BackgroundTransparency = 1
frame.Parent = gui

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.Parent = frame

local function makeBar(name, color)
	local back = Instance.new("Frame")
	back.Name = name
	back.Size = UDim2.new(1, 0, 0, 16)
	back.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	back.BorderSizePixel = 0
	back.Parent = frame
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 12
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = name
	label.Parent = back
	return fill, label
end

local hpFill, hpLabel = makeBar("Health", Color3.fromRGB(190, 40, 40))
local poiseFill, poiseLabel = makeBar("Poise", Color3.fromRGB(220, 180, 60))
local resFill, resLabel = makeBar("Resolve", Color3.fromRGB(70, 140, 230))

local stateLabel = Instance.new("TextLabel")
stateLabel.AnchorPoint = Vector2.new(0.5, 1)
stateLabel.Position = UDim2.new(0.5, 0, 1, -94)
stateLabel.Size = UDim2.fromOffset(320, 22)
stateLabel.BackgroundTransparency = 1
stateLabel.Font = Enum.Font.GothamBold
stateLabel.TextSize = 16
stateLabel.TextColor3 = Color3.new(1, 1, 1)
stateLabel.TextStrokeTransparency = 0.5
stateLabel.Text = ""
stateLabel.Parent = gui

local help = Instance.new("TextLabel")
help.AnchorPoint = Vector2.new(0, 1)
help.Position = UDim2.new(0, 12, 1, -12)
help.Size = UDim2.fromOffset(330, 112)
help.BackgroundTransparency = 0.5
help.BackgroundColor3 = Color3.new(0, 0, 0)
help.Font = Enum.Font.Gotham
help.TextSize = 13
help.TextColor3 = Color3.new(1, 1, 1)
help.TextXAlignment = Enum.TextXAlignment.Left
help.TextYAlignment = Enum.TextYAlignment.Top
local HELP_TEXT = "  LMB light (x4)   R heavy   RMB feint\n  F block / tap F right before a hit to PARRY\n  Q dodge   Shift-lock recommended\n  Yellow = light tell, Red = heavy, Blue = block\n  Purple = staggered, White = parry"
help.Text = HELP_TEXT
help.Parent = gui

local popup = Instance.new("TextLabel")
popup.AnchorPoint = Vector2.new(0.5, 0.5)
popup.Position = UDim2.fromScale(0.5, 0.3)
popup.Size = UDim2.fromOffset(400, 50)
popup.BackgroundTransparency = 1
popup.Font = Enum.Font.GothamBlack
popup.TextSize = 36
popup.TextStrokeTransparency = 0.3
popup.Text = ""
popup.Parent = gui

local popupToken = 0
local function showPopup(text, color)
	popupToken += 1
	local token = popupToken
	popup.Text = text
	popup.TextColor3 = color
	task.delay(0.8, function()
		if popupToken == token then popup.Text = "" end
	end)
end

local function refresh()
	local char = player.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hpFill.Size = UDim2.fromScale(math.clamp(hum.Health / hum.MaxHealth, 0, 1), 1)
		hpLabel.Text = ("Health %d"):format(math.floor(hum.Health))
	end
	local p, mp = char:GetAttribute("Poise") or 0, char:GetAttribute("MaxPoise") or 100
	local r, mr = char:GetAttribute("Resolve") or 0, char:GetAttribute("MaxResolve") or 100
	poiseFill.Size = UDim2.fromScale(p / mp, 1)
	poiseLabel.Text = ("Poise %d"):format(p)
	resFill.Size = UDim2.fromScale(r / mr, 1)
	resLabel.Text = ("Resolve %d"):format(r)
	local state = char:GetAttribute("CombatState") or ""
	stateLabel.Text = (state == "idle") and "" or string.upper(state)
	local cracks = player:GetAttribute("RingCracks") or 0
	help.Text = HELP_TEXT .. ("\n  Ring cracks: %d/5"):format(cracks)
end

game:GetService("RunService").RenderStepped:Connect(refresh)

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
local function doDodge()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root) then return end
	remote:FireServer("Dodge")
end

remote.OnClientEvent:Connect(function(event, a, b)
	local char = player.Character
	if event == "DodgeOk" then
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not (hum and root) then return end
		local dir = hum.MoveDirection
		if dir.Magnitude < 0.1 then dir = -root.CFrame.LookVector end
		dir = Vector3.new(dir.X, 0, dir.Z).Unit
		local start = os.clock()
		local conn
		conn = game:GetService("RunService").Heartbeat:Connect(function()
			if os.clock() - start > DODGE_TIME or not root.Parent then
				conn:Disconnect()
				return
			end
			root.AssemblyLinearVelocity = Vector3.new(dir.X * DODGE_SPEED, root.AssemblyLinearVelocity.Y, dir.Z * DODGE_SPEED)
		end)
	elseif event == "Parry" then
		if a == char then showPopup("PARRY!", Color3.new(1, 1, 1))
		elseif b == char then showPopup("PARRIED", Color3.fromRGB(200, 120, 255)) end
	elseif event == "GuardBreak" then
		if a == char then showPopup("GUARD BROKEN", Color3.fromRGB(255, 80, 80))
		else showPopup("GUARD BREAK!", Color3.fromRGB(255, 200, 60)) end
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		remote:FireServer("Light")
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		remote:FireServer("Feint")
	elseif input.KeyCode == Enum.KeyCode.R then
		remote:FireServer("Heavy")
	elseif input.KeyCode == Enum.KeyCode.F then
		remote:FireServer("BlockStart")
	elseif input.KeyCode == Enum.KeyCode.Q then
		doDodge()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.F then
		remote:FireServer("BlockEnd")
	end
end)

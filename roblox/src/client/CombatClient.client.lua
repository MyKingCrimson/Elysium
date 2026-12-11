-- Elysium: Ringbearers — Milestone 1 combat prototype (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts.
-- Controls: 1-4 = switch weapon (Dagger, Sword, Spear, Greataxe)
--           Left click = light combo (4 hits, dagger 5; the last hit
--             is a pushback finisher)   R = heavy attack
--           Right click = feint (early in a light wind-up)
--           F (hold) = block, tap just before a hit = parry
--           Q = dodge (in the direction you are moving)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims"))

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
help.Size = UDim2.fromOffset(330, 128)
help.BackgroundTransparency = 0.5
help.BackgroundColor3 = Color3.new(0, 0, 0)
help.Font = Enum.Font.Gotham
help.TextSize = 13
help.TextColor3 = Color3.new(1, 1, 1)
help.TextXAlignment = Enum.TextXAlignment.Left
help.TextYAlignment = Enum.TextYAlignment.Top
local HELP_TEXT = "  1 Dagger  2 Sword  3 Spear  4 Greataxe\n  LMB combo (last hit pushes)   R heavy   RMB feint\n  F block / tap F right before a hit to PARRY\n  Q dodge   Shift-lock recommended\n  Yellow = light tell, Red = heavy, Blue = block\n  Purple = staggered, White = parry"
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
-- Procedural weapon animations
-- Poses live in ReplicatedStorage.WeaponAnims. Each swing has three keyframes
-- (wind, hit, follow) for arms, waist, hips and knees. Every client animates
-- every character locally, so nothing needs uploading to Roblox.
---------------------------------------------------------------------------
local RunService = game:GetService("RunService")

local rigs = {}

-- Each joint keeps an offset that eases from one pose to the next. Every frame,
-- after the Animator has written its walk/idle pose, the offset is layered on
-- top through Joint.Transform. This works for Motor6D and AnimationConstraint
-- joints (new R15 rigs use AnimationConstraint, whose C0 is read-only).
local function getRig(char)
	local r = rigs[char]
	if r then return r end
	r = { char = char, joints = {}, token = 0, weapon = nil }
	for key, j in pairs(ANIM.Joints) do
		local part = char:FindFirstChild(j[1])
		local joint = part and part:FindFirstChild(j[2])
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
			r.joints[key] = {
				joint = joint, from = CFrame.identity, to = CFrame.identity, cur = CFrame.identity,
				t0 = 0, dur = 0.01, style = Enum.EasingStyle.Quad, dir = Enum.EasingDirection.Out,
			}
		end
	end
	rigs[char] = r
	char.AncestryChanged:Connect(function(_, parent)
		if not parent then rigs[char] = nil end
	end)
	return r
end

local ZERO = { 0, 0, 0 }
local function applyPose(char, poseTable, duration, style, direction)
	local r = getRig(char)
	local t = os.clock()
	for key, js in pairs(r.joints) do
		js.from = js.cur
		js.to = ANIM.toJoint(js.joint, poseTable[key] or ZERO)
		js.t0 = t
		js.dur = math.max(duration, 0.01)
		js.style = style or Enum.EasingStyle.Quad
		js.dir = direction or Enum.EasingDirection.Out
	end
end

RunService.PreSimulation:Connect(function()
	local t = os.clock()
	for _, r in pairs(rigs) do
		for _, js in pairs(r.joints) do
			local alpha = math.clamp((t - js.t0) / js.dur, 0, 1)
			js.cur = js.from:Lerp(js.to, TweenService:GetValue(alpha, js.style, js.dir))
			local joint = js.joint
			local base = joint.Transform
			-- If the Animator did not overwrite the joint this frame, start from
			-- the base we used last frame so offsets do not stack up.
			if js.lastWritten and base == js.lastWritten then base = js.lastBase end
			local out = base * js.cur
			js.lastBase = base
			js.lastWritten = out
			joint.Transform = out
		end
		-- two-handed weapons: put the left hand on the shaft
		local w = r.weapon and WEAPONS[r.weapon]
		if w and w.LeftHand and r.joints.LS and r.joints.LE then
			local shoulderT, elbowT = ANIM.leftArmIK(r.char, w.LeftHand)
			if shoulderT then
				r.joints.LS.joint.Transform = shoulderT
				r.joints.LS.lastWritten = shoulderT
				r.joints.LE.joint.Transform = elbowT
				r.joints.LE.lastWritten = elbowT
			end
		end
	end
end)

local function guard(char, duration)
	local weapon = char:GetAttribute("Weapon")
	local r = getRig(char)
	r.weapon = weapon
	applyPose(char, ANIM.Guard[weapon] or {}, duration or 0.25)
end

-- Pushes your own character along a flat direction for a moment (you own
-- your character's physics, so the push has to happen here).
local function push(dir, speed, duration, lift)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local start = os.clock()
	local first = true
	local conn
	conn = RunService.Heartbeat:Connect(function()
		if os.clock() - start > duration or not root.Parent then
			conn:Disconnect()
			return
		end
		local y = (first and lift) or root.AssemblyLinearVelocity.Y
		first = false
		root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, y, dir.Z * speed)
	end)
end

local function playSwing(char, weaponName, kind, chain, windup, recovery)
	local data = WEAPONS[weaponName] and WEAPONS[weaponName][kind]
	if not data then return end
	local list = data.Anim
	local anim = ANIM.Swings[list[((math.max(chain, 1) - 1) % #list) + 1]]
	if not anim then return end
	local r = getRig(char)
	r.token += 1
	local token = r.token
	-- 1. wind up into the anticipation pose
	applyPose(char, anim.wind, windup * 0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	-- 2. snap into the strike so it lands exactly when the server resolves the hit
	local snap = math.min(0.09, windup * 0.35)
	task.delay(windup - snap, function()
		if r.token ~= token then return end
		applyPose(char, anim.hit, snap, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local root = char:FindFirstChild("HumanoidRootPart")
		if char == player.Character and root and (anim.lunge or 0) > 0 then
			local look = root.CFrame.LookVector
			push(Vector3.new(look.X, 0, look.Z).Unit, anim.lunge, snap + 0.08)
		end
		-- 3. follow through, then settle back into guard
		task.delay(snap, function()
			if r.token ~= token then return end
			local followTime = math.min(0.14, 0.06 + recovery * 0.25)
			applyPose(char, anim.follow, followTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			task.delay(followTime + recovery * 0.15, function()
				if r.token ~= token then return end
				guard(char, math.max(0.12, recovery * 0.7))
			end)
		end)
	end)
end

-- Put every armed character into its weapon's guard stance (covers the
-- dummy, other players and respawns).
task.spawn(function()
	while true do
		for _, model in ipairs(workspace:GetChildren()) do
			local weapon = model:IsA("Model") and model:GetAttribute("Weapon")
			if weapon and model:FindFirstChild("UpperTorso") then
				local r = getRig(model)
				if r.weapon ~= weapon then guard(model, 0.25) end
			end
		end
		task.wait(0.5)
	end
end)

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

remote.OnClientEvent:Connect(function(event, a, b, ...)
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
	elseif event == "Swing" then
		playSwing(a, b, ...)
	elseif event == "SwingCancel" then
		if a and a.Parent then
			getRig(a).token += 1
			guard(a, 0.2)
		end
	elseif event == "Equip" then
		if a and a.Parent then guard(a, 0.25) end
	elseif event == "Parry" then
		if a == char then showPopup("PARRY!", Color3.new(1, 1, 1))
		elseif b == char then showPopup("PARRIED", Color3.fromRGB(200, 120, 255)) end
	elseif event == "Knockback" then
		-- a finisher hit you: you are thrown back out of the combo
		local flat = Vector3.new(a.X, 0, a.Z)
		if flat.Magnitude > 0 then push(flat.Unit, flat.Magnitude, 0.2, a.Y) end
		showPopup("PUSHED BACK", Color3.fromRGB(255, 170, 80))
	elseif event == "Pushed" then
		if b == char then showPopup("COMBO FINISHER!", Color3.fromRGB(255, 200, 60)) end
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
	else
		local slot = ({ [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4 })[input.KeyCode]
		if slot then remote:FireServer("Equip", WEAPONS.Order[slot]) end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.F then
		remote:FireServer("BlockEnd")
	end
end)

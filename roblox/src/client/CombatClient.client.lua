-- Elysium: Ringbearers — Milestone 1 combat prototype (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts.
-- Controls: 1-4 = switch weapon (Dagger, Sword, Spear, Greataxe)
--           Left click = light combo (4 hits, dagger 5; the last hit
--             is a pushback finisher)   R = heavy attack
--           Right click = feint (early in a light wind-up)
--           F (hold) = block, tap just before a hit = parry
--           Q = dodge (in the direction you are moving)
--           double-tap W or Left Ctrl = sprint

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims"))
local LOCO = require(ReplicatedStorage:WaitForChild("Locomotion"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("CombatRemote")

-- dash: a burst that eases out (speed = DASH_BASE + DASH_BURST * (1-t)^2)
local DASH_BASE = 22
local DASH_BURST = 78
local DASH_TIME = 0.32
local BASE_FOV = 70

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
local HELP_TEXT = "  1 Dagger  2 Sword  3 Spear  4 Greataxe\n  LMB combo (last hit pushes)   R heavy   RMB feint\n  F block / tap F right before a hit to PARRY\n  Q dash   W W / Ctrl sprint   Shift-lock\n  Yellow = light tell, Red = heavy, Blue = block\n  Purple = staggered, White = parry"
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
local afterimages, fovKick -- defined with the dash effects below

-- Every frame each joint gets two layers through Joint.Transform:
--   movement (ReplicatedStorage.Locomotion: idle, walk, run, jump, dash)
--   combat   (the guard or swing pose, eased between keyframes)
-- Roblox's stock walk/idle animations are switched off so they never fight
-- these layers (an empty "Animate" LocalScript in StarterCharacterScripts).
-- Works for Motor6D and AnimationConstraint joints.
local function getRig(char)
	local r = rigs[char]
	if r then return r end
	r = { char = char, joints = {}, token = 0, weapon = nil, loco = LOCO.new(), carryW = 0, inGuard = true }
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
	-- stop any stock animation that still plays on this character
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in ipairs(animator:GetPlayingAnimationTracks()) do track:Stop(0) end
		animator.AnimationPlayed:Connect(function(track) track:Stop(0) end)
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

-- Joints that carry the body: the stance of a guard gives way to the stride
-- while moving.
local LEGS = { R = true, RH = true, LH = true, RK = true, LK = true, RA = true, LA = true }
-- One-handed weapons are carried low when sprinting out of guard: the sword
-- hangs point-down beside the leg, the dagger stays low and forward.
local CARRY = {
	Dagger = { RS = { -20, 0, 12 }, RE = { 60, 0, 0 }, RW = { -70, 0, 0 }, LS = ZERO, LE = ZERO },
	Sword = { RS = { -25, 0, 15 }, RE = { 25, 0, 0 }, RW = { -90, 0, 0 }, LS = ZERO, LE = ZERO },
}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

RunService.PreSimulation:Connect(function(dt)
	local t = os.clock()
	for char, r in pairs(rigs) do
		local root = char:FindFirstChild("HumanoidRootPart")
		local hum = char:FindFirstChildOfClass("Humanoid")
		local w = r.weapon and WEAPONS[r.weapon]
		local pose, drop, weights = nil, 0, { move = 0, run = 0, air = 0 }
		if root and hum and hum.Health > 0 then
			rayParams.FilterDescendantsInstances = { char }
			local reach = hum.HipHeight + root.Size.Y / 2 + 0.9
			local grounded = workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), rayParams) ~= nil
			local armed = (not w and "none") or (w.LeftHand and "two") or "one"
			pose, drop, weights = LOCO.update(r.loco, dt, root, grounded, armed)
		end
		local carry = r.inGuard and r.weapon and CARRY[r.weapon]
		r.carryW += ((carry and weights.run or 0) - r.carryW) * (1 - math.exp(-10 * dt))
		local legFade = 1 - math.max(weights.move, weights.air) * (r.inGuard and 1 or 0.6)
		for key, js in pairs(r.joints) do
			local alpha = math.clamp((t - js.t0) / js.dur, 0, 1)
			js.cur = js.from:Lerp(js.to, TweenService:GetValue(alpha, js.style, js.dir))
			local combat = js.cur
			if LEGS[key] and legFade < 1 then combat = CFrame.identity:Lerp(combat, legFade) end
			if carry and carry[key] and r.carryW > 0.01 then
				combat = combat:Lerp(ANIM.toJoint(js.joint, carry[key]), r.carryW)
			end
			local move = CFrame.identity
			if pose and pose[key] then move = ANIM.toJoint(js.joint, pose[key]) end
			if key == "R" and drop ~= 0 then move = ANIM.offset(js.joint, Vector3.new(0, -drop, 0)) * move end
			js.joint.Transform = move * combat
		end
		-- two-handed weapons: put the left hand on the shaft
		if w and w.LeftHand and r.joints.LS and r.joints.LE then
			local shoulderT, elbowT = ANIM.leftArmIK(r.char, w.LeftHand)
			if shoulderT then
				r.joints.LS.joint.Transform = shoulderT
				r.joints.LE.joint.Transform = elbowT
			end
		end
	end
end)

local function guard(char, duration)
	local weapon = char:GetAttribute("Weapon")
	local r = getRig(char)
	r.weapon = weapon
	r.inGuard = true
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
	r.inGuard = false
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
			if model:IsA("Model") and model:FindFirstChild("UpperTorso")
				and (weapon or Players:GetPlayerFromCharacter(model)) then
				local r = getRig(model)
				if weapon and r.weapon ~= weapon then guard(model, 0.25) end
			end
		end
		task.wait(0.5)
	end
end)

---------------------------------------------------------------------------
-- Dash effects
---------------------------------------------------------------------------
local ghostFolder = Instance.new("Folder")
ghostFolder.Name = "DashGhosts"
ghostFolder.Parent = workspace

-- A dark, fading copy of the body left behind along the dash.
local function ghost(char)
	local fade = {}
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 0.9 then
			local g = part:Clone()
			for _, c in ipairs(g:GetChildren()) do
				if not (c:IsA("SpecialMesh") or c:IsA("DataModelMesh")) then c:Destroy() end
			end
			g.Anchored = true
			g.CanCollide, g.CanQuery, g.CanTouch = false, false, false
			g.CastShadow = false
			g.Material = Enum.Material.SmoothPlastic
			g.Color = Color3.fromRGB(30, 32, 44)
			g.Transparency = 0.45
			if g:IsA("MeshPart") then g.TextureID = "" end
			g.CFrame = part.CFrame
			g.Parent = ghostFolder
			table.insert(fade, g)
		end
	end
	local info = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, g in ipairs(fade) do
		TweenService:Create(g, info, { Transparency = 1 }):Play()
	end
	task.delay(0.35, function()
		for _, g in ipairs(fade) do g:Destroy() end
	end)
end

afterimages = function(char)
	for i = 0, 2 do
		task.delay(i * 0.06, function()
			if char.Parent then ghost(char) end
		end)
	end
end

local sprintFov = 0
fovKick = function()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local base = BASE_FOV + sprintFov
	cam.FieldOfView = base + 10
	TweenService:Create(cam, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = base }):Play()
end

---------------------------------------------------------------------------
-- Sprint: double-tap W, or Left Ctrl to toggle. Stops when you stop moving,
-- attack, block or get hit (the server clears it).
---------------------------------------------------------------------------
local sprinting = false
local lastW = 0
local stillSince = nil

local function setSprint(on)
	if on == sprinting then return end
	sprinting = on
	remote:FireServer("Sprint", on)
	sprintFov = on and 6 or 0
	local cam = workspace.CurrentCamera
	if cam then
		TweenService:Create(cam, TweenInfo.new(0.3, Enum.EasingStyle.Sine), { FieldOfView = BASE_FOV + sprintFov }):Play()
	end
end

-- the server ends a sprint when you attack, block or get hit
local function watchSprint(char)
	char:GetAttributeChangedSignal("Sprinting"):Connect(function()
		if char:GetAttribute("Sprinting") == false and sprinting then
			setSprint(false)
		end
	end)
end
player.CharacterAdded:Connect(function(char)
	sprinting = false
	sprintFov = 0
	watchSprint(char)
end)
if player.Character then watchSprint(player.Character) end

RunService.Heartbeat:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (sprinting and hum) then stillSince = nil return end
	if hum.MoveDirection.Magnitude < 0.1 then
		stillSince = stillSince or os.clock()
		if os.clock() - stillSince > 0.15 then setSprint(false) end
	else
		stillSince = nil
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
		conn = RunService.Heartbeat:Connect(function()
			local u = (os.clock() - start) / DASH_TIME
			if u >= 1 or not root.Parent then
				conn:Disconnect()
				return
			end
			local speed = DASH_BASE + DASH_BURST * (1 - u) ^ 2
			root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, math.min(root.AssemblyLinearVelocity.Y, 4), dir.Z * speed)
		end)
		fovKick()
	elseif event == "Dash" then
		if a and a.Parent then
			LOCO.dash(getRig(a).loco, DASH_TIME)
			afterimages(a)
		end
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
	elseif input.KeyCode == Enum.KeyCode.LeftControl then
		setSprint(not sprinting)
	elseif input.KeyCode == Enum.KeyCode.W then
		local t = os.clock()
		if t - lastW < 0.3 then setSprint(true) end
		lastW = t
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

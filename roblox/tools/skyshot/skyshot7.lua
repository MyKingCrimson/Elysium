-- Sky v7 photo and fps helper. Play, run this in the SERVER command bar, then in the CLIENT one (loadstring is off in Play):
--   m=Instance.new("ModuleScript") m.Source=game:GetService("StudioService"):PromptImportFile({"lua"}):GetBinaryContents() require(m)
-- Then click the 3D view and press: N next scene, B scene before (list below), J quality 0, H quality 3, arrows
-- turn the camera, V label on/off, O camera free / held, M make a character (once, on the title menu).
-- Nothing is saved: it lives only in the play test.
if game:GetService("RunService"):IsServer() then
	local RS = game:GetService("ReplicatedStorage")
	local WT = require(RS:WaitForChild("WorldTime"))
	local SCENES = { -- clock, weather, aim, pitch
		{ 10, "Clear", "sun", 14 }, { 17.2, "Cloudy", "sun", 12 }, { 13, "Overcast", "north", 14 }, { 14, "Rain", "north", 14 },
		{ 17.2, "Storm", "southeast", 14 }, { 21, "Clear", "moon", 14 }, { 15, "Clear", "north", 6 }, { 6.6, "Clear", "sun", 12 },
	}
	local old = RS:FindFirstChild("SkyShotRE")
	if old then old.Parent = nil end
	local re = Instance.new("RemoteEvent")
	re.Name = "SkyShotRE"
	re.Parent = RS
	re.OnServerEvent:Connect(function(_, i)
		local s = SCENES[i]
		if not s then return end
		WT.setScale(0.001)
		WT.setMoonPhase(4)
		WT.setClock(s[1])
		RS:SetAttribute("W_From", s[2])
		RS:SetAttribute("W_To", s[2])
		RS:SetAttribute("W_Start", workspace:GetServerTimeNow())
		RS:SetAttribute("W_Len", 1)
		RS:SetAttribute("SkyShotAim", s[3])
		RS:SetAttribute("SkyShotPitch", s[4])
		RS:SetAttribute("SkyShotScene", i)
	end)
else
	local RS = game:GetService("ReplicatedStorage")
	local Run = game:GetService("RunService")
	local L = game:GetService("Lighting")
	local UIS = game:GetService("UserInputService")
	local Stats = game:GetService("Stats")
	local player = game:GetService("Players").LocalPlayer
	local pg = player:WaitForChild("PlayerGui")
	local re = RS:WaitForChild("SkyShotRE")
	local gui = Instance.new("ScreenGui")
	gui.Name = "SkyShotInfo"
	gui.DisplayOrder = 10000
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	local lab = Instance.new("TextLabel")
	lab.Size = UDim2.fromOffset(1100, 66)
	lab.Position = UDim2.fromOffset(8, 4)
	lab.BackgroundTransparency = 0.3
	lab.BackgroundColor3 = Color3.new(0, 0, 0)
	lab.TextColor3 = Color3.new(1, 1, 1)
	lab.TextSize = 24
	lab.TextXAlignment = Enum.TextXAlignment.Left
	lab.Text = "SKYSHOT ready"
	lab.Parent = gui
	gui.Parent = pg
	local YAW = { north = 0, east = -90, south = 180, west = 90, southeast = -135 }
	local held, hidden, yawAdd, pitchAdd, base = false, {}, 0, 0, nil
	local log = {}
	local function hud(on)
		if on then
			for g in hidden do g.Enabled = true end
			hidden = {}
		else
			for _, g in pg:GetChildren() do
				if g:IsA("ScreenGui") and g.Enabled and g ~= gui and g.Name ~= "SkyBodies" then g.Enabled = false hidden[g] = true end
			end
		end
	end
	local SCENE_COUNT, scene = 8, 0
	UIS.InputBegan:Connect(function(input)
		local k = input.KeyCode.Name
		if k == "N" or k == "B" then
			scene = (scene + (if k == "N" then 1 else -1) - 1) % SCENE_COUNT + 1
			yawAdd, pitchAdd = 0, 0
			if not held then
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				base = (root and root.Position or workspace.CurrentCamera.CFrame.Position) + Vector3.new(0, 40, 0)
				held = true
				hud(false)
			end
			log = {}
			re:FireServer(scene)
		elseif k == "J" then player:SetAttribute("Quality", 0) log = {}
		elseif k == "H" then player:SetAttribute("Quality", 3) log = {}
		elseif k == "Left" then yawAdd += 15
		elseif k == "Right" then yawAdd -= 15
		elseif k == "Up" then pitchAdd += 5
		elseif k == "Down" then pitchAdd -= 5
		elseif k == "V" then lab.Visible = not lab.Visible
		elseif k == "O" then
			held = not held
			hud(not held)
			if not held then workspace.CurrentCamera.CameraType = Enum.CameraType.Custom end
		elseif k == "M" then
			lab.Text = "create " .. tostring(RS:WaitForChild("ProfileRemote"):InvokeServer("Create", 1, "Tester", "Human"))
		end
	end)
	pcall(function() Run:UnbindFromRenderStep("SkyShot") end)
	local frames, t0, worst = 0, os.clock(), 0
	Run:BindToRenderStep("SkyShot", 2 ^ 30, function(dt)
		if held and base then
			hud(false) -- every frame: the HUD switches itself back on
			local aim = RS:GetAttribute("SkyShotAim") or "north"
			local yaw = YAW[aim]
			if not yaw then
				local d = L:GetSunDirection() -- at night Roblox's sun is the moon
				yaw = math.deg(math.atan2(-d.X, -d.Z))
			end
			local cam = workspace.CurrentCamera
			cam.CameraType = Enum.CameraType.Scriptable
			cam.FieldOfView = 70
			cam.CFrame = CFrame.new(base) * CFrame.Angles(0, math.rad(yaw + yawAdd), 0) * CFrame.Angles(math.rad((RS:GetAttribute("SkyShotPitch") or 10) + pitchAdd), 0, 0)
		end
		frames += 1
		worst = math.max(worst, dt)
		local span = os.clock() - t0
		if span >= 5 then
			table.insert(log, string.format("%.1f/%.0f", frames / span, worst * 1000))
			if #log > 12 then table.remove(log, 1) end
			lab.Text = string.format("scene %s Q%s tex %.0f MB total %.0f MB clock %.1f | %s\nfps/worst ms per 5 s: %s", tostring(RS:GetAttribute("SkyShotScene")),
				tostring(player:GetAttribute("Quality")), Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTexture), Stats:GetTotalMemoryUsageMb(),
				L.ClockTime, tostring(RS:GetAttribute("W_To")), table.concat(log, "  "))
			frames, t0, worst = 0, os.clock(), 0
		end
	end)
end
return true

-- Sky v8 photo and fps helper (tower, moon, clouds, lightning, harbour). Play, run this in the SERVER command bar, then in the CLIENT one (loadstring is off in Play):
--   m=Instance.new("ModuleScript") m.Source=game:GetService("StudioService"):PromptImportFile({"lua"}):GetBinaryContents() require(m)
-- Then click the 3D view and press: N next scene, B scene before (list below), J quality 0, H quality 3, arrows
-- turn the camera, V label on/off, O camera free / held, M make a character (once, on the title menu).
-- T / G step the camera sideways, C looks for a cloud card over the red sun, K sways the camera (edge shimmer),
-- P fires 20 strikes a second for 5 s and counts the flashes, F puts two fighters 20 studs ahead.
-- Nothing is saved: it lives only in the play test.
if game:GetService("RunService"):IsServer() then
	local RS = game:GetService("ReplicatedStorage")
	local WT = require(RS:WaitForChild("WorldTime"))
	local KEEP, HARBOUR = Vector3.new(-2910, 382, 1917), Vector3.new(4300, 60, -2950)
	local SCENES = { -- clock, weather, aim, pitch, place; "tower" puts the place's top between the camera and the body
		{ 6.6, "Clear", "sun", 6, KEEP, "tower" }, { 21, "Clear", "moon", 14, KEEP, "tower" }, { 17.6, "Storm", "sun", 4, KEEP },
		{ 17.2, "Cloudy", "sun", 12, KEEP }, { 14, "Rain", "north", 2, KEEP }, { 6.6, "Clear", "sun", 6, HARBOUR },
		{ 21, "Clear", "moon", 14, HARBOUR }, { 17.2, "Clear", "sun", 12, KEEP },
	}
	local old = RS:FindFirstChild("SkyShotRE")
	if old then old.Parent = nil end
	local re = Instance.new("RemoteEvent")
	re.Name = "SkyShotRE"
	re.Parent = RS
	re.OnServerEvent:Connect(function(who, i, value)
		if i == "clock" then WT.setClock(value) return end
		if i == "strikes" then
			local remote = RS.WorldRemotes.Lightning
			for k = 1, 100 do
				task.delay(k / 20, function() remote:FireAllClients(value + Vector3.new(700 + 30 * k, 0, 300), k) end)
			end
			return
		end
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
		RS:SetAttribute("SkyShotPlace", s[5])
		RS:SetAttribute("SkyShotTower", s[6] == "tower")
		RS:SetAttribute("SkyShotScene", i)
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - s[5]).Magnitude > 400 then
			root.Anchored = false
			pcall(function() who:RequestStreamAroundAsync(s[5], 5) end)
			local hit = workspace:Raycast(s[5] + Vector3.new(90, 200, 90), Vector3.new(0, -900, 0))
			root.CFrame = CFrame.new(if hit then hit.Position + Vector3.new(0, 5, 0) else s[5])
		end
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
	lab.Position = UDim2.fromOffset(200, 4)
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
	local side, sway, note = 0, false, ""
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
			yawAdd, pitchAdd, side, sway, note = 0, 0, 0, false, ""
			if not held then
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				base = root and root.Position or workspace.CurrentCamera.CFrame.Position
				held = true
				hud(false)
			end
			task.delay(3, function()
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root then base = root.Position + Vector3.new(0, if scene == 3 then 4 elseif scene == 5 then 2 else 25, 0) end
			end)
			log = {}
			re:FireServer(scene)
		elseif k == "J" then player:SetAttribute("Quality", 0) log = {}
		elseif k == "H" then player:SetAttribute("Quality", 3) log = {}
		elseif k == "Left" then yawAdd += 15
		elseif k == "Right" then yawAdd -= 15
		elseif k == "Up" then pitchAdd += 5
		elseif k == "Down" then pitchAdd -= 5
		elseif k == "T" then side += 4
		elseif k == "G" then side -= 4
		elseif k == "K" then sway = not sway
		elseif k == "F" then
			local admin = RS:WaitForChild("AdminRemote")
			for _, kind in { "training", "passive" } do task.spawn(function() note = "fighters " .. tostring((admin:InvokeServer("SpawnEntity", { kind = kind, count = 1 }) or {}).msg) end) end
		elseif k == "P" then
			task.spawn(function()
				re:FireServer("strikes", base)
				local times, last, rising, peak, most, t = {}, L.ExposureCompensation, false, 0, 0, os.clock()
				while os.clock() - t < 6.5 do
					Run.RenderStepped:Wait()
					local e = L.ExposureCompensation
					peak = math.max(peak, e)
					if e > last + 0.02 and not rising then table.insert(times, os.clock()) rising = true elseif e < last then rising = false end
					last = e
				end
				for i, from in times do
					local n = 0
					for j = i, #times do if times[j] - from < 1 then n += 1 end end
					most = math.max(most, n)
				end
				note = string.format("strikes: %d flashes, most in one second %d, brightest exposure %.2f", #times, most, peak)
			end)
		elseif k == "C" then
			task.spawn(function()
				local folder = workspace:FindFirstChild("ClientClouds")
				for step = 0, 40 do
					local clock = 17.3 - step * 0.06
					re:FireServer("clock", clock)
					task.wait(0.4)
					local d, eye = L:GetSunDirection(), workspace.CurrentCamera.CFrame.Position
					for _, card in if folder then folder:GetChildren() else {} do
						local label = card:FindFirstChildWhichIsA("ImageLabel", true)
						local cf = card.CFrame
						local into = d:Dot(cf.LookVector)
						if label and label.ImageTransparency < 0.6 and into < -1e-3 then
							local along = (cf.Position - eye):Dot(cf.LookVector) / into
							local off = cf:PointToObjectSpace(eye + d * along)
							if along > 0 and math.abs(off.X) < card.Size.X * 0.3 and math.abs(off.Y) < card.Size.Y * 0.2 then
								log = {}
								note = string.format("cloud on the sun at %.2f", clock)
								return
							end
						end
					end
				end
				note = "no cloud found on the sun"
			end)
		elseif k == "V" then lab.Visible = not lab.Visible
		elseif k == "O" then
			held = not held
			hud(not held)
			if not held then workspace.CurrentCamera.CameraType = Enum.CameraType.Custom end
		elseif k == "M" or k == "Comma" then
			lab.Text = "create " .. tostring(RS:WaitForChild("ProfileRemote"):InvokeServer("Create", 1, "Tester", "Human"))
		end
	end)
	pcall(function() Run:UnbindFromRenderStep("SkyShot") end)
	local frames, t0, worst = 0, os.clock(), 0
	Run:BindToRenderStep("SkyShot", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if held and base then
			hud(false) -- every frame: the HUD switches itself back on
			local aim = RS:GetAttribute("SkyShotAim") or "north"
			local yaw = YAW[aim]
			if not yaw then
				local d = L:GetSunDirection() -- at night Roblox's sun is the moon
				yaw = math.deg(math.atan2(-d.X, -d.Z))
			end
			local pitch = (RS:GetAttribute("SkyShotPitch") or 10) + pitchAdd
			local eye = base
			local d = L:GetSunDirection()
			if RS:GetAttribute("SkyShotTower") then eye = RS:GetAttribute("SkyShotPlace") - Vector3.new(0, 12, 0) - d * (if scene == 2 then 110 else 220) end
			local turn = CFrame.Angles(0, math.rad(yaw + yawAdd), 0)
			eye += turn.RightVector * (side + (if sway then 6 * math.sin(os.clock() * 0.8) else 0))
			local cam = workspace.CurrentCamera
			cam.CameraType = Enum.CameraType.Scriptable
			cam.FieldOfView = 70
			cam.CFrame = CFrame.new(eye) * turn * CFrame.Angles(math.rad(pitch), 0, 0)
		end
		frames += 1
		worst = math.max(worst, dt)
		local span = os.clock() - t0
		if span >= 5 then
			table.insert(log, string.format("%.1f/%.0f", frames / span, worst * 1000))
			if #log > 12 then table.remove(log, 1) end
			lab.Text = string.format("scene %s Q%s tex %.0f MB total %.0f MB clock %.1f | %s\n%s | fps/worst ms per 5 s: %s", tostring(RS:GetAttribute("SkyShotScene")),
				tostring(player:GetAttribute("Quality")), Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTexture), Stats:GetTotalMemoryUsageMb(),
				L.ClockTime, tostring(RS:GetAttribute("W_To")), note, table.concat(log, "  "))
			frames, t0, worst = 0, os.clock(), 0
		end
	end)
end
return true

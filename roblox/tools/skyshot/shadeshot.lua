-- Before and after photos of the shade (ElysiumTheme.Sky.Shade). Play, run this in the SERVER command bar, then in the CLIENT one, as skyshot8.lua.
-- Keys (client): N/B next/previous spot, Y/U/I day/dusk/night, K shade strength 0, 1, 1.6, J/H lowest/highest quality,
-- arrows turn 15 and tilt 5 degrees, T/G step 4 studs sideways, W/S 8 studs on or back, V label on or off, O camera free.
-- Wait 25 seconds after a new time of day: the sky changes behind a veil.
local Run = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local STRENGTHS = { 0, 1, 1.6 }
local HOURS = { Y = 11, U = 17.6, I = 22 }
-- eye and what it looks at, or a city: the camera then stands inside its gate, looking at the middle
local SPOTS = {
	{ "golden road wood", eye = Vector3.new(-2950, 252, 3168), at = Vector3.new(-3095, 250, 3121) },
	{ "elder oak", find = "ElderOak" },
	{ "Hearthholm", eye = Vector3.new(-3000, 216, 1935), at = Vector3.new(-2910, 225, 1917) },
	{ "Vessina", city = "Vessina Sangrata" },
	{ "Auramvale", city = "Auramvale" },
}

local function middleOf(folder: Instance): Vector3
	local sum, n = Vector3.zero, 0
	for _, part in folder:GetDescendants() do
		if part:IsA("BasePart") then sum += part.Position n += 1 end
	end
	return if n > 0 then sum / n else Vector3.zero
end

local function resolve(spot): (Vector3?, Vector3?)
	if spot.eye then return spot.eye, spot.at end
	local map = workspace:FindFirstChild("ElysiumMap")
	if not map then return nil end
	if spot.city then
		local city = map.CityShells:FindFirstChild(spot.city)
		local gate = city and city:FindFirstChild("CityGateEntry", true)
		if not gate then return nil end
		local middle = middleOf(city)
		local flat = Vector3.new(middle.X - gate.Position.X, 0, middle.Z - gate.Position.Z).Unit
		local eye = gate.Position + flat * 40 + Vector3.new(0, 4, 0)
		return eye, eye + flat * 100
	end
	for _, thing in map:GetDescendants() do
		if string.find(string.lower((string.gsub(thing.Name, "[%s_]", ""))), string.lower(spot.find), 1, true) and thing:IsA("PVInstance") then
			local foot = thing:GetPivot().Position
			local eye = foot + Vector3.new(26, 0, 26)
			local hit = workspace:Raycast(eye + Vector3.new(0, 60, 0), Vector3.new(0, -200, 0))
			return (if hit then hit.Position else eye) + Vector3.new(0, 5, 0), foot + Vector3.new(0, 14, 0)
		end
	end
	return nil
end

if Run:IsServer() then
	local WT = require(RS:WaitForChild("WorldTime"))
	local re = Instance.new("RemoteEvent")
	re.Name = "ShadeShotRE"
	re.Parent = RS
	re.OnServerEvent:Connect(function(who, what, value)
		if what == "hour" then
			WT.setScale(0.001)
			WT.setMoonPhase(4)
			WT.setClock(value)
			for name, v in { W_From = "Clear", W_To = "Clear", W_Start = workspace:GetServerTimeNow(), W_Len = 1 } do RS:SetAttribute(name, v) end
			return
		end
		local eye, at = resolve(SPOTS[value])
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if eye and root then
			pcall(function() who:RequestStreamAroundAsync(eye, 5) end)
			-- behind the camera, so the player is not in the picture
			local back = (eye - at :: Vector3) * Vector3.new(1, 0, 1)
			root.CFrame = CFrame.new(eye + back.Unit * 8)
		end
		re:FireClient(who, value, eye, at)
	end)
	print("ShadeShot ready: now the client side")
else
	local Lighting = game:GetService("Lighting")
	local UIS = game:GetService("UserInputService")
	local player = game:GetService("Players").LocalPlayer
	local re = RS:WaitForChild("ShadeShotRE")
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "ShadeShotInfo", 10000, false
	local label = Instance.new("TextLabel")
	label.Size, label.Position = UDim2.fromOffset(900, 24), UDim2.fromOffset(200, 4)
	label.TextSize, label.BackgroundTransparency = 18, 0.3
	label.Parent = gui
	gui.Parent = player.PlayerGui
	local spot, strength, hour, free = 0, 1, "Y", false
	local base: Vector3?, look: Vector3?
	local yaw, pitch, side, on = 0, 0, 0, 0
	local hidden: { [ScreenGui]: boolean } = {}
	re.OnClientEvent:Connect(function(_, eye, at)
		base, look = eye, at
		yaw, pitch, side, on = 0, 0, 0, 0
	end)
	local function go(step: number)
		spot = (spot + step - 1) % #SPOTS + 1
		re:FireServer("spot", spot)
	end
	local KEYS = {
		N = function() go(1) end, B = function() go(-1) end,
		K = function() strength = strength % #STRENGTHS + 1 Lighting:SetAttribute("ShadeStrength", STRENGTHS[strength]) end,
		J = function() player:SetAttribute("Quality", 0) end, H = function() player:SetAttribute("Quality", 3) end,
		Left = function() yaw += 15 end, Right = function() yaw -= 15 end, Up = function() pitch += 5 end, Down = function() pitch -= 5 end,
		T = function() side += 4 end, G = function() side -= 4 end, W = function() on += 8 end, S = function() on -= 8 end,
		V = function() label.Visible = not label.Visible end, O = function() free = not free end,
	}
	for key, h in HOURS do KEYS[key] = function() hour = key re:FireServer("hour", h) end end
	UIS.InputBegan:Connect(function(input) local act = KEYS[input.KeyCode.Name] if act then act() end end)
	local frames, since, fps, worst = 0, os.clock(), 0, 0
	Run:BindToRenderStep("ShadeShot", Enum.RenderPriority.Camera.Value + 1, function(dt)
		frames += 1
		worst = math.max(worst, dt)
		if os.clock() - since >= 5 then
			fps = frames / (os.clock() - since)
			label.Text = string.format("%s | %s %.1f | shade %.1f | %.1f fps, worst %.0f ms", if spot > 0 then SPOTS[spot][1] else "-", hour, HOURS[hour], STRENGTHS[strength], fps, worst * 1000)
				.. (if spot > 0 and not base then " | SPOT NOT FOUND" else "")
			frames, since, worst = 0, os.clock(), 0
		end
		local camera = workspace.CurrentCamera
		if free or not base or not look then
			for g in hidden do g.Enabled = true end
			table.clear(hidden)
			if camera.CameraType == Enum.CameraType.Scriptable then camera.CameraType = Enum.CameraType.Custom end
			return
		end
		for _, g in player.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and g ~= gui and g.Name ~= "SkyBodies" then g.Enabled = false hidden[g] = true end
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 70
		local frame = CFrame.lookAt(base, look)
		frame = CFrame.new(frame.Position) * CFrame.Angles(0, math.rad(yaw), 0) * frame.Rotation * CFrame.Angles(math.rad(pitch), 0, 0)
		camera.CFrame = frame + frame.RightVector * side + frame.LookVector * Vector3.new(1, 0, 1) * on
	end)
	Lighting:SetAttribute("ShadeStrength", STRENGTHS[strength])
	re:FireServer("hour", HOURS[hour])
	go(1)
end
return true

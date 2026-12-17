local RS, RepS = game:GetService("RunService"), game:GetService("ReplicatedStorage")
local function note(txt)
	local g = plr.PlayerGui:FindFirstChild("SkyNote") or Instance.new("ScreenGui")
	g.Name = "SkyNote"; g.ResetOnSpawn = false; g.DisplayOrder = 1000; g.Enabled = true; g.Parent = plr.PlayerGui
	local lb = g:FindFirstChild("L") or Instance.new("TextLabel")
	lb.Name = "L"; lb.AnchorPoint = Vector2.new(0, 1); lb.Size = UDim2.fromOffset(900, 110); lb.Position = UDim2.new(0, 10, 1, -10)
	lb.BackgroundColor3 = Color3.new(0, 0, 0); lb.BackgroundTransparency = 0.2; lb.TextColor3 = Color3.new(1, 1, 1)
	lb.TextSize = 13; lb.Font = Enum.Font.Code; lb.TextWrapped = true
	lb.TextXAlignment = Enum.TextXAlignment.Left; lb.TextYAlignment = Enum.TextYAlignment.Top; lb.Parent = g
	lb.Text = txt
	print(txt)
end
-- freeze the world clock at game hour h of cycle `cycle` (cycle 0 = first night of spring: a meteor shower)
local function setClock(h, cycle)
	local WT = require(RepS:WaitForChild("WorldTime"))
	local scale = 1e-4
	local e = (cycle or 0) * WT.CycleSeconds + WT.posFromClock(h)
	RepS:SetAttribute("WT_Scale", scale)
	RepS:SetAttribute("WT_Epoch", workspace:GetServerTimeNow() - e / scale)
end
local char = plr.Character
local hum, hrp = char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
local cam = workspace.CurrentCamera
local params = RaycastParams.new() params.FilterType = Enum.RaycastFilterType.Exclude params.IgnoreWater = true
local function refreshFilter()
	local list = { char }
	for _, n in ipairs({ "ClientGrass", "ClientWeather", "ClientMist" }) do local f = workspace:FindFirstChild(n) if f then table.insert(list, f) end end
	params.FilterDescendantsInstances = list
end
refreshFilter()
-- the same test SkySystem uses: see-through parts (>= 0.6) are crossed
local function blocked(origin, dir)
	local reach = 16000
	for _ = 1, 3 do
		local hit = workspace:Raycast(origin, dir * reach, params)
		if not hit then return false end
		local p = hit.Instance
		if 1 - (1 - p.Transparency) * (1 - p.LocalTransparencyModifier) < 0.6 then return true end
		reach -= hit.Distance + 0.05
		if reach <= 0 then return false end
		origin += dir * (hit.Distance + 0.05)
	end
	return true
end
local function groundY(p)
	local h = workspace:Raycast(Vector3.new(p.X, p.Y + 400, p.Z), Vector3.new(0, -900, 0), params)
	return h and h.Position.Y
end
local function frames(secs, mover)
	local dts, t0 = {}, os.clock()
	local c = RS.RenderStepped:Connect(function(dt) table.insert(dts, dt) if mover then mover(dt) end end)
	while os.clock() - t0 < secs do task.wait() end
	c:Disconnect()
	table.sort(dts)
	local sum = 0 for _, d in ipairs(dts) do sum += d end
	return string.format("%.1f fps, p99 %.1f ms, max %.1f ms", #dts / sum, dts[math.max(1, math.floor(#dts * 0.99))] * 1000, dts[#dts] * 1000)
end

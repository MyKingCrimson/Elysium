-- Grass biomes Play tour (client command bar via the loader). Buttons: spots, Ride, Measure, Photo.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local lp = Players.LocalPlayer
local pg = lp:WaitForChild("PlayerGui")
lp:SetAttribute("Quality", 3)

local okB, Biomes = pcall(require, RS:WaitForChild("GrassBiomes"))
if okB and Biomes.start then pcall(Biomes.start) end

local SPOTS = {
	{ "Causse>Meadow", -3700, 1651, 1, 0 },
	{ "Causse core", -6213, 1651, 1, 0 },
	{ "Arrendell lush", 1534, 6458, 0, 1 },
	{ "Lush>Meadow", 1534 + 1900, 6458, 1, 0 },
	{ "Heath", 4090, -3450, 1, 0 },
	{ "Heath>Meadow", 4090, -3450 + 1900, 0, 1 },
	{ "Ash edge", 6560 - 3200, 9760, 1, 0 },
	{ "Marsh", 11954, 8022, 1, 0 },
	{ "Coast", -12480, -6400, 1, 0 },
	{ "Amaria lush", -11993, 10174, 1, 0 },
}
-- a forest spot and a river spot found at run time
do
	local map = workspace:FindFirstChild("ElysiumMap")
	local fp = map and (map:FindFirstChild("ForestPilot") or map:FindFirstChild("Forest"))
	if fp then
		local kids = fp:GetChildren()
		local p
		for k = math.floor(#kids / 2), #kids do
			local c = kids[k]
			local part = c and (c:IsA("BasePart") and c or c:FindFirstChildWhichIsA("BasePart", true))
			if part then p = part.Position break end
		end
		if p then table.insert(SPOTS, { "Forest", p.X + 6, p.Z + 6, 1, 0 }) end
	end
	local okF, field = pcall(require, RS:FindFirstChild("GrassField"))
	if okF and type(field) == "table" and field.Rivers then
		local r = field.Rivers[5] or field.Rivers[1]
		local k = math.floor(#r.pts / 4) * 2 + 1
		local x, z = r.pts[k], r.pts[k + 1]
		if x and z then table.insert(SPOTS, { "River bank", x + r.hw + 12, z, 0, 1 }) end
	end
end

local gui = pg:FindFirstChild("GrassTour") or Instance.new("ScreenGui")
gui.Name = "GrassTour" gui.ResetOnSpawn = false gui.DisplayOrder = 99 gui.Parent = pg
gui:ClearAllChildren()
local label = Instance.new("TextLabel")
label.Size = UDim2.fromOffset(430, 260) label.Position = UDim2.new(1, -440, 0, 70)
label.BackgroundColor3 = Color3.new(0, 0, 0) label.BackgroundTransparency = 0.2
label.TextColor3 = Color3.new(1, 1, 1) label.Font = Enum.Font.Code label.TextSize = 13
label.TextXAlignment = Enum.TextXAlignment.Left label.TextYAlignment = Enum.TextYAlignment.Top
label.TextWrapped = true label.Text = "grass tour ready" label.Parent = gui
local bar = Instance.new("Frame")
bar.Size = UDim2.fromOffset(430, 120) bar.Position = UDim2.new(1, -440, 0, 335) bar.BackgroundTransparency = 1 bar.Parent = gui
local grid = Instance.new("UIGridLayout") grid.CellSize = UDim2.fromOffset(104, 26) grid.CellPadding = UDim2.fromOffset(3, 3) grid.Parent = bar

local function say(t) label.Text = t print("[GrassTour] " .. t) end

local hidden = {}
local function setUI(on)
	if not on then
		for _, g in pg:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled then table.insert(hidden, g) g.Enabled = false end
		end
	else
		for _, g in hidden do g.Enabled = true end
		table.clear(hidden)
	end
end

local cam = workspace.CurrentCamera
local camCF
Run:BindToRenderStep("GrassTourCam", Enum.RenderPriority.Camera.Value + 1, function()
	UIS.MouseBehavior = Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = true
	if camCF then cam.CameraType = Enum.CameraType.Scriptable cam.CFrame = camCF end
end)

local function root() local c = lp.Character return c and c:FindFirstChild("HumanoidRootPart") end
local rp = RaycastParams.new() rp.FilterType = Enum.RaycastFilterType.Exclude rp.RespectCanCollide = true
local function groundY(x, z)
	rp.FilterDescendantsInstances = { lp.Character }
	local hit = workspace:Raycast(Vector3.new(x, 3000, z), Vector3.new(0, -6000, 0), rp)
	return hit and hit.Position.Y
end

local function mixText(x, y, z)
	if not okB then return "GrassBiomes not loaded" end
	local m = Biomes.sample(x, y, z, "Grass")
	local parts = {}
	for i, name in Biomes.ORDER do
		local w = m.w[i]
		if w and w > 0.04 then table.insert(parts, { name, w }) end
	end
	table.sort(parts, function(a, b) return a[2] > b[2] end)
	local s = {}
	for _, p in parts do table.insert(s, string.format("%s %d%%", p[1], p[2] * 100 + 0.5)) end
	return table.concat(s, ", ") .. string.format("  dens %.2f h %.2f", m.density, m.height)
end

local function grassAttrs()
	local cg = workspace:FindFirstChild("ClientGrass")
	if not cg then return "no ClientGrass" end
	return string.format("Q%s sprigs %s patches %s wait %s step %.2f carpet %.2f move %.2f plan %.2f", tostring(cg:GetAttribute("Quality")), tostring(cg:GetAttribute("Blades")),
		tostring(cg:GetAttribute("CarpetPatches")), tostring(cg:GetAttribute("CarpetWaiting")), tonumber(cg:GetAttribute("StepMs")) or -1, tonumber(cg:GetAttribute("CarpetMs")) or 0,
		tonumber(cg:GetAttribute("MoveMs")) or 0, tonumber(cg:GetAttribute("PlanMs")) or 0)
end

local function measure(seconds)
	local dts, t0 = {}, os.clock()
	local con = Run.RenderStepped:Connect(function(dt) table.insert(dts, dt) end)
	local stepMax = 0
	while os.clock() - t0 < seconds do
		task.wait(0.25)
		local cg = workspace:FindFirstChild("ClientGrass")
		stepMax = math.max(stepMax, cg and tonumber(cg:GetAttribute("StepMs")) or 0)
	end
	con:Disconnect()
	local sum = 0 for _, d in dts do sum += d end
	table.sort(dts)
	local p99 = dts[math.max(1, math.ceil(#dts * 0.99))] or 0
	return string.format("fps %.1f p99 %.1fms max %.1fms stepMax %.2fms", #dts / math.max(sum, 1e-3), p99 * 1000, (dts[#dts] or 0) * 1000, stepMax)
end

local cur = 1
local function goSpot(i)
	local s = SPOTS[i]
	local x, z = s[2], s[3]
	pcall(function() lp:RequestStreamAroundAsync(Vector3.new(x, 200, z), 5) end)
	-- snap to the nearest grassy map facet whose top ray hits the facet itself (not a roof, city or water)
	local map = workspace:FindFirstChild("ElysiumMap")
	local best, bd = nil, math.huge
	for _, fname in { "Ground", "Terrain" } do
		local f = map and map:FindFirstChild(fname)
		if f then
			for _, p in f:GetDescendants() do
				if p:IsA("BasePart") and p:GetAttribute("Ground") == "Grass" then
					local d = (p.Position.X - x) ^ 2 + (p.Position.Z - z) ^ 2
					if d < bd then
						rp.FilterDescendantsInstances = { lp.Character }
						local hit = workspace:Raycast(Vector3.new(p.Position.X, 3000, p.Position.Z), Vector3.new(0, -6000, 0), rp)
						if hit and hit.Instance == p then best, bd = p, d end
					end
				end
			end
		end
	end
	if best then x, z = best.Position.X, best.Position.Z end
	local r = root()
	if not r then say("no character") return end
	r.Anchored = true
	local y = groundY(x, z)
	for _ = 1, 20 do if y then break end task.wait(0.5) y = groundY(x, z) end
	if not y then say(s[1] .. ": no ground") return end
	local dir = Vector3.new(s[4], 0, s[5])
	r.CFrame = CFrame.lookAt(Vector3.new(x, y + 3, z), Vector3.new(x, y + 3, z) + dir)
	local eye = Vector3.new(x, y + 7, z) - dir * 12
	camCF = CFrame.lookAt(eye, Vector3.new(x, y + 1, z) + dir * 40)
	say(string.format("%d %s (%d, %d, %d)\n%s\nwaiting for grass...", i, s[1], x, y, z, mixText(x, y, z)))
	task.wait(5)
	say(string.format("%d %s (%d, %d, %d)\n%s\n%s\n%s", i, s[1], x, y, z, mixText(x, y, z), grassAttrs(), measure(3)))
end

local function ride(seconds, speed)
	local r = root()
	if not r then return end
	r.Anchored = true
	local dir = r.CFrame.LookVector * Vector3.new(1, 0, 1)
	dir = dir.Magnitude > 0 and dir.Unit or Vector3.xAxis
	local pos = r.Position
	local dts, t0, stepMax = {}, os.clock(), 0
	local con = Run.Heartbeat:Connect(function(dt)
		table.insert(dts, dt)
		pos += dir * speed * dt
		local y = groundY(pos.X, pos.Z) or pos.Y - 3
		pos = Vector3.new(pos.X, y + 3, pos.Z)
		r.CFrame = CFrame.lookAt(pos, pos + dir)
		camCF = CFrame.lookAt(pos - dir * 14 + Vector3.new(0, 6, 0), pos + dir * 30)
		local cg = workspace:FindFirstChild("ClientGrass")
		stepMax = math.max(stepMax, cg and tonumber(cg:GetAttribute("StepMs")) or 0)
	end)
	while os.clock() - t0 < seconds do task.wait(0.5) end
	con:Disconnect()
	local sum = 0 for _, d in dts do sum += d end
	table.sort(dts)
	local p99 = dts[math.max(1, math.ceil(#dts * 0.99))] or 0
	say(string.format("ride %ds @%d studs/s\nfps %.1f p99 %.1fms max %.1fms stepMax %.2fms\nend mix: %s", seconds, speed,
		#dts / math.max(sum, 1e-3), p99 * 1000, (dts[#dts] or 0) * 1000, stepMax, mixText(pos.X, pos.Y, pos.Z)))
end

local function button(text, fn)
	local b = Instance.new("TextButton")
	b.Text = text b.Font = Enum.Font.Code b.TextSize = 13 b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = Color3.fromRGB(40, 40, 40) b.Parent = bar
	b.MouseButton1Click:Connect(function() task.spawn(fn) end)
end
button("Next spot", function() goSpot(cur) cur = cur % #SPOTS + 1 end)
button("Same again", function() goSpot((cur - 2) % #SPOTS + 1) end)
button("Measure 4s", function() say(grassAttrs() .. "\n" .. measure(4)) end)
button("Ride 12s", function() ride(12, 70) end)
button("Photo 8s", function() setUI(false) task.wait(8) setUI(true) end)
button("Turn 90", function()
	local r = root() if not r then return end
	r.CFrame = r.CFrame * CFrame.Angles(0, math.rad(90), 0)
	local p, d = r.Position, r.CFrame.LookVector
	camCF = CFrame.lookAt(p - d * 12 + Vector3.new(0, 4, 0), p - Vector3.new(0, 2, 0) + d * 40)
end)
button("Low cam", function()
	local r = root() if not r then return end
	local p, d = r.Position, r.CFrame.LookVector
	camCF = CFrame.lookAt(p - d * 6 + Vector3.new(0, -1, 0), p - Vector3.new(0, 2.5, 0) + d * 25)
end)
button("High cam", function()
	local r = root() if not r then return end
	local p, d = r.Position, r.CFrame.LookVector
	camCF = CFrame.lookAt(p - d * 40 + Vector3.new(0, 40, 0), p + d * 80)
end)
button("Forest", function()
	for i, sp in SPOTS do if sp[1] == "Forest" then goSpot(i) cur = i % #SPOTS + 1 end end
end)
button("River", function()
	for i, sp in SPOTS do if sp[1] == "River bank" then goSpot(i) cur = i % #SPOTS + 1 end end
end)
button("Index", function()
	local ok, st = pcall(Biomes.indexStats)
	local r = root()
	local p = r and r.Position or Vector3.zero
	local t = {}
	if ok and type(st) == "table" then for k, v in st do table.insert(t, k .. "=" .. tostring(v)) end end
	say(table.concat(t, " ") .. string.format("\nforestAt here %.2f\n%s", Biomes.forestAt(p.X, p.Z), mixText(p.X, p.Y, p.Z)))
end)
button("Fwd 80", function()
	local r = root() if not r then return end
	local d = r.CFrame.LookVector * Vector3.new(1, 0, 1)
	local p = r.Position + d.Unit * 80
	local y = groundY(p.X, p.Z) or p.Y
	r.CFrame = CFrame.lookAt(Vector3.new(p.X, y + 3, p.Z), Vector3.new(p.X, y + 3, p.Z) + d)
	camCF = CFrame.lookAt(Vector3.new(p.X, y + 7, p.Z) - d.Unit * 12, Vector3.new(p.X, y + 1, p.Z) + d.Unit * 40)
	task.wait(4)
	say(string.format("fwd (%d, %d)\nforestAt %.2f\n%s\n%s", p.X, p.Z, Biomes.forestAt(p.X, p.Z), mixText(p.X, y, p.Z), grassAttrs()))
end)
local rideText = ""
local function bench(q)
	lp:SetAttribute("Quality", q)
	local out = { "BENCH quality " .. q }
	for _, i in { 1, 3 } do
		goSpot(i)
		task.wait(5)
		table.insert(out, SPOTS[i][1] .. " stand: " .. measure(5) .. "\n  " .. grassAttrs())
		ride(12, 70)
		rideText = string.match(label.Text, "\n([^\n]*)") or label.Text
		table.insert(out, "  ride: " .. rideText .. "\n  " .. grassAttrs())
	end
	say(table.concat(out, "\n"))
end
button("Bench Q3", function() bench(3) end)
button("Bench Q0", function() bench(0) end)
button("Q3", function() lp:SetAttribute("Quality", 3) end)
button("Q0", function() lp:SetAttribute("Quality", 0) end)
local roadAt = 0
button("Road", function()
	-- spots on the golden road, listed by srv_roads.lua (run on the server first)
	local r = root() if not r then return end
	local list = string.split(workspace:GetAttribute("GoldRoad") or "", ";")
	if #list < 2 then say("run srv_roads.lua on the server first") return end
	roadAt = roadAt % #list + 1
	local v = string.split(list[roadAt], ",")
	local p = Vector3.new(tonumber(v[1]), tonumber(v[2]), tonumber(v[3]))
	r.Anchored = true
	r.CFrame = CFrame.new(p + Vector3.new(0, 4, 0))
	pcall(function() lp:RequestStreamAroundAsync(p, 8) end)
	camCF = CFrame.lookAt(p + Vector3.new(30, 22, 30), p)
	task.wait(9)
	say(string.format("road %d/%d (%d, %d, %d)\n%s\n", roadAt, #list, p.X, p.Y, p.Z, tostring(workspace:GetAttribute("GoldRoadInfo"))) .. grassAttrs())
end)
button("AB High/Low", function()
	-- the same spot and ride, High and Lowest in turn: a dip that hits both is the PC, not the grass
	goSpot(1)
	local out = { "AB stand / ride" }
	for k = 1, 3 do
		for _, q in { 3, 0 } do
			lp:SetAttribute("Quality", q)
			goSpot(1)
			local st = string.match(measure(3), "fps ([%d%.]+)")
			ride(5, 70)
			table.insert(out, string.format("%d Q%d  %s / %s", k, q, st, string.match(label.Text, "fps ([^\n]*)") or "?"))
		end
	end
	lp:SetAttribute("Quality", 3)
	say(table.concat(out, "\n"))
end)
button("Release", function()
	camCF = nil cam.CameraType = Enum.CameraType.Custom
	local r = root() if r then r.Anchored = false end
	Run:UnbindFromRenderStep("GrassTourCam") gui.Parent = nil
end)
say("grass tour ready: " .. #SPOTS .. " spots, quality 3\n" .. grassAttrs())
return true -- the loader requires this file

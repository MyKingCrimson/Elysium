-- Flicker recorder, part 4: what each layer costs. Play, CLIENT, after part 1; not together with part 2. Answers at once, works on for about 6 minutes; read with the last lines below (MODE "read").
-- It stands at a few places, turns the camera slowly, and takes one layer away for two seconds at a time, each time beside two seconds with everything. Everything comes back. Nothing is saved.
local MODE = "start" -- "read": the table, or where it is now
local TURN, LONG, SETTLE = 24, 2, 7 -- degrees a second; seconds a look; seconds after a jump
local PLACES = {
	{ "Vessina's meadow", -6213, nil, 800, 150 }, { "Golden Wood", -3136, 249, 3148, 219 }, { "War Road, Lumengard", -2634, nil, 4150, 180 },
	{ "Vessina's harbour", -6180, 100, 1640, 120 }, { "Sea off Hearthholm", -6700, "sea", 5900, 180 },
}
local Players, RS, Run, Lighting, Stats = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("Lighting"), game:GetService("Stats")
if MODE == "read" then
	local box = RS:FindFirstChild("CostTable")
	if RS:GetAttribute("CostState") ~= "done" or not box then return "still at " .. tostring(RS:GetAttribute("CostState")) end
	return (box :: StringValue).Value
end
if RS:GetAttribute("CostState") and RS:GetAttribute("CostState") ~= "done" then return "already running" end
if RS:GetAttribute("FlickerState") == "running" then return "part 2 is still running" end
local jump = RS:FindFirstChild("FlickerJump") :: RemoteFunction?
if not jump then return "part 1 has not run on the server" end
RS:SetAttribute("CostState", "start")
local player = Players.LocalPlayer

type Undo = () -> ()
local function folder(name: string): () -> Undo?
	return function()
		local f = workspace:FindFirstChild(name)
		if not f then return nil end
		f.Parent = nil
		return function() f.Parent = workspace end
	end
end
local function set(thing: any, what: string, to: any): Undo
	local was = thing[what]
	thing[what] = to
	return function() thing[what] = was end
end
local function all(list: { Undo }): Undo
	return function() for _, u in list do u() end end
end
local LAYERS: { { any } } = {
	{ "grass", folder("ClientGrass") }, { "far trees", folder("ForestFarLocal") }, { "painted land", folder("ClientMeadowGround") }, { "sea", folder("ClientSea") },
	{ "clouds", folder("ClientClouds") }, { "mist sheets", folder("ClientMistSheets") },
	{ "shadows", function() return set(Lighting, "GlobalShadows", false) end },
	{ "sky script writing light and clock every frame", function()
		local was = Lighting:GetAttribute("SkyOverride")
		Lighting:SetAttribute("SkyOverride", true)
		return function() Lighting:SetAttribute("SkyOverride", was) end
	end },
	{ "screen effects (bloom, colour, rays, blur)", function()
		local list = {}
		for _, from in { Lighting, workspace.CurrentCamera } :: { Instance } do
			for _, e in from:GetChildren() do if e:IsA("PostEffect") and e.Enabled then table.insert(list, set(e, "Enabled", false)) end end
		end
		return all(list)
	end },
	{ "everything on the screen (gauges, sun pictures)", function()
		local list = {}
		for _, g in player.PlayerGui:GetChildren() do if g:IsA("ScreenGui") and g.Enabled then table.insert(list, set(g, "Enabled", false)) end end
		return all(list)
	end },
}
local COUNTS = { "HeartbeatTimeMs", "RenderCPUFrameTime", "RenderGPUFrameTime", "SceneDrawcallCount", "SceneTriangleCount", "ShadowsDrawcallCount", "ShadowsTriangleCount" }
local out = { "place | layer away | ms a frame with everything | without it | saved | engine's counts, with and without" }
local head, turn = CFrame.identity, 0
local function look(seconds: number): (number, { [string]: number })
	local cam = workspace.CurrentCamera
	local counts: { [string]: number } = {}
	local n, t = 0, 0
	local function turned(dt: number)
		turn += math.rad(TURN) * dt
		cam.CFrame = head * CFrame.Angles(0, turn, 0) * CFrame.Angles(-0.1, 0, 0) * CFrame.new(0, 0, 13)
	end
	for _ = 1, 8 do turned(Run.RenderStepped:Wait()) end -- the change itself is not counted
	while t < seconds do
		local dt = Run.RenderStepped:Wait()
		turned(dt)
		n += 1
		t += dt
		for _, name in COUNTS do
			local ok, v = pcall(function() return (Stats :: any)[name] end)
			if ok and type(v) == "number" then counts[name] = (counts[name] or 0) + v end
		end
	end
	for name, v in counts do counts[name] = v / n end
	return 1000 * t / n, counts
end

task.spawn(function()
	local cam = workspace.CurrentCamera
	local wasType = cam.CameraType
	for _, p in PLACES :: { any } do
		RS:SetAttribute("CostState", p[1])
		local ok, at = pcall(function() return (jump :: RemoteFunction):InvokeServer(p[2], if p[3] == "sea" then 7 else p[3], p[4], p[3] == "sea") end)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not ok or not at or not root then table.insert(out, "no jump to " .. p[1]) continue end
		cam.CameraType = Enum.CameraType.Scriptable
		head, turn = CFrame.new(at + Vector3.new(0, 6, 0)) * CFrame.Angles(0, math.rad(p[5]), 0), 0
		local hold = Run.Heartbeat:Connect(function()
			root.CFrame, root.AssemblyLinearVelocity = CFrame.new(at), Vector3.zero
		end)
		look(SETTLE)
		for _, layer in LAYERS do
			local from = turn -- the same turn of the camera for all three looks
			local a, ca = look(LONG)
			turn = from
			local fine, undo = pcall(layer[2])
			if not fine or not undo then table.insert(out, p[1] .. " | " .. layer[1] .. " | not here") continue end
			local without, cw = look(LONG)
			undo()
			turn = from
			local b = look(LONG)
			local with = (a + b) / 2
			local counts = {}
			for _, name in COUNTS do if ca[name] and cw[name] then table.insert(counts, string.format("%s %.4g to %.4g", name, ca[name], cw[name])) end end
			table.insert(out, string.format("%s | %s | %.1f (%.1f and %.1f) | %.1f | %.1f | %s", p[1], layer[1], with, a, b, without, with - without, table.concat(counts, ", ")))
		end
		hold:Disconnect()
	end
	cam.CameraType = wasType
	local box = RS:FindFirstChild("CostTable") or Instance.new("StringValue")
	box.Name = "CostTable";
	(box :: StringValue).Value = table.concat(out, "\n")
	box.Parent = RS
	RS:SetAttribute("CostState", "done")
end)
return "started; set MODE to read in about 6 minutes"

-- Measures how evenly a run is shown (client, in Play). Run it, then hold W and Shift with real keys for 34 s, standing first.
-- It switches Lighting.TC_Steady between 0 (bare engine) and 1 every four seconds of the same run, so both meet the same field
-- and the same clock. Read the answer on the client: game.ReplicatedStorage:GetAttribute("RunNumbers").
-- Everything is read after all camera steps, when the picture is final. Heartbeat or an earlier render step would pair the new
-- root with the old correction and show jumps that nobody sees. The way per PICTURE counts: pictures reach the screen evenly.
local RunService, Lighting, RS = game:GetService("RunService"), game:GetService("Lighting"), game:GetService("ReplicatedStorage")
local char = game:GetService("Players").LocalPlayer.Character
local root, low, chest = char.HumanoidRootPart, char.LowerTorso, char.UpperTorso
local joint = low:FindFirstChild("Root")
local old = Lighting:GetAttribute("TC_Steady")
RS:SetAttribute("RunNumbers", "running")
-- the hips' place without the pose of the run
local function plain()
	local c1 = if joint:IsA("Motor6D") then joint.C1 else joint.Attachment1.CFrame
	return (low.CFrame * c1 * joint.Transform:Inverse()).Position
end
local NAMES = { "camera", "body", "chest with run cycle", "root part (raw)" }
local function fresh() return { n = 0, wobble = 0, jump = { 0, 0, 0, 0 }, second = { 0, 0, 0, 0 } } end
local sum = { [0] = fresh(), [1] = fresh() }
local clock, last, way, late, mode, skip, seen, most = 0, nil, nil, 0, 0, 0, nil, 0
Lighting:SetAttribute("TC_Steady", 0)
RunService:BindToRenderStep("RunNumbers", Enum.RenderPriority.Last.Value + 50, function(dt)
	clock += dt
	local cam = workspace.CurrentCamera
	local at = { cam.CFrame.Position, plain(), chest.Position, root.Position }
	local figure = at[2] - at[1]
	if last then
		local now = {}
		for i = 1, 4 do now[i] = (at[i] - last[i]).Magnitude end
		local fast = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 10
		skip = if fast then math.max(0, skip - 1) else 20
		if way and skip == 0 and late > 0 then
			local s = sum[mode]
			s.n += 1
			for i = 1, 4 do
				if math.abs(now[i] / math.max(way[i], 1e-3) - 1) > 0.25 then s.jump[i] += 1 end
				if math.abs(now[i] / dt / math.max(way[i] / late, 1e-3) - 1) > 0.25 then s.second[i] += 1 end
			end
			s.wobble += (figure - seen).Magnitude
		end
		way = now
	end
	last, late, seen, most = at, dt, figure, math.max(most, dt)
	local want = math.floor(clock / 4) % 2
	if want ~= mode then
		mode, skip = want, 20
		Lighting:SetAttribute("TC_Steady", want)
	end
	if clock > 34 then
		RunService:UnbindFromRenderStep("RunNumbers")
		Lighting:SetAttribute("TC_Steady", old)
		local out = { string.format("joint %s, body moved by %s, worst picture %.0f ms", joint.ClassName, tostring(char:GetAttribute("SteadyBy")), most * 1000) }
		for m = 0, 1 do
			local s = sum[m]
			table.insert(out, string.format("%s, %d pictures, the figure shifts %.3f studs a picture against the view", if m == 0 then "BARE" else "STEADY", s.n, s.wobble / math.max(s.n, 1)))
			for i, name in NAMES do table.insert(out, string.format("   %s: %d jumps over 25%% by way per picture, %d by speed per second", name, s.jump[i], s.second[i])) end
		end
		RS:SetAttribute("RunNumbers", table.concat(out, "\n"))
	end
end)
return "measuring for 34 s"

-- Purpose: does fog cost frames, and which piece of it? Same view, clear and fog twice in turn, then the fog with one piece at a time put away.
-- Run in Play on the CLIENT (execute_luau, client) where the player stands. Nothing is saved or kept: everything is put back at the end.
-- About 3 minutes a spot. Read the answer with:  return _G.FogCheck   (a table of lines; the last line says DONE).
-- Render times are read beside the frame rate, because 60 fps is a ceiling that hides what a frame costs.
local RS, Run, Stats = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("Stats")
local SETTLE, READ, SHORT = 20, 8, 6 -- seconds: the mist lives 14, so a change of weather needs 20 to show whole
local out = {}
_G.FogCheck = out
local KEYS = { "W_From", "W_To", "W_Start", "W_Len" }
local PIECES = { "ClientMist", "ClientMistSheets", "ClientClouds", "ClientHorizon", "ClientGrass", "ClientMeadowGround" }

local function weather(name) -- on this client alone
	RS:SetAttribute("W_From", name)
	RS:SetAttribute("W_To", name)
	RS:SetAttribute("W_Start", workspace:GetServerTimeNow() - 10)
	RS:SetAttribute("W_Len", 1)
end
local function read(name)
	local n, worst, cpu, gpu, t0 = 0, 0, 0, 0, os.clock()
	while os.clock() - t0 < READ do
		local dt = Run.RenderStepped:Wait()
		n += 1
		worst = math.max(worst, dt)
		cpu += Stats.RenderCPUFrameTime
		gpu += Stats.RenderGPUFrameTime
	end
	local line = { name = name, fps = n / (os.clock() - t0), worst = worst * 1000, cpu = cpu / n, gpu = gpu / n,
		calls = Stats.SceneDrawcallCount, tris = Stats.SceneTriangleCount, shadow = Stats.ShadowsTriangleCount, heart = Stats.HeartbeatTime * 1000 }
	table.insert(out, string.format("%-26s %5.1f fps  worst %5.1f ms  cpu %.3f  gpu %.3f  calls %d  tris %d  shadow %d  heartbeat %.2f ms",
		name, line.fps, line.worst, line.cpu, line.gpu, line.calls, line.tris, line.shadow, line.heart))
	return line
end

task.spawn(function()
	local was = {}
	for _, k in KEYS do was[k] = RS:GetAttribute(k) end
	local cam = workspace.CurrentCamera
	local kind, frame = cam.CameraType, cam.CFrame
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = frame
	local away = {} -- what is put away at the moment: always brought back, also after an error
	local ok, err = pcall(function()
		table.insert(out, string.format("at %d, %d, %d looking %.2f, %.2f", frame.X, frame.Y, frame.Z, frame.LookVector.X, frame.LookVector.Z))
		local sums = { Clear = 0, Fog = 0 }
		for turn = 1, 2 do
			for _, name in { "Clear", "Fog" } do
				weather(name)
				task.wait(SETTLE)
				sums[name] += read(name .. " " .. turn).gpu / 2
			end
		end
		table.insert(out, string.format("fog costs the graphics card %+.3f (same unit as gpu above)", sums.Fog - sums.Clear))
		for _, name in PIECES do
			local f = workspace:FindFirstChild(name)
			if f then
				away[f] = true
				f.Parent = nil
				task.wait(SHORT)
				read("Fog without " .. name)
				f.Parent = workspace
				away[f] = nil
				task.wait(SHORT)
			else
				table.insert(out, "no " .. name)
			end
		end
	end)
	for f in away do f.Parent = workspace end
	for _, k in KEYS do RS:SetAttribute(k, was[k]) end
	cam.CameraType = kind
	table.insert(out, if ok then "DONE" else "STOPPED: " .. tostring(err))
end)
return "running, about 3 minutes; then: return _G.FogCheck"

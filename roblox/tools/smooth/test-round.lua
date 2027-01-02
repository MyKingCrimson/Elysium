-- Elysium test round: loads _G.T with what TEST-ROUND.md calls. Run in Play, datamodel Client, after the title menu is closed.
-- Nothing is saved; it only reads, and calls the F2 menu's own remote.
local Run, Stats, RS = game:GetService("RunService"), game:GetService("Stats"), game:GetService("ReplicatedStorage")
local Log = game:GetService("LogService")
local player = game:GetService("Players").LocalPlayer
local LONG = 0.035 -- seconds: a frame a player sees as a hitch at 60 fps
local T = { lines = {} }
if _G.T and _G.T.stop then _G.T.stop() end
_G.T = T

function T.admin(...) -- the menu answers "Slow down." within 0.15 s
	task.wait(0.2)
	local r = RS:WaitForChild("AdminRemote"):InvokeServer(...)
	return type(r) == "table" and tostring(r.ok) .. " " .. tostring(r.msg) or tostring(r)
end

local link, rec = nil, nil
function T.start(name: string)
	if link then link:Disconnect() end
	rec = { name = name, n = 0, worst = 0, at = 0, long = 0, gpu = 0, cpu = 0, t0 = os.clock() }
	link = Run.RenderStepped:Connect(function(dt)
		rec.n += 1
		rec.gpu += Stats.RenderGPUFrameTime
		rec.cpu += Stats.RenderCPUFrameTime
		if dt > LONG then rec.long += 1 end
		if dt > rec.worst then rec.worst, rec.at = dt, os.clock() - rec.t0 end
	end)
end
function T.stop(): string
	if not link then return "nothing running" end
	link:Disconnect()
	link = nil
	local s = os.clock() - rec.t0
	local line = ("%-22s %5.1f fps, worst %3.0f ms at %.1f s, %d long frames in %.0f s, cpu %.3f gpu %.3f, %d draw calls, %d objects"):format(
		rec.name, rec.n / s, rec.worst * 1000, rec.at, rec.long, s, rec.cpu / rec.n, rec.gpu / rec.n, Stats.SceneDrawcallCount, Stats.InstanceCount)
	table.insert(T.lines, line)
	return line
end
function T.stand(name: string, seconds: number): string
	T.start(name)
	task.wait(seconds)
	return T.stop()
end
-- once round on the spot: what comes into view must not hitch
function T.look(name: string, seconds: number): string
	local cam = workspace.CurrentCamera
	local kind, from = cam.CameraType, cam.CFrame
	cam.CameraType = Enum.CameraType.Scriptable
	T.start(name)
	local t0 = os.clock()
	while os.clock() - t0 < seconds do
		cam.CFrame = CFrame.new(from.Position) * CFrame.Angles(0, (os.clock() - t0) / seconds * 2 * math.pi, 0) * from.Rotation
		Run.RenderStepped:Wait()
	end
	cam.CameraType = kind
	return T.stop()
end
-- errors and warnings since Play began, each kind once; the harmless ones left out
local FINE = { "No asset content representation found", "Infinite yield possible on .*MineEvent" }
function T.errors(): string
	local seen, list = {}, {}
	for _, e in Log:GetLogHistory() do
		if e.messageType ~= Enum.MessageType.MessageError and e.messageType ~= Enum.MessageType.MessageWarning then continue end
		local m, skip = string.sub(e.message, 1, 180), false
		for _, f in FINE do skip = skip or string.find(m, f) ~= nil end
		if skip then continue end
		if not seen[m] then table.insert(list, m) end
		seen[m] = (seen[m] or 0) + 1
	end
	for i, m in list do list[i] = seen[m] .. " x " .. m end
	return if #list > 0 then table.concat(list, "\n") else "clean"
end
function T.where(): string
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and tostring(root.Position) or "no character"
end
return "ready: _G.T"

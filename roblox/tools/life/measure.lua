-- Purpose: what daily life costs, in numbers. Play mode, CLIENT command bar, the window in front, nobody touching the camera.
--   Four rounds in the same view: all on, movement paused, people taken away, all on again (so a drift of the PC shows).
-- Dependencies: ReplicatedStorage attribute LifePaused (LifeShow reads it), Workspace.LoreNpcs, tag LifeMover.
-- Use: stand where tools/life/README.md says, set the hour in the SERVER bar, paste this. The table prints and stays in _G.LIFE.
local Run, Stats, Tags, Store = game:GetService("RunService"), game:GetService("Stats"), game:GetService("CollectionService"), game:GetService("ReplicatedStorage")
local SECONDS = _G.LIFE_SECONDS or 15
local LABEL = _G.LIFE_LABEL or "here"

local function stat(name)
	local ok, v = pcall(function() return Stats[name] end)
	return ok and v or 0
end

local function round(name)
	task.wait(2) -- streaming and fades settle
	local frames, sums, n = {}, { RenderCPUFrameTime = 0, RenderGPUFrameTime = 0, HeartbeatTimeMs = 0, SceneDrawcallCount = 0, SceneTriangleCount = 0, DataReceiveKbps = 0 }, 0
	local con = Run.RenderStepped:Connect(function(dt)
		table.insert(frames, dt * 1000)
		n += 1
		for k in pairs(sums) do sums[k] += stat(k) end
	end)
	task.wait(SECONDS)
	con:Disconnect()
	table.sort(frames)
	local sum, late = 0, 0
	for _, f in ipairs(frames) do
		sum += f
		if f > 20 then late += 1 end
	end
	local row = { name = name, fps = 1000 * n / sum, p50 = frames[math.ceil(n * 0.5)], p99 = frames[math.ceil(n * 0.99)], late = late,
		memory = Stats:GetTotalMemoryUsageMb(), instances = Stats.InstanceCount }
	for k, v in pairs(sums) do row[k] = v / n end
	print(("%-14s %5.1f fps  p50 %5.1f  p99 %5.1f ms  over 20 ms: %3d  render cpu %5.1f gpu %5.1f  heartbeat %4.1f ms  draws %5.0f  tris %8.0f  %6.1f KB/s  %5.0f MB  %d instances"):format(
		name, row.fps, row.p50, row.p99, late, row.RenderCPUFrameTime, row.RenderGPUFrameTime, row.HeartbeatTimeMs, row.SceneDrawcallCount, row.SceneTriangleCount, row.DataReceiveKbps, row.memory, row.instances))
	return row
end

local folder = workspace:FindFirstChild("LoreNpcs")
local eye = workspace.CurrentCamera.CFrame.Position
local near = 0
for _, tag in ipairs({ "LoreNpc", "LifeMover" }) do
	for _, m in ipairs(Tags:GetTagged(tag)) do
		if m:IsDescendantOf(workspace) and (m:GetPivot().Position - eye).Magnitude < 130 then near += 1 end
	end
end
print(("LIFE %s: %d people and animals within 130 studs, quality %s"):format(LABEL, near, tostring(game:GetService("Players").LocalPlayer:GetAttribute("Quality"))))

local parked = {}
local rows = { round("all on") }
local ok, err = pcall(function()
	Store:SetAttribute("LifePaused", true)
	table.insert(rows, round("paused"))
	for _, m in ipairs(Tags:GetTagged("LifeMover")) do parked[m] = m.Parent end
	if folder then parked[folder] = folder.Parent end
	for inst in pairs(parked) do inst.Parent = nil end
	table.insert(rows, round("no people"))
end)
for inst, parent in pairs(parked) do inst.Parent = parent end -- always put everything back, also after an error
Store:SetAttribute("LifePaused", nil)
if not ok then warn(err) end
table.insert(rows, round("all on again"))
_G.LIFE = _G.LIFE or {}
_G.LIFE[LABEL] = rows
if rows[3] then
	local on = (rows[1].p50 + rows[#rows].p50) / 2
	print(("LIFE %s: people cost %.2f ms a frame, of which walking and tools %.2f ms (budget 3.0 and 0.5)"):format(LABEL, on - rows[3].p50, on - rows[2].p50))
	print("With the 60 fps cap on, both read 0 while there is room: then compare render cpu, gpu and heartbeat, or lift the cap in the Roblox settings.")
end

-- Purpose: where the time of a frame goes while ships are about: their script, drawing them, or moving them. Half a minute; works with the old and the new ship code.
-- Dependencies: Workspace.ClientShips. Run it on the CLIENT in Play with the ships standing round you, feet on land or a quay (not on a deck: the ships go out of the world for some seconds), camera on them, hands off.
-- Public: prints a table and returns it as text. Everything is put back by itself.
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local SETTLE, READ = 1.5, 4
local FIRST, LAST = "ShipProbeFirst", "ShipProbeLast"

local ships = workspace:FindFirstChild("ClientShips")
if not ships then return "no ships here: bring four with F2 first" end
local pieces = 0
for _, d in ships:GetDescendants() do
	if d:IsA("BasePart") then pieces += 1 end
end

-- the ships' frame is bound just behind the camera: one mark before it, one after it
local began, spent = 0, 0
local camera = Enum.RenderPriority.Camera.Value
RunService:BindToRenderStep(FIRST, camera, function() began = os.clock() end)
RunService:BindToRenderStep(LAST, camera + 2, function() spent = (os.clock() - began) * 1000 end)

local function read(): { number }
	local from = os.clock()
	while os.clock() - from < SETTLE do RunService.RenderStepped:Wait() end
	local out, n, start = { 0, 0, 0, 0 }, 0, os.clock()
	repeat
		RunService.RenderStepped:Wait()
		n += 1
		out[2] += spent
		out[3] += (Stats :: any).RenderCPUFrameTime
		out[4] += (Stats :: any).RenderGPUFrameTime
	until os.clock() - start > READ
	out[1] = (os.clock() - start) * 1000 / n
	for i = 2, 4 do out[i] /= n end
	return out
end

local copy: Instance? = nil
local lines, ms = {}, {}
local function say(text: string)
	table.insert(lines, text)
	print("[ShipProbe] " .. text)
end
local function measure(what: string)
	local r = read()
	table.insert(ms, r[1])
	say(("%-46s %5.1f fps %6.2f ms a frame; ship script %5.2f  render CPU %6.2f  GPU %6.2f ms"):format(what, 1000 / r[1], r[1], r[2], r[3], r[4]))
end
say(pieces .. " pieces in the ships")
local ok, why = pcall(function()
	measure("A as it is")
	copy = ships:Clone()
	ships.Parent = nil
	measure("B ships out of the world, script goes on")
	local still = copy :: Instance
	still.Name = "ShipProbeCopy"
	still.Parent = workspace
	measure("C the same, and a still copy stands there")
	still:Destroy()
	ships.Parent = workspace
	measure("D as it is, again")
end)
RunService:UnbindFromRenderStep(FIRST)
RunService:UnbindFromRenderStep(LAST)
if copy then copy:Destroy() end
ships.Parent = workspace
if not ok then
	say("stopped: " .. tostring(why))
else
	local is = (ms[1] + ms[4]) / 2
	say(("moving them (A - C) %.1f ms, drawing them still (C - B) %.1f ms, all the rest with their script (B) %.1f ms%s"):format(is - ms[3], ms[3] - ms[2], ms[2], if ms[2] < 17.2 then ", at the 60 fps ceiling: may be less" else ""))
end
return table.concat(lines, "\n")

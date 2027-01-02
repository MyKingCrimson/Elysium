-- Purpose: what each system that works before every picture costs: the ships, the sea, the grass, the water, the sky, and the rest. One is stopped after the other and the frame is timed again. About 50 seconds.
-- Dependencies: the names under which they are bound (BindToRenderStep). Run it on the CLIENT in Play with four ships about, hands off, Studio's window in front.
-- Public: prints a table and returns it as text. THEY STAY STOPPED: end the play session afterwards.
local RunService = game:GetService("RunService")
local SETTLE, READ = 1, 3
local STOP = {
	{ "ElysiumShipHelm", "the ships" }, { "ElysiumSea", "the sea's own step" }, { "ElysiumGrass", "the grass" }, { "ElysiumWater", "rivers and lakes" }, { "ElysiumSky", "the sky" }, { "ElysiumCloudCards", "the clouds" },
	{ "ElysiumMistAwe", "the mist" }, { "ElysiumWeather", "the weather" }, { "ElysiumBodyCamera", "the body's camera" }, { "ParkourCamera", "the movement's camera" },
}
local began, spent = 0, 0
RunService:BindToRenderStep("WhoProbeFirst", Enum.RenderPriority.First.Value, function() began = os.clock() end)
RunService:BindToRenderStep("WhoProbeLast", Enum.RenderPriority.Last.Value + 99, function() spent = (os.clock() - began) * 1000 end)
local function read(): (number, number)
	local from = os.clock()
	while os.clock() - from < SETTLE do RunService.RenderStepped:Wait() end
	local n, sum, start = 0, 0, os.clock()
	repeat
		RunService.RenderStepped:Wait()
		n += 1
		sum += spent
	until os.clock() - start > READ
	return (os.clock() - start) * 1000 / n, sum / n
end
local lines = {}
local function say(text: string)
	table.insert(lines, text)
	print("[WhoProbe] " .. text)
end
local all, script = read()
say(("%-26s %6.2f ms a frame, all bound scripts together %6.2f ms"):format("everything runs", all, script))
for _, s in STOP do
	local ok = pcall(function() RunService:UnbindFromRenderStep(s[1]) end)
	local now, work = read()
	say(("without %-18s %6.2f ms a frame, all bound scripts together %6.2f ms: it cost %5.2f ms of script, %5.2f ms of the frame%s"):format(s[2], now, work, script - work, all - now, if ok then "" else " (not found)"))
	all, script = now, work
end
say(("left: %.2f ms a frame, %.2f ms of it in scripts that are still bound"):format(all, script))
RunService:UnbindFromRenderStep("WhoProbeFirst")
RunService:UnbindFromRenderStep("WhoProbeLast")
say("these systems are stopped now: end the play session")
return table.concat(lines, "\n")

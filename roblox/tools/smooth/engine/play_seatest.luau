-- The sea script measured once with four ships (sea/sea-test, on top of the whole line): all stages run, it ends by itself. Its ms mean nothing here.
local P = require("./player")
local E, w, server, ask = P.E, P.E.world, P.server, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
P.start()
local S, at
E.run(function() S = E.require(RS.Sea) for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, 1.8e9) > 60 and S.depth(x - 900, z, 1.8e9) > 60 then at = { x, z } end end end end, P.client)
P.go(V3.new(at[1], 5, at[2]))
local function tool(...) local r = ask(RS.AdminRemote, ...) print("F2", r and r.ok, r and r.msg) end
tool("Ship", "sail", { id = "Ironside" }) E.play(1)
for _, id in { "Bulwark", "Deepmaw", "WhiteOak" } do tool("Ship", "spawn", { id = id }) E.play(1) end
E.play(10)

local task, os, workspace = E.task, E.lib.os, w:GetService("Workspace") local RC = os.clock
local out, W = nil, nil
E.run(function() W = game and workspace or w:GetService("Workspace") end, P.client)
local function snap(tag) -- what stays behind
	print("ATTR", tag, W:GetAttribute("SeaTest"), W:GetAttribute("SeaTestSays") ~= nil)
end
local function measure()
-- Purpose: runs the sea's measurement (install_sea_test.lua has to be in) and returns its table. About a minute.
-- Dependencies: run it on the CLIENT in Play, on the sea at the sail spot with four ships about, hands off, camera still, Studio's window in front.
-- Public: returns the table as text; the same lines are in the output as [SeaTest]. If the call is cut off, the measurement goes on: run this again later to read it.
local done = workspace:GetAttribute("SeaTestSays")
if done then
	workspace:SetAttribute("SeaTestSays", nil) -- the next call measures anew
	return done
end
if workspace:GetAttribute("SeaTest") == nil then
	workspace:SetAttribute("SeaTest", "run")
end
local from = os.clock()
repeat
	task.wait(0.5)
	done = workspace:GetAttribute("SeaTestSays")
	if os.clock() - from > 5 and workspace:GetAttribute("SeaTest") == "run" then
		workspace:SetAttribute("SeaTest", nil)
		return "it did not start: is install_sea_test.lua in, and does this run on the client?"
	end
until done or os.clock() - from > 90
workspace:SetAttribute("SeaTestSays", nil)
return done or "not finished after 90 s: is the sea drawn here (not in a cave, not deep inland)?"

end
for turn = 1, 1 do
	out = nil
	local f0, t0 = E.frame, os.clock()
	E.run(function() task.spawn(function() out = measure() end) end, P.client)
	for i = 1, 100 do E.play(1, 1/30) if out then break end end
	print("TURN", turn, "frames", E.frame - f0, "real s", os.clock() - t0)
	print("RETURNED", out)
	snap("after " .. turn)
	E.play(3)
end
E.report()

-- The clear water after trips to other water, a mine and back: opaque for a few frames, then see-through again, and not over and over.
local P = require("./player")
local E, w = P.E, P.E.world
local V3 = E.lib.Vector3
P.start()
local RS = w:GetService("ReplicatedStorage") local W = w:GetService("Workspace")
local function clear() local f = W:FindFirstChild("ClientSea") local t = {} if f then for _, p in f:GetChildren() do if p.Name == "ClearWater" or string.find(p.Name, "Foam") then table.insert(t, p) end end end return f, t end
local bad = 0
local function trip(what, y, x, z)
	local op, changes, last = 0, 0, nil local hooks = {} do local _, t = clear() for _, p in t do if p.Name == "ClearWater" then table.insert(hooks, p:GetPropertyChangedSignal("Transparency"):Connect(function() changes += 1 print("  switch", p.Transparency, W.CurrentCamera.CFrame.Position, E.frame) end)) end end end P.go(V3.new(x, y, z))
	for i = 1, 240 do E.play(1 / 60) local f, t = clear() for _, p in t do if p.Name == "ClearWater" then if p.Transparency == 0 then op += 1 end last = p.Transparency end end end
	for _, h in hooks do h:Disconnect() end local f, t = clear() local s = "" for _, p in t do s ..= ("%s %.2f "):format(p.Name, p.Transparency) end
	local ok = #t == 0 or last ~= 0 if not ok then bad += 1 end
	print(ok and "ok   " or "FAULT", what, "opaque frames", op, "changes", changes, s, "cam", W.CurrentCamera.CFrame.Position, "me", E.player.Character.HumanoidRootPart.Position, "cave", E.player:GetAttribute("InCave"), "health", E.player.Character and E.player.Character:FindFirstChildOfClass("Humanoid").Health, "in the world", f and f.Parent ~= nil)
end
local C E.run(function() C = E.require(RS.SeaConfig) end, P.client)
E.run(function() E.player.Character:SetAttribute("Below", true) end, P.server) trip("at sea", 8, -9000, -9000) trip("farther on", 8, -9000, -6000) for i, q in { { "below", -2990 }, { "up again", 8 }, { "below 2", -2990 }, { "up 2", 8 } } do trip(q[1], q[2], -9000, -6000) trip(q[1] .. ", waiting", q[2], -9000, -6000) end
print(bad == 0 and "ALL OK" or bad .. " FAULTS")

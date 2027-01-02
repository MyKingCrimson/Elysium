local P = require("./player")
local E, w, server, ask = P.E, P.E.world, P.server, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
P.start()
local S, at
E.run(function() S = E.require(RS.Sea) for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, 1.8e9) > 60 and S.depth(x - 900, z, 1.8e9) > 60 then at = { x, z } end end end end, P.client)
P.go(V3.new(at[1], 5, at[2]))
local function tool(...) local r = ask(RS.AdminRemote, ...) print("F2", r and r.ok, r and r.msg) end
tool("Ship", "sail", { id = "Ironside" }) E.play(1) tool("Ship", "spawn", { id = "WhiteOak" }) E.play(6)
local W = w:GetService("Workspace")
local root = P.player and P.player.Character and P.player.Character:FindFirstChild("HumanoidRootPart")
local function n() local c = 0 for _, d in W.ClientShips:GetDescendants() do if d:IsA("BasePart") then c += 1 end end return c end
print("before", n(), root and root.Position)
local done = false
local src = require("./ship_probe_body")
E.run(function() local f = assert(loadstring(src, "@shipprobe")) setfenv(f, E.env(nil, "client")) E.task.spawn(function() local t = f() done = true end) end, P.client)
for i = 1, 40 do E.play(1) if i % 4 == 0 then print("t", i, root and root.Position) end if done then break end end
E.play(1) print("after", done, n(), W:FindFirstChild("ShipProbeCopy"), root and root.Position)
E.report()

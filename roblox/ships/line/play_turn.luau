local P = require("./player")
local E, w, server, ask = P.E, P.E.world, P.server, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
local CF = E.lib.CFrame
P.start()
local S, at, far
E.run(function() S = E.require(RS.Sea) local t = 1.8e9 local lo, hi = 1e9, -1e9 for i = 0, 200 do local l = S.level and S.level(20000, 0, t + i * 25) or S.tide and S.tide(t + i * 25) or 0 lo, hi = math.min(lo, l), math.max(hi, l) end print("TIDE", lo, hi)
 for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, t) > 60 and S.depth(x - 900, z, t) > 60 then at = { x, z } end end end end, P.client)
P.go(V3.new(at[1], 5, at[2]))
local function tool(...) local r = ask(RS.AdminRemote, ...) print("F2", r and r.ok, r and r.msg) end
tool("Ship", "sail", { id = "Ironside" }) E.play(1)
for _, id in { "WhiteOak", "Deepmaw", "Bulwark" } do tool("Ship", "spawn", { id = id }) E.play(1) end
local Client, SimM E.run(function() Client, SimM = E.require(RS.Ships.ShipClient), E.require(RS.Ships.ShipSim) end, P.client)
local Players = w:GetService("Players")
local pl = Players:GetPlayers()[1]
local function root() return pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") end
E.play(4)
local function tell(what)
	local r, s = root(), nil
	for id = 1, 400 do local q = Client.byId(id) if q and q.hull == "Ironside" then s = q end end
	if not r or not s then print("TELL", what, "no body or ship") return end
	local x, y, z = SimM.toShip(s.predict.pose, r.Position.X, r.Position.Y, r.Position.Z)
	print(("TELL %-28s aboard %s, on her at %.1f %.1f %.1f, speed %.1f, swims %s"):format(what, tostring(Client.aboard()), x, y, z, s.predict.sim.u, tostring(pl.Character:GetAttribute("SeaSwim"))))
end
tell("standing")
local function turn(how, side) E.run(function() local r = root() if how == "lookAt" then r.CFrame = CF.lookAt(r.Position, r.Position + V3.new(math.cos(side), 0, math.sin(side))) else r.CFrame = r.CFrame * CF.Angles(0, side, 0) end end, side >= 100 and P.server or P.client) end
for i = 1, 4 do turn("lookAt", i * 1.3) E.play(1) tell("turned here, lookAt " .. i) end
for i = 1, 4 do turn("mul", 1.57) E.play(1) tell("turned here, by a quarter " .. i) end
local srv = P.server
for i = 1, 4 do E.run(function() local r = root() r.CFrame = r.CFrame * CF.Angles(0, 1.57, 0) end) E.play(1) tell("turned on the server " .. i) end
-- through her planks: put under the captain's deck, as in Studio on Jan 2
E.run(function() local r = root() for id = 1, 400 do local q = Client.byId(id) if q and q.hull == "Ironside" then r.CFrame = CF.new(SimM.toWorld(q.predict.pose, -3, 5, 45)) end end end, P.client) E.play(1) tell("fallen into her hull")
do local walls = 0 for _, d in w:GetService("Workspace").ClientShips:GetDescendants() do if d.Name == "WalkWall" then walls += 1 assert(d.CanCollide and not d.Anchored) end end print("TELL walls added on all ships", walls) end
E.run(function() local r = root() for id = 1, 400 do local q = Client.byId(id) if q and q.hull == "Ironside" then r.CFrame = CF.new(SimM.toWorld(q.predict.pose, 40, 5, 20)) end end end, P.client) E.play(1) tell("overboard beside her")
local W = w:GetService("Workspace")
E.run(function() RS.Ships:SetAttribute("Measure", 4) end, P.client) E.play(6) print("METER " .. tostring(RS.Ships:GetAttribute("Measured"))) print("METER off", RS.Ships:GetAttribute("Measure"))
local who = require("./who_body") local done
E.run(function() local f = assert(loadstring(who, "@who")) setfenv(f, E.env(nil, "client")) E.task.spawn(function() f() done = true end) end, P.client) for i = 1, 60 do E.play(1) if done then break end end print("WHO done", done)
E.report()

-- How somebody comes down to a landing and where "Put to sea" then puts the ship. arg: f2 | script | hole
local P = require("./player") local E, w, ask = P.E, P.E.world, P.ask
local RS, SSS, V3 = w:GetService("ReplicatedStorage"), w:GetService("ServerScriptService"), E.lib.Vector3
local how = ... or "f2"
P.start()
local Ship, Berths = P.need(SSS.ShipService), P.need(RS.Ships.HarbourBerths)
local WS = w:GetService("Workspace")
print("Below in this tree:", WS:FindFirstChild("Below"), how)
local function say(t) local r = P.root() print(t, r and tostring(r.Position), "mark", r and r.Parent:GetAttribute("Below"), "health", r and r.Parent.Humanoid.Health) end
local d
E.run(function() local b = WS:FindFirstChild("Below") or E.lib.Instance.new("Folder") b.Name, b.Parent = "Below", WS
	local i = b:FindFirstChild("Below_RopeHarbour") or E.lib.Instance.new("Model") i.Name, i.Parent = "Below_RopeHarbour", b
	if how ~= "hole" then local f = E.lib.Instance.new("Part") f.Name, f.Anchored, f.Size, f.Position, f.Parent = "Floor", true, V3.new(60, 4, 60), V3.new(-12590, -2994, -2369.4), i end end, P.server)
P.go(V3.new(-6657, 8, 5244)) E.run(function() local f = E.lib.Instance.new("Part") f.Anchored, f.Size, f.Position, f.Parent = true, V3.new(80, 2, 80), V3.new(-6657, 4, 5244), WS end, P.server) E.play(2) say("above")
ask(RS.AdminRemote, "Company", "reset", {}) ask(RS.AdminRemote, "Currency", "Gold", 5000)
if how == "script" then P.go(V3.new(-12590, -2987, -2369.4)) else local r = ask(RS.AdminRemote, "Below", "go", "RopeHarbour") print("F2", r and r.ok, r and r.msg) end
E.play(0.1) say("just down")
if how == "hole" then -- the landing has not loaded: they drop through it, as FallRescue sees it
	E.player.Character.Humanoid._.p.FloorMaterial = E.lib.Enum.Material.Air local y = -3010 for _ = 1, 8 do E.run(function() P.root().CFrame = E.lib.CFrame.new(-12590, y, -2369.4) P.root().AssemblyLinearVelocity = V3.new(0, -150, 0) end, P.server) E.play(0.1) if P.root().Position.Y > -500 then break end y -= 5 end say("dropped through")
	E.run(function() P.root().AssemblyLinearVelocity = V3.new(0, 0, 0) end, P.server)
end local ok, m = ask(RS.CompanyRemotes.Ask, "buyShip", { id = "Skiff" }) print("bought", ok, m)
for i = 1, 8 do E.play(1) say(i .. " s") end
ok, m = ask(RS.CompanyRemotes.Ask, "launch") print("put to sea", ok, m) E.play(1)
E.run(function() for _, s in Ship.world().ships do if s.owner == E.player then local p = Berths.at(s.state.x, s.state.y, s.state.z) print("SHIP", s.state.x, s.state.y, s.state.z, p and p.name) end end end, P.server)
E.report()

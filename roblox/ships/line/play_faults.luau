-- What can go wrong round a ship besides the keys: dying at the wheel, wheel straight from a gunner's post, one fault in one crew, a ship gone under somebody. Needs player.luau.
local P = require("./player")
local E, w, server, ask = P.E, P.E.world, P.server, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
local hull = ... or "Jaeger"
P.start()
local S, at
E.run(function() S = E.require(RS.Sea) for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, 1.8e9) > 60 and S.depth(x - 900, z, 1.8e9) > 60 and S.depth(x, z - 900, 1.8e9) > 60 and S.depth(x + 600, z + 600, 1.8e9) > 60 then at = { x, z } end end end end, server)
P.go(V3.new(at[1], 5, at[2]))
local function tool(...) return ask(RS.AdminRemote, ...) end
local Client, Station, Crew, SS
E.run(function() Client, Station, Crew = E.require(RS.Ships.ShipClient), E.require(RS.Ships.ShipStation), E.require(RS.Ships.ShipCrew) end, P.client)
E.run(function() SS = E.require(w:GetService("ServerScriptService").ShipService) end, server)
local Sim, Deck E.run(function() Sim, Deck = E.require(RS.Ships.ShipSim), E.require(RS.Ships.ShipDeck) end, P.client)
local function say(what, ok) print((if ok then "ok    " else "FAULT ") .. what) end
local function cam() return w:GetService("Workspace").CurrentCamera.CameraType.Name end
local function bound() local n = 0 for name in E.binds or {} do if name:match("^Ship") or name:match("^Post") then n += 1 end end return n end
local function stand(x, y, z) local p = Client.ship().predict.pose local a, b, c = Sim.toWorld(p, x, y + 3, z) P.go(V3.new(a, b, c)) E.play(1) end
tool("Ship", "sail", { id = hull }) tool("Company", "ship", { id = hull }) tool("Company", "fill", { id = hull }) E.play(4)
-- 1 from the bows straight to the wheel (the captain's card, or the wheel given by the server), and away from it
tool("Company", "post", { id = "port" }) E.play(2) P.tap("E") E.play(1.5) say("at the bows, " .. cam(), Station.post() == "port")
local id = Client.ship().id
E.run(function() SS.freeHelm(SS.get(id)) end, server)
local h = Deck.wheel(hull)
E.run(function() local s = SS.get(id) s.posts = s.posts SS.ask.unpost(E.player) end, server) 
stand(h.x, h.y, h.z) P.tap("E") E.play(1.5) say("at the wheel", Client.atHelm()) P.tap("X") E.play(1) say("camera free afterwards: " .. cam(), cam() == "Custom") say("no key kept: " .. bound(), bound() == 0)
-- 1b wheel while still at the bows
tool("Company", "post", { id = "port" }) E.play(2) P.tap("E") E.play(1.5)
E.run(function() for _, r in RS.ShipRemotes:GetChildren() do if r.Name == "Event" then r:FireClient(E.player, "helm", id, E.player.UserId) end end end, server) E.play(1)
print("wheel given at the bows:", Client.atHelm(), Station.post()) P.tap("X") E.play(1) P.tap("X") E.play(1) say("both left, camera " .. cam(), cam() == "Custom" and bound() == 0 and not Station.post() and not Client.atHelm())
-- 2 one fault in one crew: does the ship still sail, is the HUD there?
stand(h.x, h.y, h.z) P.tap("E") E.play(1.5)
local pose = Crew.pose E.run(function() Crew.pose = function() error("a fault in one crew") end end, P.client)
P.tap("W") P.tap("W") E.play(3)
local root = P.root().Position local p = Client.ship().predict.pose local _, y = Sim.toShip(p, root.X, root.Y, root.Z)
local x0 = p.x P.press("A") E.play(1) P.press("A", true) say(("with a faulty crew I still stand on deck (%.1f studs off)"):format(math.abs(y - 3 - h.y)), math.abs(y - 3 - h.y) < 1.5)
local c1 = w:GetService("Workspace").CurrentCamera.CFrame.Position E.play(1) local c2 = w:GetService("Workspace").CurrentCamera.CFrame.Position say("and the camera goes with her", (c1 - c2).Magnitude > 0.5)
E.run(function() Crew.pose = pose end, P.client) E.play(3)
-- 3 death at the wheel
say("at the wheel before death", Client.atHelm())
E.run(function() E.player.Character:Destroy() E.player.Character = nil end, server) E.play(3)
say("the dead hold no wheel (client)", not Client.atHelm()) say("no key kept: " .. bound(), bound() == 0) say("camera free: " .. cam(), cam() == "Custom")
E.run(function() local s = SS.get(id) say("the server gives the wheel free", s and s.helm == nil) say("and knows nobody aboard", SS.riderAt(E.player) == nil) end, server)
E.report()

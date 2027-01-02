-- Two players on one ship (the second one's machine is not played), a model and figures that arrive late, a ship gone under somebody's feet, one faulty ship on the server, and what is left behind afterwards. Needs player.luau, engine.luau with E.mate.
local P = require("./player")
local E, w, server, client, ask = P.E, P.E.world, P.server, P.client, P.ask
local RS, WS, V3 = w:GetService("ReplicatedStorage"), w:GetService("Workspace"), E.lib.Vector3
local hull = ... or "Jaeger"
P.start()
local S, at
E.run(function() S = E.require(RS.Sea) for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, 1.8e9) > 60 and S.depth(x - 900, z, 1.8e9) > 60 and S.depth(x, z - 900, 1.8e9) > 60 and S.depth(x + 600, z + 600, 1.8e9) > 60 then at = { x, z } end end end end, server)
P.go(V3.new(at[1], 5, at[2]))
local function tool(...) return ask(RS.AdminRemote, ...) end
local function say(what, ok) print((if ok then "ok    " else "FAULT ") .. what) end
local Client, Station, Muster, Sim, Deck, SS, SM
E.run(function() local M = RS.Ships Client, Station, Muster, Sim, Deck = E.require(M.ShipClient), E.require(M.ShipStation), E.require(M.Muster), E.require(M.ShipSim), E.require(M.ShipDeck) end, client)
E.run(function() SS, SM = E.require(w:GetService("ServerScriptService").ShipService), E.require(w:GetService("ServerScriptService").MusterService) end, server)
local function cam() return WS.CurrentCamera.CameraType.Name end
local function bound() local n = 0 for name in E.binds or {} do if name:match("^Ship") or name:match("^Post") then n += 1 end end return n end
local function on(f) local r E.run(function() r = table.pack(f()) end, server) return table.unpack(r, 1, r.n) end
local function spot(id, x, y, z) return on(function() local a, b, c = Sim.toWorld(SS.get(id).state, x, y + 3, z) return V3.new(a, b, c) end) end
local function stand(x, y, z) P.go(spot(Client.ship().id, x, y, z)) E.play(1) end
local me = E.player
-- 1 her model and the figures come later than she does
local meshes = RS.ShipMeshes local model = meshes:FindFirstChild(hull) local folder = RS:FindFirstChild("ShipSailors")
E.run(function() model.Name = "NotYet" end, server) print("figures arriving late:", folder and E.late(6, "ShipSailors"))
tool("Ship", "sail", { id = hull }) E.play(1) tool("Company", "ship", { id = hull }) tool("Company", "fill", { id = hull }) E.play(3)
local id = Client.ship().id local ship = Client.ship()
print("model there", ship.view.standsIn, "parts", #ship.view.parts)
E.run(function() model.Name = hull end, server) E.play(4)
say("her model is put on when it arrives, parts " .. #ship.view.parts, ship.view.standsIn == false)
local function onDeck() local c, n = ship.crew, 0 for i, f in c.figures do local a = c.places[i] local p = c.frames[f.first + 1].Position local x, y, z = Sim.toShip(ship.predict.pose, p.X, p.Y, p.Z) if c.away[i] or math.abs(x - a.x) < 6 and math.abs(y - a.y - 3) < 6 and math.abs(z - a.z) < 6 then n += 1 end end return n end
E.play(8) say(("figures on deck %d of %d, plain %s"):format(onDeck(), ship.crew.hands, tostring(ship.crew.figures[1].plain)), ship.crew.hands > 0 and onDeck() == ship.crew.hands)
-- 2 somebody else aboard, at the wheel, while I stand at the bows
local h = Deck.wheel(hull) local R = RS.ShipRemotes
local mate E.run(function() mate = E.mate("Mate", 4242, spot(id, h.x, h.y, h.z)) end, server)
local function place(px, pz) for _ = 1, 20 do E.run(function() mate.Character.HumanoidRootPart.CFrame = E.lib.CFrame.new(spot(id, px, h.y, pz)) E.says(mate, R.Rider, id, px, h.y + 3, pz, 0) end, server) E.play(0.1) end end
place(h.x, h.z) say("the other is aboard", on(function() return SS.riderAt(mate) end) == id)
E.run(function() E.says(mate, R.Ask, "sign") end, server) E.play(1) E.run(function() R.Ask:FireServer("answer", 4242, true) end, client) E.play(1)
E.run(function() R.Ask:FireServer("rank", 4242, "mate") end, client) E.play(0.5)
tool("Company", "post", { id = "port" }) E.play(2) P.tap("E") E.play(1.5) say("I am at the bows, " .. cam(), Station.post() == "port")
place(h.x, h.z) E.run(function() E.says(mate, R.Ask, "helm", id) end, server) E.play(0.5)
say("the other has the wheel, and I see it", on(function() return SS.get(id).helm == mate end) and Client.byId(id).helm == 4242)
for _ = 1, 60 do E.run(function() E.says(mate, R.Rider, id, h.x, h.y + 3, h.z, 0) E.says(mate, R.Input, 2, 0.5, false, WS:GetServerTimeNow()) end, server) E.play(0.1) end
say(("she sails under them (%.1f), I am still at the bows"):format(ship.predict.sim.u), ship.predict.sim.u > 3 and Station.post() == "port" and Client.aboard() == id)
local p = on(function() return SS.get(id).state end) say(("here and on the server within %.1f studs"):format(math.sqrt((p.x - ship.predict.pose.x) ^ 2 + (p.z - ship.predict.pose.z) ^ 2)), math.sqrt((p.x - ship.predict.pose.x) ^ 2 + (p.z - ship.predict.pose.z) ^ 2) < 12)
local m = mate.Character.HumanoidRootPart.Position local mx, _, mz = Sim.toShip(ship.predict.pose, m.X, m.Y, m.Z) say(("the other's body is drawn at the wheel (%.1f off)"):format(math.sqrt((mx - h.x) ^ 2 + (mz - h.z) ^ 2)), math.sqrt((mx - h.x) ^ 2 + (mz - h.z) ^ 2) < 2)
P.tap("X") E.play(1) say("I leave the bows: " .. cam(), Station.post() == nil and bound() == 0 and cam() == "Custom")
E.run(function() mate.Character.Humanoid.Health = 0 end, server) E.play(1) say("the other dies at the wheel: it is free", on(function() return SS.get(id).helm == nil end) and Client.byId(id).helm == 0)
stand(h.x, h.y, h.z) P.tap("E") E.play(1.5) say("and I can take it", Client.atHelm())
E.run(function() E.mateLeaves(mate) end, server) E.play(1) say("they leave the game, I steer on", Client.atHelm())
-- 3 a fault in another ship on the server, and a ship's clock that goes on
tool("Ship", "spawn", { id = "Coaster", foe = true }) E.play(2)
E.run(function() for other, s in SS.world().ships do if other ~= id then s.captain = function() error("a captain with a fault") end end end end, server)
P.tap("W") P.tap("W") E.play(1) local z0 = on(function() local s = SS.get(id).state return V3.new(s.x, 0, s.z) end) E.play(4) local z1 = on(function() local s = SS.get(id).state return V3.new(s.x, 0, s.z) end)
say(("a faulty ship beside me: mine sails on, %.0f studs"):format((z1 - z0).Magnitude), (z1 - z0).Magnitude > 10)
-- 4 a wheel given to somebody who is no longer aboard goes back
P.tap("X") E.play(1) P.go(V3.new(at[1] + 3000, 60, at[2])) E.play(1) say("ashore", Client.aboard() == nil)
E.run(function() SS.world():setHelm(id, me) R.Event:FireClient(me, "helm", id, me.UserId) end, server) E.play(3) say("a wheel I can't take is given back", on(function() return SS.get(id).helm == nil end) and not Client.atHelm() and bound() == 0)
-- 5 she goes down under me
P.go(spot(id, h.x, h.y, h.z)) E.play(2) stand(h.x, h.y, h.z) P.tap("E") E.play(1.5) say("at the wheel again", Client.atHelm())
E.run(function() for _ = 1, 8 do SS.damage(id, { amount = 4000, kind = "tail" }) end end, server) E.play(1)
say("sinking: the wheel is let go, " .. cam(), not Client.atHelm() and bound() == 0 and cam() == "Custom") E.play(40)
say("gone, here too", Client.byId(id) == nil and Client.aboard() == nil)
-- 6 nothing left behind: the same three ships come and go
local function count() local n = 0 for _, d in WS:GetDescendants() do n += 1 end return n end
tool("Ship", "clear") E.play(3)
local seen = {} for round = 1, 3 do P.go(V3.new(at[1], 5, at[2])) for _, k in { hull, "Ironside", "Coaster" } do tool("Ship", "spawn", { id = k }) E.play(0.5) end E.play(6) tool("Ship", "clear") E.play(4) seen[round] = count() end
print("things in the world after each round:", table.concat(seen, ", ")) say("no more of them each time", math.abs(seen[3] - seen[2]) < 15)
E.report()

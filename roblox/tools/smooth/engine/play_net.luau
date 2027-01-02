-- The net inside a hull: catches who fell through her, and nobody else.
local P = require("./player")
local E, w, server, ask = P.E, P.E.world, P.server, P.ask
local RS, V3, CF = w:GetService("ReplicatedStorage"), E.lib.Vector3, E.lib.CFrame
P.start()
local S, at
E.run(function() S = E.require(RS.Sea) for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, 1.8e9) > 60 and S.depth(x - 900, z, 1.8e9) > 60 and S.depth(x, z - 900, 1.8e9) > 60 and S.depth(x + 600, z + 600, 1.8e9) > 60 then at = { x, z } end end end end, server)
P.go(V3.new(at[1], 5, at[2]))
local bad = 0 local function say(what, ok) if not ok then bad += 1 end print(ok and "ok   " or "FAULT", what) end
local me = w:GetService("Players").Tester
local hull = (...) or "Ironside"
local r0 = ask(RS.AdminRemote, "Ship", "sail", { id = hull }) print("F2", r0 and r0.ok, r0 and r0.msg) E.play(6)
local C, D, Sim, F E.run(function() C, D, Sim, F = E.require(RS.Ships.ShipClient), E.require(RS.Ships.ShipDeck), E.require(RS.Ships.ShipSim), E.require(RS.Ships.ShipFooting) end, P.client)
local ship = C.ship() say("aboard at the start", ship ~= nil)
local h = ship.hull local wheel = D.wheel(h)
local function root() return me.Character.HumanoidRootPart end
local function put(x, y, z) E.run(function() local a, b, c = Sim.toWorld(ship.predict.pose, x, y + 3, z) root().CFrame = CF.new(a, b, c) end, P.client) end
local function where() local p = root().Position local a, b, c = Sim.toShip(ship.predict.pose, p.X, p.Y, p.Z) return a, b - 3, c end
local function s() local a, b, c = where() return ("%.1f %.1f %.1f, aboard %s, server %s"):format(a, b, c, tostring(F.aboard()), tostring(me.Character:GetAttribute("Ship") or "")) end
local fl = D.floors(h)[1] local mx = (fl.x0 + fl.x1) / 2 local mz = (fl.z0 + fl.z1) / 2
put(mx, fl.y, mz) E.play(1.2) print("stood at", s())
local g = C.byId(ship.id)
local function back(what, want) local a, b, c = where() local ok = D.aboard(h, a, b, c) and F.aboard() ~= nil say(what .. ": " .. s(), ok == want) end
put(mx, fl.y - 4, mz + 3) E.play(0.1) back("fallen 4 studs through the deck, caught", true)
put(mx, 0, mz) E.play(0.1) back("at sea level inside, caught", true)
local side = ship and E.run and 0
local L = nil E.run(function() L = E.require(RS.Ships.ShipConfig).hull(h) end, P.client)
for _, t in { { "over the rail amidships", L.beam / 2 + 2, mz }, { "off the bow, to the side", nil, -L.length * 0.45 }, { "off the stern, to the side", nil, L.length * 0.45 } } do
	put(mx, fl.y, mz) E.play(0.8)
	local x = t[2] if not x then x = 0 for _, q in L.sections do if t[3] >= q.min.z and t[3] <= q.max.z then x = math.max(x, q.max.x) end end x += 1.5 end
	put(x, fl.y + 1, t[3]) E.play(0.05) for _, y in { fl.y - 2, 2, -1 } do put(x, y, t[3]) E.play(0.05) end
	back(t[1] .. ", let go", false)
end
put(mx, fl.y, mz) E.play(0.8) E.run(function() me.Character:SetAttribute("SeaSwim", true) end, P.client) put(mx, 0, mz) E.play(0.2) back("a swimmer or diver under her, let be", false) E.run(function() me.Character:SetAttribute("SeaSwim", nil) end, P.client) E.play(0.3) back("the same, no longer swimming: not pulled aboard", false)
-- a fall that repeats: never caught in the same hole again and again
put(mx, fl.y, mz) E.play(1) local n = 0 for i = 1, 40 do local a, b, c = where() put(a, b - 2, c) E.play(0.03) local _, y = where() if y > b - 1 then n += 1 end end print("dropped again and again", n, s())
print(bad == 0 and "ALL OK" or bad .. " FAULTS") E.report()

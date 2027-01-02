-- The F2 menu away from every harbour: the great hulls at sea, off the coast, far inland and below; then two ships in two seas, one right above the other: they never touch, and only the nearer one is drawn.
local P = require("./player")
local E, w, ask = P.E, P.E.world, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
P.start()
local Waters, Conf, Ship = P.need(RS.Ships.ShipWaters), P.need(RS.Ships.ShipConfig), P.need(w:GetService("ServerScriptService").ShipService)
local bad = 0
local function check(ok, what, msg) print(ok and "ok" or "FAIL", what, msg) if not ok then bad += 1 end end
local function last() local out E.run(function() for _, s in Ship.world().ships do if not out or s.id > out.id then out = s end end end, P.server) return out end
local function stand(x, y, z) P.root().Parent:SetAttribute("Below", y < -1000 and "RopeHarbour" or nil) P.root().Anchored = true P.go(V3.new(x, y, z)) E.play(0.2) end
local spots = { { "off Wine Sands", 2600, 5, -9000 }, { "Hearthholm's bay", -6000, 5, 6500 }, { "the west coast", -19500, 5, -3000 }, { "inland", -2000, 120, 0 }, { "the mountains", 6000, 300, 4000 }, { "the east", 17500, 5, -3000 }, { "below, open water", -9000, -2990, 500 }, { "below, east", 6000, -2990, -3000 } }
if (...) == "seas" then spots = {} end -- only the two seas
for _, s in spots do
	for _, id in { "Bulwark", "Deepmaw", "Jaeger" } do
		for _, op in { "spawn", "sail" } do
			stand(s[2], s[3], s[4])
			local r = ask(RS.AdminRemote, "Ship", op, { id = id }) E.play(1)
			local g = last()
			local under = g and Waters.of(g.state.y).depth(g.state.x, g.state.z, Waters.lowest()) - Conf.hull(id).draft or -1
			local d = g and math.sqrt((g.state.x - s[2]) ^ 2 + (g.state.z - s[4]) ^ 2) or -1
			check(r and r.ok and g and g.hull == id and under > 1 and (g.state.y < -1000) == (s[3] < -1000), ("%s, %s %s: %.0f studs away, %.1f under her at the lowest tide"):format(s[1], op, id, d, under), r and r.msg)
			ask(RS.AdminRemote, "Ship", "clear", {}) E.play(0.3)
		end
	end
end
-- one above the other
local a, b
E.run(function()
	a = Ship.spawn("Cog", V3.new(-12553, 0, -2270), 0, {}) b = Ship.spawn("Cog", V3.new(-12553, -3000, -2270), 0, {})
end, P.server)
E.play(3)
check(math.abs(a.state.x - b.state.x) < 40 and a.damage.health == a.damage.maxHealth and b.damage.health == b.damage.maxHealth, "one above the other: no harm", a.state.y .. " and " .. b.state.y)
E.run(function() check(#Ship.near(a.state.x, a.state.z, 300) == 1 and #Ship.near(a.state.x, a.state.z, 300, -3000) == 1, "each alone in her own sea", "") end, P.server)
stand(-12590, -2989, -2369) E.play(3)
E.run(function() local s = E.require(RS.Ships.ShipFleet).ships check(s[a.id] and s[a.id].cf == nil and s[b.id] and s[b.id].cf ~= nil, "a player below sees only the one below", "") end, P.client)
print(bad == 0 and "OPEN: all good" or ("OPEN: %d fail"):format(bad))
E.report()

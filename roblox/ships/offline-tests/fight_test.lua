-- Run: luau offline-tests/fight_test.lua (from roblox/ships)
local ShipConfig = require("../ShipConfig")
local ShipSim = require("../ShipSim")
local Gun = require("../ShipGunnery")
local Dmg = require("../ShipDamage")
local Sea = require("./sea_standin")
local DT = ShipConfig.Sim.Step
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name .. "  " .. (note or "")); if not ok then error(name) end end
-- space conversions undo each other
local s = ShipSim.new("Jaeger", 10, 40, 0.7, 0); s.y, s.pitch, s.roll = 3, 0.2, -0.3
local x, y, z = ShipSim.toShip(s, ShipSim.toWorld(s, 5, 6, -30))
check("ship space and back", math.abs(x - 5) + math.abs(y - 6) + math.abs(z + 30) < 1e-9)
-- port really is on the left of the bow
local a = ShipSim.new("Jaeger", 0, 0, 0, 0)
local v = Gun.volley(a, "port", math.pi / 2, 0, 1)
check("port shoots to port", #v == ShipConfig.Hulls.Jaeger.batteries.port.count and v[1].vx < -200 and v[1].x < 0 and v[1].z < v[#v].z, string.format("vx %.0f", v[1].vx))
local st = Gun.volley(a, "starboard", -math.pi / 2, 0, 1); check("starboard shoots to starboard", st[1].vx > 200)
check("no aim out of the arc", Gun.allowed("Jaeger", "port", math.pi / 2, 0) and not Gun.allowed("Jaeger", "port", 0, 0) and not Gun.allowed("Jaeger", "port", 0 / 0, 0))
-- two Jaegers side by side in rough water, both firing when loaded
local sea = Sea.make("rough"); local wind = { x = -0.3, z = -0.954, strength = 1 }
for _, gap in { 90, 160, 260 } do
	local p, q = ShipSim.new("Jaeger", 0, 0, 0, 0), ShipSim.new("Jaeger", -gap, 0, 0, 0)
	local dp, dq = Dmg.new("Jaeger"), Dmg.new("Jaeger")
	local shots, fired, hits, nextAt, down, weak = {}, 0, 0, 6, nil, 0
	for i = 1, 200 / DT do
		local inp = { sail = 1, rudder = 0, brace = false }
		ShipSim.step(p, inp, sea, wind, DT); ShipSim.step(q, inp, sea, wind, DT)
		if p.t >= nextAt then
			-- aim as a player does: at the middle of the target
			local dx, dz = q.x - p.x, q.z - p.z
			local tof = gap / 235
			local pitch = math.atan((0.5 * 62 * tof * tof + (q.y + 3 - p.y - ShipConfig.Hulls.Jaeger.batteries.port.y)) / gap) 
			local yaw = math.atan2(-dx, -dz) - p.yaw
			for _, sh in Gun.volley(p, "port", yaw, pitch, i) do table.insert(shots, sh); fired += 1 end
			nextAt = p.t + ShipConfig.Weapons.RibBow.reload
		end
		for k = #shots, 1, -1 do
			local sh = shots[k]
			if p.t > sh.born then
				local sec = Gun.hitShip(sh, p.t - DT, p.t, q)
				local px, py, pz = Gun.at(sh, p.t)
				if sec then Dmg.hit(dq, { amount = 34, kind = "bolt", section = sec, sail = 8 }, p.t); hits += 1; table.remove(shots, k)
				elseif py < sea.height(px, pz, p.t) - 1 then table.remove(shots, k) end
			end
		end
		if p.t < dq.openUntil and i % 60 == 0 then weak += Dmg.weakPoint(dq, 70, p.t) end
		Dmg.tick(dq, DT, p.t); Dmg.mods(dq, q.mods)
		if dq.crippled and not down then down = p.t end
	end
	check("broadside at " .. gap, hits > 0, string.format("%d of %d bolts hit, crippled after %.0f s, sunk %s", hits, fired, down or -1, tostring(dq.sinkingAt)))
end
local d = Dmg.new("Jaeger")
local open = Dmg.hit(d, { amount = 100, kind = "tail", section = "bow", brace = 0 }, 1); local braced = Dmg.hit(d, { amount = 100, kind = "tail", section = "bow", brace = 1 }, 1)
check("bracing helps", braced < open * 0.35, string.format("%.0f against %.0f", braced, open))
check("a wave on the bow does nothing, on the beam it does", Dmg.wave(d, 0.9, 0.1, 0, 2) == 0 and Dmg.wave(d, 0.9, 1, 0, 2) > 0)
for _ = 1, 100 do Dmg.hit(d, { amount = 100, kind = "bolt", section = "waist" }, 3) end
check("a sunk ship takes nothing more", d.sinkingAt ~= nil and Dmg.hit(d, { amount = 100, kind = "bolt" }, 4) == 0)

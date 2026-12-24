-- Purpose: a broadside fight between the Jaeger and an Onsrun white-oak with the game's own gunnery and damage, printed per film frame. Offline only.
-- Run from roblox/ships: luau film/run_fight.lua > fight.txt
local ShipConfig = require("../ShipConfig")
local ShipSim = require("../ShipSim")
local Gun = require("../ShipGunnery")
local Dmg = require("../ShipDamage")
local realSea = require("./real_sea")
local sea = realSea(-15500, 2000, 1.15)
local DT = ShipConfig.Sim.Step
local wind = { x = 0.35, z = 0.937, strength = 1 }
sea.print()
local GAP = 128
-- both sail towards the light; the foe lies to port (yaw pi looks along +Z, so port is +X)
local a = ShipSim.new("Jaeger", 0, 0, math.pi, 60)
local b = ShipSim.new("WhiteOak", GAP + 14, 6, math.pi, 60)
local da, db = Dmg.new("Jaeger"), Dmg.new("WhiteOak")
local ia, ib = { sail = 1, rudder = 0, brace = false }, { sail = 1, rudder = 0, brace = false }
local function keep(s, input, want) local off = (want - s.yaw + math.pi) % (2 * math.pi) - math.pi; input.rudder = math.clamp(-(off * 2.4 - s.r * 2.2), -1, 1) end
for _ = 1, 10 / DT do keep(a, ia, math.pi); keep(b, ib, math.pi); ShipSim.step(a, ia, sea, wind, DT); ShipSim.step(b, ib, sea, wind, DT) end
b.x, b.z = a.x + GAP, a.z + 4
local t0
local shots = {}
local function lay(from, to, weapon, rise)
	-- lead and drop, as the aiming line shows them to a player
	local w = ShipConfig.Weapons[weapon]
	local dx, dz = to.x - from.x, to.z - from.z
	local gap = math.sqrt(dx * dx + dz * dz)
	local tof = gap / w.speed
	local pitch = math.atan((0.5 * w.gravity * tof * tof + (to.y + rise - from.y - 5.6)) / gap)
	return math.atan2(-dx, -dz) - from.yaw, pitch
end
local function fire(from, to, side, weapon, seed, rise)
	local yaw, pitch = lay(from, to, weapon, rise)
	local hull = ShipConfig.Hulls[from == b and "WhiteOak" or "Jaeger"]
	local was = hull.batteries[side].weapon
	hull.batteries[side].weapon = weapon
	assert(Gun.allowed(from == b and "WhiteOak" or "Jaeger", side, yaw, pitch), "aim out of the arc")
	for _, p in Gun.volley(from, side, yaw, pitch, seed) do
		table.insert(shots, { p = p, from = from, to = to, w = weapon })
		print(string.format("S %.4f %.3f %.3f %.3f %.3f %.3f %.3f %.2f %s %s %d", p.born, p.x, p.y, p.z, p.vx, p.vy, p.vz, p.g, weapon, from == a and "a" or "b", p.mount))
	end
	hull.batteries[side].weapon = was
end
-- { earliest, from, to, side, weapon, seed, height aimed at, bolts wanted on target }: a good gunner waits for the roll
local plan = { { 5.0, a, b, "port", "RibBow", 11, 4, 5 }, { 9.0, b, a, "starboard", "RibBow", 5, 4, 3 }, { 13.0, a, b, "port", "OilBolt", 3, 5, 5 }, { 18.0, a, b, "port", "RibBow", 21, 4, 5 } }
local function good(p)
	local from, to = ShipSim.copy(p[2]), ShipSim.copy(p[3])
	local yaw, pitch = lay(from, to, p[5], p[7])
	local hull = ShipConfig.Hulls[p[2] == b and "WhiteOak" or "Jaeger"]
	local was = hull.batteries[p[4]].weapon
	hull.batteries[p[4]].weapon = p[5]
	local list = Gun.allowed(p[2] == b and "WhiteOak" or "Jaeger", p[4], yaw, pitch) and Gun.volley(from, p[4], yaw, pitch, p[6]) or {}
	hull.batteries[p[4]].weapon = was
	local n, calm = 0, { sail = 1.4, rudder = 0, brace = false }
	for _ = 1, 2 / DT do
		ShipSim.step(to, calm, sea, wind, DT)
		for k = #list, 1, -1 do
			local x, y, z = Gun.at(list[k], to.t)
			if to.t > list[k].born and Gun.hitShip(list[k], to.t - DT, to.t, to) then n += 1; table.remove(list, k)
			elseif y < sea.height(x, z, to.t) then table.remove(list, k) end
		end
	end
	return n
end
for i = 0, 25 / DT do
	local t = i * DT
	ia.sail = t > 18.5 and 0.5 or 1.4
	ib.sail = 1.6
	ia.brace = t > 8.6 and t < 11.4
	keep(a, ia, math.pi + (t > 19 and -0.25 or 0)); keep(b, ib, math.pi - (t > 14.5 and 0.35 or 0))
	ShipSim.step(a, ia, sea, wind, DT); ShipSim.step(b, ib, sea, wind, DT)
	for _, p in plan do
		if not p.done and t >= p[1] and (good(p) >= p[8] or t > p[1] + 3) then
			p.done = true
			fire(p[2], p[3], p[4], p[5], p[6], p[7])
		end
	end
	for k = #shots, 1, -1 do
		local sh = shots[k]
		if a.t > sh.p.born then
			local sec, hx, hy, hz = Gun.hitShip(sh.p, a.t - DT, a.t, sh.to)
			local x, y, z = Gun.at(sh.p, a.t)
			if sec then
				local d = sh.to == a and da or db
				local w = ShipConfig.Weapons[sh.w]
				Dmg.hit(d, { amount = w.damage, kind = "bolt", section = sec, sail = w.sailDamage, burn = w.burn, brace = sh.to.brace }, a.t)
				print(string.format("H %.4f %s %.3f %.3f %.3f %s %.4f", a.t, sh.to == a and "a" or "b", hx, hy, hz, sh.w, sh.p.born))
				table.remove(shots, k)
			elseif y < sea.height(x, z, a.t) then
				print(string.format("P %.4f %.3f %.3f %.3f %s %.4f", a.t, x, y, z, sh.w, sh.p.born))
				table.remove(shots, k)
			end
		end
	end
	Dmg.tick(da, DT, a.t); Dmg.tick(db, DT, a.t); Dmg.mods(da, a.mods); Dmg.mods(db, b.mods)
	local yaw, pitch = lay(a, b, "RibBow", 4)
	print(string.format("A %.4f %.4f %.4f", a.t, yaw, pitch))
	for n, s in { a, b } do
		print(string.format("%s %.4f %.3f %.3f %.3f %.5f %.5f %.5f %.3f %.3f %.3f %.3f %.2f %.3f %.2f", n == 1 and "F" or "G", s.t, s.x, s.y, s.z, s.yaw, s.pitch, s.roll, s.u, s.sail, s.rudder, s.slam, s.wet, n == 1 and s.brace or 0, n == 1 and da.health / da.maxHealth or db.health / db.maxHealth))
	end
end


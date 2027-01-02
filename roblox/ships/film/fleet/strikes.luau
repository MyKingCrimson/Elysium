-- Purpose: finds the moments in a storm at which a hull's bow strikes hardest, for the film. Offline only; run beside splash.luau.
-- args: hull rough speed
local v = { ... }
local id, rough, speed = v[1], tonumber(v[2]), tonumber(v[3])
local Sea = require("./run/Sea") local Sim = require("./ships/ShipSim") local Config = require("./ships/ShipConfig")
Sea.setClock(0, 1) Sea.setRough(rough, rough, 0, 1)
local plain = { height = function(x, z, t) return (Sea.height(x, z, t)) end, ground = function() return -500 end }
local hull, best = Config.Hulls[id], {}
for k = 0, 15 do
	local a = k * math.pi / 8 + 0.15 -- the film's yaw
	local c, n = math.cos(a), math.sin(a)
	local s = Sim.new(id, -14848, 1792, a + math.pi * 1.5, 40) s.y = Sea.height(s.x, s.z, 40)
	local before, air = 0, 0
	for f = 1, 30 * 90 do
		Sim.step(s, { sail = 1, rudder = 0, brace = false }, plain, { x = c, z = -n, strength = 0.5 }, 1 / 30)
		s.yaw, s.r, s.w, s.u = a + math.pi * 1.5, 0, 0, speed
		s.x, s.z = -14848 + c * speed * (s.t - 40), 1792 - n * speed * (s.t - 40)
		local x, y, z = Sim.toWorld(s, 0, 0, -hull.length * 0.42)
		local sunk = Sea.height(x, z, s.t) - y
		local rate = (sunk - before) * 30 before = sunk
		air = sunk < -hull.draft and 1.2 or math.max(air - 1 / 30, 0)
		if f > 300 and sunk > 0 and rate > 8 then table.insert(best, { rate * (1 + air), a, s.t, s.x, s.z, sunk, air }) end
	end
end
table.sort(best, function(p, q) return p[1] > q[1] end)
local shown = {}
for _, b in best do
	local new = true
	for _, l in shown do if l[2] == b[2] and math.abs(l[3] - b[3]) < 5 then new = false end end
	if new then
		table.insert(shown, b)
		print(("%s force %.0f yaw %.3f t %.1f x %.0f z %.0f deep %.1f bow was out %s"):format(id, b[1], b[2], b[3], b[4], b[5], b[6], tostring(b[7] > 0)))
		if #shown > 11 then break end
	end
end

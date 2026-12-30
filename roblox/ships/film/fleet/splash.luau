-- The ship of a film scene on the game's own floating code, as film/night/ride.luau, and the water she throws up (ShipSplash). Run from the folder that holds run/ (the sea) and ships/.
-- args: x z yaw speed t0 seconds rough [hull] [quality] -> lines: P frame y rise dip slam dig port star wash | C corners (x y z u v a each, from the start of the scene) | E seconds x y z ox oz speed share mist | F faces | T w h picture as hex
local v = {} for i, s in { ... } do v[i] = tonumber(s) or s end
local Sea = require("./run/Sea") local Sim = require("./ships/ShipSim") local Splash = require("./ships/ShipSplash") local C = require("./ships/ShipConfig").Splash
Sea.setClock(0, 1) Sea.setRough(v[7], v[7], 0, 1)
local dt, early = 1 / 120, 12
local yaw, c, n, id = v[3] + math.pi * 1.5, math.cos(v[3]), math.sin(v[3]), v[8] or "Jaeger"
local s = Sim.new(id, v[1] - c * v[4] * early, v[2] + n * v[4] * early, yaw, v[5] - early)
s.y = Sea.height(s.x, s.z, s.t)
local sea = { height = function(x, z, t) return (Sea.height(x, z, t)) end, ground = function() return -500 end }
local water = Splash.new(id, v[9] or 3)
local steps = 0
local face = {} for _, f in water.faces do table.insert(face, (f[1] - 1) .. " " .. (f[2] - 1) .. " " .. (f[3] - 1)) end
print("F " .. table.concat(face, " "))
local w, h = C.Picture[1], C.Picture[2]
local picture, hex = Splash.paint(w, h), {}
for i = 0, w * h - 1 do hex[i + 1] = ("%08x"):format(bit32.byteswap(buffer.readu32(picture, i * 4))) end
print("T " .. w .. " " .. h .. " " .. table.concat(hex))
for f = -early * 24, v[6] * 24 + 24 do
	local x0, y0, z0 = Sim.toWorld(s, 0, 0, 0)
	local _, bow = Sim.toWorld(s, 0, 0, -1)
	local _, right = Sim.toWorld(s, 1, 0, 0)
	local p = math.asin(bow - y0)
	water:step(s, function(x, z) return (Sea.height(x, z, s.t)) end, s.t, 1 / 24)
	print(("P %d %.4f %.5f %.5f %.3f %.3f %.3f %.3f %.3f"):format(f, y0, p, -math.asin(math.clamp((right - y0) / math.cos(p), -1, 1)), s.slam, s.dig, water.port, water.star, water.wash))
	for _, e in water.events do
		print(("E %.4f %.2f %.2f %.2f %.3f %.3f %.2f %.3f %d"):format(f / 24, e.x - v[1], e.y, e.z - v[2], e.ox, e.oz, e.speed, e.share, e.mist and 1 or 0))
	end
	if f >= 0 then
		water:lay()
		local out = {}
		for i = 1, water.corners do out[i] = ("%.2f %.2f %.2f %.4f %.3f %.3f"):format(water.x[i] - v[1], water.y[i], water.z3[i] - v[2], water.u[i], water.v[i], water.a[i]) end
		print("C " .. table.concat(out, " "))
	end
	for _ = 1, 5 do
		Sim.step(s, { sail = 1, rudder = 0, brace = false }, sea, { x = c, z = -n, strength = 0.5 }, dt)
		steps += 1
		local at = steps * dt - early
		s.x, s.z, s.yaw, s.r, s.w, s.u = v[1] + c * v[4] * at, v[2] - n * v[4] * at, yaw, 0, 0, v[4]
	end
end

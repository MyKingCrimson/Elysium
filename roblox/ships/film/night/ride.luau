-- The ship of a film scene on the game's own floating code (ShipSim), held on the straight line the scene gives it. Run from the folder that holds run/ (the sea) and ships/ (ShipConfig, ShipSim).
-- args: x z yaw speed t0 seconds rough [hull] -> a line for each 1/24 s: height, rise of the bow, dip of the starboard side (radians), slam, dig
local v = {} for i, s in { ... } do v[i] = tonumber(s) or s end
local Sea = require("./run/Sea") local Sim = require("./ships/ShipSim")
Sea.setClock(0, 1) Sea.setRough(v[7], v[7], 0, 1)
local dt, early = 1 / 120, 12
local yaw, c, n = v[3] + math.pi * 1.5, math.cos(v[3]), math.sin(v[3])
local s = Sim.new(v[8] or "Jaeger", v[1] - c * v[4] * early, v[2] + n * v[4] * early, yaw, v[5] - early)
s.y = Sea.height(s.x, s.z, s.t)
local sea = { height = function(x, z, t) return (Sea.height(x, z, t)) end, ground = function() return -500 end }
local steps = 0
for f = -early * 24, v[6] * 24 + 24 do
	if f >= 0 then
		local x0, y0, z0 = Sim.toWorld(s, 0, 0, 0)
		local _, bow = Sim.toWorld(s, 0, 0, -1)
		local _, right = Sim.toWorld(s, 1, 0, 0)
		local p = math.asin(bow - y0)
		print(("%.4f %.5f %.5f %.3f %.3f"):format(y0, p, -math.asin(math.clamp((right - y0) / math.cos(p), -1, 1)), s.slam, s.dig))
	end
	for _ = 1, 5 do
		Sim.step(s, { sail = 1, rudder = 0, brace = false }, sea, { x = c, z = -n, strength = 0.5 }, dt)
		steps += 1
		local at = steps * dt - early
		s.x, s.z, s.yaw, s.r, s.w, s.u = v[1] + c * v[4] * at, v[2] - n * v[4] * at, yaw, 0, 0, v[4]
	end
end

-- Finds when a hull's bow falls hardest in a storm: args hull speed yaw. Prints the strongest blows with her pitch around them.
local v = {...} local id, speed, a = v[1], tonumber(v[2]), tonumber(v[3])
local Sea = require("./run/Sea") local Sim = require("./ships/ShipSim") local Wash = require("./ships/ShipWash")
Sea.setClock(0, 1) Sea.setRough(1.4, 1.4, 0, 1)
local sea = { height = function(x, z, t) return (Sea.height(x, z, t)) end, ground = function() return -500 end }
local c, n = math.cos(a), math.sin(a)
local s = Sim.new(id, -14848, 1792, a + math.pi * 1.5, 40) s.y = Sea.height(s.x, s.z, 40)
local w = Wash.new(id, 0) local P, B, best = {}, {}, {}
for f = 1, 24 * 80 do
	w:step(s, function(x, z) return Sea.height(x, z, s.t), x, z end, 1 / 24)
	local top = 0 for _, p in w.push do top = math.max(top, p) end
	P[f], B[f] = s.pitch, top
	table.insert(best, { top, f, s.t, s.x, s.z })
	for _ = 1, 5 do Sim.step(s, { sail = 1, rudder = 0, brace = false }, sea, { x = c, z = -n, strength = 0.5 }, 1 / 120)
		s.yaw, s.r, s.w, s.u = a + math.pi * 1.5, 0, 0, speed s.x = -14848 + c * speed * (s.t - 40) s.z = 1792 - n * speed * (s.t - 40) end
end
table.sort(best, function(p, q) return p[1] > q[1] end)
local last = {}
for _, b in best do local ok = #last < 6 and b[2] > 100 and b[2] < 1700 for _, l in last do if math.abs(l - b[2]) < 72 then ok = false end end
	if ok then table.insert(last, b[2]) local lo, hi = 9, -9 for q = b[2] - 90, b[2] + 90 do lo = math.min(lo, P[q]) hi = math.max(hi, P[q]) end
		print(("%s yaw %.3f push %.0f t %.1f x %.0f z %.0f  pitch %.0f..%.0f"):format(id, a, b[1], b[3], b[4], b[5], math.deg(lo), math.deg(hi))) end end

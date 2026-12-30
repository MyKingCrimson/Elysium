-- Sails a hull round the compass for ninety seconds and lists the hardest strikes of her bow. Run beside splash.luau. args: hull rough speed Needs film/whirl/ShipSplash.lua copied into ships/.
local v = {...} local id, rough, speed = v[1], tonumber(v[2]), tonumber(v[3])
local Sea = require("./run/Sea") local Sim = require("./ships/ShipSim") local Splash = require("./ships/ShipSplash")
Sea.setClock(0, 1) Sea.setRough(rough, rough, 0, 1)
local sea = { height = function(x, z, t) return (Sea.height(x, z, t)) end, ground = function() return -500 end }
local best = {}
for k = 0, 7 do
	local a = k * math.pi / 4 + .15 local c, n = math.cos(a), math.sin(a)
	local s = Sim.new(id, -14848, 1792, a + math.pi * 1.5, 40) s.y = Sea.height(s.x, s.z, 40)
	local w = Splash.new(id, 3) local big, hi = 0, {}
	for f = 1, 24 * 90 do
		w:step(s, function(x, z) return (Sea.height(x, z, s.t)) end, s.t, 1 / 24)
		local top, at = 0, 0 for _, q in w.sides do for i, h in q.h do if h > top then top, at = h, q.turn end end end
		hi[f] = top for _, e in w.events do if e.mist then big += 1 end end
		if top > 0 and f > 100 then table.insert(best, { top, a, s.t, s.x, s.z, at }) end
		for _ = 1, 5 do Sim.step(s, { sail = 1, rudder = 0, brace = false }, sea, { x = c, z = -n, strength = 0.5 }, 1 / 120)
			s.yaw, s.r, s.w, s.u = a + math.pi * 1.5, 0, 0, speed s.x = -14848 + c * speed * (s.t - 40) s.z = 1792 - n * speed * (s.t - 40) end
	end
	table.sort(hi) print(("%s yaw %.2f  median %.1f  p90 %.1f  p98 %.1f  max %.1f  mists/min %.0f"):format(id, a, hi[#hi // 2], hi[#hi * 9 // 10], hi[#hi * 98 // 100], hi[#hi], big / 1.5))
end
table.sort(best, function(a, b) return a[1] > b[1] end)
local last = {} local shown = 0
for _, b in best do local ok = true for _, l in last do if l[2] == b[2] and math.abs(l[3] - b[3]) < 4 then ok = false end end
	if ok then table.insert(last, b) shown += 1 print(("  %.1f yaw %.3f t %.1f x %.0f z %.0f side %d"):format(b[1], b[2], b[3], b[4], b[5], b[6])) if shown > 6 then break end end end

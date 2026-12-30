-- Sails a hull under her own way through a storm and prints how much she leaps and how often the sea stands over her deck. Run beside splash.luau.
-- args: air weight, deep damping, then hulls
local v = {...}
local Sea = require("./run/Sea") local Sim = require("./ships/ShipSim") local Config = require("./ships/ShipConfig")
Config.Sim.AirWeight, Config.Sim.Deep = tonumber(v[1]), tonumber(v[2])
Sea.setClock(0, 1) Sea.setRough(1, 1, 0, 1)
local sea = { height = function(x, z, t) return (Sea.height(x, z, t)) end, ground = function() return -500 end }
for k = 3, #v do
	local id, hull = v[k], Config.Hulls[v[k]] local clear, long, now, over, bow, n, gap = 0, 0, 0, 0, 0, 0, 0
	for h = 0, 7 do
		local a = h * math.pi / 4 + .15 local s = Sim.new(id, -14848, 1792, a, 40) s.y = Sea.height(s.x, s.z, 40)
		for f = 1, 30 * 60 do
			Sim.step(s, { sail = 3, rudder = 0, brace = false }, sea, { x = math.cos(a), z = -math.sin(a), strength = 1 }, 1 / 30) s.yaw, s.r, s.w = a, 0, 0
			if f > 150 then n += 1
				local low = 1e9 for i = -4, 4 do local x, y, z = Sim.toWorld(s, 0, -hull.draft * .6, i * hull.length * .09) low = math.min(low, y - Sea.height(x, z, s.t)) end
				if low > 0 then clear += 1 now += 1 / 30 long = math.max(long, now) gap = math.max(gap, low) else now = 0 end
				local x, y, z = Sim.toWorld(s, 0, hull.deck, 0) if Sea.height(x, z, s.t) > y then over += 1 end
				x, y, z = Sim.toWorld(s, 0, hull.deck, -hull.length * .35) if Sea.height(x, z, s.t) > y then bow += 1 end
			end
		end
	end
	print(("%-10s in the air %4.1f%%  longest %.1f s  highest %4.1f   sea over her waist %4.1f%%  over her bow %4.1f%%"):format(id, clear / n * 100, long, gap, over / n * 100, bow / n * 100))
end

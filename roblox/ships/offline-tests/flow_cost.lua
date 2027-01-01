-- Run from roblox/ships: luau offline-tests/flow_cost.lua (as a player's machine runs it) or luau --codegen. What the water round one hull costs a step, by quality, at sea and at the wharf. The drawn sea costs extra and is counted in questions.
local C, Sim, Water = require("../ShipConfig"), require("../ShipSim"), require("../HullWater")
local Sea = require("./sea_standin")
local DT = 1 / 30
local function sail(id, kind, level, speed)
	local sea = Sea.make(kind) sea.ground = function() return -900 end
	local s = Sim.new(id, 15000, -9000, math.pi, 0) s.sail = speed s.u = C.Hulls[id].speed * C.Sails[speed].speed s.y = sea.height(s.x, s.z, 0)
	local w, asked = Water.new(id, level), 0
	-- the real sea is straight between its corners; here one plane each call, so that only our own work is timed
	local y0, known = 0, {}
	local function drawn(x, z) asked += 1 return sea.height(x, z, s.t), x, z, 0.2, 0.4, 0.4 end
	local eye = { X = s.x + 60, Y = 30, Z = s.z + 60 }
	local a, b, worst, steps, ask = 0, 0, 0, 0, 0
	local t0 = os.clock() for _ = 1, 20000 do drawn(s.x, s.z) end local each = (os.clock() - t0) / 20000 asked = 0
	for i = 1, 600 do
		Sim.step(s, { sail = speed, rudder = 0, brace = false }, sea, { x = 0, z = 1, strength = 1 }, DT)
		if speed == 0 then s.x, s.z, s.u = 15000, -9000, 0 end
		local n = asked
		local t1 = os.clock() w:sea(s, drawn, DT) local t2 = os.clock() w:fly(eye, DT) local t3 = os.clock()
		if i > 120 then steps += 1 ask += asked - n local m = t2 - t1 - (asked - n) * each a += m b += t3 - t2 worst = math.max(worst, m + t3 - t2) end
	end
	return a / steps * 1000, b / steps * 1000, worst * 1000, ask / steps
end
for _, id in { "Ironside", "Longship", "Bulwark" } do
	for level = 0, 3 do
		for _, how in { { "calm", 0 }, { "storm", 3 } } do
			local a, b, w, ask = sail(id, how[1], level, how[2])
			print(("%-9s quality %d %-5s strip %.2f + thrown %.2f ms, worst %.2f, %d questions to the sea"):format(id, level, how[1], a, b, w, ask))
		end
	end
end

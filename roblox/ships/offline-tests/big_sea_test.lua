-- Purpose: every hull at full sail for a minute on the sea's real waves plus one great wave: never lost, never stalled, never over. Offline only.
-- Dependencies: a copy of the sea code as film/sea/ (see README). Run from roblox/ships: luau -O2 offline-tests/big_sea_test.lua [-a orchard|storm|south|north]
-- Public: none; prints one line a sea and hull, then ALL OK or stops with an error.
local ShipConfig = require("../ShipConfig")
local ShipSim = require("../ShipSim")
local realSea = require("../film/real_sea")
local DT = ShipConfig.Sim.Step
local SEAS = { { "orchard", -15500, 2000, 1.5 }, { "storm", -20000, -6000, 1.5 }, { "south", 4000, 17500, 1 }, { "north", 0, -18000, 1 } }
local only = (...) -- one sea by name, so that the four can run side by side
local wind = { x = 0.35, z = 0.937, strength = 1.2 }
for _, place in SEAS do
	if only and place[1] ~= only then
		continue
	end
	for hull in ShipConfig.Hulls do
		local roll, pitch, slowest, jerk, leap = 0, 0, math.huge, 0, 0
		for _, yaw in { math.pi, 0, math.pi / 2 } do
			local sea = realSea(place[2], place[3], place[4], { x = 0, z = 1200, dx = 0, dz = -1, t0 = 104, t1 = 190, radius = 290, height = 114, speed = 30 })
			local s = ShipSim.new(hull, 0, 0, yaw, 100)
			s.y = sea.height(0, 0, 100) -- afloat from the start, not dropped into a trough
			local dy = 0
			local input = { sail = 3, rudder = 0, brace = false }
			for step = 1, 60 / DT do
				local off = (yaw - s.yaw + math.pi) % (2 * math.pi) - math.pi
				input.rudder = math.clamp(-(off * 2.4 - s.r * 2.2), -1, 1)
				local p0, r0, y0 = s.pitch, s.roll, s.y
				ShipSim.step(s, input, sea, wind, DT)
				jerk, leap = math.max(jerk, math.abs(s.pitch - p0), math.abs(s.roll - r0)), step > 2 and math.max(leap, math.abs(s.y - y0 - dy)) or leap
				dy = s.y - y0
				assert(s.y == s.y and s.u == s.u, hull .. " lost its numbers")
				roll, pitch = math.max(roll, math.abs(s.roll)), math.max(pitch, math.abs(s.pitch))
				if step > 5 / DT then slowest = math.min(slowest, s.u) end
			end
		end
		print(string.format("%-8s %-9s roll %2.0f pitch %2.0f slowest %2.0f studs/s, in one step at most %.1f degrees and %.2f studs more than the step before", place[1], hull, math.deg(roll), math.deg(pitch), slowest, math.deg(jerk), leap))
		assert(jerk < math.rad(ShipConfig.Hulls[hull].length < 30 and 4.5 or 4) and leap < 0.8, hull .. " jumped: nobody could stand on her deck")
		assert(slowest > 0, hull .. " was stopped by a wave")
		assert(roll < ShipConfig.Sim.Capsize, hull .. " went over")
	end
end
print("ALL OK")

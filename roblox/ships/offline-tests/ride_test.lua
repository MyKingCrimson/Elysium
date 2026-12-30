-- Purpose: how each hull lies in the sea's real gale: long ships bridge the waves and drive their bow under, their waist stays above water; small ones climb every wave. Offline only.
-- Dependencies: a copy of the sea code as film/sea/ (see README). Run from roblox/ships: luau -O2 offline-tests/ride_test.lua
-- Public: none; prints one line a hull, then ALL OK or stops with an error.
local C = require("../ShipConfig")
local Sim = require("../ShipSim")
local realSea = require("../film/real_sea")
local DT = C.Sim.Step
for _, id in C.HullOrder do
	local hull, sea = C.hull(id), realSea(-20000, -6000, 1.5)
	local s = Sim.new(id, 0, 0, math.pi, 100)
	s.y = sea.height(0, 0, 100)
	local steps, waist, bow, out, deepest, least, top = 0, 0, 0, 0, 0, 0, 0
	for i = 1, 90 / DT do
		local off = (math.pi - s.yaw + math.pi) % (2 * math.pi) - math.pi
		Sim.step(s, { sail = 3, rudder = math.clamp(-(off * 2.4 - s.r * 2.2), -1, 1), brace = false }, sea, { x = 0.35, z = 0.937, strength = 1.2 }, DT)
		if i > 150 then
			steps += 1
			least, top = math.min(least, s.pitch), math.max(top, s.pitch)
			local function under(y, share) -- how far the sea stands over a place along her middle line
				local wx, wy, wz = Sim.toWorld(s, 0, y, share * hull.length)
				return sea.height(wx, wz, s.t) - wy
			end
			local most = math.max(under(hull.deck, -0.25), under(hull.deck, 0), under(hull.deck, 0.25))
			deepest = math.max(deepest, most)
			waist += most > 0 and 1 or 0
			bow += under(hull.deck, -0.45) > 0 and 1 or 0
			out += under(-hull.draft, -0.45) < 0 and 1 or 0
		end
	end
	waist, bow, out = waist / steps * 100, bow / steps * 100, out / steps * 100
	print(string.format("%-11s %3d studs: the sea over her waist %4.1f%% of the time, at most %4.1f studs; her bow under %4.1f%%, clear of the water %4.1f%%; she tips from %.0f to %.0f degrees", id, hull.length, waist, deepest, bow, out, math.deg(least), math.deg(top)))
	assert(waist < 20, id .. " wallows: the sea stands over her deck")
	assert(hull.length < 125 or bow < 15, id .. " buries her foreship: her deck may go awash, no more")
	assert(hull.length < 125 or out > 5 and math.deg(top - least) > 20, id .. " glides: a great ship has to work in such a sea")
	assert(hull.length < 125 or math.deg(top - least) < 60, id .. " tips like a boat")
end
print("ALL OK")

-- Run: luau offline-tests/sim_test.lua (from roblox/ships)
local ShipConfig = require("../ShipConfig")
local ShipSim = require("../ShipSim")
local Sea = require("./sea_standin")
local DT = ShipConfig.Sim.Step
local wind = { x = -0.3, z = -0.954, strength = 1 }
local function run(s, sea, secs, input, each)
	for i = 1, math.floor(secs / DT) do
		local inp = type(input) == "function" and input(s, i * DT) or input
		ShipSim.step(s, inp, sea, wind, DT)
		assert(s.x == s.x and s.y == s.y and s.pitch == s.pitch and s.roll == s.roll, "NaN")
		if each then each(s, i * DT) end
	end
end
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name .. "  " .. (note or "")); if not ok then error(name) end end

for _, id in ShipConfig.HullOrder do
	local h = ShipConfig.Hulls[id]
	local flat = { height = function() return 0 end, ground = function() return -200 end }
	local s = ShipSim.new(id, 0, 0, 0, 0)
	run(s, flat, 30, { sail = 0, rudder = 0, brace = false })
	check(id .. " floats a little below its drawn waterline", math.abs(s.y + (h.sit or ShipConfig.Sim.Sit) * h.draft) < 0.2 and math.abs(s.pitch) < 0.01, string.format("y %.2f", s.y))
	local t90
	run(s, flat, 40, { sail = 3, rudder = 0, brace = false }, function(st, t) if not t90 and st.u > h.speed * 0.9 then t90 = t end end)
	local full = s.u
	local function circle(sail)
		local c = ShipSim.new(id, 0, 0, 0, 0)
		run(c, flat, 25, { sail = sail, rudder = 0, brace = false })
		local yaw0, secs = c.yaw, 0
		run(c, flat, 60, { sail = sail, rudder = 1, brace = false }, function(st, t) if secs == 0 and math.abs(st.yaw - yaw0) > math.pi then secs = t end end)
		return secs, c.u / math.abs(c.r)
	end
	local s1, r1 = circle(1); local s3, r3 = circle(3)
	check(id .. " turns tighter under battle sail", r1 < r3, string.format("full %.0f studs/s, 90%% after %.1f s; half circle battle %.1f s r %.0f, full %.1f s r %.0f", full, t90 or -1, s1, r1, s3, r3))
	for _, kind in { "rough", "storm" } do
		local sea = Sea.make(kind)
		local head = ShipSim.new(id, 0, 0, math.pi, 0) -- into the waves
		local mp, mr, slams, last, air = 0, 0, 0, 0, 0
		run(head, sea, 120, function(_, t) return { sail = 3, rudder = math.sin(t / 9) * 0.6, brace = false } end, function(st)
			mp = math.max(mp, math.abs(st.pitch)); mr = math.max(mr, math.abs(st.roll)); if st.slam > last + 0.1 then slams += 1 end; last = st.slam; if st.wet < 0.5 then air += DT end end)
		check(id .. " survives " .. kind, mr < 1.0 and mp < 0.95, string.format("pitch %.0f roll %.0f deg, %d slams, %.1f s half out, ends at %.0f studs/s", math.deg(mp), math.deg(mr), slams, air, head.u))
	end
end
-- server and helm agree when they get the same inputs
local sea = Sea.make("rough")
local a, b = ShipSim.new("Jaeger", 0, 0, 1, 0), ShipSim.new("Jaeger", 0, 0, 1, 0)
local inp = function(_, t) return { sail = 3, rudder = math.sin(t), brace = false } end
run(a, sea, 60, inp); run(b, sea, 60, inp)
check("same inputs, same ship", a.x == b.x and a.roll == b.roll)
-- a late start of the server's state heals: heave and roll of a wrong copy converge
b.y += 6; b.roll += 0.3; b.pitch -= 0.2
run(a, sea, 8, inp); run(b, sea, 8, inp)
b.y += sea.height(a.x, a.z, a.t) - sea.height(b.x, b.z, b.t) -- they no longer lie in quite the same place on the wave
check("a wrong float state heals by itself", math.abs(a.y - b.y) < 1.5 and math.abs(a.roll - b.roll) < 0.04, string.format("after 8 s: %.2f studs, %.3f rad", a.y - b.y, a.roll - b.roll))
-- tide leaves it on the sand and lifts it again
local level = 0
local shore = { height = function() return level end, ground = function() return -5.5 end }
local c = ShipSim.new("Longship", 0, 0, 0, 0)
run(c, shore, 10, { sail = 0, rudder = 0, brace = false }); check("longship floats over the sand", not c.aground)
run(c, shore, 60, { sail = 0, rudder = 0, brace = false }, function() level -= 0.1 * DT * 1.5 end)
check("falling tide leaves it on the sand", c.aground, string.format("y %.2f, water %.2f", c.y, level))
run(c, shore, 20, { sail = 3, rudder = 0, brace = false }); check("no sailing over sand", c.u < 3, string.format("%.1f studs/s", c.u))
run(c, shore, 60, { sail = 0, rudder = 0, brace = false }, function() level += 0.1 * DT * 1.5 end); check("the tide lifts it off", not c.aground)
-- cost
local t0 = os.clock(); local s = ShipSim.new("Jaeger", 0, 0, 0, 0); run(s, sea, 200, { sail = 3, rudder = 0.2, brace = false })
print(string.format("cost: %.1f microseconds a step (stand-in sea, plain interpreter)", (os.clock() - t0) / (200 / DT) * 1e6))

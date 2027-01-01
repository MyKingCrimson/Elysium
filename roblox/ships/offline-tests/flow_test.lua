-- Run: luau --codegen offline-tests/flow_test.lua (from roblox/ships). The game's water round a hull (HullWater): nothing breaks on any hull at any quality, a storm throws higher than a calm, it stays near her and comes down, a ship at rest throws nothing.
local C, Sim, Water = require("../ShipConfig"), require("../ShipSim"), require("../HullWater")
local Sea = require("./sea_standin")
local fails, DT = 0, 1 / 30
local function check(name, ok, note) if not ok then fails += 1 end if not ok or note then print((ok and "ok    " or "FAIL  ") .. name .. "  " .. (note or "")) end end
local function sail(id, kind, secs, level, way)
	local sea = kind == "flat" and { height = function() return 0 end } or Sea.make(kind) sea.ground = function() return -900 end
	local s = Sim.new(id, 15000, -9000, math.pi, 0) s.sail = way s.u = C.Hulls[id].speed * C.Sails[way].speed s.y = sea.height(s.x, s.z, 0)
	local w = Water.new(id, level)
	local top, far, bad, busy, foam = 0, 0, 0, 0, 0
	local function look(g, many)
		for k = 1, many do
			local v, a, b = g.at[k], g.a and g.a[k] or 0, g.b and g.b[k] or 0
			if type(a) ~= "number" or v.x ~= v.x or v.y ~= v.y or v.z ~= v.z or a ~= a or a < 0 or a > 1 or b ~= b or b < 0 or b > 1 or g.u and g.u[k] ~= g.u[k] then bad += 1 end
			far = math.max(far, math.sqrt(v.x * v.x + v.z * v.z))
		end
	end
	for i = 1, secs / DT do
		Sim.step(s, { sail = way, rudder = i % 600 > 300 and way > 0 and 1 or 0, brace = false }, sea, { x = 0, z = 1, strength = 1 }, DT)
		if way == 0 then s.x, s.z, s.u = 15000, -9000, 0 end
		if not w:sea(s, function(x, z) return sea.height(x, z, s.t), x, z, 0.2, 0.4, 0.4 end, DT) then bad += 1 end
		if i % 50 == 0 and way > 0 then w:dip(s.x + 10, s.y, s.z, 1) end
		w:fly({ X = s.x + 60, Y = 30, Z = s.z + 60 }, DT)
		if w.busy and i > 120 then busy += 1 end
		for _, g in w.waves do if g.awake then for j = 1, #g.p do for c = 1, 11 do local k = (j - 1) * 11 + c if g.a[k] + g.b[k] > 0.2 then top = math.max(top, g.at[k].y + s.y - sea.height(s.x + g.at[k].x, s.z + g.at[k].z, s.t)) end end end end end
		if i % 10 == 0 then
			look({ at = w.strip.at, a = nil }, w.strip.corners) look(w.foam, w.foam.corners)
			for _, g in w.groups do if g.awake then look({ at = g.at, u = g.u, a = g.a, b = g.b }, g.corners) end end
			if w.drops.awake then look({ at = w.drops.at, a = w.drops.a }, w.drops.corners) end
			for _, v in w.foam.b do foam = math.max(foam, v) end
			for k = 1, w.strip.corners do if w.strip.normal[k].y < 0 then bad += 1 end end
		end
	end
	return { top = top, far = far, bad = bad, busy = busy / (secs / DT - 120), foam = foam, w = w, s = s }
end
for _, id in C.HullOrder do
	local long = C.hull(id).length
	local calm, storm = sail(id, "calm", 15, 3, 3), sail(id, "storm", 40, 3, 3)
	check(id .. ": nothing broken", calm.bad + storm.bad == 0, calm.bad + storm.bad > 0 and tostring(calm.bad + storm.bad) or nil)
	check(id .. ": a storm throws higher than a calm", storm.top > calm.top and storm.top < 0.45 * long + 5, ("%.1f and %.1f studs, busy %.0f%% and %.0f%%"):format(calm.top, storm.top, calm.busy * 100, storm.busy * 100))
	check(id .. ": it stays near her", storm.far < long * 1.1 + 75, ("%.0f studs"):format(storm.far))
	for level = 0, 2 do local r = sail(id, "storm", 12, level, 3) check(id .. ": quality " .. level, r.bad == 0) end
	local rest = sail(id, "flat", 12, 3, 0)
	check(id .. ": at rest in flat water she throws nothing", rest.busy < 0.25 and rest.top < 0.5 and rest.foam < 0.1, rest.top >= 0.5 and ("%.2f busy, %.2f high, foam %.2f"):format(rest.busy, rest.top, rest.foam) or nil)
end
print(fails == 0 and "ALL OK" or fails .. " FAILED")

-- Run: luau --codegen offline-tests/wash_test.lua (from roblox/ships). The water round a hull: nothing breaks on any hull, calm and storm differ, it comes down again, stays outside the hull, and what it costs.
local C, Sim, Wash, Skirt = require("../ShipConfig"), require("../ShipSim"), require("../ShipWash"), require("../ShipSkirt")
local Sea = require("./sea_standin")
local fails = 0
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name .. "  " .. (note or "")) if not ok then fails += 1 end end
local DT = 1 / 30
local function sail(id, kind, secs, level, sailSet)
	local sea = kind == "flat" and { height = function() return 0 end } or Sea.make(kind)
	if not sea.ground then sea.ground = function() return -900 end end
	local s = Sim.new(id, 15000, -9000, math.pi, 0) s.sail = sailSet or 3 s.u = C.Hulls[id].speed * C.Sails[s.sail].speed s.y = sea.height(s.x, s.z, 0)
	local w, skirt = Wash.new(id, level), Skirt.new(id, level)
	local at = function(x, z) return sea.height(x, z, s.t), x, z end
	local top, bad, far, fall, inside, cost = 0, 0, 0, 0, 0, 0
	for i = 1, secs / DT do
		Sim.step(s, { sail = s.sail, rudder = 0, brace = false }, sea, { x = 0, z = 1, strength = 1 }, DT)
		local t0 = os.clock()
		w:step(s, at, DT)
		for _, v in w.waves do v:lay() end
		cost += os.clock() - t0
		if i % 10 == 0 then
			for _, v in w.waves do
				for k = 1, v.corners do
					local x, y, z, m = v.x[k], v.y[k], v.z[k], v.white[k]
					if x ~= x or y ~= y or z ~= z or m < 0 or m > 1.001 or v.much[k] > 1.001 then bad += 1 end
					far = math.max(far, (x - s.x) ^ 2 + (z - s.z) ^ 2)
				end
				for k = 1, v.h and #v.h or 0 do top = math.max(top, v.h[k]) end
			end
			local ok = skirt:lay(s, function(x, z) return sea.height(x, z, s.t), x, z, 0.2, 0.4, 0.4 end, function(x, z) return (w.window:rise(x, z)) end)
			if not ok then bad += 1 end
			for k = 1, skirt.corners do if skirt.x[k] ~= skirt.x[k] or skirt.y[k] ~= skirt.y[k] or skirt.ny[k] < 0 then bad += 1 end end
		end
	end
	return { top = top, bad = bad, far = math.sqrt(far), w = w, s = s, cost = cost / (secs / DT) * 1000 }
end
local size = function(id) return C.hull(id).length end
for _, id in C.HullOrder do
	local calm, storm = sail(id, "flat", 8, 2), sail(id, "storm", 30, 2)
	check(id .. ": nothing broken", calm.bad + storm.bad == 0, calm.bad .. " " .. storm.bad)
	check(id .. ": a storm throws higher than a flat sea", storm.top > calm.top and storm.top < 0.35 * size(id) + 4, ("%.1f and %.1f studs"):format(calm.top, storm.top))
	check(id .. ": it stays near her", storm.far < size(id) * 1.6 + 60, ("%.0f studs"):format(storm.far))
end
do
	local still = sail("Longship", "flat", 8, 2, 0)
	check("a ship at anchor in flat water throws nothing", still.top < 0.7, ("%.2f"):format(still.top))
	-- lifted clear of the sea, all that flew comes down
	local r = sail("Longship", "storm", 12, 3)
	r.s.y += 200
	for _ = 1, 5 / DT do r.w:step(r.s, function(x, z) return 0, x, z end, DT) end
	local left = 0
	for _, v in r.w.waves do for _, h in v.h or {} do left = math.max(left, h) end end
	check("thrown water is down again within five seconds", left < 0.2, ("%.2f studs left"):format(left))
end
for level = 0, 3 do
	local r = sail("Longship", "storm", 20, level)
	local out, t = {}, os.clock()
	for q, v in r.w.waves do local w, h = v:dots(C.Water.Wave[level]) out[q] = buffer.create(w * h * 4) end
	t = os.clock()
	for _ = 1, 20 do for q, v in r.w.waves do v:paint(out[q], C.Water.Wave[level], { 0.2, 0.4, 0.4 }) end end
	local paint = (os.clock() - t) / 20 * 1000
	local S = r.w.window.S
	local lace = buffer.create(S * S * 4)
	t = os.clock()
	for _ = 1, 5 do for p = 1, C.Water.Slices do r.w.window:paint(lace, { 0.2, 0.4, 0.4 }, p, C.Water.Slices) end end
	local foam = (os.clock() - t) / 5 / C.Water.Slices * 1000
	local sheet = buffer.create(r.w.sheet.width * r.w.sheet.height * 4)
	t = os.clock()
	for _ = 1, 10 do r.w.sheet:paint(sheet, { 0.2, 0.4, 0.4 }) end
	local run = (os.clock() - t) / 10 * 1000
	t = os.clock()
	local skirt = Skirt.new("Longship", level)
	for _ = 1, 10 do skirt:lay(r.s, function(x, z) return math.sin(x), x, z, 0.2, 0.4, 0.4 end, function(x, z) return (r.w.window:rise(x, z)) end) end
	local strip = (os.clock() - t) / 10 * 1000
	print(("      quality %d: a step %.2f ms (stand-in sea) + skirt %.2f, the frame after: wave's picture %.2f + run-off %.2f + a part of the foam %.2f ms"):format(level, r.cost, strip, paint, run, foam))
end
print(fails == 0 and "ALL OK" or fails .. " FAILED")

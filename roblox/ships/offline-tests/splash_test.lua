-- Run: luau offline-tests/splash_test.lua (from roblox/ships). The water a hull throws: heights by ship and sea, running aft, falling back, the flooded deck, the cost.
local C, Sim, Splash = require("../ShipConfig"), require("../ShipSim"), require("../ShipSplash")
local Sea = require("./sea_standin")
local fails = 0
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name .. "  " .. (note or "")) if not ok then fails += 1 end end
local DT = 1 / 30
local function sail(id, kind, secs, level, sailSet)
	local sea = kind == "flat" and { height = function() return 0 end, ground = function() return -900 end } or Sea.make(kind)
	if not sea.ground then sea.ground = function() return -900 end end
	local s = Sim.new(id, 0, 0, math.pi, 0) s.sail = sailSet or 3 s.u = C.Hulls[id].speed * C.Sails[s.sail].speed s.y = sea.height(0, 0, 0)
	local w = Splash.new(id, level or 3)
	local top, busy, bursts, mist, bad, wash, white, sumTop = 0, 0, 0, 0, 0, 0, 0, 0
	for i = 1, secs / DT do
		Sim.step(s, { sail = s.sail, rudder = 0, brace = false }, sea, { x = 0, z = 1, strength = 1 }, DT)
		w:step(s, function(x, z) return sea.height(x, z, s.t) end, s.t, DT)
		if w.busy then busy += 1 end
		local now = 0
		for _, side in w.sides do for _, h in side.h do now = math.max(now, h) if h ~= h or h < 0 then bad += 1 end end end
		top = math.max(top, now) sumTop += now
		for _, e in w.events do bursts += 1 if e.mist then mist += 1 end end
		wash, white = wash + w.wash * DT / secs, math.max(white, w.port, w.star)
	end
	w:lay(300, 60, 300)
	for i = 1, w.corners do if w.x[i] ~= w.x[i] or w.a[i] < 0 or w.a[i] > 1 then bad += 1 end end
	return { top = top, mean = sumTop * DT / secs, busy = busy * DT / secs, bursts = bursts, mist = mist, bad = bad, wash = wash, white = white, w = w, s = s }
end
for _, id in C.HullOrder do
	local calm, rough, storm = sail(id, "flat", 20), sail(id, "rough", 60), sail(id, "storm", 60)
	print(string.format("%-11s highest sheet: flat %.1f, rough %.1f (mean %.1f), storm %.1f (mean %.1f); in 60 s of storm %d bursts, %d of them mist; deck awash %.2f of the time, foam beside her %.2f", id, calm.top, rough.top, rough.mean, storm.top, storm.mean, storm.bursts, storm.mist, storm.wash, storm.white))
	check(id .. ": nothing broken", calm.bad + rough.bad + storm.bad == 0)
	check(id .. ": a flat sea parts quietly, a storm does not", calm.top < 0.09 * C.Hulls[id].length and storm.top > calm.top * 1.3 and storm.top < 0.4 * C.Hulls[id].length)
end
do
	local a, b = sail("Skiff", "storm", 60), sail("Jaeger", "storm", 60)
	check("a skiff slaps, a Jaeger buries her bow", b.top > a.top * 2.2, string.format("%.1f and %.1f studs", a.top, b.top))
	local still = sail("WhiteOak", "flat", 10, 3, 0)
	check("a ship at anchor in flat water throws nothing", still.top < 0.7, string.format("%.2f", still.top))
end
do -- one throw runs aft and comes down
	local w = Splash.new("WhiteOak", 3)
	local s = { x = 0, y = 0, z = 0, yaw = 0, pitch = 0, roll = 0, u = 40, dig = 0 }
	local level = 0
	local h = function() return level end
	w:step(s, h, 0, DT) w.wide = table.create(w.n, 0) w.sides[1].h[3], w.sides[1].v[3] = 4, 20
	local far, last = 3, 0
	for i = 1, 60 do w:step(s, h, i * DT, DT) for k, x in w.sides[1].h do if x > 0.3 then far = math.max(far, k) last = i end end end
	check("thrown water runs aft and is down within two seconds", far > 8 and last < 58, ("column %d, %.1f s"):format(far, last * DT))
end
for level = 0, 3 do
	local w = sail("Jaeger", "storm", 1, level).w
	local s = Sim.new("Jaeger", 0, 0, 0, 0)
	local sea = Sea.make("storm")
	local t0 = os.clock()
	for i = 1, 2000 do w:step(s, function(x, z) return sea.height(x, z, i * DT) end, i * DT, DT) w:lay(300, 60, 300) end
	print(string.format("      quality %d: %d corners, %d faces, %.0f microseconds a step (stand-in sea, plain interpreter)", level, w.corners, #w.faces, (os.clock() - t0) / 2000 * 1e6))
end
print(fails == 0 and "ALL OK" or fails .. " FAILED")

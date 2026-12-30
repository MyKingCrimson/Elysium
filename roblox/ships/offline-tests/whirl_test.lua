-- Run: luau offline-tests/whirl_test.lua (from roblox/ships). The great whirlpool on the rules the server runs: rings, calls, strain, wrecks, the brim, a line from a friend, captains who know better.
local C, Sim, Whirl, World = require("../ShipConfig"), require("../ShipSim"), require("../ShipWhirl"), require("../ShipWorld")
local Captain = require("../ShipCaptain")
local Deck = require("../ShipDeck")
local Sea, Water = require("./sea_standin"), require("./whirl_water")
local DT, fails = C.Sim.Step, 0
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name .. "  " .. (note or "")) if not ok then fails += 1 end end
local function world(ease)
	local s = Water.over(Sea.make("rough"), 0, 0, ease)
	local log = {}
	local w = World.new(Whirl.over(s, s.whirl), function() return { x = 0, z = 1, strength = 1 } end, function(n, ...) log[n] = log[n] or {} table.insert(log[n], { ... }) end)
	w.whirls = function() return { x = 0, z = 0 } end
	return w, log
end
local T0 = 1000
local function put(w, id, r, a, who, yaw)
	local s = w:spawn(id, r * math.cos(a), r * math.sin(a), yaw or math.atan2(math.sin(a), -math.cos(a)), w.t or T0, { owner = who })
	w:step(w.t or T0) w:setHelm(s.id, who) s.state.u, s.state.sail, s.input.sail = 30, 3, 3
	return s
end
local function out(s) return math.sqrt(s.state.x ^ 2 + s.state.z ^ 2) end
local function sail(w, s, seconds, how)
	local n = math.floor(seconds / DT)
	for _ = 1, n do
		if s.gone or not w.ships[s.id] then break end
		if how then how(s) end
		w:step(w.t + DT * 1.0001)
	end
end
local function good(set) return function(s)
	local r, f, sx, sz = w0.sea.whirl(s.state.x, s.state.z, s.state.t)
	if r then s.input.sail = set s.input.rudder = math.clamp(-Whirl.near(Whirl.course(sx, sz, f), s.state.yaw) * 3, -1, 1) end
end end

do -- adrift from the edge of the race
	local w, log = world() w0 = w
	local s = put(w, "Jaeger", 1100, 0.4, "Ann")
	local from = w.t
	sail(w, s, 400, function(s) s.input.sail, s.input.rudder = 0, 0 end)
	check("a ship nobody sails goes over the brim", s.gone ~= nil, string.format("after %.0f s, hull left %.0f%%", (s.gone or 0) - from, s.damage.health / s.damage.maxHealth * 100))
	local rings = {} for _, e in log.ring do table.insert(rings, e[2]) end
	check("every ring is called once on the way in", table.concat(rings, " ") == "1 2 3 4", table.concat(rings, " "))
	check("dark water is called, not too often", #(log.lull or {}) >= 1 and #log.lull <= 12, #(log.lull or {}) .. " calls")
	check("the brim takes the wheel", s.helm == nil and #log.taken == 1 and not w:setHelm(s.id, "Ann"))
	for _ = 1, 9 / DT do w:step(w.t + DT * 1.0001) end
	check("and after some seconds she is gone", w.ships[s.id] == nil and log.removed[1][2] == "swallowed")
end
do -- the helm decides
	local n = { 0, 0 }
	for way = 1, 2 do
		for k = 0, 11 do
			local w = world() w0 = w
			local s = put(w, "Jaeger", 800, k * math.pi / 6, "Ann")
			local straight = function(s) s.input.sail = 3 s.input.rudder = math.clamp(-Whirl.near(math.atan2(-s.state.x, -s.state.z), s.state.yaw) * 3, -1, 1) end
			for _ = 1, 200 / DT do
				if s.gone or out(s) > 1400 then break end
				(way == 1 and good(3) or straight)(s) w:step(w.t + DT * 1.0001)
			end
			if not s.gone and out(s) > 1400 then n[way] += 1 end
		end
	end
	check("from inside the race: slanting out wins clear, straight out mostly not", n[1] >= 10 and n[2] <= 6, n[1] .. " and " .. n[2] .. " of 12")
end
do
	local line = "      adrift, seconds to the brim:"
	for _, r in { 2200, 1500, 950, 500 } do
		local w = world() w0 = w
		local s = put(w, "Jaeger", r, 0.4, "Ann") s.state.u, s.state.sail = 0, 0
		local from = w.t
		sail(w, s, 900, function(s) s.input.sail, s.input.rudder = 0, 0 end)
		line ..= string.format("  %d: %s", r, s.gone and math.round(s.gone - from) or "never (" .. math.round(out(s)) .. ")")
	end
	print(line)
end
do -- the breath
	local w = world(function() return 0.35 end) w0 = w
	local s = put(w, "Coaster", 480, 1, "Ann") sail(w, s, 200, function(s) if out(s) > 1500 then return end good(3)(s) end)
	check("while the pull rests even a coaster climbs out of black water", not s.gone and out(s) > 1000, string.format("%.0f studs", out(s)))
end
do -- strain
	local lost = {}
	for _, brace in { false, true } do
		local w = world() w0 = w
		w.whirls = nil -- no wrecks in this one
		local s = put(w, "WhiteOak", 400, 0, "Ann", 0)
		sail(w, s, 6, function(s) good(3)(s) s.input.brace = brace end)
		table.insert(lost, 1 - s.damage.health / s.damage.maxHealth)
	end
	check("black water works at the hull, and a brace saves most of it", lost[1] > 0.01 and lost[2] < lost[1] * 0.6, string.format("%.1f%% / %.1f%% in 6 s", lost[1] * 100, lost[2] * 100))
end
do -- wrecks
	local w, log = world() w0 = w
	local x, z = Whirl.wreck({ x = 0, z = 0 }, 1, T0)
	local worst, prev = 0, nil
	for i = 0, 27900 do local a, b, k, no = Whirl.wreck({ x = 0, z = 0 }, 1, T0 + i / 100) if prev and prev[3] == no then worst = math.max(worst, math.sqrt((a - prev[1]) ^ 2 + (b - prev[2]) ^ 2) * 100) end prev = { a, b, no } end
	check("a wreck drifts with the stream and never jumps", worst < 110, string.format("fastest %.0f studs/s", worst))
	local s = put(w, "Longship", 1000, 0, "Ann")
	local before = s.damage.health
	x, z = Whirl.wreck({ x = 0, z = 0 }, 2, w.t) s.state.x, s.state.z = x + 14, z s.state.u = 40
	sail(w, s, 1.5)
	check("a wreck under the bow hurts, once", log.wreck and #log.wreck == 1 and s.damage.health < before * 0.97 and s.damage.health > before * 0.5, string.format("%.0f%% of the hull", (1 - s.damage.health / before) * 100))
end
do -- a line from a friend who lies outside the race
	local won = {}
	for _, line in { false, true } do
		local w = world() w0 = w
		local n = 0
		for k = 0, 5 do
			local a = k * math.pi / 3
			local caught, friend = put(w, "Coaster", 620, a, "Ann" .. k), put(w, "Jaeger", 740, a, "Bo" .. k)
			for _, s in w.ships do s.owner = s.owner end
			for i = 1, 150 / DT do
				if line and not friend.line and not friend.gone and not caught.gone and w.ships[friend.id] and w.ships[caught.id] then
					local id = caught.id
					w:tether(friend.id, id, function() return 1 end, function() local p = w.ships[id] if not p then return nil, nil end return p.state.x, p.state.z end, true)
				end
				for _, s in { caught, friend } do if w.ships[s.id] and not s.gone then good(s == caught and 2 or 3)(s) end end
				w:step(w.t + DT * 1.0001)
				if caught.gone or out(caught) > 1300 then break end
			end
			if not caught.gone and out(caught) > 1300 then n += 1 end
			w:remove(caught.id, "x") w:remove(friend.id, "x")
		end
		table.insert(won, n)
	end
	print("      a coaster at 620 with half her sail left, alone or on a Jaeger's line, wins clear " .. won[1] .. " / " .. won[2] .. " of 6")
	check("a friend's line helps", won[2] > won[1])
end
do -- the hull works in the race instead of gliding, and the fall has weight
	local function work(id, r0)
		local sea = Water.over(Sea.make("rough"), 0, 0) sea = Whirl.over(sea, sea.whirl)
		local s = Sim.new(id, r0, 0, math.pi, 0) s.y, s.sail, s.u = sea.height(r0, 0, 0), 3, 20
		local sum, n, most = 0, 0, 0
		for i = 1, 27 / DT do
			local r, f, sx, sz = sea.whirl(s.x, s.z, s.t)
			if r < C.Whirl.Throat then break end
			Sim.step(s, { sail = 3, rudder = math.clamp(-Whirl.near(Whirl.course(sx, sz, f), s.yaw) * 3, -1, 1), brace = false }, sea, { x = 0, z = 1, strength = 1 }, DT)
			if i > 60 then sum += s.vr ^ 2 + s.vp ^ 2 n += 1 most = math.max(most, math.abs(s.roll)) end
		end
		return math.deg(math.sqrt(sum / n)), math.deg(most)
	end
	local keep = table.clone(C.Whirl.Toss)
	for _, id in C.HullOrder do
		local on, most = work(id, 480)
		for k in keep do if k ~= "From" and k ~= "Beat" then C.Whirl.Toss[k] = 0 end end
		local still = work(id, 480)
		for k, v in keep do C.Whirl.Toss[k] = v end
		-- a skiff is thrown about so hard by the waves alone that the race adds nothing one could measure
		check(id .. " works in the black water and does not capsize", (on > still * 1.005 or still > 8) and most < 50, string.format("%.1f against %.1f degrees a second, heels %.0f at most", on, still, most))
	end
	local p = { x = 0, y = 0, z = 0, yaw = 0, pitch = 0, roll = 0, over = 1, vx = 0, vz = -30, turn = 0 }
	local _, y1 = Whirl.falling(p, 1) local _, y2, _, _, p2 = Whirl.falling(p, 2) local _, y4 = Whirl.falling(p, 4)
	check("she hangs on the brim, then falls", y1 > -6 and y2 < y1 - 8 and y4 < y2 - 100 and p2 < -0.5, string.format("%.0f, %.0f, %.0f studs after 1, 2 and 4 seconds", y1, y2, y4))
	local worst = 0
	for i = 0, 700 do
		local a, b = { Whirl.falling(p, i / 100) }, { Whirl.falling(p, i / 100 + 0.01) }
		worst = math.max(worst, math.abs(a[2] - b[2]))
	end
	check("and never jumps", worst < 1.5, string.format("%.2f studs in a hundredth of a second", worst))
end
do
	local a, k = Whirl.fate(0.5) local b = Whirl.fate(0.3)
	check("a sound hull survives the Falls, a weak one breaks", a and math.abs(k - 0.3) < 1e-9 and not b)
	local w = world() w0 = w
	w:step(T0)
	local s = w:spawn("Jaeger", 1450, 0, math.pi / 2, T0, { captain = nil }) s.captain = Captain.new(w, { home = { x = 1450, z = 0, radius = 300 } })
	for _ = 1, 240 / DT do w:step(w.t + DT * 1.0001) end
	check("a captain who is no player keeps out of it", not s.gone and out(s) > 1200, string.format("%.0f studs", out(s)))
end
do -- on the wall the feet feel the deck level, however far she leans in
	local s = Water.over(Sea.make("rough"), 0, 0) local g = Whirl.over(s, s.whirl)
	local st = Sim.new("Longship", 520, 0, 0, 0) local lean, felt, n = 0, 0, 0
	for i = 1, 30 / DT do
		local sx, sz, f = st.x, st.z, st.yaw
		local r = math.sqrt(sx * sx + sz * sz)
		local cx, cz = s.current(sx, sz, st.t) -- along the stream
		st.x, st.z, st.yaw, st.r, st.u = sx * 520 / r, sz * 520 / r, math.atan2(-cx, -cz), 0, 40
		Sim.step(st, { sail = 3, rudder = 0, brace = false }, g, { x = 0, z = 1, strength = 0.5 }, DT)
		if i > 5 / DT then lean += math.abs(st.roll) felt += math.abs(Deck.felt("Longship", st, g)) n += 1 end
	end
	check("on the wall the feet feel little of her lean", felt < lean * 0.6, string.format("leans %.0f, felt %.0f degrees", math.deg(lean / n), math.deg(felt / n)))
end
do
	local s = Water.over(Sea.make("rough"), 0, 0) local g = Whirl.over(s, s.whirl)
	local st = Sim.new("Jaeger", 600, 0, 0, 0) local t0 = os.clock()
	for _ = 1, 20000 do Sim.step(st, { sail = 3, rudder = 0, brace = false }, g, { x = 0, z = 1, strength = 1 }, DT) end
	print(string.format("      one step in the whirlpool: %.1f microseconds", (os.clock() - t0) / 20000 * 1e6))
end
print(fails == 0 and "ALL OK" or fails .. " FAILED")

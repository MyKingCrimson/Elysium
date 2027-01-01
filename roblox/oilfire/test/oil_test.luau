-- Offline tests of the sums. Run: luau roblox/oilfire/test/oil_test.luau
local Config = require("../src/shared/OilConfig")
local Field = require("../src/shared/OilField")
local Store = require("../src/shared/OilStore")
local Look = require("../src/shared/OilLook")
local W = { x = 9770, z = 2260, reach = 2400, fade = 500, brim = 190, stream = 26000, pull = 34 }
local n, bad = 0, 0
local function ok(name, v, say)
	n += 1
	if not v then
		bad += 1
		print("FAIL", name, say or "")
	end
end
-- 1. the closed form against small steps through the same stream
do
	local worst = 0
	for _, r0 in { 2350, 2000, 1500, 900, 500, 300 } do
		local x, z = W.x + r0, W.z
		local dt = 0.01
		for i = 1, 6000 do
			local dx, dz = x - W.x, z - W.z
			local r = math.sqrt(dx * dx + dz * dz)
			if r < 80 then break end
			local e = math.clamp((W.reach - r) / W.fade, 0, 1)
			local round, inward = W.stream / r * e, W.pull * W.brim / r * e
			local ax, az = (-dz * round - dx * inward) / r, (dx * round - dz * inward) / r
			local mx, mz = x + ax * dt / 2 - W.x, z + az * dt / 2 - W.z
			local m = math.sqrt(mx * mx + mz * mz)
			e = math.clamp((W.reach - m) / W.fade, 0, 1)
			round, inward = W.stream / m * e, W.pull * W.brim / m * e
			x += (-mz * round - mx * inward) / m * dt
			z += (mx * round - mz * inward) / m * dt
			if i % 1000 == 0 then
				local cx, cz = Field.carry(W, W.x + r0, W.z, i * dt)
				worst = math.max(worst, math.sqrt((cx - x) ^ 2 + (cz - z) ^ 2))
			end
		end
	end
	ok("carry matches the stream", worst < 1, worst)
	print(string.format("carry: at most %.3f studs off after a minute", worst))
end
-- 2. one cask from burst to end
do
	local p = Field.new(1, 0, 0, 0, 0, 0, 1, 100)
	ok("starts small", Field.size(p, 100) < 0.2)
	ok("lies full after seven seconds", math.abs(Field.size(p, 107) - 1) < 0.01)
	ok("burns 180 s", Field.strength(p, 279) > 0 and Field.strength(p, 280) == 0)
	local before, jump = nil, 0
	for t = 100, 280, 1 / 30 do
		local s = Field.size(p, t) * Field.strength(p, t)
		if before then jump = math.max(jump, math.abs(s - before)) end
		before = s
	end
	ok("never jumps", jump < 0.03, jump)
	local t = 150
	local a = Field.size(p, t)
	Field.feed(p, 1, t)
	ok("feeding does not jump", math.abs(Field.size(p, t) - a) < 1e-6)
	ok("feeding adds its oil", math.abs(Field.left(p, t) - 310) < 0.01, Field.left(p, t))
	local q = Field.read(1, Field.pack(p))
	local o1, o2 = {}, {}
	Field.pools(p, 200, W, o1); Field.pools(q, 200, W, o2)
	local d = 0
	for i, v in o1 do d = math.max(d, math.abs(v - o2[i])) end
	ok("screen and server agree", d < 0.2, d)
	ok("small message", #Field.pack(Field.new(48, 12345, -12345.6, 34567.8, .7, .7, 1, 1798641615.42)) < 90, #Field.pack(Field.new(48, 12345, -12345.6, 34567.8, .7, .7, 1, 1798641615.42)))
	ok("bad text is refused", Field.read(1, "1,2,x") == nil and Field.read(1, "") == nil)
end
-- 3. the wall: casks from a moving ship close up
do
	for _, v in { 20, 30, 40 } do
		local gap, run, widest, ps = 0, 0, 0, {}
		for i = 0, 3 do ps[i] = Field.new(i + 1, 0, 0, i * v * 6, 0, 1, 1, i * 6) end
		for z = 0, 3 * v * 6 do
			local h = 0
			for i = 0, 3 do h = math.max(h, Field.heat(ps[i], 0, z, 30)) end
			if h < 0.2 then gap += 1 run += 1 widest = math.max(widest, run) else run = 0 end
		end
		print(string.format("wall: a cask every 6 s at %d studs/s leaves %d studs open of %d", v, gap, 3 * v * 6))
		if v <= 30 then ok("no hull slips through the wall at " .. v, widest < 9, widest) end -- torn seams spare a swimmer, the narrowest hull is 18 studs wide
	end
end
-- 3b. the film of oil: the way back, the front, and that harm follows what is drawn
do
	local Sheet = require("../src/shared/OilSheet")
	local worst = 0
	for _, r0 in { 2380, 2200, 1900, 1200, 600 } do
		for _, s in { 0.5, 8, 40, 90 } do
			local x, z = W.x + r0 * 0.6, W.z + r0 * 0.8
			local cx, cz, r = Field.carry(W, x, z, s)
			if r > 60 then
				local bx, bz = Field.back(W, cx, cz, s)
				worst = math.max(worst, math.sqrt((bx - x) ^ 2 + (bz - z) ^ 2))
			end
		end
	end
	ok("back undoes carry", worst < 1.5, worst)
	local p = Field.new(3, 0, W.x + 900, W.z, 0, 1, 1, 0)
	-- the short step stays on the long way
	local fx, fz, off = W.x + 900, W.z, 0
	for f = 1, 4 do fx, fz = Field.drift(W, fx, fz, 1 / 60) end
	local tx, tz = Field.carry(W, W.x + 900, W.z, 4 / 60)
	off = math.sqrt((fx - tx) ^ 2 + (fz - tz) ^ 2)
	ok("the short step is true", off < 0.05, off)
	ok("dark oil hurts nobody", Field.heat(p, W.x + 900, W.z, 1.5, W) == 0)
	local cx, cz = Field.carry(W, W.x + 900, W.z, 3)
	ok("the middle burns first", Field.heat(p, cx, cz, 3, W) > 0.9)
	local ex, ez = Field.carry(W, W.x + 900, W.z + 190, 2.2)
	ok("the front has not come to the end yet", Field.heat(p, ex, ez, 2.2, W) == 0)
	-- every corner that is drawn as burning must burn, every one that dives must not
	local v = vector.create
	local sheet = Sheet.new(3, { dark = v(0, 0, 0), sheen = v(0, 0, 0), lantern = v(0, 0, 0), first = v(0, 0, 0), young = v(1, 1, 1), hot = v(1, 1, 1), oil = v(1, 1, 1), low = v(1, 1, 1) })
	local view = { x = W.x + 900, y = 60, z = W.z - 200, lx = 0, lz = 1, tan = 0.7, wide = 1.78 }
	local wrong, seen, jump, before, spent = 0, 0, 0, nil, 0
	for f = 0, 1500 do
		local t = f / 60
		local row = { id = 3, patch = p, whirl = W, n = 7, dist = 200, x = 0, z = 0 }
		row.x, row.z = Field.carry(W, p.x, p.z, t)
		view.x, view.z = row.x, row.z - 200
		local c0 = os.clock()
		sheet:step(1 / 60, t, { row }, view, function() return 0 end, {})
		spent += os.clock() - c0
		local slot
		for _, s in sheet.slots do if s.open then slot = s end end
		if f > 16 then ok("sheet open", slot ~= nil) end
		if slot then
			for i = 1, sheet.count do
				local at = slot.at[i]
				if before then jump = math.max(jump, math.abs(at.y - before[i].y)) end
				if f % 60 == 0 then
					seen += 1
					local h = Field.heat(p, at.x, at.z, t, W)
					if h > 0.02 and (slot.tone[i].x < 0.3 or at.y < 0) then wrong += 1 end -- what hurts must be seen; between the corners: fair.luau
				end
			end
			before = table.clone(slot.at)
		end
	end
	ok("what hurts is seen", wrong / seen < 0.02, wrong / seen)
	ok("the sheet glides", jump < 0.6, jump)
	print(string.format("film of oil: %.2f%% of the corners hurt and look black, biggest rise in a frame %.2f, %.3f ms a frame for one patch", wrong / seen * 100, jump, spent / 1501 * 1000))
end
-- 4. the store and its limits
do
	local changes = 0
	local s = Store.new(function() return nil end, function() changes += 1 end)
	ok("refuses nonsense", not s:spill(0 / 0, 0, 1, 0, 0, 0, 0) and not s:spill(1e9, 0, 1, 0, 0, 0, 0) and not s:spill(0, 0, -1, 0, 0, 0, 0) and not s:spill("a", 0, 1, 0, 0, 0, 0))
	ok("takes one", s:spill(0, 0, 1, 7, 0, 1, 0) ~= nil)
	local id, why = s:spill(500, 0, 1, 7, 0, 1, 1)
	ok("not two at once", id == nil and why == "too soon")
	for i = 1, 9 do s:spill(i * 400, 0, 1, 7, 0, 1, i * 3) end
	ok("six per ship", s.count == 6, s.count)
	local oil = 0
	for _, p in s.list do oil += Field.left(p, 27) end
	local due = 0
	for i = 0, 9 do due += 180 - (27 - i * 3) end
	ok("no oil lost by merging", oil >= due - 1, oil .. " of " .. due)
	for i = 1, 200 do s:spill(((i * 7919) % 100000) - 50000, ((i * 104729) % 100000) - 50000, 1, 0, 0, 0, 30 + i * 0.01) end
	ok("48 in the world", s.count <= 48, s.count)
	s = Store.new(function() return nil end, function() end)
	for i = 1, 40 do s:spill((i % 8) * 200, i // 8 * 200, 1, 0, 0, 0, i * 0.01) end
	ok("16 in one place", s.count <= 16, s.count)
	ok("fed instead of doubled", (function() local c = s.count; s:spill(0, 0, 1, 0, 0, 0, 1); return s.count <= c end)())
	s:sweep(1000)
	ok("all burnt out and forgotten", s.count == 0 and next(s.list) == nil and next(s.cache) == nil)
	s = Store.new(function(x, z) return W end, function() end)
	s:spill(W.x + 300, W.z, 1, 0, 0, 0, 0)
	s:sweep(30)
	ok("the throat swallows it", s.count == 0)
	s = Store.new(function() return nil end, function() end)
	s:spill(0, 0, 1, 0, 0, 0, 0)
	local share = s:hull({ -20, 0, 0, 0, 20, 0, 40, 0, 900, 0 }, 20)
	ok("a hull in the fire", share > 0.7 and share <= 0.8, share)
	-- server's cost with everything burning
	s = Store.new(function(x) return if x > 0 then W else nil end, function() end)
	for i = 1, 48 do s:spill(((i * 7919) % 50000) - 25000, ((i * 104729) % 50000) - 25000, 1, 0, 0, 0, i * 0.01) end
	local c0 = os.clock()
	for t = 1, 200 do
		for k = 1, 60 do s:heat(k * 300, k * 200, 10 + t * 0.5) end
	end
	print(string.format("server: 48 patches, 60 places asked: %.3f ms a check", (os.clock() - c0) / 200 * 1000))
end
-- 5. what a screen draws: limits, no jumps, cost
do
	local function wave(x, z) return math.sin(x * 0.02) * 4 + math.sin(z * 0.013) * 5 end
	for level = 0, 3 do
		local look = Look.new(level)
		local ps = {}
		for i = 1, 14 do ps[i] = Field.new(i, 0, 150 + (i % 4) * 160, (i // 4) * 200 - 200, 0, 1, 1, 0) end
		local worst, worstOne, sum, frames = 0, 0, 0, 0
		local was = {}
		local areaMost, flamesMost, late = 0, 0, 0
		for f = 1, 1800 do
			local now = 20 + f / 60
			local view = { x = -300 + f * 0.3, y = 30, z = math.sin(f / 300) * 200, fx = -200 + f * 0.3, fy = 10, fz = 0, lx = 1, lz = 0, ly = 0, lh = 1, tan = 0.7, wide = 1.78 }
			local c0 = os.clock()
			look:step(1 / 60, now, ps, view, wave, function() return nil end)
			local ms = (os.clock() - c0) * 1000
			sum += ms; frames += 1
			if ms > 2 then late += 1 end
			worstOne = math.max(worstOne, ms)
			areaMost, flamesMost = math.max(areaMost, look.stats.area), math.max(flamesMost, look.stats.flames)
			for i, c in look.cards do
				local b = was[i]
				if b and b[1] == c.key and b[2] > 0 and c.clear > 0 then worst = math.max(worst, math.abs(c.clear - b[2])) end
				if b and b[1] ~= c.key and b[2] > 0.08 then ok("a flame is never swapped while seen", false, b[2]) end
				was[i] = { c.key, c.clear }
			end
		end
		ok("flames within the budget", flamesMost <= Config.Look.Flames[level + 1] + Config.Look.Pillars[level + 1])
		ok("no flame jumps", worst < 0.12, worst)
		print(string.format("quality %d: %.3f ms a frame, slowest %.2f, flames up to %d, at most %.2f screens, biggest step of a flame %.3f", level, sum / frames, worstOne, flamesMost, areaMost, worst))
	end
end
do
	local s = Store.new(function() return nil end, function() end)
	s:spill(0, 0, 1, 1, 0, 0, 100.4)
	s:sweep(100)
	ok("a sweep a moment before its birth leaves a new patch alone", s.count == 1)
	s:sweep(100.4 + Config.Patch.MostBurn + 1)
	ok("burnt out patches go", s.count == 0)
end
do -- the camera flies straight through a wall of fire: nothing may be seen, and then not, from one frame to the next
	local ps = {}
	for i = 1, 4 do ps[i] = Field.new(i, 0, (i - 2.5) * 110, 0, 1, 0, 1, 0) end
	local look, was, worst = Look.new(3), {}, 0
	for f = 0, 600 do
		local z = 400 - f * 1.4
		look:step(1 / 60, 20 + f / 60, ps, { x = 0, y = 45, z = z, fx = 0, fy = 20, fz = z - 100, lx = 0, lz = -1, ly = -0.3, lh = 0.954, tan = 0.75, wide = 1.78 }, function() return 0 end, function() return nil end)
		for list, all in { look.cards, look.flares } do
			for i, c in all do
				local k = list * 100 + i
				if f > 60 and was[k] and was[k][1] == c.key then
					worst = math.max(worst, math.abs(was[k][2] - c.clear))
				end
				was[k] = { c.key, c.clear }
				local deep = (z - c.z) * 0.954 - (c.y + c.w * 0.12 - 45) * 0.3
				ok("nothing seen behind the eye", c.clear == 0 or deep > -c.w * 0.1, deep)
			end
		end
	end
	ok("flying through a wall of fire", worst < 0.12, worst)
	print(string.format("through the fire: biggest step %.3f", worst))
end
print(string.format("%d checks, %d failed", n, bad))
if bad > 0 then error("tests failed") end

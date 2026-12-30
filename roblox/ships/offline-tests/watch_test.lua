-- The hands and the wave (CrewWatch), offline: luau watch_test.lua
local Watch = require("../CrewWatch")
local fails = 0
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name .. "  " .. (note or "")) if not ok then fails += 1 end end
local DT = 1 / 60
-- a wave that looms from `from` for `long` seconds, with water on deck or without
local function run(w, from, to, looms, wet, each)
	local t = from
	while t < to do
		w:step(t, looms(t), wet(t), 0, 0)
		if each then each(t) end
		t += DT
	end
end
local function dry() return 0 end
local function hump(at, high) return function(t) return math.max(0, high * (1 - math.abs(t - at) / 1.5)) end end

do -- a calm sea leaves everybody alone
	local w, worst = Watch.new(10), 0
	run(w, 0, 20, dry, dry, function() for _, h in w.hands do worst = math.max(worst, h.duck, h.heed, h.soaked) end end)
	check("calm: nobody turns or ducks", worst == 0 and w.rough == 0)
end
do -- a wave seen: heads first, then down one after the other, and all up again
	local w = Watch.new(10)
	local first, last, headFirst, step, was = nil, nil, true, 0, {}
	run(w, 0, 12, hump(4, 0.95), dry, function(t)
		local down = 0
		for i, h in w.hands do
			if h.duck > 0.15 then down += 1 end
			if h.duck > 0.15 and (was[i] or 0) <= 0.15 and h.heed < 0.3 then headFirst = false end
			step = math.max(step, math.abs(h.duck - (was[i] or 0))) was[i] = h.duck
		end
		if down > 0 then first = first or t end
		if down == 10 then last = last or t end
	end)
	check("they duck", first ~= nil, first and ("%.2f s"):format(first))
	check("not all at once", not last or last - first > 0.2, last and ("%.2f s between first and last"):format(last - first))
	check("the head turns before anybody goes down", headFirst)
	check("no jump in one frame", step < 0.13, ("largest step %.3f"):format(step))
	local up = 0
	for _, h in w.hands do up = math.max(up, h.duck) end
	check("all up again", up < 0.02, ("%.3f"):format(up))
end
do -- waves every four seconds: a hand rests between two, so nobody bobs up and down
	local w = Watch.new(10)
	local count, low = table.create(10, 0), table.create(10, false)
	run(w, 0, 24, function(t) return hump(2, 0.95)(t % 4) end, dry, function()
		for i, h in w.hands do
			if h.duck > 0.2 and not low[i] then low[i] = true count[i] += 1 elseif h.duck < 0.1 then low[i] = false end
		end
	end)
	check("dry waves in a row: at most every second one", math.max(table.unpack(count)) <= 4, table.concat(count, " "))
end
do -- water over the bow: down, wet, shaken off, dry again
	local w = Watch.new(10)
	local soaked, shaking = 0, 0
	local wet = function(t) return t > 4 and t < 4.6 and 0.9 or 0 end
	run(w, 0, 10, hump(4, 0.95), wet, function() for _, h in w.hands do soaked = math.max(soaked, h.soaked) if h.soaked > 0.05 and h.duck > 0.62 then shaking += 1 end end end)
	check("wet hands shake it off", soaked > 0.6, ("%.2f"):format(soaked))
	check("but not while they are down", shaking == 0)
	run(w, 10, 16, dry, dry)
	local left = 0
	for _, h in w.hands do left = math.max(left, h.soaked, h.duck) end
	check("and are dry after it", left < 0.02)
end
do -- they stay down until the water has gone, one by one get up, one slips and is caught in time
	local w = Watch.new(10)
	local ups, caught, step, was = {}, true, 0, 0
	local wet = function(t) return t > 4 and t < 4.6 and 0.9 or 0 end
	run(w, 0, 14, hump(4, 0.95), wet, function(t)
		for i, h in w.hands do if t > 5 and h.duck < 0.3 and not ups[i] then ups[i] = t end end
		if w.slip > 0.98 and t > 5.6 and w.catch < 0.9 then caught = false end
		step = math.max(step, math.abs(w.slip - was)) was = w.slip
	end)
	local first, last = math.huge, 0
	for i = 1, 10 do first, last = math.min(first, ups[i]), math.max(last, ups[i]) end
	check("nobody is up before the water has run off", first > 4.6 + 1.4, ("%.2f s"):format(first))
	check("and not all at once", last - first > 1, ("%.2f s"):format(last - first))
	check("who slips is caught", caught and w.slip == 0 and w.catch == 0)
	check("no jump in the slip", step < 0.12, ("%.3f"):format(step))
end
do -- the body follows the deck, late, to the low side, and comes to rest
	local w, peak = Watch.new(4), 0
	for f = 0, 1200 do w:step(f * DT, 0, 0, 0.2, 0) peak = math.max(peak, math.abs(w.swayX)) end
	check("sway goes to the low side and settles", w.swayX < -0.36 and w.swayX > -0.4 and peak > 0.42 and peak < 0.6, ("%.2f, at most %.2f"):format(w.swayX, peak))
	check("rough on a steep deck", w.rough > 0.7)
	for f = 1201, 2400 do w:step(f * DT, 0, 0, 0, 0) end
	check("and quiet on a level one", w.rough == 0 and math.abs(w.swayX) < 0.01)
end
do -- a stutter of the machine must not throw anybody
	local w = Watch.new(4)
	local t = 0
	for f = 1, 400 do t += f % 50 == 0 and 1.5 or DT w:step(t, 0, 0, 0.3 * math.sin(t), 0.1) end
	check("a long frame does not break the spring", math.abs(w.swayX) < 1.2 and w.swayX == w.swayX)
end
print(fails == 0 and "all good" or fails .. " failed")
if fails > 0 then error("watch_test failed") end

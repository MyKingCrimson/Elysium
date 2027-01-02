-- The fault guard and the load share, without Studio: luau roblox/ships/offline-tests/guard_test.lua
local said = {}
local function hear(s) table.insert(said, s) end
local Guard, Load = require("../ShipGuard"), require("../ShipLoad")
local bad = 0
local function say(what, ok) print((ok and "ok    " or "FAULT ") .. what) if not ok then bad += 1 end end
do
	local t, runs, broken = 0, 0, true
	local g = Guard.new("Test", function() return t end, hear)
	local function work(x) runs += 1 if broken then error("broken " .. math.floor(t * 60)) end return x, x * 2 end
	for _ = 1, 600 do t += 1 / 60 g:run("crew 3", work, 4) end
	say("ten seconds of a fault: tried " .. runs .. " times, told " .. #said .. " time", runs <= 6 and #said == 1)
	say("it knows how often", g:faults("crew 3") == runs)
	broken = false t += 9
	local ok, a, b = g:run("crew 3", work, 4)
	say("whole again, with its answers", ok and a == 4 and b == 8 and g:faults("crew 3") == 0)
	say("others never waited", g:run("crew 4", work, 1))
end
do
	local function play(l, seconds, cost) local low = l.share for _ = 1, seconds * 55 do local dt = cost(l.share) l:step(dt, 20) low = math.min(low, l.share) end return low end
	local l = Load.new(false)
	play(l, 30, function() return 1 / 60 end) say("sixty a second: nothing is taken", l.share == 1)
	play(l, 20, function() return 1 / 48 end) say("48 a second whatever one does: down to the least, " .. l.share, l.share == 0.45)
	-- a machine that holds sixty once the crews cost two thirds
	l = Load.new(false) local ups, was = 0, 1
	for _ = 1, 120 * 60 do local s = l:step(math.max(1 / 60, 0.013 + 0.006 * l.share), 20) if s > was then ups += 1 end was = s end
	say(("finds its place and stays there: %.2f, %d steps up in two minutes"):format(l.share, ups), l.share < 0.9 and l.share >= 0.45 and ups <= 10)
	play(l, 200, function() return 1 / 60 end) say("room again: everything comes back", l.share == 1)
	l.share = 0.5 l:step(1 / 60, 0) say("alone on the sea: whole", l.share == 1)
	l = Load.new(true) play(l, 20, function() return 1 / 30 end) say("a phone at thirty is not asked for more", l.share == 1)
end
print(bad == 0 and "ALL OK" or bad .. " FAULTS") assert(bad == 0)

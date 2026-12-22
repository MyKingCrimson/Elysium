-- Daily life: lanes, day plans, wagons, rain and talks, on a small made-up village and on every town that has a map
local Path = require(ROOT:WaitForChild("LifePath"))
local Data = require(ROOT:WaitForChild("LifeData"))
local Maps = require(ROOT:WaitForChild("LifeMaps"))
local Acts = require(ROOT:WaitForChild("LifeActs"))
local fails = 0
local function check(ok, msg) if not ok then fails += 1; print("FAIL: " .. msg) end end
local DAY, NIGHT = 2700, 1800
local clock = { cycle = DAY + NIGHT, posFromClock = function(h)
	local s = (h - 6) % 24
	return s < 12 and s / 12 * DAY or DAY + (s - 12) / 12 * NIGHT
end }
local function clockAt(t) return math.floor(t / clock.cycle), t % clock.cycle end
local function gap(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end

local function spot(id, x, z, yaw, seat) return { id = id, x = x, y = 10, z = z, yaw = yaw, seat = seat } end
local toy = { spots = { spot("home", 0, 0, 90), spot("field", 100, 52, 0), spot("well", 50, 10, 0, 1.5), spot("far", 100, -60, 0) },
	lanes = { { { 0, 10, 0 }, { 50, 10, 0 }, { 100, 10, 0 } }, { { 100, 10, -60 }, { 100, 10, 50 } }, { { 50, 10, 0 }, { 50, 10, 8 } } } }
local g = Path.graph(toy)
local p = Path.path(g, "home", "field")
check(p and math.abs(p.length - 152) < 3, "shortest way home to field, got " .. tostring(p and p.length))
check(Path.path(g, "well", "far") ~= nil, "a lane that crosses another joins it")
local people = {
	farmer = { speed = 5, side = 1, cover = "home", day = { { 6, "field", "rake" }, { 12, { "well", "far" }, "sit" }, { 19, "home", "home" } } },
	cart = { with = "farmer", behind = 8 },
	walker = { speed = 5, days = { { { 8, "far", "stand" } }, { { 8, "home", "stand" } } } },
}
local movers = Path.compile(g, people, clock)
check(#Path.problems(movers) == 0, table.concat(Path.problems(movers), "; "))

-- nobody jumps: over six days, a second apart, a step is never longer than they can walk
local function smooth(name, m, from, to, rain, top)
	local last, worst, when = nil, 0, 0
	for t = from, to do
		local w = Path.now(m, t, clockAt, rain)
		if last then
			local d = gap(last, w)
			if d > worst then worst, when = d, t end
		end
		last = w
	end
	check(worst <= top * 1.6 + 0.6, string.format("%s jumps %.1f studs at %d", name, worst, when))
end
for id, m in pairs(movers) do smooth(id, m, clock.cycle, clock.cycle * 7, nil, 5) end
local w = Path.at(movers.farmer, 3, clock.posFromClock(9))
check(w.act == "rake" and not w.moving and math.abs(w.x - 100) < 0.1, "at work by nine")
check(Path.at(movers.farmer, 3, clock.posFromClock(23)).inside, "indoors at night")
check(not Path.at(movers.farmer, 3, clock.posFromClock(6) + 50).inside, "out of doors on the way to work")
local seen = {}
for c = 1, 20 do seen[Path.at(movers.farmer, c, clock.posFromClock(15)).spot] = true end
check(seen.well and seen.far, "the afternoon differs from day to day")
check(Path.at(movers.walker, 2, 2000).spot ~= Path.at(movers.walker, 3, 2000).spot, "up one day, back the next")
do -- the cart keeps its distance on the road
	local t = clock.cycle * 2 + clock.posFromClock(12) + 55
	local a, b = Path.now(movers.farmer, t, clockAt), Path.now(movers.cart, t, clockAt)
	check(gap(a, b) > 4 and gap(a, b) < 9, "cart behind its leader: " .. gap(a, b))
end
do -- rain: they run, are inside, come back without a jump
	for _, at in ipairs({ 20, 300, 1390, 1420, 2600 }) do
		local rain = { from = clock.cycle * 2 + at, to = clock.cycle * 2 + at + 240 }
		smooth("farmer in the rain at " .. at, movers.farmer, rain.from - 20, rain.to + 200, rain, 13)
		check(Path.now(movers.farmer, rain.from + 60, clockAt, rain).inside, "under cover after a minute, rain at " .. at)
	end
	check(Path.now(movers.walker, clock.cycle + 100, clockAt, { from = 0 }).act ~= "run", "without a cover they stay out")
end
do -- a talk: time stands still, then they catch up
	check(Path.held(100, 90, nil) == 90 and Path.held(80, 90, nil) == 80, "held while talking")
	check(Path.held(120, 90, 110) == 105 and Path.held(200, 90, 110) == 200, "catches up afterwards")
end

-- every plan: acts exist, one act per stop; and with a map: ways exist, nobody stands in somebody else
for town, def in pairs(Data.towns) do
	local plain = {}
	for id, person in pairs(def.people) do
		for _, plan in ipairs(person.days or { person.day }) do
			for _, e in ipairs(plan) do
				check(e[3] == "home" or Acts[e[3]] ~= nil, town .. "/" .. id .. ": no act " .. tostring(e[3]))
			end
		end
	end
	local map = Maps[town]
	if map then
		local tm = Path.compile(Path.graph(map), def.people, clock)
		for _, msg in ipairs(Path.problems(tm)) do check(false, town .. ": " .. msg) end
		local clash = {}
		if fails == 0 then
			for id, m in pairs(tm) do smooth(town .. "/" .. id, m, clock.cycle, clock.cycle * 3, nil, m.speed) end
			for t = clock.cycle, clock.cycle * 9, 20 do
				local here = {}
				for id, m in pairs(tm) do
					local a = Path.now(m, t, clockAt)
					if not a.inside and not a.moving then
						for other, b in pairs(here) do
							if gap(a, b) < 2.4 then clash[a.spot .. ": " .. id .. " and " .. other] = true end
						end
						here[id] = a
					end
				end
			end
		end
		for c in pairs(clash) do check(false, town .. ": two people at " .. c) end
		print("life of " .. town .. ":", "checked against its map")
	else
		print("life of " .. town .. ":", "no map yet")
	end
end
print(fails == 0 and "LIFE OK" or "LIFE FAILS: " .. fails)

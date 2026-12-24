-- Daily life: lanes, day plans, wagons, rain and talks, on a small made-up village and on every town that has a map
local Path = require(ROOT:WaitForChild("LifePath"))
local Data = require(ROOT:WaitForChild("LifeData"))
local Maps = require(ROOT:WaitForChild("LifeMaps"))
local Acts = require(ROOT:WaitForChild("LifeActs"))
local Props = require(ROOT:WaitForChild("LifeProps"))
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
	bearer = { speed = 3.6, pair = 6.4, day = { { 7, "far", "stand" }, { 9, "home", "stand", "pole" }, { 11, "far", "stand" }, { 13, "home", "stand", "pole" } } },
	bearer_2 = { with = "bearer", pair = 6.4 },
	porter = { speed = 3.6, pair = 6.4, day = { { 7, "far", "stand" }, { 9, "field", "stand", "pole" }, { 13, "home", "home" } } },
	porter_2 = { with = "porter", pair = 6.4 },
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
do -- two with a pole: always as far apart as it is long, but for a bend; the load only one way, its front always with the one who goes first
	local loaded, worst, fronts = 0, 6.4, {}
	for t = clock.cycle * 2, clock.cycle * 3 do
		local a, b = Path.now(movers.bearer, t, clockAt), Path.now(movers.bearer_2, t, clockAt)
		worst = math.min(worst, gap(a, b))
		check(a.moving == b.moving and a.inside == b.inside and gap(a, b) < 6.5, "the two with the pole at " .. t)
		check((a.carry == nil) == (b.carry == nil), "both carry or none")
		if a.carry then
			loaded += 1
			check(a.carry ~= b.carry and a.spot == "home", "one front, one rear, on the way home only")
			local first, last = if a.carry == "pole" then a else b, if a.carry == "pole" then b else a
			check((first.x - last.x) * first.dx + (first.z - last.z) * first.dz > 2, "the front goes first at " .. t)
			fronts[first == a and "a" or "b"] = true
		end
	end
	check(loaded > 60 and worst > 4.4, string.format("loaded for %d s, never closer than %.1f", loaded, worst))
	check(movers.bearer.partner == "bearer_2" and movers.bearer_2.partner == "bearer", "they know each other")
	local odd = Path.compile(g, { a = { speed = 4, pair = 6, day = { { 7, "far", "stand" }, { 9, "home", "stand" }, { 12, "well", "stand" } } }, b = { with = "a", pair = 6 } }, clock)
	check(#Path.problems(odd) >= 1, "an odd number of stops is found")
end
do -- two who end their day indoors: in and out one by one, never seen standing at the door, the load only while both are out
	local alone, both, apart = 0, 0, math.huge
	for t = clock.cycle * 2, clock.cycle * 4 do
		local a, b = Path.now(movers.porter, t, clockAt), Path.now(movers.porter_2, t, clockAt)
		if a.inside ~= b.inside then alone += 1 end
		if a.inside and b.inside then both += 1 end
		if not a.inside and not b.inside then apart = math.min(apart, gap(a, b)) end
		for _, w in ipairs({ a, b }) do check(w.inside or w.moving or gap(w, { x = 0, z = 0 }) > 5, "waits outside its own door at " .. t) end
		check(not (a.carry or b.carry) or not (a.inside or b.inside), "a load through the door at " .. t)
	end
	check(alone >= 4 and alone <= 12 and both > 400 and apart > 4.4, string.format("one by one %d s, both in %d s, apart %.1f", alone, both, apart))
	local bad = Path.compile(g, { a = { speed = 4, pair = 6, day = { { 7, "far", "stand" }, { 12, "home", "home", "pole" } } }, b = { with = "a", pair = 6 } }, clock)
	check(#Path.problems(bad) >= 1, "a pole through a door is found")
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

for name, act in pairs(Acts) do
	for _, tool in ipairs({ act.tool or false, act.set or false }) do
		check(not tool or Props[tool] ~= nil, name .. ": no such thing in LifeProps: " .. tostring(tool))
	end
end
do -- something in the arms on the way there, nothing on the way back; animals end the day where they begin it
	local m = Path.compile(g, { maid = { speed = 5, day = { { 8, "field", "stand", "pail" }, { 12, "home", "home" } } } }, clock,
		{ sheep = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { 0, 10, 0, 90 }, { 8, 10, 3, 10 }, { 2, 10, 9, 200 } } } })
	local at = clock.posFromClock
	local there, back = false, false
	for t = 0, 90 do
		there = there or Path.at(m.maid, 2, at(8) + t).carry == "pail"
		back = back or Path.at(m.maid, 2, at(12) + t).carry ~= nil
	end
	check(there and not back, "the pail goes one way")
	local first, last, moved = Path.at(m.sheep, 1, 1), Path.at(m.sheep, 1, at(20) - 1), 0
	check(gap(first, { x = 0, z = 0 }) < 3 and gap(last, { x = 0, z = 0 }) < 0.1, "a sheep ends the day where it began")
	for t = 0, 2699 do moved += Path.at(m.sheep, 1, t).moving and 1 or 0 end
	check(moved > 150 and moved < 900, "mostly grazing, now and then a few steps: " .. moved)
	smooth("sheep", m.sheep, clock.cycle, clock.cycle * 3, nil, 1.6)
end

-- every plan: acts exist, one act per stop; and with a map: ways exist, nobody stands in somebody else
for town, def in pairs(Data.towns) do
	local plain = {}
	for id, person in pairs(def.people) do
		for _, plan in ipairs(person.days or { person.day }) do
			for _, e in ipairs(plan) do
				check(e[3] == "home" or Acts[e[3]] ~= nil, town .. "/" .. id .. ": no act " .. tostring(e[3]))
				check(e[4] == nil or Acts["carry_" .. e[4]] ~= nil, town .. "/" .. id .. ": cannot carry " .. tostring(e[4]))
			end
		end
	end
	local map = Maps[town]
	local practice = map == nil
	if practice then -- no map yet: its spots in a made-up street, 14 studs apart, so that hours, ways and shared spots are checked all the same
		local ids, seen = {}, {}
		for _, person in pairs(def.people) do
			for _, plan in ipairs(person.days or { person.day }) do
				for _, e in ipairs(plan) do
					for _, id in ipairs(type(e[2]) == "table" and e[2] or { e[2] }) do
						if not seen[id] then seen[id] = true; table.insert(ids, id) end
					end
				end
			end
			if person.cover and not seen[person.cover] then seen[person.cover] = true; table.insert(ids, person.cover) end
		end
		table.sort(ids)
		map = { spots = {}, lanes = { { { 0, 10, 0 }, { 14 * math.ceil(#ids / 2), 10, 0 } } }, graze = {} }
		for i, id in ipairs(ids) do
			table.insert(map.spots, spot(id, 14 * math.floor((i - 1) / 2), i % 2 == 0 and 12 or -12, 0))
		end
	end
	if map then
		local tm = Path.compile(Path.graph(map), def.people, clock, map.graze)
		if town == "vessina_city" and #Path.problems(tm) == 0 then -- their day runs past midnight
			local out = {}
			for _, h in ipairs({ 12, 19, 23, 1, 4 }) do table.insert(out, Path.at(tm.ve_dusk_1, 3, clock.posFromClock(h)).inside and "in" or "out") end
			check(table.concat(out, " ") == "in out out out in", "vampires by night: " .. table.concat(out, " "))
		end
		if town == "working_wood" and #Path.problems(tm) == 0 then -- a burning mound is never alone
			for h = 0, 23.9, 0.1 do
				local there = 0
				for _, id in ipairs({ "ww_watcher", "ww_raker" }) do
					local a = Path.at(tm[id], 3, clock.posFromClock(h))
					there += if a.inside or a.moving then 0 else 1
				end
				if there == 0 then check(false, string.format("nobody at the mound at %.1f", h)) end
			end
		end
		if town == "fields" and #Path.problems(tm) == 0 then
			for id, m in pairs(tm) do
				local line = id
				for _, h in ipairs({ 5, 6.5, 7, 7.5, 8, 12, 17, 18, 19, 20, 21, 23 }) do
					local a = Path.at(m, 3, clock.posFromClock(h))
					line ..= " " .. h .. (if a.inside then "in" elseif a.moving then "walk" else "work")
				end
				print(line)
			end
		end
		if town == "brewham" and #Path.problems(tm) == 0 then -- three by the lantern while the street sleeps, nobody before dawn
			local out = {}
			for _, h in ipairs({ 23, 0, 4 }) do
				local n = 0
				for _, m in pairs(tm) do n += if Path.at(m, 3, clock.posFromClock(h)).inside then 0 else 1 end
				table.insert(out, n)
			end
			check(table.concat(out, " ") == "3 3 0", "Brewham by night: " .. table.concat(out, " "))
		end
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
							if gap(a, b) < (a.act == "graze" and b.act == "graze" and 1 or 2.4) then clash[a.spot .. ": " .. id .. " and " .. other] = true end -- hens and sheep stand closer
						end
						here[id] = a
					end
				end
			end
		end
		for c in pairs(clash) do check(false, town .. ": two people at " .. c) end
		print("life of " .. town .. ":", practice and "checked on a made-up street, no map yet" or "checked against its map")
	end
end
for id, plan in pairs(Data.standing) do
	local before = -1
	for _, row in ipairs(plan) do
		local act = Acts[row[2]]
		check(act ~= nil and not act.sit and not (act.set and not act.hands), "standing " .. id .. ": " .. tostring(row[2]) .. " needs something around it")
		check(row[1] > before and row[1] < 24, "standing " .. id .. ": hours out of order")
		before = row[1]
	end
end
print(fails == 0 and "LIFE OK" or "LIFE FAILS: " .. fails)

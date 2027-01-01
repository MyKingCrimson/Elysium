--!strict
-- Purpose: where a townsperson, wagon or animal is at a moment of the world clock. Server and clients run the same sums
--   on the same data, so nobody's position has to be sent: a day plan (LifeData) walked over a town's lanes (LifeMaps).
-- Dependencies: none (pure; positions are {x, y, z}), so it runs in the offline tests.
-- Public API: LifePath.graph(map) -> Graph; LifePath.compile(graph, people, clock, graze?) -> { [id]: Mover } (clock = { cycle = seconds
--   per day, posFromClock = game hour -> seconds since 06:00 }; graze = the animals of LifeMaps that wander); LifePath.at(mover, cycle, pos) -> Where;
--   LifePath.held(t, holdFrom, holdTo) -> the time to ask `at` for after somebody was stopped for a talk;
--   LifePath.now(mover, t, clockAt, rain) -> Where: `at` for server time t, or the run for cover while it rains;
--   LifePath.problems(movers) -> { string }.

local M = {}

export type Point = { number }
export type Spot = { id: string, x: number, y: number, z: number, yaw: number?, seat: number? }
export type Map = { spots: { Spot }, lanes: { { Point } } }
export type Path = { points: { Point }, at: { number }, length: number }
export type Graph = { spots: { [string]: Spot }, nodes: { Point }, links: { { [number]: number } }, spotNode: { [string]: number }, paths: { [string]: Path | false } }
export type Stop = { t: number, hour: number, spots: { string }, act: string, key: string, carry: string? }
export type Leg = { from: { number }, to: { number }, length: number, start: number, walk: number } -- walk first, then wait at `to`
export type Graze = { legs: { Leg }, loop: number, from: number, to: number, speed: number }
export type Mover = { id: string, graph: Graph, speed: number, days: { { Stop } }, cycle: number, leader: Mover?, behind: number, pair: number, second: boolean, partner: string?, cover: string?, side: number, graze: Graze?, gait: boolean }
export type Where = { x: number, y: number, z: number, dx: number, dz: number, moving: boolean, inside: boolean, from: string, act: string, spot: string, seat: number, speed: number, carry: string?, partner: string?, since: number?, left: number? } -- since = seconds they have been there, left = until they set off again

local JOIN = 0.75 -- studs: lane points this close are one crossing
local EASE = 10 -- studs: over this stretch somebody leaves the spot for their side of the lane
local JITTER = 45 -- seconds: how much later than the plan somebody may set off, different every day
local TURN = 1.6 -- studs before and after a bend over which the walk turns
local RUN = 13 -- studs per second to get out of the rain
local PLAY = { speed = 8, x = 9, z = 4.5, ease = 4 } -- children at "play": an eight around the spot, studs; seconds to run into it
local GRAZE_ROUNDS = 4 -- times round its places before an animal's pauses repeat
local CATCH_UP = 1.5 -- after a talk they walk this much faster until they are back on the clock

local function dist(a: Point, b: Point): number
	local x, y, z = a[1] - b[1], a[2] - b[2], a[3] - b[3]
	return math.sqrt(x * x + y * y + z * z)
end

local function hash(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 2147483647
	end
	-- neighbouring days must not give neighbouring numbers
	return (h * 48271) % 2147483647
end

---------------------------------------------------------------------------------------------------------------------
-- Lanes: a graph with a node at every bend, crossing and spot
---------------------------------------------------------------------------------------------------------------------
local function nearestOnLink(p: Point, a: Point, b: Point): (Point, number)
	local vx, vy, vz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local len2 = vx * vx + vy * vy + vz * vz
	local t = len2 > 0 and math.clamp(((p[1] - a[1]) * vx + (p[2] - a[2]) * vy + (p[3] - a[3]) * vz) / len2, 0, 1) or 0
	local q = { a[1] + vx * t, a[2] + vy * t, a[3] + vz * t }
	return q, dist(p, q)
end

function M.graph(map: Map): Graph
	local g: Graph = { spots = {}, nodes = {}, links = {}, spotNode = {}, paths = {} }
	local function link(a: number, b: number)
		if a ~= b then
			local d = dist(g.nodes[a], g.nodes[b])
			g.links[a][b], g.links[b][a] = d, d
		end
	end
	local function add(p: Point): number
		table.insert(g.nodes, p)
		table.insert(g.links, {})
		return #g.nodes
	end
	-- the node at p: an existing one, a new one that splits the link p lies on, or a loose one
	local function nodeAt(p: Point, reach: number): (number, number)
		local best, bestD, a0, b0 = nil :: Point?, math.huge, 0, 0
		for i, n in ipairs(g.nodes) do
			local d = dist(p, n)
			if d <= JOIN then
				return i, d
			end
		end
		for a, to in ipairs(g.links) do
			for b in pairs(to) do
				if a < b then
					local q, d = nearestOnLink(p, g.nodes[a], g.nodes[b])
					if d < bestD then
						best, bestD, a0, b0 = q, d, a, b
					end
				end
			end
		end
		if best and bestD <= reach then
			for _, i in ipairs({ a0, b0 }) do
				if dist(best, g.nodes[i]) <= JOIN then
					return i, bestD
				end
			end
			local n = add(best)
			g.links[a0][b0], g.links[b0][a0] = nil :: any, nil :: any
			link(a0, n)
			link(n, b0)
			return n, bestD
		end
		return 0, math.huge
	end
	for _, lane in ipairs(map.lanes) do
		local prev = 0
		for _, p in ipairs(lane) do
			local n = nodeAt(p, JOIN)
			if n == 0 then
				n = add({ p[1], p[2], p[3] })
			end
			if prev > 0 then
				link(prev, n)
			end
			prev = n
		end
	end
	-- lanes that end against the middle of a later lane
	for i = 1, #g.nodes do
		for a = 1, #g.links do
			for b in pairs(table.clone(g.links[a])) do
				if a < b and i ~= a and i ~= b then
					local _, d = nearestOnLink(g.nodes[i], g.nodes[a], g.nodes[b])
					if d <= JOIN then
						g.links[a][b], g.links[b][a] = nil :: any, nil :: any
						link(a, i)
						link(i, b)
					end
				end
			end
		end
	end
	for _, s in ipairs(map.spots) do
		g.spots[s.id] = s
		local p = { s.x, s.y, s.z }
		local n = nodeAt(p, math.huge)
		if n == 0 or dist(p, g.nodes[n]) > JOIN then
			local own = add(p)
			if n > 0 then
				link(own, n)
			end
			n = own
		end
		g.spotNode[s.id] = n
	end
	return g
end

-- The shortest way over the lanes, nil when the spots are not joined.
function M.path(g: Graph, from: string, to: string): Path?
	local key = from .. ">" .. to
	local known = g.paths[key]
	if known ~= nil then
		return known or nil
	end
	local a, b = g.spotNode[from], g.spotNode[to]
	local best: { [number]: number }, back: { [number]: number }, open: { [number]: boolean } = { [a] = 0 }, {}, { [a] = true }
	while true do
		local n, d = nil :: number?, math.huge
		for i in pairs(open) do
			if best[i] < d then
				n, d = i, best[i]
			end
		end
		if not n or n == b then
			break
		end
		open[n] = nil
		for m, len in pairs(g.links[n]) do
			if d + len < (best[m] or math.huge) then
				best[m], back[m], open[m] = d + len, n, true
			end
		end
	end
	if not best[b] then
		g.paths[key] = false
		return nil
	end
	local points: { Point } = {}
	local n: number? = b
	while n do
		table.insert(points, 1, g.nodes[n])
		n = back[n]
	end
	-- a spot within JOIN of a lane point shares its node: start and end on the spots themselves
	local s, e = g.spots[from], g.spots[to]
	points[1] = { s.x, s.y, s.z }
	if #points == 1 then
		points[2] = points[1]
	end
	points[#points] = { e.x, e.y, e.z }
	local at, sum = { 0 }, 0
	for i = 2, #points do
		sum += dist(points[i - 1], points[i])
		at[i] = sum
	end
	local path: Path = { points = points, at = at, length = sum }
	g.paths[key] = path
	return path
end

local function along(p: Path, d: number): (number, number, number)
	d = math.clamp(d, 0, p.length)
	for i = 2, #p.points do
		if d <= p.at[i] or i == #p.points then
			local a, b = p.points[i - 1], p.points[i]
			local len = p.at[i] - p.at[i - 1]
			local t = len > 0 and (d - p.at[i - 1]) / len or 1
			return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
		end
	end
	return p.points[1][1], p.points[1][2], p.points[1][3]
end

---------------------------------------------------------------------------------------------------------------------
-- Day plans
---------------------------------------------------------------------------------------------------------------------
-- An animal wanders between its places in a fixed round that fits a whole number of times into its hours, so it ends every
-- day where the next one starts.
local function wander(id: string, a: any, posFromClock: (number) -> number): Graze
	local legs: { Leg }, waits: { number }, walks, waited = {}, {}, 0, 0
	local n = #a.places * GRAZE_ROUNDS
	for i = 1, n do
		local from, to = a.places[(i - 1) % #a.places + 1], a.places[i % #a.places + 1]
		local length = dist(from, to)
		waits[i] = a.wait[1] + (a.wait[2] - a.wait[1]) * (hash(id .. i) % 1000 / 1000)
		legs[i] = { from = from, to = to, length = length, start = 0, walk = length / a.speed }
		walks += legs[i].walk
		waited += waits[i]
	end
	local first, last = posFromClock(a.hours[1]), posFromClock(a.hours[2])
	local loop = (last - first) / math.max(1, math.floor((last - first) / (walks + waited)))
	local stretch = math.max(0, (loop - walks) / waited)
	local at = 0
	for i, leg in ipairs(legs) do
		leg.start = at
		at += leg.walk + waits[i] * stretch
	end
	return { legs = legs, loop = loop, from = first, to = last, speed = a.speed }
end

local function grazing(gr: Graze, pos: number): Where
	local u = if pos > gr.from and pos < gr.to then (pos - gr.from) % gr.loop else 0
	local leg = gr.legs[1]
	for _, l in ipairs(gr.legs) do
		if u >= l.start then
			leg = l
		end
	end
	local k = leg.walk > 0 and math.clamp((u - leg.start) / leg.walk, 0, 1) or 1
	local a, b = leg.from, leg.to
	local moving = k > 0 and k < 1
	local yaw = math.rad((if k <= 0 then a else b)[4] or 0)
	local dx, dz = -math.sin(yaw), -math.cos(yaw)
	if moving then
		dx, dz = (b[1] - a[1]) / leg.length, (b[3] - a[3]) / leg.length
	end
	return { x = a[1] + (b[1] - a[1]) * k, y = a[2] + (b[2] - a[2]) * k, z = a[3] + (b[3] - a[3]) * k, dx = dx, dz = dz, moving = moving,
		inside = false, from = "", act = "graze", spot = "", seat = 0, speed = moving and gr.speed or 0 }
end

-- people: { [id] = { speed, day = { { hour, spot or { spots }, act } } or days = { day, day }, with = id, behind = studs } }; the fourth
-- thing in a row = what they carry on the way there. Two with one load between them: the first has the day and pair = studs between
-- them, the second { with = first, pair = the same }. They turn round on the spot, so whoever came last goes first on the way back.
-- They come out of a door and go in one after the other, so a load for two is never carried straight out of or into one.
function M.compile(g: Graph, people: { [string]: any }, clock: { cycle: number, posFromClock: (number) -> number }, graze: { [string]: any }?): { [string]: Mover }
	local out: { [string]: Mover } = {}
	for id, p in pairs(people) do
		if not p.with then
			local days: { { Stop } } = {}
			for d, plan in ipairs(p.days or { p.day }) do
				local stops: { Stop } = {}
				for i, e in ipairs(plan) do
					local spots = type(e[2]) == "table" and e[2] or { e[2] }
					table.insert(stops, { t = clock.posFromClock(e[1]), hour = e[1], spots = spots, act = e[3], key = id .. d .. "/" .. i, carry = e[4] })
				end
				table.sort(stops, function(a: Stop, b: Stop)
					return a.t < b.t
				end)
				table.insert(days, stops)
			end
			out[id] = { id = id, graph = g, speed = p.speed, days = days, cycle = clock.cycle, leader = nil, behind = p.behind or 0, pair = p.pair or 0, second = false, partner = nil, cover = p.cover, side = p.side or 0, graze = nil, gait = false }
		end
	end
	for id, p in pairs(people) do
		local lead = p.with and out[p.with]
		if lead and p.pair then
			out[id] = { id = id, graph = g, speed = lead.speed, days = lead.days, cycle = clock.cycle, leader = nil, behind = 0, pair = p.pair, second = true, partner = p.with, cover = nil, side = lead.side, graze = nil, gait = false }
			lead.partner = id
		elseif lead then
			out[id] = { id = id, graph = g, speed = lead.speed, days = lead.days, cycle = clock.cycle, leader = lead, behind = p.behind or 6, pair = 0, second = false, partner = nil, cover = nil, side = p.side or lead.side, graze = nil, gait = p.gait == true }
		end
	end
	for id, a in pairs(graze or {}) do
		out[id] = { id = id, graph = g, speed = a.speed, days = {}, cycle = clock.cycle, leader = nil, behind = 0, pair = 0, second = false, partner = nil, cover = nil, side = 0,
			graze = wander(id, a, clock.posFromClock), gait = true }
	end
	return out
end

-- Stop number i of a day, counting on into the days before (0 = the last stop of the day before).
local function stopAt(m: Mover, cycle: number, i: number): (Stop, number)
	local day = m.days[cycle % #m.days + 1]
	while i < 1 do
		cycle -= 1
		day = m.days[cycle % #m.days + 1]
		i += #day
	end
	return day[i], cycle
end

local function spotOf(s: Stop, cycle: number): string
	return #s.spots == 1 and s.spots[1] or s.spots[hash(s.key .. ":" .. cycle) % #s.spots + 1]
end

local function late(s: Stop, cycle: number): number
	return hash(s.key .. "-" .. cycle) % 1000 / 1000 * JITTER
end

local function still(m: Mover, spot: string, act: string): Where
	local s = m.graph.spots[spot]
	local yaw = math.rad(s.yaw or 0)
	return { x = s.x, y = s.y, z = s.z, dx = -math.sin(yaw), dz = -math.cos(yaw), moving = false, inside = act == "home", from = spot,
		act = act, spot = spot, seat = s.seat or 0, speed = 0 }
end

-- Children never stand still: they run an eight around the spot, out of it when they come and back to it before they go.
-- since, left = seconds since they arrived and until they set off again; behind = seconds one chases the other.
local function playing(w: Where, since: number, left: number, phase: number): Where
	local function spotAt(s: number): (number, number)
		local a = (s + phase) * PLAY.speed / PLAY.x
		local wide = math.clamp(math.min(s, since + left - s) / PLAY.ease, 0, 1)
		wide = wide * wide * (3 - 2 * wide)
		return math.sin(a) * PLAY.x * wide, math.sin(2 * a) * PLAY.z * wide
	end
	local x, z = spotAt(since)
	local nx, nz = spotAt(since + 0.1)
	local dx, dz = nx - x, nz - z
	local len = math.sqrt(dx * dx + dz * dz)
	w.x, w.z = w.x + x, w.z + z
	if len > 0.02 then
		w.dx, w.dz, w.moving, w.speed = dx / len, dz / len, true, len / 0.1
	end
	return w
end

-- Of two who carry together: does this one go first on the way to stop number i?
local function leads(m: Mover, cycle: number, i: number): boolean
	local n = (i - 1) % #m.days[cycle % #m.days + 1] + 1
	return (n % 2 == 1) ~= m.second
end

function M.at(m: Mover, cycle: number, pos: number): Where
	if m.graze then
		return grazing(m.graze, pos)
	end
	local day = m.days[cycle % #m.days + 1]
	local i = 0
	for n, s in ipairs(day) do
		if pos >= s.t + late(s, cycle) then
			i = n
		end
	end
	local s, c = stopAt(m, cycle, i)
	local gone = (cycle - c) * m.cycle + pos - s.t - late(s, c)
	local b, bc = stopAt(m, cycle, i - 1)
	local to, from = spotOf(s, c), spotOf(b, bc)
	local path = M.path(m.graph, from, to)
	if not path then
		local w = still(m, to, s.act)
		w.since = gone
		return w
	end
	local walked = gone * m.speed
	if m.pair == 0 and not m.leader and (walked >= path.length or path.length < 0.1) then
		local w = still(m, to, s.act)
		w.since = gone - path.length / m.speed
		local n, nc = day[i + 1], cycle
		local ahead = 0
		if not n then
			nc, ahead = cycle + 1, m.cycle
			n = m.days[nc % #m.days + 1][1]
		end
		w.left = ahead + n.t + late(n, nc) - pos
		if s.act == "play" then
			w = playing(w, gone - path.length / m.speed, w.left, m.behind)
		end
		return w
	end
	local moving, inside = walked < path.length, false
	local d, carry = math.min(walked, path.length) - m.behind, s.carry
	if m.pair > 0 then
		-- out of a door and into one they go one by one, elsewhere they stand as far apart as they walk
		local first = leads(m, c, i)
		local ahead = walked + (b.act == "home" and 0 or m.pair)
		local stop = (first or s.act == "home") and path.length or path.length - m.pair
		d = first and ahead or ahead - m.pair
		inside = d < 0 or d >= stop and s.act == "home"
		moving = d < stop and not inside
		d = math.clamp(d, 0, stop)
		carry = carry and not first and carry .. "_rear" or carry
	end
	if d < 0 then -- a wagon behind its horse is still on the last stretch of the way before
		local a, ac = stopAt(m, cycle, i - 2)
		local before = M.path(m.graph, spotOf(a, ac), from)
		if before then
			path, d = before, before.length + d
		end
		d = math.max(d, 0)
	end
	local x, y, z = along(path, d)
	local turn = TURN + m.side * 1.5 -- further out they take a bend wider
	local ax, _, az = along(path, d - turn)
	local bx, _, bz = along(path, d + turn)
	local dx, dz = bx - ax, bz - az
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-3 then
		dx, dz, len = 0, -1, 1
	end
	local side = m.side * math.clamp(math.min(d, path.length - d) / EASE, 0, 1)
	-- to their right, so two who meet pass each other; in the middle of a sharp bend (a short dx, dz) nearer the lane
	x, z = x - dz / (2 * turn) * side, z + dx / (2 * turn) * side
	return { x = x, y = y, z = z, dx = dx / len, dz = dz / len, moving = moving, inside = inside or not moving and s.act == "home", from = from,
		act = moving and "walk" or s.act, spot = to, seat = 0, speed = moving and m.speed or 0,
		carry = moving and carry or nil, partner = m.partner }
end

-- The moment somebody is living in, once a talk has kept them: time stands still while held, then runs faster until they
-- have caught up. All in server seconds.
function M.held(t: number, from: number?, to: number?): number
	if not from or t < from then
		return t
	end
	if not to or to < from then
		return from
	end
	return if t <= to then from else math.min(t, from + (t - to) * CATCH_UP)
end

export type Rain = { from: number, to: number? } -- server seconds; to = nil while it still falls

local function onWay(path: Path, d: number, spot: string, from: string, speed: number, act: string): Where?
	if d >= path.length then
		return nil
	end
	local x, y, z = along(path, d)
	local ax, _, az = along(path, d - TURN)
	local bx, _, bz = along(path, d + TURN)
	local dx, dz = bx - ax, bz - az
	local len = math.max(math.sqrt(dx * dx + dz * dz), 1e-3)
	return { x = x, y = y, z = z, dx = dx / len, dz = dz / len, moving = true, inside = false, from = from, act = act, spot = spot, seat = 0, speed = speed }
end

-- The way to cover from wherever the rain met them: along the lane to the nearer end of the stretch they were on, then on.
local function wayToCover(m: Mover, w: Where, cover: string): Path?
	local out = M.path(m.graph, w.spot, cover)
	if not w.moving then
		return out
	end
	local back = M.path(m.graph, w.from, cover)
	local stretch = M.path(m.graph, w.from, w.spot)
	if not (out and back and stretch) then
		return nil
	end
	-- how far along the stretch they are
	local here: Point, done, best = { w.x, w.y, w.z }, 0, math.huge
	for i = 2, #stretch.points do
		local q, d = nearestOnLink(here, stretch.points[i - 1], stretch.points[i])
		if d < best then
			best, done = d, stretch.at[i - 1] + dist(stretch.points[i - 1], q)
		end
	end
	local onward = stretch.length - done + out.length < done + back.length
	local points: { Point } = { here }
	if onward then
		for i, p in ipairs(stretch.points) do
			if stretch.at[i] > done then
				table.insert(points, p)
			end
		end
	else
		for i = #stretch.points, 1, -1 do
			if stretch.at[i] < done then
				table.insert(points, stretch.points[i])
			end
		end
	end
	for _, p in ipairs((if onward then out else back).points) do
		table.insert(points, p)
	end
	local at, sum = { 0 }, 0
	for i = 2, #points do
		sum += dist(points[i - 1], points[i])
		at[i] = sum
	end
	return { points = points, at = at, length = sum }
end

-- clockAt(server seconds) -> cycle, seconds since 06:00
function M.now(m: Mover, t: number, clockAt: (number) -> (number, number), rain: Rain?): Where
	if not (rain and m.cover) or t < rain.from then
		return M.at(m, clockAt(t))
	end
	local cover = m.cover :: string
	if not rain.to or t < rain.to then
		local w = M.at(m, clockAt(rain.from))
		if w.inside then
			return w
		end
		local path = wayToCover(m, w, cover)
		return path and onWay(path, (t - rain.from) * RUN, cover, w.from, RUN, "run") or still(m, cover, "home")
	end
	-- it has stopped: back out, to where the plan wants them by then
	local w = M.at(m, clockAt(rain.to))
	for _ = 1, 2 do
		local path = M.path(m.graph, cover, w.spot)
		w = M.at(m, clockAt(rain.to + (path and path.length or 0) / m.speed))
	end
	local path = M.path(m.graph, cover, w.spot)
	return path and onWay(path, (t - rain.to) * m.speed, w.spot, cover, m.speed, "walk") or M.at(m, clockAt(t))
end

---------------------------------------------------------------------------------------------------------------------
-- Checks (offline tests, and a warning at start-up)
---------------------------------------------------------------------------------------------------------------------
function M.problems(movers: { [string]: Mover }): { string }
	local out: { string } = {}
	for id, m in pairs(movers) do
		for c = 0, #m.days - 1 do
			for i, s in ipairs(m.days[c + 1]) do
				local b, bc = stopAt(m, c + #m.days, i - 1)
				local nextT = m.days[c + 1][i + 1]
				local after = nextT and nextT.t or m.cycle + m.days[(c + 1) % #m.days + 1][1].t
				for _, to in ipairs(s.spots) do
					if not m.graph.spots[to] then
						table.insert(out, string.format("%s: no spot %s", id, to))
						continue
					end
					for _, from in ipairs(b.spots) do
						local p = m.graph.spots[from] and M.path(m.graph, from, to)
						if not p then
							table.insert(out, string.format("%s: no way from %s to %s", id, from, to))
						elseif p.length / m.speed + JITTER > after - s.t then
							table.insert(out, string.format("%s: %s to %s takes %.0f s, only %.0f s in the plan (day %d)", id, from, to, p.length / m.speed + JITTER, after - s.t, bc))
						end
					end
				end
			end
		end
	end
	for id, m in pairs(movers) do
		for c = 0, (m.pair > 0 and not m.second) and #m.days - 1 or -1 do
			local day = m.days[c + 1]
			if #day % 2 == 1 and day[#day].act ~= "home" then -- behind a door they may change places
				table.insert(out, string.format("%s: two who carry together need an even number of stops a day, or to end it indoors (day %d)", id, c))
			end
			for i, s in ipairs(day) do
				local b = stopAt(m, c + #m.days, i - 1)
				local a = stopAt(m, c + #m.days, i - 2)
				local way = M.path(m.graph, b.spots[1], s.spots[1])
				local before = M.path(m.graph, a.spots[1], b.spots[1])
				if not way or not before then
					continue
				end
				if s.carry and (s.act == "home" or b.act == "home") then
					table.insert(out, string.format("%s: a load for two can't go through the door between %s and %s", id, b.spots[1], s.spots[1]))
				end
				if way.length < 2 * m.pair then
					table.insert(out, string.format("%s: %s to %s is too short for two with a load", id, b.spots[1], s.spots[1]))
				end
				-- they turn round on the spot, so the new way begins as the old one ended
				local x, _, z = along(way, m.pair)
				local bx, _, bz = along(before, before.length - m.pair)
				if b.act ~= "home" and (x - bx) ^ 2 + (z - bz) ^ 2 > 1 then
					table.insert(out, string.format("%s: at %s the way on is not the way they came", id, b.spots[1]))
				end
			end
		end
		if m.cover and not m.graph.spots[m.cover] then
			table.insert(out, string.format("%s: no cover %s", id, m.cover))
		end
	end
	table.sort(out)
	return out
end

return M

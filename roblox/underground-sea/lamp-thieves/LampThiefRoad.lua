--!strict
-- Purpose: where a lamp thief climbs: the timber of each ship from under the water up to her stern lamp, and the ship's frame. Pure numbers, the same on server and client.
-- Dependencies: LivePose. No instances.
-- Public: Lines[hull], use(ShipConfig) once at the start, of(hull) -> road?, frame(x, y, z, yaw, pitch, roll) -> Frame, path(road, frame) -> world.path, coil(road, SnufferMotion.wind) -> the snuffer's road or nil, lamp(road, frame), at(frame, v), toGame(v) -> x, y, z, fromGame(x, y, z) -> vector, water / into / back (the ship's own water, see there).
--
-- Axes in here, for ships and for the world alike: (z, x, y) of the game, so x runs aft, y to starboard, z up. It is a turn, no mirror.
local V, norm, len, cross = vector.create, vector.normalize, vector.magnitude, vector.cross
local Live = require("./LivePose")
type Frame = Live.Frame
export type Line = { deck: number, x: number, lamp: vector, stern: { { number } }, stalk: number, post: { { number } }?, turns: number? }
export type Road = { hull: string, stem: { vector }, run: { number }, out: { vector }, lamp: vector, last: number, foot: number, seat: number, line: Line, coil: any? }

local Road = {}

-- Measured on the ships' meshes (tools: tests/hulls.py). stern: { height over the waterline, how far aft } of the outermost wood at the lamp's side of the ship,
-- the last point is where claws can hold no higher. stalk: how high its hind hooks sit when it takes the lamp.
-- deck: how far aft people can walk (ShipDeck). turns: only ships the snuffer can wind itself round have it; post: the stern and the lamp's own post, seen from the lamp { aft, up }.
Road.Lines = {
	StormCutter = { deck = 36, x = 0, lamp = V(39.2, 0, 13.2), stern = { { -4, 35 }, { 1, 40.3 }, { 8, 42.3 } }, stalk = -5 },
	Lifter = { deck = 36, x = 16.2, lamp = V(35.1, 16.2, 16.7), stern = { { -4, 40 }, { 1, 43 }, { 8, 44.3 } }, stalk = -3 },
	Cog = { deck = 45, x = 3, lamp = V(46.2, 3, 34.8), stern = { { -4, 46 }, { 8, 47 }, { 38, 47 } }, stalk = 11 },
	Longship = { deck = 40, x = 0, lamp = V(51.6, 0, 20.3), stern = {}, stalk = 0, turns = 2 },
	WhiteOak = { deck = 62, x = -8.3, lamp = V(67.6, -8.3, 33), stern = { { -4, 53 }, { 1, 59 }, { 6, 65 }, { 14, 68 }, { 24, 70 } }, stalk = 8 },
	Ironside = { deck = 74, x = -9.6, lamp = V(78.7, -9.6, 35.9), stern = { { -4, 69 }, { 1, 75 }, { 14, 78 }, { 24, 82 } }, stalk = 10 },
	Jaeger = { deck = 82, x = 0, lamp = V(104, 0, 41.1), stern = { { -4, 88 }, { 8, 90 }, { 26, 90 } }, stalk = 18, turns = 1.83,
		post = { { -16, -45 }, { -14, -33 }, { -14, -17 }, { -9.1, -7 }, { -8.2, 0 }, { -6.5, 3.5 }, { -3, 6 }, { 0, 6.4 } } },
	Coaster = { deck = 20, x = 2.6, lamp = V(20, 2.6, 8.9), stern = { { -3, 20 }, { 1, 23 }, { 6.5, 25.5 } }, stalk = -8 },
	BellTender = { deck = 20, x = 7.8, lamp = V(18.9, 7.8, 9.3), stern = { { -3, 22 }, { 1, 24 }, { 6, 23.5 } }, stalk = -7 },
} :: { [string]: Line }

-- The same for the smaller hulls some places still have (plain boxes until the fleet's meshes are in): a flat transom, and a post for the lantern where ShipConfig.LampPosts
-- gives one: { aft, up } seen from the lamp.
local SMALL = {
	Coaster = { deck = 11, x = 0, stern = { { -3, 13 }, { 1, 13 }, { 2.6, 13 } }, stalk = -11 },
	Longship = { deck = 28.6, x = 0, stern = {}, stalk = -9, turns = 2.1 },
	WhiteOak = { deck = 34, x = 0, stern = { { -4, 41 }, { 8, 41 }, { 16, 41 } }, stalk = 1 },
	Jaeger = { deck = 46, x = 0, stern = {}, stalk = 7, turns = 2 },
} :: { [string]: any }

function Road.use(config: any)
	for hull, small in SMALL do
		local l = (config.Lamps[hull] or {}).stern
		if l and len(V(l.z, l.x, l.y) - Road.Lines[hull].lamp) > 6 then
			local post = (config.LampPosts or {})[hull]
			Road.Lines[hull] = { deck = small.deck, x = small.x, lamp = V(l.z, l.x, l.y), stern = small.stern, stalk = small.stalk, post = small.turns and post, turns = post and small.turns or nil }
		end
	end
end

local BELOW = 60 -- studs of road under the water: straight down, nobody sees it there
local HALF = 0.75 -- half the thickness of what the hooks close round

-- the longship's crook, laid out as the animals were made on it (lamp at its own zero)
local CROOK = { { -4.4, -26.6 }, { 2.2, -17.6 }, { 6.2, -9.6 }, { 7.2, -2.6 }, { 5.4, 2.8 }, { 2.0, 4.2 }, { 0, 2.6 } }

local function round(points: { vector }, many: number): { vector } -- a smooth line through the points, evenly spaced
	local fine = {}
	for i = 1, #points - 1 do
		local a, b, c, d = points[math.max(1, i - 1)], points[i], points[i + 1], points[math.min(#points, i + 2)]
		for k = 0, 11 do
			local t = k / 12
			table.insert(fine, b + (c - a) * 0.5 * t + (a * 2 - b * 5 + c * 4 - d) * 0.5 * t * t + (b * 3 - a - c * 3 + d) * 0.5 * t ^ 3)
		end
	end
	table.insert(fine, points[#points])
	local run = { 0 }
	for i = 2, #fine do run[i] = run[i - 1] + len(fine[i] - fine[i - 1]) end
	local out, k = {}, 1
	for i = 0, many do
		local s = run[#run] * i / many
		while k < #fine - 1 and run[k + 1] < s do k += 1 end
		table.insert(out, fine[k] + (fine[k + 1] - fine[k]) * ((s - run[k]) / math.max(1e-6, run[k + 1] - run[k])))
	end
	return out
end

Road.round = round

local LONG = { Back = 4, Coil = 24, Rail = 0.55, Open = 11, Deep = -8, Away = { x = 0.8, y = -1, z = -0.6 } } -- how the snuffer lies: SnufferMotion.wind
local START = { Longship = -6.78 } :: { [string]: number } -- radians round the timber at which it leaves the water; the others: straight aft
-- The snuffer's road round a ship's lamp post, or nil where there is no room for it. wind = SnufferMotion.wind (the server and the client have it loaded anyway).
function Road.coil(road: Road, wind: (stem: { vector }, options: any) -> any): any
	local line = road.line
	if not line.turns then return nil end
	if not road.coil then
		local raw = {}
		for _, q in line.post or CROOK do table.insert(raw, line.lamp + V(q[1], 0, q[2])) end
		if not line.post then table.insert(raw, 1, raw[1] + V(-6.6, 0, -9)) end
		local stem = round(raw, 49)
		local all = 0
		for i = 2, #stem do all += len(stem[i] - stem[i - 1]) end
		local to = all - LONG.Back
		road.coil = wind(stem, { From = to - LONG.Coil, To = to, Turns = line.turns, Start = START[road.hull] or -0.5, Rail = LONG.Rail, Open = LONG.Open, Deep = LONG.Deep, Away = LONG.Away })
	end
	return road.coil
end

local made: { [string]: Road } = {}
function Road.of(hull: string): Road?
	if made[hull] then return made[hull] end
	local line = Road.Lines[hull]
	if not line then return nil end
	local raw = {}
	if #line.stern == 0 then
		for _, q in line.post or CROOK do table.insert(raw, line.lamp + V(q[1], 0, q[2])) end
	else
		for _, q in line.stern do table.insert(raw, V(q[2] - HALF, line.x, q[1])) end
	end
	local stem = round(raw, 40)
	for i = 1, 6 do table.insert(stem, 1, stem[1] + V(0, 0, -BELOW / 6)) end
	local run, out = { 0 }, {}
	for i = 2, #stem do run[i] = run[i - 1] + len(stem[i] - stem[i - 1]) end
	for i = 1, #stem do
		local a = norm(stem[math.min(#stem, i + 1)] - stem[math.max(1, i - 1)])
		out[i] = norm(V(a.z, 0, -a.x)) -- away from the ship
	end
	local foot, seat = 0, 0
	for i = 1, #stem do
		if stem[i].z < 0 then foot = run[i] end
		if stem[i].z < line.stalk then seat = run[i] end
	end
	local road: Road = { hull = hull, stem = stem, run = run, out = out, lamp = line.lamp, last = run[#run], foot = foot, seat = seat, line = line }
	made[hull] = road
	return road
end

function Road.fromGame(x: number, y: number, z: number): vector
	return V(z, x, y)
end
function Road.toGame(v: vector): (number, number, number)
	return v.y, v.z, v.x
end

-- the ship's zero and axes, out of the numbers of ShipService.pose or ShipClient's pose (the same turns as ShipSim.toWorld)
function Road.frame(x: number, y: number, z: number, yaw: number, pitch: number, roll: number): Frame
	local cr, sr, cp, sp, cy, sy = math.cos(roll), math.sin(roll), math.cos(pitch), math.sin(pitch), math.cos(yaw), math.sin(yaw)
	local function turn(px: number, py: number, pz: number): vector
		local x1, y1 = px * cr - py * sr, px * sr + py * cr
		local y2, z2 = y1 * cp - pz * sp, y1 * sp + pz * cp
		return V(-x1 * sy + z2 * cy, x1 * cy + z2 * sy, y2)
	end
	return { p = V(z, x, y), x = turn(0, 0, 1), y = turn(1, 0, 0), z = turn(0, 1, 0) }
end

-- The animals live in the ship's own water: it goes and turns with her, but not with the waves. In the world's axes a sailing ship would run away from their
-- springs, and thousands of studs from zero small numbers are lost. water(x, z, yaw): where that is; into(w, game's x, y, z) and back(w, vector) -> game's x, y, z.
export type Water = { x: number, z: number, c: number, s: number }
function Road.water(x: number, z: number, yaw: number): Water
	return { x = x, z = z, c = math.cos(yaw), s = math.sin(yaw) }
end
function Road.into(w: Water, x: number, y: number, z: number): vector
	local dx, dz = x - w.x, z - w.z
	return V(dx * w.s + dz * w.c, dx * w.c - dz * w.s, y)
end
function Road.back(w: Water, v: vector): (number, number, number)
	return w.x + v.y * w.c + v.x * w.s, v.z, w.z - v.y * w.s + v.x * w.c
end

local function way(f: Frame, v: vector): vector
	return f.x * v.x + f.y * v.y + f.z * v.z
end
function Road.at(f: Frame, v: vector): vector
	return f.p + way(f, v)
end
function Road.lamp(road: Road, f: Frame): vector
	return Road.at(f, road.lamp)
end

-- the timber as the stalk asks for it: a point s studs along, the way it climbs, and the side it sits on
function Road.path(road: Road, f: Frame): (s: number) -> (vector, vector, vector)
	local stem, run, out = road.stem, road.run, road.out
	return function(s: number)
		local a, b = 1, #run
		while b - a > 1 do
			local m = (a + b) // 2
			if run[m] <= s then a = m else b = m end
		end
		local k = (s - run[a]) / (run[b] - run[a])
		local u = math.clamp(k, 0, 1)
		local o = norm(out[a] + (out[b] - out[a]) * u)
		return Road.at(f, stem[a] + (stem[b] - stem[a]) * k), way(f, norm(cross(V(0, 1, 0), o)) * -1), way(f, o)
	end
end

return Road

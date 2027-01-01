-- Purpose: proves the water function offline: same answer on two sides, no jumps, dry towns, gentle slopes, disturbances.
-- Run: sh roblox/sea/test/run.sh <folder with the luau command>. Prints ok or FAIL per check.
local Config = require("./SeaConfig")
local Sea = require("./Sea")
local Surface = require("./SeaSurface")
local failed = 0
local function check(name, good, note)
	print((good and "ok    " or "FAIL  ") .. name .. (note and ("  " .. note) or ""))
	failed += good and 0 or 1
end
Sea.setClock(0, 1)
Sea.setRough(1, 1, 0, 1)
local seed = 7
local function rnd(a, b)
	seed = (seed * 16807) % 2147483647
	return a + (b - a) * seed / 2147483647
end

-- 1. the answer depends on place and time alone, not on what was asked before
local worst = 0
for _ = 1, 3000 do
	local x, z, t = rnd(-24000, 24000), rnd(-18000, 19000), rnd(0, 1e6)
	local a = Sea.height(x, z, t)
	Sea.sample(rnd(-9000, 9000), rnd(-9000, 9000), rnd(0, 1e6))
	Sea.current(rnd(-9000, 9000), rnd(-9000, 9000), t + 5)
	worst = math.max(worst, math.abs(a - Sea.height(x, z, t)))
end
check("same place and time, same height", worst == 0, ("worst %.6f"):format(worst))

-- 2. no jumps from one moment to the next, at real server times (about 1.8e9)
local jump = 0
for _ = 1, 400 do
	local x, z, t = rnd(-24000, 24000), rnd(-18000, 19000), 1.7979e9 + rnd(0, 20000)
	local last = Sea.height(x, z, t)
	for i = 1, 40 do
		local y = Sea.height(x, z, t + i / 30)
		jump = math.max(jump, math.abs(y - last))
		last = y
	end
end
check("no jumps between frames", jump < 3.2, ("largest step %.2f studs in 1/30 s"):format(jump))

-- 3. the sea never reaches the green land
local high, where = -99, ""
for _, b in Config.Beaches do
	for _ = 1, 400 do
		local x, z = b.x + rnd(-b.r, b.r), b.z + rnd(-b.r, b.r)
		local d = Sea.shore(x, z)
		if d > 0 or d < -40 then
			continue
		end
		for t = 17000, 17300, 2 do
			local y = Sea.height(x, z, t)
			if y > high then
				high, where = y, b.id
			end
		end
	end
end
check("highest water at the shore stays under 5 studs", high < 5, ("%.2f at %s"):format(high, where))

-- 4. a hull can climb what the open sea and the great wave throw at it
for _, spot in { { "orchard", -14800, 1800 }, { "storm", -21500, -6500 }, { "north", 0, -18000 }, { "reefs", 20000, 0 }, { "south", 4000, 17500 }, { "great wave", -10700, -1500 } } do
	local lo, hi, steep = 1e9, -1e9, 0
	for t = 17085, 17185, 1.5 do
		for i = -10, 10 do
			local x = spot[2] + i * 60
			local a, b = Sea.height(x, spot[3], t), Sea.height(x + 50, spot[3], t)
			lo, hi, steep = math.min(lo, a), math.max(hi, a), math.max(steep, math.abs(a - b) / 50)
		end
	end
	check("sailable: " .. spot[1], steep < 1.1, ("%.0f studs from trough to crest, steepest %.0f degrees under a hull"):format(hi - lo, math.deg(math.atan(steep))))
end

-- 5. disturbances come, stay in place and go
local t = 100
local x, z = -14800, 1800
local calm = Sea.height(x, z, t)
for _, d in {
	{ kind = "swell", radius = 90, height = 30, dirX = 1, dirZ = 0, speed = 0 }, { kind = "hollow", radius = 200, height = 40, spin = 2 },
	{ kind = "rogue", radius = 90, height = 60, dirX = 1, dirZ = 0, speed = 0, span = 900 }, { kind = "ring", radius = 60, height = 20, speed = 8 }, { kind = "hush", radius = 600, strength = 1 },
} do
	d.x, d.z, d.t0, d.t1 = x, z, t - 10, t + 10
	Sea.setDisturbances({ d })
	local best = 0
	for i = 0, 40 do
		best = math.max(best, math.abs(Sea.height(x + i * 10, z, t) - (function() Sea.setDisturbances({}) local y = Sea.height(x + i * 10, z, t) Sea.setDisturbances({ d }) return y end)()))
	end
	local after = Sea.height(x, z, t + 60)
	Sea.setDisturbances({})
	check("disturbance " .. d.kind, best > 1 and math.abs(after - Sea.height(x, z, t + 60)) < 1e-6, ("moves the water %.1f studs, gone afterwards"):format(best))
end
check("calm again", Sea.height(x, z, t) == calm)

-- 5b. the leviathans: each has her own sign, a ship can climb it, nothing jumps, and the sea forgets her
do
	local Beast = require("./SeaBeast")
	local X, Z, T = -21504, -6528, 1000
	local ways = {
		lotan = { { T, X - 1500, Z, -230 }, { T + 8, X - 300, Z, -170 }, { T + 16, X + 900, Z, -180 }, { T + 20, X + 1300, Z, 150 }, { T + 25, X + 1700, Z + 500, 480 }, { T + 30, X + 1700, Z + 1100, -100 }, { T + 36, X + 1400, Z + 1600, -600 } },
		kishar = { { T, X - 400, Z, -560 }, { T + 40, X + 400, Z, -560 } }, shaqum = { { T, X - 2200, Z, -260 }, { T + 12, X, Z, -230 }, { T + 30, X + 3400, Z, -230 } },
		nuru = { { T, X, Z, -560 }, { T + 60, X + 60, Z, -560 } }, labbu = { { T, X, Z, -500, 0 }, { T + 20, X, Z, -500, 1 }, { T + 40, X, Z, -500, 1 } },
	}
	for who, path in ways do
		local record: any = { who = who, path = path }
		if who == "kishar" then
			record.feet = { { X + 200, Z + 300, T + 6, 1 }, { X - 200, Z - 300, T + 15, 1 } }
		end
		Sea.setRough(0.01, 0.01, 0, 1)
		Sea.setBeasts({ record })
		local rise, fall, steep, jump, calm, white, pull = 0, 0, 0, 0, 1, 0, 0
		local beast = Sea.beasts()[1]
		for i = 0, 39999 do
			local t = T + 2 + i % 41 * 0.9
			local px, pz = X + (i * 97) % 3610 - 1500, Z + (i * 61) % 2430 - 900
			local y, foam, left = Beast.at(beast, px, pz, t)
			rise, fall, calm, white = math.max(rise, y), math.min(fall, y), math.min(calm, left), math.max(white, foam)
			local inside = false -- where her body fills the hole there is no water to see
			for _, g in beast.gates do
				inside = inside or (px - g.x) ^ 2 + (pz - g.z) ^ 2 < 175 ^ 2
			end
			steep = if inside then steep else math.max(steep, math.abs((Beast.at(beast, px + 3, pz, t)) - y) / 3, math.abs((Beast.at(beast, px, pz + 3, t)) - y) / 3)
			jump = if inside then jump else math.max(jump, math.abs((Beast.at(beast, px, pz, t + 1 / 60)) - y))
			local vx, vz = Beast.pull(beast, px, pz, t)
			pull = math.max(pull, math.sqrt(vx * vx + vz * vz))
		end
		check("the sea tells of " .. who, rise - fall > 12 and steep < 1.1 and jump < 2 and pull < 40, ("up %.0f, down %.0f, steepest %.2f, most in one frame %.2f, calm down to %.2f, white %.2f, stream %.0f"):format(rise, fall, steep, jump, calm, white, pull))
		check("and forgets her", (Beast.at(beast, X, Z, beast.to + 1)) == 0 and (Beast.at(beast, X + 9000, Z, T + 10)) == 0)
	end
	-- places added at the end of her way leave the water of this moment as it was
	local short, long = table.move(ways.lotan, 1, 5, 1, {}), ways.lotan
	local a, b = Beast.build({ who = "lotan", path = short }) :: any, Beast.build({ who = "lotan", path = long }) :: any
	local off = 0
	for i = 0, 400 do
		off = math.max(off, math.abs((Beast.at(a, X + i * 5, Z + i % 40 * 20, T + 14)) - (Beast.at(b, X + i * 5, Z + i % 40 * 20, T + 14))))
	end
	check("new places don't disturb the water of now", off < 1, ("%.2f studs"):format(off))
	check("a bad record is no leviathan", Beast.build({ who = "whale", path = short }) == nil and Beast.build({ who = "lotan", path = { { 1, 0, 0, 0 } } }) == nil and Beast.build({ who = "lotan", path = { { 2, 0, 0, 0 }, { 1, 0, 0, 0 } } }) == nil)
	Sea.setBeasts({ { who = "lotan", path = long } })
	local clock = os.clock()
	for i = 1, 4000 do
		Beast.at(Sea.beasts()[1], X + i % 60 * 20, Z + i % 50 * 18, T + 22)
	end
	print(("cost: %.2f microseconds a corner near her"):format((os.clock() - clock) / 4000 * 1e6))
	Sea.setBeasts({})
	Sea.setRough(1, 1, 0, 1)
end

-- 6. the tide: every state comes, its end is right, and the flood gives time to walk home
local seen, slip = {}, 0
for s = 0, 18000, 7 do
	local _, _, state, left = Sea.tide(s)
	seen[state] = (seen[state] or 0) + 7
	local _, _, still = Sea.tide(s + left - 0.05)
	if still ~= state then
		slip += 1
	end
end
check("four states, right ends", seen.high and seen.ebb and seen.low and seen.flood and slip == 0, ("low water %.0f real minutes a day"):format((seen.low or 0) / 240))
local fastest = 0
for s = 0, 18000, 5 do
	fastest = math.max(fastest, (Sea.level(-10400, -1400, s + 5) - Sea.level(-10400, -1400, s)) / 5)
end
-- the flattest beach rises 27 studs over 1000 studs of sand
check("the flood walks slower than a player", fastest / (27 / 1000) < 14, ("front %.1f studs a second at most, a player walks 16"):format(fastest / (27 / 1000)))

-- 7. the drawn surface shows the same water a ship feels
local tones = { foam = { 1, 1, 1 }, sand = { 1, 1, 1 }, light = { 1, 1, 1 } }
for _, r in Config.Regions do
	tones[r.id] = { deep = { 0, 0, 0 }, mid = { 0, 0, 0 }, shallow = { 0, 0, 0 }, glow = { 0, 0, 0 } }
end
local s = Surface.new({ n = 40, cell = 6.4, levels = 5 }, tones)
s:follow(x, z)
s:update(t, 1, 5)
local off = 0
for i = 1, s.first[2] - 1 do
	off = math.max(off, math.abs(s.y[i] - Sea.height(s.x[i], s.z[i], t)))
end
check("drawn water and felt water agree near the camera", off < 1.2, ("largest gap %.2f studs"):format(off))
-- 8. a ship at full sail trails a wake that breaks open and is gone after Config.Wake.Seconds
do
	local ship = { x = 4000, z = 17500, yaw = 0, speed = 56, length = 100, beam = 25, slam = 0 }
	local function foamOf(ships: { any }): any
		local s = Surface.new({ n = 96, cell = 8, levels = 1 }, tones)
		s:follow(ship.x, ship.z + 200)
		s.ships = ships
		s:update(100, 1, 1)
		return s
	end
	local with, without = foamOf({ ship }), foamOf({})
	local function band(from: number, to: number): (number, number)
		local n, foamy, open = 0, 0, 0
		for i = 1, with.count do
			local x, z = with.cx + with.gx[i] - ship.x, with.cz + with.gz[i] - ship.z
			if z > from and z < to and math.abs(x) < 20 then
				n += 1
				local more = with.foam[i] - without.foam[i]
				foamy += more
				open += if more < 0.1 then 1 else 0
			end
		end
		return foamy / math.max(n, 1), open / math.max(n, 1)
	end
	local near, nearOpen = band(50, 90)
	local mid, midOpen = band(110, 170)
	local last = band(275, 380)
	check("a wake breaks open", near > 0.2 and near > mid * 1.5 and midOpen > nearOpen and last < 0.01,
		("white %.2f, %.2f, %.2f along it; open water %.0f%%, then %.0f%%"):format(near, mid, last, nearOpen * 100, midOpen * 100))
end
-- 8b. water thrown up by a hull falls back white beside her, stays where it fell while she sails on, and is gone after Config.Churn.Seconds
do
	local churn = require("./SeaChurn").new()
	local ship: any = { x = 4000, z = 17500, yaw = 0, speed = 56, length = 100, beam = 25, slam = 0 }
	churn:step(100, { ship })
	local before = churn:at(4025, 17495)
	local function most(side: number, z: number): number
		local w = 0
		for a = -30, 30, 3 do
			for b = 6, 34, 3 do
				w = math.max(w, churn:at(ship.x + side * b, z + a))
			end
		end
		return w
	end
	for i = 1, 40 do
		ship.star = math.sin(math.pi * math.min(i / 20, 1)) * 0.9
		ship.z -= 56 / 20
		churn:step(100 + i / 20, { ship })
	end
	local star, port, count = most(1, 17460), most(-1, 17460), #churn.patches
	churn:step(100.5 + Config.Churn.Seconds + 1, { ship })
	check("a fall leaves white water on its own side", before == 0 and star > 0.5 and port == 0 and count == 1 and #churn.patches == 0,
		("white %.2f to starboard, %.2f to port, %d patch"):format(star, port, count))
end
-- 9. the flat sea reaches the horizon from everywhere, leaves no gap to the waves and costs next to nothing
do
	local Far, Field = require("./SeaFar"), require("./SeaField")
	local tiles = Far.tiles(tones)
	local size = Config.Look.Tile
	local lying: { [string]: boolean } = {}
	for _, tile in tiles do
		lying[tile.x .. "," .. tile.z] = true
	end
	local spots, bare, skirtShort, high = 0, 0, 0, -math.huge
	for px = -30000, 30000, 500 do
		for pz = -30000, 30000, 500 do
			if Field.shore(px, pz) > 300 then
				spots += 1
				if not lying[(math.floor(px / size) + 0.5) * size .. "," .. (math.floor(pz / size) + 0.5) * size] then
					bare += 1
				end
			end
		end
	end
	-- a fixed piece that makes room is always covered by the waves and the pieces that travel with them
	for shift = 0, size, 128 do
		for _, tile in tiles do
			if Far.under(tile, shift, -shift) and math.max(math.abs(tile.x - shift), math.abs(tile.z + shift)) + size / 2 > size * 2 then
				skirtShort += 1
			end
		end
	end
	for _, tile in tiles do
		for _, s in tile.spots do
			high = math.max(high, Far.level(tile, 100) - Sea.level(s[1], s[2], 100))
		end
	end
	local clock = os.clock()
	for _, tile in tiles do
		Far.level(tile, 100)
	end
	local turn = (os.clock() - clock) * 1000
	check("flat sea to the horizon", bare == 0 and skirtShort == 0 and high < 0 and #Far.skirt() == 12,
		("%d pieces, %d triangles, %d spots without sea of %d, a full turn of the tide costs %.1f ms"):format(#tiles + 12, (#tiles + 12) * 12, bare, spots, turn))
end
-- 10. the old water that stays (rivers, the Sunless Sea) meets a sea that doesn't sink away from it
do
	local worst, name = 0, ""
	local meets = { { "Astorre meltwater", -9694, -3361 }, { "River of Wine", -9590, 300 }, { "Ravine", 2752, 608 }, { "Arrendell", 2352, 5648 }, { "Bay stream", 993, -4973 } }
	for a = 0, 350, 10 do
		table.insert(meets, { "Sunless Sea", 9560 + 5150 * math.cos(math.rad(a)), 960 + 5150 * math.sin(math.rad(a)) })
	end
	for _, m in meets do
		for time = 0, 86400, 300 do
			local low = -Sea.level(m[2] :: number, m[3] :: number, time)
			if low > worst then
				worst, name = low, m[1] :: any
			end
		end
	end
	check("no step beside the old water", worst < 0.5, ("the sea sinks %.2f studs at most, %s"):format(worst, name))
end
-- 12. the time to the next great wave is true: its crest stands there then
do
	local bx, bz = -10900, 1790
	local wait, strength = Sea.nextGreat(bx, bz, 1000)
	local place, best, at = Sea.place(bx, bz), -1, 0
	for s = 0, 96, 0.5 do
		local lift = select(7, Sea.surface(place, bx, bz, 1000 + s, 0)) :: number
		if lift > best then
			best, at = lift, s
		end
	end
	check("the next great wave comes when promised", strength > 0 and math.abs(at - wait) < 4, ("said %.1f s, crest of %.0f studs after %.1f s"):format(wait, best, at))
end
-- 13. everyone aboard stands on the same sea: a player's clock is off by some 30 ms, and the news of a storm reaches them 0.4 s late
do
	local X, Z, START = -21450, -6500, 4000
	local worst, wild = 0, 0
	for t = START - 10, START + 60, 0.1 do
		Sea.setRough(1, 1.4, START, START + Config.WeatherSeconds)
		local server = Sea.height(X, Z, t)
		wild = math.max(wild, math.abs(server))
		if t < START + 0.4 then
			Sea.setRough(1, 1, 0, 1)
		end
		for _, off in { -0.03, 0.03 } do
			worst = math.max(worst, math.abs(Sea.height(X, Z, t + off) - server))
		end
	end
	Sea.setRough(1, 1, 0, 1)
	check("the same sea for everyone aboard", worst < 1.5, ("at most %.2f studs apart in a storm with waves of %.0f studs"):format(worst, wild))
end
-- 11. light on the water: finite colours, the sun's road only on the sun's side, turquoise shallows left alone, a storm greyer than a clear day
do
	local Light = require("./SeaLight")
	local day = { hour = 16, toward = { 0.98, 0.88, 0.73 }, away = { 0.57, 0.53, 0.72 }, high = { 0.48, 0.61, 0.72 }, sun = { 1, 0.9, 0.82 }, road = 0.85 }
	local night = { hour = 0, toward = { 0.35, 0.42, 0.58 }, away = { 0.24, 0.3, 0.47 }, high = { 0.13, 0.17, 0.32 }, sun = { 0.7, 0.78, 0.94 }, road = 0.35 }
	local bad = 0
	local function look(air: any, side: number, c: { number }): (number, number, number)
		local r, g, b = Light.shade(air, side * 0.97, 0.243, 0, 0, 1, 0, 0, 0.3, 0.7, 0.6, c[1], c[2], c[3], 0, 200, c[2] > 0.4 and 1 or 0, 0, Light.path(air, side * 0.97, 0.243, 0, 200, -200 * side, 3, 5, 6.4) * 0 + (side < 0 and 0.5 or 0))
		for _, v in { r, g, b } do
			if v ~= v or v < 0 or v > 1 then
				bad += 1
			end
		end
		return r, g, b
	end
	for hour = 0, 23.5, 0.5 do
		for _, height in { -0.6, 0, 0.3, 1 } do
			look(Light.air({ night, day }, hour, math.sqrt(1 - height * height), height, 0, hour / 24), 1, { 0.06, 0.16, 0.24 })
		end
	end
	local deep, clear = { 0.06, 0.16, 0.24 }, { 0.3, 0.6, 0.56 }
	local air = Light.air({ night, day }, 16, 0.97, 0.243, 0, 0)
	local storm = Light.air({ night, day }, 16, 0.97, 0.243, 0, 1)
	local to, from = (look(air, -1, deep)), (look(air, 1, deep))
	local grey = (look(storm, -1, deep))
	local shallow = (look(air, -1, clear)) - clear[1]
	-- the veil of rain swallows what is far and under it, and nothing else
	local function veil(side: number, away: number): number
		local function red(a: any): number
			return (Light.shade(a, 0, 0.1, side, 0, 1, 0, 0, 0.3, 0.7, 0.6, 0.06, 0.16, 0.24, 0, away, 0, 0, 0))
		end
		local wet: any = table.clone(storm)
		wet.rain, wet.rainTone = { 0, 1 }, { 0.9, 0.9, 0.9 }
		return red(wet) - red(storm)
	end
	check("rain veil", veil(-1, 1600) > 0.3 and veil(1, 1600) == 0 and veil(-1, 300) == 0, ("far water under it moves by %.2f"):format(veil(-1, 1600)))
	check("light on the water", bad == 0 and to > from + 0.1 and grey < to and shallow < (to - deep[1]) * 0.5,
		("towards the sun %.2f, away %.2f, in a storm %.2f; shallows change by %.2f; %d bad colours"):format(to, from, grey, shallow, bad))
end
do
	-- clear water: open looking down, closed at a flat angle, under foam and at its edge
	local Clear, Surface, Light = require("./SeaClear"), require("./SeaSurface"), require("./SeaLight")
	local down, flat = Clear.opacity(1, 0, 0, 0, 0), Clear.opacity(0.03, 0, 0, 0, 0)
	check("looking into the water", down > 0.45 and down < 0.65 and flat == 1 and Clear.opacity(1, 1, 0, 0, 0) == 1 and Clear.opacity(1, 0, 1, 0, 0) == 1 and Clear.opacity(1, 0, 0, 1, 0) > down,
		("closed for %.2f straight down, %.2f at a flat angle, %.2f in a storm"):format(down, flat, Clear.opacity(1, 0, 0, 1, 0)))
	local falls = true
	for _, kind in { "detail", "shape", "light" } do
		local last = 1
		for depth = 0, 220, 5 do
			local now = Clear.seen(depth, kind, 0.5, 0.3, 0)
			falls = falls and now <= last and now >= 0
			last = now
		end
		falls = falls and last == 0
	end
	check("the open sea closes sooner", Clear.opacity(1, 0, 0, 0, 1) > down and Clear.seen(30, "shape", 0, 0, 1) < Clear.seen(30, "shape", 0, 0, 0) and Sea.open(20060, 60, 100) < 0.1 and Sea.open(-14790, 1830, 100) > 0.9, ("reefs %.2f, Orchard's deep %.2f"):format(Sea.open(20060, 60, 100), Sea.open(-14790, 1830, 100)))
	check("depth swallows everything", falls and Clear.seen(25, "light", 1, 0, 0) > Clear.seen(25, "light", 0, 0, 0) and Clear.seen(30, "shape", 1, 0, 0) < Clear.seen(30, "shape", 0, 0, 0) and Clear.seen(20, "detail", 0, 0, 0) < Clear.seen(20, "shape", 0, 0, 0), "lights reach further at night, shapes less far")
	-- over the empty deep the painted look stays as it was
	local tone = { deep = { 0.1, 0.24, 0.29 }, mid = { 0.16, 0.42, 0.45 }, shallow = { 0.5, 0.7, 0.65 }, glow = { 0.26, 0.7, 0.66 } }
	local pal: any = { orchard = tone, foam = { 0.9, 0.95, 0.95 }, sand = { 0.5, 0.5, 0.4 }, light = { 0.7, 0.9, 0.9 }, coral = { 0.1, 0.25, 0.3 }, living = { { 0.2, 0.9, 0.8 }, { 0.5, 0.5, 1 } } }
	local sky = { hour = 12, toward = { 0.9, 0.85, 0.8 }, away = { 0.6, 0.6, 0.75 }, high = { 0.5, 0.65, 0.75 }, sun = { 1, 0.9, 0.8 }, road = 1 }
	local function drawn(window: number?, below: { any }?, ships: { any }?): any
		local s = Surface.new({ n = 16, cell = 16, levels = 3 }, pal)
		s.below, s.ships = below or {}, ships
		s.window, s.eye, s.air = window, { -14790, 60, 1830 }, Light.air({ sky }, 12, 0.3, 0.9, 0.3, 0)
		s:follow(-14790, 1830)
		s:update(100, 1, 3)
		return s
	end
	local shut, open = drawn(nil), drawn(128)
	local worst, seen = 0, 0
	for i = 1, shut.count do
		local a = open.alpha[i]
		seen += if a < 0.85 then 1 else 0
		if a < 1 and open.shelf[i] < 0.01 then
			for c, name in { "r", "g", "b" } do
				worst = math.max(worst, math.abs(open[name][i] * a + open.under[c] * (1 - a) - shut[name][i]))
			end
		end
	end
	check("clear water keeps the painted look", worst < 0.04 and seen > 20, ("off by at most %.3f; %d corners let the eye through"):format(worst, seen))
	-- beside a hull it closes, and further out nothing changes
	local ship = { x = -14790, z = 1830, yaw = 0.4, length = 60, beam = 16, speed = 0 }
	local hull = drawn(128, nil, { ship })
	local least, moved = 1, 0
	for i = 1, open.count do
		local dx, dz = open.x[i] - ship.x, open.z[i] - ship.z
		local away = math.sqrt(dx * dx + dz * dz)
		if away < 18 then -- within 12 studs of her side
			least = math.min(least, hull.alpha[i])
		elseif away > 30 + 8 + 46 and open.foam[i] == hull.foam[i] then
			moved = math.max(moved, math.abs(hull.alpha[i] - open.alpha[i]))
		end
	end
	check("the water closes beside a hull", least > 0.999 and moved < 1e-9, ("least %.3f beside her, %.3f changed further out"):format(least, moved))
	-- a long body below: seen along the line of sight, never black, and no darker where two pieces meet
	local y, dark = open.still - 30, { 0.02, 0.09, 0.12 }
	local function piece(x0: number, x1: number): any
		return { x = x0, y = y, z = 1830, radius = 14, colour = dark, strength = 1, light = false, to = { x = x1, z = 1830, radius = 14 } }
	end
	local whole, halves = drawn(128, { piece(-14850, -14730) }), drawn(128, { piece(-14850, -14790), piece(-14790, -14730) })
	local on, off, joint, black = 0, 0, 0, 1
	for i = 1, open.count do
		local far = (open.y[i] - y) / math.max(60 - open.y[i], 1)
		local z = open.z[i] + (open.z[i] - 1830) * far
		local before, after = open.g[i], whole.g[i]
		joint = math.max(joint, math.abs(after - halves.g[i]))
		if math.abs(open.x[i] + 14790) < 20 and math.abs(z - 1830) < 10 and open.foam[i] < 0.1 then
			on = math.max(on, before - after)
			black = math.min(black, after)
		elseif math.abs(z - 1830) > 60 then
			off = math.max(off, math.abs(before - after))
		end
	end
	check("a body below", on > 0.03 and black > 0.02 and off < 0.001 and joint < 0.001, ("%.2f darker over it, never below %.2f, %.3f beside it, %.3f where two pieces meet"):format(on, black, off, joint))
end
local clock = os.clock()
for i = 1, 40 do
	Sea.height(x + i, z, t)
end
print(("cost: %.2f microseconds a height"):format((os.clock() - clock) / 40 * 1e6))

-- one place may serve a whole field of floating things, and a drawn corner keeps its own
do
	local worst = 0
	for _, at in { { -24000, 0 }, { -26000, -9000 }, { 0, 27000 } } do
		local place = Sea.place(at[1], at[2])
		for i = 0, 200 do
			local x, z, t = at[1] + i % 20 * 15, at[2] + i // 20 * 15, 100 + i * 0.37
			local y, ox, oz = Sea.ride(place, x, z, t)
			worst = math.max(worst, math.abs(y - Sea.height(x + ox, z + oz, t)))
		end
		assert(Sea.shore(at[1], at[2]) > 5000, "too near the shore for this test")
	end
	check("what floats rides the same water", worst < 0.6, ("off by at most %.2f studs"):format(worst))
end

-- 8. three waters, one above the other
do
	local under, core = Sea.under, Sea.core
	check("every height has its water", Sea.at(300) == Sea and Sea.at(-400) == Sea and Sea.at(-1501) == under and Sea.at(-3050) == under and Sea.at(-4200) == core and Sea.at(-9000) == core, "")
	for _, water in { under, core } do
		local high, low, drift, level = -math.huge, math.huge, 0, 0
		local hour, was = 0, nil
		for i = 0, 3000 do
			local x, z, t = -14000 + (i * 977) % 27000, -7000 + (i * 613) % 12000, i * 37
			local y = water.height(x, z, t)
			high, low = math.max(high, y - water.base), math.min(low, y - water.base)
			local cx, cz = water.current(x, z, t)
			drift = math.max(drift, math.abs(cx), math.abs(cz - 2))
			level = math.max(level, math.abs(water.level(x, z, t) - water.base))
		end
		local y = water.height(1130, -2526, 50) -- at an island it is stiller still
		check(`{water.id}: calm, no tide, all of it goes south`, high < Config.Mirror.Lift and low > -Config.Mirror.Lift and high > 0.2 and drift < 1e-6 and level == 0 and math.abs(y - water.base) < 0.5,
			("waves %.2f to %.2f"):format(low, high))
		check(`{water.id}: covers, and knows its floor`, water.covers(0, 0) and water.bed(0, 0) < water.base - 30 and water.region(0, 0) == water.id and water.depth(0, 0, 5) > 30, "")
		check(`{water.id}: the same through place and surface`, math.abs(water.surface(water.place(200, 300), 200, 300, 9, 0) - water.height(200, 300, 9)) < 0.35, "")
	end
	Sea.setRough(1.5, 1.5, 0, 1)
	check("a storm above does not reach below", math.abs(under.height(0, 0, 100) - under.base) < 1 and under.rough(100) == 1, "")
	Sea.setRough(1, 1, 0, 1)
	local lowest = 0
	for t = 0, 4000, 50 do lowest = math.min(lowest, Sea.level(9560, 960, t)) end
	check("the Sunless Sea is this water, without a tide", Sea.covers(9560, 960) and Sea.covers(4700, 0) and lowest == 0 and math.abs(Sea.height(9560, 960, 70)) < 3, "")
	check("Siren's End has water in its harbour", Sea.covers(4650, -3450) and Sea.shore(4650, -3450) > 100 and Sea.shore(4100, -3450) < 0, "")
	check("no whirlpool while the island stands", Sea.whirlpool == nil and Sea.whirl(9800, 2260, 60) == nil and Sea.height(9800, 2260, 60) > -3, "")
end

-- 8b. the great whirlpool: what a ship feels is what the strokes show
local Whirl, Strokes = require("./SeaWhirl"), require("./SeaStrokes")
local w = Config.GreatWhirl
local plain = Sea
local Sea = require("./SeaWater").build({ id = "upper", base = 0, bottom = -1500, field = plain.field, whirl = w, tide = true })
local r, arm, sx, sz = Sea.whirl(w.x + 700, w.z, 60)
local cx, cz = Sea.current(w.x + 700, w.z, 60)
check("it turns from east to south and draws in", r == 700 and arm >= 0 and arm <= 1 and sx == 0 and sz == 1 and cz > 25 and cx < -3, ("stream %.0f, pull %.0f"):format(cz, -cx))
check("flat at its rim, deep at its brim", math.abs((Whirl.shape(w, w.x + w.reach - 1, w.z, 60))) < 0.5 and (Whirl.shape(w, w.x + w.brim, w.z, 60)) < -240, "")
local look = table.clone(Config.Strokes) :: any
look.count = 60
local strokes, most = Strokes.new(w, look), 0
strokes:update(60, w.x, 0, w.z, 1, 60)
local ax, az = table.clone(strokes.x), table.clone(strokes.z)
strokes:update(60.1, w.x, 0, w.z, 1, 60)
for i = 1, 60 * strokes.points, strokes.points do
	local mx, mz = (ax[i] + ax[i + 1]) / 2, (az[i] + az[i + 1]) / 2
	local far = math.sqrt((mx - w.x) ^ 2 + (mz - w.z) ^ 2)
	if far > 300 and far < w.reach - w.fade then
		local vx, vz = (strokes.x[i] + strokes.x[i + 1]) / 2 - mx, (strokes.z[i] + strokes.z[i + 1]) / 2 - mz
		if math.sqrt(vx * vx + vz * vz) < 20 then -- else a new stroke began here
			most = math.max(most, math.abs((vx * -(mz - w.z) + vz * (mx - w.x)) / far * 10 - w.stream / far))
		end
	end
end
check("the strokes run as fast as the stream", most < 4, ("largest difference %.1f studs/s"):format(most))
-- a drop keeps its place in the picture while the water carries it, across the seam behind the middle too
local r2, turn = 900 ^ 2, 2.5
local u0, v0 = Whirl.flow(w, w.x + 900 * math.cos(turn), w.z + 900 * math.sin(turn), 60)
local r1 = math.sqrt(r2 - 2 * w.pull * w.brim * 30)
local on = turn + w.stream / (w.pull * w.brim) * math.log(900 / r1)
local u1, v1 = Whirl.flow(w, w.x + r1 * math.cos(on), w.z + r1 * math.sin(on), 90)
local off = math.abs(v1 - v0)
check("the foam's picture runs with the water", math.abs(u1 - u0) < 1e-6 and math.min(off % 1, 1 - off % 1) < 1e-6, ("30 s, from 900 to %.0f studs"):format(r1))
local jump, steep = 0, 0
for i = 0, 4000 do
	local t0, a = i * 1.7 + 2040, i * 0.7
	local x, z = w.x + (300 + i % 1900) * math.cos(a), w.z + (300 + i % 1900) * math.sin(a)
	local y0 = Whirl.shape(w, x, z, t0)
	jump = math.max(jump, math.abs(Whirl.shape(w, x, z, t0 + 1 / 60) - y0))
	steep = math.max(steep, math.abs(Whirl.shape(w, x + 2, z, t0) - y0) / 2)
end
check("its water heaves without a jump", jump < 1.5 and steep < 1.6, ("most in one frame %.2f studs, steepest %.2f"):format(jump, steep))
-- the roof's lights in the water below: where a mirror shows them, and never further off than the mesh reaches
local Mirror = require("./SeaMirror")
local lamps = {}
for i = 1, 3000 do
	local a, d = i * 2.399, 130 * math.sqrt(i)
	lamps[i] = { x = d * math.cos(a), y = -1560, z = d * math.sin(a), size = 4 + i % 13, colour = {} }
end
local still, ey = -3000, -2960
local picked = Mirror.choose(lamps, 0, ey, 0, 0, 1, still, 200)
local wrong, reach, wander, longest = 0, 0, 0, 0
for _, i in picked do
	local l = lamps[i]
	local x, z, d = Mirror.spot(l, 0, ey, 0, still)
	local down, up = (ey - still) / d, (l.y - still) / math.sqrt((l.x - x) ^ 2 + (l.z - z) ^ 2)
	if math.abs(down - up) > 1e-6 or z < 0 then wrong += 1 end
	local px, pz
	for f = 0, Config.Mirror.Pieces * 60 - 1 do
		local row = f // 60 + 1
		local sx, sz, wide, long, _, _, lit = Mirror.stroke(l, 0, ey, 0, still, i, row, f % 60 / 60)
		reach, longest = math.max(reach, math.sqrt(sx * sx + sz * sz) + wide), math.max(longest, wide)
		if f % 60 > 0 then wander = math.max(wander, math.sqrt((sx - px) ^ 2 + (sz - pz) ^ 2) / math.sqrt(sx * sx + sz * sz)) end
		px, pz = sx, sz
		if wide <= 0 or long <= 0 or lit < 0 or lit > 1 then wrong += 1 end
		if row == Config.Mirror.Above and math.sqrt((sx - x) ^ 2 + (sz - z) ^ 2) > d * 0.01 then wrong += 1 end -- straight below its light
	end
end
do -- its soft glows lie in every direction they can be seen in, none jumps in, and the small lights are not among them
	local soft, sides = {}, {}
	for i = 1, 120 do soft[i] = { x = 150 * math.sqrt(i) * 3 * math.cos(i * 2.4), y = -1700, z = 150 * math.sqrt(i) * 3 * math.sin(i * 2.4), size = if i % 4 == 0 then 30 else 300 + i, soft = i % 4 ~= 0, colour = { R = 0.5, G = 0.8, B = 0.8 } } end
	local seen, missed, jump, before, sharp = {}, 0, 0, {}, 0
	for step = 0, 40 do
		Mirror.glows(soft, function() return 1 end, step * 10, ey, 0, 24, 0, sides :: any)
		local is = {}
		for side, list in sides :: any do
			for _, g in list do
				is[g.x] = g.g
				if g.wide < 100 then sharp += 1 end
			end
		end
		for _, g in soft do -- the side its middle lies on must hold it
			if is[g.x] then
				local side = math.atan2(g.z, g.x - step * 10) % (2 * math.pi) * Config.Sheen.Sides // (2 * math.pi) + 1
				local has = false
				for _, q in (sides :: any)[side] do has = has or q.x == g.x end
				if not has then missed += 1 end
			end
			if step > 0 then jump = math.max(jump, math.abs((is[g.x] or 0) - (before[g.x] or 0))) end
		end
		before, seen = is, is
	end
	local n = 0
	for _ in seen do n += 1 end
	check("the roof's soft glows", missed == 0 and sharp == 0 and n > 15 and n <= 24 and jump < 0.3, `{n} glows, {missed} missed, largest step in ten studs {jump}`)
end
check("the roof's lights stand where a mirror shows them", #picked > 50 and wrong == 0 and reach < 1020, ("%d lights, %.0f studs off at most, widest streak %.1f"):format(#picked, reach, longest * 2))
check("and sway without a jump", wander < 0.002, ("%.5f of the distance in a frame"):format(wander))
-- the River of Wine ends about four studs above the sea: at its last row (x, z, height of the river there) the sea covers it, by a little
do
	local most, least, steep, last = -99, 99, 0, nil
	for _, row in { { -9692, 236, 3.8 }, { -9724, 296, 3.8 }, { -9668, 184, 3.9 }, { -9654, 168, 4 }, { -9636, 140, 3.9 } } do
		for t = 0, 1400, 70 do
			local over = Sea.level(row[1], row[2], t) - row[3]
			most, least = math.max(most, over), math.min(least, over)
		end
	end
	for s = 0, 700, 4 do
		local now = Sea.level(-9692 - 0.766 * s, 236 - 0.643 * s, 0)
		steep, last = math.max(steep, math.abs(now - (last or now)) / 4), now
	end
	check("the sea rises to the River of Wine", most < 1.7 and least > 0 and steep < 0.03, ("%.1f to %.1f studs over its last row, slope %.3f"):format(least, most, steep))
	check("the low bank beside it stays dry", Sea.level(-9632, 646, 0) < 0.01, ("%.2f"):format(Sea.level(-9632, 646, 0)))
	check("and lies at its own height farther out", math.abs(Sea.level(-10150, -160, 0) - Sea.still(0, 0)) < 0.01)
end
print(failed == 0 and "ALL OK" or (failed .. " FAILED"))
if failed > 0 then
	error("sea test failed") -- so that a chain of tests stops here
end
